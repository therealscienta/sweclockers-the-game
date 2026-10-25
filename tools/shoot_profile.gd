# res://tools/shoot_profile.gd
extends SceneTree
## Not a check: takes the engine shots of the one-page visual profile (`docs/VISUAL-PROFILE.png`, drawn by
## `tools/visual_profile.py`) that `shoot_room.gd`, `shoot_map.gd` and `shoot_battle.gd` do not take: the title, a talk in a
## thread with its dialogue box, and the battle with its menu open. One part a run, because each starts the game its own way:
## xvfb-run -a godot --path . --rendering-method gl_compatibility --script res://tools/shoot_profile.gd -- --out=<dir> <part>
## where <part> is `title` (title.png), `talk` (talk.png) or `battle` (battle_menu.png, boss_menu.png).
## `tools/visual_profile.sh` runs every shot the profile needs, then draws it.

const SAVE_PATH := "user://shoot_profile.json"

var _out := "user://shots"


func _initialize() -> void:
	await process_frame
	var part := "battle"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		else:
			part = a
	DirAccess.make_dir_recursive_absolute(_out)
	root.get_node("Audio").persist = false
	root.get_node("Save").path = SAVE_PATH  # a shot is taken from a new game, and nothing it sets reaches the player's own save
	for path in [SAVE_PATH, SAVE_PATH + ".bad", SAVE_PATH + ".tmp"]:
		DirAccess.remove_absolute(path)
	TranslationServer.set_locale("sv")
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.show_title = part == "title"
	root.add_child(main)
	await process_frame
	match part:
		"title":
			await _wait(3.0)
			await _shot("title")
		"talk":
			await _talk()
		"battle":
			await _battle("troll_bait", false, "battle_menu")
			await _battle("boss_gpu", true, "boss_menu")
		_:
			push_error("unknown part '%s'" % part)
			quit(1)
			return
	print("shoot_profile: %s done" % part)
	quit(0)


## Stammisen in D1, the data city's first thread, talking to the mascot: the dialogue box over a finished room.
func _talk() -> void:
	await _wait(1.0)
	var world: Node = get_first_node_in_group(&"overworld")  # untyped: a script check compiles before the autoloads exist
	world.start("D1", Vector2i(10, 5), Vector2i.UP)
	world.refresh_objects()
	await _wait(11.0)  # the room's title banner, the "Sparat." toast and the first quest's toast go
	root.get_node("Dialogue").start_for(&"stammisen_d1")
	await _wait(4.0)  # the first box types out
	await _shot("talk")


## A battle stopped on its first menu: btn_a moves the intro on, page by page, until the menu is open.
func _battle(id: String, boss: bool, name: String) -> void:
	var em := root.get_node("EncounterManager")
	if boss:
		em.start({"kind": "boss", "stage_id": "B2", "mode": "battle", "level": 1, "enemy_id": id, "seed": 5, "area": "G"})
	else:
		em.start({"kind": "wild", "zone_id": "S2", "mode": "battle", "level": 3, "enemy_id": id, "seed": 5, "area": "S"})
	await _wait_for(func() -> bool: return em.mode_node != null, 30.0)
	var battle: Node = em.mode_node
	var end := Time.get_ticks_msec() + 30000
	await _wait(1.0)
	while battle.state != battle.State.MENU and Time.get_ticks_msec() < end:  # never pressed on the menu, which would attack
		_press(&"btn_a")
		await _wait(0.4)
	await _wait(1.0)  # the menu's help line types out
	await _shot(name)
	battle.queue_free()
	em.running = false
	await _wait(0.3)


func _press(action: StringName) -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)


func _wait(seconds: float) -> void:
	await _wait_for(func() -> bool: return false, seconds)


## Waits for `done` or `seconds` of real time, frames being as fast as the software renderer makes them.
func _wait_for(done: Callable, seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end and not done.call():
		await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [_out, name])
	print("wrote %s/%s.png" % [_out, name])
