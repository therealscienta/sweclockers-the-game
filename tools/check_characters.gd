# res://tools/check_characters.gd
extends SceneTree
## Headless check of V1, characters at 16x24 (docs/GDD-tech.md section 26). Run:
## godot --headless --fixed-fps 60 --path . --script res://tools/check_characters.gd   (`-- strips`, `place`, `engine` or `hud` runs one part)
## Part `strips` holds every overworld character file (`spr_player_swec_ov_*`, `spr_player_swec_ride_*`, `spr_npc_*`; not the 64x64 battle
## strips or the dormant stage strips) to a width that is a multiple of 16 and a height of 16 or 24, with an opaque pixel on the bottom row,
## the feet, of every idle frame, of every frame of the Turbostolen's roll strips (V8: the casters) and of the first frame of every walk
## strip. Part `place` is `Art.stand` and `Art.rise` on 16 and 24 px frames. Part
## `engine` plays the real Overworld with the 16x24 stand-in Swec of tools/tall_sprites.gd: the feet of every character are on the bottom
## edge of their tile whatever the frame's height, the characters are sprites of the y-sorted Actors node above the props, a mixed 16 and
## 24 px screen holds, the A prompt sits above the head of what it points at, the effects aim at the middle of the 24 px sprite, and the
## Moderator stands like the rest, 16x24 since the cohesion pass of 23 Oct. Part `hud` plays `Main`: the band and the status plate fade while a 24 px head is under
## them and not for a 16 px frame (a first-frame screenshot showed the band hiding the head on the top row). What is drawn, and in which
## order, is shoot_characters.gd's to say (it needs a display).
## Prints "CHARACTERS CHECK PASS" (exit 0), or every failure (exit 1).

const TallSprites := preload("res://tools/tall_sprites.gd")
const PARTS: Array[String] = ["strips", "place", "engine", "hud"]
const SAVE_PATH := "user://check_characters.json"
const DIR := "res://assets/characters/"
const TILE := 16

var _failures: PackedStringArray = []
var _marks: Array[String] = []
var _ow: Node  # the Overworld and the Moderator use autoloads: a --script file compiles before they exist, so they are met at run time


func _initialize() -> void:
	await process_frame  # autoload _ready() has run after the first frame
	TranslationServer.set_locale("sv")
	var wanted: Array[String] = PARTS.duplicate()
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		wanted = [args[0]]
	if "strips" in wanted:
		_strips()
		_marks.append("strips")
	if "place" in wanted:
		_place()
		_marks.append("place")
	if "engine" in wanted:
		await _engine()
		_marks.append("engine")
	if "hud" in wanted:
		await _hud()
		_marks.append("hud")
	if _marks != wanted:
		_failures.append("a part ended early (marks: %s)" % ", ".join(_marks))
	if _failures.is_empty():
		print("CHARACTERS CHECK PASS")
		quit(0)
	else:
		for f in _failures:
			printerr("CHARACTERS CHECK FAIL: ", f)
		quit(1)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)


# ---- part 1: the files ----

func _strips() -> void:
	var seen := 0
	var rode := 0
	for file in DirAccess.get_files_at(DIR):
		if not file.ends_with(".png") or not (file.begins_with("spr_player_swec_ov_") or file.begins_with("spr_player_swec_ride_") or file.begins_with("spr_npc_")):
			continue
		if file.begins_with("spr_player_swec_ride_"):
			rode += 1
		else:
			seen += 1
		var texture := load(DIR + file) as Texture2D
		_expect(texture != null, "%s loads" % file)
		if texture == null:
			continue
		var w := texture.get_width()
		var h := texture.get_height()
		_expect(w % TILE == 0 and h in [16, 24], "%s: frames are 16 wide and 16 or 24 tall (%dx%d)" % [file, w, h])
		var image := texture.get_image()
		var frames := maxi(w / TILE, 1)
		# the feet: every idle frame stands on the bottom row, a walk strip's first frame does, and every frame of a roll strip (the casters)
		var checked := frames if file.contains("_idle") or file.contains("_roll_") else (1 if file.contains("_walk_") else 0)
		for frame in checked:
			var feet := false
			for x in TILE:
				feet = feet or image.get_pixel(frame * TILE + x, h - 1).a > 0.0
			_expect(feet, "%s: frame %d has a pixel on the bottom row" % [file, frame])
	_expect(seen == 34, "the 34 overworld strips were found: 6 of the Swec, 16 NPCs (8 painted in A3, 8 drawn in A6), 6 of the Moderator (his walk and the hack act's idle) and 6 of the hack act (a fake moderator's 5, Grindvakten's monitor) (%d)" % seen)
	_expect(rode == 6, "and the 6 strips of the Swec on the Turbostolen (%d)" % rode)


# ---- part 2: the helper ----

func _place() -> void:
	var low := _blank(TILE * 2, 16)
	var tall := _blank(TILE * 4, 24)
	_expect(Art.rise(low) == 0 and Art.rise(tall) == 8 and Art.rise(null) == 0, "a 16 px frame rises 0 and a 24 px one 8")
	var sprite := Sprite2D.new()
	sprite.position = Vector2(5 * TILE, 7 * TILE)
	Art.stand(sprite, low)
	_expect(sprite.hframes == 2 and sprite.offset == Vector2.ZERO and not sprite.centered, "a 16 px strip sits on its tile as it did")
	Art.stand(sprite, tall)
	_expect(sprite.hframes == 4 and sprite.offset == Vector2(0, -8) and not sprite.centered, "a 24 px strip reaches 8 px into the tile above")
	_expect(sprite.position.y + sprite.offset.y + tall.get_height() == 8 * TILE, "and its feet stay on the bottom edge of its tile")
	_expect(sprite.position == Vector2(5 * TILE, 7 * TILE), "the node stays at the tile's top left, the sort key of its row")
	Art.stand(sprite, low)
	_expect(sprite.offset == Vector2.ZERO, "going back to a 16 px strip takes the rise away")
	Art.stand(sprite, tall, true)
	_expect(sprite.region_enabled and sprite.region_rect == Rect2(0, 0, TILE * 4, TILE) and sprite.offset == Vector2.ZERO and sprite.hframes == 4, "a bust shows the top 16 rows of every frame, on the tile")
	Art.stand(sprite, tall)
	_expect(not sprite.region_enabled and sprite.offset == Vector2(0, -8), "and a whole 24 px frame after it is whole again")
	sprite.free()
	var stand_in := TallSprites.player_strips()
	_expect(stand_in.size() == 6 and (stand_in["walk_d"] as Texture2D).get_size() == Vector2(TILE * 4, 24) and (stand_in["idle_r"] as Texture2D).get_size() == Vector2(TILE, 24), "the stand-in Swec has the six strips at 16x24")
	for anim: String in stand_in:
		var image := (stand_in[anim] as Texture2D).get_image()
		var feet := false
		for x in TILE:
			feet = feet or image.get_pixel(x, 23).a > 0.0
		_expect(feet, "the stand-in %s has its feet on the bottom row of the first frame" % anim)


func _blank(w: int, h: int) -> Texture2D:
	return ImageTexture.create_from_image(Image.create_empty(w, h, false, Image.FORMAT_RGBA8))


# ---- part 3: the engine ----

func _world() -> void:
	if _ow != null:
		_ow.queue_free()
		await process_frame
	_ow = (load("res://scenes/modes/overworld.tscn") as PackedScene).instantiate()
	_ow.object_present = Callable(load("res://scripts/hack_act.gd"), "present")  # the hack act's people only while it runs (1.4.0)
	root.add_child(_ow)
	await process_frame


## The sprite of a character (a child of Actors) standing on a tile.
func _actor_on(tile: Vector2i) -> Sprite2D:
	for child in _ow.get_node("World/Actors").get_children():
		if child is Sprite2D and (child as Sprite2D).position == Vector2(tile * TILE) and child != _ow.get_node("World/Actors/Player"):
			return child
	return null


## Where the bottom edge of a character's frame is on its sprite's own tile: the tile's bottom edge when the feet stand on it.
func _feet(sprite: Sprite2D) -> float:
	return sprite.position.y + sprite.offset.y + sprite.texture.get_height()


func _engine() -> void:
	TallSprites.install(["stammisen"])
	await _world()
	var actors: Node2D = _ow.get_node("World/Actors")
	var props: Node = _ow.get_node("World/Props")
	var prompt: Sprite2D = _ow.get_node("World/Prompt")
	var player: Sprite2D = _ow.get_node("World/Actors/Player")
	var world: Node = _ow.get_node("World")
	_expect(actors.y_sort_enabled and not world.y_sort_enabled and props.get_index() < actors.get_index() and actors.get_index() < prompt.get_index(), "the characters are in a y-sorted node above the props and below the prompt")
	# S1: Stammisen at (9, 4), the news board at (15, 1)
	_ow.start("S1", Vector2i(9, 5), Vector2i.UP)
	await process_frame
	var stammisen := _actor_on(Vector2i(9, 4))
	_expect(stammisen != null and props.get_children().find(stammisen) < 0, "an NPC is a character of Actors, not a prop")
	_expect(player.texture.get_height() == 24 and player.offset == Vector2(0, -8) and player.hframes == 1, "the stand-in Swec is drawn 24 px tall, 8 px into the tile above")
	_expect(stammisen != null and stammisen.texture.get_height() == 24 and stammisen.offset == Vector2(0, -8) and stammisen.hframes == 2, "a 24 px NPC too, with its two idle frames")
	for sprite: Sprite2D in [player, stammisen]:
		_expect(sprite != null and _feet(sprite) == float(sprite.position.y + TILE), "the feet are on the bottom edge of the tile")
	_expect(player.position == Vector2(9 * TILE, 5 * TILE) and stammisen.position == Vector2(9 * TILE, 4 * TILE), "both stand at their tile's top left, so their y is the row of their feet")
	_expect(is_equal_approx(_ow.player_center().y, player.global_position.y + 4.0) and is_equal_approx(_ow.player_center().x, player.global_position.x + 8.0), "the effects aim at the middle of a 24 px sprite, 4 px above the middle of the tile")
	_expect(_ow.interact_tile_row == 5, "interact_tile_row is still a tile row (the row the player stands on or faces, whichever is lower)")
	# the A prompt: above the head of the 24 px Stammisen, and above a 16 px board
	_expect(prompt.visible and prompt.position == Vector2(9 * TILE, 4 * TILE - 12 - 8), "the prompt is 12 px above the head of a 24 px NPC (%s)" % str(prompt.position))
	_ow.start("S1", Vector2i(15, 2), Vector2i.UP)
	await process_frame
	_expect(prompt.visible and prompt.position == Vector2(15 * TILE, 1 * TILE - 12), "and 12 px above a board's tile (%s)" % str(prompt.position))
	# every direction and a walk: the rise follows the strip
	for face in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
		_ow.start("S1", Vector2i(5, 8), face)
		await process_frame
		_expect(player.texture.get_height() == 24 and player.offset.y == -8.0 and _feet(player) == player.position.y + TILE, "facing %s the feet are on the tile" % str(face))
		_expect(player.flip_h == (face == Vector2i.LEFT), "west is the east strip flipped")
	Input.action_press(&"btn_right")
	var steps := 0
	while not _ow.is_moving() and steps < 30:
		steps += 1
		await process_frame
	_expect(_ow.is_moving() and player.texture.get_width() == TILE * 4 and player.hframes == 4 and player.offset.y == -8.0, "a walking step draws the 4 frame strip at 24 px")
	_expect(_feet(player) == player.position.y + TILE and player.position == player.position.round(), "mid-step the feet are on the tile row, on whole pixels")
	Input.action_release(&"btn_right")
	for i in 40:
		await process_frame
	# a mixed screen: a 16 px Stammisen (a stand-in: the real files are 24 px since A3) beside the 24 px Swec
	TallSprites.uninstall()
	TallSprites.install([], ["stammisen"])
	await _world()
	_ow.start("S1", Vector2i(9, 5), Vector2i.UP)
	await process_frame
	var low := _actor_on(Vector2i(9, 4))
	player = _ow.get_node("World/Actors/Player")
	prompt = _ow.get_node("World/Prompt")
	_expect(low != null and low.texture.get_height() == 16 and low.offset == Vector2.ZERO and player.texture.get_height() == 24, "a 16 px NPC stands beside the 24 px Swec on one screen")
	_expect(prompt.visible and prompt.position == Vector2(9 * TILE, 4 * TILE - 12), "the prompt over a 16 px NPC is where it was (%s)" % str(prompt.position))
	_expect(low != null and _feet(low) == low.position.y + TILE and _feet(player) == player.position.y + TILE, "both have their feet on the tile")
	# F1's clerks are characters too
	_ow.start("F1")
	await process_frame
	_expect([4, 7, 10, 13, 16].all(func(x: int) -> bool: return _actor_on(Vector2i(x, 1)) != null), "the five clerks of F1 are characters of Actors")
	var clerk := _actor_on(Vector2i(4, 1))
	_expect(clerk != null and clerk.region_enabled and clerk.region_rect.size == Vector2(clerk.texture.get_width(), TILE) and clerk.offset == Vector2.ZERO and clerk.hframes == 2, "a clerk behind a counter is shown from the waist up (%s)" % str(clerk.region_rect if clerk != null else "-"))
	_expect(clerk != null and clerk.global_position.y >= 16.0, "and stands a row into the room, under the HUD band (16 px), not behind it (%s)" % str(clerk.global_position if clerk != null else "-"))
	_ow.start("S1")
	await process_frame
	_ow.start("S1")
	await process_frame
	var people := 0
	for child in _ow.get_node("World/Actors").get_children():
		people += 1 if child is Sprite2D else 0
	_expect(people == 2, "a room entered twice holds the player and its one NPC, no leftovers (%d)" % people)
	# the real Swec files (A1), 16x24 like the stand-in
	TallSprites.uninstall()
	await _world()
	_ow.start("S1", Vector2i(9, 5), Vector2i.UP)
	await process_frame
	player = _ow.get_node("World/Actors/Player")
	_expect(player.texture.get_height() == 24 and player.offset == Vector2(0, -8) and player.position == Vector2(9 * TILE, 5 * TILE), "the redrawn files are 24 px tall: the real Swec stands at his tile's top left, 8 px into the tile above")
	_expect(_ow.player_center() == player.global_position + Vector2(8, 4), "and the effects aim at the middle of the sprite")
	# the Moderator: 16x24 like every other character since the cohesion pass, and sorted with the rest
	TallSprites.install()
	_ow.derail_warned = func() -> bool: return true
	var map_doors: Dictionary = RoomData.load_all()["MAP"].doors
	var front := Vector2i(-1, -1)  # O1's front door on the map: a derail door
	for door_tile: Vector2i in map_doors:
		if map_doors[door_tile].kind == "derail" and map_doors[door_tile].to == "O1":
			front = door_tile
	_ow.start("MAP", front + Vector2i.DOWN, Vector2i.UP)
	_ow._derail_door = _ow.room.doors[front]
	_ow._derail_tile = front
	await _ow.throw_out()
	var him: Sprite2D = _ow.chase
	_expect(him != null and _ow.chasing, "the Moderator chases (the throw-out works with the 24 px Swec)")
	if him != null:
		_expect(him.get_parent() == _ow.get_node("World/Actors"), "he is a character of Actors")
		_expect(him.texture.get_height() == 24 and him.offset == Vector2(0, -8) and him.position == Vector2(him.get("tile") * TILE), "he is 16x24 at his tile's top left, 8 px into the tile above, like the Swec")
		_expect(him.get_index() > _ow.get_node("World/Actors/Player").get_index(), "and on the player's own tile he is drawn over them, as he was")
		for anim in ["walk_d", "walk_u", "walk_l", "walk_r", "swing"]:
			_expect(Art.moderator(anim).get_height() == 24, "his %s strip is 24 px tall" % anim)
	TallSprites.uninstall()
	_ow.queue_free()
	await process_frame


# ---- part 4: the HUD ----

func _hud() -> void:
	root.get_node("Audio").persist = false
	root.get_node("Save").path = SAVE_PATH  # a game in a check autosaves: not into the player's own file
	_remove_saves()
	TallSprites.install()
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(2)
	var ow: Node = main.get_node("ModeHost").get_child(0)
	var hud: Control = main.get_node("Ui/Hud")
	var low: float = hud.HEAD_ALPHA
	# S1: the band sits at the top left, over the wall row, and the player's head over it on the row below
	ow.start("S1", Vector2i(5, 1), Vector2i.DOWN)
	await _frames(30)
	_expect(hud._band.position == Vector2(0, 2) and ow.player_rect() == Rect2(80, 10, 16, 24), "a 24 px Swec on row 1 reaches 8 px under the band (%s)" % str(ow.player_rect()))
	_expect(is_equal_approx(hud._band.modulate.a, low), "so the band fades (%f)" % hud._band.modulate.a)
	ow.start("S1", Vector2i(10, 1), Vector2i.DOWN)
	await _frames(30)
	_expect(is_equal_approx(hud._band.modulate.a, 1.0), "and it is back when the Swec is clear of its 10 columns (%f)" % hud._band.modulate.a)
	ow.start("S1", Vector2i(5, 2), Vector2i.DOWN)
	await _frames(30)
	_expect(is_equal_approx(hud._band.modulate.a, 1.0), "a head that stops at the band's edge leaves it alone, and so does row 2 (%s)" % str(ow.player_rect()))
	# the fade is a fade, not a cut
	ow.start("S1", Vector2i(5, 1), Vector2i.DOWN)
	await _frames(2)
	_expect(hud._band.modulate.a < 1.0 and hud._band.modulate.a > low, "it takes a few frames (%f after two)" % hud._band.modulate.a)
	# the status plate, when it is the top one: a room with a door in the top row of the band's span puts the band at the bottom (no room
	# of today has one, so S1's top row gets one for the length of this part)
	ow.start("S1", Vector2i(5, 8), Vector2i.DOWN)
	await _frames(30)
	var top: String = ow.room.grid[0]
	ow.room.grid[0] = "#.#" + top.substr(3)
	hud.place_for(ow.room)
	_expect(hud._status_on_top and hud._band.position.y == 162.0, "with a gap in the top row the band is at the bottom and the plate on top")
	hud.show_notice("Test")
	await _frames(2)
	var plate: Rect2 = hud._status.get_global_rect()
	ow.start("S1", Vector2i(int(plate.position.x / TILE) + 1, 1), Vector2i.DOWN)
	await _frames(30)
	_expect(hud._status.visible and plate.position.y == 2.0 and ow.player_rect().intersects(hud._status.get_global_rect()), "a Swec on row 1 is under the plate on the top row (%s, %s)" % [str(ow.player_rect()), str(hud._status.get_global_rect())])
	_expect(is_equal_approx(hud._status.modulate.a, low) and is_equal_approx(hud._band.modulate.a, 1.0), "the plate fades and the band, at the bottom, does not (%f, %f)" % [hud._status.modulate.a, hud._band.modulate.a])
	ow.room.grid[0] = top
	hud.place_for(ow.room)
	# the real Swec files, 16x24 like the stand-in: the band fades the same
	TallSprites.uninstall()
	ow.start("S1", Vector2i(5, 1), Vector2i.DOWN)
	await _frames(30)
	_expect(ow.player_rect() == Rect2(80, 10, 16, 24) and is_equal_approx(hud._band.modulate.a, low), "the real Swec on row 1 reaches under the band and fades it (%s)" % str(ow.player_rect()))
	_remove_saves()
	main.queue_free()
	await process_frame


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _remove_saves() -> void:
	for path in [SAVE_PATH, SAVE_PATH + ".bad", SAVE_PATH + ".tmp"]:
		DirAccess.remove_absolute(path)
