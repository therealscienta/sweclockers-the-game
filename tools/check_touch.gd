extends SceneTree
## Headless check of what the game does on a phone (`Game.touch`, docs/GDD-tech.md section 35). The pad itself is in the page around
## the game (tools/site/game.html) and sends keys, so play is the same as on a keyboard; this is the part the game owns. Run:
##   godot --headless --fixed-fps 60 --path . --script res://tools/check_touch.gd
## Part 1 reads the data (the touch texts exist and fit their slots, the warm-up constants). Part 2 plays the real `Main` with
## `Game.touch` on: the title asks for the screen, the settings have no fullscreen row and their Kontroller list has the touch
## page, and the battle's help line for Flee says B. Part 3 checks that the audio warm-up stands still on a phone and runs on a
## desktop. Prints "TOUCH CHECK PASS" (exit 0), or every failure (exit 1).
## The check uses its own save file (user://check_touch.json) and never touches the player's.

const SAVE_PATH := "user://check_touch.json"
const PARTS: Array[String] = ["data", "live", "warm"]
## The texts that only a touch device shows. A phone has no keys, so none of them may name one.
const TOUCH_KEYS: Array[String] = [
	"ui_title_press_touch", "pad_sound_hint_touch", "pad_page_touch", "battle_desc_flee_touch",
	"ui_controls_touch_move", "ui_controls_touch_a", "ui_controls_touch_jump", "ui_controls_touch_b", "ui_controls_touch_flee", "ui_controls_touch_pause",
]
const KEY_WORDS: Array[String] = ["tangent", "klicka", "WASD", "mellanslag", "Esc", " X ", "Z "]

var _failures: PackedStringArray = []
var _marks: Array[String] = []
var _game: Node
var _main: Node
var _shake: GDScript  # a static class that uses autoloads: loaded at run time, never named here


func _initialize() -> void:
	await process_frame  # autoload _ready() has run after the first frame
	TranslationServer.set_locale("sv")
	_game = root.get_node("Game")
	_shake = load("res://scripts/fx/shake.gd")
	root.get_node("Audio").set("persist", false)
	root.get_node("Save").path = SAVE_PATH
	_cleanup()
	_check_data()
	await _check_live()
	await _check_warm()
	_cleanup()
	for part in PARTS:
		_expect(_marks.has(part), "part '%s' ran to its end" % part)
	if _failures.is_empty():
		print("TOUCH CHECK PASS")
		quit(0)
	else:
		for f in _failures:
			printerr("TOUCH CHECK FAIL: ", f)
		quit(1)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)


# ---- part 1: the data ----

func _check_data() -> void:
	_expect(not _game.touch, "a headless run is not a phone (Game.touch is false)")
	for key in TOUCH_KEYS:
		var text := Loc.text(key)
		_expect(text != key and not text.is_empty(), "%s has a text (%s)" % [key, text])
		for word in KEY_WORDS:
			_expect(not text.contains(word), "%s does not name a key ('%s' in '%s')" % [key, word, text])
		for line in text.split("\n"):
			_expect(line.length() <= 36, "%s: a line of %d characters is over 36 (%s)" % [key, line.length(), line])
	_expect(Loc.text("pad_sound_hint_touch").contains("skärmen"), "the sound hint of a phone says where to tap")
	_expect(_game.const_int("AUDIO_WARM_TOUCH_PER_FRAME") == 0, "the audio warm-up is off on a phone (AUDIO_WARM_TOUCH_PER_FRAME is 0)")
	_expect(_game.const_int("AUDIO_WARM_PER_FRAME") >= 1, "and still on for a desktop (AUDIO_WARM_PER_FRAME is %d)" % _game.const_int("AUDIO_WARM_PER_FRAME"))
	_marks.append("data")


# ---- part 2: the real game, on a phone ----

func _check_live() -> void:
	_game.touch = true
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	await _frames(3)
	var menus: Node = _main.get_node("Menus")
	var title: Node = menus.title
	_expect(title._prompt.text == Loc.text("ui_title_press_touch"), "the title asks for a touch of the screen ('%s')" % title._prompt.text)
	_expect(title._sound_hint.text == Loc.text("pad_sound_hint_touch"), "and its sound hint says the same ('%s')" % title._sound_hint.text)

	var settings: Node = menus.settings
	settings.open()
	await _frames(3)
	var ids: Array[String] = []
	for row: Dictionary in settings.list.rows:
		ids.append(String(row.get("id", "")))
	_expect(ids == ["music", "sfx", "shake", "controls", "back"], "the settings have no fullscreen row on a phone (%s)" % str(ids))
	_expect(settings._row_of(&"shake") == 2 and settings._row_of(&"controls") == 3 and settings._row_of(&"fullscreen") == -1, "the rows are found by id, the shake row is the third")
	var before: bool = _shake.enabled
	settings._toggle_shake()
	_expect(_shake.enabled != before and String(settings.list.rows[2].value) == Loc.text("ui_settings_off" if before else "ui_settings_on"), "the shake toggle changes its own row")
	settings._toggle_shake()
	_expect(_shake.enabled == before, "and back")
	settings._show_controls()
	await _frames(2)
	_expect(not settings._showing_pad, "the controls list opens on the keyboard's slot, which is the touch page")
	var labels: Array[String] = []
	for label: Label in settings._control_labels:
		labels.append(label.text)
	var want: Array[String] = []
	for key: String in settings.CONTROL_TOUCH_KEYS:
		want.append(Loc.text(key))
	_expect(labels == want, "it lists the touch buttons (%s)" % str(labels))
	_expect(String(settings.controls_list.rows[settings.ROW_PAGE].value) == Loc.text("pad_page_touch"), "and the switch says Pekskärm")
	for text in want:
		_expect(_text_width(settings.root, text) <= PromptBox.WIDTH - 16, "'%s' fits the panel (%d px)" % [text, _text_width(settings.root, text)])
	settings.close()

	var battle: Node = (load("res://scripts/modes/battle.gd") as GDScript).new()
	var flee: int = battle.MENU_ACTIONS.find("flee")
	_expect(flee >= 0 and battle._desc_key(flee) == "battle_desc_flee_touch", "the battle's help for Flee says B on a phone (%s)" % battle._desc_key(flee))
	for i in battle.DESC_KEYS.size():
		if i != flee:
			_expect(battle._desc_key(i) == battle.DESC_KEYS[i], "and every other row keeps its text (%s)" % battle._desc_key(i))
	_game.touch = false
	_expect(battle._desc_key(flee) == "battle_desc_flee", "a desktop keeps the key's text (%s)" % battle._desc_key(flee))
	battle.free()
	_main.queue_free()
	await _frames(2)
	_marks.append("live")


# ---- part 3: the audio warm-up ----

func _check_warm() -> void:
	var audio: Node = root.get_node("Audio")
	var queue: Array[StringName] = []
	queue.assign(audio.tracks.keys().slice(0, 3))
	_game.touch = true
	audio.set("_warm_queue", queue.duplicate())
	await _frames(10)
	_expect((audio.get("_warm_queue") as Array).size() == queue.size(), "on a phone the warm-up loads no tune (%d left of %d)" % [(audio.get("_warm_queue") as Array).size(), queue.size()])
	_game.touch = false
	await _frames(10)
	_expect((audio.get("_warm_queue") as Array).size() < queue.size(), "on a desktop it does (%d left of %d)" % [(audio.get("_warm_queue") as Array).size(), queue.size()])
	_marks.append("warm")


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _text_width(under: Node, text: String) -> float:
	var probe := Label.new()
	under.add_child(probe)
	probe.text = text
	var width := probe.get_combined_minimum_size().x
	probe.free()
	return width


func _cleanup() -> void:
	for path in [SAVE_PATH, SAVE_PATH + ".bad", SAVE_PATH + ".tmp"]:
		DirAccess.remove_absolute(path)
