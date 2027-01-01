# 04 — Convoy: 3 agent sandboxes sailing in parallel

> Fan out three sandboxes at once, give each a different small task, collect the
> replies, print a fleet table, and sink them all. Wall-clock: **24 s parallel
> vs 67 s sequential** — a 2.8× speedup, measured live.

## Ingredients

- A [boat.dev](https://boat.dev) account, signed in — `boat status` says `"signedIn": true`
- The boat CLI: `boat --version`
- `jq` and `bc` (macOS: `brew install jq bc`; the script also runs on macOS's default bash 3.2)
- Provider access to `mistral` (Mistral Vibe) on your account

## Prep time (measured)

| Phase | Parallel | Sequential |
|---|---|---|
| 3 sandboxes created | ~2 s (all at once) | ~2 s each, 3× |
| 3 prompts answered | ~15–24 s | ~18–25 s each, 3× |
| **Total wall-clock** | **24 s** | **67 s** |

Same three jobs, same prompts, same provider — the only difference is whether
the jobs sail together or in single file.

## Cost per serving (measured via `boat usage`)

- Parallel run: 54 sandbox-seconds across 3 `default` (4 vCPU / 8 GB) sandboxes = **$0.00054**
- Sequential run: 62 sandbox-seconds across 3 sandboxes = **$0.00062**
- Boat bills by the second, and three short-lived sandboxes in parallel cost
  barely more than one long-lived one.

## Steps

The whole convoy is one script. [`convoy.sh`](convoy.sh) does create → prompt →
measure → delete for all three jobs; run it with no arguments for the parallel
mode, or with `--sequential` to get the baseline you compare against.

```console
$ chmod +x convoy.sh
$ ./convoy.sh
Fleet order: 3 jobs, mode=parallel

Fleet report (mode=parallel, wall-clock 24s)
JOB   NAME         JOB_SEC  SANDBOX_ID     REPLY
1     c-convoy-1   16       bx_qhd5bve5    Salt wind on my face —waves fold into white horses,the horizon hums.
3     c-convoy-3   17       bx_dme5694k    - Hoisting and lowering sails via halyards and sheets.- Securing the vessel to a
2     c-convoy-2   24       bx_ab2t3z4t    2,3,5,7,11,13,17,19,23,29,31,37,41,43,47,53,59,61,67,71,73,79,83,89,97

Parallel wall-clock: 24s
Sandbox machine time: 54s across 3 sandboxes, cost $.00054
```

Every job ran a *different* prompt: slot 1 wrote a haiku about the sea, slot 2
computed the primes under 100 (all 25 of them, correct), slot 3 listed 3 uses
for a rope on a ship.

Now the baseline — the same three jobs, one after another:

```console
$ ./convoy.sh --sequential
Fleet order: 3 jobs, mode=sequential

Fleet report (mode=sequential, wall-clock 67s)
JOB   NAME         JOB_SEC  SANDBOX_ID     REPLY
1     c-convoy-1   18       bx_yx37m7vm    Salt wind on my face —waves fold into silver light,the horizon hums.
2     c-convoy-2   22       bx_jrvur4zj    2,3,5,7,11,13,17,19,23,29,31,37,41,43,47,53,59,61,67,71,73,79,83,89,97
3     c-convoy-3   25       bx_qpb9myhw    - Hoisting and adjusting sails via halyards and sheets.- Mooring the ship to a d

Sequential wall-clock: 67s (compare with the parallel run)
Sandbox machine time: 62s across 3 sandboxes, cost $.00062
```

**24 s vs 67 s.** The three boots (~2 s each) overlap in parallel mode, and the
three model answers stream at the same time instead of queueing. The gain grows
with fleet size: the prompt time per job dominates, so N jobs in parallel take
about as long as the *slowest* job, not the sum of all of them.

### How it works, line by line

1. **Create** — `boat new --name c-convoy-N --ttl 1800 --json` emits one JSONL
   event per state change; the script takes the sandbox id from the
   `event: "created"` line with `jq -r 'select(.event=="created") | .id'`.
   The three creates run as background shell jobs, so the fleet is up in one
   boot time, not three.
2. **Prompt** — `boat prompt <id> --provider mistral --new '<text>'` starts a
   fresh conversation and *blocks until the answer is done*, streaming JSONL
   events. The reply text is the concatenation of every `text_delta` event's
   `.data.text` — no polling needed.
3. **Measure** — `boat usage <id> --json` returns `{"seconds": .., "dollars": ..}`
   for that sandbox since creation.
4. **Delete** — `boat delete <id> --yes` sinks it; the disk and the bill go
   with it.

### Watch out for

- **12 starts per minute.** Boat rate-limits sandbox *starts*, not runtime. A
  convoy of 3 is fine; if you scale this to a bigger fleet, pace the creates or
  you will hit a 429. (Recipe 05's harness handles this with a retry.)
- **Bigger fleets, same pattern.** `boat new --count N` creates up to 1000
  sandboxes in one call if you outgrow the shell-`&` loop.
- **Name your fleet.** The `c-convoy-*` names make `boat list` easy to read —
  and `boat delete --label key=value` can sink a whole labeled fleet at once.

## Leftovers (cleanup)

The script deletes each sandbox as soon as its own job finishes, so a finished
run leaves nothing behind. Verify, and sink anything that somehow made it to a
lifeboat:

```console
$ boat list --all --json | jq -r '.sandboxes[] | select(.name | startswith("c-convoy")) | "\(.id) \(.name) \(.state)"'
$ boat delete <id> --yes          # only if anything is still listed
```

After the two runs above, `boat list --all` shows zero `c-convoy` sandboxes —
checked, all six (3 parallel + 3 sequential) were deleted by the script.
