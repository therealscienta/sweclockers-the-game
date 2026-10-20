# res://scripts/modes/room_data.gd
class_name RoomData
extends RefCounted
## One overworld room: the grid in data/rooms/<id>.txt plus its rows in rooms.csv, doors.csv, objects.csv and
## pickups.csv. Legend (docs/GDD-levels.md section 1): # wall, . floor, D door, B boss link, N NPC, A board or help
## post, S shop point, K Kaffemaskin, I pickup, Z hidden encounter zone, ~ hazard, P new-game start. The area props and
## decor of the tileset (slots 41 to 63) are placed by data/props.csv, not by a glyph: a prop stands on a `#` tile and keeps
## it solid, decor lies over a `.` or `Z` tile and is only drawn.

const COLS := 20
const ROWS := 11
const TILE := 16
const DATA := "res://data/"
const NO_TILE := Vector2i(-1, -1)
## First slot of each 2x2 block prop in the area tilesets (TL TR BL BR in four slots); 49 to 52 are single props, 53 to 63 decor.
const BLOCK_SLOTS: Array[int] = [41, 45]
const FIRST_SINGLE_SLOT := 49
const FIRST_DECOR_SLOT := 53
## Area letter -> the key of the area's name in locale/sections/thread_titles.csv.
const AREA_KEYS: Dictionary[String, String] = {
	"S": "thread_area_startsidan", "M": "thread_area_marknad", "F": "thread_area_fyndtradar", "D": "thread_area_stationara",
	"G": "thread_area_grafikkort", "K": "thread_area_kylning", "O": "thread_area_ovriga",
}

var id := ""
var area := ""  ## S, M, F, D, G, K or O
var safe := false
var zone_scale := 0.0  ## multiplies ENC_CHANCE_STEP on this room's Z tiles
var split_x := 0  ## 0 = one zone; otherwise Z tiles at x <= split_x are zone "<id>w" and the rest "<id>e"
var hazard_sprite := ""
## The page of a thread that runs over several rooms (D2 and D3 are pages 1 and 2 of 2); 0 for a thread of one room.
var page := 0
var pages := 0
var grid: PackedStringArray = []
var start := NO_TILE
var doors: Dictionary[Vector2i, Dictionary] = {}  ## {kind, to, to_tile, gate, label, place}; kind is pager, link or boss; label is the key of its name, place the key of what fills its {place} or {area}
var objects: Dictionary[Vector2i, Dictionary] = {}  ## {kind, id, sprite, home}; by the tile it stands on, solid, interact from a neighbour tile
var pickups: Dictionary[Vector2i, Dictionary] = {}  ## {id, item_id, class}; walk over to collect
var props: Dictionary[Vector2i, int] = {}  ## tileset slot drawn on a # tile in place of the wall; a block covers four tiles, each with its own slot
var decor: Dictionary[Vector2i, int] = {}  ## tileset slot drawn over a . or Z tile; the player walks over it


static func load_all() -> Dictionary[String, RoomData]:
	var rooms: Dictionary[String, RoomData] = {}
	for row in CsvTable.rows(DATA + "rooms.csv"):
		var room := RoomData.new()
		room.id = row.id
		room.area = row.area
		room.safe = row.safe == "1"
		room.zone_scale = float(row.zone_scale)
		room.split_x = int(row.split_x)
		room.hazard_sprite = row.hazard
		room.page = int(row.page)
		room.pages = int(row.pages)
		room.grid = FileAccess.get_file_as_string("%srooms/%s.txt" % [DATA, room.id]).split("\n", false)
		var starts := room.tiles_of("P")
		room.start = starts[0] if not starts.is_empty() else NO_TILE
		rooms[room.id] = room
	for row in CsvTable.rows(DATA + "doors.csv"):
		rooms[row.room].doors[_tile(row)] = {
			"kind": row.kind, "to": row.to, "to_tile": Vector2i(int(row.to_col), int(row.to_row)), "gate": row.gate,
			"label": row.label, "place": row.place,
		}
	for row in CsvTable.rows(DATA + "objects.csv"):
		rooms[row.room].objects[_tile(row)] = {"kind": row.kind, "id": row.id, "sprite": row.sprite, "home": _tile(row)}
	for row in CsvTable.rows(DATA + "pickups.csv"):
		rooms[row.room].pickups[_tile(row)] = {"id": row.id, "item_id": row.item_id, "class": row["class"]}
	for row in CsvTable.rows(DATA + "props.csv"):
		rooms[row.room]._place_prop(_tile(row), int(row.slot))
	return rooms


## The way a door in the room edge points into the room.
static func inward(door_tile: Vector2i) -> Vector2i:
	if door_tile.x == 0:
		return Vector2i.RIGHT
	if door_tile.x == COLS - 1:
		return Vector2i.LEFT
	return Vector2i.DOWN if door_tile.y == 0 else Vector2i.UP


## Art Bible id of the sprite on a door tile: pager doors sit in side walls, link doors in the top and bottom wall.
static func door_art(door_tile: Vector2i, kind: String) -> String:
	if kind == "boss":
		return "ov_boss_link"
	if kind == "pager":
		return "ov_door_pager_" + ("w" if door_tile.x == 0 else "e")
	return "ov_door_link_" + ("n" if door_tile.y == 0 else "s")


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


## One row of props.csv: a block anchored at its top left tile, a single prop, or a piece of decor.
func _place_prop(at: Vector2i, slot: int) -> void:
	if slot >= FIRST_DECOR_SLOT:
		decor[at] = slot
	elif slot in BLOCK_SLOTS:
		for i in 4:
			props[at + Vector2i(i % 2, floori(i / 2.0))] = slot + i
	else:
		props[at] = slot


func glyph(tile: Vector2i) -> String:
	if tile.x < 0 or tile.y < 0 or tile.x >= COLS or tile.y >= ROWS:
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
