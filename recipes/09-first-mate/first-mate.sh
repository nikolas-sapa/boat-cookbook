#!/usr/bin/env bash
# first-mate.sh — the repo -> test -> artifacts pipeline, without CI.
#
# Spawns a fresh sandbox, pushes a local project into it, runs pytest there,
# downloads the JUnit report it generates, verifies it on your machine, prints
# the exact cost, and deletes the sandbox.
#
# Usage:
#   ./first-mate.sh [project-dir] [run-name]
#   ./first-mate.sh demo-app first-mate        # default
#
# Requirements: boat CLI signed in, jq, python3. Runs on macOS bash 3.2.
set -euo pipefail

PROJECT_DIR="${1:-demo-app}"
RUN_NAME="${2:-first-mate}"
NOW="$(date +%s)"

step() { printf '\n== %s ==\n' "$1"; }
secs() { echo "$(( $(date +%s) - $NOW ))s"; }

step "1/6 Fresh sandbox"
T0=$(date +%s)
boat new --name "$RUN_NAME-$NOW" --ttl 1800 --json > /tmp/first-mate-new.json
# shellcheck disable=SC2034
ID="$(jq -r 'select(.event=="created") | .id' /tmp/first-mate-new.json | head -1)"
[ -n "$ID" ] || { echo "no sandbox id in boat new output"; exit 1; }
BOOT=$(( $(date +%s) - T0 ))
echo "sandbox: $ID (boot ${BOOT}s)"
trap 'boat delete "$ID" --yes >/dev/null 2>&1 || true' EXIT

step "2/6 Push $PROJECT_DIR into the sandbox"
T1=$(date +%s)
boat push "$ID" "$PROJECT_DIR" --json
PUSH=$(( $(date +%s) - T1 ))

step "3/6 Run pytest in the sandbox (venv + JUnit report)"
T2=$(date +%s)
boat exec "$ID" --timeout 240 -- bash -lc \
  "cd ~/'$(basename "$PROJECT_DIR")' && python3 -m venv .venv && .venv/bin/pip install -q pytest && .venv/bin/python -m pytest -q --junitxml=report.xml"
PYTEST=$(( $(date +%s) - T2 ))

step "4/6 Download the report artifact"
T3=$(date +%s)
boat files get "$ID" "/home/user/$(basename "$PROJECT_DIR")/report.xml" ./report.xml
GET=$(( $(date +%s) - T3 ))

step "5/6 Verify the artifact locally"
python3 - "$PROJECT_DIR" <<'PY'
import sys, xml.etree.ElementTree as ET
s = ET.parse("report.xml").getroot().find("testsuite")
tests, fails, errors = s.get("tests"), s.get("failures"), s.get("errors")
print(f"suite: {s.get('name')}  tests={tests} failures={fails} errors={errors} time={s.get('time')}s")
for tc in s:
    print(f"  {tc.get('classname')}::{tc.get('name')} -> {'PASS' if len(tc) == 0 else 'FAIL'}")
if fails != "0" or errors != "0":
    sys.exit(1)
PY
echo "artifact verified on this machine: $(grep -o '<testcase' report.xml | wc -l | tr -d ' ') test cases in report.xml"

step "6/6 The bill, then the docks"
boat usage "$ID" --json | tee /tmp/first-mate-usage.json
DOLLARS="$(jq -r '.dollars' /tmp/first-mate-usage.json)"
SSECS="$(jq -r '.seconds' /tmp/first-mate-usage.json)"

boat delete "$ID" --yes >/dev/null
trap - EXIT

echo
echo "=== First mate report ==="
echo "Project:            $PROJECT_DIR"
echo "Sandbox:            $ID (deleted)"
echo "Boot:               ${BOOT}s   push: ${PUSH}s   pytest: ${PYTEST}s   artifact download: ${GET}s"
echo "Wall-clock total:   $(secs)"
echo "Sandbox seconds:    $SSECS"
printf 'Dollars:            $%.5f\n' "$DOLLARS"
