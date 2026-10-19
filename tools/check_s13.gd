# res://tools/check_s13.gd
extends SceneTree
## Headless S13 check (build and release). Run: godot --headless --path . --script res://tools/check_s13.gd
## Exits 1 and lists every failure; prints "S13 CHECK PASS" when all checks hold.
## It reads the version stamp (project.godot, data/build_info.cfg and what `Game` makes of it) and the export presets:
## both presets must ship the same non-imported data, and every file under data/ and assets/ that the editor loads
## without an import must be matched by `include_filter`, or the game works in the editor and breaks in the export.

const PRESETS_PATH := "res://export_presets.cfg"
## Resource types Godot packs on its own (all_resources); anything else under data/ or assets/ needs an import or a filter.
const SELF_PACKED: PackedStringArray = ["gd", "tscn", "tres", "res", "scn", "gdshader", "gdshaderinc"]
const SKIPPED: PackedStringArray = ["import", "uid", "md"]

var _failures: PackedStringArray = []
var _marks: PackedStringArray = []


func _initialize() -> void:
	await process_frame  # autoload _ready() has run after the first frame
	_stamp()
	_presets()
	_marks.append("end")
	if _marks != PackedStringArray(["stamp", "presets", "files", "end"]):
		_failures.append("a part ended early (marks: %s)" % ", ".join(_marks))
	if _failures.is_empty():
		print("S13 CHECK PASS")
		quit(0)
	else:
		for f in _failures:
			printerr("S13 CHECK FAIL: ", f)
		quit(1)


func _stamp() -> void:
	var game := root.get_node_or_null("Game")
	_expect(game != null, "Game autoload is registered")
	if game == null:
		return
	var version := str(ProjectSettings.get_setting("application/config/version", ""))
	var semver := RegEx.create_from_string("^\\d+\\.\\d+\\.\\d+$")
	_expect(semver.search(version) != null, "config/version is major.minor.patch (%s)" % version)
	_expect(version != "0.0.1", "config/version moved on from the S1 skeleton's 0.0.1")
	_expect(game.version == version, "Game.version is config/version")
	_expect(game.version_string() == "v%s (%s)" % [version, game.build_id], "Game.version_string() is 'v<version> (<build id>)' (%s)" % game.version_string())
	var id := RegEx.create_from_string("^([0-9a-f]{7}|unknown|dev)(\\+dirty)?$")
	_expect(id.search(game.build_id) != null, "Game.build_id is a short commit, unknown or dev (%s)" % game.build_id)
	# What the build script writes is what Game shows: a clean build, a dirty one, and no file at all.
	var path := "user://s13_build_info.cfg"
	for test in [["abc1234", false, "abc1234"], ["abc1234", true, "abc1234+dirty"]]:
		var info := ConfigFile.new()
		info.set_value("build", "commit", test[0])
		info.set_value("build", "dirty", test[1])
		info.save(path)
		_expect(game._load_build_id(path) == test[2], "build_info.cfg with dirty=%s shows %s (got %s)" % [test[1], test[2], game._load_build_id(path)])
	DirAccess.remove_absolute(path)
	_expect(game._load_build_id(path) == "dev", "no build_info.cfg shows dev")
	_marks.append("stamp")


func _presets() -> void:
	var cfg := ConfigFile.new()
	_expect(cfg.load(PRESETS_PATH) == OK, "export_presets.cfg loads")
	var web := _preset(cfg, "Web")
	var win := _preset(cfg, "Windows Desktop")
	_expect(not web.is_empty() and not win.is_empty(), "both presets exist: Web and Windows Desktop")
	if web.is_empty() or win.is_empty():
		_marks.append("presets")
		return
	_expect(cfg.get_value(web.section, "export_path", "") == "build/web/index.html", "Web exports to build/web/index.html (tools/build.sh and tools/pack_release.py read it)")
	_expect(cfg.get_value(win.section, "export_path", "") == "build/windows/SweClockers_the_Game.exe", "Windows exports to build/windows/SweClockers_the_Game.exe")
	_expect(cfg.get_value(web.section, "include_filter", "") == cfg.get_value(win.section, "include_filter", ""), "both presets have the same include_filter")
	_expect(cfg.get_value(web.options, "variant/thread_support", true) == false, "Web has no thread support (itch.io sends no COOP/COEP headers)")
	_expect(cfg.get_value(web.options, "variant/extensions_support", true) == false, "Web has no extension support")
	_expect(cfg.get_value(win.options, "binary_format/embed_pck", false) == true, "Windows embeds the PCK (one exe in the zip)")
	_expect(cfg.get_value(win.options, "binary_format/architecture", "") == "x86_64", "Windows is x86_64")
	var icon_path := str(cfg.get_value(win.options, "application/icon", ""))
	_expect(cfg.get_value(win.options, "application/modify_resources", false) == true and FileAccess.file_exists(icon_path), "Windows sets the exe icon and file properties (needs rcedit, see docs/RELEASE.md) from a file that exists: " + icon_path)
	_expect(not bool(cfg.get_value(web.section, "encrypt_pck", true)) and not bool(cfg.get_value(win.section, "encrypt_pck", true)), "neither preset encrypts the PCK")
	_marks.append("presets")
	var filters := PackedStringArray()
	for f in str(cfg.get_value(web.section, "include_filter", "")).split(","):
		filters.append(f.strip_edges())
	_expect("data/build_info.cfg" in filters, "include_filter lists data/build_info.cfg (the version stamp)")
	var unshipped := PackedStringArray()
	_scan("res://data", filters, unshipped)
	_scan("res://assets", filters, unshipped)
	_expect(unshipped.is_empty(), "every file under data/ and assets/ is imported, packed by Godot or matched by include_filter (not shipped: %s)" % ", ".join(unshipped))
	_marks.append("files")


## The section names of a preset and of its options, found by the preset's name.
func _preset(cfg: ConfigFile, preset_name: String) -> Dictionary:
	for section in cfg.get_sections():
		if section.begins_with("preset.") and not section.ends_with(".options") and cfg.get_value(section, "name", "") == preset_name:
			return {"section": section, "options": section + ".options"}
	return {}


func _scan(dir_path: String, filters: PackedStringArray, unshipped: PackedStringArray) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_scan(dir_path.path_join(sub), filters, unshipped)
	for file_name in dir.get_files():
		var ext := file_name.get_extension()
		var path := dir_path.path_join(file_name)
		if ext in SKIPPED or ext in SELF_PACKED or FileAccess.file_exists(path + ".import"):
			continue
		var rel := path.trim_prefix("res://")
		var matched := false
		for pattern in filters:
			if rel.match(pattern):
				matched = true
				break
		if not matched:
			unshipped.append(rel)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)
