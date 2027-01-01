# 05 — Galley Economy: a cost-aware eval harness

> Run N tiny evals where every single one gets a fresh sandbox — and know the
> exact dollar bill to the fifth decimal. Measured live with N=5:
> **$0.00015 total, $0.03 per 1000 runs, 5/5 correct.**

## Ingredients

- A [boat.dev](https://boat.dev) account, signed in — `boat status`
- The boat CLI: `boat --version`
- `jq` and `bc` (macOS: `brew install jq bc`; runs on macOS's default bash 3.2)
- Nothing else — the evals are stock `python3` one-liners in the sandbox image

## Prep time (measured)

- One eval run (new sandbox → command → output → cost → sandbox deleted): **2–5 s**
- N=5 harness run: **24 s wall-clock**, 20 sandbox-seconds
- Each run is fully serialized: one sandbox at a time, no rate-limit risk

## Cost per serving (measured)

Live N=5 run, each row is the exact `dollars` figure boat reported for that sandbox:

| Run | Result | Seconds | Dollars | Output | Sandbox |
|---|---|---|---|---|---|
| 1 | PASS | 2 | $0.00001 | `5050` | bx_ggajeqp3 |
| 2 | PASS | 4 | $0.00003 | `[1, 2, 3]` | bx_bv9v3w34 |
| 3 | PASS | 5 | $0.00004 | `6` | bx_d67tupzg |
| 4 | PASS | 5 | $0.00004 | `1024` | bx_t96cnfgt |
| 5 | PASS | 4 | $0.00003 | `taob` | bx_me67zyy6 |

- **Total: 24 s wall-clock, 20 sandbox-seconds, $0.00015**
- **$0.030 per 1000 runs** (linear: cost × 1000 / N)
- N is configurable (`./galley-economy.sh 100`); the per-1000 figure is the
  number to quote when pricing an eval suite.

## Steps

[`galley-economy.sh`](galley-economy.sh) runs N evals with `boat run` — the
command that spawns a fresh sandbox, runs one command, prints the output plus
the exact cost, and deletes the sandbox. Each eval is a Python one-liner with
an answer known in advance; the harness compares the sandbox's stdout to the
expected value and marks PASS/FAIL.

```console
$ chmod +x galley-economy.sh
$ ./galley-economy.sh 5
Galley economy: 5 eval run(s), one sandbox each
  run 1: PASS (2s, $0.00001)
  run 2: PASS (4s, $0.00003)
  run 3: PASS (5s, $0.00004)
  run 4: PASS (5s, $0.00004)
  run 5: PASS (4s, $0.00003)

=== Galley report (N=5) ===
Runs:            5
Passed:          5 / 5
Sandboxes auto-deleted: 5 / 5
Total wall-clock:      24s
Total sandbox seconds: 20s
Total dollars:         $.00015
Dollars per 1000 runs: $.030000

Per-run log:
RUN   RESULT SEC      DOLLARS    OUTPUT     SANDBOX_ID     DELETED
1     PASS   2        $0.00001   5050       bx_ggajeqp3    true
2     PASS   4        $0.00003   [1, 2, 3]  bx_bv9v3w34    true
3     PASS   5        $0.00004   6          bx_d67tupzg    true
4     PASS   5        $0.00004   1024       bx_t96cnfgt    true
5     PASS   4        $0.00003   taob       bx_me67zyy6    true
```

(The first argument is N; with no argument the harness runs all 10 evals in
the suite — N=10 is also the honest cold run, since 10 < the 12-starts-per-minute
limit. The suite: sum, sort, len, power, string reverse, max, string build,
floor division, boolean cast, join.)

### How it works, line by line

1. **One command, one sandbox, one bill.** `boat run --json --name c-galley-N
   --timeout 120 python3 -c '<code>'` does the whole cycle. The JSONL stream
   ends with a `summary` line that carries everything the harness needs:

   ```json
   {"deleted":true,"dollars":0.00003,"elapsedSeconds":4,"event":"summary",
    "exitCode":0,"id":"bx_bv9v3w34","sandboxType":"default"}
   ```

   `dollars` is what boat *actually charged* — not an estimate from a price
   table. The harness reads it with `jq -c 'select(.event=="summary")'` and the
   stdout with `select(.type=="stdout") | .data`.
2. **Grading.** Stdout is compared to the expected answer; `exitCode` must be 0
   and the output must match, or the run is FAIL. Verdicts: PASS, FAIL
   (wrong output or nonzero exit), NO_START (boat never gave the run a sandbox).
3. **The rate limit is part of the recipe.** Boat allows **12 sandbox starts
   per minute**. During development, runs after a busy minute came back as:

   ```json
   {"code":"rate_limited","event":"error","status":429,
    "error":"All 12 starts included in the last minute are used..."}
   ```

   The harness detects `code=="rate_limited"`, cools down 60 s, and retries
   (up to 3 attempts). If you run big N and want it fast instead of patient,
   pace the starts yourself — a `sleep 5` between runs keeps you under the cap.
4. **Scaling math.** Cost is linear: N=10 costs twice N=5. At $0.03 per 1000
   runs, a 1000-case eval suite is about $0.03 — roughly 67 minutes of compute
   at ~4 s/run, though the 12-starts/minute cap stretches a serialized
   1000-run suite to ~85 minutes — or parallelize it with a fleet from [recipe 04](../04-convoy/),
   pacing 12 starts per minute.

### Watch out for

- **12 starts/minute cap** — the harness detects `code=="rate_limited"` in the
  raw JSON, cools down 60 s, and retries; without it you get runs with no
  `summary` line at all (this bit me: three of five runs came back with no
  summary until the raw JSON was inspected and the 429 found).
- **Trust the JSON, not just the exit code** — during one harness run we saw a
  429 arrive with no `summary` line, which a naive parser reports as a blank
  result. A later controlled test (15 back-to-back `boat run --json` calls
  against the rate limit) showed the current CLI exiting **1** with a clear
  `{"code":"rate_limited"}` error, so the exit code is now trustworthy — but
  defensive parsing of the JSON events is still the robust pattern, and the
  docs (CI guide) make the exit-code contract explicit enough that the earlier
  behavior was worth flagging rather than assuming.
- **`--timeout 120`** stops a hung command at 120 s with exit code 124, so one
  bad eval can't burn an open-ended bill.

## Leftovers

`boat run` deletes the sandbox by itself — the `DELETED` column shows `true`
for every row, 5/5. There is nothing to clean up after a normal run. A run
interrupted mid-flight (`--keep` was used, or the process was killed before the
summary line) can leave a `c-galley-*` sandbox behind:

```console
$ boat list --all --json | jq -r '.sandboxes[] | select(.name | startswith("c-galley")) | "\(.id) \(.name) \(.state)"'
$ boat delete <id> --yes          # only if anything is still listed
```

After the live run above: checked, zero `c-galley` sandboxes remain.
