#!/usr/bin/env bash
# Run a PS3 ELF/SELF in RPCS3 (Linux), capture screenshots and logs.
# Port of run_in_rpcs3.ps1.
#
# Usage: bash scripts/run_in_rpcs3.sh [-e <elf>] [-s <seconds>] [-t <shot times>]
#   -e  SELF/ELF to run                (default: ../kernel_patch.self)
#   -s  max run time in seconds        (default: 90)
#   -t  screenshot times, e.g. 10,25,45 (default: 10,25,45)
#
# Environment:
#   RPCS3_BIN   rpcs3 executable or AppImage   (default: rpcs3 from PATH, else
#               ~/Emulators/RPCS3/rpcs3*.AppImage, else flatpak net.rpcs3.RPCS3)
#   RPCS3_HOME  RPCS3 data dir with dev_hdd0/ and log/  (default: the first of
#               ~/.config/rpcs3, flatpak's ~/.var/app/net.rpcs3.RPCS3/config/rpcs3,
#               or the folder holding RPCS3_BIN)
#   RUNS_DIR    output root                    (default: ~/Emulators/runs)
# On a headless box wrap it: xvfb-run -a -s "-screen 0 1280x720x24" bash scripts/run_in_rpcs3.sh
# Screenshots need xdotool + ImageMagick (`import`) and an X11 session; without
# them the run still works and only the screenshots are skipped.
set -u
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
elf="$here/../kernel_patch.self"; seconds=90; shots="10,25,45"
while getopts "e:s:t:h" o; do
  case $o in
    e) elf=$OPTARG ;; s) seconds=$OPTARG ;; t) shots=$OPTARG ;;
    *) sed -n 2,19p "$0"; exit 1 ;;
  esac
done
[ -f "$elf" ] || { echo "ERROR: $elf not found (run 'make self' first)"; exit 1; }

# --- find RPCS3 ---
launch=()
if [ -n "${RPCS3_BIN:-}" ]; then launch=("$RPCS3_BIN")
elif command -v rpcs3 >/dev/null; then launch=(rpcs3)
else
  app=$(ls "$HOME"/Emulators/RPCS3/rpcs3*.AppImage 2>/dev/null | head -1)
  if [ -n "$app" ]; then launch=("$app")
  elif command -v flatpak >/dev/null && flatpak info net.rpcs3.RPCS3 >/dev/null 2>&1; then
    launch=(flatpak run net.rpcs3.RPCS3)
  else echo "ERROR: RPCS3 not found. Set RPCS3_BIN."; exit 1; fi
fi
if [ -z "${RPCS3_HOME:-}" ]; then
  for d in "$HOME/.config/rpcs3" "$HOME/.var/app/net.rpcs3.RPCS3/config/rpcs3" \
           "$(dirname "${RPCS3_BIN:-/nonexistent/x}")"; do
    [ -d "$d/dev_hdd0" ] && { RPCS3_HOME=$d; break; }
  done
fi
[ -d "${RPCS3_HOME:-}" ] || { echo "ERROR: RPCS3 data dir not found. Set RPCS3_HOME."; exit 1; }
hdd0=$RPCS3_HOME/dev_hdd0

run=${RUNS_DIR:-$HOME/Emulators/runs}/$(date +%Y%m%d-%H%M%S)
mkdir -p "$run"
bin=$run/$(basename "$elf")
cp "$elf" "$bin"
rm -f "$hdd0/tmp/ps3ripper_boot.txt"
rm -rf "$hdd0/PS3RIPPER"

can_shot=0
command -v xdotool >/dev/null && command -v import >/dev/null && [ -n "${DISPLAY:-}" ] && can_shot=1

save_shot() {  # pid path
  local win
  # AppImages re-exec, so the pid may not own the window: fall back to the whole screen.
  win=$(xdotool search --pid "$1" 2>/dev/null | tail -1)
  [ -n "$win" ] || win=root
  import -window "$win" "$2" 2>/dev/null && echo "  screenshot: $2" || echo "  (capture failed for $2)"
}

echo "[$(date +%T)] starting RPCS3 with $bin (max ${seconds}s)"
"${launch[@]}" --no-gui "$bin" >"$run/rpcs3_stdout.log" 2>&1 &
pid=$!
t0=$SECONDS
IFS=', ;' read -r -a times <<<"$(echo "$shots" | tr ',; ' '\n' | grep -E '^[0-9]+$' | sort -n | tr '\n' ' ')"
if [ "$can_shot" = 1 ]; then
  for s in "${times[@]}"; do
    while [ $((SECONDS - t0)) -lt "$s" ] && kill -0 $pid 2>/dev/null; do sleep 0.25; done
    kill -0 $pid 2>/dev/null || break
    save_shot $pid "$run/$(printf 'shot_%03ds.png' "$s")"
  done
else
  echo "  (xdotool/import/DISPLAY missing: skipping screenshots)"
fi
while kill -0 $pid 2>/dev/null && [ $((SECONDS - t0)) -lt "$seconds" ]; do sleep 0.25; done
if kill -0 $pid 2>/dev/null; then
  echo "[$(date +%T)] still running after ${seconds}s; stopping RPCS3"
  kill $pid 2>/dev/null; sleep 5; kill -9 $pid 2>/dev/null
  exited=timeout
else
  exited="exited by itself after $((SECONDS - t0))s"
fi
wait $pid 2>/dev/null
sleep 1

# Linux RPCS3 writes logs to ~/.cache/rpcs3 (flatpak: ~/.var/app/net.rpcs3.RPCS3/cache/rpcs3).
log=$RPCS3_HOME/log
for d in "$HOME/.cache/rpcs3" "$HOME/.var/app/net.rpcs3.RPCS3/cache/rpcs3" "$RPCS3_HOME/logs" "$RPCS3_HOME/log"; do
  [ -f "$d/RPCS3.log" ] && { log=$d; break; }
done
cp "$log/TTY.log"   "$run/tty.log"        2>/dev/null
cp "$log/RPCS3.log" "$run/rpcs3_full.log" 2>/dev/null
grep -E '^\S*[EF] |·E |·F |·U |Unimplemented|Stopped|Exit|sys_process_exit' "$run/rpcs3_full.log" \
  >"$run/rpcs3_errors.log" 2>/dev/null
cp "$hdd0/tmp/ps3ripper_boot.txt"   "$run/boot.txt"   2>/dev/null
cp "$hdd0/PS3RIPPER/ripper.log"     "$run/ripper.log" 2>/dev/null

show() {  # title file lines
  echo "===== $1"
  if [ -f "$2" ]; then tail -n "$3" "$2"; else echo "(none)"; fi
}
echo "===== RPCS3: $exited"
show "boot checkpoints:" "$run/boot.txt" 1000
show "TTY (program stdout):" "$run/tty.log" 60
show "ripper.log:" "$run/ripper.log" 40
show "RPCS3 errors/warnings (last 40):" "$run/rpcs3_errors.log" 40
echo "===== run folder: $run"
