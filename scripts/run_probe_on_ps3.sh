#!/bin/bash
# Wait for PS3LOAD on any of the PS3 addresses, send the SELF, then collect
# whatever the console left on FTP (boot file and ripper.log if present).
# Usage: scripts/run_probe_on_ps3.sh [self-file] [wait-seconds]
ROOT=$(cd "$(dirname "$0")/.." && pwd)
SELF=${1:-$ROOT/kernel_patch.self}
WAIT=${2:-900}
IPS="192.168.1.241 192.168.1.239 192.168.1.100"
PS3LOAD_BIN=${PS3DEV:-/home/kynrek/ps3dev}/bin/ps3load
OUT=/tmp/ps3run
mkdir -p "$OUT"; rm -f "$OUT"/*

if [ ! -f "$SELF" ]; then
    echo "missing $SELF — run: make && make self"
    exit 1
fi

echo "[$(date +%T)] waiting up to ${WAIT}s for PS3LOAD (port 4299) on: $IPS"
PS3=""
for ((t = 0; t < WAIT; t += 3)); do
    for ip in $IPS; do
        if nc -z -w1 "$ip" 4299 2>/dev/null; then PS3=$ip; break 2; fi
    done
    sleep 2
done
[ -z "$PS3" ] && { echo "PS3LOAD never appeared"; exit 1; }

echo "[$(date +%T)] PS3LOAD found on $PS3; starting UDP listener"
(timeout 120 nc -klu 5555 > "$OUT/udp.log" 2>&1 &)
sleep 2   # let PS3LOAD finish its own start-up
echo "[$(date +%T)] sending $(basename "$SELF") ($(stat -c %s "$SELF") bytes)"
PS3LOAD=tcp:$PS3 "$PS3LOAD_BIN" "$SELF" 2>&1 | tail -2

sleep 50
echo "===== [$(date +%T)] UDP log ($(wc -l < "$OUT/udp.log") lines):"
cat "$OUT/udp.log"
echo "===== boot checkpoints:"
curl -sS --max-time 15 "ftp://$PS3/dev_hdd0/tmp/ps3ripper_boot.txt" || echo "(none)"
echo "===== /dev_hdd0/PS3RIPPER:"
curl -sS --max-time 15 "ftp://$PS3/dev_hdd0/PS3RIPPER/" || echo "(missing)"
echo "===== ripper.log:"
curl -sS --max-time 15 "ftp://$PS3/dev_hdd0/PS3RIPPER/ripper.log" || echo "(none)"
echo "===== PS3LOAD port now: $(nc -z -w2 "$PS3" 4299 && echo open || echo closed); FTP: $(nc -z -w2 "$PS3" 21 && echo up || echo down)"
echo "===== /dev_hdd0/tmp/ps3load.self:"
curl -sS --max-time 8 -I "ftp://$PS3/dev_hdd0/tmp/ps3load.self" || echo "(none)"
