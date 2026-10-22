# Self-hosting the web build (Docker)

Dennis decided on 22 Oct to host the web build himself: on his own machine, with an nginx reverse proxy on that host and Cloudflare's proxy in front. A GitHub Actions workflow builds the image and publishes it to GitHub's container registry (ghcr.io), and the server pulls it. This is the one page for all of it.

```
visitor --HTTPS--> Cloudflare --HTTPS (Full strict)--> nginx on the host --HTTP--> container, 127.0.0.1:8080
```

| File | What it is |
|---|---|
| `.github/workflows/docker.yml` | Builds the image for amd64 and arm64 and pushes it to `ghcr.io/therealscienta/sweclockers-the-game` from `main`. |
| `Dockerfile`, `.dockerignore` | Builds the image. Godot at the version `project.godot` pins exports the web preset inside the build, then nginx serves the result. |
| `docker-compose.yml` | Runs it: port on `127.0.0.1`, read-only, no privileges. |
| `tools/docker/nginx.conf` | The container's headers, compression and cache rules. |
| `tools/docker_build.sh` | `docker compose build` with the commit stamp set from git, for building on your own machine. |
| `tools/docker/fetch_godot.py` | Installs the pinned Godot editor in the build (checksum checked) and fetches only the web templates out of Godot's 1.3 GB templates file. Python's standard library only. |
| `tools/docker/check_headers.sh` | Checks a URL's headers with curl alone (the container or the live site). |
| `tools/smoke_docker_web.cjs` | Plays the web build from a URL in Chromium and checks the headers and the version stamp. |

## Run it from the registry

The image is published by the workflow whenever something the image is made of changes on `main`: `ghcr.io/therealscienta/sweclockers-the-game:main` moves with `main`, and `:sha-<commit>` never moves (pin one for a rollback). The title shows `v0.4.0 (<commit>)`: ask bug reporters for that line. The first image exists after the first merge to `main` that follows this setup (Actions tab, "Docker image"; Packages on the repo's page).

**Once, on the server.** The repository is private, so the package is too. Create a classic personal access token with only the `read:packages` scope (GitHub, Settings, Developer settings, Tokens (classic)) and log in with it:

```
echo "<the token>" | docker login ghcr.io -u <your GitHub login> --password-stdin
```

Or open the package's settings on GitHub and make it public, and no login is needed. The game is public once it is hosted anyway, but the image also holds it before you announce it, so that is yours to weigh.

Then put `docker-compose.yml` and a `.env` next to each other on the server (the file is all it needs when it only pulls; no clone):

```
GAME_IMAGE=ghcr.io/therealscienta/sweclockers-the-game:main
```

```
docker compose pull
docker compose up -d
docker compose ps              # "healthy" when it is up
```

To update, run the same two commands (`pull`, `up -d`); `up -d` recreates the container only when the image changed. To roll back, set `GAME_IMAGE` to an older `:sha-...` tag and run them again. Add the settings below to the same `.env` as needed. They are all optional:

| Variable | Default | |
|---|---|---|
| `GAME_IMAGE` | `sweclockers-the-game:local` | The image to run (and the name a local build gets). |
| `GAME_PORT` | `8080` | The port on the host. |
| `GAME_BIND` | `127.0.0.1` | Who can reach that port. Keep it for a proxy on the same host; `0.0.0.0` opens it to the network. |
| `WEB_SOURCE` | `export` | Local builds only: `prebuilt` packs `build/web` instead of exporting in the build. |

## Build it on your own machine

Needs Docker 23 or later (BuildKit; Docker Desktop and a recent Docker Engine have it) with the compose plugin.

```
tools/docker_build.sh          # the first build downloads Godot (about 100 MB) and its packages; later ones take about half a minute
docker compose up -d
```

Without bash (Windows PowerShell), set the stamp by hand: `$env:BUILD_COMMIT = (git rev-parse --short=7 HEAD); docker compose build; docker compose up -d`. A tree with uncommitted changes can add `$env:BUILD_DIRTY = "true"`. Without `BUILD_COMMIT` the title says `(unknown)`.

If the export is made elsewhere (`tools/build.sh web`, or the web zip from `tools/release.sh`), put it in `build/web` and pack it. Nothing is downloaded and the build takes seconds:

```
unzip SweClockers_the_Game_web_v0.4.0_<commit>.zip -d build/web     # or: GODOT=... tools/build.sh web
WEB_SOURCE=prebuilt docker compose build && docker compose up -d
```

The stamp is then the one inside that export. The build stops with a message if `build/web` is not a Godot web export (it needs `index.html`, `index.js`, `index.wasm` and `index.pck`).

## The nginx proxy

Forward everything to `127.0.0.1:8080`, with the certificate of the host name, in a server block of its own:

```
server {
    listen 80;
    server_name game.example.com;
    return 301 https://$host$request_uri;
}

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

The rules for a proxy here: pass `Host`; leave the response alone (no `gzip`, `sub_filter` or `add_header` on this location: the files are already gzipped, and an `add_header` there would not replace the container's `Cache-Control` but sit next to it); keep `proxy_http_version 1.1` (nginx's default of 1.0 gives the container no keep-alive; it still gzips for an HTTP/1.0 proxy, which was checked). nginx passes Cloudflare's `CF-Connecting-IP` header on by itself, and the container logs the visitor's address from it when the request comes from a private address (the proxy on the same host is one). `http2 on;` is the syntax of nginx 1.25.1 and later; older ones write `listen 443 ssl http2;`. The `location` block was checked with nginx 1.30 in front of the container over TLS (and Caddy 2 with a plain `reverse_proxy 127.0.0.1:8080`), and the whole example passes `nginx -t`.

**TLS.** Visitors' TLS ends at Cloudflare, and Cloudflare reaches your nginx over HTTPS, so set SSL/TLS to **Full (strict)** and give nginx a certificate Cloudflare accepts: a Cloudflare Origin CA certificate (SSL/TLS, Origin Server, Create Certificate; it is trusted only by Cloudflare and lasts up to 15 years) or a Let's Encrypt one. Leave "Flexible" out: it sends the traffic to your host in clear. The container itself speaks plain HTTP and should not be reachable from outside, which is why it is bound to `127.0.0.1`. If port 443 is open to the internet, restricting it to [Cloudflare's address ranges](https://www.cloudflare.com/ips/) in the firewall, or turning on Authenticated Origin Pulls (`ssl_client_certificate` and `ssl_verify_client on` in the server block, with the certificate Cloudflare publishes), keeps a visitor from going around the proxy.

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
tools/docker/check_headers.sh https://game.example.com/
NODE_PATH=$(npm root -g) node tools/smoke_docker_web.cjs https://game.example.com/ <the commit>
```

The first needs only curl: the page and the engine files come back, `index.wasm` is `application/wasm` and compressed (`gzip`, or `br` or `zstd` if Cloudflare swaps it), and nothing is reused without asking. The second (Node and the `playwright` package) boots the game in Chromium, compares the version stamp with the commit you name, starts a new game and presses a key. Both work against `http://127.0.0.1:8080/` too.

## What the server does

- **Plain HTTP on 8080**, nginx as a non-root user with a read-only filesystem (`/tmp` is the only writable path) and no capabilities. Logs go to the container's output (`docker compose logs -f web`).
- **Every file is `Cache-Control: no-cache`.** Godot's export names its files the same in every build, and `index.pck` changes with each game build, so nothing may be reused unchecked. nginx answers a returning browser's question from the file's `ETag` with a 304 and no body.
- **Gzip is made at build time.** `index.wasm` goes from 38 MiB to 9.6, `index.pck` from 7.2 MiB to 6.3 (a file that gains under 5% is left alone). nginx's `gzip_static` sends that file to a client that accepts gzip and the original to one that does not.
- **`application/wasm`** for the wasm (needed for the browser's streaming compile), `X-Content-Type-Options: nosniff`, a `Referrer-Policy`. Range requests work.
- **No COOP or COEP headers**: the web preset has `thread_support=false`, so the engine needs no SharedArrayBuffer. If that is ever turned on, add `add_header Cross-Origin-Opener-Policy "same-origin" always;` and `add_header Cross-Origin-Embedder-Policy "require-corp" always;` to the `server` block of `tools/docker/nginx.conf` (and make sure the proxy and any Cloudflare rule keep them).
- `/healthz` answers `ok` for the container's health check or a monitor.
- Nothing about framing, CSP or HSTS is set. Add `Content-Security-Policy: frame-ancestors ...` if the page is ever to be embedded only on a named site, and HSTS at Cloudflare.

## The workflow

`.github/workflows/docker.yml` has three triggers. A push to `main` that changes something the image is made of (the game's folders, `project.godot`, the export presets, the Docker files) builds the image, runs it and checks its headers with `tools/docker/check_headers.sh`, then pushes `:main` and `:sha-<commit>` for both amd64 and arm64. A pull request that touches only the Docker files (`Dockerfile`, `tools/docker/`, the workflow, `tools/build.sh`) does the build and the check and pushes nothing; a pull request that changes the game itself does not build the image, to spare Actions minutes. The Actions tab can also run it by hand. A newer push to the same branch cancels the older run, so a burst of merges builds once. It signs in with the workflow's own token (`packages: write`), so there is no secret to set. Layers are cached between runs, which keeps the Godot download out of most builds; a run takes under two minutes (1 min 46 s on the pull request, with the GitHub cache for the Godot layer empty), and every merge to `main` that changes the game spends them. The first run on `main` starts with an empty cache too, because a pull request's cache is not readable from `main`.

## When the repo changes

- **Godot's version** is read from `engine_pin` in `project.godot`, so the image follows it. The project pins 4.7.2 and does not upgrade mid-project.
- **`world-1.0`** builds with this Dockerfile unchanged (checked 22 Oct at `c4b426b`: the same Godot, presets and `tools/build.sh`; `index.pck` 7.6 MB against 7.5 MB on main, same wasm; it boots to the title). It needs one thing from this change: `tools/build.sh` has to take `BUILD_COMMIT` and `BUILD_DIRTY`, or its image says `(unknown)` on the title. It gets them when this reaches `world-1.0` by a merge of `main`. The workflow runs on `main` only; to publish a `world-1.0` image once `main` is merged into it, run the workflow by hand from that branch (it tags it `:world-1.0` and `:sha-...`).
- **A new top-level folder the game reads at run time** has to be added to the allowlist in `.dockerignore` and to the `paths` in the workflow. A data file read at run time without an import already has to be in `include_filter` of the export presets, and `tools/check_s13.gd` fails on a miss.
- **A Cloudflare Tunnel** instead of the nginx proxy would be a `cloudflared` container next to this one, pointing its public hostname at `http://web:8080`. The image does not change.

## Troubleshooting

| Symptom | Likely cause |
|---|---|
| The loading bar stays, or the console says "expected magic word 00 61 73 6d" | Something between the container and the browser compressed `index.wasm` a second time or answered it with HTML: a Worker or Transform Rule on the zone, or a proxy location that adds its own `Content-Encoding`. Run `tools/docker/check_headers.sh` against the container and then against the site and compare. |
| The old game after a deploy | Cloudflare's edge still holds the old `index.pck` (purge it), or the browser has it (hard refresh), or `docker compose pull` did not run. The title's version line says which build runs. |
| `docker pull` says `unauthorized` or `denied` | Not logged in to ghcr.io, or the token lacks `read:packages`, or its owner cannot see the repository. |
| `manifest unknown` or `not found` | The workflow has not pushed that tag yet: see the Actions tab, and remember it runs on `main` only. |
| The title says `(unknown)` | A local build without `BUILD_COMMIT`: use `tools/docker_build.sh`. |
| `COPY build/web` fails | `WEB_SOURCE=prebuilt` needs the export in `build/web`. |
| 502 from nginx | The container is down or on another port: `docker compose ps`, `docker compose logs web`, and the `proxy_pass` port. |
| Port 8080 is taken | Set `GAME_PORT` and point `proxy_pass` at it. |
| A build cannot reach github.com | The build downloads Godot from `GODOT_BASE_URL` (default GitHub's releases, `<version>-<release>/` folders). Behind a mirror: `--build-arg GODOT_BASE_URL=...` with the same file layout. The base image (`BASE_IMAGE`, `python:3.12-slim-bookworm`) only needs Python 3 and bash. |
| The build log shows many `ERROR: Unable to load fontconfig` lines | Harmless: the base image has no fontconfig, Godot cannot look for system fonts, and the game draws its own font. The export is the same as one made with it (checked: the same size, and two builds differ by the same few hundred bytes whichever base they use). |
| No sound until a click | The browser's autoplay rule, not the host (`CLAUDE.md`, the audio lock). |

## Checked and not checked

Checked on 22 Oct in a Linux box with Docker 29: the image builds from a clean checkout with no cache in 38 s (Godot 4.7.2 downloads and exports in the build; about 20 s with the Godot layer cached), `WEB_SOURCE=prebuilt` packs an export without touching Godot, the container is healthy under `docker compose` with a read-only filesystem and no capabilities, the response headers above (gzip, 304, range, the HTTP/1.0 case, the client address from `CF-Connecting-IP`), nginx 1.30 and Caddy 2 in front of it over TLS, `tools/docker/check_headers.sh` against it, and Chromium booting the game from the container to a new game with the stamp equal to the commit (`tools/smoke_docker_web.cjs`). The image is 188 MB; the build cache keeps about 0.8 GB for the Godot layer, which is why a second build is quick. The workflow file passes `actionlint`, and its build, header check and amd64 and arm64 builds ran green on the pull request that adds it.

Not checked: the push to ghcr.io (it happens for the first time on the merge to `main`), the arm64 image (CI builds it; nothing ran it, but its layers are the same files and the official arm64 nginx), a pull from a private package on your server, a real Cloudflare zone (the SSL mode, the cache rule and the `cf-cache-status` values are from Cloudflare's documentation as summarised, not run), and Docker Desktop on Windows.
