#!/usr/bin/env bash
# Runs every headless check (tools/check_*.gd), the text rules, the sprite check and the Leonardo cleanup check. Prints one line each and exits 1 if any failed.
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
run forge_check - "$PYTHON" tools/forge.py --check
run check_leonardo "CHECK PASS" "$PYTHON" tools/check_leonardo.py

if [ ${#failed[@]} -gt 0 ]; then echo "CHECKS FAILED: ${failed[*]}"; exit 1; fi
echo "ALL CHECKS PASS"
