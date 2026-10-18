# res://scripts/ui/stage_hud.gd
class_name StageHud
extends CanvasLayer
## The screen of a boss stage (S7, Art Bible section 7): a 320x16 band with HP, lives, coins and the clock, the boss
## plate with its hit pips, a line for tips and the boss's remarks, a prompt line, GrillForce's heat gauge and the clear
## and fail cards. The overworld HUD is off while a stage runs (`Session` hides it), so this one is the stage's own.
## Presentation only: it reads the `Stage` and has no state of its own beyond what is shown.

const BAND_H := 16
## The theme font draws its caps this far below the top of a Label (the same offset as the overworld HUD).
const TEXT_RISE := 3
const BAR_X := 20
const BAR_W := 48
const PIP := 6
const BARK_Y := 19
const PROMPT_Y := 150
const HEAT_W := 40
const HEAT_X := 276
## The gauge sits on the dark ground strip at the bottom right, clear of the line under the band and the prompt.
const HEAT_Y := 164
const CARD := Rect2(40, 22, 240, 136)

var stage: Stage

var _root: Control
var _hp_bar: ColorRect
var _hp_text: Label
var _lives: Label
var _coins: Label
var _time: Label
var _boss_name: Label
var _pips: Array[ColorRect] = []
var _bark: Label
var _bark_left := 0.0
var _prompt: Label
var _heat_label: Label
var _heat_frame: ColorRect
var _heat_inner: ColorRect
var _heat_fill: ColorRect
var _heat_on := false
var _card: Panel
var _card_blink: Label
var _last: Dictionary[String, String] = {}


func setup(owner_stage: Stage) -> void:
	stage = owner_stage
	layer = 10
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build()
	refresh()


func _process(delta: float) -> void:
	_bark_left = maxf(_bark_left - delta, 0.0)
	_bark.visible = _bark_left > 0.0
	if _card.visible:
		_card_blink.visible = int(Time.get_ticks_msec() / 400.0) % 2 == 0 and stage.phase == Stage.Phase.ENDING


## A line under the band (tips, checkpoints, the boss's remarks) for `seconds`.
func bark(text: String, seconds: float) -> void:
	_bark.text = text
	_bark_left = seconds
	_bark.visible = true


## The prompt along the bottom while the boss can be stomped; an empty text clears it.
func prompt(text: String) -> void:
	_prompt.text = text
	_prompt.visible = not text.is_empty()


func clear_prompt() -> void:
	prompt("")


## GrillForce's gauge: `amount` 0 to 1; `throttled` turns it blue.
func show_heat(on: bool) -> void:
	_heat_on = on


func set_heat(amount: float, throttled: bool) -> void:
	_heat_fill.size.x = roundf((HEAT_W - 2) * clampf(amount, 0.0, 1.0))
	_heat_fill.color = Palette.SKY if throttled else (Palette.ORANGE if amount < 1.0 else Palette.RED)
	_set_text(_heat_label, Loc.text("boss_hud_throttled") if throttled else Loc.text("boss_hud_heat"), "heat")


func refresh() -> void:
	if stage == null or stage.data == null:
		return
	var ratio := clampf(float(stage.hp) / float(stage.max_hp), 0.0, 1.0)
	_hp_bar.size.x = float(maxi(roundi(BAR_W * ratio), 1) if stage.hp > 0 else 0)
	_hp_bar.color = Palette.LIME if ratio > 0.5 else (Palette.GOLD if ratio > 0.25 else Palette.RED)
	_set_text(_hp_text, Loc.text("ui_hud_invincible") if stage.invincible else "%d/%d" % [stage.hp, stage.max_hp], "hp")
	_set_text(_lives, Loc.text("boss_hud_lives", {"n": stage.lives}), "lives")
	_set_text(_coins, Loc.text("boss_hud_coins", {"count": stage.coin_count()}), "coins")
	_set_text(_time, Loc.text("boss_hud_time", {"time": clock(stage.run_time)}), "time")
	var boss := stage.boss
	_boss_name.visible = boss != null
	if boss != null:
		_set_text(_boss_name, Loc.text("boss_name_" + stage.data.boss), "boss")
		_boss_name.position.x = 128.0
		for i in _pips.size():
			_pips[i].visible = i < boss.hits_total
			_pips[i].color = Palette.RED if i < boss.hits_total - boss.hits_taken else Palette.DUSK
			_pips[i].position.x = 128.0 + _boss_name.text.length() * 8 + 6 + i * (PIP + 2)
	_heat_label.visible = _heat_on
	_heat_frame.visible = _heat_on
	_heat_inner.visible = _heat_on
	_heat_fill.visible = _heat_on


## m:ss
static func clock(seconds: float) -> String:
	var whole := int(seconds)
	return "%d:%02d" % [whole / 60, whole % 60]


func show_clear(plan: Dictionary) -> void:
	var lines: Array[Array] = [[Loc.text("boss_clear_header"), Palette.GOLD, 0]]
	lines.append([Loc.text("boss_clear_coins", {"count": plan.coins}), Palette.PAPER, 6])
	lines.append([Loc.text("boss_clear_time", {"time": clock(plan.time)}), Palette.PAPER, 0])
	if plan.first and plan.bonus > 0:
		lines.append([Loc.text("boss_clear_par", {"points": plan.bonus}), Palette.LIME, 0])
	lines.append([Loc.text("boss_clear_hits", {"n": plan.hits}), Palette.PAPER, 6])
	lines.append([Loc.text("boss_clear_grade", {"grade": Loc.text("ui_award_" + String(plan.tier))}), Palette.GOLD, 0])
	lines.append([Loc.text("boss_clear_flavor_" + String(plan.tier)), Palette.MIST, 0])
	if plan.first:
		lines.append([Loc.plural("boss_clear_likes", plan.likes), Palette.GOLD, 6])
		lines.append([Loc.text("boss_clear_points", {"points": plan.points}), Palette.GOLD, 0])
	else:
		lines.append([Loc.text("boss_clear_replay"), Palette.MIST, 6])
	_show_card(lines)


func show_fail() -> void:
	_show_card([[Loc.text("boss_fail_header"), Palette.RED, 10], [Loc.text("boss_fail_note"), Palette.PAPER, 4]])


func hide_card() -> void:
	_card.visible = false
	for child in _card.get_children():
		if child != _card_blink:
			child.queue_free()


func _show_card(lines: Array[Array]) -> void:
	hide_card()
	clear_prompt()
	_bark_left = 0.0
	var y := 6.0
	for line: Array in lines:
		y += float(line[2])
		for part in String(line[0]).split("\n"):
			var label := _label(part, Vector2(0, y - TEXT_RISE))
			label.size.x = CARD.size.x
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.add_theme_color_override(&"font_color", line[1])
			_card.add_child(label)
			y += 10.0
	_card_blink.position = Vector2(0, CARD.size.y - 10 - TEXT_RISE)
	_card.move_child(_card_blink, -1)
	_card.visible = true


func _build() -> void:
	var band := Panel.new()
	band.size = Vector2(320, BAND_H)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Palette.INK
	style.border_color = Palette.MIST
	style.border_width_bottom = 1
	style.anti_aliasing = false
	band.add_theme_stylebox_override(&"panel", style)
	_root.add_child(band)
	_root.add_child(_label(Loc.text("ui_hud_hp"), Vector2(2, -TEXT_RISE)))
	_root.add_child(_rect(Rect2(BAR_X, 2, BAR_W + 2, 6), Palette.STEEL))
	_root.add_child(_rect(Rect2(BAR_X + 1, 3, BAR_W, 4), Palette.DUSK))
	_hp_bar = _rect(Rect2(BAR_X + 1, 3, BAR_W, 4), Palette.LIME)
	_root.add_child(_hp_bar)
	_hp_text = _label("", Vector2(BAR_X + BAR_W + 6, -TEXT_RISE))
	_root.add_child(_hp_text)
	_lives = _label("", Vector2(128, -TEXT_RISE))
	_root.add_child(_lives)
	_time = _label("", Vector2(232, -TEXT_RISE))
	_root.add_child(_time)
	_coins = _label("", Vector2(2, 8 - TEXT_RISE))
	_root.add_child(_coins)
	_boss_name = _label("", Vector2(128, 8 - TEXT_RISE))
	_boss_name.visible = false
	_root.add_child(_boss_name)
	for i in 4:
		var pip := _rect(Rect2(0, 9, PIP, PIP), Palette.RED)
		pip.visible = false
		_root.add_child(pip)
		_pips.append(pip)
	_heat_label = _label("", Vector2(HEAT_X - 52, HEAT_Y - 2 - TEXT_RISE))
	_heat_label.size.x = 48
	_heat_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_heat_frame = _rect(Rect2(HEAT_X, HEAT_Y, HEAT_W, 6), Palette.STEEL)
	_heat_inner = _rect(Rect2(HEAT_X + 1, HEAT_Y + 1, HEAT_W - 2, 4), Palette.INK)
	_heat_fill = _rect(Rect2(HEAT_X + 1, HEAT_Y + 1, 0, 4), Palette.ORANGE)
	_root.add_child(_heat_frame)
	_root.add_child(_heat_inner)
	_root.add_child(_heat_fill)
	_root.add_child(_heat_label)
	_bark = _label("", Vector2(0, BARK_Y - TEXT_RISE))
	_bark.size.x = 320
	_bark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var plate := StyleBoxFlat.new()  # a dark strip so the line reads over the backdrop's accent band
	plate.bg_color = Palette.INK
	plate.anti_aliasing = false
	plate.content_margin_top = 1
	plate.content_margin_bottom = 1
	_bark.add_theme_stylebox_override(&"normal", plate)
	_bark.visible = false
	_root.add_child(_bark)
	_prompt = _label("", Vector2(0, PROMPT_Y - TEXT_RISE))
	_prompt.size.x = 320
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_color_override(&"font_color", Palette.GOLD)
	_prompt.visible = false
	_root.add_child(_prompt)
	_card = Panel.new()
	_card.position = CARD.position
	_card.size = CARD.size
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Palette.DUSK
	card_style.set_border_width_all(1)
	card_style.border_color = Palette.MIST
	card_style.anti_aliasing = false
	_card.add_theme_stylebox_override(&"panel", card_style)
	_card.visible = false
	_root.add_child(_card)
	_card_blink = _label(Loc.text("ui_ok"), Vector2.ZERO)
	_card_blink.size.x = CARD.size.x
	_card_blink.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_blink.add_theme_color_override(&"font_color", Palette.GOLD)
	_card.add_child(_card_blink)


func _set_text(label: Label, text: String, slot: String) -> void:
	if _last.get(slot, "") != text:
		_last[slot] = text
		label.text = text


func _label(text: String, at: Vector2) -> Label:
	var label := Label.new()
	label.text = text
	label.position = at
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _rect(area: Rect2, color: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.position = area.position
	rect.size = area.size
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect
