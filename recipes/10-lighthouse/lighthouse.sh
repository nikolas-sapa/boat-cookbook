#!/usr/bin/env sh
# Recipe 10 — Lighthouse: an always-on service that survives stop/resume.
#
# The question every sailor asks: "can I run a bot 24/7 and have it come
# back?" Answer per https://docs.boat.dev/long-running-tasks/always-on-services.md:
# run it as an ENABLED systemd service — enabled services restart by
# themselves when a sandbox resumes, because the unit file lives in /etc,
# which the stop snapshot preserves.
#
# create -> install lighthouse.py as an enabled systemd service -> verify it
# logs -> stop -> resume -> verify it came back BY ITSELF and kept logging
# (the log shows a gap, then lines again, no human touch) -> delete.
#
# Run as: sh lighthouse.sh
# Uses only the boat CLI + python3 (to parse --json output).
# Safe to re-run: the sandbox name is unique per run, and it always deletes.
set -eu

NAME="e-10-lighthouse-$$"
HERE=$(cd "$(dirname "$0")" && pwd)
PROOF="$HERE/proof"
mkdir -p "$PROOF"

say() { printf '\n== %s\n' "$1"; }
now() { date -u '+%Y-%m-%dT%H:%M:%SZ'; }

# Run a command in the sandbox and print only its stdout.
exq() {
  boat exec "$ID" -- bash -c "$1" \
    | python3 -c 'import json,sys; print(json.load(sys.stdin)["stdout"], end="")'
}

say "0. Weather check: does this sandbox have systemd at all?"
ID=$(boat new --name "$NAME" --ttl 1800 --json \
      --file /home/user/lighthouse/lighthouse.py="$HERE/lighthouse.py" \
      --file /home/user/lighthouse/drifter.py="$HERE/drifter.py" \
  | python3 -c 'import json,sys
for line in sys.stdin:
    e = json.loads(line)
    if e.get("event") == "created":
        print(e["id"]); break')
echo "sandbox: $ID  (created $(now))"
echo "$ID" > "$PROOF/last-sandbox-id.txt"

exq 'command -v systemctl && systemctl --version | head -1' \
  || { echo "no systemctl here — the lighthouse cannot be lit on this image"; exit 1; }

say "1. Light the lighthouse: install the service unit under /etc and enable it"
exq 'sudo tee /etc/systemd/system/lighthouse.service >/dev/null <<'"'"'UNIT'"'"'
[Unit]
Description=Lighthouse beacon (writes a timestamp line to light.log every 10s)
After=network.target

[Service]
User=user
WorkingDirectory=/home/user/lighthouse
ExecStart=/usr/bin/python3 /home/user/lighthouse/lighthouse.py
Restart=always

[Install]
WantedBy=multi-user.target
UNIT
sudo systemctl daemon-reload
sudo systemctl enable --now lighthouse'

# For a real 24/7 bot you would also turn off auto-stop (docs recipe).
# This demo stops on purpose, so it is only shown, not needed here:
boat extend "$ID" --no-auto-stop --json >/dev/null && echo "auto-stop disabled (boat extend --no-auto-stop)"

say "1b. Launch the DRIFTER by hand (nohup, no systemd) — the control experiment"
exq 'nohup /usr/bin/python3 /home/user/lighthouse/drifter.py >/dev/null 2>&1 &
echo "drifter pid: $!"'
sleep 1
exq 'pgrep -f drifter.py && echo "drifter is running"'

say "2. Prove it is logging (wait 35 s, then read the beacon log + service state)"
sleep 35
exq 'systemctl is-active lighthouse
systemctl show lighthouse -p MainPID,ActiveEnterTimestamp,ExecMainStartTimestamp,NRestarts --value
echo "--- beacon log ---"
tail -5 /home/user/lighthouse/light.log
echo "--- journal ---"
journalctl -u lighthouse --no-pager | tail -3' | tee "$PROOF/log-before-stop.txt"
LINES_BEFORE=$(exq 'wc -l < /home/user/lighthouse/light.log' | tr -d '[:space:]')
echo "lines on the log before the stop: $LINES_BEFORE"
echo "$LINES_BEFORE" > "$PROOF/lines-before.txt"

say "3. Douse the lights: stop the sandbox (this snapshots /etc and /home too)"
T0=$(date +%s); echo "stop requested $(now)"
boat stop "$ID" --json >/dev/null
while true; do
  ST=$(boat info "$ID" --json 2>/dev/null \
       | python3 -c 'import json,sys; print(json.load(sys.stdin)["sandbox"]["state"])' 2>/dev/null || echo "?")
  [ "$ST" = "stopped" ] && break
  sleep 3
done
T1=$(date +%s)
echo "sandbox is stopped after $((T1-T0)) s (state: $ST)"
boat usage "$ID" --json | tee "$PROOF/usage-stopped.json"

say "4. Relight: resume — nobody logs in, nobody starts anything"
T2=$(date +%s); echo "resume requested $(now)"
boat resume "$ID" --json >/dev/null
# Poll until the sandbox serves commands again, then until the beacon has
# written its FIRST new line: that timestamp is the service's own restart time.
READY=""
while true; do
  ST=$(boat info "$ID" --json 2>/dev/null \
       | python3 -c 'import json,sys; print(json.load(sys.stdin)["sandbox"]["state"])' 2>/dev/null || echo "?")
  if [ "$ST" = "ready" ] || [ "$ST" = "running" ] || [ "$ST" = "idle" ]; then
    [ -z "$READY" ] && { READY=$(date +%s); echo "sandbox state '$ST' after $((READY-T2)) s"; }
    if [ "$(exq 'wc -l < /home/user/lighthouse/light.log' 2>/dev/null | tr -d '[:space:]' || echo 0)" -gt "$LINES_BEFORE" ]; then
      break
    fi
  fi
  sleep 2
done
T3=$(date +%s)
echo "first beacon line after resume: +$((T3-T2)) s after the resume request"

say "5. The proof: service state and the log across the gap"
sleep 12   # let the resumed machine settle before reading it
exq 'systemctl is-active lighthouse
systemctl show lighthouse -p MainPID,ActiveEnterTimestamp,ExecMainStartTimestamp,NRestarts --value
echo "--- full beacon log (the LIGHTHOUSE, systemd service) ---"
cat /home/user/lighthouse/light.log
echo "--- full drifter log (hand-launched) ---"
cat /home/user/lighthouse/drifter.log 2>/dev/null || echo "(drifter log gone or never written)"
echo "--- drifter process ---"
pgrep -f drifter.py && echo "drifter ALIVE" || echo "drifter GONE"
echo "--- journal since resume ---"
journalctl -u lighthouse --no-pager | tail -6' | tee "$PROOF/log-after-resume.txt"

say "6. Bring the proof ashore (boat files get)"
boat files get "$ID" /home/user/lighthouse/light.log "$PROOF/light.log"
ls -l "$PROOF/light.log" 2>/dev/null || true

say "7. Scuttle: delete the sandbox"
boat delete "$ID" --yes >/dev/null
echo "deleted $ID at $(now)"

say "8. Final meter reading (works after deletion)"
boat usage "$ID" --json || true
