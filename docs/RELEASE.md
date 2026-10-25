# Release guide (S13)

How a build gets from a release branch (`docs/GIT-STRATEGY.md`) to two files: one web zip and one Windows zip. The plan's rule is that every milestone has a playable URL and a Windows zip. The technical side is in `docs/GDD-tech.md` (section 16).

**Hosting (19 Oct, updated 22 Oct).** The contest does not require a playable link or any hosting (plan section 1, finding 11), and itch.io is on hold. Dennis chose on 22 Oct to host the web build himself behind Cloudflare's proxy, from a Docker image: see `docs/HOSTING.md` (the `Dockerfile` exports the game itself, or packs the web zip's contents). Nothing in the release pipeline depends on it: the web zip is a static site (unzip it and serve the folder from any web server; no special headers are needed because the build is single-threaded) and the Windows zip is a file you hand out. The itch.io steps below stay ready for when, or if, that is chosen.

## Release on GitHub (the usual way)

A release is a version tag on a release branch (`docs/GIT-STRATEGY.md` has the branches, the backport recipe and the settings). Once the release PR that sets `config/version` is merged into `release/X.Y`, Dennis tags its tip and pushes the tag:

```
git fetch origin
git tag -a v1.0.0 -m "SweClockers: The Game 1.0.0" origin/release/1.0     # v1.0.0-rc.1 for a candidate
git push origin v1.0.0
```

`.github/workflows/release.yml` does the rest in 5 to 10 minutes (the dry runs of the pull request that added it took 4 min 47 s and about 9 minutes): `tools/check_release_tag.sh` (right name, matching `config/version`, commit on `release/X.Y`), the pinned Godot and its web and Windows templates from `tools/docker/fetch_godot.py`, `tools/build.sh all`, `tools/check_all.sh`, `tools/pack_release.py`, then a GitHub Release named after the tag with the Windows zip (the exe inside), the web zip, `SHA256.txt` and `BUILD.txt`. A `-rc.N` tag is a pre-release. The same build runs without publishing for a pull request that changes the workflow and from the Actions tab (Release, Run workflow, any branch), and keeps its files as the run's artifact for 14 days. It does not run the Wine and browser smoke tests of `tools/release.sh`; run those on the downloaded zips when a release is for testers. A private repository's release files can only be downloaded by people with access to it.

## Make a release by hand

The same pipeline on your own machine, from a clean, committed tree on the commit you want to ship:

```
GODOT=/path/to/godot tools/release.sh        # Windows Git Bash: PYTHON=python GODOT=... tools/release.sh
```

It does, in order, and stops at the first failure:

1. `tools/build.sh all`: writes `data/build_info.cfg` (commit, date), imports, and exports the web and Windows presets into `build/`.
2. `tools/check_all.sh`: every `tools/check_*.gd`, the text rules and the sprite check (under 2 minutes; `--skip-checks` leaves them out).
3. `tools/pack_release.py`: checks the exports against itch.io's limits and writes `build/release/`:
   - `SweClockers_the_Game_web_v<version>_<commit>.zip`: `index.html` at the root, about 15 MB zipped.
   - `SweClockers_the_Game_windows_v<version>_<commit>.zip`: the one exe (the PCK is embedded), about 41 MB zipped.
   - `SHA256.txt` (`sha256sum -c SHA256.txt` verifies the zips) and `BUILD.txt` (version, commit, sizes, the exe's own hash).
4. `tools/smoke_release_web.cjs`: unpacks the web zip and plays it the way itch.io shows it: another origin, in a 960×540 iframe, no special headers. It checks the stamp, the canvas size, a key press and that a save survives a reload. Needs Node and the `playwright` package; skipped with a notice without them.
5. `tools/smoke_windows_wine.sh`, only where Wine is installed (`apt install wine64 xvfb libgl1-mesa-dri x11-utils`): boots the exe, records a frame and reads the window title.

A build from a dirty tree is refused (the stamp would name a commit that is not what was built). `ALLOW_DIRTY=1` packs it anyway and names the files `-dirty`; never upload those.

A second `release.sh` run in the same checkout needs a clean tree too. Godot used to write `.import` stubs next to `docs/screenshots/level-pass/*.png`; `docs/screenshots/.gdignore` (PR #141) stops that. `tools/perf_web.cjs` measures a web build's frame pacing and memory (section 16 of `docs/GDD-tech.md`); it is not part of `release.sh`.

## Build the Windows exe on your own machine

For a quick Windows build with no checks, tests, web export or zip (a build to play or to hand to a tester), run on Windows:

```
tools\build_windows.bat
tools\build_windows.bat -Godot "C:\Tools\Godot\Godot_v4.7.2-stable_win64.exe"
tools\build_windows.bat -Run
```

It is `tools/build_windows.ps1` (PowerShell; the `.bat` starts it with the execution policy bypassed for that one run, and keeps the window open when you double-click it) and does what `tools/build.sh windows` does without needing bash: stamps `data/build_info.cfg`, assembles the game text, imports the project and exports the "Windows Desktop" preset to `build\windows\SweClockers_the_Game.exe`, one file with the PCK embedded. It ends with the size, the version stamp and the SHA-256 of the exe. Logs of each step are in `build\logs\` (git-ignored). A build takes from about 20 seconds (measured on a Linux box) to a few minutes on a slower machine; the first one in a fresh checkout is the slowest because it imports every asset.

What it needs, and what it says when one is missing:

- **Godot 4.7.2.stable**, the standard build (not .NET), found through `-Godot`, then the `GODOT` environment variable (set it once with `setx GODOT "C:\Tools\Godot\Godot_v4.7.2-stable_win64.exe"` and open a new terminal), then `godot.exe` on PATH. Another version is refused, because the project is pinned (`-AnyVersion` overrides, for a look and not for a build you hand out).
- **The 4.7.2 export templates**, installed once in Godot: Editor, Manage Export Templates, Download and Install (or Install From File with `Godot_v4.7.2-stable_export_templates.tpz`). The script looks for `windows_release_x86_64.exe` in `%APPDATA%\Godot\export_templates\4.7.2.stable\` (and in `editor_data\` next to a self-contained Godot) and stops with the steps when it is not there. `-SkipTemplateCheck` skips the look if you keep them elsewhere.
- **Python 3** (standard library only) for `tools/check_strings.py`, which assembles `locale/strings.csv`. It tries `PYTHON` (`py -3` is fine), `py -3`, `python` and `python3`.
- **rcedit** is optional. Without it the exe works the same but has Godot's stock icon and file properties, and the script says so at the end (see "Exe icon and file properties" below; Godot 4.7.2 sets them itself).
- **Git** is optional. Without it, or in a folder that is not a clone, the stamp says commit `unknown`.

Close the game before building again: Windows will not let the script replace a running exe. `tools/release.sh` stays the way to make the files you upload (it also runs the checks and packs the zips). This script builds from the working tree, so a stamp that says "with uncommitted changes" is not a build to release.

## Version stamp

`config/version` in `project.godot` is `0.<milestone>.<n>`: `0.3.0` is the M3 slice, `0.3.1` a fix to it, `0.4.0` the M4 build, and `1.0.0` the first public release; from there `X.Y.Z` follows `docs/GIT-STRATEGY.md`, "Versions" (a minor adds something players notice, a patch is a fix only). Bump it in the change that precedes the release. `tools/build.sh` adds the commit in `data/build_info.cfg` (git-ignored, shipped through `include_filter`), and `Game.version_string()` turns the two into `v0.3.0 (1603fae)`, which shows in the Windows title bar and as the first `[Game]` line of the browser console. Ask bug reporters for that line. A run from the editor says `(dev)`. The title screen (S11) should show `Game.version_string()` too.

## The itch.io page (optional, the owner's account, once)

Nothing here can be done from a cloud session: it publishes under your account.

1. **Create the game.** Dashboard, Create new project. Kind of project: **HTML**. Pricing: No payments. Leave it a **Draft** until the checks below pass, then **Restricted** (only people with the private link, enough for the M3 share) and **Public** only when you decide to.
2. **Upload both zips** from `build/release/` (drag and drop, or `tools/itch_push.sh`, below).
   - Web zip: tick **This file will be played in the browser**.
   - Windows zip: tick **Windows**.
3. **Embed options** (shown once an upload is ticked as browser-playable): Embed in page, viewport **960 × 540** (an exact 3× of the 320×180 view; 1280 × 720 works too but needs a taller screen), **Fullscreen button** on, **Mobile friendly** off (there are no touch controls), **Automatically start on page load** off, scrollbars off, **SharedArrayBuffer support** off (the build is single-threaded).
4. **Page text.** Paste the Swedish text from `docs/STORE-PAGE-SV.md`. The Windows warning wording in it still has to be checked on a Swedish Windows install (its own `[CHECK]` note).
5. **Images.** The page needs a cover (630 × 500 recommended, 315 × 250 minimum) and screenshots. None is made yet; `build/release-check/release-1-iframe.png` from the smoke test is a stand-in screenshot.
6. **Before you share the link:** play the page once in the browser, on a different computer if you can, and run the Windows zip once (checklist below). Then set the page to Restricted or Public.

With butler (optional, and faster for later builds): install it, `butler login`, then `ITCH_TARGET=<user>/<slug> tools/itch_push.sh`. It pushes the channels `web` and `windows` with the version as the build label, after checking `SHA256.txt`. Tick "played in the browser" on the web upload once, in Edit game, Uploads: butler cannot set it. The page's visibility stays as you left it.

## Self-hosting with Docker

`docs/HOSTING.md` has the steps. In short: `.github/workflows/docker.yml` builds an nginx image that holds the web export (Godot 4.7.2 exports it inside the build) on every merge to `main` that changes the game and pushes it to `ghcr.io/therealscienta/sweclockers-the-game`; the server runs `docker compose pull && docker compose up -d`. The same image builds on your own machine with `tools/docker_build.sh`, or `WEB_SOURCE=prebuilt docker compose build` packs the unzipped web zip in `build/web`. A new cut is a new image, then a purge of Cloudflare's cache if the zone caches the game files.

## A Cloudflare Worker (optional, the owner's account)

A web zip opened from disk (`index.html` by double-click) shows a blank page, because the browser blocks the fetch of `index.wasm` and `index.pck` from `file://`, so a tester needs a link or a local web server. Cloudflare's static assets hold at most 25 MiB a file and `index.wasm` is about 38 MiB, so `tools/pack_cloudflare.py` packs a web zip (or folder) into `build/cloudflare/` with the wasm gzipped, and `tools/cloudflare/worker.js` serves it as `/index.wasm` with `Content-Encoding: gzip` (PR #148; not part of `release.sh`):

```
python3 tools/pack_cloudflare.py build/release/<web zip>
cd build/cloudflare
npx wrangler login      # once, in the browser, needs Node
npx wrangler deploy     # prints the workers.dev address
```

Open the address once and check the version on the title. A new cut needs the pack and the deploy again. The PR checked it in Wrangler's local runtime only, not with a real deploy; `docs/PLAYTEST-DEV.md` has the details.

## Windows checklist (the exe has only run under Wine in the cloud)

Extract the zip, then:

- Double-click the exe. SmartScreen shows "Windows har skyddat datorn" (checked on a Swedish Windows PC on 19 Oct; the page text matches). The buttons "Mer information" and "Kör ändå" match too. The browser's download warning ("Behåll") is not checked yet; fix the page text, not the code, if it differs.
- The title bar reads `SweClockers: The Game v0.3.0 (<commit>)` (`ui_title` and the version; the save folder below keeps `config/name`). The first screen is the title ("Tryck på valfri tangent", then Nytt spel, Inställningar and Om spelet); Nytt spel opens Startsidan with the HUD.
- Walk, talk (Z), open a door, win or lose one fight, quit and start again: the title offers Fortsätt, and it puts the mascot back on the tile they left. The save is `%APPDATA%\Godot\app_userdata\SweClockers the Game\save.json`.
- Inställningar has a Helskärm toggle (the only way into fullscreen; not run on Windows yet), and the volume sliders move the Music and SFX buses once S10 creates them. Maximizing the window scales in whole steps. The settings are in `settings.cfg` next to `save.json`.
- Open that folder and compare it with the store page (`docs/STORE-PAGE-SV.md`, "Windows säger att appen är okänd", step 3), which says the game writes only there: `save.json`, `settings.cfg`, `audio.cfg` (the two volumes), rotating `logs\godot*.log` files and a shader cache of about 1 MB. It is not a "small file": Godot adds the logs and the cache by itself, and the page lists them. Fix the page text, not the code, if the folder holds something else or the cache is much bigger, and note the folder's size.
- Note the graphics card and Windows version of the PC you tried it on.

## Exe icon and file properties

The Windows preset sets `application/modify_resources=true` and `application/icon="res://icon.svg"` (the pixel-art clock), so the exe shows it in Explorer and the taskbar, and its Properties say product name, description and version (`config/version`). Godot used to do this with `rcedit`, which only runs on Windows or under Wine, so the exporting machine needed it once. **Godot 4.7.2 writes the icon and the version resource itself** (checked 22 Oct on a Linux box with no rcedit setting, no Wine and no `rcedit` file: the exe's six `RT_ICON` images differ from the template's, and its version resource says `SweClockers: The Game`, `0.4.0.0`), which is why the release workflow installs neither. The steps below still work and are only needed for a Godot that does not:

- **Windows:** download `rcedit-x64.exe` from https://github.com/electron/rcedit/releases (v2.0.0, MIT), then Editor, Editor Settings, Export, Windows, Rcedit.
- **Linux or macOS:** the same file plus Wine (`apt install wine64`). Set Rcedit to the exe and Wine to `/usr/lib/wine/wine64`. A headless machine without the editor adds two lines under `[resource]` in `~/.config/godot/editor_settings-4.7.tres`: `export/windows/rcedit = "/path/to/rcedit-x64.exe"` and `export/windows/wine = "/usr/lib/wine/wine64"`. Make the Wine prefix once (`wineboot --init` under `xvfb-run`) before the first export.

Checked on 19 Oct with rcedit 2.0.0 (sha256 `3e7801db1a5edbec91b49a24a094aad776cb4515488ea5a4ca2289c400eade2a`) under Wine 9.0: six icon sizes (16 to 256 px) and the version resource are in the exe, and it still boots under `tools/smoke_windows_wine.sh`. How the icon looks in a real Explorer window is not checked.

## Known limits

- On a Godot older than 4.7.2 the exe's icon and file properties may need `rcedit` set up on the machine that exports (the section above). Without it the export still works and the exe keeps Godot's stock icon; `tools/pack_release.py` prints a notice and `BUILD.txt` says which it is.
- The exe is unsigned. The page explains the warning; the web build is the front door.
- A browser visitor with a save starts over with Nytt spel on the title (it asks first). `?new_game` and `?continue` in the page's URL skip the title; the play tests use them.
- The web build is about 45 MB unpacked (15 MB as a zip, mostly the engine's `index.wasm`), so a first load on a slow connection takes a while and shows Godot's loading bar. Browsers cache it after that.
