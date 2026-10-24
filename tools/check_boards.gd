# res://tools/check_boards.gd
extends SceneTree
## Headless check of the used look of the boards and of the clerks behind the counters (level pass). Run:
## godot --headless --fixed-fps 60 --path . --script res://tools/check_boards.gd
## A news board that has paid, a help post that is solved or closed and the Dagens fynd board in a cycle whose Gilla is spent are
## drawn grey and still (`Art.used`, the overworld's `object_used`, answered by `Community.is_used`); a new cycle gives the Dagens
## fynd board back. The five clerks of data/clerks.csv are sprites behind their deal posts, a row into the room. Exits 1 and lists every
## failure; prints "BOARDS CHECK PASS" when all checks hold.

## The five colours a used board is made of: ink, dusk, steel, mist and paper.
const GREY_INDEXES: Array[int] = [0, 1, 2, 3, 4]
const SAVE_PATH := "user://check_boards.json"

var _failures: PackedStringArray = []
var _marks: PackedStringArray = []
var _ow: Node  # Overworld, Community and Market are met at run time: a script run by --script compiles before the autoloads exist
var _community: Node
var _market: Node


func _initialize() -> void:
	await process_frame  # autoload _ready() has run after the first frame
	root.get_node("Audio").persist = false
	root.get_node("Save").path = SAVE_PATH  # a game in a check autosaves: not into the player's own file
	TranslationServer.set_locale("sv")
	_look()
	_marks.append("look")
	await _play()
	_marks.append("play")
	for path in [SAVE_PATH, SAVE_PATH + ".bad", SAVE_PATH + ".tmp"]:
		DirAccess.remove_absolute(path)
	if _marks != PackedStringArray(["look", "play"]):
		_failures.append("a part ended early (marks: %s)" % ", ".join(_marks))
	if _failures.is_empty():
		print("BOARDS CHECK PASS")
		quit(0)
	else:
		for f in _failures:
			printerr("BOARDS CHECK FAIL: ", f)
		quit(1)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)


## `Art.used` on its own: one frame, only the five greys, and not the board the area drew.
func _look() -> void:
	for area in ["S", "M", "D", "G", "K", "O"]:
		for id in ["ov_board_news", "ov_board_help"]:
			var strip := Art.tile(id, area)
			var used := Art.used(id, area)
			_expect(strip.get_width() == 2 * Art.TILE, "%s of %s is two frames" % [id, area])
			_look_of(used, "%s of %s" % [id, area])
			_expect(used.get_image().get_data() != strip.get_image().get_region(Rect2i(Art.TILE, 0, Art.TILE, Art.TILE)).get_data(), "%s of %s is not the board it was" % [id, area])
	_look_of(Art.used("ov_board_fynd", "F"), "ov_board_fynd")
	_expect(Art.used("ov_board_fynd", "F") == Art.used("ov_board_fynd", "F"), "a used look is cached")


func _look_of(texture: Texture2D, what: String) -> void:
	_expect(texture.get_width() == Art.TILE and texture.get_height() == Art.TILE, "%s used: one 16x16 frame" % what)
	var image := texture.get_image()
	var opaque := 0
	for y in Art.TILE:
		for x in Art.TILE:
			var at := image.get_pixel(x, y)
			if at.a == 0.0:
				continue
			opaque += 1
			var index := -1
			for i in Palette.ALL.size():
				if at.is_equal_approx(Palette.ALL[i]):
					index = i
			_expect(index in GREY_INDEXES, "%s used: pixel (%d, %d) is %s, not a grey" % [what, x, y, at.to_html(false)])
	_expect(opaque > 100, "%s used: the board is there (%d pixels)" % [what, opaque])


## The real Main: the boards on the screen, the clerks over the wall and what each event does to them.
func _play() -> void:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(3)
	_ow = main.get_node("ModeHost").get_child(0)
	_community = main.get_node("Community")
	_market = main.get_node("Market")
	var profile := root.get_node("Profile")
	profile.new_game()
	root.get_node("Dialogue").flags = profile.flags
	# Without an owner nothing is used: the overworld's own answer is no.
	_expect(not _community.is_used({"kind": "news", "id": "news_s1"}) and not _community.is_used({"kind": "annons", "id": "annons_m1_1"}), "a fresh game: the news board is not used, and an annonstavla is never")

	# The news board: blinking and in colour until the comment has paid, then grey and still.
	_ow.start("S1", Vector2i(10, 8))
	var news := _sprite_at(Vector2i(15, 1))
	_expect(news != null and news.hframes == 2 and news.texture == Art.tile("ov_board_news", "S"), "S1: the news board is the area's own two frames")
	profile.set_flag("news_s1_done")
	_community.commented.emit("news_s1", &"saklig", 0, 0)
	news = _sprite_at(Vector2i(15, 1))
	_expect(news != null and news.hframes == 1 and news.texture == Art.used("ov_board_news", "S"), "S1: after the comment the news board is used")
	_expect(not _ow._anim_sprites.has(news), "S1: a used board stands still")
	_ow.start("S1", Vector2i(10, 8))
	_expect(_sprite_at(Vector2i(15, 1)).texture == Art.used("ov_board_news", "S"), "S1: entering the thread again draws it used")
	_expect(_sprite_at(Vector2i(9, 4)).texture == Art.npc("stammisen"), "S1: Stammisen is not a board and keeps his sprite")

	# Another room's board is its own: D1's news board is still open.
	_ow.start("D1", Vector2i(10, 8))
	_expect(_sprite_at(Vector2i(17, 1)).texture == Art.tile("ov_board_news", "D"), "D1: its news board is untouched")

	# The help post: open, then solved or closed (the same grey), and a wrong first answer leaves it open.
	_ow.start("MAP", Vector2i(41, 60))
	var help := _sprite_at(Vector2i(41, 59))
	_expect(help != null and help.texture == Art.tile("ov_board_help", "MAP"), "MAP: the help post is open")
	profile.set_flag("help_s2_tried_saklig")
	_community.helped.emit("help_s2", &"saklig", 0, 0)
	_expect(_sprite_at(Vector2i(41, 59)).texture == Art.tile("ov_board_help", "MAP"), "MAP: one wrong answer leaves the help post open")
	profile.set_flag("help_s2_done")
	profile.set_flag("help_s2_solved")
	_community.helped.emit("help_s2", &"snall", 0, 0)
	_expect(_sprite_at(Vector2i(41, 59)).texture == Art.used("ov_board_help", "MAP"), "MAP: a solved help post is used")
	profile.flags.erase("help_s2_solved")
	_expect(_community.help_state("help_s2") == "closed" and _community.is_used({"kind": "help", "id": "help_s2"}), "a closed help post (both answers wrong) is used too")

	# The Dagens fynd board: open, used for the rest of the cycle once a Gilla is spent, and back with the next cycle.
	_ow.start("F1", Vector2i(10, 8))
	_expect(_market.cycle == 1, "entering Fyndtrådar drew the first cycle")
	var fynd := _sprite_at(Vector2i(1, 3))
	_expect(fynd != null and fynd.texture == Art.tile("ov_board_fynd", "F"), "F1: the Dagens fynd board is open")
	_community.daily_cycle = _market.cycle
	_community.liked.emit("c1_x", "legit", 0, 0)
	_expect(_sprite_at(Vector2i(1, 3)).texture == Art.used("ov_board_fynd", "F"), "F1: with the cycle's Gilla spent the board is used")
	_market.start_cycle()
	_expect(_sprite_at(Vector2i(1, 3)).texture == Art.tile("ov_board_fynd", "F"), "F1: a new cycle gives the board back")
	_community.daily_count = root.get_node("Game").const_int("DAILY_MAX_PAYOUTS")
	_community.liked.emit("c2_x", "bargain", 0, 0)
	_expect(_community.daily_state() == "capped" and _sprite_at(Vector2i(1, 3)).texture == Art.used("ov_board_fynd", "F"), "F1: a board that has reached the cap stays used")

	# The clerks: a person behind each of the five deal posts, a row into the room (24 Oct: on the wall row the two on the left were
	# under the HUD band, and Unet's and Webhallon's had none).
	_ow.start("F1", Vector2i(10, 8))
	var clerks := {Vector2i(4, 1): "unet", Vector2i(7, 1): "webhallon", Vector2i(10, 1): "eljatten", Vector2i(13, 1): "inkomplett", Vector2i(16, 1): "netoffnet"}
	for clerk: Vector2i in clerks.keys():
		var sprite := _sprite_at(clerk)
		var name: String = clerks[clerk]
		_expect(sprite != null and sprite.texture == Art.npc(name) and sprite.hframes == 2, "F1 %s: the %s clerk stands behind the counter" % [clerk, name])
		_expect(sprite != null and _ow._anim_sprites.has(sprite), "F1 %s: the clerk idles" % clerk)
		_expect(_ow.room.objects.get(clerk + Vector2i.DOWN, {}).get("id", "") == "deal_" + name, "F1 %s: the %s deal post is the tile in front of the clerk" % [clerk, name])
	_expect(_sprite_at(Vector2i(4, 0)) == null and _sprite_at(Vector2i(10, 0)) == null, "F1: no one stands on the wall row any more")
	_expect(_ow.room.glyph(Vector2i(10, 1)) == "#" and not _ow.room.objects.has(Vector2i(10, 1)), "F1: a clerk's tile is wall that nothing can be talked to on")
	main.queue_free()
	await _frames(2)


## The sprite of the overworld's props, or of its characters (the clerks), that stands on a tile (the first one).
func _sprite_at(tile: Vector2i) -> Sprite2D:
	for child in _ow._props.get_children() + _ow._actors.get_children():
		if child is Sprite2D and (child as Sprite2D).position == Vector2(tile * Art.TILE):
			return child
	return null


func _frames(n: int) -> void:
	for i in n:
		await process_frame
