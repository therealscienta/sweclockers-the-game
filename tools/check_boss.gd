# res://tools/check_boss.gd
extends SceneTree
## Headless check of the boss battles (V12, docs/GDD-bosses.md). Run: godot --headless --fixed-fps 60 --path . --script res://tools/check_boss.gd
## One part for the data and the text the boss code reads, one for the frame every boss shares (no fleeing, the result, the first clear, a
## defeat, the locked thread), one per boss that has been built (forced dice: its cycle, its rule, its pages), a sanity band of played
## fights with both policies, and one that plays a boss through the real EncounterManager on Main.
## Exits 1 and lists every failure; prints "BOSS CHECK PASS" when all checks hold. Warnings are expected in the output.
## The rules are loaded with load() on purpose: a `--script` run compiles its dependencies before the autoloads exist.

const BOSSES: Array[String] = ["boss_beige"]
const NAMES: Array[String] = ["boss_beige", "boss_gpu", "boss_psu", "boss_troll"]  # the enemy ids in boss_rules.gd, not strings
const SOURCES: Array[String] = ["res://scripts/modes/boss_rules.gd", "res://scripts/modes/boss_beige.gd"]
const STEPS: Array[String] = ["data", "frame", "beige", "band", "scene"]
## The player at each boss, from docs/GDD-systems.md section 9 (gear included).
const PLAYERS: Dictionary[String, Dictionary] = {
	"boss_beige": {"hp": 40, "max_hp": 40, "atk": 12, "def": 3, "rank": 2, "inventory": [{"item_id": "con_kaffe", "grade": "bra_produkt", "qty": 2}]},
}
## The bands the played fights must land in: [careful win rate at least, careful HP left from, to, Attack-only win rate from, to].
const BANDS: Dictionary[String, Array] = {
	"boss_beige": [0.95, 0.35, 0.65, 0.35, 0.60],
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
	_expect(res.likes_delta == _em.round_half_up(28 * mult) and res.points_delta == _em.round_half_up(250 * mult), "the first clear pays BB1_CLEAR_LIKES and BB_CLEAR_POINTS times the tier (%d, %d at x%s)" % [res.likes_delta, res.points_delta, mult])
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
	# round 4: the ram, answered with Håll god ton
	var i4: Dictionary = r.begin_round()
	_expect(i4.special and i4.pose == "telegraph" and i4.key == "boss_beige_intent_ram", "round 4 is the ram: the red '!' (%s)" % str(i4))
	hp_before = r.hp
	var heal := mini(maxi(roundi(r.max_hp * _game.const_float("B_DEFEND_HEAL_PCT")), 2), r.max_hp - r.hp)
	ev = r.play_round("defend")
	var ram_half := _dmg(7.0 * 2.2, 0.5, 3)
	_expect(r.hp == hp_before + heal - ram_half and _has_key(ev, "boss_beige_ram_blocked"), "round 4: Defend takes the ram at half (%d) and heals %d (%d to %d)" % [ram_half, heal, hp_before, r.hp])
	_expect(r.view().boss.pose == "dazed" and r.view().boss.status == Loc.text("boss_beige_status_dazed"), "the boss rammed the wall: dazed pose, the plate says Yr")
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
	_done("scene")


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
