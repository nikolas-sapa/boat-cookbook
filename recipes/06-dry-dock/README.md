# ⚓ Recipe 06 — Dry Dock

> Docker *inside* a boat.dev sandbox: build and run a real container in a full
> VM — `docker build`, `docker run`, and a proven HTTP 200 — then sail it out
> over a token-gated HTTPS URL. Not a container-in-a-container trick: the
> sandbox **is** the VM, and Docker runs on it natively.

`boat.dev` sandboxes are full Ubuntu VMs, not stripped-down exec containers.
That means a real Docker daemon ships inside every sandbox, so you can build
images, run containers, map ports and `curl localhost` — the whole dry-dock
workflow you know from your own machine. Providers that only offer containers
inside containers cannot do this. Here it takes three commands.

## Ingredients

- A [boat.dev](https://boat.dev) account with the CLI signed in — check with `boat status` (expect `"loginState": "active"`)
- The `boat` CLI on your `PATH`: `curl -fsSL https://boat.dev/install | sh`
- Nothing else — Docker 29.7.0 is **already installed in the sandbox**; no
  `apt install`, no setup script. The only image file you need is the three-instruction
  [`Dockerfile`](Dockerfile) and its [`serve.py`](serve.py) in this directory.

## Prep time

Measured live on this machine, Standard plan, `default` (4 vCPU / 8 GB) VM, 2027-01-01:

| Moment | Measured |
|---|---|
| Sandbox boot (`boat new` → `state: ready`) | single-digit seconds (Docker daemon already up — first command on the box ran 11 s after creation, CLI round-trips included) |
| Docker server check (`docker version`) | **< 1 s** — server `29.7.0`, no install step |
| Cold `docker build` (pulls `python:3.12-alpine` from Docker Hub) | **7.72 s** (`real 0m7.718s`) |
| Warm rebuild (cached layers, code changed) | **1.40 s** (`real 0m1.396s`) |
| `docker run` + `curl localhost:8080` → HTTP 200 | ~1.5 s (request itself **0.001 s**) |
| Whole recipe, wall clock (create → delete) | **~90 s** |

## Cost per serving

Measured live via `boat usage` at the end of the run:

- **$0.00083** for **83 s** on a `default` machine (x1 rate, `secondsPerDollar: 100000`)
- That covers *everything*: the VM, the Docker daemon, the image pull over the
  network, the build, the running container and the HTTPS hosting.
- **Total for the whole recipe: under a tenth of a cent.** Deleting the sandbox
  stops the meter the same second; the image and container sink with it.

## Steps

All commands were run against sandbox `bx_cbvfa3fu`. Every output below was
captured from a real run on a signed-in account.

**1. Cast off — create the sandbox (Docker comes pre-installed):**

```sh
boat new --name d-dry-dock --ttl 1800 --json
# {"event":"created","id":"bx_cbvfa3fu",...}
# {"event":"state","id":"bx_cbvfa3fu","state":"ready"}
```

Copy this recipe's files up and confirm the daemon — no install, it's already
there:

```sh
boat push <ID> recipes/06-dry-dock        # -> {"files":2,"path":"~/06-dry-dock"}
boat exec <ID> docker version --format "{{.Server.Version}}"
# 29.7.0
```

**2. Build the image.** The Dockerfile is three instructions — `FROM python:3.12-alpine`,
`COPY serve.py`, and a `CMD` that runs it. Cold build, base image pulled from Docker Hub inside
the VM:

```sh
boat exec --timeout 300 <ID> bash -lc 'cd ~/06-dry-dock && time docker build -t dry-dock:latest .'
```

Captured (abridged — full BuildKit log in the run):

```
#2 [internal] load metadata for docker.io/library/python:3.12-alpine
#2 DONE 2.6s
#4 sha256:c6d93be100dd... 13.80MB / 13.80MB 0.4s done
#5 naming to docker.io/library/dry-dock:latest done
#5 unpacking to docker.io/library/dry-dock:latest 1.9s done
#5 DONE 2.2s

real    0m7.718s
```

A second build with only `serve.py` changed takes **1.40 s** — BuildKit
caches the base layers.

**3. Run the container and prove it serves.** Map 8080, then curl it from
inside the VM's localhost:

```sh
boat exec <ID> bash -lc 'docker run -d --name drydock -p 8080:8080 dry-dock:latest && sleep 1.5 && curl -s -i http://localhost:8080/'
```

Captured:

```
8943700befd99f5af7ff626c30f81be9c2ce26a229db2a4b1c1204e1ba57b4a5
HTTP/1.0 200 OK
Server: BaseHTTP/0.6 Python/3.12.16
Content-Type: application/json
Content-Length: 70

{"ship": "dry-dock", "container": "8943700befd9", "python": "3.12.16"}
```

`docker ps` confirms it, and so does a request from *inside* the container —
note the hostname: the JSON is being served by the container itself:

```sh
boat exec <ID> bash -lc 'docker ps --format "{{.Names}} | {{.Status}} | {{.Ports}}" && docker exec drydock wget -qO- http://127.0.0.1:8080/'
```

```
drydock | Up 1 second | 0.0.0.0:8080->8080/tcp, [::]:8080->8080/tcp
{"ship": "dry-dock", "container": "8943700befd9", "python": "3.12.16"}
```

> ⚠️ **Galley note:** from inside the Alpine container, `http://localhost:8080`
> failed with `connection refused` while `http://127.0.0.1:8080` worked —
> Alpine resolves `localhost` to `::1` first. Use the explicit IPv4 address in
> scripts.

**4. Sail it out — publish the container's port on a token-gated HTTPS URL,
straight from your laptop:**

```sh
boat host <ID> 8080
# {"url":"https://box-node-...-8080.on.boat.dev?_token=..."}
```

Then from your own machine (the first request 302s to set an auth cookie, so
follow it with a cookie jar):

```sh
curl -s -c jar -b jar -L "https://box-node-...-8080.on.boat.dev?_token=..."
```

Captured from the live run:

```
{"ship": "dry-dock", "container": "8943700befd9", "python": "3.12.16"}
HTTP 200 from my Mac
```

The chain is: your laptop → boat's HTTPS edge (token-checked) → the VM's
network → Docker's port mapping → the container. Every hop is real.

## Why this recipe matters

A sandbox VM runs its **own Docker daemon** (`docker version` answered before
any install), builds images from Docker Hub over an open network, maps ports,
and serves them on managed HTTPS URLs. If your workload needs nested
containers — CI runners, image builds, `docker-compose`, integration tests
against containerized services — a boat sandbox handles it like your own
machine would. Container-only providers have to fake this or refuse it.

## Leftovers

Clear the deck when the job is done — the container, the image, the meter:

```sh
boat exec <ID> docker rm -f drydock      # sink the container
boat exec <ID> docker rmi dry-dock:latest
boat delete <ID> --yes                   # scuttle the VM; billing stops at once
```

After the run that produced the output above, `boat list` showed **no
sandboxes left under this recipe's name** — the account was clean. If a run
crashed before cleanup, sweep up by hand:

```sh
boat list --json --all              # find strays: name, state, id
boat delete --yes <ID>              # sink one; the bill stops the same second
```

---

*Tested live on 2027-01-01, Standard plan, Docker 29.7.0 inside sandbox
`bx_cbvfa3fu`. Cold build 7.72 s, warm rebuild 1.40 s, HTTP 200 proven from the
VM, from inside the container, and from a laptop over HTTPS — total cost
$0.00083 for 83 s, all measured, none estimated.*
