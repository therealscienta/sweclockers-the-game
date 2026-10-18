# res://scripts/modes/room_view.gd
class_name RoomView
extends Node2D
## Draws a room's walls and floor from its area's tileset. Walls pick their autotile by neighbour mask (N 1, E 2, S 4, W 8; doors and the
## outside of the room count as solid), floors pick one of four speck variants by position. Doors, objects and
## pickups are sprites in the Props node, not drawn here.

const TILE := RoomData.TILE
const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

var room: RoomData
var _wall: Texture2D
var _floor: Texture2D
## Debug: tints the hidden encounter zones.
var show_zones := false: set = _set_show_zones


func set_room(value: RoomData) -> void:
	room = value
	_wall = Art.tile("ov_wall", room.area)
	_floor = Art.tile("ov_floor", room.area)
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
			if room.glyph(tile) == "#":
				draw_texture_rect_region(_wall, at, Rect2(_wall_mask(tile) * TILE, 0, TILE, TILE))
				continue
			var variant := posmod(hash(Vector3i(x, y, room.id.hash())), 4)
			draw_texture_rect_region(_floor, at, Rect2(variant * TILE, 0, TILE, TILE))
			if show_zones and room.glyph(tile) == "Z":
				draw_rect(at, Color(Palette.GOLD, 0.35))


func _wall_mask(tile: Vector2i) -> int:
	var mask := 0
	for bit in SIDES.size():
		if room.glyph(tile + SIDES[bit]) in ["#", "D", "B"]:
			mask |= 1 << bit
	return mask
