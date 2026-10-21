# res://scripts/map_model.gd
class_name MapModel
extends RefCounted
## What the map screen (V7, docs/GDD-tech.md section 29) draws and how its cursor moves, worked out from the real data: the grid of
## `MAP`, the towns of `map_regions.csv` and the houses of `houses.csv`, so the screen always matches the world and grows with it. It
## has no node and names no autoload, so a `--script` check can run it. The screen is `MapScreen` (`scripts/ui/map_screen.gd`).

## Pixels a tile takes on the map screen. The map image is `cols * PX` by `rows * PX`.
const PX := 4
## The colour of each town on the map: the frame of its rectangle, the roofs of its houses and its name under the cursor. The art bible's
## accent row (section 1) where it is distinct; Grafikkort's orange is red here, since Marknad has it, and Kylning's navy is sky.
const ACCENTS: Dictionary[String, Color] = {
	"S": Palette.GOLD, "M": Palette.ORANGE, "F": Palette.LIME, "D": Palette.SAND,
	"G": Palette.RED, "K": Palette.SKY, "O": Palette.VIOLET,
}
const WALL := Palette.DUSK
const WALL_DEEP := Palette.INK
const FLOOR := Palette.STEEL
const ROAD := Palette.MIST
const HOUSE := Palette.PAPER
const DOOR := Palette.INK
## A cursor move looks this far across for the next house, and a house off the line pays this much per tile of being off it.
const OFF_LINE := 2.0

## The texture of the last world drawn, so the map is built once: the grid and the houses it was built from decide whether it still holds.
static var _cache: ImageTexture
static var _cache_key := 0


## The map as one image, `PX` pixels a tile: dark walls, light roads, a frame round each town and a house at every footprint of
## `houses`. Nothing shows what is inside a house.
static func image(world: RoomData) -> Image:
	var img := Image.create(world.cols * PX, world.rows * PX, false, Image.FORMAT_RGBA8)
	img.fill(WALL_DEEP)
	for y in world.rows:
		for x in world.cols:
			var at := Vector2i(x, y)
			var color := _tile_color(world, at)
			if color != WALL_DEEP:
				img.fill_rect(Rect2i(x * PX, y * PX, PX, PX), color)
	for region: Dictionary in world.regions:
		var rect: Rect2i = region.rect
		var accent: Color = ACCENTS.get(String(region.area), Palette.MIST)
		var px := Rect2i(rect.position * PX, rect.size * PX)
		img.fill_rect(Rect2i(px.position, Vector2i(px.size.x, 1)), accent)
		img.fill_rect(Rect2i(px.position.x, px.end.y - 1, px.size.x, 1), accent)
		img.fill_rect(Rect2i(px.position, Vector2i(1, px.size.y)), accent)
		img.fill_rect(Rect2i(px.end.x - 1, px.position.y, 1, px.size.y), accent)
	for house: Dictionary in world.houses.values():
		_draw_house(img, house)
	return img


## `image`, built once and kept: the world does not change while the game runs.
static func texture(world: RoomData) -> ImageTexture:
	var key := hash([world.grid, world.regions.size(), world.houses.size()])
	if _cache == null or _cache_key != key:
		_cache = ImageTexture.create_from_image(image(world))
		_cache_key = key
	return _cache


static func _tile_color(world: RoomData, at: Vector2i) -> Color:
	match world.glyph(at):
		"#":
			return WALL if _touches_open(world, at) else WALL_DEEP
		"R", "D":
			return ROAD
	return FLOOR


## A wall tile that has a way to stand beside it, in any of the eight directions: the rim of the map's dark ground.
static func _touches_open(world: RoomData, at: Vector2i) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if (dx != 0 or dy != 0) and world.glyph(at + Vector2i(dx, dy)) != "#":
				return true
	return false


## A house: the town's colour for the roof row, paper for the walls, ink for the door. Every house looks alike, so the map says nothing
## about what is inside or whether the door opens.
static func _draw_house(img: Image, house: Dictionary) -> void:
	var rect := RoomData.front_rect(house)
	var accent: Color = ACCENTS.get(String(house.town), Palette.MIST)
	var px := Rect2i(rect.position * PX, rect.size * PX)
	img.fill_rect(px, HOUSE)
	img.fill_rect(Rect2i(px.position, Vector2i(px.size.x, PX)), accent)
	var door: Vector2i = house.door * PX
	img.fill_rect(Rect2i(door.x + 1, door.y + 1, PX - 2, PX - 1), DOOR)


# ---- the houses ----

## The footprint of a house in image pixels.
static func house_px(house: Dictionary) -> Rect2i:
	var rect := RoomData.front_rect(house)
	return Rect2i(rect.position * PX, rect.size * PX)


## The middle of a house's footprint, in tiles.
static func center(house: Dictionary) -> Vector2:
	var rect := RoomData.front_rect(house)
	return Vector2(rect.position) + Vector2(rect.size) * 0.5


## The house the cursor starts on: the one the player is in, or the nearest to the tile they stand on. "" when the world has no house.
static func start_house(world: RoomData, house_id: String, tile: Vector2i) -> String:
	if world.houses.has(house_id):
		return house_id
	var best := ""
	var best_d := INF
	for id: String in world.houses:
		var d := Vector2(tile).distance_squared_to(center(world.houses[id]))
		if d < best_d:
			best_d = d
			best = id
	return best


## Where the player's marker is, in tiles: the tile they stand on, or the middle of the house they are in. Vector2(-1, -1) for a player
## in a room that is neither the map nor a house of it.
static func player_at(world: RoomData, room: RoomData, tile: Vector2i) -> Vector2:
	if room == null:
		return Vector2(-1, -1)
	if room.id == world.id:
		return Vector2(tile) + Vector2(0.5, 0.5)
	if world.houses.has(room.house):
		return center(world.houses[room.house])
	return Vector2(-1, -1)


## The house the cursor goes to when `dir` is pressed on `from`: the nearest one that lies that way, a house off the line paying
## `OFF_LINE` for every tile off it. A house within the quarter that dir points into is always preferred to one outside it. `from` when no
## house lies that way.
static func next_house(world: RoomData, from: String, dir: Vector2i) -> String:
	if not world.houses.has(from):
		return from
	var here := center(world.houses[from])
	var best := from
	var best_score := INF
	for id: String in world.houses:
		if id == from:
			continue
		var delta := center(world.houses[id]) - here
		var along := delta.x * dir.x + delta.y * dir.y
		if along <= 0.0:
			continue
		var across := absf(delta.x * dir.y - delta.y * dir.x)
		var score := along + across * OFF_LINE + (0.0 if across <= along else 1000.0)
		if score < best_score:
			best_score = score
			best = id
	return best


## Every house the cursor can reach from `from` by presses of the four directions: for a check that no house is out of the cursor's reach.
static func reachable(world: RoomData, from: String) -> Array[String]:
	var seen: Array[String] = [from]
	var queue: Array[String] = [from]
	while not queue.is_empty():
		var id: String = queue.pop_front()
		for dir: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var to := next_house(world, id, dir)
			if not seen.has(to):
				seen.append(to)
				queue.append(to)
	return seen


## The scroll of the map under a viewport of `view` pixels when `focus` (image pixels) is to be in the middle: clamped to the image,
## and an image smaller than the viewport on an axis is centred on it (a negative offset).
static func scroll_for(image_size: Vector2i, view: Vector2i, focus: Vector2) -> Vector2i:
	var out := Vector2i.ZERO
	for axis in 2:
		var spare := image_size[axis] - view[axis]
		if spare <= 0:
			out[axis] = spare / 2  # negative: the image sits this far in
		else:
			out[axis] = clampi(roundi(focus[axis] - view[axis] / 2.0), 0, spare)
	return out
