#!/usr/bin/env bash
# Boots build/windows/SweClockers_the_Game.exe under Wine on Linux with a virtual screen, records 90 frames through Godot's
# own movie writer and checks that the game reached [S2] ready with the version stamp. It proves the exe starts, reads its
# embedded PCK and renders with the Compatibility renderer (software GL). It is NOT a Windows test: real GPUs, SmartScreen,
# fullscreen and %APPDATA% saves only get tested on a Windows PC.
# Usage: tools/smoke_windows_wine.sh [outdir]     Needs: wine64 (apt install wine64), xvfb, libgl1-mesa-dri.
set -euo pipefail
cd "$(dirname "$0")/.."
out="$(realpath -m "${1:-build/release-check}")"
mkdir -p "$out/wine"; rm -f "$out"/wine/*
exe="$(realpath build/windows/SweClockers_the_Game.exe)"
WINE="$(command -v wine64 || echo /usr/lib/wine/wine64)"
export WINEPREFIX="${WINEPREFIX:-${HOME}/.wine-sweclockers}" WINEDEBUG=-all WINEARCH=win64
export LIBGL_ALWAYS_SOFTWARE=1
# A fresh prefix is made without the overrides below: with setupapi off, wineboot cannot finish setting it up.
[ -f "$WINEPREFIX/system.reg" ] || { timeout 180 xvfb-run -a "$WINE" wineboot --init >/dev/null 2>&1 || true; "$(dirname "$WINE")/wineserver" -w 2>/dev/null || true; }
# Containers have no HID devices: Wine's joypad stack (setupapi, winebus) crashes at start without these two off.
export WINEDLLOVERRIDES="setupapi=d;winebus.sys=d;winedbg.exe=d"
log="$out/wine/run.log"
timeout 240 xvfb-run -a -s "-screen 0 1280x720x24" "$WINE" "$exe" --fixed-fps 30 --write-movie "Z:$out/wine/f.png" --quit-after 90 -- --new-game >"$log" 2>&1 || { cat "$log" >&2; echo "WINE SMOKE FAIL: the exe did not run" >&2; exit 1; }
stamp="$(grep -m1 '^\[Game\] ' "$log" || true)"
grep -q '^\[S2\] ready' "$log" && [ -n "$stamp" ] && [ -s "$out/wine/f00000089.png" ] || { cat "$log" >&2; echo "WINE SMOKE FAIL: no [Game] line, [S2] ready or last frame" >&2; exit 1; }
cp "$out/wine/f00000089.png" "$out/wine-windows-exe.png"
echo "$stamp"
# The title bar carries the same stamp (read from the X window the exe opens; needs xwininfo, from x11-utils).
if command -v xwininfo >/dev/null; then
	title="$(timeout 120 xvfb-run -a -s "-screen 0 1280x720x24" bash -c '"$0" "$1" --quit-after 300 -- --new-game >/dev/null 2>&1 &
		for i in $(seq 1 30); do sleep 1; t="$(xwininfo -root -tree | grep -o "\"SweClockers: The Game[^\"]*\"" | head -1)"; [ -n "$t" ] && { echo "$t"; break; }; done; wait' "$WINE" "$exe" || true)"
	want="SweClockers: The Game ${stamp#\[Game\] }"; want="${want% Godot *}"
	[ "$title" = "\"$want\"" ] || { echo "WINE SMOKE FAIL: the window title is $title, expected \"$want\"" >&2; exit 1; }
	echo "window title $title"
fi
echo "WINE SMOKE PASS (the exe booted and drew a frame under Wine: $out/wine-windows-exe.png)"
