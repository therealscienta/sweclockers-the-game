# res://scripts/community.gd
class_name Community
extends Node
## Community actions (S8, docs/GDD-tech.md section 13): the things a member does on the forum to earn Likes and Points
## without a fight. Today that is the news comment; Dagens fynd and forum help join here.
##
## A news board is an overworld object of kind "news" (data/objects.csv). Interacting with one reads its article from
## the text boxes (the headline first, the headline is the hint), offers the three tones, shows the player's comment and
## the community's reaction, and pays out through `Profile`. The tone that fits the article is `best_tone` in
## data/news.csv. A board pays once: the answer is final, also the one that costs Likes. The flag `<board id>_done` in
## the profile's flags is the record (the save already carries flags), and the NPC table asks it (`news_s1_done`).
##
## Like the EncounterManager and Session this is a listener on the overworld's `interacted(target_id, kind)`; the
## overworld knows nothing of Likes. Main adds one next to Session. Dialogue is the whole UI.

## A comment was posted and paid. `likes` is the real change (negative when it cost Likes), `points` what was added.
signal commented(board_id: String, tone: StringName, likes: int, points: int)

const TABLE_PATH := "res://data/news.csv"
const SPEAKER_BOARD := "thread_obj_news"
const SPEAKER_PLAYER := "ui_player_name"
const DONE_SUFFIX := "_done"

var _boards: Dictionary[String, Dictionary] = {}
var _overworld: Overworld
var _busy := false


## Starts listening to `world`.
func begin(world: Overworld) -> void:
	_overworld = world
	_boards.clear()
	for row in CsvTable.rows(TABLE_PATH):
		_boards[String(row.id)] = row
	world.interacted.connect(_on_interacted)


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
		push_error("News board '%s' has no row in %s" % [board_id, TABLE_PATH])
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
		return  # refused: another text was showing, nothing was asked and nothing is paid
	# Paid before the comment is shown, so a tab closed in the middle of the reaction keeps what was earned.
	var worth_of := worth(board_id, tone)
	Profile.set_flag(board_id + DONE_SUFFIX)
	var points := Profile.add_points(int(worth_of.points))
	var likes := Profile.add_likes(int(worth_of.likes) - int(worth_of.penalty))
	print("[S8] news ", board_id, " ", tone, " likes ", likes, " points ", points)
	await Dialogue.say(["%s_reply_%s" % [text, tone]], _with(opts, SPEAKER_PLAYER))
	await Dialogue.say(["%s_react_%s" % [text, tone]], opts)
	if likes > 0:
		await Dialogue.say([Loc.plural("community_news_paid", likes, {"points": points})], opts)
	elif likes < 0:
		await Dialogue.say([Loc.plural("community_news_lost", -likes)], opts)
	print("[S8] closed ", board_id)
	commented.emit(board_id, tone, likes, points)


func _on_interacted(target_id: String, kind: String) -> void:
	if kind == "news":
		await comment_on(target_id)


## The box flips to the top from the same tile row Dialogue uses for a talk (the player's or the target's).
func _opts() -> Dictionary:
	if _overworld == null or _overworld.room == null:
		return {}
	return {"tile_row": maxi(_overworld.tile.y, _overworld.tile.y + _overworld.facing.y)}


static func _with(opts: Dictionary, speaker: String) -> Dictionary:
	var merged := opts.duplicate()
	merged["speaker"] = speaker
	return merged
