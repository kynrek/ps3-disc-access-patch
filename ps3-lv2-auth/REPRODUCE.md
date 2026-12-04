# Reproduce the LV2 disc-auth patch (4.93 CEX, Evilnat Cobra 8.5)

This rebuilds the patched LV2 kernel from **your own** firmware file. The repo doesn't contain Sony's
firmware, decrypted kernel, or keys, so you need to supply the PUP and the decryption tools.

## What you need
- The Evilnat 4.93 CEX update file, `PS3UPDAT.PUP`. Check its MD5 against the one in the CFW package's `md5.txt`.
  The build below used MD5 `d3af31ce6bdbc6790a5504cf8b3da1b2`. A different PUP is a different build, and the patch
  will refuse to apply (the original bytes won't match).
- Python 3 with `pycryptodome` (`pip install pycryptodome`).
- The unpack and decrypt helpers from the `ps3` project: `scripts/ps3fw.py` and `scripts/cos.py`.
  - They read the SELF key table from the RPCS3 source, `tools/rpcs3-src/rpcs3/Crypto/key_vault.cpp`. That file is
    the public RPCS3 key source; the keys are not in this repo.
- This repo's `ps3-lv2-auth/make_patch.py` (standard library only).

## Steps
Set `PUP`, `TOOLS` (the `ps3` project's `scripts` folder) and `PY` for your setup. Work in an empty folder.

```bash
PUP=/path/to/PS3UPDAT.PUP                       # Evilnat 4.93 CEX update
TOOLS=/path/to/ps3/scripts
PY=python3
WORK=$PWD/repro && mkdir -p "$WORK" && cd "$WORK"

# 1. Unpack the PUP. Entry 0x300 is a tar archive.
$PY $TOOLS/ps3fw.py unpup "$PUP" pup

# 2. Take CORE_OS_PACKAGE.pkg out of entry 0x300 (the tar also holds BD and dev_flash files).
tar -xf pup/0x300 CORE_OS_PACKAGE.pkg

# 3. Unpack CORE_OS. This writes lv2_kernel.self (among others) into cos/.
$PY $TOOLS/cos.py CORE_OS_PACKAGE.pkg cos

# 4. Decrypt the LV2 SELF to an ELF. Pass only the SELF path.
$PY $TOOLS/ps3fw.py unself cos/lv2_kernel.self
#   -> cos/lv2_kernel.self.elf  (3,641,960 bytes)

# 5. Make the patched copy. Refuses to write unless the original bytes match.
$PY /path/to/ps3-disc-access-patch/ps3-lv2-auth/make_patch.py cos/lv2_kernel.self.elf lv2_patched.elf
sha256sum lv2_patched.elf
```

## Expected result
- Step 5 prints two blocks, one per patch in `PATCHES`:
  - `disc-auth skip`: original `409EFF6C4BFFFF74`, patched `4BFFFF784BFFFF74`.
  - `beq -> li r3,1 ; blr`: original `419EFFE8E9230020`, patched `386000014E800020`.
  - `bytes changed in file: 9` (3 + 6).
- The sha256 below was made before patch 2 was added, so it no longer matches the output. Regenerate it from your own build and check the printed byte strings instead.
- `sha256(lv2_patched.elf)` = `a0e385e2364268bb06371132a502a10d276c4fe809ee73fc931832ab81424152`.
  This is the file built on 2026-12-03 from the Evilnat 4.93 PUP above. A different hash means a different
  input, so check the PUP MD5 and the steps before deploying.
- The input `lv2_kernel.self.elf` has SHA-256 `3aaab44f55c2187864e758d84e9db022f1a9e40465addf06d95b15b0723122a9`.

## What the patch is
| Offset (LV2 VA) | Original | Patched | Meaning |
|---|---|---|---|
| `0x80000000002268D0` (webMAN `addr=2268D0`) | `409EFF6C 4BFFFF74` | `4BFFFF78 4BFFFF74` | `bne cr7,0x22683c` → `b 0x226848` (second word unchanged) |
| `0x80000000002C1C48` (webMAN `addr=2C1C48`) | `419EFFE8 E9230020` | `38600001 4E800020` | `beq cr7,…` → `li r3,1` ; `blr` (returns 1 from the enclosing function; it also overwrites the `ld r9,32(r3)` that followed) |

Patch 1 changes only its first word: a non-zero status from the auth request now goes to the success return (`r0 = 0`).
Patch 2 is a separate, untested change at a different place. Its enclosing function is not identified yet, so its effect is unknown.

## Notes
- The patched LV2 file is a build artifact. Don't redistribute it. What's in the repo is the byte spec
  (`lv2_auth_4.93.patch.txt`), the webMAN boot file, and the scripts that apply the 8 bytes to the console's own LV2.
- To apply, follow `README.md` (the deploy steps). The console checks the bytes first, so a wrong build won't be written.
