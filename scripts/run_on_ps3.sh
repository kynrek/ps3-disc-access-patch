#!/bin/bash
# Launch PS3LOAD if the console is on the XMB, then send kernel_patch.self.
# Usage: scripts/run_on_ps3.sh [self-file] [ip]
# Env: PS3LOAD_APP (default PS3LOAD01), PS3DEV (default /home/kynrek/ps3dev)
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
SELF=${1:-$ROOT/kernel_patch.self}
IP=${2:-192.168.1.239}
APP=${PS3LOAD_APP:-PS3LOAD01}
PS3LOAD_BIN=${PS3DEV:-/home/kynrek/ps3dev}/bin/ps3load

if [ ! -f "$SELF" ]; then
    echo "missing $SELF — run: make && make self"
    exit 1
fi
if [ ! -x "$PS3LOAD_BIN" ]; then
    echo "missing ps3load at $PS3LOAD_BIN"
    exit 1
fi

echo "[$(date +%T)] checking webMAN on $IP"
STATUS=$(curl -sS --max-time 8 "http://$IP/cpursx.ps3" || true)
if ! nc -z -w1 "$IP" 4299 2>/dev/null; then
    if [[ "$STATUS" != *"(XMB)"* ]]; then
        echo "PS3LOAD is not listening on $IP:4299, and the console is not on the XMB."
        echo "Open PS3LOAD on the console (Game → ps3load) and rerun."
        exit 1
    fi
    echo "[$(date +%T)] starting $APP via webMAN"
    curl -sS --max-time 10 -o /dev/null "http://$IP/play.ps3?$APP"
    for t in $(seq 1 25); do
        if nc -z -w1 "$IP" 4299 2>/dev/null; then
            echo "[$(date +%T)] PS3LOAD open after ${t}s"
            break
        fi
        sleep 1
    done
    if ! nc -z -w1 "$IP" 4299 2>/dev/null; then
        echo "PS3LOAD never opened port 4299"
        exit 1
    fi
    sleep 2
else
    echo "[$(date +%T)] PS3LOAD already listening"
fi

echo "[$(date +%T)] sending $(basename "$SELF") ($(stat -c %s "$SELF") bytes)"
PS3LOAD=tcp:$IP "$PS3LOAD_BIN" "$SELF"
echo "[$(date +%T)] ps3load exit=$?"
sleep 1
echo "PS3LOAD port now: $(nc -z -w2 "$IP" 4299 && echo open || echo closed)"
echo "FTP: $(nc -z -w2 "$IP" 21 && echo up || echo down)"
curl -sS --max-time 8 -I "ftp://$IP/dev_hdd0/tmp/ps3load.self" || echo "(no /dev_hdd0/tmp/ps3load.self)"
