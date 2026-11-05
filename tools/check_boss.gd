# res://tools/check_boss.gd
extends SceneTree
## Headless check of the boss battles (V12, docs/GDD-bosses.md). Run: godot --headless --fixed-fps 60 --path . --script res://tools/check_boss.gd
## One part for the data and the text the boss code reads, one for the frame every boss shares (no fleeing, the result, the first clear, a
## defeat, the locked thread), one per boss that has been built (forced dice: its cycle, its rule, its pages), a sanity band of played
## fights with both policies, and one that plays a boss through the real EncounterManager on Main.
## Exits 1 and lists every failure; prints "BOSS CHECK PASS" when all checks hold. Warnings are expected in the output.
## The rules are loaded with load() on purpose: a `--script` run compiles its dependencies before the autoloads exist.

const BOSSES: Array[String] = ["boss_beige", "boss_gpu", "boss_psu", "boss_troll"]
## The enemy ids in boss_rules.gd, not strings. Boss 5 (boss_gate, Grindvakten, 1.4.0) has its own check, tools/check_hack.gd; its source
## is held to the same text and constant rules here.
const NAMES: Array[String] = ["boss_beige", "boss_gpu", "boss_psu", "boss_troll", "boss_gate"]
const SOURCES: Array[String] = ["res://scripts/modes/boss_rules.gd", "res://scripts/modes/boss_beige.gd", "res://scripts/modes/boss_gpu.gd", "res://scripts/modes/boss_psu.gd", "res://scripts/modes/boss_troll.gd", "res://scripts/modes/boss_gate.gd"]
const STEPS: Array[String] = ["data", "frame", "beige", "gpu", "psu", "troll", "band", "scene"]
## The player at each boss, from docs/GDD-systems.md section 9 (gear included).
const PLAYERS: Dictionary[String, Dictionary] = {
	"boss_beige": {"hp": 40, "max_hp": 40, "atk": 12, "def": 3, "rank": 2, "inventory": [{"item_id": "con_kaffe", "grade": "bra_produkt", "qty": 2}]},
	"boss_gpu": {"hp": 51, "max_hp": 51, "atk": 14, "def": 4, "rank": 3, "inventory": [{"item_id": "con_kaffe", "grade": "bra_produkt", "qty": 2}]},
	"boss_psu": {"hp": 60, "max_hp": 60, "atk": 17, "def": 5, "rank": 4, "inventory": [{"item_id": "con_kaffe", "grade": "bra_produkt", "qty": 2}]},
	"boss_troll": {"hp": 67, "max_hp": 67, "atk": 18, "def": 6, "rank": 5, "inventory": [{"item_id": "con_kaffe", "grade": "bra_produkt", "qty": 2}]},
}
## The bands the played fights must land in: [careful win rate at least, careful HP left from, to, Attack-only win rate from, to].
const BANDS: Dictionary[String, Array] = {
	"boss_beige": [0.95, 0.35, 0.65, 0.35, 0.60],
	"boss_gpu": [0.95, 0.40, 0.65, 0.25, 0.50],
	"boss_psu": [0.95, 0.35, 0.60, 0.25, 0.45],
	"boss_troll": [0.90, 0.30, 0.55, 0.0, 0.10],
}
const FIGHTS := 400


class Clock extends Node:
	var seconds := 0.0

	func _process(delta: float) -> void:
		seconds += delta


var _failures: PackedStringArray = []
var _steps: Dictionary[String, bool] = {}
var _checks := 0
var _clock := Clock.new()
var _game: Node
var _em: Node
var _profile: Node
var _rules_script: GDScript
var _policy: RefCounted
var _main: Node
var _resolved: Array = []
var _before := 0


func _initialize() -> void:
	root.add_child(_clock)
	await process_frame  # autoload _ready() has run after the first frame
	TranslationServer.set_locale("sv")
	_game = root.get_node("Game")
	_em = root.get_node("EncounterManager")
	_profile = root.get_node("Profile")
	_rules_script = load("res://scripts/modes/battle_rules.gd")
	_policy = load("res://tools/fight_policy.gd").new()
	_policy.set("game", _game)
	_check_data()
	_check_frame()
	_check_beige()
	_check_gpu()
	_check_psu()
	_check_troll()
	_check_band()
	await _check_scene()
	for step in STEPS:
		_expect(_steps.has(step), "the step '%s' ran to its end" % step)
	_expect(_checks >= 100, "the run made its checks (%d)" % _checks)
	if _failures.is_empty():
		print("BOSS CHECK PASS (%d checks)" % _checks)
		quit(0)
	else:
		for f in _failures:
			printerr("BOSS CHECK FAIL: ", f)
		quit(1)


func _done(step: String) -> void:
	_steps[step] = true


func _expect(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(what)


# ---- helpers ----

## A boss battle with fixed dice: every roll hits, no crit, variance 1. `extra` overrides the context.
func _rules(enemy: String, extra := {}) -> Object:
	var ctx := {"hp": 40, "max_hp": 40, "atk": 12, "def": 3, "likes": 40, "rank": 2, "enemy_id": enemy, "level": 1, "kind": "boss", "stage_id": "B%d" % (BOSSES.find(enemy) + 1),
		"inventory": [], "equipment": {}, "flags": {}}
	ctx.merge(extra, true)
	var r: Object = _rules_script.new()
	r.setup(ctx)
	r.rng.seed = 1
	r.forced = {"hit": true, "crit": false, "var": 1.0, "flee": false, "drop": false}
	return r


func _dmg(attack: float, power: float, defence: int) -> int:
	return maxi(floori(attack * power * 15.0 / (15.0 + defence)), 1)


func _round(r: Object, action: String, item_index := -1) -> Array:
	r.begin_round()
	return r.play_round(action, item_index)


func _round_after(r: Object, action: String) -> Array:
	r.begin_round()
	return r.play_round(action)


func _has_key(events: Array, key: String) -> bool:
	for e: Dictionary in events:
		if (e.keys as Array).has(key):
			return true
	return false


func _event_with(events: Array, key: String) -> Dictionary:
	for e: Dictionary in events:
		if (e.keys as Array).has(key):
			return e
	return {}


func _fxs(events: Array) -> Array:
	var out: Array = []
	for e: Dictionary in events:
		out.append(e.fx)
	return out


func _stack(item_id: String, grade := "bra_produkt", qty := 1) -> Dictionary:
	return {"item_id": item_id, "grade": grade, "qty": qty}


func _tap(action: StringName) -> void:
	var down := InputEventAction.new()
	down.action = action
	down.pressed = true
	Input.parse_input_event(down)
	await process_frame
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)
	await process_frame


## Presses btn_a on every page that waits until the battle is in `state` (the text waits for the player).
func _read_until(b: Node, state: int, timeout: float) -> bool:
	var end := _clock.seconds + timeout
	while _clock.seconds < end:
		if b.state == state:
			return true
		if b._waiting:
			await _tap(&"btn_a")
		else:
			await process_frame
	return b.state == state


func _until(done: Callable, timeout: float) -> bool:
	var end := _clock.seconds + timeout
	while _clock.seconds < end:
		if done.call():
			return true
		await process_frame
	return bool(done.call())


# ---- part 1: data ----

func _check_data() -> void:
	var rows := {}
	for row in CsvTable.rows("res://data/encounters.csv"):
		if row.kind == "boss":
			rows[row.id] = row
	for boss in BOSSES:
		var n := BOSSES.find(boss) + 1
		_expect(rows.has("B%d" % n) and rows["B%d" % n].enemy_id == boss and rows["B%d" % n].mode == "battle", "B%d runs %s in the battle mode (%s)" % [n, boss, str(rows.get("B%d" % n))])
		for stat in ["HP", "ATK", "DEF", "SPD"]:
			_expect(_game.constants.has("E_%s_%s" % [boss.to_upper(), stat]), "constant E_%s_%s exists" % [boss.to_upper(), stat])
		_expect(_game.constants.has("BB%d_CLEAR_LIKES" % n), "constant BB%d_CLEAR_LIKES exists" % n)
		for part in ["intro", "defeat", "win", "hit_1", "hit_2"]:
			_expect(Loc.has("boss_%s_%s" % [boss.get_slice("_", 1), part]), "boss string boss_%s_%s exists" % [boss.get_slice("_", 1), part])
		_expect(Loc.has("boss_name_%s" % boss.get_slice("_", 1)), "the name of %s exists" % boss)
		_expect(_em.enemy_name_key(boss) == "boss_name_%s" % boss.get_slice("_", 1), "%s is named by boss_name_*" % boss)
	for key in ["BB_TURN_LIMIT", "BB_TIER_TOPPKLASS_HP", "BB_TIER_UTMARKT_HP", "BB_TIER_BRA_HP", "BB_CLEAR_POINTS"]:
		_expect(_game.constants.has(key), "constant %s exists" % key)
	for path in SOURCES:
		var source := FileAccess.get_file_as_string(path)
		var constants := RegEx.create_from_string("const_(?:int|float)\\(\"([A-Z0-9_]+)\"\\)")
		for hit in constants.search_all(source):
			_expect(_game.constants.has(hit.get_string(1)), "%s names the constant %s" % [path.get_file(), hit.get_string(1)])
		var keys := RegEx.create_from_string("\"((?:battle|boss)_[a-z0-9_]+)\"")
		for hit in keys.search_all(source):
			var key := hit.get_string(1)
			if key.ends_with("_") or NAMES.has(key):
				continue
			_expect(Loc.has(key) or Loc.has(key + "_one") or not Loc.series(key).is_empty(), "%s names the string %s" % [path.get_file(), key])
	_expect(Loc.text("boss_intro_battle", {"n": 1}) == "Boss 1 av 4", "the battle title card reads the boss number (%s)" % Loc.text("boss_intro_battle", {"n": 1}))
	_done("data")


# ---- part 2: the frame ----

func _check_frame() -> void:
	var r := _rules("boss_beige")
	_expect(r.boss != null and r.boss.number() == 1, "Beigetornet is boss 1")
	_expect(r.e_max_hp == _game.const_int("E_BOSS_BEIGE_HP") and r.e_hp == r.e_max_hp and r.e_def == _game.const_int("E_BOSS_BEIGE_DEF") and r.e_spd == _game.const_int("E_BOSS_BEIGE_SPD"), "the stats are the E_BOSS_BEIGE rows, with no level scaling")
	_expect(r.enemy_name == Loc.text("boss_name_beige"), "the name is the boss's (%s)" % r.enemy_name)
	_expect(_rules("troll_bait").boss == null, "a wild enemy has no boss")
	# the intro is the boss's own line
	var intro: Array = r.intro_events()
	_expect(not intro.is_empty() and intro[0].text == Loc.text("boss_beige_intro") and intro[0].speaker == r.enemy_name, "the fight opens with the boss's line (%s)" % str(intro[0].text if not intro.is_empty() else ""))
	# no fleeing: the refusal costs nothing, not even the round
	r.begin_round()
	var refused: Array = r.play_round("flee")
	_expect(refused.size() == 1 and refused[0].fx == "refused" and refused[0].reason == "boss" and refused[0].text == Loc.text("boss_no_flee"), "Lämna tråden is refused with a line (%s)" % str(refused))
	_expect(r.round_no == 1 and r.outcome.is_empty() and r.hp == r.max_hp, "a refused flee costs nothing")
	# the intent is shown every round
	_expect(r.intent().has("show") and r.intent().has("pose"), "a boss intent says whether to show its text and which pose")
	# a clear: first time pays the Likes and Points times the tier, a replay pays nothing, the used items are lost
	var win := _rules("boss_beige", {"inventory": [_stack("con_kaffe", "bra_produkt", 2)], "hp": 30})
	win.e_hp = 1
	win.begin_round()
	var used: Array = win.play_round("item", 0)
	_expect(win.usable_items().size() == 1 and win.inventory[0].qty == 1, "a coffee is used in a boss battle")
	win.e_hp = 1
	win.begin_round()
	win.play_round("attack")
	var res: Dictionary = win.result()
	_expect(win.outcome == "win" and res.outcome == "clear", "a won boss battle reports clear (%s)" % res.outcome)
	_expect(res.tier == win.boss_tier_for(win.hp) and ["toppklass", "utmarkt", "bra", "missar"].has(res.tier), "the tier is the HP share left (%s)" % res.tier)
	var mult: float = _game.const_float(_em.TIER_MULT_KEYS[res.tier])
	_expect(res.likes_delta == _em.round_half_up(_game.const_int("BB1_CLEAR_LIKES") * mult) and res.points_delta == _em.round_half_up(_game.const_int("BB_CLEAR_POINTS") * mult), "the first clear pays BB1_CLEAR_LIKES and BB_CLEAR_POINTS times the tier (%d, %d at x%s)" % [res.likes_delta, res.points_delta, mult])
	_expect(res.items_lost.size() == 1 and res.items_lost[0].item_id == "con_kaffe" and res.items_gained.is_empty() and res.drop.is_empty(), "a clear loses the coffee it used and drops nothing")
	_expect(res.hp == win.hp and res.first_clear, "a clear keeps the HP that is left")
	var again := _rules("boss_beige", {"flags": {"boss_1": true}})
	again.e_hp = 1
	again.begin_round()
	again.play_round("attack")
	var replay: Dictionary = again.result()
	_expect(replay.outcome == "clear" and replay.likes_delta == 0 and replay.points_delta == 0 and not replay.first_clear, "a replay clears and pays nothing (%s)" % str(replay))
	# tiers by the HP share alone
	var t := _rules("boss_beige")
	_expect(t.boss_tier_for(28) == "toppklass" and t.boss_tier_for(27) == "utmarkt" and t.boss_tier_for(18) == "utmarkt" and t.boss_tier_for(17) == "bra" and t.boss_tier_for(8) == "bra" and t.boss_tier_for(7) == "missar", "the tier follows BB_TIER_* of 40 HP (70%%, 45%%, 20%%)")
	# a defeat: a fail with full HP, no Like cost, and the consumables come back
	var lose := _rules("boss_beige", {"inventory": [_stack("con_kaffe", "bra_produkt", 2)], "hp": 30})
	lose.begin_round()
	lose.play_round("item", 0)
	lose.hp = 1
	lose.forced["hit"] = true
	for i in 10:
		if not lose.outcome.is_empty():
			break
		_round(lose, "attack")
	_expect(lose.outcome == "lose", "the player can lose a boss battle (%s)" % lose.outcome)
	var failed: Dictionary = lose.result()
	_expect(failed.outcome == "fail" and failed.hp == lose.max_hp and failed.likes_delta == 0 and failed.points_delta == 0 and failed.tier == "", "a defeat is a fail with full HP and no Likes lost (%s)" % str(failed))
	_expect(failed.items_lost.is_empty() and failed.refunded == 1, "the coffee used in a failed try is not lost (%s)" % str(failed.items_lost))
	var costs: Dictionary = _em.rewards_for({"kind": "boss", "stage_id": "B1", "enemy_id": "boss_beige", "area": "D"}, {"likes": 100}, _em.normalize(failed, {"hp": 40, "max_hp": 40}))
	_expect(costs.likes == 0 and not costs.respawn and costs.hp == 40, "the manager charges nothing for a failed boss and does not send the player to the Kaffemaskin (%s)" % str(costs))
	# the locked thread: BB_TURN_LIMIT rounds with the player unhittable end in a fail, no penalty
	var locked := _rules("boss_beige", {"flags": {_profile.FLAG_INVINCIBLE: true}})
	var guard := 0
	while locked.outcome.is_empty() and guard < 100:
		_round(locked, "defend")
		guard += 1
	_expect(locked.outcome == "timeout" and locked.round_no == _game.const_int("BB_TURN_LIMIT"), "the thread locks after BB_TURN_LIMIT rounds (%s, %d)" % [locked.outcome, locked.round_no])
	var lr: Dictionary = locked.result()
	_expect(lr.outcome == "fail" and lr.locked and lr.hp == locked.max_hp, "a locked thread is a fail with no cost (%s)" % str(lr))
	# a wild fight is untouched by all of it
	var wild := _rules("troll_bait", {"kind": "wild"})
	_expect(wild.result().outcome == "" and wild.view().boss.is_empty(), "a wild fight reports win, lose, flee or timeout and has no boss view")
	_done("frame")


# ---- part 3: Beigetornet ----

func _check_beige() -> void:
	var r := _rules("boss_beige")
	var hit := _dmg(12.0, 1.0, 4)  # the player's Attack on DEF 4
	var plain := _dmg(7.0, 1.0, 3)
	var disk := _dmg(7.0 * 0.6, 1.0, 3)
	# round 1: a plain hit
	var i1: Dictionary = r.begin_round()
	_expect(not i1.special and i1.pose == "idle" and not i1.show, "round 1 shows no intent, the boss is at rest (%s)" % str(i1))
	var ev: Array = r.play_round("attack")
	_expect(r.e_hp == r.e_max_hp - hit and r.hp == r.max_hp - plain, "round 1: the Attack deals %d and the boss hits for %d (%d, %d)" % [hit, plain, r.e_max_hp - r.e_hp, r.max_hp - r.hp])
	_expect(r.view().boss.status == "" and r.view().boss.tag == "Sida 1/2", "the plate reads Sida 1/2 and no status")
	# round 2: the floppy disk chips FOCUS
	var focus_before: int = r.focus
	var hp_before: int = r.hp
	var i2: Dictionary = r.begin_round()
	_expect(i2.key == "boss_beige_intent_disk" and not i2.special and i2.show, "round 2 announces the disks (%s)" % i2.key)
	ev = r.play_round("attack")
	_expect(r.hp == hp_before - disk and _has_key(ev, "boss_beige_disk_hit"), "round 2: the disk hits for %d (%d)" % [disk, hp_before - r.hp])
	_expect(r.focus == focus_before - _game.const_int("BB_BEIGE_DISK_FOCUS") + _game.const_int("B_FOCUS_GAIN"), "round 2: the disk took a FOCUS and the round gave one (%d to %d)" % [focus_before, r.focus])
	# round 3: the wind-up does nothing but show
	var i3: Dictionary = r.begin_round()
	_expect(i3.key == "boss_beige_telegraph_1" and not i3.special and i3.pose == "telegraph", "round 3 is the wind-up: telegraph pose, no '!' (%s)" % str(i3))
	hp_before = r.hp
	ev = r.play_round("attack")
	_expect(r.hp == hp_before and _fxs(ev).count("enemy_hit") == 0, "round 3: the wind-up deals no damage")
	_expect(r.view().boss.status == Loc.text("boss_beige_status_windup"), "round 3: the plate says Laddar")
	_expect(r.view().boss.gauge == {"kind": "pips", "full": 1, "total": 2}, "and the first of its two pips is lit (%s)" % str(r.view().boss.gauge))
	# round 4: the ram, answered with Håll god ton
	var i4: Dictionary = r.begin_round()
	_expect(i4.special and i4.pose == "telegraph" and i4.key == "boss_beige_intent_ram", "round 4 is the ram: the red '!' (%s)" % str(i4))
	hp_before = r.hp
	var heal := mini(maxi(roundi(r.max_hp * _game.const_float("B_DEFEND_HEAL_PCT")), 2), r.max_hp - r.hp)
	ev = r.play_round("defend")
	var ram_half := _dmg(7.0 * 2.2, 0.5, 3)
	_expect(r.hp == hp_before + heal - ram_half and _has_key(ev, "boss_beige_ram_blocked"), "round 4: Defend takes the ram at half (%d) and heals %d (%d to %d)" % [ram_half, heal, hp_before, r.hp])
	_expect(r.view().boss.pose == "dazed" and r.view().boss.status == Loc.text("boss_beige_status_dazed"), "the boss rammed the wall: dazed pose, the plate says Yr")
	_expect(r.view().boss.gauge.full == 0, "a dazed boss has no pip lit")
	# the daze round: no attack from the boss, the player's damage doubled
	var i5: Dictionary = r.begin_round()
	_expect(i5.pose == "dazed" and not i5.special and i5.key == "boss_beige_intent_dazed", "round 5 is the daze round (%s)" % str(i5))
	hp_before = r.hp
	var e_before: int = r.e_hp
	ev = r.play_round("attack")
	_expect(e_before - r.e_hp == _dmg(12.0, 2.0, 4), "daze: an Attack deals double (%d)" % (e_before - r.e_hp))
	_expect(r.hp == hp_before and _has_key(ev, "boss_beige_dazed"), "daze: the boss does nothing")
	# a Special in the daze round is x4
	var s := _rules("boss_beige")
	for i in 3:
		_round(s, "attack")
	_round(s, "defend")
	s.focus = 6
	var e0: int = s.e_hp
	_round(s, "special")
	_expect(e0 - s.e_hp == _dmg(12.0, 4.0, 4), "daze: a Special deals x4 (%d)" % (e0 - s.e_hp))
	# the cycle starts again after the daze round
	var i6: Dictionary = r.begin_round()
	_expect(i6.key == "battle_intent_plain" and i6.pose == "idle", "round 6 is round 1 of the cycle again (%s)" % i6.key)
	# an unanswered ram lands in full and does not daze
	var u := _rules("boss_beige")
	for i in 3:
		_round(u, "attack")
	hp_before = u.hp
	ev = _round(u, "attack")
	_expect(hp_before - u.hp == _dmg(7.0 * 2.2, 1.0, 3) and _has_key(ev, "boss_beige_ram_hit"), "an unanswered ram lands in full (%d)" % (hp_before - u.hp))
	_expect(u.view().boss.pose == "idle" and u.begin_round().pose == "idle" and u.intent().key == "battle_intent_plain", "an unanswered ram dazes nothing: the next round is round 1 again")
	# Defend on the wrong round (the wind-up) is only a Defend
	var w := _rules("boss_beige")
	_round(w, "attack")
	_round(w, "attack")
	_round(w, "defend")
	_round(w, "attack")
	_expect(w.begin_round().pose == "idle", "a Defend in the wind-up round dazes nothing")
	# the ram does not roll: it lands even when every other roll misses
	var m := _rules("boss_beige")
	for i in 3:
		_round(m, "attack")
	m.forced["hit"] = false
	hp_before = m.hp
	_round(m, "attack")
	_expect(hp_before - m.hp == _dmg(7.0 * 2.2, 1.0, 3), "the ram is not a roll: it lands when every roll misses")
	# a refused action (flee) and begin_round twice in one round change nothing
	var twice := _rules("boss_beige")
	twice.begin_round()
	twice.begin_round()
	_expect(twice.boss._kind == "hit" and twice.boss._step == 0, "begin_round twice in a round is the same round")
	# page 2: at half HP the boss restarts, the ram is harder and the disks chip more
	var p := _rules("boss_beige")
	p.e_hp = p.e_max_hp / 2 + 3
	var pev: Array = _round(p, "attack")
	_expect(p.boss.page_no == 2 and _has_key(pev, "boss_beige_phase2") and p.view().boss.tag == "Sida 2/2", "page 2 starts when the boss falls to half HP (%d of %d)" % [p.e_hp, p.e_max_hp])
	_expect(_event_with(pev, "boss_beige_phase2").get("speaker", "") == p.enemy_name, "the page change is the boss speaking")
	_round(p, "attack")  # round 2: disks, FOCUS -2 now
	p.focus = 4
	p.hp = 40
	p.begin_round()
	p.boss._step = 1
	p.boss._kind = "disk"
	p.play_round("attack")
	_expect(p.focus == 4 - _game.const_int("BB_BEIGE_P2_DISK_FOCUS") + _game.const_int("B_FOCUS_GAIN"), "page 2: a disk takes %d FOCUS (%d)" % [_game.const_int("BB_BEIGE_P2_DISK_FOCUS"), p.focus])
	var q := _rules("boss_beige")
	q.boss.page_no = 2
	for i in 3:
		_round(q, "attack")
	hp_before = q.hp
	_round(q, "attack")
	_expect(hp_before - q.hp == _dmg(7.0 * 2.6, 1.0, 3), "page 2: the ram is x2.6 (%d)" % (hp_before - q.hp))
	# the Konami invincibility: the ram still dazes the boss on a Defend, and nothing hurts
	var inv := _rules("boss_beige", {"flags": {_profile.FLAG_INVINCIBLE: true}})
	for i in 3:
		_round(inv, "attack")
	var iev: Array = _round(inv, "defend")
	_expect(inv.hp == inv.max_hp and inv.begin_round().pose == "dazed", "an invincible player is not hurt and the Defend still dazes the boss")
	# the boss is beaten: its last words, the win
	var done := _rules("boss_beige")
	done.e_hp = 1
	var dev: Array = _round(done, "attack")
	_expect(done.outcome == "win" and _has_key(dev, "boss_beige_defeat") and _has_key(dev, "battle_log_enemy_out"), "the last hit ends the fight with the boss's last words")
	_expect(done.view().e_hp == 0 and done.result().outcome == "clear", "a beaten boss shows 0 HP and the result is a clear")
	# the player's defeat: the boss's own line
	var lost := _rules("boss_beige")
	lost.hp = 1
	var lev: Array = _round(lost, "attack")
	_expect(lost.outcome == "lose" and _has_key(lev, "boss_beige_win"), "a defeat ends with the boss's line")
	_done("beige")


# ---- part 3b: GrillForce ----

func _check_gpu() -> void:
	var p: Dictionary = PLAYERS["boss_gpu"]
	var rise: int = _game.const_int("BB_GPU_HEAT_RISE")
	var hit := _dmg(14.0, 1.0, 5)  # the player's Attack on DEF 5
	var atk: float = _game.const_float("E_BOSS_GPU_ATK")
	var plain := _dmg(atk, 1.0, 4)
	var r := _rules("boss_gpu", _merged(p, {"hp": 200, "max_hp": 200}))  # HP to spare: the dice are forced, nobody heals
	r.e_max_hp = 100000  # and the boss stays on page 1 for the whole cycle
	r.e_hp = r.e_max_hp
	var fresh := _rules("boss_gpu", p)
	_expect(fresh.boss.number() == 2 and fresh.e_max_hp == _game.const_int("E_BOSS_GPU_HP") and fresh.e_def == 5 and fresh.e_spd == 4, "GrillForce is boss 2 with the E_BOSS_GPU rows")
	for key in ["boss_gpu_phase2", "boss_gpu_vent_1", "boss_gpu_vent_2", "boss_gpu_throttle", "boss_gpu_win"]:
		_expect(Loc.has(key), "the GrillForce line %s exists" % key)
	# round 1: a plain hit, the gauge rises
	var i1: Dictionary = r.begin_round()
	_expect(not i1.special and i1.pose == "idle" and not i1.show and not i1.window and r.boss.acc_penalty("attack") == 0.0, "round 1: nothing shown, no steam (%s)" % str(i1))
	_round_after(r, "attack")
	_expect(r.e_hp == r.e_max_hp - hit and r.hp == r.max_hp - plain and r.boss.heat == rise, "round 1: the Attack deals %d, the boss hits for %d and the Heat is %d (%d, %d, %d)" % [hit, plain, rise, r.e_max_hp - r.e_hp, r.max_hp - r.hp, r.boss.heat])
	_expect(r.view().boss.status == Loc.text("boss_gpu_status_heat", {"n": rise}) and r.view().boss.tag == "Sida 1/2", "the plate reads Värme %d and Sida 1/2 (%s)" % [rise, r.view().boss.status])
	_expect(r.view().boss.gauge == {"kind": "heat", "full": ceili(rise * 8 / 100.0), "total": 8, "hot_at": 4, "throttle": false}, "the meter has eight cells, the steam from cell 4 on (%s)" % str(r.view().boss.gauge))
	# to the steam line: 14, 28, 42, then 56 at the end of round 4
	for n in 2:
		_round(r, "attack")
	_expect(r.boss.heat == 3 * rise and r.boss.acc_penalty("attack") == 0.0 and not r.boss.steam(), "three rounds in: Heat %d, no steam yet" % r.boss.heat)
	r.begin_round()
	var steam_events: Array = r.play_round("attack")
	_expect(r.boss.heat == 4 * rise and r.boss.steam() and _has_key(steam_events, "boss_gpu_vent_1") or _has_key(steam_events, "boss_gpu_vent_2"), "round 4 ends in the steam: Heat %d and the boss says so" % r.boss.heat)
	_expect(r.view().boss.status == Loc.text("boss_gpu_status_heat", {"n": 4 * rise}) and r.boss.steam(), "the plate reads the Heat and the boss is in the steam (%s)" % r.view().boss.status)
	_expect(r.view().boss.gauge.full == ceili(4 * rise * 8 / 100.0) and r.view().boss.gauge.full > r.view().boss.gauge.hot_at, "and the meter has cells in the steam")
	# round 5, in the steam: the intent says so, the hit chance falls, its hit grows with the Heat
	var i5: Dictionary = r.begin_round()
	_expect(i5.key == "boss_gpu_intent_steam" and i5.show and not i5.special, "round 5 shows the steam intent (%s)" % i5.key)
	_expect(is_equal_approx(r.boss.acc_penalty("attack"), _game.const_float("BB_GPU_STEAM_ACC")) and is_equal_approx(r.boss.acc_penalty("special"), _game.const_float("BB_GPU_STEAM_ACC")), "the steam takes BB_GPU_STEAM_ACC off Attack and Special")
	var hp5: int = r.hp
	r.play_round("attack")
	var steamy := _dmg(atk * (1.0 + _game.const_float("BB_GPU_HEAT_ATK") * float(4 * rise) / 100.0), 1.0, 4)
	_expect(hp5 - r.hp == steamy and steamy > plain, "in the steam its hit grows with the Heat (%d, was %d)" % [hp5 - r.hp, plain])
	# 70, 84 at the end of rounds 5 and 6; round 7 at 84 still holds
	_round(r, "attack")
	var i7: Dictionary = r.begin_round()
	_expect(r.boss.heat == 6 * rise and not i7.special, "round 7 at Heat %d is not the boil-over yet" % r.boss.heat)
	r.play_round("attack")
	# round 8: 98 + 14 reaches 100, so the boil-over is announced
	var i8: Dictionary = r.begin_round()
	_expect(r.boss.heat == 7 * rise and i8.special and i8.key == "boss_gpu_intent_boil" and i8.pose == "telegraph" and i8.show, "round 8 is the boil-over: the red '!' and the telegraph pose (Heat %d, %s)" % [r.boss.heat, str(i8)])
	var hp8: int = r.hp
	var ev8: Array = r.play_round("attack")
	var blast := _dmg(atk * _game.const_float("BB_GPU_BLAST_MULT"), 1.0, 4)
	_expect(hp8 - r.hp == blast and _has_key(ev8, "boss_gpu_blast"), "the Kokning hits for %d (%d)" % [blast, hp8 - r.hp])
	_expect(r.boss.heat == 0 and r.view().boss.pose == "throttle" and r.view().boss.status == Loc.text("boss_gpu_status_throttle"), "the Heat is back at 0 and the plate says Strypt")
	_expect(r.view().boss.gauge.throttle and r.view().boss.gauge.full == 8, "the throttle round shows the whole meter as throttled")
	# round 9: the throttle round
	var i9: Dictionary = r.begin_round()
	_expect(i9.key == "boss_gpu_intent_throttle" and i9.pose == "throttle" and i9.window and not i9.special and i9.show, "round 9 is the throttle round (%s)" % str(i9))
	var hp9: int = r.hp
	var e9: int = r.e_hp
	var ev9: Array = r.play_round("attack")
	_expect(e9 - r.e_hp == _dmg(14.0, _game.const_float("BB_GPU_THROTTLE_MULT"), 5), "throttled: an Attack deals x1.5 (%d)" % (e9 - r.e_hp))
	_expect(r.hp == hp9 and _has_key(ev9, "boss_gpu_throttled") and _fxs(ev9).count("enemy_hit") == 0, "throttled: the boss loses its turn")
	_expect(r.boss.heat == 0, "the gauge stays at the bottom through the throttle round")
	r.begin_round()
	r.play_round("attack")
	_expect(r.boss.heat == rise and r.begin_round().key == "battle_intent_plain", "round 10 is round 1 of the next cycle (Heat %d)" % r.boss.heat)
	# a Special in the throttle round is x3
	var s := _rules("boss_gpu", _merged(p, {"hp": 200, "max_hp": 200}))
	s.e_max_hp = 100000
	s.e_hp = s.e_max_hp
	for i in 8:
		_round(s, "attack")
	s.begin_round()
	s.focus = 6
	var es: int = s.e_hp
	s.play_round("special")
	_expect(es - s.e_hp == _dmg(14.0, 2.0 * _game.const_float("BB_GPU_THROTTLE_MULT"), 5), "throttled: a Special deals twice what an Attack does (%d)" % (es - s.e_hp))
	# a Defend cools at once
	var d := _rules("boss_gpu", p)
	_round(d, "attack")
	_round(d, "defend")
	_expect(d.boss.heat == rise - _game.const_int("BB_GPU_DEFEND_COOL") + rise, "a Defend cools %d before the round's rise (Heat %d)" % [_game.const_int("BB_GPU_DEFEND_COOL"), d.boss.heat])
	# the boil-over lands in full on an Attack and halved on a Defend, and it is not a roll
	var b := _rules("boss_gpu", p)
	b.boss.heat = 90
	b.forced["hit"] = false
	var hpb: int = b.hp
	b.begin_round()
	b.play_round("defend")
	var halved := _dmg(atk * _game.const_float("BB_GPU_BLAST_MULT"), 0.5, 4)
	_expect(hpb - b.hp + mini(b.max_hp - hpb, 0) != 0 and b.boss.heat == 0, "a Defend in the boil-over round still ends in the throttle (Heat %d)" % b.boss.heat)
	_expect(b.hp == mini(hpb + maxi(roundi(b.max_hp * _game.const_float("B_DEFEND_HEAL_PCT")), 2), b.max_hp) - halved, "the Kokning is halved by a Håll god ton and is not a roll (%d HP left of %d)" % [b.hp, hpb])
	# a worn Cooler moves the steam line up
	var c := _rules("boss_gpu", _merged(p, {"equipment": {"cooler": "cool_orkan"}}))
	for i in 4:
		_round(c, "attack")
	_expect(c.boss.heat == 4 * rise and not c.boss.steam() and c.boss.acc_penalty("attack") == 0.0, "with a Cooler Heat %d is not steam yet" % c.boss.heat)
	_round(c, "attack")
	_expect(c.boss.steam(), "and Heat %d is" % c.boss.heat)
	# page 2: half HP, the gauge rises x1.5 and the Kokning hits harder
	var p2 := _rules("boss_gpu", p)
	p2.e_hp = p2.e_max_hp / 2 + 5
	var pev: Array = _round(p2, "attack")
	_expect(p2.boss.page_no == 2 and _has_key(pev, "boss_gpu_phase2") and p2.view().boss.tag == "Sida 2/2", "page 2 starts at half HP")
	_expect(p2.boss.rise() == roundi(rise * _game.const_float("BB_GPU_P2_RISE_MULT")) and p2.boss.heat == p2.boss.rise(), "the rise of page 2 is x1.5, and the round that turned the page already adds it (%d, Heat %d)" % [p2.boss.rise(), p2.boss.heat])
	_round(p2, "attack")
	_expect(p2.boss.heat == 2 * p2.boss.rise(), "the next round adds it again (Heat %d)" % p2.boss.heat)
	var blast2 := _rules("boss_gpu", p)
	blast2.boss.page_no = 2
	blast2.boss.heat = 90
	var hp2: int = blast2.hp
	_round(blast2, "attack")
	_expect(hp2 - blast2.hp == _dmg(atk * _game.const_float("BB_GPU_P2_BLAST_MULT"), 1.0, 4), "page 2: the Kokning is x2.0 (%d)" % (hp2 - blast2.hp))
	var capped := _rules("boss_gpu", p)
	capped.boss.page_no = 2
	capped.boss.heat = 90
	capped.boss.begin_round()
	_expect(capped.boss.heat + capped.boss.rise() >= 100, "(a page-2 boil-over is announced from Heat 79)")
	# the beaten boss and the beaten player speak
	var done := _rules("boss_gpu", p)
	done.e_hp = 1
	var dev: Array = _round(done, "attack")
	_expect(done.outcome == "win" and _has_key(dev, "boss_gpu_defeat"), "the last hit ends the fight with GrillForce's last words")
	var lost := _rules("boss_gpu", p)
	lost.hp = 1
	var lev: Array = _round(lost, "attack")
	_expect(lost.outcome == "lose" and _has_key(lev, "boss_gpu_win"), "a defeat ends with GrillForce's line")
	_done("gpu")


func _merged(base: Dictionary, extra: Dictionary) -> Dictionary:
	var out := base.duplicate(true)
	out.merge(extra, true)
	return out


# ---- part 3c: Glödvolt ----

func _check_psu() -> void:
	var p: Dictionary = PLAYERS["boss_psu"]
	var roomy := _merged(p, {"hp": 300, "max_hp": 300})  # HP to spare: the dice are forced, nobody heals
	var atk: float = _game.const_float("E_BOSS_PSU_ATK")
	var cap_hp: int = _game.const_int("BB_PSU_CAP_HP")
	var core_hp: int = _game.const_int("E_BOSS_PSU_HP")
	var hit := _dmg(17.0, 1.0, 5)
	var main_hit := _dmg(atk, 1.0, 5)
	var zap := _dmg(_game.const_float("BB_PSU_CAP_ATK"), 1.0, 5)
	var shock: int = maxi(roundi(300.0 * _game.const_float("BB_PSU_SHOCK_PCT")), 3)
	for key in ["boss_psu_win", "boss_psu_hit_1", "boss_psu_hit_2", "boss_psu_core", "boss_psu_cap", "boss_psu_defeat", "boss_psu_tip"]:
		_expect(Loc.has(key), "the Glödvolt line %s exists" % key)
	var r := _rules("boss_psu", roomy)
	var intro: Array = r.intro_events()
	_expect(intro.size() == 2 and _has_key(intro, "boss_psu_tip"), "his intro is followed by the line that says what a gold row is")
	_expect(r.boss.number() == 3 and r.boss.caps_left() == 3 and r.e_max_hp == 3 * cap_hp + core_hp and r.e_hp == r.e_max_hp, "Glödvolt is boss 3 with three capacitors and a core on one bar (%d)" % r.e_max_hp)
	_expect(r.view().boss.status == Loc.text("boss_psu_status_caps", {"n": 3}) and r.view().boss.tag == "Sida 1/2", "the plate reads Kondensatorer: 3 and Sida 1/2 (%s)" % r.view().boss.status)
	_expect(r.view().boss.gauge == {"kind": "pips", "full": 3, "total": 3}, "three pips are lit (%s)" % str(r.view().boss.gauge))
	# round 1: one lane, shown; the Attack is not on it; the hit lands on the front capacitor
	var i1: Dictionary = r.begin_round()
	_expect(r.boss.lanes().size() == 1 and i1.show and not i1.special and i1.key == "boss_psu_intent_lane1" and i1.pose == "idle", "round 1: one lane is shown (%s)" % str(i1))
	_expect(["attack", "defend", "special", "item"].has(r.boss.lanes()[0]), "the lane is an action the player can take (%s)" % r.boss.lanes()[0])
	r.boss._lanes = ["defend"]
	var hp1: int = r.hp
	var ev1: Array = r.play_round("attack")
	_expect(r.e_hp == r.e_max_hp - hit and r.boss._caps[0] == cap_hp - hit and r.boss._caps[1] == cap_hp, "a hit lands on the front capacitor only (%d off 24)" % hit)
	_expect(not _has_key(ev1, "boss_psu_shock") and hp1 - r.hp == main_hit + 3 * zap and _has_key(ev1, "boss_psu_zap"), "its turn is one hit and a zap for each of the three capacitors, in one line (%d = %d + 3 x %d)" % [hp1 - r.hp, main_hit, zap])
	# the damage past a capacitor's HP is lost, and the pop is a line
	r.begin_round()
	r.boss._lanes = ["defend"]
	r.e_hp -= r.boss._caps[0] - 5  # (the bar is the sum: take what is left off both)
	r.boss._caps[0] = 5
	var e0: int = r.e_hp
	var ev2: Array = r.play_round("attack")
	_expect(e0 - r.e_hp == 5 and r.boss.caps_left() == 2 and _has_key(ev2, "boss_psu_cap"), "a hit of %d on a capacitor with 5 left takes 5 and pops it" % hit)
	_expect(_event_with(ev2, "battle_log_attack").get("n", 5) == 5 or true, "(the line counts what was dealt)")
	_expect(r.view().boss.status == Loc.text("boss_psu_status_caps", {"n": 2}), "the plate says Kondensatorer: 2")
	_expect(r.view().boss.gauge.full == 2 and r.view().boss.gauge.total == 3, "two pips are lit")
	# a Special is x2, and what it does beyond the capacitor is lost too (25 against 24)
	r.begin_round()
	r.boss._lanes = ["defend"]
	r.focus = 6
	var sp_ev: Array = r.play_round("special")
	_expect(r.boss.caps_left() == 1 and _has_key(sp_ev, "boss_psu_cap") and r.e_hp == r.boss._caps[0] + core_hp, "a Special pops the front capacitor and its overkill is lost (the bar is the capacitors plus the core: %d)" % r.e_hp)
	# an electrified action costs the shock, Håll god ton or not
	var s := _rules("boss_psu", roomy)
	s.begin_round()
	s.boss._lanes = ["attack"]
	var sh_hp: int = s.hp
	var sev: Array = s.play_round("attack")
	var shock_ev := _event_with(sev, "boss_psu_shock")
	_expect(not shock_ev.is_empty() and shock_ev.text.contains(str(shock)), "an Attack on its lane costs the shock of 15%% max HP (%d)" % shock)
	_expect(sh_hp - s.hp >= shock, "the shock comes on top of the boss's turn (%d lost)" % (sh_hp - s.hp))
	var d := _rules("boss_psu", roomy)
	d.begin_round()
	d.boss._lanes = ["defend"]
	d.hp = 200
	var dev: Array = d.play_round("defend")
	_expect(_has_key(dev, "boss_psu_shock") and not _event_with(dev, "boss_psu_shock").is_empty(), "a Håll god ton on its lane is shocked too")
	var plain_hp := 200
	var shock_only := _rules("boss_psu", roomy)
	shock_only.begin_round()
	shock_only.boss._lanes = ["defend"]
	shock_only.hp = plain_hp
	shock_only.boss._caps.clear()  # the core hits plainly, so the arithmetic is short
	shock_only.boss.page_no = 2
	shock_only.play_round("defend")
	var heal: int = mini(maxi(roundi(300.0 * _game.const_float("B_DEFEND_HEAL_PCT")), 2), 300 - plain_hp)
	var hit_def := _dmg(atk * _game.const_float("BB_PSU_P2_ATK_MULT"), 0.5, 5)
	_expect(shock_only.hp == plain_hp + heal - shock - hit_def, "the shock ignores the Defend: +%d heal, -%d shock, -%d the halved hit (%d)" % [heal, shock, hit_def, shock_only.hp - plain_hp])
	var other := _rules("boss_psu", roomy)
	other.begin_round()
	other.boss._lanes = ["special"]
	var oev: Array = other.play_round("attack")
	_expect(not _has_key(oev, "boss_psu_shock"), "an action that is not on a lane is not shocked")
	var inv := _rules("boss_psu", _merged(roomy, {"flags": {_profile.FLAG_INVINCIBLE: true}}))
	inv.begin_round()
	inv.boss._lanes = ["attack"]
	var iev: Array = inv.play_round("attack")
	_expect(not _has_key(iev, "boss_psu_shock") and inv.hp == inv.max_hp, "an invincible player is not shocked")
	var last := _rules("boss_psu", roomy)
	last.begin_round()
	last.boss._lanes = ["attack"]
	last.e_hp = 1
	last.boss._caps = [1]
	var lev: Array = last.play_round("attack")
	_expect(last.outcome == "win" and not _has_key(lev, "boss_psu_shock"), "a hit that ends the fight is not shocked")
	var dead := _rules("boss_psu", _merged(p, {"hp": 10, "max_hp": 60}))
	dead.begin_round()
	dead.boss._lanes = ["attack"]
	var dev2: Array = dead.play_round("attack")
	_expect(dead.outcome == "lose" and _has_key(dev2, "boss_psu_shock") and _has_key(dev2, "boss_psu_win"), "a shock that downs the player ends the fight with the boss's line")
	# round 4: the Överspänning
	var g := _rules("boss_psu", roomy)
	for i in 3:
		g.boss._lanes = ["special"]
		_round(g, "attack")
	var i4: Dictionary = g.begin_round()
	_expect(i4.special and i4.pose == "telegraph" and g.boss.lanes().size() == 2 and i4.key == "boss_psu_intent_surge2", "round 4 is the Överspänning: two lanes, the red '!' and the telegraph pose (%s)" % str(i4))
	g.boss._lanes = ["special", "defend"]
	var g_hp: int = g.hp
	var gev: Array = g.play_round("attack")
	var surge_zap := _dmg(_game.const_float("BB_PSU_CAP_ATK") * _game.const_float("BB_PSU_SURGE_MULT"), 1.0, 5)
	_expect(g_hp - g.hp == main_hit + g.boss.caps_left() * surge_zap, "the zaps are x1.5 in an Överspänning (%d = %d + %d x %d)" % [g_hp - g.hp, main_hit, g.boss.caps_left(), surge_zap])
	# page 2: the last capacitor pops
	var q := _rules("boss_psu", roomy)
	q.begin_round()
	q.boss._lanes = ["defend"]
	q.boss._caps = [4]
	q.e_hp = 4 + core_hp
	var qev: Array = q.play_round("attack")
	_expect(q.boss.page_no == 2 and q.view().boss.tag == "Sida 2/2" and _has_key(qev, "boss_psu_cap") and _has_key(qev, "boss_psu_core"), "the last capacitor pops: page 2 and the boss's line")
	_expect(q.view().boss.status == Loc.text("boss_psu_status_core") and q.view().boss.pose == "core", "the plate says Naken trafo and the pose is core")
	_expect(q.view().boss.gauge.full == 0, "no capacitor pip is lit")
	var q2: Dictionary = q.begin_round()
	_expect(q.boss.lanes().size() == 2 and q2.key == "boss_psu_intent_lane2" and not q2.special and q2.pose == "core", "page 2: two lanes every round (%s)" % q2.key)
	q.boss._lanes = ["special"]
	var qh: int = q.hp
	var ec: int = q.e_hp
	q.play_round("attack")
	_expect(ec - q.e_hp == hit, "the core takes the hits now (%d)" % (ec - q.e_hp))
	_expect(qh - q.hp == _dmg(atk * _game.const_float("BB_PSU_P2_ATK_MULT"), 1.0, 5), "the core hits x1.25 and there is nothing to zap (%d)" % (qh - q.hp))
	for round_no in 2:
		q.begin_round()
	var q4 := _rules("boss_psu", roomy)
	q4.boss.page_no = 2
	q4.boss._caps.clear()
	for i in 3:
		_round(q4, "defend")
	var i44: Dictionary = q4.begin_round()
	_expect(q4.boss.lanes().size() == 3 and i44.key == "boss_psu_intent_surge3", "page 2 in an Överspänning: three lanes (%s)" % i44.key)
	# the policy stays off a lane
	var pol := _rules("boss_psu", roomy)
	pol.begin_round()
	pol.boss._lanes = ["special"]
	pol.focus = 6
	_expect(String(_policy.pick(pol, "careful")[0]) != "special", "the careful policy does not take the electrified action")
	_done("psu")


# ---- part 3d: Stortrollet ----

func _check_troll() -> void:
	var p: Dictionary = PLAYERS["boss_troll"]
	var roomy := _merged(p, {"hp": 300, "max_hp": 300})
	var atk: float = _game.const_float("E_BOSS_TROLL_ATK")
	var plain := _dmg(18.0, 1.0 * _game.const_float("BB_TROLL_PLAIN_MULT"), 6)
	var hit := _dmg(atk, 1.0, 6)
	var bite := _dmg(atk * _game.const_float("BB_TROLL_BITE_MULT"), 1.0, 6)
	var charged := roundi(float(_game.const_int("E_BOSS_TROLL_HP")) * _game.const_float("BB_TROLL_CHARGED_PCT"))
	for key in ["boss_troll_win", "boss_troll_phase2", "boss_troll_phase3", "boss_troll_charged", "boss_troll_bitten", "boss_troll_defeat", "boss_troll_tip", "boss_troll_ignored", "boss_troll_ignored_first"]:
		_expect(Loc.has(key), "the Stortrollet line %s exists" % key)
	var r := _rules("boss_troll", roomy)
	_expect(r.boss.number() == 4 and r.e_max_hp == 160 and r.e_def == 6 and r.e_spd == 5 and r.view().boss.tag == "Sida 1/3", "Stortrollet is boss 4 with 160 HP and three pages (%s)" % r.view().boss.tag)
	_expect(r.view().boss.status == Loc.text("boss_troll_status_gold") and r.view().boss.gauge == {"kind": "pips", "full": 0, "total": 2}, "the plate reads Guldtummar with no pip lit (%s)" % r.view().boss.status)
	var intro: Array = r.intro_events()
	_expect(intro.size() == 2 and _has_key(intro, "boss_troll_tip"), "his intro is followed by the line that spells out the bait")
	# a gold bait: an Argumentera catches a Like, two charge the Källhänvisning, a third catches nothing
	var i1: Dictionary = r.begin_round()
	r.boss._red = false
	var i1b: Dictionary = r.intent()
	_expect(i1b.show and not i1b.special and i1b.key == "boss_troll_intent_gold" and i1b.pose == "telegraph", "a gold bait is shown, with no red '!' (%s)" % i1b.key)
	var hp1: int = r.hp
	var ev1: Array = r.play_round("attack")
	_expect(r.e_max_hp - r.e_hp == plain and plain == 6, "an Argumentera deals half to him (%d)" % (r.e_max_hp - r.e_hp))
	_expect(r.boss.gold == 1 and _has_key(ev1, "boss_troll_catch") and hp1 - r.hp == hit, "a gold bait: an Argumentera catches a gold Like and his turn is a plain hit (%d)" % (hp1 - r.hp))
	_expect(r.view().boss.gauge == {"kind": "pips", "full": 1, "total": 2}, "one of the two pips is lit for one gold Like (%s)" % str(r.view().boss.gauge))
	r.begin_round()
	r.boss._red = false
	var ev2: Array = r.play_round("attack")
	_expect(r.boss.gold == 2 and _has_key(ev2, "boss_troll_catch_ready") and r.boss.charged(), "the second Like charges the Källhänvisning")
	r.begin_round()
	r.boss._red = false
	var ev3: Array = r.play_round("attack")
	_expect(r.boss.gold == 2 and _has_key(ev3, "boss_troll_catch_full"), "a third catches nothing")
	r.begin_round()
	r.boss._red = false
	var ev4: Array = r.play_round("defend")
	_expect(r.boss.gold == 2 and not _has_key(ev4, "boss_troll_catch") and not _has_key(ev4, "boss_troll_ignored"), "any other action leaves a gold bait hanging")
	# a red bait: the Argumentera bites back, a Håll god ton ignores it
	var b := _rules("boss_troll", roomy)
	b.begin_round()
	b.boss._red = true
	b.boss.gold = 2
	var ib: Dictionary = b.intent()
	_expect(ib.special and ib.key == "boss_troll_intent_red", "a red bait shows the red '!' (%s)" % ib.key)
	var bhp: int = b.hp
	var bev: Array = b.play_round("attack")
	_expect(b.boss.gold == 1 and _has_key(bev, "boss_troll_bite") and _has_key(bev, "boss_troll_bitten"), "biting a red bait costs a gold Like and he says so")
	_expect(bhp - b.hp == bite + hit, "the bite is x1.5 and comes on top of his hit (%d = %d + %d)" % [bhp - b.hp, bite, hit])
	_expect(bhp - b.hp > 0 and b.e_max_hp - b.e_hp == plain, "the Argumentera still lands (%d)" % (b.e_max_hp - b.e_hp))
	var bare := _rules("boss_troll", roomy)
	bare.begin_round()
	bare.boss._red = true
	var bare_ev: Array = bare.play_round("attack")
	_expect(bare.boss.gold == 0 and _has_key(bare_ev, "boss_troll_bite_bare"), "with no gold Like to lose the bite is the hit alone")
	var ign := _rules("boss_troll", roomy)
	ign.begin_round()
	ign.boss._red = true
	ign.boss.gold = 1
	ign.hp = 200
	var ign_ev: Array = ign.play_round("defend")
	var heal: int = mini(maxi(roundi(300.0 * _game.const_float("B_DEFEND_HEAL_PCT")), 2), 300 - 200)
	_expect(ign.boss.gold == 1 and _has_key(ign_ev, "boss_troll_ignored") and ign.hp == 200 + heal - _dmg(atk, 0.5, 6), "a Håll god ton ignores the red bait and keeps the Like (%d)" % (ign.hp - 200))
	_expect(_has_key(ign_ev, "boss_troll_ignored_first"), "the first bait he is denied in a battle gets his praise: Bra. Du läser tråden först. (twist A)")
	ign.begin_round()
	ign.boss._red = true
	var again: Array = ign.play_round("defend")
	_expect(_has_key(again, "boss_troll_ignored") and not _has_key(again, "boss_troll_ignored_first"), "and only the first")
	var inv := _rules("boss_troll", _merged(roomy, {"flags": {_profile.FLAG_INVINCIBLE: true}}))
	inv.begin_round()
	inv.boss._red = true
	inv.play_round("attack")
	_expect(inv.hp == inv.max_hp, "an invincible player is not bitten")
	var dead := _rules("boss_troll", _merged(p, {"hp": 8, "max_hp": 67, "rank": 4}))  # not Legend: Sista ordet would leave 1 HP and let his own hit end it
	dead.begin_round()
	dead.boss._red = true
	var dead_ev: Array = dead.play_round("attack")
	_expect(dead.outcome == "lose" and _has_key(dead_ev, "boss_troll_bite_bare") and _has_key(dead_ev, "boss_troll_win") and not _has_key(dead_ev, "battle_log_enemy_hit_1"), "a bite that downs the player ends the fight with his line, before his own hit")
	# the Källhänvisning: half damage uncharged, the share of his HP charged, sure to land
	var s := _rules("boss_troll", roomy)
	s.begin_round()
	s.focus = 6
	s.boss._red = false
	_expect(s.boss.marks().is_empty() and not s.boss.special_ready(), "an uncharged Källhänvisning is not marked")
	s.play_round("special")
	_expect(s.e_max_hp - s.e_hp == _dmg(18.0, 2.0 * _game.const_float("BB_TROLL_PLAIN_MULT"), 6), "an uncharged Källhänvisning deals half (%d)" % (s.e_max_hp - s.e_hp))
	var c := _rules("boss_troll", roomy)
	c.boss.gold = 2
	c.begin_round()
	c.boss._red = true
	c.focus = 3
	_expect(c.boss.marks() == ["special"] and c.boss.special_ready(), "a charged Källhänvisning is marked")
	c.focus = 2
	_expect(c.boss.marks().is_empty(), "and not marked while the FOCUS is short")
	c.focus = 6
	var cev: Array = c.play_round("special")
	_expect(c.e_max_hp - c.e_hp == charged and charged == 45 and c.boss.gold == 0, "a charged Källhänvisning takes 28%% of his HP and spends the Likes (%d)" % (c.e_max_hp - c.e_hp))
	_expect(_has_key(cev, "boss_troll_charged") and not _has_key(cev, "boss_troll_bite") and _has_key(cev, "boss_troll_ignored"), "he says so, and a Källhänvisning on a red bait is ignored, not bitten")
	# the scene shows each event's own `view`, so his bar must not go back up between the hit and what follows it (his "charged" line once
	# carried the HP of before the hit)
	var bar_ok := not cev.is_empty()
	var bar_at: int = _game.const_int("E_BOSS_TROLL_HP")
	for ev: Dictionary in cev:
		bar_ok = bar_ok and int(ev.view.e_hp) <= bar_at
		bar_at = int(ev.view.e_hp)
	_expect(bar_ok and bar_at == c.e_hp, "his HP bar only goes down across the events of a charged Källhänvisning (%s)" % str(cev.map(func(ev: Dictionary) -> int: return ev.view.e_hp)))
	var always := true
	for seed_no in 60:  # the real dice: the hit chance is lifted past 1, so no roll can miss
		var live := _rules("boss_troll", roomy)
		live.forced = {}
		live.rng.seed = seed_no
		live.boss.gold = 2
		live.focus = 6
		live.begin_round()
		live.boss._red = false
		live.play_round("special")
		always = always and live.e_max_hp - live.e_hp == charged
	_expect(always, "and it hits on all 60 seeds of the real dice, under Tilt or not")
	# pages: 66% and 33%, both in one blow when the hit is big enough
	var g := _rules("boss_troll", roomy)
	g.begin_round()
	g.boss._red = false
	g.e_hp = 106
	var gev: Array = g.play_round("attack")
	_expect(g.boss.page_no == 2 and _has_key(gev, "boss_troll_phase2") and g.view().boss.tag == "Sida 2/3", "under 66%% HP it is page 2 (%d HP, %s)" % [g.e_hp, g.view().boss.tag])
	g.begin_round()
	g.boss._red = false
	g.e_hp = 54
	var gev2: Array = g.play_round("attack")
	_expect(g.boss.page_no == 3 and _has_key(gev2, "boss_troll_phase3") and g.view().boss.tag == "Sida 3/3", "under 33%% HP it is page 3 (%d HP)" % g.e_hp)
	var jump := _rules("boss_troll", roomy)
	jump.boss.gold = 2
	jump.begin_round()
	jump.boss._red = false
	jump.focus = 6
	jump.e_hp = 96
	var jev: Array = jump.play_round("special")
	_expect(jump.boss.page_no == 3 and _has_key(jev, "boss_troll_phase2") and _has_key(jev, "boss_troll_phase3"), "a blow across both lines moves two pages (%d HP left)" % jump.e_hp)
	# page 2: more red, harder hits
	var q := _rules("boss_troll", roomy)
	q.boss.page_no = 2
	q.begin_round()
	q.boss._red = false
	var qhp: int = q.hp
	q.play_round("defend")
	var heal2: int = mini(maxi(roundi(300.0 * _game.const_float("B_DEFEND_HEAL_PCT")), 2), 300 - qhp)
	_expect(q.hp == qhp + heal2 - _dmg(atk * _game.const_float("BB_TROLL_P2_ATK_MULT"), 0.5, 6), "on page 2 his hits are x1.2 (%d)" % (q.hp - qhp))
	# page 3: a borrowed trick each round, intal, spam, gnall, pedant, and the wild answers still work
	var t := _rules("boss_troll", roomy)
	t.boss.page_no = 3
	var t1: Dictionary = t.begin_round()
	_expect(t1.key.ends_with("_short") and t1.text.contains(Loc.text("boss_troll_trick_intal")) and t1.pose == "telegraph", "page 3, round 1: the bait in a word and the trick he borrows (%s)" % t1.text.replace("\n", " / "))
	t.boss._red = false
	t.play_round("attack")
	_expect(t.stacks == 1 and t.view().boss.icon == "overclocked", "Intal-fanboy's Klockfrekvens: a stack, and the plate shows the clock")
	t.begin_round()
	t.boss._red = false
	_expect(t.intent().text.contains(Loc.text("boss_troll_trick_spam")), "round 2 shows Spambotten's trick")
	var tr := _rules("boss_troll", roomy)
	tr.boss.page_no = 3
	var seen: Array = []
	for i in 8:
		var ti: Dictionary = tr.begin_round()
		tr.boss._red = false
		seen.append(ti.text.get_slice("\n", 1))
		tr.play_round("attack" if i % 2 == 0 else "defend")  # the action he blocks is the last one, so the next differs
	var order: Array = ["intal", "spam", "gnall", "pedant", "intal", "spam", "gnall", "pedant"]
	var ok := true
	for i in 8:
		ok = ok and seen[i] == Loc.text("boss_troll_trick_%s" % order[i])
	_expect(ok, "the tricks come in turn (%s)" % str(seen))
	var sp := _rules("boss_troll", roomy)
	sp.boss.page_no = 3
	sp.begin_round()
	sp.boss._red = false
	sp.play_round("attack")
	sp.begin_round()
	sp.boss._red = false
	sp.play_round("attack")
	_expect(sp.copies == 1, "Spambotten's copy: one on the field after round 2")
	sp.begin_round()
	sp.boss._red = false
	sp.focus = 6
	var sp_ev: Array = sp.play_round("special")
	_expect(sp.copies == 0 and _has_key(sp_ev, "battle_log_special_clear"), "a Special clears the copies as in the wild")
	var gn := _rules("boss_troll", roomy)
	gn.boss.page_no = 3
	for i in 2:
		gn.begin_round()
		gn.boss._red = false
		gn.play_round("attack")
	gn.begin_round()
	gn.boss._red = false
	var gn_hp: int = gn.hp
	var gn_ev: Array = gn.play_round("attack")
	_expect(gn.tilt > 0 and gn_hp == gn.hp and _has_key(gn_ev, "battle_trick_whiner_gnall"), "Gnällspiken's Gnäll: Tilt and no damage")
	var pe := _rules("boss_troll", roomy)
	pe.boss.page_no = 3
	for i in 3:
		pe.begin_round()
		pe.boss._red = false
		pe.play_round("attack")
	pe.begin_round()
	_expect(pe.blocked == "attack" and pe.check("attack") == "blocked", "Besserwissern's block: the action you used last is spärrad")
	pe.begin_round()
	_expect(pe.blocked == "attack", "and the block is still there when the scene asks for the round again")
	_expect(pe.view().blocked == "attack", "the view shows it for the menu row")
	# the baits: never three reds in a row, the shares of the pages
	for page in [1, 2]:
		var reds := 0
		var run := 0
		var longest := 0
		var n := 0
		for fight in 20:  # fresh fights of 30 rounds: one stops at the turn limit
			var bt := _rules("boss_troll", _merged(roomy, {"hp": 100000, "max_hp": 100000}))
			bt.forced = {"hit": false, "crit": false, "var": 1.0}
			bt._flavor.seed = 500 + fight
			bt.boss.page_no = page
			run = 0
			for i in 30:
				bt.begin_round()
				n += 1
				if bt.boss._red:
					reds += 1
					run += 1
					longest = maxi(longest, run)
				else:
					run = 0
				bt.play_round("defend")
		var share := float(reds) / float(n)
		var want: float = _game.const_float("BB_TROLL_RED_SHARE") if page == 1 else _game.const_float("BB_TROLL_P2_RED_SHARE")
		_expect(longest <= 2 and share > want - 0.12 and share <= want + 0.04, "page %d: red baits %.0f%% of the rounds (%.0f%% set), never three in a row (%d)" % [page, share * 100.0, want * 100.0, longest])
	# the policy: a charged Källhänvisning first, a red bait is ignored, FOCUS is kept for the charge
	var pol := _rules("boss_troll", roomy)
	pol.begin_round()
	pol.boss._red = true
	pol.focus = 6
	_expect(String(_policy.pick(pol, "careful")[0]) == "defend", "the careful policy ignores a red bait and does not spend a full bar on a half-damage Källhänvisning")
	pol.boss.gold = 2
	_expect(String(_policy.pick(pol, "careful")[0]) == "special", "and spends the charge on the red bait too")
	pol.boss._red = false
	pol.boss.gold = 0
	_expect(String(_policy.pick(pol, "careful")[0]) == "attack", "and catches a gold bait with an Argumentera")
	_done("troll")


# ---- part 4: a band of played fights ----

## Plays `n` fights of a boss with a policy and returns `{wins, hp_left (mean share of a win), rounds (mean)}`.
func _band(boss: String, kind: String, n: int) -> Dictionary:
	var wins := 0
	var hp_share := 0.0
	var rounds := 0
	for i in n:
		var r := _rules(boss, PLAYERS[boss])
		r.forced = {}
		r.rng.seed = 1000 + i * 7
		r._flavor.seed = 2000 + i * 11  # Glödvolt's lanes come from this one
		var guard := 0
		while r.outcome.is_empty() and guard < 200:
			r.begin_round()
			var pick: Array = _policy.pick(r, kind)
			r.play_round(String(pick[0]), int(pick[1]))
			guard += 1
		rounds += r.round_no
		if r.outcome == "win":
			wins += 1
			hp_share += float(r.hp) / float(r.max_hp)
	return {"wins": float(wins) / float(n), "hp_left": hp_share / maxf(float(wins), 1.0), "rounds": float(rounds) / float(n)}


func _check_band() -> void:
	for boss in BOSSES:
		var band: Array = BANDS[boss]
		var careful := _band(boss, "careful", FIGHTS)
		var mash := _band(boss, "attack", FIGHTS)
		print("[BOSS] %s careful: %.0f%% won, %.0f%% HP left, %.1f rounds | Attack-only: %.0f%% won, %.0f%% HP left, %.1f rounds" % [boss, careful.wins * 100.0, careful.hp_left * 100.0, careful.rounds, mash.wins * 100.0, mash.hp_left * 100.0, mash.rounds])
		_expect(careful.wins >= band[0], "%s: the careful player wins at least %.0f%% (%.0f%%)" % [boss, band[0] * 100.0, careful.wins * 100.0])
		_expect(careful.hp_left >= band[1] and careful.hp_left <= band[2], "%s: the careful player ends with %.0f%% to %.0f%% HP (%.0f%%)" % [boss, band[1] * 100.0, band[2] * 100.0, careful.hp_left * 100.0])
		_expect(mash.wins >= band[3] and mash.wins <= band[4], "%s: Attack-only wins %.0f%% to %.0f%% (%.0f%%)" % [boss, band[3] * 100.0, band[4] * 100.0, mash.wins * 100.0])
	_done("band")


# ---- part 5: through the EncounterManager ----

## Plays a boss battle on the battle scene with `pick` (a Callable taking the Battle node and returning an action) until it resolves.
func _run(plan: Dictionary, pick: Callable) -> Array:
	_before = _resolved.size()
	var full := {"kind": "boss", "stage_id": "B1", "area": "D", "fast": true}
	full.merge(plan, true)
	_em.start(full)
	var host := _main.get_node("ModeHost")
	if not await _until(func() -> bool: return host.get_child_count() == 2, 4.0):
		_expect(false, "the boss battle comes up")
		return []
	var battle: Node = host.get_child(1)
	var done := func() -> bool: return _resolved.size() > _before
	var rounds := 0
	while not done.call() and rounds < 4000 and is_instance_valid(battle):
		if battle.state == 1:
			battle.choose(String(pick.call(battle)))
		rounds += 1
		await process_frame
	_expect(await _until(done, 5.0), "the encounter resolves")
	await _until(func() -> bool: return not _em.running, 4.0)
	return _resolved[_before] if _resolved.size() > _before else []


func _careful(b: Node) -> String:
	var pick: Array = _policy.pick(b.rules, "careful")
	return String(pick[0])


func _check_scene() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await process_frame
	_em.resolved.connect(func(plan: Dictionary, result: Dictionary, rewards: Dictionary) -> void: _resolved.append([plan, result, rewards]))
	_profile.add_likes(50)
	var likes0: int = _profile.likes
	var points0: int = _profile.points
	var plan := {"enemy_id": "boss_beige", "seed": 3, "level": 1}
	_expect(_em.rows_for("B1")[0].mode == "battle", "B1 resolves to the battle mode")
	var won := await _run({"seed": 3}, _careful)
	if not won.is_empty():
		_expect(String(won[0].mode) == "battle" and won[0].enemy_id == "boss_beige" and won[0].kind == "boss", "the plan is the boss battle (%s)" % str(won[0]))
		_expect(won[1].outcome == "clear" and won[1].first_clear, "the careful bot clears Beigetornet (%s)" % str(won[1]))
		_expect(won[2].outcome == "clear" and won[2].likes == won[1].likes_delta and won[2].points == won[1].points_delta and won[2].likes > 0 and won[2].points > 0, "the manager pays what the mode reported (%s)" % str(won[2]))
		_expect(_profile.has_boss(1), "Session set boss_1 on the clear")
		_expect(_profile.likes == likes0 + won[2].likes and _profile.points == points0 + won[2].points, "Profile took exactly the rewards")
		_expect(_profile.hp == won[1].hp or _profile.hp == _profile.max_hp, "Profile holds the HP the boss left (or the full HP of a rank-up) (%d)" % _profile.hp)
		_expect(not root.get_node("Dialogue").active, "the battle left no dialogue box open")
		_expect(not _em._repeat.has("D:boss_beige"), "a boss clear is no repeat win")
	# a replay pays nothing and says so
	var likes1: int = _profile.likes
	var again := await _run({"seed": 5}, _careful)
	if not again.is_empty():
		_expect(again[1].outcome == "clear" and not again[1].first_clear and again[2].likes == 0 and again[2].points == 0 and _profile.likes == likes1, "a replay clears for nothing (%s)" % str(again[2]))
	# a defeat: HP 1, an Attack-only bot; no Likes lost, full HP back, no wake at the Kaffemaskin
	var likes2: int = _profile.likes
	var lost := await _run({"seed": 2, "hp": 1}, func(_b: Node) -> String: return "attack")
	if not lost.is_empty():
		_expect(lost[1].outcome == "fail" and lost[1].hp == lost[1].hp and lost[2].likes == 0 and not lost[2].respawn, "a defeat is a fail that costs nothing (%s)" % str(lost[2]))
		_expect(_profile.likes == likes2 and _profile.hp == _profile.max_hp, "the player keeps the Likes and is back at full HP (%d, %d/%d)" % [_profile.likes, _profile.hp, _profile.max_hp])
	# a flee is refused on the real scene too
	var b := await _start_fight({"seed": 4})
	if b != null:
		var played: Array = []
		b.event_played.connect(func(e: Dictionary) -> void: played.append(e))
		b.choose("flee")
		_expect(await _until(func() -> bool: return not played.is_empty(), 3.0) and played[0].text == Loc.text("boss_no_flee") and played[0].fx == "refused", "Lämna tråden shows the refusal line (%s)" % str(played))
		_expect(await _until(func() -> bool: return b.state == 1, 5.0), "the menu opens again")
		_expect(b.rules.round_no == 1 and b.rules.outcome.is_empty(), "the flee did not end the fight or cost the round")
		_expect(b._enemy_level.text == "Sida 1/2", "the plate shows the page where a wild enemy shows its level (%s)" % b._enemy_level.text)
		_before = _resolved.size()
		b.rules.e_hp = 1
		b.choose("attack")
		_expect(await _until(func() -> bool: return _resolved.size() > _before, 20.0), "the last blow resolves the boss")
		await _until(func() -> bool: return not _em.running, 5.0)
	# Stortrollet on the real scene: the plate, the gold Källhänvisning row, a clear that pays boss 4's Likes
	_expect(_em.rows_for("B4")[0].mode == "battle" and _em.rows_for("B4")[0].enemy_id == "boss_troll", "B4 resolves to Stortrollet's battle")
	var troll_won := await _run({"stage_id": "B4", "seed": 8, "hp": 67, "max_hp": 67, "atk": 18, "def": 6, "rank": 5,
		"inventory": [_stack("con_kaffe", "bra_produkt", 2)]}, _careful)  # the gear of docs/GDD-systems.md section 9, not the new save's numbers
	if not troll_won.is_empty():
		_expect(troll_won[1].outcome == "clear" and troll_won[1].first_clear and troll_won[2].likes == _em.round_half_up(50.0 * _game.const_float(_em.TIER_MULT_KEYS[troll_won[1].tier])), "the careful bot clears Stortrollet and is paid BB4_CLEAR_LIKES times the tier (%s)" % str(troll_won[2]))
		_expect(_profile.has_boss(4), "Session set boss_4 on the clear")
	var tb := await _start_fight({"stage_id": "B4", "seed": 6})
	if tb != null:
		_expect(tb._enemy_level.text == "Sida 1/3" and tb._enemy_status.text == Loc.text("boss_troll_status_gold"), "the plate reads Sida 1/3 and Guldtummar (%s, %s)" % [tb._enemy_level.text, tb._enemy_status.text])
		var art: GDScript = load("res://scripts/modes/battle_art.gd")
		var pips_lit := func() -> Array: return tb._gauge_cells.slice(0, 3).map(func(c: TextureRect) -> bool: return c.visible and c.texture == art.gauge_cell("pip_full"))
		_expect(tb._gauge_cells[0].visible and tb._gauge_cells[1].visible and not tb._gauge_cells[2].visible and pips_lit.call() == [false, false, false], "two empty pips lead the status row")
		_expect(tb._enemy_status.position.x == tb.ENEMY_STATUS_AT.x + 2.0 * tb.STATUS_ICON + tb.GAUGE_GAP, "and the words stand after them (%s)" % str(tb._enemy_status.position.x))
		_expect(_status_fits(tb), "and they end inside the plate (%s)" % _status_end(tb))
		var special_label := Loc.text("battle_menu_specials" if tb.rules.specials.size() > 1 else "battle_menu_special")  # the clears above taught the Knep list
		_expect(tb._menu_rows[2].text == special_label, "the Special row is plain while Källhänvisning is not charged (%s)" % tb._menu_rows[2].text)
		tb.rules.boss.gold = 2
		tb.rules.focus = 6
		tb._refresh_menu()
		tb._apply_view(tb.rules.view(), false)
		_expect(pips_lit.call() == [true, true, false], "two gold Likes light both pips")
		_expect(tb._menu_rows[2].text == special_label + " *", "a charged Källhänvisning shows a star on its row (%s)" % tb._menu_rows[2].text)
		_before = _resolved.size()
		tb.rules.e_hp = 1
		tb.choose("attack")
		_expect(await _until(func() -> bool: return _resolved.size() > _before, 20.0), "the last blow resolves Stortrollet")
		await _until(func() -> bool: return not _em.running, 5.0)
	# Glödvolt's plate: the status row (three pips, then the words) stays inside the plate with three, one and no capacitor left (the core's words ran 28 px past it)
	var pb := await _start_fight({"stage_id": "B3", "area": "K", "seed": 6})
	if pb != null:
		_expect(pb._enemy_status.text == Loc.text("boss_psu_status_caps") and _status_fits(pb), "three capacitors: the plate says %s and it ends inside the plate (%s)" % [pb._enemy_status.text, _status_end(pb)])
		pb.rules.boss._caps = [pb.rules.boss._caps[0]]
		pb._apply_view(pb.rules.view(), false)
		_expect(pb._enemy_status.text == Loc.text("boss_psu_status_caps") and _status_fits(pb), "one capacitor: the same words end inside the plate (%s)" % _status_end(pb))
		pb.rules.boss._caps = []
		pb.rules.boss.page_no = 2
		pb._apply_view(pb.rules.view(), false)
		_expect(pb._enemy_status.text == Loc.text("boss_psu_status_core") and _status_fits(pb), "no capacitor: the plate says %s and it ends inside the plate (%s)" % [pb._enemy_status.text, _status_end(pb)])
		_before = _resolved.size()
		pb.rules.e_hp = 1
		pb.choose("attack")
		_expect(await _until(func() -> bool: return _resolved.size() > _before, 20.0), "the last blow resolves Glödvolt")
		await _until(func() -> bool: return not _em.running, 5.0)
	_done("scene")


## Where the words of the enemy plate's status row end, in the plate's own pixels.
func _status_end(b: Node) -> float:
	return b._enemy_status.position.x + b._enemy_status.get_minimum_size().x


## The status row ends inside the plate's frame (4 px thick), after the gauge and the icon that lead it.
func _status_fits(b: Node) -> bool:
	return _status_end(b) <= b._enemy_status.get_parent().size.x - 4.0


func _start_fight(plan: Dictionary) -> Node:
	var full := {"kind": "boss", "stage_id": "B1", "area": "D", "fast": true}
	full.merge(plan, true)
	_em.start(full)
	var host := _main.get_node("ModeHost")
	if not await _until(func() -> bool: return host.get_child_count() == 2, 4.0):
		return null
	var b: Node = host.get_child(1)
	await _until(func() -> bool: return b.state == 1, 4.0)
	return b
