#!/usr/bin/env bash
# Pushes the two release zips of build/release/ to itch.io with butler. Run it yourself, never from CI: it publishes under your account.
# Usage: ITCH_TARGET=<itch user>/<game slug> tools/itch_push.sh [web|windows|all]      (default all)
# One-time: install butler (https://itch.io/docs/butler/), run `butler login`, create the game page first.
# Channels are `web` and `windows`. After the first push, open the page's Edit game > Uploads and tick "This file will be played in the browser"
# on the web upload (butler cannot set it). Each later push to the same channel replaces that upload; the page stays Draft, Restricted or Public as you left it.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${ITCH_TARGET:?set ITCH_TARGET to <itch user>/<game slug>, for example ITCH_TARGET=dennis/sweclockers-the-game}"
target="${1:-all}"
version="$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)"
(cd build/release && sha256sum -c SHA256.txt) || { echo "build/release does not match its SHA256.txt: run tools/release.sh again" >&2; exit 1; }
case "$target" in
	web|all) butler push build/release/SweClockers_the_Game_web_*.zip "$ITCH_TARGET:web" --userversion "$version" ;;&
	windows|all) butler push build/release/SweClockers_the_Game_windows_*.zip "$ITCH_TARGET:windows" --userversion "$version" ;;
esac
