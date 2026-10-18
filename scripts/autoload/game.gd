# res://scripts/autoload/game.gd
extends Node
## Global services that every mode needs: engine pin check, constants table, first-input unlock, pause.

signal first_input
signal pause_changed(is_paused: bool)

const VIEW_SIZE := Vector2i(320, 180)
const CONSTANTS_PATH := "res://data/constants.csv"
const LOCALE := "sv"

var version: String = ""
## Web builds may only start audio after a key press or click. Audio code waits for `first_input`.
var input_unlocked: bool = false
## data/constants.csv as name -> raw value. Read through const_int and const_float.
var constants: Dictionary[String, String] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	version = str(ProjectSettings.get_setting("application/config/version", ""))
	TranslationServer.set_locale(LOCALE)
	_check_engine_pin()
	constants = _load_constants(CONSTANTS_PATH)


func _input(event: InputEvent) -> void:
	if not input_unlocked and _is_user_gesture(event):
		input_unlocked = true
		first_input.emit()
	if event.is_action_pressed(&"btn_pause"):
		set_paused(not get_tree().paused)


func set_paused(value: bool) -> void:
	if get_tree().paused == value:
		return
	get_tree().paused = value
	pause_changed.emit(value)


func const_int(key: String) -> int:
	return int(const_float(key))


func const_float(key: String) -> float:
	if not constants.has(key):
		push_error("Unknown constant: %s" % key)
		return 0.0
	return constants[key].to_float()


func engine_string() -> String:
	var v := Engine.get_version_info()
	return "%d.%d.%d.%s" % [v.major, v.minor, v.patch, v.status]


func _check_engine_pin() -> void:
	var pin := str(ProjectSettings.get_setting("game/engine_pin", ""))
	if pin != engine_string():
		push_error("Godot %s is running, the project is pinned to %s. Do not upgrade mid-project." % [engine_string(), pin])


func _is_user_gesture(event: InputEvent) -> bool:
	if event is InputEventKey:
		return event.pressed and not event.echo
	return (event is InputEventMouseButton or event is InputEventJoypadButton or event is InputEventScreenTouch) and event.pressed


func _load_constants(path: String) -> Dictionary[String, String]:
	var table: Dictionary[String, String] = {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Cannot open %s (error %d)" % [path, FileAccess.get_open_error()])
		return table
	file.get_csv_line()  # header: name,value,unit,notes
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() >= 2 and not row[0].is_empty():
			table[row[0]] = row[1]
	return table
