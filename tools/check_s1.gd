# res://tools/check_s1.gd
extends SceneTree
## Headless S1 check. Run: godot --headless --path . --script res://tools/check_s1.gd
## Exits 1 and lists every failure; prints "S1 CHECK PASS" when all checks hold.

const ACTIONS: Array[StringName] = [
	&"btn_up", &"btn_down", &"btn_left", &"btn_right", &"btn_a", &"btn_b", &"btn_pause",
]
const FONT_GLYPHS := "åäöÅÄÖéÉ↑↓←→…»«–×"
const TEST_KEYS := ["dev_title", "dev_test_swedish", "dev_test_glyphs", "dev_pressed", "dev_paused"]

var _failures: PackedStringArray = []


func _initialize() -> void:
	await process_frame  # autoload _ready() has run after the first frame
	var game := root.get_node_or_null("Game")
	_expect(game != null, "Game autoload is registered")
	if game != null:
		_expect(game.engine_string() == str(ProjectSettings.get_setting("game/engine_pin")), "Godot matches game/engine_pin")
		_expect(game.constants.size() > 300, "constants.csv loaded (%d rows)" % game.constants.size())
		_expect(game.const_int("KONAMI_BUFFER_LEN") == 10, "constants.csv value KONAMI_BUFFER_LEN == 10")
	for action in ACTIONS:
		_expect(InputMap.has_action(action) and not InputMap.action_get_events(action).is_empty(), "input action %s has events" % action)
	_expect(ProjectSettings.get_setting("display/window/size/viewport_width") == 320, "viewport width 320")
	_expect(ProjectSettings.get_setting("display/window/size/viewport_height") == 180, "viewport height 180")
	_expect(ProjectSettings.get_setting("display/window/stretch/scale_mode") == "integer", "stretch scale mode integer")
	_expect(ProjectSettings.get_setting("display/window/stretch/mode") == "viewport", "stretch mode viewport")
	_expect(ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter") == 0, "texture filter nearest")
	_expect(ProjectSettings.get_setting("rendering/renderer/rendering_method") == "gl_compatibility", "Compatibility renderer")
	TranslationServer.set_locale("sv")
	for key in TEST_KEYS:
		_expect(tr(key) != key, "translation for %s" % key)
	_expect(tr("dev_test_swedish").contains("vår") and tr("dev_test_swedish").contains("zonmö"), "Swedish test string keeps å and ö")
	var font := load("res://assets/ui/font_main.png") as FontFile
	_expect(font != null, "font_main.png imports as FontFile")
	if font != null:
		for ch in FONT_GLYPHS:
			_expect(font.has_char(ch.unicode_at(0)), "font has glyph %s" % ch)
	if _failures.is_empty():
		print("S1 CHECK PASS")
		quit(0)
	else:
		for f in _failures:
			printerr("S1 CHECK FAIL: ", f)
		quit(1)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)
