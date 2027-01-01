# 🛥️ The Ship's Cookbook

> Recipes for the agent galley — tested live on [boat.dev](https://boat.dev).
> Every recipe here was run on a real account. The boot times and costs below are measured, not estimated.

boat.dev gives you full Ubuntu VMs ("sandboxes") for AI agents, billed by the second. This cookbook is the thing the docs don't have yet: a set of **runnable, tested recipes** covering the moments every new user hits in their first week.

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

\* measured on a Standard plan, `default` (4 vCPU / 8 GB) machines, January 2027.
Total cost to test every recipe in this cookbook, live: **under $0.02**.

## Ingredients

- A [boat.dev](https://boat.dev) account — `boat login` once
- macOS, Linux or Windows with the CLI: `curl -fsSL https://boat.dev/install | sh`
- Python 3.10+ (recipes 01, 05, 09), Node 18+ (recipes 02, 03)

## How to read a recipe

Each recipe is written like a recipe should be:

- **Ingredients** — accounts, tools, plan requirements
- **Prep time** — measured sandbox boot + run time
- **Cost per serving** — measured with `boat usage`, to the tenth of a cent
- **Steps** — copy-paste commands with expected output
- **Leftovers** — how to clean up (delete the sandbox; the disk and the bill go with it)

## Why this exists

The boat.dev engine is excellent — 2.9 s boots, 2.5× faster than E2B on StarSling's V8 benchmark, honest per-second billing. What's missing is the "show me it working for *my* stack" layer. This is that layer. Steal it.

---

*Cooked by Nikolas Sapalidis — I use the product, I read the docs, I test what I ship.*
