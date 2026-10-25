#!/usr/bin/env bash
# Takes the engine shots of the one-page visual profile and draws it: docs/VISUAL-PROFILE.png (the rules beside it are
# docs/VISUAL-PROFILE.md). Run it again after an art change that the profile shows, and commit the new PNG.
# Usage: GODOT=/path/to/godot tools/visual_profile.sh   (needs xvfb-run, Pillow and the pinned Godot; about two minutes)
# The shots land in build/visual-profile/ (git-ignored); `tools/visual_profile.py --shots <dir>` redraws from them alone.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
PYTHON="${PYTHON:-python3}"
SHOTS="${SHOTS:-build/visual-profile}"

# The game text is assembled and imported first: a fresh clone has neither.
$PYTHON tools/check_strings.py --assemble >/dev/null
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true

mkdir -p "$SHOTS/rooms"
shoot() {
	local script="$1"
	shift
	xvfb-run -a "$GODOT" --path . --rendering-method gl_compatibility --script "res://tools/$script" -- "$@" >/dev/null 2>&1
}
shoot shoot_map.gd --out="$SHOTS/map.png"
shoot shoot_room.gd --out="$SHOTS/rooms" --wait=11 S1 M1 F1 D1 G1 K1 O1 D1@12,4
for part in title talk battle; do
	shoot shoot_profile.gd --out="$SHOTS" "$part"
done
$PYTHON tools/visual_profile.py --shots "$SHOTS" --out docs/VISUAL-PROFILE.png
