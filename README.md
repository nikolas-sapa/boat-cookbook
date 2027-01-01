# 🛥️ The Ship's Cookbook

![license](https://img.shields.io/badge/license-MIT-blue) ![recipes](https://img.shields.io/badge/recipes-9--live--tested-success) ![total test cost](https://img.shields.io/badge/total%20test%20cost-%240.02-informational)

> Recipes for the agent galley — tested live on [boat.dev](https://boat.dev).
> Every recipe here was executed on a real account. The boot times and costs below are **measured, not estimated** — most to the ten-thousandth of a dollar.

**boat.dev** gives you full Ubuntu VMs ("sandboxes") for AI agents, billed by the second. This cookbook is the thing its docs don't have yet: a set of **runnable, tested recipes** covering the moments every new user hits in their first week.

```bash
curl -fsSL https://boat.dev/install | sh   # install the CLI
boat login                                  # sign in
git clone https://github.com/nikolas-sapa/boat-cookbook
cd boat-cookbook/recipes/01-first-catch && python3 demo.py
```

## The recipes

| # | Recipe | What you'll cook | Prep time* | Cost per serving* |
|---|--------|------------------|-----------|-------------------|
| 01 | [First Catch](recipes/01-first-catch/) | `boat-lite` — a Python sandbox in 6 lines, no union types to peel | 3.2 s boot, 0.4 s reuse | < $0.0001 |
| 02 | [Crow's Nest](recipes/02-crows-nest/) | Playwright screenshots of any site, taken from a sandbox | 54 s | $0.00053 |
| 03 | [Preview Deck](recipes/03-preview-deck/) | A Next.js app on a public HTTPS URL in one command | 46 s | $0.00045 |
| 04 | [Convoy](recipes/04-convoy/) | Three agent sandboxes sailing in parallel, one fleet command | 24 s (2.8× vs sequential) | $0.00054 |
| 05 | [Galley Economy](recipes/05-galley-economy/) | A cost-aware eval harness — N runs, exact dollars, no surprises | 24 s for N=5 | $0.030 per 1,000 runs |
| 06 | [Dry Dock](recipes/06-dry-dock/) | Docker build & run inside a sandbox — cold build 7.7 s, warm 1.4 s | ~90 s | $0.00083 |
| 07 | [Long Voyage](recipes/07-long-voyage/) | Stop → resume → fork: data survives, and stopped hours cost $0.00 | 75 s | < $0.001 |
| 08 | [Night Watch](recipes/08-night-watch/) | Drive the sandbox desktop from outside — open a GUI terminal, type, screenshot | ~20 s | $0.00015 |
| 09 | [First Mate](recipes/09-first-mate/) | The repo → test → artifacts pipeline: your repo tests on a fresh machine every time | 16 s full run, 9 s one-liner | $0.00012–0.00026 |
| 10 | [Lighthouse](recipes/10-lighthouse/) | An always-on systemd service that comes back by itself after stop → resume — run a bot 24/7 for ~$26/mo | 1–3 s resume | $0.0006 per run |
| 11 | [Ship to Signal](recipes/11-ship-to-signal/) | Two sandboxes talking over the public internet — server and client, zero local involvement | 0.5 s round-trip | $0.00031 both ships |

\* measured on a Standard plan, `default` (4 vCPU / 8 GB) machines, January 2027.
**Total cost to test every recipe in this cookbook, live: under $0.02.** That's the point of per-second billing — the proofs are in the READMEs.

## How to read a recipe

Each recipe is written like a recipe should be:

- **Ingredients** — accounts, tools, plan requirements
- **Prep time** — measured sandbox boot + run time
- **Cost per serving** — measured with `boat usage`, to the ten-thousandth of a dollar
- **Steps** — copy-paste commands with *captured real output*
- **Watch out for** — the gotchas we hit so you don't have to
- **Leftovers** — how to clean up (delete the sandbox; the disk and the bill go with it)

## Sandbox lifecycle

```mermaid
stateDiagram-v2
    [*] --> Running: boat new (~3 s boot)
    Running --> Running: exec / prompt / steer / host / push
    Running --> Stopped: boat stop (snapshot kept 14 days)
    Stopped --> Running: boat resume (disk restored)
    Stopped --> [*]: boat delete (disk and bill go with it)
    Running --> [*]: boat delete
```

**What each edge costs:** a **Running** sandbox bills machine time by the second (`boat usage <ID>` shows the running total). A **Stopped** sandbox bills **$0.00/hour** — but its disk is only kept **14 days** from the last stop unless you save it with `boat snapshot <ID> <NAME>`. Resume replays the latest snapshot; delete is permanent. Fork (`boat fork <ID>`) clones a stopped sandbox's snapshot into a fresh running one, billed as its own machine.

## What's inside

- **[`boat_lite/`](boat_lite/)** — a ~150-line idiomatic Python facade over the boat CLI: `Sandbox("my-vm")` → `.exec()`, `.host()`, `.usage()`, context-manager cleanup, and `Sandbox.run_one_shot()` one-liners. Works today with zero extra auth.
- **[`CHEATSHEET.md`](CHEATSHEET.md)** — every `boat` command that matters, on one page, organized by task.
- **`proof/` folders** — real screenshots and captured outputs from the live runs, committed in each recipe.
- **[`galley-test.sh`](galley-test.sh)** — a smoke runner for the suite.

## Why this exists

The boat.dev engine is excellent — ~3 s boots, 2.5× faster than E2B on StarSling's V8 benchmark, honest per-second billing. What's missing is the *"show me it working for my stack"* layer. This is that layer. MIT licensed — steal it.

> **Not affiliated with boat.dev** — just a user who reads the docs, tests what he ships, and wrote down what he found.

---

*Cooked by [Nikolas Sapalidis](https://github.com/nikolas-sapa).*
