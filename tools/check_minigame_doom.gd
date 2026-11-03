# res://tools/check_minigame_doom.gd
extends SceneTree
## Headless check of fridge Doom, the first mini-game (docs/GDD-tech.md section 36). Run:
## godot --headless --fixed-fps 60 --path . --script res://tools/check_minigame_doom.gd (`-- data`, `rules`, `view`, `play` or `main` runs one part).
## `data`: the pages, walls and things of data/minigames/ (every glyph known, every sprite and tile in the project, the page's
## exit reachable, Modkortet reachable without the locked door), the encounter row, the constants, a sound route for every
## event the sim reports, every text key, and the page files in both presets' include_filter. `rules`: the DoomSim on small
## grids: the raycaster against a fine march, doors, the locked door and Modkortet, the secret, the switch, sliding along a
## wall, the ice cubes (aim, cool-down, damage, a miss, dry), the foes (waking, chasing through a door and never through a
## locked one, melee, shots, infighting between camps and none within a camp), the pickups, god mode and the seeded dice.
## `view`: the wall atlas of DoomView holds only palette colours, light row and dark row, and Isbitskanonen has its two
## frames. `play`: tools/doom_bot.gd clears page 1 on the real data for three seeds without god mode, within the par as a
## sharp player and at all as a clumsy one (slow to react, slow to turn, its aim off). `main`: the real Main: F10 and the
## boot line, the fridge's own pause box (Fortsätt, and Stäng av kylskåpet as a flee that costs nothing), the death box
## (start over, or switch off as a fail that costs nothing), the first clear paying MD_CLEAR_LIKES and MD_CLEAR_POINTS
## once with its flag and record saved, a replay paying nothing, the HP untouched, the Konami cheat, and the save's
## `minigames` section (and a save without it). Each part ends with a mark, and a part that stops early fails the run.
## Prints "CHECK PASS" (exit 0), or every failure (exit 1). The check uses its own save file. A `--script` run compiles
## before the autoloads exist, so the mode, the Session and anything else that names one is met at run time (`load`,
## `get_node`).

const PARTS: Array[String] = ["data", "rules", "view", "play", "main"]
const SAVE_PATH := "user://check_minigame_doom.json"
const DT := 1.0 / 60.0
const MODE := "mini_doom"
## Every kind of event DoomSim reports; each needs an `fx` row `doom_<kind>` in data/audio_routes.csv (an empty sound is silence on purpose).
const EVENTS: Array[String] = ["fire", "dry", "miss", "hit", "kill", "hurt", "dead", "pickup", "door", "locked", "secret", "clear", "melee", "throw", "splat"]
const TEXTS: Array[String] = [
	"mini_doom_boot", "mini_doom_fps", "mini_doom_hud_health", "mini_doom_hud_ammo", "mini_doom_locked", "mini_doom_secret", "mini_doom_dry",
	"mini_doom_pause", "mini_doom_resume", "mini_doom_off", "mini_doom_dead", "mini_doom_retry", "mini_doom_tally_title", "mini_doom_tally_kills",
	"mini_doom_tally_items", "mini_doom_tally_secrets", "mini_doom_tally_time", "mini_doom_tally_par", "mini_doom_tally_best",
]
const SEEDS: Array[int] = [11, 23, 37]
const PLAY_LIMIT_SEC := 600.0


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
var _bot_script: GDScript
var _main: Node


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
	_bot_script = load("res://tools/doom_bot.gd")
	_remove_saves()
	var wanted: Array[String] = PARTS.duplicate()
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		wanted = [args[0]]
	if "data" in wanted:
		_check_data()
		_marks.append("data")
	if "rules" in wanted:
		_check_rules()
		_marks.append("rules")
	if "view" in wanted:
		_check_view()
		_marks.append("view")
	if "play" in wanted:
		_check_play()
		_marks.append("play")
	if "main" in wanted:
		await _check_main()
		_marks.append("main")
	_remove_saves()
	if _marks != wanted:
		_failures.append("a part ended early (marks: %s)" % ", ".join(_marks))
	if _failures.is_empty():
		print("CHECK PASS (%d checks)" % _checks)
		quit(0)
	else:
		for f in _failures:
			printerr("MINIGAME DOOM CHECK FAIL: ", f)
		quit(1)


func _expect(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(what)


func _remove_saves() -> void:
	for path in [SAVE_PATH, SAVE_PATH + ".bad", SAVE_PATH + ".tmp"]:
		DirAccess.remove_absolute(path)


func _const() -> Callable:
	return _game.const_float


func _sim(lines: Array[String], look := "E", seed_value := 7) -> DoomSim:
	var page := DoomMap.from_rows(PackedStringArray(lines), look)
	_expect(page != null, "the test grid reads (%s)" % "/".join(lines))
	return DoomSim.new(page, _const(), seed_value)


## Steps `sim` with the same input for `sec` seconds and returns the kinds of every event on the way (the sim's list is emptied).
func _run(sim: DoomSim, input: Dictionary, sec: float) -> Array[String]:
	var kinds: Array[String] = []
	for i in roundi(sec / DT):
		sim.step(DT, input)
		for event: Dictionary in sim.events:
			kinds.append(String(event.kind))
		sim.events.clear()
	return kinds


func _first_row(path: String, key: String, value: String) -> Dictionary:
	for row: Dictionary in CsvTable.rows(path):
		if String(row.get(key, "")) == value:
			return row
	return {}


# ---- part 1: data ----

func _check_data() -> void:
	var walls := DoomMap.walls()
	var things := DoomMap.thing_rows()
	var kinds: Array[String] = ["wall", "door", "locked", "secret", "exit"]
	for glyph: String in walls:
		var row: Dictionary = walls[glyph]
		_expect(glyph.length() == 1 and glyph != DoomMap.FLOOR and glyph != DoomMap.START and not things.has(glyph), "wall glyph '%s' is one character and no floor, start or thing" % glyph)
		_expect(String(row.kind) in kinds, "wall '%s' is a known kind (%s)" % [glyph, row.kind])
		var tex := load(String(row.file)) as Texture2D
		_expect(tex != null and (int(row.col) + 1) * 16 <= tex.get_width() and (int(row.row) + 1) * 16 <= tex.get_height(), "wall '%s' is a 16x16 cell inside %s" % [glyph, row.file])
		if tex != null:
			var image := tex.get_image()
			if image.is_compressed():
				image.decompress()
			var used := image.get_region(Rect2i(int(row.col) * 16, int(row.row) * 16, 16, 16)).get_used_rect()
			_expect(used.size.x * used.size.y >= 128, "wall '%s' is not an empty cell of its tileset (%s)" % [glyph, str(used)])
	for kind in kinds:
		_expect(walls.values().any(func(r: Dictionary) -> bool: return r.kind == kind), "doom_walls.csv has a %s" % kind)
	var foes := 0
	for glyph: String in things:
		var row: Dictionary = things[glyph]
		_expect(glyph.length() == 1 and glyph != DoomMap.FLOOR and glyph != DoomMap.START, "thing glyph '%s' is one character and no floor or start" % glyph)
		_expect(String(row.kind) in ["foe", "health", "ammo", "key"], "thing %s is a foe or a pickup (%s)" % [row.id, row.kind])
		var sheet := load(String(row.sprite)) as Texture2D
		_expect(sheet != null and int(row.frames) >= 1 and sheet.get_width() % int(row.frames) == 0, "thing %s has its sprite sheet of %d frames (%s)" % [row.id, int(row.frames), row.sprite])
		_expect(float(row.radius) > 0.0 and float(row.radius) < 0.5 and float(row.scale) > 0.0 and float(row.scale) <= 1.0, "thing %s fits in a cell (radius %s, scale %s)" % [row.id, row.radius, row.scale])
		if row.kind == "foe":
			foes += 1
			_expect(int(row.hp) > 0 and float(row.speed) > 0.0 and int(row.damage) > 0 and float(row.reach) > 0.0 and float(row.cooldown_sec) > 0.0 and float(row.sight) > 0.0, "foe %s has hp, speed, damage, reach, cool-down and sight" % row.id)
			_expect(not String(row.camp).is_empty(), "foe %s belongs to a camp" % row.id)
			_expect(ResourceLoader.exists(String(row.sprite).replace("_idle", "_hurt")), "foe %s has a hurt frame" % row.id)
			if not String(row.shot).is_empty():
				_expect(ResourceLoader.exists(String(row.shot)) and float(row.shot_speed) > 0.0, "foe %s throws a shot that exists, at a speed (%s)" % [row.id, row.shot])
		else:
			_expect(Loc.has("mini_doom_pickup_%s" % row.id), "pickup %s has its line" % row.id)
			_expect(row.kind == "key" or int(row.value) > 0, "pickup %s gives something" % row.id)
	_expect(foes >= 5, "there are five kinds of foe (%d)" % foes)
	var camps := {}
	for row: Dictionary in things.values():
		if row.kind == "foe":
			camps[row.camp] = true
	_expect(camps.size() >= 3, "the foes are of three camps or more, so they can fight each other (%s)" % str(camps.keys()))
	var keys := things.values().filter(func(r: Dictionary) -> bool: return r.kind == "key")
	_expect(keys.size() == 1 and keys[0].id == "modkortet", "the one key is Modkortet, which the locked door asks for")
	# the pages
	var ids := DoomMap.page_ids()
	_expect(ids.size() >= 1 and ids[0] == "p1", "doom_pages.csv starts with page p1 (%s)" % str(ids))
	for id in ids:
		var page := DoomMap.load_page(id)
		_expect(page != null, "page %s reads" % id)
		if page == null:
			continue
		_expect(Loc.has(page.title), "page %s has its title text (%s)" % [id, page.title])
		_expect(page.par_sec > 0.0, "page %s has a par time" % id)
		_expect(page.kind(Vector2i(page.start.floor())) == "floor", "page %s starts on the floor" % id)
		for y in page.rows:
			for x in page.cols:
				if x == 0 or y == 0 or x == page.cols - 1 or y == page.rows - 1:
					_expect(page.kind(Vector2i(x, y)) != "floor" and page.kind(Vector2i(x, y)) != "door", "page %s is shut all round: %d,%d is a wall, the switch or a locked door" % [id, x, y])
		_expect(page.cells_of("exit").size() >= 1, "page %s has the switch" % id)
		var without := _reach(page, Vector2i(page.start.floor()), false)
		var with := _reach(page, Vector2i(page.start.floor()), true)
		var card_cells: Array[Vector2i] = []
		for thing: Dictionary in page.things:
			if thing.row.kind == "key":
				card_cells.append(thing.cell)
			_expect(with.has(thing.cell), "page %s: %s at %s can be reached" % [id, thing.row.id, str(thing.cell)])
		var locked := page.cells_of("locked")
		if not locked.is_empty():
			_expect(not card_cells.is_empty() and card_cells.all(func(c: Vector2i) -> bool: return without.has(c)), "page %s: Modkortet lies on this side of the locked door" % id)
		_expect(page.cells_of("exit").any(func(c: Vector2i) -> bool: return _touches(with, c)), "page %s: the switch can be reached" % id)
	var p1 := DoomMap.load_page("p1")
	if p1 != null:
		var foe_count := p1.things.filter(func(t: Dictionary) -> bool: return t.row.kind == "foe").size()
		var kinds_on := {}
		for thing: Dictionary in p1.things:
			kinds_on[thing.row.kind] = true
		_expect(foe_count >= 5 and kinds_on.size() == 4 and p1.cells_of("secret").size() >= 1 and p1.cells_of("locked").size() >= 1, "page 1 has foes, every kind of pickup, a secret and a locked door")
	# the encounter, the constants, the sounds, the texts and the export
	var row := _first_row("res://data/encounters.csv", "id", "MINI_DOOM")
	_expect(row.get("kind") == "mini" and row.get("mode") == MODE and String(row.get("enemy_id", "x")).is_empty(), "encounters.csv has MINI_DOOM, a mini row that runs mini_doom (%s)" % str(row))
	_expect(ResourceLoader.exists("res://scenes/modes/%s.tscn" % MODE), "the mode scene exists")
	for key in ["MD_FOV_DEG", "MD_WALK_SPEED", "MD_STRAFE_SPEED", "MD_TURN_SPEED", "MD_PLAYER_RADIUS", "MD_HEALTH", "MD_AMMO", "MD_AMMO_MAX", "MD_FIRE_SEC",
			"MD_SHOT_DAMAGE", "MD_SHOT_SPREAD", "MD_AIM_WIDTH", "MD_RANGE", "MD_DOOR_SEC", "MD_SECRET_SEC", "MD_OPEN_AT", "MD_HURT_SEC", "MD_SHOT_RADIUS",
			"MD_PICKUP_RADIUS", "MD_HEAR_CELLS", "MD_WAKE_SEC", "MD_DARK_CELLS", "MD_CLEAR_LIKES", "MD_CLEAR_POINTS", "MD_FPS_SHOWN"]:
		_expect(_game.constants.has(key) and _game.const_float(key) > 0.0, "constant %s exists and is above 0" % key)
	_expect(_game.const_float("MD_OPEN_AT") < 1.0 and _game.const_int("MD_AMMO") <= _game.const_int("MD_AMMO_MAX"), "a door can be passed before it is all the way up, and the start ammo fits")
	_expect(_game.const_float("MD_PLAYER_RADIUS") < 0.5, "the player fits through a door one cell wide")
	var fx_rows := {}
	for route: Dictionary in CsvTable.rows("res://data/audio_routes.csv"):
		if route.kind == "fx":
			fx_rows[route.key] = route
	for kind in EVENTS:
		_expect(fx_rows.has("doom_" + kind), "the event %s has its sound route fx,doom_%s" % [kind, kind])
	_expect(not _first_row("res://data/audio_routes.csv", "key", MODE).is_empty(), "the mode has a music route")
	_expect(not _first_row("res://data/audio_routes.csv", "key", "mini").is_empty(), "a mini-game has a start sound route")
	for key in TEXTS:
		_expect(Loc.has(key), "the text %s exists" % key)
	var presets := ConfigFile.new()
	presets.load("res://export_presets.cfg")
	for section in presets.get_sections():
		if section.begins_with("preset.") and not section.ends_with(".options"):
			var filter := String(presets.get_value(section, "include_filter", ""))
			_expect(filter.contains("data/minigames/doom/*.txt"), "%s ships the page grids (include_filter: %s)" % [presets.get_value(section, "name", section), filter])


## Every cell the player can stand on from `from`, through doors and secrets, and through locked doors only `with_card`.
func _reach(page: DoomMap, from: Vector2i, with_card: bool) -> Dictionary:
	var seen := {from: true}
	var queue: Array[Vector2i] = [from]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for way: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			var next := cell + way
			var k := page.kind(next)
			if seen.has(next) or not (k in ["floor", "door", "secret"] or (k == "locked" and with_card)):
				continue
			seen[next] = true
			queue.append(next)
	return seen


func _touches(cells: Dictionary, target: Vector2i) -> bool:
	for way: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
		if cells.has(target + way):
			return true
	return false


# ---- part 2: the rules ----

func _check_rules() -> void:
	_check_cast()
	_check_doors()
	_check_moving()
	_check_shooting()
	_check_foes()
	_check_pickups()
	_check_seed()


func _check_cast() -> void:
	var sim := _sim(["11111111", "1@....X1", "11111111"])
	_expect(sim.pos == Vector2(1.5, 1.5) and is_equal_approx(sim.angle, 0.0), "the player starts in the middle of the @ cell, facing the page's way (%s, %s)" % [str(sim.pos), sim.angle])
	var east := sim.cast(sim.pos, Vector2.RIGHT)
	_expect(is_equal_approx(float(east.dist), 4.5) and east.kind == "exit" and east.side == 0 and east.cell == Vector2i(6, 1), "a ray east meets the switch 4.5 cells off (%s)" % str(east))
	var west := sim.cast(sim.pos, Vector2.LEFT)
	_expect(is_equal_approx(float(west.dist), 0.5) and west.kind == "wall", "and west the wall half a cell off (%s)" % str(west))
	var north := sim.cast(sim.pos, Vector2.UP)
	_expect(is_equal_approx(float(north.dist), 0.5) and north.side == 1, "a wall north faces south: side 1 (%s)" % str(north))
	# u runs left to right as the viewer sees the face; facing east the right hand is south (y grows down)
	var right := sim.cast(sim.pos, Vector2(1.0, 0.05))
	var left := sim.cast(sim.pos, Vector2(1.0, -0.05))
	_expect(float(right.u) > 0.5 and float(left.u) < 0.5, "u runs left to right across a face seen looking east (%s, %s)" % [left.u, right.u])
	var room := _sim(["11111", "1...1", "1.@.1", "1...1", "11111"])
	var pairs := {Vector2.UP: Vector2.RIGHT, Vector2.DOWN: Vector2.LEFT, Vector2.LEFT: Vector2.UP}
	for look: Vector2 in pairs:
		var hand: Vector2 = pairs[look]
		var a := room.cast(room.pos, look - hand * 0.1)
		var b := room.cast(room.pos, look + hand * 0.1)
		_expect(float(a.u) < 0.5 and float(b.u) > 0.5, "and so it does looking %s (%s, %s)" % [str(look), a.u, b.u])
	# the raycaster against a fine march, on the real page 1, from the start and from a corner
	var p1 := DoomMap.load_page("p1")
	if p1 == null:
		return
	var real := DoomSim.new(p1, _const(), 3)
	var worst := 0.0
	var origins: Array[Vector2] = [real.pos]
	for near: Vector2i in [Vector2i(real.map.cols / 2, real.map.rows / 4), Vector2i(real.map.cols * 3 / 4, real.map.rows * 5 / 6)]:
		origins.append(_floor_near(real.map, near) + Vector2(0.3, 0.2))  # off the middle of a cell, so no ray runs along a grid line
	for origin: Vector2 in origins:
		for i in 120:
			var ray := Vector2.from_angle(TAU * i / 120.0 + 0.013)
			var hit := real.cast(origin, ray)
			var t := 0.0
			while t < 40.0 and not real.solid(Vector2i((origin + ray * t).floor())):
				t += 0.01
			var lo := maxf(t - 0.01, 0.0)
			for n in 20:  # the march overshoots by a step at most: halve the step back to the face
				var mid := (lo + t) / 2.0
				if real.solid(Vector2i((origin + ray * mid).floor())):
					t = mid
				else:
					lo = mid
			worst = maxf(worst, absf(float(hit.dist) - t))
	_expect(worst < 0.002, "on page 1 every ray meets its wall where a fine march does (worst %.4f cells)" % worst)
	_expect(not real.clear_line(real.pos, Vector2(13.5, 6.5)) and real.clear_line(real.pos, real.pos + Vector2(3.0, 0.0)), "a line through a wall is blocked, a line along the floor is clear")


## The middle of the floor cell nearest `cell` on `page` (by rings of cells around it).
func _floor_near(page: DoomMap, cell: Vector2i) -> Vector2:
	for r in maxi(page.cols, page.rows):
		for y in range(cell.y - r, cell.y + r + 1):
			for x in range(cell.x - r, cell.x + r + 1):
				if page.kind(Vector2i(x, y)) == "floor":
					return Vector2(x, y) + Vector2(0.5, 0.5)
	return page.start


func _check_doors() -> void:
	var walk := {"move": 1.0}
	# a door rises when walked into, can be passed from MD_OPEN_AT and is drawn part open on the way
	var sim := _sim(["1111111", "1@.D..1", "1111111"])
	var kinds := _run(sim, walk, 0.5)
	_expect(kinds.has("door") and sim.opening.has(Vector2i(3, 1)), "walking into a door starts it rising (%s)" % str(kinds))
	_expect(sim.pos.x <= 3.0 - _game.const_float("MD_PLAYER_RADIUS") + 0.001, "and the door stops the player while it is shut (%.3f)" % sim.pos.x)
	var open: float = sim.opening[Vector2i(3, 1)]
	if open > 0.0 and open < 1.0:
		var part := sim.cast(sim.pos, Vector2.RIGHT)
		_expect((part.partials as Array).size() == 1 and part.partials[0].kind == "door" and part.kind == "wall", "a ray sees the part-open door and the wall behind it (%s)" % str(part))
	kinds = _run(sim, walk, 1.0)
	_expect(is_equal_approx(sim.opening[Vector2i(3, 1)], 1.0) and sim.pos.x > 4.0, "it is up after MD_DOOR_SEC and the player walks through (%.2f)" % sim.pos.x)
	var through := sim.cast(Vector2(1.5, 1.5), Vector2.RIGHT)
	_expect(is_equal_approx(float(through.dist), 4.5), "an open door is not seen (%s)" % str(through))
	# the locked door asks for Modkortet, once in two seconds, and opens with it
	sim = _sim(["1111111", "1@.L..1", "1111111"])
	kinds = _run(sim, walk, 1.5)
	_expect(kinds.count("locked") == 1 and not sim.opening.has(Vector2i(3, 1)), "a locked door stays shut without Modkortet and says so once (%s)" % str(kinds))
	kinds = _run(sim, walk, 1.0)
	_expect(kinds.count("locked") == 1, "and again after two seconds (%s)" % str(kinds))
	sim.keys["modkortet"] = true
	kinds = _run(sim, walk, 1.5)
	_expect(kinds.has("door") and sim.pos.x > 4.0, "with Modkortet it opens (%s, %.2f)" % [str(kinds), sim.pos.x])
	# a secret sinks, counts once and takes MD_SECRET_SEC
	sim = _sim(["1111111", "1@.S..1", "1111111"])
	kinds = _run(sim, walk, 0.6)
	_expect(kinds.count("secret") == 1 and sim.secrets == 1 and sim.secret_total() == 1, "walking into a secret wall finds it (%s)" % str(kinds))
	_expect(sim.opening[Vector2i(3, 1)] < 1.0, "it sinks slower than a door rises")
	kinds = _run(sim, walk, 2.0)
	_expect(kinds.count("secret") == 0 and sim.secrets == 1 and sim.pos.x > 4.0, "it counts once and opens the way")
	# the switch ends the page and the sim stands still after it
	sim = _sim(["11111", "1@.X1", "11111"])
	kinds = _run(sim, walk, 1.0)
	var time := sim.time
	_expect(kinds.has("clear") and sim.done, "walking into the switch clears the page (%s)" % str(kinds))
	_run(sim, walk, 0.5)
	_expect(sim.time == time, "and the sim stands still once the page is over")


func _check_moving() -> void:
	var sim := _sim(["11111111", "1......1", "1.@....1", "1......1", "11111111"], "N")
	_run(sim, {"move": 1.0}, 1.0)
	var at := sim.pos
	_expect(absf(at.y - 1.0 - _game.const_float("MD_PLAYER_RADIUS")) < 0.01 and is_equal_approx(at.x, 2.5), "walking north stops flush at the wall by the player's radius (%s)" % str(at))
	_run(sim, {"move": 1.0, "turn": 0.5}, 0.4)
	_expect(sim.pos.x > at.x + 0.2 and is_equal_approx(sim.pos.y, at.y), "walking at a slant into the wall slides along it (%s)" % str(sim.pos))
	sim = _sim(["11111111", "1......1", "1.@....1", "1......1", "11111111"], "E")
	_run(sim, {"turn": 1.0}, 0.6)
	_expect(is_equal_approx(sim.angle, deg_to_rad(_game.const_float("MD_TURN_SPEED") * 0.6)), "turning goes MD_TURN_SPEED degrees a second (%s)" % rad_to_deg(sim.angle))
	sim = _sim(["11111111", "1......1", "1.@....1", "1......1", "11111111"], "E")
	_run(sim, {"strafe": 1.0}, 0.2)
	_expect(is_equal_approx(sim.pos.y, 2.5 + _game.const_float("MD_STRAFE_SPEED") * 0.2) and is_equal_approx(sim.pos.x, 2.5), "strafing right while facing east goes south (%s)" % str(sim.pos))
	_expect(sim.walked > 0.4, "the walk is counted for the weapon's bob")


func _check_shooting() -> void:
	var sim := _sim(["111111111", "1@....t.1", "111111111"])
	var troll: Dictionary = sim.foes[0]
	var troll_hp := int(DoomMap.thing_rows()["t"].hp)
	_expect(sim.foes.size() == 1 and troll.state == &"idle" and troll.hp == troll_hp, "the troll stands asleep with its %d hp" % troll_hp)
	sim.step(DT, {"fire": true})
	var kinds: Array[String] = []
	for event: Dictionary in sim.events:
		kinds.append(String(event.kind))
	var hit: Array = sim.events.filter(func(e: Dictionary) -> bool: return e.kind == &"hit")
	var low: int = _game.const_int("MD_SHOT_DAMAGE")
	_expect(kinds.has("fire") and hit.size() == 1 and int(hit[0].damage) >= low and int(hit[0].damage) <= low + _game.const_int("MD_SHOT_SPREAD"), "an ice cube hits the troll for MD_SHOT_DAMAGE to + MD_SHOT_SPREAD (%s)" % str(sim.events))
	_expect(sim.ammo == _game.const_int("MD_AMMO") - 1 and troll.state == &"wake" and troll.hurt > 0.0, "it costs one ice cube, and wakes and staggers the troll")
	sim.events.clear()
	sim.step(DT, {"fire": true})
	_expect(sim.events.is_empty() and sim.ammo == _game.const_int("MD_AMMO") - 1, "a held A waits MD_FIRE_SEC between shots")
	kinds = _run(sim, {"fire": true}, 1.5)
	_expect(kinds.has("kill") and troll.state == &"dead" and sim.kills == 1, "a few more bring it down (%s)" % str(kinds))
	kinds = _run(sim, {"fire": true}, 0.36)
	_expect(kinds.has("miss") and not kinds.has("hit"), "a shot at nothing misses (%s)" % str(kinds))
	sim.ammo = 0
	kinds = _run(sim, {"fire": true}, 0.36)
	_expect(kinds.has("dry") and not kinds.has("fire") and sim.ammo == 0, "with no ice cubes A is a dry click (%s)" % str(kinds))
	# the aim forgives MD_AIM_WIDTH beside the line, and no more
	var width: float = _game.const_float("MD_AIM_WIDTH")
	for off: float in [width * 0.8, width * 1.3]:
		sim = _sim(["111111111", "1.......1", "1@......1", "1.......1", "111111111"])
		sim.foes.append({"row": DoomMap.thing_rows()["t"], "pos": Vector2(5.5, 2.5 + off), "hp": int(DoomMap.thing_rows()["t"].hp), "state": &"idle", "cool": 0.0, "hurt": 0.0,
			"wake": 0.0, "target": -1, "path": [], "path_left": 0.0, "stuck": 0.0, "stuck_dir": Vector2.ZERO, "anim": 0.0})
		sim.step(DT, {"fire": true})
		var hits := sim.events.filter(func(e: Dictionary) -> bool: return e.kind == &"hit").size()
		_expect(hits == (1 if off < width else 0), "a foe %.2f cells beside the line is %s" % [off, "hit" if off < width else "missed"])
	# a wall stops the shot
	sim = _sim(["111111111", "1@..1.t.1", "111111111"])
	kinds = _run(sim, {"fire": true}, 0.1)
	_expect(kinds.has("miss") and sim.foes[0].hp == int(DoomMap.thing_rows()["t"].hp), "a wall stands between the shot and the foe (%s)" % str(kinds))


func _check_foes() -> void:
	# a troll sees the player, waits MD_WAKE_SEC, walks up and hits; god mode takes no damage
	var sim := _sim(["11111111", "1@....t1", "11111111"], "W")
	sim.step(DT, {})
	_expect(sim.foes[0].state == &"wake", "a foe that sees the player wakes (%s)" % sim.foes[0].state)
	var kinds := _run(sim, {}, _game.const_float("MD_WAKE_SEC") - 0.05)
	_expect(sim.foes[0].pos == Vector2(6.5, 1.5), "and stands still for MD_WAKE_SEC")
	kinds = _run(sim, {}, 4.0)
	_expect(kinds.has("melee") and kinds.has("hurt") and sim.health < _game.const_int("MD_HEALTH"), "then walks up and hits (%s)" % str(kinds))
	_expect(sim.health == _game.const_int("MD_HEALTH") - int(DoomMap.thing_rows()["t"].damage) * kinds.count("hurt"), "for its damage a hit (%d)" % sim.health)
	var health := sim.health
	sim.god = true
	kinds = _run(sim, {}, 3.0)
	_expect(kinds.has("melee") and sim.health == health and not kinds.has("hurt"), "god mode takes no damage")
	# a foe out of sight sleeps
	sim = _sim(["111111111", "1@..1..t1", "111111111"])
	_run(sim, {}, 2.0)
	_expect(sim.foes[0].state == &"idle", "a foe behind a wall sleeps")
	# a shot wakes the foes within MD_HEAR_CELLS
	sim = _sim(["111111111", "1@..1..t1", "111111111"])
	_run(sim, {"fire": true}, 0.1)
	_expect(sim.foes[0].state == &"wake", "and wakes at a shot nearby")
	# a woken foe goes round by a door, and never through a locked one
	for door: String in ["D", "L"]:
		sim = _sim(["1111111", "1@..1t1", "1...%s.1" % door, "1111111"], "E")
		sim.foes[0].state = &"chase"
		kinds = _run(sim, {}, 8.0)
		var came := kinds.has("melee")
		_expect(came == (door == "D"), "a foe %s (%s)" % ["opens a door and comes round" if door == "D" else "never opens a locked door", str(kinds)])
	# a ranged foe keeps its distance and throws; the shot flies and hurts
	sim = _sim(["1111111111", "1@......s1", "1111111111"], "W")
	kinds = _run(sim, {}, 6.0)
	_expect(kinds.has("throw") and kinds.has("hurt"), "the spam bot throws spam mail that hurts (%s)" % str(kinds))
	_expect(sim.foes[0].pos.x > 1.5 + 5.0, "and keeps its distance (%.2f)" % sim.foes[0].pos.x)
	sim = _sim(["1111111111", "1@..1...s1", "1111111111"], "W")
	sim.foes[0].state = &"chase"
	sim.shots.append({"pos": Vector2(7.0, 1.5), "vel": Vector2(-3.0, 0.0), "owner": 0, "damage": 6, "camp": "bot", "sprite": ""})
	kinds = _run(sim, {}, 2.0)
	_expect(kinds.has("splat") and sim.health == _game.const_int("MD_HEALTH"), "a shot that meets a wall splats (%s)" % str(kinds))
	# infighting: an Intal chip that hits an AMDÖ fanboy turns him on the Intal fanboy, and a chip passes its own camp
	sim = _sim(["11111111111", "1@...a...i1", "11111111111"], "E")
	for foe: Dictionary in sim.foes:
		foe.state = &"chase"
	sim.god = true
	var turned := false
	var t := 0.0
	while t < 6.0 and not turned:
		sim.step(DT, {})
		turned = sim.foes[0].target == 1
		t += DT
	_expect(turned, "an Intal chip in an AMDÖ back turns the AMDÖ fanboy on the Intal one")
	kinds = _run(sim, {}, 8.0)
	_expect(sim.foes[1].state == &"dead" or sim.foes[0].state == &"dead", "and they fight it out (%s, %s)" % [sim.foes[0].state, sim.foes[1].state])
	sim = _sim(["11111111111", "1@...i...i1", "11111111111"], "E")
	for foe: Dictionary in sim.foes:
		foe.state = &"chase"
	sim.foes[0].cool = 99.0
	sim.foes[0].row = sim.foes[0].row.duplicate()
	sim.foes[0].row.speed = 0.0
	kinds = _run(sim, {}, 4.0)
	_expect(sim.foes[0].hp == int(DoomMap.thing_rows()["i"].hp) and sim.foes[0].target == -1 and kinds.has("hurt"), "a chip passes a fanboy of its own camp and hits the player (%s)" % str(kinds))


func _check_pickups() -> void:
	var sim := _sim(["111111", "1@bco1", "111111"])
	var walk := {"move": 1.0}
	_run(sim, walk, 2.0)
	_expect(sim.items == 1 and sim.ammo == _game.const_int("MD_AMMO") + 8, "health at full is left lying, and the ice cubes are taken (%d items, %d ammo)" % [sim.items, sim.ammo])
	sim = _sim(["111111", "1@bc.1", "111111"])
	sim.health = 50
	_run(sim, walk, 2.0)
	_expect(sim.items == 2 and sim.health == 85, "hurt, a kanelbulle and a coffee heal 10 and 25 (%d)" % sim.health)
	sim = _sim(["11111", "1@c.1", "11111"])
	sim.health = 90
	_run(sim, walk, 1.0)
	_expect(sim.health == _game.const_int("MD_HEALTH"), "and never above MD_HEALTH")
	sim = _sim(["11111", "1@o.1", "11111"])
	sim.ammo = _game.const_int("MD_AMMO_MAX") - 2
	_run(sim, walk, 1.0)
	_expect(sim.ammo == _game.const_int("MD_AMMO_MAX"), "and ice cubes never above MD_AMMO_MAX")
	sim = _sim(["11111", "1@k.1", "11111"])
	var kinds := _run(sim, walk, 1.0)
	_expect(sim.keys.has("modkortet") and kinds.has("pickup"), "Modkortet goes on the key ring")


func _check_seed() -> void:
	var page := DoomMap.load_page("p1")
	if page == null:
		return
	var states: Array[String] = []
	for i in 2:
		var sim := DoomSim.new(page, _const(), 99)
		for n in 600:
			sim.step(DT, {"move": 1.0 if n % 90 < 60 else 0.0, "turn": 0.3 if n % 200 < 40 else 0.0, "fire": n % 3 == 0})
			sim.events.clear()
		states.append("%s %s %d %d %d" % [str(sim.pos), sim.angle, sim.health, sim.ammo, sim.kills] + str(sim.foes.map(func(f: Dictionary) -> String: return "%s:%d" % [str(f.pos), f.hp])))
	_expect(states[0] == states[1], "the same seed and the same buttons play the same page")


# ---- part 3: the view ----

func _check_view() -> void:
	var page := DoomMap.load_page("p1")
	if page == null:
		return
	var view := DoomView.new()
	root.add_child(view)
	view.setup(DoomSim.new(page, _const(), 5), _const())
	var image: Image = view._atlas.get_image()
	_expect(image.get_size() == Vector2i(16 * DoomMap.walls().size(), 32), "the atlas has a light and a dark cell for every wall glyph (%s)" % str(image.get_size()))
	var palette := {}
	for c: Color in Palette.ALL:
		palette[c.to_html(false)] = true
	var off := 0
	var darker := 0
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			if not palette.has(c.to_html(false)) or c.a < 1.0:
				off += 1
			if y >= 16 and image.get_pixel(x, y - 16).get_luminance() > c.get_luminance():
				darker += 1
	_expect(off == 0, "every pixel of the atlas is a palette colour, solid (%d are not)" % off)
	_expect(darker > image.get_width() * 8, "the dark row is darker (%d of %d pixels)" % [darker, image.get_width() * 16])
	_expect(palette.has(DoomView.CEILING.to_html(false)) and palette.has(DoomView.FLOOR.to_html(false)), "the ceiling and the floor are palette colours")
	_expect(is_equal_approx(view.focal, (DoomView.W / 2.0) / tan(deg_to_rad(_game.const_float("MD_FOV_DEG")) / 2.0)), "the focal length follows MD_FOV_DEG")
	var idle := load(DoomView.WEAPON_SHEET) as Texture2D
	var fire := load(DoomView.WEAPON_FIRE_SHEET) as Texture2D
	_expect(idle != null and fire != null and idle.get_size() == fire.get_size() and idle.get_height() <= DoomView.H / 2, "Isbitskanonen has its two frames, one size, at most half the view tall")
	if idle != null and fire != null:
		_expect(idle.get_image().get_data() != fire.get_image().get_data(), "and the fire frame is not the idle one")
	view.queue_free()


# ---- part 4: the bot plays page 1 ----

func _check_play() -> void:
	var page := DoomMap.load_page("p1")
	if page == null:
		return
	for run in SEEDS.size() * 2:
		var seed_value := SEEDS[run % SEEDS.size()]
		var clumsy := run >= SEEDS.size()
		var sim := DoomSim.new(page, _const(), seed_value)
		var bot: RefCounted = _bot_script.new()
		bot.setup(sim)
		if clumsy:
			bot.clumsy()
		var kinds: Dictionary[String, int] = {}
		while sim.time < PLAY_LIMIT_SEC and not sim.done and not sim.dead:
			sim.step(DT, bot.input())
			for event: Dictionary in sim.events:
				kinds[String(event.kind)] = kinds.get(String(event.kind), 0) + 1
			sim.events.clear()
		print("[MD] %s bot seed %d: %s in %.1f s, health %d, ammo %d, kills %d/%d, items %d/%d, goals %s, events %s" % [
			"clumsy" if clumsy else "sharp", seed_value, "clear" if sim.done else ("dead" if sim.dead else "stuck"), sim.time, sim.health, sim.ammo, sim.kills, sim.foe_total(), sim.items,
			sim.item_total(), str(bot.goals), str(kinds)])
		var who := "%s bot, seed %d" % ["clumsy" if clumsy else "sharp", seed_value]
		_expect(sim.done, "%s: clears page 1 without god mode (%s at %.1f s, %s)" % [who, "dead" if sim.dead else "stuck", sim.time, str(sim.pos)])
		_expect(bot.goals.has("key") and bot.goals.back() == "exit", "%s: fetched Modkortet before the switch (%s)" % [who, str(bot.goals)])
		_expect(clumsy or sim.time <= page.par_sec, "%s: within the par time (%.1f s)" % [who, sim.time])
		_expect(kinds.get("hurt", 0) > 0 and kinds.get("kill", 0) > 0, "%s: the page fights back, and is fought" % who)


# ---- part 5: the real Main ----

var _resolved: Array = []


func _check_main() -> void:
	_profile.new_game()
	_save.new_game()
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await _frames(3)
	var session: Node = get_first_node_in_group(&"session")
	_encounters.resolved.connect(func(plan: Dictionary, result: Dictionary, rewards: Dictionary) -> void: _resolved.append([plan, result, rewards]))
	var likes: int = _profile.likes
	var points: int = _profile.points
	_profile.set_hp(_profile.max_hp - 3)
	var hp: int = _profile.hp
	# F10 starts the page through the EncounterManager, with its boot line
	var keys: Node = _main.get_node("DebugKeys")
	_expect(keys.run(&"mini"), "F10 starts fridge Doom on a quiet overworld")
	_expect(await _until(func() -> bool: return _encounters._banner.visible, 3.0) and _encounters._banner.text == Loc.text("mini_doom_boot"), "the transition reads the boot line (%s)" % _encounters._banner.text)
	var mode := await _mode()
	_expect(mode != null and mode.page_id == "p1" and mode.first_clear and mode.sim != null, "the mode runs page 1, for the first time")
	if mode == null:
		return
	_expect(mode.is_in_group(&"no_pause"), "it is in the group no_pause while it runs")
	_expect(mode.get_node("..") == _main.get_node("ModeHost"), "in the ModeHost, as every mode")
	await _frames(30)
	var walked: float = mode.sim.time
	_expect(walked > 0.3, "the sim runs on the physics tick (%.2f s)" % walked)
	# the pause key opens the fridge's own box, not the pause menu, even when it is let go within the frame (a quick tap in a browser)
	await _flick(&"btn_pause")
	await _frames(2)
	_expect(_dialogue.active and _box_text() == Loc.text("mini_doom_pause") and not paused, "the pause key opens Kylskåpet står på paus, and the tree runs on (%s)" % _box_text())
	var held: float = mode.sim.time
	await _frames(20)
	_expect(mode.sim.time == held, "the page stands still under the box")
	await _answer(0)
	await _frames(20)
	_expect(not _dialogue.active and mode.sim.time > held, "Fortsätt plays on")
	await _press(&"btn_pause")
	await _frames(2)
	await _answer(1)
	_expect(await _until(func() -> bool: return _resolved.size() == 1, 5.0), "Stäng av kylskåpet ends the encounter")
	if _resolved.size() == 1:
		var rewards: Dictionary = _resolved[0][2]
		_expect(rewards.outcome == "flee" and rewards.likes == 0 and rewards.points == 0 and not rewards.respawn, "as a flee that pays and costs nothing (%s)" % str(rewards))
	await _settle()
	_expect(_profile.likes == likes and _profile.points == points and _profile.hp == hp, "Likes, inlägg and HP are as they were")
	_expect(not _profile.has_flag(_flag()), "and the page is not cleared")
	# a death asks to start over or switch off
	_encounters.start({"kind": "mini", "mini_id": "MINI_DOOM"})
	mode = await _mode()
	if mode == null:
		return
	await _frames(5)
	mode.sim.health = 1
	mode.sim._hurt_player(5, -1)
	await _frames(3)
	_expect(_dialogue.active and _box_text() == Loc.text("mini_doom_dead"), "at 0 health Kylskåpet hängde sig (%s)" % _box_text())
	await _answer(0)
	await _frames(3)
	_expect(mode.attempts == 1 and mode.sim.health == _game.const_int("MD_HEALTH") and not mode.sim.dead and mode.phase == 0, "Starta om sidan starts the page over at full health")
	mode.sim._hurt_player(999, -1)
	await _frames(3)
	await _answer(1)
	_expect(await _until(func() -> bool: return _resolved.size() == 2, 5.0), "switching off after a death ends the encounter")
	if _resolved.size() == 2:
		var rewards: Dictionary = _resolved[1][2]
		_expect(rewards.outcome == "fail" and rewards.likes == 0 and not rewards.respawn, "as a fail that costs nothing and wakes nobody at the Kaffemaskin (%s)" % str(rewards))
	await _settle()
	_expect(_profile.likes == likes and _profile.hp == hp, "Likes and HP are as they were")
	# the first clear pays once, sets the flag and keeps the record
	var rank: int = _profile.rank
	var paid := await _clear()
	_expect(paid.get("outcome") == "clear" and paid.get("likes") == _game.const_int("MD_CLEAR_LIKES") and paid.get("points") == _game.const_int("MD_CLEAR_POINTS"), "the first clear pays MD_CLEAR_LIKES and MD_CLEAR_POINTS (%s)" % str(paid))
	await _settle()
	_expect(_profile.likes == likes + _game.const_int("MD_CLEAR_LIKES") and _profile.points == points + _game.const_int("MD_CLEAR_POINTS"), "into the profile (%d, %d)" % [_profile.likes, _profile.points])
	_expect(_profile.hp == hp or _profile.rank > rank and _profile.hp == _profile.max_hp, "with the HP untouched, unless the inlägg ranked the player up, which heals as always (%d, rank %d)" % [_profile.hp, _profile.rank])
	_expect(_profile.has_flag(_flag()), "the flag %s is set" % _flag())
	var records: Dictionary = session.mini_games.records
	_expect(records.has("mini_doom:p1") and int(records["mini_doom:p1"].clears) == 1 and float(records["mini_doom:p1"].best_sec) > 0.0, "and the record is kept (%s)" % str(records))
	var saved := _saved()
	_expect(saved.has("minigames") and saved.minigames.has("mini_doom:p1") and saved.get("flags", {}).get(_flag()) == true, "the autosave holds the record and the flag (%s)" % str(saved.get("minigames")))
	var first_best: float = records["mini_doom:p1"].best_sec
	# a replay pays nothing and shows the record
	likes = _profile.likes
	var again := await _clear(true)
	_expect(again.get("outcome") == "clear" and again.get("likes") == 0 and again.get("points") == 0, "a replay pays nothing (%s)" % str(again))
	await _settle()
	_expect(_profile.likes == likes and int(session.mini_games.records["mini_doom:p1"].clears) == 2, "and counts a second clear")
	_expect(float(session.mini_games.records["mini_doom:p1"].best_sec) <= first_best, "and the best time never gets worse")
	# the Konami cheat reaches the mode, and invincibility carries in
	_profile.set_flag(_profile.FLAG_INVINCIBLE)
	_encounters.start({"kind": "mini", "mini_id": "MINI_DOOM"})
	mode = await _mode()
	if mode != null:
		await _frames(3)
		_expect(mode.sim.god, "an invincible player starts the page in god mode")
		mode.sim.god = false
		mode.sim.health = 10
		_expect(mode.cheat_ready(), "the cheat may land while the page plays")
		mode.cheat_applied(true)
		_expect(mode.sim.god and mode.sim.health == _game.const_int("MD_HEALTH"), "and turns on god mode with full health")
		_expect(Rect2(Vector2.ZERO, Vector2(320, 180)).has_point(mode.cheat_spot()), "the flash lands on the screen")
		await _press(&"btn_pause")
		await _frames(2)
		await _answer(1)
		await _until(func() -> bool: return _resolved.size() == 5, 5.0)
		await _settle()
	_profile.set_flag(_profile.FLAG_INVINCIBLE, false)
	# the save: the section comes back, and a save from before it starts with no records
	session.mini_games.restore({})
	_expect(session.mini_games.records.is_empty(), "restore of nothing is no records")
	session.mini_games.restore(saved.minigames)
	_expect(int(session.mini_games.records["mini_doom:p1"].clears) == 1, "the section of a save comes back")
	session.mini_games.restore(null)
	_expect(session.mini_games.records.is_empty(), "a save with no section has no records")
	_main.queue_free()
	await _frames(2)


func _flag() -> String:
	return "mini_doom_p1_clear"


## Plays a page to its switch: the player is put in front of it and walks in. The tally waits for A. Returns the rewards.
func _clear(replay := false) -> Dictionary:
	var count := _resolved.size()
	_encounters.start({"kind": "mini", "mini_id": "MINI_DOOM"})
	var mode := await _mode()
	if mode == null:
		return {}
	_expect(mode.first_clear != replay, "the mode knows whether this is the first clear (%s)" % mode.first_clear)
	await _frames(3)
	var exit: Vector2i = mode.sim.map.cells_of("exit")[0]
	for way: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:  # the floor in front of the switch, facing it
		if mode.sim.map.kind(exit + way) == "floor":
			mode.sim.pos = Vector2(exit + way) + Vector2(0.5, 0.5)
			mode.sim.angle = Vector2(-way).angle()
	mode.input_source = func() -> Dictionary: return {"move": 1.0}
	_expect(await _until(func() -> bool: return mode._tally.visible, 3.0), "walking into the switch shows the tally")
	var text: String = (mode._tally.get_child(0) as Label).text
	_expect(text.begins_with(Loc.text("mini_doom_tally_title")) and text.contains(Loc.text("mini_doom_tally_par", {"time": mode.clock(mode.sim.map.par_sec)})), "the tally names the page cleared and its par (%s)" % text.replace("\n", " / "))
	_expect(text.contains(Loc.text("mini_doom_tally_best", {"time": ""}).strip_edges()) == replay, "and the record only once there is one")
	await _press(&"btn_a")
	_expect(_resolved.size() == count, "A within the guard does not end it")
	await _frames(40)
	await _flick(&"btn_a")
	_expect(await _until(func() -> bool: return _resolved.size() == count + 1, 5.0), "A on the tally ends the encounter")
	return _resolved.back()[2] if _resolved.size() == count + 1 else {}


## The running mode once the transition is over, or null.
func _mode() -> Node:
	var ok := await _until(func() -> bool: return _encounters.mode_node != null and _encounters.mode_node.get("sim") != null and not _encounters._holding_line, 6.0)
	_expect(ok, "the mini-game mode starts")
	return _encounters.mode_node if ok else null


func _settle() -> void:
	await _until(func() -> bool: return not _encounters.running, 5.0)
	await _frames(2)


func _saved() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_save.path))
	return parsed if parsed is Dictionary else {}


func _box_text() -> String:
	return String(_dialogue._box.get_node("%Text").text)


## Answers the open question with its option `index`: A types the text out, down moves the cursor, A picks.
func _answer(index: int) -> void:
	var box: Node = _dialogue._box
	var guard := 0
	while box.state != 3 and guard < 30:
		await _press(&"btn_a")
		guard += 1
	for i in index:
		await _press(&"btn_down")
	await _press(&"btn_a")
	await _frames(2)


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


## A key pressed and let go within one frame, as a quick tap in a browser or a play test's key press arrives.
func _flick(action: StringName) -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
	await process_frame
