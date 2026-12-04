# LV2 disc-auth RAM patch (4.93 CEX, Evilnat Cobra 8.5)

**Status: built, not tested on hardware.** Read the "Limits" section before deploying.

## What it changes
- Syscall 864 (disc auth), case func `0x5004`, is in LV2 at `0x80000000002268D0`. Offset for webMAN: `2268D0`.
- Original 8 bytes `409EFF6C 4BFFFF74` (`bne cr7,0x22683c` ; `b 0x226848`) become `4BFFFF78 4BFFFF74` (`b 0x226848` ; `b 0x226848`).
- When the auth request returns a non-zero status, the original code returns `0x80010500 | status` (`0x80010505` for status 5). The patch returns `0` (success) instead.
- Written through webMAN `setmem.ps3mapi?proc=2` (LV2). RAM only: a reboot without the boot file undoes it.
- Built from the Evilnat 4.93 CEX PUP's `CORE_OS_PACKAGE.pkg` (MD5 of the PUP `d3af31ce…`). The change is in the decrypted LV2 ELF at file offset `0x2268D0 + 0x10000`. Only those 3 bytes differ from the original.

## Limits
- **Scope:** it skips the failed-auth error for **every** disc, not just the one that fails.
- **Untested:** I haven't run it on a console. The LV2 read through `getmem.ps3mapi?proc=2` is also unverified (the parser follows `vshmem.py`).
- **Cache:** webMAN can't flush the CPU instruction cache. Applying at boot, before the disc-auth path runs, avoids the stale-line problem. If the first disc test doesn't change anything, the patch may be cached, and a boot-time apply plus reboot is the next thing to try.
- **Other effects:** a successful auth with no valid data might leave other reads failing. Watch for disc-read errors after the change.

## Reproduce the patch
See [REPRODUCE.md](REPRODUCE.md). It rebuilds the patched LV2 from your own Evilnat 4.93 PUP and checks the result against the expected hash.

## Deploy (tested 2026-12-03 on 192.168.1.143)
1. **Check the console first** (read-only):
   ```bash
   ./lv2_auth_apply.sh <ps3-ip> check
   ```
   Expect `+0x2268D0: orig` and `+0x2C1C48: orig` with bytes `409EFF6C4BFFFF74` and `419EFFE8E9230020`. Anything else: stop.
2. **Create the boot folder and upload the boot file** over FTP (webMAN, port 21):
   - `fix-4.93.bat` → `/dev_hdd0/lv2-auth/fix-4.93.bat`
   ```bash
   curl -Q "MKD /dev_hdd0/lv2-auth" ftp://<ps3-ip>/dev_hdd0/
   curl -T fix-4.93.bat ftp://<ps3-ip>/dev_hdd0/lv2-auth/fix-4.93.bat
   ```
3. **Call it from autoexec.** If `/dev_hdd0/autoexec.bat` doesn't exist, create it with one line:
   ```
   call /dev_hdd0/lv2-auth/fix-4.93.bat
   ```
   If it exists (for example, the DVD RGB fix), add the `call` line after its existing lines. Back the file up first.
4. **Reboot.** webMAN runs `autoexec.bat` once the XMB is up. (A reboot froze one console earlier, so check it comes back.)
5. **Check it applied:**
   ```bash
   ./lv2_auth_apply.sh <ps3-ip> check
   ```
   Expect `+0x2268D0: patched` and `+0x2C1C48: patched` with bytes `4BFFFF784BFFFF74` and `386000014E800020`. The byte patterns are in `lv2_auth_4.93.patch.txt`.
   `apply` writes both patches, after checking that each site has its original bytes.

Verified on 192.168.1.143 (Firmware 4.93 CEX Cobra 8.5, webMAN 1.47.50e): the file uploaded and matched its MD5, the bytes changed after the reboot, and `check` reported `patched`. Whether that fixes the disc error is still under test.

## Test
- Insert the non-game disc that gave `0x80010505`, then tell me the exact error shown and whether it changed.
- If the error is gone but the disc still doesn't read, record the message and the disc type.

## Revert
- Quick (RAM): `./lv2_auth_apply.sh <ps3-ip> revert`, or reboot without the boot line.
- Permanent: remove the `call` line from `/dev_hdd0/autoexec.bat` and delete `/dev_hdd0/lv2-auth/`, then reboot.
- Skip once: hold **L1** while the XMB appears (the boot file checks L1).

## Files
- `fix-4.93.bat`: the boot file (webMAN script).
- `lv2_auth_apply.sh`: check, apply and revert over HTTP, with byte checks before and after each write.
- `lv2_auth_4.93.patch.txt`: the patch spec (offset, original and patched bytes, webMAN commands).
- `make_patch.py`: makes the patched LV2 ELF from your decrypted copy (checks the original bytes first).
- `REPRODUCE.md`: the exact steps to rebuild the patch from the Evilnat 4.93 PUP, with the expected hashes.

The patched LV2 kernel image is not included: it's a modified copy of Sony's kernel, and this repo doesn't ship Sony firmware code. The patch is the 8 bytes above, applied to the console's own LV2 at boot.
