# res://scripts/autoload/save.gd
extends Node
## The one save slot, user://save.json (docs/GDD-systems.md section 10). `Profile` supplies Likes, Points, HP, the flags
## and the playtime, the overworld in group "overworld" supplies the position, and any other system that has state to
## keep (S4's repeat counters and Repel, S7 stage clears, S8 payouts, S9 inventory, equipment and market) registers a section.
##
## Autosave: `autosave()` is cheap and can be called from anywhere; calls inside one frame become one write, and it does
## nothing until a game runs (`Profile.in_game`), so test scenes and checks never write a save by accident.

signal saved
## Emitted after `load_game()` has put everything back, before the caller restores the overworld from `position`.
signal loaded

enum Problem { NONE, MISSING, CORRUPT, NEWER, OLDER }

const TMP_SUFFIX := ".tmp"
const BAD_SUFFIX := ".bad"

## Headless runs (the tools/check_*.gd scripts) get their own file, so they never touch a player's save; a check that
## tests saving sets its own path.
var path := "user://save.json"
## Why the last `load_game()` failed.
var error := Problem.NONE
## The position block of the last write or load: the overworld snapshot ({room, col, row, facing, collected}). A mode
## that is not the overworld (a battle) leaves the overworld in the tree, so the snapshot stays right while it runs.
var position: Dictionary = {}

var _sections: Dictionary[String, Dictionary] = {}
var _pending := false


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		path = "user://save_headless.json"


## Registers a section of the save under the top-level key `section` (use the GDD names: inventory, equipment, payouts,
## stage_clears, encounters, market). `collect` returns a JSON-friendly value; `apply` gets the saved value, or
## null when the file has none (a new game, or an older save), and must then reset to its default.
func register(section: String, collect: Callable, apply: Callable) -> void:
	if section in ["version", "likes", "points", "hp", "playtime_sec", "flags", "rest", "position"]:
		push_error("'%s' is a key of the save itself." % section)
		return
	_sections[section] = {"collect": collect, "apply": apply}


## Drops a section (a system that is going away, such as a Session that ends, must not leave callables behind).
func unregister(section: String) -> void:
	_sections.erase(section)


func has_save() -> bool:
	return FileAccess.file_exists(path)


## Schedules a write for the end of this frame. A no-op while no game runs.
func autosave() -> void:
	if not Profile.in_game or _pending:
		return
	_pending = true
	_flush.call_deferred()


## Writes the file now; `silent` skips the `saved` signal, so no toast (a new game's first save). The data goes to a
## temporary file first and replaces the save by a rename, so a tab closed in the middle of a write leaves the previous
## save whole.
func write(silent := false) -> bool:
	var tmp := path + TMP_SUFFIX
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		push_error("Cannot write %s (error %d)" % [tmp, FileAccess.get_open_error()])
		return false
	file.store_string(JSON.stringify(to_dict(), "\t", false))  # insertion order, so `version` stays first
	file.close()
	if DirAccess.rename_absolute(tmp, path) != OK:
		push_error("Cannot replace %s" % path)
		return false
	if not silent:
		saved.emit()
	return true


func to_dict() -> Dictionary:
	_capture_position()
	var data := Profile.to_dict()
	data["version"] = Game.const_int("SAVE_VERSION")
	data["position"] = position.duplicate(true)
	for section in _sections:
		data[section] = _sections[section].collect.call()
	# `version` first in the file, as docs/GDD-tech.md section 8 asks.
	var ordered := {"version": data["version"]}
	ordered.merge(data)
	return ordered


## What `load_game()` would say about the file, without loading it or moving it: NONE for a save this build reads, MISSING,
## CORRUPT, NEWER (written by a newer build) or OLDER (written by an older one). The title asks it before it offers Fortsätt.
func inspect() -> Problem:
	return _read().problem as Problem


## Reads the save into `Profile` and the registered sections. False with `error` set when there is no usable file; a
## file that cannot be read is moved to `.bad` so the next autosave does not overwrite it. A save from another version
## is refused and kept: the caller starts a new game, which replaces the file (`Session.new_game` deletes it).
func load_game() -> bool:
	var read := _read()
	error = read.problem as Problem
	if error == Problem.CORRUPT:
		return _reject(Problem.CORRUPT)
	if error != Problem.NONE:
		return false
	var data: Dictionary = read.data
	# The sections come first: the bag sets the gear bonus, and Profile clamps the saved HP to a maximum that includes it.
	for section in _sections:
		_sections[section].apply.call(data.get(section))
	Profile.from_dict(data)
	var saved_position: Variant = data.get("position")
	position = (saved_position as Dictionary).duplicate(true) if saved_position is Dictionary else {}
	loaded.emit()
	return true


## Removes the save (New game over an existing one).
func delete() -> void:
	if has_save():
		DirAccess.remove_absolute(path)


## Forgets everything but the file: a new game starts from nothing, and the registered sections reset.
func new_game() -> void:
	position = {}
	for section in _sections:
		_sections[section].apply.call(null)


## The file's problem and, for a save this build reads, its data: {problem, data}. An older save is not migrated (Dennis,
## 21 Oct: older saves are not kept, docs/GDD-tech.md section 30), so it is refused like a newer one.
func _read() -> Dictionary:
	if not has_save():
		return {"problem": Problem.MISSING}
	var json := JSON.new()  # not parse_string: that logs an engine error for text that is not JSON
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary or not (json.data as Dictionary).get("version") is float:
		return {"problem": Problem.CORRUPT}
	var data: Dictionary = json.data
	var version := int(data["version"])
	if version > Game.const_int("SAVE_VERSION"):
		return {"problem": Problem.NEWER}
	if version < Game.const_int("SAVE_VERSION"):
		return {"problem": Problem.OLDER}
	return {"problem": Problem.NONE, "data": data}


func _flush() -> void:
	_pending = false
	if Profile.in_game:
		write()


func _capture_position() -> void:
	for node in get_tree().get_nodes_in_group(&"overworld"):
		if node.get("room") != null and node.has_method(&"snapshot"):
			position = node.snapshot()
			return


func _reject(why: Problem) -> bool:
	error = why
	push_warning("Save file unusable (%s); moved to %s" % [Problem.keys()[why], path + BAD_SUFFIX])
	DirAccess.rename_absolute(path, path + BAD_SUFFIX)
	return false
