# res://tools/check_zones.gd
extends SceneTree
## Headless V4 check: spawn zones by region (docs/GDD-tech.md section 27). Run: godot --headless --fixed-fps 60 --path . --script res://tools/check_zones.gd
## Part `data` reads the fixture of tools/fixtures/zones (a map with a visible field, two overlapping hidden yards, an `all` lane over
## a road and a hazard; an `all` interior; a hidden lane; a room whose Z tiles belong to no zone) and holds `RoomData.zone_at` to the
## design: the last rectangle that holds a tile wins, a blank scale or area is the room's, a door, a barrier, a wall, an object and a
## stairs tile are in no zone, a town row is not a zone. Part `rules` runs the rules of section 27 on the fixture, then breaks a copy
## one rule at a time and expects that rule to name the fault. Part `play` drives the real Overworld on the fixture by hand: an `all`
## room rolls on every tile that can be stood on, a Z lane of a room with no zone never does, and a request carries the zone's id and area.
## Part `real` runs the rules on the game's own data. Each part adds its name when it reaches its last line, so a script error inside one
## cannot end the run with a PASS.
## Prints "ZONES CHECK PASS" (exit 0), or every failure (exit 1).

const FIXTURES := "res://tools/fixtures/zones/"
const REAL := "res://data/"
const PARTS: Array[String] = ["data", "rules", "play", "real"]
const MODES: Array[String] = ["visible", "hidden", "all"]
const AREAS := "SMFDGKO"
## The glyphs a step can roll on.
const STAND := ".ZIPR~"

var _failures: PackedStringArray = []
var _marks: Array[String] = []
var _game: Node
var _ow: Node
var _wild: Array[Dictionary] = []


func _initialize() -> void:
	await process_frame  # autoload _ready() has run after the first frame
	_game = root.get_node("Game")
	TranslationServer.set_locale("sv")
	_check_data()
	_marks.append("data")
	_check_rules()
	_marks.append("rules")
	await _check_play()
	_marks.append("play")
	_check_real()
	_marks.append("real")
	if _marks != PARTS:
		_failures.append("a part ended early (marks: %s)" % ", ".join(_marks))
	if _failures.is_empty():
		print("ZONES CHECK PASS")
		quit(0)
	else:
		for f in _failures:
			printerr("ZONES CHECK FAIL: ", f)
		quit(1)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)


# ---- part 1: the format, on the fixture ----

func _check_data() -> void:
	var rooms := RoomData.load_all(FIXTURES)
	_expect(rooms.size() == 4, "the fixture has MAP, T1, T2 and T3 (%s)" % str(rooms.keys()))
	var map := rooms["MAP"]
	_expect(map.zone == "" and map.zones.size() == 5 and map.regions.size() == 1, "a map row with no zone is a town (%d zones, %d towns)" % [map.zones.size(), map.regions.size()])
	_expect(map.region_at(Vector2i(3, 8)) == "S", "and the town still names its tiles")
	_expect(map.zone_at(Vector2i(3, 8)).is_empty(), "a town is not a zone: its plain floor rolls nothing")
	# a visible rectangle: blank scale and area are the room's
	var field := map.zone_at(Vector2i(3, 5))
	_expect(field.get("id") == "FIELD_X" and field.get("mode") == "visible" and is_equal_approx(field.get("scale", 0.0), 1.0) and field.get("area") == "S", "a visible rectangle falls back to the room's scale and area (%s)" % str(field))
	_expect(map.shows_zones() and not rooms["T1"].shows_zones() and not rooms["T2"].shows_zones() and not rooms["T3"].shows_zones(), "only a room with a visible zone draws zones")
	# a hidden rectangle with its own scale and area, and the row after it that overlaps it
	var yard := map.zone_at(Vector2i(11, 5))
	_expect(yard.get("id") == "YARD_X" and yard.get("mode") == "hidden" and is_equal_approx(yard.get("scale", 0.0), 2.0) and yard.get("area") == "M", "a rectangle can name its own scale and area (%s)" % str(yard))
	_expect(map.zone_at(Vector2i(14, 4)).get("id") == "LATER" and map.zone_at(Vector2i(15, 5)).get("id") == "LATER", "the last row that holds a tile wins")
	_expect(map.zone_at(Vector2i(12, 5)).get("id") == "YARD_X" and map.zone_at(Vector2i(13, 6)).get("id") == "YARD_X", "and the tiles the later row does not hold keep the first")
	var later := map.zone_at(Vector2i(16, 4))
	_expect(later.get("id") == "LATER" and is_equal_approx(later.get("scale", 0.0), 1.0) and later.get("area") == "S", "the overlapping row has the room's scale and area where its own are blank (%s)" % str(later))
	_expect(map.zone_at(Vector2i(9, 5)).is_empty() and map.zone_at(Vector2i(10, 8)).is_empty(), "a tile just outside a rectangle is in no zone")
	# an `all` rectangle over a road and a hazard
	_expect(map.zone_at(Vector2i(19, 2)).get("id") == "LANE_ALL" and map.zone_at(Vector2i(20, 3)).get("id") == "LANE_ALL", "an all rectangle rolls on a road and on a hazard tile")
	# one zone id outdoors and in a house, with another scale (YARD_K of docs/WORLD-1.0.md section 7)
	var outdoors := map.zone_at(Vector2i(6, 8))
	_expect(outdoors.get("id") == "LANE_T" and is_equal_approx(outdoors.get("scale", 0.0), 0.7) and outdoors.get("area") == "D", "a zone id can continue indoors at another scale (%s)" % str(outdoors))
	# what is in no zone although a rectangle holds it
	_expect(map.zone_at(Vector2i(12, 7)).is_empty(), "a door inside a rectangle is in no zone")
	_expect(map.zone_at(Vector2i(14, 6)).is_empty(), "so is a barrier")
	_expect(map.zone_at(Vector2i(14, 5)).is_empty(), "so is a wall")
	_expect(map.zone_at(Vector2i(-1, 5)).is_empty() and map.zone_at(Vector2i(40, 40)).is_empty(), "and a tile outside the grid")
	for glyph in "#DBNASKUV":
		_expect(not STAND.contains(glyph) and not RoomData.ZONE_STAND.contains(glyph), "%s is a glyph nobody rolls on" % glyph)
	_expect(RoomData.ZONE_STAND == STAND, "RoomData.ZONE_STAND is the glyphs of this check")
	var order: Array[String] = ["FIELD_X", "YARD_X", "LATER", "LANE_ALL", "LANE_T"]
	_expect(map.zone_ids() == order, "zone_ids lists the rectangles in file order (%s)" % str(map.zone_ids()))
	# an interior that is one zone
	var t1 := rooms["T1"]
	var only: Array[String] = ["ALL_T"]
	_expect(t1.zone == "all" and t1.zone_ids() == only, "T1 is one all zone")
	for tile: Vector2i in [Vector2i(3, 3), Vector2i(7, 5), Vector2i(10, 9)]:  # floor, a pickup and the start tile
		var z := t1.zone_at(tile)
		_expect(z.get("id") == "ALL_T" and is_equal_approx(z.get("scale", 0.0), 0.5) and z.get("area") == "D" and z.get("mode") == "all", "T1 %s rolls in ALL_T at 0.5 of area D (%s)" % [tile, str(z)])
	_expect(t1.zone_at(Vector2i(10, 10)).is_empty() and t1.zone_at(Vector2i(5, 5)).is_empty() and t1.zone_at(Vector2i(0, 4)).is_empty(), "T1's door, its npc and its wall roll nothing")
	# a hidden lane of Z tiles, and Z tiles with no zone behind them
	var t2 := rooms["T2"]
	_expect(t2.zone_at(Vector2i(6, 4)).get("id") == "LANE_T" and t2.zone_at(Vector2i(6, 4)).get("mode") == "hidden" and t2.zone_at(Vector2i(3, 4)).is_empty(), "T2 rolls on its Z tiles only")
	_expect(rooms["T3"].tiles_of("Z").size() == 16 and rooms["T3"].zone_at(Vector2i(6, 4)).is_empty(), "a Z tile in a room with no zone is plain floor")
	# the zones of rooms.csv: a room that names a zone says what it is
	_expect(t2.zone_scale == 1.5 and t1.zone_scale == 0.5 and rooms["T3"].zone_scale == 0.0 and rooms["T3"].safe, "rooms.csv gives the scale of a room's own zone")


# ---- part 2: the rules, on the fixture and on copies broken one rule at a time ----

## The faults of `rooms` against section 27: each is "Rn: text", with n the number of the rule. `wild` is the zone ids that have wild rows.
##  R1 every zone id has a wild row and every wild row's id is a zone id
##  R2 a zone has a known mode, a positive scale and a known area
##  R3 a rectangle lies inside its room's grid
##  R4 a zone holds at least one tile that rolls
##  R5 no tile that rolls is a door, a barrier or a stairs tile
##  R6 every tile of a visible rectangle can be stood on (it is drawn, so it must not be a wall)
##  R7 rows with one id agree on the area (a zone id has one reward multiplier and one backdrop; its scale and mode may differ between
##     the field outside and the house it continues in, as YARD_K does at x0.8 and x0.6)
static func _problems(rooms: Dictionary, wild: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = []
	var ids: Dictionary[String, Dictionary] = {}
	var rolling: Dictionary[String, int] = {}
	for room: RoomData in rooms.values():
		var own: Array[Dictionary] = []
		for z in room.zones:
			own.append({"id": z.id, "mode": z.mode, "scale": z.scale, "area": z.area, "rect": z.rect})
		if room.zone != "":
			own.append({"id": room.zone_id, "mode": room.zone, "scale": room.zone_scale, "area": room.area, "rect": Rect2i(0, 0, room.cols, room.rows)})
		for z in own:
			if not MODES.has(z.mode) or z.scale <= 0.0 or z.id == "" or not AREAS.contains(z.area) or z.area == "":
				out.append("R2: %s %s has mode %s, scale %s and area %s" % [room.id, z.id, z.mode, z.scale, z.area])
			var rect: Rect2i = z.rect
			if rect.position.x < 0 or rect.position.y < 0 or rect.end.x > room.cols or rect.end.y > room.rows:
				out.append("R3: %s %s lies outside the %dx%d grid" % [room.id, z.id, room.cols, room.rows])
			if ids.has(z.id):
				var first: Dictionary = ids[z.id]
				if first.area != z.area:
					out.append("R7: %s has area %s in %s and %s elsewhere" % [z.id, z.area, room.id, first.area])
			else:
				ids[z.id] = z
			if z.mode == RoomData.ZONE_VISIBLE:
				for y in range(rect.position.y, rect.end.y):
					for x in range(rect.position.x, rect.end.x):
						if not STAND.contains(room.glyph(Vector2i(x, y))):
							out.append("R6: %s %s: %s is drawn as a zone but cannot be stood on" % [room.id, z.id, Vector2i(x, y)])
		for y in room.rows:
			for x in room.cols:
				var tile := Vector2i(x, y)
				var zone := room.zone_at(tile)
				if zone.is_empty():
					continue
				rolling[zone.id] = rolling.get(zone.id, 0) + 1
				if room.doors.has(tile) or not STAND.contains(room.glyph(tile)):
					out.append("R5: %s %s: the zone %s rolls on a door, a barrier or a tile nobody stands on" % [room.id, tile, zone.id])
	for id in ids:
		if rolling.get(id, 0) == 0:
			out.append("R4: %s holds no tile that rolls" % id)
		if not wild.has(id):
			out.append("R1: zone %s has no wild row in encounters.csv" % id)
	for id in wild:
		if not ids.has(id):
			out.append("R1: wild rows name %s, which is no zone" % id)
	return out


func _has(problems: PackedStringArray, rule: String) -> bool:
	return Array(problems).any(func(p: String) -> bool: return p.begins_with(rule + ":"))


func _check_rules() -> void:
	var wild: PackedStringArray = ["FIELD_X", "YARD_X", "LATER", "LANE_ALL", "ALL_T", "LANE_T"]
	var clean := _problems(RoomData.load_all(FIXTURES), wild)
	_expect(clean.is_empty(), "the fixture holds every rule (%s)" % ", ".join(clean))
	# one fault at a time, in a fresh copy
	var cases: Array[Array] = [
		["R1", "a zone with no wild row", "", PackedStringArray(["FIELD_X", "YARD_X", "LATER", "ALL_T", "LANE_T"])],
		["R1", "a wild row of no zone", "", PackedStringArray(["FIELD_X", "YARD_X", "LATER", "LANE_ALL", "ALL_T", "LANE_T", "GHOST"])],
		["R2", "an unknown mode", "mode", wild],
		["R2", "a zero scale", "scale", wild],
		["R2", "an unknown area", "area", wild],
		["R3", "a rectangle off the grid", "grid", wild],
		["R4", "a zone over walls only", "walls", wild],
		["R5", "a zone tile that is also a door", "door", wild],
		["R6", "a visible rectangle over a wall", "visible", wild],
		["R7", "one id with two areas", "twice", wild],
	]
	for c in cases:
		var rooms := RoomData.load_all(FIXTURES)
		_break(rooms, c[2])
		var problems := _problems(rooms, c[3])
		_expect(_has(problems, c[0]), "%s: %s is named (%s)" % [c[0], c[1], ", ".join(problems)])


## Breaks one rule of the fixture's rooms in memory.
func _break(rooms: Dictionary, fault: String) -> void:
	var map: RoomData = rooms["MAP"]
	match fault:
		"mode":
			map.zones[0].mode = "everywhere"
		"scale":
			map.zones[1].scale = 0.0
		"area":
			map.zones[1].area = "X"
		"grid":
			map.zones[2].rect = Rect2i(22, 4, 4, 2)
		"walls":
			map.zones[3].rect = Rect2i(0, 0, 1, 1)
		"door":  # the pickup tile of T1 gets a door row
			rooms["T1"].doors[Vector2i(7, 5)] = {"kind": "link", "to": "MAP", "to_tile": Vector2i(12, 7), "gate": "", "label": "", "place": "", "way": ""}
		"visible":
			map.zones[0].rect = Rect2i(0, 4, 4, 3)
		"twice":  # the later yard takes the first one's id, with the room's area instead of M
			map.zones[2].id = "YARD_X"


# ---- part 3: the overworld on the fixture ----

func _check_play() -> void:
	_ow = (load("res://scenes/modes/overworld.tscn") as PackedScene).instantiate()
	_ow.data_dir = FIXTURES
	root.add_child(_ow)
	_ow.process_mode = Node.PROCESS_MODE_DISABLED
	await process_frame
	await process_frame
	_ow.derail_warned = func() -> bool: return true
	_ow.encounter_requested.connect(func(plan: Dictionary) -> void: _wild.append(plan))
	_ow.chance_mult = 1000.0
	# an `all` interior rolls on its floor, at the zone's area, and carries the zone's id
	await _walk("T1", Vector2i(3, 3), Vector2i.RIGHT, 12)
	_expect(_wild.size() >= 1 and _wild[0].get("zone_id") == "ALL_T" and _wild[0].get("area") == "D" and _wild[0].get("kind") == "wild", "a step in an all room requests a wild fight in its zone (%s)" % str(_wild))
	_ow.encounter_finished()
	# Z tiles with no zone behind them never roll, however sure the roll is
	_wild.clear()
	await _walk("T3", Vector2i(4, 4), Vector2i.RIGHT, 5, false)
	await _walk("T3", Vector2i(8, 3), Vector2i.DOWN, 3, false)
	_expect(_wild.is_empty() and _ow.room.glyph(_ow.tile) == "Z", "a Z lane with no zone rolls nothing (%d requests)" % _wild.size())
	# a hidden lane does
	await _walk("T2", Vector2i(4, 4), Vector2i.RIGHT, 3)
	_expect(_wild.size() >= 1 and _wild[0].get("zone_id") == "LANE_T" and _wild[0].get("area") == "D", "a hidden lane rolls in its zone (%s)" % str(_wild))
	_ow.encounter_finished()
	# the map: a rectangle's own area, and one that falls back to the room's
	_wild.clear()
	await _walk("MAP", Vector2i(10, 5), Vector2i.RIGHT, 1)
	_expect(_wild.size() == 1 and _wild[0].get("zone_id") == "YARD_X" and _wild[0].get("area") == "M", "the hidden yard fights at its own area M (%s)" % str(_wild))
	_ow.encounter_finished()
	_wild.clear()
	await _walk("MAP", Vector2i(2, 5), Vector2i.RIGHT, 1)
	_expect(_wild.size() == 1 and _wild[0].get("zone_id") == "FIELD_X" and _wild[0].get("area") == "S" and _wild[0].get("room") == "MAP", "the visible field fights at the room's area S (%s)" % str(_wild))
	_ow.encounter_finished()
	# which rooms draw their zones
	var view: Node = _ow.get_node("World/View")
	_expect(view._zone != null, "the map draws its visible zone as the tangle sprite")
	_ow.start("T1")
	_expect(view._zone == null, "an interior with an all zone draws nothing")
	_ow.chance_mult = 1.0
	_ow.queue_free()
	await process_frame


## Primes the roller so the next step in a zone rolls (grace and cooldown over, the pity count at its last).
func _arm() -> void:
	_ow._roller.grace = 0
	_ow._roller.cooldown = 0
	_ow._roller.zone_steps = _game.const_int("ENC_PITY_STEPS") - 1


## Starts `room` on `from`, then takes `steps` steps `dir`; stops early when a fight was requested (`stop`) or the way is closed.
func _walk(room: String, from: Vector2i, dir: Vector2i, steps: int, stop := true) -> void:
	_ow.start(room, from, dir)
	_ow.locked = false
	_arm()
	for i in steps:
		var before := _wild.size()
		if not _ow._try_step(dir):
			break
		await _run(40)
		if stop and _wild.size() > before:
			break


## Runs the overworld by hand for `frames` fixed steps: a step takes 0.25 s, so 40 frames finish one.
func _run(frames: int) -> void:
	for i in frames:
		_ow._process(1.0 / 60.0)
	await process_frame


# ---- part 4: the game's own data ----

func _check_real() -> void:
	var rooms := RoomData.load_all(REAL)
	var wild: PackedStringArray = []
	for row in CsvTable.rows(REAL + "encounters.csv"):
		# FAKE is the hack act's fake moderators (tools/check_hack.gd): they stand on the map and roll in no zone.
		if row.kind == "wild" and not wild.has(row.id) and row.id != "FAKE":
			wild.append(row.id)
	var problems := _problems(rooms, wild)
	_expect(problems.is_empty(), "the game's zones hold the rules of section 27:\n  " + "\n  ".join(problems))
	var zones: Array[String] = []
	var tiles := 0
	for room: RoomData in rooms.values():
		for id in room.zone_ids():
			if not zones.has(id):
				zones.append(id)
		for y in room.rows:
			for x in room.cols:
				tiles += 1 if not room.zone_at(Vector2i(x, y)).is_empty() else 0
	_expect(zones.size() == 12, "the world has 12 zones until V3 draws the rest (%d: %s)" % [zones.size(), ", ".join(zones)])
	print("[ZONES] %d zones, %d tiles that roll" % [zones.size(), tiles])
