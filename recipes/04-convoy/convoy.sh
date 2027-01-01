#!/usr/bin/env bash
# convoy.sh — sail 3 agent sandboxes in parallel, one fleet command.
#
# Usage:
#   ./convoy.sh                 # parallel run: 3 sandboxes at once
#   ./convoy.sh --sequential    # baseline: same 3 jobs, one after another
#
# Each job: create a sandbox, send it a small prompt with the mistral
# provider, capture the reply, measure seconds and cost, delete the sandbox.
# Prints a fleet table at the end and the wall-clock total.
#
# Works on macOS's default bash 3.2. Needs: boat CLI (signed in), jq.

set -u

PROMPT_1="Write one haiku about the sea. Output only the haiku, nothing else."
PROMPT_2="Compute all prime numbers under 100. Output them on one line, comma-separated, nothing else."
PROMPT_3="List 3 uses for a rope on a sailing ship. One short line each, nothing else."

MODE="parallel"
[ "${1:-}" = "--sequential" ] && MODE="sequential"

WORKDIR="$(mktemp -d /tmp/convoy.XXXXXX)"
trap 'rm -rf "$WORKDIR" 2>/dev/null || true' EXIT

# Extract the sandbox id from `boat new --json` output (first line: event=created).
new_sandbox() { # $1 = name -> echoes sandbox id
  boat new --name "$1" --ttl 1800 --json 2>/dev/null \
    | jq -r 'select(.event=="created") | .id' | head -n1
}

# Send one prompt and echo the reply text. Streams JSONL; the reply is the
# concatenation of every text_delta event's data.text.
send_prompt() { # $1 = sandbox id, $2 = prompt -> echoes reply
  boat prompt "$1" --provider mistral --new "$2" 2>/dev/null \
    | jq -r 'select(.event=="text_delta") | .data.text' \
    | tr -d '\n'
}

# Measure one sandbox's cost and seconds, then delete it.
sink_sandbox() { # $1 = sandbox id
  boat usage "$1" --json 2>/dev/null \
    | jq -r '"\(.seconds) \(.dollars)"' > "$WORKDIR/usage_$1.txt"
  boat delete "$1" --yes >/dev/null 2>&1
}

# One full job: create -> prompt -> usage -> delete. $1=slot, $2=name, $3=prompt
run_job() { # $1 = slot number, $2 = name, $3 = prompt
  local slot="$1" name="$2" prompt="$3" id reply t0 t1
  t0=$(date +%s)
  id=$(new_sandbox "$name")
  if [ -z "$id" ]; then
    printf 'JOB\t%s\t-\tFAILED to create sandbox\n' "$slot" >> "$WORKDIR/results.tsv"
    return 1
  fi
  reply=$(send_prompt "$id" "$prompt")
  t1=$(date +%s)
  sink_sandbox "$id"
  printf '%s\t%s\t%s\t%s\t%s\n' "$slot" "$name" "$((t1 - t0))" "$id" "$reply" \
    >> "$WORKDIR/results.tsv"
}

echo "Fleet order: 3 jobs, mode=$MODE"
START=$(date +%s)
: > "$WORKDIR/results.tsv"

if [ "$MODE" = "parallel" ]; then
  # All three jobs launch at once; the shell waits for the whole convoy.
  run_job 1 c-convoy-1 "$PROMPT_1" &
  run_job 2 c-convoy-2 "$PROMPT_2" &
  run_job 3 c-convoy-3 "$PROMPT_3" &
  wait
else
  run_job 1 c-convoy-1 "$PROMPT_1"
  run_job 2 c-convoy-2 "$PROMPT_2"
  run_job 3 c-convoy-3 "$PROMPT_3"
fi

ELAPSED=$(( $(date +%s) - START ))

# Totals from the per-job usage files (sandbox seconds and dollars).
TOTAL_SEC=0; TOTAL_DOLLARS=0
for u in "$WORKDIR"/usage_bx_*.txt; do
  [ -f "$u" ] || continue
  TOTAL_SEC=$((TOTAL_SEC + $(cut -d' ' -f1 "$u")))
  TOTAL_DOLLARS=$(echo "$TOTAL_DOLLARS + $(cut -d' ' -f2 "$u")" | bc)
done

echo
echo "Fleet report (mode=$MODE, wall-clock ${ELAPSED}s)"
printf '%-5s %-12s %-8s %-14s %s\n' "JOB" "NAME" "JOB_SEC" "SANDBOX_ID" "REPLY"
while IFS=$'\t' read -r slot name jobsec id reply; do
  printf '%-5s %-12s %-8s %-14s %.80s\n' "$slot" "$name" "$jobsec" "$id" "$reply"
done < "$WORKDIR/results.tsv"

echo
if [ "$MODE" = "parallel" ]; then
  echo "Parallel wall-clock: ${ELAPSED}s"
else
  echo "Sequential wall-clock: ${ELAPSED}s (compare with the parallel run)"
fi
echo "Sandbox machine time: ${TOTAL_SEC}s across 3 sandboxes, cost \$${TOTAL_DOLLARS}"
