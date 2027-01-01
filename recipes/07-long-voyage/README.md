# ⚓ Recipe 07 — Long Voyage

> The ship can lie at anchor. Everything stays aboard, and the harbour master
> charges nothing for the berth. This recipe sails one sandbox through its whole
> persistence lifecycle — **create → stop → resume → fork → snapshot → delete**
> — and proves the single most important cost fact about boat.dev:
> **a stopped sandbox is free.**

`boat.dev` bills a sandbox by the second while it runs. The trap most sailors
fall into is leaving the engine on overnight between work sessions. You don't
have to: `boat stop` snapshots the disk and the sandbox keeps its data, so you
can stop between voyages and resume exactly where you were — at zero cost
while stopped.

## Ingredients

- A [boat.dev](https://boat.dev) account with the CLI signed in — check with `boat status` (expect `"loginState": "active"`)
- The `boat` CLI on your `PATH`: `curl -fsSL https://boat.dev/install | sh`
- `python3` on your `PATH` (the recipe script uses it only to pick the sandbox id out of `--json` output) and a POSIX `sh`
- A plan that allows sandbox starts — the Standard plan includes 60 starts per hour (check `boat limits`)

## Prep time

Measured live on this machine, Standard plan, `default` machine (4 vCPU / 8 GB), 2027-01-01, from `boat` JSON timestamps:

| Moment | Measured |
|---|---|
| Create → ready (`boat new`) | **≈ 6 s** (created `07:41:17.457Z` → meter starts `07:41:23.963Z`) |
| Stop → snapshot complete (`boat stop`) | **12.8 s** (requested `07:41:53.004Z` → `stoppedAt 07:42:05.790Z`) |
| Resume → ready (`boat resume`) | **≤ 8 s** (resume accepted; sandbox served commands after an 8 s wait) |
| Fork → ready (`boat fork`) | **≈ 15–20 s** (first poll 8 s in showed `starting`, next poll 10 s later showed `idle`) |
| Whole recipe, wall clock | **75 s** (`sh long-voyage.sh`) — of which 50 s is deliberate meter-watching |

## Cost per serving

All measured with `boat usage <ID> --json` on a real run:

| State | Measured rate | Evidence |
|---|---|---|
| **Running**, default machine (x1 rate) | **$0.036 / hour** (`$0.00001`/s, `secondsPerDollar: 100000`) | `$0.00003 → $0.00024` over the 21 running seconds after resume, to the final reading |
| **Stopped** | **$0.00 / hour** | 30-second window while stopped: `$0.00003 → $0.00003`, `seconds: 3 → 3`, `"running": false` |
| **"Hibernated"** | n/a — there is no separate hibernate state | `boat stop` *is* the hibernation: $0/hour, data kept 14 days (per `boat stop --help`) |
| Small machine, running (half rate, per `boat new --help`; documented, not measured) | $0.018 / hour | `--type small (2 vCPU, 4GB, half rate)` |

Cost of the whole recipe run: the original sandbox was billed **24 seconds = $0.00024** (`boat usage` after deletion), the fork lived ~25 s before deletion ≈ $0.00025 computed from its lifetime. **Total: under $0.001.**

The long-voyage lesson in one line: park the ship between voyages. A sandbox
stopped 23 hours a day costs **1/24th** of one left running — and the data is
still aboard when you return.

## Steps

Run the whole voyage with one command:

```sh
sh long-voyage.sh
```

Or walk through it step by step below. Every output was captured from the real
end-to-end run of `long-voyage.sh` quoted in full at the bottom.

**1. Cast off — create a sandbox with a data file on it:**

```sh
boat new --name e-07-long-voyage --ttl 1800 --json
# -> {"event":"created","id":"bx_zjnmxx2v",...} {"event":"state","state":"ready",...}

boat exec <ID> -- bash -c 'mkdir -p /home/user/voyage && \
  echo "logbook entry 1: set sail from Rhodes" > /home/user/voyage/logbook.txt && \
  cat /home/user/voyage/logbook.txt'
# -> logbook entry 1: set sail from Rhodes
```

**2. Read the meter while running (baseline):**

```sh
boat usage <ID> --json
```

```json
{"billingMultiplier":1,"dollars":0.00002,"running":true,"sandboxId":"bx_zjnmxx2v","sandboxType":"default","seconds":2,"secondsPerDollar":100000,"since":"2027-01-01T08:31:31.312Z","until":"2027-01-01T08:31:34.704Z"}
```

**3. Stop the ship — `stop` also snapshots the disk, that's what resume and
fork will later sail from:**

```sh
boat stop <ID> --json
# -> {"status":"stopping","operation":{"id":"stop_...","status":"pending"},...}
```

Wait for the state to become `stopped` (`boat info <ID> --json` → `sandbox.state`).

**4. Prove you are not billed while stopped — read the meter, wait 30 s, read
again:**

```sh
boat usage <ID> --json   # before
sleep 30
boat usage <ID> --json   # after
```

```json
{"billingMultiplier":1,"dollars":0.00003,"running":false,"sandboxId":"bx_zjnmxx2v","sandboxType":"default","seconds":3,"secondsPerDollar":100000,"since":"2027-01-01T08:31:31.312Z","until":"2027-01-01T08:31:55.096Z"}
{"billingMultiplier":1,"dollars":0.00003,"running":false,"sandboxId":"bx_zjnmxx2v","sandboxType":"default","seconds":3,"secondsPerDollar":100000,"since":"2027-01-01T08:31:31.312Z","until":"2027-01-01T08:32:25.380Z"}
```

The clock (`until`) moved 30 seconds; **`dollars` and `seconds` did not move at
all.** Stopped sandboxes are free.

**5. Resume — the file must have survived the stop:**

```sh
boat resume <ID> --json
# -> {"event":"accepted","status":"running"} {"event":"state","state":"ready",...}

boat exec <ID> -- bash -c 'cat /home/user/voyage/logbook.txt'
# -> logbook entry 1: set sail from Rhodes
```

**6. Fork it — the fork starts from the latest snapshot and gets its own copy
of the file:**

```sh
boat fork <ID> --json
# -> {"id":"bx_ejzcdjaa","sandbox":{"name":"e-07-long-voyage fork",...}}
```

(The fork's create timestamps, name, and state can be checked with
`boat info <FORK_ID> --json`; it shows `state: "idle"` when ready — a fork's
ready state is `idle`, not `ready`.)

```sh
boat exec <FORK_ID> -- bash -c 'cat /home/user/voyage/logbook.txt'
# -> logbook entry 1: set sail from Rhodes
```

**7. Prove the fork is independent — change the file on the fork only, then
check the original:**

```sh
boat exec <FORK_ID> -- bash -c 'echo "fork-only entry: mutinied" >> /home/user/voyage/logbook.txt && cat /home/user/voyage/logbook.txt'
# -> logbook entry 1: set sail from Rhodes
#    fork-only entry: mutinied

boat exec <ID> -- bash -c 'cat /home/user/voyage/logbook.txt'
# -> logbook entry 1: set sail from Rhodes
```

A fork is a full copy frozen at the moment it was made — after that, the two
ships sail apart and neither sees the other's logbook.

**8. Save a named snapshot (needs the $100+/mo plan):**

```sh
boat snapshot <ID> e-07-voyage-log --json
```

```json
{"code":"plan_required","status":403,"requiredPlanDollars":100,"error":"Your plan does not include saved snapshots. It comes with the $100/month plan and higher: run `boat billing plan 100` or open Billing in the dashboard."}
```

On the Standard plan the persistence you have is the **automatic snapshot chain
that `boat stop` captures for free** (base + incremental, visible in `boat
snapshots --json` — the recipe's base snapshot held 22,502 files / ~6.4 MB).
A *named* snapshot that outlives the 14-day stop window is a paid-plan feature.

**9. Abandon ship — delete everything:**

```sh
boat delete <FORK_ID> --yes
boat delete <ID> --yes
# -> {"operation":{"kind":"sandbox","status":"pending","targetId":"..."}}
```

### The full captured run

```
== 1. Cast off: create a sandbox with a data file on it
sandbox: bx_zjnmxx2v
logbook entry 1: set sail from Rhodes

== 2. Meter check while RUNNING (baseline)
{"billingMultiplier":1,"dollars":0.00002,"running":true,"sandboxId":"bx_zjnmxx2v","sandboxType":"default","seconds":2,"secondsPerDollar":100000,"since":"2027-01-01T08:31:31.312Z","until":"2027-01-01T08:31:34.704Z"}

== 3. Stop it (this also snapshots the disk for resume/fork)

== 4. Meter check while STOPPED — wait 30 s, compare
{"billingMultiplier":1,"dollars":0.00003,"running":false,"sandboxId":"bx_zjnmxx2v","sandboxType":"default","seconds":3,"secondsPerDollar":100000,"since":"2027-01-01T08:31:31.312Z","until":"2027-01-01T08:31:55.096Z"}
{"billingMultiplier":1,"dollars":0.00003,"running":false,"sandboxId":"bx_zjnmxx2v","sandboxType":"default","seconds":3,"secondsPerDollar":100000,"since":"2027-01-01T08:31:31.312Z","until":"2027-01-01T08:32:25.380Z"}
(dollars and seconds must be identical across the 30 s gap)

== 5. Resume — the file must have survived
logbook entry 1: set sail from Rhodes

== 6. Fork it — the fork gets a copy of the file
fork: bx_ejzcdjaa
logbook entry 1: set sail from Rhodes

== 7. Independence: change the file on the FORK only
logbook entry 1: set sail from Rhodes
fork-only entry: mutinied
--- original still:
logbook entry 1: set sail from Rhodes

== 8. Save a named snapshot (requires the $100+/mo plan)
{"code":"plan_required","status":403,"requiredPlanDollars":100,...}

== 9. Abandon ship: delete everything
{"operation":{"kind":"sandbox","status":"pending","targetId":"bx_ejzcdjaa"}}
{"operation":{"kind":"sandbox","status":"pending","targetId":"bx_zjnmxx2v"}}

== Done. Final cost of the original sandbox:
{"billingMultiplier":1,"dollars":0.00024,"running":false,"sandboxId":"bx_zjnmxx2v","sandboxType":"default","seconds":24,"secondsPerDollar":100000,"since":"2027-01-01T08:31:31.312Z","until":"2027-01-01T08:32:48.640Z"}
```

## The survival rules

What stays aboard through each manoeuvre — measured where marked, quoted from
`boat --help` / `boat stop --help` where marked:

| What | Survives stop → resume | Survives `boat delete` |
|---|---|---|
| Files on disk (`/home/user/voyage/logbook.txt`) | ✅ measured — byte-identical after resume | ❌ gone forever |
| Stop snapshot (latest one) | ✅ it *is* the resume source; kept **14 days** while stopped (doc) | ❌ deleted with the sandbox |
| Named saved snapshot (`boat snapshot <id> <name>`) | ✅ outlives the 14-day window (doc) — **needs the $100+/mo plan** (measured: 403 `plan_required`) | ✅ until you `boat snapshot rm` it |
| Fork | forked copy is frozen at fork time; after that the two are independent (measured) | n/a — each ship sails alone |
| A `--no-snapshots` sandbox | ❌ stopping erases it (doc) | ❌ |
| The meter | keeps the total; adds $0 while stopped (measured) | stops forever (measured: final reading survives as a record) |

One more thing worth knowing: `boat history <ID>` and `boat ps <ID>` still work
on a *stopped* sandbox, so you can read what the crew did even while she's at
anchor.

## Leftovers

The script sinks both ships at the end, and the verified account state after
the run was **zero sandboxes, no snapshot chains** (`boat list --json` → empty,
`boat snapshots --json` shows nothing for the deleted ids). The named-snapshot
save failed on this plan, so there is nothing paid lingering either.

If a run died mid-voyage, sweep the harbour by hand:

```sh
boat list --json                 # find strays: id, state, name
boat delete --yes <ID>           # sink one; the meter stops with it
boat snapshots --json            # check for leftover snapshot chains
```

Stopped sandboxes cost nothing, but they do hold your start-rate budget and
their snapshots expire after 14 days — better to delete than to accumulate
ghost ships.

---

*Tested live on 2027-01-01, Standard plan (`box_20`, gifted), CLI on this machine.
Full lifecycle in one 75-second script; original sandbox billed $0.00024 for 24
running seconds, $0 while stopped — all measured, none estimated.*
