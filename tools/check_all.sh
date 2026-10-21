#!/usr/bin/env bash
# Runs every headless check (tools/check_*.gd), the text rules, the dev log and token ledger entries, the sprite check, the world generator's check and the Leonardo cleanup check, and notes a stale route fixture. Prints one line each and exits 1 if any failed.
# Usage: GODOT=/path/to/godot tools/check_all.sh     (needs the import done once: tools/build.sh does it)
set -uo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
PYTHON="${PYTHON:-python3}"
failed=()

# A Godot check passes when it exits 0 and prints its PASS line (an error inside a --script can end it early with exit 0).
run() {  # name, pass-pattern or "-" for the exit code alone, command...
	local name="$1" pattern="$2"; shift 2
	local out
	out="$("$@" 2>&1)"; local code=$?
	if [ $code -eq 0 ] && { [ "$pattern" = "-" ] || grep -q "$pattern" <<<"$out"; }; then echo "ok    $name"; else echo "FAIL  $name"; echo "$out" | tail -15 >&2; failed+=("$name"); fi
}

for f in tools/check_*.gd; do
	run "$(basename "$f" .gd)" "CHECK PASS" "$GODOT" --headless --fixed-fps 60 --path . --script "res://$f"
done
run check_strings - "$PYTHON" tools/check_strings.py
run assemble_logs - "$PYTHON" tools/assemble_logs.py
run check_strings_houses - "$PYTHON" tools/check_strings.py --houses=tools/fixtures/houses/houses.csv --titles=tools/fixtures/houses/titles.csv
run forge_check - "$PYTHON" tools/forge.py --check
run build_world_check - "$PYTHON" tools/build_world.py --check
run check_leonardo "CHECK PASS" "$PYTHON" tools/check_leonardo.py
# The balance simulator reads tools/fixtures/route_typical.json, the route model's typical run. A fixture that is out of date only
# makes its numbers a little off, so it is a note and not a failure.
"$PYTHON" tools/route_model.py --check >/dev/null 2>&1 || echo "note  tools/fixtures/route_typical.json is out of date: $PYTHON tools/route_model.py --json > tools/fixtures/route_typical.json"

if [ ${#failed[@]} -gt 0 ]; then echo "CHECKS FAILED: ${failed[*]}"; exit 1; fi
echo "ALL CHECKS PASS"
