# 02 · Crow's Nest

> Climb the mast and photograph the horizon: take Playwright screenshots of any
> website from inside a boat.dev sandbox, and bring the PNGs home.

One script does everything: creates a sandbox, installs Playwright + headless
Chromium inside it, screenshots three well-known sites, downloads the PNGs to
your machine, verifies they are non-empty, prints the measured time and cost,
then deletes the sandbox.

## Ingredients

- A [boat.dev](https://boat.dev) account — `boat login` once
- The boat CLI — `curl -fsSL https://boat.dev/install | sh`
- Python 3 with `pip` on your **local** machine (only to parse JSON; the
  screenshots happen entirely on the sandbox)
- That's it. Chromium never touches your machine.

## Prep time (measured)

Measured on a Standard plan, `default` machine (4 vCPU / 8 GB), January 2027:

| Step | Time |
|------|------|
| Sandbox ready (`boat new ... --json`) | ~2 s |
| Install Playwright + Chromium in a venv | 37 s |
| Screenshot 3 sites (example.com, Wikipedia, gnu.org) | 10.8 s |
| Download + verify 3 PNGs | <1 s |
| **Total local wall time** | **54 s** |

## Cost per serving (measured)

Measured with `boat usage <id> --json` on the test run:

```json
{"billingMultiplier":1,"dollars":0.00053,"running":true,"sandboxId":"bx_2ddetpbx","sandboxType":"default","seconds":53,"secondsPerDollar":100000}
```

**$0.00053** for the whole run — about a twentieth of a cent (0.05 cents). If you
`--keep` the sandbox while you look at the shots, it keeps metering at
$0.036/hour until you delete it.

## Steps

Run the script — `--keep` leaves the sandbox up while you inspect the shots
(don't forget step "Leftovers" below):

```console
$ cd recipes/02-crows-nest && ./shoot.sh --keep
==> 1. Creating sandbox (b-crows-nest, ttl 1800)...
    sandbox id: bx_2ddetpbx
==> 2. Installing Playwright + Chromium (this is the slow part)...
    playwright OK
==> 3. Taking screenshots...
{"shots": [{"name": "example", "url": "https://example.com", "file": "/home/user/shots/example.png", "bytes": 87117, "load_s": 0.13}, {"name": "wikipedia", "url": "https://en.wikipedia.org/wiki/Main_Page", "file": "/home/user/shots/wikipedia.png", "bytes": 277331, "load_s": 0.29}, {"name": "gnu", "url": "https://www.gnu.org", "file": "/home/user/shots/gnu.png", "bytes": 6760, "load_s": 10.0}], "elapsed_s": 10.76}
==> 4. Downloading PNGs...
==> 5. Verifying PNGs are non-empty...
    shots/example.png: 87117 bytes, magic=PNG
    shots/gnu.png: 6760 bytes, magic=PNG
    shots/wikipedia.png: 277331 bytes, magic=PNG
==> 6. Measuring cost...
{"billingMultiplier":1,"dollars":0.00053,"running":true,"sandboxId":"bx_2ddetpbx","sandboxType":"default","seconds":53,"secondsPerDollar":100000}
==> total wall time (local): 54 s
==> kept sandbox bx_2ddetpbx (--keep). Delete it with: boat delete --yes bx_2ddetpbx
```

The proof shots from that run are in [`shots/`](shots/) — `example.png`
(87 KB), `wikipedia.png` (277 KB), `gnu.png` (7 KB), 375 KB total, all
verified `PNG` magic bytes and non-empty.

### Edit the shot list

Sites live at the top of [`shot.py`](shot.py):

```python
SITES = [
    ("example", "https://example.com"),
    ("wikipedia", "https://en.wikipedia.org/wiki/Main_Page"),
    ("gnu", "https://www.gnu.org"),
]
```

Each entry is `(name, url)` — the name becomes `shots/<name>.png` locally and
`/home/user/shots/<name>.png` on the sandbox. Swap in your own targets and
re-run.

### What the script does, command by command

```bash
# 1. Sandbox, named and with a 30 min TTL, JSON events on stdout
boat new --name b-crows-nest --ttl 1800 --json

# 2. Anything on the sandbox runs through `boat exec` (API, no SSH).
#    A venv sidesteps Debian's PEP 668 "externally-managed-environment" wall.
boat exec <id> --timeout 570 -- bash -c 'python3 -m venv /home/user/venv && ...'

# 3. `boat files put` uploads the script, `boat exec` runs it
boat files put <id> shot.py /home/user/shot.py
boat exec <id> --timeout 120 /home/user/venv/bin/python3 /home/user/shot.py

# 4. `boat files get` brings the PNGs home (resumable, any size)
boat files get <id> /home/user/shots/example.png shots/example.png

# 6. Machine seconds and dollars, exact
boat usage <id> --json

# 7. Cleanup
boat delete --yes <id>
```

## Leftovers

The sandbox auto-deletes when the script runs without `--keep`. If you kept
it (or the script died halfway — see the gotchas below), the bill keeps
ticking until you delete it:

```bash
boat delete --yes <id>          # e.g. boat delete --yes bx_2ddetpbx
```

The disk goes with it — the shots are already downloaded to `shots/`, so
nothing else to clean.

## Gotchas (found live, so you don't have to)

1. **`boat new --json` is JSONL, not one JSON object.** Lines are events
   (`created` → `state:starting` → `state:ready`). Grab the id from the
   `"event":"created"` line, or your parser crashes after the sandbox was
   already created and billed.
2. **`pip install` inside the sandbox hits PEP 668** (`externally-managed-environment`).
   Use a venv — the script does. `--break-system-packages` also works but is
   rude to a shared base image.
3. **Chromium download is ~170 MB** and `--with-deps` adds system libs, so the
   install is the slow step (37 s here). Set `--timeout 570` on that `boat exec`
   — the default 30 s will kill it.
4. **Network is open by default** on a new sandbox (mode `"open"` in the
   create event), so pip/Chromium reach the internet with no extra flags.

---

*Screenshots taken on a personal boat.dev account, Standard plan. Every number
in this README is from the real run whose artifacts sit in [`shots/`](shots/).*
