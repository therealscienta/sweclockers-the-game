# res://scripts/modes/ban.gd
class_name BanMode
extends Control
## S16: the Moderator's ban notice (docs/GDD-tech.md section 23), the mode of the encounter row `MOD` (kind `mod`). It looks like the
## notice a forum shows a banned member: a red heading, the reason (the text key `ctx.reason`, `ban_reason` when it has none), how long it
## lasts and what it cost, and it waits for btn_a. There is no fight, so it answers `lose`: the EncounterManager takes the Likes
## (`ctx.ban_likes`, MOD_BAN_LIKES_PCT of them, at most MOD_BAN_LIKES_CAP, never the rank; none when `ctx.free`, and the cost line says
## so), and the Session wakes the player at the last Kaffemaskin with full HP, as after any defeat.

signal finished(result: Dictionary)

const TEXT_RISE := 3  ## see Hud.TEXT_RISE
const BLINK_SEC := 0.4
## A press of A this soon after the notice came up is the one that closed the line before it, not an answer.
const GUARD_SEC := 0.4
const PANEL := Rect2(24, 34, 272, 112)
## The margin the lines keep from both sides of the panel: at 8 px a character a line is 31 characters at most (the check measures it).
const MARGIN := 12.0

var _ctx: Dictionary = {}
var _age := 0.0
var _done := false
var _more: Label


func begin(ctx: Dictionary) -> void:
	_ctx = ctx
	var backdrop := ColorRect.new()
	backdrop.color = Palette.INK
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	var panel := Panel.new()
	panel.position = PANEL.position
	panel.size = PANEL.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override(&"panel", BattleArt.frame("box"))
	add_child(panel)
	var heading := ColorRect.new()
	heading.color = Palette.MAROON
	heading.position = Vector2(8, 8)
	heading.size = Vector2(PANEL.size.x - 16.0, 14)
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(heading)
	_label(Loc.text("ban_title"), Vector2(0, 2), heading, Palette.PAPER).size.x = heading.size.x
	_label(Loc.text(String(ctx.get("reason", "ban_reason"))), Vector2(MARGIN, 28), panel, Palette.PAPER)
	_label(Loc.text("ban_until"), Vector2(MARGIN, 46), panel, Palette.MIST)  # three lines, so the cost has moved down to make room
	var cost := Loc.text("ban_cost_free") if bool(ctx.get("free", false)) else Loc.text("ban_cost", {"likes": int(ctx.get("ban_likes", 0))})
	_label(cost, Vector2(MARGIN, 84), panel, Palette.GOLD)
	_more = _label(char(0x2193), Vector2(PANEL.size.x - 20.0, PANEL.size.y - 18.0), panel, Palette.PAPER)


func _process(delta: float) -> void:
	_age += delta
	if _more != null:
		_more.visible = fmod(_age, BLINK_SEC * 2.0) < BLINK_SEC
	if not _done and _age >= GUARD_SEC and Input.is_action_just_pressed(&"btn_a"):
		_done = true
		finished.emit({"outcome": "lose", "tier": "", "hp": int(_ctx.get("hp", 1))})


## The cheat waits: a Konami code on the notice would talk over it.
func cheat_ready() -> bool:
	return false


## A label whose caps sit on the pixel rows of the screen (the theme's font draws them TEXT_RISE below the top of the label).
func _label(text: String, at: Vector2, parent: Control, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.position = at - Vector2(0, TEXT_RISE)
	label.add_theme_color_override(&"font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if parent is ColorRect:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label
