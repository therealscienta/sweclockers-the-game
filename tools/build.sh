#!/usr/bin/env bash
# Imports the project and exports the web and Windows builds into build/.
# Usage: GODOT=/path/to/godot tools/build.sh [web|windows|all]   (default: all)
# Needs Godot 4.7.2 (the pinned version) with its export templates installed.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
PYTHON="${PYTHON:-python3}"  # on Windows set PYTHON=python or PYTHON="py -3"
target="${1:-all}"

# Every data CSV (under data/ or assets/) needs a keep-importer stub, or Godot imports it as a translation.
for f in $(find data assets -name '*.csv'); do
	[ -f "$f.import" ] || { echo "missing $f.import: add the stub described in docs/GDD-tech.md" >&2; exit 1; }
done

mkdir -p build/web build/windows
touch build/.gdignore  # keeps the editor and the exporter out of build/

# The game text is assembled from locale/sections/ (the checker fails on any bad row); Godot imports the result.
$PYTHON tools/check_strings.py --assemble >/dev/null || { $PYTHON tools/check_strings.py >&2; exit 1; }

# A fresh clone logs harmless errors on the first import (the theme needs the font that is still
# importing), so import once quietly, then again to surface real problems.
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
"$GODOT" --headless --path . --import
case "$target" in
	web|all) "$GODOT" --headless --path . --export-release "Web" build/web/index.html ;;&
	windows|all) "$GODOT" --headless --path . --export-release "Windows Desktop" build/windows/SweClockers_the_Game.exe ;;
esac
echo "build done: $target"
