# res://tools/check_props.gd
extends SceneTree
## Headless check of the area props and decor (data/props.csv). Run: godot --headless --fixed-fps 60 --path . --script res://tools/check_props.gd
## Exits 1 and lists every failure; prints "PROPS CHECK PASS" when all checks hold.
## Props stand on `#` tiles and decor lies on `.` or `Z` tiles, so no grid, no floor count and no path changes: this check holds the
## table to that, to the tileset (every slot it names is drawn) and to the hidden zones (decor must not outline them). A row with
## `w` and `h` is a rectangle of the tileset (a building front on the map, a piece of furniture in a thread), which may cover `#` and
## `D` tiles and, until the room's tileset is drawn, is a stand-in. Decor on a `#` tile is a hanging (a window, a pinboard, the top of
## a flight of stairs), which is only allowed on the face of a wall: a wall tile with a tile that is not wall south of it.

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
	_clerks()
	_marks.append("clerks")
	if _marks != PackedStringArray(["table", "rooms", "tilesets", "view", "clerks"]):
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
	return slot in RoomData.BLOCK_SLOTS or (slot >= RoomData.FIRST_SINGLE_SLOT and slot <= 63) or slot >= RoomData.FIRST_KIT_SLOT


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
		var rect := _is_rect(row)
		_expect(rect or _valid_slot(slot), "%s: slot %d is a block (41, 45), a single prop (49 to 52), decor (53 to 63) or a kit piece (from %d)" % [where, slot, RoomData.FIRST_KIT_SLOT])
		_expect(row.what != "", "%s: says what it is" % where)
		var at := Vector2i(int(row.col), int(row.row))
		var cells: Array[Vector2i] = [at]
		if slot in RoomData.BLOCK_SLOTS and not rect:
			cells = [at, at + Vector2i.RIGHT, at + Vector2i.DOWN, at + Vector2i.ONE]
		if rect:
			cells = _rect_cells(row)
		for cell in cells:
			var key := "%s:%d,%d" % [row.room, cell.x, cell.y]
			_expect(not claimed.has(key), "%s: tile %s is used twice" % [where, cell])
			claimed[key] = true
			if rect:
				_expect(room.glyph(cell) in ["#", "D", ".", "Z", "R"], "%s: a rectangle lies on wall, door or floor tiles (%s)" % [where, room.glyph(cell)])
				_expect(cell.x >= 0 and cell.y >= 0 and cell.x < room.cols and cell.y < room.rows, "%s: a rectangle is inside the room" % where)
			elif slot >= RoomData.FIRST_DECOR_SLOT and room.glyph(cell) == "#":
				var face := room.glyph(cell + Vector2i.DOWN) != "#"
				var above_face := room.hangings.has(cell + Vector2i.DOWN) and room.glyph(cell + Vector2i.DOWN * 2) != "#"  # the top of a tall one, such as a street lamp
				_expect(face or above_face, "%s: a hanging is on the face of a wall (a tile that is not wall south of it) or right above one that is" % where)
				_expect(room.hangings.get(cell, -1) == slot, "%s: RoomData reads the row as a hanging" % where)
			elif slot >= RoomData.FIRST_DECOR_SLOT:
				_expect(room.glyph(cell) in [".", "Z"], "%s: decor lies on a . or Z tile (%s)" % [where, room.glyph(cell)])
				_expect(not _in_front_of_door(room, cell), "%s: decor leaves the tile in front of a door open" % where)
			else:
				_expect(room.glyph(cell) == "#", "%s: a prop stands on a # tile (%s)" % [where, room.glyph(cell)])
				_expect(not _on_edge(room, cell), "%s: a prop is not part of the room's outer wall" % where)


## A row of props.csv with `w` and `h`: a rectangle of the tileset, read row by row from `slot`.
func _is_rect(row: Dictionary) -> bool:
	return int(row.get("w", "0")) > 0 and int(row.get("h", "0")) > 0


func _rect_cells(row: Dictionary) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for dy in int(row.h):
		for dx in int(row.w):
			cells.append(Vector2i(int(row.col) + dx, int(row.row) + dy))
	return cells


func _on_edge(room: RoomData, cell: Vector2i) -> bool:
	return cell.x in [0, room.cols - 1] or cell.y in [0, room.rows - 1]


func _in_front_of_door(room: RoomData, cell: Vector2i) -> bool:
	return room.doors.keys().any(func(door: Vector2i) -> bool: return door + RoomData.inward(door, Vector2i(room.cols, room.rows)) == cell)


func _room(room: RoomData) -> void:
	# A block of wall that stands free of the room's edge is furniture: it has to be a prop.
	var seen: Dictionary[Vector2i, bool] = {}
	for y in room.rows:
		for x in room.cols:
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
					if not seen.has(next) and room.glyph(next) == "#" and next.x >= 0 and next.y >= 0 and next.x < room.cols and next.y < room.rows:
						seen[next] = true
						queue.append(next)
			if piece.any(func(tile: Vector2i) -> bool: return _on_edge(room, tile)):
				continue
			for tile in piece:
				if room.scrolls() and room.region_at(tile) == "":  # the terrain between the towns of a map is plain wall; inside a town a wall is a house, a plot or a prop
					continue
				_expect(room.props.has(tile), "%s %s: a free-standing wall is a prop, not plain wall" % [room.id, tile])
	# Decor must not show where the hidden zones are: the zone tiles carry some of it, in rough proportion to the floor. A room whose
	# zones are drawn (the map's cable tangles) has nothing to hide.
	var zones := room.tiles_of("Z")
	if zones.is_empty() or room.zone == RoomData.ZONE_VISIBLE:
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
		var area := String(_rooms[row.room].tileset)
		if not drawn.has(area):
			var sheet := Art.tileset(area)
			_expect(sheet != null or area == "MAP", "tileset %s is drawn" % area)  # the map's is still a stand-in
			drawn[area] = sheet.get_image() if sheet != null else null
		if drawn[area] == null:
			continue
		var slots: Array[int] = [int(row.slot)]
		if int(row.slot) in RoomData.BLOCK_SLOTS and not _is_rect(row):
			slots = [int(row.slot), int(row.slot) + 1, int(row.slot) + 2, int(row.slot) + 3]
		if _is_rect(row):
			slots = []
			for dy in int(row.h):
				for dx in int(row.w):
					slots.append(int(row.slot) + dx + RoomData.SHEET_COLS * dy)
		for slot in slots:
			_expect(not drawn[area].get_region(Rect2i(Art.slot_rect(slot))).is_invisible(), "%s (%s, %s): slot %d of the %s tileset is drawn" % [row.room, row.col, row.row, slot, area])


## The room view reads the table: a piece of furniture is a rectangle read row by row from its slot, a rug the same on floor tiles,
## a hanging hangs on the wall's face, and a wall next to a prop is open on that side. Stationära is the area in the look of the physical
## forum that this pins down; the other areas are redrawn by several hands, so none of them is named here.
func _view() -> void:
	var d1 := _rooms["D1"]
	_expect([d1.props.get(Vector2i(4, 3), 0), d1.props.get(Vector2i(5, 3), 0), d1.props.get(Vector2i(4, 5), 0), d1.props.get(Vector2i(5, 5), 0)] == [112, 113, 144, 145], "D1's first workstation reads its rectangle row by row from slot 112")
	# no room lays a rug for now (Dennis, 23 Oct: he places them himself), so the rule is pinned on a spare copy of D1
	var spare: RoomData = RoomData.load_all()["D1"]
	spare._place_prop(Vector2i(8, 4), 148, 4, 2)
	_expect(spare.decor.get(Vector2i(8, 4), 0) == 148 and spare.decor.get(Vector2i(11, 5), 0) == 148 + 3 + RoomData.SHEET_COLS and not spare.props.has(Vector2i(8, 4)), "a rug on floor tiles is decor, read the same way")
	_expect(not d1.decor.values().has(148), "D1 lays no rug")
	_expect(d1.hangings.get(Vector2i(15, 0), 0) == 124 and not d1.props.has(Vector2i(15, 0)), "D1's window hangs on the north wall and is no prop")
	var view := RoomView.new()
	view.set_room(_rooms["D2"])
	# (2, 0) is outer wall with a desk below it: open to the south, solid to the other three sides.
	_expect(view._wall_mask(Vector2i(2, 0)) == 1 | 2 | 8, "a wall above a prop is open on its south side (mask %d)" % view._wall_mask(Vector2i(2, 0)))
	_expect(view._wall_mask(Vector2i(0, 0)) == 15, "a plain corner keeps its mask (%d)" % view._wall_mask(Vector2i(0, 0)))
	view.free()


## The people behind the counters (data/clerks.csv): a sprite that is drawn, on a `#` tile that nothing else uses, next to a shop point.
## The tile stays solid wall for the player and floor for the eye, so no grid, floor count or path changes.
func _clerks() -> void:
	var rows := CsvTable.rows("res://data/clerks.csv")
	_expect(not rows.is_empty(), "clerks.csv has rows")
	var claimed: Dictionary[String, bool] = {}
	for row in rows:
		var where := "%s (%s, %s) %s" % [row.room, row.col, row.row, row.sprite]
		var room: RoomData = _rooms.get(row.room)
		_expect(room != null, "%s: the room is in rooms.csv" % where)
		if room == null:
			continue
		var at := Vector2i(int(row.col), int(row.row))
		_expect(room.clerks.get(at, "") == row.sprite, "%s: RoomData reads the row" % where)
		_expect(row.what != "", "%s: says what it is" % where)
		_expect(ResourceLoader.exists("res://assets/characters/spr_npc_%s_idle.png" % row.sprite), "%s: the sprite is drawn" % where)
		_expect(room.glyph(at) == "#", "%s: a clerk stands on a # tile (%s)" % [where, room.glyph(at)])
		_expect(not room.props.has(at) and not room.decor.has(at), "%s: the tile carries no prop or decor" % where)
		_expect(not claimed.has("%s:%s" % [row.room, at]), "%s: tile used twice" % where)
		claimed["%s:%s" % [row.room, at]] = true
		_expect(SIDES.any(func(side: Vector2i) -> bool: return room.objects.get(at + side, {}).get("kind", "") in ["annons", "sell", "deal"]), "%s: a clerk stands next to a shop point" % where)
