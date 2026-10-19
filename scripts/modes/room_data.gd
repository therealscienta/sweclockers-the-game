# res://scripts/modes/room_data.gd
class_name RoomData
extends RefCounted
## One overworld room: the grid in data/rooms/<id>.txt plus its rows in rooms.csv, doors.csv, objects.csv and
## pickups.csv. Legend (docs/GDD-levels.md section 1): # wall, . floor, D door, B boss link, N NPC, A board or help
## post, S shop point, K Kaffemaskin, I pickup, Z hidden encounter zone, ~ hazard, P new-game start.

const COLS := 20
const ROWS := 11
const TILE := 16
const DATA := "res://data/"
const NO_TILE := Vector2i(-1, -1)

var id := ""
var area := ""  ## S, M, F, D, G, K or O
var safe := false
var zone_scale := 0.0  ## multiplies ENC_CHANCE_STEP on this room's Z tiles
var split_x := 0  ## 0 = one zone; otherwise Z tiles at x <= split_x are zone "<id>w" and the rest "<id>e"
var hazard_sprite := ""
var grid: PackedStringArray = []
var start := NO_TILE
var doors: Dictionary[Vector2i, Dictionary] = {}  ## {kind, to, to_tile, gate}; kind is pager, link or boss
var objects: Dictionary[Vector2i, Dictionary] = {}  ## {kind, id, sprite, home}; by the tile it stands on, solid, interact from a neighbour tile
var pickups: Dictionary[Vector2i, Dictionary] = {}  ## {id, item_id, class}; walk over to collect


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
		room.grid = FileAccess.get_file_as_string("%srooms/%s.txt" % [DATA, room.id]).split("\n", false)
		var starts := room.tiles_of("P")
		room.start = starts[0] if not starts.is_empty() else NO_TILE
		rooms[room.id] = room
	for row in CsvTable.rows(DATA + "doors.csv"):
		rooms[row.room].doors[_tile(row)] = {
			"kind": row.kind, "to": row.to, "to_tile": Vector2i(int(row.to_col), int(row.to_row)), "gate": row.gate,
		}
	for row in CsvTable.rows(DATA + "objects.csv"):
		rooms[row.room].objects[_tile(row)] = {"kind": row.kind, "id": row.id, "sprite": row.sprite, "home": _tile(row)}
	for row in CsvTable.rows(DATA + "pickups.csv"):
		rooms[row.room].pickups[_tile(row)] = {"id": row.id, "item_id": row.item_id, "class": row["class"]}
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


static func _tile(row: Dictionary) -> Vector2i:
	return Vector2i(int(row.col), int(row.row))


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
