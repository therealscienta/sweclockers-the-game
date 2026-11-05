extends SceneTree
## Headless S14 check: the quest log and the ending. Run:
##   godot --headless --fixed-fps 60 --path . --script res://tools/check_s14.gd
## Part 1 checks the data (the two quest tables, the strings, the constants, the door gates against the gate steps). Part 2 plays
## the real `Main` and drives `Quests` (statuses, toasts, facts, gates, a quest finished, the save round trip, a save from before
## the log) and `QuestToast`. Part 3 opens the log from the pause menu with real key presses. Part 4 measures every text of the
## log, the toasts and the ending against the room it has. Part 5 plays the ending with real key presses (the reveal of twist A,
## where the beaten Stortrollet pulls off his troll face, with its beats and its tone question, title card, seven boxes, credits fast, broken and skipped, the hacked notice and "Fortsättning
## följer...", statistics, roam and title). Part 6 starts it the two
## ways it starts in the game: a cleared B4 through the `EncounterManager`, and a loaded save that holds boss 4 without the flag;
## and a save that saw the ending before the reveal existed gets the reveal and the cliffhanger alone. Parts 5 and 6 play the ending
## without the act after the credits (1.4.0: `Ending.act` is set to null), as 1.3 had it, so the statistics and the last question come
## after "Fortsättning följer..."; the act, the finale that now leads to them and its load paths are `tools/check_hack.gd`'s.
## The check uses its own save file (user://check_s14*) and never touches the player's.
## Prints "S14 CHECK PASS" (exit 0), or every failure (exit 1).

## Sums the process delta; without --fixed-fps a headless frame is not 1/60 s.
class Clock extends Node:
	var seconds := 0.0

	func _process(delta: float) -> void:
		seconds += delta


const SAVE_PATH := "user://check_s14.json"
const QUEST_IDS: Array[String] = ["s", "m", "f", "d", "g", "k", "o", "n", "h", "doom", "delid", "gem"]
const STEP_COUNT := 50
const ATOMS: Array[String] = ["always", "fact", "flag", "boss", "rank"]
const ENDING_KEYS: Array[String] = [
	"ending_title", "ending_credits_title", "ending_thanks", "ending_vote", "ending_stats_title", "ending_stats_time",
	"ending_stats_rank", "ending_stats_likes", "ending_stats_points", "ending_stats_collect", "ending_stats_cheat",
	"ending_the_end", "ending_roam", "ui_pause_to_title",
]
const QUEST_KEYS: Array[String] = [
	"quest_menu_title", "quest_menu_done", "quest_menu_log", "quest_empty", "quest_empty_done", "quest_status_open", "quest_status_done",
	"quest_toast_new", "quest_toast_step", "quest_toast_done", "quest_stat_time", "quest_stat_collect", "quest_stat_stages",
	"quest_stat_wins", "ui_back",
]
const CONSTANTS: Array[String] = ["QUEST_TOAST_SEC", "CREDITS_SPEED", "CREDITS_FAST_MULT", "CREDITS_END_HOLD_SEC"]
const PARTS := 6
const WAIT := 8.0
## The room the log's texts have, from the screen's own constants: a step's text starts after its checkbox.
const STEP_X := 21
const PANEL_RIGHT := 313
const NEXT_X := 6
const SCREEN_RIGHT := 314

var _failures: PackedStringArray = []
var _clock := Clock.new()
var _game: Node
var _profile: Node
var _save: Node
var _dialogue: Node
var _em: Node
var _audio: Node
var _quests_script: GDScript  # the scripts below name autoloads, so they load at run time
var _main: Node
var _menus: Node
var _ow: Node
var _quests: Node
var _toast: Node
var _ending: Node
var _session: Node
var _toasts: Array = []
var _parts := 0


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
	_audio = root.get_node("Audio")  # S10's: it must not write the player's settings while the check boots Main
	_audio.set("persist", false)
	_audio.set("settings_path", "user://check_s14_audio.cfg")
	_quests_script = load("res://scripts/quests.gd")
	_save.path = SAVE_PATH
	_cleanup()
	_check_data()
	await _boot()
	await _check_quests()
	await _check_log_screen()
	await _check_widths()
	await _check_ending()
	await _check_triggers()
	_expect(_parts == PARTS, "all %d parts ran to their end (%d)" % [PARTS, _parts])
	_cleanup()
	if _failures.is_empty():
		print("S14 CHECK PASS")
		quit(0)
	else:
		for f in _failures:
			printerr("S14 CHECK FAIL: ", f)
		quit(1)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)


# ---- part 1: data ----

func _check_data() -> void:
	for key in QUEST_KEYS + ENDING_KEYS:
		_expect(Loc.has(key), "text key %s exists" % key)
	for n in 6:
		_expect(Loc.has("ending_rank_%d" % (n + 1)), "text key ending_rank_%d exists" % (n + 1))
	_expect(Loc.series("ending_epilogue").size() == 7, "the epilogue has seven boxes (%d)" % Loc.series("ending_epilogue").size())
	_expect(_ending_script().LIT.size() == 7 and _ending_script().SKY.size() == 7, "and the skyline has a step for each")
	var reveal_lines: Array = _ending_rules().REVEAL.duplicate()
	for tone: StringName in _ending_rules().REVEAL_TONES:
		_expect(tone in _dialogue.TONES, "the reveal answers in a tone of the game (%s)" % tone)
		reveal_lines.append_array(_ending_rules().REVEAL_TONES[tone])
	_expect(_ending_rules().REVEAL_TONES.size() == _dialogue.TONES.size(), "and has an answer for each of the three")
	reveal_lines.append_array(_ending_rules().REVEAL_END)
	for line: Array in reveal_lines:
		var action := String(line[2]) if line.size() > 2 else ""
		if String(line[0]).is_empty():
			_expect(action in ["beat", "unmask"], "a reveal step with no text is a beat or the unmasking (%s)" % action)
			continue
		_expect(Loc.has(line[0]), "reveal text key %s exists" % line[0])
		_expect(String(line[1]).is_empty() or _ending_rules().SPEAKERS.has(line[1]), "and its speaker %s has a name" % line[1])
		_expect(action in ["", "moderator"], "and what happens before it is known (%s)" % action)
	var actions: Array[String] = []
	for line: Array in _ending_rules().REVEAL:
		actions.append(String(line[2]))
	_expect(actions.count("unmask") == 1 and actions.find("unmask") < actions.find("moderator"), "the troll face comes off once, before the Moderator walks in (%s)" % str(actions))
	var troll: Texture2D = load(_ending_script().TROLL_PATH)
	var frame: int = _ending_script().TROLL_FRAME
	_expect(troll != null and troll.get_width() == frame * (_ending_script().UNMASK_SEC.size() + 2) and troll.get_height() == frame, "Stortrollet's reveal strip has the beaten troll, the three steps of the unmasking and the end frame (%s)" % (str(troll.get_size()) if troll != null else "missing"))
	for key in _ending_script().CAST_KEYS:
		_expect(Loc.has(key), "text key %s exists" % key)
	_expect("ending_cast_gate" in _ending_script().CAST_KEYS and Loc.text("ending_cast_gate").split("\n")[0] == Loc.text("npc_grafikkort_grind_name"), "Grindvakten has a credit line of his own, where the glitch starts")
	for key in CONSTANTS:
		_expect(_game.constants.has(key), "constants.csv has %s" % key)
	_expect(_game.const_float("CREDITS_SPEED") > 0.0 and _game.const_float("CREDITS_FAST_MULT") > 1.0, "the credits move, and A makes them faster")
	_expect(_game.const_float("QUEST_TOAST_SEC") > 0.5, "a toast stays long enough to read")
	for path in ["res://data/quests.csv", "res://data/quest_steps.csv"]:
		_expect(FileAccess.file_exists(path + ".import") and FileAccess.get_file_as_string(path + ".import").contains('importer="keep"'), "%s has its keep stub" % path)
	var quests: Array = CsvTable.rows("res://data/quests.csv")
	var ids: Array[String] = []
	for row: Dictionary in quests:
		ids.append(String(row.id))
		_expect(Loc.has("quest_%s_title" % row.id), "quest %s has a title" % row.id)
		_expect(_conds_ok(String(row.start)), "the start of quest %s parses (%s)" % [row.id, row.start])
	_expect(ids == QUEST_IDS, "quests.csv lists %s (%s)" % [str(QUEST_IDS), str(ids)])
	var steps: Array = CsvTable.rows("res://data/quest_steps.csv")
	_expect(steps.size() == STEP_COUNT, "quest_steps.csv has %d steps (%d)" % [STEP_COUNT, steps.size()])
	var seen: Dictionary = {}
	var gate_conds: Dictionary = {}
	var per_quest: Dictionary = {}
	for row: Dictionary in steps:
		var key := "%s.%s" % [row.quest, row.step]
		_expect(not seen.has(key), "step %s is listed once" % key)
		seen[key] = true
		per_quest[row.quest] = int(per_quest.get(row.quest, 0)) + 1
		_expect(QUEST_IDS.has(String(row.quest)), "step %s belongs to a quest of quests.csv" % key)
		_expect(Loc.has(String(row.text)), "step %s: text key %s exists" % [key, row.text])
		_expect(not String(row.cond).is_empty() and _conds_ok(String(row.cond)), "step %s: the condition parses (%s)" % [key, row.cond])
		_expect(String(row.show).is_empty() or _conds_ok(String(row.show)), "step %s: the show condition parses (%s)" % [key, row.show])
		_expect(String(row.gate) in ["0", "1"], "step %s: gate is 0 or 1" % key)
		var vars := {}
		for pair in String(row.vars).split(";", false):
			var parts := pair.split("=", true, 1)
			_expect(parts.size() == 2 and Loc.has(parts[1]), "step %s: var %s names a text key" % [key, pair])
			if parts.size() == 2:
				vars[parts[0]] = Loc.text(parts[1])
		var text := Loc.text(String(row.text), vars)
		_expect(not text.contains("{") and not text.is_empty(), "step %s: every placeholder is filled (%s)" % [key, text])
		if String(row.gate) == "1":
			for atom in String(row.cond).split("|"):
				gate_conds[atom] = true
	for qid in QUEST_IDS:
		_expect(int(per_quest.get(qid, 0)) >= 2, "quest %s has at least two steps" % qid)
	# The log shows every padlock of the world: each atom of a door's gate is the condition of a gate step.
	for door: Dictionary in CsvTable.rows("res://data/doors.csv"):
		for atom in String(door.gate).split("+", false):
			if door.kind in ["link", "stairs"] and atom.begins_with("flag:"):
				continue  # a guarded side door (the stairs of G2 open with Grindvakten's gate) is no padlock of the log
			if atom in [RoomData.GATE_LOCKED, RoomData.GATE_LOCKED_ROAD]:
				continue  # a locked house and a closed stub road never open, so no step of the log waits for them
			if atom.begins_with("item:"):
				continue  # V8: the Turbostolen's two cuts are shortcuts that the walking way round does without; their boss atom is a step already
			if atom.begins_with(RoomData.GATE_SOON):  # 1.4.0: S5's door opens in the hack act, whose log has a step for it (no padlock: it is boarded)
				_expect(steps.any(func(row: Dictionary) -> bool: return String(row.cond).split("|").has("flag:" + atom.trim_prefix(RoomData.GATE_SOON))), "door gate %s is the condition of a step of the log" % atom)
				continue
			_expect(gate_conds.has(atom), "door gate %s (%s to %s) is a gate step of the log" % [atom, door.room, door.to])
	_parts += 1


## True when every atom of a condition (`|` of `+`) is one the quest log knows.
func _conds_ok(cond: String) -> bool:
	for alternative in cond.split("|"):
		for atom in alternative.split("+"):
			var head := atom.get_slice(":", 0)
			if not ATOMS.has(head):
				return false
			if head != "always" and atom.get_slice(":", 1).is_empty():
				return false
			if head == "rank" and not _game.constants.has(atom.get_slice(":", 1)):
				return false
			if head == "boss" and not atom.get_slice(":", 1).is_valid_int():
				return false
	return true


# ---- part 2: the rules ----

func _check_quests() -> void:
	var q := _quests
	_expect(q.ids() == QUEST_IDS, "the quests are in order")
	_expect(get_nodes_in_group(&"quests").has(q), "the node is in the group quests, for a module that wants to tick a step")
	_expect(_ids_of(q.list()) == ["s", "d", "g", "k", "o"], "a new game lists Kom igång and the four gated areas (%s)" % str(_ids_of(q.list())))
	_expect(q.status("s") == &"open" and q.status("d") == &"locked" and q.status("m") == &"hidden" and q.status("f") == &"hidden", "Kom igång is open, the gated areas are locked, Marknad and Dagens fynd are hidden")
	_expect(_steps_of(q.entry("d")) == ["rank"], "a locked quest lists its gate steps only (%s)" % str(_steps_of(q.entry("d"))))
	_expect(_steps_of(q.entry("s")) == ["talk", "news", "help", "link"], "Kom igång lists four steps (%s)" % str(_steps_of(q.entry("s"))))
	_expect(await _until(func() -> bool: return _toasts.size() == 1, 3.0), "the first quest is news in a new game")
	_expect(_toasts[0] == [&"new", "Nytt uppdrag:\nKom igång"], "its toast is Nytt uppdrag (%s)" % str(_toasts))
	_toasts.clear()

	# The toast shows it, in two lines, and goes by itself.
	_toast.push(&"new", "Nytt uppdrag:\nKom igång")
	_expect(await _until(func() -> bool: return _toast.is_showing(), 2.0), "the toast box comes up")
	_expect(_toast.shown == PackedStringArray(["Nytt uppdrag:", "Kom igång"]), "with the heading and the title on two lines (%s)" % str(_toast.shown))
	_expect(_toast._hold >= _game.const_float("QUEST_TOAST_SEC") and _toast._hold >= _game.read_sec("Nytt uppdrag: Kom igång") - 0.01, "it stays up as long as it takes to read it (%.2f s)" % _toast._hold)
	_dialogue.say(["ui_coffee_use"])
	await _frames(3)
	_expect(_dialogue.active and not _toast.is_showing(), "a dialogue hides it")
	await _close_dialogue()
	_expect(await _until(func() -> bool: return _toast.is_showing(), 2.0), "and it comes back after the dialogue")
	_expect(await _until(func() -> bool: return not _toast.is_showing(), _game.const_float("QUEST_TOAST_SEC") + 2.0), "it goes after QUEST_TOAST_SEC")
	_toast.push(&"step", "A")
	_toast.push(&"step", "B")
	_toast.push(&"step", "C")
	_toast.push(&"step", "D")
	_toast.push(&"step", "E")
	_expect(_toast.queued() == 4, "the queue holds four (%d)" % _toast.queued())
	_toast.clear()
	_expect(_toast.queued() == 0 and not _toast.is_showing(), "clear forgets the queue and the box")

	# A flag the dialogue sets by itself is found by the poll; the step toast says so.
	_profile.set_flag("met_stammisen_s1")
	_expect(await _until(func() -> bool: return q.is_step_done("s", "talk"), 3.0), "a flag ticks its step")
	_expect(_toasts == [[&"step", "Uppdraget har uppdaterats."]], "with the step toast (%s)" % str(_toasts))
	_toasts.clear()
	_profile.set_flag("news_s1_done")
	_profile.set_flag("help_s2_done")
	await _frames(4)
	_expect(q.is_step_done("s", "news") and q.is_step_done("s", "help") and _toasts.size() == 1, "two steps in one frame make one toast (%d)" % _toasts.size())
	_toasts.clear()

	# Marknad: not in the log until the player comes; its payoff step is hidden until boss 1.
	q.note("region:M")
	await _frames(3)
	_expect(q.status("m") == &"open" and _ids_of(q.list()).has("m"), "the first step into the town of Marknad opens Marknad")
	_expect(_toasts.size() == 2 and _toasts[0][0] == &"new" and _toasts[0][1] == "Nytt uppdrag:\n" + Loc.text("quest_m_title") and _toasts[1][0] == &"done", "with its toast and the done toast of Kom igång (%s)" % str(_toasts))
	_expect(q.status("s") == &"done" and q.is_step_done("s", "link"), "walking into a town finished Kom igång (it needs any of three)")
	_toasts.clear()
	_expect(_steps_of(q.entry("m")) == ["read", "sell"], "Marknad hides the card step before boss 1 (%s)" % str(_steps_of(q.entry("m"))))
	for id in ["annons_m1_1", "annons_m1_2", "annons_m2_1"]:
		q.note("used:" + id)
	await _frames(3)
	_expect(not q.is_step_done("m", "read"), "three of the four annonstavlor are not enough")
	q.note("used:annons_m2_2")
	q.note("sold")
	await _frames(3)
	_expect(q.is_step_done("m", "read") and q.is_step_done("m", "sell"), "all four and a sale tick their steps")
	_toasts.clear()

	# Rank gate: Stationära datorer opens when the rank gate does, and a tick stays.
	_profile.add_points(_profile.threshold(1))
	await _frames(4)
	_expect(q.is_step_done("d", "rank") and q.status("d") == &"open", "the rank step opens the quest (%s)" % str(q.status("d")))
	_expect(_toasts.any(func(t: Array) -> bool: return t[0] == &"new" and t[1] == "Nytt uppdrag:\n" + Loc.text("quest_d_title")), "with Nytt uppdrag (%s)" % str(_toasts))
	_profile.points = 0
	await _frames(3)
	_expect(q.is_step_done("d", "rank"), "a step stays ticked when the number it read goes down")
	_toasts.clear()

	# A boss ticks the steps of three quests, shows the hidden step and opens the next gate.
	_profile.clear_boss(1)
	await _frames(4)
	_expect(q.is_step_done("d", "beat") and q.is_step_done("g", "beat1") and q.status("g") == &"open", "boss 1 ticks Besegra and opens Grafikkort")
	_expect(_steps_of(q.entry("m")).has("gpu"), "and shows the card step of Marknad")
	_expect(q.status("d") == &"open", "Stationära datorer is not done with two of five steps")
	_toasts.clear()

	# The Toppklass card is one fact for two quests.
	q.note("card_toppklass")
	await _frames(3)
	_expect(q.is_step_done("m", "gpu") and q.is_step_done("g", "gpu"), "the card is one fact for Marknad and Grafikkort")
	_toasts.clear()

	# The errand of Nya medlemmen: out of the log until the player steps into S3, then four steps read from flags that other places set.
	_expect(q.status("n") == &"hidden" and not _ids_of(q.list()).has("n"), "the errand is out of the log until the player comes to S3")
	q.note("house:S3")
	await _frames(3)
	_expect(q.status("n") == &"open" and _steps_of(q.entry("n")) == ["talk", "marknad", "shops", "report"], "stepping into S3 opens it with four steps (%s)" % str(_steps_of(q.entry("n"))))
	_expect(_toasts.any(func(t: Array) -> bool: return t[0] == &"new" and t[1] == "Nytt uppdrag:\n" + Loc.text("quest_n_title")), "with Nytt uppdrag (%s)" % str(_toasts))
	for flag in ["met_newbie_s3", "seen_marknad_rules", "met_rep_unet"]:
		_profile.set_flag(flag)
	_expect(await _until(func() -> bool: return q.is_step_done("n", "talk") and q.is_step_done("n", "marknad"), 3.0), "the talk and Marknad steps tick from their flags")
	_expect(not q.is_step_done("n", "shops") and q.status("n") == &"open", "the store step waits for both reps")
	_profile.set_flag("met_rep_webhallon")
	_profile.set_flag("newbie_s3_done")
	_expect(await _until(func() -> bool: return q.status("n") == &"done", 3.0), "and the report finishes the errand")
	_expect(q.is_step_done("n", "shops") and q.is_step_done("n", "report"), "with all four steps ticked")
	_toasts.clear()

	# The report pays once when its talk has closed: the rows of data/errands.csv, in the payout box the other actions show.
	var community: Node = _main.get_node("Community")
	var likes_before: int = _profile.likes
	var points_before: int = _profile.points
	_expect(community.errand_owed("newbie_s3") and not _profile.has_flag("newbie_s3_paid"), "the report leaves the payout owed")
	_dialogue.finished.emit()
	_expect(await _until(func() -> bool: return _dialogue.active, 2.0), "the talk closing opens the payout box")
	_expect(_profile.likes == likes_before + _game.const_int("ERRAND_NEWBIE_LIKES") and _profile.points == points_before + _game.const_int("ERRAND_NEWBIE_POINTS"), "it paid %d Likes and %d Points (%d, %d)" % [_game.const_int("ERRAND_NEWBIE_LIKES"), _game.const_int("ERRAND_NEWBIE_POINTS"), _profile.likes - likes_before, _profile.points - points_before])
	_expect(_profile.has_flag("newbie_s3_paid") and not community.errand_owed("newbie_s3"), "and marked it paid")
	await _close_dialogue()
	var likes_paid: int = _profile.likes
	_dialogue.finished.emit()
	await _frames(6)
	_expect(not _dialogue.active and _profile.likes == likes_paid and community.pay_errand("newbie_s3") == Vector2i.ZERO, "a later talk pays nothing more")

	# Buggjägaren's Doom quest: out of the log until he files the suggestion or the item is found, three steps from flags, and its pay.
	_expect(q.status("doom") == &"hidden" and not _ids_of(q.list()).has("doom"), "the Doom quest is out of the log until Buggjägaren files it")
	_profile.set_flag("met_doom_s4")
	_expect(await _until(func() -> bool: return q.status("doom") == &"open", 3.0), "his suggestion opens it")
	_expect(_steps_of(q.entry("doom")) == ["talk", "find", "show"] and q.is_step_done("doom", "talk") and not q.is_step_done("doom", "find"), "with three steps, the talk ticked (%s)" % str(_steps_of(q.entry("doom"))))
	_expect(_toasts.any(func(t: Array) -> bool: return t[0] == &"new" and t[1] == "Nytt uppdrag:\n" + Loc.text("quest_doom_title")), "with Nytt uppdrag (%s)" % str(_toasts))
	_profile.set_flag("item_key_kylskap")
	_expect(await _until(func() -> bool: return q.is_step_done("doom", "find"), 3.0) and q.status("doom") == &"open", "the find ticks from the flag the pickup sets, and the quest waits for the report")
	_profile.set_flag("doom_s4_done")
	_expect(await _until(func() -> bool: return q.status("doom") == &"done", 3.0), "and the report finishes it")
	_toasts.clear()
	likes_before = _profile.likes
	points_before = _profile.points
	_expect(community.errand_owed("doom_s4"), "the report leaves the Doom payout owed")
	_dialogue.finished.emit()
	_expect(await _until(func() -> bool: return _dialogue.active, 2.0), "the talk closing opens its payout box")
	_expect(_profile.likes == likes_before + _game.const_int("ERRAND_DOOM_LIKES") and _profile.points == points_before + _game.const_int("ERRAND_DOOM_POINTS"), "it paid %d Likes and %d Points (%d, %d)" % [_game.const_int("ERRAND_DOOM_LIKES"), _game.const_int("ERRAND_DOOM_POINTS"), _profile.likes - likes_before, _profile.points - points_before])
	await _close_dialogue()
	_expect(_profile.has_flag("doom_s4_paid") and community.pay_errand("doom_s4") == Vector2i.ZERO, "once")

	# Pastamannen's Kisellotteriet: out of the log until he asks for a processor, two steps from flags, no payout of its own.
	_expect(q.status("delid") == &"hidden" and not _ids_of(q.list()).has("delid"), "Kisellotteriet is out of the log until Pastamannen asks")
	_profile.set_flag("met_delid_k4")
	_expect(await _until(func() -> bool: return q.status("delid") == &"open", 3.0), "his question opens it")
	_expect(_steps_of(q.entry("delid")) == ["talk", "give"] and q.is_step_done("delid", "talk") and not q.is_step_done("delid", "give"), "with two steps, the talk ticked (%s)" % str(_steps_of(q.entry("delid"))))
	_profile.set_flag("delid_k4_done")
	_expect(await _until(func() -> bool: return q.status("delid") == &"done", 3.0), "and the chip handed in finishes it")

	# Chassifrågaren's Gemtestet: out of the log until boss 3 is down or he asks (check_gem.gd starts it from boss 3 on the real
	# Main; boss 3 here would change the stats below), three steps from flags, no payout of its own.
	_expect(q.status("gem") == &"hidden" and not _ids_of(q.list()).has("gem"), "Gemtestet is out of the log before boss 3")
	_profile.set_flag("met_gem_d4")
	_expect(await _until(func() -> bool: return q.status("gem") == &"open", 3.0), "his ask opens it")
	_expect(_steps_of(q.entry("gem")) == ["talk", "clip", "test"] and q.is_step_done("gem", "talk") and not q.is_step_done("gem", "clip"), "with three steps, the talk ticked (%s)" % str(_steps_of(q.entry("gem"))))
	_profile.set_flag("item_key_gem")
	_expect(await _until(func() -> bool: return q.is_step_done("gem", "clip"), 3.0) and q.status("gem") == &"open", "the clip ticks from the flag the key list sets, and the quest waits for the test")
	_profile.set_flag("gem_d4_done")
	_expect(await _until(func() -> bool: return q.status("gem") == &"done", 3.0), "and the test finishes it")

	# The numbers of the log tab.
	var stats: Dictionary = q.stats()
	_expect(stats.stages == 1 and stats.stages_n == 4 and stats.collect_n == 5 and stats.collect == 0, "stats: 1/4 stages, 0/5 collectibles (%s)" % str(stats))
	_expect(_quests_script.format_time(0.0) == "0:00" and _quests_script.format_time(725.9) == "12:05" and _quests_script.format_time(3729.0) == "1:02:09" and _quests_script.format_time(-4.0) == "0:00", "format_time: 0:00, 12:05, 1:02:09")

	# The save round trip.
	q.wins = 3
	_save.write(true)
	var saved := _saved()
	var section: Dictionary = saved.get("quests", {})
	_expect(section.get("ticked", []).has("s.talk") and section.get("facts", []).has("region:M") and section.get("done", []).has("s") and int(section.get("wins", 0)) == 3, "the save has a quests section (%s)" % str(section.keys()))
	var text := FileAccess.get_file_as_string(SAVE_PATH)
	_session.new_game()
	await _frames(3)
	_expect(not q.is_step_done("s", "talk") and not q.has_fact("region:M") and q.status("s") == &"open" and q.wins == 0, "a new game forgets the log")
	_toasts.clear()
	_write(SAVE_PATH, text)
	_expect(_session.continue_game(), "the save loads")
	await _frames(8)
	_expect(q.is_step_done("s", "talk") and q.has_fact("region:M") and q.status("s") == &"done" and q.status("m") == &"done" and q.wins == 3, "and the log is back as it was (%s %s %s %s %d)" % [q.is_step_done("s", "talk"), q.has_fact("region:M"), q.status("s"), q.status("m"), q.wins])
	_expect(_toasts.is_empty(), "with no toast for what was already done (%s)" % str(_toasts))

	# A save from before the log: what the player has done counts, quietly.
	var old := _saved()
	old.erase("quests")
	var flags: Dictionary = old.get("flags", {})
	flags["met_stammisen_s1"] = true
	flags["boss_1"] = true
	old["flags"] = flags
	_write(SAVE_PATH, JSON.stringify(old))
	_expect(_session.continue_game(), "a save without a quests section loads")
	await _frames(8)
	_expect(q.is_step_done("s", "talk") and q.is_step_done("d", "beat") and q.status("d") == &"open", "its flags tick their steps (%s)" % str(q.status("d")))
	_expect(_toasts.is_empty(), "and nobody is told about each of them (%s)" % str(_toasts))
	_session.new_game()
	await _frames(3)
	_parts += 1


# ---- part 3: the log screen ----

func _check_log_screen() -> void:
	var pause: Node = _menus.pause_menu
	var screen: Node = _menus.quest_screen
	_profile.set_flag("met_stammisen_s1")
	await _frames(4)
	_toasts.clear()
	await _key(KEY_ESCAPE)
	_expect(paused and pause.is_open and _labels(pause.menu) == ["Fortsätt", "Uppdrag", "Karta", "Inställningar", "Till titelskärmen"], "the pause menu has Uppdrag (%s)" % str(_labels(pause.menu)))
	await _key(KEY_DOWN)
	await _key(KEY_Z)
	_expect(screen.is_open and screen.list.active and not pause.menu.active, "Uppdrag opens the log")

	# A new game: Kom igång is the only quest under way. The four gated areas are locked, which the log does not show.
	var rows: Array[String] = []
	for entry: Dictionary in _quests.list_with(&"open"):
		rows.append("%s|Pågår" % entry.title)
	var shown: Array[String] = []
	for row: Dictionary in screen.list.rows:
		shown.append("%s|%s" % [row.label, row.value])
	_expect(shown == rows and shown == ["Kom igång|Pågår"], "the list shows the quest under way and nothing that has not begun (%s)" % str(shown))
	_expect(_quests.status("d") == &"locked" and screen._open_entries.size() == 1 and screen._done_entries.is_empty(), "although the areas are locked, not hidden (%s)" % str(_quests.status("d")))
	_expect(screen._next.text == "Kommentera nyhetsartikeln.", "under it, the step the player is on (%s)" % screen._next.text)

	# Avklarade has nothing yet. There is no row for the cursor, so the Tillbaka row takes the keys.
	await _key(KEY_RIGHT)
	_expect(screen.view == 0 and screen.tab == 1 and not screen.list.visible and not screen.list.active, "Right opens Avklarade")
	_expect(screen._empty.visible and screen._empty.text == "Inga avklarade uppdrag ännu." and screen.back.active and screen._next.text == "", "which says it is empty (%s)" % screen._empty.text)
	await _key(KEY_RIGHT)
	_expect(screen.view == 2 and screen.tab == 2 and not screen._empty.visible, "Right again opens Logg")
	await _key(KEY_LEFT)
	await _key(KEY_LEFT)
	_expect(screen.view == 0 and screen.tab == 0 and screen.list.active and screen.list.index == 0 and not screen.back.active and not screen._empty.visible, "Left twice is back on Uppdrag")
	await _key(KEY_ESCAPE)
	await _frames(2)
	_expect(not paused and not screen.is_open, "Esc closes the log")

	# The log has no way to empty the Uppdrag tab with eleven quests, so a log with every quest finished is made by hand: its tab
	# says so and still switches.
	await _key(KEY_ESCAPE)
	await _key(KEY_DOWN)
	await _key(KEY_Z)
	screen.set("_open_entries", [] as Array[Dictionary])
	screen._show_list(0, 0)
	_expect(screen._empty.visible and screen._empty.text == "Inga pågående uppdrag." and screen.back.active and not screen.list.active, "with no quest under way Uppdrag says so (%s)" % screen._empty.text)
	await _key(KEY_RIGHT)
	_expect(screen.tab == 1 and screen.view == 0, "and Right still switches tab")
	await _key(KEY_Z)
	_expect(not screen.is_open and pause.menu.active and pause.is_open, "A on its Tillbaka row closes the log, the pause menu is back")
	await _key(KEY_ESCAPE)
	await _frames(2)
	_expect(not paused and not pause.is_open, "Esc resumes")

	# Marknad and Stationära datorer under way, Dagens fynd done.
	for fact in ["region:M", "region:D", "region:F", "fynd_bargain", "bought_retail_gear"]:
		_quests.note(fact)
	await _frames(4)
	_toasts.clear()
	_expect(_ids_of(_quests.list_with(&"open")) == ["s", "m", "d"] and _ids_of(_quests.list_with(&"done")) == ["f"], "Quests.list_with sorts them by status (%s %s)" % [str(_ids_of(_quests.list_with(&"open"))), str(_ids_of(_quests.list_with(&"done")))])
	_expect(_ids_of(_quests.list()) == ["s", "m", "f", "d", "g", "k", "o"], "list() still has the locked ones (%s)" % str(_ids_of(_quests.list())))
	await _key(KEY_ESCAPE)
	await _key(KEY_DOWN)
	await _key(KEY_Z)
	_expect(screen.is_open and screen.list.active and screen.tab == 0, "the log opens on Uppdrag")
	rows = []
	for entry: Dictionary in _quests.list_with(&"open"):
		rows.append("%s|Pågår" % entry.title)
	shown = []
	for row: Dictionary in screen.list.rows:
		shown.append("%s|%s" % [row.label, row.value])
	_expect(shown == rows and shown.size() == 3, "the list shows the three quests under way with their status (%s)" % str(shown))
	for id in ["f", "g", "k", "o"]:
		_expect(not _labels(screen.list).has(Loc.text("quest_%s_title" % id)), "%s is not among them" % id)
	_expect(screen._next.text == "Kommentera nyhetsartikeln.", "under it, the step the player is on (%s)" % screen._next.text)
	await _key(KEY_DOWN)
	_expect(screen._next.text == Loc.text("quest_m_read"), "the line follows the cursor (%s)" % screen._next.text)

	# The Avklarade tab.
	await _key(KEY_RIGHT)
	_expect(screen.view == 0 and screen.tab == 1 and screen.list.active and screen.list.index == 0 and not screen._empty.visible, "Right opens Avklarade")
	_expect(_labels(screen.list) == [Loc.text("quest_f_title")] and screen.list.rows[0].value == "Klart", "it lists the finished quest, as Klart (%s)" % str(screen.list.rows))
	_expect(screen._next.text == "", "with no step to go on with")
	await _key(KEY_Z)
	_expect(screen.view == 1 and screen.current == "f" and screen.step_labels.size() == 2, "A opens it with its two steps")
	var done_color: Color = screen.step_labels[0].get_theme_color(&"font_color")
	_expect(done_color == screen.step_labels[1].get_theme_color(&"font_color"), "both ticked")
	await _key(KEY_RIGHT)
	_expect(screen.current == "f", "Right has no other finished quest to go to (%s)" % screen.current)
	await _key(KEY_X)
	_expect(screen.view == 0 and screen.tab == 1 and screen.list.active, "B goes back to the Avklarade list")

	# The Logg tab.
	await _key(KEY_RIGHT)
	_expect(screen.view == 2 and screen.tab == 2 and screen.back.active and not screen.list.active, "Right opens Logg")
	var lines: Array[String] = []
	for label: Label in screen._log_lines:
		lines.append(label.text)
	_expect(lines[1] == "Samlarobjekt: 0/5" and lines[2] == "Bossar: 0/4" and lines[3] == "Vunna diskussioner: 0" and lines[0].begins_with("Speltid: 0:"), "the tab shows the run's numbers (%s)" % str(lines))
	await _key(KEY_RIGHT)
	_expect(screen.view == 2 and screen.tab == 2, "there is no tab after it")
	await _key(KEY_LEFT)
	_expect(screen.view == 0 and screen.tab == 1, "Left goes back to Avklarade")
	await _key(KEY_LEFT)
	_expect(screen.view == 0 and screen.tab == 0 and screen.list.active and screen.list.index == 0, "and to the list")
	await _key(KEY_LEFT)
	_expect(screen.tab == 0 and screen.list.active, "there is no tab before it")

	# A quest in detail.
	await _key(KEY_Z)
	_expect(screen.view == 1 and screen.current == "s" and screen.back.active, "A opens the quest")
	var texts: Array[String] = []
	for label: Label in screen.step_labels:
		texts.append(label.text)
	_expect(texts == ["Prata med Stammisen.", "Kommentera nyhetsartikeln.", "Svara på den obesvarade frågan.", "Gå ut och besök en annan sektion."], "with its four steps (%s)" % str(texts))
	_expect(screen.step_labels[0].get_theme_color(&"font_color") != screen.step_labels[1].get_theme_color(&"font_color"), "the ticked one has another colour")
	await _key(KEY_RIGHT)
	_expect(screen.current == "m" and screen.step_labels.size() == 2, "Right shows the next quest under way (%s)" % screen.current)
	await _key(KEY_LEFT)
	await _key(KEY_LEFT)
	_expect(screen.current == "d", "Left wraps to the last of them (%s)" % screen.current)
	await _key(KEY_X)
	_expect(screen.view == 0 and screen.tab == 0 and screen.list.active and screen.list.index == 2, "B goes back to the list with the cursor on that quest (%d)" % screen.list.index)
	await _key(KEY_X)
	_expect(not screen.is_open and pause.menu.active and pause.is_open and paused, "B on the list closes the log and the pause menu is back")
	await _key(KEY_Z)
	_expect(screen.is_open and screen.tab == 0, "the log opens again from the cursor's row, on Uppdrag")
	await _key(KEY_ESCAPE)
	await _frames(2)
	_expect(not paused and not screen.is_open and not pause.is_open, "Esc closes the log and the pause menu together")

	# During a dialogue the pause menu cannot leave (a dialogue is a coroutine), but the log leaves nothing, so it is there.
	_dialogue.say(["ui_coffee_use"])
	await _frames(3)
	_expect(_dialogue.active, "a dialogue is running")
	await _key(KEY_ESCAPE)
	_expect(_labels(pause.menu) == ["Fortsätt", "Uppdrag", "Inställningar"], "Uppdrag is there during a dialogue, the way to the title is not (%s)" % str(_labels(pause.menu)))
	await _key(KEY_DOWN)
	await _key(KEY_Z)
	_expect(screen.is_open and screen.list.active and not pause.menu.active, "Uppdrag opens the log over a dialogue")
	await _key(KEY_X)
	_expect(not screen.is_open and pause.menu.active and pause.is_open and _dialogue.active, "B goes back to the pause menu and the dialogue is still there")
	await _key(KEY_ESCAPE)
	await _frames(2)
	_expect(not paused and not pause.is_open and _dialogue.active, "Esc resumes into the same dialogue")
	await _close_dialogue()
	_parts += 1


# ---- part 4: the room the texts have ----

func _check_widths() -> void:
	var screen: Node = _menus.quest_screen
	var probe := Label.new()
	screen.root.add_child(probe)
	var widest := 0.0
	for quest: Dictionary in _quests._quests:
		for step: Dictionary in quest.steps:
			probe.text = _quests.step_text(step)
			var w := probe.get_combined_minimum_size().x
			widest = maxf(widest, w)
			_expect(STEP_X + w <= PANEL_RIGHT, "step %s.%s fits the panel: %d px (%s)" % [quest.id, step.id, w, probe.text])
			_expect(NEXT_X + w <= SCREEN_RIGHT, "step %s.%s fits the line under the panel" % [quest.id, step.id])
		probe.text = Loc.text("quest_%s_title" % quest.id)
		var title_w := probe.get_combined_minimum_size().x
		_expect(16 + title_w + 60 <= PANEL_RIGHT, "title of %s and a status tag fit one row (%d px)" % [quest.id, title_w])
		for key in ["quest_toast_new", "quest_toast_done"]:
			for line in Loc.text(key, {"title": Loc.text("quest_%s_title" % quest.id)}).split("\n"):
				probe.text = line
				_expect(probe.get_combined_minimum_size().x + 16 <= 320, "toast line '%s' fits the screen" % line)
	for key in ["quest_stat_time", "quest_stat_collect", "quest_stat_stages", "quest_stat_wins"]:
		probe.text = Loc.text(key, {"time": "99:59:59", "count": 999, "n": 99})
		_expect(16 + probe.get_combined_minimum_size().x <= PANEL_RIGHT, "%s fits the Logg tab" % key)
	for key in ["quest_empty", "quest_empty_done"]:
		probe.text = Loc.text(key)
		_expect(16 + probe.get_combined_minimum_size().x <= PANEL_RIGHT, "%s fits the panel" % key)
	# The three tab names, the gaps between them and an arrow beyond each end fit the screen's width.
	var tabs_w := 2 * 16.0 + 2 * 14.0
	for key in ["quest_menu_title", "quest_menu_done", "quest_menu_log"]:
		probe.text = Loc.text(key)
		tabs_w += probe.get_combined_minimum_size().x
	_expect(tabs_w <= 320.0 - 2 * 8.0, "the three tabs fit the top row (%d px)" % tabs_w)
	# The ending: every box line, the credits and the statistics fit 320 px (a credits line has the whole width).
	var epilogue := Loc.series("ending_epilogue")
	for n in epilogue.size():
		for line in Loc.text(epilogue[n]).split("\n"):
			probe.text = line
			_expect(probe.get_combined_minimum_size().x <= 288, "epilogue %d line '%s' fits its box" % [n + 1, line])
	for key in _ending_script().CAST_KEYS + ["ending_thanks", "ending_vote"]:
		for line in Loc.text(key).split("\n"):
			probe.text = line
			_expect(probe.get_combined_minimum_size().x <= 312, "credits line '%s' fits the screen" % line)
	for key in ["ending_title", "ending_credits_title"]:
		probe.text = Loc.text(key)
		_expect(probe.get_combined_minimum_size().x * 2.0 <= 320, "%s fits at double size" % key)
	# The hacked notice: its heading in the red bar, the lines inside the panel's margins, the CAPTCHA inside its band.
	for pair: Array in [["ending_hack_title", 288], ["ending_hack_body", 280], ["ending_hack_thanks", 280], ["ending_hack_sign", 280], ["ending_hack_captcha", 268], ["ending_to_be_continued", 320]]:
		for line in Loc.text(pair[0]).split("\n"):
			probe.text = line
			_expect(probe.get_combined_minimum_size().x <= pair[1], "%s line '%s' fits its %d px" % [pair[0], line, pair[1]])
	for n in 6:
		probe.text = Loc.text("ending_rank_%d" % (n + 1))
		_expect(probe.get_combined_minimum_size().x <= 288, "verdict %d fits the statistics panel" % (n + 1))
	probe.text = Loc.text("ending_stats_cheat")
	_expect(probe.get_combined_minimum_size().x <= 280, "the cheat line fits the statistics panel")
	probe.free()
	_expect(widest > 100.0, "the measure worked: the widest step is %d px" % widest)
	_parts += 1


# ---- part 5: the ending ----

func _check_ending() -> void:
	var screen: Node = _ending.screen
	_expect(not _ending.running and not screen.is_open, "no ending runs before the last boss")
	_expect(not screen.visible and screen.layer == 31 and screen.process_mode == Node.PROCESS_MODE_ALWAYS, "the ending screen is hidden until it opens, above the other screens, and runs while paused")
	_expect(not _menus.quest_screen.visible, "the quest log is hidden until it opens")
	_expect(not _menus.pause_menu.visible and _menus.pause_menu.layer == 30 and _menus.pause_menu.process_mode == Node.PROCESS_MODE_ALWAYS, "the pause menu is hidden until it opens (its box sat in the corner before)")
	_profile.add_likes(7)
	_profile.add_points(120)
	_ending.play()
	await _frames(3)
	_expect(_ending.running and screen.is_open and screen.phase == &"reveal", "play() opens the reveal of twist A")
	_expect(_ow.locked and not _hud_visible(), "the overworld is locked and the HUD is gone")
	_expect(_parts_shown(screen) == ["sky", "cast"], "the reveal opens on the night street and its cast, a beat with no box (%s)" % str(_parts_shown(screen)))
	_expect(screen.cast_shown() == [&"player", &"troll"] and screen.troll_frame == 0, "Swec-gubben and the beaten Stortrollet on his throne (%s, frame %d)" % [str(screen.cast_shown()), screen.troll_frame])
	await _key(KEY_ESCAPE)
	_expect(not paused and not _menus.pause_menu.is_open, "the pause menu does not open in the ending")
	_expect(not _profile.has_flag("reveal_seen"), "the reveal is not marked before it is answered")
	await _play_reveal(screen, 2)
	_expect(_profile.has_flag("reveal_seen") and _profile.has_flag("reveal_tone_snall") and not _profile.has_flag("reveal_tone_saklig"), "the answer marks the reveal and its tone, Snäll")
	_expect(await _until(func() -> bool: return _saved().get("flags", {}).get("reveal_seen") == true, 3.0), "and is saved")
	_expect(not _profile.has_flag("ending_done"), "the ending itself is not marked yet")
	_expect(screen.phase == &"title", "the title card follows the reveal (%s)" % screen.phase)
	_expect(_parts_shown(screen) == ["card"], "the title card is alone on the ink (%s)" % str(_parts_shown(screen)))
	await _key(KEY_Z)
	_expect(screen.phase == &"title", "a press right after the card came up does not skip it")
	await _wait(1.3)
	await _key(KEY_Z)
	_expect(screen.phase == &"epilogue", "a press after a moment moves on to the epilogue")
	_expect(_parts_shown(screen) == ["sky", "mascot", "box"], "the epilogue shows the skyline, the mascot and the box (%s)" % str(_parts_shown(screen)))
	var epilogue := Loc.series("ending_epilogue")
	for n in epilogue.size():
		var want := Loc.text(epilogue[n])
		_expect(screen.box_text == want, "box %d shows its text" % (n + 1))
		_expect(is_equal_approx(screen._sky.lit, screen.LIT[n]) and screen._sky.sky == screen.SKY[n], "box %d: the skyline has lit %d%%" % [n + 1, int(screen.LIT[n] * 100)])
		await _wait(0.1)
		_expect(screen._box_label.visible_characters < want.length(), "box %d types its text" % (n + 1))
		await _key(KEY_Z)
		_expect(screen._box_label.visible_characters >= want.length(), "A shows the rest of box %d at once" % (n + 1))
		await _key(KEY_Z)
	_expect(screen.phase == &"credits", "after the seventh box the credits roll (%s)" % screen.phase)
	_expect(_parts_shown(screen) == ["credits"], "the credits are alone on the ink (%s)" % str(_parts_shown(screen)))
	var speed: float = _game.const_float("CREDITS_SPEED")
	var at: float = screen.scroll
	await _wait(1.0)
	var slow: float = screen.scroll - at
	_expect(absf(slow - speed) < speed * 0.2, "the credits scroll at CREDITS_SPEED: %.1f px in a second (%.1f)" % [slow, speed])
	at = screen.scroll
	Input.action_press(&"btn_a")
	await _wait(1.0)
	var fast: float = screen.scroll - at
	_expect(fast > slow * (_game.const_float("CREDITS_FAST_MULT") - 1.0), "holding A makes them faster: %.1f px in a second" % fast)
	_expect(screen.glitch_level() == 0.0, "the credits are whole until Grindvakten's line has risen (%.2f)" % screen.glitch_level())
	_expect(await _until(func() -> bool: return screen.glitch_level() > 0.0, 5.0), "then they begin to glitch")
	Input.action_release(&"btn_a")
	_expect(is_equal_approx(screen.glitch_level(), screen.GLITCH_SUBTLE) and _game.VIEW_SIZE.y - screen.scroll + screen._gate_y <= screen.GLITCH_FROM_Y, "a little, from his line on (%.2f)" % screen.glitch_level())
	_expect(screen.scroll < screen.scroll_end, "the end is not reached yet")
	await _key(KEY_X)
	_expect(is_equal_approx(screen.scroll, screen.scroll_end), "B skips to the end of the credits")
	_expect(await _until(func() -> bool: return screen.glitch_level() >= 1.0, screen.GLITCH_RAMP_SEC + 1.0), "and they fall apart while the last line rests")
	_expect(await _until(func() -> bool: return screen.phase == &"hack", maxf(_game.const_float("CREDITS_END_HOLD_SEC"), screen.GLITCH_RAMP_SEC) + 2.0), "then the hacked notice cuts in")
	_expect(_parts_shown(screen) == ["hack"] and is_equal_approx(screen.glitch_level(), screen.GLITCH_NOTICE), "alone on the ink, the glitch lower over it (%s, %.2f)" % [str(_parts_shown(screen)), screen.glitch_level()])
	await _key(KEY_Z)
	_expect(screen.phase == &"hack", "a press right after it came up does not skip it")
	await _wait(screen.NOTICE_MIN_SEC + 0.1)
	await _key(KEY_Z)
	_expect(screen.phase == &"cliff" and _parts_shown(screen) == ["cliff"] and screen.glitch_level() == 0.0, "then Fortsättning följer..., alone and whole (%s)" % screen.phase)
	_expect(not _profile.has_flag("hack_teased"), "the cliffhanger is marked only when it has been read")
	await _key(KEY_Z)
	_expect(screen.phase == &"cliff", "an early press does not skip it either")
	await _wait(screen.CLIFF_MIN_SEC + 0.1)
	await _key(KEY_Z)
	_expect(await _until(func() -> bool: return screen.phase == &"stats", 2.0), "and the statistics follow")
	_expect(_profile.has_flag("hack_teased"), "the cliffhanger is marked")
	_expect(_parts_shown(screen) == ["stats"], "the statistics are alone on the ink (%s)" % str(_parts_shown(screen)))
	var numbers: Dictionary = _ending.numbers()
	var want_lines: Array[String] = [numbers.time, numbers.rank, numbers.likes, numbers.points, numbers.collect]
	# the play time goes on while the check reads it: a second may have turned between the screen and `numbers()`
	var shown_lines: Array[String] = screen.stats_lines.duplicate()
	_expect(shown_lines.size() == 5 and shown_lines[0].begins_with("Speltid: "), "the statistics begin with the play time (%s)" % str(shown_lines))
	shown_lines[0] = want_lines[0]
	_expect(shown_lines == want_lines, "the statistics show time, rank, Likes, Points, collectibles (%s)" % str(screen.stats_lines))
	_expect(numbers.points == "Inlägg: %d" % _profile.points and numbers.likes == "Upp-tummar: %d" % _profile.likes and numbers.rank == "Rang: %s" % _profile.rank_name(), "from the profile (%s)" % str(numbers))
	_expect(numbers.verdict == Loc.text("ending_rank_%d" % (_profile.rank + 1)), "the verdict follows the rank (%s)" % numbers.verdict)
	_expect(not numbers.has("cheat"), "no cheat line without the Konami code")
	_expect(_profile.has_flag("ending_done"), "the flag ending_done is set")
	_expect(await _until(func() -> bool: return _saved().get("flags", {}).get("ending_done") == true, 3.0), "and saved")
	await _wait(0.7)
	await _key(KEY_Z)
	_expect(screen.phase == &"end" and screen.menu.active, "A leaves the statistics for the last question")
	_expect(_parts_shown(screen) == ["end"], "the last question is alone on the ink (%s)" % str(_parts_shown(screen)))
	_expect(_labels(screen.menu) == ["Utforska Sajten igen", "Till titelskärmen"], "with the two answers (%s)" % str(_labels(screen.menu)))
	var answers: Array[StringName] = []
	_ending.finished.connect(func(c: StringName) -> void: answers.append(c))
	await _key(KEY_Z)
	_expect(await _until(func() -> bool: return not _ending.running, WAIT), "the first answer ends it")
	_expect(answers == [&"roam"] and not screen.is_open and not _ow.locked and _hud_visible(), "Utforska Sajten igen: back in the overworld, free, with the HUD (%s)" % str(answers))
	_expect(not paused and _toast.queued() == 0, "and the toasts of the run are gone")
	await _key(KEY_ESCAPE)
	_expect(paused and _menus.pause_menu.is_open, "the pause menu works again")
	await _key(KEY_ESCAPE)
	await _frames(2)

	# The cheat line, and the other answer.
	_profile.set_flag("cheat_konami")
	_expect(_ending.numbers().get("cheat") == "Fusk: Konami-koden. Vi dömer inte.", "with the Konami cheat there is a line for it")
	_ending.play()
	await _skip_to_end(screen)
	_expect(screen.phase == &"end" and screen.stats_lines.size() == 6, "the statistics then have six lines")
	var old_main := _main.get_instance_id()
	answers.clear()
	await _key(KEY_DOWN)
	await _key(KEY_Z)
	_expect(answers == [&"title"], "Till titelskärmen is the second answer (%s)" % str(answers))
	_expect(await _until(_reloaded.bind(old_main), WAIT), "and Main starts over")
	await _frames(3)
	_main = current_scene
	_attach()
	_expect(not _profile.in_game and _ow.locked, "the new Main is on the title")
	_expect(_saved().get("flags", {}).get("ending_done") == true, "the save holds ending_done")
	_parts += 1
	_main.queue_free()
	await _frames(3)


# ---- part 6: the two ways in ----

func _check_triggers() -> void:
	await _boot()
	var screen: Node = _ending.screen
	var seen_at_resolved: Array = []
	var tunes: Array[StringName] = []
	_audio.music_changed.connect(func(id: StringName) -> void: tunes.append(id))
	_ow.start("O1", Vector2i(6, 6), Vector2i.UP)  # an area whose tune is not the hub's, the ending's
	await _frames(3)
	_expect(_audio.current_music() == &"ovriga", "in Övriga ämnen the tune is ovriga (%s)" % _audio.current_music())
	_em.resolved.connect(func(plan: Dictionary, _result: Dictionary, rewards: Dictionary) -> void:
		if plan.get("stage_id") == "B4" and rewards.get("outcome") == "clear":
			seen_at_resolved.append([_ending.running, screen.is_open, _ow.visible]))
	# A defeat in B4 and a clear of B1 are no ending.
	_em.start({"kind": "boss", "stage_id": "B4", "mode": "stub_stage", "stub_outcome": "fail"})
	_expect(await _until(func() -> bool: return _em.running, 3.0) and await _until(func() -> bool: return not _em.running, WAIT), "a lost B4 ends")
	_em.start({"kind": "boss", "stage_id": "B1", "mode": "stub_stage"})
	_expect(await _until(func() -> bool: return _em.running, 3.0) and await _until(func() -> bool: return not _em.running, WAIT), "a cleared B1 ends")
	_expect(await _until(func() -> bool: return _dialogue.active, 3.0) and _dialogue._box.speaker_name == Loc.text("boss_troll_reply_title"), "with Stortrollet's reply in the thread (%s)" % _dialogue._box.speaker_name)
	await _close_dialogue()
	await _frames(5)
	_expect(_ending.plays == 0 and not _ending.running and not _profile.has_boss(4), "neither starts the ending")
	# A cleared B4.
	_em.start({"kind": "boss", "stage_id": "B4", "mode": "stub_stage"})
	_expect(await _until(func() -> bool: return _ending.running, WAIT), "a cleared B4 starts the ending")
	_expect(seen_at_resolved.size() == 1 and seen_at_resolved[0][0] == true and seen_at_resolved[0][1] == true, "while the screen is still covered: the ending is up before the fade back (%s)" % str(seen_at_resolved))
	_expect(await _until(func() -> bool: return not _em.running, WAIT), "the encounter hands back")
	await _frames(3)
	_expect(_profile.has_boss(4) and _ow.locked and screen.is_open and not _hud_visible(), "boss 4 is down, the overworld stays locked and the HUD away")
	_expect(screen.phase == &"reveal", "the sequence goes on with the reveal (%s)" % screen.phase)
	await _frames(10)
	_expect(_audio.current_music() == &"hub", "the ending plays the hub's tune, not the area's the director returned to (%s, %s)" % [_audio.current_music(), str(tunes)])
	await _skip_to_end(screen)
	await _key(KEY_Z)
	_expect(await _until(func() -> bool: return not _ending.running, WAIT) and not _ow.locked, "Utforska Sajten igen")
	await _frames(3)
	_expect(_audio.current_music() == &"ovriga", "and the area's tune is back (%s)" % _audio.current_music())
	_expect(_ending.plays == 1 and _profile.has_flag("ending_done"), "it played once and is marked")
	_expect(_tones() == [&"saklig"], "with one tone, the one answered (%s)" % str(_tones()))
	# The same stage again.
	_em.start({"kind": "boss", "stage_id": "B4", "mode": "stub_stage"})
	_expect(await _until(func() -> bool: return _em.running, 3.0) and await _until(func() -> bool: return not _em.running, WAIT), "B4 can be cleared again")
	await _frames(5)
	_expect(_ending.plays == 1 and not _ending.running, "and does not play the ending twice")

	# A save that holds boss 4 without the flag (quit during the ending, or older than the ending). This one quit after the reveal was
	# answered, so the ending goes on at the title card and the question is not asked again.
	var data := _saved()
	var flags: Dictionary = data.get("flags", {})
	flags.erase("ending_done")
	flags["boss_4"] = true
	data["flags"] = flags
	var text := JSON.stringify(data)
	_session.new_game()
	await _frames(3)
	_write(SAVE_PATH, text)
	var resumed: Array[StringName] = []
	var log_resumed := func(phase: StringName) -> void: resumed.append(phase)
	screen.phase_changed.connect(log_resumed)
	_expect(_session.continue_game(), "the save loads")
	_expect(await _until(func() -> bool: return _ending.running, 2.0), "a loaded game with boss 4 and no flag starts the ending")
	_expect(_ending.plays == 2 and screen.is_open and _ow.locked, "after the load settles (%d)" % _ending.plays)
	await _skip_to_end(screen)
	await _key(KEY_Z)
	_expect(await _until(func() -> bool: return not _ending.running, WAIT), "and ends")
	screen.phase_changed.disconnect(log_resumed)
	_expect(not resumed.has(&"reveal") and not resumed.is_empty() and resumed[0] == &"title", "the reveal answered before the quit is not played again: it starts at the title card (%s)" % str(resumed))
	_expect(_tones() == [&"saklig"], "and the save keeps the one tone it had (%s)" % str(_tones()))
	var plays: int = _ending.plays
	_write(SAVE_PATH, JSON.stringify(_saved()))
	_expect(_session.continue_game(), "the save with the flag loads")
	await _frames(20)
	_expect(_ending.plays == plays and not _ending.running, "with the flag the ending does not start again")
	# A save that saw the ending before the reveal existed (1.2 and older): the reveal alone, then the overworld again.
	data = _saved()
	flags = data.get("flags", {})
	for flag: String in flags.keys():
		if flag.begins_with("reveal_"):
			flags.erase(flag)
	data["flags"] = flags
	_write(SAVE_PATH, JSON.stringify(data))
	_expect(_session.continue_game(), "a save that saw the ending before the reveal loads")
	_expect(await _until(func() -> bool: return _ending.running and screen.phase == &"reveal", 2.0), "and the reveal starts")
	_expect(_ending.reveals == 1 and _ending.plays == plays and screen.phase == &"reveal", "the reveal alone, not the whole ending (%d, %d, %s)" % [_ending.reveals, _ending.plays, screen.phase])
	var seen: Array[StringName] = []
	var log_phase := func(phase: StringName) -> void: seen.append(phase)
	screen.phase_changed.connect(log_phase)
	var until := _clock.seconds + 60.0
	while _ending.running and _clock.seconds < until:
		await _key(KEY_Z)  # the first row of the tone question: Saklig
		await _wait(0.15)
	_expect(not _ending.running and not _ow.locked and _hud_visible(), "it ends back in the overworld, free, with the HUD")
	_expect(_profile.has_flag("reveal_seen") and _profile.has_flag("reveal_tone_saklig") and _ending.reveal_tone == &"saklig", "answered Saklig, and marked")
	_expect(_profile.has_flag("hack_teased") and seen == [&"hack", &"cliff"], "and the cliffhanger came after it (%s)" % str(seen))
	screen.phase_changed.disconnect(log_phase)
	_write(SAVE_PATH, JSON.stringify(_saved()))
	_expect(_session.continue_game(), "the save with the reveal loads")
	await _frames(20)
	_expect(_ending.reveals == 1 and _ending.plays == plays and not _ending.running, "and plays nothing again")
	flags = _saved().get("flags", {})
	flags.erase("boss_4")
	flags.erase("ending_done")
	data = _saved()
	data["flags"] = flags
	_write(SAVE_PATH, JSON.stringify(data))
	_expect(_session.continue_game(), "a save before boss 4 loads")
	await _frames(20)
	_expect(_ending.plays == plays and not _ending.running, "and starts nothing")
	_parts += 1
	_main.queue_free()
	await _frames(3)


# ---- helpers ----

## The reveal tones the profile holds, in the order of `Ending.REVEAL_TONES` (one, once the reveal is answered).
func _tones() -> Array[StringName]:
	var held: Array[StringName] = []
	for tone: StringName in [&"saklig", &"syrlig", &"snall"]:
		if _profile.has_flag("reveal_tone_" + String(tone)):
			held.append(tone)
	return held


func _boot() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("show_title", false)
	root.add_child(_main)
	current_scene = _main
	_attach()
	await _frames(3)


## Finds the parts of the running Main (after a boot or a reload).
func _attach() -> void:
	_menus = _main.get_node("Menus")
	_ow = _main.get_node("ModeHost").get_child(0)
	_quests = _main.get_node("Quests")
	_toast = _main.get_node("QuestToast")
	_ending = _main.get_node("Ending")
	_ending.set("act", null)  # the ending as 1.3 had it: the act after the credits is check_hack's (see the header)
	_session = _main.get_node("Session")
	_toasts.clear()
	_quests.toast.connect(func(kind: StringName, text: String) -> void: _toasts.append([kind, text]))


func _reloaded(old_id: int) -> bool:
	return current_scene != null and current_scene.get_instance_id() != old_id


## Which parts of the ending screen are showing, by name: the screen hides all of them and shows what a phase needs.
func _parts_shown(screen: Node) -> Array[String]:
	var out: Array[String] = []
	for part: Array in [["card", screen._card], ["sky", screen._sky], ["mascot", screen._mascot], ["cast", screen._cast], ["talk", screen._talk], ["box", screen._box_panel], ["credits", screen._credits], ["hack", screen._hack], ["cliff", screen._cliff], ["stats", screen._stats], ["end", screen._end]]:
		if (part[1] as CanvasItem).visible:
			out.append(part[0])
	return out


func _hud_visible() -> bool:
	return (_main.get_node("Ui/Hud") as Control).visible


func _ids_of(entries: Array) -> Array[String]:
	var out: Array[String] = []
	for entry: Dictionary in entries:
		out.append(String(entry.id))
	return out


func _steps_of(entry: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for step: Dictionary in entry.steps:
		out.append(String(step.id))
	return out


func _labels(list: Node) -> Array[String]:
	var out: Array[String] = []
	for row: Dictionary in list.rows:
		out.append(String(row.label))
	return out


## A real key press and release, as the browser sends them.
func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	await _frames(2)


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


## Presses through the ending (A for the boxes, the reveal's first answer and the statistics, B for the credits) until the last
## question is up. The reveal's box takes a press as soon as it opens, so it goes faster there.
func _skip_to_end(screen: Node) -> void:
	var until := _clock.seconds + 150.0
	while screen.phase != &"end" and _clock.seconds < until:
		await _key(KEY_X if screen.phase == &"credits" else KEY_Z)
		await _wait(0.15 if screen.phase == &"reveal" else 0.7)


## Reads the reveal box by box with real key presses, each box's text, its speaker and who stands on the street, and answers the
## tone question with the row `tone_row` (0 Saklig, 1 Syrlig, 2 Snäll, the order of `Dialogue.TONES`).
func _play_reveal(screen: Node, tone_row: int) -> void:
	var talk: Node = screen._talk
	var rules: Variant = _ending_rules()
	for line: Array in rules.REVEAL:
		if String(line[0]).is_empty():
			if line[2] == "unmask":
				await _watch_unmask(screen)
			continue
		if line[0] == "ending_reveal_ok":
			_expect(screen.cast_shown() == [&"player", &"troll"] and screen.troll_frame == 0, "Stortrollet still wears his troll face when he speaks (%s)" % str(screen.cast_shown()))
		await _read_reveal_box(screen, line)
		if line[0] == "ending_reveal_chair":
			_expect(screen.cast_shown() == [&"player", &"stammisen"] and screen.troll_frame == screen.FACE_OFF_FRAME + 1, "then Stammisen sits on the throne, the troll face in his lap (%s, frame %d)" % [str(screen.cast_shown()), screen.troll_frame])
		if line[0] == "ending_reveal_mod":
			_expect(screen.cast_shown() == [&"moderator", &"player", &"stammisen"], "the Moderator walks in with his line (%s)" % str(screen.cast_shown()))
	await _wait(0.2)
	_expect(int(talk.state) == 3 and talk.speaker_name == Loc.text("ui_player_name") and screen.box_text == Loc.text("ui_tone_prompt"), "then the player picks a tone (%d, %s)" % [int(talk.state), talk.speaker_name])
	var want: Array[String] = []
	for key: String in _dialogue.TONE_KEYS:
		want.append(Loc.text(key))
	_expect(talk._options == want, "from the game's three tones (%s)" % str(talk._options))
	await _key(KEY_X)
	_expect(int(talk.state) == 3, "B does not cancel the last choice")
	for i in tone_row:
		await _key(KEY_DOWN)
	await _key(KEY_Z)
	var tone: StringName = _dialogue.TONES[tone_row]
	for line: Array in rules.REVEAL_TONES[tone] + rules.REVEAL_END:
		await _read_reveal_box(screen, line)


## The unmasking after Stortrollet's line: the box closes, the frames of the strip come one by one with nothing to press, and it
## ends on Stammisen with the troll face in his lap. A pressed meanwhile changes nothing.
func _watch_unmask(screen: Node) -> void:
	var talk: Node = screen._talk
	var seen: Array[int] = []
	var boxed := false
	var until := _clock.seconds + 6.0
	while screen.troll_frame < screen.FACE_OFF_FRAME + 1 and _clock.seconds < until:
		if screen.troll_frame > 0 and screen.troll_frame not in seen:
			seen.append(screen.troll_frame)
			if seen.size() == 2:
				await _key(KEY_Z)
		boxed = boxed or (screen.troll_frame > 0 and (talk as CanvasItem).visible)
		await process_frame
	if screen.troll_frame not in seen:
		seen.append(screen.troll_frame)
	_expect(seen == [1, 2, 3, 4], "the troll face comes off frame by frame: a hand to the jaw, up, held up, in his lap (%s)" % str(seen))
	_expect(not boxed, "with no box on screen while it does")


## One box of the reveal: its text and the name on its tab; A shows the rest at once, and the next A goes on.
func _read_reveal_box(screen: Node, line: Array) -> void:
	var talk: Node = screen._talk
	await _until(func() -> bool: return screen.box_text == Loc.text(line[0]), 4.0)
	_expect(screen.box_text == Loc.text(line[0]), "the reveal shows %s (%s)" % [line[0], screen.box_text])
	_expect(talk.speaker_name == _ending_rules()._speaker(line[1]), "%s is said by %s (%s)" % [line[0], line[1] if not String(line[1]).is_empty() else "the narrator", talk.speaker_name])
	if int(talk.state) == 1:
		await _key(KEY_Z)
	_expect(int(talk.state) == 2, "%s is typed out and waits for A" % line[0])
	await _key(KEY_Z)


## The running Ending, for its tables and its speaker names (the script names autoloads, so it is not named here).
func _ending_rules() -> Variant:
	return _ending if _ending != null else load("res://scripts/ending.gd")


func _ending_script() -> GDScript:
	return load("res://scripts/ui/ending_screen.gd")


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


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _saved() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	return parsed if parsed is Dictionary else {}


func _cleanup() -> void:
	for path in [SAVE_PATH, SAVE_PATH + ".bad", SAVE_PATH + ".tmp"]:
		DirAccess.remove_absolute(path)
