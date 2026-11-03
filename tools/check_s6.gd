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
const RANK_NAMES: Array[String] = ["Nybörjare", "Medlem", "Veteran", "Entusiast", "Hedersmedlem", "Legend"]
const SAVE_PATH := "user://check_s6.json"
const PERSIST_PATH := "user://check_s6_persist.json"
## A real save of the v0.4.0 build (SAVE_VERSION 1): the 1.0.0 build refuses it (V6, docs/GDD-tech.md section 30).
const SAVE_040 := "res://tools/fixtures/save_0.4.0.json"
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
var _em: Node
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
	_em = root.get_node("EncounterManager")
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
	var map_atoms := 0  # every padlock of the world sits on the map: its barriers and fronts; the one guarded side door is the stairs of G2
	for row in CsvTable.rows("res://data/doors.csv"):
		for atom in String(row.gate).split("+", false):
			atoms += 0 if row.room == "MAP" else 1
			map_atoms += 1 if row.room == "MAP" else 0
			var kind := atom.get_slice(":", 0)
			var arg := atom.get_slice(":", 1)
			if atom in [RoomData.GATE_LOCKED, RoomData.GATE_LOCKED_ROAD]:  # never opens: the front of a locked house, the end of a stub
				_expect(row.room == "MAP", "door %s %s,%s: a gate that never opens is on the map" % [row.room, row.col, row.row])
				continue
			_expect(kind in ["boss", "rank", "flag", "item", "soon"], "door %s %s,%s: gate atom '%s' has a known kind" % [row.room, row.col, row.row, atom])
			if kind == "soon":  # 1.4.0: the boarded front of a house the story opens (class H), on the map; check_s14 holds its flag to a quest step
				_expect(row.room == "MAP" and row.kind == "house" and not arg.is_empty(), "door %s %s,%s: a soon gate is the front of a house on the map, with a flag" % [row.room, row.col, row.row])
			if kind == "item":  # V8: a key item handed over, named in the notice "Krävs: Turbostolen."
				_expect(Loc.has("item_%s_name" % arg) and not _profile.gate_need(atom).is_empty(), "gate atom '%s' names an item with a name and a notice" % atom)
			if kind == "rank":
				_expect(_game.constants.has(arg), "gate atom '%s' names a constant of constants.csv" % atom)
	_expect(atoms == 1 and map_atoms > 20, "doors.csv holds its gate atoms on the map, and only the stairs of G2 has one in a house (%d, %d)" % [map_atoms, atoms])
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
	_expect(p.likes == _game.const_int("START_LIKES") and p.points == 0 and p.hp == 30 and p.rank == 0, "a new game: START_LIKES, 0 Points, 30 HP, Nybörjare")
	_expect(is_same(_dialogue.flags, p.flags), "Dialogue.flags is the profile's own dictionary")
	# Likes
	p.new_game()
	_expect(p.add_likes(5) == 5 and p.likes == _game.const_int("START_LIKES") + 5, "add_likes(5) adds 5")
	_expect(p.add_likes(-1000) == -(_game.const_int("START_LIKES") + 5) and p.likes == 0, "Likes never fall below 0, and the call reports what was taken (%d)" % p.likes)
	_expect(p.add_likes(-3) == 0 and p.likes == 0, "taking Likes from nothing changes nothing")
	p.likes = 10
	_expect(not p.spend_likes(11) and p.likes == 10, "spend_likes(11) with 10 Likes takes nothing")
	_expect(p.spend_likes(10) and p.likes == 0, "spend_likes(10) with 10 Likes pays")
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
	# waking up after a defeat
	p.new_game()
	p.set_hp(0)
	var rest: Dictionary = p.wake_at_rest()
	_expect(p.hp == p.max_hp and rest.room == "S1" and rest.col == 2 and rest.row == 2, "waking up heals and points at the S1 Kaffemaskin")
	# perks (the encounter chance is the EncounterManager's, checked in part 3)
	p.new_game()
	_expect(p.stage_lives() == 3, "Nybörjare: 3 stage lives")
	p.points = 2200
	_expect(p.stage_lives() == 4, "Legend: one extra stage life")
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
	_expect(p.gate_check("rank:GATE_RANK_KYLNING") and p.gate_check("rank:3") and not p.gate_check("rank:4"), "Entusiast opens Kylning; a plain index works too")
	_expect(not p.gate_check("flag:crysis_gpu"), "an unset flag keeps its gate shut")
	p.set_flag("crysis_gpu")
	_expect(p.gate_check("flag:crysis_gpu"), "a set flag opens its gate")
	_expect(not p.gate_check("nonsense") and not p.gate_check("rank:NO_SUCH_CONSTANT") and not p.gate_check("moon:1"), "an atom nobody knows stays shut")
	p.boss_cleared.disconnect(p.boss_cleared.get_connections()[0].callable)
	# what a gate lacks, in words (the locked-link notice)
	p.new_game()
	_expect(p.gate_lacks("") == [] and p.gate_lacks("boss:2+rank:GATE_RANK_KYLNING") == ["boss:2", "rank:GATE_RANK_KYLNING"], "a new game lacks both atoms of the way to Kylning, and an open link lacks nothing")
	p.clear_boss(2)
	_expect(p.gate_lacks("boss:2+rank:GATE_RANK_KYLNING") == ["rank:GATE_RANK_KYLNING"], "boss 2 down: only the rank is lacking")
	_expect(p.gate_need("boss:1") == "Krävs: besegra Beigetornet." and p.gate_need("boss:2") == "Krävs: besegra GrillForce Ugn 9000." and p.gate_need("boss:4") == "Krävs: besegra Stortrollet.", "a boss gate names the boss that has to fall")
	_expect(p.gate_need("rank:GATE_RANK_STATIONARA") == "Krävs: rangen Medlem." and p.gate_need("rank:GATE_RANK_KYLNING") == "Krävs: rangen Entusiast." and p.gate_need("rank:5") == "Krävs: rangen Legend.", "a rank gate names the rank")
	_expect(p.gate_need("item:key_turbostol") == "Krävs: Turbostolen.", "an item gate names the item (%s)" % p.gate_need("item:key_turbostol"))
	p.new_game()
	_expect(not p.gate_check("item:key_turbostol") and p.gate_lacks("boss:2+item:key_turbostol") == ["boss:2", "item:key_turbostol"], "the Turbostolen's gate lacks the boss and the chair")
	p.set_flag("item_key_turbostol")
	_expect(p.gate_check("item:key_turbostol") and p.gate_lacks("boss:2+item:key_turbostol") == ["boss:2"], "the chair's flag opens the item atom")
	p.new_game()
	_expect(p.gate_need("flag:crysis_gpu") == "" and p.gate_need("nonsense") == "" and p.gate_need("boss:9") == "", "an atom with no words answers an empty line")
	_expect(p.perk_text(0) == "" and p.perk_text(1) == "Du kan pruta på Marknad." and p.perk_text(2).begins_with("Fler fyndannonser på Marknad.\n") and p.perk_text(3).begins_with("Du får 5 % mer när du säljer.\n") and p.perk_text(5) == "Du står kvar på 1 HP en gång.", "each rank above Nybörjare has its perk line, Entusiast with its 5 %, and from Veteran the one of the battle (V14: tools/check_perks.gd)")
	_expect(p.next_rank_text() == "Nästa rang om 100 inlägg", "Nybörjare is 100 Points from Medlem (%s)" % p.next_rank_text())
	p.points = 790
	_expect(p.next_rank_text() == "Nästa rang om 10 inlägg", "the next rank counts down (%s)" % p.next_rank_text())
	p.points = 2200
	_expect(p.next_rank_text() == "", "Legend has no next rank")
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
	var version: int = _game.const_int("SAVE_VERSION")
	_expect(version >= 2, "SAVE_VERSION is past the 0.4.x saves' 1 (%d)" % version)
	_expect(raw.begins_with("{\n\t\"version\": %d," % version), "the file starts with its version")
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
	_expect(s.inspect() == s.Problem.NEWER and s.has_save(), "inspect() says NEWER and leaves the file")
	_expect(not s.load_game() and s.error == s.Problem.NEWER and s.has_save(), "a save from a newer build is refused and kept")

	# A save from an older build (V6): refused and kept like a newer one, nothing of it reaches the game, and the title can tell
	# before it loads (inspect()). The 0.4.0 file is a real one; the others are the ways an old or edited file can say "older".
	var untouched := {"likes": p.likes, "points": p.points, "payouts": section_state.payouts.duplicate()}
	_events.clear()
	s.loaded.connect(_log("loaded"))
	var old_saves := {"the v0.4.0 save": FileAccess.get_file_as_string(SAVE_040), "version 0": JSON.stringify({"version": 0, "likes": 5}), "version -3": JSON.stringify({"version": -3, "likes": 5})}
	old_saves["version 1 (a hand-built one)"] = JSON.stringify({"version": 1, "likes": 5, "points": 5, "hp": 5})
	for what: String in old_saves:
		_write_file(SAVE_PATH, old_saves[what])
		_expect(s.inspect() == s.Problem.OLDER and s.has_save(), "inspect() says OLDER for %s and leaves the file" % what)
		_expect(not s.load_game() and s.error == s.Problem.OLDER, "load_game() refuses %s as OLDER" % what)
		_expect(s.has_save() and not FileAccess.file_exists(SAVE_PATH + s.BAD_SUFFIX), "%s is kept until a new game replaces it (no .bad)" % what)
	_expect(_count("loaded") == 0 and p.likes == untouched.likes and p.points == untouched.points and section_state.payouts == untouched.payouts, "an older save puts nothing into the game")
	s.loaded.disconnect(s.loaded.get_connections()[0].callable)
	_write_file(SAVE_PATH, "this is not json {")
	_expect(s.inspect() == s.Problem.CORRUPT and s.has_save() and not FileAccess.file_exists(SAVE_PATH + s.BAD_SUFFIX), "inspect() says CORRUPT but does not move the file")
	_expect(not s.load_game() and s.error == s.Problem.CORRUPT, "load_game() then moves it")
	DirAccess.remove_absolute(SAVE_PATH + s.BAD_SUFFIX)
	_expect(s.inspect() == s.Problem.MISSING, "inspect() says MISSING with no file")
	_write_file(SAVE_PATH, JSON.stringify(s.to_dict()))
	_expect(s.inspect() == s.Problem.NONE and s.load_game() and s.error == s.Problem.NONE, "a save of this build is NONE and loads")

	_write_file(SAVE_PATH, JSON.stringify({"version": version, "likes": "lots", "points": -5, "hp": 9999, "flags": [1, 2], "rest": 3, "position": "x", "playtime_sec": null}))
	_expect(s.load_game(), "wrongly typed fields still load")
	_expect(p.likes == _game.const_int("START_LIKES") and p.points == 0 and p.hp == 30 and p.flags.is_empty() and p.rest.room == "S1" and s.position.is_empty() and p.playtime_sec == 0.0, "wrongly typed fields fall back to the new-game values (likes %d, hp %d)" % [p.likes, p.hp])
	_write_file(SAVE_PATH, JSON.stringify({"version": version, "likes": -50, "points": 999999, "hp": 0}))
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


func _expect_progress(p: Node, where: String) -> void:
	_expect(p.likes == 57 and p.points == 640 and p.rank == 2, "%s: 57 Likes, 640 Points, Veteran (%d, %d)" % [where, p.likes, p.points])
	_expect(p.hp == 20 and p.max_hp == 40, "%s: 20 of 40 HP (%d)" % [where, p.hp])
	_expect(is_equal_approx(p.playtime_sec, 123.5), "%s: 123.5 s of playtime" % where)
	_expect(p.has_boss(1) and p.has_flag("met_stammisen_s1") and not p.has_boss(2), "%s: the flags are back" % where)
	_expect(p.rest.room == "D1" and int(p.rest.col) == 2 and int(p.rest.row) == 2, "%s: the Kaffemaskin rest point is back" % where)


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
	_expect(hud._likes.text == str(_game.const_int("START_LIKES")) and hud._points.text == "0 inlägg" and hud._hp_numbers.text == "30/30", "the HUD shows the starting Likes, 0 inlägg and 30/30 HP (%s, %s, %s)" % [hud._likes.text, hud._points.text, hud._hp_numbers.text])
	_expect(hud._hp_bar.fill_width() == 48 and hud._hp_bar.value > 0.5, "a full HP bar fills its 48 px, in the lime state")
	_expect(hud._band_pieces.size() == 20 and hud._band_pieces.all(func(piece: TextureRect) -> bool: return not piece.flip_v and piece.texture != null), "the band is P-06's 20 pieces (cap, 18 middles, cap), the rim at the bottom")
	_expect(hud._points.visible and not hud._rank_label.visible and hud._rank_label.text == "Nybörjare", "the Points show first, and the rank (%s) takes their slot later" % hud._rank_label.text)
	_expect(hud._entry_lines == PackedStringArray(["Startsidan", "Klistrad: Välkommen till Sajten"]) and hud._status.visible, "entering S1 puts Startsidan and its pinned thread on the status bar")
	_expect(hud._status.position.y == 162.0 and hud._status.size.y == 16.0 and hud._band.position.y == 2.0, "the bar sits on the bottom wall row while the band is on the top one")
	await _wait(hud.POINTS_SEC + 0.3)
	_expect(hud._rank_label.visible and not hud._points.visible, "after %d s the rank takes the Points' place" % int(hud.POINTS_SEC))
	await _wait(hud.RANK_SEC)
	_expect(hud._points.visible and not hud._rank_label.visible, "and gives it back")

	# Counters change from events and are on disk a frame later.
	p.add_likes(5)
	p.add_points(30)
	await _frames(2)
	_expect(hud._likes.text == str(_game.const_int("START_LIKES") + 5) and hud._points.text == "30 inlägg", "the HUD follows Likes and Points (%s, %s)" % [hud._likes.text, hud._points.text])
	var data := _saved()
	_expect(data.get("likes") == float(_game.const_int("START_LIKES") + 5) and data.get("points") == 30.0, "a Likes or Points change is autosaved")
	p.hp = 10
	p.hp_changed.emit(10, p.max_hp)
	_expect(hud._hp_numbers.text == "10/30" and hud._hp_bar.fill_width() == 16 and hud._hp_bar.value <= 0.5 and hud._hp_bar.value > 0.25, "10/30 HP: a 16 px bar in the gold state (%d, %s)" % [hud._hp_bar.fill_width(), hud._hp_numbers.text])
	p.hp = 5
	p.hp_changed.emit(5, p.max_hp)
	_expect(hud._hp_bar.value <= 0.25 and hud._hp_bar.fill_width() == 8, "5/30 HP: an 8 px bar in the red state")
	p.heal_full()

	# A door changes the room: autosave, and the map keeps the band on its top row (a thread with doors there moves it: check_s15).
	_ow.start("S1", Vector2i(10, 9), Vector2i.DOWN)
	await _tap(&"btn_down")
	await _wait(0.9)
	await _frames(2)
	_expect(_ow.room.id == "MAP" and hud._band.position == Vector2(0, 2), "the map puts the HUD band at the top left")
	_expect(hud._band_pieces.all(func(piece: TextureRect) -> bool: return not piece.flip_v), "with its rim at the bottom")
	_expect(not hud._status_on_top and hud._entry_lines == PackedStringArray(["Startsidan"]), "and the status bar on the bottom wall row, naming the town the player came out in")
	_expect(_saved().get("position", {}).get("room") == "MAP", "a room change is autosaved")

	# Gates: a boss opens boss:1, a rank opens Stationära datorer, and the padlocks follow at once.
	var boss_door := _door_with("MAP", "boss:1", "thread_area_grafikkort")
	var rank_door := _door_with("MAP", "rank:GATE_RANK_STATIONARA")
	var boss_near := _near(_ow.room, boss_door)
	_ow.start("MAP", boss_near.tile, boss_near.facing)
	_expect(_ow._lock_sprites[boss_door].visible, "the boss barrier is shut")
	_expect(hud._faced_name().get("text") == "Låst: Grafikkort", "facing the barrier, the bar names it (%s)" % str(hud._faced_name()))
	await _tap(boss_near.key)
	_expect(_ow.room.id == "MAP" and _ow.tile == boss_near.tile, "a closed boss barrier holds the player back")
	await _frames(2)
	_expect(_dialogue.active and _dialogue.current_speaker() == "Ingen behörighet", "a closed link opens a box titled Ingen behörighet")
	_expect(_dialogue._box.get_node("%Text").text == "Du har inte behörighet att läsa\nden här sektionen ännu.\nKrävs: besegra Beigetornet.", "that says what it needs: boss 1 (%s)" % _dialogue._box.get_node("%Text").text)
	await _close_dialogue()
	var rank_near := _near(_ow.room, rank_door)
	_ow.start("MAP", rank_near.tile, rank_near.facing)
	await _tap(rank_near.key)
	await _frames(2)
	_expect(_dialogue.active and _dialogue._box.get_node("%Text").text.ends_with("\nKrävs: rangen Medlem."), "the road to Stationära datorer asks for the rank Medlem (%s)" % _dialogue._box.get_node("%Text").text)
	await _close_dialogue()
	var two_near := _near(_ow.room, _door_with("MAP", "boss:2+rank:GATE_RANK_KYLNING"))
	_ow.start("MAP", two_near.tile, two_near.facing)
	await _tap(two_near.key)
	await _frames(2)
	_expect(_dialogue.active and _dialogue._box.get_node("%Text").text == "Du har inte behörighet att läsa\nden här sektionen ännu.", "the way to Kylning och överklockning asks for two things: the notice comes first")
	await _wait(2.5)
	await _press_a()
	await _wait(0.4)
	_expect(_dialogue.active and _dialogue._box.get_node("%Text").text == "Krävs: besegra GrillForce Ugn 9000.\nKrävs: rangen Entusiast.", "and then both, one to a line (%s)" % _dialogue._box.get_node("%Text").text)
	await _close_dialogue()
	# A locked house says a line of its own under the same heading (`thread_<id>_locked`, V9), and so does the house the story opens (class
	# H, 1.4.0) until it does.
	var locked_checked := 0
	for house: Dictionary in CsvTable.rows("res://data/houses.csv"):
		if not String(house["class"]) in ["L", "H"]:
			continue
		var locked_near := _near(_ow.room, Vector2i(int(house["col"]), int(house["row"])))
		_ow.start("MAP", locked_near.tile, locked_near.facing)
		await _tap(locked_near.key)
		await _frames(2)
		var own_key := "thread_%s_locked" % String(house["id"]).to_lower()
		_expect(Loc.has(own_key) and Loc.text(own_key) != Loc.text("thread_locked_house"), "the locked house %s has a line of its own" % house["id"])
		_expect(_dialogue.active and _dialogue.current_speaker() == "Ingen behörighet" and _dialogue._box.get_node("%Text").text == Loc.text(own_key), "pushing the door of %s says it (%s)" % [house["id"], _dialogue._box.get_node("%Text").text])
		await _close_dialogue()
		locked_checked += 1
	_expect(locked_checked == 5, "all five locked houses (four, and the one the hack act opens) were pushed (%d)" % locked_checked)
	_ow.start("MAP", boss_near.tile, boss_near.facing)
	p.clear_boss(1)
	_expect(not _ow._lock_sprites[boss_door].visible, "clearing boss 1 takes the barrier away without a room change")
	_expect(_ow._lock_sprites[rank_door].visible, "the rank barrier is still shut at Nybörjare")
	var banner_before: int = hud._banners.size()
	p.add_points(100)
	_expect(p.rank == 1 and not _ow._lock_sprites[rank_door].visible, "reaching Medlem opens the road to Stationära datorer")
	_expect(hud._banners.size() == banner_before + 1, "a rank-up queues the banner")
	await _frames(2)
	_expect(hud._banner.visible and hud._banner_title.text == "Ny rang!" and hud._banner_body.text == "Du är nu Medlem.\nHP fylldes på.", "the rank-up banner reads Ny rang! / Du är nu Medlem.")
	_expect(hud._banner_perk.text == "Du kan pruta på Marknad." and hud._banner_next.text == "Nästa rang om %d inlägg" % (300 - p.points), "and says what Medlem gives and what Veteran takes (%s, %s)" % [hud._banner_perk.text, hud._banner_next.text])
	var banner_text: String = " ".join([hud._banner_title.text, hud._banner_body.text, hud._banner_perk.text, hud._banner_next.text])
	_expect(hud._banner_left >= _game.read_sec(banner_text) - 0.1, "the banner stays up as long as it takes to read it all (%.2f s)" % hud._banner_left)
	_expect(hud._banner.size.y == 66.0 and hud._banner.position.x >= 0.0 and hud._banner.position.x + hud._banner.size.x <= 320.0, "and fits the screen (%s)" % str(hud._banner.size))
	_expect(is_equal_approx(_ow.chance_mult, 1.0), "Medlem keeps the encounter chance")
	p.points = 1400
	p.standing_changed.emit()
	_expect(is_equal_approx(_ow.chance_mult, 0.8), "Hedersmedlem puts x0.8 on the overworld's encounter chance")
	_em.use_repel()
	_expect(is_equal_approx(_ow.chance_mult, 0.24), "Repel puts x0.24 on it")
	await _tap(boss_near.key)
	_expect(_ow.room.id == "MAP" and _ow.tile == boss_door, "the open boss barrier is plain road")
	_expect(_em.repel_steps == 99 or _em.repel_steps == 98, "a step wears the Repel down (%d)" % _em.repel_steps)
	await _wait(BANNER_WAIT)
	_expect(not hud._banner.visible, "the banner goes away by itself")
	p.points = 100
	_em.restore({})
	p.standing_changed.emit()

	# The HUD gives way to a dialogue (and, in the encounter checks below, to a mode that draws its own screen).
	_ow.start("S1", Vector2i(9, 6), Vector2i.UP)
	await _tap(&"btn_up")
	await _tap(&"btn_a")
	await _frames(2)
	_expect(_dialogue.active and not hud.visible, "the HUD hides while a dialogue is open")
	await _close_dialogue()
	await _frames(2)
	_expect(hud.visible, "the HUD is back after the dialogue")

	# Hazards cost HP through Profile.
	p.heal_full()
	_ow.start("K2")
	var vent_near := _near(_ow.room, _ow.room.tiles_of("~")[0])
	_ow.start("K2", vent_near.tile, vent_near.facing)
	var hp_before: int = p.hp
	await _tap(vent_near.key)
	_expect(p.hp == hp_before - roundi(p.max_hp * 0.1), "a vent step costs 10%% of max HP (%d to %d)" % [hp_before, p.hp])
	var lost: int = hp_before - p.hp
	_expect(hud._notice_lines == PackedStringArray(["En ventil fräser till!", "-%d HP." % lost]) and hud._notice_left >= _game.read_sec("En ventil fräser till!\n-%d HP." % lost) - 0.1, "and the bar says so, for as long as it takes to read (%s)" % str(hud._notice_lines))
	await _frames(2)
	_expect(hud._status.visible and hud._status_shown.begins_with("En ventil fräser till!"), "the notice is on the status bar")
	hud._notice_left = 0.0
	p.heal_full()
	_ow.hazard_stepped.emit(0.1, "pool")
	_expect(hud._notice_lines[0] == "Du klev i en pöl kylvätska." and hud._notice_lines[1] == "-%d HP." % lost, "a pool of coolant has its own words (%s)" % str(hud._notice_lines))
	hud._notice_left = 0.0
	p.hp = 1
	_ow.hazard_stepped.emit(0.1, "vent")
	_expect(hud._notice_left == 0.0 and p.hp == 1, "a step that costs nothing says nothing")
	p.heal_full()

	# S1's Kaffemaskin: Stammisen's cold coffee until the reveal, his warm one after it.
	_ow.start("S1", Vector2i(2, 2), Vector2i.UP)
	await _tap(&"btn_a")
	await _frames(2)
	_expect(_dialogue.active and _dialogue._box.get_node("%Text").text == Loc.text("ui_coffee_use_s1"), "S1's Kaffemaskin says its own line (%s)" % _dialogue._box.get_node("%Text").text)
	await _close_dialogue()
	await _frames(2)
	p.set_flag("reveal_seen")
	await _tap(&"btn_a")
	await _frames(2)
	_expect(_dialogue.active and _dialogue._box.get_node("%Text").text == Loc.text("ui_coffee_use_s1_reveal"), "after the reveal its coffee is warm (%s)" % _dialogue._box.get_node("%Text").text)
	await _close_dialogue()
	await _frames(2)
	p.set_flag("reveal_seen", false)

	# The Kaffemaskin: full HP, a rest point, a line of text and a save.
	p.hp = 3
	_ow.start("D1", Vector2i(2, 2), Vector2i.UP)
	await _tap(&"btn_a")
	await _frames(2)
	_expect(p.hp == p.max_hp, "the Kaffemaskin heals fully")
	_expect(_dialogue.active and _dialogue._box.get_node("%Text").text == Loc.text("ui_coffee_use_d1"), "the Kaffemaskin says D1's own line (%s)" % _dialogue._box.get_node("%Text").text)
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

	await _check_encounters(hud)

	# Leave the game as it stands (Hedersmedlem, a running Repel, two wins counted), free Main, and Continue in a new session.
	p.in_game = true
	p.add_points(1400 - p.points)
	_em.repel_steps = 40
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
	_expect(not _em.player_state.is_valid() and not s._sections.has("encounters"), "the session lets go of the EncounterManager and the save section")
	var wins: Dictionary = _em.snapshot().repeat.duplicate()
	_expect(wins.get("S:troll_bait") == 2 and _saved().get("encounters", {}).get("repel_steps") == 40, "the wins and the Repel were in the file (%s)" % str(wins))
	_em.restore({})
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
	_em.attach(_ow, root, null)
	session2.begin(_ow, hud2, false)
	_expect(p.in_game and p.likes == likes and p.points == points and p.has_flag("met_test"), "Continue loads Likes, Points and the flags (%d, %d)" % [p.likes, p.points])
	_expect(_em.snapshot().repeat == wins and _em.repel_steps == 40, "Continue gives the EncounterManager its wins and Repel back")
	_expect(_ow.room.id == "D1" and _ow.tile == Vector2i(3, 2) and _ow.facing == Vector2i.LEFT, "Continue puts the player back on their tile")
	_expect(p.rank == 4 and is_equal_approx(_ow.chance_mult, 0.24), "Continue syncs the encounter chance to the overworld (Hedersmedlem and Repel: %f)" % _ow.chance_mult)
	_expect(hud2._likes.text == str(likes), "Continue shows the loaded Likes in the HUD")
	_expect(_ow.gate_check.get_object() == p, "Continue wires the gates too")
	_expect(is_same(_dialogue.flags, p.flags), "Dialogue.flags is the profile's after Continue")
	# Continue is not a reason to write: nothing changed. A step into the next room is.
	session2.queue_free()
	hud2.queue_free()
	_ow.queue_free()
	await _frames(2)

	# No save, a corrupt one, then a save of the v0.4.0 build: all start a new game, and the last is replaced by one of this build.
	for case in ["none", "corrupt", "older"]:
		DirAccess.remove_absolute(SAVE_PATH)
		DirAccess.remove_absolute(SAVE_PATH + s.BAD_SUFFIX)
		if case == "corrupt":
			_write_file(SAVE_PATH, "garbage")
		if case == "older":
			_write_file(SAVE_PATH, FileAccess.get_file_as_string(SAVE_040))
		p.add_likes(100)
		_ow = (load("res://scenes/modes/overworld.tscn") as PackedScene).instantiate()
		root.add_child(_ow)
		hud2 = hud_script.new()
		root.add_child(hud2)
		session2 = session_script.new()
		root.add_child(session2)
		await process_frame
		_em.attach(_ow, root, null)
		session2.begin(_ow, hud2, false)
		_expect(p.likes == _game.const_int("START_LIKES") and _ow.room.id == "S1" and _ow.tile == Vector2i(3, 9), "Continue with a %s save starts a new game" % case)
		_expect(_em.repel_steps == 0 and _em.snapshot().repeat.is_empty() and is_equal_approx(_ow.chance_mult, 1.0), "a new game clears the wins and the Repel")
		if case == "corrupt":
			_expect(FileAccess.file_exists(SAVE_PATH + s.BAD_SUFFIX), "the unreadable save was kept as .bad")
		if case == "older":
			_expect(s.error == s.Problem.OLDER and not FileAccess.file_exists(SAVE_PATH + s.BAD_SUFFIX), "Continue said OLDER and kept no .bad")
			_expect(s.inspect() == s.Problem.NONE and int(_saved().get("version", 0)) == _game.const_int("SAVE_VERSION") and int(_saved().get("likes", 0)) == _game.const_int("START_LIKES"), "the new game replaced the old file with a save of this build (version %s)" % str(_saved().get("version")))
		session2.queue_free()
		hud2.queue_free()
		_ow.queue_free()
		await _frames(2)
	DirAccess.remove_absolute(SAVE_PATH + s.BAD_SUFFIX)


const BANNER_WAIT := 7.0  ## the longest rank-up banner (Entusiast, with its perk and the next rank) reads for 6.6 s


# ---- encounters (S4): what the EncounterManager hands back reaches Profile, the HUD and the file ----

func _check_encounters(hud: Control) -> void:
	var p := _profile
	var s := _save
	var paid: Array = []
	var on_resolved := func(plan: Dictionary, result: Dictionary, rewards: Dictionary) -> void: paid.append([plan, result, rewards])
	_em.resolved.connect(on_resolved)
	p.heal_full()
	p.points = 100
	p.hp = 20
	_ow.start("MAP", Vector2i(44, 59), Vector2i.UP)
	var likes0: int = p.likes
	var points0: int = p.points

	# A win: the mode sees the profile's numbers, the HUD gives way, the table reward is paid once and saved.
	_em.start({"kind": "wild", "zone_id": "FIELD_A", "mode": "stub_battle", "enemy_id": "troll_bait", "level": 1, "stub_outcome": "win", "stub_tier": "bra"})
	_expect(await _until(func() -> bool: return _mode_scene() != null, 3.0), "an encounter puts its mode scene on screen")
	var ctx: Dictionary = _mode_scene()._ctx if _mode_scene() != null else {}
	_expect(ctx.get("likes") == likes0 and ctx.get("points") == points0 and ctx.get("hp") == 20 and ctx.get("max_hp") == p.max_hp and ctx.get("rank") == 1, "the mode starts from the profile's numbers (%s)" % str([ctx.get("likes"), ctx.get("points"), ctx.get("hp"), ctx.get("rank")]))
	_expect(ctx.get("atk") == p.atk and ctx.get("def") == p.def and is_same(ctx.get("flags"), p.flags), "the context also carries ATK and DEF, and the profile's own flags")
	await _frames(2)
	_expect(not hud.visible, "the HUD gives way to a mode with its own screen")
	_expect(await _until(func() -> bool: return not _em.running, 6.0), "the encounter ends")
	_expect(paid.size() == 1 and paid[0][2].likes == 8 and paid[0][2].points == 14, "a first win over a troll_bait in Startsidan pays 8 Likes and 14 Points (%s)" % str(paid[0][2] if not paid.is_empty() else {}))
	_expect(p.likes == likes0 + 8 and p.points == points0 + 14 and p.hp == 20, "Profile got exactly that, once (%d, %d)" % [p.likes, p.points])
	await _frames(2)
	_expect(hud.visible and not _ow.locked and _ow.tile == Vector2i(44, 59), "the HUD is back and the player is on the same tile, free to move")
	var data := _saved()
	_expect(data.get("likes") == float(p.likes) and data.get("points") == float(p.points), "the reward was autosaved")
	_expect(data.get("encounters", {}).get("repeat", {}).get("S:troll_bait") == 1.0, "the win is in the encounters section of the file")

	# A win that crosses a rank: HP is set first, the rank-up then heals fully and queues the banner.
	p.points = 295
	p.hp = 5
	var banners: int = hud._banners.size()
	_em.start({"kind": "wild", "zone_id": "FIELD_A", "mode": "stub_battle", "enemy_id": "troll_bait", "level": 1, "stub_outcome": "win", "stub_tier": "bra"})
	await _until(func() -> bool: return paid.size() == 2 and not _em.running, 6.0)
	_expect(paid.size() == 2 and paid[1][2].likes == 6 and paid[1][2].points == 11, "the second win decays to 6 Likes and 11 Points (%s)" % str(paid[1][2] if paid.size() > 1 else {}))
	_expect(p.points == 306 and p.rank == 2 and p.hp == p.max_hp, "295 + 11 Points is Veteran, and the rank-up healed the 5 HP (%d, rank %d, %d HP)" % [p.points, p.rank, p.hp])
	await _frames(2)
	_expect(hud._banners.size() + (1 if hud._banner.visible else 0) > banners and hud._banner_body.text.begins_with("Du är nu Veteran."), "the rank-up banner is shown once the HUD is back")
	await _wait(BANNER_WAIT)

	# A defeat: the Likes of the defeat are paid once, and the player wakes beside the last Kaffemaskin (D1) with full HP.
	p.likes = 100
	p.hp = 12
	var points1: int = p.points
	_ow.start("MAP", Vector2i(44, 59), Vector2i.UP)
	_em.start({"kind": "wild", "zone_id": "FIELD_A", "mode": "stub_battle", "enemy_id": "troll_bait", "level": 1, "stub_outcome": "lose"})
	await _until(func() -> bool: return paid.size() == 3 and not _em.running, 6.0)
	_expect(paid.size() == 3 and paid[2][2].likes == -25 and paid[2][2].respawn, "a defeat costs 25 of 100 Likes (%s)" % str(paid[2][2] if paid.size() > 2 else {}))
	_expect(p.likes == 75 and p.points == points1, "Profile lost 25 Likes once and no Points (%d)" % p.likes)
	_expect(_ow.room.id == "D1" and _ow.tile == Vector2i(2, 2) and p.hp == p.max_hp, "the player wakes beside the D1 Kaffemaskin with full HP (%s %s)" % [_ow.room.id, str(_ow.tile)])
	await _frames(2)
	_expect(not _ow.locked and _ow.visible and hud.visible, "and is free to move, with the HUD back")
	_expect(_saved().get("position", {}).get("room") == "D1" and _saved().get("hp") == float(p.max_hp), "the wake-up was autosaved")

	# Boss stages: a clear sets boss_N (and opens its gate), a failure does not.
	_expect(not p.has_boss(2), "boss 2 has not fallen yet")
	var fallen: Array = []
	p.boss_cleared.connect(func(boss: int) -> void: fallen.append(boss))
	_em.start({"kind": "boss", "stage_id": "B3", "mode": "stub_stage", "stub_outcome": "fail"})
	await _until(func() -> bool: return paid.size() == 4 and not _em.running, 6.0)
	_expect(paid.size() == 4 and paid[3][2].outcome == "fail" and not p.has_boss(3) and fallen.is_empty(), "a failed stage clears no boss")
	_em.start({"kind": "boss", "stage_id": "B2", "mode": "stub_stage"})
	await _until(func() -> bool: return paid.size() == 5 and not _em.running, 6.0)
	_expect(paid.size() == 5 and paid[4][2].outcome == "clear" and p.has_boss(2) and fallen == [2], "clearing stage B2 is boss 2 (%s)" % str(fallen))
	_expect(p.gate_check("boss:2") and _ow.visible and not _ow.locked, "its gate answers yes and the overworld is back")
	await _frames(2)
	_expect(_saved().get("flags", {}).get("boss_2") == true, "the boss flag was autosaved")

	# An encounter that only costs HP (a flee) is saved too.
	var session: Node = get_first_node_in_group(&"session")
	session._on_resolved({"kind": "wild"}, {}, {"outcome": "flee", "hp": 7, "likes": 0, "points": 0, "respawn": false})
	await _frames(2)
	_expect(p.hp == 7 and _saved().get("hp") == 7.0, "a flee that only costs HP is autosaved")
	_em.resolved.disconnect(on_resolved)


## The mode scene the EncounterManager put next to the overworld, or null.
func _mode_scene() -> Node:
	var host: Node = _ow.get_parent()
	return host.get_child(1) if host.get_child_count() > 1 else null


# ---- helpers ----

func _door_with(room_id: String, gate: String, place := "") -> Vector2i:
	for t: Vector2i in _ow._rooms[room_id].doors:
		var door: Dictionary = _ow._rooms[room_id].doors[t]
		if door.gate == gate and (place.is_empty() or door.place == place):
			return t
	_expect(false, "%s has a door with gate %s" % [room_id, gate])
	return Vector2i.ZERO


const KEYS := {Vector2i.LEFT: &"btn_left", Vector2i.RIGHT: &"btn_right", Vector2i.UP: &"btn_up", Vector2i.DOWN: &"btn_down"}


## A standable tile next to `target` and the way it faces it: {tile, facing, key}.
func _near(room: RoomData, target: Vector2i) -> Dictionary:
	for d: Vector2i in KEYS:
		if ".ZIPR".contains(room.glyph(target - d)):
			return {"tile": target - d, "facing": d, "key": KEYS[d]}
	_expect(false, "%s %s has a floor tile beside it" % [room.id, target])
	return {"tile": target, "facing": Vector2i.DOWN, "key": &"btn_down"}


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


## One press of btn_a as an input event, which is what the dialogue box listens to.
func _press_a() -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = &"btn_a"
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame


func _frames(n: int) -> void:
	for i in n:
		await process_frame


## Waits `sec` game seconds.
func _wait(sec: float) -> void:
	var until := _clock.seconds + sec
	while _clock.seconds < until:
		await process_frame


## Waits until `cond` holds or `sec` game seconds pass; returns whether it held.
func _until(cond: Callable, sec: float) -> bool:
	var until := _clock.seconds + sec
	while _clock.seconds < until:
		if cond.call():
			return true
		await process_frame
	return cond.call()


## One tap: the action is down for exactly one Overworld._process, then the started step finishes.
func _tap(action: StringName) -> void:
	Input.action_press(action)
	await process_frame
	Input.action_release(action)
	var until := _clock.seconds + 2.0
	while _ow.is_moving() and _clock.seconds < until:
		await process_frame
	await process_frame
