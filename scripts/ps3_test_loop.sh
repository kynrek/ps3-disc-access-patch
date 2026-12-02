#!/bin/bash
# Hardware test loop: only launch when webMAN shows (XMB).
# Usage: scripts/ps3_test_loop.sh [ip] [timeout-seconds]
# Default IP is 192.168.1.239.
TARGET_IP=${1:-192.168.1.239}
TIMEOUT=${2:-240}
ROOT=$(cd "$(dirname "$0")/.." && pwd)
SELF=${SELF:-$ROOT/kernel_patch.self}
APP=${PS3LOAD_APP:-PS3LOAD01}

echo "[LOOP] Starting automated test cycle on $TARGET_IP"

echo "[LOOP] Checking safety gate..."
STATUS=$(curl -s --max-time 8 "http://$TARGET_IP/cpursx.ps3")
if [[ ! "$STATUS" == *"(XMB)"* ]]; then
    echo "[LOOP] Error: Console is not in XMB state. Aborting."
    exit 1
fi

if [ -f "$SELF" ]; then
    echo "[LOOP] SELF present: $SELF ($(stat -c %s "$SELF") bytes)"
else
    echo "[LOOP] Warning: $SELF not found (run make && make self)"
fi

echo "[LOOP] Launching $APP via webMAN..."
curl -s --max-time 10 "http://$TARGET_IP/play.ps3?$APP" > /dev/null

echo "[LOOP] Waiting for PS3LOAD port 4299..."
SECONDS=0
while [ $SECONDS -lt "$TIMEOUT" ]; do
    if nc -z -w1 "$TARGET_IP" 4299 2>/dev/null; then
        echo "[LOOP] PS3LOAD is listening."
        if [ -f "$SELF" ]; then
            echo "[LOOP] Sending $(basename "$SELF")"
            PS3LOAD=tcp:$TARGET_IP ${PS3DEV:-/home/kynrek/ps3dev}/bin/ps3load "$SELF"
        fi
        break
    fi
    sleep 2
done

echo "[LOOP] Resetting to XMB..."
curl -s --max-time 10 "http://$TARGET_IP/xmb.ps3\$exit" > /dev/null || true

echo "[LOOP] Cycle complete."
