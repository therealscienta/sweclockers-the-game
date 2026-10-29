# res://scripts/modes/room_data.gd
class_name RoomData
extends RefCounted
## One overworld room: the grid in data/rooms/<id>.txt plus its rows in rooms.csv, doors.csv, objects.csv and
## pickups.csv. Legend (docs/GDD-levels.md section 1): # wall, . floor, R road, D door, B boss link, N NPC, A board or help
## post, S shop point, K Kaffemaskin, I pickup, Z encounter zone, ~ hazard, P new-game start. The area props and
## decor of the tileset (slots 41 to 63) are placed by data/props.csv, not by a glyph: a prop stands on a `#` tile and keeps
## it solid, decor lies over a `.` or `Z` tile and is only drawn, and a hanging (a window, a pinboard, the top of a flight of stairs) is
## decor on the face of a wall, drawn over it, and the wall stays solid.
## A room is as big as its grid. A thread is one screen (COLS x ROWS); a bigger room, the map, scrolls (docs/GDD-tech.md section 22).

## The size of the screen in tiles: a thread is one screen, and a room of this size has a fixed view.
const COLS := 20
const ROWS := 11
const TILE := 16
const DATA := "res://data/"
const NO_TILE := Vector2i(-1, -1)
## First slot of each 2x2 block prop in the area tilesets (TL TR BL BR in four slots); 49 to 52 are single props, 53 to 63 decor.
const BLOCK_SLOTS: Array[int] = [41, 45]
const FIRST_SINGLE_SLOT := 49
const FIRST_DECOR_SLOT := 53
## The interior sets' furniture and hangings start here, the rows under the skin (the physical forum of 23 Oct, docs/ART-BIBLE.md
## section 12.9): a piece of furniture is a rectangle of props.csv, a hanging a single slot on a wall's face.
const FIRST_KIT_SLOT := 112
## How far round a town's rectangle its own walls reach (`wall_town_at`): the ring of wall round its yard and the top of its north wall.
const WALL_REACH := 2
## The tile of the screen the player stands on in a room that scrolls: 9 tiles to the left of them, 10 to the right, and the
## middle of the 11 rows.
const FOLLOW_COL := 9
const FOLLOW_ROW := 5
## Slots in a row of a tileset image, which is how far apart two rows of a rectangular prop are.
const SHEET_COLS := 16
## Area letter -> the key of the area's name in locale/sections/thread_titles.csv.
const AREA_KEYS: Dictionary[String, String] = {
	"S": "thread_area_startsidan", "M": "thread_area_marknad", "F": "thread_area_fyndtradar", "D": "thread_area_stationara",
	"G": "thread_area_grafikkort", "K": "thread_area_kylning", "O": "thread_area_ovriga",
}
## The ways a doors.csv `way` names, and `here`: the player stands on the destination tile itself.
const WAYS: Dictionary[String, Vector2i] = {"n": Vector2i.UP, "s": Vector2i.DOWN, "e": Vector2i.RIGHT, "w": Vector2i.LEFT}
const WAY_HERE := "here"
## The room the houses of `houses.csv` stand on, and the sizes of their interiors by house size.
const WORLD := "MAP"
const INTERIOR_SIZES: Dictionary[String, Vector2i] = {"S": Vector2i(9, 6), "M": Vector2i(14, 8), "L": Vector2i(20, 11)}
## The order the sizes are cut in when the interiors' skin is trimmed (data/constants.csv `SKIN_SIZES`): the large houses keep it longest.
const SIZE_RANK: Dictionary[String, int] = {"L": 0, "M": 1, "S": 2}
## First slot of each town's 4x3 front in ts_ov_map.png (`ts_ov_map.png` is 16 slots wide, a front reads row by row), and the
## columns of that front a house of each size is assembled from, left to right (docs/ART-BIBLE.md section 12.3). Column 1 is the
## door piece, on the bottom row of the front; the front is FRONT_ROWS tall.
const FRONT_BASE: Dictionary[String, int] = {"S": 64, "M": 68, "F": 72, "D": 76, "G": 112, "K": 116, "O": 120}
const FRONT_COLUMNS: Dictionary[String, Array] = {"S": [0, 1, 3], "M": [0, 1, 2, 3], "L": [0, 2, 1, 2, 2, 3]}
const FRONT_DOOR_COLUMN := 1
const FRONT_ROWS := 3
## A landmark house (houses.csv `landmark`) has a front of its own, six tiles read the same way from `LANDMARK_BASE`; its door is the
## third tile, where a large house's is.
const LANDMARK_BASE: Dictionary[String, int] = {"hall_d": 160, "hall_o": 166}
const LANDMARK_COLUMNS: Array = [0, 1, 2, 3, 4, 5]
const LANDMARK_DOOR_COLUMN := 2
## The modes of a zone (rooms.csv `zone`, map_regions.csv `zone`) and the glyphs a step can roll on: floor, road, pickup, start, a lane and a hazard.
const ZONE_HIDDEN := "hidden"
const ZONE_VISIBLE := "visible"
const ZONE_ALL := "all"
const ZONE_STAND := ".ZIPR~"
## The `gate` of a door that never opens: the front of a locked house (class `L`), a board that says it is under construction.
const GATE_LOCKED := "locked"
## The same for a road: the closed gate at the end of a stub (docs/WORLD-1.0.md section 5), a board that says the section is under construction.
const GATE_LOCKED_ROAD := "locked_road"
## The atom of the front of a house that opens in the story (class `H`, 1.4.0: S5, which the hack act opens; docs/GDD-tech.md section 37):
## `soon:<flag>` is shut and boarded like a locked house's front while the flag is unset, then an ordinary door.
const GATE_SOON := "soon:"

var id := ""
var area := ""  ## S, M, F, D, G, K or O
## The id of the house this room is the ground floor or the second floor of (houses.csv); "" for the map and for a room that no
## house owns. A second floor shows its house's title.
var house := ""
## The size of that house (L, M or S), "" with it.
var house_size := ""
## On the world map: the houses standing on it by id (houses.csv rows: {id, town, size, door, class, up, landmark}).
var houses: Dictionary[String, Dictionary] = {}
## The key of the tileset the room is drawn from (Art.TILESETS); the area's own unless rooms.csv names another.
var tileset := ""
var safe := false
## The room's own zone (rooms.csv `zone`, `zone_id`, `zone_scale`; docs/GDD-tech.md section 27): "" for none, `hidden` or `visible` for the
## lanes of `Z` tiles in the grid (visible ones are drawn as cable tangles), `all` for every tile that can be stood on. `zone_scale` multiplies
## ENC_CHANCE_STEP on its tiles and is the scale of a zone rectangle that names none.
var zone := ""
var zone_id := ""
var zone_scale := 0.0
## The zone rectangles of a room (map_regions.csv rows with a `zone`), in file order: {rect: Rect2i, mode, id, area, scale}. A zone row's `area`
## is the area whose reward multiplier and backdrop its fights use (blank: the room's), since a map's towns are not its zones.
var zones: Array[Dictionary] = []
var hazard_sprite := ""
## The page of a thread that runs over several rooms (D2 and D3 are pages 1 and 2 of 2); 0 for a thread of one room.
var page := 0
var pages := 0
var grid: PackedStringArray = []
var cols := COLS  ## the grid's width and height in tiles
var rows := ROWS
var start := NO_TILE
var doors: Dictionary[Vector2i, Dictionary] = {}  ## {kind, to, to_tile, gate, label, place, way}; kind is house (a front door and its way out), stairs (between the floors of a house), pager, link, derail (the front door of a house the Moderator watches, S16, section 28), boss, barrier or crumb; label is the key of its name, place the key of what fills its {place} or {area}, way where the player stands on arriving (see `arrival`)
var objects: Dictionary[Vector2i, Dictionary] = {}  ## {kind, id, sprite, home}; by the tile it stands on, solid, interact from a neighbour tile
## The objects `Overworld.object_present` keeps out of the room for now (the people of the hack act, 1.4.0); each build of the room asks again.
var absent: Array[Dictionary] = []
var pickups: Dictionary[Vector2i, Dictionary] = {}  ## {id, item_id, class}; walk over to collect
var props: Dictionary[Vector2i, int] = {}  ## tileset slot drawn on a # tile in place of the wall; a block covers four tiles, each with its own slot
var decor: Dictionary[Vector2i, int] = {}  ## tileset slot drawn over a . or Z tile; the player walks over it
var hangings: Dictionary[Vector2i, int] = {}  ## tileset slot drawn over the face of a # wall tile (a window, a board on the wall); the wall stays solid
var signs: Dictionary[Vector2i, String] = {}  ## the town signs hung on a hedge (town_signs.csv, A5): the tile of the left half -> the sprite id of its two-frame strip; they are pictures, not objects
var clerks: Dictionary[Vector2i, String] = {}  ## the NPC sprite of a person who stands on a # tile behind a shop point (clerks.csv): drawn over the wall, never an object
var rect_props: Array[Dictionary] = []  ## {at, w, h, slot}: the rectangles of props.csv with `w` and `h`, which a room without a tileset draws as a stand-in building
var regions: Array[Dictionary] = []  ## {rect: Rect2i, area}: the towns of a map, in file order (map_regions.csv); the last one that holds a tile wins


## The rooms of a data folder (the game's own, or a check's fixture).
static func load_all(dir := DATA) -> Dictionary[String, RoomData]:
	var rooms: Dictionary[String, RoomData] = {}
	for row in CsvTable.rows(dir + "rooms.csv"):
		var room := RoomData.new()
		room.id = row.id
		room.area = row.area
		room.tileset = row.get("tileset", "") if row.get("tileset", "") != "" else room.area
		room.safe = row.safe == "1"
		room.zone = row.get("zone", "")
		room.zone_id = row.get("zone_id", "")
		room.zone_scale = float(row.zone_scale)
		room.hazard_sprite = row.hazard
		room.page = int(row.page)
		room.pages = int(row.pages)
		room.grid = FileAccess.get_file_as_string("%srooms/%s.txt" % [dir, room.id]).split("\n", false)
		room.rows = room.grid.size()
		room.cols = room.grid[0].length() if room.rows > 0 else 0
		var starts := room.tiles_of("P")
		room.start = starts[0] if not starts.is_empty() else NO_TILE
		rooms[room.id] = room
	for row in CsvTable.rows(dir + "doors.csv"):
		rooms[row.room].doors[_tile(row)] = {
			"kind": row.kind, "to": row.to, "to_tile": Vector2i(int(row.to_col), int(row.to_row)), "gate": row.gate,
			"label": row.label, "place": row.place, "way": row.get("way", ""),
		}
	for row in CsvTable.rows(dir + "objects.csv"):
		rooms[row.room].objects[_tile(row)] = {"kind": row.kind, "id": row.id, "sprite": row.sprite, "home": _tile(row)}
	for row in CsvTable.rows(dir + "pickups.csv"):
		rooms[row.room].pickups[_tile(row)] = {"id": row.id, "item_id": row.item_id, "class": row["class"]}
	for row in CsvTable.rows(dir + "props.csv"):
		rooms[row.room]._place_prop(_tile(row), int(row.slot), int(row.get("w", "0")), int(row.get("h", "0")))
	if FileAccess.file_exists(dir + "clerks.csv"):
		for row in CsvTable.rows(dir + "clerks.csv"):
			rooms[row.room].clerks[_tile(row)] = String(row.sprite)
	if FileAccess.file_exists(dir + "town_signs.csv"):
		for row in CsvTable.rows(dir + "town_signs.csv"):
			rooms[row.room].signs[_tile(row)] = String(row.sprite)
	if FileAccess.file_exists(dir + "map_regions.csv"):
		for row in CsvTable.rows(dir + "map_regions.csv"):
			var rect := Rect2i(int(row.col), int(row.row), int(row.w), int(row.h))
			var room: RoomData = rooms[row.room]
			if String(row.get("zone", "")) == "":  # a town
				room.regions.append({"rect": rect, "area": row.area})
			else:  # a zone rectangle: a blank scale is the room's
				room.zones.append({"rect": rect, "mode": row.zone, "id": row.zone_id, "area": row.area if row.area != "" else room.area, "scale": float(row.scale) if String(row.get("scale", "")) != "" else room.zone_scale})
	var world: RoomData = rooms.get(WORLD)
	for house in load_houses(dir).values():
		if world != null:
			world.houses[house.id] = house
			world._place_front(house)
		for room_id: String in [house.id, house.up]:
			if rooms.has(room_id):
				rooms[room_id].house = house.id
				rooms[room_id].house_size = house.size
	return rooms


## The fake moderators' watch (1.4.0, docs/GDD-tech.md section 37): `guards.csv` (id, facings, sight) of a data folder, id -> {facings:
## Array of Vector2i, the ways the guard looks in turn (`d`, `u`, `l`, `r` separated by spaces), sight: tiles it sees ahead}. A folder without
## the file has none, and an object of kind `guard` with no row looks down and sees nothing (it only fights when spoken to).
static func load_guards(dir := DATA) -> Dictionary[String, Dictionary]:
	var ways := {"d": Vector2i.DOWN, "u": Vector2i.UP, "l": Vector2i.LEFT, "r": Vector2i.RIGHT}
	var found: Dictionary[String, Dictionary] = {}
	if FileAccess.file_exists(dir + "guards.csv"):
		for row in CsvTable.rows(dir + "guards.csv"):
			var facings: Array[Vector2i] = []
			for way in String(row.facings).split(" ", false):
				if ways.has(way):
					facings.append(ways[way])
			if facings.is_empty():
				facings.append(Vector2i.DOWN)
			found[row.id] = {"facings": facings, "sight": int(row.sight)}
	return found


## The houses of a data folder (`houses.csv`: id, town, size, col and row of the front door on the map, class, the id of the second
## floor, the landmark front): id -> {id, town, size, door: Vector2i, class, up, landmark}. A folder without the file has none.
static func load_houses(dir := DATA) -> Dictionary[String, Dictionary]:
	var found: Dictionary[String, Dictionary] = {}
	if FileAccess.file_exists(dir + "houses.csv"):
		for row in CsvTable.rows(dir + "houses.csv"):
			found[row.id] = {
				"id": row.id, "town": row.town, "size": row.size, "door": _tile(row), "class": row["class"], "up": row.up,
				"landmark": row.landmark,
			}
	return found


## The columns of the town's front that a house of `size` is assembled from, left to right, or the six of a landmark's own front.
static func front_columns(size: String, landmark := "") -> Array:
	return LANDMARK_COLUMNS if LANDMARK_BASE.has(landmark) else FRONT_COLUMNS.get(size, [])


## The column of the front that holds the door: the kit's door piece, or the third tile of a landmark's front.
static func front_door_column(landmark := "") -> int:
	return LANDMARK_DOOR_COLUMN if LANDMARK_BASE.has(landmark) else FRONT_DOOR_COLUMN


## The first slot of the front of a house in `ts_ov_map.png`: the town's, or the landmark's own.
static func front_base(house: Dictionary) -> int:
	return LANDMARK_BASE.get(house.get("landmark", ""), FRONT_BASE.get(house.town, 0))


## The rectangle on the map a house stands in: as wide as its columns, FRONT_ROWS tall, with the door piece on its bottom row.
static func front_rect(house: Dictionary) -> Rect2i:
	var columns := front_columns(house.size, house.get("landmark", ""))
	var door: Vector2i = house.door
	return Rect2i(door.x - columns.find(front_door_column(house.get("landmark", ""))), door.y - FRONT_ROWS + 1, columns.size(), FRONT_ROWS)


## The tileset slot of every tile of a house's front: the town's front (or the landmark's), a column per tile of the footprint, row by row.
static func front_tiles(house: Dictionary) -> Dictionary[Vector2i, int]:
	var slots: Dictionary[Vector2i, int] = {}
	var rect := front_rect(house)
	var columns := front_columns(house.size, house.get("landmark", ""))
	var base := front_base(house)
	for dy in rect.size.y:
		for dx in rect.size.x:
			slots[rect.position + Vector2i(dx, dy)] = base + int(columns[dx]) + SHEET_COLS * dy
	return slots


## Rooms that have moved: old id -> new id (room_moves.csv). A save that names an old room lands in the new one.
static func load_moves(dir := DATA) -> Dictionary[String, String]:
	var moves: Dictionary[String, String] = {}
	if FileAccess.file_exists(dir + "room_moves.csv"):
		for row in CsvTable.rows(dir + "room_moves.csv"):
			moves[row.old_room] = row.new_room
	return moves


## Where a player lands when the Moderator throws them out of a derail house (data/derail_landings.csv, `house,col,row,way`): house id ->
## {tile, facing}. A data folder without the file has no chases.
static func load_derail_landings(dir := DATA) -> Dictionary[String, Dictionary]:
	var landings: Dictionary[String, Dictionary] = {}
	if FileAccess.file_exists(dir + "derail_landings.csv"):
		for row in CsvTable.rows(dir + "derail_landings.csv"):
			landings[row.house] = {"tile": _tile(row), "facing": WAYS.get(String(row.way), Vector2i.DOWN)}
	return landings


## The top left of what the screen shows, in pixels, with the player's top left at `at` (a pixel of the room): the player stays at
## FOLLOW_COL, FOLLOW_ROW of the screen until the room's edge stops the camera, and a room that is smaller than the screen is
## centred. `size` is the room's size in pixels.
static func camera_for(size: Vector2i, at: Vector2i) -> Vector2i:
	var view := Vector2i(COLS, ROWS) * TILE
	var off := at - Vector2i(FOLLOW_COL, FOLLOW_ROW) * TILE
	for axis in 2:
		if size[axis] <= view[axis]:
			off[axis] = -floori(float(view[axis] - size[axis]) / 2.0)
		else:
			off[axis] = clampi(off[axis], 0, size[axis] - view[axis])
	return off


## The way a door at the edge of a thread points into the room. A tile that is not in the edge has no inward; it points down.
static func inward(door_tile: Vector2i, size := Vector2i(COLS, ROWS)) -> Vector2i:
	if door_tile.x == 0:
		return Vector2i.RIGHT
	if door_tile.x == size.x - 1:
		return Vector2i.LEFT
	if door_tile.y == size.y - 1:
		return Vector2i.UP
	return Vector2i.DOWN


## Art Bible id of the sprite on a door tile: pager doors sit in side walls, link and house doors in the top and bottom wall, and
## one anywhere else is a building's door on the map. Stairs show their direction by the glyph under them (`U` up, `V` down). A
## crumb's door has no sprite of its own: its object is the sign. The front door of a locked house (`gate` is `locked`) is boarded up,
## and so is a house that opens in the story (`soon:<flag>`) while it is shut (the overworld passes no gate once it is open), and a stub
## road's closed gate (`locked_road`) carries a notice, all in the map's tileset.
static func door_art(door_tile: Vector2i, kind: String, size := Vector2i(COLS, ROWS), glyph := "", gate := "") -> String:
	match kind:
		"stairs":
			return "ov_stairs_up" if glyph == "U" else "ov_stairs_down"
		"boss":
			return "ov_boss_link"
		"barrier":
			return "ov_barrier_stub" if gate == GATE_LOCKED_ROAD else "ov_barrier"
		"crumb":
			return ""
		"pager":
			return "ov_door_pager_" + ("w" if door_tile.x == 0 else "e")
	if door_tile.y == 0:
		return "ov_door_link_n"
	if door_tile.y == size.y - 1:
		return "ov_door_link_s"
	return "ov_door_boarded" if gate == GATE_LOCKED or gate.begins_with(GATE_SOON) else "ov_door_building"


## The name a door shows when the player faces it: "Nästa sida >", "Vidare: Grafikkort", the boss thread's title.
static func door_label(door: Dictionary) -> String:
	var place := Loc.text(String(door.place)) if not String(door.place).is_empty() else ""
	return Loc.text(String(door.label), {"place": place, "area": place})


## The key of the name an object shows when the player faces it ("" for an NPC, who has a name tab when he talks): the
## Kaffemaskin, a board, a help post, an annonstavla, the spot where an annons is put up, and a deal post of Dagens fynd.
static func object_label_key(object: Dictionary) -> String:
	if object.is_empty():
		return ""
	match String(object.kind):
		"kaffe":
			return "thread_obj_coffee"
		"news":
			return "thread_obj_news"
		"help":
			return "thread_obj_help"
		"fynd":
			return "thread_obj_daily"
		"annons":
			return "thread_obj_ads"
		"sell":
			return "thread_obj_sell"
		"deal":
			return "thread_f1_post_" + String(object.id).trim_prefix("deal_")
	return ""


static func _tile(row: Dictionary) -> Vector2i:
	return Vector2i(int(row.col), int(row.row))


## The key of this room's thread title (`thread_g2_title`); a second floor has its house's.
func title_key() -> String:
	return "thread_%s_title" % (house if house != "" else id).to_lower()


## The key of the name of this room's area (`thread_area_grafikkort`).
func area_key() -> String:
	return AREA_KEYS[area]


## True for a room bigger than the screen, which the camera follows the player through.
func scrolls() -> bool:
	return cols > COLS or rows > ROWS


## The size of the room in pixels.
func pixel_size() -> Vector2i:
	return Vector2i(cols, rows) * TILE


## The letter of the town whose walls a wall tile of the map wears (the sci-fi map, 23 Oct): the first town whose rectangle, grown by
## `WALL_REACH` tiles each way, holds the tile, so the hedge ring round a town and the top of its north wall are the town's; "" for a wall
## between the towns, which wears the map's own.
func wall_town_at(tile: Vector2i) -> String:
	for region in regions:
		if region.rect.grow(WALL_REACH).has_point(tile):
			return region.area
	return ""


## The letter of the town (a map_regions.csv rectangle) that holds a tile; "" for a tile in none, which is a road.
func region_at(tile: Vector2i) -> String:
	for i in range(regions.size() - 1, -1, -1):
		if regions[i].rect.has_point(tile):
			return regions[i].area
	return ""


## Where the player stands and which way they face on arriving by a door whose partner is `door_tile` in this room, given the
## door's `way`: n, s, e or w is one tile that way from the door, facing that way; `here` is the door tile itself, facing down;
## a blank `way` is one tile into the room from the edge the door is in. {tile, facing}.
func arrival(door_tile: Vector2i, way := "") -> Dictionary:
	if way == WAY_HERE:
		return {"tile": door_tile, "facing": Vector2i.DOWN}
	var facing: Vector2i = WAYS[way] if WAYS.has(way) else inward(door_tile, Vector2i(cols, rows))
	return {"tile": door_tile + facing, "facing": facing}


## One row of props.csv: a block anchored at its top left tile, a single prop, a piece of decor (a hanging when its tile is a wall), or
## (with `w` and `h`) a rectangle read from the tileset row by row, such as the front of a building or a piece of furniture. A
## rectangle's tiles that are `#` or `D` are props and the rest decor.
func _place_prop(at: Vector2i, slot: int, w := 0, h := 0) -> void:
	if w > 0 and h > 0:
		rect_props.append({"at": at, "w": w, "h": h, "slot": slot})
		for dy in h:
			for dx in w:
				var tile := at + Vector2i(dx, dy)
				var piece := slot + dx + SHEET_COLS * dy
				if glyph(tile) in ["#", "D"]:
					props[tile] = piece
				else:
					decor[tile] = piece
	elif slot >= FIRST_DECOR_SLOT and glyph(at) == "#":
		hangings[at] = slot
	elif slot >= FIRST_DECOR_SLOT:
		decor[at] = slot
	elif slot in BLOCK_SLOTS:
		for i in 4:
			props[at + Vector2i(i % 2, floori(i / 2.0))] = slot + i
	else:
		props[at] = slot


## A house's front: the town's front assembled by the size of the house, over the footprint. The footprint is `#` and the door
## tile `D` in the grid, so they are props; a tile that is not (a house on open ground) is decor. The rectangle also stands in for the
## front while the town's tileset is not drawn.
func _place_front(house: Dictionary) -> void:
	var rect := front_rect(house)
	rect_props.append({"at": rect.position, "w": rect.size.x, "h": rect.size.y, "slot": front_base(house)})
	var slots := front_tiles(house)
	for tile in slots:
		if glyph(tile) in ["#", "D"]:
			props[tile] = slots[tile]
		else:
			decor[tile] = slots[tile]


func glyph(tile: Vector2i) -> String:
	if tile.x < 0 or tile.y < 0 or tile.x >= cols or tile.y >= rows or tile.x >= grid[tile.y].length():
		return "#"
	return grid[tile.y][tile.x]


func tiles_of(g: String) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for y in grid.size():
		for x in grid[y].length():
			if grid[y][x] == g:
				found.append(Vector2i(x, y))
	return found


## The zone a step onto `tile` rolls in: {id, scale, mode, area}, or {} when there is none (docs/GDD-tech.md section 27). A zone rectangle
## holds every tile in it that can be stood on, and the last row that holds a tile wins; a room's own zone is `all` (every such tile) or
## the `Z` lanes of its grid. A door, an object, a wall or a stairs tile is in no zone.
func zone_at(tile: Vector2i) -> Dictionary:
	if not ZONE_STAND.contains(glyph(tile)):
		return {}
	for i in range(zones.size() - 1, -1, -1):
		if zones[i].rect.has_point(tile):
			return {"id": zones[i].id, "scale": zones[i].scale, "mode": zones[i].mode, "area": zones[i].area}
	if zone == ZONE_ALL or (zone != "" and glyph(tile) == "Z"):
		return {"id": zone_id, "scale": zone_scale, "mode": zone, "area": area}
	return {}


## True when some zone of the room is drawn (`visible`): the room then loads the tangle sprite.
func shows_zones() -> bool:
	return zone == ZONE_VISIBLE or zones.any(func(z: Dictionary) -> bool: return z.mode == ZONE_VISIBLE)


## The ids of every zone of the room, rectangles and the room's own.
func zone_ids() -> Array[String]:
	var ids: Array[String] = []
	for z in zones:
		if not ids.has(z.id):
			ids.append(z.id)
	if zone != "" and not ids.has(zone_id):
		ids.append(zone_id)
	return ids
