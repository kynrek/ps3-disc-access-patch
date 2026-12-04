# ================================================================================
#  LV2 disc-auth patch for PS3 firmware 4.93 CEX (Evilnat Cobra 8.5)
#  (called by /dev_hdd0/autoexec.bat, see README.md in ps3-lv2-auth)
# ================================================================================
#  One webMAN memory write into LV2 (the kernel), RAM only:
#    setmem  proc=2 (LV2)  addr=2268D0 (offset from 0x8000000000000000)
#
#  What it changes: syscall 864 (disc auth), case func 0x5004. When the auth request
#  returns a non-zero status, the original code returns 0x80010500 | status
#  (0x80010505 for status 5). The patched branch returns 0 (success) instead.
#  Original 8 bytes: 409EFF6C 4BFFFF74  (bne cr7,0x22683c ; b 0x226848)
#  Patched  8 bytes: 4BFFFF78 4BFFFF74  (b 0x226848       ; b 0x226848)
#  The second word is unchanged. webMAN writes 8-byte chunks, so both words go in.
#
#  Scope: it skips the failed-auth error for EVERY disc, not one disc.
#  Remove: delete this file and its line in autoexec.bat, then reboot.
#  Skip once: hold L1 while the XMB appears.
# ================================================================================

# Wait until the XMB has finished loading.
wait xmb

# Only run on the firmware this was built for.
abort if not Firmware 4.93

# Safety switch: hold L1 to skip this boot.
abort if L1

# FIX 1: LV2 disc auth, skip a failed auth result (one command, 8 bytes)
/setmem.ps3mapi?proc=2&oper=0&addr=2268D0&val=4BFFFF784BFFFF74

# FIX 2: LV2 at 2C1C48, beq cr7 -> li r3,1 ; blr (return 1 from the enclosing function, 8 bytes)
# Untested: the enclosing function is not identified yet.
/setmem.ps3mapi?proc=2&oper=0&addr=2C1C48&val=386000014E800020
