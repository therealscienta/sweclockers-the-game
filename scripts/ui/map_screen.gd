# res://scripts/ui/map_screen.gd
class_name MapScreen
extends MenuScreen
## The map screen (V7, docs/GDD-tech.md section 29): the whole world as one picture drawn from the real data (`MapModel`), with the
## player as a blinking marker and a cursor that goes from house to house. The address of the house under the cursor, its title,
## is the line at the bottom, and the name of its town is at the top. Every house is shown from the start and nothing says what is
## inside one: no icon for a shop, a Kaffemaskin or a boss. It scrolls under the cursor, since the world is bigger than the screen.
##
## It reads the world and owns nothing: `Menus` opens it with `show_map` from the pause menu's Karta row or from `btn_map`, and
## B or `btn_map` closes it. The tree is paused while it is open, so the world stands still under it.

## The cursor went to another house (the menu-move sound).
signal moved
## The map was opened: the house under the cursor and the house the player is in ("" outdoors).
signal shown(house: String, player_in: String)

const TOP_H := 12
const BOTTOM_H := 36
const BLINK_SEC := 0.4
const MARKER_SIZE := 6
## How far the picture glides toward the cursor each frame, in pixels, so a long jump is seen going.
const GLIDE := 10.0
## The legend sits on the top row: the marker, then its words.
const LEGEND_X := 112

var world: RoomData
## The id of the house under the cursor.
var selected := ""
## The player's place on the map in tiles (MapModel.player_at), and the house they are in ("" outdoors).
var player_at := Vector2(-1, -1)
var player_house := ""
## The one house the quest log points to, and the step's text; both empty when it points nowhere or the marker is off.
var quest_house := ""
var quest_text := ""
## The label lines the screen shows now, for the checks.
var address_label: Label
var town_label: Label

var _canvas: Control
var _top: Control
var _title: Label
var _hint: Label
var _legend: Label
var _here: Label
var _panel: Panel
var _scroll := Vector2.ZERO
var _target := Vector2.ZERO
var _armed_frame := -1
var _time := 0.0


func _build() -> void:
	make_ink(root)
	_canvas = Control.new()
	_canvas.position = Vector2(0, TOP_H)
	_canvas.size = Vector2(Game.VIEW_SIZE.x, view_height())
	_canvas.clip_contents = true
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_canvas)
	root.add_child(_canvas)
	_top = Control.new()
	_top.size = Vector2(Game.VIEW_SIZE.x, TOP_H)
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.draw.connect(_draw_legend)
	root.add_child(_top)
	var rule := ColorRect.new()
	rule.color = Palette.DUSK
	rule.position = Vector2(0, TOP_H - 1)
	rule.size = Vector2(Game.VIEW_SIZE.x, 1)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(rule)
	_title = make_label(root, Loc.text("map_title"), Vector2(4, 2), Palette.GOLD)
	_hint = make_label(root, Loc.text("map_close_hint"), Vector2(0, 2), Palette.STEEL)
	_hint.size = Vector2(Game.VIEW_SIZE.x - 4, LINE)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_legend = make_label(root, Loc.text("map_you_are_here"), Vector2(LEGEND_X + MARKER_SIZE + 4, 2), Palette.MIST)
	_panel = make_panel(root, Vector2(2, Game.VIEW_SIZE.y - BOTTOM_H), Vector2(Game.VIEW_SIZE.x - 4, BOTTOM_H))
	var inner := Vector2(2 + FRAME, Game.VIEW_SIZE.y - BOTTOM_H + FRAME)
	address_label = make_label(root, "", inner, Palette.PAPER)
	town_label = make_label(root, "", inner + Vector2(0, LINE), Palette.MIST)
	_here = make_label(root, Loc.text("map_you_are_here"), inner + Vector2(0, LINE), Palette.GOLD)
	_here.size = Vector2(Game.VIEW_SIZE.x - 4 - FRAME * 2, LINE)
	_here.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


## The height of the picture's window: what the top row and the label leave.
static func view_height() -> int:
	return Game.VIEW_SIZE.y - TOP_H - BOTTOM_H


## Opens the map for a player in `room` on `tile` (the room is the map or a house of it). `quest_house_id` is the house the quest
## log points to, "" for none.
func show_map(map_room: RoomData, room: RoomData, tile: Vector2i, quest_house_id := "", quest_step := "") -> void:
	world = map_room
	player_at = MapModel.player_at(world, room, tile)
	player_house = room.house if room != null and world.houses.has(room.house) else ""
	quest_house = quest_house_id if world.houses.has(quest_house_id) else ""
	quest_text = quest_step if quest_house != "" else ""
	selected = MapModel.start_house(world, player_house, Vector2i(player_at) if player_at.x >= 0 else world.start)
	_scroll = Vector2(_target_scroll())
	_target = _scroll
	_refresh_labels()
	_time = 0.0
	open()
	shown.emit(selected, player_house)


func _opened() -> void:
	_armed_frame = Engine.get_process_frames()


func _process(delta: float) -> void:
	if not is_open:
		return
	_time += delta
	if _scroll != _target:
		_scroll = _scroll.move_toward(_target, GLIDE)
	_canvas.queue_redraw()
	_top.queue_redraw()


## Moves the cursor to the next house that way. False when none lies that way.
func move_cursor(dir: Vector2i) -> bool:
	var to := MapModel.next_house(world, selected, dir)
	if to == selected:
		return false
	selected = to
	_target = Vector2(_target_scroll())
	_refresh_labels()
	moved.emit()
	return true


func _input(event: InputEvent) -> void:
	if not is_open or not event.is_pressed() or Engine.get_process_frames() <= _armed_frame:
		return
	if _is(event, &"btn_up", true):
		move_cursor(Vector2i.UP)
	elif _is(event, &"btn_down", true):
		move_cursor(Vector2i.DOWN)
	elif _is(event, &"btn_left", true):
		move_cursor(Vector2i.LEFT)
	elif _is(event, &"btn_right", true):
		move_cursor(Vector2i.RIGHT)
	elif _is(event, &"btn_b", false) or _is(event, &"btn_map", false):
		close()
	else:
		return
	get_viewport().set_input_as_handled()


## A press of `action` that counts (see `MenuList`): a held key repeats as echo events, and a stick held past its dead zone sends
## event after event, so only the one that crossed it counts.
func _is(event: InputEvent, action: StringName, allow_echo: bool) -> bool:
	if not event.is_action_pressed(action, allow_echo):
		return false
	return not event is InputEventJoypadMotion or Input.is_action_just_pressed(action)


## The picture's scroll that has the selected house in the middle of the window.
func _target_scroll() -> Vector2i:
	var image_size := Vector2i(world.cols, world.rows) * MapModel.PX
	var view := Vector2i(Game.VIEW_SIZE.x, view_height())
	var house: Dictionary = world.houses.get(selected, {})
	var focus := MapModel.center(house) * MapModel.PX if not house.is_empty() else Vector2(image_size) / 2.0
	return MapModel.scroll_for(image_size, view, focus)


## The address and the town of the house under the cursor, and whether the player is in it.
func _refresh_labels() -> void:
	var house: Dictionary = world.houses.get(selected, {})
	address_label.text = Loc.text("thread_%s_title" % selected.to_lower()) if not house.is_empty() else ""
	town_label.text = Loc.text(RoomData.AREA_KEYS.get(String(house.get("town", "")), "")) if not house.is_empty() else ""
	var accent: Color = MapModel.ACCENTS.get(String(house.get("town", "")), Palette.MIST)
	town_label.add_theme_color_override(&"font_color", accent)
	_here.visible = selected == player_house
	if selected == quest_house and quest_text != "":
		town_label.text = quest_text
		town_label.add_theme_color_override(&"font_color", Palette.GOLD)


# ---- drawing ----

func _draw_canvas() -> void:
	if world == null:
		return
	_canvas.draw_texture(MapModel.texture(world), -_scroll)
	var blink := int(_time / BLINK_SEC) % 2 == 0
	if quest_house != "":
		_draw_quest_marker()
	if selected != "":
		_draw_cursor(blink)
	if player_at.x >= 0:
		_draw_marker(_canvas, player_at * MapModel.PX - _scroll, blink)


## The marker of the legend, beside "Du är här" on the top row: the same square as on the map, on the same beat.
func _draw_legend() -> void:
	_draw_marker(_top, Vector2(LEGEND_X + MARKER_SIZE / 2.0, TOP_H / 2.0), int(_time / BLINK_SEC) % 2 == 0)


## Four corners round the footprint of the selected house, drawn a pixel out and, on the beat, two.
func _draw_cursor(blink: bool) -> void:
	var house: Dictionary = world.houses[selected]
	var rect := Rect2(MapModel.house_px(house)).grow(2.0 if blink else 1.0)
	rect.position -= _scroll
	var arm := 3.0
	var left := rect.position.x
	var top := rect.position.y
	var right := rect.end.x
	var bottom := rect.end.y
	for part: Rect2 in [
			Rect2(left, top, arm, 1), Rect2(left, top, 1, arm), Rect2(right - arm, top, arm, 1), Rect2(right - 1, top, 1, arm),
			Rect2(left, bottom - 1, arm, 1), Rect2(left, bottom - arm, 1, arm), Rect2(right - arm, bottom - 1, arm, 1), Rect2(right - 1, bottom - arm, 1, arm)]:
		_canvas.draw_rect(part, Palette.GOLD)


## The blinking marker: an ink-rimmed square that swaps red and gold.
func _draw_marker(on: CanvasItem, at: Vector2, blink: bool) -> void:
	var half := MARKER_SIZE / 2.0
	on.draw_rect(Rect2(at - Vector2(half, half), Vector2(MARKER_SIZE, MARKER_SIZE)), Palette.INK)
	on.draw_rect(Rect2(at - Vector2(half - 1, half - 1), Vector2(MARKER_SIZE - 2, MARKER_SIZE - 2)), Palette.RED if blink else Palette.GOLD)


## A gold exclamation mark over the house the quest log points to, nudging up and down.
func _draw_quest_marker() -> void:
	var rect := MapModel.house_px(world.houses[quest_house])
	var bob := 0.0 if int(_time / (BLINK_SEC * 2.0)) % 2 == 0 else -1.0
	var at := Vector2(rect.position.x + rect.size.x / 2.0 - 1.0, rect.position.y - 9.0 + bob) - _scroll
	_canvas.draw_rect(Rect2(at - Vector2(1, 1), Vector2(4, 8)), Palette.INK)
	_canvas.draw_rect(Rect2(at, Vector2(2, 4)), Palette.GOLD)
	_canvas.draw_rect(Rect2(at + Vector2(0, 5), Vector2(2, 1)), Palette.GOLD)
