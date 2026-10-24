# res://scripts/community.gd
class_name Community
extends Node
## Community actions (S8, docs/GDD-tech.md section 13): the things a member does on the forum to earn Likes and Points
## without a fight. The news comment, the Dagens fynd Gilla and the help posts.
##
## A news board is an overworld object of kind "news" (data/objects.csv). Interacting with one reads its article from
## the text boxes (the headline first, the headline is the hint), offers the three tones, shows the player's comment and
## the community's reaction, and pays out through `Profile`. The tone that fits the article is `best_tone` in
## data/news.csv. A board pays once: the answer is final, also the one that costs Likes. The flag `<board id>_done` in
## the profile's flags is the record (the save already carries flags), and the NPC table asks it (`news_s1_done`).
##
## The Dagens fynd board (kind "fynd", F1) lists the four posts the Market picked for the cycle (`Market.daily_posts()`:
## 1 bargain, 1 fake sale, 2 legit, all the shops' own posts). The player may Gilla one, once per cycle: the bargain pays and
## is held for them at its price, a legit post pays nothing, the fake sale (flag `hype`, a REA above the normal price) costs
## Likes. Cycle and count are the save section `payouts`.
##
## A help post (kind "help", data/help.csv) is a question in two boxes and three answers, one per tone. The right answer
## pays by the area, more if its tone fits the asker; a wrong one gives a second try at half. The flags
## `<thread id>_done`, `_solved` and `_tried_<tone>` are the record, and the NPC table asks them.
##
## An errand (data/errands.csv, V9) is a talk that sets a flag once its report is given: the report of Nya medlemmen sets
## `newbie_s3_done`. When the talk has closed, the errand pays its Likes and Points once (the flag `<errand id>_paid`), also
## for a save that finished it before the errand paid.
##
## Like the EncounterManager and Session this is a listener on the overworld's `interacted(target_id, kind)`; the
## overworld knows nothing of Likes. Main adds one next to Trade. Dialogue is the UI, plus the list screen of the markets
## (`TradeScreen`) where the player has to read and compare.

## A comment was posted and paid. `likes` is the real change (negative when it cost Likes), `points` what was added.
signal commented(board_id: String, tone: StringName, likes: int, points: int)
## A post was Gilla'd on the Dagens fynd board. `flag` is bargain, legit or hype; `likes` is the real change.
signal liked(post_id: String, flag: String, likes: int, points: int)
## A help thread closed, answered right or not (`help_state` says which). `tone` is the last answer given.
signal helped(thread_id: String, tone: StringName, likes: int, points: int)
## An errand's report was given and paid. `likes` and `points` are the real change.
signal errand_paid(errand_id: String, likes: int, points: int)

const NEWS_TABLE_PATH := "res://data/news.csv"
const HELP_TABLE_PATH := "res://data/help.csv"
const ERRAND_TABLE_PATH := "res://data/errands.csv"
const SECTION := "payouts"
const SPEAKER_BOARD := "thread_obj_news"
const SPEAKER_DAILY := "thread_obj_daily"
const SPEAKER_HELP := "thread_obj_help"
const SPEAKER_PLAYER := "ui_player_name"
const DONE_SUFFIX := "_done"
const SOLVED_SUFFIX := "_solved"
const PAID_SUFFIX := "_paid"
const TRIED_INFIX := "_tried_"
## The answers are listed in the order of the tone prompt (Dialogue.TONES: Saklig, Syrlig, Snäll).
const TONES: Array[StringName] = [&"saklig", &"syrlig", &"snall"]

var market: Market
var screen: TradeScreen
## Gillas that paid (DAILY_MAX_PAYOUTS per save) and the Market cycle of the last Gilla, whatever it paid.
var daily_count := 0
var daily_cycle := 0

var _boards: Dictionary[String, Dictionary] = {}
var _threads: Dictionary[String, Dictionary] = {}
var _errands: Dictionary[String, Dictionary] = {}
var _help_area: Dictionary[String, String] = {}  ## help thread id -> the area letter of its room
var _overworld: Overworld
var _busy := false
var _intro_cycle := -1  ## the cycle the board's intro was said in (not saved: it is only a greeting)


## Starts listening to `world`. `shop` is the Market whose cycle the Dagens fynd board reads.
func begin(world: Overworld, shop: Market) -> void:
	_overworld = world
	market = shop
	_boards.clear()
	for row in CsvTable.rows(NEWS_TABLE_PATH):
		_boards[String(row.id)] = row
	_threads.clear()
	for row in CsvTable.rows(HELP_TABLE_PATH):
		_threads[String(row.id)] = row
	_errands.clear()
	for row in CsvTable.rows(ERRAND_TABLE_PATH):
		_errands[String(row.id)] = row
	_load_help_areas()
	screen = TradeScreen.new()
	add_child(screen)
	Save.register(SECTION, _collect, _apply)
	Dialogue.finished.connect(_relock)
	Dialogue.finished.connect(_pay_errands)
	world.interacted.connect(_on_interacted)
	world.object_used = is_used
	commented.connect(_refresh_boards.unbind(4))
	liked.connect(_refresh_boards.unbind(4))
	helped.connect(_refresh_boards.unbind(4))
	market.cycle_started.connect(_refresh_boards.unbind(1))


func _exit_tree() -> void:
	Save.unregister(SECTION)
	if Dialogue.finished.is_connected(_relock):
		Dialogue.finished.disconnect(_relock)
	if Dialogue.finished.is_connected(_pay_errands):
		Dialogue.finished.disconnect(_pay_errands)


## Each help post's area letter: the room of its object row in data/objects.csv, and that room's area in data/rooms.csv.
func _load_help_areas() -> void:
	var room_area: Dictionary[String, String] = {}
	for row in CsvTable.rows("res://data/rooms.csv"):
		room_area[String(row.id)] = String(row.area)
	_help_area.clear()
	for row in CsvTable.rows("res://data/objects.csv"):
		if row.kind == "help":
			_help_area[String(row.id)] = room_area.get(String(row.room), "")


func _on_interacted(target_id: String, kind: String) -> void:
	match kind:
		"news":
			await comment_on(target_id)
		"fynd":
			await visit_fynd()
		"help":
			await answer_help(target_id)


## True when a board has nothing more to give right now, so the overworld draws it used (grey and still): a news board that has
## paid, a help post that is solved or closed, and the Dagens fynd board once this cycle's Gilla is spent or the cap is reached.
func is_used(object: Dictionary) -> bool:
	match String(object.kind):
		"news":
			return is_done(String(object.id))
		"help":
			return help_state(String(object.id)) != "open"
		"fynd":
			return daily_state() != "open"
	return false


## The room's boards are drawn again: one has just been used up, or a new cycle gave the Dagens fynd board back.
func _refresh_boards() -> void:
	_overworld.refresh_objects()


# ---- the news comment ----

## True when the board's comment has paid out (or cost) already.
func is_done(board_id: String) -> bool:
	return Profile.has_flag(board_id + DONE_SUFFIX)


## What a comment in `tone` on the board is worth, without paying it: `{mult, likes, points, penalty}`. A multiplier of
## 0 is the wrong tone for the article (Syrlig on a serious one): it pays nothing and takes `penalty` Likes.
func worth(board_id: String, tone: StringName) -> Dictionary:
	var best := tone == StringName(String(_boards[board_id].best_tone))
	var mult := Game.const_float("NEWS_MULT_%s_%s" % ["BEST" if best else "OTHER", String(tone).to_upper()])
	if mult <= 0.0:
		return {"mult": 0.0, "likes": 0, "points": 0, "penalty": Game.const_int("NEWS_FAIL_LIKES")}
	return {
		"mult": mult, "penalty": 0,
		"likes": roundi(Game.const_float("NEWS_LIKES_BASE") * mult),
		"points": roundi(Game.const_float("NEWS_POINTS_BASE") * mult),
	}


## Runs a whole news comment at a board: article, tone, comment, reaction, payout. Awaitable; ignored while another
## dialogue is open or one board is already running.
func comment_on(board_id: String) -> void:
	if _busy or Dialogue.active:
		return
	if not _boards.has(board_id):
		push_error("News board '%s' has no row in %s" % [board_id, NEWS_TABLE_PATH])
		return
	_busy = true
	var opts := _opts()
	if is_done(board_id):
		await Dialogue.say(["community_news_done"], opts)
	else:
		await _comment(board_id, opts)
	_busy = false


func _comment(board_id: String, opts: Dictionary) -> void:
	var text: String = _boards[board_id].text
	var article: Array = [String(_boards[board_id].headline)]
	article.append_array(Loc.series(text + "_body"))
	await Dialogue.say(article, _with(opts, SPEAKER_BOARD))
	print("[S8] article ", board_id)
	var tone := await Dialogue.ask_tone(opts)
	if tone == &"":
		return  # the player backed out (or another text was showing): nothing is paid and the board stays open
	# Paid before the comment is shown, so a tab closed in the middle of the reaction keeps what was earned.
	var worth_of := worth(board_id, tone)
	Profile.set_flag(board_id + DONE_SUFFIX)
	var points := Profile.add_points(int(worth_of.points))
	var likes := Profile.add_likes(int(worth_of.likes) - int(worth_of.penalty))
	print("[S8] news ", board_id, " ", tone, " likes ", likes, " points ", points)
	await Dialogue.say(["%s_reply_%s" % [text, tone]], _with(opts, SPEAKER_PLAYER))
	await Dialogue.say(["%s_react_%s" % [text, tone]], opts)
	if likes > 0:
		await Dialogue.say([Loc.plural("community_paid", likes, {"points": points})], opts)
	elif likes < 0:
		await Dialogue.say([Loc.plural("community_news_lost", -likes)], opts)
	print("[S8] closed ", board_id)
	commented.emit(board_id, tone, likes, points)


# ---- Dagens fynd ----

## open (the player may Gilla), tried (they have Gilla'd in this cycle) or capped (DAILY_MAX_PAYOUTS paid already).
func daily_state() -> String:
	if daily_count >= Game.const_int("DAILY_MAX_PAYOUTS"):
		return "capped"
	if market.cycle > 0 and daily_cycle == market.cycle:
		return "tried"
	return "open"


## What a Gilla on a post of `flag` (bargain, legit or hype) is worth, without paying it: `{likes, points, penalty}`. A
## bargain pays DAILY_LIKES_BASE plus DAILY_RANK_BONUS for each rank the player has climbed; the fake sale costs
## DAILY_FAIL_LIKES.
func daily_worth(flag: String) -> Dictionary:
	match flag:
		"bargain":
			var mult := 1.0 + Game.const_float("DAILY_RANK_BONUS") * Profile.rank
			return {"likes": _round(Game.const_float("DAILY_LIKES_BASE") * mult), "points": Game.const_int("DAILY_POINTS_BASE"), "penalty": 0}
		"hype":
			return {"likes": 0, "points": 0, "penalty": Game.const_int("DAILY_FAIL_LIKES")}
	return {"likes": 0, "points": 0, "penalty": 0}


## The Dagens fynd board: the intro, the four posts of the cycle as a list with their cards, a confirmation, and the
## result. B or the last row leaves without using the cycle's try. Awaitable; ignored while another flow runs.
func visit_fynd() -> void:
	if not _enter():
		return
	market.refresh_if_due()
	match daily_state():
		"capped":
			await Dialogue.say(["npc_fynd_board_done"], _with(_opts(), SPEAKER_DAILY))
			await _leave()
			return
		"tried":
			await Dialogue.say(["npc_fynd_board_already"], _with(_opts(), SPEAKER_DAILY))
			await _leave()
			return
	if _intro_cycle != market.cycle:
		_intro_cycle = market.cycle
		await Dialogue.say(["npc_fynd_board_intro", "npc_fynd_board_pick"], _with(_opts(), SPEAKER_DAILY))
	var posts := market.daily_posts()
	var shown: Array[String] = []
	for post in posts:
		shown.append("%s:%s" % [post.id, post.flag])
	print("[S8] fynd cycle ", market.cycle, " posts ", ",".join(shown))
	screen.open(Loc.text(SPEAKER_DAILY), _fynd_rows(posts), posts.size() + 1, 0, true)
	while true:
		var pick := await screen.wait_pick()
		if pick < 0 or pick >= posts.size():
			break
		var confirm := await Dialogue.ask("community_fynd_confirm", ["ui_yes", "ui_no"], {"top": false, "cancel": 1, "speaker": SPEAKER_DAILY})
		if confirm != 0:
			continue
		screen.close()
		await _gilla(posts[pick])
		break
	await _leave()


func _fynd_rows(posts: Array[Dictionary]) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for post in posts:
		if post.state == "open":
			rows.append({"label": market.title_of(post), "right": str(market.price_of(post)), "card": TradeScreen.listing_card(market, post)})
		else:
			rows.append({"label": market.title_of(post), "right": Loc.text("community_fynd_gone"), "selectable": false})
	rows.append({"label": Loc.text("npc_fynd_board_skip")})
	return rows


## The player Gilla'd `post`: the cycle's try is spent, the result is paid at once and then told.
func _gilla(post: Dictionary) -> void:
	var flag := String(post.flag)
	var worth_of := daily_worth(flag)
	daily_cycle = market.cycle
	if int(worth_of.likes) > 0:
		daily_count += 1
	var points := Profile.add_points(int(worth_of.points))
	var likes := Profile.add_likes(int(worth_of.likes) - int(worth_of.penalty))
	if flag == "bargain":
		market.hold(String(post.id))
	Save.autosave()  # a legit post changes neither Likes nor Points, but the try is spent
	print("[S8] fynd ", post.id, " ", flag, " likes ", likes, " points ", points)
	var opts := _with(_opts(), SPEAKER_DAILY)
	match flag:
		"bargain":
			await Dialogue.say(["npc_fynd_board_success"], opts)
			if likes > 0:
				await Dialogue.say([Loc.plural("community_paid", likes, {"points": points})], _opts())
		"hype":
			var lost := -likes
			if lost >= int(worth_of.penalty):
				var vars_opts := opts.duplicate()
				vars_opts["vars"] = {"n": lost}
				await Dialogue.say(["npc_fynd_board_hype"], vars_opts)
			elif lost > 0:
				await Dialogue.say([Loc.plural("community_fynd_hype_part", lost)], opts)
			else:
				await Dialogue.say(["community_fynd_hype_none"], opts)
		_:
			await Dialogue.say(["npc_fynd_board_legit"], opts)
	print("[S8] closed fynd")
	liked.emit(String(post.id), flag, likes, points)


# ---- help posts ----

## open, solved (answered right) or closed (both answers wrong, the asker moved on).
func help_state(thread_id: String) -> String:
	if Profile.has_flag(thread_id + SOLVED_SUFFIX):
		return "solved"
	return "closed" if Profile.has_flag(thread_id + DONE_SUFFIX) else "open"


## What the answer in `tone` is worth, without paying it: `{mult, likes, points}`. The area's multiplier, times
## HELP_SECOND_TRY_MULT on a second try, times HELP_TONE_MATCH_MULT when the tone is the asker's.
func help_worth(thread_id: String, tone: StringName, second_try := false) -> Dictionary:
	var mult := 1.0
	var area := String(_help_area.get(thread_id, ""))
	if EncounterManager.AREA_MULT_KEYS.has(area):
		mult = Game.const_float(EncounterManager.AREA_MULT_KEYS[area])
	if second_try:
		mult *= Game.const_float("HELP_SECOND_TRY_MULT")
	if tone == StringName(String(_threads[thread_id].asker_tone)):
		mult *= Game.const_float("HELP_TONE_MATCH_MULT")
	return {
		"mult": mult,
		"likes": _round(Game.const_float("HELP_LIKES_BASE") * mult),
		"points": _round(Game.const_float("HELP_POINTS_BASE") * mult),
	}


## The tones answered wrong so far, in the order of TONES (they come from the flags, so a thread left after a wrong answer
## is still on its second try when the player comes back).
func help_tried(thread_id: String) -> Array[StringName]:
	var tried: Array[StringName] = []
	for tone in TONES:
		if Profile.has_flag(thread_id + TRIED_INFIX + String(tone)):
			tried.append(tone)
	return tried


## A help post: the question, the three answers as a list (the question stays on the card), the answer posted, the asker's
## reply and the pay. B at the list leaves the thread open. Awaitable; ignored while another flow runs.
func answer_help(thread_id: String) -> void:
	if not _threads.has(thread_id):
		push_error("Help post '%s' has no row in %s" % [thread_id, HELP_TABLE_PATH])
		return
	if not _enter():
		return
	var state := help_state(thread_id)
	if state != "open":
		await Dialogue.say(["community_help_solved" if state == "solved" else "community_help_closed"], _opts())
		await _leave()
		return
	var thread: Dictionary = _threads[thread_id]
	var text: String = thread.text
	var question := Loc.series(text + "_q")
	await Dialogue.say(question, _with(_opts(), SPEAKER_HELP))
	print("[S8] question ", thread_id)
	while true:
		var tried := help_tried(thread_id)
		var remaining: Array[StringName] = []
		for tone in TONES:
			if not tried.has(tone):
				remaining.append(tone)
		print("[S8] answers ", thread_id, " ", remaining.size())
		screen.open(Loc.text(SPEAKER_HELP), _answer_rows(text, String(thread.subject), question, remaining), remaining.size())
		var pick := await screen.wait_pick()
		screen.close()
		if pick < 0 or pick >= remaining.size():
			break  # B: the thread stays open, nothing is spent
		var tone := remaining[pick]
		if await _post_answer(thread_id, thread, tone, not tried.is_empty()):
			break
	await _leave()


func _answer_rows(text: String, subject: String, question: Array, tones: Array[StringName]) -> Array[Dictionary]:
	var asked: Array[String] = []
	for key in question:
		asked.append_array(Loc.text(str(key)).split("\n"))
	var rows: Array[Dictionary] = []
	for tone in tones:
		var card := {"head": Loc.text(subject), "left": asked, "body": Loc.text("%s_a_%s" % [text, tone]).split("\n")}
		rows.append({"label": Loc.text("ui_tone_" + String(tone)), "card": card})
	return rows


## The player posted the answer in `tone`. Pays or marks the try, and tells it. True when the thread is over.
func _post_answer(thread_id: String, thread: Dictionary, tone: StringName, second_try: bool) -> bool:
	var text: String = thread.text
	var right := tone == StringName(String(thread.correct_tone))
	var likes := 0
	var points := 0
	var over := true
	if right:
		var worth_of := help_worth(thread_id, tone, second_try)
		Profile.set_flag(thread_id + DONE_SUFFIX)
		Profile.set_flag(thread_id + SOLVED_SUFFIX)
		points = Profile.add_points(int(worth_of.points))
		likes = Profile.add_likes(int(worth_of.likes))
	else:
		Profile.set_flag(thread_id + TRIED_INFIX + String(tone))
		if second_try:
			Profile.set_flag(thread_id + DONE_SUFFIX)
		else:
			over = false
	Save.autosave()
	print("[S8] help ", thread_id, " ", tone, " ", "right" if right else "wrong", " likes ", likes, " points ", points)
	var opts := _opts()
	await Dialogue.say(["%s_a_%s" % [text, tone]], _with(opts, SPEAKER_PLAYER))
	if right:
		await Dialogue.say(["%s_right" % text], _with(opts, SPEAKER_HELP))
		if tone == StringName(String(thread.asker_tone)):
			await Dialogue.say(["%s_tone_bonus" % text], _with(opts, SPEAKER_HELP))
		if likes > 0:
			await Dialogue.say([Loc.plural("community_paid", likes, {"points": points})], opts)
	else:
		await Dialogue.say(["%s_wrong_%d" % [text, 2 if second_try else 1]], _with(opts, SPEAKER_HELP))
	if over:
		print("[S8] closed ", thread_id)
		helped.emit(thread_id, tone, likes, points)
	return over


# ---- the errands ----

## True when the errand's report has been given and its payout is still owed.
func errand_owed(errand_id: String) -> bool:
	return _errands.has(errand_id) and Profile.has_flag(String(_errands[errand_id].flag)) and not Profile.has_flag(errand_id + PAID_SUFFIX)


## Pays the errand once and returns the real change as `Vector2i(likes, points)`. Pays nothing when it is not owed.
func pay_errand(errand_id: String) -> Vector2i:
	if not errand_owed(errand_id):
		return Vector2i.ZERO
	var row: Dictionary = _errands[errand_id]
	Profile.set_flag(errand_id + PAID_SUFFIX)
	var points := Profile.add_points(Game.const_int(String(row.points)))
	var likes := Profile.add_likes(Game.const_int(String(row.likes)))
	Save.autosave()
	print("[S8] errand ", errand_id, " likes ", likes, " points ", points)
	errand_paid.emit(errand_id, likes, points)
	return Vector2i(likes, points)


## A dialogue has closed: an errand whose report it gave pays now, with the payout box the other actions show.
func _pay_errands() -> void:
	if not is_instance_valid(_overworld):
		return
	for errand_id in _errands:
		if not errand_owed(errand_id) or not _enter():
			continue
		var paid := pay_errand(errand_id)
		await Dialogue.say([Loc.plural("community_paid", paid.x, {"points": paid.y})], _opts())
		_leave()
		return


# ---- a flow's frame ----

## Takes the overworld for a flow that has a list screen. False when something else has it.
func _enter() -> bool:
	if _busy or Dialogue.active or EncounterManager.running:
		return false
	_busy = true
	_overworld.locked = true
	return true


## Gives the overworld back one frame later: a btn_b that closed the list is still "just pressed" in this frame, and Trade
## would read it as a request for the bag.
func _leave() -> void:
	screen.close()
	await get_tree().process_frame
	_busy = false
	if not Dialogue.active:
		_overworld.locked = false


## A dialogue inside a flow ends and `Dialogue` unlocks the overworld; the list may still be up, so lock it again.
func _relock() -> void:
	if _busy and _overworld != null:
		_overworld.locked = true


# ---- the save: how many Gillas paid and in which cycle the last one was ----

func _collect() -> Dictionary:
	return {"daily": daily_count, "daily_cycle": daily_cycle}


func _apply(data: Variant) -> void:
	daily_count = 0
	daily_cycle = 0
	if data is Dictionary:
		daily_count = maxi(int((data as Dictionary).get("daily", 0)), 0)
		daily_cycle = maxi(int((data as Dictionary).get("daily_cycle", 0)), 0)


# ---- helpers ----

## Half up with a hair on top: 70 x 1.05 must not become 73 because the product is 73.49999999999999.
static func _round(value: float) -> int:
	return floori(value + 0.5 + 0.000001)


## The box flips to the top from the same tile row Dialogue uses for a talk (the player's or the target's).
func _opts() -> Dictionary:
	if _overworld == null or _overworld.room == null:
		return {}
	return {"tile_row": _overworld.interact_tile_row}


static func _with(opts: Dictionary, speaker: String) -> Dictionary:
	var merged := opts.duplicate()
	merged["speaker"] = speaker
	return merged
