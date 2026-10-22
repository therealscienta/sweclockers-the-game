# res://tools/check_houses.gd
extends SceneTree
## Headless V2 check: houses, stairs and addresses (docs/GDD-tech.md section 25). Run: godot --headless --fixed-fps 60 --path . --script res://tools/check_houses.gd
## Part `data` reads the fixture of tools/fixtures/houses (a town of four houses on a 40x22 map: a large pinned thread, a medium house
## with a second floor and a stairs pair, a small one behind a barrier and a locked small one) and holds the formats to the design: the
## front assembled by size, the interiors, the glyphs U and V, the door kinds, the title of a second floor. Part `rules` runs the rules of
## section 25 on the fixture, then breaks a copy of it one rule at a time and expects that rule to name the fault. Part `unlock` holds the
## step list (unlock_steps.csv) to the flood of the world: with only the gates a step has opened, exactly that step's houses are reached,
## so no gate can be walked round. Part `play` drives the real Overworld on the fixture with real input: in at a front door and out again,
## the locked front, the gated stairs, a barrier, the camera in a room smaller than the screen. Part `real` runs the same rules on the
## game's own data once data/houses.csv exists (V3), and is a note until then. Each part adds its name when it reaches its last line, so a
## script error inside one cannot end the run with a PASS.
## Prints "HOUSES CHECK PASS" (exit 0), or every failure (exit 1). Waits count game seconds, so --fixed-fps is optional.

## Sums the process delta; without --fixed-fps a headless frame is not 1/60 s.
class Clock extends Node:
	var seconds := 0.0

	func _process(delta: float) -> void:
		seconds += delta


const FIXTURES := "res://tools/fixtures/houses/"
const REAL := "res://data/"
const PARTS: Array[String] = ["data", "rules", "unlock", "play", "real"]
const LEGAL := "#.RDNZIASKB~PUV"
## What the player can rest on. A door tile (a row of doors.csv) is not rested on: stepping onto it takes the door.
const STAND := ".ZIPRUV~"
const DIRS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
const WAYS: Array[String] = ["", "n", "s", "e", "w", "here"]
## The most characters a house's title (its address) may have: the width of a line (`_max_chars` of the text rows).
const MAX_TITLE := 36
## Door kinds a front door on the map may have, and the ones that lead to a house.
const MAP_KINDS: Array[String] = ["house", "barrier", "derail"]
const FRONT_KINDS: Array[String] = ["house", "derail"]
## A gate atom list that meets every gate but `locked`.
const ALL := "*"

var _failures: PackedStringArray = []
var _marks: Array[String] = []
var _clock := Clock.new()
var _ow: Node
var _events: Array = []


func _initialize() -> void:
	root.add_child(_clock)
	await process_frame  # autoload _ready() has run after the first frame
	TranslationServer.set_locale("sv")
	_check_data()
	_marks.append("data")
	_check_rules()
	_marks.append("rules")
	_check_unlock()
	_marks.append("unlock")
	await _check_play()
	_marks.append("play")
	_check_real()
	_marks.append("real")
	if _marks != PARTS:
		_failures.append("a part ended early (marks: %s)" % ", ".join(_marks))
	if _failures.is_empty():
		print("HOUSES CHECK PASS")
		quit(0)
	else:
		for f in _failures:
			printerr("HOUSES CHECK FAIL: ", f)
		quit(1)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)


# ---- part 1: the formats, on the fixture ----

func _check_data() -> void:
	var rooms := RoomData.load_all(FIXTURES)
	var ids: Array = rooms.keys()
	ids.sort()
	_expect(ids == ["D1", "D2", "D3", "D4", "MAP"], "the fixture has MAP, the four interiors and no room for the locked house (%s)" % str(ids))
	var map := rooms["MAP"]
	var houses := RoomData.load_houses(FIXTURES)
	_expect(houses.size() == 4 and map.houses.size() == 4, "houses.csv has four rows, which the map holds (%d)" % houses.size())
	_expect(RoomData.load_houses("res://tools/fixtures/none/").is_empty(), "a folder without houses.csv has no houses")
	var d1: Dictionary = houses["D1"]
	var d2: Dictionary = houses["D2"]
	_expect(d1.size == "L" and d1.town == "D" and d1.door == Vector2i(8, 5) and d1["class"] == "A" and d1.up == "" and d1.landmark == "", "a house row reads its columns (%s)" % str(d1))
	_expect(d2.up == "D3" and houses["D5"]["class"] == "L", "the second floor and the class are columns")
	# interiors are 9x6, 14x8 and 20x11 and the map scrolls
	_expect(RoomData.INTERIOR_SIZES == {"S": Vector2i(9, 6), "M": Vector2i(14, 8), "L": Vector2i(20, 11)}, "the three interior sizes")
	for id: String in ["D1", "D2", "D3", "D4"]:
		var house := houses[rooms[id].house]
		_expect(Vector2i(rooms[id].cols, rooms[id].rows) == RoomData.INTERIOR_SIZES[house.size], "%s is the size of its house (%s)" % [id, house.size])
	_expect(map.scrolls() and not rooms["D4"].scrolls() and not rooms["D1"].scrolls(), "the map scrolls and no interior does")
	# the front: the town's 4x3 front assembled by the column list of the size, 16 slots to a row, the door piece (column 1) on the bottom row
	_expect(RoomData.front_rect(d1) == Rect2i(6, 3, 6, 3) and RoomData.front_rect(d2) == Rect2i(15, 3, 4, 3) and RoomData.front_rect(houses["D4"]) == Rect2i(32, 3, 3, 3), "a front is as wide as its columns with the door piece in the door column")
	var large := RoomData.front_tiles(d1)
	var columns := [76, 78, 77, 78, 78, 79]
	for i in 6:
		_expect(large[Vector2i(6 + i, 3)] == columns[i] and large[Vector2i(6 + i, 5)] == columns[i] + 32, "large front, column %d: slot %d on the top row and %d on the bottom" % [i, columns[i], columns[i] + 32])
	var medium := RoomData.front_tiles(d2)
	_expect(medium[Vector2i(15, 3)] == 76 and medium[Vector2i(16, 4)] == 93 and medium[Vector2i(17, 5)] == 110 and medium[Vector2i(18, 5)] == 111, "medium front: the columns 0, 1, 2, 3")
	var small := RoomData.front_tiles(houses["D4"])
	_expect(small[Vector2i(32, 5)] == 108 and small[Vector2i(33, 5)] == 109 and small[Vector2i(34, 5)] == 111 and small.size() == 9, "small front: the columns 0, 1, 3")
	_expect(map.props.get(Vector2i(8, 5), 0) == 109 and map.props.get(Vector2i(6, 3), 0) == 76 and map.props.get(Vector2i(23, 5), 0) == 109, "the footprint and the door tile of a house are props, the locked house's included")
	_expect(map.rect_props.size() == 4 and map.rect_props[0].w == 6 and map.rect_props[1].at == Vector2i(15, 3), "each house is a rectangle of the map, for a town whose tileset is not drawn")
	_expect(RoomData.front_tiles({"id": "X", "town": "O", "size": "M", "door": Vector2i(10, 8)})[Vector2i(10, 8)] == 120 + 1 + 32, "the front of another town starts at its own slot")
	# glyphs and doors
	_expect(rooms["D2"].tiles_of("U") == [Vector2i(11, 2)] and rooms["D3"].tiles_of("V") == [Vector2i(11, 2)], "the stairs are a U on the ground floor and a V upstairs")
	_expect(map.doors[Vector2i(8, 5)].kind == "house" and map.doors[Vector2i(8, 5)].to == "D1" and rooms["D1"].doors[Vector2i(10, 10)].way == "s", "a front door is a house row and the interior's row back stands the player in front of it")
	var locked: Dictionary = map.doors[Vector2i(23, 5)]
	_expect(locked.kind == "house" and locked.to == "" and locked.gate == RoomData.GATE_LOCKED, "a locked house has a front door with the gate `locked` and no destination")
	_expect(rooms["D2"].doors[Vector2i(11, 2)].kind == "stairs" and rooms["D2"].doors[Vector2i(11, 2)].gate == "flag:crysis_open" and rooms["D3"].doors[Vector2i(11, 2)].gate == "", "stairs are doors of their own kind and may take a gate")
	_expect(rooms["D1"].arrival(Vector2i(10, 10), "") == {"tile": Vector2i(10, 9), "facing": Vector2i.UP}, "a blank way at a house's door stands the player in front of it, facing in")
	_expect(rooms["D2"].arrival(Vector2i(11, 2), "s") == {"tile": Vector2i(11, 3), "facing": Vector2i.DOWN}, "stairs with the way s put the player below the stairs tile")
	# the sprites of the doors
	var map_size := Vector2i(map.cols, map.rows)
	_expect(RoomData.door_art(Vector2i(8, 5), "house", map_size) == "ov_door_building", "a front door is laid over the front's door tile")
	_expect(RoomData.door_art(Vector2i(10, 10), "house", Vector2i(20, 11)) == "ov_door_link_s" and RoomData.door_art(Vector2i(4, 5), "house", Vector2i(9, 6)) == "ov_door_link_s", "the door in the bottom wall of an interior is the link door")
	_expect(RoomData.door_art(Vector2i(11, 2), "stairs", Vector2i(14, 8), "U") == "ov_stairs_up" and RoomData.door_art(Vector2i(11, 2), "stairs", Vector2i(14, 8), "V") == "ov_stairs_down", "the stairs show their direction")
	for id in ["ov_stairs_up", "ov_stairs_down"]:
		var texture := Art.tile(id, "D")
		_expect(texture != null and texture.get_size() == Vector2(16, 16), "%s is a 16x16 stand-in" % id)
		var image := texture.get_image()
		var off_palette := 0
		for y in 16:
			for x in 16:
				var colour := image.get_pixel(x, y)
				if colour.a > 0.0 and not Palette.ALL.any(func(c: Color) -> bool: return c.is_equal_approx(colour)):
					off_palette += 1
		_expect(off_palette == 0 and not image.is_invisible(), "%s is drawn in the 16 colours only (%d pixels off)" % [id, off_palette])
	# the title of a second floor is its house's
	_expect(rooms["D3"].title_key() == "thread_d2_title" and rooms["D2"].title_key() == "thread_d2_title" and rooms["D4"].title_key() == "thread_d4_title", "a second floor shows the title of its house")
	_expect(rooms["D3"].house == "D2" and rooms["D2"].house == "D2" and rooms["MAP"].house == "", "a room knows its house")
	_expect(rooms["D2"].page == 1 and rooms["D3"].page == 2 and rooms["D3"].pages == 2, "the floors of a house are its pages")


# ---- part 2: the rules of section 25 ----

func _check_rules() -> void:
	var titles := _titles(FIXTURES)
	var steps := _steps(FIXTURES)
	var rooms := RoomData.load_all(FIXTURES)
	var problems := _problems(rooms, titles, steps)
	_expect(problems.is_empty(), "the fixture follows the rules: %s" % "; ".join(problems))
	# each rule catches the fault it is for, on a copy of the fixture that has only that fault
	_break("rule 1", "a second door into a house", titles, steps, func(r: Dictionary[String, RoomData]) -> void:
		r["MAP"].doors[Vector2i(24, 5)] = r["MAP"].doors[Vector2i(8, 5)].merged({})
	)
	_break("rule 1", "a partner that does not point back", titles, steps, func(r: Dictionary[String, RoomData]) -> void:
		r["D4"].doors[Vector2i(4, 5)].to_tile = Vector2i(34, 5)
	)
	_break("rule 1", "a front door that is missing", titles, steps, func(r: Dictionary[String, RoomData]) -> void:
		r["MAP"].doors.erase(Vector2i(16, 5))
	)
	_break("rule 1", "a locked house with an interior", titles, steps, func(r: Dictionary[String, RoomData]) -> void:
		var room := RoomData.new()
		room.id = "D5"
		room.grid = r["D4"].grid
		room.rows = r["D4"].rows
		room.cols = r["D4"].cols
		r["D5"] = room
	)
	_break("rule 2", "a pager", titles, steps, func(r: Dictionary[String, RoomData]) -> void:
		r["D3"].doors[Vector2i(0, 5)] = {"kind": "pager", "to": "D2", "to_tile": Vector2i(11, 2), "gate": "", "label": "", "place": "", "way": ""}
	)
	_break("rule 2", "a link on the map", titles, steps, func(r: Dictionary[String, RoomData]) -> void:
		r["MAP"].doors[Vector2i(16, 5)].kind = "link"
	)
	_break("rule 3", "an interior of the wrong size", titles, steps, func(r: Dictionary[String, RoomData]) -> void:
		r["D4"].rows = 8
		r["D4"].grid.append_array(PackedStringArray(["#########", "#########"]))
	)
	_break("rule 3", "two doors in an interior", titles, steps, func(r: Dictionary[String, RoomData]) -> void:
		_set_glyph(r["D1"], Vector2i(5, 10), "D")
	)
	_break("rule 3", "a door that is not in the middle", titles, steps, func(r: Dictionary[String, RoomData]) -> void:
		_set_glyph(r["D4"], Vector2i(4, 5), "#")
		_set_glyph(r["D4"], Vector2i(0, 5), "D")
	)
	_break("rule 3", "stairs without a partner", titles, steps, func(r: Dictionary[String, RoomData]) -> void:
		r["D3"].doors.erase(Vector2i(11, 2))
	)
	_break("rule 3", "a second floor that does not exist", titles, steps, func(r: Dictionary[String, RoomData]) -> void:
		r["MAP"].houses["D2"].up = "D9"
	)
	_break("rule 4", "two houses with one address", titles, steps, func(r: Dictionary[String, RoomData]) -> void: pass , {"thread_d4_title": "KLISTRAD: läs innan du bygger"})
	_break("rule 4", "an address that is too long", titles, steps, func(r: Dictionary[String, RoomData]) -> void: pass , {"thread_d4_title": "Vilket chassi ska jag köpa till min nya dator?"})
	_break("rule 4", "a locked house without an address", titles, steps, func(r: Dictionary[String, RoomData]) -> void: pass , {"thread_d5_title": ""})
	_break("rule 5", "a house outside its town", titles, steps, func(r: Dictionary[String, RoomData]) -> void:
		r["MAP"].regions[0].rect = Rect2i(1, 2, 30, 19)
	)
	_break("rule 5", "a footprint on the road", titles, steps, func(r: Dictionary[String, RoomData]) -> void:
		_set_glyph(r["MAP"], Vector2i(9, 4), "R")
	)
	_break("rule 5", "two houses on one plot", titles, steps, func(r: Dictionary[String, RoomData]) -> void:
		r["MAP"].houses["D5"].door = Vector2i(24, 5)
	)
	_break("rule 5", "a door with no street in front", titles, steps, func(r: Dictionary[String, RoomData]) -> void:
		_set_glyph(r["MAP"], Vector2i(16, 6), "#")
	)
	_break("rule 6", "a town without a Kaffemaskin", titles, steps, func(r: Dictionary[String, RoomData]) -> void:
		r["D1"].objects.erase(Vector2i(2, 1))
	)
	_break("rule 6", "too many locked houses", titles, steps, func(r: Dictionary[String, RoomData]) -> void:
		r["MAP"].houses["D4"]["class"] = "L"
	)
	_break("rule 6", "a boss house behind a gate that never opens", titles, steps, func(r: Dictionary[String, RoomData]) -> void:
		r["D3"].doors[Vector2i(5, 1)] = {"kind": "boss", "to": "B1", "to_tile": Vector2i.ZERO, "gate": "", "label": "", "place": "", "way": ""}
		r["D2"].doors[Vector2i(11, 2)].gate = RoomData.GATE_LOCKED
	)
	_break("rule 7", "a tile of the map that cannot be reached", titles, steps, func(r: Dictionary[String, RoomData]) -> void:
		for y in range(8, 21):  # a wall across the plaza, from the road to the south wall
			_set_glyph(r["MAP"], Vector2i(20, y), "#")
		_set_glyph(r["MAP"], Vector2i(20, 7), "#")
		_set_glyph(r["MAP"], Vector2i(20, 6), "#")
	)
	_break("rule 7", "a part of an interior that cannot be reached", titles, steps, func(r: Dictionary[String, RoomData]) -> void:
		for y in range(1, 7):
			_set_glyph(r["D2"], Vector2i(6, y), "#")
	)
	_break("rule 7", "a gate that can be walked round", titles, steps, func(r: Dictionary[String, RoomData]) -> void:
		r["MAP"].doors.erase(Vector2i(27, 6))
		_set_glyph(r["MAP"], Vector2i(27, 6), "R")
	)
	_break("rule 7", "a stairs gate that does not hold", titles, steps, func(r: Dictionary[String, RoomData]) -> void:
		r["D2"].doors[Vector2i(11, 2)].gate = ""
	)
	_break("rule 8", "a tile under the HUD", titles, steps, func(r: Dictionary[String, RoomData]) -> void:
		var room := RoomData.new()
		room.id = "D6"
		room.house = "D6"
		room.cols = 20
		room.rows = 12
		room.grid = PackedStringArray()
		for y in 11:
			room.grid.append("#" + ".".repeat(18) + "#")
		room.grid.append("##########D#########")
		r["D6"] = room
		r["MAP"].houses["D6"] = {"id": "D6", "town": "D", "size": "L", "door": Vector2i(30, 5), "class": "C", "up": "", "landmark": ""}
	)


## Breaks a fresh copy of the fixture with `fault` (and `extra` texts) and expects `rule` to be among the problems it names.
func _break(rule: String, what: String, titles: Dictionary, steps: Array[Dictionary], fault: Callable, extra := {}) -> void:
	var rooms := RoomData.load_all(FIXTURES)
	fault.call(rooms)
	var changed := titles.duplicate()
	changed.merge(extra, true)
	var problems := _problems(rooms, changed, steps)
	_expect(Array(problems).any(func(p: String) -> bool: return p.begins_with(rule + ":")), "%s catches %s (%s)" % [rule, what, "; ".join(problems) if not problems.is_empty() else "nothing was reported"])


## Every fault of the rules of docs/GDD-tech.md section 25 in a set of rooms, as lines that start with `rule N:`. `titles` maps a text
## key to its text (the fixture's own); with no titles the game's text is read. `steps` is the unlock list (unlock_steps.csv).
func _problems(rooms: Dictionary[String, RoomData], titles: Dictionary, steps: Array[Dictionary]) -> PackedStringArray:
	var out := PackedStringArray()
	var world: RoomData = rooms.get(RoomData.WORLD)
	if world == null:
		return PackedStringArray(["rule 1: there is no map"])
	var houses := world.houses
	var floors: Dictionary[String, String] = {}  # second floor -> its house
	for id: String in houses:
		if houses[id].up != "":
			floors[houses[id].up] = id
	# rule 1: one front door on the map per house, its partner in the interior, and no other way in
	for id: String in houses:
		var house := houses[id]
		var front: Dictionary = world.doors.get(house.door, {})
		if front.is_empty() or not front.kind in FRONT_KINDS:
			out.append("rule 1: %s has no front door (a house or derail row) at %s" % [id, house.door])
			continue
		if house["class"] == "L":
			if rooms.has(id) or front.to != "" or front.gate != RoomData.GATE_LOCKED:
				out.append("rule 1: %s is locked, so it has no interior and no partner and its front door has the gate locked" % id)
			continue
		if front.to != id or not rooms.has(id):
			out.append("rule 1: the front door of %s leads to %s, which must be its interior" % [id, front.to])
			continue
		var partner: Dictionary = rooms[id].doors.get(front.to_tile, {})
		if partner.is_empty() or partner.kind not in FRONT_KINDS or partner.to != RoomData.WORLD or partner.to_tile != house.door:
			out.append("rule 1: the partner of the front door of %s (%s in %s) does not point back" % [id, front.to_tile, id])
		for room_id in rooms:  # no other door leads into the house but its stairs
			for tile in rooms[room_id].doors:
				var door: Dictionary = rooms[room_id].doors[tile]
				if door.to == id and not (room_id == RoomData.WORLD and tile == house.door) and not (door.kind == "stairs" and floors.get(room_id, "") == id):
					out.append("rule 1: %s %s is a door into %s, which has no door but its front door" % [room_id, tile, id])
	for tile in world.doors:  # a front door that no house owns
		var door: Dictionary = world.doors[tile]
		if door.kind in FRONT_KINDS and not houses.values().any(func(h: Dictionary) -> bool: return h.door == tile):
			out.append("rule 1: the door at %s on the map belongs to no house" % tile)
	# rule 2: no pager, and every door on the map is a house, a barrier or a derail
	for room_id in rooms:
		for tile in rooms[room_id].doors:
			var door: Dictionary = rooms[room_id].doors[tile]
			if door.kind == "pager":
				out.append("rule 2: %s %s is a pager, and a house has no page turns" % [room_id, tile])
			if room_id == RoomData.WORLD and door.kind not in MAP_KINDS:
				out.append("rule 2: the door at %s on the map is a %s, not a house, barrier or derail" % [tile, door.kind])
	# rule 3: the interior is the size of its house, one door in the bottom wall's middle, stairs in pairs
	for id: String in houses:
		var house := houses[id]
		if house["class"] == "L":
			continue
		var size: Vector2i = RoomData.INTERIOR_SIZES.get(house.size, Vector2i.ZERO)
		var floor_ids: Array[String] = [id]
		if house.up != "":
			floor_ids.append(house.up)
		for room_id in floor_ids:
			if not rooms.has(room_id):
				out.append("rule 3: %s is the second floor of %s and does not exist" % [room_id, id])
				continue
			var room: RoomData = rooms[room_id]
			if Vector2i(room.cols, room.rows) != size or room.grid.size() != size.y or Array(room.grid).any(func(row: String) -> bool: return row.length() != size.x):
				out.append("rule 3: %s is %dx%d, and a house of size %s is %dx%d" % [room_id, room.cols, room.rows, house.size, size.x, size.y])
			var doors := room.tiles_of("D")
			if room_id == id:
				if doors.size() != 1 or doors[0].y != room.rows - 1 or doors[0].x not in [(room.cols - 1) / 2, room.cols / 2]:
					out.append("rule 3: %s has %d D tiles %s, and must have one in the middle of its bottom wall" % [room_id, doors.size(), str(doors)])
			elif not doors.is_empty():
				out.append("rule 3: %s is a second floor and has a D tile %s" % [room_id, str(doors)])
	for room_id in rooms:
		var room: RoomData = rooms[room_id]
		for tile in room.doors:
			var door: Dictionary = room.doors[tile]
			if door.kind != "stairs":
				continue
			var from_house: String = floors.get(room_id, room_id if houses.has(room_id) else "")
			var back: Dictionary = rooms[door.to].doors.get(door.to_tile, {}) if rooms.has(door.to) else {}
			if back.is_empty() or back.kind != "stairs" or back.to != room_id or back.to_tile != tile:
				out.append("rule 3: the stairs at %s in %s have no partner that points back" % [tile, room_id])
			if room.glyph(tile) not in ["U", "V"] or (rooms.has(door.to) and rooms[door.to].glyph(door.to_tile) not in ["U", "V"]):
				out.append("rule 3: the stairs at %s in %s are not a U and a V tile" % [tile, room_id])
			elif rooms.has(door.to) and room.glyph(tile) == rooms[door.to].glyph(door.to_tile):
				out.append("rule 3: the stairs at %s in %s lead to stairs that go the same way" % [tile, room_id])
			if from_house == "" or houses[from_house].up not in [room_id, door.to] or not (room_id == from_house or door.to == from_house):
				out.append("rule 3: the stairs at %s in %s are not between the floors of one house" % [tile, room_id])
		for t in room.tiles_of("U") + room.tiles_of("V"):
			if not room.doors.has(t) or room.doors[t].kind != "stairs":
				out.append("rule 3: %s %s is a stairs tile without a stairs row" % [room_id, t])
		for row in room.grid:
			for ch in row:
				if not LEGAL.contains(ch):
					out.append("rule 3: %s has the glyph %s, which is not one" % [room_id, ch])
	# rule 4: the addresses are unique, case-insensitively, and fit a line
	var seen_titles: Dictionary[String, String] = {}
	for id: String in houses:
		var title := _text(titles, "thread_%s_title" % id.to_lower())
		if title.is_empty():
			out.append("rule 4: %s has no title (thread_%s_title)" % [id, id.to_lower()])
			continue
		if title.length() > MAX_TITLE:
			out.append("rule 4: the title of %s is %d characters and the limit is %d" % [id, title.length(), MAX_TITLE])
		var folded := title.to_lower()
		if seen_titles.has(folded):
			out.append("rule 4: %s and %s have the same address (%s)" % [seen_titles[folded], id, title])
		seen_titles[folded] = id
		var sign: Dictionary = world.objects.get(_sign_tile(world, id), {})
		if sign.is_empty() or _text(titles, "thread_" + String(sign.id)).is_empty():
			out.append("rule 4: %s has no sign object sign_%s with its text beside its door" % [id, id.to_lower()])
	# rule 5: the footprint is inside the town, on terrace wall, and the street is in front of the door
	var claimed: Dictionary[Vector2i, String] = {}
	for id: String in houses:
		var house := houses[id]
		var rect := RoomData.front_rect(house)
		for dy in rect.size.y:
			for dx in rect.size.x:
				var tile := rect.position + Vector2i(dx, dy)
				var glyph := world.glyph(tile)
				if world.region_at(tile) != house.town:
					out.append("rule 5: %s: %s is outside the town %s" % [id, tile, house.town])
				if tile == house.door:
					if glyph != "D":
						out.append("rule 5: %s: the door tile %s is a %s" % [id, tile, glyph])
				elif glyph != "#":
					out.append("rule 5: %s: the footprint tile %s is a %s, and must be wall (on a route, a barrier or a zone tile)" % [id, tile, glyph])
				if claimed.has(tile):
					out.append("rule 5: %s and %s are on the same tile %s" % [claimed[tile], id, tile])
				claimed[tile] = id
		if not STAND.contains(world.glyph(house.door + Vector2i.DOWN)) or world.objects.has(house.door + Vector2i.DOWN):
			out.append("rule 5: %s has no street in front of its door (%s)" % [id, house.door + Vector2i.DOWN])
	# rule 6: a pinned thread with a Kaffemaskin in every town, at most a quarter locked, every boss house reachable
	var towns: Dictionary[String, bool] = {}
	var locked := 0
	for id: String in houses:
		towns[houses[id].town] = true
		locked += 1 if houses[id]["class"] == "L" else 0
	for town: String in towns:
		var found := false
		for id: String in houses:
			var house := houses[id]
			if house.town == town and house["class"] == "A" and rooms.has(id) and rooms[id].objects.values().any(func(o: Dictionary) -> bool: return o.kind == "kaffe"):
				found = true
		if not found:
			out.append("rule 6: the town %s has no pinned thread (class A) with a Kaffemaskin" % town)
	if locked * 4 > houses.size():
		out.append("rule 6: %d of %d houses are locked, and the limit is a quarter" % [locked, houses.size()])
	var open := _flood(rooms, [ALL])
	for room_id in rooms:
		for tile in rooms[room_id].doors:
			if rooms[room_id].doors[tile].kind == "boss" and not open.tiles.get(room_id, {}).has(Vector2i(-1, -1)) and not _touched(open, rooms[room_id], tile):
				out.append("rule 6: the boss link at %s in %s cannot be reached once every gate is open" % [tile, room_id])
	# rule 7: every tile can be reached with the gates open, and a gate holds
	for room_id in rooms:
		var room: RoomData = rooms[room_id]
		var reached: Dictionary = open.tiles.get(room_id, {})
		for y in room.rows:
			for x in room.cols:
				var tile := Vector2i(x, y)
				if STAND.contains(room.glyph(tile)) and not room.doors.has(tile) and not room.objects.has(tile) and not reached.has(tile):
					out.append("rule 7: %s %s cannot be reached" % [room_id, tile])
		for tile in room.objects:
			if not DIRS.any(func(d: Vector2i) -> bool: return reached.has(tile + d)):
				out.append("rule 7: the object at %s in %s cannot be reached" % [tile, room_id])
	for step in steps:
		var flood := _flood(rooms, step.atoms)
		var got: Array = flood.reach.keys()
		got.sort()
		var want: Array = step.reach.duplicate()
		want.sort()
		if got != want:
			out.append("rule 7: with %s open the player reaches %s, and step %s says %s" % [str(step.atoms), str(got), step.step, str(want)])
		# V8, the Turbostolen's cuts: a player who holds the chair at this step (every item atom met) reaches no house and no tile earlier, except the cut's own tiles
		var items := _item_atoms(rooms)
		if not items.is_empty():
			var rolled := _flood(rooms, step.atoms + items)
			var rolled_reach: Array = rolled.reach.keys()
			rolled_reach.sort()
			if rolled_reach != want:
				out.append("rule 7: with %s open and the Turbostolen the player reaches %s, and step %s says %s" % [str(step.atoms), str(rolled_reach), step.step, str(want)])
			for room_id: String in rolled.tiles:
				for tile: Vector2i in rolled.tiles[room_id]:
					var shut: bool = not flood.tiles.get(room_id, {}).has(tile)
					var cut: bool = rooms[room_id].doors.has(tile) and String(rooms[room_id].doors[tile].get("gate", "")).contains("item:")
					if shut and not cut:
						out.append("rule 7: with %s open and the Turbostolen %s %s is reached that step %s does not reach without it" % [str(step.atoms), room_id, str(tile), step.step])
	# rule 8 (the HUD, as check_s15 holds the map to): no standable tile puts the player on screen row 0 or 10
	for room_id in rooms:
		var room: RoomData = rooms[room_id]
		if room.house == "":
			continue
		for y in room.rows:
			for x in room.cols:
				if STAND.contains(room.glyph(Vector2i(x, y))):
					var cam := RoomData.camera_for(room.pixel_size(), Vector2i(x, y) * RoomData.TILE)
					var row := y - floori(cam.y / float(RoomData.TILE))
					if row < 1 or row > RoomData.ROWS - 2:
						out.append("rule 8: %s %s would put the player on screen row %d, under the band or the status bar" % [room_id, Vector2i(x, y), row])
	return out


## Sets one glyph of a room's grid (a fault to break a copy of the fixture with).
func _set_glyph(room: RoomData, tile: Vector2i, glyph: String) -> void:
	room.grid[tile.y] = room.grid[tile.y].substr(0, tile.x) + glyph + room.grid[tile.y].substr(tile.x + 1)


## The tile of the sign `sign_<id>` on the map, or `Vector2i(-9, -9)` when there is none.
func _sign_tile(world: RoomData, id: String) -> Vector2i:
	for tile in world.objects:
		if world.objects[tile].id == "sign_" + id.to_lower():
			return tile
	return Vector2i(-9, -9)


## True when the flood stood next to `tile` (a link or a boss door is not stood on).
func _touched(flood: Dictionary, room: RoomData, tile: Vector2i) -> bool:
	var reached: Dictionary = flood.tiles.get(room.id, {})
	return DIRS.any(func(d: Vector2i) -> bool: return reached.has(tile + d))


## Walks the world from the start tile of the map through every door whose gate is met by `atoms` (a list of gate atoms such as
## `boss:1`, or [ALL] for every atom but `locked`). Returns {tiles: room -> {tile -> true}, reach: {id -> true}}, `reach` holding the id of
## every house whose front door the player stood in front of (a locked one included) and of every second floor they climbed to.
func _flood(rooms: Dictionary[String, RoomData], atoms: Array) -> Dictionary:
	var world: RoomData = rooms[RoomData.WORLD]
	var tiles := {}
	var reach := {}
	var queue: Array = [[RoomData.WORLD, world.start]]
	while not queue.is_empty():
		var item: Array = queue.pop_back()
		var room: RoomData = rooms[item[0]]
		var tile: Vector2i = item[1]
		var seen: Dictionary = tiles.get(room.id, {})
		tiles[room.id] = seen
		if seen.has(tile):
			continue
		seen[tile] = true
		for d in DIRS:
			var next := tile + d
			if room.doors.has(next):
				var door: Dictionary = room.doors[next]
				if door.kind == "barrier":
					if _gate_met(door.gate, atoms):
						queue.append([room.id, next])
					continue
				if room.id == RoomData.WORLD:
					for id: String in world.houses:
						if world.houses[id].door == next:
							reach[id] = true
				if door.kind in ["boss", "crumb"] or door.to == "" or not rooms.has(door.to) or not _gate_met(door.gate, atoms):
					continue
				if door.kind == "stairs":
					reach[door.to] = true
				queue.append([door.to, rooms[door.to].arrival(door.to_tile, door.way).tile])
			elif STAND.contains(room.glyph(next)) and not room.objects.has(next):
				queue.append([room.id, next])
	return {"tiles": tiles, "reach": reach}


## Every `item:` atom that a door's gate asks for.
func _item_atoms(rooms: Dictionary[String, RoomData]) -> Array:
	var atoms: Array = []
	for room: RoomData in rooms.values():
		for door: Dictionary in room.doors.values():
			for atom in String(door.gate).split("+", false):
				if atom.begins_with("item:") and not atoms.has(atom):
					atoms.append(atom)
	return atoms


func _gate_met(gate: String, atoms: Array) -> bool:
	for atom in gate.split("+", false):
		if atom == RoomData.GATE_LOCKED or not (atoms.has(ALL) or atoms.has(atom)):
			return false
	return true


## The text of a key: from the fixture's own titles, or the game's text when there are none.
func _text(titles: Dictionary, key: String) -> String:
	if titles.is_empty():
		return Loc.text(key) if Loc.has(key) else ""
	return String(titles.get(key, ""))


func _titles(dir: String) -> Dictionary:
	var titles := {}
	if FileAccess.file_exists(dir + "titles.csv"):
		for row in CsvTable.rows(dir + "titles.csv"):
			titles[row.key] = row.sv
	return titles


## unlock_steps.csv: `step`, `atoms` (the gate atoms the step has met, separated by spaces) and `reach` (the houses and second floors the
## player reaches then, separated by spaces).
func _steps(dir: String) -> Array[Dictionary]:
	var steps: Array[Dictionary] = []
	if FileAccess.file_exists(dir + "unlock_steps.csv"):
		for row in CsvTable.rows(dir + "unlock_steps.csv"):
			steps.append({"step": row.step, "atoms": Array(String(row.atoms).split(" ", false)), "reach": Array(String(row.reach).split(" ", false))})
	return steps


# ---- part 3: the unlock steps ----

func _check_unlock() -> void:
	var rooms := RoomData.load_all(FIXTURES)
	var steps := _steps(FIXTURES)
	_expect(steps.size() == 3, "the fixture lists three steps of its unlock graph (%d)" % steps.size())
	var reaches: Array = []
	for step in steps:
		var got: Array = _flood(rooms, step.atoms).reach.keys()
		got.sort()
		reaches.append(got)
	_expect(reaches == [["D1", "D2", "D5"], ["D1", "D2", "D3", "D5"], ["D1", "D2", "D3", "D4", "D5"]], "each step opens its houses and no more (%s)" % str(reaches))
	var every := _flood(rooms, [ALL])
	var keys: Array = every.reach.keys()
	keys.sort()
	_expect(keys == ["D1", "D2", "D3", "D4", "D5"], "with every gate open all five fronts and floors are reached (%s)" % str(keys))
	_expect(not every.tiles.has("D5"), "a locked house is never entered, even with every gate open")
	# the barrier is a gate on the road: shut, the east of the town is not reachable
	var shut := _flood(rooms, [])
	_expect(not shut.tiles[RoomData.WORLD].has(Vector2i(30, 7)) and shut.tiles[RoomData.WORLD].has(Vector2i(26, 7)), "a shut barrier cuts the road in two")
	_expect(every.tiles[RoomData.WORLD].has(Vector2i(30, 7)), "an open barrier is road")


# ---- part 4: play ----

func _check_play() -> void:
	await _new_world()
	var view: Node = _ow.get_node("World/View")
	# a front door: in, and out again one tile in front of it, facing down
	_ow.start("MAP", Vector2i(16, 6), Vector2i.UP)
	await process_frame
	_expect(_ow.facing_door().get("kind") == "house" and _ow.facing_door().get("to") == "D2", "facing a front door names the house it leads to")
	await _tap(&"btn_up")
	_expect(_ow.room.id == "D2" and _ow.tile == Vector2i(7, 6) and _ow.facing == Vector2i.UP, "the front door of the medium house leads in, to the tile in front of its door (%s %s)" % [_ow.room.id, str(_ow.tile)])
	_expect(_ow.camera == Vector2i(-48, -24) and _ow.camera == RoomData.camera_for(_ow.room.pixel_size(), _ow.tile * 16), "an interior smaller than the screen is centred (%s)" % str(_ow.camera))
	_expect(_ow.facing_door().is_empty() and _events.any(func(e: Array) -> bool: return e[0] == "room_changed" and e[1] == "D2"), "and the room change is told")
	await _tap(&"btn_down")
	_expect(_ow.room.id == "MAP" and _ow.tile == Vector2i(16, 6) and _ow.facing == Vector2i.DOWN, "walking out puts the player in front of the front door, facing down (%s %s)" % [_ow.room.id, str(_ow.tile)])
	# the small and the large house
	_ow.start("MAP", Vector2i(33, 6), Vector2i.UP)
	await _tap(&"btn_up")
	_expect(_ow.room.id == "D4" and _ow.tile == Vector2i(4, 4) and _ow.camera == Vector2i(-88, -40), "the small house is 9x6, centred (%s %s)" % [str(_ow.tile), str(_ow.camera)])
	_ow.start("MAP", Vector2i(8, 6), Vector2i.UP)
	await _tap(&"btn_up")
	_expect(_ow.room.id == "D1" and _ow.tile == Vector2i(10, 9) and _ow.camera == Vector2i.ZERO, "the large house is a screen")
	# the locked front pushes back and says so, and is drawn locked
	_events.clear()
	_ow.start("MAP", Vector2i(23, 6), Vector2i.UP)
	_expect(RoomData.door_art(Vector2i(23, 5), "house", Vector2i(_ow.room.cols, _ow.room.rows), "D", RoomData.GATE_LOCKED) == "ov_door_boarded" and not _ow._lock_sprites.has(Vector2i(23, 5)), "the front of a locked house wears the boarded door, which is its own padlock")
	await _tap(&"btn_up")
	_expect(_ow.room.id == "MAP" and _ow.tile == Vector2i(23, 6) and _events.any(func(e: Array) -> bool: return e[0] == "door_blocked" and e[1] == RoomData.GATE_LOCKED), "a locked front holds the player and says the gate `locked`")
	_ow.gate_check = func(_atom: String) -> bool: return true
	_ow.refresh_gates()
	await _tap(&"btn_up")
	_expect(_ow.room.id == "MAP", "and it holds even when every gate the game knows is open")
	# the stairs: gated by a flag, a pair, and the second floor shows the house's title
	_events.clear()
	_ow.gate_check = func(atom: String) -> bool: return atom != "flag:crysis_open"
	_ow.start("D2", Vector2i(11, 3), Vector2i.UP)
	await _tap(&"btn_up")
	_expect(_ow.room.id == "D2" and _events.any(func(e: Array) -> bool: return e[0] == "door_blocked" and e[1] == "flag:crysis_open"), "the stairs hold the player until the flag is set")
	_ow.gate_check = func(_atom: String) -> bool: return true
	_ow.refresh_gates()
	await _tap(&"btn_up")
	_expect(_ow.room.id == "D3" and _ow.tile == Vector2i(11, 3) and _ow.facing == Vector2i.DOWN, "up the stairs the player stands below the stairs of the second floor, facing down (%s %s)" % [_ow.room.id, str(_ow.tile)])
	_expect(_ow.room.title_key() == "thread_d2_title", "the second floor shows the title of the house")
	await _tap(&"btn_up")
	_expect(_ow.room.id == "D2" and _ow.tile == Vector2i(11, 3) and _ow.facing == Vector2i.DOWN, "and down again, to the same place on the ground floor (%s %s)" % [_ow.room.id, str(_ow.tile)])
	# a barrier on the road: shut it holds, open it is road
	_ow.gate_check = func(atom: String) -> bool: return atom != "boss:1"
	_ow.start("MAP", Vector2i(26, 6), Vector2i.RIGHT)
	_ow.refresh_gates()
	_events.clear()
	await _tap(&"btn_right")
	_expect(_ow.tile == Vector2i(26, 6) and _events.any(func(e: Array) -> bool: return e[0] == "door_blocked" and e[1] == "boss:1"), "a shut barrier holds the player on the road to the small house")
	_ow.gate_check = func(_atom: String) -> bool: return true
	_ow.refresh_gates()
	await _tap(&"btn_right")
	await _tap(&"btn_right")
	_expect(_ow.room.id == "MAP" and _ow.tile == Vector2i(28, 6), "and open it is road (%s)" % str(_ow.tile))
	# only the screen's worth of the map is drawn, with the fronts on it
	_ow.start("MAP", Vector2i(12, 6), Vector2i.UP)
	await process_frame
	await process_frame
	_expect(view.drawn > 0 and view.drawn <= 21 * 12, "the map draws the screen's worth (%d tiles)" % view.drawn)


func _new_world() -> void:
	if _ow != null:
		_ow.queue_free()
		await process_frame
	_ow = (load("res://scenes/modes/overworld.tscn") as PackedScene).instantiate()
	_ow.data_dir = FIXTURES
	root.add_child(_ow)
	await process_frame
	_events.clear()
	for sig in ["room_changed", "interacted", "door_blocked"]:
		_ow.get(sig).connect(_log(sig))


func _log(name: String) -> Callable:
	return func(a: Variant = null, b: Variant = null) -> void: _events.append([name, a, b])


# ---- part 5: the game's own data ----

func _check_real() -> void:
	if not FileAccess.file_exists(REAL + "houses.csv"):
		print("note: data/houses.csv does not exist yet (V3), so the rules ran on the fixture only")
		return
	var rooms := RoomData.load_all(REAL)
	var problems := _problems(rooms, {}, _steps(REAL))
	_expect(problems.is_empty(), "data/ follows the rules of section 25: %s" % "; ".join(problems))
	_expect(not _steps(REAL).is_empty(), "data/unlock_steps.csv lists the steps of the unlock graph (docs/WORLD-1.0.md section 6)")


# ---- helpers ----

func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _hold(action: StringName, frames: int) -> void:
	Input.action_press(action)
	await _frames(frames)
	Input.action_release(action)


## One tap: the action is down for exactly one Overworld._process, then the started step finishes.
func _tap(action: StringName) -> void:
	await _hold(action, 1)
	await _settle()


func _settle() -> void:
	var until := _clock.seconds + 2.0
	while _ow.is_moving() and _clock.seconds < until:
		await process_frame
