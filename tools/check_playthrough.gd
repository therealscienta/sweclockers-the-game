# res://tools/check_playthrough.gd
extends SceneTree
## Headless playthrough check (M6, the balance pass): a bot plays the game from the title to the ending on the real thing, so the
## numbers of the balance pass are proven end to end and not only by the model of `tools/balance_sim.gd`. Since 1.4.0 it plays on through
## the hack act (docs/STORY.md section 5): the Moderator behind the sofa, Grindvakten's monitor, the CAPTCHA at S5, the fake moderators
## the walk meets, boss 5 and the finale to its question.
##
## Run: godot --headless --fixed-fps 60 --path . --script res://tools/check_playthrough.gd [-- --seed=N --policy=attack|careful --set=NAME=V,NAME=V]
## The seed (default SEED) is the dice of the walk, the fights (their flavour dice too) and the market, so a seed plays the same
## game every time; the policy is how the bot fights (tools/fight_policy.gd); `--set` replaces constants of data/constants.csv for the
## run (a what-if: `--set=NEWS_LIKES_BASE=0,HELP_LIKES_BASE=0` leaves the bot short of Likes for the GPU, so that it grinds).
## Since the boss battles (V12 to V14) the Attack-only policy does not finish the game: it stops at boss 3 (and boss 4 cannot be won by
## hitting, docs/GDD-bosses.md), so `--policy=attack` fails on purpose at "B3 is cleared"; the Attack-only career is `balance_sim.gd`'s.
##
## What is real: the title (Nytt spel with the keys), the overworld (the bot walks every step on shortest paths over the real rooms
## and doors, through the gates that the Profile answers for), the encounters (the overworld's roller rolls them on the zone tiles
## it steps on and the EncounterManager runs them), the battle scene (the policy of tools/fight_policy.gd picks the menu rows),
## the news comments, help posts and the Dagens fynd board (the dialogues and lists, with the keys), the four boss stages (the
## look-ahead bot of tools/stage_bot.gd plays them from the door to the exit, invincible as check_s7 plays them), the rewards, the
## Profile, the gates and the ending. Not real: a battle runs `fast` (no typing), a shop purchase is `Market.buy` and the bag's
## equip (the screens of the shops are check_s9's), and the stage bot ignores enemies, which is why it plays invincible.
##
## The route is tools/route_model.py's typical run (ROUTE below). A player who is short of Likes for the Toppklass GPU fights wild
## encounters in the nearest zone until the Likes pay for it (a "grind"). The check fails when that takes more than GRIND_CAP fights,
## when the route needs more than MAX_FIGHTS fights, MAX_DEFEATS defeats or MAX_STEPS steps, when a gate stays shut, when a stage is
## not cleared, when the rank at the end is under MIN_RANK, or when the ending does not play to its question. It prints the Likes,
## Points and rank at every door, the table to read against the model's `--mode=compact` and `--mode=economy`.
##
## Autoloads are reached with get_node() and the scene scripts with load(): a `--script` run compiles its dependencies before the
## autoloads exist.

class Clock extends Node:
	var seconds := 0.0

	func _process(delta: float) -> void:
		seconds += delta


const SEED := 20261130
const DIRS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
const ACTIONS: Dictionary[Vector2i, StringName] = {Vector2i.UP: &"btn_up", Vector2i.DOWN: &"btn_down", Vector2i.LEFT: &"btn_left", Vector2i.RIGHT: &"btn_right"}
const MENU_KEYS: Dictionary[StringName, Key] = {&"btn_a": KEY_Z, &"btn_b": KEY_X, &"btn_up": KEY_UP, &"btn_down": KEY_DOWN}
## A pickup within this many steps of the path is fetched, as in tools/route_model.py.
const DETOUR := 13
const TONES: Array[String] = ["saklig", "syrlig", "snall"]
## The stage phases (stage.gd).
const PH_PLAY := 1
const PH_TALK := 3
const PH_ENDING := 4
const PH_DONE := 5
const WEAK_RUN := 0.9
const WEAK_JUMP := 0.93
## The limits that make it a check.
const WATCHDOG_SEC := 4000.0
const GRIND_CAP := 12
const MAX_FIGHTS := 45
const MAX_DEFEATS := 6
const MAX_STEPS := 4000
## The houses whose front doors the Moderator watches.
const DERAIL_HOUSES: Array[String] = ["O1", "O2"]
const MIN_RANK := 4
## Gear the player shops for, a staple of the shop of each speciality: Unet's chip, Inkomplett's PSU (it comes without its
## cable, so the Strömkabel is bought with it) and Eljätten's cooler.
const GEAR: Dictionary[String, String] = {"chip": "chip_quadcore", "psu": "psu_stabil", "cooler": "cool_orkan"}
const SHOP_OF: Dictionary[String, String] = {"chip": "unet", "psu": "inkomplett", "cooler": "eljatten"}
const CABLE := "key_kabel"
## The route: the places the bot goes to and what it does there. `near` walks to a tile beside an object, `area` into a room.
const ROUTE: Array[Dictionary] = [
	{"do": "near", "room": "S1", "id": "stammisen_s1"},
	{"do": "news", "room": "S1", "id": "news_s1"},
	{"do": "help", "room": "MAP", "id": "help_s2"},
	{"do": "area", "room": "M1", "label": "M"},
	{"do": "near", "room": "M1", "id": "annons_m1_1"},
	{"do": "near", "room": "M1", "id": "sell_m1"},
	{"do": "near", "room": "M1", "id": "annons_m1_2"},
	{"do": "near", "room": "M2", "id": "annons_m2_1"},
	{"do": "near", "room": "M2", "id": "annons_m2_2"},
	{"do": "area", "room": "F1", "label": "F"},
	{"do": "fynd", "room": "F1", "id": "fynd_f1"},
	{"do": "shop", "room": "F1", "id": "deal_unet", "buy": ["chip"]},
	{"do": "shop", "room": "F1", "id": "deal_inkomplett", "buy": ["psu"]},
	{"do": "area", "room": "D1", "label": "D"},
	{"do": "near", "room": "D1", "id": "stammisen_d1"},
	{"do": "news", "room": "D1", "id": "news_d1"},
	{"do": "help", "room": "D2", "id": "help_d2"},
	{"do": "stage", "room": "D3", "id": "B1"},
	{"do": "shop", "room": "F1", "id": "deal_eljatten", "buy": ["cooler"]},
	{"do": "shop", "room": "F1", "id": "deal_unet", "buy": ["chip"], "if_affordable": true},
	{"do": "shop", "room": "F1", "id": "deal_inkomplett", "buy": ["psu"], "if_affordable": true},
	{"do": "gpu", "room": "M1"},
	{"do": "gate", "room": "G2", "id": "grindvakten"},
	{"do": "area", "room": "G1", "label": "G"},
	{"do": "news", "room": "G1", "id": "news_g1"},
	{"do": "help", "room": "G2", "id": "help_g2"},
	{"do": "stage", "room": "G3", "id": "B2"},
	{"do": "shop", "room": "F1", "id": "deal_unet", "buy": ["chip"], "if_affordable": true},
	{"do": "shop", "room": "F1", "id": "deal_inkomplett", "buy": ["psu"], "if_affordable": true},
	{"do": "shop", "room": "F1", "id": "deal_eljatten", "buy": ["cooler"], "if_affordable": true},
	{"do": "area", "room": "K1", "label": "K"},
	{"do": "news", "room": "K1", "id": "news_k1"},
	{"do": "help", "room": "K2", "id": "help_k2"},
	{"do": "stage", "room": "K3", "id": "B3"},
	{"do": "shop", "room": "F1", "id": "deal_unet", "buy": ["chip"], "if_affordable": true},
	{"do": "shop", "room": "F1", "id": "deal_inkomplett", "buy": ["psu"], "if_affordable": true},
	{"do": "shop", "room": "F1", "id": "deal_eljatten", "buy": ["cooler"], "if_affordable": true},
	{"do": "area", "room": "O1", "label": "O"},
	{"do": "near", "room": "O1", "id": "stammisen_o1"},
	{"do": "news", "room": "O1", "id": "news_o1"},
	{"do": "help", "room": "O2", "id": "help_o2"},
	{"do": "stage", "room": "O3", "id": "B4"},
]

var _seed := SEED
var _save_path := ""
var _policy_kind := "careful"
var _failures: PackedStringArray = []
var _clock := Clock.new()
var _rng := RandomNumberGenerator.new()
var _game: Node
var _profile: Node
var _save: Node
var _dialogue: Node
var _em: Node
var _audio: Node
var _policy: RefCounted
var _bot_script: GDScript
var _box_script: GDScript
var _battle_script: GDScript
var _main: Node
var _ow: Node
var _menus: Node
var _inventory: Node
var _market: Node
var _community: Node
var _ending: Node
var _hack: Node
var _news: Dictionary = {}
var _help: Dictionary = {}
var _started: Array[StringName] = []
var _phases: Array[StringName] = []
var _resolved: Array[Array] = []
var _stats := {"zone_steps": 0, "steps": 0, "fights": 0, "wins": 0, "defeats": 0, "away": 0, "fled": 0, "grinds": 0, "rests": 0, "heals": 0, "toppklass": 0, "bought": 0, "chases": 0}
var _marks: Array[Dictionary] = []
var _parts: Dictionary[String, bool] = {}
var _seeded: Dictionary[int, bool] = {}
var _stages: Dictionary[String, Dictionary] = {}


func _initialize() -> void:
	root.add_child(_clock)
	await process_frame  # autoload _ready() has run after the first frame
	TranslationServer.set_locale("sv")
	_game = root.get_node("Game")
	_profile = root.get_node("Profile")
	_save = root.get_node("Save")
	_dialogue = root.get_node("Dialogue")
	_em = root.get_node("EncounterManager")
	_audio = root.get_node("Audio")
	_audio.persist = false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			_seed = int(arg.trim_prefix("--seed="))
		elif arg.begins_with("--policy="):
			_policy_kind = arg.trim_prefix("--policy=")
		elif arg.begins_with("--set="):
			_set_constants(arg.trim_prefix("--set="))
	_save_path = "user://check_playthrough_%d_%s.json" % [_seed, _policy_kind]  # one save for each run, so that runs side by side do not meet
	_save.path = _save_path
	_cleanup()
	_rng.seed = _seed
	seed(_seed)
	_policy = load("res://tools/fight_policy.gd").new()
	_policy.game = _game
	_bot_script = load("res://tools/stage_bot.gd")
	_box_script = load("res://scripts/ui/dialogue_box.gd")
	_battle_script = load("res://scripts/modes/battle.gd")
	_load_tables()
	await _check_title()
	if _parts.has("title"):
		await _check_career()
	if _parts.has("career"):
		await _check_ending()
	if _parts.has("ending"):
		await _check_act()
	_cleanup()
	for part in ["title", "career", "ending", "act"]:
		_expect(_parts.has(part), "the %s part ran to its end (a script error stops it early)" % part)
	if _failures.is_empty():
		print("PLAYTHROUGH CHECK PASS (seed %d, policy %s)" % [_seed, _policy_kind])
		_report()
		quit(0)
	else:
		_report()
		for f in _failures:
			printerr("PLAYTHROUGH CHECK FAIL: ", f)
		quit(1)


func _set_constants(pairs: String) -> void:
	for pair in pairs.split(","):
		var kv := pair.split("=", true, 1)
		if kv.size() == 2 and _game.constants.has(kv[0]):
			_game.constants[kv[0]] = kv[1]
		else:
			printerr("--set: unknown constant ", pair)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)
		printerr("  ! ", what)


func _load_tables() -> void:
	for row in CsvTable.rows("res://data/news.csv"):
		_news[String(row.id)] = row
	for row in CsvTable.rows("res://data/help.csv"):
		_help[String(row.id)] = row


# ---- part 1: the title ----

func _check_title() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("show_title", true)
	root.add_child(_main)
	current_scene = _main
	await _frames(3)
	_menus = _main.get_node("Menus")
	_ow = _main.get_node("ModeHost").get_child(0)
	_inventory = _main.get_node("Inventory")
	_market = _main.get_node("Market")
	_community = _main.get_node("Community")
	_ending = _main.get_node("Ending")
	_hack = _main.get_node("HackAct")
	_ending.screen.phase_changed.connect(func(phase: StringName) -> void: _phases.append(phase))
	_menus.started.connect(func(kind: StringName) -> void: _started.append(kind))
	_em.started.connect(_on_started)
	_em.resolved.connect(func(plan: Dictionary, result: Dictionary, rewards: Dictionary) -> void: _resolved.append([plan, result, rewards]))
	var title: Node = _menus.title
	_expect(title.is_open and not _profile.in_game and _ow.locked, "the game opens on the title with no game running")
	await _key(KEY_Z)  # past "tryck på en tangent"
	await _key(KEY_Z)  # Nytt spel, the first row
	_expect(await _until(func() -> bool: return _profile.in_game and _started == [&"new"], 6.0), "Nytt spel starts a game (%s)" % str(_started))
	_expect(_ow.room.id == "S1" and _profile.likes == _game.const_int("START_LIKES") and _profile.rank == 0 and _profile.points == 0, "in S1 with the starting Likes, rank 0 and no Points")
	_seed_dice()
	_parts["title"] = true


## The dice that decide the walk: the roller of the overworld, the manager's pick of an enemy, the market's draw.
func _seed_dice() -> void:
	_ow._roller.rng.seed = _seed
	_em.rng.seed = _seed + 1
	_market.rng.seed = _seed + 2


## Every encounter runs fast (no typing) with a seed of its own, taken from the bot's dice.
func _on_started(plan: Dictionary) -> void:
	plan["fast"] = true
	plan["seed"] = _rng.randi()


# ---- part 2: the career ----

func _check_career() -> void:
	_mark("start")
	for step in ROUTE:
		if _clock.seconds > WATCHDOG_SEC or not _failures.is_empty():
			break
		await _do(step)
	_expect(_clock.seconds <= WATCHDOG_SEC, "the career took less than %d game seconds (%.0f)" % [int(WATCHDOG_SEC), _clock.seconds])
	_expect(_profile.has_boss(1) and _profile.has_boss(2) and _profile.has_boss(3) and _profile.has_boss(4), "all four bosses have fallen")
	_expect(int(_stats.fights) <= MAX_FIGHTS, "the route took %d wild fights, at most %d" % [_stats.fights, MAX_FIGHTS])
	_expect(int(_stats.defeats) <= MAX_DEFEATS, "and %d defeats, at most %d" % [_stats.defeats, MAX_DEFEATS])
	_expect(int(_stats.steps) <= MAX_STEPS, "and %d steps, at most %d" % [_stats.steps, MAX_STEPS])
	_expect(int(_profile.rank) >= MIN_RANK, "the rank at the end is at least %d (%d, %d Points)" % [MIN_RANK, _profile.rank, _profile.points])
	_parts["career"] = true


func _do(step: Dictionary) -> void:
	match String(step.do):
		"near":
			await _go_beside(String(step.room), String(step.id))
		"area":
			if await _go_room(String(step.room)):
				await _arrive(String(step.label))
		"news":
			await _use_object(String(step.room), String(step.id), _flow_news.bind(String(step.id)))
		"help":
			await _use_object(String(step.room), String(step.id), _flow_help.bind(String(step.id)))
		"fynd":
			await _use_object(String(step.room), String(step.id), _flow_fynd)
		"shop":
			if step.get("if_affordable", false) and not _can_afford_any(step.buy):
				return
			if await _go_beside(String(step.room), String(step.id)):
				_shop(step.buy)
		"gpu":
			if await _go_room(String(step.room)):
				await _buy_gpu()
		"gate":
			await _use_object(String(step.room), String(step.id), _flow_gate)
		"stage":
			await _do_stage(String(step.room), String(step.id))


# ---- the walk ----

## A search over the rooms: from where the player stands to a state that `goal` accepts (Callable(room id, tile) -> bool). Returns
## the steps as [{dir, door}] where `door` is true for a step through a door, or null when there is no way.
func _search(goal: Callable) -> Variant:
	var start := _key_of(_ow.room.id, _ow.tile)
	var seen := {start: null}
	var queue: Array = [[_ow.room.id, _ow.tile]]
	var head := 0
	while head < queue.size():
		var here: Array = queue[head]
		head += 1
		var room_id: String = here[0]
		var tile: Vector2i = here[1]
		if goal.call(room_id, tile):
			var steps: Array = []
			var key := _key_of(room_id, tile)
			while seen[key] != null:
				steps.append(seen[key].step)
				key = seen[key].from
			steps.reverse()
			return steps
		if room_id.begins_with("boss:"):
			continue  # a boss link ends the search: the encounter starts there
		for dir in DIRS:
			var next := _neighbour(room_id, tile, dir)
			if next.is_empty():
				continue
			var key := _key_of(next.room, next.tile)
			if seen.has(key):
				continue
			seen[key] = {"from": _key_of(room_id, tile), "step": {"dir": dir, "door": next.door, "room": room_id, "tile": tile}}
			queue.append([next.room, next.tile])
	return null


func _key_of(room_id: String, tile: Vector2i) -> String:
	return "%s:%d,%d" % [room_id, tile.x, tile.y]


## Where a step in `dir` from a tile leads, as {room, tile, door}, or {} when something stands in the way. This is the overworld's
## `_try_step` and `_take_door`: a wall, an object or a shut gate stops it; a door takes the player to the arrival tile of the other
## room (a boss link is an end of the search, the encounter starts there; a crumb is not used, and a derail door only before the
## Moderator has warned the player: after that the way into O1 and O2 is `_enter_by_chase`).
func _neighbour(room_id: String, tile: Vector2i, dir: Vector2i, hazards := false) -> Dictionary:
	var room: Object = _ow.room_of(room_id)
	var to := tile + dir
	var glyph: String = room.glyph(to)
	if glyph == "#" or room.objects.has(to) or (glyph == "~" and not hazards):
		return {}
	if room.doors.has(to):
		var door: Dictionary = room.doors[to]
		if not _ow._gate_open(door.gate):
			return {}
		match String(door.kind):
			"barrier":
				return {"room": room_id, "tile": to, "door": false}
			"boss":
				return {"room": "boss:" + String(door.to), "tile": to, "door": true}
			"derail":
				if _profile.has_flag("mod_warned") and _profile.has_flag("mod_seen_" + String(door.to).to_lower()):  # the first visit to each house is free
					return {}
			"crumb":
				return {}
		var arrival: Dictionary = _ow.room_of(door.to).arrival(door.to_tile, door.way)
		return {"room": String(door.to), "tile": arrival.tile, "door": true}
	return {"room": room_id, "tile": to, "door": false}


## Distances from `from` over the tiles of one room (doors are not entered).
func _flood(room_id: String, from: Vector2i, hazards := false) -> Dictionary:
	var dist := {from: 0}
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var tile := queue[head]
		head += 1
		for dir in DIRS:
			var next := _neighbour(room_id, tile, dir, hazards)
			if next.is_empty() or next.door or next.room != room_id or dist.has(next.tile):
				continue
			dist[next.tile] = int(dist[tile]) + 1
			queue.append(next.tile)
	return dist


## The tiles beside an object (where the player can stand to use it).
func _beside(room_id: String, object_id: String) -> Array[Vector2i]:
	var room: Object = _ow.room_of(room_id)
	var out: Array[Vector2i] = []
	for at: Vector2i in room.objects:
		if room.objects[at].id != object_id:
			continue
		for dir in DIRS:
			var stand := at + dir
			if room.glyph(stand) != "#" and not room.objects.has(stand) and not room.doors.has(stand):
				out.append(stand)
	return out


func _object_tile(room_id: String, object_id: String) -> Vector2i:
	var room: Object = _ow.room_of(room_id)
	for at: Vector2i in room.objects:
		if room.objects[at].id == object_id:
			return at
	return Vector2i(-1, -1)


## Walks to a room: through the doors on the shortest way, fetching the pickups near the path on the way.
func _go_room(room_id: String) -> bool:
	return await _travel(room_id, [])


## Walks to a tile beside an object of a room.
func _go_beside(room_id: String, object_id: String) -> bool:
	var tiles := _beside(room_id, object_id)
	if tiles.is_empty():
		_expect(false, "%s has an open tile beside %s" % [room_id, object_id])
		return false
	return await _travel(room_id, tiles)


func _travel(room_id: String, tiles: Array[Vector2i]) -> bool:
	var guard := 0
	while guard < 60:
		guard += 1
		await _settle()
		if _ow.room.id == room_id and (tiles.is_empty() or tiles.has(_ow.tile)):
			return true
		if _ow.room.id == room_id:
			var target := _nearest(tiles)
			if target.x < 0:
				return false
			if not await _go_tile(target):
				continue
			continue
		var steps: Variant = _search(func(room: String, _tile: Vector2i) -> bool: return room == room_id)
		if steps == null and room_id in DERAIL_HOUSES and _profile.has_flag("mod_warned"):
			await _enter_by_chase(room_id)
			continue
		if steps == null:
			_expect(false, "there is a way to %s from %s %s (a gate is shut: rank %d, %d Points)" % [room_id, _ow.room.id, str(_ow.tile), _profile.rank, _profile.points])
			return false
		var door_step: Dictionary = {}
		for s: Dictionary in steps:
			if s.door:
				door_step = s
				break
		if door_step.is_empty():
			return false
		if _ow.tile != door_step.tile and not await _go_tile(door_step.tile, true):
			continue
		await _step(door_step.dir)
		if _ow.chasing:  # the Moderator stopped the player at a door he guards (Stortrollet's, the first time) and chases them
			await _escape_chase()
	_expect(false, "travel to %s ended (the guard) at %s %s" % [room_id, _ow.room.id, str(_ow.tile)])
	return false


## After the warning the front doors of O1 and O2 throw the player out of a house they have been in (docs/GDD-tech.md section 28). The way
## back into one of them is the chase: try the other's front door, let the Moderator move the post, and run for the door of the house wanted, which any door
## ends the chase at. The first such escape pays MOD_ESCAPE_POINTS.
func _enter_by_chase(target: String) -> void:
	var other: String = DERAIL_HOUSES[1] if target == DERAIL_HOUSES[0] else DERAIL_HOUSES[0]
	var map: Object = _ow.room_of("MAP")
	var front_of := func(house: String) -> Vector2i:
		for at: Vector2i in map.doors:
			if map.doors[at].kind == "derail" and map.doors[at].to == house:
				return at + Vector2i.DOWN
		return Vector2i(-1, -1)
	if not await _travel("MAP", [front_of.call(other)]):
		return
	await _step(Vector2i.UP)  # the Moderator moves the post and throws the player out, the chase begins
	_stats.chases += 1
	if not _ow.chasing:
		return  # not a chase after all (a refusal, or a catch in the box): the caller searches again
	var door: Vector2i = front_of.call(target)
	var guard := 0
	while _ow.chasing and _ow.room.id == "MAP" and guard < 40:
		guard += 1
		if _ow.tile == door:
			await _step(Vector2i.UP)
			break
		if not await _walk_in_room("MAP", door):
			break
	await _settle()


## The chase from the door of a house he guards: run for the nearest other front door of his town, which ends it, and let the caller search
## again from inside; the guarded door is open after it.
func _escape_chase() -> void:
	_stats.chases += 1
	var map: Object = _ow.room_of("MAP")
	var fronts: Array[Vector2i] = []
	for at: Vector2i in map.doors:
		if String(map.doors[at].kind) in ["house", "derail"] and map.region_at(at) == _ow.chase.area and at != _ow._mod_lock:
			fronts.append(at + Vector2i.DOWN)
	var door := _nearest(fronts)
	var guard := 0
	while _ow.chasing and _ow.room.id == "MAP" and guard < 40:
		guard += 1
		if _ow.tile == door:
			await _step(Vector2i.UP)
			break
		if not await _walk_in_room("MAP", door):
			break
	await _settle()
	_expect(not _ow.chasing and _ow.room.id != "MAP", "the bot got away from the Moderator into a house (%s %s)" % [_ow.room.id, str(_ow.tile)])


func _nearest(tiles: Array[Vector2i]) -> Vector2i:
	var dist := _flood(_ow.room.id, _ow.tile)
	var best := Vector2i(-1, -1)
	var best_cost := 1 << 30
	for tile in tiles:
		if dist.has(tile) and int(dist[tile]) < best_cost:
			best = tile
			best_cost = int(dist[tile])
	return best


## Walks to a tile of this room, fetching a pickup that is within DETOUR steps of the way when `fetch` is set.
func _go_tile(target: Vector2i, fetch := true) -> bool:
	var stops: Array[Vector2i] = []
	if fetch:
		var from := _flood(_ow.room.id, _ow.tile)
		var to := _flood(_ow.room.id, target)
		var direct: int = int(from.get(target, -1))
		for at: Vector2i in _ow.room.pickups:
			if _ow._collected.has(_ow.room.pickups[at].id) or not from.has(at) or not to.has(at) or direct < 0:
				continue
			if int(from[at]) + int(to[at]) - direct <= DETOUR:
				stops.append(at)
		stops.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return int(from[a]) < int(from[b]))
	stops.append(target)
	var room_id: String = _ow.room.id
	for stop in stops:
		if not await _walk_in_room(room_id, stop):
			return false
	return true


func _walk_in_room(room_id: String, stop: Vector2i) -> bool:
	var guard := 0
	while _ow.tile != stop and guard < 400:
		guard += 1
		if _ow.room.id != room_id:
			return false
		var way := _path_in_room(room_id, _ow.tile, stop)
		if way.is_empty():
			return false
		if not await _step(way[0] - _ow.tile):
			return false
		if _ow.room.id != room_id or _ow.tile != way[0]:
			return false  # an encounter, a defeat or a door interrupted the walk: the caller plans again
	return _ow.tile == stop


## The tiles after `from` on a shortest way to `to` in a room (hazard tiles only when there is no other way). `from` may be a
## door tile (a boss link the player stands on after a stage): the flood from `to` does not enter doors, so its first step is
## to the neighbour that the flood reached.
func _path_in_room(room_id: String, from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	for hazards in [false, true]:
		var dist := _flood(room_id, to, hazards)  # from the goal, so the way is read forwards from `from`
		var out: Array[Vector2i] = []
		var tile := from
		var guard := 0
		while tile != to and guard < 2000:
			guard += 1
			var best: Array[Vector2i] = []
			var best_cost: int = int(dist[tile]) if dist.has(tile) else 1 << 30
			for dir in DIRS:
				var next := _neighbour(room_id, tile, dir, hazards)
				if next.is_empty() or next.door or next.room != room_id or not dist.has(next.tile) or int(dist[next.tile]) >= best_cost + (1 if not best.is_empty() else 0):
					continue
				if int(dist[next.tile]) < best_cost:
					best.clear()
					best_cost = int(dist[next.tile])
				best.append(next.tile)
			if best.is_empty():
				break
			tile = best[_rng.randi_range(0, best.size() - 1)]  # a tie is broken by the dice, like the route model's
			out.append(tile)
		if tile == to:
			return out
	return []


## One step in `dir`: the key is tapped, the walk settles, an encounter that the step started is played out. False when the
## player did not move as asked.
func _step(dir: Vector2i) -> bool:
	var before: Vector2i = _ow.tile
	var room_before: String = _ow.room.id
	await _tap(ACTIONS[dir])
	await _settle()
	_stats.steps += 1
	if _ow.room.id == room_before and _ow.room.glyph(_ow.tile) == "Z":
		_stats.zone_steps += 1
	return _ow.tile != before or _ow.room.id != room_before


## Waits until the overworld is free: a step and a fade have ended, an encounter has been played, a dialogue is read.
func _settle() -> void:
	var guard := 0
	while guard < 4000:
		guard += 1
		if _ending.running:
			return  # the ending locks the overworld until its question is answered
		if _em.running:
			await _play_encounter()
		elif _dialogue.active:
			await _read_dialogue()
		elif _ow.is_moving() or _ow.locked:
			await process_frame
		else:
			await process_frame
			if not _em.running and not _dialogue.active and not _ow.is_moving() and not _ow.locked:
				return
	_expect(false, "the overworld came free again (moving %s, locked %s, encounter %s, dialogue %s)" % [str(_ow.is_moving()), str(_ow.locked), str(_em.running), str(_dialogue.active)])


## The player is short of Likes for the Toppklass GPU: wild fights on the nearest zone until the Likes pay for the card (GRIND_CAP at most).
func _grind_for_card() -> void:
	var fights0: int = _stats.fights
	while int(_profile.likes) < _card_price() and int(_stats.fights) - fights0 < GRIND_CAP:
		var spot := _find_zone()
		if spot.is_empty() or not await _travel(String(spot.room), [spot.tile]):
			break
		var before: int = _stats.fights
		var guard := 0
		while int(_stats.fights) == before and guard < 80:
			guard += 1
			var here: Vector2i = _ow.tile
			if _ow.room.id != spot.room or (here != spot.tile and here != spot.other):
				break  # a defeat sent the player away: the caller plans again
			if not await _step((spot.other if here == spot.tile else spot.tile) - here):
				break
	_stats.grinds += int(_stats.fights) - fights0


## The nearest zone tile that has another zone tile beside it (a pair to pace on), as {room, tile, other}, or {}.
func _find_zone() -> Dictionary:
	var found := {}
	var goal := func(room_id: String, tile: Vector2i) -> bool:
		if room_id.begins_with("boss:"):
			return false
		var room: Object = _ow.room_of(room_id)
		if room.glyph(tile) != "Z":
			return false
		for dir in DIRS:
			var other := tile + dir
			if room.glyph(other) == "Z" and not room.objects.has(other) and not room.doors.has(other):
				found.merge({"room": room_id, "tile": tile, "other": other}, true)
				return true
		return false
	return found if _search(goal) != null else {}


# ---- using what stands in a room ----

## Walks beside an object, faces it and presses A; `flow` then plays what opens (a Callable that returns when it is over).
func _use_object(room_id: String, object_id: String, flow: Callable) -> void:
	var guard := 0
	while guard < 6:
		guard += 1
		if not await _go_beside(room_id, object_id):
			return
		var at := _object_tile(room_id, object_id)
		await _tap(ACTIONS[at - _ow.tile])  # a blocked step only turns the player
		await _settle()
		if _ow.tile + _ow.facing != at:
			continue
		await _press(&"btn_a")
		await flow.call()
		await _settle()
		return
	_expect(false, "%s was used" % object_id)


## The Kaffemaskin of the room, when the player is hurt.
func _arrive(label: String) -> void:
	await _settle()
	if float(_profile.hp) < _policy.REST_UNDER * float(_profile.max_hp):
		for object_id in _object_ids("kaffe"):
			if _ow.room_of(_ow.room.id).objects.values().any(func(o: Dictionary) -> bool: return o.id == object_id):
				await _use_object(_ow.room.id, object_id, _flow_plain)
				_stats.rests += 1
				break
	_mark("door " + label)


func _object_ids(kind: String) -> Array[String]:
	var out: Array[String] = []
	for at: Vector2i in _ow.room.objects:
		if _ow.room.objects[at].kind == kind:
			out.append(String(_ow.room.objects[at].id))
	return out


# ---- the flows: dialogues and lists, with the keys ----

## Reads whatever the dialogue shows: A on a box, `picks` (a queue of option indexes) at a question (0 when it is out). Ends when
## the dialogue and every list are gone and the overworld is free again.
func _flow_plain(picks: Array = [], rows: Callable = Callable()) -> void:
	var queue := picks.duplicate()
	var box: Node = _dialogue._box
	var quiet := 0
	var until := _clock.seconds + 240.0
	while _clock.seconds < until:
		var screen := _open_screen()
		if _dialogue.active:
			quiet = 0
			match box.state:
				_box_script.State.TYPING:
					await _press(&"btn_a")
				_box_script.State.WAIT:
					await _press(&"btn_a")
				_box_script.State.CHOOSING:
					var pick: int = int(queue.pop_front()) if not queue.is_empty() else 0
					for i in pick:
						await _press(&"btn_down")
					await _press(&"btn_a")
				_:
					await process_frame
		elif screen != null and screen._waiting and screen._armed:
			quiet = 0
			var row: int = int(rows.call(screen)) if rows.is_valid() else -1
			if row < 0:
				await _tap_key(&"btn_b")
			else:
				await _cursor_to(screen, row)
				await _tap_key(&"btn_a")
		elif screen != null or _ow.locked or _em.running:
			await process_frame
		else:
			quiet += 1
			await process_frame
			if quiet > 20:
				return
	_expect(false, "a flow ended on its own (it was still showing after 240 s)")


## The list screen of the community flows or the shops that is open, or null.
func _open_screen() -> Node:
	for screen: Node in [_community.screen, _main.get_node("Trade").screen]:
		if screen.is_open:
			return screen
	return null


## Moves a list's cursor to a row with the arrow keys.
func _cursor_to(screen: Node, row: int) -> void:
	var guard := 0
	while screen.cursor != row and guard < 40:
		await _tap_key(&"btn_down" if screen.cursor < row else &"btn_up")
		guard += 1


## A news board: the tone that the article asks for (data/news.csv).
func _flow_news(board_id: String) -> void:
	var best := TONES.find(String(_news[board_id].best_tone))
	await _flow_plain([best])


## A help post: at the list the answer in the tone that the asker needs (data/help.csv), among the ones not tried yet.
func _flow_help(thread_id: String) -> void:
	var correct := String(_help[thread_id].correct_tone)
	var pick_row := func(screen: Node) -> int:
		var remaining: Array[String] = []
		for tone in TONES:
			if not _profile.has_flag(thread_id + "_tried_" + tone):
				remaining.append(tone)
		return remaining.find(correct)
	await _flow_plain([], pick_row)


## The Dagens fynd board: the bargain post of the cycle, and Ja at the question.
func _flow_fynd() -> void:
	var pick_row := func(screen: Node) -> int:
		var posts: Array = _market.daily_posts()
		for i in posts.size():
			if posts[i].state == "open" and posts[i].flag == "bargain":
				return i
		return posts.size()  # the last row leaves
	await _flow_plain([0], pick_row)


## Grindvakten: the question is answered Ja and the card is shown.
func _flow_gate() -> void:
	await _flow_plain([0])


# ---- shopping ----

## Buys the gear of `slots` that the Likes allow at a retailer's thread and puts it on, with the Strömkabel when the piece came
## without one. The Toppklass GPU's price is kept back once boss 1 is down and the card is not bought yet.
func _shop(slots: Array) -> void:
	for slot: String in slots:
		var listing := _gear_listing(slot)
		if listing.is_empty() or int(_profile.likes) < _price_with_cable(slot, listing) + _reserve():
			continue
		var bought: Dictionary = _market.buy(String(listing.id))
		if bool(bought.ok):
			_stats.bought += 1
			_equip(GEAR[slot])
			if bool(bought.nocable) and not _inventory.has_cable():
				var cable := _cheapest("inkomplett", CABLE)
				if not cable.is_empty() and bool(_market.buy(String(cable.id)).ok):
					_stats.bought += 1


## True when the Likes pay for a piece of gear on the list that the player does not wear yet (the price of the GPU kept back).
func _can_afford_any(slots: Array) -> bool:
	for slot: String in slots:
		var listing := _gear_listing(slot)
		if not listing.is_empty() and int(_profile.likes) >= _price_with_cable(slot, listing) + _reserve():
			return true
	return false


func _reserve() -> int:
	return _card_price() if _profile.has_boss(1) and not _inventory.has_item(_market.KEY_CARD) else 0


## The cheapest open post of the gear of a slot in the thread of the shop that sells it, when the slot is bare (the cooler waits
## for boss 1). Cheapest, so a fake sale beside the staple is never the one bought.
func _gear_listing(slot: String) -> Dictionary:
	var equipped: Dictionary = _inventory.equipment_ids()
	if String(equipped.get(slot, "")) != "" or (slot == "cooler" and not _profile.has_boss(1)):
		return {}
	return _cheapest(SHOP_OF[slot], GEAR[slot])


func _cheapest(retailer: String, item_id: String) -> Dictionary:
	var best: Dictionary = {}
	for listing: Dictionary in _market.thread_listings(retailer):
		if listing.item_id == item_id and (best.is_empty() or _market.price_of(listing) < _market.price_of(best)):
			best = listing
	return best


## The price of a gear post, plus the Strömkabel when the shop sends it without one and none is held.
func _price_with_cable(slot: String, listing: Dictionary) -> int:
	var price: int = _market.price_of(listing)
	if SHOP_OF[slot] == "inkomplett" and not _inventory.has_cable():
		var cable := _cheapest("inkomplett", CABLE)
		price += _market.price_of(cable) if not cable.is_empty() else 0
	return price


func _equip(item_id: String) -> void:
	for i in _inventory.stacks.size():
		if _inventory.stacks[i].item_id == item_id:
			_inventory.equip(i)
			return


## What the real Toppklass GPU of Marknad asks now, or 0 when it is not for sale.
func _card_price() -> int:
	var listing := _card_listing()
	return _market.price_of(listing) if not listing.is_empty() else 0


func _card_listing() -> Dictionary:
	for listing: Dictionary in _market.listings:
		if listing.venue == "marknad" and listing.item_id == _market.KEY_CARD and listing.flag == "legit" and listing.state == "open":
			return listing
	return {}


## The Toppklass GPU of Marknad: the one annons that is the real card, bought at its ask once the Likes are there.
func _buy_gpu() -> void:
	_market.refresh_if_due()
	var listing := _card_listing()
	_expect(not listing.is_empty(), "Marknad has the real Toppklass GPU for sale after boss 1")
	if listing.is_empty():
		return
	await _grind_for_card()
	listing = _card_listing()
	_expect(not listing.is_empty(), "and still has it after the grind")
	if listing.is_empty():
		return
	var bought: Dictionary = _market.buy(String(listing.id))
	_expect(bool(bought.ok), "the Toppklass GPU is bought at Marknad (%s)" % str(bought))
	_stats.bought += 1


# ---- encounters ----

## Plays the running encounter to its end: a battle with the policy, a stage with the stage bot, a question with Ja.
func _play_encounter() -> void:
	var guard := 0
	var plan: Dictionary = {}
	while _em.running and guard < 200000:
		guard += 1
		var mode: Node = _em.mode_node
		if mode == null:
			if _dialogue.active:
				await _read_dialogue([0])  # the boss link asks Ja or Nej
			else:
				await process_frame
			continue
		if mode.scene_file_path.ends_with("ban.tscn"):  # the hammer came down: read the notice
			await _frames(40)
			await _press(&"btn_a")
		elif mode.has_method(&"choose"):
			await _fight(mode)
		elif mode.has_method(&"rewards"):
			await _stage(mode)
		else:
			await process_frame
	await _frames(2)


## One wild battle, menu by menu.
func _fight(battle: Node) -> void:
	var guard := 0
	if battle.rules != null and not _seeded.has(battle.get_instance_id()):
		_seeded[battle.get_instance_id()] = true
		battle.rules._flavor.seed = _rng.randi()
	while is_instance_valid(battle) and _em.running and guard < 5000:
		guard += 1
		if battle.state == _battle_script.State.MENU and battle.rules != null and battle.rules.outcome == "":
			var pick: Array = _policy.pick(battle.rules, _policy_kind)
			battle.choose(String(pick[0]), int(pick[1]))
		await process_frame
		if battle.state == _battle_script.State.RESULT:
			await _press(&"btn_a")
		if battle.state == _battle_script.State.DONE:
			break
	await _until(func() -> bool: return not _em.running or _em.mode_node == null, 10.0)
	_after_fight()


func _after_fight() -> void:
	if _resolved.is_empty():
		return
	var last: Array = _resolved.back()
	var plan: Dictionary = last[0]
	var result: Dictionary = last[1]
	var rewards: Dictionary = last[2]
	if plan.get("kind") != "wild":
		return
	_stats.fights += 1
	match String(result.outcome):
		"win":
			_stats.wins += 1
			if String(result.tier) == "toppklass":
				_stats.toppklass += 1
		"lose":
			_stats.defeats += 1
		"flee":
			_stats.fled += 1
		"timeout":
			_stats.away += 1
	_eat()


## A heal item on the overworld when HP is low.
func _eat() -> void:
	var guard := 0
	while float(_profile.hp) <= _policy.EAT_UNDER * float(_profile.max_hp) and guard < 3:
		guard += 1
		var best := -1
		var missing: int = int(_profile.max_hp) - int(_profile.hp)
		for i in _inventory.stacks.size():
			var id: String = _inventory.stacks[i].item_id
			if id == "con_pizza" and missing >= roundi(_game.const_float("HEAL_BIG")):
				best = i
				break
			if id == "con_kaffe" or (id == "con_pizza" and best < 0):
				best = i
		if best < 0 or not bool(_inventory.use(best).ok):
			return
		_stats.heals += 1


# ---- stages ----

func _do_stage(room_id: String, stage_id: String) -> void:
	var door := Vector2i(-1, -1)
	var room: Object = _ow.room_of(room_id)
	for at: Vector2i in room.doors:
		if room.doors[at].kind == "boss" and room.doors[at].to == stage_id:
			door = at
	_expect(door.x >= 0, "%s has the boss link to %s" % [room_id, stage_id])
	if door.x < 0:
		return
	var beside: Array[Vector2i] = []
	for dir in DIRS:
		var tile := door + dir
		if room.glyph(tile) != "#" and not room.objects.has(tile) and not room.doors.has(tile):
			beside.append(tile)
	if not await _travel(room_id, beside):
		return
	# V12: a boss that has its battle is fought with the policy, as the player would, with a few tries (a defeat costs nothing); a stage is
	# played by the look-ahead bot, invincible as check_s7 plays it (the bot ignores enemies).
	var battle := String(_em.rows_for(stage_id)[0].mode) == "battle"
	var cleared := false
	var tries := 0
	while not cleared and tries < (BOSS_TRIES if battle else 1):
		tries += 1
		if tries > 1 and not await _travel(room_id, beside):
			return
		if not battle:
			_profile.set_flag("invincible")
		var likes0: int = _profile.likes
		var points0: int = _profile.points
		var n0 := _resolved.size()
		_last_stage = {}
		await _step(door - _ow.tile)
		await _settle()
		_profile.flags.erase("invincible")
		for i in range(n0, _resolved.size()):
			var plan: Dictionary = _resolved[i][0]
			var rewards: Dictionary = _resolved[i][2]
			if plan.get("kind") == "boss" and plan.get("stage_id") == stage_id:
				cleared = rewards.outcome == "clear"
				_stages[stage_id] = {"likes": int(_profile.likes) - likes0, "points": int(_profile.points) - points0, "tier": String(rewards.tier), "time": float(_last_stage.get("time", 0.0)), "coins": int(_last_stage.get("coins", 0)), "tries": tries}
	_expect(cleared, "%s is cleared" % stage_id)
	_mark(stage_id)


var _last_stage := {}
## A boss battle is tried this many times before the bot gives up (a defeat costs nothing and the next try starts at once).
const BOSS_TRIES := 4


## Plays the stage mode scene in front of the bot to its clear card.
func _stage(stage: Node) -> void:
	var guard := 0
	while is_instance_valid(stage) and stage.phase != PH_PLAY and guard < 1200:
		guard += 1
		await process_frame
	if not is_instance_valid(stage):
		return
	stage.player.body.run_scale = WEAK_RUN
	stage.player.body.jump_scale = WEAK_JUMP
	var bot: RefCounted = _bot_script.new()
	bot.setup(stage)
	var until := _clock.seconds + 420.0
	var id := stage.get_instance_id()
	var phase_is := func(phase: int, want: bool) -> bool:
		var node: Object = instance_from_id(id)
		return node == null or (int(node.phase) == phase) == want
	while is_instance_valid(stage) and stage.phase != PH_DONE and _clock.seconds < until:
		if stage.phase == PH_TALK:
			await _tap_until(phase_is.bind(PH_TALK, false), 12.0)
			continue
		if stage.phase == PH_ENDING:
			if _last_stage.is_empty():
				_last_stage = {"time": stage.run_time, "coins": stage.coin_count()}
			await _tap_until(phase_is.bind(PH_DONE, true), 6.0)
			continue
		_steer(stage, bot)
		await process_frame
	await _until(func() -> bool: return not _em.running, 20.0)


## Presses A now and then until `cond` holds or `sec` game seconds pass.
func _tap_until(cond: Callable, sec: float) -> bool:
	var until := _clock.seconds + sec
	var n := 0
	while _clock.seconds < until:
		if cond.call():
			return true
		if n % 8 == 0:
			await _press(&"btn_a")
		else:
			await process_frame
		n += 1
	return cond.call()


func _steer(stage: Node, bot: RefCounted) -> void:
	var boss: Node = stage.boss
	bot.stomp_target = Callable()
	if stage.exit_open:
		bot.goal_x = stage.data.exit_tile.x * 16 + 8
	elif boss != null and not boss.finished and stage.phase == PH_PLAY:
		if boss.stomp_rect().size != Vector2.ZERO:
			bot.stomp_target = boss.stomp_rect
		else:
			bot.goal_x = stage.data.arena_col() * 16 + 60
	else:
		bot.goal_x = stage.data.arena_col() * 16 + 40


# ---- part 3: the ending ----

func _check_ending() -> void:
	_expect(_ending.plays == 1, "the ending started once, with the clear of B4 (%d)" % _ending.plays)
	var screen: Node = _ending.screen
	await _play_ending(screen)
	_expect(not _ending.running and _profile.has_flag("hack_on"), "the ending ran to Fortsättning följer... and the hack act began")
	_expect(_phases == [&"reveal", &"title", &"epilogue", &"credits", &"hack", &"cliff"], "its parts came in order, the statistics kept for the finale (%s)" % str(_phases))
	_expect(_profile.has_flag("reveal_seen") and _profile.has_flag("reveal_tone_saklig") and _profile.has_flag("hack_teased"), "the reveal was answered with the first tone (Saklig), and the cliffhanger seen")
	_expect(_profile.has_flag("ending_done"), "the ending is marked as seen")
	await _settle()  # reads the wake
	_expect(not _ow.locked and _ow.room.id == "S1", "and the player wakes in S1, free (%s)" % _ow.room.id)
	_mark("end")
	_parts["ending"] = true


## The ending's screen, or the finale's, to its end: A through the boxes, B through the credits, the first answer at the question.
func _play_ending(screen: Node) -> void:
	var until := _clock.seconds + 400.0
	while _ending.running and _clock.seconds < until:
		if screen.phase == &"credits":
			await _tap_key(&"btn_b")
		elif screen.phase == &"end" and screen.menu.active:
			await _tap_key(&"btn_a")  # the first answer: Utforska Sajten igen
		else:
			await _tap_key(&"btn_a")
		await _frames(4)


# ---- part 4: the hack act (1.4.0) ----

## The act the way a player who listens plays it: the Moderator's brief behind the sofa of S1, Grindvakten's monitor in G2, the CAPTCHA at
## S5's boarded door answered from it, boss 5 fought with the policy, and the finale to its question. The fake moderators by the roads
## see the bot as they would see a player, so the walk fights some of them.
func _check_act() -> void:
	var fights0: int = _stats.fights
	await _use_object("S1", "act_mod", _flow_plain)
	_expect(_profile.has_flag("hack_briefed"), "the Moderator behind the sofa gave the brief")
	await _use_object("G2", "grind_screen", _flow_plain)
	_expect(_profile.has_flag("hack_note_read"), "Grindvakten's monitor was read")
	_mark("monitor")
	var front: Vector2i = _ow.room_of("MAP").houses["S5"].door
	if await _travel("MAP", [front + Vector2i.DOWN]):
		await _tap(&"btn_up")  # the boarded door asks the CAPTCHA
		await _flow_plain([2])  # Nej, men den kör Doom.
	_expect(_profile.has_flag("hack_s5_open"), "the CAPTCHA was answered and S5 is open")
	# The first step into S5 starts the password mini-game (section 38); this bot has no hands for it (check_minigame_pw.gd plays it, and its
	# `act` part plays the raid on the real Main), so it is marked as played with no leak: boss 5 keeps the baseline the policy was tuned on.
	_profile.set_flag("hack_pw_done")
	_phases.clear()
	await _do_stage("S5", "B5")
	_expect(_ending.finales == 1, "boss 5 started the finale (%d)" % _ending.finales)
	await _play_ending(_ending.screen)
	_expect(not _ending.running and _ending.choice == &"roam", "the finale ran to its question and the player stayed (%s)" % str(_ending.choice))
	_expect(_phases == [&"restore", &"title", &"epilogue", &"credits", &"stats", &"end"], "its parts came in order (%s)" % str(_phases))
	_expect(_profile.has_flag("hack_done") and _profile.has_boss(5), "boss 5 is down and the act is marked done")
	await _settle()
	_expect(not _ow.locked, "and the overworld is free again")
	print("[PLAY] the act: %d fights on the way (fake moderators), %d of %d fake moderators beaten" % [int(_stats.fights) - fights0, _hack.fakes_down(), _hack.fakes_total()])
	_mark("finale")
	_parts["act"] = true


# ---- report ----

func _mark(label: String) -> void:
	_marks.append({"label": label, "likes": int(_profile.likes), "points": int(_profile.points), "rank": int(_profile.rank), "hp": int(_profile.hp), "max_hp": int(_profile.max_hp),
		"fights": int(_stats.fights), "steps": int(_stats.steps), "time": _clock.seconds})


func _report() -> void:
	print("| Stop | Likes | Points | Rank | HP | Fights | Steps | Game s |")
	print("|---|---|---|---|---|---|---|---|")
	for m in _marks:
		print("| %s | %d | %d | %d | %d/%d | %d | %d | %.0f |" % [m.label, m.likes, m.points, m.rank, m.hp, m.max_hp, m.fights, m.steps, m.time])
	print("fights %d (won %d, Toppklass %d, defeats %d, away %d, fled %d), grinds %d, rests %d, heals %d, bought %d, steps %d (%d on zone tiles)" % [
		_stats.fights, _stats.wins, _stats.toppklass, _stats.defeats, _stats.away, _stats.fled, _stats.grinds, _stats.rests, _stats.heals, _stats.bought, _stats.steps, _stats.zone_steps])
	for id in _stages:
		print("%s: %d Likes, %d Points, %s, %.0f s, %d coins, %d tries" % [id, _stages[id].likes, _stages[id].points, _stages[id].tier, _stages[id].time, _stages[id].coins, _stages[id].tries])


# ---- keys ----

func _cleanup() -> void:
	for path in [_save_path, _save_path + ".bad", _save_path + ".tmp"]:
		DirAccess.remove_absolute(path)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


## Waits until `cond` holds or `sec` game seconds pass; true if it held.
func _until(cond: Callable, sec: float) -> bool:
	var until := _clock.seconds + sec
	while _clock.seconds < until:
		if cond.call():
			return true
		await process_frame
	return cond.call()


## A key of the keyboard, pressed and let go: what the menus read.
func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	await _frames(2)


func _tap_key(action: StringName) -> void:
	await _key(MENU_KEYS[action])


## An input action pressed and let go (the dialogue box and the battle read it).
func _press(action: StringName) -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame


## One tap that the overworld's polling sees: the action is down for exactly one frame.
func _tap(action: StringName) -> void:
	Input.action_press(action)
	await process_frame
	Input.action_release(action)
	await process_frame


## Reads the open dialogue with A, answering `picks` at its questions.
func _read_dialogue(picks: Array = [0]) -> void:
	var box: Node = _dialogue._box
	var queue := picks.duplicate()
	var until := _clock.seconds + 120.0
	while _dialogue.active and _clock.seconds < until:
		match box.state:
			_box_script.State.CHOOSING:
				var pick: int = int(queue.pop_front()) if not queue.is_empty() else 0
				for i in pick:
					await _press(&"btn_down")
				await _press(&"btn_a")
			_box_script.State.HIDDEN:
				await process_frame
			_:
				await _press(&"btn_a")
