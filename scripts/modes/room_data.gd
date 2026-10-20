# res://scripts/modes/room_data.gd
class_name RoomData
extends RefCounted
## One overworld room: the grid in data/rooms/<id>.txt plus its rows in rooms.csv, doors.csv, objects.csv and
## pickups.csv. Legend (docs/GDD-levels.md section 1): # wall, . floor, R road, D door, B boss link, N NPC, A board or help
## post, S shop point, K Kaffemaskin, I pickup, Z encounter zone, ~ hazard, P new-game start. The area props and
## decor of the tileset (slots 41 to 63) are placed by data/props.csv, not by a glyph: a prop stands on a `#` tile and keeps
## it solid, decor lies over a `.` or `Z` tile and is only drawn.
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

var id := ""
var area := ""  ## S, M, F, D, G, K or O
## The key of the tileset the room is drawn from (Art.TILESETS); the area's own unless rooms.csv names another.
var tileset := ""
var safe := false
var zone_scale := 0.0  ## multiplies ENC_CHANCE_STEP on this room's Z tiles
var split_x := 0  ## 0 = one zone; otherwise Z tiles at x <= split_x are zone "<id>w" and the rest "<id>e"
var hazard_sprite := ""
## The sprite a Z tile is drawn as; "" keeps the zone hidden (a thread's lane), a tile id shows it (the map's cable tangles).
var zone_sprite := ""
## The page of a thread that runs over several rooms (D2 and D3 are pages 1 and 2 of 2); 0 for a thread of one room.
var page := 0
var pages := 0
var grid: PackedStringArray = []
var cols := COLS  ## the grid's width and height in tiles
var rows := ROWS
var start := NO_TILE
var doors: Dictionary[Vector2i, Dictionary] = {}  ## {kind, to, to_tile, gate, label, place, way}; kind is pager, link, derail (a link that the Moderator watches, S16), boss, barrier or crumb; label is the key of its name, place the key of what fills its {place} or {area}, way where the player stands on arriving (see `arrival`)
var objects: Dictionary[Vector2i, Dictionary] = {}  ## {kind, id, sprite, home}; by the tile it stands on, solid, interact from a neighbour tile
var pickups: Dictionary[Vector2i, Dictionary] = {}  ## {id, item_id, class}; walk over to collect
var props: Dictionary[Vector2i, int] = {}  ## tileset slot drawn on a # tile in place of the wall; a block covers four tiles, each with its own slot
var decor: Dictionary[Vector2i, int] = {}  ## tileset slot drawn over a . or Z tile; the player walks over it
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
		room.zone_scale = float(row.zone_scale)
		room.split_x = int(row.split_x)
		room.hazard_sprite = row.hazard
		room.zone_sprite = row.get("zone_sprite", "")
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
	if FileAccess.file_exists(dir + "map_regions.csv"):
		for row in CsvTable.rows(dir + "map_regions.csv"):
			rooms[row.room].regions.append({"rect": Rect2i(int(row.col), int(row.row), int(row.w), int(row.h)), "area": row.area})
	return rooms


## Rooms that have moved: old id -> new id (room_moves.csv). A save that names an old room lands in the new one.
static func load_moves(dir := DATA) -> Dictionary[String, String]:
	var moves: Dictionary[String, String] = {}
	if FileAccess.file_exists(dir + "room_moves.csv"):
		for row in CsvTable.rows(dir + "room_moves.csv"):
			moves[row.old_room] = row.new_room
	return moves


## Where the Moderator appears on the map for a chase out of a thread (data/mod_spawns.csv, `room,col,row`): thread room id -> tile of
## the map. A data folder without the file has no chases.
static func load_mod_spawns(dir := DATA) -> Dictionary[String, Vector2i]:
	var spawns: Dictionary[String, Vector2i] = {}
	if FileAccess.file_exists(dir + "mod_spawns.csv"):
		for row in CsvTable.rows(dir + "mod_spawns.csv"):
			spawns[row.room] = _tile(row)
	return spawns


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


## Art Bible id of the sprite on a door tile: pager doors sit in side walls, link doors in the top and bottom wall, and a link
## door anywhere else is a building's door on the map. A crumb's door has no sprite of its own: its object is the sign.
static func door_art(door_tile: Vector2i, kind: String, size := Vector2i(COLS, ROWS)) -> String:
	match kind:
		"boss":
			return "ov_boss_link"
		"barrier":
			return "ov_barrier"
		"crumb":
			return ""
		"pager":
			return "ov_door_pager_" + ("w" if door_tile.x == 0 else "e")
	if door_tile.y == 0:
		return "ov_door_link_n"
	return "ov_door_link_s" if door_tile.y == size.y - 1 else "ov_door_building"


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


## The key of this room's thread title (`thread_g2_title`).
func title_key() -> String:
	return "thread_%s_title" % id.to_lower()


## The key of the name of this room's area (`thread_area_grafikkort`).
func area_key() -> String:
	return AREA_KEYS[area]


## True for a room bigger than the screen, which the camera follows the player through.
func scrolls() -> bool:
	return cols > COLS or rows > ROWS


## The size of the room in pixels.
func pixel_size() -> Vector2i:
	return Vector2i(cols, rows) * TILE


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


## One row of props.csv: a block anchored at its top left tile, a single prop, a piece of decor, or (with `w` and `h`) a
## rectangle read from the tileset row by row, such as the front of a building. A rectangle's tiles that are `#` or `D` are props
## and the rest decor.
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
	elif slot >= FIRST_DECOR_SLOT:
		decor[at] = slot
	elif slot in BLOCK_SLOTS:
		for i in 4:
			props[at + Vector2i(i % 2, floori(i / 2.0))] = slot + i
	else:
		props[at] = slot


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


func zone_id(tile: Vector2i) -> String:
	return id if split_x == 0 else id + ("w" if tile.x <= split_x else "e")
