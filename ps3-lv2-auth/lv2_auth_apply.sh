#!/bin/bash
# Apply / check / revert the LV2 patches over webMAN (RAM only). Checks the original bytes first.
# Patches match PATCHES in make_patch.py and lv2_auth_4.93.patch.txt.
# Usage:
#   lv2_auth_apply.sh <ps3-ip> apply     # write all patches (idempotent)
#   lv2_auth_apply.sh <ps3-ip> check     # read-only: show current bytes
#   lv2_auth_apply.sh <ps3-ip> revert    # restore the original bytes
# Exit: 0 ok, 1 PS3 unreachable, 2 unexpected bytes or firmware, 3 write did not verify.
set -u
IP=${1:?usage: $0 <ps3-ip> apply|check|revert}; CMD=${2:-check}

# Parallel arrays: address (offset from LV2 base), original bytes, patched bytes.
ADDRS=(2268D0 2C1C48)
ORIGS=(409EFF6C4BFFFF74 419EFFE8E9230020)
PATCHEDS=(4BFFFF784BFFFF74 386000014E800020)

curl_ok() { curl -s -m 8 "http://$IP/cpursx.ps3"; }
page=$(curl_ok) || { echo "PS3 at $IP not reachable"; exit 1; }
FW=$(echo "$page" | sed 's/<[^>]*>/ /g' | grep -oE "Firmware ?: ?4\.[0-9]+" | grep -oE "4\.[0-9]+" | head -1)
[ "$FW" = "4.93" ] || { echo "unsupported firmware '$FW' (these patches are for 4.93)"; exit 2; }

read_at() {
    # Same parse as scripts/vshmem.py: 16 hex digits followed by "Dump:" in the getmem page.
    curl -s -m 10 "http://$IP/getmem.ps3mapi?proc=2&addr=$1&len=8" | sed 's/<[^>]*>/ /g' | tr -s ' \n' ' ' \
        | grep -oE "[0-9A-Fa-f]{16} *Dump:" | head -1 | grep -oE "^[0-9A-Fa-f]{16}" | tr 'a-f' 'A-F'
}
write_at() {
    curl -s -m 15 "http://$IP/setmem.ps3mapi?proc=2&oper=0&addr=$1&val=$2" >/dev/null
}

# Read every patch site and check it before writing anything.
CUR=()
for i in "${!ADDRS[@]}"; do
    CUR[$i]=$(read_at "${ADDRS[$i]}")
    echo "LV2 +0x${ADDRS[$i]}: ${CUR[$i]:-<unreadable>}"
done

# State per site: orig, patched, or other.
state() {  # $1 = index
    if   [ "${CUR[$1]}" = "${ORIGS[$1]}" ];   then echo orig
    elif [ "${CUR[$1]}" = "${PATCHEDS[$1]}" ]; then echo patched
    else echo other; fi
}

case "$CMD" in
  check)
    for i in "${!ADDRS[@]}"; do echo "+0x${ADDRS[$i]}: $(state $i)"; done
    exit 0 ;;
  apply)
    for i in "${!ADDRS[@]}"; do
        [ "$(state $i)" = other ] && { echo "unexpected bytes at +0x${ADDRS[$i]}, not applying anything"; exit 2; }
    done
    for i in "${!ADDRS[@]}"; do
        [ "$(state $i)" = orig ] && write_at "${ADDRS[$i]}" "${PATCHEDS[$i]}"
    done
    want=patched ;;
  revert)
    for i in "${!ADDRS[@]}"; do
        [ "$(state $i)" = other ] && { echo "unexpected bytes at +0x${ADDRS[$i]}, not reverting anything"; exit 2; }
    done
    for i in "${!ADDRS[@]}"; do
        [ "$(state $i)" = patched ] && write_at "${ADDRS[$i]}" "${ORIGS[$i]}"
    done
    want=orig ;;
  *) echo "unknown command $CMD"; exit 2 ;;
esac

# Verify every site after the writes.
rc=0
for i in "${!ADDRS[@]}"; do
    CUR[$i]=$(read_at "${ADDRS[$i]}")
    if [ "$want" = patched ]; then exp=${PATCHEDS[$i]}; else exp=${ORIGS[$i]}; fi
    if [ "${CUR[$i]}" = "$exp" ]; then echo "$CMD ok: +0x${ADDRS[$i]} now ${CUR[$i]}"
    else echo "verify failed: +0x${ADDRS[$i]} expected $exp, read ${CUR[$i]:-<unreadable>}"; rc=3; fi
done
exit $rc
