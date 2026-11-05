# res://tools/check_s5.gd
extends SceneTree
## Headless S5 check. Run: godot --headless --fixed-fps 60 --path . --script res://tools/check_s5.gd
## Part 1 checks the data and the text the battle reads (every wild row runs `battle`, every constant and string the code
## names exists). Part 2 plays BattleRules with forced dice: the damage formula, speed order, each action, each enemy's
## trick, the tiers, the turn limit, the drop. Part 3 plays 2,400 fights per policy for a sanity band. Part 4 runs the
## scene through the EncounterManager on Main: a win, a defeat, a flee, a timeout, the keys and the flee hold.
## Exits 1 and lists every failure; prints "S5 CHECK PASS" when all checks hold. Warnings are expected in the output.
## The rules are loaded with load() on purpose: a `--script` run compiles its dependencies before the autoloads exist.

const ENEMIES: Array[String] = ["troll_bait", "troll_pedant", "troll_whiner", "bot_spam", "bot_scalper", "fan_intal", "fan_amdo", "fan_nvidja"]
const ENEMY_KEYS: Array[String] = ["name", "intro", "low", "defeat", "win", "bark_1", "bark_2"]
const SOURCES: Array[String] = ["res://scripts/modes/battle_rules.gd", "res://scripts/modes/battle.gd", "res://scripts/modes/battle_art.gd", "res://scripts/ui/hp_bar.gd"]
const TIERS: Array[String] = ["toppklass", "utmarkt", "bra", "missar"]

## Sums the process delta. Without --fixed-fps a headless run renders frames as fast as it can, so a frame is not 1/60 s.
class Clock extends Node:
	var seconds := 0.0

	func _process(delta: float) -> void:
		seconds += delta


const STEPS: Array[String] = ["hp_bar", "basics", "actions", "volt", "tricks", "end", "balance", "win", "defeat", "flee", "timeout", "items", "input", "badges", "status_icons", "layout", "names"]

var _failures: PackedStringArray = []
var _steps: Dictionary[String, bool] = {}
var _checks := 0
var _clock := Clock.new()
var _game: Node
var _em: Node
var _profile: Node
var _rules_script: GDScript
var _main: Node
var _resolved: Array = []


func _initialize() -> void:
	root.add_child(_clock)
	await process_frame  # autoload _ready() has run after the first frame
	TranslationServer.set_locale("sv")
	_game = root.get_node("Game")
	_em = root.get_node("EncounterManager")
	_profile = root.get_node("Profile")
	_rules_script = load("res://scripts/modes/battle_rules.gd")
	_check_data()
	_check_text()
	_check_hp_bar()
	_check_rules()
	_check_balance()
	await _check_scene()
	# A runtime error inside a part ends that part quietly, so the run also fails when a part did not reach its last line.
	for step in STEPS:
		_expect(_steps.has(step), "the step '%s' ran to its end" % step)
	_expect(_checks >= 250, "the run made its checks (%d)" % _checks)
	if _failures.is_empty():
		print("S5 CHECK PASS")
		quit(0)
	else:
		for f in _failures:
			printerr("S5 CHECK FAIL: ", f)
		quit(1)


## Records that a part ran to its last line.
func _done(step: String) -> void:
	_steps[step] = true


func _expect(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(what)


# ---- helpers ----

## A battle against `enemy` with fixed dice: every roll hits, no crit, variance 1, flee fails, no drop.
func _rules(enemy: String, level := 1, extra := {}) -> Object:
	var ctx := {"hp": 30, "max_hp": 30, "atk": 8, "def": 2, "likes": 40, "rank": 0, "enemy_id": enemy, "level": level, "inventory": [], "equipment": {}, "flags": {}}
	ctx.merge(extra, true)
	var r: Object = _rules_script.new()
	r.setup(ctx)
	r.rng.seed = 1
	r.forced = {"hit": true, "crit": false, "var": 1.0, "flee": false, "drop": false}
	return r


## The player's damage by the GDD formula.
func _dmg(attack: float, power: float, defence: int) -> int:
	return maxi(floori(attack * power * 15.0 / (15.0 + defence)), 1)


func _fxs(events: Array) -> Array:
	var out: Array = []
	for e: Dictionary in events:
		out.append(e.fx)
	return out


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


func _round(r: Object, action: String, item_index := -1) -> Array:
	r.begin_round()
	return r.play_round(action, item_index)


func _stack(item_id: String, grade := "bra_produkt", qty := 1) -> Dictionary:
	return {"item_id": item_id, "grade": grade, "qty": qty}


# ---- part 1: data ----

func _check_data() -> void:
	var wild := 0
	var boss := 0
	for row in CsvTable.rows("res://data/encounters.csv"):
		if row.kind == "wild":
			# The map's rows are not among the threads' 45, nor the hack act's fake moderators (FAKE, tools/check_hack.gd).
			wild += 0 if row.id == "FIELD_A" or row.id == "FAKE" else 1
			_expect(row.mode == "battle", "wild row %s/%s runs the battle mode (%s)" % [row.id, row.enemy_id, row.mode])
		elif row.kind == "boss":
			boss += 1
			# V12: a boss row that names a boss_ enemy runs as a battle (tools/check_boss.gd), the others still run their side-scroll stage.
			var expected := "battle" if String(row.enemy_id).begins_with("boss_") else "stage"
			_expect(row.mode == expected, "boss row %s runs the %s mode (%s)" % [row.id, expected, row.mode])
		_expect(row.kind != "wild" or ENEMIES.has(row.enemy_id) or row.id == "FAKE" and row.enemy_id == "mod_fake", "%s names a known enemy (%s)" % [row.id, row.enemy_id])
	_expect(wild == 45 and boss == 5, "the table has 45 wild thread rows and 5 boss rows, the fifth the hack act's (%d, %d)" % [wild, boss])
	_expect(ResourceLoader.exists("res://scenes/modes/battle.tscn"), "scenes/modes/battle.tscn exists")
	for enemy in ENEMIES:
		for stat in ["HP", "ATK", "DEF", "SPD", "LIKES", "POINTS"]:
			_expect(_game.constants.has("E_%s_%s" % [enemy.to_upper(), stat]), "constant E_%s_%s exists" % [enemy.to_upper(), stat])
	_expect(_game.const_int("B_DROPS_ENABLED") == 1, "drops are on since the inventory (S9) takes them (B_DROPS_ENABLED)")


func _check_text() -> void:
	for enemy in ENEMIES:
		for part in ENEMY_KEYS:
			var key := "enemy_%s_%s" % [enemy.trim_prefix("troll_").trim_prefix("bot_").trim_prefix("fan_"), part]
			_expect(Loc.has(key), "enemy string %s exists" % key)
	for path in SOURCES:
		var source := FileAccess.get_file_as_string(path)
		var constants := RegEx.create_from_string("const_(?:int|float)\\(\"([A-Z0-9_]+)\"\\)")
		for hit in constants.search_all(source):
			_expect(_game.constants.has(hit.get_string(1)), "%s names the constant %s" % [path.get_file(), hit.get_string(1)])
		var keys := RegEx.create_from_string("\"((?:battle|ui)_[a-z0-9_]+)\"")
		for hit in keys.search_all(source):
			var key := hit.get_string(1)
			if key.ends_with("_"):
				continue
			_expect(Loc.has(key) or Loc.has(key + "_one") or not Loc.series(key).is_empty(), "%s names the string %s" % [path.get_file(), key])
	for base in ["battle_log_attack", "battle_log_miss", "battle_log_enemy_hit", "battle_log_enemy_miss"]:
		_expect(not Loc.series(base).is_empty(), "the variants of %s exist" % base)
	# The move is Källhänvisning in every line (the menu row says so); no battle line calls it Special.
	for row in CsvTable.rows("res://locale/sections/battle.csv"):
		_expect(not String(row.sv).containsn("special"), "%s does not call the move Special (%s)" % [row.key, row.sv])
	_expect(Loc.text("battle_log_focus_low", {"n": 3}).contains(Loc.text("battle_menu_special")), "the refusal names the move by its menu row")
	_expect(Loc.text("battle_desc_flee").contains("X (B)"), "the flee help names the key with the button name the game text uses (%s)" % Loc.text("battle_desc_flee"))
	_expect(Loc.text("battle_status_reflect") == "Studs", "the Nvidja badge is a Swedish word (%s)" % Loc.text("battle_status_reflect"))


# ---- part 1b: the HP bar art ----

## The smallest and largest opaque column and row of a piece, as [x0, y0, x1, y1]; empty when nothing is drawn.
func _opaque_box(img: Image) -> Array[int]:
	var box: Array[int] = []
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a <= 0.0:
				continue
			if box.is_empty():
				box = [x, y, x, y]
			else:
				box = [mini(box[0], x), mini(box[1], y), maxi(box[2], x), maxi(box[3], y)]
	return box


## The bar is a frame 2 + 8 * cells wide and 6 high: each bracket piece holds its own steel column and nothing else (so no
## top or bottom line runs past a bracket or into the HP label), the cells sit between the brackets, and the sum of what
## `HpBar._draw` places is exactly the bar's size.
func _check_hp_bar() -> void:
	var art := load("res://scripts/modes/battle_art.gd")
	var bar := load("res://scripts/ui/hp_bar.gd")
	var cell: int = bar.CELL
	var height: int = bar.HEIGHT
	var pieces: Dictionary[String, Array] = {}
	for name in ["cap_l", "cap_r", "empty", "fill_hi", "fill_mid", "fill_lo"]:
		var tex: Texture2D = art.hp_cell(name)
		_expect(tex != null, "the HP bar piece %s is loaded" % name)
		if tex != null:
			pieces[name] = _opaque_box(tex.get_image())
	if pieces.size() < 6:
		return
	_expect(pieces["cap_l"] == [cell - 1, 1, cell - 1, height] and pieces["cap_r"] == [0, 1, 0, height], "each bracket piece holds one steel column, rows 1 to %d (%s, %s)" % [height, pieces["cap_l"], pieces["cap_r"]])
	for name in ["empty", "fill_hi", "fill_mid", "fill_lo"]:
		_expect(pieces[name] == [0, 1, cell - 1, height], "cell %s spans its 8 columns and rows 1 to %d (%s)" % [name, height, pieces[name]])
	for cells in [1, 6, 8]:
		var inner: int = cells * cell
		var left: int = -(cell - 1) + pieces["cap_l"][0]  # where HpBar._draw puts the left bracket's column
		var right: int = 1 + inner + pieces["cap_r"][0]
		var top: int = -1 + pieces["empty"][1]
		var bottom: int = -1 + pieces["empty"][3]
		_expect(left == 0 and right == inner + 1 and top == 0 and bottom == height - 1, "a %d-cell bar draws exactly its %dx%d frame, nothing past a bracket (x %d to %d, y %d to %d)" % [cells, inner + 2, height, left, right, top, bottom])
	_done("hp_bar")


# ---- part 2: rules ----

func _check_rules() -> void:
	_check_basics()
	_check_actions()
	_check_volt()
	_check_tricks()
	_check_end()


func _check_basics() -> void:
	# The damage formula and the speed order (Betestrollet SPD 4 acts after the player).
	var r := _rules("troll_bait")
	_expect(r.e_max_hp == 20 and r.e_def == 1 and r.hp == 30 and r.focus == _game.const_int("B_FOCUS_START"), "a level 1 Betestrollet starts at 20 HP, 1 DEF and the player at 30 HP, 3 FOCUS")
	var events: Array = _round(r, "attack")
	_expect(_fxs(events).slice(0, 2) == ["player_hit", "enemy_hit"], "the slower enemy acts after the player (%s)" % str(_fxs(events)))
	_expect(events[0].dmg == _dmg(8, 1.0, 1) and r.e_hp == 20 - _dmg(8, 1.0, 1), "an Attack deals floor(ATK k/(k+DEF)) = 7 (%s)" % str(events[0].dmg))
	_expect(r.hp == 30 - _dmg(5, 1.0, 2), "Betestrollet hits for 4 (hp %d)" % r.hp)
	_expect(r.focus == 4 and r.round_no == 2, "a round gives +1 FOCUS and opens the next one")
	for e: Dictionary in events:
		_expect(not String(e.text).is_empty() and e.has("view") and e.has("key"), "every event has text, a view and a key (%s)" % e.key)
	# A faster enemy (Spambotten SPD 7) acts first, and a tie goes to the player.
	var s := _rules("bot_spam")
	events = _round(s, "attack")
	_expect(String(_fxs(events)[0]).begins_with("enemy") or _fxs(events)[0] == "player_out", "a faster enemy acts before the player (%s)" % str(_fxs(events)))
	var tie := _rules("troll_bait")
	tie.e_spd = _game.const_int("SPD_PLAYER")
	_expect(_fxs(_round(tie, "attack"))[0] == "player_hit", "a speed tie goes to the player")
	# Level scaling: HP and ATK x(1 + 0.2 (L-1)), DEF + 1 per 3 levels.
	var high := _rules("troll_bait", 7)
	_expect(high.e_max_hp == 44 and is_equal_approx(high.e_atk, 11.0) and high.e_def == 3, "level 7 scales HP to 44, ATK to 11 and DEF to 3 (%d, %s, %d)" % [high.e_max_hp, str(high.e_atk), high.e_def])
	# Tiers by the HP share left and the rounds taken.
	var t := _rules("troll_bait")
	_expect(t.tier_for(30, 5) == "toppklass" and t.tier_for(24, 5) == "toppklass" and t.tier_for(24, 6) == "utmarkt", "Toppklass at 80% in 5 rounds, else Utmärkt")
	_expect(t.tier_for(18, 8) == "utmarkt" and t.tier_for(18, 9) == "bra" and t.tier_for(9, 10) == "bra" and t.tier_for(9, 11) == "missar", "Utmärkt at 60% in 8 rounds, Bra at 30% in 10, else Missar")
	_expect(t.tier_for(8, 3) == "missar", "under 30% HP is Missar målet however fast")
	# A crit multiplies by B_CRIT_MULT, variance and Lagg scale the damage.
	var c := _rules("troll_bait")
	c.forced["crit"] = true
	_expect(_round(c, "attack")[0].dmg == _dmg(8, 1.5, 1), "a crit deals x1.5")
	var l := _rules("troll_bait")
	l.lagg = 2
	_expect(_round(l, "attack")[0].dmg == _dmg(8, 0.75, 1), "Lagg takes 25% off the player's damage")
	var m := _rules("troll_bait")
	m.forced["hit"] = false
	var miss := _round(m, "attack")
	_expect(miss[0].fx == "player_miss" and m.e_hp == m.e_max_hp, "a missed Attack deals nothing")
	# Invincible (the Konami flag): the enemy never lands a hit.
	var god := _rules("troll_bait", 1, {"flags": {_profile.FLAG_INVINCIBLE: true}})
	for i in 3:
		_round(god, "defend")
	_expect(god.hp == 30, "the cheat flag makes the player unhittable")
	_done("basics")


func _check_actions() -> void:
	# Defend: heals 10% of max HP (at least 2), +2 FOCUS, halves what lands.
	var d := _rules("troll_bait", 1, {"hp": 20})
	var events := _round(d, "defend")
	_expect(events[0].fx == "defend" and events[0].heal == 3 and d.hp == 23 - _dmg(5, 0.5, 2), "Defend heals 3 and the hit lands at half (hp %d)" % d.hp)
	_expect(d.focus == 5, "Defend gives +2 FOCUS and no further +1 (%d)" % d.focus)
	var small := _rules("troll_bait", 1, {"hp": 5, "max_hp": 10})
	_expect(_round(small, "defend")[0].heal == 2, "Defend heals at least 2")
	var full := _rules("troll_bait")
	var full_defend: Dictionary = _round(full, "defend")[0]
	_expect(full_defend.heal == 0, "Defend at full HP heals nothing")
	_expect(full_defend.key == "battle_log_defend_full" and not full_defend.text.contains("+0"), "and its line does not say +0 HP (%s)" % full_defend.text.replace("\n", " / "))
	_expect(events[0].key == "battle_log_defend" and events[0].text.contains("+3 HP"), "a Defend that heals says how much (%s)" % events[0].text.replace("\n", " / "))
	_expect(full_defend.text.contains("+2 Fokus"), "a Defend at full HP says the FOCUS it gained (%s)" % full_defend.text.replace("\n", " / "))
	# The line tells what fitted, not the constant: a full FOCUS bar gains nothing, and a bar one short of full gains 1.
	var focus_max: int = _game.const_int("B_FOCUS_MAX")
	var focus_full := _rules("troll_bait", 1, {"hp": 20})
	focus_full.focus = focus_max
	var focus_full_event: Dictionary = _round(focus_full, "defend")[0]
	_expect(focus_full.focus == focus_max and focus_full_event.key == "battle_log_defend_focus_full" and focus_full_event.text.contains("+3 HP") and not focus_full_event.text.contains("+2") and focus_full_event.text.contains("Fokus var redan fullt"), "a Defend at full FOCUS heals and does not say +2 Fokus (%s)" % focus_full_event.text.replace("\n", " / "))
	var both_full := _rules("troll_bait")
	both_full.focus = focus_max
	var both_full_event: Dictionary = _round(both_full, "defend")[0]
	_expect(both_full_event.key == "battle_log_defend_both_full" and both_full_event.heal == 0 and both_full.focus == focus_max and not both_full_event.text.contains("+"), "a Defend with both bars full says so and promises nothing (%s)" % both_full_event.text.replace("\n", " / "))
	var one_short := _rules("troll_bait", 1, {"hp": 20})
	one_short.focus = focus_max - 1
	var one_short_event: Dictionary = _round(one_short, "defend")[0]
	_expect(one_short.focus == focus_max and one_short_event.key == "battle_log_defend" and one_short_event.text.contains("+1 Fokus"), "a Defend one FOCUS short of the cap says +1 Fokus (%s)" % one_short_event.text.replace("\n", " / "))
	# Special: costs 3 FOCUS, x2, refused without the FOCUS and the refusal costs nothing.
	var s := _rules("troll_bait")
	s.focus = 2
	events = _round(s, "special")
	_expect(events.size() == 1 and events[0].fx == "refused" and s.round_no == 1 and s.e_actions == 0 and s.hp == 30, "Special without FOCUS is refused and takes no turn")
	_expect(s.check("special") == "focus", "check() names the refusal")
	s.focus = 3
	events = _round(s, "special")
	_expect(events[0].fx == "player_special" and events[0].dmg == _dmg(8, 2.0, 1) and s.focus == 1, "Special deals x2 for 3 FOCUS (%s, focus %d)" % [str(events[0].dmg), s.focus])
	# Items: heal by the stack's grade, take the turn, are used up.
	var i := _rules("troll_bait", 1, {"hp": 5, "inventory": [_stack("con_kaffe", "toppklass", 1)]})
	events = _round(i, "item", 0)
	var healed := mini(roundi(_game.const_float("HEAL_SMALL") * _game.const_float("GRADE_POWER_TOPPKLASS")), 25)
	_expect(events[0].heal == healed and i.hp == 5 + healed - _dmg(5, 1.0, 2), "a Toppklass coffee heals 15 x 1.5 = %d and the enemy still acts (hp %d)" % [healed, i.hp])
	_expect(int(i.inventory[0].qty) == 0 and i.usable_items().is_empty(), "the item is used up")
	_expect(i.result().items_lost == [_stack("con_kaffe", "toppklass", 1)], "the result reports the item as lost")
	var none := _rules("troll_bait")
	_expect(_round(none, "item")[0].fx == "refused" and none.round_no == 1, "Item with an empty bag is refused")
	var pad := _rules("troll_bait", 1, {"inventory": [_stack("con_ignorelista"), _stack("key_kabel")]})
	_expect(pad.usable_items().is_empty(), "the Ignoreringslista and key items are not offered in a battle")
	var cure := _rules("troll_bait", 1, {"inventory": [_stack("con_omstart")]})
	cure.tilt = 2
	cure.lagg = 2
	events = _round(cure, "item", 0)
	_expect(cure.tilt == 0 and cure.lagg == 0, "the Omstartsknapp cures Tilt and Lagg")
	# The log says what an item did: which statuses the cure took, how much FOCUS the drink gave, nothing for no change.
	_expect(_event_with(events, "battle_log_item_cure_both").get("text", "").contains(Loc.text("battle_log_item_cure_both")), "the cure names Tilt and Lagg when both were on")
	var cure_tilt := _rules("troll_bait", 1, {"inventory": [_stack("con_omstart")]})
	cure_tilt.tilt = 2
	events = _round(cure_tilt, "item", 0)
	_expect(_has_key(events, "battle_log_item_cure_tilt") and not _has_key(events, "battle_log_item_cure_both") and not _has_key(events, "battle_log_item_cure_lagg"), "the cure names only Tilt when only Tilt was on")
	var cure_lagg := _rules("troll_bait", 1, {"inventory": [_stack("con_omstart")]})
	cure_lagg.lagg = 2
	events = _round(cure_lagg, "item", 0)
	_expect(_has_key(events, "battle_log_item_cure_lagg") and not _has_key(events, "battle_log_item_cure_both") and not _has_key(events, "battle_log_item_cure_tilt"), "the cure names only Lagg when only Lagg was on")
	var cure_none := _rules("troll_bait", 1, {"inventory": [_stack("con_omstart")]})
	events = _round(cure_none, "item", 0)
	_expect(not _has_key(events, "battle_log_item_cure_both") and not _has_key(events, "battle_log_item_cure_tilt") and not _has_key(events, "battle_log_item_cure_lagg"), "the cure claims nothing when no status was on")
	var energy := _rules("troll_bait", 1, {"inventory": [_stack("con_energi")]})
	energy.focus = 0
	events = _round(energy, "item", 0)
	_expect(energy.focus == 3 + 1, "the Energidryck gives 3 FOCUS (and the round's +1)")
	_expect(_event_with(events, "battle_log_item_focus").get("text", "").contains(Loc.text("battle_log_item_focus", {"n": 3})), "the Energidryck line says it gave 3 FOCUS")
	var energy_part := _rules("troll_bait", 1, {"inventory": [_stack("con_energi")]})
	energy_part.focus = _game.const_int("B_FOCUS_MAX") - 1
	events = _round(energy_part, "item", 0)
	_expect(_event_with(events, "battle_log_item_focus").get("text", "").contains(Loc.text("battle_log_item_focus", {"n": 1})), "the Energidryck line counts only the FOCUS that fitted")
	var energy_full := _rules("troll_bait", 1, {"inventory": [_stack("con_energi")]})
	energy_full.focus = _game.const_int("B_FOCUS_MAX")
	events = _round(energy_full, "item", 0)
	_expect(not _has_key(events, "battle_log_item_focus"), "the Energidryck claims no FOCUS at full FOCUS")
	# Flee: a failed attempt costs the turn, a successful one ends the battle with no reward.
	var f := _rules("troll_bait")
	events = _round(f, "flee")
	_expect(events[0].fx == "flee_fail" and f.outcome == "" and f.hp < 30, "a failed flee costs the turn")
	f.forced["flee"] = true
	events = _round(f, "flee")
	var out: Dictionary = f.result()
	_expect(f.outcome == "flee" and out.outcome == "flee" and out.tier == "" and out.items_gained.is_empty(), "a flee ends the battle with no tier")
	_expect(f.play_round("attack").is_empty(), "a finished battle takes no more rounds")
	# Winning: Likes and Points are the manager's, the mode reports only its own deltas.
	var w := _rules("troll_bait")
	w.e_hp = 1
	events = _round(w, "attack")
	out = w.result()
	_expect(out.outcome == "win" and TIERS.has(out.tier) and out.likes_delta == 0 and out.points_delta == 0, "a win reports its tier and no Likes or Points of its own")
	_expect(_fxs(events).has("enemy_out") and not _fxs(events).has("enemy_hit"), "a beaten enemy does not hit back")
	# Defeat: the manager takes the Likes; the mode reports the HP and nothing else.
	var lost := _rules("troll_bait", 1, {"hp": 1})
	_round(lost, "attack")
	out = lost.result()
	_expect(out.outcome == "lose" and out.hp == 0 and out.tier == "", "a defeat reports 0 HP and no tier")
	_done("actions")


## The Voltpryl (con_voltpryl, Överklockaren's): VOLT_POWER times an Attack that cannot miss, a backfire that costs max HP
## and never the last HP, and the rules around it (Lagg, camp, AMDÖ, the drop, the result).
func _check_volt() -> void:
	var power: float = _game.const_float("VOLT_POWER")
	var cost: int = roundi(30 * _game.const_float("VOLT_BACKFIRE_PCT"))
	# A hit: VOLT_POWER times an Attack on the enemy, no miss and no crit, the turn is taken, the item is used up. The enemy
	# gets 99 HP wherever the hit must leave it standing: a Voltpryl one-shots a level 1 fanboy.
	var v := _rules("fan_intal", 1, {"inventory": [_stack("con_voltpryl")]})
	v.e_hp = 99
	_expect(v.usable_items().size() == 1 and v.usable_items()[0].item_id == "con_voltpryl", "the Voltpryl is offered in a battle")
	v.forced["hit"] = false  # no accuracy roll may matter to it (the enemy misses too, so the fight is quiet)
	v.forced["volt"] = false
	var events := _round(v, "item", 0)
	var want := _dmg(8, power, 2)
	_expect(_fxs(events).slice(0, 2) == ["item", "player_hit"], "the item is used and then it hits (%s)" % str(_fxs(events)))
	_expect(v.e_hp == 99 - want and _event_with(events, "item_con_voltpryl_hit").get("dmg", -1) == want, "it deals %d, VOLT_POWER times an Attack's, with every accuracy roll forced to miss (%d left)" % [want, v.e_hp])
	_expect(not _event_with(events, "item_con_voltpryl_hit").get("crit", true) and v.round_no == 2, "it cannot crit and it takes the round")
	_expect(_event_with(events, "item_con_voltpryl_hit").get("text", "").contains(str(want)) and _event_with(events, "item_con_voltpryl_hit").get("text", "").contains("i skada"), "the line says the damage (%s)" % _event_with(events, "item_con_voltpryl_hit").get("text", ""))
	_expect(int(v.inventory[0].qty) == 0 and v.result().items_lost == [_stack("con_voltpryl")], "it is used up and the result reports it lost")
	_expect(_has_key(events, "battle_log_item_use") and not _has_key(events, "battle_log_item_heal"), "its use line comes first and it heals nothing")
	# The enemy still acts after it.
	var acts := _rules("fan_intal", 1, {"inventory": [_stack("con_voltpryl")]})
	acts.e_hp = 99
	acts.forced["volt"] = false
	events = _round(acts, "item", 0)
	_expect(_fxs(events).has("enemy_hit") and acts.hp < 30, "the enemy still answers (hp %d)" % acts.hp)

	# A backfire: no hit, VOLT_BACKFIRE_PCT of max HP gone, the item used up, the fight goes on.
	var b := _rules("fan_intal", 1, {"inventory": [_stack("con_voltpryl")]})
	b.forced["volt"] = true
	b.forced["hit"] = false  # the enemy misses, so only the backfire can take HP
	events = _round(b, "item", 0)
	_expect(b.e_hp == 26 and b.hp == 30 - cost and _fxs(events).slice(0, 2) == ["item", "player_hit_back"], "a backfire hits nobody and costs %d HP (hp %d, %s)" % [cost, b.hp, str(_fxs(events))])
	var boom := _event_with(events, "item_con_voltpryl_boom")
	_expect(boom.get("dmg", -1) == cost and boom.get("text", "").contains("-%d HP" % cost) and boom.get("text", "").contains("ljusshow"), "its line says the HP lost (%s)" % boom.get("text", ""))
	_expect(int(b.inventory[0].qty) == 0 and b.result().items_lost == [_stack("con_voltpryl")], "a backfire uses the Voltpryl up too")
	# It never knocks the player out: at 4 HP it leaves 1, at 1 HP it costs nothing and says so.
	var low := _rules("fan_intal", 1, {"hp": 4, "inventory": [_stack("con_voltpryl")]})
	low.forced["volt"] = true
	low.forced["hit"] = false
	events = _round(low, "item", 0)
	_expect(low.hp == 1 and _event_with(events, "item_con_voltpryl_boom").get("dmg", -1) == 3 and low.outcome == "", "at 4 HP a backfire leaves 1 HP, not 0 (hp %d)" % low.hp)
	var last := _rules("fan_intal", 1, {"hp": 1, "inventory": [_stack("con_voltpryl")]})
	last.forced["volt"] = true
	last.forced["hit"] = false
	events = _round(last, "item", 0)
	_expect(last.hp == 1 and _has_key(events, "item_con_voltpryl_boom_safe") and not _has_key(events, "item_con_voltpryl_boom") and last.outcome == "", "at 1 HP it costs nothing and says so (%s)" % _event_with(events, "item_con_voltpryl_boom_safe").get("text", ""))
	var immune := _rules("fan_intal", 1, {"inventory": [_stack("con_voltpryl")], "flags": {"invincible": true}})
	immune.forced["volt"] = true
	events = _round(immune, "item", 0)
	_expect(immune.hp == 30 and _has_key(events, "item_con_voltpryl_boom_safe"), "the Konami invincibility takes no backfire either")

	# Lagg takes a quarter of the hit, the camp match-up counts, Tilt does not matter.
	var lagged := _rules("fan_intal", 1, {"inventory": [_stack("con_voltpryl")]})
	lagged.e_hp = 99
	lagged.forced["volt"] = false
	lagged.lagg = 2
	_round(lagged, "item", 0)
	_expect(lagged.e_hp == 99 - _dmg(8, power * 0.75, 2), "Lagg cuts the hit by LAGG_DAMAGE_PENALTY (%d left)" % lagged.e_hp)
	var tilted := _rules("fan_intal", 1, {"inventory": [_stack("con_voltpryl")]})
	tilted.e_hp = 99
	tilted.forced["volt"] = false
	tilted.tilt = 2
	_round(tilted, "item", 0)
	_expect(tilted.e_hp == 99 - _dmg(8, power, 2), "Tilt does not touch it, there is no aim (%d left)" % tilted.e_hp)
	var camp := _rules("fan_amdo", 1, {"inventory": [_stack("con_voltpryl")], "equipment": {"chip": "chip_intal"}})
	camp.e_max_hp = 99  # AMDÖ's heal caps at its max HP
	camp.e_hp = 99
	camp.forced["volt"] = false
	_round(camp, "item", 0)
	_expect(camp.e_hp == 99 - _dmg(8, power * _game.const_float("TRI_ADV"), 3), "an Intal chip against AMDÖ adds TRI_ADV to the hit (%d left)" % camp.e_hp)

	# AMDÖ's Värde för pengarna comes first, so a Voltpryl that kills is not healed back.
	var am := _rules("fan_amdo", 1, {"inventory": [_stack("con_voltpryl")]})
	am.forced["volt"] = false
	am.e_hp = 5
	events = _round(am, "item", 0)
	var order: Array = []
	for e: Dictionary in events:
		order.append(String(e.key))
	_expect(order.slice(0, 4) == ["battle_log_item_use", "battle_trick_amdo_heal", "item_con_voltpryl_hit", "battle_log_enemy_out"] and am.outcome == "win" and am.e_hp == 0, "AMDÖ heals first and the hit still finishes it (%s)" % str(order))
	# A kill is an ordinary win: the tier, the result and no enemy turn after it.
	var kill := _rules("troll_bait", 1, {"inventory": [_stack("con_voltpryl")]})
	kill.forced["volt"] = false
	kill.e_hp = 5
	events = _round(kill, "item", 0)
	_expect(kill.outcome == "win" and not _fxs(events).has("enemy_hit") and kill.result().items_lost == [_stack("con_voltpryl")], "a Voltpryl that kills wins the fight before the enemy answers")
	# It is not an Attack or a Special: Betestrollet's counter and Nvidja's Studs leave it alone.
	var bait := _rules("troll_bait", 1, {"inventory": [_stack("con_voltpryl")]})
	bait.forced["volt"] = false
	bait.e_actions = 2  # the next action is the "!"
	events = _round(bait, "item", 0)
	_expect(not _has_key(events, "battle_trick_bait_counter"), "Betestrollet's counter is for a plain Attack, not for a Voltpryl")
	var nv := _rules("fan_nvidja", 1, {"inventory": [_stack("con_voltpryl")]})
	nv.forced["volt"] = false
	nv.reflect = 2
	events = _round(nv, "item", 0)
	_expect(_has_key(events, "item_con_voltpryl_hit") and nv.e_hp < nv.e_max_hp, "Nvidja's Studs bounces a Special, not a Voltpryl")

	# The dice: VOLT_BACKFIRE_CHANCE of a thousand uses backfires, and no drop is ever a Voltpryl.
	var blown := 0
	var uses := 1000
	for n in uses:
		var d := _rules("fan_intal", 1, {"inventory": [_stack("con_voltpryl")]})
		d.forced = {"hit": false, "crit": false, "var": 1.0}
		d.rng.seed = n * 31 + 7
		_round(d, "item", 0)
		blown += 1 if d.hp < 30 else 0
	_expect(absf(float(blown) / float(uses) - _game.const_float("VOLT_BACKFIRE_CHANCE")) < 0.05, "it backfires about VOLT_BACKFIRE_CHANCE of the time (%d of %d)" % [blown, uses])
	var dropped := {}
	for n in 400:
		var w := _rules("troll_bait")
		w.forced["drop"] = true
		w.e_hp = 1
		w.rng.seed = n
		_round(w, "attack")
		dropped[String(w.drop.get("item_id", ""))] = true
	_expect(not dropped.has("con_voltpryl") and dropped.size() >= 5, "a won battle never drops it, only what a retailer or a pickup has (%s)" % str(dropped.keys()))
	# Skalpbotten can take it, like any consumable.
	var thief := _rules("bot_scalper", 1, {"inventory": [_stack("con_voltpryl")]})
	thief.e_hp = 99
	for r in _game.const_int("TRICK_SCALPER_STEAL_ROUND"):
		_round(thief, "attack")
	_expect(thief.stolen_item.get("item_id", "") == "con_voltpryl" or thief.outcome == "win", "Skalpbotten may snatch it like any other consumable")
	_expect(Loc.has("item_con_voltpryl_hit") and Loc.has("item_con_voltpryl_boom") and Loc.has("item_con_voltpryl_boom_safe") and Loc.has("item_con_voltpryl_name") and Loc.has("item_con_voltpryl_desc"), "the item's name, card text and battle lines exist")
	_expect(Loc.text("item_con_voltpryl_desc").length() <= 56, "its help fits the four lines of the battle's item box (%d characters)" % Loc.text("item_con_voltpryl_desc").length())
	_done("volt")


func _check_tricks() -> void:
	var before := 0
	# Betestrollet: every 3rd action is "!". A plain Attack is countered at x1.5, a Defend staggers it, another action is free.
	var b := _rules("troll_bait")
	b.e_hp = 99
	_round(b, "attack")
	_round(b, "attack")
	_expect(b.intent().special and b.intent().key == "battle_trick_bait_intent", "Betestrollet shows the \"!\" before its 3rd action")
	var hp_before: int = b.hp
	var events := _round(b, "attack")
	_expect(b.hp == hp_before - _dmg(5, 1.5, 2), "a plain Attack on the bait is countered at x1.5 (hp %d from %d)" % [b.hp, hp_before])
	var bd := _rules("troll_bait")
	bd.e_hp = 99
	_round(bd, "attack")
	_round(bd, "attack")
	events = _round(bd, "defend")
	_expect(bd.staggered and _has_key(events, "battle_trick_bait_stagger"), "a Defend on the bait staggers the troll")
	events = _round(bd, "attack")
	_expect(events[0].dmg == _dmg(8, 1.5, 1) and not bd.staggered, "the Attack after a stagger deals x1.5")
	var bs := _rules("troll_bait")
	bs.e_hp = 99
	_round(bs, "attack")
	_round(bs, "attack")
	hp_before = bs.hp
	bs.focus = 3
	_round(bs, "special")
	_expect(bs.hp == hp_before, "a Special on the bait leaves the bait hanging")

	# Besserwissern blocks the action used last round; a blocked action is refused and takes no turn.
	var p := _rules("troll_pedant")
	_round(p, "attack")
	var intent: Dictionary = p.begin_round()
	_expect(p.blocked == "attack" and intent.key == "battle_trick_pedant_block", "Besserwissern blocks the Attack used last round")
	events = p.play_round("attack")
	_expect(events.size() == 1 and events[0].fx == "refused" and p.round_no == 2, "the blocked action is refused and takes no turn")
	_round(p, "defend")
	_expect(p.begin_round().key == "battle_trick_pedant_block" and p.blocked == "defend", "the block follows the last action")

	# Gnällspiken: Gnäll every 3rd action is Tilt (no damage); an undefended hit steals a Like; a Defend keeps it.
	var w := _rules("troll_whiner")
	w.e_hp = 99
	_round(w, "attack")
	_expect(w.stolen_likes == 1, "an undefended hit takes 1 Like")
	var wd := _rules("troll_whiner")
	_round(wd, "defend")
	_expect(wd.stolen_likes == 0, "a Defend keeps the Like")
	_round(w, "attack")
	events = _round(w, "attack")
	_expect(w.tilt == _game.const_int("TILT_ROUNDS"), "Gnäll puts the player on Tilt (%d)" % w.tilt)
	var tilt_acc: float = _game.const_float("B_ACC_ATTACK") - _game.const_float("TILT_ACC_PENALTY")
	_expect(is_equal_approx(tilt_acc, 0.65), "Tilt cuts the hit chance by 30 points")
	var wn := _rules("troll_whiner", 1, {"likes": 5})
	wn.e_hp = 99
	_round(wn, "attack")
	_expect(wn.stolen_likes == 1, "the Gnällspik took a Like")
	wn.e_hp = 1
	events = _round(wn, "attack")
	_expect(wn.outcome == "win" and wn.result().likes_delta == 0 and wn.stolen_likes == 0 and _has_key(events, "battle_trick_scalper_recover_likes"), "the Likes a Gnällspik took are back after a win")
	var wl := _rules("troll_whiner", 1, {"hp": 1, "likes": 5})
	_round(wl, "attack")
	_expect(wl.outcome == "lose" and wl.result().likes_delta == -wl.stolen_likes and wl.stolen_likes <= 1, "after a defeat the stolen Likes stay gone")
	var wf := _rules("troll_whiner", 1, {"likes": 5})
	_round(wf, "attack")
	wf.forced["flee"] = true
	_round(wf, "flee")
	_expect(wf.result().likes_delta == 0, "after a flee the Likes come back")

	# Spambotten: a copy a round, three at most, the third gives Lagg; the Special wipes them.
	var sp := _rules("bot_spam")
	_round(sp, "defend")
	_expect(sp.copies == 1, "Spambotten adds a copy")
	_round(sp, "defend")
	_round(sp, "defend")
	_expect(sp.copies == 3 and sp.lagg == _game.const_int("LAGG_ROUNDS") - 1, "three copies and Lagg, one action of it already used (%d, %d)" % [sp.copies, sp.lagg])
	_round(sp, "defend")
	_expect(sp.copies == 3, "never more than three copies")
	sp.focus = 3
	sp.e_hp = 99
	sp.e_max_hp = 99
	events = _round(sp, "special")
	_expect(_fxs(events).has("player_special") and _has_key(events, "battle_log_special_clear") and sp.copies == 0, "the Special wipes the copies (%d)" % sp.copies)
	var sf := _rules("bot_spam", 1, {"inventory": [_stack("con_spamfilter")]})
	sf.copies = 2
	_round(sf, "item", 0)
	_expect(sf.copies == 0, "the Spamfilter wipes the copies too (%d)" % sf.copies)
	var hits := _rules("bot_spam")
	hits.copies = 2
	events = _round(hits, "defend")
	_expect(events[0].fx == "enemy_hit" and events[0].dmg == _dmg(4, 0.5, 2) + 2 * _dmg(3, 0.5, 2), "Spambotten hits with itself and each copy in one line (%s)" % str(events[0].dmg))

	# Skalpbotten: lines up until round TRICK_SCALPER_STEAL_ROUND, snatches an item (or Likes) then and leaves; a win gives it back.
	var steal: int = _game.const_int("TRICK_SCALPER_STEAL_ROUND")
	var sc := _rules("bot_scalper", 1, {"inventory": [_stack("con_pizza")]})
	sc.e_hp = 99
	for r in steal - 1:
		_expect(sc.intent().key == "battle_trick_scalper_aim" and not sc.intent().special, "round %d: Skalpbotten lines up" % (r + 1))
		_round(sc, "defend")
	_expect(sc.intent().special, "round %d shows the \"!\"" % steal)
	events = _round(sc, "defend")
	_expect(not sc.stolen_item.is_empty() and sc.outcome == "timeout" and sc.escaped, "round %d: it takes the pizza and leaves" % steal)
	var gone: Dictionary = sc.result()
	_expect(gone.outcome == "timeout" and gone.items_lost == [_stack("con_pizza")] and gone.tier == "", "the result reports the stolen pizza as lost")
	var sl := _rules("bot_scalper", 1, {"likes": 100})
	sl.e_hp = 99
	for r in steal:
		_round(sl, "defend")
	_expect(sl.stolen_likes == 8 and sl.result().likes_delta == -8, "with no consumable it takes 8%% of the Likes (%d)" % sl.stolen_likes)
	var sw := _rules("bot_scalper", 1, {"inventory": [_stack("con_pizza")]})
	sw.e_hp = 99
	for r in steal - 1:
		_round(sw, "defend")
	sw.e_hp = 1
	events = _round(sw, "attack")
	_expect(sw.outcome == "win" and sw.result().items_lost.is_empty(), "beating it before it leaves keeps the item")

	# Intal: Klockfrekvens +15% damage a round up to 5 stacks; Defend resets.
	var it := _rules("fan_intal")
	for k in 3:
		_round(it, "attack")
	_expect(it.stacks == 3, "Intal-fanboy stacks Klockfrekvens (%d)" % it.stacks)
	_round(it, "defend")
	_expect(it.stacks == 1, "a Defend resets the stacks (the enemy then adds one)")
	var big := _rules("fan_intal")
	big.stacks = 4
	before = big.hp
	_round(big, "special")
	_expect(big.hp == before - _dmg(5, 1.0 + 0.15 * 4, 2) and big.stacks == 5, "four stacks hit at x1.6 (hp %d from %d)" % [big.hp, before])

	# A player who has fallen gets no further trick events.
	var fallen := _rules("fan_intal", 1, {"hp": 1})
	events = _round(fallen, "attack")
	_expect(fallen.outcome == "lose" and not _has_key(events, "battle_trick_intal_stack"), "a fallen player gets no Klockfrekvens line after the last hit")

	# AMDÖ: an Item heals the fanboy by 20% of its HP.
	var am := _rules("fan_amdo", 1, {"hp": 10, "inventory": [_stack("con_kaffe")]})
	am.e_hp = 10
	events = _round(am, "item", 0)
	_expect(am.e_hp == 10 + 6 and _has_key(events, "battle_trick_amdo_heal"), "using an item heals the AMDÖ-fanboy by 20%% of 30 HP (%d)" % am.e_hp)

	# Nvidja: the 3rd action raises Exklusiv funktion; a Special inside the window comes back at the player.
	var nv := _rules("fan_nvidja")
	_round(nv, "attack")
	_round(nv, "attack")
	_expect(nv.intent().special, "Nvidja-fanboy shows the \"!\" before its 3rd action")
	nv.focus = 6
	events = _round(nv, "attack")
	_expect(nv.reflect == 2, "its 3rd action raises the reflect")
	before = nv.hp
	var hurt: int = nv.e_hp
	events = _round(nv, "special")
	_expect(events[0].fx == "player_hit_back" and nv.hp < before and nv.e_hp == hurt, "a Special in the window is reflected and the enemy stays as it was")
	_expect(nv.reflect == 1, "the reflect counts the player's actions")

	# The faction triangle: the Chip slot's camp against the fanboy's camp, both ways.
	var adv := _rules("fan_amdo", 1, {"equipment": {"chip": "chip_intal"}})
	_expect(adv._faction() == 1.25 and _has_key(adv.intro_events(), "battle_faction_adv"), "Intal against AMDÖ is an advantage and the intro says so")
	_expect(_round(adv, "attack")[0].dmg == _dmg(8, 1.25, 3), "the advantage deals x1.25")
	var dis := _rules("fan_intal", 1, {"equipment": {"chip": "chip_amdo"}})
	_expect(dis._faction() == 0.8 and _has_key(dis.intro_events(), "battle_faction_dis"), "AMDÖ against Intal is a disadvantage")
	var even := _rules("fan_intal", 1, {"equipment": {"chip": "chip_intal"}})
	_expect(even._faction() == 1.0 and not _has_key(even.intro_events(), "battle_faction_adv"), "the same camp is neutral")
	var no_chip := _rules("fan_intal")
	_expect(no_chip._faction() == 1.0, "no chip, no camp")
	_done("tricks")


func _check_end() -> void:
	# The turn limit: after B_TURN_LIMIT rounds the enemy logs off, no tier, no penalty.
	var t := _rules("bot_spam", 1, {"flags": {_profile.FLAG_INVINCIBLE: true}})
	t.e_hp = 999
	t.e_max_hp = 999
	var rounds := 0
	while t.outcome.is_empty() and rounds < 40:
		_round(t, "defend")
		rounds += 1
	var out: Dictionary = t.result()
	_expect(out.outcome == "timeout" and rounds == _game.const_int("B_TURN_LIMIT") and out.tier == "", "the battle times out after %d rounds (%d)" % [_game.const_int("B_TURN_LIMIT"), rounds])
	# The drop: decided by the dice (DROP_CHANCE), never into a full bag.
	var d := _rules("troll_bait")
	d.forced["drop"] = false
	d.e_hp = 1
	_round(d, "attack")
	_expect(d.result().items_gained.is_empty() and d.result().drop.is_empty(), "an unlucky roll drops nothing")
	var lucky := _rules("troll_bait")
	lucky.forced["drop"] = true
	lucky.e_hp = 1
	_round(lucky, "attack")
	var got: Dictionary = lucky.result()
	_expect(got.items_gained.size() == 1 and got.items_gained[0].qty == 1 and got.drop.has("item_id"), "a forced drop is reported as one item gained")
	var packed: Array = []
	for n in _game.const_int("INV_SLOTS"):
		packed.append(_stack("key_%d" % n, "bra_produkt", 1))
	var full := _rules("troll_bait", 1, {"inventory": packed})
	full.forced["drop"] = true
	full.e_hp = 1
	_round(full, "attack")
	_expect(full.drop_full and full.result().items_gained.is_empty(), "a full bag takes no drop, and the result says so")
	_done("end")


# ---- part 3: balance sanity ----

## Attack, Defend under 45% HP or on the bait's "!", Special with the FOCUS to spare.
func _policy(r: Object, careful: bool) -> Array:
	if not careful:
		return ["attack", -1] if r.check("attack") == "" else ["defend", -1]
	var share := float(r.hp) / float(r.max_hp)
	if r.enemy_id == "troll_bait" and r.intent().special and r.check("defend") == "":
		return ["defend", -1]
	if share < 0.45 and r.check("defend") == "":
		return ["defend", -1]
	if r.enemy_id != "fan_nvidja" and r.focus >= 3 and r.check("special") == "":
		return ["special", -1]
	return ["attack", -1] if r.check("attack") == "" else ["defend", -1]


func _check_balance() -> void:
	# GDD-systems section 9: the player's HP / ATK / DEF on entry to an area and the enemy levels met there.
	var areas := {"S": [30, 8, 2, [1, 2]], "D": [40, 12, 3, [3, 4]], "K": [60, 17, 5, [7, 8]]}
	var fights := 150
	for key: String in areas:
		var area: Array = areas[key]
		for careful in [false, true]:
			var wins := 0
			var total := 0
			var lost := 0.0
			var longest := 0
			var stuck := 0
			for enemy in ENEMIES:
				if enemy == "bot_scalper":  # it leaves in round 2 by design, so it is not a win-rate enemy
					continue
				for level: int in area[3]:
					for n in fights:
						var r := _rules(enemy, level, {"hp": area[0], "max_hp": area[0], "atk": area[1], "def": area[2]})
						r.forced = {}
						r.rng.seed = n * 7919 + level
						var spent := 0
						while r.outcome.is_empty() and spent < 60:
							r.begin_round()
							var pick := _policy(r, careful)
							r.play_round(pick[0], pick[1])
							spent += 1
						total += 1
						wins += 1 if r.outcome == "win" else 0
						lost += float(area[0] - r.hp) / float(area[0])
						longest = maxi(longest, r.round_no)
						if not ["win", "lose", "timeout"].has(r.outcome):
							stuck += 1
			var rate := float(wins) / float(total)
			var share := lost / float(total)
			var label := "%s %s" % [key, "careful" if careful else "attack-only"]
			print("[S5] balance ", label, ": wins ", snappedf(rate * 100.0, 0.1), "%, HP lost ", snappedf(share * 100.0, 0.1), "%, longest ", longest, " rounds")
			_expect(stuck == 0 and longest <= _game.const_int("B_TURN_LIMIT"), "%s: every fight ends in win, lose or timeout within the turn limit (%d stuck, longest %d)" % [label, stuck, longest])
			_expect(rate >= (0.9 if not careful else 0.6), "%s wins the fights it should (%.2f)" % [label, rate])
			_expect(share >= 0.05 and share <= 0.7, "%s loses a sane share of HP per fight (%.2f)" % [label, share])
	_done("balance")


# ---- part 4: the scene ----

## One tap: the action is down for a frame, then released.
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


## Presses btn_a on every page that waits until the battle is in `state` (the text waits for the player now). Stops before
## the press that would pick a menu row.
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


## Starts a debug encounter on the battle mode and returns the Battle node (null when it never came up).
func _start(plan: Dictionary) -> Node:
	var full := {"kind": "wild", "zone_id": "FIELD_A", "mode": "battle", "level": 1, "fast": true}
	full.merge(plan, true)
	_em.start(full)
	var host := _main.get_node("ModeHost")
	if not await _until(func() -> bool: return host.get_child_count() == 2, 4.0):
		return null
	return host.get_child(1)


var _before := 0
var _layout_checked := false


## The 64x64 layout (S5, art redo): where the feet stand against the plates and the name tab, and the oval under them.
func _check_layout(b: Node) -> void:
	_expect(b._player_size == b.SPRITE and b._enemy_size == b.SPRITE or b._player_size == 32 and b._enemy_size == 32, "both strips are 64x64 (or both the old 32x32): %d, %d" % [b._player_size, b._enemy_size])
	var tab_top: float = b.MESSAGE_BOX.position.y - 14.0  # the speaker tab (`_build_message`)
	_expect(b._player_home.y + b._player_size <= tab_top - 1.0, "the mascot's feet stand over the message box's name tab (%.0f vs %.0f)" % [b._player_home.y + b._player_size, tab_top])
	_expect(b._enemy_home.y + b._enemy_size <= b.PLAYER_PLATE.position.y - 4.0, "the enemy's feet and the oval under them clear the mascot's plate (%.0f vs %.0f)" % [b._enemy_home.y + b._enemy_size, b.PLAYER_PLATE.position.y])
	_expect(b.PLAYER_POS.y + (b.SPRITE - 51) >= b.ENEMY_PLATE.end.y, "a mascot 51 rows tall clears the enemy's plate with his head (%.0f vs %.0f)" % [b.PLAYER_POS.y + (b.SPRITE - 51), b.ENEMY_PLATE.end.y])
	_expect(b._home(b.PLAYER_POS, 32).y + 32 == b.PLAYER_POS.y + b.SPRITE and b._home(b.PLAYER_POS, 32).x == b.PLAYER_POS.x + 16, "an old 32x32 strip keeps its feet and the middle of the cell")
	var ovals := 0
	for child in b._scene.get_children():  # the picture of the fight sits in the node the screen shake moves
		if child is GroundShadow:
			ovals += 1
	_expect(ovals == 2, "an oval is drawn under each of the two sprites (%d)" % ovals)
	# The oval is one cached texture (about 250 one-pixel rects cost the web build 18 ms a frame); its pixels are those of the old rect loop.
	var half: Vector2i = b.SHADOW_HALF
	var oval: Image = GroundShadow.oval(half).get_image()
	var inked := 0
	for y in oval.get_height():
		for x in oval.get_width():
			inked += 1 if oval.get_pixel(x, y).a > 0.0 else 0
	_expect(oval.get_size() == half * 2 + Vector2i.ONE and inked == 255, "the oval texture is %s with 255 inked pixels (%s, %d)" % [half * 2 + Vector2i.ONE, oval.get_size(), inked])
	_expect(oval.get_pixel(half.x, half.y).a > 0.0 and oval.get_pixel(0, 0).a == 0.0 and oval.get_pixel(half.x - 24, half.y).a > 0.0, "the oval is solid in the middle and clear in the corner")
	_expect(GroundShadow.oval(half) == GroundShadow.oval(half), "the oval texture is cached per size")
	_expect(b._enemy_center() == b._enemy_home + Vector2(b._enemy_size, b._enemy_size) / 2.0 and b.cheat_spot() == b._player_center(), "the effects aim at the middle of the cells")
	_done("layout")


func _run(plan: Dictionary, pick: Callable) -> Array:
	_before = _resolved.size()
	var battle := await _start(plan)
	_expect(battle != null and battle.name == "Battle", "the mode scene is battle.tscn (%s)" % str(battle.name if battle != null else null))
	if battle == null:
		return []
	_expect(battle is Control and battle.has_method("begin") and battle.has_signal("finished"), "the scene root has begin() and finished")
	if not _layout_checked:
		_layout_checked = true
		_check_layout(battle)
	var ctx: Dictionary = battle._ctx
	for key in ["hp", "max_hp", "likes", "points", "rank", "inventory", "equipment", "flags", "kind", "zone_id", "room", "area", "mode", "enemy_id", "level", "repeat_mult"]:
		_expect(ctx.has(key), "the battle context has %s" % key)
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


func _check_scene() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await process_frame
	_em.resolved.connect(func(plan: Dictionary, result: Dictionary, rewards: Dictionary) -> void: _resolved.append([plan, result, rewards]))
	var ow := _main.get_node("ModeHost").get_child(0)
	var likes_before: int = _profile.likes
	var points_before: int = _profile.points

	# A win: attack until it is over. The manager pays the table reward, the Session applies it, the mode never touches Profile.
	var won := await _run({"enemy_id": "troll_bait", "seed": 7}, func(_b: Node) -> String: return "attack")
	if not won.is_empty():
		_expect(won[1].outcome == "win" and TIERS.has(won[1].tier), "a Betestrollet is won with a tier (%s)" % str(won[1]))
		_expect(won[1].likes_delta == 0 and won[1].points_delta == 0, "the mode reports no Likes or Points of its own")
		_expect(won[2].likes > 0 and won[2].points > 0, "the manager pays the table reward (%s)" % str(won[2]))
		_expect(_profile.likes == likes_before + won[2].likes and _profile.points == points_before + won[2].points, "Profile took exactly the rewards (%d, %d)" % [_profile.likes, _profile.points])
		_expect(_profile.hp == won[1].hp, "Profile holds the HP the battle ended with (%d, %d)" % [_profile.hp, won[1].hp])
		_expect(_main.get_node("ModeHost").get_child_count() == 1 and ow.visible and not ow.locked, "the mode is gone and the overworld is back")
		_expect(not root.get_node("Dialogue").active, "the battle left no dialogue box open")
		_done("win")

	# A defeat: HP 1 against a level 9 Intal-fanboy; the manager takes a quarter of the Likes.
	_profile.add_likes(80)
	likes_before = _profile.likes
	var lost := await _run({"enemy_id": "fan_intal", "level": 9, "seed": 3, "hp": 1}, func(_b: Node) -> String: return "attack")
	if not lost.is_empty():
		_expect(lost[1].outcome == "lose" and lost[1].hp == 0 and lost[1].tier == "", "the battle is lost at 0 HP (%s)" % str(lost[1]))
		_expect(lost[2].respawn and lost[2].likes == -mini(floori(likes_before * 0.25), 60), "the manager charges the defeat cost (%d of %d)" % [lost[2].likes, likes_before])
		_done("defeat")

	# A flee: the hold is a roll, so keep trying until it works. No reward, no penalty.
	var points_now: int = _profile.points
	var fled := await _run({"enemy_id": "troll_pedant", "seed": 5}, func(b: Node) -> String:
		b.rules.forced["flee"] = true
		return "flee")
	if not fled.is_empty():
		_expect(fled[1].outcome == "flee" and fled[2].likes == 0 and fled[2].points == 0 and _profile.points == points_now, "a flee pays nothing (%s)" % str(fled[1]))
		_done("flee")

	# A timeout: the cheat flag makes the player unhittable, Defend never ends the fight.
	var flags := {_profile.FLAG_INVINCIBLE: true}
	var timed := await _run({"enemy_id": "bot_spam", "seed": 2, "flags": flags}, func(_b: Node) -> String: return "defend")
	if not timed.is_empty():
		_expect(timed[1].outcome == "timeout" and timed[2].likes == 0 and timed[1].rounds == _game.const_int("B_TURN_LIMIT"), "twelve rounds of Defend end in a timeout (%s)" % str(timed[1]))
		_done("timeout")

	# Items travel through the context and come back as items_lost.
	var bag := [_stack("con_kaffe", "bra_produkt", 2)]
	var used := await _run({"enemy_id": "troll_whiner", "level": 3, "seed": 11, "inventory": bag, "hp": 6, "max_hp": 30}, func(b: Node) -> String: return "item" if not b.rules.usable_items().is_empty() and b.rules.hp < 12 else "attack")
	if not used.is_empty():
		_expect(used[1].items_lost.size() >= 1 and used[1].items_lost[0].item_id == "con_kaffe", "a used coffee is reported as lost (%s)" % str(used[1].items_lost))
		_done("items")

	await _check_input()
	await _check_badges()
	await _check_boss_untouched()
	await _check_names()


## The keys: btn_down moves the cursor, btn_a on Argumentera attacks, holding btn_b flees, the item list opens and backs out.
func _check_input() -> void:
	_before = _resolved.size()
	var plan := {"kind": "wild", "zone_id": "FIELD_A", "mode": "battle", "enemy_id": "troll_pedant", "level": 1, "seed": 9, "fast": false,
		"inventory": [_stack("con_kaffe")]}
	_em.start(plan)
	var host := _main.get_node("ModeHost")
	await _until(func() -> bool: return host.get_child_count() == 2, 4.0)
	var b: Node = host.get_child(1) if host.get_child_count() == 2 else null
	_expect(b != null, "the typed battle comes up")
	if b == null:
		return
	# clip_text cuts whatever is below the label: the last of four lines needs 2 px more than four line pitches for its descenders and shadow, or g reads as q.
	var pitch: float = b._message.get_line_height() + b._message.get_theme_constant("line_spacing")
	_expect(b._message.size.y >= b.PAGE_LINES * pitch + 2.0, "the message label is tall enough for the descenders of a fourth line (%.0f px for %d lines of %.0f)" % [b._message.size.y, b.PAGE_LINES, pitch])
	# Nothing goes by on a timer: the opening line types out and stays until btn_a closes it.
	_expect(await _until(func() -> bool: return b._waiting, 5.0), "the opening line types out and waits for btn_a")
	var opening: String = b._message.text
	_expect(b._message.visible_characters == -1 or b._message.visible_characters >= opening.length(), "all of the line shows")
	var moved := await _until(func() -> bool: return b.state != 0 or not b._waiting or b._message.text != opening, 5.0)
	_expect(not moved, "a typed page stays up for 5 s without a press")
	await _tap(&"btn_a")
	_expect(await _until(func() -> bool: return b.state == 1, 5.0), "btn_a closes the opening line and the menu opens")
	_expect(b.cursor == 0 and b._menu_box.visible, "the menu starts on Argumentera")
	await _tap(&"btn_down")
	_expect(b.cursor == 1, "btn_down moves the cursor")
	await _tap(&"btn_up")
	await _tap(&"btn_up")
	_expect(b.cursor == 4, "btn_up wraps to the last row")
	await _tap(&"btn_down")
	await _tap(&"btn_down")
	await _tap(&"btn_down")
	_expect(b.cursor == 2, "three more presses reach Källhänvisning")
	await _tap(&"btn_down")
	await _tap(&"btn_a")
	_expect(b.state == 2 and b._items.size() == 1, "A on Prylar opens the item list")
	await _tap(&"btn_b")
	_expect(b.state == 1, "B backs out of the item list")
	b.cursor = 0
	b._refresh_menu()
	await _tap(&"btn_a")
	_expect(b.state == 3, "A on Argumentera starts the round")
	# The first press shows the rest of a page that still types; the second closes it.
	_expect(await _until(func() -> bool: return b._typing and not b._waiting, 2.0), "the round's first line starts to type")
	var first_page: String = b._message.text
	await _tap(&"btn_a")
	_expect(b._waiting and b._message.visible_characters == -1 and b._message.text == first_page, "the first press shows the rest of the page and keeps it up")
	await _tap(&"btn_a")
	_expect(b._message.text != first_page or b.state != 3, "the second press moves on")
	_expect(await _read_until(b, 1, 30.0), "pressing btn_a through the round's lines opens the menu again")
	_expect(b.rules.round_no == 2 and b.rules.e_hp < b.rules.e_max_hp, "the Attack landed")
	# Fleeing is a hold of btn_b for B_FLEE_HOLD_SEC; Besserwissern blocks Argumentera now, so the row says so.
	_expect(b.rules.blocked == "attack" and b._menu_rows[0].text == Loc.text("battle_status_blocked"), "Besserwissern's block shows on the menu row (%s)" % b._menu_rows[0].text)
	b.rules.forced["flee"] = true
	Input.action_press(&"btn_b")
	var start := _clock.seconds
	var fled := await _until(func() -> bool: return b.state != 1, 3.0)
	Input.action_release(&"btn_b")
	var held := _clock.seconds - start
	_expect(fled and held >= _game.const_float("B_FLEE_HOLD_SEC") - 0.1 and held <= _game.const_float("B_FLEE_HOLD_SEC") + 0.4, "holding btn_b for a second flees (%.2f s)" % held)
	_expect(await _read_until(b, 4, 30.0), "the result screen opens after the flee line")
	await _tap(&"btn_a")
	_expect(await _until(func() -> bool: return _resolved.size() > _before, 5.0), "A closes the result screen and the flee resolves")
	await _until(func() -> bool: return not _em.running, 5.0)
	_expect(_resolved.size() > _before and _resolved[_before][1].outcome == "flee", "the hold ends in a flee")
	_done("input")


## The enemy's status badge: it shows what the enemy has up, and a beaten enemy keeps none of it on the result screen.
func _check_badges() -> void:
	_before = _resolved.size()
	_em.start({"kind": "wild", "zone_id": "FIELD_A", "mode": "battle", "enemy_id": "fan_nvidja", "level": 1, "seed": 4, "fast": false, "inventory": []})
	var host := _main.get_node("ModeHost")
	await _until(func() -> bool: return host.get_child_count() == 2, 4.0)
	var b: Node = host.get_child(1) if host.get_child_count() == 2 else null
	_expect(b != null, "the Nvidja battle comes up")
	if b == null:
		return
	_expect(await _read_until(b, 1, 30.0), "the opening line closes and the menu opens")
	b.rules.forced["hit"] = true
	b.rules.forced["crit"] = false
	b.rules.reflect = 2
	b._apply_view(b.rules.view(), false)
	_expect(b._enemy_status.text == Loc.text("battle_status_reflect"), "a reflecting Nvidja-fanboy shows its badge (%s)" % b._enemy_status.text)
	_check_status_icons(b)
	b.rules.e_hp = 1
	b.choose("attack")
	_expect(await _read_until(b, 4, 30.0), "the last blow opens the result screen")
	_expect(b.rules.outcome == "win" and b.rules.reflect > 0, "the fight is won with the reflect still up (%s, %d)" % [b.rules.outcome, b.rules.reflect])
	_expect(b._enemy_status.text.is_empty(), "the beaten enemy shows no badge on the result screen (%s)" % b._enemy_status.text)
	await _tap(&"btn_a")
	_expect(await _until(func() -> bool: return _resolved.size() > _before, 5.0), "A closes the result screen and the win resolves")
	await _until(func() -> bool: return not _em.running, 5.0)
	_done("badges")


## The status icons on the plates (8x8, P-06 run 12): the enemy's line gets its icon before the text, the mascot's Tilt and
## Lagg are two icons in a row, and a status without an icon drawn falls back to words.
func _check_status_icons(b: Node) -> void:
	var art: GDScript = load("res://scripts/modes/battle_art.gd")  # a class that reads the disk: load it at run time
	for id in ["tilt", "lagg", "overclocked", "reflect", "blocked"]:
		var icon: Texture2D = art.status_icon(id)
		_expect(icon != null and icon.get_size() == Vector2(8, 8), "the status icon '%s' is drawn, 8x8" % id)
	_expect(art.status_icon("nothing") == null, "an id without an icon gives null")
	var home_x: float = b.ENEMY_STATUS_AT.x
	_expect(b._enemy_status_icon.visible and b._enemy_status_icon.texture == art.status_icon("reflect"), "Studs shows the reflect icon")
	_expect(b._enemy_status.position.x == home_x + 10.0 and b._enemy_status_icon.position.x == home_x, "the text moves right of the icon (%.0f, %.0f)" % [b._enemy_status.position.x, b._enemy_status_icon.position.x])
	var view: Dictionary = b.rules.view()
	view.reflect = 0
	view.stacks = 2
	b._apply_view(view, false)
	_expect(b._enemy_status_icon.texture == art.status_icon("overclocked") and b._enemy_status.text.begins_with(Loc.text("battle_status_klock")), "Intal's stacks show the overclocked icon with their count (%s)" % b._enemy_status.text)
	view.stacks = 0
	view.blocked = "heal"
	b._apply_view(view, false)
	_expect(b._enemy_status_icon.texture == art.status_icon("blocked"), "Besserwissern's block shows the blocked icon")
	view.blocked = ""
	view.copies = 2
	b._apply_view(view, false)
	_expect(not b._enemy_status_icon.visible and b._enemy_status.position.x == home_x and not b._enemy_status.text.is_empty(), "Spambotten's copies are text alone, on the line's own start")
	view.copies = 0
	b._apply_view(view, false)
	_expect(not b._enemy_status_icon.visible and b._enemy_status.text.is_empty(), "no trick up, no icon and no text")
	var shown := func() -> int:
		var n := 0
		for icon in b._player_status_icons:
			n += 1 if icon.visible else 0
		return n
	view.tilt = 2
	view.lagg = 3
	b._apply_view(view, false)
	_expect(shown.call() == 2 and b._player_status.text.is_empty(), "Tilt and Lagg show as two icons and no words (%d, '%s')" % [shown.call(), b._player_status.text])
	_expect(b._player_status_icons[0].texture == art.status_icon("tilt") and b._player_status_icons[1].texture == art.status_icon("lagg"), "the icons are Tilt's, then Lagg's")
	_expect(b._player_status_icons[1].position.x + 8.0 <= b.PLAYER_PLATE.size.x - 8.0, "both icons fit inside the mascot's plate")
	view.tilt = 0
	b._apply_view(view, false)
	_expect(shown.call() == 1 and b._player_status_icons[0].texture == art.status_icon("lagg"), "Lagg alone is the first icon of the row")
	view.lagg = 0
	b._apply_view(view, false)
	_expect(shown.call() == 0 and b._player_status.text.is_empty(), "no status, no icon")
	var ids: Array[String] = ["tilt", "klock"]  # `klock` has a word and no icon
	b._show_player_statuses(ids)
	_expect(shown.call() == 0 and b._player_status.text == "%s %s" % [Loc.text("battle_status_tilt"), Loc.text("battle_status_klock")], "one status without an icon makes the whole row words (%s)" % b._player_status.text)
	_done("status_icons")


## A boss row runs the battle mode once its boss is built (V12) and its side-scroll stage until then.
func _check_boss_untouched() -> void:
	var rows_ok: bool = not _em.rows_for("FIELD_A").is_empty() and _em.rows_for("FIELD_A")[0].mode == "battle"
	for id in ["B1", "B2", "B3", "B4"]:
		var row: Dictionary = _em.rows_for(id)[0]
		rows_ok = rows_ok and row.mode == ("battle" if String(row.enemy_id).begins_with("boss_") else "stage")
	_expect(rows_ok, "a boss row runs the battle when it names a boss_ enemy and its stage otherwise, wild rows run battle")


## Every foe's name fits its plate and its name tab, and neither runs into the mascot's plate or the enemy's cell. GrillForce Ugn 9000 is
## 19 characters and the plate holds 16, so the plate grows to the name and the tab moves left (the V12 walk found the name over the edge).
func _check_names() -> void:
	var foes: Array[String] = ["troll_bait", "troll_pedant", "troll_whiner", "bot_spam", "bot_scalper", "fan_intal", "fan_amdo", "fan_nvidja", "boss_beige", "boss_gpu", "boss_psu", "boss_troll"]
	var host := _main.get_node("ModeHost")
	var widest := 0.0
	for id in foes:
		var plan := {"kind": "wild", "zone_id": "FIELD_A", "enemy_id": id, "mode": "battle", "level": 1, "seed": 1, "fast": true}
		if id.begins_with("boss_"):
			plan = {"kind": "boss", "stage_id": "B%d" % (foes.find(id) - 7), "area": "SDGKO"[foes.find(id) - 7], "fast": true}
		_em.start(plan)
		if not await _until(func() -> bool: return host.get_child_count() == 2, 4.0):
			_expect(false, "%s: the battle comes up" % id)
			continue
		var b: Node = host.get_child(1)
		var plate: Control = b._enemy_name.get_parent()
		var name_width: float = b._enemy_name.get_minimum_size().x
		widest = maxf(widest, name_width)
		_expect(b._enemy_name.position.x + name_width <= plate.size.x - 8.0, "%s: the name (%.0f px) fits its plate (%.0f px wide) with the 8 px margin" % [id, name_width, plate.size.x])
		_expect(plate.position.x + plate.size.x <= b.ENEMY_POS.x, "%s: the plate ends at x %.0f, before the enemy's cell at %.0f" % [id, plate.position.x + plate.size.x, b.ENEMY_POS.x])
		_expect(plate.size.x >= b.ENEMY_PLATE.size.x, "%s: the plate is never narrower than the standard one" % id)
		b._fit_speaker(b.rules.enemy_name)
		var tab: Control = b._speaker_tab
		_expect(tab.position.x >= 0.0 and tab.position.x + tab.size.x <= b.PLAYER_PLATE.position.x - 2.0, "%s: the name tab (x %.0f to %.0f) clears the mascot's plate at %.0f" % [id, tab.position.x, tab.position.x + tab.size.x, b.PLAYER_PLATE.position.x])
		_before = _resolved.size()
		b.rules.e_hp = 1
		var rounds := 0
		while _resolved.size() == _before and rounds < 2000 and is_instance_valid(b):  # a miss costs a round, so keep attacking
			if b.state == 1:
				b.choose("attack")
			rounds += 1
			await process_frame
		_expect(_resolved.size() > _before, "%s: the fight ends" % id)
		await _until(func() -> bool: return not _em.running, 5.0)
	_expect(widest > 136.0, "the check saw a name longer than the plate's 16 characters (%.0f px)" % widest)
	_done("names")
