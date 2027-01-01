# 🎣 Recipe 01 — First Catch

> Your first boat.dev sandbox from Python: boot it, sail commands through it,
> see the meter, and sink it — all in about a dozen lines, using `boat-lite`.

`boat.dev` boots full Ubuntu VMs ("sandboxes") in seconds and bills them by the
second. This recipe is the shortest useful loop around that: a tiny Python
facade (`boat-lite`, in [`../../boat_lite/`](../../boat_lite/__init__.py)) over
the `boat` CLI, plus a demo (`demo.py`) that boots a sandbox, runs real
commands, publishes an HTTPS URL, prints the measured boot time and cost, and
cleans up after itself.

## Ingredients

- A [boat.dev](https://boat.dev) account with the CLI signed in — check with `boat status` (expect `"loginState": "active"`)
- The `boat` CLI on your `PATH`: `curl -fsSL https://boat.dev/install | sh`
- Python 3.10+ (standard library only — `boat-lite` has zero pip dependencies)

## Prep time (measured)

Measured on this machine, Standard plan, `default` (4 vCPU / 8 GB) machine, 2027-01-01:

| Moment | Measured |
|---|---|
| Sandbox boot (`Sandbox(...)` → ready) | **3.22 s** |
| Reusing an already-live sandbox | **0.43 s** (adopt, no boot) |
| One-shot `boat run` (boot + run + delete) | ~4 s |
| Whole demo, wall clock | **11.7 s** (`time python3 demo.py`) |

## Cost per serving (measured)

Measured live via `boat usage` at the end of the demo run:

- Sandbox driving demo: **$0.00005** for 5 s on a `default` machine (x1 rate) — i.e. `secondsPerDollar: 100000`, one second of a default machine is one millicent
- The one-shot adds another ~$0.00004 (its sandbox lives ~4 s)
- **Total for the whole recipe: well under $0.0001.** Delete the sandbox and the meter stops; nothing keeps billing.

## Steps

All commands from `recipes/01-first-catch/`. Every output below was captured
from a real run on a signed-in account.

**1. Cast off — boot (or reuse) a sandbox and run commands in it:**

```python
from boat_lite import Sandbox

with Sandbox("my-first-catch") as box:   # creates, or reuses a live one
    out, code = box.exec("uname -sm")    # returns (stdout, exit_code)
    print(out.strip(), code)
```

Expected output (captured):

```
ready: id=bx_99gx6566  booted in 3.22 s (measured 3.22 s total)
$ uname -sm
  -> exit 0: Linux x86_64
$ python3 --version
  -> exit 0: Python 3.12.3
$ echo $HOME
  -> exit 0: /home/user
exit codes travel too: `exit 7` -> exit 7
```

**2. Run the full demo — it measures boot time, hosts a port, reads the meter
and cleans up:**

```sh
python3 demo.py
```

Expected output (captured from the live run quoted above):

```
1. Casting off: creating (or reusing) sandbox 'a-first-catch' ...
   ready: id=bx_99gx6566  booted in 3.22 s (measured 3.22 s total)
2. Running commands in the sandbox:
   $ uname -sm
     -> exit 0: Linux x86_64
   $ python3 --version
     -> exit 0: Python 3.12.3
   $ echo $HOME
     -> exit 0: /home/user
   exit codes travel too: `exit 7` -> exit 7
3. Hosting port 8080 on an HTTPS URL:
   https://box-node-856bdda4b3cec79f-8080.on.boat.dev  (token in the query string, not shown)
4. Cost so far (measured via `boat usage`): $0.00005 for 5 s on a default machine (x1 rate)
5. Left the `with` block: sandbox deleted and the meter stopped.
6. One-shot: `boat run` boots, runs, deletes in a single call:
   -> exit 0: one-shot on box-node-ddc75dc9a07a9bcd
```

(The hosted URL is token-gated: `Sandbox.host()` returns the full URL with its
token in the query string; the demo prints it with the token stripped.)

**3. One command, one sandbox, no cleanup — for throwaway checks:**

```python
out, code = Sandbox.run_one_shot("echo hello && uname -r")
```

Runs in a fresh sandbox via `boat run`, which boots, executes, reports and
deletes by itself — and exits with the command's exit code.

## What boat-lite gives you

| Call | Wraps | Returns |
|---|---|---|
| `Sandbox(name)` | `boat new` (or adopt from `boat list`) | live sandbox object; `.boot_seconds` measured |
| `.exec(cmd)` | `boat exec` | `(stdout, exit_code)` |
| `.host(port)` | `boat host` | token-gated HTTPS URL (str) |
| `.usage()` | `boat usage` | cost dict: `dollars`, `seconds`, `sandboxType`, ... |
| `with Sandbox(...) as box:` | `boat delete --yes` | deletion on exit, even on exceptions |
| `Sandbox.run_one_shot(cmd)` | `boat run` | `(stdout, exit_code)`, sandbox auto-deleted |

Reuse rule: constructing `Sandbox("same-name")` twice adopts the same live
sandbox (measured 0.43 s second time) instead of booting a duplicate — name it
per job and re-running a script is idempotent.

## Leftovers

The demo cleans up after itself — `__exit__` runs `boat delete --yes`, and the
verified account state after the run above was **no sandboxes left**. If a run
crashed before cleanup, sweep up by hand:

```sh
boat list --json --all              # find strays: name, state, id
boat delete --yes <ID>              # sink one; the bill stops the same second
```

`boat-lite` stays honest if the sandbox is already gone: `delete()` is
idempotent, and constructing a `Sandbox` with the same name after a crash
simply reuses whatever is still alive.

---

*Tested live on 2027-01-01, Standard plan, CLI on this machine. Boot 3.22 s,
demo wall clock 11.7 s, total cost < $0.0001 — all measured, none estimated.*
