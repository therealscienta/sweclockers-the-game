# res://scripts/dev/s1_test.gd
extends Control
## S1 test scene: shows the Swedish test strings, the glyph set, the palette and the last pressed button.

const GLYPH_CHECK: PackedInt32Array = [
	0xE5, 0xE4, 0xF6, 0xC5, 0xC4, 0xD6, 0xE9, 0xC9,
	0x2191, 0x2193, 0x2190, 0x2192, 0x2026, 0xBB, 0xAB, 0x2013, 0xD7,
]
const ACTIONS: Array[StringName] = [
	&"btn_up", &"btn_down", &"btn_left", &"btn_right", &"btn_a", &"btn_b", &"btn_pause",
]

@onready var _info: Label = %Info
@onready var _pressed: Label = %Pressed
@onready var _pause: Label = %Pause
@onready var _swatches: HBoxContainer = %Swatches


func _ready() -> void:
	_info.text = "v%s  Godot %s  %dx%d" % [Game.version, Game.engine_string(), Game.VIEW_SIZE.x, Game.VIEW_SIZE.y]
	_pressed.text = "-"
	_pause.visible = false
	Game.pause_changed.connect(_on_pause_changed)
	Game.first_input.connect(func() -> void: print("[S1] first_input"))
	_build_swatches()
	print("[S1] ready ", _self_check())


func _input(event: InputEvent) -> void:
	for action in ACTIONS:
		if event.is_action_pressed(action):
			_pressed.text = String(action)
			print("[S1] pressed ", action)


func _on_pause_changed(is_paused: bool) -> void:
	_pause.visible = is_paused
	print("[S1] paused ", is_paused)


func _build_swatches() -> void:
	for colour in Palette.ALL:
		var swatch := ColorRect.new()
		swatch.custom_minimum_size = Vector2(16, 16)
		swatch.color = colour
		_swatches.add_child(swatch)


func _self_check() -> Dictionary:
	var font := get_theme_default_font()
	var glyphs := 0
	for code in GLYPH_CHECK:
		glyphs += 1 if font.has_char(code) else 0
	var missing_actions := ACTIONS.filter(func(a: StringName) -> bool: return not InputMap.has_action(a))
	return {
		"locale": TranslationServer.get_locale(),
		"test_string": tr("dev_test_swedish"),
		"glyphs": "%d/%d" % [glyphs, GLYPH_CHECK.size()],
		"actions_missing": missing_actions.size(),
		"constants": Game.constants.size(),
		"ow_speed": Game.const_int("OW_SPEED"),
		"engine": Game.engine_string(),
	}
