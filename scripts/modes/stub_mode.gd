# res://scripts/modes/stub_mode.gd
class_name StubMode
extends Control
## Placeholder mode scene for S4: shows what the EncounterManager passed in, then returns a result after `stub_sec`
## seconds or on btn_a. S5's battle and S7's stage replace it by changing the `mode` in data/encounters.csv. A debug
## start can force the answer with `stub_outcome` and `stub_tier` in the encounter.

signal finished(result: Dictionary)

@export var default_outcome := "win"
@export var stub_sec := 1.0

var _ctx: Dictionary = {}
var _left := 0.0
var _running := false


func begin(ctx: Dictionary) -> void:
	_ctx = ctx
	_left = stub_sec
	_running = true
	var backdrop := ColorRect.new()
	backdrop.color = Palette.DUSK
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var label := Label.new()
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override(&"font_color", Palette.PAPER)
	label.text = "\n".join(_lines(ctx))
	add_child(label)


func _process(delta: float) -> void:
	if not _running:
		return
	_left -= delta
	if _left <= 0.0 or Input.is_action_just_pressed(&"btn_a"):
		_running = false
		finished.emit({
			"outcome": String(_ctx.get("stub_outcome", default_outcome)),
			"tier": String(_ctx.get("stub_tier", "bra")),
			"hp": int(_ctx.hp),
		})


func _lines(ctx: Dictionary) -> PackedStringArray:
	var mode := "[%s]" % ctx.get("mode", "")
	if ctx.get("kind") == "boss":
		var n := String(ctx.get("stage_id", "")).trim_prefix("B")
		return PackedStringArray([Loc.text("boss_intro_stage", {"n": n}), Loc.text("thread_b%s_title" % n), mode])
	var enemy_key: String = EncounterManager.enemy_name_key(String(ctx.get("enemy_id", "")))
	return PackedStringArray([Loc.text(enemy_key), Loc.text("battle_hud_level", {"level": ctx.get("level", 1)}), mode])
