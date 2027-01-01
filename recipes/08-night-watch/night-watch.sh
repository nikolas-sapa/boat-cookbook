#!/usr/bin/env sh
# Recipe 08 — Night Watch: drive the sandbox's desktop (GUI) from outside.
#
# Flow: create sandbox -> screenshot the desktop -> open a terminal IN the GUI
# with xdotool (ctrl+alt+t) -> type a command into the GUI terminal -> screenshot
# the proof -> download the PNGs -> delete the sandbox.
#
# The desktop is a real X session (Xorg :0) with xdotool and scrot preinstalled,
# and `boat exec` runs with DISPLAY=:0, so everything below runs headless from
# your own machine - no viewer needed.
#
# Run as: sh night-watch.sh
set -eu

NAME="08-night-watch-$$"
DIR="$(mktemp -d)"
mkdir -p "$DIR"

say() { printf '\n== %s\n' "$1"; }

say "1. Cast off"
ID=$(boat new --name "$NAME" --ttl 1800 --json \
  | python3 -c 'import json,sys
for line in sys.stdin:
    e = json.loads(line)
    if e.get("event") == "ready":
        print(e["id"]); break')
echo "sandbox: $ID"
trap 'boat delete "$ID" --yes >/dev/null 2>&1 || true' EXIT

say "2. Screenshot the desktop as it boots (in-VM scrot, DISPLAY=:0)"
boat exec "$ID" -- 'export DISPLAY=:0; mkdir -p ~/proof && sleep 2 && scrot ~/proof/1-desktop.png'

say "3. Open a terminal window in the GUI (ctrl+alt+t), polling until it exists.
    GOTCHA: on a fresh sandbox the desktop session is still coming up - the
    keypress races the session. Retry until a '~' window is visible (max 30 s)."
boat exec "$ID" -- 'export DISPLAY=:0
WID=""
i=0
while [ -z "$WID" ] && [ "$i" -lt 15 ]; do
  xdotool key --clearmodifiers ctrl+alt+t 2>/dev/null || true
  sleep 2
  WID=$(xdotool search --onlyvisible --name "^~$" 2>/dev/null | head -1)
  i=$((i + 1))
done
echo "${WID:-NONE}"' | python3 -c 'import json,sys; wid=json.load(sys.stdin)["stdout"].strip(); print("terminal window id:", wid or "NONE"); exit(0 if wid and wid != "NONE" else 1)'

say "4. Type a command INTO the GUI terminal and screenshot the result"
boat exec "$ID" -- 'export DISPLAY=:0
WID=$(xdotool search --onlyvisible --name "^~$" | head -1)
xdotool windowactivate --sync "$WID"
xdotool type --delay 60 "echo The night watch is on duty on \$(hostname) && uptime && echo NIGHT-WATCH-ON-DECK"
xdotool key Return
sleep 1
scrot ~/proof/2-night-watch.png'

say "5. Bring the proof home and verify it is a real PNG"
boat files get "$ID" /home/user/proof/1-desktop.png "$DIR/1-desktop.png" >/dev/null
boat files get "$ID" /home/user/proof/2-night-watch.png "$DIR/2-night-watch.png" >/dev/null
file "$DIR"/*.png

say "6. Meter reading"
boat usage "$ID" --json | python3 -c 'import json,sys; d=json.load(sys.stdin); print("cost so far: $" + str(d["dollars"]) + " for " + str(d["seconds"]) + "s")'

say "Done. Proof PNGs are in $DIR (the trap deletes the sandbox now)"
