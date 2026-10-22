# Self-hosting the web build (Docker)

Dennis decided on 22 Oct to host the web build himself, on his own machine, with a reverse proxy on that host and Cloudflare's proxy in front. This is the one page for it. The image holds the web build and a small nginx; the reverse proxy and Cloudflare stay yours.

```
visitor --HTTPS--> Cloudflare --HTTPS (Full strict)--> reverse proxy on the host --HTTP--> container, 127.0.0.1:8080
```

| File | What it is |
|---|---|
| `Dockerfile`, `.dockerignore` | Builds the image. Godot at the version `project.godot` pins exports the web preset inside the build, then nginx serves the result. |
| `docker-compose.yml` | Runs it: port on `127.0.0.1`, read-only, no privileges. |
| `tools/docker/nginx.conf` | The server's headers, compression and cache rules. |
| `tools/docker_build.sh` | `docker compose build` with the commit stamp set from git. |
| `tools/docker/remote_unzip.py` | Fetches only the web templates out of Godot's 1.3 GB templates file during the build. |
| `tools/smoke_docker_web.cjs` | Plays the web build from a URL (the container or the live site) and checks the headers. |

## Quick start

Needs Docker 23 or later (BuildKit; Docker Desktop and recent Docker Engine have it) with the compose plugin.

```
tools/docker_build.sh          # the first build downloads Godot (about 100 MB) and its packages; later ones take about half a minute
docker compose up -d
docker compose ps              # "healthy" when it is up
```

Open `http://127.0.0.1:8080/`. The title shows `v0.4.0 (<commit>)`: ask bug reporters for that line.

Without bash (Windows PowerShell), set the stamp by hand: `$env:BUILD_COMMIT = (git rev-parse --short=7 HEAD); docker compose build; docker compose up -d`. A tree with uncommitted changes can add `$env:BUILD_DIRTY = "true"`. Without `BUILD_COMMIT` the title says `(unknown)`.

Settings come from the shell or a `.env` file next to `docker-compose.yml`, all optional:

| Variable | Default | |
|---|---|---|
| `GAME_PORT` | `8080` | The port on the host. |
| `GAME_BIND` | `127.0.0.1` | Who can reach that port. Keep it for a proxy on the same host; `0.0.0.0` opens it to the network. |
| `GAME_IMAGE` | `sweclockers-the-game:local` | The image name, e.g. a registry name if you push it. |
| `WEB_SOURCE` | `export` | `prebuilt` packs `build/web` instead of exporting in the build. |

### Without Godot in Docker

If the export is made elsewhere (`tools/build.sh web`, or the web zip from `tools/release.sh`), put it in `build/web` and pack it. Nothing else is downloaded and the build takes seconds:

```
unzip SweClockers_the_Game_web_v0.4.0_<commit>.zip -d build/web     # or: GODOT=... tools/build.sh web
WEB_SOURCE=prebuilt docker compose build && docker compose up -d
```

The stamp is then the one inside that export. The build stops with a message if `build/web` is not a Godot web export (it needs `index.html`, `index.js`, `index.wasm` and `index.pck`).

## The reverse proxy

Forward everything to `127.0.0.1:8080`. It has to pass the `Host` header and leave the response alone: no recompression (the files are already gzipped), and keep `Cache-Control` and `Content-Encoding`. Cloudflare's `CF-Connecting-IP` header passes through by default in Caddy and nginx, and the container logs the visitor's address from it when the request comes from a private address. Checked 22 Oct with Caddy 2 and nginx 1.30 in front of the container (reached by container name on a Docker network, the same HTTP hop).

Caddy (gets its own certificate; Let's Encrypt works behind Cloudflare's proxy, or use `tls /path/origin.pem /path/origin.key` for a Cloudflare Origin CA certificate):

```
game.example.com {
    reverse_proxy 127.0.0.1:8080
}
```

nginx (keep `proxy_http_version 1.1`: nginx's default of 1.0 gives the container no keep-alive; the container still gzips for an HTTP/1.0 proxy, which was checked):

```
server {
    listen 443 ssl;
    http2 on;
    server_name game.example.com;
    ssl_certificate     /etc/ssl/cloudflare/origin.pem;
    ssl_certificate_key /etc/ssl/cloudflare/origin.key;

    location / {
        proxy_pass http://127.0.0.1:8080;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}
```

A proxy that runs as a container can reach `web:8080` over a shared network instead of a host port: the compose file has the lines to uncomment. Traefik needs only the router rule for the host name and `loadbalancer.server.port=8080` (not tried here).

**TLS.** Visitors' TLS ends at Cloudflare, and Cloudflare reaches your proxy over HTTPS, so set SSL/TLS to **Full (strict)** and give the proxy a certificate Cloudflare accepts: a Let's Encrypt one, or a Cloudflare Origin CA certificate (SSL/TLS, Origin Server, Create Certificate; it is trusted only by Cloudflare and lasts up to 15 years). Leave "Flexible" out: it sends the traffic to your host in clear. The container itself speaks plain HTTP and should not be reachable from outside, which is why it is bound to `127.0.0.1`. If the proxy's port 443 is open to the internet, restricting it to [Cloudflare's address ranges](https://www.cloudflare.com/ips/) or turning on Authenticated Origin Pulls keeps a visitor from going around the proxy.

## Cloudflare settings

Cloudflare's own docs were not reachable from the machine this was written on, so these rest on search summaries of them, not on the pages: check each in the dashboard, and use the check below to see what the zone really does.

| Setting | Value | Why |
|---|---|---|
| DNS record | proxied (orange cloud) | Puts Cloudflare in front. |
| SSL/TLS, encryption mode | Full (strict) | See above. |
| Caching, Browser Cache TTL | Respect Existing Headers | The origin says `no-cache` on every file (below); this keeps the browser following that. |
| Speed, Rocket Loader | off | It rewrites how scripts load and can break Godot's loader. Also leave out any Worker or Transform Rule that touches the response body. |
| Compression | nothing to do | Cloudflare compresses `application/wasm` for visitors and keeps the origin's gzip when the visitor takes gzip. |

**Caching.** Cloudflare caches by file extension, and as far as the summaries say `.wasm` and `.pck` are not on its default list, so every first visit pulls about 17 MB (10 MB wasm and 6.5 MB pck, gzipped) from your host. That is fine for a trickle of testers. For the public vote, add a Cache Rule so the edge carries it: When the host is your game's and the path is `/index.wasm`, `/index.pck` or `/index.js`, Cache eligibility is Eligible for cache, Edge TTL is one hour (ignore the origin's header), and Browser TTL stays "respect origin". Then **purge the cache after each deploy** (Caching, Configuration, Purge Everything), or the edge keeps the old `index.pck` for up to that hour. The second request for a file should show `cf-cache-status: HIT`.

## Check it

```
curl -sI https://game.example.com/index.wasm -H 'Accept-Encoding: gzip' | grep -iE '^HTTP|content-(type|encoding|length)|cache-control|cf-cache-status'
NODE_PATH=$(npm root -g) node tools/smoke_docker_web.cjs https://game.example.com/ <the commit>
```

Expect `200`, `application/wasm`, a content encoding (`gzip`, or `br` or `zstd` if Cloudflare swaps it) and `no-cache`. The smoke test (Node and the `playwright` package; it works against `http://127.0.0.1:8080/` too) boots the game in Chromium, compares the version stamp with the commit you name, starts a new game and presses a key.

## Updating

```
git pull
tools/docker_build.sh && docker compose up -d     # recreates the container; the old image stays until: docker image prune
```

Then purge Cloudflare's cache if you added the rule, and look at the version on the title.

## What the server does

- **Plain HTTP on 8080**, nginx as a non-root user with a read-only filesystem (`/tmp` is the only writable path) and no capabilities. Logs go to the container's output (`docker compose logs -f web`).
- **Every file is `Cache-Control: no-cache`.** Godot's export names its files the same in every build, and `index.pck` changes with each game build, so nothing may be reused unchecked. nginx answers a returning browser's question from the file's `ETag` with a 304 and no body.
- **Gzip is made at build time.** `index.wasm` goes from 38 MiB to 9.6, `index.pck` from 7.2 MiB to 6.3 (a file that gains under 5% is left alone). nginx's `gzip_static` sends that file to a client that accepts gzip and the original to one that does not.
- **`application/wasm`** for the wasm (needed for the browser's streaming compile), `X-Content-Type-Options: nosniff`, a `Referrer-Policy`. Range requests work.
- **No COOP or COEP headers**: the web preset has `thread_support=false`, so the engine needs no SharedArrayBuffer. If that is ever turned on, add `add_header Cross-Origin-Opener-Policy "same-origin" always;` and `add_header Cross-Origin-Embedder-Policy "require-corp" always;` to the `server` block of `tools/docker/nginx.conf` (and make sure the proxy and any Cloudflare rule keep them).
- `/healthz` answers `ok` for the container's health check or a monitor.
- Nothing about framing, CSP or HSTS is set. Add `Content-Security-Policy: frame-ancestors ...` if the page is ever to be embedded only on a named site, and HSTS at Cloudflare.

## When the repo changes

- **Godot's version** is read from `engine_pin` in `project.godot`, so the image follows it. The project pins 4.7.2 and does not upgrade mid-project.
- **`world-1.0`** builds with this Dockerfile unchanged (checked 22 Oct at `c4b426b`: the same Godot, presets and `tools/build.sh`; `index.pck` 7.6 MB against 7.5 MB on main, same wasm; it boots to the title). It needs one thing from this change: `tools/build.sh` has to take `BUILD_COMMIT` and `BUILD_DIRTY`, or its image says `(unknown)` on the title. It gets them when this reaches `world-1.0` by a merge of `main`.
- **A new top-level folder the game reads at run time** has to be added to the allowlist in `.dockerignore` (it keeps `docs/` and the rest of `tools/` out of the build). A data file read at run time without an import already has to be in `include_filter` of the export presets, and `tools/check_s13.gd` fails on a miss.
- **A Cloudflare Tunnel** instead of the reverse proxy would be a `cloudflared` container next to this one, pointing its public hostname at `http://web:8080`. The image does not change.

## Troubleshooting

| Symptom | Likely cause |
|---|---|
| The loading bar stays, or the console says "expected magic word 00 61 73 6d" | Something between the container and the browser compressed `index.wasm` a second time or answered it with HTML: a Worker or Transform Rule on the zone, or a proxy that adds its own `Content-Encoding`. Run the `curl` above against the container and then against the site and compare. |
| The old game after a deploy | Cloudflare's edge still holds the old `index.pck` (purge it), or the browser has it (hard refresh). The title's version line says which build runs. |
| The title says `(unknown)` | Built without `BUILD_COMMIT`: use `tools/docker_build.sh`. |
| `COPY build/web` fails | `WEB_SOURCE=prebuilt` needs the export in `build/web`. |
| 502 from the proxy | The container is down or on another port: `docker compose ps`, `docker compose logs web`, and the proxy's upstream. |
| Port 8080 is taken | Set `GAME_PORT` and point the proxy at it. |
| Build cannot reach github.com | The build downloads Godot from `GODOT_BASE_URL` (default GitHub's releases) and the apt packages of the base image. Behind a mirror: `--build-arg GODOT_BASE_URL=...` with the same file layout, or `--build-arg BASE_IMAGE=...` for an image that has the packages. |
| No sound until a click | The browser's autoplay rule, not the host (`CLAUDE.md`, the audio lock). |

## Checked and not checked

Checked on 22 Oct in a Linux box with Docker 29: the image builds from a clean checkout (Godot 4.7.2 exports in the build, about 20 s after the first), `WEB_SOURCE=prebuilt` packs an export without touching Godot, the container is healthy under `docker compose` with a read-only filesystem and no capabilities, the response headers above (gzip, 304, range, the HTTP/1.0 case, the client address from `CF-Connecting-IP`), Caddy 2 and nginx 1.30 in front of it over TLS, and Chromium booting the game from the container to a new game with the stamp equal to the commit (`tools/smoke_docker_web.cjs`). The image is 188 MB; the build cache keeps about 0.8 GB for the Godot layer, which is why a second build is quick.

Not checked: a real Cloudflare zone (the SSL mode, the cache rule and the `cf-cache-status` values are from Cloudflare's documentation as summarised, not run), Docker Desktop on Windows, an arm64 host (the Dockerfile picks Godot's arm64 editor there, but only the file's existence was looked at), and Traefik.
