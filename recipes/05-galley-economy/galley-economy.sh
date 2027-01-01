#!/usr/bin/env bash
# galley-economy.sh — a cost-aware eval harness on boat.dev.
#
# Runs N tiny eval commands with `boat run` (each one: new sandbox -> run ->
# print cost -> delete), checks each output against a known expected answer,
# and prints a final table: total seconds, total dollars, dollars per 1000 runs.
#
# Usage:
#   ./galley-economy.sh            # N = 10 (each of the 10 evals once)
#   ./galley-economy.sh 5          # N = 5 (quick smoke run)
#   ./galley-economy.sh 100        # N = 100
#
# Needs: boat CLI (signed in), jq, bc. N is the first argument.

set -u

N="${1:-10}"

# The eval suite: tiny one-liners with answers known in advance.
# "expected|python command" — the harness checks output == expected.
EVALS=(
  "5050|print(sum(range(101)))"
  "[1, 2, 3]|print(sorted([3,1,2]))"
  "6|print(len('galley'))"
  "1024|print(2**10)"
  "taob|print('boat'[::-1])"
  "42|print(max([14,7,42]))"
  "abbb|print('a' + 3*'b')"
  "14|print(100//7)"
  "False|print(bool(0))"
  "1,2,3|print(','.join(map(str,[1,2,3])))"
)

WORKDIR="$(mktemp -d /tmp/galley.XXXXXX)"
trap 'rm -rf "$WORKDIR" 2>/dev/null || true' EXIT

T_START=$(date +%s)
: > "$WORKDIR/results.tsv"

echo "Galley economy: $N eval run(s), one sandbox each"

for i in $(seq 1 "$N"); do
  # Cycle through the suite so any N is supported.
  idx=$(( (i - 1) % ${#EVALS[@]} ))
  spec="${EVALS[$idx]}"
  expected="${spec%%|*}"
  code="${spec#*|}"

  json=""
  attempt=1
  while [ "$attempt" -le 3 ]; do
    json=$(boat run --json --name "c-galley-$i" --timeout 120 \
          python3 -c "$code" 2>/dev/null)
    if printf '%s\n' "$json" | jq -e 'select(.event=="error" and .code=="rate_limited")' >/dev/null 2>&1; then
      echo "  run $i: rate-limited by boat (12 starts/minute); cooling down 60s, attempt $attempt/3"
      sleep 60
      attempt=$((attempt + 1))
      continue
    fi
    break
  done
  echo "$json" > "$WORKDIR/run_$i.json"

  summary=$(printf '%s\n' "$json" | jq -c 'select(.event=="summary")')
  output=$(printf '%s\n' "$json" | jq -r 'select(.type=="stdout") | .data' | tr -d '\n')
  exit_code=$(printf '%s' "$summary" | jq -r '.exitCode // "none"')
  seconds=$(printf '%s' "$summary" | jq -r '.elapsedSeconds // 0')
  dollars=$(printf '%s' "$summary" | jq -r '.dollars // 0')
  deleted=$(printf '%s' "$summary" | jq -r '.deleted')
  sandbox_id=$(printf '%s' "$summary" | jq -r '.id')

  if [ "$exit_code" = "0" ] && [ "$output" = "$expected" ]; then
    verdict=PASS
  elif [ "$exit_code" = "none" ]; then
    verdict=NO_START
  else
    verdict=FAIL
  fi
  seconds=${seconds:-0}; dollars=${dollars:-0}
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$i" "$verdict" "$seconds" "$dollars" \
    "$output" "$sandbox_id" "$deleted" >> "$WORKDIR/results.tsv"
  echo "  run $i: $verdict (${seconds}s, \$$dollars)"
done

T_ELAPSED=$(( $(date +%s) - T_START ))

# ---- Totals ----
TOTAL_RUN_SEC=0; TOTAL_DOLLARS=0; PASSES=0; DELETED_OK=0
while IFS=$'\t' read -r i verdict secs dollars out id del; do
  TOTAL_RUN_SEC=$((TOTAL_RUN_SEC + secs))
  TOTAL_DOLLARS=$(echo "$TOTAL_DOLLARS + $dollars" | bc)
  [ "$verdict" = "PASS" ] && PASSES=$((PASSES + 1))
  [ "$del" = "true" ] && DELETED_OK=$((DELETED_OK + 1))
done < "$WORKDIR/results.tsv"

DOLLARS_PER_1000=$(echo "scale=6; $TOTAL_DOLLARS * 1000 / $N" | bc)

echo
echo "=== Galley report (N=$N) ==="
echo "Runs:            $N"
echo "Passed:          $PASSES / $N"
echo "Sandboxes auto-deleted: $DELETED_OK / $N"
echo "Total wall-clock:      ${T_ELAPSED}s"
echo "Total sandbox seconds: ${TOTAL_RUN_SEC}s"
echo "Total dollars:         \$$TOTAL_DOLLARS"
echo "Dollars per 1000 runs: \$$DOLLARS_PER_1000"
echo
echo "Per-run log:"
printf '%-5s %-6s %-8s %-10s %-10s %-14s %s\n' "RUN" "RESULT" "SEC" "DOLLARS" "OUTPUT" "SANDBOX_ID" "DELETED"
cat "$WORKDIR/results.tsv" | while IFS=$'\t' read -r i verdict secs dollars out id del; do
  printf '%-5s %-6s %-8s %-10s %-10.10s %-14s %s\n' "$i" "$verdict" "$secs" "\$$dollars" "$out" "$id" "$del"
done
