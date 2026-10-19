#!/usr/bin/env bash
# One command from a clean commit to the two files that go on itch.io:
#   checks -> web and Windows export -> build/release/*.zip + SHA256.txt -> a smoke test of the unpacked web zip (and of the exe when Wine is installed).
# Usage: GODOT=/path/to/godot tools/release.sh [--skip-checks]
# Needs what tools/build.sh needs, plus Node and the `playwright` package for the web smoke (skipped with a notice when missing).
# On Windows (Git Bash) set PYTHON=python. The upload to itch.io is separate and is yours to run: tools/itch_push.sh, or the browser.
set -euo pipefail
cd "$(dirname "$0")/.."
PYTHON="${PYTHON:-python3}"
export PYTHON GODOT="${GODOT:-godot}"

if [ -n "$(git status --porcelain)" ] && [ "${ALLOW_DIRTY:-0}" != 1 ]; then
	echo "The tree has uncommitted changes, so the version stamp would name a commit that is not what was built. Commit first (ALLOW_DIRTY=1 overrides)." >&2
	exit 1
fi

mkdir -p build
tools/build.sh all >build/release-build.log 2>&1 || { tail -30 build/release-build.log >&2; exit 1; }   # also imports, which the checks need
if [ "${1:-}" != "--skip-checks" ]; then tools/check_all.sh; fi
"$PYTHON" tools/pack_release.py

# The web zip as itch.io would unpack it, played in an iframe on another origin.
zip="$(ls build/release/SweClockers_the_Game_web_*.zip)"
rm -rf build/release-check && mkdir -p build/release-check/web
"$PYTHON" -m zipfile -e "$zip" build/release-check/web
if command -v node >/dev/null && NODE_PATH="${NODE_PATH:-$(npm root -g)}" node -e 'require("playwright")' 2>/dev/null; then
	NODE_PATH="${NODE_PATH:-$(npm root -g)}" node tools/smoke_release_web.cjs build/release-check/web build/release-check
else
	echo "NOTICE: Node with the playwright package is missing, so the web zip was not played. Run tools/smoke_release_web.cjs build/release-check/web yourself." >&2
fi
if command -v wine64 >/dev/null || [ -x /usr/lib/wine/wine64 ]; then tools/smoke_windows_wine.sh; fi
echo "release ready: build/release/"
