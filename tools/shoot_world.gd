# res://tools/shoot_world.gd
extends SceneTree
## Not a check: takes screenshots of an overworld room or a boss stage in the real engine, so a sprite can be judged at the
## size the player sees it. Needs a renderer: xvfb-run -a godot --path . --rendering-method gl_compatibility
## --script res://tools/shoot_world.gd -- --out=<dir> [--data=<folder>] <spec> [spec ...]
## `--data=res://tools/fixtures/houses/` reads the rooms of a check's fixture instead of data/, so a new kind of room can be looked at
## in its first frame; it applies to the `room` specs.
## A spec is `room:<id>:<tile x>:<tile y>:<name>` (the Overworld alone, the mascot facing up) or `stage:<id>:<tile x>:<tile y>:<name>`
## (the mascot is put on that tile and the camera follows). Each spec writes `<name>_a.png` to `_d.png`, a sixth of a second
## apart, so the frames of a 2 fps idle, a 6 fps ripple and an 8 fps crawl all differ between shots. The shots are the 320x180
## frame at 1x.

var _out := "user://shots"
var _data := RoomData.DATA


func _initialize() -> void:
	await process_frame
	var specs: Array[String] = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--data="):
			_data = a.substr(7)
		else:
			specs.append(a)
	DirAccess.make_dir_recursive_absolute(_out)
	root.get_node("Audio").persist = false
	TranslationServer.set_locale("sv")
	for spec in specs:
		var p := spec.split(":")
		var tile := Vector2i(int(p[2]), int(p[3]))
		if p[0] == "room":
			await _room(p[1], tile, p[4])
		elif p[0] == "stage":
			await _stage(p[1], tile, p[4])
		else:
			push_error("unknown spec " + spec)
	quit(0)


func _room(id: String, tile: Vector2i, shot_name: String) -> void:
	var ow: Node = (load("res://scenes/modes/overworld.tscn") as PackedScene).instantiate()
	ow.data_dir = _data
	ow.object_present = Callable(load("res://scripts/hack_act.gd"), "present")  # the hack act's people only while it runs (1.4.0)
	root.add_child(ow)
	await process_frame
	await process_frame
	ow.start(id, tile, Vector2i.UP)
	await _wait(0.3)
	await _shots(shot_name)
	ow.queue_free()
	await process_frame


func _stage(id: String, tile: Vector2i, shot_name: String) -> void:
	var st: Node = (load("res://scenes/modes/stage.tscn") as PackedScene).instantiate()
	root.add_child(st)
	st.begin({"stage_id": id, "seed": 5, "max_hp": 100})
	await _wait(2.0)  # the "Kör!" bark and the go phase
	st.player.place_at(tile)
	st._snap_camera()
	await _wait(0.1)
	await _shots(shot_name)
	st.queue_free()
	await process_frame


func _shots(shot_name: String) -> void:
	for suffix in ["_a", "_b", "_c", "_d"]:
		await _shot(shot_name + suffix)
		await _wait(0.17)


func _wait(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [_out, shot_name])
