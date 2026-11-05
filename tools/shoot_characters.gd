# res://tools/shoot_characters.gd
extends SceneTree
## Not in check_all.sh, because it needs a renderer: the pixel half of V1 (docs/GDD-tech.md section 26), which check_characters.gd cannot
## see. It draws the 16x24 stand-in Swec of tools/tall_sprites.gd in the real Overworld and compares the screen with the order the rule
## asks for, pixel for pixel: tiles first, then the characters by the row of their feet. Each case shoots the room twice, with the
## characters hidden and shown, builds the expected picture from the first one and the characters' frames, and fails when the second
## differs in the characters' area; it also fails when the case could not tell the right order from the wrong one (fewer than
## MIN_TELL pixels differ), so a case never passes by showing nothing. Run:
## xvfb-run -a godot --path . --rendering-method gl_compatibility --script res://tools/shoot_characters.gd -- --out=<dir> [--no-hud]
## Every case saves a 4x PNG of the area to <dir> to look at (first frames, as the game draws them). Unless `--no-hud` is given, the
## last part plays `Main` with the HUD and shoots the Swec on the top rows, under the band, and saves those for a look (no assertion).
## Prints "SHOOT CHARACTERS PASS" or every failure.

const TallSprites := preload("res://tools/tall_sprites.gd")
const TILE := 16
const MIN_TELL := 10
const ZOOM := 4

var _out := "user://shots"
var _failures: PackedStringArray = []
var _ow: Node
var _hud := true


func _initialize() -> void:
	await process_frame
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a == "--no-hud":
			_hud = false
	DirAccess.make_dir_recursive_absolute(_out)
	root.get_node("Audio").persist = false
	TranslationServer.set_locale("sv")
	await _draw_order()
	if _hud:
		await _hud_look()
	if _failures.is_empty():
		print("SHOOT CHARACTERS PASS")
		quit(0)
	else:
		for f in _failures:
			printerr("SHOOT CHARACTERS FAIL: ", f)
		quit(1)


# ---- the draw order, against the rule ----

func _draw_order() -> void:
	TallSprites.install(["stammisen"])  # a 24 px Stammisen and the 24 px Swec
	# S1: the post block (4,3) to (5,4), Stammisen (9,4)
	await _case("front_of_prop", "S1", Vector2i(4, 5), Vector2i.UP, false)
	await _case("behind_prop", "S1", Vector2i(4, 2), Vector2i.DOWN, false)
	await _case("npc_in_front_of_swec", "S1", Vector2i(9, 3), Vector2i.DOWN, true)
	await _case("swec_in_front_of_npc", "S1", Vector2i(9, 5), Vector2i.UP, true)
	TallSprites.uninstall()
	TallSprites.install([], ["stammisen"])  # a 16 px Stammisen (the real files are 24 px since A3) beside the 24 px Swec
	await _case("swec_in_front_of_16px_npc", "S1", Vector2i(9, 5), Vector2i.UP, true)
	await _case("swec_behind_16px_npc", "S1", Vector2i(9, 3), Vector2i.DOWN, false)
	TallSprites.uninstall()
	_ow.queue_free()
	await process_frame


## One case. `pair` says the Swec's sprite and an NPC's overlap, so the order of the two is told apart from the wrong one.
func _case(name: String, room: String, tile: Vector2i, face: Vector2i, pair: bool) -> void:
	if _ow != null:
		_ow.queue_free()
		await process_frame
	_ow = (load("res://scenes/modes/overworld.tscn") as PackedScene).instantiate()
	_ow.object_present = Callable(load("res://scripts/hack_act.gd"), "present")  # the hack act's people only while it runs (1.4.0)
	root.add_child(_ow)
	_ow.set_process(false)  # nothing animates: a board's frame or an NPC's idle cannot differ between the two shots
	await process_frame
	_ow.start(room, tile, face)
	_ow.get_node("World/Prompt").visible = false  # no prompt in the picture (that is check_characters.gd's)
	var player: Sprite2D = _ow.get_node("World/Actors/Player")
	var actors: Node2D = _ow.get_node("World/Actors")
	var people: Array[Sprite2D] = [player]
	for sprite: Sprite2D in _ow._npc_sprites:
		people.append(sprite)
	actors.visible = false
	var bare := await _shot()
	actors.visible = true
	var shown := await _shot()
	# the rule: the one whose feet are on the lower row is in front
	people.sort_custom(func(a: Sprite2D, b: Sprite2D) -> bool: return a.position.y < b.position.y)
	var expected := _composite(bare, people)
	var reversed := people.duplicate()
	reversed.reverse()
	var wrong := _composite(bare, reversed)
	var area := Rect2i()
	for sprite in people:
		area = _rect(sprite) if area.size == Vector2i.ZERO else area.merge(_rect(sprite))
	var seen := 0
	var tell := 0
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			if shown.get_pixel(x, y) != expected.get_pixel(x, y):
				seen += 1
			if expected.get_pixel(x, y) != wrong.get_pixel(x, y):
				tell += 1
	var head := _rect(player)
	head.size.y = int(-player.offset.y)  # the part of the Swec that is in the tile above
	var head_shown := 0
	for y in range(head.position.y, head.end.y):
		for x in range(head.position.x, head.end.x):
			head_shown += 1 if expected.get_pixel(x, y) != bare.get_pixel(x, y) else 0
	_expect(seen == 0, "%s: the screen is the rule's picture (%d pixels differ)" % [name, seen])
	_expect(not pair or tell >= MIN_TELL, "%s: the case tells the right order from the wrong (%d pixels)" % [name, tell])
	_expect(head_shown >= MIN_TELL, "%s: the head in the tile above is in the picture (%d pixels)" % [name, head_shown])
	print("%s %s: %d differ, %d tell the order, %d head pixels" % ["ok  " if seen == 0 and (not pair or tell >= MIN_TELL) and head_shown >= MIN_TELL else "FAIL", name, seen, tell, head_shown])
	_save(shown, area.grow(TILE), name)


## The rectangle on screen that a character's frame covers.
func _rect(sprite: Sprite2D) -> Rect2i:
	return Rect2i(Vector2i(sprite.global_position + sprite.offset), Vector2i(TILE, sprite.texture.get_height()))


## `bare` with the characters' current frames laid over it, in the order given (the last is in front).
func _composite(bare: Image, order: Array[Sprite2D]) -> Image:
	var image := bare.duplicate()
	for sprite in order:
		var frame := sprite.texture.get_image().get_region(Rect2i(sprite.frame * TILE, 0, TILE, sprite.texture.get_height()))
		if sprite.flip_h:
			frame.flip_x()
		image.blend_rect(frame, Rect2i(Vector2i.ZERO, frame.get_size()), _rect(sprite).position)
	return image


func _shot() -> Image:
	for i in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	return root.get_viewport().get_texture().get_image()


func _save(image: Image, area: Rect2i, name: String) -> void:
	var crop := image.get_region(area.intersection(Rect2i(Vector2i.ZERO, image.get_size())))
	crop.resize(crop.get_width() * ZOOM, crop.get_height() * ZOOM, Image.INTERPOLATE_NEAREST)
	crop.save_png("%s/%s.png" % [_out, name])


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)


# ---- the HUD band over a head on the top rows: looked at, not asserted ----

func _hud_look() -> void:
	if _ow != null:
		_ow.queue_free()
		_ow = null
		await process_frame
	TallSprites.install()
	root.get_node("Save").path = "user://shoot_characters.json"
	for path in ["user://shoot_characters.json", "user://shoot_characters.json.bad", "user://shoot_characters.json.tmp"]:
		DirAccess.remove_absolute(path)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.show_title = false
	root.add_child(main)
	for i in 60:
		await process_frame
	root.get_node("Profile").set_flag("seen_marknad_rules")
	var world: Node = get_first_node_in_group(&"overworld")
	for spec in [["S1", Vector2i(5, 1)], ["S1", Vector2i(10, 1)], ["S1", Vector2i(3, 9)], ["M1", Vector2i(5, 1)]]:
		world.start(spec[0], spec[1], Vector2i.DOWN)
		var until := Time.get_ticks_msec() + 4500  # the title banner and the toasts go first
		while Time.get_ticks_msec() < until:
			await process_frame
		var image := await _shot()
		image.save_png("%s/hud_%s_%d_%d_full.png" % [_out, spec[0], spec[1].x, spec[1].y])
		_save(image, Rect2i(0, 0, 192, 80), "hud_%s_%d_%d" % [spec[0], spec[1].x, spec[1].y])
	TallSprites.uninstall()
	for path in ["user://shoot_characters.json", "user://shoot_characters.json.bad", "user://shoot_characters.json.tmp"]:
		DirAccess.remove_absolute(path)
	main.queue_free()
	await process_frame
