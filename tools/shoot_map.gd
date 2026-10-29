# res://tools/shoot_map.gd
extends SceneTree
## Not a check: draws the whole world map (`MAP`) as the engine draws it, in one picture, so a front, a lot or a board can be judged in
## the first frame of the real game. The player (hidden, with the interact prompt) is walked over the map in screen-sized steps, the camera follows, and each shot
## is put at its camera offset; the result is the map at 1x, 16 px a tile.
## Needs a renderer: xvfb-run -a godot --path . --rendering-method gl_compatibility --script res://tools/shoot_map.gd -- --out=<png>
## [--data=<folder>] [--rect=<col>,<row>,<w>,<h>] [--act] where the rectangle is in tiles and crops the picture, and --act draws the map
## while the hack act runs (1.4.0: the fake moderators at the roads into the towns).

var _out := "user://map.png"
var _data := RoomData.DATA
var _rect := Rect2i()


func _initialize() -> void:
	await process_frame
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--data="):
			_data = a.substr(7)
		elif a.begins_with("--rect="):
			var p := a.substr(7).split(",")
			_rect = Rect2i(int(p[0]), int(p[1]), int(p[2]), int(p[3]))
		elif a == "--act":
			root.get_node("Profile").set_flag("hack_on")
	root.get_node("Audio").persist = false
	TranslationServer.set_locale("sv")
	var ow: Node = (load("res://scenes/modes/overworld.tscn") as PackedScene).instantiate()
	ow.data_dir = _data
	ow.object_present = Callable(load("res://scripts/hack_act.gd"), "present")  # the hack act's people only while it runs (1.4.0)
	root.add_child(ow)
	await process_frame
	await process_frame
	ow.start(RoomData.WORLD, Vector2i(9, 5), Vector2i.UP)
	await process_frame
	ow.get_node("World/Actors/Player").visible = false
	ow.get_node("World/Prompt").visible = false
	var size: Vector2i = ow.room.pixel_size()
	var whole := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	var view := Vector2i(RoomData.COLS, RoomData.ROWS) * RoomData.TILE
	var first := Vector2i.ZERO
	var last := size
	if _rect.size != Vector2i.ZERO:
		first = _rect.position * RoomData.TILE
		last = (_rect.position + _rect.size) * RoomData.TILE
	var y := first.y
	while y < last.y:
		var x := first.x
		while x < last.x:
			ow.tile = Vector2i(x, y) / RoomData.TILE + Vector2i(RoomData.FOLLOW_COL, RoomData.FOLLOW_ROW)
			await process_frame
			await RenderingServer.frame_post_draw
			var shot := root.get_viewport().get_texture().get_image()
			shot.convert(Image.FORMAT_RGBA8)
			whole.blit_rect(shot, Rect2i(Vector2i(ow._world_home), view), ow.camera)
			x += view.x
		y += view.y
	if _rect.size != Vector2i.ZERO:
		whole = whole.get_region(Rect2i(first, last - first))
	DirAccess.make_dir_recursive_absolute(_out.get_base_dir())
	whole.save_png(_out)
	print("wrote ", _out, " ", whole.get_size())
	quit(0)
