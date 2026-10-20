# res://tools/check_props.gd
extends SceneTree
## Headless check of the area props and decor (data/props.csv). Run: godot --headless --fixed-fps 60 --path . --script res://tools/check_props.gd
## Exits 1 and lists every failure; prints "PROPS CHECK PASS" when all checks hold.
## Props stand on `#` tiles and decor lies on `.` or `Z` tiles, so no grid, no floor count and no path changes: this check holds the
## table to that, to the tileset (every slot it names is drawn) and to the hidden zones (decor must not outline them).

const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
## Decor on a zone tile has to be at least this share of the decor density on plain floor, or the lane shows up as a bare patch.
const ZONE_DECOR_SHARE := 1.0 / 3.0

var _failures: PackedStringArray = []
var _marks: PackedStringArray = []
var _rooms: Dictionary[String, RoomData] = {}


func _initialize() -> void:
	await process_frame
	_rooms = RoomData.load_all()
	var rows := CsvTable.rows("res://data/props.csv")
	_expect(not rows.is_empty(), "props.csv has rows")
	_table(rows)
	_marks.append("table")
	for id in _rooms:
		_room(_rooms[id])
	_marks.append("rooms")
	_tilesets(rows)
	_marks.append("tilesets")
	_view()
	_marks.append("view")
	if _marks != PackedStringArray(["table", "rooms", "tilesets", "view"]):
		_failures.append("a part ended early (marks: %s)" % ", ".join(_marks))
	if _failures.is_empty():
		print("PROPS CHECK PASS")
		quit(0)
	else:
		for f in _failures:
			printerr("PROPS CHECK FAIL: ", f)
		quit(1)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)


func _valid_slot(slot: int) -> bool:
	return slot in RoomData.BLOCK_SLOTS or (slot >= RoomData.FIRST_SINGLE_SLOT and slot <= 63)


## The rows themselves: a known room, a slot of the table, a tile of the room, and nothing on a tile twice.
func _table(rows: Array[Dictionary]) -> void:
	var claimed: Dictionary[String, bool] = {}
	for row in rows:
		var where := "%s (%s, %s)" % [row.room, row.col, row.row]
		var room: RoomData = _rooms.get(row.room)
		_expect(room != null, "%s: the room is in rooms.csv" % where)
		if room == null:
			continue
		var slot := int(row.slot)
		_expect(_valid_slot(slot), "%s: slot %d is a block (41, 45), a single prop (49 to 52) or decor (53 to 63)" % [where, slot])
		_expect(row.what != "", "%s: says what it is" % where)
		var at := Vector2i(int(row.col), int(row.row))
		var cells: Array[Vector2i] = [at]
		if slot in RoomData.BLOCK_SLOTS:
			cells = [at, at + Vector2i.RIGHT, at + Vector2i.DOWN, at + Vector2i.ONE]
		for cell in cells:
			var key := "%s:%d,%d" % [row.room, cell.x, cell.y]
			_expect(not claimed.has(key), "%s: tile %s is used twice" % [where, cell])
			claimed[key] = true
			if slot >= RoomData.FIRST_DECOR_SLOT:
				_expect(room.glyph(cell) in [".", "Z"], "%s: decor lies on a . or Z tile (%s)" % [where, room.glyph(cell)])
				_expect(not _in_front_of_door(room, cell), "%s: decor leaves the tile in front of a door open" % where)
			else:
				_expect(room.glyph(cell) == "#", "%s: a prop stands on a # tile (%s)" % [where, room.glyph(cell)])
				_expect(not _on_edge(cell), "%s: a prop is not part of the room's outer wall" % where)


func _on_edge(cell: Vector2i) -> bool:
	return cell.x in [0, RoomData.COLS - 1] or cell.y in [0, RoomData.ROWS - 1]


func _in_front_of_door(room: RoomData, cell: Vector2i) -> bool:
	return room.doors.keys().any(func(door: Vector2i) -> bool: return door + RoomData.inward(door) == cell)


func _room(room: RoomData) -> void:
	# A block of wall that stands free of the room's edge is furniture: it has to be a prop.
	var seen: Dictionary[Vector2i, bool] = {}
	for y in RoomData.ROWS:
		for x in RoomData.COLS:
			var start := Vector2i(x, y)
			if seen.has(start) or room.glyph(start) != "#":
				continue
			var piece: Array[Vector2i] = []
			var queue: Array[Vector2i] = [start]
			seen[start] = true
			while not queue.is_empty():
				var tile: Vector2i = queue.pop_back()
				piece.append(tile)
				for side in SIDES:
					var next := tile + side
					if not seen.has(next) and room.glyph(next) == "#" and next.x >= 0 and next.y >= 0 and next.x < RoomData.COLS and next.y < RoomData.ROWS:
						seen[next] = true
						queue.append(next)
			if piece.any(_on_edge):
				continue
			for tile in piece:
				_expect(room.props.has(tile), "%s %s: a free-standing wall is a prop, not plain wall" % [room.id, tile])
	# Decor must not show where the hidden zones are: the zone tiles carry some of it, in rough proportion to the floor.
	var zones := room.tiles_of("Z")
	if zones.is_empty():
		return
	var plain := room.tiles_of(".")
	var on_zone := zones.filter(func(t: Vector2i) -> bool: return room.decor.has(t)).size()
	var on_plain := plain.filter(func(t: Vector2i) -> bool: return room.decor.has(t)).size()
	var density_zone := float(on_zone) / zones.size()
	var density_plain := float(on_plain) / plain.size()
	_expect(on_zone >= 2, "%s: the zone tiles carry decor (%d)" % [room.id, on_zone])
	_expect(density_zone >= density_plain * ZONE_DECOR_SHARE, "%s: decor on the zone tiles (%.3f a tile) is not far below the plain floor (%.3f)" % [room.id, density_zone, density_plain])


## Every slot the table names is drawn in its area's tileset: a blank cell would show a bare floor tile, or nothing.
func _tilesets(rows: Array[Dictionary]) -> void:
	var drawn: Dictionary[String, Image] = {}
	for row in rows:
		var area := String(_rooms[row.room].area)
		if not drawn.has(area):
			var sheet := Art.tileset(area)
			_expect(sheet != null, "area %s has an overworld tileset" % area)
			drawn[area] = sheet.get_image() if sheet != null else null
		if drawn[area] == null:
			continue
		var slots: Array[int] = [int(row.slot)]
		if int(row.slot) in RoomData.BLOCK_SLOTS:
			slots = [int(row.slot), int(row.slot) + 1, int(row.slot) + 2, int(row.slot) + 3]
		for slot in slots:
			_expect(not drawn[area].get_region(Rect2i(Art.slot_rect(slot))).is_invisible(), "%s (%s, %s): slot %d of the %s tileset is drawn" % [row.room, row.col, row.row, slot, area])


## The room view reads the table: a wall next to a prop is open on that side, and a block's four tiles carry four slots.
func _view() -> void:
	var m1 := _rooms["M1"]
	_expect(m1.props.get(Vector2i(3, 1), 0) == 51, "M1 (3, 1) is the price-tag flag")
	var s1 := _rooms["S1"]
	_expect([s1.props[Vector2i(4, 3)], s1.props[Vector2i(5, 3)], s1.props[Vector2i(4, 4)], s1.props[Vector2i(5, 4)]] == [41, 42, 43, 44], "S1's first block reads TL TR BL BR as slots 41 to 44")
	var view := RoomView.new()
	view.set_room(m1)
	# (3, 0) is outer wall with a prop below it: open to the south, solid to the other three sides.
	_expect(view._wall_mask(Vector2i(3, 0)) == 1 | 2 | 8, "a wall above a prop is open on its south side (mask %d)" % view._wall_mask(Vector2i(3, 0)))
	_expect(view._wall_mask(Vector2i(0, 0)) == 15, "a plain corner keeps its mask (%d)" % view._wall_mask(Vector2i(0, 0)))
	view.free()
