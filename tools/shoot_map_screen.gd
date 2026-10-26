extends SceneTree
## Not a check: takes screenshots of the map screen (V7, docs/GDD-tech.md section 29) in the real engine, opened the way a player opens
## it, so the first frame can be looked at. Needs a renderer:
##   xvfb-run -a godot --path . --rendering-method gl_compatibility --script res://tools/shoot_map_screen.gd -- --out=<dir> [part ...]
## Parts (none = all): `house` (the player in a house, the key opens it), `outside` (on the square, the cursor moves), `far` (the cursor
## on a house at the other end of the map), `pause` (the pause menu's Karta row, then the map from it), `quest` (a quest marker made up for the shot), `real` (the marker the quest log gives: the guide of a new game, then the news board of Stationära datorer).

const PARTS: Array[String] = ["house", "outside", "far", "pause", "quest", "real"]

var _out := "user://shots"
var _main: Node
var _ow: Node
var _menus: Node


func _initialize() -> void:
	await process_frame
	var parts: Array[String] = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		else:
			parts.append(a)
	if parts.is_empty():
		parts = PARTS
	DirAccess.make_dir_recursive_absolute(_out)
	root.get_node("Audio").persist = false
	root.get_node("Save").path = "user://shoot_map_screen.json"
	TranslationServer.set_locale("sv")
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.show_title = false
	root.add_child(_main)
	await _wait(0.5)
	root.get_node("Profile").new_game()
	root.get_node("Save").new_game()
	_ow = _main.get_node("ModeHost/Overworld")
	_menus = _main.get_node("Menus")
	for part in parts:
		await call("_shoot_" + part)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://shoot_map_screen.json"))
	quit(0)


## A new game starts in S1: the key opens the map with the cursor on S1 and the marker on its footprint.
func _shoot_house() -> void:
	_ow.start("S1")
	await _wait(0.3)
	await _press(&"btn_map")
	await _wait(0.4)
	await _shot("map_house_s1")
	await _press(&"btn_map")
	await _wait(0.4)


func _shoot_outside() -> void:
	_ow.start("MAP")
	await _wait(0.3)
	await _press(&"btn_map")
	await _wait(0.4)
	await _shot("map_outside_start")
	await _press(&"btn_up")
	await _wait(0.5)
	await _shot("map_outside_up")
	await _press(&"btn_left")
	await _wait(0.5)
	await _shot("map_outside_left")
	await _press(&"btn_b")
	await _wait(0.4)


func _shoot_far() -> void:
	_ow.start("MAP")
	await _wait(0.3)
	await _press(&"btn_map")
	await _wait(0.3)
	var screen = _menus.map_screen
	for id in ["O3", "K2", "G2", "D2", "F4"]:
		screen.selected = id
		screen._target = Vector2(screen._target_scroll())
		screen._refresh_labels()
		await _wait(1.2)
		await _shot("map_far_%s" % id.to_lower())
	await _press(&"btn_b")
	await _wait(0.4)


func _shoot_pause() -> void:
	_ow.start("MAP")
	await _wait(0.3)
	await _press(&"btn_pause")
	await _wait(0.4)
	await _shot("pause_with_karta")
	await _press(&"btn_down")  # Uppdrag
	await _press(&"btn_down")  # Karta
	await _press(&"btn_a")
	await _wait(0.5)
	await _shot("map_from_pause")
	await _press(&"btn_b")
	await _wait(0.4)
	await _press(&"btn_pause")
	await _wait(0.5)


func _shoot_quest() -> void:
	_ow.start("MAP")
	await _wait(0.3)
	var wired: Callable = _menus.map_target
	_menus.map_target = func() -> Dictionary: return {"house": "D2", "text": "Ta trappan i \"Intal eller AMDÖ?\""}
	await _press(&"btn_map")
	await _wait(0.4)
	var screen = _menus.map_screen
	screen.selected = "D2"
	screen._target = Vector2(screen._target_scroll())
	screen._refresh_labels()
	await _wait(1.2)
	await _shot("map_quest_d2")
	await _press(&"btn_b")
	await _wait(0.4)
	_menus.map_target = wired


func _shoot_real() -> void:
	var quests = _main.get_node("Quests")
	var profile = root.get_node("Profile")
	profile.new_game()
	quests._apply({})
	quests.refresh()
	_ow.start("S1")
	await _wait(0.3)
	await _press(&"btn_map")
	await _wait(0.5)
	await _shot("map_real_s1")
	await _press(&"btn_map")
	await _wait(0.4)
	profile.set_flag("met_stammisen_s1")
	profile.set_flag("news_s1_done")
	quests.note("region:D")
	quests.refresh()
	_ow.start("MAP")
	await _wait(0.3)
	await _press(&"btn_map")
	await _wait(0.4)
	var screen = _menus.map_screen
	screen.selected = "D1"
	screen._target = Vector2(screen._target_scroll())
	screen._refresh_labels()
	await _wait(1.2)
	await _shot("map_real_d1")
	await _press(&"btn_b")
	await _wait(0.4)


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
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [_out, name])
