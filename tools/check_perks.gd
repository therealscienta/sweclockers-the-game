# res://tools/check_perks.gd
extends SceneTree
## Headless check of the rank perks felt in battle (V14, docs/GDD-bosses.md section 5). Run: godot --headless --fixed-fps 60 --path . --script res://tools/check_perks.gd
## One part for the data and the banner lines, one per perk (Veteran's Fokus, Entusiast's Snabbsvar, Hedersmedlem's Andra chansen, Legend's
## Sista ordet: the rule, the rank it starts at, what it leaves alone, when it is spent) and one for the Prylar help and a Snabbsvar round on
## the real battle scene. Exits 1 and lists every failure; prints "PERKS CHECK PASS" when all checks hold. Warnings are expected in the output.
## The rules are loaded with load() on purpose: a `--script` run compiles its dependencies before the autoloads exist.

const STEPS: Array[String] = ["data", "focus", "quick", "retry", "last", "scene"]
const KAFFE := {"item_id": "con_kaffe", "grade": "bra_produkt", "qty": 2}
const VOLT := {"item_id": "con_voltpryl", "grade": "bra_produkt", "qty": 1}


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
var _main: Node


func _initialize() -> void:
	root.add_child(_clock)
	await process_frame  # autoload _ready() has run after the first frame
	TranslationServer.set_locale("sv")
	_game = root.get_node("Game")
	_em = root.get_node("EncounterManager")
	_profile = root.get_node("Profile")
	_rules_script = load("res://scripts/modes/battle_rules.gd")
	_check_data()
	_check_focus()
	_check_quick()
	_check_retry()
	_check_last_stand()
	await _check_scene()
	for step in STEPS:
		_expect(_steps.has(step), "the step '%s' ran to its end" % step)
	if _failures.is_empty():
		print("PERKS CHECK PASS (%d checks)" % _checks)
		quit(0)
	else:
		for f in _failures:
			printerr("PERKS CHECK FAIL: ", f)
		quit(1)


func _done(step: String) -> void:
	_steps[step] = true


func _expect(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(what)


# ---- helpers ----

## A battle at `rank` with fixed dice: every roll hits, no crit, variance 1, the enemy cannot die of the player's hits. `extra` overrides the context.
func _rules(enemy: String, rank: int, extra := {}) -> Object:
	var ctx := {"hp": 100, "max_hp": 200, "atk": 12, "def": 3, "likes": 40, "rank": rank, "enemy_id": enemy, "level": 1, "kind": "wild",
		"inventory": [KAFFE.duplicate()], "equipment": {}, "flags": {}}
	if enemy.begins_with("boss_"):
		ctx["kind"] = "boss"
		ctx["stage_id"] = "B1"
	ctx.merge(extra, true)
	var r: Object = _rules_script.new()
	r.setup(ctx)
	r.rng.seed = 1
	r.forced = {"hit": true, "crit": false, "var": 1.0, "flee": false, "drop": false}
	if not enemy.begins_with("boss_"):
		r.e_max_hp = 999
		r.e_hp = 999
	return r


func _round(r: Object, action: String, index := -1) -> Array:
	r.begin_round()
	return r.play_round(action, index)


func _has_key(events: Array, key: String) -> bool:
	for e: Dictionary in events:
		if (e.keys as Array).has(key):
			return true
	return false


func _has_fx(events: Array, fx: String) -> bool:
	for e: Dictionary in events:
		if e.fx == fx:
			return true
	return false


func _index_of_key(events: Array, key: String) -> int:
	for i in events.size():
		if ((events[i] as Dictionary).keys as Array).has(key):
			return i
	return -1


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


func _until(done: Callable, timeout: float) -> bool:
	var end := _clock.seconds + timeout
	while _clock.seconds < end:
		if done.call():
			return true
		await process_frame
	return bool(done.call())


# ---- part 1: data and the banner ----

func _check_data() -> void:
	var rows := ["FOCUS_PERK_MIN_RANK", "QUICK_PERK_MIN_RANK", "RETRY_PERK_MIN_RANK", "LAST_STAND_PERK_MIN_RANK"]
	var expected := [2, 3, 4, 5]
	for i in rows.size():
		_expect(_game.constants.has(rows[i]) and _game.const_int(rows[i]) == expected[i], "%s starts the perk at rank index %d" % [rows[i], expected[i]])
	_expect(_game.const_int("PERK_VETERAN_FOCUS") == 1, "Veteran's Fokus is one")
	for key in ["battle_desc_item_quick", "battle_perk_quick", "battle_perk_retry", "battle_perk_last_stand"]:
		_expect(Loc.has(key), "the string %s exists" % key)
	# the rank-up banner names the battle perk next to the one it had
	_expect(_profile.perk_text(2).split("\n").size() == 2 and _profile.perk_text(2).contains("+1 Fokus"), "Veteran's banner adds the Fokus line (%s)" % _profile.perk_text(2))
	_expect(_profile.perk_text(3).contains("tar inte turen"), "Entusiast's banner adds Snabbsvar (%s)" % _profile.perk_text(3))
	_expect(_profile.perk_text(4).contains("ny chans"), "Hedersmedlem's banner adds Andra chansen (%s)" % _profile.perk_text(4))
	_expect(_profile.perk_text(5).contains("1 HP") and not _profile.perk_text(5).contains("liv"), "Legend's banner names Sista ordet and no longer a stage life (%s)" % _profile.perk_text(5))
	_expect(_profile.perk_text(1) == "Du kan pruta på Marknad.", "Medlem keeps haggling and nothing else")
	for rank in range(1, 6):
		for line: String in _profile.perk_text(rank).split("\n"):
			_expect(line.length() <= 36, "the banner line '%s' fits the box" % line)
	_done("data")


# ---- part 2: Veteran, +1 Fokus ----

func _check_focus() -> void:
	for rank in 6:
		var want: int = _game.const_int("B_FOCUS_START") + (1 if rank >= 2 else 0)
		_expect(_rules("troll_bait", rank).focus == want, "rank %d starts a battle with %d Fokus" % [rank, want])
	_expect(_rules("boss_beige", 2).focus == 4, "a boss fight at Veteran starts with 4 Fokus too")
	_expect(_rules("troll_bait", 5).view().focus == 4, "the view shows it")
	_done("focus")


# ---- part 3: Entusiast, Snabbsvar ----

func _check_quick() -> void:
	var r := _rules("troll_bait", 2)
	_expect(not r.quick_ready(), "Veteran has no Snabbsvar")
	_round(r, "item", 0)
	_expect(r.round_no == 2, "at Veteran the first Item takes the turn")
	r = _rules("troll_bait", 3)
	_expect(r.quick_ready(), "Entusiast has Snabbsvar at the start")
	var before: int = r.hp
	var events := _round(r, "item", 0)
	_expect(r.round_no == 1 and r.outcome == "", "the first Item does not end the round (round %d)" % r.round_no)
	_expect(_has_key(events, "battle_perk_quick") and _index_of_key(events, "battle_perk_quick") > _index_of_key(events, "battle_log_item_use"), "its line comes after the Item's")
	_expect(not _has_fx(events, "enemy_hit") and not _has_fx(events, "enemy_miss"), "the enemy did not act")
	_expect(r.hp > before and r.hp == before + int(events[0].heal), "the Item healed and nothing else touched the HP (%d to %d)" % [before, r.hp])
	_expect(not r.quick_ready() and int(r.inventory[0].qty) == 1, "Snabbsvar is spent and the Item is used up")
	var focus_before: int = r.focus
	events = _round(r, "item", 0)
	_expect(r.round_no == 2 and not _has_key(events, "battle_perk_quick") and (_has_fx(events, "enemy_hit") or _has_fx(events, "enemy_miss")), "the second Item takes the turn")
	_expect(r.focus == focus_before + _game.const_int("B_FOCUS_GAIN"), "and the round pays its Fokus as ever")
	# a free Item leaves the statuses, the block and what Citera would throw back as they were
	r = _rules("troll_bait", 3)
	r.tilt = 2
	_round(r, "item", 0)
	_expect(r.tilt == 2, "a free Item does not count Tilt down")
	r = _rules("troll_pedant", 3)
	_round(r, "attack")
	r.begin_round()
	_expect(r.blocked == "attack" and r.round_no == 2, "Besserwissern blocks the last action in round 2")
	_round(r, "item", 0)
	r.begin_round()
	_expect(r.round_no == 2 and r.last_action == "attack" and r.blocked == "attack", "a free Item leaves his block and the last action alone (%s, %s)" % [r.last_action, r.blocked])
	r = _rules("troll_bait", 3, {"flags": {"boss_1": true, "boss_2": true}, "hp": 150})
	events = _round(r, "attack")
	var hit := 0
	for e: Dictionary in events:
		if e.fx == "enemy_hit":
			hit = int(e.dmg)
	_expect(hit > 0, "the enemy hit in round 1 (%d)" % hit)
	_round(r, "item", 0)
	r.focus = 6
	events = _round(r, "special", 2)
	_expect(_has_key(events, "battle_log_citera") and int(events[0].dmg) == hit, "Citera still throws back that hit after a free Item (%d vs %d)" % [int(events[0].dmg), hit])
	# a Voltpryl that kills is a win in the same round
	r = _rules("troll_bait", 3, {"inventory": [VOLT.duplicate()]})
	r.e_hp = 1
	r.forced["volt"] = false
	events = _round(r, "item", 0)
	_expect(r.outcome == "win" and r.round_no == 1 and _has_key(events, "battle_perk_quick"), "a free Voltpryl that wins ends the fight (%s)" % r.outcome)
	# a boss still takes what the Item does to it: the page changes
	r = _rules("boss_beige", 3, {"inventory": [VOLT.duplicate()]})
	r.forced["volt"] = false
	r.e_hp = floori(r.e_max_hp * _game.const_float("BB_BEIGE_P2_AT")) + 1
	events = _round(r, "item", 0)
	_expect(r.round_no == 1 and r.boss.page_no == 2 and _has_key(events, "boss_beige_phase2"), "a free Item that takes the boss over the page line turns the page (page %d)" % r.boss.page_no)
	var intent_a: Dictionary = r.begin_round()
	_expect(r.round_no == 1 and intent_a.key == r.intent().key, "the same round opens again with its intent")
	_done("quick")


# ---- part 4: Hedersmedlem, Andra chansen ----

func _check_retry() -> void:
	var r := _rules("troll_bait", 3)
	r.forced["hit"] = false
	var events := _round(r, "attack")
	_expect(events[0].fx == "player_miss" and not _has_key(events, "battle_perk_retry"), "at Entusiast a miss is a miss")
	r = _rules("troll_bait", 4, {"flags": {"boss_1": true, "boss_2": true, "boss_3": true}})
	r.forced["hit"] = false
	r.forced["retry"] = true
	events = _round(r, "attack")
	_expect(events.size() >= 3 and events[0].fx == "player_miss" and events[1].key == "battle_perk_retry" and events[2].fx == "player_hit", "at Hedersmedlem the first miss is shown, then the line, then the second roll hits (%s)" % str(events.map(func(e: Dictionary) -> String: return e.fx)))
	_expect(events[0].text.contains("Missar målet") and r.e_hp == r.e_max_hp - int(events[2].dmg), "the first miss deals nothing and tells it, the damage is the second roll's")
	_expect(r.e_hp < r.e_max_hp, "the second roll did damage")
	events = _round(r, "attack")
	_expect(not _has_key(events, "battle_perk_retry") and _has_fx(events, "player_miss"), "the perk is spent: the next miss is a miss")
	r = _rules("troll_bait", 4)
	r.forced["hit"] = false
	r.forced["retry"] = false
	events = _round(r, "attack")
	_expect(events.size() >= 3 and events[0].fx == "player_miss" and events[1].key == "battle_perk_retry" and events[2].fx == "player_miss", "a second miss follows the line and still counts as a miss (%s)" % str(events.map(func(e: Dictionary) -> String: return e.fx)))
	_expect(r.e_hp == r.e_max_hp, "two misses deal nothing")
	events = _round(r, "attack")
	_expect(not _has_key(events, "battle_perk_retry"), "and the perk was spent on it")
	r = _rules("troll_bait", 4)
	r.forced["hit"] = false
	r.forced["retry"] = true
	events = _round(r, "special", 0)
	_expect(events.size() >= 3 and events[0].fx == "player_miss" and events[0].key == r._special_key(r.special_id, "_miss") and events[1].key == "battle_perk_retry" and events[2].fx == "player_special", "a missed Special is shown and rolled again too (%s)" % str(events.map(func(e: Dictionary) -> String: return e.fx)))
	r = _rules("troll_bait", 4, {"flags": {"boss_1": true, "boss_2": true}})
	_round(r, "defend")
	r.forced["hit"] = false
	r.focus = 6
	events = _round(r, "special", 2)
	_expect(_has_key(events, "battle_log_citera") and not _has_key(events, "battle_perk_retry"), "Citera never rolls and does not spend it")
	events = _round(r, "defend")
	r.forced["retry"] = true
	events = _round(r, "attack")
	_expect(events[0].fx == "player_miss" and events[1].key == "battle_perk_retry", "a Defend or Citera leaves it for the next Argumentera")
	# with real dice the first Attack of a battle misses far less often
	var misses := [0, 0]
	for i in 2:
		for s in range(1, 1501):
			var f := _rules("troll_bait", 0 if i == 0 else 4)
			f.forced = {"crit": false}
			f.rng.seed = s
			_round(f, "attack")
			if f.e_hp == f.e_max_hp:  # the first miss of a Hedersmedlem is told even when the second roll hits, so count the fights that did nothing
				misses[i] += 1
	_expect(misses[0] > 40 and misses[1] * 5 < misses[0], "a rank 0 player misses the first Attack %d times in 1500 and a Hedersmedlem %d" % [misses[0], misses[1]])
	_done("retry")


# ---- part 5: Legend, Sista ordet ----

func _check_last_stand() -> void:
	var r := _rules("troll_bait", 5, {"hp": 5})
	r.e_atk = 100.0
	var events := _round(r, "attack")
	_expect(r.hp == 1 and r.outcome == "", "a hit that would end the fight leaves Legend on 1 HP (%d, %s)" % [r.hp, r.outcome])
	_expect(_index_of_key(events, "battle_perk_last_stand") > events.size() - 3 and _index_of_key(events, "battle_perk_last_stand") > 0, "the line follows the hit")
	events = _round(r, "attack")
	_expect(r.outcome == "lose" and not _has_key(events, "battle_perk_last_stand"), "it works once: the next hit ends the fight")
	r = _rules("troll_bait", 4, {"hp": 5})
	r.e_atk = 100.0
	_round(r, "attack")
	_expect(r.outcome == "lose", "a Hedersmedlem has no Sista ordet")
	r = _rules("troll_bait", 5, {"hp": 1})
	r.e_atk = 100.0
	events = _round(r, "attack")
	_expect(r.hp == 1 and r.outcome == "" and _has_key(events, "battle_perk_last_stand"), "even on 1 HP the first deadly hit is turned")
	r = _rules("troll_bait", 5, {"hp": 5})
	r.e_atk = 100.0
	r.invincible = true
	events = _round(r, "attack")
	_expect(r.hp == 5 and not _has_key(events, "battle_perk_last_stand"), "the Konami cheat's invincibility leaves it unspent")
	# Stortrollet's bite is the first deadly hit: the line comes right after it and his own hit then ends the fight, since the perk is spent
	r = _rules("boss_troll", 5, {"hp": 8, "max_hp": 67, "atk": 18, "def": 6})
	r.begin_round()
	r.boss._red = true
	events = r.play_round("attack")
	var bite_at := _index_of_key(events, "boss_troll_bite_bare")
	var told_at := _index_of_key(events, "battle_perk_last_stand")
	_expect(bite_at >= 0 and told_at > bite_at and r.outcome == "lose", "a bite that would down a Legend is cut and his own hit then ends the fight (%s)" % str(events.map(func(e: Dictionary) -> String: return e.key)))
	_expect(_has_key(events, "boss_troll_win") and events[told_at + 1].fx == "enemy_hit", "the next line is his plain hit (%s)" % str(events.map(func(e: Dictionary) -> String: return e.key)))
	# a boss's shock is a hit too, and a Voltpryl that backfires never kills, so it does not spend the perk
	r = _rules("boss_psu", 5, {"hp": 4})
	_expect(r.shock_player(99) == 3 and r.hp == 1, "a shock that would end the fight leaves 1 HP")
	_expect(r.shock_player(99) == 1 and r.hp == 0, "and the next one does not")
	r = _rules("troll_bait", 5, {"hp": 3, "inventory": [VOLT.duplicate()]})
	r.forced["volt"] = true
	_round(r, "item", 0)
	_expect(r.hp >= 1 and not r._last_stand_spent, "a backfiring Voltpryl does not spend Sista ordet")
	r.hp = 2
	r.e_atk = 100.0
	events = _round(r, "attack")
	_expect(r.hp == 1 and _has_key(events, "battle_perk_last_stand"), "so it is still there for the enemy's hit")
	_done("last")


# ---- part 6: the real scene ----

func _check_scene() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await process_frame
	var host := _main.get_node("ModeHost")
	var plan := {"kind": "wild", "zone_id": "S2", "mode": "battle", "level": 1, "enemy_id": "troll_bait", "seed": 4, "area": "S", "fast": true, "flags": {},
		"rank": 3, "hp": 20, "max_hp": 40, "inventory": [KAFFE.duplicate()]}
	_em.start(plan)
	_expect(await _until(func() -> bool: return host.get_child_count() == 2 and host.get_child(1).state == 1, 6.0), "a wild battle at Entusiast opens its menu")
	var b: Node = host.get_child(1)
	b.rules.forced = {"hit": true, "crit": false}
	for i in 3:
		await _tap(&"btn_down")
	_expect(b._message.text == Loc.text("battle_desc_item_quick"), "the Prylar row says the first one takes no turn (%s)" % b._message.text)
	await _tap(&"btn_a")
	await _tap(&"btn_a")
	_expect(await _until(func() -> bool: return not b.rules.quick_ready() and b.state == 1, 10.0), "the Item is used and the menu opens again")
	_expect(b.rules.round_no == 1 and b.rules.hp > 20, "in the same round, with the HP healed (round %d, %d HP)" % [b.rules.round_no, b.rules.hp])
	b.cursor = 3
	b._refresh_menu(true)
	_expect(b._message.text == Loc.text("battle_desc_item"), "the Prylar row is plain again (%s)" % b._message.text)
	b.queue_free()
	_em.running = false
	await process_frame
	plan["rank"] = 2
	_em.start(plan)
	_expect(await _until(func() -> bool: return host.get_child_count() == 2 and host.get_child(host.get_child_count() - 1).state == 1, 6.0), "a wild battle at Veteran opens its menu")
	var v: Node = host.get_child(host.get_child_count() - 1)
	for i in 3:
		await _tap(&"btn_down")
	_expect(v._message.text == Loc.text("battle_desc_item") and v.rules.focus == 4, "at Veteran the Prylar row is plain and the bar starts on 4 (%s, %d)" % [v._message.text, v.rules.focus])
	v.queue_free()
	_em.running = false
	await process_frame
	_done("scene")
