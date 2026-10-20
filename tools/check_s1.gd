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
		for pair in ["Åå", "Ää", "Öö", "AÄ", "OÖ"]:
			var cells: Array[String] = [_glyph_rows(font, pair[0]), _glyph_rows(font, pair[1])]
			_expect(cells[0] != cells[1], "the font draws %s and %s differently" % [pair[0], pair[1]])
		# Ä and Ö are the plain capital under two dots: as tall as any capital, one row more than the small letters.
		for pair in ["AÄ", "OÖ"]:
			var plain := _glyph_rows(font, pair[0]).split("|")
			var dotted := _glyph_rows(font, pair[1]).split("|")
			_expect(dotted.slice(1) == plain.slice(1) and dotted[0] != plain[0], "%s is %s with dots in the top row" % [pair[1], pair[0]])
	if _failures.is_empty():
		print("S1 CHECK PASS")
		quit(0)
	else:
		for f in _failures:
			printerr("S1 CHECK FAIL: ", f)
		quit(1)


## The 8x8 cell of a character as the imported font holds it, rows joined with "|" (# is ink).
func _glyph_rows(font: FontFile, ch: String) -> String:
	var size := Vector2i(8, 0)
	var index := font.get_glyph_index(size.x, ch.unicode_at(0), 0)
	var cell := font.get_texture_image(0, size, font.get_glyph_texture_idx(0, size, index)).get_region(Rect2i(font.get_glyph_uv_rect(0, size, index)))
	var rows: Array[String] = []
	for y in cell.get_height():
		var row := ""
		for x in cell.get_width():
			row += "#" if cell.get_pixel(x, y).a > 0.5 else "."
		rows.append(row)
	return "|".join(rows)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)
