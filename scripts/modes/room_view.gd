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
##
## A5 (docs/GDD-tech.md section 34): the picture is laid in three passes, so a shadow lies on the floor and under everything that stands on
## it. First the ground with the shade a wall leaves on it and the decor over that, then the shadows the props and the objects cast
## (down and to the right, light from the top left), then the walls and the props. A wall is drawn after the shadows, so no shadow
## falls on a wall, and the whole is a handful of quads from textures that `CastShadow` makes once. A hanging (props.csv decor on a wall
## tile: a window, a pinboard, the top of a flight of stairs) is drawn over its wall in the last pass and casts no shadow.

const TILE := RoomData.TILE
const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
## The most variants of one strip a tile picks from: the floors and the road have four, the paving of a town eight.
const MAX_VARIANTS := 8
## Roofs of the stand-in buildings, picked by the prop's slot, until the map tileset has real fronts.
const ROOFS: Array[Color] = [Palette.MAROON, Palette.NAVY, Palette.FOREST, Palette.BROWN, Palette.VIOLET, Palette.STEEL, Palette.ORANGE]

var room: RoomData
var _wall: Texture2D
var _floor: Texture2D
var _road: Texture2D
var _zone: Texture2D  ## null while the room has no visible zone
var _grounds: Dictionary[String, Texture2D] = {}  ## a map's paving by the letter of the town (A5); empty for a thread, which has the one floor
var _town_walls: Dictionary[String, Texture2D] = {}  ## a map's walls by the letter of the town (the sci-fi map); empty for a thread, which has the one wall
var _sheet: Texture2D  ## the room's whole tileset, null while it is not drawn: props then stay walls and decor is left out
## The first tile the camera sees, and how many it takes to cover the screen and a step: a tile row or column is drawn from here
## to here, so a redraw is only needed when the camera crosses a tile.
var _first := Vector2i.ZERO
## Debug: tints the hidden encounter zones.
var show_zones := false: set = _set_show_zones
## How many tiles the last redraw drew (a check reads it: a map draws the screen's worth, not its own size).
var drawn := 0
## Shadows (A5): the rows of shade under a wall that is north of a floor tile and the columns beside one that is west of it, and how far a
## prop's shadow lies to the right of it and below it. The overworld sets them from the SHADE_* rows of data/constants.csv, since a view that
## a check makes on its own names no autoload.
var shade_top := 3
var shade_side := 2
var shadow_offset := Vector2i(1, 2)
## Interiors (A5): how many house sizes wear the skin that repeats their front (`RoomData.SIZE_RANK`, data/constants.csv `SKIN_SIZES`); the
## overworld sets it, and a check that makes its own view leaves all three.
var skin_sizes := 3
## Draws the shade of the walls and the shadows of the props and the objects; the Art Bible's calm look is on, a check turns it off to see
## the plain tiles.
var shadows := true: set = _set_shadows
## The tile of each object that casts a shadow (a board, the Kaffemaskin, a sign), with the strip it is drawn from: its first frame is the shape.
var _cast: Dictionary[Vector2i, Texture2D] = {}


func set_room(value: RoomData) -> void:
	room = value
	var skin: bool = room.house != "" and RoomData.SIZE_RANK.get(room.house_size, RoomData.SIZE_RANK.size()) < skin_sizes
	_wall = Art.skin("ov_wall_skin", room.tileset) if skin else null
	_floor = Art.skin("ov_floor_skin", room.tileset) if skin else null
	if _wall == null or _floor == null:  # the plain look: a room that is not a house, a size that is cut, or a set with no skin drawn
		_wall = Art.tile("ov_wall", room.tileset)
		_floor = Art.tile("ov_floor", room.tileset)
	_road = Art.tile("ov_road", room.tileset)
	_zone = Art.tile("ov_tangle", room.tileset) if room.shows_zones() else null
	_sheet = Art.tileset(room.tileset)
	_grounds.clear()
	_town_walls.clear()
	if not room.regions.is_empty():
		for town in RoomData.AREA_KEYS:
			var paving := Art.ground(town, room.tileset)
			if paving != null:
				_grounds[town] = paving
			var walls := Art.town_wall(town, room.tileset)
			if walls != null:
				_town_walls[town] = walls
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
			if _is_wall(tile):
				continue
			var at := Rect2(Vector2(tile * TILE), Vector2(TILE, TILE))
			var zone := room.zone_at(tile)
			var strip := _strip_of(tile, zone)
			draw_texture_rect_region(strip, at, Rect2(_variant(strip, tile) * TILE, 0, TILE, TILE))
			if shadows and not room.props.has(tile):
				_draw_wall_shade(tile, at, strip)
			if _sheet != null and room.decor.has(tile) and not room.props.has(tile):
				draw_texture_rect_region(_sheet, at, Art.slot_rect(room.decor[tile]))
			if show_zones and not zone.is_empty():
				draw_rect(at, Color(Palette.GOLD, 0.35))
	if shadows:  # a prop or an object just off the screen to the left or above still throws its shadow in
		_draw_shadows(Vector2i(maxi(_first.x - 1, 0), maxi(_first.y - 1, 0)), last)
	for y in range(_first.y, last.y):
		for x in range(_first.x, last.x):
			var tile := Vector2i(x, y)
			var at := Rect2(Vector2(tile * TILE), Vector2(TILE, TILE))
			if _is_wall(tile):
				var wall: Texture2D = _wall if _town_walls.is_empty() else _town_walls.get(room.wall_town_at(tile), _wall)
				draw_texture_rect_region(wall, at, Rect2(_wall_mask(tile) * TILE, 0, TILE, TILE))
				if _sheet != null and room.hangings.has(tile):  # a window or a board on the wall's face
					draw_texture_rect_region(_sheet, at, Art.slot_rect(room.hangings[tile]))
			elif _sheet != null and room.props.has(tile):
				draw_texture_rect_region(_sheet, at, Art.slot_rect(room.props[tile]))
	if _sheet == null:
		for prop in room.rect_props:
			if Rect2i(prop.at, Vector2i(prop.w, prop.h)).intersects(Rect2i(_first, last - _first)):
				_draw_stand_in(prop)


## The strip a floor tile is drawn from: the room's floor, the road, or the cable tangle of a visible zone.
func _strip_of(tile: Vector2i, zone: Dictionary) -> Texture2D:
	var glyph := room.glyph(tile)
	var strip := _floor
	if glyph == "R" or (glyph == "D" and room.doors.get(tile, {}).get("kind", "") == "barrier"):  # a road, and under a barrier
		strip = _road
	elif (glyph == "P" or glyph == "I") and _touches_road(tile):  # the map's start tile and its two pickups lie in a road
		strip = _road
	elif glyph == "A" and _in_street(tile):  # a door sign stands in the street in front of its house
		strip = _road
	elif not _grounds.is_empty():  # a floor tile of a town is the town's paving, the fields between them stay the plain floor
		strip = _grounds.get(room.region_at(tile), _floor)
	if _zone != null and zone.get("mode", "") == RoomData.ZONE_VISIBLE:
		strip = _zone
	return strip


## The shade a wall leaves on the floor of `tile`: along its north edge when a wall stands north of it, along its west edge when one
## stands west (the light comes from the top left, so those are the edges in the shade).
func _draw_wall_shade(tile: Vector2i, at: Rect2, strip: Texture2D) -> void:
	var north := _is_wall(tile + Vector2i.UP)
	var west := _is_wall(tile + Vector2i.LEFT)
	if north or west:
		draw_texture(CastShadow.band(shade_top, shade_side, north, west, CastShadow.shade_on(strip)), at.position)


## The silhouette of every prop and object of the tiles `from` to `to` (exclusive), moved by `shadow_offset`, in the shade of the floor under it.
func _draw_shadows(from: Vector2i, to: Vector2i) -> void:
	for y in range(from.y, to.y):
		for x in range(from.x, to.x):
			var tile := Vector2i(x, y)
			var texture: Texture2D = null
			var region := Rect2i(0, 0, TILE, TILE)
			if _sheet != null and room.props.has(tile):
				texture = _sheet
				region = Rect2i(Art.slot_rect(room.props[tile]))
			elif _cast.has(tile):
				texture = _cast[tile]
			if texture == null:
				continue
			var shadow := CastShadow.silhouette(texture, region, shade_at(tile), shadow_offset)
			if shadow != null:
				draw_texture(shadow, Vector2(tile * TILE))


## The shade of the floor under `tile`, which is the colour of what falls on it.
func shade_at(tile: Vector2i) -> Color:
	return CastShadow.shade_on(_strip_of(tile, room.zone_at(tile)))


## The objects that cast a shadow: tile -> the strip each is drawn from (the overworld says it when it builds its props).
func set_cast(cast: Dictionary[Vector2i, Texture2D]) -> void:
	_cast = cast
	queue_redraw()


func _set_shadows(value: bool) -> void:
	shadows = value
	queue_redraw()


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


## Which frame of a strip a tile uses: one of the strip's variants (at most eight), by position, so the speckle does not repeat in rows.
func _variant(strip: Texture2D, tile: Vector2i) -> int:
	var variants := maxi(strip.get_width() / TILE, 1)
	return posmod(hash(Vector3i(tile.x, tile.y, room.id.hash())), mini(variants, MAX_VARIANTS))


## True when the tiles left and right of `tile` are road (`R`): a sign that stands in a street, drawn on the road, not on a square of paving.
func _in_street(tile: Vector2i) -> bool:
	return room.glyph(tile + Vector2i.LEFT) == "R" and room.glyph(tile + Vector2i.RIGHT) == "R"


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
