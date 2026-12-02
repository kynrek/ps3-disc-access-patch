# PS3 Disc Access Patch

A kernel-mode `.sprx` module for CFW PS3 consoles that bypasses the `0x80010505` (Access Denied) error during `sys_storage_open` for movie/non-game discs by invalidating the kernel's instruction cache via `icbi`.

## The Problem
On PS3 Custom Firmware (CFW), attempts to read discs via standard `lv2syscall` storage calls often return `0x80010505`. This is because the kernel performs an identity/authority check that rejects user-space processes for non game discs. This patch fixes the bug and is useful if you want to be able to access your own non game disc data at a low level.

Even when attempting to spoof identity via memory patching in user-space, the error persists. This is because the check is executed within the kernel, and the kernel's instruction cache (I-cache) continues to execute the cached "reject" path, ignoring the modified memory.

## The Solution
This module implements a kernel-mode patch. When loaded as a `.sprx` plugin, it performs the following:
1.  **Scans** the kernel memory for the `sys_storage_open` return site that issues the `0x80010505` error.
2.  **Patches** the instruction at that location to a `nop` (No Operation).
3.  **Invalidates the Instruction Cache** using the `icbi` (Instruction Cache Block Invalidate) instruction, ensuring the CPU immediately uses the new, patched path.

## Build

Requires `ps3dev` (PSL1GHT SDK). Defaults match a WSL install at `/home/kynrek/ps3dev`.

```bash
export PS3DEV=/home/kynrek/ps3dev
export PSL1GHT=$PS3DEV/psl1ght
export PATH=$PS3DEV/bin:$PS3DEV/ppu/bin:$PATH
cd ps3-disc-access-patch
make          # kernel_patch.elf (PPU)
make self     # kernel_patch.self + kernel_patch.fake.self for PS3LOAD
```

Host-only compile (no Cell toolchain):

```bash
make clean
make OSAL_POSIX=1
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

## RPCS3 (Windows)

```powershell
pwsh -File .\scripts\run_in_rpcs3.ps1
pwsh -File .\scripts\run_in_rpcs3.ps1 -Elf .\kernel_patch.self -Seconds 90 -Shots 10,25,45
```

Needs RPCS3 at `C:\Emulators\RPCS3`. Screenshots and logs go to `C:\Emulators\runs\<timestamp>\`.

## Kernel plugin install (intended `.sprx` path)

1. Transfer `kernel_patch.sprx` to `/dev_hdd0/` on the PS3 via FTP.
2. Append `kernel_patch` to `/dev_hdd0/boot_plugins_kernel.txt`.
3. Reboot the PS3.

Then launch the ripping app. `sys_storage_open` should return `0` if the plugin loaded.

## License
MIT
