# res://scripts/modes/room_view.gd
class_name RoomView
extends Node2D
## Draws a room's walls and floor from its area's tileset. Walls pick their autotile by neighbour mask (N 1, E 2, S 4, W 8; doors and the
## outside of the room count as solid), floors pick one of four speck variants by position. A `#` tile with a prop (props.csv)
## is drawn as floor with the prop over it and counts as open to the walls around it, and so does the tile a clerk stands on
## (clerks.csv, a person behind a counter: the sprite is the overworld's); decor is drawn over a floor tile. A road
## tile (`R`) is drawn as the road (so is a start tile `P` that touches one), and a tile of a visible zone (`RoomData.zone_at`, docs/GDD-tech.md
## section 27) as the cable tangles, over road and floor alike.
## Doors, objects and pickups are sprites in the Props node, not drawn here. A room bigger than the screen is drawn only
## where the camera sees it (`set_view`), so the web build does not draw a map of 2600 tiles every frame.

const TILE := RoomData.TILE
const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
## Roofs of the stand-in buildings, picked by the prop's slot, until the map tileset has real fronts.
const ROOFS: Array[Color] = [Palette.MAROON, Palette.NAVY, Palette.FOREST, Palette.BROWN, Palette.VIOLET, Palette.STEEL, Palette.ORANGE]

var room: RoomData
var _wall: Texture2D
var _floor: Texture2D
var _road: Texture2D
var _zone: Texture2D  ## null while the room has no visible zone
var _sheet: Texture2D  ## the room's whole tileset, null while it is not drawn: props then stay walls and decor is left out
## The first tile the camera sees, and how many it takes to cover the screen and a step: a tile row or column is drawn from here
## to here, so a redraw is only needed when the camera crosses a tile.
var _first := Vector2i.ZERO
## Debug: tints the hidden encounter zones.
var show_zones := false: set = _set_show_zones
## How many tiles the last redraw drew (a check reads it: a map draws the screen's worth, not its own size).
var drawn := 0


func set_room(value: RoomData) -> void:
	room = value
	_wall = Art.tile("ov_wall", room.tileset)
	_floor = Art.tile("ov_floor", room.tileset)
	_road = Art.tile("ov_road", room.tileset)
	_zone = Art.tile("ov_tangle", room.tileset) if room.shows_zones() else null
	_sheet = Art.tileset(room.tileset)
	_first = Vector2i.ZERO
	queue_redraw()


## The first tile of the room the camera sees (a pixel offset divided by the tile size, rounded down). The view is drawn again when
## it moves to another tile, and never for a room that is one screen.
func set_view(first: Vector2i) -> void:
	if room == null or not room.scrolls():
		return
	first = first.clamp(Vector2i.ZERO, Vector2i(maxi(room.cols - 1, 0), maxi(room.rows - 1, 0)))
	if first != _first:
		_first = first
		queue_redraw()


func _set_show_zones(value: bool) -> void:
	show_zones = value
	queue_redraw()


func _draw() -> void:
	if room == null:
		return
	# One tile more than the screen holds each way, for the step in progress.
	var last := Vector2i(mini(_first.x + RoomData.COLS + 1, room.cols), mini(_first.y + RoomData.ROWS + 1, room.rows))
	drawn = maxi(last.x - _first.x, 0) * maxi(last.y - _first.y, 0)
	for y in range(_first.y, last.y):
		for x in range(_first.x, last.x):
			var tile := Vector2i(x, y)
			var at := Rect2(Vector2(tile * TILE), Vector2(TILE, TILE))
			if _is_wall(tile):
				draw_texture_rect_region(_wall, at, Rect2(_wall_mask(tile) * TILE, 0, TILE, TILE))
				continue
			var glyph := room.glyph(tile)
			var strip := _floor
			if glyph == "R" or (glyph == "D" and room.doors.get(tile, {}).get("kind", "") == "barrier"):  # a road, and under a barrier
				strip = _road
			elif glyph == "P" and _touches_road(tile):  # the map's start tile lies in a road
				strip = _road
			var zone := room.zone_at(tile)
			if _zone != null and zone.get("mode", "") == RoomData.ZONE_VISIBLE:
				strip = _zone
			draw_texture_rect_region(strip, at, Rect2(_variant(strip, tile) * TILE, 0, TILE, TILE))
			if _sheet != null and (room.props.has(tile) or room.decor.has(tile)):
				draw_texture_rect_region(_sheet, at, Art.slot_rect(room.props.get(tile, room.decor.get(tile, 0))))
			if show_zones and not zone.is_empty():
				draw_rect(at, Color(Palette.GOLD, 0.35))
	if _sheet == null:
		for prop in room.rect_props:
			if Rect2i(prop.at, Vector2i(prop.w, prop.h)).intersects(Rect2i(_first, last - _first)):
				_draw_stand_in(prop)


## A building front with no tileset behind it: an ink outline, a mist wall, a roof of one tile row and a row of windows. The
## door tile inside it is a sprite that is drawn over this.
func _draw_stand_in(prop: Dictionary) -> void:
	var rect := Rect2(Vector2(prop.at * TILE), Vector2(prop.w, prop.h) * TILE)
	draw_rect(rect, Palette.INK)
	draw_rect(rect.grow(-1.0), Palette.MIST)
	draw_rect(Rect2(rect.position + Vector2.ONE, Vector2(rect.size.x - 2.0, TILE - 1.0)), ROOFS[absi(int(prop.slot)) % ROOFS.size()])
	if prop.h < 2:
		return
	var y := rect.position.y + TILE + 3.0
	for x in range(int(rect.position.x) + 5, int(rect.end.x) - 9, 14):
		draw_rect(Rect2(x, y, 8, 8), Palette.INK)
		draw_rect(Rect2(x + 1, y + 1, 6, 6), Palette.SKY)


## Which frame of a strip a tile uses: one of the strip's variants, by position, so the speckle does not repeat in rows.
func _variant(strip: Texture2D, tile: Vector2i) -> int:
	var variants := maxi(strip.get_width() / TILE, 1)
	return posmod(hash(Vector3i(tile.x, tile.y, room.id.hash())), mini(variants, 4))


## True when a road tile (`R`) lies next to `tile`.
func _touches_road(tile: Vector2i) -> bool:
	for side in SIDES:
		if room.glyph(tile + side) == "R":
			return true
	return false


## A `#` tile drawn as a wall: not one that stands as a prop, and not one a clerk stands on (that is floor under the sprite).
func _is_wall(tile: Vector2i) -> bool:
	return room.glyph(tile) == "#" and not (_sheet != null and room.props.has(tile)) and not room.clerks.has(tile)


func _wall_mask(tile: Vector2i) -> int:
	var mask := 0
	for bit in SIDES.size():
		var next := tile + SIDES[bit]
		if _is_wall(next) or room.glyph(next) in ["D", "B"]:
			mask |= 1 << bit
	return mask
