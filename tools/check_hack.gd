# res://tools/check_hack.gd
extends SceneTree
## Headless check of the hack act (1.4.0, twist E: docs/STORY.md section 5, docs/GDD-tech.md section 37). Run:
##   godot --headless --fixed-fps 60 --path . --script res://tools/check_hack.gd [-- data|fake|gate|band|world|flow]
## `data`: the tables, texts and sprites the act reads, and the world `tools/build_world.py` laid out for it. `fake`: the Falsk moderator's
## "Ange lösenord" with forced dice. `gate`: boss 5 Grindvakten's Behörighet, his CAPTCHA and his pages with forced dice. `band`: played
## fights of both with the fight policies. `world`: the real Main with the act begun by hand: who stands where, a guard's line and turn,
## his fight and its flag, S5's boarded door and its CAPTCHA. `flow`: the act the way the game plays it, from the ending's cliffhanger to
## the finale's statistics, with real key presses, and the two load paths (a 1.3 save owed the act, a save owed the finale).
## The fights of the world and flow parts run on a copy of data/encounters.csv whose FAKE and B5 rows are stub modes, so a check never
## waits on a battle; `fake`, `gate` and `band` play the real rules. Its own save file (user://check_hack*) and never the player's.
## Each part ends with a marker; prints "HACK CHECK PASS" (exit 0), or every failure (exit 1).

class Clock extends Node:
	var seconds := 0.0

	func _process(delta: float) -> void:
		seconds += delta


const PARTS: Array[String] = ["data", "fake", "gate", "band", "world", "flow"]
const SAVE_PATH := "user://check_hack.json"
const TABLE_PATH := "user://check_hack_encounters.csv"
const GUARDS: Array[String] = ["fake_s", "fake_m", "fake_f", "fake_d", "fake_g", "fake_k", "fake_o"]
const SPRITES: Array[String] = [
	"res://assets/characters/spr_npc_ov_fake_mod_idle.png", "res://assets/characters/spr_npc_ov_fake_mod_walk_d.png",
	"res://assets/characters/spr_npc_ov_fake_mod_walk_u.png", "res://assets/characters/spr_npc_ov_fake_mod_walk_l.png",
	"res://assets/characters/spr_npc_ov_fake_mod_walk_r.png", "res://assets/characters/spr_npc_grindskarm_idle.png",
	"res://assets/characters/spr_npc_ov_moderator_idle.png", "res://assets/foes/spr_enemy_mod_fake_idle.png",
	"res://assets/foes/spr_enemy_mod_fake_hurt.png", "res://assets/foes/spr_enemy_boss_gate_idle.png",
	"res://assets/foes/spr_enemy_boss_gate_telegraph.png", "res://assets/foes/spr_enemy_boss_gate_dazed.png",
	"res://assets/foes/spr_enemy_boss_gate_hurt.png",
]
## The player at boss 5: the one at boss 4 (check_boss.gd) a little further on, every Special taught.
const PLAYER5 := {"hp": 70, "max_hp": 70, "atk": 19, "def": 6, "rank": 5, "likes": 300,
	"inventory": [{"item_id": "con_kaffe", "grade": "bra_produkt", "qty": 2}],
	"flags": {"boss_1": true, "boss_2": true, "boss_3": true, "boss_4": true}}
## The same player with the three side quests' gear worn (1.3.0: Guldexemplaret, the VapoKyl and Nätagg Platina 1000), by what
## `tools/balance_sim.gd -- --gifts=all` adds at the end of the typical run: 6 HP, 4 ATK and 3 DEF.
const PLAYER5_GIFTS := {"hp": 76, "max_hp": 76, "atk": 23, "def": 9}
## With that gear the fight still has to be played (3 Nov: 100% won with 77% HP left, Attack-only 10%; Stortrollet goes from 47% to
## 55% HP left with the same gifts): [careful HP left at most, Attack-only win rate at most].
const GATE_GIFT_BAND: Array[float] = [0.85, 0.25]
## The player who meets a fake moderator: the same, at full HP.
const PLAYER_FAKE := {"hp": 70, "max_hp": 70, "atk": 19, "def": 6, "rank": 5, "likes": 300, "inventory": [],
	"flags": {"boss_1": true, "boss_2": true, "boss_3": true, "boss_4": true}}
## [careful win rate at least, careful HP left from, to, Attack-only win rate from, to], as check_boss.gd's BANDS.
const GATE_BAND: Array[float] = [0.90, 0.30, 0.60, 0.0, 0.10]
## The Falsk moderator at level 10: [careful win rate at least, careful HP left at least].
const FAKE_BAND: Array[float] = [0.98, 0.45]
const FIGHTS := 400
const WAIT := 8.0

var _failures: PackedStringArray = []
var _ran: Dictionary[String, bool] = {}
var _checks := 0
var _clock := Clock.new()
var _game: Node
var _profile: Node
var _save: Node
var _dialogue: Node
var _em: Node
var _audio: Node
var _rules_script: GDScript
var _policy: RefCounted
var _main: Node
var _ow: Node
var _hack: Node
var _ending: Node
var _session: Node
var _inventory: Node
var _resolved: Array = []


func _initialize() -> void:
	_clock.process_mode = Node.PROCESS_MODE_ALWAYS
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
	_audio.set("settings_path", "user://check_hack_audio.cfg")
	_rules_script = load("res://scripts/modes/battle_rules.gd")
	_policy = load("res://tools/fight_policy.gd").new()
	_policy.set("game", _game)
	_save.path = SAVE_PATH
	_cleanup()
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if PARTS.has(arg):
			only = arg
	var wanted: Array[String] = PARTS.duplicate()
	if not only.is_empty():
		wanted = [only]
	if wanted.has("data"):
		_check_data()
	if wanted.has("fake"):
		_check_fake()
	if wanted.has("gate"):
		_check_gate()
	if wanted.has("band"):
		_check_band()
	if wanted.has("world") or wanted.has("flow"):
		_stub_table()
		_em.resolved.connect(func(plan: Dictionary, result: Dictionary, rewards: Dictionary) -> void: _resolved.append([plan, result, rewards]))
	if wanted.has("world"):
		await _check_world()
	if wanted.has("flow"):
		await _check_flow()
	for part in wanted:
		_expect(_ran.has(part), "the part '%s' ran to its end" % part)
	_cleanup()
	if _failures.is_empty():
		print("HACK CHECK PASS (%d checks)" % _checks)
		quit(0)
	else:
		for f in _failures:
			printerr("HACK CHECK FAIL: ", f)
		quit(1)


func _expect(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(what)


# ---- part 1: data ----

func _check_data() -> void:
	var rooms: Dictionary = RoomData.load_all()
	var world: RoomData = rooms["MAP"]
	var guards: Dictionary = RoomData.load_guards()
	_expect(FileAccess.get_file_as_string("res://data/guards.csv.import").contains('importer="keep"'), "data/guards.csv has its keep stub")
	_expect(guards.keys() == GUARDS, "data/guards.csv lists the seven fake moderators, one by each road into a town (%s)" % str(guards.keys()))
	var on_map: Array[String] = []
	for object: Dictionary in world.objects.values():
		if object.kind == "guard":
			on_map.append(String(object.id))
			var tile: Vector2i = object.home
			_expect(world.glyph(tile) == "N" and object.sprite == "ov_fake_mod", "%s stands on an N tile of the map as a fake moderator" % object.id)
			_expect(world.region_at(tile) != "", "%s stands in a town (%s)" % [object.id, tile])
			var row: Dictionary = guards.get(String(object.id), {})
			_expect(int(row.get("sight", 0)) >= 2 and not (row.get("facings", []) as Array).is_empty(), "%s looks at least two tiles one way or more" % object.id)
			var road := false
			for way: Vector2i in row.get("facings", []):
				for i in range(1, int(row.get("sight", 0)) + 1):
					road = road or world.glyph(tile + way * i) == "R"
			_expect(road, "%s watches a road" % object.id)
	on_map.sort()
	var sorted := GUARDS.duplicate()
	sorted.sort()
	_expect(on_map == sorted, "every guard of guards.csv stands on the map, and no other (%s)" % str(on_map))
	# S5, the house the act opens.
	var house: Dictionary = world.houses.get("S5", {})
	_expect(house.get("class") == "H" and house.get("size") == "S", "S5 is a small house of class H (%s)" % str(house))
	var door: Dictionary = world.doors.get(house.get("door", RoomData.NO_TILE), {})
	_expect(door.get("gate") == "soon:hack_s5_open" and door.get("to") == "S5", "its front door leads into S5 behind the gate soon:hack_s5_open (%s)" % str(door))
	_expect(RoomData.door_art(house.get("door", Vector2i.ZERO), "house", Vector2i(world.cols, world.rows), "D", "soon:hack_s5_open") == "ov_door_boarded", "and is drawn boarded while it is shut")
	var s5: RoomData = rooms.get("S5")
	var link: Dictionary = {}
	for t: Vector2i in s5.doors:
		if s5.doors[t].kind == "boss":
			link = s5.doors[t]
	_expect(link.get("to") == "B5" and link.get("label") == "thread_b5_title", "S5 holds the link to boss 5 (%s)" % str(link))
	_expect(s5.objects.values().any(func(o: Dictionary) -> bool: return o.id == "grindvakten_s5" and o.kind == "npc"), "and Grindvakten stands in it")
	_expect((rooms["S1"] as RoomData).objects.get(Vector2i(4, 5), {}).get("id") == "act_mod", "the Moderator hides behind the sofa of S1")
	_expect((rooms["G2"] as RoomData).objects.get(Vector2i(10, 1), {}).get("id") == "grind_screen", "Grindvakten's monitor stands at his post in G2")
	# The encounter rows, the boss and the numbers.
	var rows: Array = _em.rows_for("FAKE")
	_expect(rows.size() == 1 and rows[0].enemy_id == "mod_fake" and rows[0].mode == "battle" and rows[0].kind == "wild", "FAKE is the Falsk moderator's battle (%s)" % str(rows))
	rows = _em.rows_for("B5")
	_expect(rows.size() == 1 and rows[0].enemy_id == "boss_gate" and rows[0].mode == "battle" and rows[0].kind == "boss", "B5 is Grindvakten's boss battle (%s)" % str(rows))
	var numbers: Dictionary = load("res://scripts/modes/boss_rules.gd").NUMBERS
	_expect(numbers.get("boss_gate") == 5, "boss_gate is boss 5")
	for key in ["E_MOD_FAKE_HP", "E_MOD_FAKE_ATK", "E_MOD_FAKE_DEF", "E_MOD_FAKE_SPD", "E_MOD_FAKE_LIKES", "E_MOD_FAKE_POINTS", "TRICK_FAKE_PERIOD",
			"TRICK_FAKE_PHISH_MULT", "TRICK_FAKE_EXPOSED_MULT", "FAKE_TURN_SEC", "BB5_CLEAR_LIKES", "E_BOSS_GATE_HP", "E_BOSS_GATE_ATK", "E_BOSS_GATE_DEF",
			"E_BOSS_GATE_SPD", "BB_GATE_CAPTCHA_PERIOD", "BB_GATE_P2_CAPTCHA_PERIOD", "BB_GATE_CAPTCHA_MULT", "BB_GATE_CAPTCHA_FOCUS", "BB_GATE_LOGOUT_MULT",
			"BB_GATE_FAKTA_MULT", "BB_GATE_P2_AT", "BB_GATE_P2_ATK_MULT"]:
		_expect(_game.constants.has(key), "constants.csv has %s" % key)
	_expect(_game.const_int("E_MOD_FAKE_SPD") <= _game.const_int("SPD_PLAYER") and _game.const_int("E_BOSS_GATE_SPD") <= _game.const_int("SPD_PLAYER"), "both act after the player, so the Håll god ton that refuses comes first")
	var stages := CsvTable.rows("res://data/stages.csv")
	_expect(not stages.any(func(row: Dictionary) -> bool: return row.id == "B5"), "boss 5 has no side-scroll stage: it is a battle only")
	# The text.
	var keys: Array[String] = ["boss_name_gate", "thread_b5_title", "boss_b5_preview", "boss_gate_intro", "boss_gate_tip", "boss_gate_phase2", "boss_gate_defeat",
		"boss_gate_win", "boss_gate_blocked", "boss_gate_intent_captcha", "boss_gate_intent_logout", "boss_gate_intent_lock", "boss_gate_captcha_refused",
		"boss_gate_captcha_wrong", "boss_gate_logged_out", "boss_gate_status_logout", "boss_gate_status_captcha", "boss_gate_status_admin",
		"enemy_fake_name", "enemy_fake_intro", "enemy_fake_low", "enemy_fake_defeat", "enemy_fake_win", "battle_trick_fake_intent", "battle_trick_fake_refuse",
		"battle_trick_fake_refuse_again", "battle_trick_fake_phish", "hack_screen_name", "hack_captcha_title", "hack_captcha_ask", "hack_captcha_doom",
		"hack_captcha_wrong", "hack_fake_name", "hack_finale_title", "hack_stats_fakes", "thread_sign_s5_open", "quest_h_title"]
	for key in keys:
		_expect(Loc.has(key), "text key %s exists" % key)
	for series: Array in [["hack_wake", 2], ["hack_mod_brief", 8], ["hack_screen_note", 4], ["hack_grind_motive", 6], ["hack_bugs_log", 4],
			["hack_epilogue", 7], ["hack_fake_spot", 3], ["enemy_fake_bark", 2], ["boss_gate_hit", 2], ["hack_stammisen", 3],
			["hack_stammisen_saklig", 3], ["hack_stammisen_snall", 3], ["hack_stammisen_syrlig", 3]]:
		_expect(Loc.series(series[0]).size() == series[1], "%s has %d boxes (%d)" % [series[0], series[1], Loc.series(series[0]).size()])
	_expect(Loc.text("boss_intro_battle", {"n": 5}) == "Boss 5 av 4", "the title card says Boss 5 av 4, on purpose")
	_expect(Loc.text(_em.enemy_name_key("boss_gate")) == "Grindvakten" and Loc.text(_em.enemy_name_key("mod_fake")) == "Fejkmodden", "the plates name Grindvakten and Fejkmodden")
	var ending: GDScript = load("res://scripts/ending.gd")
	for line: Array in ending.RESTORE:
		_expect(String(line[0]).is_empty() or Loc.has(line[0]), "restore text key %s exists" % line[0])
		_expect(String(line[1]).is_empty() or ending.SPEAKERS.has(line[1]), "and its speaker %s has a name" % line[1])
	for path in SPRITES:
		var texture: Texture2D = load(path) if ResourceLoader.exists(path) else null
		_expect(texture != null, "%s exists" % path.get_file())
	var tall: Texture2D = load(SPRITES[1])
	_expect(tall != null and tall.get_height() == 24 and tall.get_width() == 32, "a fake moderator's walk is two 16x24 frames (%s)" % (str(tall.get_size()) if tall != null else "missing"))
	var boss: Texture2D = load(SPRITES[9])
	_expect(boss != null and boss.get_height() == 64, "Grindvakten's battle sprite is 64 px tall")
	_ran["data"] = true


# ---- helpers of the rules parts ----

## A battle with fixed dice: every roll hits, no crit, variance 1. `extra` overrides the context.
func _rules(enemy: String, extra := {}) -> Object:
	var ctx := {"hp": 70, "max_hp": 70, "atk": 19, "def": 6, "likes": 40, "rank": 5, "enemy_id": enemy, "level": 1, "inventory": [], "equipment": {}, "flags": {}}
	if enemy.begins_with("boss_"):
		ctx.merge({"kind": "boss", "stage_id": "B5"}, true)
	ctx.merge(extra, true)
	var r: Object = _rules_script.new()
	r.setup(ctx)
	r.rng.seed = 1
	r.forced = {"hit": true, "crit": false, "var": 1.0, "flee": false, "drop": false}
	return r


func _round(r: Object, action: String, index := -1) -> Array:
	r.begin_round()
	return r.play_round(action, index)


func _keys(events: Array) -> Array[String]:
	var out: Array[String] = []
	for e: Dictionary in events:
		for key in e.get("keys", []):
			out.append(String(key))
	return out


# ---- part 2: the Falsk moderator ----

func _check_fake() -> void:
	var period: int = _game.const_int("TRICK_FAKE_PERIOD")
	var r := _rules("mod_fake", PLAYER_FAKE.merged({"level": 10}, true))
	_expect(r.enemy_name == "Fejkmodden" and r.e_max_hp == roundi(_game.const_float("E_MOD_FAKE_HP") * (1.0 + _game.const_float("LVL_HP_STEP") * 9.0)), "Fejkmodden at level 10 has its scaled HP (%d)" % r.e_max_hp)
	var intents: Array[bool] = []
	for i in period:
		intents.append(bool(r.begin_round().special))
		if i < period - 1:
			r.play_round("attack")
	_expect(intents.count(true) == 1 and intents[period - 1], "every %d. turn is the red '!' Ange lösenord (%s)" % [period, str(intents)])
	_expect(r.intent().key == "battle_trick_fake_intent", "its intent asks for the password (%s)" % r.intent().key)
	var focus_before: int = r.focus
	var events: Array = r.play_round("defend")
	_expect(_keys(events).has("battle_trick_fake_refuse") and r.exposed, "a Håll god ton refuses and exposes him")
	_expect(r.focus >= focus_before, "and costs no FOCUS")
	var before: int = r.e_hp
	_round(r, "attack")
	var exposed_hit: int = before - r.e_hp
	var plain := _rules("mod_fake", PLAYER_FAKE.merged({"level": 10}, true))
	before = plain.e_hp
	_round(plain, "attack")
	var plain_hit: int = before - plain.e_hp
	_expect(exposed_hit == roundi(float(plain_hit) * _game.const_float("TRICK_FAKE_EXPOSED_MULT")), "once exposed he takes TRICK_FAKE_EXPOSED_MULT (%d against %d)" % [exposed_hit, plain_hit])
	# Anything but the refusal gives the password away.
	var p := _rules("mod_fake", PLAYER_FAKE.merged({"level": 10}, true))
	for i in period - 1:
		_round(p, "defend")
	p.begin_round()
	_expect(p.intent().special, "the third turn is the password again")
	var hp_before: int = p.hp
	events = p.play_round("attack")
	_expect(_keys(events).has("battle_trick_fake_phish") and p.focus == _game.const_int("B_FOCUS_GAIN") and p.hp < hp_before and not p.exposed, "an Argumentera gives it away: every FOCUS point (only the round's own gain is left) and a hit (%d HP, %d FOCUS)" % [hp_before - p.hp, p.focus])
	_ran["fake"] = true


# ---- part 3: Grindvakten ----

func _check_gate() -> void:
	var r := _rules("boss_gate", PLAYER5)
	var fakta: int = r.specials.find("faktakoll")
	_expect(r.boss != null and r.boss.number() == 5 and r.boss.pages == 2, "Grindvakten is boss 5 with two pages")
	_expect(fakta >= 0, "the player at boss 5 has Faktakoll")
	_expect(r.enemy_name == "Grindvakten" and r.e_max_hp == _game.const_int("E_BOSS_GATE_HP"), "his plate and HP")
	var i1: Dictionary = r.begin_round()
	_expect(i1.key == "battle_intent_plain" and r.blocked.is_empty(), "round 1 locks nothing (%s)" % i1.key)
	r.play_round("attack")
	var i2: Dictionary = r.begin_round()
	_expect(r.blocked == "attack" and i2.key == "boss_gate_intent_lock" and i2.text.contains("Argumentera"), "round 2 locks the row used last, Argumentera (%s)" % i2.text)
	_expect(r.check("attack") != "" and r.check("special", fakta) == "", "the locked row is refused and Faktakoll is not")
	var events: Array = r.play_round("attack")
	_expect(_keys(events).has("boss_gate_blocked"), "in his own words (%s)" % str(_keys(events)))
	var before: int = r.e_hp
	r.play_round("special", fakta)
	var fakta_hit: int = before - r.e_hp
	var plain := _rules("boss_gate", PLAYER5)
	plain.begin_round()
	plain.boss._kind = "plain"
	var plain_before: int = plain.e_hp
	plain.play_round("special", fakta)
	_expect(fakta_hit > 0 and fakta_hit == plain_before - plain.e_hp, "a Faktakoll hits him in a locked round as in an open one (%d)" % fakta_hit)
	var i3: Dictionary = r.begin_round()
	_expect(i3.special and i3.key == "boss_gate_intent_captcha" and r.blocked.is_empty(), "round 3 is the CAPTCHA, and the Faktakoll broke the lock (%s, %s)" % [i3.key, r.blocked])
	_expect(r.view().boss.status == "CAPTCHA" and r.view().boss.pose == "telegraph", "his plate says CAPTCHA and he holds the question up")
	events = r.play_round("defend")
	_expect(_keys(events).has("boss_gate_captcha_refused"), "a Håll god ton refuses the CAPTCHA")
	var i4: Dictionary = r.begin_round()
	_expect(i4.key == "boss_gate_intent_logout" and i4.window and r.blocked.is_empty() and r.view().boss.pose == "dazed", "and logs him out for the next round: no lock, a window (%s)" % i4.key)
	var hp_before: int = r.hp
	before = r.e_hp
	events = r.play_round("attack")
	var logout_hit: int = before - r.e_hp
	_expect(_keys(events).has("boss_gate_logged_out") and r.hp == hp_before, "he skips his turn")
	var open := _rules("boss_gate", PLAYER5)
	open.begin_round()
	var open_before: int = open.e_hp
	open.play_round("attack")
	_expect(absi(logout_hit - roundi(float(open_before - open.e_hp) * _game.const_float("BB_GATE_LOGOUT_MULT"))) <= 1, "and takes BB_GATE_LOGOUT_MULT, give or take the rounding (%d against %d)" % [logout_hit, open_before - open.e_hp])
	# A wrong answer: anything but a refusal.
	var w := _rules("boss_gate", PLAYER5)
	_round(w, "attack")
	_round(w, "defend")
	w.begin_round()
	_expect(w.intent().special and w.blocked == "defend", "a Håll god ton the round before the CAPTCHA locks the answer (%s)" % w.blocked)
	_expect(w.check("special", w.specials.find("faktakoll")) == "", "and Faktakoll is the way out")
	var focus_before: int = w.focus
	hp_before = w.hp
	events = w.play_round("attack")
	_expect(_keys(events).has("boss_gate_captcha_wrong") and w.hp < hp_before and w.focus < focus_before + 1, "anything else answers wrongly: a sure hit and FOCUS (%s)" % str(_keys(events)))
	# Page 2.
	var p := _rules("boss_gate", PLAYER5)
	p.e_hp = int(float(p.e_max_hp) * _game.const_float("BB_GATE_P2_AT")) + 1
	var atk_before: float = p.e_atk
	events = _round(p, "attack")
	_expect(p.boss.page_no == 2 and _keys(events).has("boss_gate_phase2") and is_equal_approx(p.e_atk, atk_before * _game.const_float("BB_GATE_P2_ATK_MULT")), "under BB_GATE_P2_AT of his HP he turns the page to Adminläge and hits harder")
	_expect(p.view().boss.status == "Adminläge" or p.view().boss.status == "CAPTCHA" or p.view().boss.status == "Utloggad", "his plate says so (%s)" % p.view().boss.status)
	var captchas := 0
	for i in 6:
		if bool(p.begin_round().special):
			captchas += 1
		p.play_round("defend" if p.intent().special and p.check("defend") == "" else "attack" if p.check("attack") == "" else "special", fakta)
		if not p.outcome.is_empty():
			break
	_expect(captchas >= 2, "and asks the CAPTCHA every %d rounds there (%d in 6)" % [_game.const_int("BB_GATE_P2_CAPTCHA_PERIOD"), captchas])
	_expect(r.boss.refuse("flee") != "", "there is no leaving his thread")
	_ran["gate"] = true


# ---- part 4: played fights ----

func _band(enemy: String, kind: String, ctx: Dictionary, n: int) -> Dictionary:
	var wins := 0
	var hp_share := 0.0
	var rounds := 0
	for i in n:
		var r := _rules(enemy, ctx)
		r.forced = {}
		r.rng.seed = 1000 + i * 7
		r._flavor.seed = 2000 + i * 11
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
	var careful := _band("boss_gate", "careful", PLAYER5, FIGHTS)
	var mash := _band("boss_gate", "attack", PLAYER5, FIGHTS)
	print("[HACK] boss_gate careful: %.0f%% won, %.0f%% HP left, %.1f rounds | Attack-only: %.0f%% won, %.0f%% HP left, %.1f rounds" % [careful.wins * 100.0, careful.hp_left * 100.0, careful.rounds, mash.wins * 100.0, mash.hp_left * 100.0, mash.rounds])
	_expect(careful.wins >= GATE_BAND[0], "Grindvakten: the careful player wins at least %.0f%% (%.0f%%)" % [GATE_BAND[0] * 100.0, careful.wins * 100.0])
	_expect(careful.hp_left >= GATE_BAND[1] and careful.hp_left <= GATE_BAND[2], "Grindvakten: the careful player ends with %.0f%% to %.0f%% HP (%.0f%%)" % [GATE_BAND[1] * 100.0, GATE_BAND[2] * 100.0, careful.hp_left * 100.0])
	_expect(mash.wins >= GATE_BAND[3] and mash.wins <= GATE_BAND[4], "Grindvakten: Attack-only wins %.0f%% to %.0f%% (%.0f%%)" % [GATE_BAND[3] * 100.0, GATE_BAND[4] * 100.0, mash.wins * 100.0])
	var gifted := _band("boss_gate", "careful", PLAYER5.merged(PLAYER5_GIFTS, true), FIGHTS)
	var gifted_mash := _band("boss_gate", "attack", PLAYER5.merged(PLAYER5_GIFTS, true), FIGHTS)
	print("[HACK] boss_gate with the side quests' gear careful: %.0f%% won, %.0f%% HP left, %.1f rounds | Attack-only: %.0f%% won, %.0f%% HP left" % [gifted.wins * 100.0, gifted.hp_left * 100.0, gifted.rounds, gifted_mash.wins * 100.0, gifted_mash.hp_left * 100.0])
	_expect(gifted.wins >= GATE_BAND[0] and gifted.hp_left <= GATE_GIFT_BAND[0], "Grindvakten with the side quests' gear: the careful player wins and loses HP doing it (%.0f%% left)" % (gifted.hp_left * 100.0))
	_expect(gifted_mash.wins <= GATE_GIFT_BAND[1], "and Attack-only still loses most fights (%.0f%% won)" % (gifted_mash.wins * 100.0))
	var fake := _band("mod_fake", "careful", PLAYER_FAKE.merged({"level": 10}, true), FIGHTS)
	var fake_mash := _band("mod_fake", "attack", PLAYER_FAKE.merged({"level": 10}, true), FIGHTS)
	print("[HACK] mod_fake L10 careful: %.0f%% won, %.0f%% HP left, %.1f rounds | Attack-only: %.0f%% won, %.0f%% HP left" % [fake.wins * 100.0, fake.hp_left * 100.0, fake.rounds, fake_mash.wins * 100.0, fake_mash.hp_left * 100.0])
	_expect(fake.wins >= FAKE_BAND[0] and fake.hp_left >= FAKE_BAND[1], "a fake moderator is a road fight, not a wall: the careful player wins %.0f%% with %.0f%% HP left" % [fake.wins * 100.0, fake.hp_left * 100.0])
	_expect(fake.hp_left > fake_mash.hp_left, "and refusing the password pays: more HP left than Attack-only (%.0f%% against %.0f%%)" % [fake.hp_left * 100.0, fake_mash.hp_left * 100.0])
	_ran["band"] = true


# ---- helpers of the game parts ----

## A copy of the encounter table with the act's fights as stub modes (a fake moderator wins, boss 5 clears), for the parts on Main.
func _stub_table() -> void:
	var lines := FileAccess.get_file_as_string("res://data/encounters.csv").split("\n")
	for i in lines.size():
		if lines[i].begins_with("FAKE,"):
			lines[i] = "FAKE,wild,mod_fake,1,10,stub_battle"
		elif lines[i].begins_with("B5,"):
			lines[i] = "B5,boss,boss_gate,1,1,stub_stage"
	_write(TABLE_PATH, "\n".join(lines))
	_em.table_path = TABLE_PATH
	_em.reload_table()


func _boot() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("show_title", false)
	root.add_child(_main)
	current_scene = _main
	_ow = _main.get_node("ModeHost").get_child(0)
	_hack = _main.get_node("HackAct")
	_ending = _main.get_node("Ending")
	_session = _main.get_node("Session")
	_inventory = _main.get_node("Inventory")
	await _frames(3)


func _quit_main() -> void:
	await _close_dialogue()  # the Dialogue autoload outlives Main: a box left open would hold the next part's overworld
	_main.queue_free()
	await _frames(3)


## The flags of a game that has seen the ending of 1.3: the four bosses, the reveal and the cliffhanger.
func _after_ending() -> void:
	for flag in ["boss_1", "boss_2", "boss_3", "boss_4", "ending_done", "reveal_seen", "reveal_tone_saklig", "hack_teased", "crysis_open"]:
		_profile.set_flag(flag)


func _present(room_id: String, id: String) -> bool:
	var room: RoomData = _ow.room_of(room_id)
	if _ow.room == null or _ow.room.id != room_id:
		return (room.objects.values() + room.absent).any(func(o: Dictionary) -> bool: return o.id == id and _hack.present(o))
	return _ow.room.objects.values().any(func(o: Dictionary) -> bool: return o.id == id)


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	await _frames(2)


## Holds a direction key for a step (the overworld walks while it is held).
func _step(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	await _frames(4)
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	await _until(func() -> bool: return not _ow.is_moving(), 2.0)
	await _frames(2)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(sec: float) -> void:
	var until := _clock.seconds + sec
	while _clock.seconds < until:
		await process_frame


func _until(cond: Callable, sec: float) -> bool:
	var until := _clock.seconds + sec
	while _clock.seconds < until:
		if cond.call():
			return true
		await process_frame
	return cond.call()


## Presses A through the open dialogue until it is gone.
func _close_dialogue() -> void:
	var until := _clock.seconds + 15.0
	while _dialogue.active and _clock.seconds < until:
		if _dialogue._box.visible and not _dialogue.asking:
			await _key(KEY_Z)
		else:
			await process_frame
	await _frames(2)


## Answers the open question with the row `index` (0 is the first): A shows the rest of the prompt, the cursor goes down, A picks.
func _answer(index: int) -> void:
	await _until(func() -> bool: return _dialogue.asking, 3.0)
	await _until(func() -> bool: return _dialogue._box._choices.visible, 1.0)
	if not _dialogue._box._choices.visible:
		await _key(KEY_Z)
		await _until(func() -> bool: return _dialogue._box._choices.visible, 3.0)
	for i in index:
		await _key(KEY_DOWN)
	await _key(KEY_Z)
	await _frames(2)


## The house of the next step of a quest that is not done yet (what the map marks when it is the first open main quest).
func _next_where(quests: Node, id: String) -> String:
	for quest: Dictionary in quests._quests:
		if quest.id != id:
			continue
		for step: Dictionary in quest.steps:
			if not String(step.where).is_empty() and not quests.is_step_done(id, step.id) and quests.check(step.show):
				return step.where
	return ""


func _choices() -> Array[String]:
	var out: Array[String] = []
	for line in String(_dialogue._box._choice_text.text).split("\n"):
		out.append(line)
	return out


func _wait_encounter() -> bool:
	var started := await _until(func() -> bool: return _em.running, 4.0)
	return started and await _until(func() -> bool: return not _em.running, WAIT)


# ---- part 5: the world of the act ----

func _check_world() -> void:
	await _boot()
	_after_ending()
	_expect(_hack.owed() and not _hack.running(), "a game that has seen the cliffhanger is owed the act")
	_ow.start("MAP", Vector2i(44, 46), Vector2i.DOWN)
	await _frames(2)
	_expect(not _ow.room.objects.values().any(func(o: Dictionary) -> bool: return o.kind == "guard"), "before the act no fake moderator stands on the map")
	_expect(_present("G2", "grindvakten") and not _present("S1", "act_mod") and not _present("S5", "grindvakten_s5"), "Grindvakten is at his post, the act's people are not there")
	_hack.enter()
	await _frames(2)
	_expect(_profile.has_flag("hack_on") and _hack.running() and not _hack.owed(), "enter() begins the act")
	_expect(_ow.room.id == "S1" and _ow.tile == Vector2i(3, 5) and _ow.facing == Vector2i.RIGHT, "the player is on the floor of S1 behind the sofa, facing right (%s %s)" % [_ow.room.id, _ow.tile])
	_expect(_ow.room.objects.get(Vector2i(4, 5), {}).get("id") == "act_mod", "where the Moderator hides beside them")
	_expect(not _present("G2", "grindvakten") and _present("G2", "grind_screen") and _present("S5", "grindvakten_s5"), "Grindvakten has left his post for S5, his monitor stays")
	# The real Moderator is locked out (1.3.0 left him with a warning flag and two derail houses): no move, no warning, no guarded door.
	_profile.set_flag("mod_warned")
	_expect(not _ow.derail_warned.call() and not _ow.mod_guards.call("O3"), "while the act runs the Moderator moves nobody and guards no door")
	_profile.set_flag("mod_warned", false)
	_ow.derail_warning.emit()
	await _frames(3)
	_expect(not _profile.has_flag("mod_warned") and not _dialogue.active, "and a first derail link is not warned")
	# S1's coffee went cold again (1.3.0 made it warm after the reveal).
	_profile.set_flag("reveal_seen")
	_session._drink_coffee()
	_expect(await _until(func() -> bool: return _dialogue.active, 1.0) and String(_dialogue._box._text.text).begins_with("Kaffemaskinen ber om lösenord."), "S1's coffee machine asks for a password during the act (%s)" % String(_dialogue._box._text.text).replace("\n", "|"))
	await _close_dialogue()
	# The guards.
	_ow.start("MAP", Vector2i(44, 49), Vector2i.DOWN)  # the road above the left line of the one by Startsidan's north road
	await _frames(2)
	var guards: Array = _ow._guards
	_expect(guards.size() == GUARDS.size(), "on the map the seven fake moderators stand (%d)" % guards.size())
	var watcher: Dictionary = {}
	for g: Dictionary in guards:
		if g.object.id == "fake_s":
			watcher = g
	_expect(not watcher.is_empty() and watcher.tile == Vector2i(46, 50) and watcher.facings[watcher.turn] == Vector2i.LEFT, "the one by Startsidan's north road looks left first")
	var spotted: Array = []
	_ow.guard_spotted.connect(func(o: Dictionary) -> void: spotted.append(o.id))
	var turn_sec: float = _game.const_float("FAKE_TURN_SEC")
	await _wait(turn_sec + 0.1)
	_expect(not watcher.is_empty() and watcher.facings[watcher.turn] == Vector2i.RIGHT, "after FAKE_TURN_SEC he looks right")
	_expect(spotted.is_empty(), "nobody sees the player on the road above the line")
	await _step(KEY_DOWN)
	_expect(_ow.tile == Vector2i(44, 50), "one step down into his left line (%s)" % _ow.tile)
	var fights_before: int = _hack.fights
	await _wait(0.2)
	_expect(spotted.is_empty(), "while he looks right the line is free")
	_expect(await _until(func() -> bool: return not spotted.is_empty(), turn_sec * 2.0 + 0.5), "when he turns back he sees the player (%s)" % str(spotted))
	_expect(spotted == ["fake_s"] and _ow.locked and _ow.facing == Vector2i.RIGHT, "the overworld locks and the player turns to him")
	_expect(await _until(func() -> bool: return _dialogue.active, 2.0), "he speaks first")
	await _close_dialogue()
	_expect(await _wait_encounter(), "then the fight with a Falsk moderator runs and resolves")
	var last: Array = _resolved.back()
	_expect(last[0].get("zone_id") == "FAKE" and last[0].get("guard") == "fake_s" and last[0].get("area") == "S" and _hack.fights == fights_before + 1, "it is FAKE, his, at the town's rate (%s)" % str(last[0]))
	_expect(_profile.has_flag("fake_s_down") and _hack.fakes_down() == 1, "the win marks him beaten")
	_expect(await _until(func() -> bool: return _dialogue.active and _dialogue.current_speaker() == "Svar från M0deratorn", 3.0), "then Grindvakten replies as M0deratorn (%s)" % _dialogue.current_speaker())
	_expect(String(_dialogue._box._text.text).ends_with("Sex till."), "six moderators left, he says (%s)" % String(_dialogue._box._text.text).replace("\n", "|"))
	await _close_dialogue()
	await _frames(3)
	_expect(not _ow.room.objects.values().any(func(o: Dictionary) -> bool: return o.id == "fake_s") and _ow._guards.size() == GUARDS.size() - 1, "and he is gone from the map")
	_expect(not _ow.locked, "the overworld is the player's again")
	# Speaking to a guard is a fight too.
	_ow.start("MAP", Vector2i(18, 10), Vector2i.UP)  # under fake_o, out of his lines (right and left)
	await _frames(2)
	spotted.clear()
	await _key(KEY_Z)
	_expect(await _until(func() -> bool: return spotted == ["fake_o"], 1.0), "A on a guard calls him (%s)" % str(spotted))
	_expect(await _until(func() -> bool: return _dialogue.active, 2.0), "he speaks first")
	await _close_dialogue()
	_expect(await _wait_encounter() and _profile.has_flag("fake_o_down"), "and his fight follows")
	# S5's door.
	_ow.start("MAP", Vector2i(51, 60), Vector2i.UP)
	await _frames(3)
	_expect(_ow._props.get_children().any(func(c: Node) -> bool: return c is Sprite2D and c.position == Vector2(51, 59) * 16 and (c as Sprite2D).texture == Art.tile("ov_door_boarded", "MAP")), "S5's front is boarded")
	await _key(KEY_UP)
	_expect(await _until(func() -> bool: return _dialogue.asking, 2.0), "a push on it asks the CAPTCHA")
	await _until(func() -> bool: return _dialogue._box._choices.visible, 3.0)
	if not _dialogue._box._choices.visible:
		await _key(KEY_Z)
		await _until(func() -> bool: return _dialogue._box._choices.visible, 3.0)
	_expect(_choices() == [" Ja.", " Nej.", " Tillbaka"], "without the monitor read: Ja, Nej and Tillbaka (%s)" % str(_choices()))
	await _answer(2)
	await _frames(5)
	_expect(not _dialogue.active and not _em.running and not _profile.has_flag("hack_s5_open"), "Tillbaka leaves the door be")
	await _key(KEY_UP)
	await _answer(0)
	await _close_dialogue()
	_expect(await _wait_encounter(), "a wrong answer brings a fake moderator")
	_expect((_resolved.back()[0] as Dictionary).get("guard") == "" and not _profile.has_flag("hack_s5_open"), "nobody's, and the door stays shut")
	_profile.set_flag("hack_note_read")
	_ow.start("MAP", Vector2i(51, 60), Vector2i.UP)
	await _frames(2)
	await _key(KEY_UP)
	await _until(func() -> bool: return _dialogue.asking, 2.0)
	await _until(func() -> bool: return _dialogue._box._choices.visible, 3.0)
	if not _dialogue._box._choices.visible:
		await _key(KEY_Z)
		await _until(func() -> bool: return _dialogue._box._choices.visible, 3.0)
	_expect(_choices() == [" Ja.", " Nej.", " Nej, men den kör Doom.", " Tillbaka"], "with the monitor read the answer is listed (%s)" % str(_choices()))
	await _answer(2)
	await _close_dialogue()
	_expect(_profile.has_flag("hack_s5_open") and not _em.running, "the right answer opens the door")
	_expect(_ow._props.get_children().any(func(c: Node) -> bool: return c is Sprite2D and c.position == Vector2(51, 59) * 16 and (c as Sprite2D).texture == Art.tile("ov_door_building", "MAP")), "the boards are off")
	_expect(await _until(func() -> bool: return _dialogue.active and _dialogue.current_speaker() == "Svar från M0deratorn", 3.0) and String(_dialogue._box._text.text).begins_with("Grattis till CAPTCHA:n."), "and Grindvakten replies to the CAPTCHA")
	await _close_dialogue()
	_expect(_profile.has_flag("hack_posted_fake") and _profile.has_flag("hack_posted_captcha"), "each reply once")
	# The fridge's answer (the Doom quest of 1.3.0): right too, without the monitor.
	_profile.set_flag("hack_s5_open", false)
	_profile.set_flag("hack_note_read", false)
	_profile.set_flag("item_key_kylskap")
	_ow.start("MAP", Vector2i(51, 60), Vector2i.UP)
	await _frames(2)
	await _key(KEY_UP)
	await _until(func() -> bool: return _dialogue.asking, 2.0)
	await _until(func() -> bool: return _dialogue._box._choices.visible, 3.0)
	if not _dialogue._box._choices.visible:
		await _key(KEY_Z)
		await _until(func() -> bool: return _dialogue._box._choices.visible, 3.0)
	_expect(_choices() == [" Ja.", " Nej.", " Mitt kylskåp kör Doom.", " Tillbaka"], "with Kylskåpet in the bag its answer is listed (%s)" % str(_choices()))
	await _answer(2)
	await _until(func() -> bool: return _dialogue._box.visible and not _dialogue.asking, 2.0)
	_expect(String(_dialogue._box._text.text).begins_with("Ett kylskåp kör Doom."), "and counts (%s)" % String(_dialogue._box._text.text).replace("\n", "|"))
	await _close_dialogue()
	await _frames(10)
	_expect(_profile.has_flag("hack_s5_open") and not _dialogue.active, "the door opens, and no second reply")
	_profile.set_flag("item_key_kylskap", false)
	_profile.set_flag("hack_note_read")
	_profile.set_flag("hack_pw_done")  # the first step into S5 would start the password mini-game (section 38, played by check_minigame_pw.gd)
	await _step(KEY_UP)
	_expect(await _until(func() -> bool: return _ow.room != null and _ow.room.id == "S5", 3.0), "and the player walks into S5")
	_expect(_ow.room.objects.values().any(func(o: Dictionary) -> bool: return o.id == "grindvakten_s5"), "where Grindvakten waits")
	# A save keeps all of it.
	_save.write(true)
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	var flags: Dictionary = saved.get("flags", {})
	_expect(flags.get("hack_on") == true and flags.get("hack_s5_open") == true and flags.get("fake_s_down") == true, "the save holds the act's flags")
	await _quit_main()
	_ran["world"] = true


# ---- part 6: the act as the game plays it ----

func _check_flow() -> void:
	await _boot()
	_profile.set_flag("boss_1")
	_profile.set_flag("boss_2")
	_profile.set_flag("boss_3")
	_profile.set_flag("crysis_open")
	_profile.set_flag("item_key_turbostol")  # the Turbostolen was handed over at boss 2 (no gift PM at the loads below)
	_ow.start("O3", Vector2i(10, 2), Vector2i.UP)
	await _frames(2)
	_em.start({"kind": "boss", "stage_id": "B4", "mode": "stub_stage"})
	_expect(await _until(func() -> bool: return _ending.running, WAIT), "a cleared B4 starts the ending")
	var phases: Array[StringName] = []
	_ending.screen.phase_changed.connect(func(phase: StringName) -> void: phases.append(phase))
	var until := _clock.seconds + 200.0
	while not _profile.has_flag("hack_on") and _clock.seconds < until:
		await _key(KEY_X if _ending.screen.phase == &"credits" else KEY_Z)
		await _wait(0.15 if _ending.screen.phase == &"reveal" else 0.6)
	_expect(_profile.has_flag("hack_on") and _profile.has_flag("ending_done") and _profile.has_flag("hack_teased"), "after Fortsättning följer... the act begins")
	_expect(not phases.has(&"stats") and phases.back() == &"cliff", "the statistics wait for the finale (%s)" % str(phases))
	_expect(await _until(func() -> bool: return not _ending.running and not _ending.screen.is_open, 3.0), "the ending screen closes")
	_expect(await _until(func() -> bool: return _dialogue.active, 3.0), "the wake is told")
	_expect(_ow.room.id == "S1" and _ow.tile == Vector2i(3, 5), "in S1, on the floor")
	await _close_dialogue()
	_expect(not _ow.locked, "then the player is free")
	_expect(_ending.screen._gate_role.text == "Kan den köra Crysis?", "the broken credits gave Grindvakten his Crysis question (%s)" % _ending.screen._gate_role.text)
	_expect(_profile.has_flag("reveal_tone_saklig") and _ending.toned("hack_epilogue_4") == "hack_epilogue_4_saklig" and _ending.toned("hack_epilogue_5") == "hack_epilogue_5", "the reveal was answered Saklig, and the finale's box about Stammisen follows it")
	_profile.set_flag("met_stammisen_s1")  # met at the start of the game, and his after-reveal talk heard: the act's talk is next
	_profile.set_flag("heard_after_reveal")
	_dialogue.start_for("stammisen_s1")
	_expect(await _until(func() -> bool: return _dialogue.active, 1.0) and String(_dialogue._box._text.text).begins_with("Regel fyra gäller mig också."), "Stammisen answers in the reveal's tone (%s)" % String(_dialogue._box._text.text).replace("\n", "|"))
	await _close_dialogue()
	_expect(_profile.has_flag("heard_stammisen_hack"), "once")
	await _key(KEY_Z)
	_expect(await _until(func() -> bool: return _dialogue.active, 1.0), "A on the sofa: the Moderator's brief")
	await _close_dialogue()
	_expect(_profile.has_flag("hack_briefed"), "the brief is marked")
	var quests: Node = _main.get_node("Quests")
	await _wait(1.2)
	_expect(quests.status("h") == &"open" and quests.is_step_done("h", "brief"), "the quest Hacket is open with the brief ticked")
	_expect(quests.list_with(&"open").any(func(e: Dictionary) -> bool: return e.id == "h"), "it is on the Uppdrag tab, the quests under way (1.3.0)")
	_expect(_next_where(quests, "h") == "G2", "the quest marks G2 next (%s)" % _next_where(quests, "h"))
	# The monitor.
	_ow.start("G2", Vector2i(10, 2), Vector2i.UP)
	await _frames(2)
	await _key(KEY_Z)
	_expect(await _until(func() -> bool: return _dialogue.active, 1.0), "A on Grindvakten's monitor")
	await _close_dialogue()
	_expect(_profile.has_flag("hack_note_read"), "his to-do list is read")
	_ow.start("MAP", Vector2i(51, 60), Vector2i.UP)
	await _frames(2)
	await _key(KEY_UP)
	await _answer(2)
	await _close_dialogue()
	_expect(_profile.has_flag("hack_s5_open"), "the CAPTCHA answered from the monitor")
	_expect(await _until(func() -> bool: return _dialogue.active and _dialogue.current_speaker() == "Svar från M0deratorn", 3.0), "Grindvakten replies to it")
	await _close_dialogue()
	await _wait(1.2)
	_expect(_next_where(quests, "h") == "S5", "then S5 (%s)" % _next_where(quests, "h"))
	# The password mini-game owed on the first step into S5 (docs/GDD-tech.md section 38; tools/check_minigame_pw.gd plays it): here it counts as played.
	_expect(_hack.raid_due() and _next_where(quests, "h") == "S5", "the first step into S5 owes the password mini-game")
	_profile.set_flag("hack_pw_done")
	# Boss 5 and the finale.
	_ow.start("S5", Vector2i(4, 1), Vector2i.UP)
	await _frames(2)
	_em.start({"kind": "boss", "stage_id": "B5"})
	_expect(await _until(func() -> bool: return _ending.running and _ending.finales == 1, WAIT), "boss 5 cleared starts the finale while the screen is covered")
	_expect(_profile.has_boss(5) and not _hack.running(), "boss 5 is down: the act is over")
	phases.clear()
	var screen: Node = _ending.screen
	_expect(await _until(func() -> bool: return screen.phase == &"restore", 3.0), "the finale opens on the street")
	await _frames(10)
	_expect(screen.cast_shown() == [&"player", &"grindvakten"], "Swec-gubben and Grindvakten, no throne (%s)" % str(screen.cast_shown()))
	var cast: Dictionary[StringName, bool] = {}  # everyone on the street during the restore
	until = _clock.seconds + 120.0
	while screen.phase != &"stats" and _clock.seconds < until:
		if screen.phase == &"restore":
			for who: StringName in screen.cast_shown():
				cast[who] = true
		await _key(KEY_X if screen.phase == &"credits" else KEY_Z)
		await _wait(0.15 if screen.phase == &"restore" else 0.6)
	_expect(phases.has(&"title") and phases.has(&"epilogue") and phases.has(&"credits") and not phases.has(&"hack") and not phases.has(&"cliff"), "title card, epilogue, the credits whole, no hack (%s)" % str(phases))
	_expect(cast.has(&"moderator") and not cast.has(&"troll") and not cast.has(&"stammisen"), "the Moderator walked in, and no troll was on the street (%s)" % str(cast.keys()))
	_expect(screen.phase == &"stats" and _profile.has_flag("hack_done"), "then the statistics, and the act is marked done")
	_expect(screen._gate_role.text == "Vanlig behörighet", "the credits whole gave Grindvakten his plain rights (%s)" % screen._gate_role.text)
	_expect(screen.stats_lines.has("Falska moderatorer: 0/7"), "with the fake moderators beaten (%s)" % str(screen.stats_lines))
	await _wait(0.7)
	await _key(KEY_Z)
	_expect(screen.phase == &"end", "and the last question")
	await _key(KEY_Z)
	_expect(await _until(func() -> bool: return not _ending.running and not _ow.locked, WAIT), "Utforska Sajten igen: back in the overworld")
	_expect(not _present("S1", "act_mod") and _present("G2", "grindvakten") and not _present("S5", "grindvakten_s5"), "the Moderator is out from behind the sofa and Grindvakten back at his post")
	_ow.start("MAP", Vector2i(44, 46), Vector2i.DOWN)
	await _frames(2)
	_expect(_ow._guards.is_empty(), "and no fake moderator is left on the map")
	await _wait(1.2)
	_expect(quests.status("h") == &"done", "the quest Hacket is done")
	_expect(quests.list_with(&"done").any(func(e: Dictionary) -> bool: return e.id == "h") and not quests.list_with(&"open").any(func(e: Dictionary) -> bool: return e.id == "h"), "and moved to the Avklarade tab")
	_profile.set_flag("mod_warned")
	_expect(_ow.derail_warned.call(), "the Moderator is back on the map after the act")
	_profile.set_flag("mod_warned", false)
	# A quit after the reveal's answer (1.3.0 resumes the ending at the title card): no reveal again, and on into the act.
	var resumed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	var kept: Dictionary = resumed.get("flags", {})
	_expect(kept.get("reveal_seen") == true, "the save holds the reveal's answer")
	for flag: String in kept.keys():
		if flag.begins_with("hack_") or flag.begins_with("fake_") or flag == "boss_5" or flag == "ending_done":
			kept.erase(flag)
	resumed["flags"] = kept
	resumed["position"] = {"room": "O1", "col": 6, "row": 6, "facing": [0, -1], "collected": []}
	_write(SAVE_PATH, JSON.stringify(resumed))
	_expect(_session.continue_game(), "a save that quit in the ending after the reveal's answer loads")
	_expect(await _until(func() -> bool: return _ending.running, 4.0), "and the ending goes on")
	var seen: Dictionary[StringName, bool] = {}
	until = _clock.seconds + 200.0
	while not _profile.has_flag("hack_on") and _clock.seconds < until:
		seen[screen.phase] = true
		await _key(KEY_X if screen.phase == &"credits" else KEY_Z)
		await _wait(0.6)
	_expect(not seen.has(&"reveal") and seen.has(&"title") and seen.has(&"cliff") and _profile.has_flag("hack_on"), "from the title card, with no reveal, into the act (%s)" % str(seen.keys()))
	_expect(await _until(func() -> bool: return _ow.room.id == "S1" and _dialogue.active, 6.0), "in S1, with the wake")
	await _close_dialogue()
	# The load paths: a 1.3 save is owed the act, a quit in the finale is owed the finale.
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	var flags: Dictionary = data.get("flags", {})
	for flag: String in flags.keys():
		if flag.begins_with("hack_") and flag != "hack_teased" or flag == "boss_5":
			flags.erase(flag)
	data["flags"] = flags
	data["position"] = {"room": "O1", "col": 6, "row": 6, "facing": [0, -1], "collected": []}
	_write(SAVE_PATH, JSON.stringify(data))
	_expect(_session.continue_game(), "a save from 1.3 (the cliffhanger seen, no act) loads")
	_expect(await _until(func() -> bool: return _profile.has_flag("hack_on"), 4.0), "and the act begins")
	_expect(await _until(func() -> bool: return _ow.room.id == "S1" and _dialogue.active, 4.0), "in S1, with the wake")
	await _close_dialogue()
	_expect(not _ending.running and _ending.finales == 1, "without the ending again")
	flags = data.get("flags", {})
	flags["hack_on"] = true
	flags["boss_5"] = true
	data["flags"] = flags
	_write(SAVE_PATH, JSON.stringify(data))
	_expect(_session.continue_game(), "a save with boss 5 down and no finale loads")
	_expect(await _until(func() -> bool: return _ending.running and _ending.finales == 2, 4.0), "and the finale plays")
	until = _clock.seconds + 120.0
	while _ending.running and _clock.seconds < until:
		await _key(KEY_X if screen.phase == &"credits" else KEY_Z)
		await _wait(0.15 if screen.phase == &"restore" else 0.6)
	_expect(not _ending.running and _profile.has_flag("hack_done"), "to its end")
	_write(SAVE_PATH, JSON.stringify(JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))))
	_expect(_session.continue_game(), "the finished save loads")
	await _frames(20)
	_expect(not _ending.running and _ending.finales == 2, "and plays nothing again")
	await _quit_main()
	_ran["flow"] = true


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _cleanup() -> void:
	for path in [SAVE_PATH, SAVE_PATH + ".bad", SAVE_PATH + ".tmp", TABLE_PATH, "user://check_hack_audio.cfg"]:
		DirAccess.remove_absolute(path)
