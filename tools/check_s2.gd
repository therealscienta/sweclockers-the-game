# res://tools/check_s2.gd
extends SceneTree
## Headless S2 check. Run: godot --headless --fixed-fps 60 --path . --script res://tools/check_s2.gd
## Part 1 checks the room data against docs/GDD-levels.md. Part 2 drives the Overworld with real input actions.
## Exits 1 and lists every failure; prints "S2 CHECK PASS" when all checks hold.
## Waits count game seconds (the summed process delta), so the result is the same with or without --fixed-fps.

## Sums the process delta. Without --fixed-fps a headless run renders frames as fast as it can, so a frame is not 1/60 s.
class Clock extends Node:
	var seconds := 0.0

	func _process(delta: float) -> void:
		seconds += delta


const GDD_LEVELS := "res://docs/GDD-levels.md"
const LEGAL := "#.DNZIASKB~P"
const OBJECT_KINDS := {"N": ["npc"], "K": ["kaffe"], "A": ["news", "help", "fynd", "crumb"], "S": ["annons", "sell", "deal"]}
const STAND := ".ZIPR"  # glyphs the player can stand on without a hazard

var _failures: PackedStringArray = []
var _clock := Clock.new()
var _rooms: Dictionary[String, RoomData] = {}  # the threads
var _all: Dictionary[String, RoomData] = {}  # and the map, which the partners of their doors are on
# Classes that use the Game autoload are loaded at run time: a --script file compiles before autoloads exist.
var _game: Node
var _ow: Node
var _events: Array = []


func _initialize() -> void:
	root.add_child(_clock)
	await process_frame  # autoload _ready() has run after the first frame
	_game = root.get_node("Game")
	TranslationServer.set_locale("sv")
	var everything := RoomData.load_all()
	_all = everything
	for id in everything:  # the threads: a room bigger than the screen, the map, is check_s15's
		if not everything[id].scrolls():
			_rooms[id] = everything[id]
	_check_data()
	_check_roller()
	await _check_play()
	await _check_main()
	if _failures.is_empty():
		print("S2 CHECK PASS")
		quit(0)
	else:
		for f in _failures:
			printerr("S2 CHECK FAIL: ", f)
		quit(1)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)


# ---- part 1: data ----

func _check_data() -> void:
	_expect(_rooms.size() == 18 and _all.size() == 19, "18 thread rooms and the map in rooms.csv (%d, %d)" % [_rooms.size(), _all.size()])
	var gdd := _gdd_rules()
	var door_rows := 0
	var ids: Dictionary[String, bool] = {}
	for id in _rooms:
		var room := _rooms[id]
		_expect(room.grid.size() == RoomData.ROWS, "%s has 11 rows" % id)
		for row in room.grid:
			_expect(row.length() == RoomData.COLS, "%s rows are 20 wide" % id)
			for ch in row:
				_expect(LEGAL.contains(ch), "%s uses legal glyphs only (%s)" % [id, ch])
		_expect(room.start != RoomData.NO_TILE or id != "S1", "S1 has a P start")
		# doors and boss links
		var door_tiles := room.tiles_of("D") + room.tiles_of("B")
		var crumbs := room.doors.values().filter(func(d: Dictionary) -> bool: return d.kind == "crumb").size()
		_expect(door_tiles.size() == room.doors.size() - crumbs, "%s: every D and B tile has one doors.csv row" % id)
		_expect(crumbs == (1 if id in ["M1", "F1", "D1", "G1", "K1", "O1"] else 0), "%s: the pinned thread of a section has the breadcrumb sign and no other room does (%d)" % [id, crumbs])
		for t in room.doors:
			var door := room.doors[t]
			if door.kind == "crumb":  # a sign on an A tile that jumps to Startsidan's square
				_expect(room.glyph(t) == "A" and room.objects.has(t) and room.objects[t].kind == "crumb", "%s %s: a breadcrumb door row sits on an A tile with a crumb object" % [id, t])
				_expect(door.to == "MAP" and door.way == RoomData.WAY_HERE and _all["MAP"].glyph(door.to_tile) == "P" and Loc.has(door.label), "%s %s: a breadcrumb leads to the P tile of the map, on the tile" % [id, t])
				continue
			door_rows += 1
			_expect(room.glyph(t) == ("B" if door.kind == "boss" else "D"), "%s %s: door row sits on a %s tile" % [id, t, door.kind])
			_expect(Loc.has(door.label) and (door.place == "" or Loc.has(door.place)), "%s %s: the label (%s) and the place (%s) are text keys" % [id, t, door.label, door.place])
			var label := RoomData.door_label(door)
			_expect(not label.is_empty() and label.length() <= 36 and not label.contains("{"), "%s %s: the label reads in one line of 36 or less (%s)" % [id, t, label])
			if door.kind == "boss":
				_expect(door.label == "thread_b%s_title" % String(door.to).trim_prefix("B"), "%s %s: a boss link is named after its thread" % [id, t])
			_expect(t.x in [0, 19] or t.y in [0, 10], "%s %s: door is in the room edge" % [id, t])
			if door.kind == "boss":
				continue
			var back: RoomData = _all.get(door.to)
			_expect(back != null and back.doors.has(door.to_tile), "%s %s: the door's partner exists" % [id, t])
			if back != null and back.doors.has(door.to_tile):
				_expect(back.doors[door.to_tile].to == id and back.doors[door.to_tile].to_tile == t, "%s %s: partner points back" % [id, t])
				_expect(STAND.contains(back.glyph(back.arrival(door.to_tile, door.way).tile)), "%s %s: arrival tile is open floor" % [id, t])
		# objects and pickups
		for g in OBJECT_KINDS:
			for t in room.tiles_of(g):
				_expect(room.objects.has(t) and room.objects[t].kind in OBJECT_KINDS[g], "%s %s: %s tile has a matching objects.csv row" % [id, t, g])
		for t in room.objects:
			_expect(OBJECT_KINDS.keys().any(func(g: String) -> bool: return room.glyph(t) == g), "%s %s: object row sits on N, A, S or K" % [id, t])
			_expect(not ids.has(room.objects[t].id), "object id %s is unique" % room.objects[t].id)
			ids[room.objects[t].id] = true
		_expect(room.tiles_of("I").size() == room.pickups.size(), "%s: every I tile has one pickups.csv row" % id)
		for t in room.pickups:
			_expect(room.glyph(t) == "I", "%s %s: pickup row sits on an I tile" % [id, t])
		# zones against the GDD rule table
		var zones := room.tiles_of("Z").size()
		var floor_tiles := room.tiles_of(".").size() + zones + room.tiles_of("I").size()
		_expect(room.safe == (zones == 0), "%s: safe flag matches its zones" % id)
		_expect(room.safe == (room.zone_scale == 0.0), "%s: zone scale is 0 exactly in safe rooms" % id)
		if gdd.has(id):
			_expect(gdd[id].safe == room.safe, "%s: safe flag matches GDD-levels section 5" % id)
			_expect(gdd[id].floor == floor_tiles and gdd[id].zones == zones, "%s: floor %d and Z %d match GDD-levels section 5" % [id, floor_tiles, zones])
			_expect(is_equal_approx(snappedf(100.0 * zones / floor_tiles, 0.1), gdd[id].share), "%s: zone share matches" % id)
		_check_reachable(room)
	_expect(gdd.size() == 18, "GDD-levels section 5 lists the 18 thread rooms (%d)" % gdd.size())
	_expect(door_rows == 36, "36 door and boss link rows of the threads (%d)" % door_rows)
	var d2 := _rooms["D2"]
	_expect(d2.zone_at(Vector2i(12, 4)).get("id") == "YARD_D_W" and d2.zone_at(Vector2i(14, 4)).get("id") == "YARD_D_E", "D2 splits into a west and an east zone at x 12/13")
	var west := d2.tiles_of("Z").filter(func(t: Vector2i) -> bool: return d2.zone_at(t).get("id") == "YARD_D_W").size()
	_expect(west == 18, "D2 west zone has 18 tiles (%d)" % west)
	var g2 := _rooms["G2"]
	west = g2.tiles_of("Z").filter(func(t: Vector2i) -> bool: return g2.zone_at(t).get("id") == "YARD_G_W").size()
	_expect(west == 17, "G2 west zone has 17 tiles (%d)" % west)
	for area in "SMFDGKO":
		var first := _rooms.values().filter(func(r: RoomData) -> bool: return r.area == area and r.safe and r.objects.values().any(func(o: Dictionary) -> bool: return o.kind == "kaffe"))
		_expect(not first.is_empty(), "area %s has a safe room with a Kaffemaskin" % area if area != "F" else "F1 has the Kaffemaskin")
	_expect(_rooms["K2"].tiles_of("~").size() == 3 and _rooms["K3"].tiles_of("~").size() == 8, "K2 has 3 vents and K3 has 8 pool tiles")
	# thread titles: every room names its thread and its section, and the four threads of two pages say so
	var paged: Array[String] = []
	for id in _rooms:
		var room := _rooms[id]
		_expect(Loc.has(room.title_key()) and Loc.has(room.area_key()), "%s: its thread title (%s) and its area name (%s) are text keys" % [id, room.title_key(), room.area_key()])
		if room.pages > 0:
			paged.append(id)
			_expect(room.pages == 2 and room.page in [1, 2] and room.page == (1 if id.ends_with("2") else 2), "%s is page %d of %d" % [id, room.page, room.pages])
		if room.hazard_sprite != "":
			_expect(Loc.has("ui_hazard_" + room.hazard_sprite.trim_prefix("ov_")), "%s: its hazard (%s) has a line of text" % [id, room.hazard_sprite])
	paged.sort()
	_expect(paged == ["D2", "D3", "G2", "G3", "K2", "K3", "O2", "O3"], "the pages are D2 and D3, G2 and G3, K2 and K3, O2 and O3 (%s)" % str(paged))
	_expect(Loc.text(_rooms["D2"].title_key()) == Loc.text(_rooms["D3"].title_key()), "both pages of a thread carry its title")
	var derails: Dictionary[String, bool] = {}
	for door in _rooms["O1"].doors.values() + _rooms["O2"].doors.values():
		if String(door.label).begins_with("thread_link_derail"):
			derails[door.label] = true
	_expect(derails.size() == 3, "the four crossed doors of Övriga ämnen use the three derail labels (%s)" % str(derails.keys()))
	_expect(RoomData.door_label(_rooms["D3"].doors[Vector2i(19, 5)]) == "Vidare: Grafikkort" and RoomData.door_label(_rooms["G1"].doors[Vector2i(4, 10)]) == "Tillbaka: Grafikkort", "a thread's last page points on to the next section, and a pinned thread points back to its own")
	_expect(RoomData.door_label(_rooms["F2"].doors[Vector2i(10, 0)]) == "Tillbaka: Klistrad: Dagens fynd" and RoomData.door_label(_rooms["D2"].doors[Vector2i(19, 5)]) == "Nästa sida >" and RoomData.door_label(_rooms["D3"].doors[Vector2i(0, 5)]) == "< Föregående sida", "breadcrumbs and page turns")
	_expect(RoomData.object_label_key({}) == "" and RoomData.object_label_key(_rooms["S1"].objects[Vector2i(9, 4)]) == "" and RoomData.object_label_key(_rooms["S1"].objects[Vector2i(2, 1)]) == "thread_obj_coffee" and RoomData.object_label_key(_rooms["F1"].objects[Vector2i(4, 1)]) == "thread_f1_post_unet", "boards, the Kaffemaskin and deal posts have a name; an NPC does not")


## Section 5 of GDD-levels: | S1 | safe | 142 | 0 | 0.0% | K |
func _gdd_rules() -> Dictionary:
	var rules := {}
	var rx := RegEx.create_from_string("^\\| ([SMFDGKO]\\d) \\| (safe|zone) \\| (\\d+) \\| (\\d+) \\| ([\\d.]+)% \\|")
	for line in FileAccess.get_file_as_string(GDD_LEVELS).split("\n"):
		var m := rx.search(line)
		if m != null:
			rules[m.get_string(1)] = {"safe": m.get_string(2) == "safe", "floor": m.get_string(3).to_int(), "zones": m.get_string(4).to_int(), "share": m.get_string(5).to_float()}
	return rules


## Every standable tile is reachable from the doors and the start without a hazard tile, and every object has an open neighbour.
func _check_reachable(room: RoomData) -> void:
	var seeds: Array[Vector2i] = []
	for t in room.doors:
		if room.doors[t].kind != "crumb":
			seeds.append(t + RoomData.inward(t))
	if room.start != RoomData.NO_TILE:
		seeds.append(room.start)
	var seen: Dictionary[Vector2i, bool] = {}
	var queue := seeds.duplicate()
	while not queue.is_empty():
		var t: Vector2i = queue.pop_back()
		if seen.has(t) or not STAND.contains(room.glyph(t)):
			continue
		seen[t] = true
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			queue.append(t + d)
	for y in RoomData.ROWS:
		for x in RoomData.COLS:
			var t := Vector2i(x, y)
			if STAND.contains(room.glyph(t)) and not seen.has(t):
				_expect(false, "%s %s: tile is not reachable without a hazard" % [room.id, t])
	for t in room.objects:
		_expect([Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT].any(func(d: Vector2i) -> bool: return seen.has(t + d)), "%s %s: object can be reached" % [room.id, t])


func _check_roller() -> void:
	var roller_class: GDScript = load("res://scripts/modes/encounter_roller.gd")
	var roller = roller_class.new()
	roller.rng.seed = 7
	roller.enter_room()
	var steps := 0
	while not roller.step(true, 0.0) and steps < 100:
		steps += 1
	_expect(steps + 1 == _game.const_int("ENC_PITY_STEPS"), "pity forces an encounter on zone step %d (%d)" % [_game.const_int("ENC_PITY_STEPS"), steps + 1])
	roller.fight_finished()
	var quiet := 0
	while not roller.step(true, 1.0):
		quiet += 1
	_expect(quiet == _game.const_int("ENC_COOLDOWN_STEPS"), "cooldown holds %d steps (%d)" % [_game.const_int("ENC_COOLDOWN_STEPS"), quiet])
	var plain = roller_class.new()
	var rolled := 0
	for i in 20:
		rolled += 1 if plain.step(false, 1.0) else 0
	_expect(rolled == 0, "steps off a zone never roll")


# ---- part 2: play ----

func _log(name: String) -> Callable:
	return func(a: Variant = null, b: Variant = null) -> void: _events.append([name, a, b])


func _count(name: String) -> int:
	return _events.filter(func(e: Array) -> bool: return e[0] == name).size()


func _check_play() -> void:
	_ow = (load("res://scenes/modes/overworld.tscn") as PackedScene).instantiate()
	root.add_child(_ow)
	await process_frame
	for sig in ["room_changed", "interacted", "pickup_collected", "hazard_stepped", "door_blocked", "encounter_requested"]:
		_ow.get(sig).connect(_log(sig))
	_ow.start()
	_expect(_ow.room.id == "S1" and _ow.tile == Vector2i(3, 9), "a new game starts in S1 at the P tile (3,9)")

	# speed: 64 px/s is 4 tiles a second, and sprites sit on whole pixels
	await _hold_for(&"btn_right", 1.0)
	await _settle()
	_expect(_ow.tile.x - 3 in [4, 5], "holding right for 1 s walks 4 tiles at OW_SPEED (%d)" % (_ow.tile.x - 3))
	_expect(_player().position == _player().position.round(), "the player sprite sits on whole pixels")

	# walls
	_ow.start("S1", Vector2i(2, 5), Vector2i.RIGHT)
	await _hold_for(&"btn_left", 0.75)
	await _settle()
	_expect(_ow.tile == Vector2i(1, 5) and _ow.facing == Vector2i.LEFT, "a wall stops the player, who still turns to face it")

	# NPC: blocks, shows the prompt, interact emits the target id
	_ow.start("S1", Vector2i(9, 6), Vector2i.UP)
	await _tap(&"btn_up")
	await _tap(&"btn_up")
	_expect(_ow.tile == Vector2i(9, 5), "Stammisen blocks the tile he stands on")
	_expect(_ow.get_node("World/Prompt").visible, "the A prompt shows over an object the player faces")
	_expect(_ow.facing_object().get("id") == "stammisen_s1" and _ow.facing_door().is_empty(), "facing_object names Stammisen")
	await _tap(&"btn_a")
	_expect(_events.any(func(e: Array) -> bool: return e[0] == "interacted" and e[1] == "stammisen_s1" and e[2] == "npc"), "A next to Stammisen emits interacted(stammisen_s1, npc)")
	await _close_dialogue()  # the Dialogue autoload (S3) answers an npc target and locks the overworld until it is closed

	# pickups are collected once
	_ow.start("S1", Vector2i(18, 7))
	await _tap(&"btn_down")
	_expect(_events.any(func(e: Array) -> bool: return e[0] == "pickup_collected" and e[1] == "p01" and e[2] == "col_forsta_gilla"), "stepping on the S1 pickup emits pickup_collected(p01, col_forsta_gilla)")
	await _tap(&"btn_up")
	await _tap(&"btn_down")
	_expect(_count("pickup_collected") == 1 and _ow.snapshot().collected == ["p01"], "a pickup pays once")

	# the door to the next room, with no fade in this scene
	_ow.start("S1", Vector2i(18, 5), Vector2i.RIGHT)
	await _tap(&"btn_right")
	_expect(_ow.room.id == "MAP" and _ow.tile == Vector2i(26, 38) and _ow.facing == Vector2i.DOWN, "the S1 door leads onto the map in front of the building, facing away from it (%s)" % str(_ow.tile))
	_expect(_events.any(func(e: Array) -> bool: return e[0] == "room_changed" and e[1] == "MAP"), "room_changed(MAP) fired")
	_expect(_ow.region == "S", "and the player stands in Startsidan")

	# gates: a barrier is a closed road, and the thread's door pair is the same row twice
	_ow.gate_check = func(atom: String) -> bool: return atom != "boss:1"
	_ow.start("MAP", Vector2i(38, 21), Vector2i.RIGHT)
	_expect(_ow.facing_door().get("kind") == "barrier" and _ow.facing_door().get("place") == "thread_area_grafikkort" and _ow.facing_object().is_empty(), "the player faces the barrier on the road to Grafikkort and no object")
	_expect(_ow._lock_sprites[Vector2i(39, 21)].visible and not _ow._lock_sprites[Vector2i(31, 26)].visible, "a barrier shows on the closed road only")
	await _tap(&"btn_right")
	_expect(_ow.room.id == "MAP" and _ow.tile == Vector2i(38, 21), "a closed barrier holds the player back")
	_expect(_events.any(func(e: Array) -> bool: return e[0] == "door_blocked" and e[1] == "boss:1"), "door_blocked(boss:1) fired")
	_ow.gate_check = func(_atom: String) -> bool: return true
	_ow.refresh_gates()
	_expect(not _ow._lock_sprites[Vector2i(39, 21)].visible, "refresh_gates takes the barrier away")
	await _tap(&"btn_right")
	_expect(_ow.room.id == "MAP" and _ow.tile == Vector2i(39, 21), "the open road is plain floor")
	_ow.start("MAP", Vector2i(23, 20), Vector2i.UP)
	await _tap(&"btn_up")
	_expect(_ow.room.id == "D1" and _ow.tile == Vector2i(10, 9) and _ow.facing == Vector2i.UP, "the door of a building leads into its thread, one tile in from the wall (%s)" % str(_ow.tile))
	await _tap(&"btn_down")
	_expect(_ow.room.id == "MAP" and _ow.tile == Vector2i(23, 20) and _ow.facing == Vector2i.DOWN, "and the thread's door leads out in front of the building")

	# hazards
	_ow.start("K2", Vector2i(4, 5), Vector2i.RIGHT)
	await _tap(&"btn_right")
	_expect(_events.any(func(e: Array) -> bool: return e[0] == "hazard_stepped" and is_equal_approx(e[1], 0.1) and e[2] == "vent"), "a vent tile emits hazard_stepped(OW_HAZARD_PCT, vent)")
	var pool: Vector2i = _rooms["K3"].tiles_of("~")[0]
	var way := {Vector2i.LEFT: &"btn_left", Vector2i.RIGHT: &"btn_right", Vector2i.UP: &"btn_up", Vector2i.DOWN: &"btn_down"}
	for d: Vector2i in way:
		if _events.any(func(e: Array) -> bool: return e[0] == "hazard_stepped" and e[2] == "pool"):
			break
		if STAND.contains(_rooms["K3"].glyph(pool - d)):
			_ow.start("K3", pool - d, d)
			await _tap(way[d])
	_expect(_events.any(func(e: Array) -> bool: return e[0] == "hazard_stepped" and e[2] == "pool"), "a coolant pool emits hazard_stepped(OW_HAZARD_PCT, pool)")

	# wild encounters: grace, the roll, the lock, the cooldown
	_events.clear()
	_ow.chance_mult = 1000.0
	_ow.start("MAP", Vector2i(27, 27), Vector2i.DOWN)
	await _tap(&"btn_down")
	for i in 4:
		await _tap(&"btn_right")
	_expect(_count("encounter_requested") == 0, "no roll in the first 5 steps of a room")
	await _tap(&"btn_right")
	var wild: Array = _events.filter(func(e: Array) -> bool: return e[0] == "encounter_requested").back() if _count("encounter_requested") > 0 else [null, {}]
	_expect(wild[1].get("kind") == "wild" and wild[1].get("zone_id") == "FIELD_A" and wild[1].get("area") == "S", "the sixth zone step requests a wild encounter in the field zone")
	var at: Vector2i = _ow.tile
	await _tap(&"btn_right")
	_expect(_ow.tile == at and _ow.locked, "the overworld is locked while an encounter runs")
	_ow.encounter_finished()
	_events.clear()
	for i in 5:
		await _tap(&"btn_left")
	for i in 2:
		await _tap(&"btn_down")
	for i in 5:
		await _tap(&"btn_right")
	_expect(_count("encounter_requested") == 0, "no roll for 12 steps after a fight")
	await _tap(&"btn_right")
	await _tap(&"btn_right")
	_expect(_count("encounter_requested") == 1, "the roll comes back after the cooldown")
	_ow.encounter_finished()
	_ow.chance_mult = 1.0

	# boss links
	_ow.start("D3", Vector2i(16, 1), Vector2i.UP)
	await _tap(&"btn_up")
	var boss: Array = _events.filter(func(e: Array) -> bool: return e[0] == "encounter_requested").back()
	_expect(boss[1].kind == "boss" and boss[1].stage_id == "B1" and boss[1].get("confirm") == true and _ow.locked, "the D3 boss link requests stage B1, asks to be confirmed and locks the overworld")
	_ow.back_off()
	_expect(_ow.facing == Vector2i.DOWN and not _ow.locked and _ow.is_moving(), "back_off turns the player into the room and unlocks")
	await _settle()
	_expect(_ow.tile == Vector2i(16, 1) and not _ow.is_moving(), "and steps off the boss link")

	# save state
	_ow.start("D2", Vector2i(3, 3), Vector2i.LEFT)
	var snap: Dictionary = _ow.snapshot()
	_ow.start("S1")
	_ow.restore(snap)
	_expect(_ow.room.id == "D2" and _ow.tile == Vector2i(3, 3) and _ow.facing == Vector2i.LEFT, "restore puts the player back on their tile")
	_ow.queue_free()
	await process_frame


## Main wires the overworld to a Fade layer: a door fades out, swaps the room and fades in.
func _check_main() -> void:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	_ow = main.get_node("ModeHost").get_child(0)
	_expect(_ow.is_in_group(&"overworld") and _ow.room.id == "S1", "Main starts the overworld in S1")
	_ow.start("S1", Vector2i(18, 5), Vector2i.RIGHT)
	await _hold(&"btn_right", 1)
	await _wait(0.3)
	_expect(_ow.is_moving() and _ow.room.id == "S1", "a door fades out before the room changes")
	await _wait(0.67)
	_expect(not _ow.is_moving() and _ow.room.id == "MAP", "the room has changed once the fade is done")
	_expect(is_zero_approx(main.get_node("Fade/Rect").color.a), "the screen is clear again after the fade")
	main.queue_free()
	await process_frame


func _player() -> Sprite2D:
	return _ow.get_node("World/Player")


## Presses btn_a through the input pipeline while the Dialogue autoload (S3), when there is one, shows a box, then waits
## until the dialogue has finished and the overworld is unlocked.
func _close_dialogue() -> void:
	var dialogue := root.get_node_or_null("Dialogue")
	var until := _clock.seconds + 10.0
	while dialogue != null and dialogue.active and _clock.seconds < until:
		if dialogue._box.visible:
			for pressed in [true, false]:
				var event := InputEventAction.new()
				event.action = &"btn_a"
				event.pressed = pressed
				Input.parse_input_event(event)
				await process_frame
		else:
			await process_frame
	await process_frame


func _frames(n: int) -> void:
	for i in n:
		await process_frame


## Waits `sec` game seconds.
func _wait(sec: float) -> void:
	var until := _clock.seconds + sec
	while _clock.seconds < until:
		await process_frame


func _hold(action: StringName, frames: int) -> void:
	Input.action_press(action)
	await _frames(frames)
	Input.action_release(action)


## Holds an action for `sec` game seconds.
func _hold_for(action: StringName, sec: float) -> void:
	Input.action_press(action)
	await _wait(sec)
	Input.action_release(action)


## One tap: the action is down for exactly one Overworld._process, then the started step finishes.
func _tap(action: StringName) -> void:
	await _hold(action, 1)
	await _settle()


func _settle() -> void:
	var until := _clock.seconds + 2.0
	while _ow.is_moving() and _clock.seconds < until:
		await process_frame
