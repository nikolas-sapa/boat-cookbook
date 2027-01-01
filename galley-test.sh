#!/usr/bin/env bash
# galley-test.sh — smoke-test runner for the Ship's Cookbook.
#
# Recipe 01 runs a real (tiny, < $0.0001) sandbox check via demo.py.
# Every other recipe is live-only by design (real sites, real prompts, real
# eval runs), so it is reported as skipped here rather than burned on every
# invocation. Run those scripts by hand when you want fresh numbers.
#
# Usage: ./galley-test.sh
set -u
cd "$(dirname "$0")"

pass=0; fail=0; skipped=0

line() { printf '%-28s %s\n' "$1" "$2"; }

# --- 01-first-catch: the one sandbox-backed smoke test ----------------------
if command -v boat >/dev/null 2>&1; then
  if python3 recipes/01-first-catch/demo.py > /tmp/galley-test-01.log 2>&1; then
    line "01-first-catch" "PASS (sandbox booted, commands run, demo cleaned up)"
    pass=$((pass + 1))
  else
    line "01-first-catch" "FAIL (see /tmp/galley-test-01.log)"
    tail -5 /tmp/galley-test-01.log
    fail=$((fail + 1))
  fi
else
  line "01-first-catch" "SKIP (boat CLI not on PATH — install: curl -fsSL https://boat.dev/install | sh)"
  skipped=$((skipped + 1))
fi

# --- 02-05: live-only, do not burn budget -----------------------------------
for r in 02-crows-nest 03-preview-deck 04-convoy 05-galley-economy; do
  if [ -d "recipes/$r" ]; then
    line "$r" "skipped (needs live run)"
    skipped=$((skipped + 1))
  else
    line "$r" "FAIL (directory missing)"
    fail=$((fail + 1))
  fi
done

# --- 06+: live-tested recipes; the smoke run only spends money on 01 --------
for r in recipes/0[6-9]-* recipes/1[0-9]-*; do
  [ -d "$r" ] || continue
  line "$(basename "$r")" "skipped (needs live run)"
done

echo
echo "galley-test: $pass passed, $fail failed, $skipped skipped"
[ "$fail" -eq 0 ]
