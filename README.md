# PS3 Disc Access Patch

A proof-of-concept kernel-mode disc-access patch for CFW PS3 consoles, aimed at the `0x80010505` (Access Denied) error returned by `sys_storage_open` for movie/non-game discs, by invalidating the kernel's instruction cache via `icbi`.

**Current state:** `make` builds a user-mode PPU program that signs to `kernel_patch.self` (for PS3LOAD / RPCS3 testing). The boot-time kernel `.sprx` plugin described below is the intended end goal and is **not built yet** — `src/kernel_patch.c` is a POC skeleton, not a working kernel module, and no build step produces a `.sprx`.

## The Problem
On PS3 Custom Firmware (CFW), attempts to read discs via standard `lv2syscall` storage calls often return `0x80010505`. This is because the kernel performs an identity/authority check that rejects user-space processes for non game discs. This patch fixes the bug and is useful if you want to be able to access your own non game disc data at a low level.

Even when attempting to spoof identity via memory patching in user-space, the error persists. This is because the check is executed within the kernel, and the kernel's instruction cache (I-cache) continues to execute the cached "reject" path, ignoring the modified memory.

## The Solution
The intended kernel-mode patch, once built and loaded as a `.sprx` plugin, performs the following:
1.  **Scans** the kernel memory for the `sys_storage_open` return site that issues the `0x80010505` error.
2.  **Patches** the instruction at that location to a `nop` (No Operation).
3.  **Invalidates the Instruction Cache** using the `icbi` (Instruction Cache Block Invalidate) instruction, ensuring the CPU immediately uses the new, patched path.

## Toolchain setup (one time)

The PS3 build needs the `ps3dev` cross toolchain (PPU/SPU gcc, binutils, newlib, PSL1GHT, `sprxlinker`, `make_self`, `fself`, `ps3load`). It is built from source with [ps3dev/ps3toolchain](https://github.com/ps3dev/ps3toolchain). Plan on about 15 minutes on a 32-thread machine (longer on fewer cores), about 6 GB of disk during the build (`ps3toolchain/build/` is 5.1 GB and can be deleted afterwards) and 0.8 GB for the installed toolchain.

Tested on Ubuntu 24.04. **Linux** uses the commands below directly. **Windows** has no native toolchain: use Ubuntu under WSL and run the same commands there (see "Windows (WSL)" below). macOS is not covered here.

### Linux

1. Install the host packages:

   ```bash
   sudo apt-get install -y autoconf automake bison flex gcc g++ make patch \
     texinfo libtool libtool-bin libelf-dev libncurses-dev zlib1g-dev \
     libgmp-dev libmpfr-dev libmpc-dev libssl-dev pkg-config bzip2 \
     wget git python3 clang cmake
   ```

2. Pick the install prefix and put the tools on `PATH`. The `Makefile` defaults to `/home/kynrek/ps3dev`. Add this to `~/.profile` and run `source ~/.profile` (new login shells then get it, including `bash -lc`; Ubuntu's `~/.bashrc` returns early in non-interactive shells, so it is not enough on its own). Change the path if you install elsewhere, and pass `PS3DEV=...` to `make`:

   ```bash
   export PS3DEV=$HOME/ps3dev
   export PSL1GHT=$PS3DEV
   export PATH=$PATH:$PS3DEV/bin:$PS3DEV/ppu/bin:$PS3DEV/spu/bin
   ```

   `PSL1GHT` must be `$PS3DEV` here, because ps3toolchain installs PSL1GHT into the same prefix. The `Makefile` only uses its own `$(PS3DEV)/psl1ght` default when `PSL1GHT` is unset.

3. Clone and run the toolchain script, which downloads and builds everything in order. No `sudo` is needed when `PS3DEV` is in your home directory:

   ```bash
   git clone https://github.com/ps3dev/ps3toolchain
   cd ps3toolchain
   MAKEFLAGS=-j$(nproc) ./toolchain.sh 2>&1 | tee toolchain-build.log
   ```

   `toolchain.sh` can also run single steps, for example `./toolchain.sh 001` to run only `scripts/001-*.sh`. Re-running it after a failure is safe.

   Steps 001 to 008 install everything this project needs (PPU/SPU compilers, PSL1GHT and its tools). Step 009 (`ps3libraries`, optional extra libraries) needs `cmake`; if it fails you can ignore it for this project. Last verified run: steps 001 to 008 completed in about 15 minutes on a 32-thread Xeon (Ubuntu 24.04), giving `ppu-gcc` 13.2.0.

4. Check the install:

   ```bash
   which ppu-gcc sprxlinker make_self fself ps3load
   ppu-gcc --version
   ```

### Windows (WSL)

Run these once from PowerShell (as Administrator), then reboot if asked:

```powershell
wsl --install -d Ubuntu-24.04
```

Open the Ubuntu shell and follow the Linux steps above inside it. Keep everything (toolchain and this repo) in the WSL home directory, such as `~/ps3dev` and `~/ps3-disc-access-patch`. Do not build under `/mnt/c`: it is very slow and breaks file permissions.

Afterwards you can run a build from PowerShell without opening the shell:

```powershell
wsl -d Ubuntu-24.04 -- bash -lc "cd ~/ps3-disc-access-patch && make && make self"
```

The `.self` files are then in `\\wsl$\Ubuntu-24.04\home\<you>\ps3-disc-access-patch`. The `bash -lc` login shell is what loads the `PS3DEV` exports from `~/.profile`.

## Build

End to end, from a fresh clone, once the toolchain is installed (on Windows, run these inside the WSL shell, or use the `wsl -- bash -lc` form above):

```bash
git clone https://github.com/kynrek/ps3-disc-access-patch
cd ps3-disc-access-patch
make          # kernel_patch.elf (PPU)
make self     # kernel_patch.self + kernel_patch.fake.self for PS3LOAD
```

`make self` strips the ELF into `build/`, runs `sprxlinker`, then `make_self` (signed SELF) and `fself` (fake SELF). Both outputs land in the repo root. To send the result to a console, see "Load with PS3LOAD" below.

Host-only compile (no Cell toolchain, just a sanity check that the C builds):

```bash
make OSAL_POSIX=1    # produces build/host/libps3ripper_host.a
```

`make` currently produces a user-mode PPU ELF, not a boot-time `.sprx`. The signed `.self` is what PS3LOAD accepts.

## Load with PS3LOAD (hardware)

PS3LOAD must be installed on the console (`APPID` `PS3LOAD01`). webMAN FTP/HTTP is expected on **192.168.1.239** (also tried: `.241`, `.100`).

### Fast path (starts PS3LOAD if the XMB is up)

```bash
make self
make run
# or:
bash scripts/run_on_ps3.sh
bash scripts/run_on_ps3.sh ./kernel_patch.self 192.168.1.239
```

`scripts/run_on_ps3.sh`:

1. Checks webMAN `/cpursx.ps3` for `(XMB)`.
2. If port **4299** is closed, starts PS3LOAD with `http://<ip>/play.ps3?PS3LOAD01`.
3. Sends `kernel_patch.self` with:
   `PS3LOAD=tcp:<ip> $PS3DEV/bin/ps3load kernel_patch.self`
4. Confirms `/dev_hdd0/tmp/ps3load.self` over FTP.

Do **not** send while a game is running. The script refuses unless the status page shows `(XMB)` or PS3LOAD is already listening.

### Wait for you to open PS3LOAD

If you launch PS3LOAD from the XMB yourself (black idle screen is normal):

```bash
bash scripts/run_probe_on_ps3.sh
bash scripts/run_probe_on_ps3.sh ./kernel_patch.self 900
```

That script waits up to 900s for TCP 4299, then sends the file and prints any UDP log plus FTP leftovers.

### One-shot loop

```bash
bash scripts/ps3_test_loop.sh 192.168.1.239 240
```

Same XMB safety gate, starts PS3LOAD, sends the SELF if present, then asks webMAN to return to the XMB.

### After a pkg install (no PS3LOAD)

If you later install a pkg and launch it from the XMB, watch the run:

```bash
bash scripts/watch_pkg_run.sh 3600
```

This listens on UDP 5555 and polls `/dev_hdd0/tmp/ps3ripper_boot.txt` over FTP.

**Note:** On some CFW builds, PS3LOAD receives the file (`ps3load` prints `done.` and `/dev_hdd0/tmp/ps3load.self` matches) but `sysProcessExitSpawn2` never reaches `main()`. A matching size on FTP only proves the transfer. A pkg/`EBOOT.BIN` launch is the reliable path on those consoles.

## RPCS3

Linux (`scripts/run_in_rpcs3.sh`):

```bash
bash scripts/run_in_rpcs3.sh
bash scripts/run_in_rpcs3.sh -e ./kernel_patch.self -s 90 -t 10,25,45
```

One-time RPCS3 setup on a headless Linux box (verified on Ubuntu 24.04 with RPCS3 0.0.44):

```bash
sudo apt-get install -y xvfb xdotool imagemagick libfuse2t64
mkdir -p ~/Emulators/RPCS3 && cd ~/Emulators/RPCS3
# AppImage URL: latest release at https://github.com/RPCS3/rpcs3-binaries-linux/releases
curl -L -o rpcs3.AppImage <AppImage URL> && chmod +x rpcs3.AppImage
# Firmware (your own PS3UPDAT.PUP) is required. The installer shows a Yes/No dialog,
# so under Xvfb click Yes with xdotool: xdotool mousemove 536 267 click 1
xvfb-run -a -s "-screen 0 1280x800x24" ./rpcs3.AppImage --installfw /path/to/PS3UPDAT.PUP
```

Then run the test under a virtual display:

```bash
RPCS3_BIN=~/Emulators/RPCS3/rpcs3.AppImage RPCS3_HOME=~/.config/rpcs3 \
  xvfb-run -a -s "-screen 0 1280x720x24" bash scripts/run_in_rpcs3.sh -s 60 -t 15,40
```

The script finds `rpcs3` on `PATH`, an AppImage in `~/Emulators/RPCS3/`, or the `net.rpcs3.RPCS3` flatpak. Override with `RPCS3_BIN`, `RPCS3_HOME` (the data dir holding `dev_hdd0/` and `log/`) and `RUNS_DIR` (default `~/Emulators/runs`). Screenshots need an X11 session plus `xdotool` and ImageMagick (`sudo apt-get install xdotool imagemagick`); without them the run still works and skips them.

What a test run shows (verified 2026-12-01 on a Xeon E5-2660, no AVX2, under Xvfb, RPCS3 0.0.44-20683):

- RPCS3 runs on a CPU without AVX2 (RPCS3 warns it will be slow). `kernel_patch.self` loads and starts: the log shows `Booting application from command line` and the PSL1GHT imports resolving.
- The log also has `ppu_load_exec(): Unexpected segments state, report to developers!` and no program output (empty `tty.log`, no `ps3ripper_boot.txt`). Cause not yet known; do not treat a clean run as a pass.
- RPCS3 prints `option not expecting values: "no-gui"` on this version. The SELF still boots, so it is harmless.
- Logs are in `~/.cache/rpcs3/` (`RPCS3.log`, `TTY.log`), not `~/.config/rpcs3/log`. The script knows this.
- An emulator cannot show whether the `0x80010505` kernel patch works, because RPCS3 emulates the OS and has no real LV2 kernel to patch. Only a real console confirms that. Use RPCS3 to check that the SELF builds, loads and starts.

Windows (`scripts/run_in_rpcs3.ps1`):

```powershell
pwsh -File .\scripts\run_in_rpcs3.ps1
pwsh -File .\scripts\run_in_rpcs3.ps1 -Elf .\kernel_patch.self -Seconds 90 -Shots 10,25,45
```

Needs RPCS3 at `C:\Emulators\RPCS3` with firmware already installed (File > Install Firmware in the RPCS3 window). Screenshots and logs go to `C:\Emulators\runs\<timestamp>\`. Both scripts print the same summary: boot checkpoints, program stdout, `ripper.log` and RPCS3 errors.

## Kernel plugin install (intended `.sprx` path)

1. Transfer `kernel_patch.sprx` to `/dev_hdd0/` on the PS3 via FTP.
2. Append `kernel_patch` to `/dev_hdd0/boot_plugins_kernel.txt`.
3. Reboot the PS3.

Then launch the ripping app. `sys_storage_open` should return `0` if the plugin loaded.

## License
MIT

## HOW TO BUILD

Prerequisites: the ps3dev toolchain from "Toolchain setup" above, with `ppu-gcc` on `PATH`.

**PS3 build (default target):**

```bash
cd ps3-disc-access-patch
make PS3DEV=$HOME/ps3dev
```

This produces `kernel_patch.elf` (PPU). Pass `PS3DEV=` to match your toolchain location; the Makefile's default is `/usr/local/ps3dev`. The link pulls in the PSL1GHT libraries (`-lsysmodule -lrsx -lgcm_sys -lsysutil -lsysfs -lio -lnet -llv2 -lc`).

**Host build (unit tests, no PS3 toolchain needed):**

```bash
make OSAL_POSIX=1
```

This produces `build/host/libps3ripper_host.a`, a static library of the portable modules. The PS3 app shell (`main.c`, `screen.c`, `disc_scanner.c`) and `privilege_escalation.c` are excluded, so there is no host executable.

**Clean rebuild:** `rm -rf build` clears the per-target object directories (`build/ps3/`, `build/host/`). Avoid `make clean` unless you want to regenerate the tracked `kernel_patch.elf` and `.self` files too.
