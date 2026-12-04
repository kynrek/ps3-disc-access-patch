#!/usr/bin/env python3
"""Make the LV2 patches (firmware 4.93 CEX, Evilnat Cobra 8.5) from a decrypted LV2 ELF.

Usage:  make_patch.py <lv2_kernel.self.elf> <out.elf>

The input must be the decrypted LV2 ELF of the firmware the console runs (see REPRODUCE.md).
Every patch in PATCHES is checked first: the script refuses to write anything unless each
original byte string matches. Then it writes a copy with only the listed bytes changed.
Only Python 3 standard library is needed. No Sony code is included.

Patches (same list as lv2_auth_4.93.patch.txt):
  1. 0x2268D0  disc auth (syscall 864, case 0x5004): skip a failed auth result.
  2. 0x2C1C48  beq cr7 -> li r3,1 ; blr  (return 1 immediately from the enclosing function).
"""
import hashlib
import struct
import sys

LV2_BASE = 0x8000000000000000        # PPC64 virtual address of the LV2 ELF
ELF_OFFSET_OF_BASE = 0x10000         # file offset of the first LOAD segment (VA LV2_BASE)

# (name, VA offset from LV2_BASE, original bytes, patched bytes)
PATCHES = [
    ('disc-auth skip',
     0x2268D0,
     bytes.fromhex('409EFF6C4BFFFF74'),   # bne cr7,0x22683c ; b 0x226848
     bytes.fromhex('4BFFFF784BFFFF74')),  # b 0x226848      ; b 0x226848 (second word unchanged)
    ('beq -> li r3,1 ; blr',
     0x2C1C48,
     bytes.fromhex('419EFFE8E9230020'),   # beq cr7,... ; ld r9,32(r3)
     bytes.fromhex('386000014E800020')),  # li r3,1 (addi r3,r0,1) ; blr
]


def file_offset(va_offset):
    # va_offset is measured from LV2_BASE, so the file offset is just a shift.
    return va_offset + ELF_OFFSET_OF_BASE


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    src, dst = sys.argv[1], sys.argv[2]
    raw = open(src, 'rb').read()
    data = bytearray(raw)
    if data[:4] != b'\x7fELF' or struct.unpack('>H', data[0x12:0x14])[0] != 21:
        sys.exit('not a big-endian PPC64 ELF')

    # Check every patch before writing anything.
    todo = []
    for name, off, orig, patched in PATCHES:
        o = file_offset(off)
        cur = bytes(data[o:o + len(orig)])
        if cur == patched:
            print('%-22s VA %#x: already patched, skipping' % (name, LV2_BASE + off))
            continue
        if cur != orig:
            sys.exit('%s: original bytes differ at VA %#x: got %s, expected %s (wrong firmware build?)'
                     % (name, LV2_BASE + off, cur.hex().upper(), orig.hex().upper()))
        todo.append((name, off, o, orig, patched))

    for name, off, o, orig, patched in todo:
        data[o:o + len(patched)] = patched
        print('%-22s VA %#x (file offset %#x)' % (name, LV2_BASE + off, o))
        print('    original: %s' % orig.hex().upper())
        print('    patched:  %s' % patched.hex().upper())

    if not todo:
        sys.exit('input already has all patch bytes; nothing to do')

    open(dst, 'wb').write(bytes(data))
    sha = lambda b: hashlib.sha256(b).hexdigest()
    changed = sum(1 for a, b in zip(raw, data) if a != b)
    print('input  sha256: %s' % sha(raw))
    print('output sha256: %s' % sha(bytes(data)))
    print('bytes changed in file: %d (of %d)' % (changed, len(data)))


if __name__ == '__main__':
    main()
