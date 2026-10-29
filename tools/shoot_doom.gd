extends SceneTree
## Not a check: takes screenshots of fridge Doom (docs/GDD-tech.md section 36) in the real engine, started the way F10 starts it and
## played by tools/doom_bot.gd, so the first frame of each screen can be looked at. Needs a renderer:
##   xvfb-run -a godot --path . --rendering-method gl_compatibility --script res://tools/shoot_doom.gd -- --out=<dir>
## Shots: `doom_start` (the first frame after the boot line), `doom_door` (a door half up), `doom_fight` (the first shot at a foe),
## `doom_key` (Modkortet on the door), `doom_tally` (the switch's tally), `doom_pause` (the fridge's pause box), `doom_dead` (the death box).

var _out := "user://shots"
var _main: Node
var _em: Node
var _taken: Dictionary[String, bool] = {}


func _initialize() -> void:
	await process_frame
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	root.get_node("Audio").persist = false
	root.get_node("Save").path = "user://shoot_doom.json"
	TranslationServer.set_locale("sv")
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.show_title = false
	root.add_child(_main)
	await _wait(0.5)
	root.get_node("Profile").new_game()
	root.get_node("Save").new_game()
	_em = root.get_node("EncounterManager")
	var dialogue: Node = root.get_node("Dialogue")
	# a page played to the switch, with a shot at each first
	_em.start({"kind": "mini", "mini_id": "MINI_DOOM", "seed": 11})
	var mode := await _mode()
	await _wait(0.2)
	await _shot("doom_start")
	var bot: RefCounted = (load("res://tools/doom_bot.gd") as GDScript).new()
	bot.setup(mode.sim)
	mode.input_source = bot.input
	var end := Time.get_ticks_msec() + 120000
	while Time.get_ticks_msec() < end and not mode._tally.visible:
		await process_frame
		var sim: DoomSim = mode.sim
		if not _taken.has("doom_door"):
			for cell: Vector2i in sim.opening:
				if sim.opening[cell] > 0.5 and sim.opening[cell] < 0.65:  # from the foot of the door half the view shows through
					await _shot("doom_door")
					break
		if not _taken.has("doom_fight") and sim.since_fire < 0.05:
			await _shot("doom_fight")
		if not _taken.has("doom_key") and sim.keys.has("modkortet"):
			await _shot("doom_key")
	await _wait(0.3)
	await _shot("doom_tally")
	await _wait(0.7)
	await _press(&"btn_a")
	await _until_free()
	# the pause box and the death box
	_em.start({"kind": "mini", "mini_id": "MINI_DOOM"})
	mode = await _mode()
	await _wait(0.3)
	await _press(&"btn_pause")
	await _wait(1.5)
	await _shot("doom_pause")
	await _press(&"btn_a")
	await _wait(0.3)
	await _press(&"btn_a")
	await _wait(0.3)
	mode.sim._hurt_player(999, -1)
	await _wait(1.5)
	await _shot("doom_dead")
	while dialogue.active:
		await _press(&"btn_a")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://shoot_doom.json"))
	quit(0)


func _mode() -> Node:
	while _em.mode_node == null or _em.mode_node.get("sim") == null or _em._holding_line:
		await process_frame
	return _em.mode_node


func _until_free() -> void:
	while _em.running:
		await process_frame
	await _wait(0.3)


func _press(action: StringName) -> void:
	var down := InputEventAction.new()
	down.action = action
	down.pressed = true
	Input.parse_input_event(down)
	await _wait(0.12)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)
	await _wait(0.12)


func _wait(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame


func _shot(name: String) -> void:
	_taken[name] = true
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [_out, name])
	print("[MD] shot ", name)
