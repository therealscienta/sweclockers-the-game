# res://tools/check_s16.gd
extends SceneTree
## Headless S16 check: the Moderator (docs/GDD-tech.md section 23). Run: godot --headless --fixed-fps 60 --path . --script res://tools/check_s16.gd
## Part `notice` lays out the ban notice as the engine does and holds every line to the panel: it keeps the margin on both sides (a line of
## "Avstängningen gäller tills du nått" once ran 12 px past the right edge) and no line sits on another. Part `data` holds the tables to the design: the two derail doors (the fronts of O1 and O2 on the map), the landing tiles of
## data/derail_landings.csv and the spawn tiles they give (on floor in Övriga's town, 8 steps from where the player lands), the encounter row,
## the ban mode, the constants, his pace and every text key. Part `fair` runs whole chases on the real
## map with the real Overworld and Moderator and the real constants, from both buildings: a straight run to either way out (every
## shortest path, sampled) gets away with MOD_ESCAPE_MARGIN tiles to spare, a player who stands still is caught within 3.5 s, and one who
## circles a block or runs away from him is caught or kept on his heels. Part `flow` plays it through `Main` with real input and dialogue: the warning, the first visit to each house being free,
## the throw-out and the locked house, a text box that freezes him, the catch and the ban (its cost and the wake-up), the escapes (the
## first pays 30 Points, the second nothing), the Konami case, a save during a chase, and Stortrollet's door (1.3.0): the first time there
## he stops the player, warned or not, chases them from O3's landing and bans a catch for its own reason, and after it the door is a door.
## Each part adds its name when it reaches its last
## line, so a script error inside one cannot end the run with a PASS. The checks use their own save file (user://check_s16.json).
## Prints "S16 CHECK PASS" (exit 0), or every failure (exit 1). Waits count game seconds, so --fixed-fps is optional.

## Sums the process delta; without --fixed-fps a headless frame is not 1/60 s.
class Clock extends Node:
	var seconds := 0.0

	func _process(delta: float) -> void:
		seconds += delta


const SAVE_PATH := "user://check_s16.json"
const PARTS: Array[String] = ["data", "notice", "fair", "flow"]
const STAND := ".ZIPR"
const DIRS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
const ACTIONS := {Vector2i.UP: &"btn_up", Vector2i.DOWN: &"btn_down", Vector2i.LEFT: &"btn_left", Vector2i.RIGHT: &"btn_right"}
const KEYS: Array[String] = [
	"mod_name", "mod_warning", "mod_moved", "mod_bark_1", "mod_bark_2", "mod_bark_3", "thread_locked_mod", "thread_o1_title_locked",
	"thread_o2_title_locked", "mod_escape_building", "mod_escape_road", "mod_escape_reward", "mod_catch", "ban_title", "ban_reason",
	"ban_until", "ban_cost", "mod_invincible", "npc_ovriga_stammisen_hint_derail", "mod_guard_o3", "thread_o3_title_locked", "ban_reason_o3",
	"ban_cost_free",
]
const CONSTANTS := {
	"MOD_SPAWN_STEPS": 8.0, "MOD_WAIT_SEC": 0.6, "MOD_STEP_SEC": 0.30, "MOD_SPEEDUP_SEC": 3.0, "MOD_SPEEDUP_STEP": 0.01,
	"MOD_STEP_MIN_SEC": 0.22, "MOD_BAN_LIKES_PCT": 0.40, "MOD_BAN_LIKES_CAP": 120.0, "MOD_ESCAPE_POINTS": 30.0, "MOD_ESCAPE_MARGIN": 5.0,
}
## The two houses whose front doors derail (docs/GDD-tech.md section 28): a player thrown out of one can get away through the other's door, or O3's.
const THREADS: Array[String] = ["O1", "O2"]
## O3's front is a plain door, the third way into a building.
const THIRD := "O3"
## The house the Moderator guards (1.3.0): its front is a plain door with a landing tile, and the first time there he stops the player and
## chases them from that landing as from a derail house's.
const GUARDED: Array[String] = ["O3"]
## The fewest of his steps between where he appears and the tile in front of any door of the town: a door is never his.
const SPAWN_DOOR_GAP := 4
## How many of the shortest walks to each way out the `fair` part plays (the rest of them are the same walk with the turns elsewhere).
const SAMPLE := 40
## A loop round the north block of Övriga's town on the map (the street below the signs, the lane between the blocks, the margin above):
## the player circles it and he must still catch them.
const LOOP_X: Array[int] = [3, 10]
const LOOP_Y: Array[int] = [3, 8]

var _failures: PackedStringArray = []
var _marks: Array[String] = []
var _clock := Clock.new()
# Classes that use an autoload are not named: a --script file compiles before the autoloads exist.
var _game: Node
var _profile: Node
var _save: Node
var _dialogue: Node
var _em: Node
var _all: Dictionary[String, RoomData] = {}
var _map: RoomData
var _moderator_script: GDScript
var _ow: Node
var _main: Node
var _session: Node
var _hud: Control
var _director: Node
var _audio: Node
var _sounds: Array[String] = []
var _ended: Array[String] = []
var _blocked: Array[String] = []
var _started := 0
var _wild := 0  ## wild fights the fair chases' overworld requested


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
	_audio.set("persist", false)
	_save.path = SAVE_PATH
	_cleanup()
	_all = RoomData.load_all()
	_map = _all["MAP"]
	_moderator_script = load("res://scripts/modes/moderator.gd")
	_check_data()
	_marks.append("data")
	await _check_notice()
	_marks.append("notice")
	await _check_fair()
	_marks.append("fair")
	await _check_flow()
	_marks.append("flow")
	_cleanup()
	if _marks != PARTS:
		_failures.append("a part ended early (marks: %s)" % ", ".join(_marks))
	if _failures.is_empty():
		print("S16 CHECK PASS")
		quit(0)
	else:
		for f in _failures:
			printerr("S16 CHECK FAIL: ", f)
		quit(1)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)


# ---- the map's side ----

## {door, landing, facing} of a derail house or the house he guards: its front door on the map (a `derail` row, or a `house` one for O3),
## and where a player thrown out of it lands (data/derail_landings.csv). Empty when it has none.
func _front(id: String) -> Dictionary:
	var landings := RoomData.load_derail_landings()
	for t: Vector2i in _map.doors:
		var door: Dictionary = _map.doors[t]
		if door.kind == ("house" if id in GUARDED else "derail") and door.to == id and landings.has(id):
			return {"door": t, "landing": landings[id].tile, "facing": landings[id].facing}
	return {}


## The front doors of the house `house` on the map (one tile each, as a list of goals).
func _escape_doors_to(house: String) -> Array[Vector2i]:
	var doors: Array[Vector2i] = []
	for t: Vector2i in _map.doors:
		if _map.doors[t].to == house and _map.region_at(t) == "O":
			doors.append(t)
	return doors


## The doors of Övriga's town that lead into a house the player can get away into from the house `id`: the other two of O1, O2 and O3.
func _escape_doors(id: String) -> Array[Vector2i]:
	var doors: Array[Vector2i] = []
	for t: Vector2i in _map.doors:
		var door: Dictionary = _map.doors[t]
		if _map.region_at(t) == "O" and door.kind in ["house", "derail"] and door.gate == "" and door.to in THREADS + [THIRD] and door.to != id:
			doors.append(t)
	return doors


func _other(id: String) -> String:
	return THREADS[1] if id == THREADS[0] else THREADS[0]


## A tile the player can walk on in the map: floor with nothing on it. A door is never one (the other building's is a goal).
func _player_open(at: Vector2i) -> bool:
	return STAND.contains(_map.glyph(at)) and not _map.objects.has(at) and not _map.doors.has(at)


## The walkable tiles outside the town `area` that touch it: the first tile of the road, where the Moderator stops moderating.
func _road_goals(area: String) -> Array[Vector2i]:
	var goals: Array[Vector2i] = []
	for y in _map.rows:
		for x in _map.cols:
			var t := Vector2i(x, y)
			if _map.region_at(t) != area:
				continue
			for dir in DIRS:
				var near := t + dir
				if _map.region_at(near) != area and _player_open(near) and not goals.has(near):
					goals.append(near)
	return goals


## Steps from every tile the player can walk to the nearest of `goals` (a breadth-first search from the goals).
func _field(goals: Array[Vector2i]) -> Dictionary[Vector2i, int]:
	var dist: Dictionary[Vector2i, int] = {}
	var queue: Array[Vector2i] = []
	for goal in goals:
		dist[goal] = 0
		queue.append(goal)
	var head := 0
	while head < queue.size():
		var at := queue[head]
		head += 1
		for dir in DIRS:
			var near := at + dir
			if not dist.has(near) and _player_open(near):
				dist[near] = dist[at] + 1
				queue.append(near)
	return dist


## Every shortest walk from `from` to the nearest goal of `field`, as the tiles after `from` (at most `cap` of them).
func _paths(from: Vector2i, field: Dictionary[Vector2i, int], cap := 3000) -> Array[Array]:
	var out: Array[Array] = []
	if field.has(from):
		_extend(from, field, [], out, cap)
	return out


func _extend(at: Vector2i, field: Dictionary[Vector2i, int], walk: Array, out: Array[Array], cap: int) -> void:
	if out.size() >= cap:
		return
	if field[at] == 0:
		out.append(walk.duplicate())
		return
	for dir in DIRS:
		var near := at + dir
		if field.get(near, -1) == field[at] - 1:
			walk.append(near)
			_extend(near, field, walk, out, cap)
			walk.pop_back()


## `count` of the walks, evenly spread over the list (the first and the last are always in).
func _sample(paths: Array[Array], count: int) -> Array[Array]:
	if paths.size() <= count:
		return paths
	var out: Array[Array] = []
	for i in count:
		out.append(paths[roundi(float(i) * float(paths.size() - 1) / float(count - 1))])
	return out


# ---- part 1: data ----

func _check_data() -> void:
	for key in CONSTANTS:
		_expect(_game.constants.has(key) and is_equal_approx(_game.const_float(key), CONSTANTS[key]), "%s is %s in constants.csv" % [key, CONSTANTS[key]])
	_expect(_game.constants.has("MOD_SWING_SEC") and _game.const_float("MOD_SWING_SEC") > 0.0, "MOD_SWING_SEC (the hammer is up for a moment) is in constants.csv")
	_expect(is_equal_approx(float(RoomData.TILE) / _game.const_float("OW_SPEED"), 0.25), "the player's pace the design counts in is 0.25 s a tile (OW_SPEED 64)")
	# the two derail doors
	var derail := 0
	for id in _all:
		for t in _all[id].doors:
			var door: Dictionary = _all[id].doors[t]
			if door.kind != "derail":
				_expect(not String(door.label).begins_with("thread_link_derail"), "%s %s: a derail label belongs to a derail door" % [id, t])
				continue
			derail += 1
			_expect(id == "MAP" and door.to in THREADS and _all[id].houses.has(door.to) and _all[id].houses[door.to].door == t, "%s %s: a derail door is the front door of O1 or O2 on the map" % [id, t])
			_expect(_all[id].glyph(t) == "D" and _all[id].doors[t].gate == "", "%s %s: a derail door is a D tile with no gate" % [id, t])
			var back: RoomData = _all[door.to]
			_expect(back.doors.has(door.to_tile) and back.doors[door.to_tile].kind == "house" and back.doors[door.to_tile].to == id and back.doors[door.to_tile].to_tile == t, "%s %s: its partner is the way out of the house, which points back" % [id, t])
	_expect(derail == 2, "two doors have the kind derail (%d)" % derail)
	# the landing tiles and the spawn tiles they give
	var landings := RoomData.load_derail_landings()
	_expect(landings.size() == 3 and landings.has("O1") and landings.has("O2") and landings.has("O3"), "data/derail_landings.csv has a row for O1, O2 and O3 (%s)" % str(landings))
	_expect(RoomData.load_derail_landings("res://tools/fixtures/none/").is_empty(), "a data folder with no derail_landings.csv has no chases")
	_expect(FileAccess.file_exists("res://data/derail_landings.csv.import"), "derail_landings.csv has its keep stub")
	_expect(not FileAccess.file_exists("res://data/mod_spawns.csv"), "mod_spawns.csv is gone: his spawn tile is found from the landing")
	for id in THREADS + GUARDED:
		var front := _front(id)
		_expect(not front.is_empty(), "%s has a front door onto the map and a landing" % id)
		if front.is_empty():
			continue
		var landing: Vector2i = front.landing
		_expect(_player_open(landing) and _map.region_at(landing) == "O" and front.facing == Vector2i.DOWN, "%s: the player lands on floor in Övriga's town, facing down (%s)" % [id, landing])
		_expect(landing != front.door + Vector2i.DOWN, "%s: and not in front of the door that is locked (%s)" % [id, landing])
		var spawn: Vector2i = _moderator_script.spawn_for(_map, landing, "O", _game.const_int("MOD_SPAWN_STEPS"))
		_expect(_map.region_at(spawn) == "O" and STAND.contains(_map.glyph(spawn)) and not _map.objects.has(spawn) and not _map.doors.has(spawn), "%s: his spawn tile %s is floor in Övriga's town with nothing on it" % [id, spawn])
		var mod = _moderator_script.new()
		mod.begin(_map, spawn, "O")
		var steps: int = mod.distance(spawn, landing)
		_expect(steps == _game.const_int("MOD_SPAWN_STEPS"), "%s: he appears %d steps from where the player lands, MOD_SPAWN_STEPS" % [id, steps])
		# never in a doorway: every door of the town has at least SPAWN_DOOR_GAP of his steps between it and where he appears
		var from_spawn: Dictionary[Vector2i, int] = mod.distances_from(spawn)
		for door_at: Vector2i in _map.doors:
			if _map.region_at(door_at) != "O":
				continue
			var gap := 999
			for dir in DIRS:
				gap = mini(gap, from_spawn.get(door_at + dir, 999))
			_expect(gap >= SPAWN_DOOR_GAP, "%s: he appears %d steps from the door at %s, at least %d" % [id, gap, door_at, SPAWN_DOOR_GAP])
		mod.free()
		_expect(not _escape_doors(id).is_empty(), "%s: there is another unlocked house in the town to get away into" % id)
		_expect(Loc.has("thread_%s_title" % id.to_lower()) and Loc.has("thread_%s_title_locked" % id.to_lower()), "%s: the thread has a title and a locked title" % id)
		_expect(_map.objects.values().any(func(o: Dictionary) -> bool: return o.id == "sign_" + id.to_lower()), "%s: its door has a sign on the map (sign_%s)" % [id, id.to_lower()])
		if id in GUARDED:
			_expect(_map.glyph(front.door) == "D" and _map.doors[front.door].gate == "", "%s: the door he guards is a plain D tile with no gate" % id)
			_expect(Loc.has("mod_guard_" + id.to_lower()) and Loc.has("ban_reason_" + id.to_lower()), "%s: he has a line for its door and a ban reason for a catch from it" % id)
	# the encounter row, the ban mode and the text
	var rows: Array = _em.rows_for("MOD")
	_expect(rows.size() == 1 and rows[0].kind == "mod" and rows[0].enemy_id == "moderator" and rows[0].level == 1 and rows[0].mode == "ban", "encounters.csv has the row MOD,mod,moderator,1,1,ban (%s)" % str(rows))
	var plan: Dictionary = _em.resolve({"kind": "mod", "zone_id": "MOD"})
	_expect(plan.get("mode") == "ban" and plan.get("kind") == "mod", "the manager plans a ban for the request {kind: mod, zone_id: MOD} (%s)" % str(plan))
	var scene := load("res://scenes/modes/ban.tscn") as PackedScene
	_expect(scene != null, "scenes/modes/ban.tscn exists")
	if scene != null:
		var node := scene.instantiate()
		_expect(node.has_method(&"begin") and node.has_signal(&"finished"), "the ban mode has begin(ctx) and finished(result)")
		node.free()
	for key in KEYS:
		_expect(Loc.has(key), "the text %s exists" % key)
	_expect(Loc.text("mod_name") == "Moderatorn", "the speaker is Moderatorn")
	_expect(Loc.text("npc_ovriga_stammisen_hint_derail").contains("Moderatorn"), "Stammisen's derail hint names the Moderator")
	# the sprite: four walks of two frames and a swing of one, 16x24 (the cohesion pass of 23 Oct)
	for anim in ["walk_d", "walk_u", "walk_l", "walk_r", "swing"]:
		var frames := 1 if anim == "swing" else 2
		var texture := Art.moderator(anim)
		_expect(texture != null and texture.get_height() == 24 and texture.get_width() == 16 * frames, "%s of the Moderator is 16x24 with %d frame(s)" % [anim, frames])
	# his pace
	_expect(is_equal_approx(_moderator_script.step_sec_at(0.0), 0.30) and is_equal_approx(_moderator_script.step_sec_at(2.9), 0.30) and is_equal_approx(_moderator_script.step_sec_at(3.0), 0.29), "he starts at 0.30 s a tile and gets 0.01 s faster every 3 s")
	_expect(_moderator_script.step_sec_at(14.9) > 0.25 and _moderator_script.step_sec_at(18.0) < 0.25 and is_equal_approx(_moderator_script.step_sec_at(15.0), 0.25), "he is slower than the player until about 15 s and faster after 18 s")
	_expect(is_equal_approx(_moderator_script.step_sec_at(60.0), 0.22) and is_equal_approx(_moderator_script.step_sec_at(600.0), 0.22), "and no faster than 0.22 s a tile")
	# the cost of a ban: more than a defeat's
	_expect(_em.ban_cost(100) == 40 and _em.ban_cost(20) == 8 and _em.ban_cost(2) == 0 and _em.ban_cost(900) == 120, "a ban costs 40 percent of the Likes held, at most 120 (%d, %d, %d, %d)" % [_em.ban_cost(100), _em.ban_cost(20), _em.ban_cost(2), _em.ban_cost(900)])
	_expect(_em.defeat_cost(100) == 25 and _em.defeat_cost(900) == 60, "a battle defeat still costs 25 percent, at most 60")
	var lose: Dictionary = _em.rewards_for({"kind": "mod", "mode": "ban"}, {"likes": 200}, {"outcome": "lose", "tier": "", "hp": 1, "likes_delta": 0, "points_delta": 0, "items_gained": [], "items_lost": []})
	_expect(lose.likes == -80 and lose.points == 0 and lose.respawn, "the manager takes 80 of 200 Likes for a ban, no Points, and wakes the player (%s)" % str(lose))
	var free: Dictionary = _em.rewards_for({"kind": "mod", "mode": "ban", "free": true}, {"likes": 200}, {"outcome": "lose", "tier": "", "hp": 1, "likes_delta": 0, "points_delta": 0, "items_gained": [], "items_lost": []})
	_expect(free.likes == 0 and free.points == 0 and free.respawn, "a free ban (the chase from a guarded door) takes no Likes and still wakes the player (%s)" % str(free))
	_expect(_em.ban_likes({"kind": "mod", "free": true}, 200) == 0 and _em.ban_likes({"kind": "mod"}, 200) == 80, "and the notice is told the same number")
	# the sounds: a row for every event the director plays, every target a sound of the table
	var routes := {}
	for row in CsvTable.rows("res://data/audio_routes.csv"):
		routes["%s/%s" % [row.kind, row.key]] = String(row.target)
	for key in ["event/mod_chase_start", "event/mod_chase_end", "event/mod_ban", "start/mod", "mode/ban", "mode/chase"]:
		_expect(routes.has(key), "audio_routes.csv has the row %s" % key)
	_expect(routes.get("start/mod", "x") == "" and routes.get("mode/ban", "x") == "", "the ban's start flash and notice are silent on purpose: the hammer (mod_ban) is the sound")
	# the loop of the fair part stands on floor of the town
	for t in _loop():
		_expect(_player_open(t) and _map.region_at(t) == "O", "the loop tile %s is floor in Övriga's town" % t)


# ---- part 1b: the ban notice fits its panel ----

## The ban notice with the most Likes in its cost line, laid out by the engine: no line is wider than the panel less its margins and no line
## sits on another or on the panel's bottom edge.
func _check_notice() -> void:
	await _check_notice_with("ban_reason", false)
	for id in GUARDED:  # a catch after a guarded door is free, and its cost line says so
		await _check_notice_with("ban_reason_" + id.to_lower(), true)


## The notice with the reason `reason` (the ctx key a catch passes; the derail one when it has none), free or at the most it costs.
func _check_notice_with(reason: String, free: bool) -> void:
	var scene := load("res://scenes/modes/ban.tscn") as PackedScene
	var node = scene.instantiate()
	root.add_child(node)
	node.begin({"ban_likes": 120, "hp": 1} if reason == "ban_reason" else {"ban_likes": 0, "hp": 1, "reason": reason, "free": free})
	await process_frame
	var panel: Rect2 = node.PANEL
	var margin: float = node.MARGIN
	var labels: Array[Label] = []
	_labels_under(node, labels)
	_expect(labels.size() == 5, "the ban notice has five labels: the heading, the reason, how long, the cost and the arrow (%d)" % labels.size())
	_expect(labels.any(func(l: Label) -> bool: return l.text == Loc.text(reason)), "the notice gives the reason %s" % reason)
	var cost := Loc.text("ban_cost_free") if free else Loc.text("ban_cost", {"likes": 120})
	_expect(labels.any(func(l: Label) -> bool: return l.text == cost), "and the cost '%s'" % cost)
	var rects: Array[Rect2] = []
	for label in labels:
		var wide := label.get_minimum_size().x
		if label.get_parent() is ColorRect:  # the heading is centred on its bar
			_expect(wide <= label.get_parent().size.x, "the heading '%s' fits its bar (%.0f of %.0f px)" % [label.text, wide, label.get_parent().size.x])
			continue
		var rect := Rect2(label.position, label.get_minimum_size())
		_expect(rect.end.x <= panel.size.x - margin or label.text == char(0x2193), "'%s' ends %.0f px from the panel's right edge, at least %.0f (%d characters)" % [label.text.replace("\n", " / "), panel.size.x - rect.end.x, margin, label.text.length()])
		_expect(rect.end.y <= panel.size.y - 8.0, "'%s' ends inside the panel's bottom edge (%.0f of %.0f)" % [label.text.replace("\n", " / "), rect.end.y, panel.size.y])
		for other in rects:
			_expect(not rect.intersects(other), "'%s' does not sit on another line" % label.text.replace("\n", " / "))
		rects.append(rect)
	node.queue_free()
	await process_frame


func _labels_under(node: Node, out: Array[Label]) -> void:
	for child in node.get_children():
		if child is Label:
			out.append(child)
		_labels_under(child, out)


# ---- part 2: a fair chase ----

## The tiles of a rectangle loop round the north block of the town, clockwise from its top left.
func _loop() -> Array[Vector2i]:
	var loop: Array[Vector2i] = []
	for x in range(LOOP_X[0], LOOP_X[1] + 1):
		loop.append(Vector2i(x, LOOP_Y[0]))
	for y in range(LOOP_Y[0] + 1, LOOP_Y[1] + 1):
		loop.append(Vector2i(LOOP_X[1], y))
	for x in range(LOOP_X[1] - 1, LOOP_X[0] - 1, -1):
		loop.append(Vector2i(x, LOOP_Y[1]))
	for y in range(LOOP_Y[1] - 1, LOOP_Y[0], -1):
		loop.append(Vector2i(LOOP_X[0], y))
	return loop


## One overworld of the real data that the check steps by hand (`_process` with a fixed delta), so a whole chase takes no frames.
func _fair_world() -> void:
	_ow = (load("res://scenes/modes/overworld.tscn") as PackedScene).instantiate()
	root.add_child(_ow)
	_ow.process_mode = Node.PROCESS_MODE_DISABLED
	await process_frame
	_ow.derail_warned = func() -> bool: return true
	_ow.ride_check = func() -> bool: return true  # V8: the Turbostolen is on for every chase below, which must still be run on foot (`rode`)
	_ow.chase_ended.connect(func(how: String) -> void: _ended.append(how))


## Throws the player out of the thread `id` and lets `policy` (it answers the direction of the next step from the overworld; ZERO stands
## still) play until the chase ends or `seconds` pass. {end, time, closest, outside}: how it ended ("" when it did not), when, the fewest
## steps between the two at any step of either, and whether he ever stood on a door, an object, outside the town or on a tile the player
## could not. The player's steps run as a held key does in the game: the time a step ends past its tile carries into the next.
func _chase(id: String, policy: Callable, seconds: float) -> Dictionary:
	await _throw_out(id)
	var dt := 1.0 / 60.0
	var t := 0.0
	var closest := 999
	var outside := false
	var seen: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(-1, -1)]
	var rode := false
	while t < seconds and _ended.is_empty():
		var carry: float = _ow._step_t + dt - _ow._step_sec if _ow._stepping else -1.0
		_ow._process(dt)
		t += dt
		if _ow.chasing:
			rode = rode or _ow.riding() or _ow._stepping and _ow._step_sec != 0.25
			var m = _ow.chase
			if m.tile != seen[0] or _ow.tile != seen[1]:
				seen = [m.tile, _ow.tile]
				closest = mini(closest, m.distance(m.tile, _ow.tile))
				outside = outside or _map.region_at(m.tile) != "O" or _map.doors.has(m.tile) or _map.objects.has(m.tile) or not STAND.contains(_map.glyph(m.tile))
		if not _ended.is_empty():
			break
		if not _ow._stepping and not _ow.locked and not _ow.is_fading():
			var dir: Vector2i = policy.call(_ow)
			if dir != Vector2i.ZERO and _ow._try_step(dir) and carry >= 0.0:
				_ow._step_t = carry
	return {"end": _ended[0] if not _ended.is_empty() else "", "time": t, "closest": closest, "outside": outside, "rode": rode, "player": _ow.tile, "mod": _ow.chase.tile if is_instance_valid(_ow.chase) else Vector2i(-1, -1)}


## Puts the player on the map at the front door of the derail house `id` as if the Moderator had just moved their post, and throws
## them out to the landing. A chase still running ends first ("cancelled"), before the new one counts.
func _throw_out(id: String) -> void:
	var front := _front(id)
	_ow.start("MAP", front.door + Vector2i.DOWN, Vector2i.UP)
	_ow._derail_door = _map.doors[front.door]
	_ow._derail_tile = front.door
	_ended.clear()
	await _ow.throw_out()


## A policy that walks `path` (the tile the player starts on, then the ones after it) one step at a time.
func _walk(path: Array) -> Callable:
	return func(ow: Node) -> Vector2i:
		var at := path.find(ow.tile)
		if at < 0:
			return Vector2i.ZERO
		return path[at + 1] - ow.tile if at + 1 < path.size() else Vector2i.ZERO


## A player who never stops is caught too: he walks to the tile they are stepping onto and is the faster one after 18 s, so a runner is
## caught some seconds after that (a laps-for-ever runner was possible while he aimed at the tile they were leaving). He stays on floor
## of the town the whole way.
func _caught_running(result: Dictionary) -> bool:
	return not result.outside and result.end == "caught" and result.time <= 60.0


func _check_fair() -> void:
	await _fair_world()
	# A zone that covers his whole town (the `all` of docs/GDD-tech.md section 27) never rolls a fight while he chases: the guard in the
	# overworld's step is what keeps a chase fair, so the check lays such a zone over town O and turns the chance up.
	_wild = 0
	var town: Rect2i
	for region: Dictionary in _map.regions:
		if region.area == "O":
			town = region.rect
	var live: RoomData = _ow._rooms["MAP"]
	live.zones.append({"rect": town, "mode": RoomData.ZONE_ALL, "id": "CHECK_ALL", "area": "O", "scale": 1.0})
	_ow.chance_mult = 1000.0
	_ow.encounter_requested.connect(func(_plan: Dictionary) -> void: _wild += 1)
	var margin: int = _game.const_int("MOD_ESCAPE_MARGIN")
	var loop := _loop()
	for id in THREADS + GUARDED:
		var front := _front(id)
		var landing: Vector2i = front.landing
		var door_goals := _escape_doors(id)
		# every way out is fair by itself, so the chase can end inside either of the other houses as well as on the road
		var ways: Array = [["building", "nearest house", door_goals]]
		for house in THREADS + [THIRD]:
			if house != id:
				ways.append(["building", "house " + house, _escape_doors_to(house)])
		ways.append(["road", "road", _road_goals("O")])
		for way in ways:
			var paths := _sample(_paths(landing, _field(way[2])), SAMPLE)
			_expect(not paths.is_empty(), "%s: there is a way out to the %s" % [id, way[1]])
			var worst := 999
			var bad := 0
			for path in paths:
				var result: Dictionary = await _chase(id, _walk([landing] + path), 30.0)
				worst = mini(worst, result.closest)
				if result.end != way[0] or result.closest < margin or result.outside or result.rode:
					bad += 1
			_expect(bad == 0, "%s: a straight run to the %s wins by %d tiles on every walk (%d of %d failed, closest %d)" % [id, way[1], margin, bad, paths.size(), worst])
			print("[S16] %s to the %s: %d walks played, the closest he came was %d tiles" % [id, way[1], paths.size(), worst])
		# standing still
		var still: Dictionary = await _chase(id, func(_ow: Node) -> Vector2i: return Vector2i.ZERO, 20.0)
		_expect(still.end == "caught" and still.time <= 3.5, "%s: a player who stands still is caught within 3.5 s (%s after %.2f s)" % [id, still.end, still.time])
		_expect(still.time >= _game.const_float("MOD_WAIT_SEC") + _game.const_float("MOD_STEP_SEC") * float(_game.const_int("MOD_SPAWN_STEPS") - 1), "%s: and not before he has walked there (%.2f s)" % [id, still.time])
		_expect(not still.outside, "%s: and he stayed on floor of the town the whole way" % id)
		_expect(not still.rode, "%s: and a player with the Turbostolen on never rolled in a chase, which is tuned against 0.25 s a tile (V8)" % id)
		print("[S16] %s: standing still is caught after %.2f s" % [id, still.time])
		# circling the plaza
		var to_loop := _field(loop)
		var around := func(ow: Node) -> Vector2i:
			var at := loop.find(ow.tile)
			if at >= 0:
				return loop[(at + 1) % loop.size()] - ow.tile
			for dir in DIRS:  # first to the loop by the shortest way
				if to_loop.get(ow.tile + dir, 999) < to_loop.get(ow.tile, 999):
					return dir
			return Vector2i.ZERO
		var circled: Dictionary = await _chase(id, around, 120.0)
		_expect(_caught_running(circled), "%s: a player who circles the block is caught within 60 s (%s after %.1f s, player %s, he %s, closest %d)" % [id, circled.end, circled.time, circled.player, circled.mod, circled.closest])
		print("[S16] %s: circling the block ends %s after %.1f s, closest %d" % [id, circled.end, circled.time, circled.closest])
		# running away from him, one step at a time, into whichever neighbour is farthest from him
		var flee := func(ow: Node) -> Vector2i:
			var best := Vector2i.ZERO
			var best_d := -1
			for dir in DIRS:
				var near: Vector2i = ow.tile + dir
				if _player_open(near) and near != ow.chase.tile and _map.region_at(near) == "O":
					var d: int = ow.chase.distance(ow.chase.tile, near)
					if d > best_d:
						best_d = d
						best = dir
			return best
		var fled: Dictionary = await _chase(id, flee, 120.0)
		_expect(_caught_running(fled), "%s: a player who only runs away from him is caught within 60 s (%s after %.1f s, player %s, he %s, closest %d)" % [id, fled.end, fled.time, fled.player, fled.mod, fled.closest])
		print("[S16] %s: running away ends %s after %.1f s, closest %d" % [id, fled.end, fled.time, fled.closest])
	_expect(_wild == 0, "no chase rolled a wild fight although a zone covered the town (%d requests)" % _wild)
	var from := Vector2i(-1, -1)
	for y in range(town.position.y, town.end.y):
		for x in range(town.position.x, town.end.x):
			var t := Vector2i(x, y)
			if from.x < 0 and live.glyph(t) == "." and live.glyph(t + Vector2i.RIGHT) == "." and not live.zone_at(t + Vector2i.RIGHT).is_empty() and not live.objects.has(t + Vector2i.RIGHT):
				from = t
	_ow.start("MAP", from, Vector2i.RIGHT)  # the same zone rolls when nobody chases (so the check above could have failed)
	_ow._roller.grace = 0
	_ow._roller.cooldown = 0
	_ow._roller.zone_steps = _game.const_int("ENC_PITY_STEPS") - 1
	_ow.locked = false  # the title banner of the room has it locked
	_ow._try_step(Vector2i.RIGHT)
	for i in 30:
		_ow._process(1.0 / 60.0)
	_expect(_wild == 1, "and a step in it with no chase does (%d requests)" % _wild)
	_ow.encounter_finished()
	_ow.chance_mult = 1.0
	# he waits before his first step
	await _throw_out("O1")
	var spawn: Vector2i = _ow.chase.tile
	for i in 30:  # 0.5 s
		_ow._process(1.0 / 60.0)
	_expect(_ow.chase.tile == spawn and not _ow.chase.is_moving(), "he stands still for MOD_WAIT_SEC after he appears")
	for i in 20:  # to 0.83 s: in the middle of his first step
		_ow._process(1.0 / 60.0)
	_expect(_ow.chase.is_moving() and _ow.chase.tile == spawn, "and then walks, a tile taking him 0.30 s")
	# a text box, a menu or a fade has the overworld locked: his clock stops and he stays put
	_ow.locked = true
	var at: Vector2 = _ow.chase.position
	var before: float = _ow.chase.time
	for i in 120:
		_ow._process(1.0 / 60.0)
	_expect(_ow.chase.position == at and is_equal_approx(_ow.chase.time, before), "while the overworld is locked he stands where he is and his clock stops")
	_ow.locked = false
	_ow.start("O1", Vector2i(10, 9), Vector2i.UP)
	_expect(not _ow.chasing and _ow.chase == null, "entering any room ends a chase")
	_ow.queue_free()
	await process_frame


# ---- part 3: the game ----

func _check_flow() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await _frames(3)
	_ow = _main.get_node("ModeHost").get_child(0)
	_hud = _main.get_node("Ui/Hud")
	_session = get_first_node_in_group(&"session")
	_director = _main.get_node("AudioDirector")
	_audio.sfx_played.connect(func(id: StringName, _pitch: float) -> void: _sounds.append(String(id)))
	_ended.clear()
	_blocked.clear()
	_ow.chase_ended.connect(func(how: String) -> void: _ended.append(how))
	_ow.door_blocked.connect(func(gate: String) -> void: _blocked.append(gate))
	_em.started.connect(func(_plan: Dictionary) -> void: _started += 1)
	var p := _profile
	_expect(_session != null and _session.moderation != null and not p.has_flag("mod_warned"), "a new game: the Session has the Moderation and nobody has been warned")
	_expect(_main.get_child(_main.get_child_count() - 1) == _session, "the Session is still the last child of Main")
	_expect(_ow.chase == null and not _ow.chasing, "no chase in a new game")
	p.add_likes(200 - p.likes)  # 200 Likes whatever START_LIKES is: a ban costs 40 percent, 80
	p.set_rest("O1", 2, 2, Vector2i.UP)  # the Kaffemaskin of O1 is the last one used
	p.set_flag("item_key_turbostol")  # V8: the player has the Turbostolen and it is on for the whole flow; a chase is still on foot
	p.set_flag("ride_on")
	_expect(p.likes == 200, "200 Likes to start with (%d)" % p.likes)

	var o1 := _front("O1")
	var o2 := _front("O2")

	# 1: the first time in at the front door of O1 works, and the Moderator warns
	await _enter("O1")
	await _wait_for(func() -> bool: return _dialogue.active)
	_expect(_ow.room.id == "O1" and _ow.tile == Vector2i(10, 9), "the first front door works as a door: the player is in O1 (%s %s)" % [_ow.room.id, _ow.tile])
	_expect(p.has_flag("mod_warned") and _box_text() == Loc.text("mod_warning") and _speaker() == "Moderatorn", "and the Moderator warns them in his name (%s: %s)" % [_speaker(), _box_text().replace("\n", " / ")])
	await _close_dialogue()
	_expect(not _ow.chasing and _ow.chase == null and p.likes == 200 and _ended.is_empty(), "the warning costs nothing and starts no chase")

	# 2: out again and in again: the post is moved, and they never get through the door
	await _run([Vector2i(10, 10)])
	await _wait_for(func() -> bool: return _ow.room.id == "MAP" and not _ow.is_fading())
	_expect(_ow.room.id == "MAP" and _ow.tile == o1.door + Vector2i.DOWN, "the way out of O1 is the front door on the map (%s %s)" % [_ow.room.id, _ow.tile])
	await _run([o1.door])
	await _wait_for(func() -> bool: return _dialogue.active)
	_expect(_ow.room.id == "MAP" and _ow.tile == o1.door and _box_text() == Loc.text("mod_moved") and _speaker() == "Moderatorn", "the second time the door does not take them through: the post has been moved (%s on %s)" % [_box_text().replace("\n", " / "), _ow.room.id])
	_sounds.clear()
	await _close_dialogue()
	await _wait_for(func() -> bool: return _ow.chasing and not _ow.is_fading())
	_expect(_ow.room.id == "MAP" and _ow.tile == o1.landing and _ow.facing == o1.facing, "they stand on the map at the landing of O1, facing down (%s %s)" % [_ow.room.id, _ow.tile])
	_expect(_ow.chasing and _ow.chase != null and _ow.chase.tile == _moderator_script.spawn_for(_map, o1.landing, "O", _game.const_int("MOD_SPAWN_STEPS")), "he is on his spawn tile (%s)" % str(_ow.chase.tile if _ow.chase != null else "-"))
	_expect(not _ow.locked and not _dialogue.active, "and the player can move")
	_expect(p.has_flag("ride_on") and not _ow.riding(), "with the Turbostolen on they are not riding while he chases (V8)")
	_expect(_hud._notice_lines == PackedStringArray(Loc.text("mod_bark_1").split("\n")), "he shouts the first of his lines on the status bar (%s)" % str(_hud._notice_lines))
	_expect(_heard("mod_chase_start"), "his sting plays when he appears (%s)" % str(_sounds))
	_expect(_ow.sign_key("sign_o1") == "thread_o1_title_locked" and _ow.sign_key("sign_o2") == "thread_sign_o2", "the sign of the house they were in names it locked, the other sign is as before")

	# the locked door says who locked it, and the box freezes him. The landing is far from the door, so the player is put in front of it.
	_ow.tile = o1.door + Vector2i.DOWN
	_ow.facing = Vector2i.UP
	_ow._update_player()
	await _hold(&"btn_up", 4)
	_expect(_ow.facing_door().get("label", "") == "thread_o1_title_locked", "its door is named locked (%s)" % str(_ow.facing_door().get("label", "")))
	await _wait_for(func() -> bool: return _dialogue.active)
	_expect(_blocked == ["moderator"] and _box_text() == Loc.text("thread_locked_mod"), "pushing the locked door says a moderator locked it (%s: %s)" % [str(_blocked), _box_text().replace("\n", " / ")])
	var frozen_at: float = _ow.chase.time
	var frozen_tile: Vector2i = _ow.chase.tile
	await _wait(1.5)
	_expect(_ow.chase.time == frozen_at and _ow.chase.tile == frozen_tile and not _ow.chase.is_moving(), "while the box is up he stands still and his clock stops")
	await _close_dialogue()
	# the sign of the locked house: one tile to the left of the door's column, a row down
	await _hold(&"btn_left", 40)  # the sign is in the way
	await _press(&"btn_a")
	await _wait_for(func() -> bool: return _dialogue.active)
	_expect(_box_text() == Loc.text("thread_o1_title_locked"), "the sign of the locked house shows its locked title (%s)" % _box_text().replace("\n", " / "))
	await _close_dialogue()

	# 3: caught: the hammer, the ban notice, the cost and the Kaffemaskin
	var points: int = p.points
	p.set_hp(5)
	_sounds.clear()
	_started = 0
	_ended.clear()
	await _wait_for(func() -> bool: return not _ended.is_empty(), 10.0)
	_expect(_ended == ["caught"] and _ow.chase != null and _ow.chase.is_swinging() and _ow.locked, "a player who stands still is caught: the hammer swings and the overworld locks (%s)" % str(_ended))
	_expect(_heard("mod_ban"), "and the hammer comes down with a sound (%s)" % str(_sounds))
	_expect(_audio.current_music() == &"", "and the music stops at the hammer (%s)" % _audio.current_music())
	await _wait_for(func() -> bool: return _ban_up(), 10.0)
	_expect(_ban_up() and _started == 1, "the ban notice comes up as an encounter through the manager (%d started)" % _started)
	if _ban_up():
		var texts := _labels(_em.mode_node)
		for line in [Loc.text("ban_title"), Loc.text("ban_reason"), Loc.text("ban_until"), Loc.text("ban_cost", {"likes": 80})]:
			_expect(texts.has(line), "the notice says: %s" % line.replace("\n", " / "))
		await _wait(0.6)
		await _press(&"btn_a")
	await _wait_for(func() -> bool: return not _em.running and _ow.room.id != "MAP", 10.0)
	_expect(p.likes == 120 and p.points == points, "a ban costs 40 percent of 200 Likes and no Points (%d Likes, %d Points)" % [p.likes, p.points])
	_expect(p.hp == p.max_hp, "and the player wakes with full HP (%d/%d)" % [p.hp, p.max_hp])
	_expect(_ow.room.id == "O1" and _ow.tile == Vector2i(2, 2), "at the last Kaffemaskin (%s %s)" % [_ow.room.id, _ow.tile])
	_expect(not p.has_flag("mod_warned") and not _ow.chasing and _ow.chase == null and not _ow.locked and not _em.running, "the warning is cleared, the chase is gone and the player can walk")
	_expect(_ow.sign_key("sign_o1") == "thread_sign_o1", "and the house is open again")
	await _frames(3)
	_expect(int(_saved().get("likes", -1)) == 120 and not (_saved().get("flags", {}) as Dictionary).get("mod_warned", false), "the ban is autosaved")

	# 4: the next front door warns again; then the escape through another house pays 30 Points
	await _enter("O1")
	await _wait_for(func() -> bool: return _dialogue.active)
	_expect(_ow.room.id == "O1" and p.has_flag("mod_warned") and _box_text() == Loc.text("mod_warning"), "after a ban the next front door warns again (%s)" % _ow.room.id)
	await _close_dialogue()
	await _run([Vector2i(10, 10)])
	await _wait_for(func() -> bool: return _ow.room.id == "MAP" and not _ow.is_fading())
	await _run([o1.door])
	await _wait_for(func() -> bool: return _dialogue.active)
	await _close_dialogue()
	await _wait_for(func() -> bool: return _ow.chasing and not _ow.is_fading())
	_ended.clear()
	points = p.points
	var to_door := _paths(_ow.tile, _field(_escape_doors("O1")))
	_expect(not to_door.is_empty(), "there is a way to another house")
	_sounds.clear()
	await _run(to_door[0])
	await _wait_for(func() -> bool: return _dialogue.active)
	_expect(_ended == ["building"] and _ow.room.id in [_other("O1"), THIRD] and not _ow.chasing and _ow.chase == null, "walking into another house ends the chase (%s in %s)" % [str(_ended), _ow.room.id])
	_expect(_heard("mod_chase_end"), "and the escape has its chime (%s)" % str(_sounds))
	_expect(_box_text() == Loc.text("mod_escape_building"), "and says he lost them among the threads (%s)" % _box_text().replace("\n", " / "))
	await _advance_to(Loc.text("mod_escape_reward", {"points": 30}))
	_expect(_box_text() == Loc.text("mod_escape_reward", {"points": 30}) and p.points == points + 30, "the first escape in a save pays 30 Points (%d -> %d)" % [points, p.points])
	await _close_dialogue()
	_expect(not p.has_flag("mod_warned"), "an escape clears the warning: he lost them (30 Oct)")

	# 5: after an escape the next front door takes them in and warns again, and only the one after it chases; the escape on the road pays
	# nothing and clears the warning too
	_ow.start("MAP", o1.door + Vector2i.DOWN, Vector2i.UP)
	await _frames(2)
	await _run([o1.door])
	await _wait_for(func() -> bool: return _dialogue.active)
	_expect(_ow.room.id == "O1" and p.has_flag("mod_warned") and _box_text() == Loc.text("mod_warning"), "after an escape O1's door takes them in and he warns again, though they have been in (%s: %s)" % [_ow.room.id, _box_text().replace("\n", " / ")])
	await _close_dialogue()
	_ow.start("MAP", o1.door + Vector2i.DOWN, Vector2i.UP)
	await _frames(2)
	await _run([o1.door])
	await _wait_for(func() -> bool: return _dialogue.active)
	_expect(_ow.room.id == "MAP" and _box_text() == Loc.text("mod_moved"), "warned again, the next front door moves the post (%s)" % _box_text().replace("\n", " / "))
	await _close_dialogue()
	await _wait_for(func() -> bool: return _ow.chasing and not _ow.is_fading())
	_expect(_ow.room.id == "MAP" and _ow.tile == o1.landing and _ow.sign_key("sign_o1") == "thread_o1_title_locked", "out of O1 they stand at its landing, its door now locked")
	_expect(_audio.current_music() == &"chase", "the chase tune replaces the map's while he is on the screen (%s)" % _audio.current_music())
	_ended.clear()
	points = p.points
	var to_road := _paths(_ow.tile, _field(_road_goals("O")))
	await _run(to_road[0])
	await _wait_for(func() -> bool: return _dialogue.active)
	_expect(_ended == ["road"] and _ow.room.id == "MAP" and not _ow.chasing and _ow.chase == null, "walking out of the town ends the chase (%s)" % str(_ended))
	_expect(_box_text() == Loc.text("mod_escape_road"), "and says he only moderates Övriga ämnen (%s)" % _box_text().replace("\n", " / "))
	_expect(_ow.riding(), "and with the chase over the Turbostolen rolls again (V8)")
	_expect(_audio.current_music() == _director.area_track(_ow.room.area), "and the map's tune comes back (%s)" % _audio.current_music())
	await _close_dialogue()
	_expect(p.points == points, "the second escape pays nothing (%d -> %d)" % [points, p.points])
	_expect(not p.has_flag("mod_warned"), "and the road escape clears the warning too")
	_expect(_ow.sign_key("sign_o1") == "thread_sign_o1", "and the house is open again")

	# 6: with the invincibility on, the catch is a joke and nothing is lost
	p.set_flag("mod_warned")
	p.set_flag("mod_seen_o2")  # a house they have been in (the escape above may have gone to O3)
	p.set_flag("invincible")
	var likes: int = p.likes
	_started = 0
	_ow.start("MAP", o2.door + Vector2i.DOWN, Vector2i.UP)
	await _frames(2)
	await _run([o2.door])
	await _wait_for(func() -> bool: return _dialogue.active)
	await _close_dialogue()
	await _wait_for(func() -> bool: return _ow.chasing and not _ow.is_fading())
	_expect(_ow.tile == o2.landing and _ow.sign_key("sign_o2") == "thread_o2_title_locked", "the front door of O2 throws them out at its own landing (%s)" % str(_ow.tile))
	_ended.clear()
	await _wait_for(func() -> bool: return _dialogue.active, 10.0)
	_expect(_ended == ["caught"] and _box_text() == Loc.text("mod_invincible") and _speaker() == "Moderatorn", "with the invincibility on he catches them and cannot find the ban button (%s: %s)" % [str(_ended), _box_text().replace("\n", " / ")])
	await _close_dialogue()
	_expect(_started == 0 and not _em.running and p.likes == likes and p.has_flag("mod_warned") and _ow.room.id == "MAP", "no ban, no Likes lost, still warned (%d started, %d Likes)" % [_started, p.likes])
	_expect(_ow.chase == null and not _ow.chasing and not _ow.locked and _ow.sign_key("sign_o2") == "thread_sign_o2", "he leaves, the house opens and the player can walk")
	p.set_flag("invincible", false)

	# 7: a save during a chase has no chase in it
	_ow.start("MAP", o1.door + Vector2i.DOWN, Vector2i.UP)
	await _frames(2)
	await _run([o1.door])
	await _wait_for(func() -> bool: return _dialogue.active)
	await _close_dialogue()
	await _wait_for(func() -> bool: return _ow.chasing and not _ow.is_fading())
	_save.autosave()
	await _frames(2)
	var saved := _saved()
	var snapshot: Dictionary = _ow.snapshot()
	var where: Dictionary = saved.get("position", {})
	_expect(str(where.get("room", "")) == "MAP" and not JSON.stringify(saved).to_lower().contains("moderator") and not JSON.stringify(saved).contains("chase"), "a save during a chase stores the map tile and nothing of him (%s)" % str(where))
	_ow.restore(snapshot)
	_expect(_ow.room.id == "MAP" and not _ow.chasing and _ow.chase == null and _ow.sign_key("sign_o1") == "thread_sign_o1", "and a reload simply has no chase")

	# 8: the first visit to each house is free: warned, but never in O2, the front door of O2 takes them in (the Moderator warns again);
	# once they have been in, the next time moves the post
	p.set_flag("mod_warned")
	p.set_flag("mod_seen_o2", false)
	_ow.start("MAP", o2.door + Vector2i.DOWN, Vector2i.UP)
	await _frames(2)
	await _run([o2.door])
	await _wait_for(func() -> bool: return _dialogue.active)
	_expect(_ow.room.id == "O2" and not _ow.chasing and _ow.chase == null and _box_text() == Loc.text("mod_warning"), "warned, but never in O2: its front door works as a door and the Moderator warns (%s in %s)" % [_box_text().replace("\n", " / "), _ow.room.id])
	await _close_dialogue()
	_expect(p.has_flag("mod_seen_o2") and p.has_flag("mod_warned") and p.has_flag("mod_seen_o1"), "and O2 is a house they have been in from then on")
	await _run([Vector2i(7, 7)])
	await _wait_for(func() -> bool: return _ow.room.id == "MAP" and not _ow.is_fading())
	await _run([o2.door])
	await _wait_for(func() -> bool: return _dialogue.active)
	_expect(_ow.room.id == "MAP" and _box_text() == Loc.text("mod_moved"), "the second time in at O2 the post is moved (%s in %s)" % [_box_text().replace("\n", " / "), _ow.room.id])
	await _close_dialogue()
	await _wait_for(func() -> bool: return _ow.chasing and not _ow.is_fading())
	_expect(_ow.tile == o2.landing and _ow.sign_key("sign_o2") == "thread_o2_title_locked", "and they stand at the landing of O2, its door locked (%s)" % str(_ow.tile))
	_ow.dismiss_moderator()
	# a ban does not make a house new: it clears the warning, not what they have seen
	p.set_flag("mod_warned", false)
	_expect(p.has_flag("mod_seen_o1") and p.has_flag("mod_seen_o2"), "a ban clears the warning and keeps the houses they have been in")

	# 9 (1.3.0): Stortrollet's door. The first time there the Moderator stops the player, warned or not, and chases them from O3's landing;
	# a catch there is banned for its own reason; after one chase the door is a door
	var o3 := _front("O3")
	var quests := _main.get_node("Quests")
	p.set_flag("mod_seen_o3", false)  # the escape of step 4 may have gone into O3, which counts as having been through its door
	quests._facts.erase("house:O3")  # and the quest log noted the house
	_expect(not p.has_flag("mod_seen_o3") and not p.has_flag("boss_4") and _ow.mod_guards.call("O3"), "a game that has not been to Stortrollet's door is guarded there")
	p.add_likes(200 - p.likes)
	_ow.start("MAP", o3.door + Vector2i.DOWN, Vector2i.UP)
	await _frames(2)
	await _run([o3.door])
	await _wait_for(func() -> bool: return _dialogue.active)
	_expect(_ow.room.id == "MAP" and _ow.tile == o3.door and _box_text() == Loc.text("mod_guard_o3") and _speaker() == "Moderatorn", "the first time at Stortrollet's door the Moderator stops the player there, though they are not warned (%s on %s: %s)" % [_speaker(), _ow.room.id, _box_text().replace("\n", " / ")])
	_expect(p.has_flag("mod_seen_o3") and not p.has_flag("mod_warned"), "the stop marks the door as seen and warns nobody")
	await _close_dialogue()
	await _wait_for(func() -> bool: return _ow.chasing and not _ow.is_fading())
	_expect(_ow.room.id == "MAP" and _ow.tile == o3.landing and _ow.facing == o3.facing, "they stand at O3's landing, facing down (%s %s)" % [_ow.room.id, _ow.tile])
	_expect(_ow.chasing and _ow.chase != null and _ow.chase.tile == _moderator_script.spawn_for(_map, o3.landing, "O", _game.const_int("MOD_SPAWN_STEPS")), "he is on the spawn tile of O3's landing (%s)" % str(_ow.chase.tile if _ow.chase != null else "-"))
	_expect(_ow.sign_key("sign_o3") == "thread_o3_title_locked" and _ow.sign_key("sign_o1") == "thread_sign_o1", "Stortrollet's sign reads locked, the others as before (%s)" % _ow.sign_key("sign_o3"))
	_ended.clear()
	_started = 0
	await _wait_for(func() -> bool: return not _ended.is_empty(), 10.0)
	_expect(_ended == ["caught"], "a player who stands still at O3's landing is caught (%s)" % str(_ended))
	await _wait_for(func() -> bool: return _ban_up(), 10.0)
	_expect(_ban_up() and _started == 1, "and banned (%d started)" % _started)
	if _ban_up():
		var guard_texts := _labels(_em.mode_node)
		_expect(guard_texts.has(Loc.text("ban_reason_o3")) and not guard_texts.has(Loc.text("ban_reason")), "for suspected troll feeding, not for off topic after a warning (%s)" % str(guard_texts))
		_expect(guard_texts.has(Loc.text("ban_cost_free")) and not guard_texts.has(Loc.text("ban_cost", {"likes": 80})), "and it takes no Likes, as the notice says (%s)" % str(guard_texts))
		await _wait(0.6)
		await _press(&"btn_a")
	await _wait_for(func() -> bool: return not _em.running and _ow.room.id != "MAP", 10.0)
	_expect(p.likes == 200 and _ow.room.id == "O1", "the ban keeps their Likes and wakes them at the Kaffemaskin (%d Likes, %s)" % [p.likes, _ow.room.id])
	_expect(not _ow.mod_guards.call("O3"), "after one chase, caught or not, he no longer guards the door")
	_ow.start("MAP", o3.door + Vector2i.DOWN, Vector2i.UP)
	await _frames(2)
	await _run([o3.door])
	await _wait_for(func() -> bool: return _ow.room.id == "O3" and not _ow.is_fading())
	_expect(_ow.room.id == "O3" and not _ow.chasing and not _dialogue.active, "and the door takes them in (%s)" % _ow.room.id)
	# the next catch after a derail stop is banned for the derail reason again, and costs Likes again
	p.set_flag("mod_warned")
	p.add_likes(200 - p.likes)
	_ow.start("MAP", o1.door + Vector2i.DOWN, Vector2i.UP)
	await _frames(2)
	await _run([o1.door])
	await _wait_for(func() -> bool: return _dialogue.active)
	_expect(_box_text() == Loc.text("mod_moved"), "warned and seen, O1's door moves the post (%s)" % _box_text().replace("\n", " / "))
	await _close_dialogue()
	await _wait_for(func() -> bool: return _ow.chasing and not _ow.is_fading())
	await _wait_for(func() -> bool: return _ban_up(), 12.0)
	if _ban_up():
		_expect(_labels(_em.mode_node).has(Loc.text("ban_reason")) and _labels(_em.mode_node).has(Loc.text("ban_cost", {"likes": 80})), "a catch after a derail link is banned for off topic again, at the price of one")
		await _wait(0.6)
		await _press(&"btn_a")
	else:
		_expect(false, "a player who stands still after a derail link is caught and banned")
	await _wait_for(func() -> bool: return not _em.running and _ow.room.id != "MAP", 10.0)
	_expect(p.likes == 120, "and it takes 80 of their 200 Likes (%d)" % p.likes)
	# any way in counts: a house he guards is seen once the player has been through its door (an escape from another chase, say)
	p.set_flag("mod_seen_o3", false)
	_ow.start("MAP", o3.door + Vector2i.DOWN, Vector2i.UP)
	await _frames(2)
	await _ow._take_door(_map.doors[o3.door])
	_expect(_ow.room.id == "O3" and p.has_flag("mod_seen_o3"), "walking in at O3's door by any way marks it seen (%s)" % _ow.room.id)
	# a save that beat Stortrollet before 1.3.0 put the Moderator at his door is never stopped there
	p.set_flag("mod_seen_o3", false)
	p.set_flag("boss_4")
	_expect(not _ow.mod_guards.call("O3"), "a game that has beaten boss 4 is not guarded at Stortrollet's door")
	p.set_flag("boss_4", false)
	# nor a save of 1.2 that was inside his hall: the quest log has the house, the flag is not set
	quests._facts.erase("house:O3")
	_expect(_ow.mod_guards.call("O3"), "with neither the flag nor the house in the quest log he guards the door again")
	quests.note("house:O3")
	_expect(not _ow.mod_guards.call("O3"), "a game whose quest log has been inside O3 is not guarded at its door")
	_ow.start("MAP", o3.door + Vector2i.DOWN, Vector2i.UP)
	await _frames(2)
	await _run([o3.door])
	await _wait_for(func() -> bool: return _ow.room.id == "O3" and not _ow.is_fading(), 5.0)
	_expect(_ow.room.id == "O3" and not _ow.chasing and not _dialogue.active, "and the door takes them in (%s)" % _ow.room.id)
	_main.queue_free()
	await process_frame


# ---- helpers ----

## Walks in at the front door of the derail house `id` from the tile in front of it.
func _enter(id: String) -> void:
	var door: Vector2i = _front(id).door
	_ow.start("MAP", door + Vector2i.DOWN, Vector2i.UP)
	await _frames(2)
	await _run([door])


## True when a sound of the route `event/<key>` has played since the last `_sounds.clear()`.
func _heard(key: String) -> bool:
	for id in String(_director.routes["event"].get(key, "")).split(" ", false):
		if _sounds.has(id):
			return true
	return false


func _ban_up() -> bool:
	var node: Node = _em.mode_node
	return node != null and is_instance_valid(node) and node.scene_file_path == "res://scenes/modes/ban.tscn"


## The text of every Label under `node`.
func _labels(node: Node) -> PackedStringArray:
	var out := PackedStringArray()
	if node is Label:
		out.append((node as Label).text)
	for child in node.get_children():
		out.append_array(_labels(child))
	return out


func _box_text() -> String:
	return String(_dialogue._box.get_node("%Text").text)


func _speaker() -> String:
	return _dialogue.current_speaker()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(seconds: float) -> void:
	var until := _clock.seconds + seconds
	while _clock.seconds < until:
		await process_frame


## Frames until `done` holds, at most `limit` seconds of game time (then it gives up and the check that follows fails).
func _wait_for(done: Callable, limit := 8.0) -> void:
	var until := _clock.seconds + limit
	while not done.call() and _clock.seconds < until:
		await process_frame


## A press and a release through the input pipeline, dispatched at the start of the next frames, as real keys are.
func _press(action: StringName) -> void:
	for pressed in [true, false]:
		_send(action, pressed)
		await process_frame


func _send(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)


## Holds `action` for `frames` frames.
func _hold(action: StringName, frames: int) -> void:
	_send(action, true)
	await _frames(frames)
	_send(action, false)
	await process_frame


## Presses btn_a (skip the typing, then the next box) until no dialogue is open.
func _close_dialogue() -> void:
	var guard := 0
	while _dialogue.active and guard < 400:
		if _dialogue._box.visible:
			await _press(&"btn_a")
		else:
			await process_frame
		guard += 1
	await process_frame


## Presses btn_a until the box shows `text` (or no dialogue is left).
func _advance_to(text: String) -> void:
	var guard := 0
	while _dialogue.active and _box_text() != text and guard < 40:
		await _press(&"btn_a")
		await _frames(2)
		guard += 1


## Walks the player along `path` (the tiles to step on, in order) with held arrow keys, as a player does: the next arrow goes down a
## moment before the player arrives, because a key still held when the step ends takes the next step in its own direction. It stops when
## the room changes, the overworld locks, or the walk takes more than 30 s.
func _run(path: Array) -> void:
	var room: String = _ow.room.id
	var way: Array = [_ow.tile] + path
	var until := _clock.seconds + 30.0
	var held: StringName = &""
	while _clock.seconds < until and _ow.room.id == room and not _ow.locked:
		var key := Vector2i.ZERO
		if _ow._stepping:
			var to: Vector2i = _ow._step_to
			var at := way.find(to)
			if at < 0:
				break
			if _ow._step_t + 0.04 >= _ow._step_sec:  # about to arrive
				key = way[at + 1] - to if at + 1 < way.size() else Vector2i.ZERO
			else:
				key = to - _ow.tile
		else:
			var at := way.find(_ow.tile)
			if at < 0 or at + 1 >= way.size():
				break
			key = way[at + 1] - _ow.tile
		var action: StringName = ACTIONS.get(key, &"")
		if action != held:
			if held != &"":
				_send(held, false)
			if action != &"":
				_send(action, true)
			held = action
		await process_frame
	if held != &"":
		_send(held, false)
	await process_frame


func _saved() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_save.path))
	return parsed if parsed is Dictionary else {}


func _cleanup() -> void:
	for suffix in ["", ".bak", ".tmp", ".bad"]:
		DirAccess.remove_absolute(SAVE_PATH + suffix)
