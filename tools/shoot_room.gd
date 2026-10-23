# res://tools/shoot_room.gd
extends SceneTree
## Not a check: takes screenshots of overworld rooms in the real engine (the Main scene, so the HUD, objects and the player are as in
## the game). Needs a renderer: xvfb-run -a godot --path . --rendering-method gl_compatibility --script res://tools/shoot_room.gd -- --out=<dir> <room[@col,row]> ...
## Each room is entered at its start, or at `col,row`, faces down and is shot once the objects have drawn. A room can carry flags
## to look at a later state: `S1+news_s1_done` sets the flag first (the board then shows the look of a used one), and
## `F1+fynd_used` spends this cycle's Gilla. `--wait=<sec>` waits longer before each shot: 11 s lets the first quest's toast go too,
## which a shot of a room's art wants.

## Long enough for the room's title banner and the "Sparat." toast to go.
const WAIT_SEC := 5.0
const SAVE_PATH := "user://shoot_room.json"

var _out := "user://shots"
var _wait_sec := WAIT_SEC


func _initialize() -> void:
	await process_frame
	var specs: Array[String] = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--wait="):
			_wait_sec = float(a.substr(7))
		else:
			specs.append(a)
	if specs.is_empty():
		specs = ["M1", "M2", "F1"]
	DirAccess.make_dir_recursive_absolute(_out)
	root.get_node("Audio").persist = false
	root.get_node("Save").path = SAVE_PATH  # a shot is taken from a new game, and nothing it sets reaches the player's own save
	for path in [SAVE_PATH, SAVE_PATH + ".bad", SAVE_PATH + ".tmp"]:
		DirAccess.remove_absolute(path)
	TranslationServer.set_locale("sv")
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.show_title = false
	root.add_child(main)
	await process_frame
	await _wait(1.0)
	root.get_node("Profile").set_flag("seen_marknad_rules")  # Marknad would open with its rules (a new game has cleared the flags by now)
	var world: Node = get_first_node_in_group(&"overworld")  # untyped: a script check compiles before the autoloads exist
	for spec in specs:
		var flags := spec.split("+")
		var where := flags[0].split("@")
		var at := RoomData.NO_TILE
		if where.size() > 1:
			var xy := where[1].split(",")
			at = Vector2i(int(xy[0]), int(xy[1]))
		for i in range(1, flags.size()):
			if flags[i] == "fynd_used":  # this cycle's Gilla is spent
				var market: Node = main.get_node("Market")
				market.refresh_if_due()
				main.get_node("Community").daily_cycle = market.cycle
			else:
				root.get_node("Profile").set_flag(flags[i])
		world.start(where[0], at)
		world.refresh_objects()
		await _wait(_wait_sec)
		await _shot(spec.replace("@", "_").replace(",", "_").replace("+", "_"))
	for path in [SAVE_PATH, SAVE_PATH + ".bad", SAVE_PATH + ".tmp"]:
		DirAccess.remove_absolute(path)
	quit(0)


## Waits for `seconds` of real time, frames being as fast as the software renderer makes them.
func _wait(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [_out, name])
