#!/bin/bash
# Apply / check / revert the LV2 disc-auth patch over webMAN (RAM only). Checks the original bytes first.
# Usage:
#   lv2_auth_apply.sh <ps3-ip> apply     # write the patch (idempotent)
#   lv2_auth_apply.sh <ps3-ip> check     # read-only: show current bytes
#   lv2_auth_apply.sh <ps3-ip> revert    # restore the original bytes
# Exit: 0 ok, 1 PS3 unreachable, 2 unexpected bytes or firmware, 3 write did not verify.
set -u
IP=${1:?usage: $0 <ps3-ip> apply|check|revert}; CMD=${2:-check}
ADDR=2268D0
ORIG=409EFF6C4BFFFF74
PATCHED=4BFFFF784BFFFF74
S="http://$IP/setmem.ps3mapi?proc=2&oper=0&addr=$ADDR&val="
G="http://$IP/getmem.ps3mapi?proc=2&addr=$ADDR&len=8"

page=$(curl -s -m 8 "http://$IP/cpursx.ps3") || { echo "PS3 at $IP not reachable"; exit 1; }
FW=$(echo "$page" | sed 's/<[^>]*>/ /g' | grep -oE "Firmware ?: ?4\.[0-9]+" | grep -oE "4\.[0-9]+" | head -1)
[ "$FW" = "4.93" ] || { echo "unsupported firmware '$FW' (this patch is for 4.93)"; exit 2; }

read_now() {
    # Same parse as scripts/vshmem.py: 16 hex digits followed by "Dump:" in the getmem page.
    curl -s -m 10 "$G" | sed 's/<[^>]*>/ /g' | tr -s ' \n' ' ' | grep -oE "[0-9A-Fa-f]{16} *Dump:" | head -1 | grep -oE "^[0-9A-Fa-f]{16}" | tr 'a-f' 'A-F'
}
cur=$(read_now)
echo "current LV2 bytes at +0x$ADDR: ${cur:-<unreadable>}"
case "$CMD" in
  check) [ "$cur" = "$ORIG" ] && echo "original (unpatched)"; [ "$cur" = "$PATCHED" ] && echo "patched"; exit 0 ;;
  apply)
    [ "$cur" = "$PATCHED" ] && { echo "already applied"; exit 0; }
    [ "$cur" = "$ORIG" ] || { echo "unexpected bytes, not applying"; exit 2; }
    curl -s -m 15 "$S$PATCHED" >/dev/null ;;
  revert)
    [ "$cur" = "$ORIG" ] && { echo "already original"; exit 0; }
    [ "$cur" = "$PATCHED" ] || { echo "unexpected bytes, not reverting"; exit 2; }
    curl -s -m 15 "$S$ORIG" >/dev/null ;;
  *) echo "unknown command $CMD"; exit 2 ;;
esac
after=$(read_now)
want=$PATCHED; [ "$CMD" = revert ] && want=$ORIG
if [ "$after" = "$want" ]; then echo "$CMD ok: now ${after}"; exit 0; fi
echo "verify failed: expected $want, read ${after:-<unreadable>}"; exit 3
