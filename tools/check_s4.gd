# res://tools/check_s4.gd
extends SceneTree
## Headless S4 check. Run: godot --headless --fixed-fps 60 --path . --script res://tools/check_s4.gd
## Part 1 checks data/encounters.csv against docs/GDD-levels.md section 4 and the rooms. Part 2 checks the reward
## rules. Part 3 plays real encounters on Main: a wild one rolled by the overworld, a debug defeat, a boss link, a
## mode swapped by data, a missing mode scene and a second request. Part 4 checks the Hedersmedlem and Repel perks.
## Exits 1 and lists every failure; prints "S4 CHECK PASS" when all checks hold. Two ERROR lines (the missing mode
## scene) and some warnings are expected in the output.

## Sums the process delta. Without --fixed-fps a headless run renders frames as fast as it can, so a frame is not 1/60 s.
class Clock extends Node:
	var seconds := 0.0

	func _process(delta: float) -> void:
		seconds += delta


const GDD_LEVELS := "res://docs/GDD-levels.md"
const ENEMY_IDS := {
	"Betestrollet": "troll_bait", "Besserwissern": "troll_pedant", "Gnällspiken": "troll_whiner", "Spambotten": "bot_spam",
	"Skalpbotten": "bot_scalper", "Intal-fanboy": "fan_intal", "AMDÖ-fanboy": "fan_amdo", "Nvidja-fanboy": "fan_nvidja",
}
const AREA_COLUMNS: Array[String] = ["S", "M", "D", "G", "K", "O"]
const STATS: Array[String] = ["HP", "ATK", "DEF", "SPD", "LIKES", "POINTS"]

var _failures: PackedStringArray = []
var _clock := Clock.new()
var _game: Node
var _em: Node
var _rooms: Dictionary[String, RoomData] = {}
var _main: Node
var _ow: Node
var _fade: Node
var _plans: Array = []
var _resolved: Array = []
var _gate_calls := 0
var _started_at := 0.0


func _initialize() -> void:
	root.add_child(_clock)
	await process_frame  # autoload _ready() has run after the first frame
	TranslationServer.set_locale("sv")
	_game = root.get_node("Game")
	_em = root.get_node_or_null("EncounterManager")
	_expect(_em != null, "EncounterManager is a registered autoload")
	if _em != null:
		_rooms = RoomData.load_all()
		_check_data()
		_check_rewards()
		await _check_play()
		_check_perks()
	if _failures.is_empty():
		print("S4 CHECK PASS")
		quit(0)
	else:
		for f in _failures:
			printerr("S4 CHECK FAIL: ", f)
		quit(1)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)


# ---- part 1: data ----

## Every zone a step in the rooms can roll in (`RoomData.zone_at`), by id, with the area its fights use (its reward multiplier and backdrop).
func _zone_areas() -> Dictionary[String, String]:
	var found: Dictionary[String, String] = {}
	for id in _rooms:
		var room: RoomData = _rooms[id]
		for y in room.rows:
			for x in room.cols:
				var zone := room.zone_at(Vector2i(x, y))
				if not zone.is_empty():
					found[zone.id] = zone.area
	return found


func _check_data() -> void:
	var zones := _zone_areas()  # every zone a step can roll in, by id, with the area its fights use
	var stages: Dictionary[String, bool] = {}
	for id in _rooms:
		for t in _rooms[id].doors:
			if _rooms[id].doors[t].kind == "boss":
				stages[_rooms[id].doors[t].to] = true
	var ids: Array = _em.zone_ids()
	_expect(zones.size() == 12, "the rooms have 12 encounter zones: the map's field and the threads' 11 (%d)" % zones.size())
	_expect(stages.size() == 5, "the rooms link 5 boss stages, the fifth the hack act's (%d)" % stages.size())
	for id in zones:
		_expect(not _em.rows_for(id).is_empty(), "zone %s has encounter rows" % id)
	for id in stages:
		_expect(not _em.rows_for(id).is_empty(), "stage %s has an encounter row" % id)
	for id: String in ids:
		_expect(zones.has(id) or stages.has(id) or id == "MOD" or id == "FAKE" or id.begins_with("MINI_"), "encounters.csv row id %s is a zone or stage of the rooms (or the Moderator's ban, MOD, the fake moderators of the hack act, FAKE, or a mini-game, MINI_*)" % id)
	var seen_modes: Dictionary[String, bool] = {}
	for id: String in ids:
		for row: Dictionary in _em.rows_for(id):
			_expect(row.weight >= 1, "%s: weight is at least 1" % id)
			seen_modes[row.mode] = true
			if id == "MOD":  # the Moderator's ban (S16, check_s16): a `mod` row that runs the ban notice, with no enemy to fight
				_expect(row.kind == "mod" and row.mode == "ban", "MOD: the ban row is a mod row that runs the ban mode")
				continue
			if id.begins_with("MINI_"):  # a mini-game (docs/GDD-tech.md section 36, check_minigame_doom): a `mini` row with no enemy, whose mode boots with a line
				_expect(row.kind == "mini" and row.enemy_id == "" and Loc.has("%s_boot" % row.mode), "%s: a mini row runs its mode, fights no enemy and has a boot line (%s)" % [id, str(row)])
				continue
			if stages.has(id):
				# V12: a boss that has its battle (tools/check_boss.gd) names its boss_ enemy and runs the battle mode; the others are stage rows.
				var battle_boss := String(row.enemy_id).begins_with("boss_")
				_expect(row.kind == "boss" and (row.enemy_id == "" and row.level == 0 and row.mode == "stage" or battle_boss and row.level >= 1 and row.mode == "battle"), "%s: a boss row is a stage row without enemy or level, or a boss battle with both (%s)" % [id, str(row)])
				_expect(Loc.has("thread_b%s_title" % id.trim_prefix("B")), "%s: the stage has a thread title to show" % id)
				continue
			_expect(row.kind == "wild" and row.level >= 1, "%s: a zone row is a wild row with a level" % id)
			for stat in STATS:
				_expect(_game.constants.has("E_%s_%s" % [String(row.enemy_id).to_upper(), stat]), "%s: constant E_%s_%s exists" % [id, String(row.enemy_id).to_upper(), stat])
			_expect(Loc.has(_em.enemy_name_key(row.enemy_id)), "%s: %s has a Swedish name" % [id, row.enemy_id])
			if id == "FAKE":  # the hack act's fake moderators (tools/check_hack.gd) stand on the map, not in a zone: the town's rate is the plan's area
				continue
			var area: String = zones[id]
			_expect(_em.AREA_MULT_KEYS.has(area), "%s: area %s has a reward multiplier" % [id, area])
	for mode in seen_modes:
		var path := "%s%s.tscn" % [_em.MODE_DIR, mode]
		_expect(ResourceLoader.exists(path), "mode scene %s exists" % path)
		if ResourceLoader.exists(path):
			var node: Node = (load(path) as PackedScene).instantiate()
			_expect(node.has_method(&"begin") and node.has_signal(&"finished"), "%s has begin(ctx) and finished(result)" % mode)
			node.free()
	_expect(is_equal_approx(_em.SHARE_FLASH * 2.0 + _em.SHARE_LINE, 1.0), "the transition shares add up to ENC_TRANSITION_SEC")
	for key in ["REPEAT_DECAY", "REPEAT_FLOOR_LIKES", "REPEAT_POINTS_CUTOFF", "DEFEAT_LIKES_PCT", "DEFEAT_LIKES_CAP", "REPEL_STEPS", "REPEL_MULT", "PERK_HEDERSMEDLEM_ENC_REDUCTION", "ENC_TRANSITION_SEC", "READ_BASE_SEC", "READ_SEC_PER_CHAR"]:
		_expect(_game.constants.has(key), "constant %s exists" % key)
	for key in _em.TIER_MULT_KEYS.values() + _em.AREA_MULT_KEYS.values():
		_expect(_game.constants.has(key), "constant %s exists" % key)
	_check_against_gdd()
	# the weights are really used
	_em.rng.seed = 11
	var bait := 0
	for i in 2000:
		bait += 1 if _em.resolve({"kind": "wild", "zone_id": "FIELD_A"}).enemy_id == "troll_bait" else 0
	_expect(absf(bait / 2000.0 - 0.6) < 0.04, "The map picks Betestrollet in about 6 of 10 encounters (%d of 2000)" % bait)


## The zone table and the reward table of GDD-levels.md section 4 against encounters.csv and the reward rules.
func _check_against_gdd() -> void:
	var in_section := false
	var zone_rows := 0
	var reward_rows := 0
	var appears: Dictionary[String, bool] = {}  # "enemy_id:area" present in the table
	var areas := _zone_areas()
	for id: String in _em.zone_ids():
		for row: Dictionary in _em.rows_for(id):
			if row.kind == "wild" and id != "FAKE":  # the hack act's fake moderators are in no zone of section 4
				appears["%s:%s" % [row.enemy_id, areas[id]]] = true
	for line in FileAccess.get_file_as_string(GDD_LEVELS).split("\n"):
		if line.begins_with("## "):
			in_section = line.begins_with("## 4.")
			continue
		if not in_section or not line.begins_with("|"):
			continue
		var cells: PackedStringArray = []
		for cell in line.split("|").slice(1, -1):
			cells.append(cell.strip_edges())
		if cells.size() == 5 and not _em.rows_for(cells[0]).is_empty():
			zone_rows += 1
			var want := {}
			for pick in cells[4].split(","):
				var parts := pick.strip_edges().rsplit(" ", true, 1)
				want[ENEMY_IDS[parts[0]]] = int(parts[1])
			var level := cells[3].split("–")[0].to_int()  # a range such as 1–2 starts at the low end (page 1)
			var have := {}
			for row: Dictionary in _em.rows_for(cells[0]):
				have[row.enemy_id] = row.weight
				_expect(row.level == level, "%s: level %d like the GDD (%d)" % [cells[0], level, row.level])
			_expect(have == want, "%s: enemies and weights like the GDD (%s)" % [cells[0], have])
		elif cells.size() == 7 and ENEMY_IDS.has(cells[0]):
			reward_rows += 1
			for i in AREA_COLUMNS.size():
				var area := AREA_COLUMNS[i]
				var key: String = "%s:%s" % [ENEMY_IDS[cells[0]], area]
				_expect(appears.has(key) == (cells[i + 1] != "–"), "%s appears in area %s like the GDD says" % [cells[0], area])
				if cells[i + 1] == "–":
					continue
				var want := cells[i + 1].split("/")
				var got := _first_win(ENEMY_IDS[cells[0]], area, "bra")
				_expect(got.likes == int(want[0]) and got.points == int(want[1]), "%s in %s pays %s like the GDD (%d/%d)" % [cells[0], area, cells[i + 1], got.likes, got.points])
	_expect(zone_rows == 12, "the GDD zone table has 12 rows that match encounters.csv (%d)" % zone_rows)
	_expect(reward_rows == 8, "the GDD reward table has 8 enemy rows (%d)" % reward_rows)


# ---- part 2: rewards ----

func _first_win(enemy: String, area: String, tier: String, wins := 0) -> Dictionary:
	_em.restore({"repeat": {"%s:%s" % [area, enemy]: wins}})
	var plan := {"kind": "wild", "enemy_id": enemy, "area": area, "level": 1}
	var ctx: Dictionary = _em.make_ctx(plan)
	var result: Dictionary = _em.normalize({"outcome": "win", "tier": tier}, ctx)
	return _em.rewards_for(plan, ctx, result)


func _check_rewards() -> void:
	var cases := [
		["toppklass", 0, 12, 21], ["utmarkt", 0, 10, 18], ["bra", 0, 8, 14], ["missar", 0, 6, 10],
		["bra", 1, 6, 11],  # the 2nd win: x0.8
		["bra", 8, 1, 0],  # x0.168: Points are below REPEAT_POINTS_CUTOFF, Likes still pay
		["bra", 11, 1, 0],  # x0.086: Likes sit at REPEAT_FLOOR_LIKES
	]
	for c in cases:
		var got := _first_win("troll_bait", "S", c[0], c[1])
		_expect(got.likes == c[2] and got.points == c[3], "Betestrollet in S, tier %s after %d wins pays %d/%d (%d/%d)" % [c[0], c[1], c[2], c[3], got.likes, got.points])
	_expect(is_equal_approx(_first_win("troll_bait", "S", "bra", 2).repeat_mult, 0.64), "the 3rd win has repeat_mult 0.64")
	var plan := {"kind": "wild", "enemy_id": "troll_bait", "area": "S", "level": 1}
	_em.restore({})
	# the mode's own deltas (a Gnällspiken steal, a return) are added after the multipliers
	var ctx: Dictionary = _em.make_ctx(plan)
	var win: Dictionary = _em.rewards_for(plan, ctx, _em.normalize({"outcome": "win", "tier": "bra", "likes_delta": 2}, ctx))
	_expect(win.likes == 10 and not win.respawn, "a win adds the mode's likes_delta to the scaled reward (%d)" % win.likes)
	for outcome in ["flee", "timeout", "fail"]:
		var r: Dictionary = _em.rewards_for(plan, ctx, _em.normalize({"outcome": outcome}, ctx))
		_expect(r.likes == 0 and r.points == 0 and not r.respawn, "%s pays nothing and costs nothing" % outcome)
	for pair in [[100, 25], [400, 60], [3, 0], [0, 0]]:
		var held_ctx: Dictionary = _em.make_ctx(plan)
		held_ctx.likes = pair[0]
		var lost: Dictionary = _em.rewards_for(plan, held_ctx, _em.normalize({"outcome": "lose"}, held_ctx))
		_expect(lost.likes == -pair[1] and lost.respawn, "a defeat with %d Likes costs %d (%d)" % [pair[0], pair[1], lost.likes])
	var held_ctx: Dictionary = _em.make_ctx(plan)
	held_ctx.likes = 20
	var steal: Dictionary = _em.rewards_for(plan, held_ctx, _em.normalize({"outcome": "lose", "likes_delta": -50}, held_ctx))
	_expect(steal.likes == -20, "Likes never go below zero (%d)" % steal.likes)
	var stage_plan := {"kind": "boss", "stage_id": "B1", "area": "D"}
	var stage_ctx: Dictionary = _em.make_ctx(stage_plan)
	var stage: Dictionary = _em.rewards_for(stage_plan, stage_ctx, _em.normalize({"outcome": "clear", "likes_delta": 15, "points_delta": 230, "tier": "utmarkt"}, stage_ctx))
	_expect(stage.likes == 15 and stage.points == 230, "a stage clear pays the mode's deltas as they are")
	var out: Dictionary = _em.normalize({"outcome": "dance", "hp": 999}, ctx)
	_expect(out.outcome == "fail" and out.hp == ctx.max_hp and out.items_gained == [], "an unknown outcome becomes fail and the result is filled in")
	_em.restore({"repeat": {"S:troll_bait": 3}, "repel_steps": 7})
	var snap: Dictionary = _em.snapshot()
	_expect(snap.repeat == {"S:troll_bait": 3} and snap.repel_steps == 7, "snapshot returns what restore took")
	_em.restore({})
	_expect(_em.snapshot().repeat.is_empty() and _em.repel_steps == 0, "restore of an empty save clears the counters")
	_expect(_em.make_ctx(plan).keys().has("repeat_mult"), "the mode context carries repeat_mult")


# ---- part 3: play ----

func _check_play() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await process_frame
	_ow = _main.get_node("ModeHost").get_child(0)
	_fade = _main.get_node("Fade")
	_em.started.connect(func(plan: Dictionary) -> void:
		_plans.append(plan)
		_started_at = _clock.seconds)
	_em.resolved.connect(func(plan: Dictionary, result: Dictionary, rewards: Dictionary) -> void: _resolved.append([plan, result, rewards, _gate_calls]))
	_ow.gate_check = func(_atom: String) -> bool:
		_gate_calls += 1
		return true
	_em.rng.seed = 5
	# The shipped table runs the real battle (S5, tools/check_s5.gd plays it). This flow check runs against the self-finishing stub.
	_swap_table("battle", "stub_battle")

	# A wild encounter rolled by the overworld itself: stand left of a zone tile on the map and let the pity step force it.
	_ow.start("MAP")
	var zone := Vector2i.ZERO
	var from := Vector2i.ZERO
	for y in _ow.room.rows:
		for x in _ow.room.cols:
			var t := Vector2i(x, y)
			var left := t + Vector2i.LEFT
			if from == Vector2i.ZERO and _ow.room.zone_at(t).get("id") == "FIELD_A" and _ow.room.zone_at(left).get("id") == "FIELD_A" and not _ow.room.objects.has(left):
				from = left
				zone = t
	_ow.start("MAP", from, Vector2i.RIGHT)
	_ow._roller.grace = 0
	_ow._roller.cooldown = 0
	_ow._roller.zone_steps = _game.const_int("ENC_PITY_STEPS") - 1
	await _step(&"btn_right")
	_expect(_ow.tile == zone, "the player stepped onto the zone tile (%s)" % str(_ow.tile))
	_expect(_ow.locked and _em.running and _plans.size() == 1, "the request locks the overworld and starts an encounter")
	var plan: Dictionary = _plans.back() if not _plans.is_empty() else {}
	_expect(plan.get("kind") == "wild" and plan.get("zone_id") == "FIELD_A" and plan.get("mode") == "stub_battle", "the plan comes from the map zone row (%s)" % str(plan))
	_expect(plan.get("enemy_id") in ["troll_bait", "fan_intal"] and plan.get("level") == 2, "enemy and level come from the table")
	await _wait(0.45)
	var lines: Array[String] = []
	for key in Loc.series("battle_encounter"):
		lines.append(Loc.text(key, {"enemy": Loc.text(_em.enemy_name_key(plan.get("enemy_id", "")))}))
	_expect(_em._banner.visible and _em._banner.text in lines, "the ink screen shows the enemy line (%s)" % _em._banner.text)
	_expect(is_equal_approx(_fade.get_node("Rect").color.a, 1.0), "the screen is covered while the line shows")
	# A line that goes by itself stays up as long as it takes to read it: ink fade out, then Game.read_sec(line).
	var line_text: String = _em._banner.text
	var hidden := await _until(func() -> bool: return not _em._banner.visible, 6.0)
	var held: float = _clock.seconds - _started_at - _game.const_float("ENC_TRANSITION_SEC") * _em.SHARE_FLASH
	_expect(hidden and held >= _game.read_sec(line_text) - 0.1, "the line stays up as long as it takes to read it (%.2f s for %d characters)" % [held, line_text.length()])
	_expect(await _until(func() -> bool: return _main.get_node("ModeHost").get_child_count() == 2, 3.0), "the mode scene is added to ModeHost")
	var mode: Node = _main.get_node("ModeHost").get_child(1)
	_expect(mode.name == "StubBattle", "stub_battle.tscn is the mode (%s)" % mode.name)
	_expect(not _ow.visible and _ow.process_mode == Node.PROCESS_MODE_DISABLED, "the overworld is hidden and stopped, still in the tree")
	_expect(root.get_camera_2d() == null, "the overworld camera lets go, so a stage camera can take over")
	var ctx: Dictionary = mode._ctx
	for key in ["hp", "max_hp", "likes", "points", "rank", "inventory", "equipment", "flags", "kind", "zone_id", "room", "area", "mode", "enemy_id", "level", "repeat_mult"]:
		_expect(ctx.has(key), "the mode context has %s" % key)
	_expect(ctx.get("max_hp") == _game.const_int("HP_BASE") and ctx.get("likes") == _game.const_int("START_LIKES") and ctx.get("room") == "MAP" and ctx.get("area") == "S", "the context holds a new save's numbers and the room")
	_expect(await _until(func() -> bool: return not _resolved.is_empty(), 4.0), "the mode finishes and the manager resolves the encounter")
	if not _resolved.is_empty():
		var done: Array = _resolved.back()
		_expect(done[1].outcome == "win" and done[2].tier == "bra", "the stub wins at Bra produkt")
		var saved: Dictionary = _em.snapshot()
		var base := _first_win(plan.enemy_id, "S", "bra")  # sets the counters, so put them back
		_em.restore(saved)
		_expect(done[2].likes == base.likes and done[2].points == base.points, "the win pays the table reward (%d/%d)" % [done[2].likes, done[2].points])
		_expect(_main.get_node("ModeHost").get_child_count() == 1 or mode.is_queued_for_deletion(), "the mode is freed before the reward is handed out")
		_expect(_ow.visible and is_equal_approx(_fade.get_node("Rect").color.a, 1.0), "the screen is still covered when the reward is handed out")
	_expect(await _until(func() -> bool: return not _em.running, 3.0), "the encounter ends")
	_expect(_ow.visible and not _ow.locked and _ow.tile == zone, "the overworld is back on the same tile and unlocked")
	_expect(_ow._roller.cooldown == _game.const_int("ENC_COOLDOWN_STEPS") and _ow._roller.zone_steps == 0, "encounter_finished() started the cooldown")
	_expect(_main.get_node("ModeHost").get_child_count() == 1 and is_zero_approx(_fade.get_node("Rect").color.a), "the mode is gone and the screen is clear")
	_expect(root.get_camera_2d() == _ow.get_node("Camera"), "the overworld camera is current again")
	_expect(_em.snapshot().repeat.get("S:" + plan.get("enemy_id", ""), 0) == 1, "the win is counted for the repeat decay")

	# A debug start: a defeat, with the player's numbers from player_state.
	_em.player_state = func() -> Dictionary: return {"hp": 30, "max_hp": 35, "likes": 100, "points": 150, "rank": 1}
	var before := _resolved.size()
	_em.start({"kind": "wild", "zone_id": "FIELD_A", "stub_outcome": "lose", "mode": "stub_battle", "enemy_id": "troll_bait", "level": 1})
	_expect(await _until(func() -> bool: return _resolved.size() > before, 6.0), "a debug start runs an encounter")
	if _resolved.size() > before:
		var lost: Array = _resolved.back()
		_expect(lost[0].room == "MAP" and lost[0].area == "S", "a debug start takes room and area from the overworld")
		_expect(lost[2].likes == -25 and lost[2].respawn and lost[2].points == 0, "the defeat costs 25 of 100 Likes and asks for a respawn (%s)" % str(lost[2]))
	await _until(func() -> bool: return not _em.running, 3.0)
	_expect(_em.snapshot().repeat.get("S:troll_bait", 0) == (1 if plan.enemy_id == "troll_bait" else 0), "a defeat is not counted as a win")
	_em.player_state = Callable()

	# A second request while one runs is ignored.
	before = _plans.size()
	_em.start({"kind": "wild", "zone_id": "FIELD_A", "mode": "stub_battle", "enemy_id": "fan_intal", "level": 1})
	_em.start({"kind": "wild", "zone_id": "FIELD_A", "mode": "stub_battle", "enemy_id": "fan_intal", "level": 1})
	await _wait(0.1)
	_expect(_plans.size() == before + 1, "a request during an encounter is ignored")
	await _until(func() -> bool: return not _em.running, 6.0)

	# btn_a ends the line early, but a press in its first moments (meant for the overworld) does not.
	before = _plans.size()
	_ow.locked = true  # the overworld's own request locks it; a debug start does not, and a press would talk to whoever stands near
	_em.start({"kind": "wild", "zone_id": "FIELD_A", "mode": "stub_battle", "enemy_id": "fan_intal", "level": 1})
	await _until(func() -> bool: return _em._banner.visible, 2.0)
	await _tap_a()
	_expect(_em._banner.visible, "a press the moment the line comes up does not skip it")
	await _wait(0.5)
	await _tap_a()
	_expect(await _until(func() -> bool: return not _em._banner.visible, 0.3), "btn_a ends the line early")
	_expect(_clock.seconds - _started_at < _game.read_sec(_em._banner.text) + 0.3, "and it ended well before its reading time")
	await _until(func() -> bool: return not _em.running, 6.0)

	# A boss link: stand under D3's link and step onto it. A stage returns the player to the link tile.
	# The shipped rows name the real stage since S7; this part tests the flow, so the table names the stub (tools/check_s7.gd
	# plays the real stage).
	_swap_table("stage", "stub_stage")
	_ow.start("D3", Vector2i(16, 1), Vector2i.UP)
	_ow._roller.grace = 0
	var dialogue := root.get_node("Dialogue")
	var asked := _plans.size()
	await _step(&"btn_up")
	_expect(await _until(func() -> bool: return dialogue.active and dialogue._box.state == 3, 6.0), "stepping onto D3's boss link asks first: the box with Ja and Nej")
	_expect(_em.running and _plans.size() == asked and _ow.locked, "nothing has started while the question is open")
	_expect(dialogue.current_speaker() == Loc.text("thread_b1_title") and dialogue._box.get_node("%Text").text == "%s\n%s" % [Loc.text("boss_b1_preview"), Loc.text("boss_enter_prompt")], "its tab is the thread title and it shows the preview and Öppna tråden? (%s)" % dialogue._box.get_node("%Text").text)
	# Nej (btn_b) turns the link down: the player steps back into the room and is free to walk.
	await _tap_key(KEY_X)
	_expect(await _until(func() -> bool: return not _em.running and not dialogue.active, 3.0), "Nej ends the question")
	await _until(func() -> bool: return not _ow.is_moving(), 2.0)
	_expect(_plans.size() == asked and _ow.tile == Vector2i(16, 1) and _ow.facing == Vector2i.DOWN and not _ow.locked and _ow.room.id == "D3", "and the player steps back off the link, no stage started (%s %s)" % [str(_ow.tile), str(_ow.facing)])
	_expect(_ow.visible and is_zero_approx(_fade.get_node("Rect").color.a), "with no fade")
	# Ja goes on.
	_ow.start("D3", Vector2i(16, 1), Vector2i.UP)
	_ow._roller.grace = 0
	await _step(&"btn_up")
	_expect(await _until(func() -> bool: return dialogue.active and dialogue._box.state == 3, 6.0), "the second time it asks again")
	await _tap_a()
	_expect(await _until(func() -> bool: return _plans.size() == asked + 1, 6.0), "Ja starts the stage")
	_expect(_em.running and _plans.back().get("kind") == "boss" and _plans.back().get("stage_id") == "B1", "stepping onto D3's boss link starts stage B1")
	_expect(not _plans.back().has("confirm"), "the question is not part of the plan")
	_expect(_plans.back().get("mode") == "stub_stage" and _plans.back().get("area") == "D", "the stage row names stub_stage")
	await _until(func() -> bool: return _em._banner.visible, 2.0)
	_expect(_em._banner.text == "%s\n%s" % [Loc.text("boss_intro_stage", {"n": "1"}), Loc.text("thread_b1_title")], "the stage line reads the stage number and the thread's title (%s)" % _em._banner.text)
	_expect(await _until(func() -> bool: return _main.get_node("ModeHost").get_child_count() == 2, 3.0), "the stage scene is added")
	_expect(_main.get_node("ModeHost").get_child(1).name == "StubStage", "stub_stage.tscn is the stage")
	_gate_calls = 0
	_expect(await _until(func() -> bool: return not _resolved.is_empty() and _resolved.back()[0].get("kind") == "boss", 5.0), "the stage finishes")
	await _until(func() -> bool: return not _em.running, 3.0)
	_expect(_resolved.back()[1].outcome == "clear" and _resolved.back()[2].likes == 0, "the stub clears the stage and pays what it reports")
	# No thread holds a padlock any more (the barriers are on the map, which draws them when it is entered), so there is nothing to redraw.
	_expect(_gate_calls == 0, "a thread has no padlock to redraw after a stage (%d calls)" % _gate_calls)
	_expect(_ow.tile == Vector2i(16, 0) and not _ow.locked and _ow.visible, "the player is back on the boss link tile, unlocked")

	# Stub modes swap by changing data only: the same zone, another mode string in the table.
	_swap_table("battle", "stub_stage")
	_ow.start("MAP", from, Vector2i.RIGHT)
	before = _resolved.size()
	_em.start({"kind": "wild", "zone_id": "FIELD_A", "room": "MAP", "area": "S"})
	_expect(await _until(func() -> bool: return _main.get_node("ModeHost").get_child_count() == 2, 3.0), "the swapped table loads a scene")
	_expect(_main.get_node("ModeHost").get_child_count() == 2 and _main.get_node("ModeHost").get_child(1).name == "StubStage", "with the table row changed, the map runs stub_stage and no code changed")
	_expect(await _until(func() -> bool: return _resolved.size() > before, 5.0), "the swapped mode resolves")
	if _resolved.size() > before:
		_expect(_resolved.back()[1].outcome == "clear" and _resolved.back()[2].likes == 0 and _resolved.back()[2].points == 0, "a clear on a wild row pays only what the mode reports")
	await _until(func() -> bool: return not _em.running, 3.0)
	_em.table_path = _em.TABLE_PATH
	_em.reload_table()
	_expect(_em.rows_for("FIELD_A")[0].mode == "battle", "the shipped table is loaded again")

	# A mode that does not exist must not lock the game.
	_em.start({"kind": "wild", "zone_id": "FIELD_A", "mode": "no_such_mode", "enemy_id": "troll_bait", "level": 1})
	await _until(func() -> bool: return not _em.running, 4.0)
	_expect(not _em.running and _ow.visible and not _ow.locked and is_zero_approx(_fade.get_node("Rect").color.a), "a missing mode scene hands the overworld straight back")
	_em.start({"kind": "wild", "zone_id": "NOPE"})
	await _until(func() -> bool: return not _em.running, 4.0)
	_expect(not _em.running and not _ow.locked, "an unknown zone hands the overworld straight back")


## Writes the shipped table with one mode string replaced to user:// and loads it, as editing the data would.
func _swap_table(from_mode: String, to_mode: String) -> void:
	var text := FileAccess.get_file_as_string(_em.TABLE_PATH).replace(",%s\n" % from_mode, ",%s\n" % to_mode)
	if from_mode == "stage":  # a boss row that runs its battle (V12) is swapped with the stage rows
		text = text.replace("B1,boss,boss_beige,1,1,battle\n", "B1,boss,boss_beige,1,1,%s\n" % to_mode)
	var file := FileAccess.open("user://s4_swap.csv", FileAccess.WRITE)
	file.store_string(text)
	file.close()
	_em.table_path = "user://s4_swap.csv"
	_em.reload_table()


# ---- part 4: perks ----

func _check_perks() -> void:
	_em.restore({})
	_em.player_state = Callable()
	_expect(is_equal_approx(_em.chance_mult(), 1.0) and is_equal_approx(_ow.chance_mult, 1.0), "no perk, no Repel: the roll is unchanged")
	_em.player_state = func() -> Dictionary: return {"rank": 3}
	_expect(is_equal_approx(_em.chance_mult(), 1.0), "Entusiast has no encounter perk")
	_em.player_state = func() -> Dictionary: return {"rank": 4}
	_em.refresh_chance()
	_expect(is_equal_approx(_ow.chance_mult, 0.8), "Hedersmedlem rolls at x0.8 (%f)" % _ow.chance_mult)
	_em.use_repel()
	_expect(_em.repel_steps == _game.const_int("REPEL_STEPS") and is_equal_approx(_ow.chance_mult, 0.24), "a Repel on top of Hedersmedlem rolls at x0.24 (%f)" % _ow.chance_mult)
	for i in _game.const_int("REPEL_STEPS") - 1:
		_ow.stepped.emit(Vector2i.ZERO)
	_expect(_em.repel_steps == 1 and is_equal_approx(_ow.chance_mult, 0.24), "the Repel runs for 100 steps")
	_ow.stepped.emit(Vector2i.ZERO)
	_expect(_em.repel_steps == 0 and is_equal_approx(_ow.chance_mult, 0.8), "after the 100th step the Repel is over")
	_em.player_state = func() -> Dictionary: return {"rank": 0}
	_em.use_repel()
	_expect(is_equal_approx(_ow.chance_mult, 0.3), "a Repel alone rolls at x0.3")
	_em.restore({})
	_em.player_state = Callable()
	_main.queue_free()


# ---- helpers ----

## Game seconds, counted from the process delta.
## One tap of Z, the key of btn_a: down for a frame, then released (a real key event, as the player sends it).
func _tap_a() -> void:
	await _tap_key(KEY_Z)


## One tap of a key (X is btn_b).
func _tap_key(code: Key) -> void:
	for pressed in [true, false]:
		var key := InputEventKey.new()
		key.physical_keycode = code
		key.pressed = pressed
		Input.parse_input_event(key)
		await process_frame


func _wait(seconds: float) -> void:
	var until := _clock.seconds + seconds
	while _clock.seconds < until:
		await process_frame


## Waits until `cond` holds or `seconds` of game time pass; returns whether it held.
func _until(cond: Callable, seconds: float) -> bool:
	var until := _clock.seconds + seconds
	while _clock.seconds < until:
		if cond.call():
			return true
		await process_frame
	return cond.call()


## One step of the overworld, started by an action held for a frame, then until the step is finished.
func _step(action: StringName) -> void:
	Input.action_press(action)
	await process_frame
	Input.action_release(action)
	var guard := 0
	while _ow.is_moving() and guard < 120:
		await process_frame
		guard += 1
	await process_frame
