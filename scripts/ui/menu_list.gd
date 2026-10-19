# res://scripts/ui/menu_list.gd
class_name MenuList
extends Control
## A column of text rows with the cursor (S11, docs/GDD-tech.md section 20): the title menu, the pause menu, the settings
## and the answers of a question box are all one of these. It shows rows and reports what the player did; what a row
## means is its owner's.
##
## A row is `{label, value, bar, enabled}`, all but `label` optional. `value` is text at the right edge, `bar` a volume step
## drawn as `bar_steps` cells (a slider), `enabled` false a row that the cursor can sit on but btn_a does not pick (grey).
##
## It listens only while `active` is true, and not in the frame it became active, so the press that opened a menu is not
## also a pick in it. Every press it uses is marked handled, so nothing underneath sees it.

## The cursor moved to another row (S10 plays the menu-move sound from this).
signal moved
## btn_a on an enabled row.
signal activated(index: int)
## btn_left or btn_right on a row: `step` is -1 or 1.
signal adjusted(index: int, step: int)
## btn_b.
signal cancelled

const ROW := 12
const CURSOR_PATH := "res://assets/ui/spr_ui_cursor_idle.png"
const CURSOR_SIZE := 8
const CURSOR_FPS := 2.0
const TEXT_X := 11
## The theme font draws its caps this far below the top of a Label (the same offset as the HUD and the trade screen).
const TEXT_RISE := 3
const CELL_W := 5
const CELL_H := 6
const CELL_GAP := 1

var rows: Array[Dictionary] = []
var index := 0
## False for a list that sits behind another or waits for its turn.
var active := false: set = _set_active
var wrap := true
var bar_steps := 10

var _armed_frame := -1
var _cursor: Texture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	if ResourceLoader.exists(CURSOR_PATH):
		_cursor = load(CURSOR_PATH)


## Replaces the rows and puts the cursor on `start`.
func set_rows(new_rows: Array[Dictionary], width: float, start := 0) -> void:
	rows = new_rows
	index = clampi(start, 0, maxi(rows.size() - 1, 0))
	custom_minimum_size = Vector2(width, rows.size() * ROW)
	size = custom_minimum_size
	for child in get_children():
		remove_child(child)  # out of the tree now, so the new rows can take the same names
		child.queue_free()
	for i in rows.size():
		var label := _label(Vector2(TEXT_X, i * ROW), String(rows[i].get("label", "")))
		label.name = "Row%d" % i
		var value := String(rows[i].get("value", ""))
		if not value.is_empty():
			var right := _label(Vector2(width - 120, i * ROW), value)
			right.name = "Value%d" % i
			right.size = Vector2(120, ROW)
			right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_recolor()
	queue_redraw()


## Changes one row without touching the cursor (a toggle or a slider that moved).
func set_row(i: int, row: Dictionary) -> void:
	if i < 0 or i >= rows.size():
		return
	rows[i] = row
	(get_node("Row%d" % i) as Label).text = String(row.get("label", ""))
	var value := get_node_or_null("Value%d" % i) as Label
	if value != null:
		value.text = String(row.get("value", ""))
	_recolor()
	queue_redraw()


func current() -> Dictionary:
	return rows[index] if index < rows.size() else {}


func move(step: int) -> void:
	if rows.size() < 2:
		return
	var to := posmod(index + step, rows.size()) if wrap else clampi(index + step, 0, rows.size() - 1)
	if to != index:
		index = to
		_recolor()
		queue_redraw()
		moved.emit()


func set_index(i: int) -> void:
	index = clampi(i, 0, maxi(rows.size() - 1, 0))
	_recolor()
	queue_redraw()


func _process(_delta: float) -> void:
	if active and _cursor != null:
		queue_redraw()  # the cursor nudges


func _draw() -> void:
	if rows.is_empty():
		return
	if _cursor != null and active:
		var frame := int(Time.get_ticks_msec() / 1000.0 * CURSOR_FPS) % maxi(_cursor.get_width() / CURSOR_SIZE, 1)
		draw_texture_rect_region(_cursor, Rect2(0, index * ROW, CURSOR_SIZE, CURSOR_SIZE), Rect2(frame * CURSOR_SIZE, 0, CURSOR_SIZE, CURSOR_SIZE))
	for i in rows.size():
		var bar := int(rows[i].get("bar", -1))
		if bar < 0:
			continue
		var left := size.x - bar_steps * (CELL_W + CELL_GAP) + CELL_GAP
		for cell in bar_steps:
			var color := Palette.GOLD if cell < bar else Palette.STEEL
			draw_rect(Rect2(left + cell * (CELL_W + CELL_GAP), i * ROW + 1, CELL_W, CELL_H), color)


func _input(event: InputEvent) -> void:
	if not active or not is_visible_in_tree() or rows.is_empty() or not event.is_pressed():
		return
	if Engine.get_process_frames() <= _armed_frame:
		return
	if _is(event, &"btn_down", true):
		move(1)
	elif _is(event, &"btn_up", true):
		move(-1)
	elif _is(event, &"btn_left", true):
		adjusted.emit(index, -1)
	elif _is(event, &"btn_right", true):
		adjusted.emit(index, 1)
	elif _is(event, &"btn_a", false):
		if not rows[index].get("enabled", true):
			return
		activated.emit(index)
	elif _is(event, &"btn_b", false):
		cancelled.emit()
	else:
		return
	get_viewport().set_input_as_handled()


## A press of `action` that counts: a held key repeats as echo events (only the arrows may), and a stick held past its dead
## zone sends event after event, so only the one that crossed it counts.
func _is(event: InputEvent, action: StringName, allow_echo: bool) -> bool:
	if not event.is_action_pressed(action, allow_echo):
		return false
	return not event is InputEventJoypadMotion or Input.is_action_just_pressed(action)


func _set_active(value: bool) -> void:
	if value and not active:
		_armed_frame = Engine.get_process_frames()
	active = value
	queue_redraw()


func _recolor() -> void:
	for i in rows.size():
		var label := get_node_or_null("Row%d" % i) as Label
		if label == null:
			continue
		var color := Palette.PAPER
		if not rows[i].get("enabled", true):
			color = Palette.STEEL
		elif i == index:
			color = Palette.GOLD
		label.add_theme_color_override(&"font_color", color)
		var value := get_node_or_null("Value%d" % i) as Label
		if value != null:
			value.add_theme_color_override(&"font_color", color)


func _label(at: Vector2, text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.position = at - Vector2(0, TEXT_RISE)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label
