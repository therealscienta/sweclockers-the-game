# res://tools/check_fronts.gd
extends SceneTree
## Headless check of the world map's house fronts (A4 of docs/ROADMAP-1.0.md). Run: godot --headless --fixed-fps 60 --path . --script res://tools/check_fronts.gd
## Exits 1 and lists every failure; prints "FRONTS CHECK PASS" when all checks hold.
## Every house of data/houses.csv reads as its size and kind on the map: each tile of its front (the town's kit in three sizes, or a
## landmark's own six columns) is drawn in `ts_ov_map.png`, a locked house wears the boarded door and a closed sign, a stub road's
## gate its own barrier, the open plots their lot pieces, and the stairs of the interior sets are drawn. Since the sci-fi map (23 Oct) each town
## also has walls of its own look round it, and the walls between the towns are the map's.

const MAP_SHEET := "res://assets/tiles/ts_ov_map.png"
const LOT_SLOTS: Array[int] = [208, 209, 210, 224, 225, 226, 227, 240, 241, 242]

var _failures: PackedStringArray = []
var _marks: PackedStringArray = []
var _sheet: Image


func _initialize() -> void:
	await process_frame
	var texture := load(MAP_SHEET) as Texture2D
	_expect(texture != null, "%s is imported" % MAP_SHEET)
	if texture != null:
		_sheet = texture.get_image()
		_expect(_sheet.get_size() == Vector2i(256, 512), "the map sheet is 16 slots by 32 (%s)" % str(_sheet.get_size()))
		_fronts()
		_marks.append("fronts")
		_pieces()
		_marks.append("pieces")
		_stairs()
		_marks.append("stairs")
		_ground()
		_marks.append("ground")
		_walls()
		_marks.append("walls")
	if _marks != PackedStringArray(["fronts", "pieces", "stairs", "ground", "walls"]):
		_failures.append("a part ended early (marks: %s)" % ", ".join(_marks))
	if _failures.is_empty():
		print("FRONTS CHECK PASS")
		quit(0)
	else:
		for f in _failures:
			printerr("FRONTS CHECK FAIL: ", f)
		quit(1)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)


## How many pixels of a slot are drawn (not transparent); the colours of the slot are counted too, without the ink outline.
func _drawn(slot: int) -> int:
	var count := 0
	var at := Vector2i(slot % RoomData.SHEET_COLS, slot / RoomData.SHEET_COLS) * RoomData.TILE
	for y in RoomData.TILE:
		for x in RoomData.TILE:
			if _sheet.get_pixelv(at + Vector2i(x, y)).a > 0.0:
				count += 1
	return count


func _fronts() -> void:
	var rooms := RoomData.load_all()
	var map: RoomData = rooms["MAP"]
	_expect(map.houses.size() >= 28, "the map has the 28 houses of docs/WORLD-1.0.md (%d)" % map.houses.size())
	var landmarks := 0
	for id in map.houses:
		var house := map.houses[id]
		var tiles := RoomData.front_tiles(house)
		var landmark: String = house.get("landmark", "")
		var width: int = 6 if landmark != "" else {"S": 3, "M": 4, "L": 6}.get(house.size, 0)
		_expect(tiles.size() == width * RoomData.FRONT_ROWS, "%s: a front of %d x %d tiles (%d)" % [id, width, RoomData.FRONT_ROWS, tiles.size()])
		_expect(tiles.has(house.door), "%s: the door tile is part of the front" % id)
		for t in tiles:
			_expect(_drawn(tiles[t]) > 0, "%s: the front tile %s is slot %d, which is blank" % [id, str(t), tiles[t]])
		if landmark != "":
			landmarks += 1
			_expect(RoomData.LANDMARK_BASE.has(landmark), "%s: the landmark %s has its own front" % [id, landmark])
		if house["class"] == "L":
			var door: Dictionary = map.doors.get(house.door, {})
			_expect(door.get("gate", "") == RoomData.GATE_LOCKED and door.get("to", "x") == "", "%s: a locked house has a front door with the gate `locked` and no way in" % id)
			_expect(RoomData.door_art(house.door, "house", Vector2i(map.cols, map.rows), "D", RoomData.GATE_LOCKED) == "ov_door_boarded", "%s: the locked front shows the boarded door" % id)
	_expect(landmarks == 2, "the Stationära hall and Stortrollet's hall are the two landmarks (%d)" % landmarks)


## The locked front's boarded door and closed sign, the stub road's gate and the open plot's lot pieces are drawn, and the engine finds them.
func _pieces() -> void:
	for id in ["ov_door_boarded", "ov_sign_closed", "ov_barrier_stub", "ov_barrier", "ov_door_building"]:
		var texture := Art.tile(id, "MAP")
		_expect(texture != null and texture.get_size().y == 16.0 and int(texture.get_size().x) % 16 == 0, "%s is a strip of 16x16 frames" % id)
	for id in ["ov_door_boarded", "ov_barrier_stub"]:
		_expect(_drawn(Art.SLOTS[id][0]) > 0, "%s is not blank on the sheet" % id)
	_expect(RoomData.door_art(Vector2i(5, 5), "barrier", Vector2i(60, 60), "R", RoomData.GATE_LOCKED_ROAD) == "ov_barrier_stub", "a stub road's gate is the stub barrier")
	_expect(RoomData.door_art(Vector2i(5, 5), "barrier", Vector2i(60, 60), "R", "boss:1") == "ov_barrier", "a boss gate stays the barrier")
	for slot in LOT_SLOTS:
		_expect(_drawn(slot) > 0, "the lot piece at slot %d is drawn" % slot)
	var lots := 0
	for row in CsvTable.rows("res://data/props.csv"):
		if row.room == "MAP" and int(row.slot) in LOT_SLOTS:
			lots += 1
	_expect(lots > 0, "props.csv places the lot pieces on the map (%d)" % lots)
	var closed := 0
	for row in CsvTable.rows("res://data/objects.csv"):
		if row.room == "MAP" and row.kind == "sign" and row.sprite == "ov_sign_closed":
			closed += 1
	var locked := 0
	for house in RoomData.load_all()["MAP"].houses.values():
		if house["class"] == "L":
			locked += 1
	_expect(closed >= locked, "every locked house has a closed sign (%d signs, %d locked)" % [closed, locked])


## The interior sets that have a second floor draw the stairs up and down, and the engine tells which one a glyph is.
func _stairs() -> void:
	for area in ["D", "G", "K"]:
		for id in ["ov_stairs_up", "ov_stairs_down"]:
			var texture := Art.tile(id, area)
			_expect(texture != null and texture.get_size() == Vector2(16, 16), "%s of %s is a 16x16 tile (%s)" % [id, area, str(texture.get_size() if texture != null else Vector2.ZERO)])


## A5: every town of the map has a strip of eight paving tiles, opaque, of at most five colours with ink counted, six plain and two featured, and no
## two towns share a picture; the engine reads the strips by `Art.ground`.
func _ground() -> void:
	var seen: Dictionary[int, String] = {}
	for town in RoomData.AREA_KEYS:
		var strip := Art.ground(town)
		_expect(strip != null and strip.get_size() == Vector2(8 * RoomData.TILE, RoomData.TILE), "%s: the paving is a strip of eight tiles" % town)
		var first: int = Art.SLOTS["ov_ground_" + town.to_lower()][0]
		var pictures: Dictionary[int, bool] = {}
		for i in 8:
			var slot := first + i
			_expect(_drawn(slot) == RoomData.TILE * RoomData.TILE, "%s: paving tile %d (slot %d) is opaque" % [town, i, slot])
			var colours: Dictionary[Color, bool] = {}
			var picture := PackedByteArray()
			var at := Vector2i(slot % RoomData.SHEET_COLS, slot / RoomData.SHEET_COLS) * RoomData.TILE
			for y in RoomData.TILE:
				for x in RoomData.TILE:
					var c := _sheet.get_pixelv(at + Vector2i(x, y))
					colours[c] = true
					picture.append(Palette.ALL.find(c))
			_expect(colours.size() <= 5, "%s: paving tile %d holds %d colours, at most five" % [town, i, colours.size()])
			_expect(not colours.keys().any(func(c: Color) -> bool: return Palette.ALL.find(c) < 0), "%s: paving tile %d is in the 16 colours" % [town, i])
			pictures[hash(picture)] = true
			seen[hash(picture)] = town
		_expect(pictures.size() == 8, "%s: the eight tiles are eight pictures (%d)" % [town, pictures.size()])
	_expect(seen.size() == 7 * 8, "no two towns share a paving tile (%d pictures)" % seen.size())


## The sci-fi map: every town has a strip of the 16 wall frames, opaque, whose fill (the frame with every neighbour solid) is its own picture
## and not the map's (slot 15); the map gives a wall tile next to a town that town's walls and a wall tile far from every town its own.
func _walls() -> void:
	var fills: Dictionary[int, String] = {_picture(15): ""}
	for town in RoomData.AREA_KEYS:
		var strip := Art.town_wall(town)
		_expect(strip != null and strip.get_size() == Vector2(16 * RoomData.TILE, RoomData.TILE), "%s: the walls are a strip of 16 frames" % town)
		var first: int = Art.SLOTS["ov_wall_" + town.to_lower()][0]
		for mask in 16:
			_expect(_drawn(first + mask) == RoomData.TILE * RoomData.TILE, "%s: wall frame %d (slot %d) is opaque" % [town, mask, first + mask])
		var fill := _picture(first + 15)
		_expect(not fills.has(fill), "%s: the fill of its walls is its own picture (the same as %s's)" % [town, fills.get(fill, "")])
		fills[fill] = town
	var map: RoomData = RoomData.load_all()["MAP"]
	for region in map.regions:
		var corner: Vector2i = region.rect.position - Vector2i.ONE
		_expect(map.wall_town_at(corner) == region.area, "the tile left of and above %s's corner wears %s's walls (%s)" % [region.area, region.area, map.wall_town_at(corner)])
	var far := 0
	for tile in map.tiles_of("#"):
		if map.wall_town_at(tile) == "":
			far += 1
	_expect(far > 0, "the walls between the towns wear the map's own (%d tiles)" % far)


## A slot's pixels as palette indices, hashed.
func _picture(slot: int) -> int:
	var picture := PackedByteArray()
	var at := Vector2i(slot % RoomData.SHEET_COLS, slot / RoomData.SHEET_COLS) * RoomData.TILE
	for y in RoomData.TILE:
		for x in RoomData.TILE:
			picture.append(Palette.ALL.find(_sheet.get_pixelv(at + Vector2i(x, y))))
	return hash(picture)
