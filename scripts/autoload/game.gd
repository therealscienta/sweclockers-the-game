# res://scripts/autoload/game.gd
extends Node
## Global services that every mode needs: engine pin check, constants table, first-input unlock, pause.

signal first_input
signal pause_changed(is_paused: bool)

const VIEW_SIZE := Vector2i(320, 180)
const CONSTANTS_PATH := "res://data/constants.csv"
const LOCALE := "sv"
## Written by tools/build.sh (git-ignored, listed in both export presets' include_filter); absent in the editor.
const BUILD_INFO_PATH := "res://data/build_info.cfg"

var version: String = ""
## Short commit id of the build ("dev" when run from the editor, "+dirty" after it when the tree had changes).
var build_id: String = "dev"
## Web builds may only start audio after a key press or click. Audio code waits for `first_input`.
var input_unlocked: bool = false
## Web only: a button, key or click came while the page still has no gesture that the browser counts (a controller press never is
## one, nor are Shift, Ctrl, Alt or Esc), so the sound stays off until one comes. The title says so.
var lock_hint: bool = false
## True in a browser. A check sets it, with `activated`, to try the browser's rules in a headless run.
var browser: bool = OS.has_feature("web")
## The browser's own answer to "has this page had a key press, click or touch that it counts?" (`navigator.userActivation`):
## true, false, or null in a browser that cannot say (then a key or a click counts, as it always did, and a pad press does not).
var activated: Callable = _browser_activated
## True on a phone or tablet in a browser (its main pointer is a finger), or with `?touch` in the address. The page around the
## game (tools/site/game.html) then draws a touch pad and sends its buttons as keys, so play reads no touch event; this only
## changes what the text says (the `_touch` keys), leaves out the fullscreen row (the page's own button keeps the pad on screen)
## and turns the audio warm-up off (`AUDIO_WARM_TOUCH_PER_FRAME`). A check sets it to try those rules headless.
var touch: bool = _browser_touch()
## data/constants.csv as name -> raw value. Read through const_int and const_float.
var constants: Dictionary[String, String] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	version = str(ProjectSettings.get_setting("application/config/version", ""))
	build_id = _load_build_id(BUILD_INFO_PATH)
	TranslationServer.set_locale(LOCALE)
	_check_engine_pin()
	constants = _load_constants(CONSTANTS_PATH)
	get_window().window_input.connect(_on_window_input)
	get_window().title = "%s %s" % [Loc.text("ui_title"), version_string()]  # the title screen's spelling; config/name stays, it names the user:// folder
	print("[Game] %s Godot %s" % [version_string(), engine_string()])  # the first line of a bug report from the browser console


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"btn_pause"):
		set_paused(not get_tree().paused)


## Every event of the window, before any node: a menu that takes btn_a as its own never hides the key that unlocks the audio.
func _on_window_input(event: InputEvent) -> void:
	if input_unlocked:
		return
	if _is_user_gesture(event):
		input_unlocked = true
		lock_hint = false
		first_input.emit()
	elif _is_press(event):
		lock_hint = true  # only a browser gets here: anywhere else a press is a gesture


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


## How long a text that goes away by itself stays up so that it can be read: READ_BASE_SEC and READ_SEC_PER_CHAR for each
## character. A timer takes the longer of this and its own minimum; text the player must read waits for btn_a instead.
func read_sec(text: String) -> float:
	return const_float("READ_BASE_SEC") + text.length() * const_float("READ_SEC_PER_CHAR")


## A constant that is text, not a number (`CONTEST_CODE`). Empty when the row has no value.
func const_text(key: String) -> String:
	if not constants.has(key):
		push_error("Unknown constant: %s" % key)
		return ""
	return constants[key].strip_edges()


## "v0.3.0 (1603fae)": what a player quotes in a bug report and what the window title shows.
func version_string() -> String:
	return "v%s (%s)" % [version, build_id]


func engine_string() -> String:
	var v := Engine.get_version_info()
	return "%d.%d.%d.%s" % [v.major, v.minor, v.patch, v.status]


func _check_engine_pin() -> void:
	var pin := str(ProjectSettings.get_setting("game/engine_pin", ""))
	if pin != engine_string():
		push_error("Godot %s is running, the project is pinned to %s. Do not upgrade mid-project." % [engine_string(), pin])


func _load_build_id(path: String) -> String:
	var info := ConfigFile.new()
	if info.load(path) != OK:
		return "dev"
	return "%s%s" % [info.get_value("build", "commit", "dev"), "+dirty" if info.get_value("build", "dirty", false) else ""]


## A press that lets the page play sound: in a browser only one that the browser counts (`activated`), a touch as it always did.
func _is_user_gesture(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		return event.pressed
	if not _is_press(event):
		return false
	if not browser:
		return true
	var counted: Variant = activated.call()
	return not event is InputEventJoypadButton if counted == null else bool(counted)


func _is_press(event: InputEvent) -> bool:
	if event is InputEventKey:
		return event.pressed and not event.echo
	return (event is InputEventMouseButton or event is InputEventJoypadButton) and event.pressed


func _browser_activated() -> Variant:
	return JavaScriptBridge.eval("navigator.userActivation ? navigator.userActivation.hasBeenActive : null")


func _browser_touch() -> bool:
	if not OS.has_feature("web"):
		return false
	return bool(JavaScriptBridge.eval("matchMedia('(pointer: coarse)').matches || /[?&]touch(&|$)/.test(location.search)"))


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
