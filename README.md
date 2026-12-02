# PS3 Disc Access Patch

A kernel-mode `.sprx` module for CFW PS3 consoles that bypasses the `0x80010505` (Access Denied) error during `sys_storage_open` for movie/non-game discs by invalidating the kernel's instruction cache via `icbi`.

## The Problem
On PS3 Custom Firmware (CFW), attempts to read movie discs (Blu-ray/DVD-Video) via standard `lv2syscall` storage calls often return `0x80010505`. This is because the kernel performs an identity/authority check that rejects user-space processes for protected media types. 

Even when attempting to spoof identity via memory patching in user-space, the error persists. This is because the check is executed within the kernel, and the kernel's instruction cache (I-cache) continues to execute the cached "reject" path, ignoring the modified memory.

## The Solution
This module implements a kernel-mode patch. When loaded as a `.sprx` plugin, it performs the following:
1.  **Scans** the kernel memory for the `sys_storage_open` return site that issues the `0x80010505` error.
2.  **Patches** the instruction at that location to a `nop` (No Operation).
3.  **Invalidates the Instruction Cache** using the `icbi` (Instruction Cache Block Invalidate) instruction, ensuring the CPU immediately uses the new, patched path.

## Deployment

### 1. Build
Requires `ps3dev` (PSL1GHT SDK) installed.
```bash
cd ps3-disc-access-patch
make
```

### 2. Install
1.  Transfer `kernel_patch.sprx` to `/dev_hdd0/` on your PS3 via FTP.
2.  Append `kernel_patch` to `/dev_hdd0/boot_plugins_kernel.txt`.
3.  Reboot the PS3.

### 3. Test
Launch your ripping application. The `sys_storage_open` call should now return `0` (Success).

## License
MIT
