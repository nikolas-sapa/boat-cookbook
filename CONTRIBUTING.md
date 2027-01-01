# Contributing a recipe to the Ship's Cookbook

Thanks for cooking. Every recipe in this repo was **run live on a real
[boat.dev](https://boat.dev) account** — that is the whole point of the
cookbook. An untested recipe is out of place here.

## The bar

A recipe PR must include:

1. **A runnable script** in `recipes/<NN-your-recipe>/` that does the whole
   loop itself: create sandbox → do the thing → measure → delete the sandbox.
   It must clean up after itself even when it fails halfway (delete on error,
   or a clear leftover sweep documented in the README).
2. **A README with exactly this section structure**, in this order:

   - `## Ingredients` — accounts, tools, plan requirements
   - `## Prep time (measured)` — a table or list of measured timings, and the
     machine type / plan / date they were measured on
   - `## Cost per serving (measured)` — dollars from `boat usage` or `boat run`,
     exact figures, plus a cleanup-cost warning if anything keeps metering
   - `## Steps` — copy-paste commands with real expected output (captured, not
     invented)
   - `## Leftovers` — what the script cleans up, and how to sweep strays by hand

   Extra sections (gotchas, "how it works", quirks) are welcome *after* or
   between these, but the five core sections must be there and in that order.
3. **Proof artifacts** — if the recipe produces something visual, commit the
   artifacts under `recipes/<NN>/shots/` (screenshots are tracked; see
   `.gitignore`).

## Hygiene rules

- **Run it live first.** Every number in the README comes from a real run on
  your account. Mark estimates with `~` and never present one as measured.
- **No placeholders.** No `TBD`, `XXX`, `0.00`, or "example" numbers. If you
  don't have the number yet, go measure it.
- **No secrets or tokens.** No API keys, no real query-string tokens (redact
  with `...`), no account emails in the text. Sandbox URLs and sandbox ids from
  a deleted run are fine.
- **Nautical theme, but not silly.** Recipe names and metaphors should sound
  like a ship's galley, not a pun every other sentence.
- **Idempotent by name.** Sandbox names should be per-recipe and reusable, so
  re-running your script adopts or replaces cleanly instead of piling up strays.
- **Mind the rate limit.** 12 sandbox starts per minute. Your script must
  tolerate or pace around it.
- **Small diffs.** One recipe per PR; don't touch other recipes' directories.

## Smoke test

Before opening the PR, run from the repo root:

```sh
./galley-test.sh
```

It runs the recipe 01 demo (the only sandbox-backed check) and reports one
line per recipe. Yours should print `skipped (needs live run)` until merged,
plus your own live-run evidence in the PR description (pasted output is fine).
