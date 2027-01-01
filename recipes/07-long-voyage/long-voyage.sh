#!/usr/bin/env sh
# Recipe 07 — Long Voyage: the full persistence lifecycle of a boat.dev sandbox.
#
# create (with a data file) -> stop (verify state + meter frozen) -> resume
# (verify the file survived) -> fork (verify fork has the file, mutate it,
# prove the original unaffected) -> snapshot save -> delete everything.
#
# Run as: sh long-voyage.sh
# Uses only the boat CLI. Safe to re-run: names are unique per run.
set -eu

NAME="e-07-long-voyage-$$"

say() { printf '\n== %s\n' "$1"; }

say "1. Cast off: create a sandbox with a data file on it"
ID=$(boat new --name "$NAME" --ttl 1800 --json \
  | python3 -c 'import json,sys
for line in sys.stdin:
    e = json.loads(line)
    if e.get("event") == "created":
        print(e["id"]); break')
echo "sandbox: $ID"

boat exec "$ID" -- bash -c 'mkdir -p /home/user/voyage
echo "logbook entry 1: set sail from Rhodes" > /home/user/voyage/logbook.txt
cat /home/user/voyage/logbook.txt' \
  | python3 -c 'import json,sys; print(json.load(sys.stdin)["stdout"], end="")'

say "2. Meter check while RUNNING (baseline)"
boat usage "$ID" --json

say "3. Stop it (this also snapshots the disk for resume/fork)"
boat stop "$ID" --json >/dev/null
sleep 20   # let the stop finish

say "4. Meter check while STOPPED — wait 30 s, compare"
boat usage "$ID" --json > /tmp/usage_stopped_before.json
cat /tmp/usage_stopped_before.json
sleep 30
boat usage "$ID" --json
echo "(dollars and seconds must be identical across the 30 s gap)"

say "5. Resume — the file must have survived"
boat resume "$ID" --json >/dev/null
sleep 8
boat exec "$ID" -- bash -c 'cat /home/user/voyage/logbook.txt' \
  | python3 -c 'import json,sys; print(json.load(sys.stdin)["stdout"], end="")'

say "6. Fork it — the fork gets a copy of the file"
FORK=$(boat fork "$ID" --json \
  | python3 -c 'import json,sys; print(json.load(sys.stdin)["id"])')
echo "fork: $FORK"
while [ "$(boat info "$FORK" --json | python3 -c 'import json,sys; print(json.load(sys.stdin)["sandbox"]["state"])')" != "idle" ]; do
  sleep 10
done
boat exec "$FORK" -- bash -c 'cat /home/user/voyage/logbook.txt' \
  | python3 -c 'import json,sys; print(json.load(sys.stdin)["stdout"], end="")'

say "7. Independence: change the file on the FORK only"
boat exec "$FORK" -- bash -c 'echo "fork-only entry: mutinied" >> /home/user/voyage/logbook.txt
cat /home/user/voyage/logbook.txt' \
  | python3 -c 'import json,sys; print(json.load(sys.stdin)["stdout"], end="")'
echo "--- original still:"
boat exec "$ID" -- bash -c 'cat /home/user/voyage/logbook.txt' \
  | python3 -c 'import json,sys; print(json.load(sys.stdin)["stdout"], end="")'

say "8. Save a named snapshot (requires the \$100+/mo plan)"
boat snapshot "$ID" e-07-voyage-log --json || true

say "9. Abandon ship: delete everything"
boat delete "$FORK" --yes
boat delete "$ID" --yes

say "Done. Final cost of the original sandbox:"
boat usage "$ID" --json || echo "(sandbox gone — meter stopped)"
