extends SceneTree
## Headless S6 check: Likes, Points, rank, HUD, Kaffemaskin, gates and the save. Run:
##   godot --headless --fixed-fps 60 --path . --script res://tools/check_s6.gd
## Part 1 checks the rank table against docs/GDD-systems.md and the rules of `Profile`. Part 2 writes, reads and mangles a
## save file; a second Godot process then loads what this one wrote ("survives a reload"). Part 3 plays the real overworld
## through `Session` with real input: autosave on events, gates that open on a boss or a rank, hazards, the Kaffemaskin, the
## HUD, and Continue. The checks use their own save file (user://check_s6*.json) and never touch the player's.
## Prints "S6 CHECK PASS" (exit 0), or every failure (exit 1). Waits count game seconds, so --fixed-fps is optional.

## Sums the process delta; without --fixed-fps a headless frame is not 1/60 s.
class Clock extends Node:
	var seconds := 0.0

	func _process(delta: float) -> void:
		seconds += delta


const GDD_SYSTEMS := "res://docs/GDD-systems.md"
const RANK_NAMES: Array[String] = ["Nybörjare", "Medlem", "Veteran", "Hedersmedlem", "Entusiast", "Legend"]
const SAVE_PATH := "user://check_s6.json"
const PERSIST_PATH := "user://check_s6_persist.json"
const TEXT_KEYS: Array[String] = [
	"ui_hud_hp", "ui_hud_invincible", "ui_points", "ui_save_toast", "ui_rank_up_title", "ui_rank_up_body", "ui_coffee_use",
	"ui_rank_1", "ui_rank_2", "ui_rank_3", "ui_rank_4", "ui_rank_5", "ui_rank_6",
]

var _failures: PackedStringArray = []
var _clock := Clock.new()
var _profile: Node
var _save: Node
var _game: Node
var _dialogue: Node
var _ow: Node
var _events: Array = []


func _initialize() -> void:
	root.add_child(_clock)
	await process_frame  # autoload _ready() has run after the first frame
	TranslationServer.set_locale("sv")
	_game = root.get_node("Game")
	_profile = root.get_node("Profile")
	_save = root.get_node("Save")
	_dialogue = root.get_node("Dialogue")
	if OS.get_cmdline_user_args().has("--verify-persist"):
		_verify_persist()
		return
	_save.path = SAVE_PATH
	_cleanup()
	_check_data()
	_check_rules()
	await _check_save()
	await _check_session()
	_cleanup()
	if _failures.is_empty():
		print("S6 CHECK PASS")
		quit(0)
	else:
		for f in _failures:
			printerr("S6 CHECK FAIL: ", f)
		quit(1)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)


# ---- part 1: data and rules ----

func _check_data() -> void:
	for key in TEXT_KEYS:
		_expect(Loc.has(key), "text key %s exists" % key)
	# Every gate atom in doors.csv is one that Profile.gate_check answers.
	var atoms := 0
	for row in CsvTable.rows("res://data/doors.csv"):
		for atom in String(row.gate).split("+", false):
			atoms += 1
			var kind := atom.get_slice(":", 0)
			var arg := atom.get_slice(":", 1)
			_expect(kind in ["boss", "rank", "flag"], "door %s %s,%s: gate atom '%s' has a known kind" % [row.room, row.col, row.row, atom])
			if kind == "rank":
				_expect(_game.constants.has(arg), "gate atom '%s' names a constant of constants.csv" % atom)
	_expect(atoms == 8, "doors.csv holds 8 gate atoms (%d)" % atoms)
	# The rank table of GDD-systems section 2: Points, max HP, ATK, DEF per rank.
	var table := _gdd_ranks()
	_expect(table.size() == 6, "GDD-systems section 2 lists 6 ranks (%d)" % table.size())
	for i in table.size():
		var want: Dictionary = table[i]
		_profile.new_game()
		_profile.points = want.points
		_expect(_profile.rank == i, "%d Points is rank %d (%d)" % [want.points, i, _profile.rank])
		_expect(_profile.threshold(i) == want.points, "rank %d starts at %d Points (%d)" % [i, want.points, _profile.threshold(i)])
		_expect(_profile.max_hp == want.hp, "rank %d has %d max HP (%d)" % [i, want.hp, _profile.max_hp])
		_expect(_profile.atk == want.atk, "rank %d has ATK %d (%d)" % [i, want.atk, _profile.atk])
		_expect(_profile.def == want.def, "rank %d has DEF %d (%d)" % [i, want.def, _profile.def])
		_expect(_profile.rank_name() == want.name, "rank %d is called %s (%s)" % [i, want.name, _profile.rank_name()])
		if want.points > 0:
			_profile.points = want.points - 1
			_expect(_profile.rank == i - 1, "%d Points is still rank %d" % [want.points - 1, i - 1])


## | Medlem | 100 | 35 | 9 | 2 | haggling |
func _gdd_ranks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rx := RegEx.create_from_string("^\\| (\\S+) \\| ([\\d,]+) \\| (\\d+) \\| (\\d+) \\| (\\d+) \\|")
	for line in FileAccess.get_file_as_string(GDD_SYSTEMS).split("\n"):
		var m := rx.search(line)
		if m != null and m.get_string(1) in RANK_NAMES:
			out.append({"name": m.get_string(1), "points": m.get_string(2).replace(",", "").to_int(), "hp": m.get_string(3).to_int(), "atk": m.get_string(4).to_int(), "def": m.get_string(5).to_int()})
	return out


func _check_rules() -> void:
	var p := _profile
	var got := _record(p)
	# a new game
	p.new_game()
	_expect(p.likes == _game.const_int("START_LIKES") and p.points == 0 and p.hp == 30 and p.rank == 0, "a new game: 20 Likes, 0 Points, 30 HP, Nybörjare")
	_expect(is_same(_dialogue.flags, p.flags), "Dialogue.flags is the profile's own dictionary")
	# Likes
	p.new_game()
	_expect(p.add_likes(5) == 5 and p.likes == 25, "add_likes(5) gives 25")
	_expect(p.add_likes(-1000) == -25 and p.likes == 0, "Likes never fall below 0, and the call reports what was taken (%d)" % p.likes)
	_expect(p.add_likes(-3) == 0 and p.likes == 0, "taking Likes from nothing changes nothing")
	p.likes = 10
	_expect(not p.spend_likes(11) and p.likes == 10, "spend_likes(11) with 10 Likes takes nothing")
	_expect(p.spend_likes(10) and p.likes == 0, "spend_likes(10) with 10 Likes pays")
	for case in [[100, 25], [7, 1], [0, 0], [400, 60], [240, 60], [239, 59]]:
		p.likes = case[0]
		_expect(p.defeat_likes_loss() == case[1], "a defeat with %d Likes costs %d (%d)" % [case[0], case[1], p.defeat_likes_loss()])
	# Points and the rank-up
	p.new_game()
	p.hp = 5
	_events.clear()
	p.rank_up.connect(_log("rank_up"))
	p.points_changed.connect(_log("points"))
	_expect(p.add_points(99) == 99 and p.rank == 0 and _count("rank_up") == 0 and p.hp == 5, "99 Points is no rank-up")
	_expect(p.add_points(-5) == 0 and p.points == 99, "Points never fall")
	_expect(p.add_points(1) == 1 and p.rank == 1, "100 Points makes Medlem")
	_expect(_count("rank_up") == 1 and _first("rank_up")[1] == 1 and _first("rank_up")[2] == 0, "rank_up(1, 0) fired once")
	_expect(p.hp == 35 and p.max_hp == 35, "a rank-up heals fully, to the new max HP (%d)" % p.hp)
	_events.clear()
	p.add_points(5000)
	_expect(p.rank == 5 and _count("rank_up") == 1 and _first("rank_up")[1] == 5 and _first("rank_up")[2] == 1, "a jump over several ranks emits once, with the rank it ended on")
	_expect(p.points_to_next() == -1, "Legend has no next rank")
	p.points = 150
	_expect(p.points_to_next() == 150, "150 Points is 150 from Veteran (%d)" % p.points_to_next())
	p.rank_up.disconnect(p.rank_up.get_connections()[0].callable)
	p.points_changed.disconnect(p.points_changed.get_connections()[0].callable)
	# HP, hazards, invincibility
	p.new_game()
	_expect(p.hazard(0.1) == 3 and p.hp == 27, "a vent step costs 10% of max HP (3 of 30)")
	p.hp = 2
	_expect(p.hazard(0.1) == 1 and p.hp == 1, "a vent step never takes the last HP")
	_expect(p.hazard(0.1) == 0 and p.hp == 1, "a vent step at 1 HP costs nothing")
	p.hp = 10
	_expect(p.damage(4) == 4 and p.hp == 6 and p.damage(99) == 6 and p.hp == 0, "damage takes HP down to 0")
	p.hp = 10
	p.set_flag(p.FLAG_INVINCIBLE)
	_expect(p.damage(4) == 0 and p.hazard(0.1) == 0 and p.hp == 10, "invincible: damage and hazards become 0")
	p.set_flag(p.FLAG_INVINCIBLE, false)
	p.set_hp(500)
	_expect(p.hp == p.max_hp, "HP stays at most max HP")
	p.gear.hp = 6
	_expect(p.max_hp == 36, "gear HP adds to max HP")
	p.gear.hp = 0
	# results
	p.new_game()
	p.apply_result({"outcome": "win", "hp": 18, "likes_delta": 12, "points_delta": 20})
	_expect(p.hp == 18 and p.likes == 32 and p.points == 20, "apply_result sets HP and adds the deltas")
	p.apply_result({"outcome": "lose", "hp": 0, "likes_delta": -p.defeat_likes_loss(), "points_delta": 0})
	_expect(p.hp == 0 and p.likes == 24, "a defeat result takes a quarter of the Likes (%d)" % p.likes)
	var rest: Dictionary = p.wake_at_rest()
	_expect(p.hp == p.max_hp and rest.room == "S1" and rest.col == 2 and rest.row == 2, "waking up heals and points at the S1 Kaffemaskin")
	# perks
	p.new_game()
	_expect(is_equal_approx(p.chance_mult(), 1.0) and p.stage_lives() == 3, "Nybörjare: encounter chance x1, 3 stage lives")
	p.points = 1400
	_expect(is_equal_approx(p.chance_mult(), 0.8), "Entusiast: encounter chance x0.8 (%f)" % p.chance_mult())
	p.start_repel()
	_expect(is_equal_approx(p.chance_mult(), 0.24) and p.repel_steps == 100, "Repel on top of Entusiast: x0.24")
	_events.clear()
	p.standing_changed.connect(_log("standing"))
	for i in 99:
		p.repel_tick()
	_expect(p.repel_steps == 1 and _count("standing") == 0 and is_equal_approx(p.chance_mult(), 0.24), "Repel lasts REPEL_STEPS steps")
	p.repel_tick()
	_expect(p.repel_steps == 0 and _count("standing") == 1 and is_equal_approx(p.chance_mult(), 0.8), "the last Repel step announces the change")
	p.points = 2200
	_expect(p.stage_lives() == 4, "Legend: one extra stage life")
	p.standing_changed.disconnect(p.standing_changed.get_connections()[0].callable)
	# gates
	p.new_game()
	_expect(not p.gate_check("boss:1") and not p.gate_check("rank:GATE_RANK_STATIONARA") and not p.gate_check("rank:GATE_RANK_KYLNING"), "a new game opens no gate")
	_events.clear()
	p.boss_cleared.connect(_log("boss"))
	p.clear_boss(1)
	p.clear_boss(1)
	_expect(p.gate_check("boss:1") and not p.gate_check("boss:2") and _count("boss") == 1, "boss 1 opens boss:1 once")
	_expect(p.has_flag("boss_1"), "a boss is the flag boss_1")
	p.points = 100
	_expect(p.gate_check("rank:GATE_RANK_STATIONARA") and not p.gate_check("rank:GATE_RANK_KYLNING"), "Medlem opens Stationära datorer, not Kylning")
	p.points = 800
	_expect(p.gate_check("rank:GATE_RANK_KYLNING") and p.gate_check("rank:3") and not p.gate_check("rank:4"), "Hedersmedlem opens Kylning; a plain index works too")
	_expect(not p.gate_check("flag:crysis_gpu"), "an unset flag keeps its gate shut")
	p.set_flag("crysis_gpu")
	_expect(p.gate_check("flag:crysis_gpu"), "a set flag opens its gate")
	_expect(not p.gate_check("nonsense") and not p.gate_check("rank:NO_SUCH_CONSTANT") and not p.gate_check("moon:1"), "an atom nobody knows stays shut")
	p.boss_cleared.disconnect(p.boss_cleared.get_connections()[0].callable)
	_restore(p, got)


## Saves and restores the parts of Profile that later checks must not disturb (only the rules need it).
func _record(p: Node) -> Dictionary:
	return p.to_dict()


func _restore(p: Node, data: Dictionary) -> void:
	p.from_dict(data)


# ---- part 2: the file ----

func _check_save() -> void:
	var p := _profile
	var s := _save
	var payouts := {"news": 2, "help": 1}
	var section_state := {"payouts": payouts.duplicate()}
	s.register("payouts", func() -> Variant: return section_state.payouts, func(value: Variant) -> void: section_state["payouts"] = value if value != null else {})
	_expect(not s.has_save(), "no save yet")
	_expect(not s.load_game() and s.error == s.Problem.MISSING, "loading with no save says MISSING")

	# A game in progress, on a standalone overworld.
	_ow = (load("res://scenes/modes/overworld.tscn") as PackedScene).instantiate()
	root.add_child(_ow)
	await process_frame
	_build_progress(p)
	_ow.start("D2", Vector2i(3, 3), Vector2i.LEFT)
	_ow._collected["p01"] = true
	_expect(s.write(), "write() succeeds")
	var raw := FileAccess.get_file_as_string(s.path)
	_expect(raw.begins_with("{\n\t\"version\": 1"), "the file starts with its version")
	var data: Dictionary = JSON.parse_string(raw)
	for key in ["version", "likes", "points", "hp", "playtime_sec", "flags", "rest", "position", "payouts"]:
		_expect(data.has(key), "the file has the key %s" % key)
	_expect(not FileAccess.file_exists(s.path + s.TMP_SUFFIX), "no temporary file is left behind")
	_expect(data.get("position", {}).get("room") == "D2" and data.get("payouts", {}).get("news") == 2, "position and the registered section are written")

	# Wipe everything, then load.
	_ow.start("S1")
	_ow._collected.clear()
	p.new_game()
	s.new_game()
	_expect(section_state.payouts.is_empty(), "a new game resets the registered section")
	_events.clear()
	s.loaded.connect(_log("loaded"))
	_expect(s.load_game() and s.error == s.Problem.NONE, "load_game() succeeds")
	_expect(_count("loaded") == 1, "loaded fired once")
	_expect_progress(p, "after load_game()")
	_expect(is_same(_dialogue.flags, p.flags) and _dialogue.has_flag("met_stammisen_s1"), "Dialogue.flags is still the profile's dictionary after a load, with the saved flags")
	_expect(section_state.payouts.get("news") == 2 and section_state.payouts.get("help") == 1, "the registered section gets its saved value back")
	_ow.restore(s.position)
	_expect(_ow.room.id == "D2" and _ow.tile == Vector2i(3, 3) and _ow.facing == Vector2i.LEFT, "restore() puts the player back on their tile")
	_expect(_ow.snapshot().collected == ["p01"], "the collected pickups come back")
	s.loaded.disconnect(s.loaded.get_connections()[0].callable)

	# A save from nothing: sections hear null.
	var seen: Array = []
	s.register("later", func() -> Variant: return 7, func(value: Variant) -> void: seen.append(value))
	_expect(s.load_game() and seen == [null], "a section the file lacks is applied with null")
	s._sections.erase("later")

	# Survives a reload: this process writes, a fresh one reads.
	s.path = PERSIST_PATH
	_build_progress(p)
	_ow.start("D2", Vector2i(3, 3), Vector2i.LEFT)
	_ow._collected["p01"] = true
	_expect(s.write(), "write() to the persist file succeeds")
	var output: Array = []
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tools/check_s6.gd", "--", "--verify-persist"], output, true)
	_expect(code == 0 and "S6 PERSIST PASS" in "".join(output), "a second Godot process loads what the first wrote (exit %d: %s)" % [code, "".join(output).strip_edges().get_slice("\n", 0)])
	DirAccess.remove_absolute(PERSIST_PATH)
	s.path = SAVE_PATH

	# A bad file.
	_write_file(SAVE_PATH, "this is not json {")
	_expect(not s.load_game() and s.error == s.Problem.CORRUPT, "garbage is CORRUPT")
	_expect(not s.has_save() and FileAccess.file_exists(SAVE_PATH + s.BAD_SUFFIX), "a corrupt save moves to .bad")
	DirAccess.remove_absolute(SAVE_PATH + s.BAD_SUFFIX)
	_write_file(SAVE_PATH, "[1, 2, 3]")
	_expect(not s.load_game() and s.error == s.Problem.CORRUPT, "JSON that is not a dictionary is CORRUPT")
	DirAccess.remove_absolute(SAVE_PATH + s.BAD_SUFFIX)
	_write_file(SAVE_PATH, JSON.stringify({"version": 99, "likes": 5}))
	_expect(not s.load_game() and s.error == s.Problem.NEWER and s.has_save(), "a save from a newer build is refused and kept")
	_write_file(SAVE_PATH, JSON.stringify({"version": 1, "likes": "lots", "points": -5, "hp": 9999, "flags": [1, 2], "rest": 3, "position": "x", "playtime_sec": null}))
	_expect(s.load_game(), "wrongly typed fields still load")
	_expect(p.likes == 20 and p.points == 0 and p.hp == 30 and p.flags.is_empty() and p.rest.room == "S1" and s.position.is_empty() and p.playtime_sec == 0.0, "wrongly typed fields fall back to the new-game values (likes %d, hp %d)" % [p.likes, p.hp])
	_write_file(SAVE_PATH, JSON.stringify({"version": 1, "likes": -50, "points": 999999, "hp": 0}))
	s.load_game()
	_expect(p.likes == 0 and p.rank == 5 and p.hp == 1, "a hand-edited file is clamped (Likes 0, Legend, 1 HP)")
	# A position that does not exist.
	for bad in [{}, {"room": "ZZ", "col": 3, "row": 3}, {"room": "S1", "col": 0, "row": 0}, {"room": "S1", "col": 99, "row": 4}]:
		_ow.restore(bad)
		_expect(_ow.room.id == "S1" and _ow.tile == Vector2i(3, 9), "restore(%s) falls back to the S1 start" % str(bad))

	# Autosave only while a game runs, and one write per frame.
	DirAccess.remove_absolute(SAVE_PATH)
	p.in_game = false
	s.autosave()
	await process_frame
	await process_frame
	_expect(not s.has_save(), "autosave writes nothing while no game runs")
	p.in_game = true
	_events.clear()
	s.saved.connect(_log("saved"))
	s.autosave()
	s.autosave()
	s.autosave()
	await process_frame
	await process_frame
	_expect(s.has_save() and _count("saved") == 1, "three autosave calls in a frame make one write (%d)" % _count("saved"))
	s.saved.disconnect(s.saved.get_connections()[0].callable)
	p.in_game = false
	s._sections.erase("payouts")
	_ow.queue_free()
	await process_frame
	DirAccess.remove_absolute(SAVE_PATH)


## The state that parts 2 writes and the second process and the loads check.
func _build_progress(p: Node) -> void:
	p.new_game()
	p.likes = 57
	p.points = 640
	p.hp = 20
	p.playtime_sec = 123.5
	p.flags["boss_1"] = true
	p.flags["met_stammisen_s1"] = true
	p.set_rest("D1", 2, 2, Vector2i.UP)
	p.start_repel(40)


func _expect_progress(p: Node, where: String) -> void:
	_expect(p.likes == 57 and p.points == 640 and p.rank == 2, "%s: 57 Likes, 640 Points, Veteran (%d, %d)" % [where, p.likes, p.points])
	_expect(p.hp == 20 and p.max_hp == 40, "%s: 20 of 40 HP (%d)" % [where, p.hp])
	_expect(is_equal_approx(p.playtime_sec, 123.5), "%s: 123.5 s of playtime" % where)
	_expect(p.has_boss(1) and p.has_flag("met_stammisen_s1") and not p.has_boss(2), "%s: the flags are back" % where)
	_expect(p.rest.room == "D1" and int(p.rest.col) == 2 and int(p.rest.row) == 2, "%s: the Kaffemaskin rest point is back" % where)
	_expect(p.repel_steps == 40, "%s: 40 Repel steps are back" % where)


## Second process: nothing from the first one exists here but the file.
func _verify_persist() -> void:
	_save.path = PERSIST_PATH
	_expect(_save.has_save(), "the first process left a save")
	_expect(_save.load_game(), "the save loads in a fresh process")
	_expect_progress(_profile, "fresh process")
	_expect(_save.position.get("room") == "D2" and int(_save.position.get("col")) == 3 and int(_save.position.get("row")) == 3, "fresh process: the position is D2 (3,3)")
	_expect(_save.position.get("collected") == ["p01"], "fresh process: the pickup is still collected")
	_expect(_dialogue.has_flag("met_stammisen_s1"), "fresh process: Dialogue sees the flags")
	if _failures.is_empty():
		print("S6 PERSIST PASS")
		quit(0)
	else:
		for f in _failures:
			printerr("S6 PERSIST FAIL: ", f)
		quit(1)


# ---- part 3: the real game ----

func _check_session() -> void:
	var p := _profile
	var s := _save
	s.path = SAVE_PATH
	DirAccess.remove_absolute(SAVE_PATH)

	# Main starts a game: HUD, Session, a new game in S1 (a headless run always starts fresh).
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	_ow = main.get_node("ModeHost").get_child(0)
	var hud: Control = main.get_node("Ui/Hud")
	_expect(p.in_game and _ow.room.id == "S1" and _ow.tile == Vector2i(3, 9), "Main starts a game in S1")
	_expect(_ow.gate_check.get_object() == p, "the overworld asks Profile about gates")
	_expect(s.has_save(), "the new game is saved at once")
	_expect(hud.visible and hud._band.position == Vector2(0, 2), "the HUD band sits at the top left in S1")
	_expect(hud._likes.text == "20" and hud._points.text == "0 poäng" and hud._hp_numbers.text == "30/30", "the HUD shows 20 Likes, 0 poäng and 30/30 HP (%s, %s, %s)" % [hud._likes.text, hud._points.text, hud._hp_numbers.text])
	_expect(hud._hp_bar.size.x == 48.0 and hud._hp_bar.color == Palette.LIME, "a full HP bar is 48 px and lime")

	# Counters change from events and are on disk a frame later.
	p.add_likes(5)
	p.add_points(30)
	await _frames(2)
	_expect(hud._likes.text == "25" and hud._points.text == "30 poäng", "the HUD follows Likes and Points (%s, %s)" % [hud._likes.text, hud._points.text])
	var data := _saved()
	_expect(data.get("likes") == 25.0 and data.get("points") == 30.0, "a Likes or Points change is autosaved")
	p.hp = 10
	p.hp_changed.emit(10, p.max_hp)
	_expect(hud._hp_numbers.text == "10/30" and hud._hp_bar.size.x == 16.0 and hud._hp_bar.color == Palette.GOLD, "10/30 HP: a 16 px gold bar (%d, %s)" % [int(hud._hp_bar.size.x), hud._hp_numbers.text])
	p.hp = 5
	p.hp_changed.emit(5, p.max_hp)
	_expect(hud._hp_bar.color == Palette.RED and hud._hp_bar.size.x == 8.0, "5/30 HP: a red bar")
	p.heal_full()

	# A door changes the room: autosave and the band moves where S2 has doors in the top row.
	_ow.start("S1", Vector2i(18, 5), Vector2i.RIGHT)
	await _tap(&"btn_right")
	await _wait(0.9)
	await _frames(2)
	_expect(_ow.room.id == "S2" and hud._band.position == Vector2(0, 162), "S2 puts the HUD band at the bottom left")
	_expect(_saved().get("position", {}).get("room") == "S2", "a room change is autosaved")

	# Gates: a boss opens boss:1, a rank opens Stationära datorer, and the padlocks follow at once.
	_ow.start("S2", Vector2i(10, 1), Vector2i.UP)
	var boss_door := Vector2i(10, 0)
	var rank_door := _door_with("S2", "rank:GATE_RANK_STATIONARA")
	_expect(_ow._lock_sprites[boss_door].visible, "the boss gate shows a padlock")
	await _tap(&"btn_up")
	_expect(_ow.room.id == "S2", "a closed boss gate holds the player back")
	p.clear_boss(1)
	_expect(not _ow._lock_sprites[boss_door].visible, "clearing boss 1 removes the padlock without a room change")
	_expect(_ow._lock_sprites[rank_door].visible, "the rank gate still shows a padlock at Nybörjare")
	var banner_before: int = hud._banners.size()
	p.add_points(100)
	_expect(p.rank == 1 and not _ow._lock_sprites[rank_door].visible, "reaching Medlem removes the Stationära datorer padlock")
	_expect(hud._banners.size() == banner_before + 1, "a rank-up queues the banner")
	await _frames(2)
	_expect(hud._banner.visible and hud._banner_title.text == "Ny rang!" and hud._banner_body.text == "Du är nu Medlem.\nHP fylldes på.", "the rank-up banner reads Ny rang! / Du är nu Medlem.")
	_expect(is_equal_approx(_ow.chance_mult, 1.0), "Medlem keeps the encounter chance")
	p.points = 1400
	p.standing_changed.emit()
	_expect(is_equal_approx(_ow.chance_mult, 0.8), "Entusiast puts x0.8 on the overworld's encounter chance")
	p.start_repel()
	_expect(is_equal_approx(_ow.chance_mult, 0.24), "Repel puts x0.24 on it")
	await _tap(&"btn_up")
	_expect(_ow.room.id == "G1", "the open boss gate leads to G1")
	_expect(p.repel_steps == 99 or p.repel_steps == 98, "a step wears the Repel down (%d)" % p.repel_steps)
	await _wait(BANNER_WAIT)
	_expect(not hud._banner.visible, "the banner goes away by itself")
	p.points = 100
	p.repel_steps = 0
	p.standing_changed.emit()

	# The HUD gives way to a dialogue and to a mode that draws its own screen.
	_ow.start("S1", Vector2i(9, 6), Vector2i.UP)
	await _tap(&"btn_up")
	await _tap(&"btn_a")
	await _frames(2)
	_expect(_dialogue.active and not hud.visible, "the HUD hides while a dialogue is open")
	await _close_dialogue()
	await _frames(2)
	_expect(hud.visible, "the HUD is back after the dialogue")
	hud.enabled = false
	await _frames(2)
	_expect(not hud.visible, "enabled = false hides the HUD")
	hud.enabled = true

	# Hazards cost HP through Profile.
	p.heal_full()
	_ow.start("K2", Vector2i(4, 5), Vector2i.RIGHT)
	var hp_before: int = p.hp
	await _tap(&"btn_right")
	_expect(p.hp == hp_before - roundi(p.max_hp * 0.1), "a vent step costs 10%% of max HP (%d to %d)" % [hp_before, p.hp])

	# The Kaffemaskin: full HP, a rest point, a line of text and a save.
	p.hp = 3
	_ow.start("D1", Vector2i(2, 2), Vector2i.UP)
	await _tap(&"btn_a")
	await _frames(2)
	_expect(p.hp == p.max_hp, "the Kaffemaskin heals fully")
	_expect(_dialogue.active and _dialogue._box.get_node("%Text").text == "Du dricker en kopp.\nHP fylld, status botad.", "the Kaffemaskin says Du dricker en kopp.")
	_expect(p.rest.room == "D1" and int(p.rest.col) == 2 and int(p.rest.row) == 2, "the Kaffemaskin is the new rest point")
	await _close_dialogue()
	await _frames(2)
	_expect(_saved().get("rest", {}).get("room") == "D1", "the rest point is autosaved")
	p.hp = 0
	_ow.start("O2", Vector2i(5, 5))
	var session: Node = main.get_child(main.get_child_count() - 1) if main.get_child(main.get_child_count() - 1).is_in_group(&"session") else null
	_expect(session != null, "Main holds the Session")
	if session != null:
		session.wake_at_rest()
		_expect(_ow.room.id == "D1" and _ow.tile == Vector2i(2, 2) and p.hp == p.max_hp, "wake_at_rest puts the player beside the D1 Kaffemaskin with full HP")

	# Leave the game as it stands, free Main, and Continue in a new session.
	p.in_game = true
	p.set_flag("met_test")
	p.add_likes(1)
	await _frames(2)
	var likes: int = p.likes
	var points: int = p.points
	_ow.start("D1", Vector2i(3, 2), Vector2i.LEFT)
	await _frames(2)
	main.queue_free()
	await _frames(2)
	_expect(not p.in_game, "freeing Main ends the game (no more autosaves)")
	p.new_game()
	_ow = (load("res://scenes/modes/overworld.tscn") as PackedScene).instantiate()
	root.add_child(_ow)
	var hud_script: GDScript = load("res://scripts/ui/hud.gd")
	var hud2: Control = hud_script.new()
	root.add_child(hud2)
	var session_script: GDScript = load("res://scripts/session.gd")
	var session2: Node = session_script.new()
	root.add_child(session2)
	await process_frame
	session2.begin(_ow, hud2, false)
	_expect(p.in_game and p.likes == likes and p.points == points and p.has_flag("met_test"), "Continue loads Likes, Points and the flags (%d, %d)" % [p.likes, p.points])
	_expect(_ow.room.id == "D1" and _ow.tile == Vector2i(3, 2) and _ow.facing == Vector2i.LEFT, "Continue puts the player back on their tile")
	_expect(is_equal_approx(_ow.chance_mult, p.chance_mult()), "Continue syncs the encounter chance to the overworld")
	_expect(hud2._likes.text == str(likes), "Continue shows the loaded Likes in the HUD")
	_expect(_ow.gate_check.get_object() == p, "Continue wires the gates too")
	_expect(is_same(_dialogue.flags, p.flags), "Dialogue.flags is the profile's after Continue")
	# Continue is not a reason to write: nothing changed. A step into the next room is.
	session2.queue_free()
	hud2.queue_free()
	_ow.queue_free()
	await _frames(2)

	# No save, then a corrupt one: both start a new game.
	for case in ["none", "corrupt"]:
		DirAccess.remove_absolute(SAVE_PATH)
		DirAccess.remove_absolute(SAVE_PATH + s.BAD_SUFFIX)
		if case == "corrupt":
			_write_file(SAVE_PATH, "garbage")
		p.add_likes(100)
		_ow = (load("res://scenes/modes/overworld.tscn") as PackedScene).instantiate()
		root.add_child(_ow)
		hud2 = hud_script.new()
		root.add_child(hud2)
		session2 = session_script.new()
		root.add_child(session2)
		await process_frame
		session2.begin(_ow, hud2, false)
		_expect(p.likes == 20 and _ow.room.id == "S1" and _ow.tile == Vector2i(3, 9), "Continue with a %s save starts a new game" % case)
		if case == "corrupt":
			_expect(FileAccess.file_exists(SAVE_PATH + s.BAD_SUFFIX), "the unreadable save was kept as .bad")
		session2.queue_free()
		hud2.queue_free()
		_ow.queue_free()
		await _frames(2)
	DirAccess.remove_absolute(SAVE_PATH + s.BAD_SUFFIX)


const BANNER_WAIT := 2.6


# ---- helpers ----

func _door_with(room_id: String, gate: String) -> Vector2i:
	for t: Vector2i in _ow._rooms[room_id].doors:
		if _ow._rooms[room_id].doors[t].gate == gate:
			return t
	_expect(false, "%s has a door with gate %s" % [room_id, gate])
	return Vector2i.ZERO


func _saved() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_save.path))
	return parsed if parsed is Dictionary else {}


func _write_file(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _cleanup() -> void:
	for path in [SAVE_PATH, SAVE_PATH + ".bad", SAVE_PATH + ".tmp", PERSIST_PATH]:
		DirAccess.remove_absolute(path)


func _log(name: String) -> Callable:
	return func(a: Variant = null, b: Variant = null) -> void: _events.append([name, a, b])


func _count(name: String) -> int:
	return _events.filter(func(e: Array) -> bool: return e[0] == name).size()


func _first(name: String) -> Array:
	for e in _events:
		if e[0] == name:
			return e
	return [name, null, null]


## Presses btn_a through the input pipeline while the Dialogue autoload shows a box, then waits until it has finished.
func _close_dialogue() -> void:
	var until := _clock.seconds + 10.0
	while _dialogue.active and _clock.seconds < until:
		if _dialogue._box.visible:
			for pressed in [true, false]:
				var event := InputEventAction.new()
				event.action = &"btn_a"
				event.pressed = pressed
				Input.parse_input_event(event)
				await process_frame
		else:
			await process_frame
	await process_frame


func _frames(n: int) -> void:
	for i in n:
		await process_frame


## Waits `sec` game seconds.
func _wait(sec: float) -> void:
	var until := _clock.seconds + sec
	while _clock.seconds < until:
		await process_frame


## One tap: the action is down for exactly one Overworld._process, then the started step finishes.
func _tap(action: StringName) -> void:
	Input.action_press(action)
	await process_frame
	Input.action_release(action)
	var until := _clock.seconds + 2.0
	while _ow.is_moving() and _clock.seconds < until:
		await process_frame
	await process_frame
