# 📡 Recipe 11 — Ship to Signal

> Two sandboxes in the cloud, talking to each other over the public internet:
> one runs a tiny JSON API and publishes a port, the other finds it by URL and
> gets a real answer. No local port-forwards, no tokens — just two machines
> rendezvous through HTTPS.

Two sandboxes: **A** serves a JSON API and publishes port 8080 with
`boat host --public`; **B** (created afterwards, on a different node) calls A's
public URL with `curl`. Along the way: first-request latency, connect time,
and what the meter says for both.

## Ingredients

- A [boat.dev](https://boat.dev) account with the CLI signed in — check with `boat status` (expect `"loginState": "active"`)
- Two sandboxes (the CLI creates them below)
- Nothing else — `curl` ships inside the sandbox image

## Prep time (measured)

Measured on this machine, Standard plan, `default` (4 vCPU / 8 GB) machines, 2027-01-01:

| Moment | Measured |
|---|---|
| Sandbox A boot (`boat new` → ready) | ~3 s |
| `boat host 8080 --public` (publish URL) | < 1 s |
| First request, B → A over the public internet | **0.50 s total** (0.01 s TCP connect) |
| Whole demo, wall clock | ~35 s |

## Cost per serving (measured)

- Sandbox A (API server, lived 25 s): **$0.00024**
- Sandbox B (client, lived 8 s): **$0.00007**
- **Total for the whole recipe: $0.00031.** Delete the sandboxes and the meter stops.

## Steps

**1. Cast off — boot the server sandbox and start a tiny JSON API on port 8080:**

```sh
boat new --name ship-to-signal-a --ttl 60 --json
# {"event":"created","id":"bx_...","ttlSeconds":60,...}
```

Then `boat ssh <id>` in (or pipe a script over `boat ssh <id> -- sh`) and write
this little stdlib-only API as `/home/user/api.py`:

```python
from http.server import BaseHTTPRequestHandler, HTTPServer
import json, time

START = time.time()

class H(BaseHTTPRequestHandler):
    def do_GET(self):
        body = json.dumps({
            "message": "ahoy from sandbox A",
            "path": self.path,
            "uptime_s": round(time.time() - START, 3),
        }).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

HTTPServer(("0.0.0.0", 8080), H).serve_forever()
```

Run it in the background: `nohup python3 /home/user/api.py > /home/user/api.log 2>&1 &`

**2. Publish the port — one command, stable HTTPS URL:**

```sh
boat host <idA> 8080 --public --title "ship-to-signal API"
# {"access":"public","isProtected":false,"port":8080,
#  "url":"https://box-node-...-8080.on.boat.dev"}
```

`--public` means no token or cookie: anyone with the URL can call it while the
sandbox lives. The default (`--private`) is token-gated instead. Note the URL
rides on the **sandbox's** node (`box-node-…`), not a shared proxy — DNS for a
brand-new node name may take a few seconds to resolve on the very first
request from a fresh machine.

**3. Boot the client sandbox and call A over the public internet:**

```sh
boat new --name ship-to-signal-b --ttl 60 --json
time boat ssh <idB> -- 'curl -sS -w "\nHTTP %{http_code}, total %{time_total}s\n" \
  https://box-node-...-8080.on.boat.dev/'
```

Captured from the live run:

```
{"message": "ahoy from sandbox A", "path": "/", "uptime_s": 12.6}
HTTP 200, total 0.495595s
```

HTTP 200, half a second, machine-to-machine through the public internet. From
the Mac the same URL answered in 0.74 s on the first request (DNS + TLS cold);
the sandbox-to-sandbox hop landed at 0.50 s with a 10 ms TCP connect — both
nodes sit on boat's own network.

**4. Read the meter, then sink both ships:**

```sh
boat usage <idA>   # {"dollars":0.00024,"seconds":24,...}
boat usage <idB>   # {"dollars":0.00007,"seconds":7,...}
boat delete <idA> --yes
boat delete <idB> --yes
```

## Watch out for

- **`--public` is public.** No token, no cookie, allowlist only. Fine for a
  demo; use the default token-gated hosting (`boat host <id> <port>` without
  `--public`) for anything you wouldn't paste on a billboard.
- **DNS on a first visit.** The very first request to a freshly minted
  `*-8080.on.boat.dev` name can stall while DNS propagates; the second request
  is instant. Retry once before suspecting the API.
- **Firewall allowlist.** The managed HTTPS allowlist still applies to hosted
  ports — a port your sandbox's policy blocks won't serve, published or not.
- **Bind to `0.0.0.0`, not `localhost`.** The host relay forwards to the port,
  but the server itself must listen on all interfaces for the publish to
  reach it from outside.

## Leftovers

- `boat host <id> <port>` without `--public` gives a token-gated URL — same
  flow, one `Authorization` cookie in front of it.
- `boat share <id>` opens a sandbox to org teammates without any public URL.
- Recipe 01 ([../01-first-catch](../01-first-catch)) covers the single-sandbox
  basics this recipe builds on.
