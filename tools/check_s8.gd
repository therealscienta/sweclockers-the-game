extends SceneTree
## Headless S8 check: the community actions (the news comment, the Dagens fynd Gilla and the help posts). Run:
##   godot --headless --fixed-fps 60 --path . --script res://tools/check_s8.gd
## Part 1 checks the data against docs/GDD-systems.md section 6 and the text: data/news.csv against the news boards of
## data/objects.csv, every key of every article, the best tone of each board against its P-08 `_context`, the multipliers,
## and how long the longest comment takes to read; data/help.csv against the help posts, its keys, tones and pay by area;
## the Dagens fynd pay by rank; the NPC rows that hint at a help post and thank for it.
## Part 2 plays the real overworld through `Main` with real key presses: Stammisen's lines before and after the news, a slow
## reader's comment on Startsidan (the boxes in order, the payout, the HUD, the save, under 30 s), then the other four
## boards with the other tones (a best tone, a tone that fits less, the wrong tone that costs Likes, the Likes floor), a
## board that pays only once, and that the flags survive a load. Then the Dagens fynd board (the list and its cards, B and
## the skip row, No at the confirmation, the bargain that pays and is held, a legit post, the fake sale, one try per cycle,
## the cap, the save), and the five help posts (right at once, right at the second try, wrong twice, leaving mid-thread).
## The checks use their own save file (user://check_s8.json) and never touch the player's.
## Prints "S8 CHECK PASS" (exit 0), or every failure (exit 1). Waits count game seconds, so --fixed-fps is optional.

## Sums the process delta; without --fixed-fps a headless frame is not 1/60 s.
class Clock extends Node:
	var seconds := 0.0

	func _process(delta: float) -> void:
		seconds += delta


const SAVE_PATH := "user://check_s8.json"
const SECTIONS_DIR := "res://locale/sections/"
const TONES: Array[String] = ["saklig", "snall", "syrlig"]
## Tone name -> index in the tone prompt (Dialogue.TONE_KEYS: Saklig, Syrlig, Snäll).
const PROMPT_INDEX: Dictionary[String, int] = {"saklig": 0, "syrlig": 1, "snall": 2}
const TONE_WORD: Dictionary[String, String] = {"saklig": "Saklig", "snall": "Snäll", "syrlig": "Syrlig"}
## docs/GDD-systems.md section 6: the best tone pays x1 (Syrlig x1.4), another tone Saklig x0.7 and Snäll x0.5, and Syrlig
## on an article that is not its own pays nothing and costs NEWS_FAIL_LIKES.
const MULT_BEST: Dictionary[String, float] = {"saklig": 1.0, "snall": 1.0, "syrlig": 1.4}
const MULT_OTHER: Dictionary[String, float] = {"saklig": 0.7, "snall": 0.5, "syrlig": 0.0}
const LIKES_BASE := 16
const POINTS_BASE := 60
const FAIL_LIKES := 4
## docs/GDD-systems.md section 6, Dagens fynd: a Gilla on the bargain pays 20 Likes x (1 + 10% per rank) and 60 Points, a
## fake sale (a shop's REA above the normal price) costs 6 Likes, a legit post pays nothing; one try per cycle, at most 6
## paid Gillas per save.
const DAILY_LIKES := [20, 22, 24, 26, 28, 30]
const DAILY_POINTS := 60
const DAILY_FAIL := 6
const DAILY_MAX := 6
## Forum help: 18 Likes and 70 Points x the area (1.0, 1.0, 1.25, 1.5, 1.75), x0.5 at the second try, x1.2 when the tone is the
## asker's. [thread, first try Likes, Points, second try Likes, Points], each with the right answer's tone, rounded half up. In
## G2 and K2 the right answer is not in the asker's tone, so those two pay without the x1.2.
const HELP_PAY: Array = [
	["help_s2", 22, 84, 11, 42],
	["help_d2", 22, 84, 11, 42],
	["help_g2", 23, 88, 11, 44],
	["help_k2", 27, 105, 14, 53],
	["help_o2", 38, 147, 19, 74],
]
## help id -> [asker's tone, the correct tone, the room, the faced tile's neighbour to stand on]. P-08 wrote the asker's mood
## in the question's _context and CORRECT in the right answer's.
const HELP_ROOMS: Dictionary[String, String] = {"help_s2": "MAP", "help_d2": "D2", "help_g2": "G2", "help_k2": "K2", "help_o2": "O2"}
## "Each takes under 30 s" (docs/PLAN.md S8). The typing alone of the longest comment must stay well inside it.
const MAX_SEC := 30.0

var _failures: PackedStringArray = []
var _clock := Clock.new()
var _game: Node
var _profile: Node
var _save: Node
var _dialogue: Node
var _ow: Node  # Overworld and Community are loaded at run time: a script run by --script compiles before the autoloads exist
var _community: Node
var _market: Node
var _trade: Node
var _threads: Array[Dictionary] = []
var _boards: Array[Dictionary] = []
var _contexts: Dictionary[String, String] = {}
var _rooms: Dictionary = {}
var _events: Array = []
var _played := false


func _initialize() -> void:
	root.add_child(_clock)
	await process_frame  # autoload _ready() has run after the first frame
	TranslationServer.set_locale("sv")
	_game = root.get_node("Game")
	_profile = root.get_node("Profile")
	_save = root.get_node("Save")
	_dialogue = root.get_node("Dialogue")
	_save.path = SAVE_PATH
	_cleanup()
	_check_data()
	await _check_play()
	_expect(_played, "the overworld part ran to the end")
	_cleanup()
	if _failures.is_empty():
		print("S8 CHECK PASS")
		quit(0)
	else:
		for f in _failures:
			printerr("S8 CHECK FAIL: ", f)
		quit(1)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)


# ---- part 1: data and text ----

func _check_data() -> void:
	_boards = CsvTable.rows("res://data/news.csv")
	_load_contexts()
	var objects := CsvTable.rows("res://data/objects.csv")
	var on_map: Array[String] = []
	for row in objects:
		if row.kind == "news":
			on_map.append(row.id)
	var in_table: Array[String] = []
	for board in _boards:
		in_table.append(board.id)
	on_map.sort()
	in_table.sort()
	_expect(on_map == in_table, "data/news.csv has a row for each news board of data/objects.csv (%s against %s)" % [in_table, on_map])
	_expect(_boards.size() == 5, "five news boards: Startsidan and one in each forum section (%d)" % _boards.size())
	_expect(_boards.size() <= _game.const_int("NEWS_MAX_PAYOUTS") and _game.const_int("NEWS_MAX_PAYOUTS") == 5, "NEWS_MAX_PAYOUTS is 5 and covers every board")

	# The multipliers are the GDD's.
	for tone in TONES:
		var up := tone.to_upper()
		_expect(is_equal_approx(_game.const_float("NEWS_MULT_BEST_" + up), MULT_BEST[tone]), "NEWS_MULT_BEST_%s is x%s" % [up, MULT_BEST[tone]])
		_expect(is_equal_approx(_game.const_float("NEWS_MULT_OTHER_" + up), MULT_OTHER[tone]), "NEWS_MULT_OTHER_%s is x%s" % [up, MULT_OTHER[tone]])
	_expect(_game.const_int("NEWS_LIKES_BASE") == LIKES_BASE and _game.const_int("NEWS_POINTS_BASE") == POINTS_BASE and _game.const_int("NEWS_FAIL_LIKES") == FAIL_LIKES, "the news base pay is 16 Likes and 60 Points, the penalty 4 Likes")

	var best_somewhere := {}
	var cps: float = _game.const_float("DIALOGUE_CPS")
	for board in _boards:
		var id: String = board.id
		var best: String = board.best_tone
		best_somewhere[best] = true
		_expect(best in TONES, "%s: best_tone '%s' is a tone" % [id, best])
		_expect(Loc.has(board.headline), "%s: headline key %s exists" % [id, board.headline])
		var bodies := Loc.series(board.text + "_body")
		_expect(bodies.size() == 2, "%s: the article has 2 boxes (%d)" % [id, bodies.size()])
		_expect(_contexts.get(board.headline, "").contains("Best tone: " + TONE_WORD.get(best, "?")), "%s: the headline's _context names %s as the best tone" % [id, best])
		var worst_tail := 0
		for tone in TONES:
			var reply: String = "%s_reply_%s" % [board.text, tone]
			var react: String = "%s_react_%s" % [board.text, tone]
			_expect(Loc.has(reply) and Loc.has(react), "%s: a comment and a reaction for %s" % [id, tone])
			# P-08 marks the article's own tone "Best tone: ..." and the others "Not the best tone" or "Wrong article".
			_expect(_contexts.get(reply, "").contains("Best tone") == (tone == best), "%s: the %s comment's _context agrees with best_tone %s" % [id, tone, best])
			worst_tail = maxi(worst_tail, _chars(Loc.text(reply)) + _chars(Loc.text(react)))
		_expect(MULT_BEST[best] > 0.0, "%s: the best tone pays" % id)
		# The typewriter alone, for the longest path: the article, the tone prompt, the comment, the reaction and the payout.
		var typed := _chars(Loc.text(board.headline)) + _chars(Loc.text(bodies[0])) + _chars(Loc.text(bodies[1])) + _chars(Loc.text("ui_tone_prompt")) + worst_tail + _chars(Loc.text("community_paid_other", {"n": 99, "points": 99999}))
		_expect(typed / cps < MAX_SEC * 0.6, "%s: the typing of the longest comment takes %.1f s, well under %d s" % [id, typed / cps, int(MAX_SEC)])
	_expect(best_somewhere.size() == 3, "each of the three tones is the best tone of some board (%s)" % str(best_somewhere.keys()))
	for key in ["community_news_done", "community_paid_one", "community_paid_other", "community_news_lost_one", "community_news_lost_other"]:
		_expect(Loc.has(key), "text key %s exists" % key)

	# The NPC table: Stammisen's states around the news and the help post.
	var d := _dialogue
	d.flags.clear()
	_expect(_row("stammisen_s1").text == "npc_hub_stammisen_intro", "a stranger gets the intro")
	d.flags["met_stammisen_s1"] = true
	_expect(_row("stammisen_s1").text == "npc_hub_stammisen_hint_tone", "before the news Stammisen repeats the tone hint")
	d.flags["news_s1_done"] = true
	_expect(_row("stammisen_s1").text == "npc_hub_stammisen_after_news" and _row("stammisen_s1").sets == "heard_after_news_s1", "after the news he says the thank-you, once")
	d.flags["heard_after_news_s1"] = true
	_expect(_row("stammisen_s1").text == "npc_hub_stammisen_hint_konami" and _row("stammisen_s1").sets == "heard_konami_hint", "right after the news (the help post still open) he spells out the Konami code, once")
	d.flags["heard_konami_hint"] = true
	_expect(_row("stammisen_s1").kind == "rotate", "then he rotates through his hints and idle lines (M5)")
	_expect(_row("stammisen_s1").text.begins_with("npc_hub_stammisen_hint_help|!help_s2_done "), "and the sladd hint for the help post comes first")
	d.flags.clear()
	d.flags["met_stammisen_s1"] = true
	d.flags["help_s2_done"] = true
	_expect(_row("stammisen_s1").text == "npc_hub_stammisen_hint_tone", "the Konami code is not spelled out before the news is commented")
	d.flags.clear()
	# D1 and O1: Stammisen says a line after the news comment too, once, whatever the tone was.
	for area in [["stammisen_d1", "d1", "npc_stationara_stammisen_after_news"], ["stammisen_o1", "o1", "npc_ovriga_stammisen_after_news"]]:
		var npc: String = area[0]
		d.flags.clear()
		d.flags["met_" + npc] = true
		_expect(_row(npc).kind == "rotate", "%s: before the news he rotates through his hints" % npc)
		d.flags["news_%s_done" % area[1]] = true
		_expect(_row(npc).text == area[2] and _row(npc).sets == "heard_after_news_" + area[1], "%s: after the news he says his line, once" % npc)
		_expect(Loc.series(area[2]).size() == 2, "%s: in 2 boxes" % npc)
		d.flags["heard_after_news_" + area[1]] = true
		_expect(_row(npc).kind == "rotate", "%s: and then rotates again" % npc)
		d.flags["help_%s_solved" % ("d2" if area[1] == "d1" else "o2")] = true
		_expect(_row(npc).text.contains("after_help"), "%s: a solved help post is still thanked once the news line is heard" % npc)
	d.flags.clear()
	_check_help_rows()
	_check_help_data()
	_check_daily_data()
	_check_errand_data()


## Each NPC who hints at a help post says the hint on every second talk until the post is closed (in between he says his
## other hints and idle lines, M5), thanks once when it was answered right, and rotates without the hint after that. A post
## that was closed unsolved gets no thanks.
func _check_help_rows() -> void:
	var cases := [
		["stammisen_s1", "met_stammisen_s1", ["news_s1_done", "heard_after_news_s1", "heard_konami_hint"], "help_s2", "npc_hub_stammisen_hint_help", "npc_hub_stammisen_after_help", "npc_hub_stammisen_idle"],
		["stammisen_d1", "met_stammisen_d1", [], "help_d2", "npc_stationara_stammisen_hint_screen", "npc_stationara_stammisen_after_help", "npc_stationara_stammisen_idle"],
		["stammisen_o1", "met_stammisen_o1", [], "help_o2", "npc_ovriga_stammisen_hint_help", "npc_ovriga_stammisen_after_help", "npc_ovriga_stammisen_idle"],
		["overklockaren", "met_overklockaren", [], "help_k2", "npc_kylning_over_hint_film", "npc_kylning_over_after_help", "npc_kylning_over_idle"],
		["grindvakten", "met_grindvakten", ["crysis_open"], "help_g2", "npc_grafikkort_grind_hint_dust", "npc_grafikkort_grind_after_help", "npc_grafikkort_grind_idle"],
	]
	var d := _dialogue
	for c in cases:
		var npc: String = c[0]
		var help: String = c[3]
		d.flags.clear()
		d.flags[c[1]] = true
		for flag in c[2]:
			d.flags[flag] = true
		for key in [c[4], c[5]]:
			_expect(Loc.has(key), "%s: text key %s exists" % [npc, key])
		_expect(_row(npc).kind == "rotate", "%s: later talks are a rotation (%s)" % [npc, _row(npc).kind])
		var open_talks := _talks(npc, 8)
		_expect(open_talks[0] == [c[4]] and open_talks[2] == [c[4]] and open_talks[4] == [c[4]] and open_talks[6] == [c[4]], "%s: until %s is closed the hint is every second talk (%s)" % [npc, help, str(open_talks)])
		_expect(open_talks[1] != [c[4]] and open_talks[3] != [c[4]] and open_talks[5] != [c[4]] and open_talks[7] != [c[4]], "%s: and the talks between say something else" % npc)
		d.flags.erase("rot_" + npc)
		d.flags[help + "_done"] = true
		_expect(_row(npc).kind == "rotate" and _row(npc).sets == "", "%s: a post closed unsolved gets no thanks" % npc)
		var closed_talks := _talks(npc, 24)
		_expect(not closed_talks.has([c[4]]) and closed_talks.has([c[6] + "_1"]) and closed_talks.has([c[6] + "_2"]) and closed_talks.has([c[6] + "_3"]), "%s: once it is closed the hint is gone and the idle lines are in (%d talks)" % [npc, closed_talks.size()])
		d.flags.erase("rot_" + npc)
		d.flags[help + "_solved"] = true
		_expect(_row(npc).text == c[5] and _row(npc).sets == "heard_after_" + help, "%s: answered right, he thanks once and remembers it" % npc)
		d.flags["heard_after_" + help] = true
		_expect(_row(npc).kind == "rotate", "%s: and then rotates again" % npc)
	# The Grindvakten says nothing about dust while the gate is shut: he wants the Monsterkort first.
	d.flags.clear()
	d.flags["met_grindvakten"] = true
	_expect(_row("grindvakten").text == "trade_grind_wait", "with the gate shut Grindvakten only waits (no help hint)")
	d.flags.clear()
	_check_hint_rotations()


## `count` talks of the rotation row of `id` (whatever its `when`), each as the list of text keys it would say. The position flag moves as in play.
func _talks(id: String, count: int) -> Array:
	var talks: Array = []
	var text := ""
	for row: Dictionary in _dialogue._rows.get(id, []):
		if row["kind"] == "rotate":
			text = String(row["text"])
	_expect(not text.is_empty(), "%s has a rotation row" % id)
	for i in count:
		talks.append(_dialogue._next_rotation(id, text))
	return talks


## Every hint that is written for an NPC is in his rotation, in the state where it still helps: the ones about a boss
## stop when that boss is down, the rest never. Checked with every help post open and closed, in both boss states.
func _check_hint_rotations() -> void:
	var d := _dialogue
	var hints := {
		"stammisen_s1": ["zones", "coffee", "marknad_1", "marknad_2", "fynd", "gate", "awards"],
		"stammisen_d1": ["intal", "amdo", "pedant", "boss", "gate"],
		"grindvakten": ["nvidja", "whiner", "scalper", "boss", "gate"],
		"overklockaren": ["vents", "boss", "smell", "gate"],
		"stammisen_o1": ["derail", "boss", "enemies"],
		"rep_webhallon": ["awards", "tells", "rea", "flash"],
		"rep_unet": ["cable", "warranty", "return", "honest", "marknad"],
	}
	var prefix := {
		"stammisen_s1": "npc_hub_stammisen_hint_", "stammisen_d1": "npc_stationara_stammisen_hint_", "grindvakten": "npc_grafikkort_grind_hint_",
		"overklockaren": "npc_kylning_over_hint_", "stammisen_o1": "npc_ovriga_stammisen_hint_", "rep_webhallon": "npc_fynd_rep_webhallon_hint_", "rep_unet": "npc_fynd_rep_unet_hint_",
	}
	var boss_of := {"stammisen_d1": 1, "grindvakten": 2, "overklockaren": 3, "stammisen_o1": 4}
	var boss_only := {"stammisen_d1": ["boss", "gate"], "grindvakten": ["boss"], "overklockaren": ["boss", "smell", "gate"], "stammisen_o1": ["boss"]}
	for npc: String in hints:
		for boss_down in [false, true]:
			d.flags.clear()
			if npc == "grindvakten":
				d.flags["crysis_open"] = true
			if boss_down and boss_of.has(npc):
				d.flags["boss_%d" % boss_of[npc]] = true
			var said := {}
			for talk in _talks(npc, 60):
				for key in talk:
					said[key] = true
			var done_boss: Array = boss_only.get(npc, []) if boss_down else []
			for hint: String in hints[npc]:
				var key: String = prefix[npc] + hint
				_expect(said.has(key) != done_boss.has(hint), "%s: hint %s %s (boss down: %s)" % [npc, hint, "plays" if not done_boss.has(hint) else "is dropped", boss_down])
	d.flags.clear()
	# The position survives a save: the flag is an int, and a JSON round trip turns it into a float.
	d.flags["rot_stammisen_s1"] = 3.0
	_expect(_talks("stammisen_s1", 1)[0].size() == 1 and int(d.flags["rot_stammisen_s1"]) == 4, "a position that came back from the save as 3.0 plays entry 4 next")
	d.flags.clear()


func _check_help_data() -> void:
	_threads = CsvTable.rows("res://data/help.csv")
	var on_map: Array[String] = []
	for row in CsvTable.rows("res://data/objects.csv"):
		if row.kind == "help":
			on_map.append(row.id)
	var in_table: Array[String] = []
	for thread in _threads:
		in_table.append(thread.id)
	on_map.sort()
	in_table.sort()
	_expect(on_map == in_table, "data/help.csv has a row for each help post of data/objects.csv (%s against %s)" % [in_table, on_map])
	_expect(_threads.size() == 5 and _threads.size() == _game.const_int("HELP_MAX_REQUESTS"), "five help posts, the most HELP_MAX_REQUESTS allows (%d)" % _threads.size())
	_expect(_game.const_int("HELP_LIKES_BASE") == 18 and _game.const_int("HELP_POINTS_BASE") == 70, "the help base pay is 18 Likes and 70 Points")
	_expect(is_equal_approx(_game.const_float("HELP_SECOND_TRY_MULT"), 0.5) and is_equal_approx(_game.const_float("HELP_TONE_MATCH_MULT"), 1.2), "a second try pays x0.5 and a tone that fits the asker x1.2")
	var cps: float = _game.const_float("DIALOGUE_CPS")
	var moods := {}
	var corrects := {}
	var matching := 0
	for thread in _threads:
		var id: String = thread.id
		var asker: String = thread.asker_tone
		var correct: String = thread.correct_tone
		moods[asker] = true
		corrects[correct] = true
		_expect(asker in TONES and correct in TONES, "%s: the asker's tone and the right tone are tones" % id)
		_expect(Loc.has(thread.subject), "%s: subject key %s exists" % [id, thread.subject])
		var text: String = thread.text
		var question := Loc.series(text + "_q")
		_expect(question.size() == 2, "%s: the question is 2 boxes (%d)" % [id, question.size()])
		_expect(_contexts.get(question[0], "").contains("prefers " + TONE_WORD.get(asker, "?")), "%s: the question's _context says the asker prefers %s" % [id, asker])
		var longest := 0
		for tone in TONES:
			var answer := "%s_a_%s" % [text, tone]
			_expect(Loc.has(answer), "%s: an answer in %s exists" % [id, tone])
			_expect(_contexts.get(answer, "").contains("CORRECT") == (tone == correct), "%s: the %s answer's _context agrees that %s is the right tone" % [id, tone, correct])
			longest = maxi(longest, _chars(Loc.text(answer)))
		# The x1.2 is paid on a right answer in the asker's tone, so only a thread whose right answer is in that tone has the
		# asker's extra line (_tone_bonus); in the others the line would never be shown and is not written.
		var matches: bool = asker == correct
		_expect(_contexts.get("%s_a_%s" % [text, asker], "").contains("tone bonus applies") == matches, "%s: the asker's own tone is marked with the tone bonus exactly when it is the right one" % id)
		for suffix in ["_right", "_wrong_1", "_wrong_2"]:
			_expect(Loc.has(text + suffix), "%s: %s exists" % [id, text + suffix])
		_expect(Loc.has(text + "_tone_bonus") == matches, "%s: the tone line exists exactly when the right answer is in the asker's tone" % id)
		if matches:
			matching += 1
		# The typewriter alone on the slowest path: both boxes of the question, a wrong answer and its reply, the right answer,
		# the reply, the tone line and the payout.
		var typed := 0
		for key in question:
			typed += _chars(Loc.text(key))
		typed += 2 * longest + _chars(Loc.text(text + "_wrong_1")) + _chars(Loc.text(text + "_right")) + (_chars(Loc.text(text + "_tone_bonus")) if matches else 0) + _chars(Loc.text("community_paid_other", {"n": 99, "points": 99999}))
		_expect(typed / cps < MAX_SEC * 0.6, "%s: the typing of the slowest help takes %.1f s, well under %d s" % [id, typed / cps, int(MAX_SEC)])
	_expect(moods.size() == 3 and corrects.size() == 3, "each tone is the asker's mood somewhere and the right answer somewhere (%s, %s)" % [str(moods.keys()), str(corrects.keys())])
	_expect(matching >= 1 and matching < _threads.size(), "the asker's mood does not always give the right tone, so the x1.2 tells some threads from others (%d of %d match)" % [matching, _threads.size()])
	for key in ["community_help_solved", "community_help_closed"]:
		_expect(Loc.has(key), "text key %s exists" % key)


func _check_daily_data() -> void:
	_expect(_game.const_int("DAILY_LIKES_BASE") == 20 and _game.const_int("DAILY_POINTS_BASE") == DAILY_POINTS and _game.const_int("DAILY_FAIL_LIKES") == DAILY_FAIL and _game.const_int("DAILY_MAX_PAYOUTS") == DAILY_MAX, "the Dagens fynd pay is 20 Likes and 60 Points, the fake sale costs 6, at most 6 paid Gillas")
	_expect(is_equal_approx(_game.const_float("DAILY_RANK_BONUS"), 0.1) and _game.const_int("BOARD_LISTINGS") == 4, "+10% per rank and four posts on the board")
	for key in ["npc_fynd_board_intro", "npc_fynd_board_pick", "npc_fynd_board_skip", "npc_fynd_board_success", "npc_fynd_board_legit", "npc_fynd_board_hype", "npc_fynd_board_already", "npc_fynd_board_done", "community_fynd_confirm", "community_fynd_gone", "community_fynd_hype_part_one", "community_fynd_hype_part_other", "community_fynd_hype_none"]:
		_expect(Loc.has(key), "text key %s exists" % key)
	var objects := CsvTable.rows("res://data/objects.csv")
	var boards := 0
	for row in objects:
		boards += 1 if row.kind == "fynd" else 0
	_expect(boards == 1, "one Dagens fynd board on the map (%d)" % boards)


## data/errands.csv: each errand's flag is set by a talk of data/dialogues.csv and its pay is two rows of data/constants.csv.
func _check_errand_data() -> void:
	var errands := CsvTable.rows("res://data/errands.csv")
	var ids: Array = errands.map(func(row: Dictionary) -> String: return String(row.id))
	_expect(ids == ["newbie_s3", "doom_s4"], "two errands, Nya medlemmen's and Buggjägaren's Doom quest (%s)" % str(ids))
	var set_by := {}
	for row in CsvTable.rows("res://data/dialogues.csv"):
		for name in String(row.sets).split(" ", false):
			set_by[name] = row.id
	var pay := {}
	for row in CsvTable.rows("res://data/constants.csv"):
		pay[String(row.name)] = row.value
	for errand in errands:
		_expect(set_by.has(errand.flag), "%s: the flag %s is set by a talk (%s)" % [errand.id, errand.flag, set_by.get(errand.flag, "none")])
		for column in ["likes", "points"]:
			_expect(pay.has(errand[column]) and String(pay[errand[column]]).is_valid_int() and _game.const_int(errand[column]) > 0, "%s: %s is a positive whole number in constants.csv (%s)" % [errand.id, errand[column], pay.get(errand[column], "missing")])
	_expect(_game.const_int("ERRAND_NEWBIE_LIKES") == 30 and _game.const_int("ERRAND_NEWBIE_POINTS") == 100, "Nya medlemmen pays 30 Likes and 100 Points")
	_expect(set_by.get("doom_s4_done", "") == "joke_s4" and _game.const_int("ERRAND_DOOM_LIKES") == 40 and _game.const_int("ERRAND_DOOM_POINTS") == 150, "Buggjägaren's report sets doom_s4_done and the Doom quest pays 40 Likes and 150 Points")
	_expect(Loc.has("community_paid_one") and Loc.has("community_paid_other"), "the payout box has its texts")


func _row(id: String) -> Dictionary:
	return _dialogue._find_row(id)


## Visible characters of a text box (the line breaks do not type).
func _chars(text: String) -> int:
	return text.replace("\n", "").length()


## key -> _context of every P-08 row, read from the section files.
func _load_contexts() -> void:
	for file in DirAccess.get_files_at(SECTIONS_DIR):
		if file.ends_with(".csv"):
			for row in CsvTable.rows(SECTIONS_DIR + file):
				_contexts[row.key] = row._context


# ---- part 2: the news comment on the real overworld ----

func _check_play() -> void:
	var p := _profile
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(3)
	_ow = main.get_node("ModeHost").get_child(0)
	_community = main.get_node("Community")
	var hud: Control = main.get_node("Ui/Hud")
	_rooms = (load("res://scripts/modes/room_data.gd") as GDScript).load_all()
	_community.commented.connect(func(board: String, tone: StringName, likes: int, points: int) -> void: _events.append([board, String(tone), likes, points]))
	_expect(p.in_game and p.likes == _game.const_int("START_LIKES") and p.points == 0, "Main starts a game with the starting Likes and no Points")
	for board in _boards:
		_expect(not _community.is_done(board.id), "%s starts unread" % board.id)

	# Stammisen before the news: the intro once, then the tone hint on every talk.
	await _stand(Vector2i(9, 5), Vector2i.UP, "S1")
	var first := await _talk()
	_expect(first.size() == 6 and first[0].text == Loc.text("npc_hub_stammisen_intro_1"), "the first talk is the 6 intro boxes (%d)" % first.size())
	for i in 2:
		var hint := await _talk()
		_expect(hint.size() == 1 and hint[0].text == Loc.text("npc_hub_stammisen_hint_tone"), "talk %d before the news is the tone hint, not a bark (%d boxes)" % [i + 2, hint.size()])

	# Backing out of the tone prompt, with the row Tillbaka and with btn_b, pays nothing and leaves the board open.
	await _stand_at_board("S1")
	for how in [3, -1]:
		_events.clear()
		await _tap(&"btn_a")
		var backed := await _play(how, true)
		_expect(backed.size() == 4 and backed[3].text == Loc.text("ui_tone_prompt") and _options_are(backed[3].options, ["Saklig", "Syrlig", "Snäll", "Tillbaka"]), "%s: the board reads the article, then offers the tones and a way back (%d boxes)" % ["Tillbaka" if how == 3 else "btn_b", backed.size()])
		_expect(not _community.is_done("news_s1") and not p.has_flag("news_s1_done") and _events.is_empty(), "%s: backing out leaves the board unread" % ["Tillbaka" if how == 3 else "btn_b"])
		_expect(p.likes == _game.const_int("START_LIKES") and p.points == 0 and not _dialogue.active and not _ow.locked, "%s: nothing was paid and the overworld is free again (%d Likes, %d Points)" % ["Tillbaka" if how == 3 else "btn_b", p.likes, p.points])

	# A slow reader's comment on Startsidan: Snäll is the best tone of that article.
	_expect(not _ow.locked, "the overworld is free before the board is read")
	var started := _clock.seconds
	await _tap(&"btn_a")
	_expect(_dialogue.active and _ow.locked, "A at the news board opens the article and locks the overworld")
	var boxes := await _play(PROMPT_INDEX["snall"], true)
	var took := _clock.seconds - started
	_expect(boxes.size() == 7, "the comment is 7 boxes: headline, 2 article boxes, the tone prompt, the comment, the reaction, the payout (%d)" % boxes.size())
	if boxes.size() == 7:
		for i in 3:
			_expect(boxes[i].speaker == "Nyheter", "box %d is read from the board (the name tab says %s)" % [i + 1, boxes[i].speaker])
		_expect(boxes[0].text == Loc.text("thread_s1_headline"), "the headline comes first")
		_expect(boxes[1].text == Loc.text("npc_hub_news_s1_body_1") and boxes[2].text == Loc.text("npc_hub_news_s1_body_2"), "then the two article boxes")
		_expect(boxes[3].speaker == "Swec-gubben" and boxes[3].text == Loc.text("ui_tone_prompt") and _options_are(boxes[3].options, ["Saklig", "Syrlig", "Snäll", "Tillbaka"]), "the tone prompt offers Saklig, Syrlig, Snäll and a way back (%s)" % boxes[3].options.replace("\n", "/"))
		_expect(boxes[4].speaker == "Swec-gubben" and boxes[4].text == Loc.text("npc_hub_news_s1_reply_snall"), "the player's comment is the Snäll one")
		_expect(boxes[5].text == Loc.text("npc_hub_news_s1_react_snall") and boxes[5].speaker == "", "the community reacts to it")
		_expect(boxes[6].text == "+16 upp-tummar\n+60 inlägg", "the payout line reads +16 upp-tummar / +60 inlägg (%s)" % boxes[6].text.replace("\n", " / "))
	_expect(took < MAX_SEC, "a slow reader finishes in %.1f s, under %d s" % [took, int(MAX_SEC)])
	print("S8 CHECK: a reader who waits for every box took %.1f s on Startsidan" % took)
	_expect(p.likes == _game.const_int("START_LIKES") + 16 and p.points == 60, "the best tone paid 16 Likes and 60 Points (%d, %d)" % [p.likes, p.points])
	_expect(p.has_flag("news_s1_done") and _community.is_done("news_s1"), "the board is marked done in the profile's flags")
	_expect(_events == [["news_s1", "snall", 16, 60]], "commented fired once with the real change (%s)" % str(_events))
	await _frames(3)
	_expect(not _ow.locked, "the overworld is free again once the dialogue has closed")
	_expect(hud.visible and hud._likes.text == str(_game.const_int("START_LIKES") + 16) and hud._points.text == "60 inlägg", "the HUD shows the starting Likes + 16 and 60 inlägg (%s, %s)" % [hud._likes.text, hud._points.text])
	var data := _saved()
	_expect(data.get("likes") == float(_game.const_int("START_LIKES") + 16) and data.get("points") == 60.0 and data.get("flags", {}).get("news_s1_done") == true, "the payout and the flag are in the autosave")

	# The board pays once.
	_events.clear()
	var again := await _read_board()
	_expect(again.size() == 1 and again[0].text == Loc.text("community_news_done"), "a second visit says the comment is posted already")
	_expect(p.likes == _game.const_int("START_LIKES") + 16 and p.points == 60 and _events.is_empty(), "and pays nothing")

	# Stammisen after the news: the thank-you once, then his barks.
	await _stand(Vector2i(9, 5), Vector2i.UP, "S1")
	var thanks := await _talk()
	_expect(thanks.size() == 2 and thanks[0].text == Loc.text("npc_hub_stammisen_after_news_1") and thanks[1].text == Loc.text("npc_hub_stammisen_after_news_2"), "after the news Stammisen thanks the player in 2 boxes (%d)" % thanks.size())
	_expect(p.has_flag("heard_after_news_s1"), "and remembers that he has")
	var konami := await _talk()
	_expect(konami.size() == 1 and konami[0].text == Loc.text("npc_hub_stammisen_hint_konami") and p.has_flag("heard_konami_hint"), "the next talk spells out the Konami code, once, with the help post still open")
	var hint := await _talk()
	_expect(hint.size() == 1 and hint[0].text == Loc.text("npc_hub_stammisen_hint_help"), "then he hints at the help post, the sladd, as the first entry of his rotation (%d boxes)" % hint.size())
	var other_hint := await _talk()
	_expect(other_hint.size() == 1 and other_hint[0].text == Loc.text("npc_hub_stammisen_idle_1") and p.flags.get("rot_stammisen_s1") == 2, "and the talk after it is the next entry, an idle line, with the position kept in a flag")

	# The other four boards, each with another tone. Syrlig on a serious article costs Likes.
	await _comment("D1", "syrlig", -4, 0)  # best Saklig
	_expect(p.likes == _game.const_int("START_LIKES") + 12 and p.points == 60, "Syrlig on the D1 test cost 4 Likes and paid no Points (%d, %d)" % [p.likes, p.points])
	var rank_before: int = p.rank
	await _comment("G1", "syrlig", 22, 84)  # best Syrlig: x1.4
	_expect(p.likes == _game.const_int("START_LIKES") + 34 and p.points == 144, "Syrlig on the G1 launch paid x1.4: 22 Likes and 84 Points (%d, %d)" % [p.likes, p.points])
	_expect(rank_before == 0 and p.rank == 1, "144 Points is the rank Medlem")
	await _until(func() -> bool: return hud._banner.visible, 5.0)
	_expect(hud._banner.visible and hud._banner_title.text == "Ny rang!", "the rank-up banner shows once the dialogue is over")
	await _comment("K1", "saklig", 11, 42)  # best Snäll: Saklig is x0.7
	_expect(p.likes == _game.const_int("START_LIKES") + 45 and p.points == 186, "Saklig on the K1 farewell paid x0.7: 11 Likes and 42 Points (%d, %d)" % [p.likes, p.points])
	await _comment("O1", "snall", 8, 30)  # best Syrlig: Snäll is x0.5
	_expect(p.likes == _game.const_int("START_LIKES") + 53 and p.points == 216, "Snäll on the O1 thread paid x0.5: 8 Likes and 30 Points (%d, %d)" % [p.likes, p.points])
	var done := 0
	for board in _boards:
		done += 1 if _community.is_done(board.id) else 0
	_expect(done == 5 and done <= _game.const_int("NEWS_MAX_PAYOUTS"), "all five boards are done, which is the most NEWS_MAX_PAYOUTS allows")

	# The Likes floor: a penalty takes what is there, and nothing when nothing is.
	p.flags.erase("news_k1_done")
	p.likes = 1
	var last := await _comment("K1", "syrlig", -1, 0)
	_expect(p.likes == 0 and last.size() == 7 and last[6].text == "Din kommentar får tummen ner.\n-1 upp-tumme", "with 1 Like left the penalty takes 1 and says upp-tumme (%d)" % p.likes)
	p.flags.erase("news_k1_done")
	var broke := await _comment("K1", "syrlig", 0, 0)
	_expect(p.likes == 0 and broke.size() == 6, "with no Likes the comment is still posted but there is no penalty box (%d boxes)" % broke.size())
	_expect(_community.worth("news_k1", &"syrlig").penalty == 4 and _community.worth("news_s1", &"snall").likes == 16, "worth() reports the rule without paying it")

	# A dialogue that is open keeps the board shut.
	p.flags.erase("news_o1_done")
	_dialogue.say(["ui_ok"])
	await process_frame
	var before: int = p.points
	_community.comment_on("news_o1")
	await process_frame
	_expect(not p.has_flag("news_o1_done") and p.points == before, "a board is ignored while another dialogue is open")
	await _play(0, false)

	# The flags are in the file, so Continue brings the boards back done and a new game clears them.
	_save.write(true)
	_expect(_saved().get("flags", {}).get("news_g1_done") == true, "news_g1_done is in the save file")
	p.new_game()
	_expect(not _community.is_done("news_s1") and not _community.is_done("news_g1"), "a new game starts every board unread")
	_expect(_save.load_game(), "the save loads")
	_expect(_community.is_done("news_s1") and _community.is_done("news_d1") and _community.is_done("news_g1"), "after a load the boards that were commented are done")
	_market = main.get_node("Market")
	_trade = main.get_node("Trade")
	await _check_fynd(main)
	await _check_help(main)
	_played = true
	main.queue_free()
	await _frames(2)


# ---- part 2b: the Dagens fynd board ----

## A new game with the news flags and the bag cleared, as the Session would start one.
func _fresh() -> void:
	_profile.new_game()
	_save.new_game()
	_dialogue.flags = _profile.flags


func _check_fynd(main: Node) -> void:
	var p := _profile
	var m := _market
	var c := _community
	var events: Array = []
	c.liked.connect(func(post: String, flag: String, likes: int, points: int) -> void: events.append([post, flag, likes, points]))
	_fresh()
	await _frames(3)
	_expect(c.daily_state() == "open" and c.daily_count == 0 and c.daily_cycle == 0, "a new game has no Gilla used and none paid")

	# The pay by rank, without playing: 20 Likes + 10% per rank, 60 Points; the fake sale costs 6; a legit post nothing.
	for rank in 6:
		p.points = p.threshold(rank)
		_expect(p.rank == rank and c.daily_worth("bargain").likes == DAILY_LIKES[rank] and c.daily_worth("bargain").points == DAILY_POINTS, "a bargain Gilla at rank %d pays %d Likes and %d Points (%s)" % [rank, DAILY_LIKES[rank], DAILY_POINTS, str(c.daily_worth("bargain"))])
	p.points = 0
	_expect(c.daily_worth("hype") == {"likes": 0, "points": 0, "penalty": DAILY_FAIL} and c.daily_worth("legit") == {"likes": 0, "points": 0, "penalty": 0}, "the fake sale costs 6 Likes and a legit post pays nothing")

	# The first visit: B leaves without using the cycle's try.
	var tile := _object_tile("F1", "fynd_f1")
	await _stand(tile + Vector2i.DOWN, Vector2i.UP, "F1")
	_expect(m.cycle == 1 and m.daily_posts().size() == 4, "entering Fyndtrådar drew the first cycle with four posts for the board (%d, %d)" % [m.cycle, m.daily_posts().size()])
	var posts: Array = m.daily_posts()
	var bargain := _index_of(posts, "bargain")
	var legit := _index_of(posts, "legit")
	var hype := _index_of(posts, "hype")
	var flags: Array[String] = []
	for post in posts:
		flags.append(post.flag)
	flags.sort()
	_expect(flags == ["bargain", "hype", "legit", "legit"], "the board holds 1 bargain, 1 fake sale and 2 legit posts (%s)" % str(flags))
	for post in posts:
		_expect(String(post.seller) == "clerk_" + String(post.venue), "every post on the board is a shop's own (%s by %s)" % [post.id, post.seller])
	var items: GDScript = load("res://scripts/items.gd")  # it uses the autoloads, so it is never named here
	_expect(hype >= 0 and m.price_of(posts[hype]) > roundi(items.fair(posts[hype].item_id, posts[hype].shown)), "the fake sale asks more than the item's normal price (%d)" % (m.price_of(posts[hype]) if hype >= 0 else -1))
	await _tap(&"btn_a")
	var run := await _drive([{"back": true, "think": 0.0}], false, true)
	var boxes: Array = run.boxes
	_expect(boxes.size() == 2 and boxes[0].text == Loc.text("npc_fynd_board_intro") and boxes[1].text == Loc.text("npc_fynd_board_pick") and boxes[0].speaker == "Dagens fynd-lista", "the board starts with its intro and 'Vilket inlägg vill du gilla?', read from the Dagens fynd-lista (%d boxes)" % boxes.size())
	var shown: Dictionary = run.screens[0] if not run.screens.is_empty() else {}
	_expect(shown.get("heading", "") == Loc.text("thread_obj_daily"), "the list is headed 'Dagens fynd-lista'")
	var labels: Array = shown.get("labels", [])
	_expect(labels.size() == 5 and labels[4] == Loc.text("npc_fynd_board_skip"), "four posts and a skip row (%s)" % str(labels))
	for i in 4:
		var card: String = shown.get("cards", {}).get(i, "")
		_expect(labels[i] == m.title_of(posts[i]) and card.contains(m.seller_name(posts[i])) and card.contains(Loc.plural("npc_marknad_card_ask", m.price_of(posts[i]))), "row %d is %s, its card names the seller and the price" % [i, labels[i]])
	_expect(c.daily_state() == "open" and not c.screen.is_open and not _trade.screen.is_open and not _ow.locked, "B leaves the board: the try is not used, no list stays open, the bag did not open")

	# The skip row leaves too; the intro is said once per cycle.
	await _tap(&"btn_a")
	run = await _drive([{"row": 4, "think": 0.0}])
	_expect(run.boxes.is_empty() and c.daily_state() == "open" and not _ow.locked, "the skip row leaves without a box and without using the try")

	# No at the confirmation goes back to the list.
	await _tap(&"btn_a")
	run = await _drive([{"row": bargain, "think": 0.0}, 1, {"back": true, "think": 0.0}])
	_expect(run.boxes.size() == 1 and run.boxes[0].text == Loc.text("community_fynd_confirm") and _options_are(run.boxes[0].options, ["Ja", "Nej"]), "a pick asks 'Gilla det här inlägget?' with Ja and Nej")
	_expect(run.screens.size() == 2 and c.daily_state() == "open" and events.is_empty() and p.likes == _game.const_int("START_LIKES"), "Nej shows the list again and nothing is spent (%d lists)" % run.screens.size())

	# The bargain: paid, told, held, saved. A slow reader.
	var bargain_post: Dictionary = posts[bargain]
	var bargain_id: String = bargain_post.id
	var bargain_price: int = m.price_of(bargain_post)
	c._intro_cycle = -1  # the slow reader gets the intro too
	await _tap(&"btn_a")
	run = await _drive([{"row": bargain, "think": 4.0}, 0], true)
	boxes = run.boxes
	_expect(boxes.size() == 5 and boxes[3].text == Loc.text("npc_fynd_board_success") and boxes[4].text == "+20 upp-tummar\n+60 inlägg", "the intro, the pick, the confirmation, then 'Rätt!' and +20 upp-tummar / +60 inlägg (%d boxes)" % boxes.size())
	_expect(boxes.size() == 5 and boxes[3].speaker == "Dagens fynd-lista", "and said from the Dagens fynd-lista")
	_expect(p.likes == _game.const_int("START_LIKES") + 20 and p.points == 60, "the bargain paid 20 Likes and 60 Points (%d, %d)" % [p.likes, p.points])
	_expect(events == [[bargain_id, "bargain", 20, 60]], "liked fired once (%s)" % str(events))
	_expect(c.daily_count == 1 and c.daily_cycle == m.cycle and c.daily_state() == "tried", "one paid Gilla, and this cycle's try is used")
	_expect(run.seconds < MAX_SEC, "a slow reader's Gilla takes %.1f s, under %d s" % [run.seconds, int(MAX_SEC)])
	print("S8 CHECK: a reader who thinks 4 s over the posts took %.1f s on the Dagens fynd board" % run.seconds)
	_expect(m.held_id == bargain_id and not m.held().is_empty() and m.price_of(m.held()) == bargain_price, "the bargain is held for the player at the price on the card (%d)" % bargain_price)
	_expect(m.thread_listings(bargain_post.venue).any(func(l: Dictionary) -> bool: return l.id == bargain_id), "and it is in its retailer's thread")
	await _frames(3)
	var data := _saved()
	_expect(data.get("payouts", {}) == {"daily": 1.0, "daily_cycle": 1.0} and data.get("market", {}).get("held") == bargain_id and data.get("likes") == float(_game.const_int("START_LIKES") + 20), "the payout, the held bargain and the try are in the autosave (%s)" % str(data.get("payouts")))

	# One try per cycle.
	await _tap(&"btn_a")
	run = await _drive([])
	_expect(run.boxes.size() == 1 and run.boxes[0].text == Loc.text("npc_fynd_board_already") and not c.screen.is_open, "a second visit in the same cycle says the try is used")
	_expect(m.held_id == bargain_id and p.likes == _game.const_int("START_LIKES") + 20 and events.size() == 1, "and pays and changes nothing")

	# A new cycle: the try is back and the held bargain waits in its thread; the fresh posts carry no hold.
	m.start_cycle()
	_expect(c.daily_state() == "open", "a new cycle gives a new try")
	_expect(m.held_id == bargain_id or m.listings.any(func(l: Dictionary) -> bool: return l.template == bargain_post.template and l.venue == bargain_post.venue), "the held bargain stays in the thread, unless the cycle drew the same post (%s)" % m.held_id)
	await _hold_property()
	p.likes = 40

	# A legit post pays nothing but the try is gone.
	posts = m.daily_posts()
	legit = _index_of(posts, "legit")
	await _tap(&"btn_a")
	run = await _drive([{"row": legit, "think": 0.0}, 0])
	_expect(run.boxes.size() == 4 and run.boxes[3].text == Loc.text("npc_fynd_board_legit"), "a legit post: intro and pick, confirm, 'ett schysst erbjudande'")
	_expect(p.likes == 40 and p.points == 60 and c.daily_count == 1 and c.daily_state() == "tried" and events.back() == [posts[legit].id, "legit", 0, 0], "it paid nothing, counts no payout, but used the try")
	await _frames(3)
	_expect(_saved().get("payouts", {}).get("daily_cycle") == float(m.cycle), "and the used try is saved though nothing else changed")

	# The fake sale costs 6 Likes; with fewer Likes it takes what there is, and says so.
	for held_likes in [40, 3, 1, 0]:
		m.start_cycle()
		p.likes = held_likes
		posts = m.daily_posts()
		await _tap(&"btn_a")
		run = await _drive([{"row": _index_of(posts, "hype"), "think": 0.0}, 0])
		var lost := mini(held_likes, DAILY_FAIL)
		var expect_text := ""
		if lost == DAILY_FAIL:
			expect_text = "Bluffrea! Priset höjdes före rean.\nDu förlorade 6 upp-tummar."
		elif lost == 3:
			expect_text = "Bluffrea! Du hade bara 3\nupp-tummar kvar att förlora."
		elif lost == 1:
			expect_text = "Bluffrea! Du hade bara 1\nupp-tumme kvar att förlora."
		else:
			expect_text = "Bluffrea! Men du hade inga\nupp-tummar kvar att förlora."
		_expect(run.boxes.back().text == expect_text and p.likes == held_likes - lost and events.back()[2] == -lost, "the fake sale with %d Likes costs %d: '%s' (%s)" % [held_likes, lost, expect_text.replace("\n", " / "), run.boxes.back().text.replace("\n", " / ")])
		_expect(c.daily_count == 1, "and counts no payout")

	# Rank pays more: a Veteran gets 24 Likes. A new bargain replaces the hold.
	m.start_cycle()
	p.likes = 10
	p.points = p.threshold(2)
	posts = m.daily_posts()
	var veteran_id: String = posts[_index_of(posts, "bargain")].id
	await _tap(&"btn_a")
	run = await _drive([{"row": _index_of(posts, "bargain"), "think": 0.0}, 0])
	_expect(p.likes == 34 and run.boxes.back().text == "+24 upp-tummar\n+60 inlägg" and c.daily_count == 2, "a Veteran's bargain Gilla pays 24 Likes and 60 Points (%d)" % p.likes)
	_expect(m.held_id == veteran_id, "and the new bargain is the one held")

	# The cap: six paid Gillas per save, then the board is empty.
	c.daily_count = 5
	m.start_cycle()
	posts = m.daily_posts()
	await _tap(&"btn_a")
	run = await _drive([{"row": _index_of(posts, "bargain"), "think": 0.0}, 0])
	_expect(c.daily_count == 6, "the sixth paid Gilla counts")
	m.start_cycle()
	await _tap(&"btn_a")
	run = await _drive([])
	_expect(c.daily_state() == "capped" and run.boxes.size() == 1 and run.boxes[0].text == Loc.text("npc_fynd_board_done"), "after DAILY_MAX_PAYOUTS the board says the list is empty (%s)" % c.daily_state())

	# The save keeps count, cycle and hold; a new game forgets them.
	_save.write(true)
	var count: int = c.daily_count
	var cycle_then: int = c.daily_cycle
	var held_then: String = m.held_id
	c.daily_count = 0
	c.daily_cycle = 0
	m.held_id = ""
	_expect(_save.load_game(), "the save loads")
	_expect(c.daily_count == count and c.daily_cycle == cycle_then and m.held_id == held_then, "after a load the count, the cycle of the last Gilla and the held bargain are back (%d, %d, %s)" % [c.daily_count, c.daily_cycle, m.held_id])
	_save.new_game()
	_expect(c.daily_count == 0 and c.daily_cycle == 0 and m.held_id == "" and c.daily_state() == "open", "a new game forgets them")

	# A post that is gone cannot be Gilla'd: a bought bargain is dimmed 'Borta' and the cursor skips it.
	_fresh()
	await _frames(2)
	await _stand(tile + Vector2i.DOWN, Vector2i.UP, "F1")
	p.likes = 500
	posts = m.daily_posts()
	bargain = _index_of(posts, "bargain")
	_expect(m.buy(posts[bargain].id).ok, "the bargain can be bought in its thread before the Gilla")
	await _tap(&"btn_a")
	run = await _drive([{"back": true, "think": 0.0}], false, true)
	var rows: Array = run.screens[0].labels if not run.screens.is_empty() else []
	_expect(not run.screens.is_empty() and run.screens[0].selectable[bargain] == false and run.screens[0].rights[bargain] == "Borta", "a bought bargain is 'Borta' and not selectable")
	_expect(not run.screens.is_empty() and run.screens[0].cursor != bargain and m.held_id == "", "the cursor skips it, and there is nothing to hold")

	# A dialogue that is open keeps the board shut.
	_dialogue.say(["ui_ok"])
	await process_frame
	var before_cycle: int = c.daily_cycle
	c.visit_fynd()
	await process_frame
	_expect(not c.screen.is_open and c.daily_cycle == before_cycle, "the board is ignored while another dialogue is open")
	await _drive([])
	_fresh()
	await _frames(2)


## Over many cycles a held bargain is carried into the next one, or the new cycle drew the same post, and never twice.
func _hold_property() -> void:
	var m := _market
	var carried := 0
	var redrawn := 0
	for i in 40:
		var post: Dictionary = {}
		for l in m.listings:
			if l.venue != "marknad" and l.flag == "bargain" and l.state == "open":
				post = l
		if post.is_empty() or not m.hold(post.id):
			m.start_cycle()
			continue
		var template: String = post.template
		var venue: String = post.venue
		m.start_cycle()
		var same := 0
		for l in m.listings:
			same += 1 if l.template == template and l.venue == venue else 0
		if m.held_id == post.id:
			carried += 1
			_expect(same == 1 and m.held().id == post.id, "a carried bargain is in its thread once (%d)" % same)
		else:
			redrawn += 1
			_expect(m.held_id == "" and same >= 1, "otherwise the new cycle drew that post itself and the hold ends")
	_expect(carried > 0 and carried + redrawn > 10, "a held bargain survives new cycles most of the time (%d carried, %d redrawn)" % [carried, redrawn])
	# Buying it ends the hold.
	var any_post: Dictionary = {}
	for l in m.listings:
		if l.venue != "marknad" and l.flag == "bargain" and l.state == "open":
			any_post = l
	if not any_post.is_empty():
		_profile.likes = 1000
		_expect(m.hold(any_post.id) and m.buy(any_post.id).ok and m.held().is_empty(), "buying the held bargain ends the hold")
		m.start_cycle()
		_expect(m.held_id == "", "and nothing is carried")
	var annons: Dictionary = {}
	for l in m.listings:
		if l.venue == "marknad":
			annons = l
	_expect(not m.hold(annons.id) and not m.hold("nope"), "only a retailer's bargain can be held")


func _index_of(posts: Array, flag: String) -> int:
	for i in posts.size():
		if posts[i].flag == flag:
			return i
	_expect(false, "the board has a %s post" % flag)
	return 0


func _object_tile(room_id: String, object_id: String) -> Vector2i:
	for row in CsvTable.rows("res://data/objects.csv"):
		if row.room == room_id and row.id == object_id:
			return Vector2i(int(row.col), int(row.row))
	_expect(false, "%s has %s" % [room_id, object_id])
	return Vector2i.ZERO


## Stands the player on a free tile next to the object (south first) and facing it.
func _stand_next_to(room_id: String, object_id: String) -> void:
	var at := _object_tile(room_id, object_id)
	var room: RefCounted = _rooms[room_id]
	for face in [Vector2i.UP, Vector2i.DOWN, Vector2i.RIGHT, Vector2i.LEFT]:
		var from: Vector2i = at - face  # standing here and facing `face` looks at the object
		if room.glyph(from) not in ["#", "A", "K", "N", "S"] and not room.objects.has(from):
			await _stand(from, face, room_id)
			return
	_expect(false, "%s has a free tile next to %s" % [room_id, object_id])


# ---- part 2c: the help posts ----

func _check_help(main: Node) -> void:
	var p := _profile
	var c := _community
	var m := _market
	var events: Array = []
	c.helped.connect(func(thread: String, tone: StringName, likes: int, points: int) -> void: events.append([thread, String(tone), likes, points]))
	_fresh()
	await _frames(3)
	# The pay by area, without playing.
	for entry in HELP_PAY:
		var thread := _thread(entry[0])
		var tone := StringName(String(thread.correct_tone))
		var first: Dictionary = c.help_worth(entry[0], tone, false)
		var second: Dictionary = c.help_worth(entry[0], tone, true)
		_expect(first.likes == entry[1] and first.points == entry[2], "%s: the right answer (%s) pays %d Likes and %d Points (%d, %d)" % [entry[0], tone, entry[1], entry[2], first.likes, first.points])
		_expect(second.likes == entry[3] and second.points == entry[4], "%s: the second try pays %d Likes and %d Points (%d, %d)" % [entry[0], entry[3], entry[4], second.likes, second.points])
	var other: Dictionary = c.help_worth("help_s2", &"saklig", false)
	_expect(other.likes == 18 and other.points == 70, "a tone that is not the asker's pays no x1.2 (%d, %d)" % [other.likes, other.points])
	for entry in HELP_PAY:
		_expect(c.help_state(entry[0]) == "open" and c.help_tried(entry[0]).is_empty(), "%s starts open with no wrong answer" % entry[0])

	# Stammisen hints at the sladd until the post is closed (news done, so the hint is the help one).
	for flag in ["met_stammisen_s1", "news_s1_done", "heard_after_news_s1", "heard_konami_hint"]:
		p.set_flag(flag)
	await _stand(Vector2i(9, 5), Vector2i.UP, "S1")
	var talks: Array[String] = []
	for i in 2:
		var said := await _talk()
		talks.append(said[0].text if said.size() == 1 else "")
	_expect(Loc.text("npc_hub_stammisen_hint_help") in talks, "before the help post is answered Stammisen says the sladd hint at least every second talk (%s)" % str(talks))

	# S2: right at once in the asker's tone. A slow reader, every box in order.
	await _stand_next_to("MAP", "help_s2")
	await _tap(&"btn_a")
	var run := await _drive([{"row": 2, "think": 5.0}], true, true)
	var boxes: Array = run.boxes
	_expect(boxes.size() == 6, "S2: question 2 boxes, the answer, the asker's thanks, the tone line, the payout (%d)" % boxes.size())
	if boxes.size() == 6:
		_expect(boxes[0].text == Loc.text("npc_hub_help_s2_q_1") and boxes[1].text == Loc.text("npc_hub_help_s2_q_2") and boxes[0].speaker == "Obesvarad fråga", "S2: the question is read from the 'Obesvarad fråga'")
		_expect(boxes[2].text == Loc.text("npc_hub_help_s2_a_snall") and boxes[2].speaker == "Swec-gubben", "S2: the player's answer is the Snäll one")
		_expect(boxes[3].text == Loc.text("npc_hub_help_s2_right") and boxes[4].text == Loc.text("npc_hub_help_s2_tone_bonus") and boxes[3].speaker == "Obesvarad fråga", "S2: the asker thanks them and adds the tone line")
		_expect(boxes[5].text == "+22 upp-tummar\n+84 inlägg", "S2: +22 upp-tummar / +84 inlägg (%s)" % boxes[5].text.replace("\n", " / "))
	var shown: Dictionary = run.screens[0] if not run.screens.is_empty() else {}
	_expect(shown.get("heading", "") == Loc.text("thread_obj_help") and shown.get("labels", []) == ["Saklig", "Syrlig", "Snäll"], "S2: the list is headed 'Obesvarad fråga' and offers Saklig, Syrlig and Snäll (%s)" % str(shown.get("labels")))
	for i in 3:
		var tone: String = TONES[[0, 2, 1][i]] if false else ["saklig", "syrlig", "snall"][i]
		var card: String = shown.get("cards", {}).get(i, "")
		var answer := Loc.text("npc_hub_help_s2_a_" + tone)
		_expect(card.contains(Loc.text("thread_s2_help_subject")) and card.contains(Loc.text("npc_hub_help_s2_q_1").split("\n")[0]) and card.contains(Loc.text("npc_hub_help_s2_q_2").split("\n")[0]) and card.contains(answer.split("\n")[0]), "S2: the card of %s shows the question and the answer to post" % tone)
	_expect(p.likes == _game.const_int("START_LIKES") + 22 and p.points == 84, "S2: paid 22 Likes and 84 Points (%d, %d)" % [p.likes, p.points])
	_expect(p.has_flag("help_s2_done") and p.has_flag("help_s2_solved") and c.help_state("help_s2") == "solved" and c.help_tried("help_s2").is_empty(), "S2: marked done and solved in the flags")
	_expect(events == [["help_s2", "snall", 22, 84]], "S2: helped fired once (%s)" % str(events))
	_expect(run.seconds < MAX_SEC, "S2: a slow reader's help takes %.1f s, under %d s" % [run.seconds, int(MAX_SEC)])
	print("S8 CHECK: a reader who thinks 5 s over the answers took %.1f s on the Startsidan help post" % run.seconds)
	await _frames(3)
	var data := _saved()
	_expect(data.get("likes") == float(_game.const_int("START_LIKES") + 22) and data.get("flags", {}).get("help_s2_solved") == true, "S2: the payout and the flags are in the autosave")
	await _tap(&"btn_a")
	run = await _drive([])
	_expect(run.boxes.size() == 1 and run.boxes[0].text == Loc.text("community_help_solved") and p.likes == _game.const_int("START_LIKES") + 22, "S2: a second visit says it is solved and pays nothing")
	# Stammisen thanks once, then barks.
	await _stand(Vector2i(9, 5), Vector2i.UP, "S1")
	var thanks := await _talk()
	_expect(thanks.size() == 1 and thanks[0].text == Loc.text("npc_hub_stammisen_after_help") and p.has_flag("heard_after_help_s2"), "Stammisen thanks them for the right answer, once")
	var rotation := await _talk()
	_expect(rotation.size() == 1 and rotation[0].text != Loc.text("npc_hub_stammisen_hint_help"), "and then he is back to his rotation, without the sladd hint")

	# D2: wrong first (Snäll), right at the second try (Saklig): half pay, the tone line still comes.
	events.clear()
	await _stand_next_to("D2", "help_d2")
	await _tap(&"btn_a")
	run = await _drive([{"row": 2, "think": 2.0}, {"row": 0, "think": 2.0}], true)
	boxes = run.boxes
	_expect(boxes.size() == 8, "D2: question 2, Snäll, 'nej', Saklig, thanks, tone line, payout (%d boxes)" % boxes.size())
	if boxes.size() == 8:
		_expect(boxes[2].text == Loc.text("npc_stationara_help_d2_a_snall") and boxes[3].text == Loc.text("npc_stationara_help_d2_wrong_1") and boxes[4].text == Loc.text("npc_stationara_help_d2_a_saklig") and boxes[5].text == Loc.text("npc_stationara_help_d2_right"), "D2: the wrong answer, the asker's 'nej', the right answer, the thanks")
		_expect(boxes[7].text == "+11 upp-tummar\n+42 inlägg", "D2: the second try pays +11 upp-tummar / +42 inlägg (%s)" % boxes[7].text.replace("\n", " / "))
	_expect(run.screens.size() == 2 and run.screens[0].labels == ["Saklig", "Syrlig", "Snäll"] and run.screens[1].labels == ["Saklig", "Syrlig"], "D2: the second list lacks the answer already given (%s)" % str(run.screens.map(func(s: Dictionary) -> Array: return s.labels)))
	_expect(p.likes == _game.const_int("START_LIKES") + 33 and p.points == 126, "D2: paid 11 Likes and 42 Points (%d, %d)" % [p.likes, p.points])
	_expect(c.help_state("help_d2") == "solved" and c.help_tried("help_d2") == [&"snall"] and events == [["help_d2", "saklig", 11, 42]], "D2: solved, with the wrong Snäll remembered (%s)" % str(events))

	# G2: wrong twice: no pay, the asker moves on and the thread is closed for good.
	events.clear()
	var before_likes: int = p.likes
	var before_points: int = p.points
	await _stand_next_to("G2", "help_g2")
	await _tap(&"btn_a")
	run = await _drive([{"row": 1, "think": 0.0}, {"row": 1, "think": 0.0}])  # Syrlig, then Snäll: Saklig is the right one here
	boxes = run.boxes
	_expect(boxes.size() == 6 and boxes[3].text == Loc.text("npc_grafikkort_help_g2_wrong_1") and boxes[5].text == Loc.text("npc_grafikkort_help_g2_wrong_2"), "G2: two wrong answers, 'wrong_1' and then 'wrong_2' (%d boxes)" % boxes.size())
	_expect(p.likes == before_likes and p.points == before_points and c.help_state("help_g2") == "closed" and not p.has_flag("help_g2_solved"), "G2: nothing paid, and the post is closed unsolved")
	_expect(events == [["help_g2", "snall", 0, 0]], "G2: helped fired with nothing paid (%s)" % str(events))
	await _tap(&"btn_a")
	run = await _drive([])
	_expect(run.boxes.size() == 1 and run.boxes[0].text == Loc.text("community_help_closed"), "G2: a closed post says the asker has moved on")

	# K2: B at the list spends nothing; a wrong answer is remembered when the player leaves and comes back.
	events.clear()
	await _stand_next_to("K2", "help_k2")
	await _tap(&"btn_a")
	run = await _drive([{"back": true, "think": 0.0}])
	_expect(run.boxes.size() == 2 and c.help_state("help_k2") == "open" and c.help_tried("help_k2").is_empty() and not _trade.screen.is_open and not _ow.locked, "K2: B at the list leaves the post open and spends nothing (the bag did not open)")
	await _tap(&"btn_a")
	run = await _drive([{"row": 0, "think": 0.0}, {"back": true, "think": 0.0}])
	_expect(run.boxes.size() == 4 and run.boxes[3].text == Loc.text("npc_kylning_help_k2_wrong_1") and c.help_tried("help_k2") == [&"saklig"] and c.help_state("help_k2") == "open", "K2: a wrong Saklig, the asker asks for more, and B leaves the post open")
	_save.write(true)
	p.flags.erase("help_k2_tried_saklig")
	_expect(c.help_tried("help_k2").is_empty(), "K2: (the wrong answer is forgotten in memory)")
	_expect(_save.load_game() and c.help_tried("help_k2") == [&"saklig"], "K2: and the save brings the wrong answer back")
	await _stand_next_to("K2", "help_k2")
	await _tap(&"btn_a")
	run = await _drive([{"row": 0, "think": 0.0}])  # Syrlig is the right one in K2
	_expect(run.screens.size() == 1 and run.screens[0].labels == ["Syrlig", "Snäll"], "K2: coming back, the list lacks the wrong Saklig (%s)" % str(run.screens.map(func(s: Dictionary) -> Array: return s.labels)))
	_expect(run.boxes.back().text == "+14 upp-tummar\n+53 inlägg" and events == [["help_k2", "syrlig", 14, 53]], "K2: the second try in Kylning pays +14 upp-tummar / +53 inlägg, no x1.2 for a tone that is not the asker's (%s)" % run.boxes.back().text.replace("\n", " / "))

	# O2: right at once with the Syrlig answer: x1.75 x1.2.
	events.clear()
	before_likes = p.likes
	before_points = p.points
	await _stand_next_to("O2", "help_o2")
	await _tap(&"btn_a")
	run = await _drive([{"row": 1, "think": 0.0}])
	_expect(p.likes - before_likes == 38 and p.points - before_points == 147 and events == [["help_o2", "syrlig", 38, 147]], "O2: paid 38 Likes and 147 Points (%d, %d)" % [p.likes - before_likes, p.points - before_points])
	var solved := 0
	for entry in HELP_PAY:
		solved += 1 if c.help_state(entry[0]) == "solved" else 0
	_expect(solved == 4 and solved <= _game.const_int("HELP_MAX_REQUESTS"), "four posts solved, one closed, at most HELP_MAX_REQUESTS (%d)" % solved)

	# A dialogue that is open keeps a post shut.
	p.flags.erase("help_o2_done")
	p.flags.erase("help_o2_solved")
	_dialogue.say(["ui_ok"])
	await process_frame
	var points_then: int = p.points
	c.answer_help("help_o2")
	await process_frame
	_expect(not c.screen.is_open and p.points == points_then, "a help post is ignored while another dialogue is open")
	await _drive([])

	# The flags are in the save and a new game clears them.
	_save.write(true)
	_expect(_saved().get("flags", {}).get("help_o2_tried_saklig") == null and _saved().get("flags", {}).get("help_d2_solved") == true and _saved().get("flags", {}).get("help_g2_done") == true, "the help flags are in the save file")
	_save.new_game()
	p.new_game()
	_expect(c.help_state("help_d2") == "open" and c.help_tried("help_d2").is_empty(), "a new game opens every help post again")
	_fresh()
	await _frames(2)


## Stands the player on the tile south of room `room_id`'s news board, facing it.
func _stand_at_board(room_id: String) -> void:
	var at := _board_tile(room_id)
	await _stand(at + Vector2i.DOWN, Vector2i.UP, room_id)
	_expect(_ow.room.glyph(at + Vector2i.DOWN) != "#", "%s: the tile below the news board is open" % room_id)


func _board_tile(room_id: String) -> Vector2i:
	var room: RefCounted = _rooms[room_id]
	for at in room.objects:
		if room.objects[at].kind == "news":
			return at
	_expect(false, "%s has a news board" % room_id)
	return Vector2i.ZERO


func _stand(at: Vector2i, facing: Vector2i, room_id: String) -> void:
	_ow.start(room_id, at, facing)
	await _frames(3)


## Opens the board of `area`'s first room (S1, D1, G1, K1, O1) with A and plays the comment in `tone`. Checks what it paid.
func _comment(room_id: String, tone: String, likes: int, points: int) -> Array[Dictionary]:
	_events.clear()
	var id := "news_" + room_id.to_lower()
	await _stand_at_board(room_id)
	var before_likes: int = _profile.likes
	var before_points: int = _profile.points
	await _tap(&"btn_a")
	var boxes := await _play(PROMPT_INDEX[tone], false)
	_expect(_events == [[id, tone, likes, points]], "%s: commented(%s, %s, %d, %d) fired once (%s)" % [room_id, id, tone, likes, points, str(_events)])
	_expect(_profile.likes - before_likes == likes and _profile.points - before_points == points, "%s: %s changed Likes by %d and Points by %d" % [room_id, tone, likes, points])
	_expect(_community.is_done(id), "%s: the board is done" % room_id)
	if boxes.size() >= 5:
		_expect(boxes[0].text == Loc.text("thread_%s_headline" % room_id.to_lower()), "%s: the article starts with its headline" % room_id)
		_expect(boxes[boxes.size() - 3 if boxes.size() == 7 else boxes.size() - 2].text.length() > 0, "%s: the reply and reaction are text" % room_id)
	return boxes


## Interacts with the board in S1 and plays whatever opens.
func _read_board() -> Array[Dictionary]:
	await _stand_at_board("S1")
	await _tap(&"btn_a")
	return await _play(0, false)


## Talks to Stammisen (A on the faced tile) and plays the boxes.
func _talk() -> Array[Dictionary]:
	await _tap(&"btn_a")
	return await _play(0, false)


## Plays the open dialogue with real key presses and returns the boxes in the order they were read, each as
## {speaker, text, options}. btn_a finishes typing and advances; at the tone prompt `pick` is the option (0 Saklig,
## 1 Syrlig, 2 Snäll, 3 Tillbaka; -1 presses btn_b). With `read` the player waits for every box to finish typing before pressing.
func _play(pick: int, read: bool) -> Array[Dictionary]:
	var seen: Array[Dictionary] = []
	var box: DialogueBox = _dialogue._box
	var until := _clock.seconds + 90.0
	while _dialogue.active and _clock.seconds < until:
		match box.state:
			DialogueBox.State.TYPING:
				if read:
					await process_frame
				else:
					await _press(&"btn_a")
			DialogueBox.State.WAIT:
				seen.append(_snapshot(box))
				await _press(&"btn_a")
			DialogueBox.State.CHOOSING:
				seen.append(_snapshot(box))
				if pick < 0:  # backs out with btn_b
					await _press(&"btn_b")
				else:
					for i in pick:
						await _press(&"btn_down")
					await _press(&"btn_a")
			_:
				await process_frame
	await _until(func() -> bool: return not _ow.locked, 2.0)
	return seen


## The choice list is one label with a cursor in front of the picked line ("> Saklig"); true when the lines are `names`.
func _options_are(shown: String, names: Array[String]) -> bool:
	var lines := shown.split("\n")
	if lines.size() != names.size():
		return false
	for i in names.size():
		if lines[i].strip_edges().trim_prefix(">").strip_edges() != names[i]:
			return false
	return true


func _snapshot(box: DialogueBox) -> Dictionary:
	return {
		"speaker": box.get_node("%Name").text if box.get_node("%Tab").visible else "",
		"text": box.get_node("%Text").text,
		"options": box.get_node("%ChoiceText").text if box.state == DialogueBox.State.CHOOSING else "",
	}


func _press(action: StringName) -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame


## One tap that the overworld's polling sees: the action is down for exactly one frame.
func _tap(action: StringName) -> void:
	Input.action_press(action)
	await process_frame
	Input.action_release(action)
	await process_frame


func _saved() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_save.path))
	return parsed if parsed is Dictionary else {}


func _cleanup() -> void:
	for path in [SAVE_PATH, SAVE_PATH + ".bad", SAVE_PATH + ".tmp"]:
		DirAccess.remove_absolute(path)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


## Waits until `cond` holds or `sec` game seconds pass; returns whether it held.
func _until(cond: Callable, sec: float) -> bool:
	var until := _clock.seconds + sec
	while _clock.seconds < until:
		if cond.call():
			return true
		await process_frame
	return cond.call()


func _thread(id: String) -> Dictionary:
	for thread in _threads:
		if thread.id == id:
			return thread
	_expect(false, "data/help.csv has %s" % id)
	return {}


## Moves a list screen's cursor to `row` with real key presses (rows that cannot be picked are skipped).
func _cursor_to(scr: CanvasLayer, row: int) -> void:
	var guard := 0
	while scr.cursor != row and guard < 40:
		await _tap(&"btn_down" if scr.cursor < row else &"btn_up")
		guard += 1


## Plays whatever a Community flow shows with real key presses, until the flow has given the overworld back. `steps` are used
## in the order the flow asks: an int picks that option at a dialogue choice, {row, think} picks that row of the list after
## `think` game seconds of reading, {back: true, think} presses B at the list. With `read` the player waits for each box to
## finish typing; with `scan` the card of every row is read at the list first. Returns {boxes, seconds, screens}, a screen
## being {heading, labels, rights, selectable, cursor, cards (row -> card text)}.
func _drive(steps: Array, read := false, scan := false) -> Dictionary:
	var queue := steps.duplicate()
	var seen: Array[Dictionary] = []
	var screens: Array[Dictionary] = []
	var box: DialogueBox = _dialogue._box
	var scr: CanvasLayer = _community.screen
	var started := _clock.seconds
	var until := started + 120.0
	while _clock.seconds < until:
		if _dialogue.active:
			match box.state:
				DialogueBox.State.TYPING:
					if read:
						await process_frame
					else:
						await _press(&"btn_a")
				DialogueBox.State.WAIT:
					seen.append(_snapshot(box))
					await _press(&"btn_a")
				DialogueBox.State.CHOOSING:
					seen.append(_snapshot(box))
					var pick := 0
					if not queue.is_empty() and queue[0] is int:
						pick = int(queue.pop_front())
					for i in pick:
						await _press(&"btn_down")
					await _press(&"btn_a")
				_:
					await process_frame
		elif scr.is_open and scr._waiting and scr._armed:
			var step: Dictionary = {"back": true}
			if not queue.is_empty() and queue[0] is Dictionary:
				step = queue.pop_front()
			else:
				_expect(false, "the flow showed a list nobody planned for (%s)" % scr.heading)
			var snap := {"heading": scr.heading, "labels": [], "rights": [], "selectable": [], "cursor": scr.cursor, "cards": {}}
			for row in scr.rows:
				snap.labels.append(row.get("label", ""))
				snap.rights.append(row.get("right", ""))
				snap.selectable.append(row.get("selectable", true))
			if scan:
				var start: int = scr.cursor
				var guard := 0
				while guard < 20:
					snap.cards[scr.cursor] = scr.card_text()
					var was: int = scr.cursor
					await _tap(&"btn_down")
					if scr.cursor == was:
						break
					guard += 1
				await _cursor_to(scr, start)
			screens.append(snap)
			var until_think := _clock.seconds + float(step.get("think", 0.0))
			while _clock.seconds < until_think:
				await process_frame
			if step.get("back", false):
				await _tap(&"btn_b")
			else:
				await _cursor_to(scr, int(step.row))
				await _tap(&"btn_a")
		elif _community._busy:
			await process_frame
		else:
			break
	await _until(func() -> bool: return not _ow.locked, 2.0)
	return {"boxes": seen, "seconds": _clock.seconds - started, "screens": screens}
