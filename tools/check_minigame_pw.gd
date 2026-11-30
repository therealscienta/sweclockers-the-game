# res://tools/check_minigame_pw.gd
extends SceneTree
## Headless check of the password mini-game (docs/GDD-tech.md section 38, 1.4.0). Run:
## godot --headless --fixed-fps 60 --path . --script res://tools/check_minigame_pw.gd (`-- data`, `rules`, `play`, `main` or `act` runs one part).
## `data`: the six tables of data/minigames/pw_*.csv (every defence, attacker and matchup, the waves, the messages and the words), their import
## stubs, the sprite sheet's cells, the encounter row, the constants, a sound route for every event and every sound the mode makes, the music
## and start routes, and every text key. `rules`: `PwPass` (the bits, the tiers, the cracker's clock, the free Saltkar), `PwMail` (the run's
## messages, the answer, the unlock) and `PwSim` on the real tables (the costs, the free Saltkar, the refund, the guard time, Modkoll locked,
## the tiers of the leak, the same run twice). `play`: tools/pw_bot.gd on the real waves: nothing leaks everything, a sharp player with
## the rewards of step 1 holds the database, a careless one does not, and each reward of step 1 helps. `main`: the real Main: the debug key,
## the boot line, the console's pause box and its flee that pays nothing, step 2 played to the report with its first clear paying once (flag,
## record, save), the HP untouched, Grindvakten's numbers by the leak, and the save's flags. `act`: the raid on the first step into S5 after the
## CAPTCHA, its three boxes, the mini-game, the flags it leaves (`hack_pw_done`, `hack_leak_<tier>`), no second raid, the quest step, a flee
## counting as the worst leak, and a run outside the act setting nothing. Each part ends with a mark, and a part that stops early fails the run.
## Prints "CHECK PASS" (exit 0), or every failure (exit 1). The check uses its own save file. A `--script` run compiles before the autoloads
## exist, so the mode, the view, the Session and anything else that names one is met at run time (`load`, `get_node`).

const PARTS: Array[String] = ["data", "rules", "play", "main", "act"]
const SAVE_PATH := "user://check_minigame_pw.json"
const MODE := "mini_pw"
const DEFENCES: Array[String] = ["salt", "rate", "gate", "badge"]
const ATTACKERS: Array[String] = ["brute", "fake", "worm"]
const MAILS: Array[String] = ["mod_moved", "mod_quote", "mod_thanks", "fake_zero", "fake_typo", "fake_member", "fake_rush", "fake_rule13"]
const WORDS: Array[String] = [
	"losenord", "n123456", "hunter2", "admin", "swec", "kaffe", "kanelbulle", "grafikkort", "turboskrivare", "gurkmoped", "pastaflakt", "kabelkorv",
]
## Every kind of event PwSim reports that the mode makes a sound for, and the mode's own sounds: each needs an `fx` row `pw_<name>`.
const SOUNDS: Array[String] = [
	"move", "pick", "remove", "denied", "right", "wrong", "unlock", "cracked", "held", "place", "kill", "badge", "leak", "phish", "gate_down",
	"wave", "start", "lost", "clear", "fail",
]
const TEXTS: Array[String] = [
	"mini_pw_boot", "mini_pw_console", "mini_pw_press_a", "mini_pw_pause", "mini_pw_resume", "mini_pw_off", "mini_pw_off_sure", "mini_pw_s1_title",
	"mini_pw_s1_body", "mini_pw_s1_safe", "mini_pw_mail_title", "mini_pw_mail_count", "mini_pw_mail_real", "mini_pw_mail_fake", "mini_pw_mail_hint",
	"mini_pw_mail_right", "mini_pw_mail_wrong", "mini_pw_badge_mod", "mini_pw_badge_paper", "mini_pw_badge_member", "mini_pw_badge_typo",
	"mini_pw_mail_end_title", "mini_pw_mail_score", "mini_pw_mail_unlock", "mini_pw_mail_locked", "mini_pw_pass_title", "mini_pw_pass_warn",
	"mini_pw_pass_bank", "mini_pw_pass_yours", "mini_pw_pass_strength", "mini_pw_pass_test", "mini_pw_pass_hint", "mini_pw_pass_need",
	"mini_pw_pass_ready", "mini_pw_crack_title", "mini_pw_crack_run", "mini_pw_crack_time", "mini_pw_crack_hint", "mini_pw_crack_cracked",
	"mini_pw_crack_held", "mini_pw_crack_salt", "mini_pw_keep_ask", "mini_pw_keep", "mini_pw_change", "mini_pw_s2_title", "mini_pw_s2_body",
	"mini_pw_s2_salt", "mini_pw_s2_badge_on", "mini_pw_s2_badge_off", "mini_pw_field_title", "mini_pw_hud_wave", "mini_pw_hud_ready",
	"mini_pw_hud_free", "mini_pw_hud_leak", "mini_pw_def_locked", "mini_pw_def_free", "mini_pw_hint_prep", "mini_pw_hint_play", "mini_pw_prep_line",
	"mini_pw_start_line", "mini_pw_msg_poor", "mini_pw_msg_locked", "mini_pw_msg_removed", "mini_pw_msg_leak", "mini_pw_msg_phish", "mini_pw_msg_gate",
	"mini_pw_report_title", "mini_pw_report_pct", "mini_pw_report_pay", "mini_pw_retry_ask_2", "mini_pw_retry_ask_3", "mini_pw_retry_yes",
	"mini_pw_retry_no", "mini_pw_raid_1", "mini_pw_raid_2", "mini_pw_raid_3", "quest_h_pw",
]
## The numbered texts: prefix, how many, and whether they count from 0.
const NUMBERED: Array = [
	["mini_pw_tier_", 4, 0], ["mini_pw_crack_tier_", 4, 0], ["mini_pw_leak_tier_", 4, 0], ["mini_pw_report_boss_", 4, 0], ["mini_pw_after_", 4, 0],
	["boss_gate_leak_", 4, 0], ["mini_pw_wave_", 4, 1], ["mini_pw_wave_tip_", 4, 1],
]
const SEEDS: Array[int] = [3, 7, 19]
const PHASE_REPORT := 9
const PHASE_PLAY := 8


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
var _main: Node
var _resolved: Array = []
var _sim_script: GDScript
var _bot_script: GDScript
var _pass_script: GDScript
var _mail_script: GDScript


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
	_sim_script = load("res://scripts/modes/pw_sim.gd")
	_bot_script = load("res://tools/pw_bot.gd")
	_pass_script = load("res://scripts/modes/pw_pass.gd")
	_mail_script = load("res://scripts/modes/pw_mail.gd")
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
	if "play" in wanted:
		_check_play()
		_marks.append("play")
	if "main" in wanted:
		await _check_main()
		_marks.append("main")
	if "act" in wanted:
		await _check_act()
		_marks.append("act")
	_remove_saves()
	Engine.time_scale = 1.0
	if _marks != wanted:
		_failures.append("a part ended early (marks: %s)" % ", ".join(_marks))
	if _failures.is_empty():
		print("CHECK PASS (%d checks)" % _checks)
		quit(0)
	else:
		for f in _failures:
			printerr("MINIGAME PW CHECK FAIL: ", f)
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


func _new_sim(salt: int, badge: bool) -> RefCounted:
	return _sim_script.new(_const(), salt, badge)


# ---- part 1: the data ----

func _check_data() -> void:
	var defences := CsvTable.rows("res://data/minigames/pw_defences.csv")
	var attackers := CsvTable.rows("res://data/minigames/pw_attackers.csv")
	var matchups := CsvTable.rows("res://data/minigames/pw_matchups.csv")
	var waves := CsvTable.rows("res://data/minigames/pw_waves.csv")
	var mails := CsvTable.rows("res://data/minigames/pw_mail.csv")
	var words := CsvTable.rows("res://data/minigames/pw_words.csv")
	for name in ["defences", "attackers", "matchups", "waves", "mail", "words"]:
		_expect(FileAccess.file_exists("res://data/minigames/pw_%s.csv.import" % name), "pw_%s.csv has its import stub" % name)
	_expect(defences.map(func(r: Dictionary) -> String: return r.id) == DEFENCES, "the four defences, in the order of the plates (%s)" % str(defences.map(func(r: Dictionary) -> String: return r.id)))
	_expect(attackers.map(func(r: Dictionary) -> String: return r.id) == ATTACKERS, "the three attackers")
	var sheet := load("res://assets/tiles/ts_pw_sprites.png") as Texture2D
	_expect(sheet != null and sheet.get_width() == 256 and sheet.get_height() == 32, "the sprite sheet is 16 x 2 cells of 16 px")
	var unlockable := 0
	for row in defences:
		_expect(int(row.cell) >= 0 and int(row.cell) < 32 and int(row.cost) > 0 and float(row.range) >= 0.0 and float(row.rate) > 0.0, "defence %s has a cell on the sheet, a cost and a rate" % row.id)
		if String(row.unlock) == "mail":
			unlockable += 1
		_expect(Loc.has("mini_pw_def_%s_name" % row.id) and Loc.has("mini_pw_def_%s_desc" % row.id), "defence %s has its plate name and description" % row.id)
		_expect(Loc.text("mini_pw_def_%s_name" % row.id).length() <= 9, "defence %s: its name fits a plate of 9 characters (%s)" % [row.id, Loc.text("mini_pw_def_%s_name" % row.id)])
	_expect(unlockable == 1, "exactly one defence is unlocked by the messages")
	for row in attackers:
		_expect(int(row.cell) >= 0 and int(row.cell) < 32 and float(row.hp) > 0.0 and float(row.speed) > 0.0 and float(row.leak) > 0.0, "attacker %s has a cell, hp, speed and a leak" % row.id)
	for d in DEFENCES:
		for a in ATTACKERS:
			_expect(matchups.any(func(r: Dictionary) -> bool: return r.defence == d and r.attacker == a), "the matchup %s against %s is in the table" % [d, a])
	var wave_numbers: Dictionary = {}
	var total := 0
	for row in waves:
		wave_numbers[int(row.wave)] = true
		total += int(row.count)
		_expect(ATTACKERS.has(String(row.attacker)) and int(row.lane) >= 0 and int(row.lane) < 4 and int(row.count) >= 1 and float(row.at) >= 0.0, "wave row %s at %s names a known attacker on a lane" % [row.attacker, row.at])
	_expect(wave_numbers.keys() == [1, 2, 3, 4], "four waves (%s)" % str(wave_numbers.keys()))
	_expect(total == 52, "52 attacks in all (%d), which the leak percent divides by" % total)
	_expect(mails.map(func(r: Dictionary) -> String: return r.id) == MAILS, "the eight messages")
	var fakes := mails.filter(func(r: Dictionary) -> bool: return int(r.fake) == 1).size()
	_expect(fakes >= _game.const_int("PW_MAIL_FAKES") and mails.size() - fakes >= _game.const_int("PW_MAILS") - _game.const_int("PW_MAIL_FAKES"), "the pool holds enough fake and real messages for a run (%d fake)" % fakes)
	for row in mails:
		for part in ["from", "subject", "body", "tell"]:
			_expect(Loc.has("mini_pw_mail_%s_%s" % [row.id, part]), "message %s has its %s text" % [row.id, part])
		_expect(Loc.has("mini_pw_badge_%s" % row.badge), "message %s has a badge text (%s)" % [row.id, row.badge])
		_expect((int(row.fake) == 1) == (String(row.badge) != "mod"), "message %s: only a fake one has a wrong badge (%s)" % [row.id, row.badge])
		var body := Loc.text("mini_pw_mail_%s_body" % row.id)
		_expect(body.count("\n") <= 2, "message %s: the body is at most three lines" % row.id)
		if int(row.fake) == 0:
			_expect(not body.to_lower().contains("lösenord"), "message %s: a real moderator never asks for a password" % row.id)
		else:
			_expect(body.to_lower().contains("lösenord"), "message %s: a fake one asks for a password" % row.id)
	_expect(words.map(func(r: Dictionary) -> String: return r.id) == WORDS, "the twelve words")
	var strong := 0
	for row in words:
		_expect(Loc.has("mini_pw_word_%s" % row.id) and Loc.has("mini_pw_word_%s_hint" % row.id), "word %s has its text and its tip" % row.id)
		_expect(float(row.bits) > 0.0 and Loc.text("mini_pw_word_%s" % row.id).length() <= 13, "word %s has bits and fits the bank (%s)" % [row.id, Loc.text("mini_pw_word_%s" % row.id)])
		strong += 1 if float(row.bits) >= 16.0 else 0
	_expect(strong >= 4, "four words or more are strong enough to make a Starkt passphrase from (%d)" % strong)
	var row: Dictionary = _first_row("res://data/encounters.csv", "id", "MINI_PW")
	_expect(row.get("kind") == "mini" and row.get("mode") == MODE and String(row.get("enemy_id", "x")).is_empty(), "encounters.csv has MINI_PW, a mini row that runs mini_pw (%s)" % str(row))
	_expect(ResourceLoader.exists("res://scenes/modes/%s.tscn" % MODE), "the mode scene exists")
	for key in ["PW_CLEAR_LIKES", "PW_CLEAR_POINTS", "PW_MAILS", "PW_MAIL_FAKES", "PW_MAIL_NEED", "PW_WORDS_PICK", "PW_BITS_T1", "PW_BITS_T2", "PW_BITS_T3",
			"PW_BITS_PER_SEC", "PW_CRACK_LIMIT_SEC", "PW_CRACK_ANIM_SEC", "PW_CRACK_SPEEDUP", "PW_CREDITS_START", "PW_CREDITS_INCOME", "PW_CREDITS_MAX",
			"PW_REFUND_PCT", "PW_REMOVE_GUARD_SEC", "PW_PHISH_SEC", "PW_LEAK_TIER0", "PW_LEAK_TIER1", "PW_LEAK_TIER2", "PW_SALT_T0", "PW_SALT_T1",
			"PW_SALT_T2", "PW_SALT_T3", "BB_GATE_LEAK_HP_0", "BB_GATE_LEAK_HP_1", "BB_GATE_LEAK_HP_2", "BB_GATE_LEAK_HP_3", "BB_GATE_LEAK_ATK_0",
			"BB_GATE_LEAK_ATK_1", "BB_GATE_LEAK_ATK_2", "BB_GATE_LEAK_ATK_3"]:
		_expect(_game.constants.has(key), "constant %s exists" % key)
	_expect(_game.const_float("PW_LEAK_TIER0") < _game.const_float("PW_LEAK_TIER1") and _game.const_float("PW_LEAK_TIER1") < _game.const_float("PW_LEAK_TIER2"), "the leak tiers rise")
	_expect(_game.const_float("PW_BITS_T1") < _game.const_float("PW_BITS_T2") and _game.const_float("PW_BITS_T2") < _game.const_float("PW_BITS_T3"), "the passphrase tiers rise")
	_expect(_game.const_float("BB_GATE_LEAK_HP_1") == 1.0 and _game.const_float("BB_GATE_LEAK_ATK_1") == 1.0, "tier 1 is the old balance of boss 5: nothing changes for a baseline run")
	_expect(_game.const_float("BB_GATE_LEAK_HP_0") < 1.0 and _game.const_float("BB_GATE_LEAK_HP_2") > 1.0 and _game.const_float("BB_GATE_LEAK_HP_3") > _game.const_float("BB_GATE_LEAK_HP_2"), "a tighter database makes Grindvakten weaker, a looser one stronger")
	var fx_rows: Dictionary = {}
	for r: Dictionary in CsvTable.rows("res://data/audio_routes.csv"):
		if r.kind == "fx":
			fx_rows[r.key] = r.target
	for sound in SOUNDS:
		_expect(fx_rows.has("pw_" + sound), "the sound %s has its route fx,pw_%s" % [sound, sound])
	_expect(not _first_row("res://data/audio_routes.csv", "key", MODE).is_empty(), "the mode has a music route")
	_expect(not _first_row("res://data/audio_routes.csv", "key", "mini:" + MODE).is_empty(), "and its own start sound (mini:mini_pw)")
	for key in TEXTS:
		_expect(Loc.has(key), "the text %s exists" % key)
	for entry: Array in NUMBERED:
		for i in int(entry[1]):
			var key := "%s%d" % [entry[0], i + int(entry[2])]
			_expect(Loc.has(key), "the text %s exists" % key)
	_expect(Loc.has("mini_pw_def_free") and Loc.text("mini_pw_def_free").length() <= 6, "the free price fits beside the icon of a plate")
	var steps: Array = CsvTable.rows("res://data/quest_steps.csv").filter(func(r: Dictionary) -> bool: return r.quest == "h").map(func(r: Dictionary) -> String: return r.step)
	_expect(steps == ["brief", "screen", "captcha", "pw", "beat"], "the hack quest has the step pw between the CAPTCHA and the boss (%s)" % str(steps))


func _first_row(path: String, key: String, value: String) -> Dictionary:
	for row: Dictionary in CsvTable.rows(path):
		if String(row.get(key, "")) == value:
			return row
	return {}


# ---- part 2: the rules ----

func _check_rules() -> void:
	var number := _const()
	# the passphrase
	var bits: float = _pass_script.bits_of(["kabelkorv", "gurkmoped", "pastaflakt", "turboskrivare"])
	_expect(bits == 68.0, "bits add up (68, got %s)" % bits)
	_expect(_pass_script.bits_of([]) == 0.0 and _pass_script.bits_of(["losenord"]) == 1.0, "no words are no bits, and a word counts its own")
	_expect(_pass_script.tier_of(15.9, number) == 0 and _pass_script.tier_of(16.0, number) == 1 and _pass_script.tier_of(32.0, number) == 2 and _pass_script.tier_of(48.0, number) == 3, "the tiers change at PW_BITS_T1, T2 and T3")
	_expect(_pass_script.crack_sec(48.0, number) == 12.0 and _pass_script.holds(48.0, number) and not _pass_script.holds(47.0, number), "a Starkt passphrase holds out at the cracker's limit, 47 bits does not")
	_expect(_pass_script.salt_for(0, number) == 0 and _pass_script.salt_for(3, number) == 3 and _pass_script.salt_for(9, number) == 3, "the free Saltkar follow the tier")
	# the messages
	for seed_value in SEEDS:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var run: Array[Dictionary] = _mail_script.pick(rng, number)
		var fakes := run.filter(func(r: Dictionary) -> bool: return r.fake).size()
		var ids: Dictionary = {}
		for r in run:
			ids[r.id] = true
		_expect(run.size() == _game.const_int("PW_MAILS") and fakes == _game.const_int("PW_MAIL_FAKES") and ids.size() == run.size(), "seed %d: a run of %d messages, %d of them fake, none twice" % [seed_value, run.size(), fakes])
		var again := RandomNumberGenerator.new()
		again.seed = seed_value
		_expect(_mail_script.pick(again, number).map(func(r: Dictionary) -> String: return r.id) == run.map(func(r: Dictionary) -> String: return r.id), "seed %d: the same seed gives the same messages" % seed_value)
	_expect(_mail_script.right({"fake": true}, true) and not _mail_script.right({"fake": true}, false) and _mail_script.right({"fake": false}, false), "marking a message right is the same as its truth")
	_expect(_mail_script.unlocks(4, number) and _mail_script.unlocks(5, number) and not _mail_script.unlocks(3, number), "four right of five unlock Modkoll")
	_expect(not _mail_script.unlocks(_game.const_int("PW_MAIL_FAKES"), number), "marking every message fake does not unlock it")
	# the field
	var sim: RefCounted = _new_sim(2, false)
	_expect(sim.credits == _game.const_float("PW_CREDITS_START") and sim.free_salt == 2, "the field starts with the bandwidth and the free Saltkar")
	_expect(sim.place("salt", Vector2i(0, 0)) and sim.credits == _game.const_float("PW_CREDITS_START") and sim.free_salt == 1, "a free Saltkar costs no bandwidth")
	_expect(sim.place_error("salt", Vector2i(0, 0)) == "taken" and sim.place_error("salt", Vector2i(8, 0)) == "bounds" and sim.place_error("salt", Vector2i(0, 4)) == "bounds", "a taken cell and the edges refuse")
	_expect(sim.place_error("badge", Vector2i(1, 0)) == "locked" and not sim.place("badge", Vector2i(1, 0)), "Modkoll is locked without the messages")
	_expect(sim.place("rate", Vector2i(1, 1)) and is_equal_approx(sim.credits, _game.const_float("PW_CREDITS_START") - 3.0), "a Fartspärr costs its 3")
	_expect(sim.place_error("gate", Vector2i(2, 1)) == "poor" or sim.place("gate", Vector2i(2, 1)), "a gate is paid for or refused as too poor (credits %s)" % sim.credits)
	var before: float = sim.credits
	_expect(not sim.remove(Vector2i(1, 1)), "a defence cannot be taken away the moment it is placed (the guard time)")
	sim.step(_game.const_float("PW_REMOVE_GUARD_SEC") + 0.1)
	_expect(sim.remove(Vector2i(1, 1)) and is_equal_approx(sim.credits, before + 1.5), "afterwards it can, and half the price comes back")
	_expect(sim.remove(Vector2i(0, 0)) and sim.free_salt == 2, "a free Saltkar goes back to the stock")
	var unlocked: RefCounted = _new_sim(0, true)
	_expect(unlocked.place_error("badge", Vector2i(1, 0)) == "", "Modkoll can be placed once the messages unlocked it")
	_expect(_sim_script.tier_of(8.0, number) == 0 and _sim_script.tier_of(8.5, number) == 1 and _sim_script.tier_of(25.0, number) == 1 and _sim_script.tier_of(26.0, number) == 2 and _sim_script.tier_of(55.0, number) == 2 and _sim_script.tier_of(56.0, number) == 3, "the leak's tiers change at 8, 25 and 55 percent")
	# nothing placed: the whole database leaks
	var empty: RefCounted = _new_sim(0, false)
	empty.start()
	var guard := 0
	while not empty.done and guard < 20000:
		empty.step(0.05)
		guard += 1
	_expect(empty.done and empty.leak >= 99.0 and empty.result().tier == 3, "with no defence at all the database is gone (%.1f %%)" % empty.leak)
	# the same run twice
	var a: Dictionary = _bot_script.play(_new_sim(2, true), _bot_script.new(10.0, 0.4, true))
	var b: Dictionary = _bot_script.play(_new_sim(2, true), _bot_script.new(10.0, 0.4, true))
	_expect(a.leak == b.leak and a.kills == b.kills, "the same player gets the same result twice: the sim has no dice (%s, %s)" % [a.leak, b.leak])
	# the kinds of event the sim reports have routes (checked in the data part by name); a short run reports them all
	var kinds: Dictionary = {}
	var probe: RefCounted = _new_sim(3, true)
	var bot: RefCounted = _bot_script.new(10.0, 0.4, true)
	bot.act(probe, 0.0)
	probe.start()
	while not probe.done and probe.time < 400.0:
		bot.act(probe, 0.05)
		probe.step(0.05)
		for event: Dictionary in probe.events:
			kinds[String(event.kind)] = true
		probe.events.clear()
	for kind in ["place", "spawn", "hit", "kill", "wave", "done"]:
		_expect(kinds.has(kind), "a run reports %s" % kind)


# ---- part 3: the play ----

func _play(salt: int, badge: bool, lead: float, smart: bool) -> Dictionary:
	return _bot_script.play(_new_sim(salt, badge), _bot_script.new(lead, 0.4, smart))


func _check_play() -> void:
	var worst := _play(3, true, 10.0, false)
	for salt in [0, 1, 2, 3]:
		for badge in [true, false]:
			var careless := _play(salt, badge, 10.0, false)
			_expect(int(careless.tier) >= 2, "a player who has not understood the cells never holds the database (salt %d, Modkoll %s: %.1f %%, tier %d)" % [salt, badge, careless.leak, careless.tier])
			var sharp := _play(salt, badge, 10.0, true)
			_expect(float(sharp.leak) < float(careless.leak), "a sharp player does better than a careless one (salt %d, Modkoll %s: %.1f < %.1f)" % [salt, badge, sharp.leak, careless.leak])
	_expect(int(_play(3, true, 10.0, true).tier) <= 1 and int(_play(1, true, 10.0, true).tier) <= 1, "a sharp player with Modkoll and a Saltkar or three holds the database (tier 1 or better)")
	_expect(int(_play(3, true, 10.0, true).tier) == 0, "and with three Saltkar and Modkoll it is Tät")
	_expect(int(_play(0, false, 10.0, true).tier) <= 2, "a sharp player with no help from step 1 still has a Stor läcka at worst")
	var best_gap := 0.0
	for salt in [0, 1, 2, 3]:
		var with_badge := float(_play(salt, true, 10.0, true).leak)
		var without := float(_play(salt, false, 10.0, true).leak)
		_expect(with_badge <= without, "Modkoll never makes it worse (salt %d: %.1f <= %.1f)" % [salt, with_badge, without])
		best_gap = maxf(best_gap, without - with_badge)
	_expect(best_gap >= 5.0, "and it matters (up to %.1f points of leak)" % best_gap)
	_expect(float(_play(3, true, 10.0, true).leak) < float(_play(0, false, 10.0, true).leak), "the rewards of step 1 together make a real difference to the same player")
	_expect(float(worst.leak) < 100.0 and int(worst.kills) > 0, "even a careless player kills some attackers")


# ---- part 4: the real Main ----

func _check_main() -> void:
	_profile.new_game()
	_save.new_game()
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await _frames(3)
	var session: Node = get_first_node_in_group(&"session")
	_listen()
	var likes: int = _profile.likes
	var points: int = _profile.points
	_profile.set_hp(_profile.max_hp - 3)
	var hp: int = _profile.hp
	var keys: Node = _main.get_node("DebugKeys")
	_expect(keys.run(&"pw"), "F1 starts the password mini-game on a quiet overworld")
	_expect(await _until(func() -> bool: return _encounters._banner.visible, 3.0) and _encounters._banner.text == Loc.text("mini_pw_boot"), "the transition reads the boot line (%s)" % _encounters._banner.text)
	var mode := await _mode()
	if mode == null:
		return
	_expect(mode.is_in_group(&"no_pause") and mode.get_node("..") == _main.get_node("ModeHost"), "it is in the group no_pause, in the ModeHost like every mode")
	_expect(mode.phase == 0 and mode.first_clear and mode.sim == null, "it opens on the first card, for the first time, with no field yet")
	# a card waits for A (and not at once: the guard time)
	await _frames(3)
	await _press(&"btn_a")
	_expect(mode.phase == 0, "a press at once does not skip the card")
	await _frames(30)
	await _press(&"btn_a")
	await _frames(2)
	_expect(mode.phase == 1 and mode.mails.size() == _game.const_int("PW_MAILS"), "A goes on to the messages, five of them")
	# the pause box and the flee that pays nothing
	await _flick(&"btn_pause")
	await _frames(2)
	_expect(_dialogue.active and _box_text() == Loc.text("mini_pw_pause") and not paused, "the pause key opens the console's own box and the tree runs on (%s)" % _box_text())
	await _answer(0)
	_expect(await _until(func() -> bool: return not _dialogue.active, 3.0) and mode.phase == 1, "Fortsätt goes on where it was, and its A does not answer the message (phase %d)" % mode.phase)
	await _frames(30)
	await _press(&"btn_pause")
	await _frames(2)
	await _answer(1)
	_expect(await _until(func() -> bool: return _dialogue.active and _box_text() == Loc.text("mini_pw_off_sure"), 3.0), "Logga ut asks once more (%s)" % _box_text())
	await _answer(0)
	_expect(await _until(func() -> bool: return _resolved.size() == 1, 5.0), "answering Ja ends the encounter")
	if _resolved.size() == 1:
		var result: Dictionary = _resolved[0][1]
		var rewards: Dictionary = _resolved[0][2]
		_expect(rewards.outcome == "flee" and rewards.likes == 0 and rewards.points == 0 and not rewards.respawn, "as a flee that pays and costs nothing (%s)" % str(rewards))
		_expect(int(result.leak_tier) == 3 and int(result.leak_pct) == 100, "and counts as the worst leak (%s)" % str(result))
	await _settle()
	_expect(_profile.likes == likes and _profile.points == points and _profile.hp == hp, "Likes, inlägg and HP are as they were")
	_expect(not _profile.has_flag("mini_pw_p1_clear") and not _profile.has_flag("hack_pw_done"), "the page is not cleared and no act flag is set (the act does not run)")
	# step 1 by the controls: the messages answered by their tells, the passphrase picked, the cracker run, the choice made
	_encounters.start({"kind": "mini", "mini_id": "MINI_PW", "seed": 7})
	mode = await _mode_any()
	if mode == null:
		return
	_expect(mode.phase == 0, "a fresh run starts on the card")
	mode.input_source = _scripted
	await _tap_a()
	for i in mode.mails.size():
		_expect(mode.phase == 1, "message %d is on the screen" % (i + 1))
		if bool(mode.mails[i].fake):
			await _tap({"nav": Vector2i.RIGHT})
		await _tap({"a": true})
		_expect(mode.phase == 2, "its answer box shows")
		await _tap_a()
	_expect(mode.phase == 3 and mode.mails_right == mode.mails.size(), "all five sorted right (%d)" % mode.mails_right)
	await _tap_a()
	_expect(mode.phase == 4, "the passphrase screen follows")
	var words: Array = _pass_script.words()
	var want: Array[String] = ["turboskrivare", "gurkmoped", "pastaflakt", "kabelkorv"]
	var at := 0
	for id in want:
		var index := 0
		for i in words.size():
			if words[i].id == id:
				index = i
		while at < index:
			await _tap({"nav": Vector2i.DOWN})
			at += 1
		await _tap({"a": true})
	_expect(mode.picks == want, "four words picked with A (%s)" % str(mode.picks))
	await _tap({"b": true})
	_expect(mode.picks.size() == 3, "B takes the last one away")
	await _tap({"nav": Vector2i.UP})
	await _tap({"a": true})
	_expect(mode.picks.size() == 4, "and A on its word in the bank adds it again")
	_expect(mode.phase == 4 and mode._word_cursor == words.size(), "the cursor then waits on Testa")
	await _tap({"a": true})
	_expect(mode.phase == 5, "Testa runs the cracker")
	mode.input_source = Callable()
	Engine.time_scale = 8.0
	_expect(await _until(func() -> bool: return _dialogue.asking, 12.0), "when the cracker is through the console asks Behålla lösenfrasen?")
	Engine.time_scale = 1.0
	_expect(not mode._crack_cracked, "a Starkt passphrase holds out against the cracker")
	await _answer(0)
	_expect(await _until(func() -> bool: return mode.phase == 6, 3.0) and mode.pass_tier == 3 and mode.badge_open, "Behåll goes on to step 2 with a Starkt passphrase and Modkoll open")
	mode.input_source = _scripted
	await _tap_a()
	_expect(mode.phase == 7 and mode.sim != null and mode.sim.free_salt == 3 and mode.sim.badge_unlocked, "the field opens with three free Saltkar and Modkoll")
	# the field by the controls: a placement, a refusal, the plate changing, the cursor held in the field
	await _tap({"nav": Vector2i.RIGHT})
	_expect(mode.cursor == Vector2i(4, 1), "the cross moves the cursor")
	await _tap({"a": true})
	_expect(mode.sim.defences.has(Vector2i(4, 1)) and mode.sim.free_salt == 2, "A places a free Saltkar")
	await _tap({"b": true})
	_expect(mode.selected == 1, "B changes to the next defence")
	for i in 6:
		await _tap({"nav": Vector2i.RIGHT})
	_expect(mode.cursor.x == 8, "the cursor can go to the database before the attack (the start)")
	# Step 2 to the report with the bot placing, at speed
	var bot: RefCounted = _bot_script.new(10.0, 0.4, true)
	_prepare(bot, mode.sim)
	mode.cursor = Vector2i(8, 1)
	await _tap({"a": true})
	_expect(mode.phase == PHASE_PLAY, "A on the database starts the attack")
	mode.input_source = Callable()
	await _play_out(mode, bot)
	_expect(mode.phase == PHASE_REPORT and mode.sim.done, "the attack runs to the report")
	var leak_tier: int = mode.sim.result().tier
	_expect(leak_tier <= 1, "a sharp player's database held (tier %d, %.1f %%)" % [leak_tier, mode.sim.leak])
	await _frames(120)
	mode.input_source = _scripted
	await _tap({"a": true}, 10)
	_expect(await _until(func() -> bool: return _resolved.size() == 2, 5.0), "A on the report ends the encounter")
	if _resolved.size() == 2:
		var rewards: Dictionary = _resolved[1][2]
		_expect(rewards.outcome == "clear" and rewards.likes == _game.const_int("PW_CLEAR_LIKES") and rewards.points == _game.const_int("PW_CLEAR_POINTS"), "the first clear pays PW_CLEAR_LIKES and PW_CLEAR_POINTS (%s)" % str(rewards))
		_expect(int(_resolved[1][1].leak_tier) == leak_tier and int(_resolved[1][1].pass_tier) == 3 and _resolved[1][1].badge == true and int(_resolved[1][1].mails_right) == 5, "and the result carries the tiers and the messages (%s)" % str(_resolved[1][1]))
	await _settle()
	var rank: int = _profile.rank
	_expect(_profile.likes == likes + _game.const_int("PW_CLEAR_LIKES") and _profile.points == points + _game.const_int("PW_CLEAR_POINTS"), "into the profile (%d, %d)" % [_profile.likes, _profile.points])
	_expect(_profile.hp == hp or _profile.hp == _profile.max_hp, "with the HP untouched, unless the inlägg ranked the player up, which heals as always (%d)" % _profile.hp)
	_expect(_profile.has_flag("mini_pw_p1_clear"), "the flag mini_pw_p1_clear is set")
	var records: Dictionary = session.mini_games.records
	_expect(records.has("mini_pw:p1") and int(records["mini_pw:p1"].clears) == 1, "and the record is kept (%s)" % str(records))
	var saved := _saved()
	_expect(saved.has("minigames") and saved.minigames.has("mini_pw:p1") and saved.get("flags", {}).get("mini_pw_p1_clear") == true, "the autosave holds the record and the flag")
	_expect(not _profile.has_flag("hack_pw_done"), "and still no act flag: the act did not run")
	# a replay by Shift+F1 (step 2 at once) pays nothing
	likes = _profile.likes
	points = _profile.points
	_expect(keys.run(&"pw", true), "Shift+F1 starts step 2 at once")
	mode = await _mode_any()
	if mode == null:
		return
	await _frames(3)
	_expect(mode.phase == 6 and mode.badge_open and mode.pass_tier == 2 and not mode.first_clear, "on the second card, with Modkoll open and an Okej passphrase, no longer the first clear")
	mode.input_source = _scripted
	await _tap_a()
	_expect(mode.phase == 7 and mode.sim.free_salt == _game.const_int("PW_SALT_T2"), "the field has the Okej passphrase's Saltkar")
	await _tap({"pause": true})
	await _frames(2)
	await _answer(1)
	await _until(func() -> bool: return _dialogue.active and _box_text() == Loc.text("mini_pw_off_sure"), 3.0)
	await _answer(0)
	_expect(await _until(func() -> bool: return _resolved.size() == 3, 5.0), "leaving ends it")
	await _settle()
	_expect(_profile.likes == likes and _profile.points == points, "a flee pays nothing again")
	# a replay to the end pays nothing
	_encounters.start({"kind": "mini", "mini_id": "MINI_PW", "step": 2, "pass_tier": 3})
	mode = await _mode_any()
	if mode == null:
		return
	mode.input_source = _scripted
	await _tap_a()
	var again: RefCounted = _bot_script.new(10.0, 0.4, true)
	_prepare(again, mode.sim)
	mode.cursor = Vector2i(8, 1)
	await _tap({"a": true})
	mode.input_source = Callable()
	await _play_out(mode, again)
	await _frames(120)
	mode.input_source = _scripted
	await _tap({"a": true}, 10)
	_expect(await _until(func() -> bool: return _resolved.size() == 4, 5.0), "a replay ends too")
	if _resolved.size() == 4:
		var rewards: Dictionary = _resolved[3][2]
		_expect(rewards.outcome == "clear" and rewards.likes == 0 and rewards.points == 0, "and pays nothing (%s)" % str(rewards))
	await _settle()
	_expect(int(session.mini_games.records["mini_pw:p1"].clears) == 2, "but the record counts the clear")
	_expect(rank == _profile.rank, "and the rank is the same")
	# Grindvakten's numbers by the leak
	var gate_script: GDScript = load("res://scripts/modes/battle_rules.gd")
	var base_hp := 0
	var base_atk := 0.0
	var hp_by: Array[int] = []
	var atk_by: Array[float] = []
	for tier in [-1, 0, 1, 2, 3]:
		var rules: RefCounted = gate_script.new()
		var flags: Dictionary = {}
		if tier >= 0:
			flags["hack_leak_%d" % tier] = true
		rules.setup({"enemy_id": "boss_gate", "level": 1, "flags": flags})
		if tier == -1:
			base_hp = rules.e_max_hp
			base_atk = rules.e_atk
		hp_by.append(rules.e_max_hp)
		atk_by.append(rules.e_atk)
		var intro: Array = rules.intro_events()
		var has_line := intro.any(func(e: Dictionary) -> bool: return str(e.get("keys", "")).contains("boss_gate_leak_"))
		_expect(has_line == (tier >= 0), "Grindvakten's opening has the leak line only when the mini-game was played (tier %d)" % tier)
	_expect(hp_by[2] == base_hp and is_equal_approx(atk_by[2], base_atk), "tier 1 and no mini-game are the same: his baseline (%d, %s)" % [base_hp, base_atk])
	_expect(hp_by[1] < hp_by[2] and hp_by[3] > hp_by[2] and hp_by[4] > hp_by[3], "his HP rises with the leak (%s)" % str(hp_by))
	_expect(atk_by[1] < atk_by[2] and atk_by[3] > atk_by[2] and atk_by[4] > atk_by[3], "and so do his hits (%s)" % str(atk_by))
	await _quit_main()


# ---- part 5: the act ----

func _check_act() -> void:
	_profile.new_game()
	_save.new_game()
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await _frames(3)
	_resolved.clear()
	_listen()
	var ow: Node = _main.get_node("ModeHost").get_child(0)
	var act: Node = _main.get_node("HackAct")
	for boss in [1, 2, 3, 4]:
		_profile.set_flag("boss_%d" % boss)
	_profile.set_flag("crysis_open")
	_profile.set_flag("item_key_turbostol")
	_profile.set_flag("hack_on")
	_profile.set_flag("hack_briefed")
	var hack_script: GDScript = load("res://scripts/hack_act.gd")
	# before the CAPTCHA: S5 is boarded, no raid
	ow.start("S1", Vector2i(3, 9), Vector2i.UP)
	await _frames(3)
	_expect(not hack_script.raid_due(), "no raid is owed while S5's front is shut")
	_expect(hack_script.leak_tier() == -1, "and no leak is on the save")
	# the front opens: the first step into S5 is the raid
	_profile.set_flag("hack_s5_open")
	_expect(hack_script.raid_due(), "with the front open and the mini-game not played the raid is owed")
	ow.start("S5", Vector2i(4, 1), Vector2i.UP)
	_expect(await _until(func() -> bool: return _dialogue.active, 3.0) and String(_dialogue._box._text.text).begins_with("Grindvaktens adminkonsol"), "the first step into S5 starts the raid with its first box (%s)" % String(_dialogue._box._text.text).replace("\n", "|"))
	await _close_dialogue()
	_expect(await _until(func() -> bool: return _encounters.running, 3.0), "three boxes later the mini-game starts")
	var mode := await _mode_any()
	if mode == null:
		return
	_expect(_encounters._banner.text == Loc.text("mini_pw_boot") or mode.phase == 0, "with its boot line")
	# leave at once: a flee is the worst leak and counts as played
	mode.input_source = _scripted
	await _frames(3)
	await _tap({"pause": true})
	await _frames(2)
	await _answer(1)
	await _until(func() -> bool: return _dialogue.active and _box_text() == Loc.text("mini_pw_off_sure"), 3.0)
	await _answer(0)
	_expect(await _until(func() -> bool: return _resolved.size() == 1 and not _encounters.running, 6.0), "Logga ut ends it")
	await _frames(5)
	_expect(_profile.has_flag("hack_pw_done") and _profile.has_flag("hack_leak_3") and hack_script.leak_tier() == 3, "a flee sets hack_pw_done and the worst leak (tier %d)" % hack_script.leak_tier())
	for tier in [0, 1, 2]:
		_expect(not _profile.has_flag("hack_leak_%d" % tier), "and no other tier (%d)" % tier)
	_expect(not hack_script.raid_due(), "no second raid is owed")
	_expect(await _until(func() -> bool: return _dialogue.active, 4.0) and String(_dialogue._box._text.text).begins_with("Hela registret läckte"), "the overworld says what the leak was (%s)" % String(_dialogue._box._text.text).replace("\n", "|"))
	await _close_dialogue()
	_expect(_saved().get("flags", {}).get("hack_leak_3") == true, "the save holds the leak")
	# a second step into S5 starts nothing
	ow.start("S1", Vector2i(3, 9), Vector2i.UP)
	await _frames(3)
	ow.start("S5", Vector2i(4, 1), Vector2i.UP)
	await _frames(60)
	_expect(not _dialogue.active and not _encounters.running, "walking into S5 again starts nothing")
	# a played run replaces the tier: the sharp player's leak is the one on the save
	_profile.set_flag("hack_pw_done", false)
	_profile.set_flag("hack_leak_3", false)
	ow.start("S1", Vector2i(3, 9), Vector2i.UP)
	await _frames(3)
	ow.start("S5", Vector2i(4, 1), Vector2i.UP)
	await _until(func() -> bool: return _dialogue.active, 3.0)
	await _close_dialogue()
	await _until(func() -> bool: return _encounters.running, 3.0)
	mode = await _mode_any()
	if mode == null:
		return
	mode.input_source = _scripted
	await _tap_a()
	for i in mode.mails.size():
		if bool(mode.mails[i].fake):
			await _tap({"nav": Vector2i.RIGHT})
		await _tap({"a": true})
		await _tap_a()
	await _tap_a()
	var words: Array = _pass_script.words()
	var at := 0
	for id in ["turboskrivare", "gurkmoped", "pastaflakt", "kabelkorv"]:
		var index := 0
		for i in words.size():
			if words[i].id == id:
				index = i
		while at < index:
			await _tap({"nav": Vector2i.DOWN})
			at += 1
		await _tap({"a": true})
	await _tap({"a": true})
	mode.input_source = Callable()
	Engine.time_scale = 8.0
	await _until(func() -> bool: return _dialogue.asking, 12.0)
	Engine.time_scale = 1.0
	await _answer(0)
	await _until(func() -> bool: return mode.phase == 6, 3.0)
	mode.input_source = _scripted
	await _tap_a()
	var bot: RefCounted = _bot_script.new(10.0, 0.4, true)
	_prepare(bot, mode.sim)
	mode.cursor = Vector2i(8, 1)
	await _tap({"a": true})
	mode.input_source = Callable()
	await _play_out(mode, bot)
	var tier: int = mode.sim.result().tier
	await _frames(120)
	mode.input_source = _scripted
	await _tap({"a": true}, 10)
	await _until(func() -> bool: return not _encounters.running, 6.0)
	await _frames(5)
	_expect(_profile.has_flag("hack_pw_done") and hack_script.leak_tier() == tier and tier <= 1, "a played run leaves its own leak on the save (tier %d)" % tier)
	_expect(_profile.has_flag("mini_pw_p1_clear"), "and the first clear's flag")
	await _until(func() -> bool: return _dialogue.active, 4.0)
	await _close_dialogue()
	# the boss reads the flag from the save through the real encounter's context
	_expect(_encounters.make_ctx({"kind": "boss", "stage_id": "B5", "mode": "battle", "enemy_id": "boss_gate", "level": 1}).flags.get("hack_leak_%d" % tier, false) == true, "boss 5's context carries the leak flag")
	await _quit_main()


# ---- helpers ----

## Collects the encounters' results in `_resolved`; one connection however many parts ask (two lambdas would count every result twice).
func _listen() -> void:
	if not _encounters.resolved.is_connected(_on_resolved):
		_encounters.resolved.connect(_on_resolved)


func _on_resolved(plan: Dictionary, result: Dictionary, rewards: Dictionary) -> void:
	_resolved.append([plan, result, rewards])


func _scripted() -> Dictionary:
	if _script_queue.is_empty():
		return {"nav": Vector2i.ZERO, "a": false, "b": false, "pause": false, "hold_a": false}
	return _script_queue.pop_front()


var _script_queue: Array[Dictionary] = []


## A on a card or an answer box: they ignore A for a moment so a press that skipped the last screen does not skip this one too.
func _tap_a() -> void:
	await _frames(26)
	await _tap({"a": true})


## The bot's opening placings before the attack starts, as `PwBot.play` makes them.
func _prepare(bot: RefCounted, sim: RefCounted) -> void:
	bot.act(sim, 0.0)
	for i in 40:
		bot.act(sim, 1.0)


## The attack at eight times the speed with the bot acting by the sim's own clock, until the report.
func _play_out(mode: Node, bot: RefCounted) -> void:
	Engine.time_scale = 8.0
	var last: float = mode.sim.time
	var end := _clock.seconds + 240.0
	while mode.phase != PHASE_REPORT and _clock.seconds < end:
		await physics_frame
		var now: float = mode.sim.time
		bot.act(mode.sim, now - last)
		last = now
	Engine.time_scale = 1.0


## One press for the mode's `input_source`: it is read once a frame, so the call waits until it has been read, then `after` more frames pass.
func _tap(buttons: Dictionary, after := 4) -> void:
	var full := {"nav": Vector2i.ZERO, "a": false, "b": false, "pause": false, "hold_a": false}
	full.merge(buttons, true)
	_script_queue.append(full)
	var end := _clock.seconds + 3.0
	while not _script_queue.is_empty() and _clock.seconds < end:
		await process_frame
	_script_queue.clear()
	await _frames(after)


func _mode() -> Node:
	var ok := await _until(func() -> bool: return _encounters.mode_node != null and not _encounters._holding_line, 6.0)
	_expect(ok, "the mini-game mode starts")
	return _encounters.mode_node if ok else null


func _mode_any() -> Node:
	return await _mode()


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


## Reads boxes until the dialogue is closed.
func _close_dialogue() -> void:
	var guard := 0
	while _dialogue.active and guard < 40:
		await _press(&"btn_a")
		guard += 1
	await _frames(2)


func _quit_main() -> void:
	if _main != null:
		_main.queue_free()
		_main = null
	await _frames(3)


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
