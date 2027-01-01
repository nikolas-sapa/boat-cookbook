# 🗼 Recipe 10 — Lighthouse

> The question every keeper asks before signing on: **"can I run a bot 24/7
> and have it come back?"** Yes. This recipe lights a lighthouse — a tiny
> service that writes a timestamped beacon line to a log every 10 seconds —
> as an **enabled systemd service**, then sinks the ship (`boat stop`),
> raises her again (`boat resume`), and shows the log: a clean gap for the
> minutes at anchor, then beacon lines again, **touched by nobody**.

Per [the docs on always-on services](https://docs.boat.dev/long-running-tasks/always-on-services.md),
the deal is: a `boat stop` snapshots the disk and a `boat resume` restores it
— a stop and resume is the same as a server reboot, where an **enabled**
systemd service starts again by itself (its unit file lives under `/etc`,
which is in the snapshot) while a process started by hand does not. This
recipe runs that pattern live and measures it — and adds a control
experiment: a hand-launched "drifter" process sailing next to the lighthouse.

## Ingredients

- A [boat.dev](https://boat.dev) account with the CLI signed in — check with `boat status` (expect `"loginState": "active"`)
- The `boat` CLI on your `PATH`: `curl -fsSL https://boat.dev/install | sh`
- `python3` on your `PATH` (the recipe script uses it only to pick ids out of `--json` output) and a POSIX `sh`
- **systemd inside the sandbox** — the default image has it (measured: `systemd 255 (255.4-1ubuntu8.16)`); the script checks before lighting (`command -v systemctl`), and if you want to check first by hand: `boat exec <ID> -- systemctl --version`
- `sudo` inside the sandbox (writing the unit file under `/etc`) — present on the default image

## Prep time (measured)

Measured live on 2027-01-01, Standard plan (`box_20`), `default` machine
(4 vCPU / 8 GB, `systemd 255`), from script timestamps and `boat` JSON. Three
full runs of `lighthouse.sh`:

| Moment | Run 1 | Run 2 | Run 3 |
|---|---|---|---|
| Create → first beacon line | ~2 s | ~2 s | ~2 s |
| `boat stop` request → state `stopped` | **8 s** | **7 s** | **14 s** |
| `boat resume` request → sandbox serving commands | **1 s** | **1 s** | **3 s** |
| `boat resume` request → first beacon line written | **+2 s** | **+2 s** | **+4 s** |
| Service restart time (its own outage, from the log) | ≈ 14 s (the stop window) | ≈ 14 s | ≈ 14 s |
| Whole script, wall clock | ~48 s | ~62 s | ~75 s |

The restart-time line needs explaining, because it is the best news in the
table: the beacon log shows a gap exactly as long as the stop window (run 3:
last line `09:06:18`, stop requested `09:06:19`, resume `09:06:33`, next line
`09:06:34`) — and `systemctl show` reports the **same `MainPID` (7044) and the
same `ExecMainStartTimestamp` before and after the resume**, with
`NRestarts=0`. On these runs the resume brought the machine back with the
process mid-stride, not by restarting it. Your mileage may vary (see *Watch
out for*); either way, the keeper does nothing.

## Cost per serving (measured)

All figures from `boat usage <ID> --json` on the live runs:

| Reading | Measured | Evidence |
|---|---|---|
| Running, default machine | **$0.036 / hour** (`secondsPerDollar: 100000`) | every run's `boat usage` output |
| While stopped | **$0.00** | run 3: `seconds: 44` billed of **59.6 s** wall clock between create and the resume request — the ~15 s stop window was not billed |
| Whole recipe run | **$0.0006** (60 billed seconds) | final `boat usage` after deletion, run 3 (runs 1–2: $0.0004 and $0.00052) |
| 24/7 for a month, arithmetic from the measured rate | ≈ **$25.92 / month** ($0.036 × 720 h) | computed, not measured — a real month depends on your plan's included seconds |

The first beacon cost $0.0006 all-in. A 24/7 bot is a *running* sandbox, so
unlike the stop-and-park recipes it bills around the clock — the win here is
not a discount, it is that **the ship steers herself back onto course**.

## Steps

Run the whole voyage with one command:

```sh
sh lighthouse.sh
```

Or walk through it step by step below. Every output is captured from the real
run 3 quoted in full at the bottom.

**1. Cast off — create a sandbox with the beacon script pre-loaded
(`--file` writes it before the sandbox reports ready):**

```sh
boat new --name e-10-lighthouse --ttl 1800 --json \
  --file /home/user/lighthouse/lighthouse.py=lighthouse.py
# -> {"event":"created","id":"bx_d6ctpvar",...}
```

Check systemd is aboard:

```sh
boat exec <ID> -- systemctl --version | head -1
# -> systemd 255 (255.4-1ubuntu8.16)
```

**2. Light the lighthouse — write the unit file under `/etc` (that is the
whole trick: `/etc` is in the snapshot) and enable it:**

```sh
boat exec <ID> -- bash -c 'sudo tee /etc/systemd/system/lighthouse.service >/dev/null <<UNIT
[Unit]
Description=Lighthouse beacon (writes a timestamp line to light.log every 10s)
After=network.target

[Service]
User=user
WorkingDirectory=/home/user/lighthouse
ExecStart=/usr/bin/python3 /home/user/lighthouse/lighthouse.py
Restart=always

[Install]
WantedBy=multi-user.target
UNIT
sudo systemctl daemon-reload
sudo systemctl enable --now lighthouse'
```

For a real 24/7 bot, also turn off auto-stop so the ship only comes off the
clock when *you* say so:

```sh
boat extend <ID> --no-auto-stop
```

**3. Prove she is burning — after ~35 s, the beacon log, the service state,
and the process facts you will compare against after the resume:**

```sh
boat exec <ID> -- bash -c 'systemctl is-active lighthouse
systemctl show lighthouse -p MainPID,ExecMainStartTimestamp,NRestarts --value
tail -4 /home/user/lighthouse/light.log'
# -> active
#    7044
#    Fri 2027-01-01 09:05:38 UTC
#    2027-01-01T09:05:38+00:00 beacon ok
#    2027-01-01T09:05:48+00:00 beacon ok
#    2027-01-01T09:05:58+00:00 beacon ok
#    2027-01-01T09:06:08+00:00 beacon ok
```

**4. Douse the lights:**

```sh
boat stop <ID> --json
# -> {"status":"stopping",...}   (state "stopped" ~7–14 s later)
```

**5. Relight — nobody logs in, nobody starts anything:**

```sh
boat resume <ID> --json
# -> {"event":"accepted","status":"running"} ...
```

**6. The proof — same service, same process, log picked up where it left
off, gap exactly as long as the stop window:**

```sh
boat exec <ID> -- bash -c 'systemctl is-active lighthouse
systemctl show lighthouse -p MainPID,ExecMainStartTimestamp,NRestarts --value
cat /home/user/lighthouse/light.log'
# -> active
#    7044
#    Fri 2027-01-01 09:05:38 UTC
#    2027-01-01T09:05:38+00:00 beacon ok
#    2027-01-01T09:05:48+00:00 beacon ok
#    2027-01-01T09:05:58+00:00 beacon ok
#    2027-01-01T09:06:08+00:00 beacon ok
#    2027-01-01T09:06:18+00:00 beacon ok
#    2027-01-01T09:06:34+00:00 beacon ok
#    2027-01-01T09:06:44+00:00 beacon ok
```

`active`, `MainPID 7044` — identical to before the stop. The log went dark
for the stop window and lit again by itself.

**7. The control experiment — the Drifter.** The same script also launches a
twin process by hand, with plain `nohup`, no systemd unit at all, logging to
`drifter.log`. On this run the drifter **also** came back (`pgrep` found the
same PID `7050`, its log resumed at `09:06:34`) — the resume restored the
machine wholesale. The docs still make the systemd service the guaranteed
pattern; the drifter is here so you can see both behaviours with your own
eyes. Keep the systemd service; it is the promise you can hold boat to.

**8. Bring the proof ashore and scuttle the ship:**

```sh
boat files get <ID> /home/user/lighthouse/light.log light.log
boat delete <ID> --yes
```

### The full captured run

```
== 0. Weather check: does this sandbox have systemd at all?
sandbox: bx_d6ctpvar  (created 2027-01-01T09:05:36Z)
/usr/bin/systemctl
systemd 255 (255.4-1ubuntu8.16)

== 1. Light the lighthouse: install the service unit under /etc and enable it
auto-stop disabled (boat extend --no-auto-stop)

== 1b. Launch the DRIFTER by hand (nohup, no systemd) — the control experiment
drifter pid: 7050
7045
7050
drifter is running

== 2. Prove it is logging (wait 35 s, then read the beacon log + service state)
active
7044
0
Fri 2027-01-01 09:05:38 UTC
Fri 2027-01-01 09:05:38 UTC
--- beacon log ---
2027-01-01T09:05:38+00:00 beacon ok
2027-01-01T09:05:48+00:00 beacon ok
2027-01-01T09:05:58+00:00 beacon ok
2027-01-01T09:06:08+00:00 beacon ok
--- journal ---
-- No entries --
lines on the log before the stop: 5

== 3. Douse the lights: stop the sandbox (this snapshots /etc and /home too)
stop requested 2027-01-01T09:06:19Z
sandbox is stopped after 14 s (state: stopped)
{"billingMultiplier":1,"dollars":0.00044,"running":false,"sandboxId":"bx_d6ctpvar","sandboxType":"default","seconds":44,"secondsPerDollar":100000,"since":"2027-01-01T09:05:34.001Z","until":"2027-01-01T09:06:33.607Z"}

== 4. Relight: resume — nobody logs in, nobody starts anything
resume requested 2027-01-01T09:06:33Z
sandbox state 'idle' after 3 s
first beacon line after resume: +4 s after the resume request

== 5. The proof: service state and the log across the gap
active
7044
0
Fri 2027-01-01 09:05:38 UTC
Fri 2027-01-01 09:05:38 UTC
--- full beacon log (the LIGHTHOUSE, systemd service) ---
2027-01-01T09:05:38+00:00 beacon ok
2027-01-01T09:05:48+00:00 beacon ok
2027-01-01T09:05:58+00:00 beacon ok
2027-01-01T09:06:08+00:00 beacon ok
2027-01-01T09:06:18+00:00 beacon ok
2027-01-01T09:06:34+00:00 beacon ok
2027-01-01T09:06:44+00:00 beacon ok
--- full drifter log (hand-launched) ---
2027-01-01T09:05:40+00:00 drifter adrift
2027-01-01T09:05:50+00:00 drifter adrift
2027-01-01T09:06:00+00:00 drifter adrift
2027-01-01T09:06:10+00:00 drifter adrift
2027-01-01T09:06:20+00:00 drifter adrift
2027-01-01T09:06:34+00:00 drifter adrift
2027-01-01T09:06:44+00:00 drifter adrift
--- drifter process ---
7050
7821
drifter ALIVE
--- journal since resume ---
-- No entries --

== 6. Bring the proof ashore (boat files get)
{"bytes":252,"endToEnd":false,"id":"bx_d6ctpvar","local":".../proof/light.log","path":"/home/user/lighthouse/light.log"}

== 7. Scuttle: delete the sandbox
deleted bx_d6ctpvar at 2027-01-01T09:06:51Z

== 8. Final meter reading (works after deletion)
{"billingMultiplier":1,"dollars":0.0006,"running":false,"sandboxId":"bx_d6ctpvar","sandboxType":"default","seconds":60,"secondsPerDollar":100000,"since":"2027-01-01T09:05:34.001Z","until":"2027-01-01T09:06:51.953Z"}
```

## Watch out for

- **`journalctl -u lighthouse` may show `-- No entries --` even though the
  service is active.** Measured, reproducibly: the beacon logs to a file, not
  to stdout, so journald has nothing to capture. If you want your bot's
  output in the journal, print to stdout/stderr and let systemd collect it;
  this recipe logs to a file because the file is the proof.
- **The same-PID resume is an observation, not a contract.** All three runs
  came back with the process alive and unchanged (same PID, same
  `ExecMainStartTimestamp`, `NRestarts=0`) — kinder than the documented
  reboot semantics. The docs promise only that *enabled systemd services*
  restart; a plain machine reboot or a lost machine (recover with `boat
  recover`) behaves differently. Write the unit file; it is four lines.
- **A 24/7 bot bills 24/7.** At the measured $0.036/hour, a month of
  always-on is ≈ $25.92 before plan credits — the costs recipes 06/07 dodge
  by parking, this one cannot, by design.
- **Stopped ships still expire.** If you *do* stop a 24/7 bot, the snapshot
  (and its log) is kept 14 days — resume before then or the voyage is lost.
- **Forks inherit the lighthouse.** The unit file is under `/etc`, so a
  `boat fork` starts the same service in the new sandbox (per the docs); two
  beacons writing to two logs is fine, two bots double-posting to the same
  webhook is not. Stop the fork's service or change its config before it
  sings.

## Leftovers

The script sinks the ship at the end (`boat delete`), and the verified
account state after the runs was **zero sandboxes** (`boat list --json` →
empty). Nothing else lingers: the unit file and both logs lived on the
deleted sandbox's disk, and the proof copies are in this recipe's `proof/`
directory (`light.log` from run 3, pulled with `boat files get`, plus the
before/after captures quoted above).

If a run died mid-voyage, sweep the harbour by hand:

```sh
boat list --json                 # find strays: id, state, name
boat delete --yes <ID>           # sink one; the meter stops with it
```

A stopped lighthouse still holds a start-budget slot and expires its
snapshot after 14 days — sink it or relight it, but don't leave it half-lit.

---

*Tested live on 2027-01-01, Standard plan (`box_20`, gifted), CLI on this
machine. Three full runs, each one sandbox, all deleted: 60 billed seconds
was the longest at $0.0006. Every number above is measured from those runs
except the two marked as computed or quoted from the docs.*
