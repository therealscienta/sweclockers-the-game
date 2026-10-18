# res://scripts/loc.gd
class_name Loc
extends RefCounted
## Text lookups on top of tr(). Conventions come from locale/README.md and docs/GDD-tech.md section 8:
## placeholders are {name} and filled with String.format, plurals are <key>_one and <key>_other,
## and a run of text boxes (or of bark variants) is <prefix>_1, <prefix>_2, ... without gaps.

const SERIES_MAX := 16

static var _placeholder: RegEx = RegEx.create_from_string("\\{[a-z_]+\\}")


## True when `key` has a translation. tr() returns the key itself for an unknown key.
static func has(key: String) -> bool:
	return not key.is_empty() and String(TranslationServer.translate(key)) != key


## tr(key).format(vars). Warns in debug builds when a placeholder is left unfilled.
static func text(key: String, vars: Dictionary = {}) -> String:
	var out := String(TranslationServer.translate(key))
	if not vars.is_empty():
		out = out.format(vars)
	if OS.is_debug_build() and _placeholder.search(out) != null:
		push_warning("Unfilled placeholder in %s: %s" % [key, out])
	return out


## Picks <prefix>_one for a count of exactly 1 and <prefix>_other for every other count (0 included).
## {n} is filled with the count; `vars` can add more.
static func plural(prefix: String, n: int, vars: Dictionary = {}) -> String:
	var merged := vars.duplicate()
	merged["n"] = n
	return text(prefix + ("_one" if n == 1 else "_other"), merged)


## The keys of a run of boxes or variants: `prefix` alone when it is a key, else prefix_1, prefix_2, ...
## up to the first gap. Empty when neither exists.
static func series(prefix: String) -> Array[String]:
	var keys: Array[String] = []
	if has(prefix):
		keys.append(prefix)
		return keys
	for i in range(1, SERIES_MAX + 1):
		var key := "%s_%d" % [prefix, i]
		if not has(key):
			break
		keys.append(key)
	return keys
