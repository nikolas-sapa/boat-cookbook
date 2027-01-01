#!/usr/bin/env bash
# shoot.sh -- screenshot any website from a boat.dev sandbox, end to end.
#
# Creates a sandbox, installs Playwright + Chromium inside it, screenshots
# three well-known sites, downloads the PNGs to ./shots/, verifies they are
# non-empty, prints measured time and cost, then deletes the sandbox.
#
# Usage:  ./shoot.sh [--keep]
#   --keep  leave the sandbox running (deletion is then up to you)
set -euo pipefail
cd "$(dirname "$0")"

T0=$(date +%s)
KEEP=0
[ "${1:-}" = "--keep" ] && KEEP=1

echo "==> 1. Creating sandbox (b-crows-nest, ttl 1800)..."
CREATE_JSON=$(boat new --name b-crows-nest --ttl 1800 --json)
ID=$(echo "$CREATE_JSON" | grep '"event":"created"' | head -1 \
  | python3 -c 'import json,sys; print(json.load(sys.stdin)["id"])')
echo "    sandbox id: $ID"

echo "==> 2. Installing Playwright + Chromium (this is the slow part)..."
boat exec "$ID" --timeout 570 -- bash -c '
  set -e
  python3 -m venv /home/user/venv
  /home/user/venv/bin/pip install --quiet playwright
  /home/user/venv/bin/python -m playwright install chromium --with-deps >/tmp/pw-install.log 2>&1
  /home/user/venv/bin/python -c "from playwright.sync_api import sync_playwright" && echo "    playwright OK"
'

echo "==> 3. Taking screenshots..."
boat files put "$ID" shot.py /home/user/shot.py
boat exec "$ID" --timeout 120 /home/user/venv/bin/python3 /home/user/shot.py

echo "==> 4. Downloading PNGs..."
mkdir -p shots
for f in example wikipedia gnu; do
  boat files get "$ID" "/home/user/shots/$f.png" "shots/$f.png"
done

echo "==> 5. Verifying PNGs are non-empty..."
for f in shots/*.png; do
  SIZE=$(stat -f%z "$f")
  [ "$SIZE" -gt 0 ] || { echo "FAIL: $f is empty"; exit 1; }
  echo "    $f: $SIZE bytes, magic=$(head -c 4 "$f")"
done

echo "==> 6. Measuring cost..."
boat usage "$ID" --json

T1=$(date +%s)
echo "==> total wall time (local): $((T1 - T0)) s"

if [ "$KEEP" = "1" ]; then
  echo "==> kept sandbox $ID (--keep). Delete it with: boat delete --yes $ID"
else
  echo "==> 7. Deleting sandbox..."
  boat delete --yes "$ID" --json
  echo "    deleted."
fi
