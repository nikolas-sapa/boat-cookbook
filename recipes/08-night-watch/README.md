# 08 — Night Watch: drive the sandbox desktop (GUI) from outside

> boat sandboxes have a full graphical desktop — streamed to your browser at
> 60fps — and every desktop tool is preinstalled. This recipe proves an agent
> can *drive* that desktop from outside: screenshot it, open a terminal window
> in the GUI, type into it, and photograph the result. Wall-clock: **~20 s**.
> No viewer, no VNC client, no setup — everything runs headless over `boat exec`.

## Ingredients

- A [boat.dev](https://boat.dev) account, signed in — `boat status` says `"signedIn": true`
- The boat CLI: `boat --version`
- Nothing else — the sandbox ships with a real X session (Xorg on `:0`), `xdotool`, and `scrot` already installed, and `boat exec` runs with `DISPLAY=:0`

## Prep time (measured)

| Phase | Time |
|---|---|
| Sandbox ready | ~3 s |
| First desktop screenshot | ~2 s after exec |
| Terminal window open (with the readiness poll below) | 2–6 s |
| Type + Return + final screenshot | ~4 s |
| **Total wall-clock** | **~20 s** |

## Cost per serving (measured via `boat usage`)

- **$0.00015 for 15 s** of a `default` (4 vCPU / 8 GB) machine — a twentieth of a cent.

## Steps

The whole watch is one script. [`night-watch.sh`](night-watch.sh) does
create → screenshot → open GUI terminal → type → screenshot → download → delete.

```console
$ sh night-watch.sh

== 3. Open a terminal window in the GUI (ctrl+alt+t), polling until it exists.
terminal window id: 18874372

== 5. Bring the proof home and verify it is a real PNG
.../1-desktop.png:     PNG image data, 1920 x 1080, 8-bit/color RGB, non-interlaced
.../2-night-watch.png: PNG image data, 1920 x 1080, 8-bit/color RGB, non-interlaced

== 6. Meter reading
cost so far: $0.00015 for 15s
```

Inside the GUI terminal, the typed command ran on the *desktop's* shell:

```console
:~$ echo The night watch is on duty on $(hostname) && uptime && echo NIGHT-WATCH-ON-DECK
The night watch is on duty on box-node-86fa397af01cdb80
 08:35:30 up 1 min,  1 user,  load average: 0.86, 0.37, 0.13
NIGHT-WATCH-ON-DECK
```

The proof is committed right here: [`proof/1-desktop.png`](proof/1-desktop.png)
is the desktop as it boots; [`proof/2-night-watch.png`](proof/2-night-watch.png)
shows the typed command and its output in a real terminal window on that desktop.

The moving version is even better: `boat desktop <id>` prints a browser URL and
you watch the typing happen live at 60fps.

## Watch out for

- **The fresh-sandbox race.** On a brand-new sandbox the desktop session is
  still coming up when your first `ctrl+alt+t` lands — the keypress is lost.
  The script polls (up to 30 s) until the terminal window actually exists.
  On a sandbox that has been up for a minute, a single keypress works.
- **Find the window, don't assume focus.** `xdotool windowactivate --sync $WID`
  before typing; the window is found by its title (`~`, the shell's cwd).
- **`scrot` over `import`.** Both work; `scrot` is quieter about X errors.
- **What this doesn't cover:** the desktop stream itself is consumed in a
  browser (`boat desktop <id>`); this recipe only proves the *driving* side.

## Leftovers

The script's `trap` deletes the sandbox when it exits — including on a failed
run. Verified after three consecutive runs (one with the race, one with a local
folder bug, one clean): `boat list` shows zero sandboxes every time. The proof
PNGs live in this folder; nothing else survives.
