# 09 — First Mate: your repo, tested on a fresh machine, for fractions of a cent

> The CI-shaped flow without CI: push a local project into a throwaway sandbox,
> run its tests there, pull the generated report back, verify it, delete the
> ship. Measured live: **16 s wall-clock, $0.00014 per full run** — your repo
> tests on a fresh machine every time, for fractions of a cent.

Every developer knows the ritual: clone a repo, install the environment, pray
the tests pass *the same way they do on the machine next to you*. A sandbox
gives you that clean machine on demand — and with `boat push`, `boat exec` and
`boat files`, the whole repo → test → artifacts round trip is four commands.
When the run ends, the machine and the bill both walk off the boat.

## Ingredients

- A [boat.dev](https://boat.dev) account, signed in — `boat status`
- The boat CLI: `boat --version`
- `jq` (macOS: `brew install jq`)
- `python3` on your machine — only to verify the downloaded report
- The demo project in [`demo-app/`](demo-app/) — a tiny package (`minikit`)
  with 3 pytest tests. Swap in any project of yours that runs under `pytest`.

## Prep time (measured)

- Sandbox boot (warm pool): **1.1–3 s**
- Push 4 files (1.5 KB): **2–4 s**
- pytest run, *including* `python3 -m venv` + `pip install pytest` inside the
  sandbox: **5–7 s** (the sandbox's Ubuntu ships no pytest, and its system
  Python is PEP 668-locked — a venv is the honest path)
- Download the report artifact: **1 s**
- Full script, boot to deleted sandbox: **14–16 s** wall-clock
- One-liner variant: **9 s** wall-clock, sandbox auto-deleted

## Cost per serving (measured via `boat usage` / `boat run` output)

| Run | Flow | Sandbox seconds | Dollars | Sandbox |
|---|---|---|---|---|
| 1 | script | 26 | $0.00026 | bx_r3a3uuqv |
| 2 | script | 12 | $0.00012 | bx_t63ay8ww |
| 3 | script | 14 | $0.00014 | bx_kq6j4n7n |
| 4 | one-liner | 8 | $0.00010 | bx_sq39mf9p |

- **$0.00012–0.00026 per full pipeline run** — the spread is sandbox idle time
  between steps, which shrinks as you type less
- ~**140–260 full runs per cent**
- One-liner: $0.0001/run → **$0.10 per 1,000 runs** of a whole test suite
- A nightly suite of 100 such runs costs about **1.2–2.6 cents**

## Steps

### The one-liner

`boat run` spawns a fresh sandbox, copies your directory in (`--push`),
runs one command, prints the cost, and deletes the sandbox — its exit code is
your command's exit code:

```console
$ boat run --push demo-app -- bash -lc 'python3 -m venv .venv && .venv/bin/pip install -q pytest && .venv/bin/python -m pytest -q --junitxml=report.xml && grep -o "errors=\"[0-9]*\" failures=\"[0-9]*\"" report.xml | head -1'
creating a default sandbox...
bx_sq39mf9p ready in 1.1s
pushed 4 files (1.5 KB) to ~/demo-app
...                                                                      [100%]
3 passed in 0.02s
errors="0" failures="0"
exit 0 · 8s · default · $0.0001 · bx_sq39mf9p deleted
```

A clean machine built, tested and scrapped in 9 seconds for a tenth of a millicent.
If any test fails, the command exits non-zero — wire that into a script or a
cron and you have a nightly test fleet.

### The full pipeline (script)

[`first-mate.sh`](first-mate.sh) runs the complete flow with step timings and
local artifact verification:

```console
$ chmod +x first-mate.sh
$ ./first-mate.sh

== 1/6 Fresh sandbox ==
sandbox: bx_kq6j4n7n (boot 3s)

== 2/6 Push demo-app into the sandbox ==
{"bytes":1509,"files":4,"id":"bx_kq6j4n7n","path":"~/demo-app"}

== 3/6 Run pytest in the sandbox (venv + JUnit report) ==
{"commandId":"cmd_sg6cxxmprrha","cwd":".","exitCode":0,..."stdout":"...   [100%]\n3 passed in 0.02s\n",..."timedOut":false}

== 4/6 Download the report artifact ==
{"bytes":573,"endToEnd":false,"id":"bx_kq6j4n7n","local":"./report.xml","path":"/home/user/demo-app/report.xml"}

== 5/6 Verify the artifact locally ==
suite: pytest  tests=3 failures=0 errors=0 time=0.028s
  tests.test_kit::test_slugify_joins_words_with_hyphens -> PASS
  tests.test_kit::test_top_k_returns_largest_first_and_rejects_negative -> PASS
  tests.test_kit::test_median_handles_even_and_odd_and_empty -> PASS
artifact verified on this machine: 3 test cases in report.xml

== 6/6 The bill, then the docks ==
{"billingMultiplier":1,"dollars":0.00014,"running":true,"sandboxId":"bx_kq6j4n7n","sandboxType":"default","seconds":14,...}

=== First mate report ===
Project:            demo-app
Sandbox:            bx_kq6j4n7n (deleted)
Boot:               3s   push: 4s   pytest: 7s   artifact download: 1s
Wall-clock total:   16s
Sandbox seconds:    14
Dollars:            $0.00014
```

### The same four commands, typed by hand

If you'd rather sail it yourself than run the script:

```console
# 1. A fresh machine, named and TTL'd
$ boat new --name first-mate-demo --ttl 1800 --json
{"event":"created","hostedPorts":null,"id":"bx_r3a3uuqv",...}
{"event":"state","id":"bx_r3a3uuqv","state":"ready"}   # ~1–3 s later

# 2. Push your local project in (in a git repo, only git-visible files go)
$ boat push bx_r3a3uuqv demo-app --json
{"bytes":1509,"files":4,"id":"bx_r3a3uuqv","path":"~/demo-app"}

# 3. Test it. venv first: Ubuntu's system Python refuses bare pip (PEP 668)
$ boat exec bx_r3a3uuqv --timeout 240 -- bash -lc \
    'cd ~/demo-app && python3 -m venv .venv && .venv/bin/pip install -q pytest \
     && .venv/bin/python -m pytest -q --junitxml=report.xml'
...                                                                      [100%]
3 passed in 0.02s

# 4. Pull the generated artifact back down
$ boat files get bx_r3a3uuqv /home/user/demo-app/report.xml ./report.xml
{"bytes":573,"endToEnd":false,"id":"bx_r3a3uuqv","local":"./report.xml",...}

# 5. Verify it locally — this parses on *your* machine, no sandbox involved
$ python3 -c "import xml.etree.ElementTree as ET; \
  s = ET.parse('report.xml').getroot().find('testsuite'); \
  print('tests:', s.get('tests'), 'failures:', s.get('failures'), 'errors:', s.get('errors'))"
tests: 3 failures: 0 errors: 0

# 6. The exact bill, then scrap the ship
$ boat usage bx_r3a3uuqv
{"billingMultiplier":1,"dollars":0.00026,"running":true,"sandboxId":"bx_r3a3uuqv",...,"seconds":26,...}
$ boat delete bx_r3a3uuqv --yes
```

### What the recipe proves

1. **`boat push` respects git.** In a git repository it copies only files git
   tracks or does not ignore — your `.venv`, `node_modules` and `.env` never
   leave the harbor. 4 files, 1.5 KB, in about 2–4 s.
2. **The sandbox is genuinely fresh.** Its Ubuntu image has no pytest; the run
   installs it every time. That is the point — no "works on my machine", ever.
3. **Artifacts flow both ways.** The JUnit report generated on the sandbox
   comes back with one `boat files get` and parses on your machine like any
   CI artifact. Same shape as a CI runner's `reports/` upload, minus the CI.
4. **Cost is printed, not estimated.** `boat usage` gives machine-seconds and
   dollars for the exact sandbox; `boat run` prints it in the summary line.
5. **Cleanup is not optional.** The script deletes its sandbox even if a step
   fails (`trap ... EXIT`); `boat run` deletes it unconditionally.

### Gotchas we hit live

- **PEP 668:** the sandbox's `python3 -m pip install pytest` dies with
  *"externally-managed-environment"*. Create a venv first — `python3 -m venv
  .venv` — and run pytest from `.venv/bin/python`. It costs ~3 s extra.
- **JUnit attribute order:** pytest writes `errors="0" failures="0" ... 
  tests="3"`. A grep pattern that assumes `tests=` comes first silently fails
  and flips your exit code. Anchor on `errors=`/`failures=`, or parse with
  `xml.etree`.
- **`boat run` always reports and deletes**, even when the command exits 1 —
  the summary line still tells you the sandbox id, seconds and dollars.

## Leftovers

- The sandbox is deleted by the script and by `boat run` — nothing to clean.
- The downloaded `report.xml` is 573 bytes; keep it, feed it to a dashboard,
  or delete it. It is a plain file on your disk.
- If a sandbox escapes (`Ctrl-C` mid-script), find it and scrap it:
  ```console
  $ boat list            # spot the id
  $ boat delete <id> --yes
  ```
- Snapshot trick for repeat runs: once the venv dance is proven, `boat
  snapshot <id> pytest-ready` saves an image with pytest installed —
  `boat run --from pytest-ready` then skips the pip install entirely.

---

*Cooked live on a Standard plan, `default` (4 vCPU / 8 GB) machines, January 2027. Six sandbox runs, all deleted, total spend for this recipe: under $0.001.*
