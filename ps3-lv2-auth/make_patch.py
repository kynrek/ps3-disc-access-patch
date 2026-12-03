#!/usr/bin/env python3
"""Make the LV2 disc-auth patch (firmware 4.93 CEX, Evilnat Cobra 8.5) from a decrypted LV2 ELF.

Usage:  make_patch.py <lv2_kernel.self.elf> <out.elf>

The input must be the decrypted LV2 ELF of the firmware the console runs (see REPRODUCE.md).
The script checks the original bytes first and refuses to write if they differ, then writes a
copy with exactly the 8 bytes listed in lv2_auth_4.93.patch.txt changed. No Sony code is included.
Only Python 3 standard library is needed.
"""
import hashlib
import struct
import sys

LV2_BASE = 0x8000000000000000        # PPC64 virtual address of the LV2 ELF
ELF_OFFSET_OF_BASE = 0x10000         # file offset of the first LOAD segment (VA LV2_BASE)
VA = 0x80000000002268D0              # the patched location (function VA)
ORIG = bytes.fromhex('409EFF6C4BFFFF74')    # bne cr7,0x22683c ; b 0x226848
PATCHED = bytes.fromhex('4BFFFF784BFFFF74') # b 0x226848      ; b 0x226848 (second word unchanged)


def file_offset(va):
    return va - LV2_BASE + ELF_OFFSET_OF_BASE


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    src, dst = sys.argv[1], sys.argv[2]
    data = bytearray(open(src, 'rb').read())
    if data[:4] != b'\x7fELF' or struct.unpack('>H', data[0x12:0x14])[0] != 21:
        sys.exit('not a big-endian PPC64 ELF')
    o = file_offset(VA)
    cur = bytes(data[o:o + 8])
    if cur == PATCHED:
        sys.exit('input already has the patch bytes; nothing to do')
    if cur != ORIG:
        sys.exit('original bytes differ at VA %#x: got %s, expected %s (wrong firmware build?)'
                 % (VA, cur.hex().upper(), ORIG.hex().upper()))
    data[o:o + 8] = PATCHED
    open(dst, 'wb').write(data)
    sha = lambda b: hashlib.sha256(b).hexdigest()
    print('patched VA %#x (file offset %#x)' % (VA, o))
    print('original bytes: %s' % ORIG.hex().upper())
    print('patched bytes:  %s' % PATCHED.hex().upper())
    print('input  sha256: %s' % sha(open(src, 'rb').read()))
    print('output sha256: %s' % sha(bytes(data)))
    changed = sum(1 for a, b in zip(open(src, 'rb').read(), data) if a != b)
    print('bytes changed in file: %d (of %d)' % (changed, len(data)))


if __name__ == '__main__':
    main()
