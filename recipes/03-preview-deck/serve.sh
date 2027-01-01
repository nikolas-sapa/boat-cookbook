#!/usr/bin/env bash
# serve.sh -- put a static site on a public HTTPS URL from a boat.dev sandbox.
#
# Creates a sandbox with the site file on it, serves it with
# python3 -m http.server, exposes the port with `boat host`, then proves the
# public URL serves the page with curl (token-gated URL, cookie variant,
# --public URL). Prints measured time and cost.
#
# Usage:  ./serve.sh [--keep]
set -euo pipefail
cd "$(dirname "$0")"

PORT=8000
T0=$(date +%s)
KEEP=0
[ "${1:-}" = "--keep" ] && KEEP=1

echo "==> 1. Creating sandbox with the site file on it..."
CREATE_JSON=$(boat new --name b-preview-deck --ttl 1800 --json \
  --file /home/user/site/index.html=index.html)
ID=$(echo "$CREATE_JSON" | grep '"event":"created"' | head -1 \
  | python3 -c 'import json,sys; print(json.load(sys.stdin)["id"])')
echo "    sandbox id: $ID"

echo "==> 2. Serving on port $PORT..."
boat exec "$ID" --detach --cwd site python3 -m http.server "$PORT"
sleep 1

echo "==> 3. Exposing port $PORT on a public HTTPS URL..."
HOST_JSON=$(boat host "$ID" "$PORT" --json)
echo "$HOST_JSON"
PUBLIC_URL=$(echo "$HOST_JSON" | python3 -c 'import json,sys; print(json.load(sys.stdin)["url"])')
TOKEN=$(echo "$HOST_JSON" | python3 -c 'import json,re,sys; m=re.search(r"_token=([0-9a-f]+)", json.load(sys.stdin)["url"]); print(m.group(1) if m else "")')
echo "    token (extracted from the URL): $TOKEN"

echo "==> 4. Proving the URL serves the page (curl) ..."
echo "--- a) token-gated URL, browser-style: first visit stores the auth cookie..."
JAR=$(mktemp)
curl -sS -o /dev/null -c "$JAR" -w 'first visit: HTTP %{http_code} (302 = token gate, sets cookie)\n' "$PUBLIC_URL"
echo "--- b) same URL with the stored cookie, following redirects"
curl -sSL -b "$JAR" -o /dev/null -w 'with cookie: HTTP %{http_code} in %{time_total}s\n' "$PUBLIC_URL"
echo "--- c) body through the token-gated URL (page title)"
curl -sSL -b "$JAR" "$PUBLIC_URL" | grep -o '<title>[^<]*</title>' || echo "(title not served - edge still flapping; retry)"
echo "--- d) what a WRONG token gets you"
curl -sS -o /dev/null -w 'HTTP %{http_code}\n' -H 'Cookie: _token=deadbeef' "${PUBLIC_URL%%\?*}"
echo "==> 5. Public (tokenless) variant for comparison..."
PUB_JSON=$(boat host "$ID" "$PORT" --public --json)
echo "$PUB_JSON"
PUB_URL=$(echo "$PUB_JSON" | python3 -c 'import json,sys; print(json.load(sys.stdin)["url"])')
echo "--- f) --public URL, no token anywhere"
curl -sS -o /dev/null -w 'HTTP %{http_code} in %{time_total}s\n' "$PUB_URL"
curl -sS "$PUB_URL" | grep -o '<title>[^<]*</title>'

echo "==> 6. Screenshotting the public URL from inside the sandbox..."
boat exec "$ID" --timeout 570 -- bash -c '
  set -e
  python3 -m venv /home/user/venv
  /home/user/venv/bin/pip install --quiet playwright
  /home/user/venv/bin/python -m playwright install chromium --with-deps >/tmp/pw-install.log 2>&1
'
boat files put "$ID" shot_url.py /home/user/shot_url.py
boat exec "$ID" --timeout 120 /home/user/venv/bin/python3 /home/user/shot_url.py "$PUB_URL"
mkdir -p shots
boat files get "$ID" /home/user/preview-deck.png shots/preview-deck.png
echo "    shots/preview-deck.png: $(stat -f%z shots/preview-deck.png) bytes"

echo "==> 7. Measuring cost..."
boat usage "$ID" --json

T1=$(date +%s)
echo "==> total wall time (local): $((T1 - T0)) s"
echo "==> URLs (live until the sandbox is deleted):"
echo "    token-gated: $PUBLIC_URL"
echo "    public:      $PUB_URL"

if [ "$KEEP" = "1" ]; then
  echo "==> kept sandbox $ID (--keep). Delete it with: boat delete --yes $ID"
else
  echo "==> 8. Deleting sandbox..."
  boat delete --yes "$ID" --json
  echo "    deleted."
fi
