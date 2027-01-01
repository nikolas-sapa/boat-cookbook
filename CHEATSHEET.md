# ⚓ boat CLI Cheat Sheet

One page, every command checked against `boat <cmd> --help`. Replace `sbx` with your sandbox id (or `current`/`self`).

## Create & destroy

```bash
boat new                          # create a sandbox (auto-updates CLI first)
boat new --name demo --ttl 3600   # named, cleaned up after 1 h of eligibility
boat new --type small             # small (2 vCPU/4GB, half rate) | default (4/8) | large (8/16) | xlarge (16/32)
boat new --from <SNAPSHOT|bsh_...>  # start from a saved snapshot or share code
boat new --count 5 --no-env       # 5 fresh sandboxes, no stored secrets injected
boat delete <ID>                  # permanently delete a sandbox and its data
```

## Life cycle: stop → resume → fork

```bash
boat stop <ID>     # stop and snapshot; data kept 14 days, stopped time costs $0.00
boat resume <ID>   # back from the latest snapshot
boat fork <ID>     # clone a sandbox from its latest snapshot
boat snapshot <ID> <NAME>   # keep it longer than 14 days: save a named snapshot
boat snapshots              # list filesystem snapshots
boat recover <ID>           # restart a sandbox that stopped responding
```

## Run things

```bash
boat exec <ID> -- <CMD>       # run a command over the Boat API (no SSH)
boat run <CMD>                # one command in a NEW sandbox, print output + cost, then delete it
boat ssh <ID>                 # interactive SSH session
boat push <DIR> <ID>:<PATH>   # copy a local directory in (git-tracked files only, in a repo)
boat files <ID> ...           # list / download / upload / move / delete files (end-to-end encrypted)
boat ps <ID>                  # list the processes in a sandbox
boat history <ID>             # commands run + stored output; works while stopped
```

## Agents in sandboxes

```bash
boat prompt <ID> "fix the failing tests"   # drive a coding agent (codex, claude, opencode, ...)
boat prompt <ID> "..." --provider claude --model sonnet --new   # fresh conversation
boat steer <ID> "skip the refactor, just make the tests pass"   # message a running turn
boat interrupt <ID>                        # stop the agent
boat conversations <ID>                    # list conversations (id → boat prompt --resume)
boat events <ID>                           # stream the agent chat events
```

## Networking & viewing

```bash
boat host <ID> <PORT>        # expose a port on a stable HTTPS URL (allowlist applies)
boat desktop <ID>            # open the sandbox desktop in your browser
boat forward <ID> <PORT>     # forward a TCP port to your machine (--reverse goes the other way)
```

## Money & observability

```bash
boat usage <ID>              # machine time + cost of one sandbox
boat billing                 # plan, plan limits, wallet of the account in scope
boat wallet status           # balance, prices, auto top-up, cards
boat limits --all            # every plan limit, and the ways past a full one
boat org list                # orgs you can bill to (boat org switch to change)
```

## Housekeeping

```bash
boat list                    # your sandboxes
boat info <ID>               # full details of one sandbox (state, setup status)
boat rename <ID> <NAME>      # rename (up to 120 chars)
boat dashboard               # open the Boat dashboard
boat status                  # API health, account, CLI configuration
```

## Where to go next

- Full guides with measured outputs: the numbered folders in [`recipes/`](recipes/).
- Python facade over all of this: [`boat_lite/`](boat_lite/) — `Sandbox("my-vm")` → `.exec()`, `.usage()`, context-manager cleanup.
- Account, plan, and data-handling questions: `boat billing`, `boat dpa`, `boat subprocessors`.
