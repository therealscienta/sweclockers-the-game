extends SceneTree
## Headless S8 check: the news comment. Run:
##   godot --headless --fixed-fps 60 --path . --script res://tools/check_s8.gd
## Part 1 checks the data against docs/GDD-systems.md section 6 and the text: data/news.csv against the news boards of
## data/objects.csv, every key of every article, the best tone of each board against its P-08 `_context`, the multipliers,
## and how long the longest comment takes to read. Part 2 plays the real overworld through `Main` with real key presses:
## Stammisen's lines before and after the news, a slow reader's comment on Startsidan (the boxes in order, the payout, the
## HUD, the save, under 30 s), then the other four boards with the other tones (a best tone, a tone that fits less, the
## wrong tone that costs Likes, the Likes floor), a board that pays only once, and that the flags survive a load.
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
		var typed := _chars(Loc.text(board.headline)) + _chars(Loc.text(bodies[0])) + _chars(Loc.text(bodies[1])) + _chars(Loc.text("ui_tone_prompt")) + worst_tail + _chars(Loc.text("community_news_paid_other", {"n": 99, "points": 99999}))
		_expect(typed / cps < MAX_SEC * 0.6, "%s: the typing of the longest comment takes %.1f s, well under %d s" % [id, typed / cps, int(MAX_SEC)])
	_expect(best_somewhere.size() == 3, "each of the three tones is the best tone of some board (%s)" % str(best_somewhere.keys()))
	for key in ["community_news_done", "community_news_paid_one", "community_news_paid_other", "community_news_lost_one", "community_news_lost_other"]:
		_expect(Loc.has(key), "text key %s exists" % key)

	# The NPC table: Stammisen's three states around the news.
	var d := _dialogue
	d.flags.clear()
	_expect(_row("stammisen_s1").text == "npc_hub_stammisen_intro", "a stranger gets the intro")
	d.flags["met_stammisen_s1"] = true
	_expect(_row("stammisen_s1").text == "npc_hub_stammisen_hint_tone", "before the news Stammisen repeats the tone hint")
	d.flags["news_s1_done"] = true
	_expect(_row("stammisen_s1").text == "npc_hub_stammisen_after_news" and _row("stammisen_s1").sets == "heard_after_news_s1", "after the news he says the thank-you, once")
	d.flags["heard_after_news_s1"] = true
	_expect(_row("stammisen_s1").text == "npc_hub_stammisen_idle", "then he is back to barks")
	d.flags.clear()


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
	_expect(p.in_game and p.likes == 20 and p.points == 0, "Main starts a game with 20 Likes and no Points")
	for board in _boards:
		_expect(not _community.is_done(board.id), "%s starts unread" % board.id)

	# Stammisen before the news: the intro once, then the tone hint on every talk.
	await _stand(Vector2i(9, 5), Vector2i.UP, "S1")
	var first := await _talk()
	_expect(first.size() == 5 and first[0].text == Loc.text("npc_hub_stammisen_intro_1"), "the first talk is the 5 intro boxes (%d)" % first.size())
	for i in 2:
		var hint := await _talk()
		_expect(hint.size() == 1 and hint[0].text == Loc.text("npc_hub_stammisen_hint_tone"), "talk %d before the news is the tone hint, not a bark (%d boxes)" % [i + 2, hint.size()])

	# A slow reader's comment on Startsidan: Snäll is the best tone of that article.
	await _stand_at_board("S1")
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
		_expect(boxes[3].speaker == "Swec-gubben" and boxes[3].text == Loc.text("ui_tone_prompt") and _options_are(boxes[3].options, ["Saklig", "Syrlig", "Snäll"]), "the tone prompt offers Saklig, Syrlig and Snäll (%s)" % boxes[3].options.replace("\n", "/"))
		_expect(boxes[4].speaker == "Swec-gubben" and boxes[4].text == Loc.text("npc_hub_news_s1_reply_snall"), "the player's comment is the Snäll one")
		_expect(boxes[5].text == Loc.text("npc_hub_news_s1_react_snall") and boxes[5].speaker == "", "the community reacts to it")
		_expect(boxes[6].text == "+16 upp-tummar\n+60 poäng", "the payout line reads +16 upp-tummar / +60 poäng (%s)" % boxes[6].text.replace("\n", " / "))
	_expect(took < MAX_SEC, "a slow reader finishes in %.1f s, under %d s" % [took, int(MAX_SEC)])
	print("S8 CHECK: a reader who waits for every box took %.1f s on Startsidan" % took)
	_expect(p.likes == 36 and p.points == 60, "the best tone paid 16 Likes and 60 Points (%d, %d)" % [p.likes, p.points])
	_expect(p.has_flag("news_s1_done") and _community.is_done("news_s1"), "the board is marked done in the profile's flags")
	_expect(_events == [["news_s1", "snall", 16, 60]], "commented fired once with the real change (%s)" % str(_events))
	await _frames(3)
	_expect(not _ow.locked, "the overworld is free again once the dialogue has closed")
	_expect(hud.visible and hud._likes.text == "36" and hud._points.text == "60 poäng", "the HUD shows 36 Likes and 60 poäng (%s, %s)" % [hud._likes.text, hud._points.text])
	var data := _saved()
	_expect(data.get("likes") == 36.0 and data.get("points") == 60.0 and data.get("flags", {}).get("news_s1_done") == true, "the payout and the flag are in the autosave")

	# The board pays once.
	_events.clear()
	var again := await _read_board()
	_expect(again.size() == 1 and again[0].text == Loc.text("community_news_done"), "a second visit says the comment is posted already")
	_expect(p.likes == 36 and p.points == 60 and _events.is_empty(), "and pays nothing")

	# Stammisen after the news: the thank-you once, then his barks.
	await _stand(Vector2i(9, 5), Vector2i.UP, "S1")
	var thanks := await _talk()
	_expect(thanks.size() == 2 and thanks[0].text == Loc.text("npc_hub_stammisen_after_news_1") and thanks[1].text == Loc.text("npc_hub_stammisen_after_news_2"), "after the news Stammisen thanks the player in 2 boxes (%d)" % thanks.size())
	_expect(p.has_flag("heard_after_news_s1"), "and remembers that he has")
	var idle: Array[String] = []
	for key in Loc.series("npc_hub_stammisen_idle"):
		idle.append(Loc.text(key))
	var bark := await _talk()
	_expect(bark.size() == 1 and bark[0].text in idle, "the next talk is an idle bark")

	# The other four boards, each with another tone. Syrlig on a serious article costs Likes.
	await _comment("D1", "syrlig", -4, 0)  # best Saklig
	_expect(p.likes == 32 and p.points == 60, "Syrlig on the D1 test cost 4 Likes and paid no Points (%d, %d)" % [p.likes, p.points])
	var rank_before: int = p.rank
	await _comment("G1", "syrlig", 22, 84)  # best Syrlig: x1.4
	_expect(p.likes == 54 and p.points == 144, "Syrlig on the G1 launch paid x1.4: 22 Likes and 84 Points (%d, %d)" % [p.likes, p.points])
	_expect(rank_before == 0 and p.rank == 1, "144 Points is the rank Medlem")
	await _until(func() -> bool: return hud._banner.visible, 5.0)
	_expect(hud._banner.visible and hud._banner_title.text == "Ny rang!", "the rank-up banner shows once the dialogue is over")
	await _comment("K1", "saklig", 11, 42)  # best Snäll: Saklig is x0.7
	_expect(p.likes == 65 and p.points == 186, "Saklig on the K1 farewell paid x0.7: 11 Likes and 42 Points (%d, %d)" % [p.likes, p.points])
	await _comment("O1", "snall", 8, 30)  # best Syrlig: Snäll is x0.5
	_expect(p.likes == 73 and p.points == 216, "Snäll on the O1 thread paid x0.5: 8 Likes and 30 Points (%d, %d)" % [p.likes, p.points])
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
	_played = true
	main.queue_free()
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
## 1 Syrlig, 2 Snäll). With `read` the player waits for every box to finish typing before pressing.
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
