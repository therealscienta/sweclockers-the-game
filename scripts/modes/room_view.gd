# res://scripts/modes/room_view.gd
class_name RoomView
extends Node2D
## Draws a room's walls and floor from its area's tileset. Walls pick their autotile by neighbour mask (N 1, E 2, S 4, W 8; doors and the
## outside of the room count as solid), floors pick one of four speck variants by position. A `#` tile with a prop (props.csv)
## is drawn as floor with the prop over it and counts as open to the walls around it; decor is drawn over a floor tile. Doors,
## objects and pickups are sprites in the Props node, not drawn here.

const TILE := RoomData.TILE
const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

var room: RoomData
var _wall: Texture2D
var _floor: Texture2D
var _sheet: Texture2D  ## the area's whole tileset, null while it is not drawn: props then stay walls and decor is left out
## Debug: tints the hidden encounter zones.
var show_zones := false: set = _set_show_zones


func set_room(value: RoomData) -> void:
	room = value
	_wall = Art.tile("ov_wall", room.area)
	_floor = Art.tile("ov_floor", room.area)
	_sheet = Art.tileset(room.area)
	queue_redraw()


func _set_show_zones(value: bool) -> void:
	show_zones = value
	queue_redraw()


func _draw() -> void:
	if room == null:
		return
	for y in RoomData.ROWS:
		for x in RoomData.COLS:
			var tile := Vector2i(x, y)
			var at := Rect2(Vector2(tile * TILE), Vector2(TILE, TILE))
			if _is_wall(tile):
				draw_texture_rect_region(_wall, at, Rect2(_wall_mask(tile) * TILE, 0, TILE, TILE))
				continue
			var variant := posmod(hash(Vector3i(x, y, room.id.hash())), 4)
			draw_texture_rect_region(_floor, at, Rect2(variant * TILE, 0, TILE, TILE))
			if _sheet != null and (room.props.has(tile) or room.decor.has(tile)):
				draw_texture_rect_region(_sheet, at, Art.slot_rect(room.props.get(tile, room.decor.get(tile, 0))))
			if show_zones and room.glyph(tile) == "Z":
				draw_rect(at, Color(Palette.GOLD, 0.35))


## A `#` tile drawn as a wall: not one that stands as a prop.
func _is_wall(tile: Vector2i) -> bool:
	return room.glyph(tile) == "#" and not (_sheet != null and room.props.has(tile))


func _wall_mask(tile: Vector2i) -> int:
	var mask := 0
	for bit in SIDES.size():
		var next := tile + SIDES[bit]
		if _is_wall(next) or room.glyph(next) in ["D", "B"]:
			mask |= 1 << bit
	return mask
