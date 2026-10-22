# res://tools/check_s15.gd
extends SceneTree
## Headless S15 check: the world map engine (docs/GDD-tech.md section 22). Run: godot --headless --fixed-fps 60 --path . --script res://tools/check_s15.gd
## Part 1 reads the fixture rooms of tools/fixtures/s15 (a 40x22 map and two threads) and holds the formats of the room data to
## docs. Part 2 drives the Overworld on them with real input actions: the camera, the doors and their arrival, the barrier, the
## breadcrumb and the sign, the towns and the cable tangles, old saves. Part 3 reads the HUD on the fixtures. Part 4 holds the real data
## under data/ to the map's rules (any room bigger than the screen): a closed outer ring, partners and arrival tiles, reachability.
## Exits 1 and lists every failure; prints "S15 CHECK PASS" when all checks hold.
## Waits count game seconds (the summed process delta), so the result is the same with or without --fixed-fps.

## Sums the process delta. Without --fixed-fps a headless run renders frames as fast as it can, so a frame is not 1/60 s.
class Clock extends Node:
	var seconds := 0.0

	func _process(delta: float) -> void:
		seconds += delta


const FIXTURES := "res://tools/fixtures/s15/"
const LEGAL := "#.RDNZIASKB~P"
const STAND := ".ZIPR"  # glyphs the player can stand on without a hazard
const WAYS: Array[String] = ["", "n", "s", "e", "w", "here"]
const DIRS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
const DOOR_KINDS: Array[String] = ["pager", "link", "boss", "barrier", "crumb", "house", "stairs", "derail"]
## The kinds whose door row has a partner in another room that points back.
const PARTNER_KINDS: Array[String] = ["pager", "link", "house", "stairs", "derail"]

var _failures: PackedStringArray = []
var _marks: PackedStringArray = []
var _clock := Clock.new()
# Classes that use the Game autoload are loaded at run time: a --script file compiles before autoloads exist.
var _game: Node
var _ow: Node
var _events: Array = []


func _initialize() -> void:
	root.add_child(_clock)
	await process_frame  # autoload _ready() has run after the first frame
	_game = root.get_node("Game")
	TranslationServer.set_locale("sv")
	_check_fixture_data()
	_marks.append("data")
	_check_art()
	_marks.append("art")
	await _check_camera()
	_marks.append("camera")
	await _check_doors()
	_marks.append("doors")
	await _check_towns()
	_marks.append("towns")
	await _check_saves()
	_marks.append("saves")
	await _check_hud()
	_marks.append("hud")
	_check_real_data()
	_marks.append("real")
	if _marks != PackedStringArray(["data", "art", "camera", "doors", "towns", "saves", "hud", "real"]):
		_failures.append("a part ended early (marks: %s)" % ", ".join(_marks))
	if _failures.is_empty():
		print("S15 CHECK PASS")
		quit(0)
	else:
		for f in _failures:
			printerr("S15 CHECK FAIL: ", f)
		quit(1)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)


# ---- part 1: the formats, on the fixtures ----

func _check_fixture_data() -> void:
	var rooms := RoomData.load_all(FIXTURES)
	_expect(rooms.size() == 3 and rooms.has("MAP") and rooms.has("H1") and rooms.has("H2"), "the fixture has MAP, H1 and H2 (%s)" % str(rooms.keys()))
	var map := rooms["MAP"]
	var h1 := rooms["H1"]
	# a room is as big as its grid
	_expect(map.cols == 40 and map.rows == 22 and map.scrolls() and map.pixel_size() == Vector2i(640, 352), "MAP is 40x22 tiles and scrolls")
	_expect(h1.cols == RoomData.COLS and h1.rows == RoomData.ROWS and not h1.scrolls(), "a thread of 20x11 does not scroll")
	_expect(map.glyph(Vector2i(39, 21)) == "#" and map.glyph(Vector2i(40, 5)) == "#" and map.glyph(Vector2i(5, 22)) == "#" and map.glyph(Vector2i(-1, 0)) == "#", "glyph() answers # outside the grid of any size")
	_expect(map.start == Vector2i(20, 19), "MAP's P tile is its start")
	# optional columns: the short rows of H1 and H2 are read with the columns empty
	_expect(map.tileset == "MAP" and h1.tileset == "S" and map.zone == RoomData.ZONE_VISIBLE and h1.zone == "", "tileset defaults to the area and a room has no zone unless rooms.csv names one")
	# doors: way, kinds
	_expect(map.doors[Vector2i(9, 5)].kind == "link" and map.doors[Vector2i(9, 5)].way == "" and h1.doors[Vector2i(10, 10)].way == "s", "a door row reads its way")
	var barrier: Dictionary = map.doors[Vector2i(20, 10)]
	_expect(barrier.kind == "barrier" and barrier.gate == "boss:1" and barrier.to == "", "a barrier has a gate and no destination")
	_expect(h1.doors[Vector2i(3, 1)].kind == "crumb" and h1.doors[Vector2i(3, 1)].way == "here" and h1.objects[Vector2i(3, 1)].kind == "crumb", "a crumb is a door row and an object row on one tile")
	# arrival
	_arrival(map, Vector2i(9, 5), "s", Vector2i(9, 6), Vector2i.DOWN, "s is one tile south of the door, facing down")
	_arrival(map, Vector2i(31, 4), "e", Vector2i(32, 4), Vector2i.RIGHT, "e is one tile east, facing east")
	_arrival(map, Vector2i(5, 5), "n", Vector2i(5, 4), Vector2i.UP, "n is one tile north, facing north")
	_arrival(map, Vector2i(5, 5), "w", Vector2i(4, 5), Vector2i.LEFT, "w is one tile west, facing west")
	_arrival(map, Vector2i(20, 18), "here", Vector2i(20, 18), Vector2i.DOWN, "here is the door tile itself, facing down")
	_arrival(h1, Vector2i(10, 10), "", Vector2i(10, 9), Vector2i.UP, "a blank way in the bottom edge points up")
	_arrival(h1, Vector2i(0, 5), "", Vector2i(1, 5), Vector2i.RIGHT, "a blank way in the west edge points east")
	_arrival(rooms["H2"], Vector2i(19, 5), "", Vector2i(18, 5), Vector2i.LEFT, "a blank way in the east edge points west")
	_arrival(h1, Vector2i(10, 0), "", Vector2i(10, 1), Vector2i.DOWN, "a blank way in the top edge points down")
	_arrival(map, Vector2i(9, 5), "", Vector2i(9, 6), Vector2i.DOWN, "a blank way on a door that is not in the edge points down")
	_expect(RoomData.inward(Vector2i(0, 5)) == Vector2i.RIGHT and RoomData.inward(Vector2i(19, 5)) == Vector2i.LEFT and RoomData.inward(Vector2i(10, 0)) == Vector2i.DOWN and RoomData.inward(Vector2i(10, 10)) == Vector2i.UP, "inward() is the thread rule")
	var size := Vector2i(map.cols, map.rows)
	_expect(RoomData.door_art(Vector2i(9, 5), "link", size) == "ov_door_building" and RoomData.door_art(Vector2i(10, 0), "link") == "ov_door_link_n" and RoomData.door_art(Vector2i(10, 10), "link") == "ov_door_link_s", "a link door that is not in the edge is a building's door")
	_expect(RoomData.door_art(Vector2i(20, 10), "barrier", size) == "ov_barrier" and RoomData.door_art(Vector2i(3, 1), "crumb") == "" and RoomData.door_art(Vector2i(19, 5), "pager") == "ov_door_pager_e" and RoomData.door_art(Vector2i(10, 3), "boss") == "ov_boss_link", "barrier, crumb, pager and boss art")
	# props: rectangles
	_expect(map.rect_props.size() == 3, "MAP has three rectangles in props.csv (%d)" % map.rect_props.size())
	_expect(map.props.get(Vector2i(8, 3), 0) == 64 and map.props.get(Vector2i(11, 3), 0) == 67 and map.props.get(Vector2i(8, 4), 0) == 80 and map.props.get(Vector2i(11, 5), 0) == 99, "a w x h rectangle reads its slots row by row, 16 to a row")
	_expect(map.props.get(Vector2i(9, 5), 0) == 97, "a rectangle covers the door tile in it")
	_expect(map.decor.get(Vector2i(2, 12), 0) == 60 and map.decor.get(Vector2i(3, 12), 0) == 61 and not map.props.has(Vector2i(2, 12)), "a rectangle on floor tiles is decor")
	_expect(h1.props.get(Vector2i(5, 3), 0) == 42 and h1.rect_props.is_empty(), "a row with w and h blank keeps today's meaning (a 2x2 block)")
	# regions
	_expect(map.region_at(Vector2i(5, 5)) == "S" and map.region_at(Vector2i(30, 5)) == "M", "a tile in a rectangle belongs to its town")
	_expect(map.region_at(Vector2i(25, 13)) == "F" and map.region_at(Vector2i(28, 14)) == "M", "the last rectangle that holds a tile wins")
	_expect(map.region_at(Vector2i(19, 5)) == "" and map.region_at(Vector2i(20, 12)) == "" and h1.region_at(Vector2i(3, 3)) == "", "a road between two towns is in none")
	# moves
	var moves := RoomData.load_moves(FIXTURES)
	_expect(moves == {"OLD": "MAP"}, "room_moves.csv names the rooms that moved (%s)" % str(moves))
	_expect(RoomData.load_moves("res://tools/fixtures/none/").is_empty(), "a folder with no room_moves.csv has no moves")
	# a camera is a pure function of the room and the player
	_expect(RoomData.camera_for(Vector2i(640, 352), Vector2i(48, 48)) == Vector2i.ZERO, "the camera stops at the top left")
	_expect(RoomData.camera_for(Vector2i(640, 352), Vector2i(20 * 16, 11 * 16)) == Vector2i(176, 96), "the camera puts the player at column 9 and row 5")
	_expect(RoomData.camera_for(Vector2i(640, 352), Vector2i(38 * 16, 19 * 16)) == Vector2i(320, 176), "the camera stops at the bottom right")
	_expect(RoomData.camera_for(Vector2i(320, 176), Vector2i(5 * 16, 5 * 16)) == Vector2i.ZERO, "a room of one screen has a fixed view")
	_expect(RoomData.camera_for(Vector2i(160, 80), Vector2i(32, 32)) == Vector2i(-80, -48), "a room smaller than the screen is centred")


func _arrival(room: RoomData, door: Vector2i, way: String, tile: Vector2i, facing: Vector2i, what: String) -> void:
	var arrival := room.arrival(door, way)
	_expect(arrival.tile == tile and arrival.facing == facing, "arrival: %s (%s)" % [what, str(arrival)])


# ---- part 1b: the stand-in tiles ----

func _check_art() -> void:
	var sizes := {"ov_road": 4, "ov_tangle": 2, "ov_barrier": 1, "ov_door_building": 1}
	for id: String in sizes:
		var texture := Art.tile(id, "MAP")
		_expect(texture != null and texture.get_width() == 16 * sizes[id] and texture.get_height() == 16, "%s is a stand-in strip of %d 16x16 frames" % [id, sizes[id]])
		if texture == null:
			continue
		var image := texture.get_image()
		var off_palette := 0
		for y in image.get_height():
			for x in image.get_width():
				var colour := image.get_pixel(x, y)
				if colour.a > 0.0 and not Palette.ALL.any(func(c: Color) -> bool: return c.is_equal_approx(colour)):
					off_palette += 1
		_expect(off_palette == 0, "%s uses the 16 colours only (%d pixels off)" % [id, off_palette])
		_expect(not image.is_invisible(), "%s is drawn" % id)
	for id in ["ov_sign_crumb", "ov_sign_door"]:
		_expect(Art.tile(id, "MAP").get_width() == 32, "%s is a two-frame placeholder sign" % id)
	_expect(Art.tileset("MAP") == null or ResourceLoader.exists("res://assets/tiles/ts_ov_map.png"), "the map tileset is the stand-in until ts_ov_map.png exists")


# ---- part 2: play ----

func _new_world(dir := FIXTURES) -> void:
	if _ow != null:
		_ow.queue_free()
		await process_frame
	_ow = (load("res://scenes/modes/overworld.tscn") as PackedScene).instantiate()
	_ow.data_dir = dir
	root.add_child(_ow)
	await process_frame
	_events.clear()
	for sig in ["room_changed", "region_changed", "interacted", "door_blocked", "encounter_requested"]:
		_ow.get(sig).connect(_log(sig))


func _log(name: String) -> Callable:
	return func(a: Variant = null, b: Variant = null) -> void: _events.append([name, a, b])


func _count(name: String) -> int:
	return _events.filter(func(e: Array) -> bool: return e[0] == name).size()


func _player() -> Sprite2D:
	return _ow.get_node("World/Actors/Player")


func _check_camera() -> void:
	await _new_world()
	var view: Node = _ow.get_node("World/View")
	_ow.start("MAP", Vector2i(3, 3), Vector2i.DOWN)
	await process_frame
	_expect(_ow.camera == Vector2i.ZERO and _ow.get_node("World").position == Vector2(0, 2), "in the top left corner the camera stops at the room's edge")
	_expect(_ow.interact_tile_row == 4 and _ow.view_row(3) == 3 and is_equal_approx(_ow.view_x(3), 56.0), "the dialogue row and the screen x are the room's there")
	_ow.start("MAP", Vector2i(20, 11), Vector2i.DOWN)
	await process_frame
	_expect(_ow.camera == Vector2i(176, 96), "the camera follows the player (%s)" % str(_ow.camera))
	_expect(_player().global_position == Vector2(144, 82), "the player stands at column 9, row 5 of the screen (%s)" % str(_player().global_position))
	_expect(_ow.view_row(11) == 5 and _ow.interact_tile_row == 6, "the dialogue box row is the screen's, not the room's (%d)" % _ow.interact_tile_row)
	_expect(is_equal_approx(_ow.view_x(20), 152.0), "view_x is the middle of the column on the screen")
	_ow.start("MAP", Vector2i(38, 19), Vector2i.UP)
	await process_frame
	_expect(_ow.camera == Vector2i(320, 176) and _player().global_position == Vector2(288, 130), "in the bottom right corner the camera stops, and the player walks on the screen (%s)" % str(_player().global_position))
	# a held key scrolls: the player stays put on the screen, and the room moves a whole number of pixels
	_ow.start("MAP", Vector2i(20, 12), Vector2i.RIGHT)
	await process_frame
	Input.action_press(&"btn_right")
	await _wait(0.32)
	_expect(_ow.is_moving() or _ow.tile.x > 20, "a held key walks")
	_expect(_player().global_position.x == 144.0, "the player stays at one screen column while the camera follows (%s)" % str(_player().global_position))
	var world: Node2D = _ow.get_node("World")
	_expect(world.position == world.position.round(), "the room moves in whole pixels (%s)" % str(world.position))
	Input.action_release(&"btn_right")
	await _settle()
	_expect(_ow.camera == Vector2i(_ow.tile.x * 16 - 144, 12 * 16 - 80), "the camera is on the player again after the step (%s)" % str(_ow.camera))
	# the camera stops at the edge and the player walks on to the wall
	_ow.start("MAP", Vector2i(35, 12), Vector2i.RIGHT)
	await process_frame
	Input.action_press(&"btn_right")
	await _wait(1.2)
	Input.action_release(&"btn_right")
	await _settle()
	_expect(_ow.tile == Vector2i(38, 12) and _ow.camera.x == 320 and _player().global_position.x == 288.0, "the player walks to the ring wall, where the camera has stopped (%s %s)" % [str(_ow.tile), str(_ow.camera)])
	# only the screen's worth is drawn
	_ow.start("MAP", Vector2i(20, 11), Vector2i.DOWN)
	await process_frame
	await process_frame
	_expect(view.drawn > 0 and view.drawn <= 21 * 12, "a 40x22 room draws at most the screen and a step (%d tiles)" % view.drawn)
	_ow.start("H1")
	await process_frame
	await process_frame
	_expect(view.drawn == 20 * 11, "a room of one screen is drawn whole (%d tiles)" % view.drawn)
	# a room smaller than the screen is centred
	var tiny := RoomData.new()
	tiny.cols = 10
	tiny.rows = 5
	_ow.room = tiny
	_ow._follow(Vector2i(32, 32))
	_expect(_ow.camera == Vector2i(-80, -48), "a room smaller than the screen is centred (%s)" % str(_ow.camera))


func _check_doors() -> void:
	await _new_world()
	# a building's door: in, and out one tile in front of the door facing down
	_ow.start("MAP", Vector2i(9, 6), Vector2i.UP)
	_expect(_ow.facing_door().get("to") == "H1" and RoomData.door_label(_ow.facing_door()) == "Stationära datorer", "facing a building's door names it")
	await _tap(&"btn_up")
	_expect(_ow.room.id == "H1" and _ow.tile == Vector2i(10, 9) and _ow.facing == Vector2i.UP, "the building's door leads into H1 at (10,9) facing in")
	await _tap(&"btn_down")
	_expect(_ow.room.id == "MAP" and _ow.tile == Vector2i(9, 6) and _ow.facing == Vector2i.DOWN, "walking out puts the player one tile in front of the door, facing down (%s)" % str(_ow.tile))
	_expect(_ow.camera == RoomData.camera_for(_ow.room.pixel_size(), Vector2i(9, 6) * 16), "and the camera is on them at once")
	# a back door onto the road: a thread's last page opens on the east side of the building
	_ow.start("H2", Vector2i(18, 5), Vector2i.RIGHT)
	await _tap(&"btn_right")
	_expect(_ow.room.id == "MAP" and _ow.tile == Vector2i(32, 4) and _ow.facing == Vector2i.RIGHT, "a back door leaves one tile east of the building, facing east (%s)" % str(_ow.tile))
	await _tap(&"btn_left")
	_expect(_ow.room.id == "H2" and _ow.tile == Vector2i(18, 5) and _ow.facing == Vector2i.LEFT, "and the building's back door leads into the thread's last page")
	# a barrier: shut it holds the player, with the gate; open it is floor
	_ow.gate_check = func(atom: String) -> bool: return atom != "boss:1"
	_ow.start("MAP", Vector2i(20, 11), Vector2i.UP)
	_expect(_ow._lock_sprites.has(Vector2i(20, 10)) and _ow._lock_sprites[Vector2i(20, 10)].visible, "a shut barrier is on the road")
	await _tap(&"btn_up")
	_expect(_ow.tile == Vector2i(20, 11) and _events.any(func(e: Array) -> bool: return e[0] == "door_blocked" and e[1] == "boss:1"), "a shut barrier holds the player and says what it asks for")
	_ow.gate_check = func(_atom: String) -> bool: return true
	_ow.refresh_gates()
	_expect(not _ow._lock_sprites[Vector2i(20, 10)].visible, "an open barrier is not drawn")
	await _tap(&"btn_up")
	await _tap(&"btn_up")
	_expect(_ow.room.id == "MAP" and _ow.tile == Vector2i(20, 9) and not _ow.is_moving(), "an open barrier is floor: the player walks through it and stays on the map (%s)" % str(_ow.tile))
	# the breadcrumb: A on the sign jumps to Startsidan's square; the sign is solid
	_events.clear()
	_ow.start("H1", Vector2i(3, 2), Vector2i.UP)
	_expect(_ow.facing_object().get("kind") == "crumb" and _ow.facing_door().get("kind") == "crumb", "the sign is an object with a door row")
	await _tap(&"btn_up")
	_expect(_ow.room.id == "H1" and _ow.tile == Vector2i(3, 2), "a sign is solid")
	await _tap(&"btn_a")
	_expect(_ow.room.id == "MAP" and _ow.tile == Vector2i(20, 18) and _ow.facing == Vector2i.DOWN, "A on a breadcrumb sign jumps to its destination, on the tile, facing down (%s)" % str(_ow.tile))
	_expect(_count("interacted") == 0, "a breadcrumb is not told to the systems that listen to interacted")
	# a sign at a door: A tells interacted(sign_h1, sign)
	_ow.start("H1", Vector2i(6, 2), Vector2i.UP)
	await _tap(&"btn_a")
	_expect(_events.any(func(e: Array) -> bool: return e[0] == "interacted" and e[1] == "sign_h1" and e[2] == "sign"), "A on a sign emits interacted(sign_h1, sign)")
	_expect(_ow.room.id == "H1", "and stays in the room")


func _check_towns() -> void:
	await _new_world()
	_ow.start("MAP", Vector2i(17, 6), Vector2i.RIGHT)
	_expect(_ow.region == "S" and _events.filter(func(e: Array) -> bool: return e[0] == "region_changed").map(func(e: Array) -> Variant: return e[1]) == ["S"], "entering the map in a town says which one")
	for i in 4:  # (21,6): the road between the towns
		await _tap(&"btn_right")
	_expect(_ow.tile == Vector2i(21, 6) and _count("region_changed") == 1 and _ow.region == "S", "a road is in no town: the town stays")
	await _tap(&"btn_right")
	_expect(_ow.tile == Vector2i(22, 6) and _ow.region == "M" and _events.back()[0] == "region_changed" and _events.back()[1] == "M", "stepping into the next town says so")
	await _tap(&"btn_right")
	_expect(_count("region_changed") == 2, "a step within a town says nothing")
	# the cable tangles: visible, hidden zone logic as in a thread
	_ow.chance_mult = 1000.0
	_events.clear()
	_ow.start("MAP", Vector2i(10, 8), Vector2i.RIGHT)
	var steps := 0
	while _count("encounter_requested") == 0 and steps < 12:
		await _tap(&"btn_right")
		steps += 1
	var wild: Array = _events.filter(func(e: Array) -> bool: return e[0] == "encounter_requested").front() if _count("encounter_requested") > 0 else [null, {}]
	_expect(wild[1].get("kind") == "wild" and wild[1].get("zone_id") == "FIELD_A" and wild[1].get("area") == "S" and wild[1].get("room") == "MAP", "a step on the tangles requests a wild fight in zone FIELD_A of area S (%s)" % str(wild[1]))
	_expect(_ow.room.glyph(_ow.tile) == "Z", "and it comes on a Z tile")
	_ow.encounter_finished()
	_ow.chance_mult = 1.0
	var view: Node = _ow.get_node("World/View")
	_expect(view._zone != null and view._zone.get_width() == 32, "the room draws its zone tiles as the tangle sprite")
	_ow.start("H1")
	_expect(_ow.get_node("World/View")._zone == null, "a thread keeps its zones hidden")


func _check_saves() -> void:
	await _new_world()
	_ow.start("MAP", Vector2i(20, 11), Vector2i.LEFT)
	var snap: Dictionary = _ow.snapshot()
	_ow.start("H1")
	_ow.restore(snap)
	_expect(_ow.room.id == "MAP" and _ow.tile == Vector2i(20, 11) and _ow.facing == Vector2i.LEFT and _ow.camera == Vector2i(176, 96), "a save on the map puts the player back on their tile, with the camera")
	# a save from before a room moved lands on the new room's start
	_ow.restore({"room": "OLD", "col": 5, "row": 5, "facing": [0, 1], "collected": []})
	_expect(_ow.room.id == "MAP" and _ow.tile == Vector2i(20, 19), "a save that names a room that moved loads on the new room's P tile (%s %s)" % [_ow.room.id, str(_ow.tile)])
	_ow.start("H1")
	_ow.start("OLD", Vector2i(2, 2))
	_expect(_ow.room.id == "MAP" and _ow.tile == Vector2i(20, 19), "start() of a room that moved ignores the old room's tile")
	_expect(RoomData.load_moves().get("S2", "") == "MAP", "the game's room_moves.csv sends S2 to MAP")


func _check_hud() -> void:
	await _new_world()
	var hud: Control = (load("res://scripts/ui/hud.gd") as GDScript).new()
	root.add_child(hud)
	await process_frame
	hud.attach(_ow)
	_ow.start("MAP", Vector2i(3, 3), Vector2i.DOWN)
	_expect(hud._band.position.y == hud.ROOM_TOP, "the band is on the top of a map")
	var big := RoomData.new()
	big.cols = 40
	big.rows = 22
	big.grid = PackedStringArray([".".repeat(40)])
	hud.place_for(big)
	_expect(hud._band.position.y == hud.ROOM_TOP, "a room that scrolls always has the band on top, whatever its top row holds")
	var thread := RoomData.new()
	thread.grid = PackedStringArray([".".repeat(20)])
	hud.place_for(thread)
	_expect(hud._band.position.y == hud.ROOM_TOP + hud.ROOM_HEIGHT - hud.BAND_SIZE.y, "a thread with a door in its top row keeps the band at the bottom")
	hud.place_for(_ow.room)
	# the town's name waits on the status bar, like a town in a game of tall grass
	_ow.start("MAP", Vector2i(3, 3), Vector2i.DOWN)
	hud._update_status(0.0)
	_expect(hud._entry_lines == PackedStringArray([Loc.text("thread_area_startsidan")]) and hud._status.visible, "entering the map names the town on the status bar (%s)" % str(hud._entry_lines))
	_ow.start("MAP", Vector2i(21, 6), Vector2i.RIGHT)
	hud._entry_left = 0.0
	await _tap(&"btn_right")
	hud._update_status(0.0)
	_expect(hud._entry_lines == PackedStringArray([Loc.text("thread_area_marknad")]) and hud._entry_left > 0.0, "walking into the next town names it (%s)" % str(hud._entry_lines))
	# a thread still names its section and its title
	_ow.start("H1")
	_expect(hud._entry_lines.size() == 1 or hud._entry_lines.size() == 2, "a room with no town keeps the thread's banner")
	# the name of a door is placed on the screen, not in the room
	_ow.start("MAP", Vector2i(20, 11), Vector2i.UP)
	var faced: Dictionary = hud._faced_name()
	_expect(not faced.is_empty() and is_equal_approx(faced.x, 152.0), "the name of the door ahead is over its screen column, not its room column (%s)" % str(faced))
	_ow.start("MAP", Vector2i(9, 6), Vector2i.UP)
	faced = hud._faced_name()
	_expect(is_equal_approx(faced.x, 152.0), "a building's door on a map keeps its own column (%s)" % str(faced))
	hud.queue_free()


# ---- part 4: the real data ----

func _check_real_data() -> void:
	var rooms := RoomData.load_all()
	var maps: Array[RoomData] = []
	for id in rooms:
		if rooms[id].scrolls():
			maps.append(rooms[id])
	_expect(not maps.is_empty(), "data/ has a room bigger than the screen: the map")
	for room in maps:
		_real_room(room, rooms)
	# every door row anywhere
	for id in rooms:
		for t in rooms[id].doors:
			var door: Dictionary = rooms[id].doors[t]
			var where := "%s %s" % [id, t]
			_expect(WAYS.has(door.way), "%s: the way of a door is blank, n, s, e, w or here (%s)" % [where, door.way])
			if door.kind in PARTNER_KINDS + ["crumb"] and rooms.has(door.to) and (rooms[door.to].scrolls() or rooms[id].scrolls()):
				var arrival := (rooms[door.to] as RoomData).arrival(door.to_tile, door.way)
				_expect(STAND.contains(rooms[door.to].glyph(arrival.tile)), "%s: the arrival tile %s in %s is open floor" % [where, arrival.tile, door.to])
	for old in RoomData.load_moves():
		_expect(rooms.has(RoomData.load_moves()[old]), "room_moves.csv: %s moved to a room that exists" % old)
	# a player can never be under the HUD band or the status bar
	for room in maps:
		for y in room.rows:
			for x in room.cols:
				if STAND.contains(room.glyph(Vector2i(x, y))):
					var cam := RoomData.camera_for(room.pixel_size(), Vector2i(x, y) * RoomData.TILE)
					var row := y - floori(cam.y / float(RoomData.TILE))
					if row < 1 or row > RoomData.ROWS - 2:
						_expect(false, "%s %s: the player would stand on screen row %d, under the band or the status bar" % [room.id, Vector2i(x, y), row])


func _real_room(room: RoomData, rooms: Dictionary[String, RoomData]) -> void:
	var id := room.id
	for row in room.grid:
		_expect(row.length() == room.cols, "%s: every row is %d wide (%d)" % [id, room.cols, row.length()])
		for ch in row:
			_expect(LEGAL.contains(ch), "%s: legal glyphs only (%s)" % [id, ch])
	_expect(room.start != RoomData.NO_TILE, "%s has a P start tile" % id)
	# the outer ring is solid, so the camera never puts the player under the band: # or a door that takes the player away
	for y in room.rows:
		for x in room.cols:
			if x in [0, room.cols - 1] or y in [0, room.rows - 1]:
				var glyph := room.glyph(Vector2i(x, y))
				var kind: String = room.doors.get(Vector2i(x, y), {}).get("kind", "")
				_expect(glyph == "#" or (glyph in ["D", "B"] and kind not in ["barrier", ""]), "%s %s: the outer ring is wall (%s)" % [id, Vector2i(x, y), glyph])
	# doors: one row on every D, a destination for every kind but the barrier
	for t in room.tiles_of("D"):
		_expect(room.doors.has(t), "%s %s: every D tile has a doors.csv row" % [id, t])
	for t in room.doors:
		var door: Dictionary = room.doors[t]
		var where := "%s %s" % [id, t]
		_expect(door.kind in DOOR_KINDS, "%s: the kind %s is known" % [where, door.kind])
		_expect(Loc.has(door.label) and (door.place == "" or Loc.has(door.place)), "%s: the label (%s) and the place (%s) are text keys" % [where, door.label, door.place])
		var label := RoomData.door_label(door)
		_expect(not label.is_empty() and label.length() <= 36 and not label.contains("{"), "%s: the label reads in one line of 36 or less (%s)" % [where, label])
		match door.kind:
			"barrier":
				_expect(room.glyph(t) == "D" and door.gate != "" and door.to == "", "%s: a barrier is a D tile with a gate and no destination" % where)
			"crumb":
				_expect(room.glyph(t) == "A" and room.objects.has(t) and room.objects[t].kind == "crumb", "%s: a crumb's door row is on its sign, an A tile with a crumb object" % where)
			"boss":
				_expect(room.glyph(t) == "B", "%s: a boss link is a B tile" % where)
			_:
				_expect(room.glyph(t) == "D", "%s: a %s is a D tile" % [where, door.kind])
		if door.kind == "house" and door.gate == RoomData.GATE_LOCKED:  # the front of a locked house goes nowhere
			_expect(door.to == "", "%s: a locked front has no destination" % where)
		elif door.kind in PARTNER_KINDS:
			var back: RoomData = rooms.get(door.to)
			_expect(back != null and back.doors.has(door.to_tile), "%s: the partner of a door exists" % where)
			if back != null and back.doors.has(door.to_tile):
				_expect(back.doors[door.to_tile].to == id and back.doors[door.to_tile].to_tile == t, "%s: the partner points back" % where)
	for t in room.objects:
		var object: Dictionary = room.objects[t]
		if object.kind == "sign":
			_expect(Loc.has("thread_" + String(object.id)), "%s %s: a sign has its text (thread_%s)" % [id, t, object.id])
		if object.kind in ["crumb", "sign"]:
			_expect(room.glyph(t) == "A", "%s %s: a %s is an A tile" % [id, t, object.kind])
	# towns
	for region in room.regions:
		_expect(RoomData.AREA_KEYS.has(region.area) and Rect2i(0, 0, room.cols, room.rows).encloses(region.rect), "%s: the town %s is in the map" % [id, region.area])
	_expect(not room.regions.is_empty(), "%s has towns (map_regions.csv)" % id)
	# every tile of the map can be reached from the start and the doors without a hazard, a barrier counting as open
	var seen: Dictionary[Vector2i, bool] = {}
	var queue: Array[Vector2i] = [room.start]
	for r in rooms.values():
		for t in r.doors:
			var door: Dictionary = r.doors[t]
			if door.to == id and door.kind in PARTNER_KINDS + ["crumb"]:
				queue.append(room.arrival(door.to_tile, door.way).tile)
	while not queue.is_empty():
		var t: Vector2i = queue.pop_back()
		if seen.has(t) or not (STAND.contains(room.glyph(t)) or room.doors.get(t, {}).get("kind", "") == "barrier"):
			continue
		seen[t] = true
		for d in DIRS:
			queue.append(t + d)
	for y in room.rows:
		for x in room.cols:
			var t := Vector2i(x, y)
			if STAND.contains(room.glyph(t)) and not seen.has(t):
				_expect(false, "%s %s: tile is not reachable" % [id, t])
	for t in room.objects:
		_expect(DIRS.any(func(d: Vector2i) -> bool: return seen.has(t + d)), "%s %s: object can be reached" % [id, t])
	# the map's zone has wild fights
	if not room.tiles_of("Z").is_empty():
		_expect(room.zone_scale > 0.0 and not room.safe and room.zone != "", "%s has Z tiles, so it is not safe, has a zone and a zone scale" % id)


# ---- helpers (as check_s2) ----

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


## One tap: the action is down for exactly one Overworld._process, then the started step finishes.
func _tap(action: StringName) -> void:
	await _hold(action, 1)
	await _settle()


func _settle() -> void:
	var until := _clock.seconds + 2.0
	while _ow.is_moving() and _clock.seconds < until:
		await process_frame
