# 03 · Preview Deck

> Show the deck to the fleet: a static site running inside a boat.dev
> sandbox, on a real public HTTPS URL — one command to serve, one to expose.

One script does everything: creates a sandbox with the site file already on
it, serves it with `python3 -m http.server`, exposes the port with
`boat host`, proves the public URL serves the page with curl (token-gated
and `--public` variants), screenshots the live URL from inside the sandbox,
prints measured time and cost.

## Ingredients

- A [boat.dev](https://boat.dev) account — `boat login` once
- The boat CLI — `curl -fsSL https://boat.dev/install | sh`
- Python 3 locally (only to parse JSON); everything else runs on the sandbox

## Prep time (measured)

Measured on a Standard plan, `default` machine (4 vCPU / 8 GB), January 2027:

| Step | Time |
|------|------|
| Sandbox ready, site file already on it (`--file` on create) | ~2 s |
| `python3 -m http.server` + `boat host` | ~1 s |
| curl proofs (gated + public) | <1 s |
| Playwright + Chromium install, screenshot of the live URL | 39 s |
| **Total local wall time** | **46 s** |

No Next.js, no build step — a static page and `http.server` boot in about a
second. If you must show a Next.js app, expect the `next build && next start`
leg to add minutes; the `boat host` part below is identical.

## Cost per serving (measured)

Measured with `boat usage <id> --json` on the test run:

```json
{"billingMultiplier":1,"dollars":0.00045,"running":true,"sandboxId":"bx_9btw67sm","sandboxType":"default","seconds":45,"secondsPerDollar":100000}
```

**$0.00045** for the whole run including the browser install. The URL stays
live as long as the sandbox does ($0.036/hour) — delete the sandbox when
you're done showing people.

## Steps

```console
$ cd recipes/03-preview-deck && ./serve.sh --keep
==> 1. Creating sandbox with the site file on it...
    sandbox id: bx_9btw67sm
==> 2. Serving on port 8000...
{"command":"python3 -m http.server 8000",...,"processId":7312,"success":true}
==> 3. Exposing port 8000 on a public HTTPS URL...
{"access":"private","isProtected":true,"port":8000,"sandboxId":"bx_9btw67sm","url":"https://box-node-c027c550cba57cf0-8000.on.boat.dev?_token=de0f...2f36&_generation=1"}
==> 4. Proving the URL serves the page (curl) ...
--- a) token-gated URL, browser-style: first visit stores the auth cookie...
first visit: HTTP 302 (302 = token gate, sets cookie)
--- b) same URL with the stored cookie, following redirects
with cookie: HTTP 200 in 0.239362s
--- c) body through the token-gated URL (page title)
<title>Preview Deck</title>
--- d) what a WRONG token gets you
HTTP 404
==> 5. Public (tokenless) variant for comparison...
--- f) --public URL, no token anywhere
HTTP 200 in 0.154569s
<title>Preview Deck</title>
==> 6. Screenshotting the public URL from inside the sandbox...
    shots/preview-deck.png: 30896 bytes
==> 7. Measuring cost...
{"billingMultiplier":1,"dollars":0.00045,"running":true,"sandboxId":"bx_9btw67sm","sandboxType":"default","seconds":45,"secondsPerDollar":100000}
==> total wall time (local): 46 s
```

Proof artifacts from that run: [`shots/preview-deck.png`](shots/preview-deck.png)
— a headless-Chromium screenshot of the live public URL showing
**"⚓ The Preview Deck … If you can read this, the public URL works."**

### Swap in your own site

The site is one file: [`index.html`](index.html). The create command uploads it
before the sandbox is even ready:

```bash
boat new --name b-preview-deck --ttl 1800 --json \
  --file /home/user/site/index.html=index.html
```

`--file SANDBOX_PATH=LOCAL_FILE` repeats — drop in a whole folder the same
way, or `boat files put` after boot. For a real Next.js app: `boat exec` runs
`npm ci && npm run build && npm start` on port 3000, then `boat host <id> 3000`.

### Serving on the port

The server runs detached so it survives the `boat exec` call:

```bash
boat exec <id> --detach --cwd site python3 -m http.server 8000
```

(`--detach` and `--timeout` are mutually exclusive — detached processes have
no timeout.)

### Exposing the port

```bash
boat host <id> 8000 --json        # token-gated URL (default)
boat host <id> 8000 --public --json   # no token at all
```

Both give a `*.on.boat.dev` HTTPS URL on Cloudflare, live until the sandbox
is deleted.

## The `?_token=` quirk (found live, documented honestly)

The token-gated URL **302-redirects on first visit and drops the `?_token=`
query param**. Measured response from the URL exactly as `boat host` printed
it:

```
HTTP/2 302
location: /
set-cookie: _port_auth=MQ.<opaque-token>; Path=/; Max-Age=604800; HttpOnly; Secure; SameSite=None; Partitioned
```

A browser handles this fine — the redirect sets a `_port_auth` cookie and the
page loads. Plain `curl` follows the redirect to `/` **without** the token
and gets a 404. What works:

1. **Browser-style curl** — one throwaway visit to store the cookie, then
   send it (what `serve.sh` does, HTTP 200):
   ```bash
   curl -sS -o /dev/null -c jar.txt "$URL"
   curl -sSL -b jar.txt "$URL"        # HTTP 200, page served
   ```
2. **`boat host --public`** — no token anywhere, plain 200 for curl and
   browsers alike. Fine for a demo; anyone with the URL gets in.
3. `Cookie: _token=<value>` alone is **not** reliable — we measured both 200
   and 404 with it on different runs. Use the cookie jar.

A wrong token (`Cookie: _token=deadbeef`) gets HTTP 404, so the gate does
fail closed. One more flake we hit: for a few seconds after (re-)registering
a port, the edge can 404 everything, `--public` included — wait a moment
and re-try before debugging your server.

## Leftovers

With `--keep` the sandbox stays up so you can open the URL. The bill ticks
at $0.036/hour until you delete it:

```bash
boat delete --yes <id>          # e.g. boat delete --yes bx_9btw67sm
```

Deleting the sandbox kills the server and takes the URL with it — that's the
whole cleanup. The screenshot in `shots/` is already on your machine.

---

*Served and screenshotted on a personal boat.dev account, Standard plan. Every
number in this README is from the real run whose proof sits in [`shots/`](shots/).*
