# res://tools/check_ride.gd
extends SceneTree
## Headless check of V8, the Turbostolen (docs/GDD-tech.md section 31). Run: godot --headless --fixed-fps 60 --path . --script res://tools/check_ride.gd
## (`-- data`, `rules`, `bag`, `gift`, `cuts` or `art` runs one part). `data`: the constant, the item and the texts, the audio route, the asset rows, and
## that no listing, seller, pickup or drop names the chair. `rules`: on the real Overworld `riding()` is the chair switched on, on the map, with no
## chase (a thread, a house and a Moderator are on foot), a ridden step takes OW_RIDE_SPEED and a walked one OW_SPEED, the sprite set follows, and a
## cut stays shut until both its atoms are met. `bag`: the key row of the bag tags a switched-on chair "Utrustad", A flips it, the flag is saved.
## `gift`: boss 2's first clear hands the chair over once (and a save made after that boss without it gets it when it is loaded), and the PM from
## Stammisen comes after an encounter and never in the middle of one. `cuts`: the rules of tools/ride_cuts.py held on the real data: a cut is a gap of
## at most 3 tiles between two roads that are joined already, saves at least 8 tiles, costs no zone tile on the shortest way across and lies in no
## house, and has a sign at each end. `art`: the nine frames and the bag icon. Each part ends with a mark, and a part that stops early fails the run.
## Prints "CHECK PASS" (exit 0), or every failure (exit 1). Warnings are expected in the output. The check uses its own save file and never touches
## the player's. A `--script` run compiles before the autoloads exist, so everything that uses one is met at run time (`load`, `get_node`).

const PARTS: Array[String] = ["data", "rules", "bag", "gift", "cuts", "art"]
const SAVE_PATH := "user://check_ride.json"
const KEY := "key_turbostol"
const ITEM_FLAG := "item_key_turbostol"
const ON_FLAG := "ride_on"
const DIRS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const FRAMES := {"idle_d": 1, "idle_u": 1, "idle_r": 1, "roll_d": 2, "roll_u": 2, "roll_r": 2}
const MIN_SAVED := 8
const MAX_THICK := 3
const DT := 1.0 / 60.0
const TEXTS: Array[String] = [
	"item_key_turbostol_name", "item_key_turbostol_desc", "item_effect_ride_on", "thread_locked_need_item", "thread_sign_ride_cut", "ride_gift_title",
	"ride_gift_1", "ride_gift_2", "ui_inv_equipped", "boss_troll_reply_title", "boss_troll_reply_b1", "boss_troll_reply_b2", "boss_troll_reply_b3",
]


class Clock extends Node:
	var seconds := 0.0

	func _process(delta: float) -> void:
		seconds += delta


var _failures: PackedStringArray = []
var _marks: Array[String] = []
var _checks := 0
var _clock := Clock.new()
var _game: Node
var _profile: Node
var _save: Node
var _dialogue: Node
var _encounters: Node
var _art: GDScript
var _items: GDScript
var _rooms: Dictionary = {}
var _ow: Node
var _main: Node
var _toggled: Array[bool] = []


func _initialize() -> void:
	root.add_child(_clock)
	await process_frame  # autoload _ready() has run after the first frame
	TranslationServer.set_locale("sv")
	_game = root.get_node("Game")
	_profile = root.get_node("Profile")
	_save = root.get_node("Save")
	_dialogue = root.get_node("Dialogue")
	_encounters = root.get_node("EncounterManager")
	root.get_node("Audio").persist = false
	_save.path = SAVE_PATH
	_art = load("res://scripts/modes/art.gd")
	_items = load("res://scripts/items.gd")
	_rooms = (load("res://scripts/modes/room_data.gd") as GDScript).load_all()
	_remove_saves()
	var wanted: Array[String] = PARTS.duplicate()
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		wanted = [args[0]]
	if "data" in wanted:
		_check_data()
		_marks.append("data")
	if "rules" in wanted:
		await _check_rules()
		_marks.append("rules")
	if "bag" in wanted:
		await _check_bag()
		_marks.append("bag")
	if "gift" in wanted:
		await _check_gift()
		_marks.append("gift")
	if "cuts" in wanted:
		_check_cuts()
		_marks.append("cuts")
	if "art" in wanted:
		_check_art()
		_marks.append("art")
	_remove_saves()
	if _marks != wanted:
		_failures.append("a part ended early (marks: %s)" % ", ".join(_marks))
	if _failures.is_empty():
		print("CHECK PASS (%d checks)" % _checks)
		quit(0)
	else:
		for f in _failures:
			printerr("RIDE CHECK FAIL: ", f)
		quit(1)


func _expect(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(what)


# ---- helpers ----

func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _until(done: Callable, timeout: float) -> bool:
	var end := _clock.seconds + timeout
	while _clock.seconds < end:
		if done.call():
			return true
		await process_frame
	return bool(done.call())


func _press(action: StringName) -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame


## One tap that the polling code sees: the action is down for exactly one frame.
func _tap(action: StringName) -> void:
	Input.action_press(action)
	await process_frame
	Input.action_release(action)
	await process_frame


## Presses A until the Dialogue has closed (a text types out, then waits for A) and says whether it did within `sec`.
func _close_dialogue(sec := 20.0) -> bool:
	var end := _clock.seconds + sec
	while _dialogue.active and _clock.seconds < end:
		await _press(&"btn_a")
	return not _dialogue.active


func _remove_saves() -> void:
	for path in [SAVE_PATH, SAVE_PATH + ".bad", SAVE_PATH + ".tmp"]:
		DirAccess.remove_absolute(path)


func _fresh_game() -> void:
	_profile.new_game()
	_save.new_game()
	_encounters.repel_steps = 0


## Every CSV under data/ with a row that names `needle`.
func _files_naming(needle: String) -> Array[String]:
	var out: Array[String] = []
	for file in DirAccess.get_files_at("res://data/"):
		if file.ends_with(".csv") and FileAccess.get_file_as_string("res://data/" + file).contains(needle):
			out.append(file)
	out.sort()
	return out


func _first_row(path: String, key: String, value: String) -> Dictionary:
	for row: Dictionary in CsvTable.rows(path):
		if String(row.get(key, "")) == value:
			return row
	return {}


# ---- part 1: data ----

func _check_data() -> void:
	var walk: float = _game.const_float("OW_SPEED")
	var ride: float = _game.const_float("OW_RIDE_SPEED")
	_expect(_game.constants.has("OW_RIDE_SPEED") and ride > walk and ride <= 2.0 * walk, "OW_RIDE_SPEED is faster than OW_SPEED and at most double (%s, %s)" % [ride, walk])
	_expect(is_equal_approx(16.0 / ride, 0.125), "a ridden tile takes 0.125 s, the pace the route model and the cuts count in")
	var item := _first_row("res://data/items.csv", "id", KEY)
	_expect(not item.is_empty() and item.type == "key" and item.rarity == "unique" and item.effect == "ride:on" and String(item.source).begins_with("gift:"), "key_turbostol is a unique key item that is a gift and switches the ride on (%s)" % str(item))
	_expect(int(item.get("fair_value_likes", "1")) == 0, "a gift has no fair value, so no price to sell it at")
	_expect(_items.is_key(KEY) and _items.type_of(KEY) == "key" and _items.effects(KEY).has("ride"), "Items reads it as a key item with a ride effect")
	_expect(_items.effect_lines(KEY, "bra_produkt") == [Loc.text("item_effect_ride_on")], "its card says what it does (%s)" % str(_items.effect_lines(KEY, "bra_produkt")))
	for key in TEXTS:
		_expect(Loc.has(key), "the string %s exists" % key)
	_expect(Loc.text("thread_locked_need_item", {"item": Loc.text("item_key_turbostol_name")}) == "Krävs: Turbostolen.", "the notice of a cut without the chair is 'Krävs: Turbostolen.'")
	_expect(_profile.gate_need("item:%s" % KEY) == "Krävs: Turbostolen.", "and Profile.gate_need gives it for the atom")
	# the chair is a gift: no listing, seller, pickup, drop or rank gate may hand it out or take it
	var naming := _files_naming(KEY)
	var allowed: Array[String] = ["assets.csv", "doors.csv", "items.csv", "unlock_steps.csv"]
	for file in naming:
		_expect(file in allowed, "%s names the chair, which only its item row, its asset row, the cuts' gates and the unlock steps may (%s)" % [file, ", ".join(naming)])
	for file in ["listings.csv", "sellers.csv", "pickups.csv", "encounters.csv"]:
		_expect(not (file in naming), "%s does not sell, hide or drop the chair" % file)
	var route := _first_row("res://data/audio_routes.csv", "key", "ride_on")
	var sfx := _first_row("res://data/audio_sfx.csv", "id", "ride_on")
	_expect(not route.is_empty() and not sfx.is_empty() and FileAccess.file_exists("res://assets/audio/sfx/ride_on.wav"), "the chair's switch-on has a route, a sound row and a WAV (%s, %s)" % [str(route), str(sfx)])
	for asset in ["swec_ride", "key_turbostol"]:
		_expect(not _first_row("res://data/assets.csv", "id", asset).is_empty(), "assets.csv lists %s" % asset)


# ---- part 2: the rules on the real Overworld ----

## The longest straight run of plain road on the map: {from, length}, found in the data so no tile of a map is named here.
func _road_run(map: RoomData, min_length: int) -> Dictionary:
	var best := {"from": Vector2i.ZERO, "length": 0}
	for y in map.rows:
		var run := 0
		for x in map.cols:
			if map.glyph(Vector2i(x, y)) == "R":
				run += 1
				if run > int(best.length):
					best = {"from": Vector2i(x - run + 1, y), "length": run}
			else:
				run = 0
	_expect(int(best.length) >= min_length, "the map has a straight road of %d tiles to time a ride on (%d)" % [min_length, int(best.length)])
	return best


func _player() -> Sprite2D:
	return _ow.get_node("World/Actors/Player")


## Holds `action` for `sec` game seconds of fixed steps and returns the tiles the player moved.
func _hold(action: StringName, sec: float) -> Vector2i:
	var from: Vector2i = _ow.tile
	Input.action_press(action)
	var t := 0.0
	while t < sec:
		_ow._process(DT)
		t += DT
	Input.action_release(action)
	_ow._process(DT)
	return _ow.tile - from


func _settle() -> void:
	var guard := 0
	while _ow.is_moving() and guard < 120:
		_ow._process(DT)
		guard += 1


func _check_rules() -> void:
	_profile.new_game()
	_ow = (load("res://scenes/modes/overworld.tscn") as PackedScene).instantiate()
	root.add_child(_ow)
	_ow.process_mode = Node.PROCESS_MODE_DISABLED  # the check steps it by hand, so a second of walking takes no frames
	await process_frame
	var on := [false]
	_ow.ride_check = func() -> bool: return on[0]
	var map: RoomData = _rooms["MAP"]
	var run := _road_run(map, 14)
	# where it rolls
	_ow.start("S1")
	on[0] = true
	_expect(not _ow.riding(), "the chair does not roll in a thread")
	var house := ""
	for id: String in _rooms:
		if (_rooms[id] as RoomData).house != "" and house == "":
			house = id
	_ow.start(house)
	_expect(house != "" and not _ow.riding(), "or in a house or on its stairs (%s)" % house)
	_ow.start("MAP", run.from, Vector2i.RIGHT)
	_expect(_ow.riding(), "but it does on the map when it is switched on")
	on[0] = false
	_expect(not _ow.riding(), "and not when it is switched off")
	on[0] = true
	_ow.chasing = true
	_expect(not _ow.riding(), "and not while the Moderator chases (his pace is tuned against 0.25 s a tile)")
	_ow.chasing = false
	# how fast
	on[0] = false
	_ow.start("MAP", run.from, Vector2i.RIGHT)
	Input.action_press(&"btn_right")
	_ow._process(DT)
	_expect(is_equal_approx(_ow._step_sec, 0.25), "on foot a step takes 0.25 s (%s)" % _ow._step_sec)
	Input.action_release(&"btn_right")
	_settle()
	_ow.start("MAP", run.from, Vector2i.RIGHT)
	var walked := _hold(&"btn_right", 1.0).x
	_settle()
	on[0] = true
	_ow.start("MAP", run.from, Vector2i.RIGHT)
	Input.action_press(&"btn_right")
	_ow._process(DT)
	_expect(is_equal_approx(_ow._step_sec, 0.125), "a ridden step takes 0.125 s (%s)" % _ow._step_sec)
	Input.action_release(&"btn_right")
	_settle()
	_ow.start("MAP", run.from, Vector2i.RIGHT)
	var rolled := _hold(&"btn_right", 1.0).x
	_settle()
	_expect(walked in [3, 4] and rolled in [7, 8] and rolled >= 2 * walked - 1, "a second of holding right is %d tiles on foot and %d on the chair (the same road, twice the tiles)" % [walked, rolled])
	# the pace of a step is the one it began with: switching off in mid-roll finishes that step at the ridden pace and the next one on foot
	_ow.start("MAP", run.from, Vector2i.RIGHT)
	Input.action_press(&"btn_right")
	_ow._process(DT)
	on[0] = false
	_expect(is_equal_approx(_ow._step_sec, 0.125), "a step in progress keeps the pace it began with")
	Input.action_release(&"btn_right")
	_settle()
	Input.action_press(&"btn_right")
	_ow._process(DT)
	_expect(is_equal_approx(_ow._step_sec, 0.25), "and the next one is on foot")
	Input.action_release(&"btn_right")
	_settle()
	# the sprite set follows the chair
	on[0] = true
	_ow.start("MAP", run.from, Vector2i.RIGHT)
	_ow._process(DT)
	_expect(_player().texture.resource_path.ends_with("spr_player_swec_ride_idle_r.png"), "standing on the chair shows its idle frame (%s)" % _player().texture.resource_path)
	Input.action_press(&"btn_right")
	_ow._process(DT)
	_expect(_player().texture.resource_path.ends_with("spr_player_swec_ride_roll_r.png") and _player().texture.get_height() == 24, "moving shows the roll strip, 24 px tall like the walk set")
	Input.action_release(&"btn_right")
	_settle()
	on[0] = false
	_ow._process(DT)
	_expect(_player().texture.resource_path.ends_with("spr_player_swec_ov_idle_r.png"), "switched off the walk set is back")
	# a cut stays shut until both its atoms are met, and then a step crosses it
	_ow.gate_check = _profile.gate_check
	var tried: Array = []
	for lane: Dictionary in _lanes(map):
		if lane.group in tried:
			continue
		tried.append(lane.group)
		var cells: Array = lane.cells
		for state in ["none", "boss", "item", "both"]:
			_profile.new_game()
			var gate: String = map.doors[cells[0]].gate
			for atom in gate.split("+", false):
				if (state == "boss" or state == "both") and atom.begins_with("boss:"):
					_profile.set_flag("boss_" + atom.get_slice(":", 1))
				if (state == "item" or state == "both") and atom.begins_with("item:"):
					_profile.set_flag("item_" + atom.get_slice(":", 1))
			_ow.refresh_gates()
			var dir: Vector2i = lane.dir
			_ow.start("MAP", lane.a, dir)
			_ow._process(DT)
			Input.action_press(_action_of(dir))
			_ow._process(DT)
			Input.action_release(_action_of(dir))
			_settle()
			var crossed: bool = _ow.tile != lane.a
			_expect(crossed == (state == "both"), "the cut at %s %s with %s met (gate %s)" % [str(cells[0]), "opens" if crossed else "stays shut", state, gate])
	_expect(tried.size() == 2, "both cuts were tried (%d)" % tried.size())
	_profile.new_game()
	_ow.queue_free()
	await process_frame


func _action_of(dir: Vector2i) -> StringName:
	return {Vector2i.RIGHT: &"btn_right", Vector2i.LEFT: &"btn_left", Vector2i.DOWN: &"btn_down", Vector2i.UP: &"btn_up"}[dir]


# ---- part 3: the bag ----

func _check_bag() -> void:
	_fresh_game()
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await _frames(3)
	var ow: Node = _main.get_node("ModeHost").get_child(0)
	var trade: Node = _main.get_node("Trade")
	var bag: Node = _main.get_node("Inventory")
	trade.ride_toggled.connect(func(on: bool) -> void: _toggled.append(on))
	_fresh_game()
	_profile.clear_boss(2)
	_expect(bag.has_item(KEY) and bag.keys.size() == 1 and bag.stacks.is_empty(), "the chair sits in the key list, outside the 12 stacks")
	ow.start("S1", Vector2i(10, 5), Vector2i.UP)
	await _frames(40)
	await _tap(&"btn_b")
	var screen: Node = trade.screen
	_expect(await _until(func() -> bool: return screen.is_open and screen._waiting and screen._armed, 6.0), "B opens the bag")
	var row := _chair_row(screen)
	_expect(row >= 0 and screen.rows[row].right == Loc.text("ui_inv_equipped"), "the key row of a chair that is on is tagged Utrustad (%s)" % str(screen.rows[row] if row >= 0 else {}))
	while screen.cursor != row:
		await _tap(&"btn_down")
	_expect(screen.card_text().contains(Loc.text("item_effect_ride_on")), "its card tells what it does (%s)" % screen.card_text().replace("\n", " / "))
	await _tap(&"btn_a")
	await _frames(3)
	row = _chair_row(screen)
	_expect(not _profile.has_flag(ON_FLAG) and _toggled == [false] and screen.rows[row].right == "", "A switches it off: no flag, no tag, the signal says off (%s)" % str(_toggled))
	_expect(_profile.has_flag(ITEM_FLAG) and bag.has_item(KEY), "and the chair itself is still held, so the cuts stay open")
	await _tap(&"btn_a")
	await _frames(3)
	row = _chair_row(screen)
	_expect(_profile.has_flag(ON_FLAG) and _toggled == [false, true] and screen.rows[row].right == Loc.text("ui_inv_equipped"), "A again switches it on (%s)" % str(_toggled))
	await _tap(&"btn_b")
	await _until(func() -> bool: return not screen.is_open, 2.0)
	# nothing sells it, takes it into a fight or loses it
	bag.add("con_kaffe", "bra_produkt", 2)
	_expect(not (bag.battle_stacks() as Array).any(func(stack: Dictionary) -> bool: return stack.item_id == KEY) and bag.battle_stacks().size() == 1, "a battle is handed the stacks and never the chair")
	var sell_rows: Array = trade._sell_rows()
	var key_rows: Array = sell_rows.filter(func(row: Dictionary) -> bool: return row.get("dim", false))
	_expect(key_rows.size() == 1 and trade._targets[sell_rows.size() - 1].kind == "key", "the sell spot lists it dimmed, as a key item with no bid")
	var session: Node = _main.get_node("Session")
	session._on_resolved({"kind": "wild", "zone_id": "S1"}, {}, {"hp": 1, "likes": 0, "points": 0, "outcome": "lose", "respawn": true, "items_gained": [], "items_lost": [{"item_id": "con_kaffe", "grade": "bra_produkt", "qty": 2}]})
	await _frames(5)
	_expect(bag.count(KEY) == 1 and _profile.has_flag(ITEM_FLAG) and _profile.has_flag(ON_FLAG) and bag.count("con_kaffe") == 0, "a defeat that costs the coffee leaves the chair, and its flags, alone")
	ow.start("S1", Vector2i(10, 5), Vector2i.UP)
	await _frames(40)
	# it is saved with the rest
	_save.write(true)
	_profile.new_game()
	_expect(not _profile.has_flag(ON_FLAG) and not _profile.has_flag(ITEM_FLAG), "a new game has neither flag")
	_expect(_save.load_game() and _profile.has_flag(ON_FLAG) and _profile.has_flag(ITEM_FLAG) and bag.has_item(KEY), "a loaded save has the chair, switched on, and the flag its gates read")
	_profile.in_game = true  # what Session.continue_game does after a load
	await _frames(40)
	await _tap(&"btn_b")
	_expect(await _until(func() -> bool: return screen.is_open and screen._waiting and screen._armed, 6.0), "the bag opens after the load")
	await _tap(&"btn_b")
	await _until(func() -> bool: return not screen.is_open, 2.0)
	_fresh_game()
	_main.queue_free()
	_main = null
	await process_frame


func _chair_row(screen: Node) -> int:
	for i in screen.rows.size():
		if screen.rows[i].label == Loc.text("item_key_turbostol_name"):
			return i
	return -1


# ---- part 4: the gift ----

func _check_gift() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await _frames(3)
	var bag: Node = _main.get_node("Inventory")
	var session: Node = _main.get_node("Session")
	_fresh_game()
	_profile.clear_boss(1)
	_expect(not bag.has_item(KEY) and not _profile.has_flag(ITEM_FLAG), "boss 1 hands over nothing")
	_profile.clear_boss(2)
	await _frames(3)
	_expect(bag.count(KEY) == 1 and _profile.has_flag(ITEM_FLAG) and _profile.has_flag(ON_FLAG), "boss 2's first clear puts the chair in the bag, with its flag, switched on")
	_expect(not _dialogue.active, "a clear that no encounter resolved (a debug key, the cheat) hands it over without a PM")
	_profile.flags.erase("boss_2")
	_profile.clear_boss(2)
	await _frames(2)
	_expect(bag.count(KEY) == 1, "a boss cleared twice hands over one chair")
	# an encounter's clear: the PM waits for the overworld, and comes once
	_fresh_game()
	_encounters.running = true
	_profile.clear_boss(2)
	_expect(bag.count(KEY) == 1 and session._ride_pm_due, "a clear inside an encounter hands it over and owes the PM")
	await _frames(5)
	_expect(not _dialogue.active, "the PM is not sent in the middle of the fight")
	_encounters.running = false
	session._on_resolved({"kind": "boss", "stage_id": "B2"}, {}, {"hp": _profile.hp, "likes": 0, "points": 0, "outcome": "clear", "respawn": false, "items_gained": [], "items_lost": []})
	var box: Node = _dialogue._box
	_expect(await _until(func() -> bool: return _dialogue.active, 3.0), "once the encounter is resolved the posts open")
	_expect(box.speaker_name == Loc.text("boss_troll_reply_title") and box.get_node("%Text").text == Loc.text("boss_troll_reply_b2"), "first Stortrollet's reply in the thread (%s: %s)" % [box.speaker_name, box.get_node("%Text").text])
	var end := _clock.seconds + 5.0
	while _dialogue.active and box.speaker_name == Loc.text("boss_troll_reply_title") and _clock.seconds < end:
		await _press(&"btn_a")
	_expect(_dialogue.active and box.speaker_name == Loc.text("ride_gift_title") and box.get_node("%Text").text == Loc.text("ride_gift_1"), "then the PM from Stammisen, right after it (%s)" % box.speaker_name)
	_expect(not session._ride_pm_due and session._troll_reply_due == 0, "and neither is owed twice")
	_expect(await _close_dialogue(), "and A closes it")
	# bosses 1 and 3: Stortrollet's reply alone, and only for a clear that an encounter resolved
	for boss in [1, 3]:
		_fresh_game()
		_profile.clear_boss(boss)
		await _frames(3)
		_expect(not _dialogue.active and session._troll_reply_due == 0, "boss %d cleared with no encounter: no reply" % boss)
		_fresh_game()
		_encounters.running = true
		_profile.clear_boss(boss)
		_expect(session._troll_reply_due == boss, "boss %d cleared inside an encounter: his reply is owed" % boss)
		_encounters.running = false
		session._on_resolved({"kind": "boss", "stage_id": "B%d" % boss}, {}, {"hp": _profile.hp, "likes": 0, "points": 0, "outcome": "clear", "respawn": false, "items_gained": [], "items_lost": []})
		_expect(await _until(func() -> bool: return _dialogue.active, 3.0) and box.speaker_name == Loc.text("boss_troll_reply_title") and box.get_node("%Text").text == Loc.text("boss_troll_reply_b%d" % boss), "and it opens once the overworld is free (%s)" % box.get_node("%Text").text)
		_expect(await _close_dialogue(), "and A closes it, with no PM after it")
	# a save made after boss 2 and before the chair existed gets it when it is loaded
	_fresh_game()
	_profile.set_flag("boss_2")
	_expect(not bag.has_item(KEY), "an old save with boss 2 down has no chair")
	_save.write(true)
	_expect(session.continue_game(), "it loads")
	_expect(bag.count(KEY) == 1 and _profile.has_flag(ITEM_FLAG) and _profile.has_flag(ON_FLAG), "and the chair is handed over on the load")
	_expect(await _until(func() -> bool: return _dialogue.active, 3.0), "with the PM")
	await _close_dialogue()
	_fresh_game()
	_main.queue_free()
	_main = null
	await process_frame


# ---- part 5: the cuts ----

## The cut cells of the map: barriers whose gate holds an item atom, grouped by touching.
func _cut_groups(map: RoomData) -> Array[Array]:
	var cells: Array[Vector2i] = []
	for t: Vector2i in map.doors:
		if map.doors[t].kind == "barrier" and String(map.doors[t].gate).contains("item:"):
			cells.append(t)
	var groups: Array[Array] = []
	var seen := {}
	for c in cells:
		if seen.has(c):
			continue
		var group: Array = []
		var queue: Array[Vector2i] = [c]
		seen[c] = true
		while not queue.is_empty():
			var at: Vector2i = queue.pop_back()
			group.append(at)
			for d in DIRS:
				if at + d in cells and not seen.has(at + d):
					seen[at + d] = true
					queue.append(at + d)
		groups.append(group)
	return groups


## A tile a step can end on once every barrier but the closed cut cells is open.
func _walkable(map: RoomData, t: Vector2i, closed: Array) -> bool:
	if t in closed:
		return false
	var g := map.glyph(t)
	return g in ".RPIZ" or (g == "D" and map.doors.get(t, {}).get("kind", "") == "barrier")


## Every straight lane across a cut, going right or down: {a, b, dir, cells} with `a` and `b` the walkable tiles at its two ends.
func _lanes(map: RoomData) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for group in _cut_groups(map):
		for dir in [Vector2i.RIGHT, Vector2i.DOWN]:
			for c: Vector2i in group:
				if (c - dir) in group or not _walkable(map, c - dir, group):
					continue
				var cells: Array = []
				var at := c
				while at in group:
					cells.append(at)
					at += dir
				if _walkable(map, at, group):
					out.append({"a": c - dir, "b": at, "dir": dir, "cells": cells, "group": group})
	return out


## Path length and zone tiles on the way (the fewest among the shortest) from `src` to every tile, with `closed` cells shut.
func _distances(map: RoomData, src: Vector2i, closed: Array, zone_cost: Dictionary) -> Dictionary:
	var dist := {src: [0, 0]}
	var queue: Array[Vector2i] = [src]
	var head := 0
	while head < queue.size():
		var at: Vector2i = queue[head]
		head += 1
		var here: Array = dist[at]
		for d in DIRS:
			var to: Vector2i = at + d
			if not _walkable(map, to, closed):
				continue
			if not zone_cost.has(to):
				zone_cost[to] = 0 if map.zone_at(to).is_empty() else 1
			var length: int = here[0] + 1
			var zones: int = here[1] + int(zone_cost[to])
			if not dist.has(to):
				dist[to] = [length, zones]
				queue.append(to)
			elif dist[to][0] == length and zones < dist[to][1]:
				dist[to][1] = zones
	return dist


func _check_cuts() -> void:
	var map: RoomData = _rooms["MAP"]
	var groups := _cut_groups(map)
	_expect(groups.size() == 2, "the map has two cuts (%d)" % groups.size())
	var lanes := _lanes(map)
	var zone_cost := {}
	var fronts: Array[Rect2i] = []
	for house: Dictionary in map.houses.values():
		fronts.append((load("res://scripts/modes/room_data.gd") as GDScript).front_rect(house))
	for group in groups:
		var name := "the cut at %s" % str(group[0])
		var gate: String = map.doors[group[0]].gate
		var atoms := gate.split("+", false)
		_expect(atoms.size() == 2 and atoms[0].begins_with("boss:") and atoms[1] == "item:%s" % KEY, "%s is gated by the road's boss and the chair (%s)" % [name, gate])
		for c: Vector2i in group:
			_expect(map.doors[c].gate == gate, "%s: every tile has the same gate" % name)
			for rect in fronts:
				_expect(not rect.has_point(c), "%s: tile %s is in no house" % [name, str(c)])
		var best := {}
		for lane: Dictionary in lanes:
			if lane.group != group:
				continue
			var before := _distances(map, lane.a, group, zone_cost)
			if not before.has(lane.b):
				continue
			var after := _distances(map, lane.a, [], zone_cost)
			var saved: int = before[lane.b][0] - after[lane.b][0]
			if best.is_empty() or saved > int(best.saved):
				best = {"saved": saved, "zones_before": before[lane.b][1], "zones_after": after[lane.b][1], "thick": lane.cells.size()}
		_expect(not best.is_empty(), "%s joins two roads that are joined already" % name)
		if best.is_empty():
			continue
		_expect(int(best.thick) <= MAX_THICK, "%s is at most %d tiles thick (%d)" % [name, MAX_THICK, int(best.thick)])
		_expect(int(best.saved) >= MIN_SAVED, "%s saves at least %d tiles (%d)" % [name, MIN_SAVED, int(best.saved)])
		_expect(int(best.zones_after) >= int(best.zones_before), "%s skips no fight: %d zone tiles on the shortest way across before, %d after" % [name, int(best.zones_before), int(best.zones_after)])
		var signs := 0
		for t: Vector2i in map.objects:
			var o: Dictionary = map.objects[t]
			if o.kind == "sign" and o.id == "sign_ride_cut":
				for c: Vector2i in group:
					if maxi(absi(t.x - c.x), absi(t.y - c.y)) <= 1:
						signs += 1
						break
		_expect(signs >= 2, "%s has a sign at each end (%d)" % [name, signs])
	for t: Vector2i in map.objects:
		var o: Dictionary = map.objects[t]
		if o.id == "sign_ride_cut":
			var near := false
			for group in groups:
				for c: Vector2i in group:
					near = near or maxi(absi(t.x - c.x), absi(t.y - c.y)) <= 1
			_expect(near and _walkable_neighbour(map, t), "the sign at %s stands beside a cut and can be read from the road" % str(t))
	_expect(Loc.has("thread_sign_ride_cut") and Loc.text("thread_sign_ride_cut").contains("hjul"), "a sign says the shortcut is for wheels")


func _walkable_neighbour(map: RoomData, t: Vector2i) -> bool:
	for d in DIRS:
		if _walkable(map, t + d, []) and not map.objects.has(t + d):
			return true
	return false


# ---- part 6: the art ----

func _check_art() -> void:
	for anim: String in FRAMES:
		var path := "res://assets/characters/spr_player_swec_ride_%s.png" % anim
		var texture := load(path) as Texture2D
		_expect(texture != null, "%s loads" % path)
		if texture == null:
			continue
		var n: int = FRAMES[anim]
		_expect(texture.get_width() == 16 * n and texture.get_height() == 24, "%s is %d frames of 16x24 (%dx%d)" % [anim, n, texture.get_width(), texture.get_height()])
		var image := texture.get_image()
		var colours := {}
		for frame in n:
			var feet := 0
			for y in 24:
				for x in 16:
					var c := image.get_pixel(frame * 16 + x, y)
					if c.a > 0.0:
						colours[c.to_html(false)] = true
						_expect(c.a == 1.0, "%s: no half-transparent pixel at %d,%d" % [anim, x, y])
						if y == 23:
							feet += 1
			_expect(feet >= 3, "%s frame %d has its casters on the bottom row (%d px)" % [anim, frame, feet])
		_expect(colours.size() <= 7, "%s holds at most 7 colours, ink counted (%d)" % [anim, colours.size()])
	var walk := (load("res://assets/characters/spr_player_swec_ov_idle_d.png") as Texture2D).get_image()
	var ride := (load("res://assets/characters/spr_player_swec_ride_idle_d.png") as Texture2D).get_image()
	var same := 0
	for y in range(0, 10):  # the head is the Swec's own: the top ten rows of the front frame match the walk set's idle frame
		for x in 16:
			same += 1 if walk.get_pixel(x, y) == ride.get_pixel(x, y) else 0
	_expect(same == 160, "the rider's head is the Swec's own (%d of 160 pixels match)" % same)
	var icon := load("res://assets/items/spr_item_key_turbostol_icon.png") as Texture2D
	_expect(icon != null and icon.get_width() == 16 and icon.get_height() == 16, "the bag icon is 16x16")
	_expect(_art.player_ride("roll_r").get_width() == 32, "Art.player_ride reads the roll strip")
