# res://tools/check_specials.gd
extends SceneTree
## Headless check of the Specials the bosses teach (V13, docs/GDD-bosses.md section 4). Run: godot --headless --fixed-fps 60 --path . --script res://tools/check_specials.gd
## One part for the data and what the player knows, one per Special (Faktakoll, Citera, Kylpasta: the rule, the cost, the refusals, the enemy it
## answers), one for how they meet the bosses and the first clear that teaches them, and one for the Knep list on the real battle scene.
## Exits 1 and lists every failure; prints "SPECIALS CHECK PASS" when all checks hold. Warnings are expected in the output.
## The rules are loaded with load() on purpose: a `--script` run compiles its dependencies before the autoloads exist.

const STEPS: Array[String] = ["data", "faktakoll", "citera", "kylpasta", "bosses", "scene"]
const ALL := {"boss_1": true, "boss_2": true, "boss_3": true}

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
var _rules_script: GDScript
var _main: Node
var _resolved: Array = []


func _initialize() -> void:
	root.add_child(_clock)
	await process_frame  # autoload _ready() has run after the first frame
	TranslationServer.set_locale("sv")
	_game = root.get_node("Game")
	_em = root.get_node("EncounterManager")
	_rules_script = load("res://scripts/modes/battle_rules.gd")
	_check_data()
	_check_faktakoll()
	_check_citera()
	_check_kylpasta()
	_check_bosses()
	await _check_scene()
	for step in STEPS:
		_expect(_steps.has(step), "the step '%s' ran to its end" % step)
	if _failures.is_empty():
		print("SPECIALS CHECK PASS (%d checks)" % _checks)
		quit(0)
	else:
		for f in _failures:
			printerr("SPECIALS CHECK FAIL: ", f)
		quit(1)


func _done(step: String) -> void:
	_steps[step] = true


func _expect(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(what)


# ---- helpers ----

## A battle with fixed dice: every roll hits, no crit, variance 1. `flags` is what the player has cleared; `extra` overrides the context.
func _rules(enemy: String, flags := {}, extra := {}) -> Object:
	var ctx := {"hp": 200, "max_hp": 200, "atk": 12, "def": 3, "likes": 40, "rank": 2, "enemy_id": enemy, "level": 1, "kind": "wild",
		"inventory": [], "equipment": {}, "flags": flags}
	if enemy.begins_with("boss_"):
		ctx["kind"] = "boss"
		ctx["stage_id"] = "B1"
	ctx.merge(extra, true)
	var r: Object = _rules_script.new()
	r.setup(ctx)
	r.rng.seed = 1
	r.forced = {"hit": true, "crit": false, "var": 1.0, "flee": false, "drop": false}
	if not enemy.begins_with("boss_"):  # a wild enemy has a few HP, which a round or two of Specials would end the fight on
		r.e_max_hp = 999
		r.e_hp = 999
	return r


func _dmg(attack: float, power: float, defence: int) -> int:
	return maxi(floori(attack * power * 15.0 / (15.0 + defence)), 1)


## One round: the menu opens, then the Special at place `index` of the known ones (or another action).
func _round(r: Object, action: String, index := -1) -> Array:
	r.begin_round()
	return r.play_round(action, index)


func _has_key(events: Array, key: String) -> bool:
	for e: Dictionary in events:
		if (e.keys as Array).has(key):
			return true
	return false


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


# ---- part 1: data and what is known ----

func _check_data() -> void:
	var table: Array = []
	for row in CsvTable.rows("res://data/specials.csv"):
		table.append(row)
	_expect(table.size() == 4 and table[0].id == "kallhanvisning" and table[0].flag == "", "data/specials.csv starts with Källhänvisning, which is known from the start")
	var flags := ["", "boss_1", "boss_2", "boss_3"]
	for i in table.size():
		_expect(table[i].flag == flags[i], "%s is unlocked by %s" % [table[i].id, flags[i]])
		_expect(_game.constants.has(String(table[i].cost)), "%s names its cost constant" % table[i].id)
		for column in ["power", "accuracy"]:
			_expect(String(table[i][column]).is_empty() == (table[i].id == "citera") and (String(table[i][column]).is_empty() or _game.constants.has(String(table[i][column]))), "%s names its %s constant (Citera has none: it never rolls)" % [table[i].id, column])
		_expect(Loc.has("battle_special_%s_desc" % table[i].id), "the help of %s exists" % table[i].id)
	for key in ["battle_menu_specials", "battle_desc_specials", "battle_special_header", "battle_log_faktakoll", "battle_log_faktakoll_miss", "battle_log_faktakoll_pedant",
			"battle_log_faktakoll_studs", "battle_log_citera", "battle_log_citera_none", "battle_log_kylpasta", "battle_log_kylpasta_miss", "battle_log_focus_low_special", "battle_special_learned"]:
		_expect(Loc.has(key), "the string %s exists" % key)
	_expect(_rules("fan_intal").specials == ["kallhanvisning"], "a new save knows Källhänvisning only")
	_expect(_rules("fan_intal", {"boss_1": true}).specials == ["kallhanvisning", "faktakoll"], "boss 1 taught Faktakoll")
	_expect(_rules("fan_intal", {"boss_2": true}).specials == ["kallhanvisning", "citera"], "boss 2 taught Citera (the order of the table, not of the clears)")
	_expect(_rules("fan_intal", ALL).specials == ["kallhanvisning", "faktakoll", "citera", "kylpasta"], "all three: four Specials in menu order")
	# with only Källhänvisning nothing changed: a place that is not there is Källhänvisning, a block stops the row
	var plain := _rules("fan_intal")
	_expect(plain.special_at(-1) == "kallhanvisning" and plain.special_at(3) == "kallhanvisning" and plain.special_cost("kallhanvisning") == 3, "place -1 and a missing place are Källhänvisning, for 3 Fokus")
	var before: int = plain.focus
	var ev: Array = _round(plain, "special")
	_expect(plain.focus == before - 3 + 1 and _has_key(ev, "battle_log_special"), "a Special with no place given is Källhänvisning, as it always was")
	_done("data")


# ---- part 2: Faktakoll ----

func _check_faktakoll() -> void:
	var r := _rules("fan_intal", ALL)
	r.focus = 2
	var hp0: int = r.hp
	var ev: Array = _round(r, "special", 1)
	_expect(_has_key(ev, "battle_log_faktakoll") and r.focus == 1, "Faktakoll costs 2 Fokus (the round then gives 1 back) (%d)" % r.focus)
	_expect(r.e_max_hp - r.e_hp == _dmg(12.0, 1.5, r.e_def), "Faktakoll deals x1.5 (%d)" % (r.e_max_hp - r.e_hp))
	var poor := _rules("fan_intal", ALL)
	poor.focus = 1
	var refused: Array = _round(poor, "special", 1)
	_expect(refused.size() == 1 and refused[0].fx == "refused" and refused[0].text == Loc.text("battle_log_focus_low_special", {"special": "Faktakoll", "n": 2}), "Faktakoll with 1 Fokus is refused with its own name and cost (%s)" % str(refused[0].text))
	_expect(poor.round_no == 1 and poor.focus == 1 and poor.e_hp == poor.e_max_hp, "and a refused Special costs nothing")
	var kh_poor := _rules("fan_intal", ALL)
	kh_poor.focus = 2
	_expect(_round(kh_poor, "special", 0)[0].text == Loc.text("battle_log_focus_low", {"n": 3}), "Källhänvisning with 2 Fokus is refused as before (kostar 3)")
	# Besserwissern: the Special he blocked is closed, Faktakoll is not, and it breaks the block
	var p := _rules("troll_pedant", ALL)
	p.focus = 6
	_round(p, "special", 0)
	p.begin_round()
	_expect(p.blocked == "special" and p.check("special", 0) == "blocked" and p.check("special", 2) == "blocked", "Besserwissern blocks the Special used last turn: Källhänvisning and Citera are closed")
	_expect(p.check("special", 1) == "" and not p.menu_blocked("special"), "Faktakoll is not blocked, so the Special row stays open")
	var only := _rules("troll_pedant", {})
	only.focus = 6
	_round(only, "special")
	only.begin_round()
	_expect(only.menu_blocked("special"), "with Källhänvisning alone the row is blocked, as it was")
	var fk: Array = p.play_round("special", 1)
	_expect(_has_key(fk, "battle_log_faktakoll") and _has_key(fk, "battle_log_faktakoll_pedant"), "Faktakoll against him says the block is broken")
	p.begin_round()
	_expect(p.blocked == "" and p.check("attack") == "" and p.check("special", 0) == "", "and the next round nothing is blocked")
	# Nvidja-fanboy's Studs: Källhänvisning bounces, Faktakoll goes through and ends it
	var n := _rules("fan_nvidja", ALL)
	n.reflect = 2
	n.focus = 6
	var n_hp: int = n.hp
	var bounced: Array = _round(n, "special", 0)
	_expect(_has_key(bounced, "battle_trick_nvidja_reflect") and n.e_hp == n.e_max_hp and n.hp < n_hp, "Källhänvisning into the Studs bounces")
	var m := _rules("fan_nvidja", ALL)
	m.reflect = 2
	m.focus = 6
	var through: Array = _round(m, "special", 1)
	_expect(not _has_key(through, "battle_trick_nvidja_reflect") and m.e_max_hp - m.e_hp == _dmg(12.0, 1.5, m.e_def) and m.reflect == 0 and _has_key(through, "battle_log_faktakoll_studs"), "Faktakoll hits through the Studs and ends it (%d off, reflect %d)" % [m.e_max_hp - m.e_hp, m.reflect])
	var miss := _rules("fan_intal", ALL)
	miss.forced["hit"] = false
	miss.focus = 6
	var missed: Array = _round(miss, "special", 1)
	_expect(_has_key(missed, "battle_log_faktakoll_miss") and miss.e_hp == miss.e_max_hp, "Faktakoll can miss")
	_done("faktakoll")


# ---- part 3: Citera ----

func _check_citera() -> void:
	var r := _rules("troll_pedant", ALL)
	r.focus = 6
	r.begin_round()
	var none: Array = r.play_round("special", 2)
	_expect(none.size() == 1 and none[0].fx == "refused" and none[0].text == Loc.text("battle_log_citera_none"), "Citera in round 1 is refused: there is nothing to quote (%s)" % str(none[0].text))
	_expect(r.round_no == 1 and r.focus == 6, "and costs nothing")
	var hp1: int = r.hp
	r.play_round("attack")
	var taken: int = hp1 - r.hp
	_expect(taken > 0, "(Besserwissern hit for %d)" % taken)
	var e0: int = r.e_hp
	var ev: Array = _round(r, "special", 2)
	_expect(r.e_hp == e0 - taken and _has_key(ev, "battle_log_citera"), "Citera throws the last hit back: %d for %d (%d)" % [e0 - r.e_hp, taken, taken])
	# after a Defend the hit it quotes is the halved one
	var d := _rules("troll_pedant", ALL)
	d.focus = 6
	var dhp: int = d.hp
	var dev: Array = _round(d, "defend")
	var halved: int = dhp - d.hp
	var heal := 0
	for e: Dictionary in dev:
		heal += int(e.get("heal", 0))
	var hit: int = halved + heal  # the Defend healed before his hit landed
	var edef: int = d.e_hp
	_round(d, "special", 2)
	_expect(hit == _dmg(float(d.e_atk), 0.5, 3) and edef - d.e_hp == hit, "after a Håll god ton it quotes the halved hit (%d of %d)" % [edef - d.e_hp, hit])
	# it never misses and it is at least 1
	var never := _rules("troll_pedant", ALL)
	never.focus = 6
	_round(never, "attack")
	never.forced["hit"] = false
	var ne: int = never.e_hp
	var nev: Array = _round(never, "special", 2)
	_expect(ne - never.e_hp > 0 and _has_key(nev, "battle_log_citera"), "Citera does not roll: it lands with the dice saying miss")
	var inv := _rules("troll_pedant", ALL, {"flags": {"boss_2": true, root.get_node("Profile").FLAG_INVINCIBLE: true}})
	inv.focus = 6
	_round(inv, "attack")
	var ie: int = inv.e_hp
	_round(inv, "special", 1)
	_expect(ie - inv.e_hp == 1, "with nothing taken, Citera still deals 1 (%d)" % (ie - inv.e_hp))
	# Spambotten (faster than the player, so it acts before him in a round): its hit and its copies' hits are one quote
	var s := _rules("bot_spam", ALL)
	s.focus = 6
	_round(s, "attack")
	_round(s, "attack")
	var shp: int = s.hp
	var se: int = s.e_hp
	_round(s, "special", 2)
	var lost: int = shp - s.hp
	_expect(s.copies >= 2 and lost > 0 and se - s.e_hp == lost, "Spambotten's hit and its copies' are quoted together (%d, %d)" % [lost, se - s.e_hp])
	# Nvidja's Studs bounces it too (only Faktakoll answers that)
	var n := _rules("fan_nvidja", ALL)
	n.focus = 6
	_round(n, "attack")
	n.reflect = 2
	var nhp: int = n.hp
	var ne2: int = n.e_hp
	_round(n, "special", 2)
	_expect(n.e_hp == ne2 and n.hp < nhp, "Citera into the Studs bounces")
	_done("citera")


# ---- part 4: Kylpasta ----

func _check_kylpasta() -> void:
	var r := _rules("fan_intal", ALL)
	r.focus = 2
	r.stacks = 3
	r.tilt = 3
	r.lagg = 3
	var ev: Array = _round(r, "special", 3)
	_expect(r.focus == 1 and r.e_max_hp - r.e_hp == _dmg(12.0, 1.0, r.e_def), "Kylpasta costs 2 Fokus and deals x1.0 with the Lagg it cured not counted (%d)" % (r.e_max_hp - r.e_hp))
	_expect(r.tilt == 0 and r.lagg == 0 and r.stacks == 1, "it cleared Tilt, Lagg and the Klockfrekvens (his turn then adds the first again) (tilt %d, lagg %d, stacks %d)" % [r.tilt, r.lagg, r.stacks])
	_expect(_has_key(ev, "battle_log_kylpasta") and _has_key(ev, "battle_trick_intal_reset") and _has_key(ev, "battle_status_tilt_off") and _has_key(ev, "battle_status_lagg_off"), "and says so")
	var miss := _rules("fan_intal", ALL)
	miss.forced["hit"] = false
	miss.focus = 6
	miss.stacks = 2
	miss.tilt = 2
	var mev: Array = _round(miss, "special", 3)
	_expect(_has_key(mev, "battle_log_kylpasta_miss") and miss.tilt == 0 and miss.stacks == 1 and miss.e_hp == miss.e_max_hp, "a miss still cools everything down")
	var poor := _rules("fan_intal", ALL)
	poor.focus = 1
	_expect(_round(poor, "special", 3)[0].text == Loc.text("battle_log_focus_low_special", {"special": "Kylpasta", "n": 2}), "Kylpasta with 1 Fokus is refused")
	var wipe := _rules("bot_spam", ALL)
	wipe.focus = 6
	_round(wipe, "attack")
	_round(wipe, "attack")
	var copies_before: int = wipe.copies
	_round(wipe, "special", 3)
	_expect(copies_before == 2 and wipe.copies == mini(copies_before + 1, _game.const_int("TRICK_SPAM_COPY_MAX")), "Kylpasta does not wipe Spambotten's copies: that is Källhänvisning's (%d, then %d)" % [copies_before, wipe.copies])
	_done("kylpasta")


# ---- part 5: bosses and the clear that teaches ----

func _check_bosses() -> void:
	# Stortrollet: every new Special is uncharged, x0.5, and does not spend the gold Likes
	var t := _rules("boss_troll", ALL)
	t.begin_round()
	t.boss.gold = 2
	t.focus = 6
	t.boss._red = false
	var ev: Array = t.play_round("special", 1)
	_expect(t.boss.gold == 2, "the gold Likes are not spent by it")
	_expect(t.e_max_hp - t.e_hp == _dmg(12.0, 1.5 * _game.const_float("BB_TROLL_PLAIN_MULT"), t.e_def), "Faktakoll against Stortrollet is x0.5, uncharged even with two gold Likes (%d)" % (t.e_max_hp - t.e_hp))
	_expect(not _has_key(ev, "boss_troll_charged"), "and he does not say it is charged")
	var c := _rules("boss_troll", ALL)
	c.begin_round()
	c.boss.gold = 2
	c.focus = 6
	c.boss._red = true
	c.play_round("special", 0)
	_expect(c.e_max_hp - c.e_hp == 45, "Källhänvisning (place 0) is still the charged one (%d)" % (c.e_max_hp - c.e_hp))
	# Citera against Beigetornet's daze is doubled like any other hit
	var b := _rules("boss_beige", ALL)
	b.focus = 6
	var bhp: int = b.hp
	_round(b, "attack")
	var bhit: int = bhp - b.hp
	b.begin_round()
	b.boss._daze_next = true  # the daze round (the cycle itself is tested in check_boss)
	b.boss._prepared = 0
	b.begin_round()
	_expect(b.boss._kind == "dazed", "(the round is the daze round)")
	var be: int = b.e_hp
	b.play_round("special", 2)
	_expect(bhit > 0 and be - b.e_hp == bhit * 2, "Citera against a boss is its hit thrown back and takes the boss's factor: x2 in the daze (%d for %d)" % [be - b.e_hp, bhit])
	# the clear that teaches: the first clear only, the Special of the boss, nothing for boss 4, a defeat or a replay
	var expect := {"boss_beige": "faktakoll", "boss_gpu": "citera", "boss_psu": "kylpasta", "boss_troll": ""}
	for id: String in expect:
		var r := _rules(id, {})
		r.begin_round()
		r.e_hp = 1
		r.play_round("attack")
		var res: Dictionary = r.result()
		_expect(res.outcome == "clear" and res.learned == expect[id], "%s's first clear teaches '%s' (%s)" % [id, expect[id], str(res.get("learned"))])
		var number: int = {"boss_beige": 1, "boss_gpu": 2, "boss_psu": 3, "boss_troll": 4}[id]
		var again := _rules(id, {"boss_%d" % number: true})
		again.begin_round()
		again.e_hp = 1
		again.play_round("attack")
		_expect(again.result().learned == "", "a replay of %s teaches nothing more" % id)
	var lose := _rules("boss_beige", {}, {"hp": 1, "max_hp": 40})
	lose.forced["hit"] = true
	for i in 3:
		if lose.outcome.is_empty():
			_round(lose, "attack")
	_expect(lose.outcome == "lose" and lose.result().learned == "", "a defeat teaches nothing")
	_done("bosses")


# ---- part 6: the Knep list on the real battle scene ----

func _check_scene() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await process_frame
	_em.resolved.connect(func(plan: Dictionary, result: Dictionary, rewards: Dictionary) -> void: _resolved.append([plan, result, rewards]))
	var host := _main.get_node("ModeHost")
	# one Special known: the row is Källhänvisning, as before
	_em.start({"kind": "wild", "zone_id": "S2", "mode": "battle", "level": 1, "enemy_id": "troll_pedant", "seed": 4, "area": "S", "fast": true, "flags": {}})
	_expect(await _until(func() -> bool: return host.get_child_count() == 2 and host.get_child(1).state == 1, 6.0), "a wild battle opens its menu")
	var b: Node = host.get_child(1)
	_expect(b._menu_rows[2].text == Loc.text("battle_menu_special"), "with one Special the row is Källhänvisning (%s)" % b._menu_rows[2].text)
	b.queue_free()
	_em.running = false
	await process_frame
	# three known: the row is Knep and opens the list
	_em.start({"kind": "wild", "zone_id": "S2", "mode": "battle", "level": 1, "enemy_id": "troll_pedant", "seed": 4, "area": "S", "fast": true, "flags": ALL})
	_expect(await _until(func() -> bool: return host.get_child_count() == 2 and host.get_child(host.get_child_count() - 1).state == 1, 6.0), "the battle with three Specials opens its menu")
	var k: Node = host.get_child(host.get_child_count() - 1)
	_expect(k._menu_rows[2].text == Loc.text("battle_menu_specials"), "the row is Knep (%s)" % k._menu_rows[2].text)
	await _tap(&"btn_down")
	await _tap(&"btn_down")
	k.rules.focus = 4
	await _tap(&"btn_a")
	_expect(k.state == 6, "A on Knep opens the list")
	var rows := [k._menu_rows[0].text, k._menu_rows[1].text, k._menu_rows[2].text, k._menu_rows[3].text, k._menu_rows[4].text]
	_expect(rows == ["Källhänvisning 3", "Faktakoll 2", "Citera 3", "Kylpasta 2", Loc.text("battle_item_back")], "the list has the four Specials with their costs and Tillbaka (%s)" % str(rows))
	await _tap(&"btn_b")
	_expect(k.state == 1 and k._menu_rows[2].text == Loc.text("battle_menu_specials"), "B closes the list")
	k.rules.forced = {"hit": true, "crit": false}  # the dice of the real battle are the seed's: the check is of the choice, not of the roll
	await _tap(&"btn_a")
	await _tap(&"btn_down")
	await _tap(&"btn_a")  # Faktakoll
	_expect(await _until(func() -> bool: return k.rules.round_no == 2 and k.state == 1, 10.0), "choosing Faktakoll plays the round")
	_expect(k.rules.last_action == "special" or k.rules.last_action == "", "(the round was the Special's)")
	_expect(k.rules.special_id == "faktakoll" and k.rules.e_hp < k.rules.e_max_hp, "it was Faktakoll that was used and it hit (%d/%d)" % [k.rules.e_hp, k.rules.e_max_hp])
	k.queue_free()
	_em.running = false
	await process_frame
	# the clear of a first boss names the Special it taught
	_em.start({"kind": "boss", "stage_id": "B1", "mode": "battle", "level": 1, "enemy_id": "boss_beige", "seed": 3, "area": "D", "fast": true, "flags": {}})
	_expect(await _until(func() -> bool: return host.get_child_count() == 2 and host.get_child(host.get_child_count() - 1).state == 1, 6.0), "the Beigetornet battle opens")
	var g: Node = host.get_child(host.get_child_count() - 1)
	g.rules.e_hp = 1
	g.rules.begin_round()
	g.rules.play_round("attack")
	g._build_result(g.rules.result())
	var lines: Array[String] = []
	for label in g._result_lines.get_children():
		if label is Label:
			lines.append((label as Label).text)
	_expect(lines.has(Loc.text("battle_special_learned", {"special": "Faktakoll"})), "the result screen says 'Du lärde dig Faktakoll!' (%s)" % str(lines))
	g.queue_free()
	_em.running = false
	await process_frame
	_done("scene")
