extends SceneTree
## Not a check: takes screenshots of the ending (S14, docs/GDD-tech.md section 21) in the real engine, played with key presses the way a
## player plays it, so each new screen can be looked at in its first frames. Needs a renderer:
##   xvfb-run -a godot --path . --rendering-method gl_compatibility --script res://tools/shoot_ending.gd -- --out=<dir> [--tone=N]
## The shots: the reveal of twist A (the beaten troll on the street, his line, each frame of the unmasking, Stammisen on the throne,
## the Moderator walking in, the tone question, the verdict and his word to the player), the last epilogue box, the credits as they break up, the hacked notice and "Fortsättning följer...". `--tone` picks the
## answer by its row (0 Saklig, 1 Syrlig, 2 Snäll; default 2).

## [text key, shot name]: a shot is taken when that box of the reveal is typed out.
const REVEAL_SHOTS: Array[Array] = [
	["ending_reveal_quiet", "1-reveal-street"], ["ending_reveal_ok", "1b-reveal-troll"], ["ending_reveal_chair", "2-reveal-stammisen"],
	["ending_reveal_mod", "3-reveal-moderator"], ["ending_reveal_why_1", "4-reveal-why"], ["ui_tone_prompt", "5-reveal-tone"],
	["ending_reveal_verdict", "6-reveal-verdict"], ["ending_reveal_mod_cleared", "6b-reveal-mod-cleared"],
]

var _out := "user://shots"
var _tone := 2
var _main: Node
var _screen: Node


func _initialize() -> void:
	await process_frame
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--tone="):
			_tone = a.substr(7).to_int()
	DirAccess.make_dir_recursive_absolute(_out)
	root.get_node("Audio").persist = false
	root.get_node("Save").path = "user://shoot_ending.json"
	TranslationServer.set_locale("sv")
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.show_title = false
	root.add_child(_main)
	await _wait(0.5)
	root.get_node("Profile").set_flag("boss_4")
	var ending: Node = _main.get_node("Ending")
	_screen = ending.screen
	ending.play()
	await _wait(0.3)
	var shot := {}
	var until := Time.get_ticks_msec() + 240000
	while ending.running and Time.get_ticks_msec() < until:
		var phase := String(_screen.phase)
		if phase == "reveal":
			var talk: Node = _screen._talk
			var frame := int(_screen.troll_frame)
			var unmask_shot := "1c-unmask-%d" % frame
			if frame > 0 and not shot.has(unmask_shot):
				await _shot(unmask_shot)
				shot[unmask_shot] = true
			for pair: Array in REVEAL_SHOTS:
				if not shot.has(pair[1]) and _screen.box_text == _text(pair[0]) and int(talk.state) >= 2:
					await _wait(0.6 if pair[0] == "ending_reveal_mod" else 0.1)  # the Moderator's walk in
					await _shot(pair[1])
					shot[pair[1]] = true
			if int(talk.state) == 3:  # CHOOSING: the tone menu
				for i in _tone:
					await _press(&"btn_down")
			await _press(&"btn_a")
		elif phase == "epilogue":
			if _screen.box_text == _text("ending_epilogue_7") and not _screen._typing and not shot.has("7-epilogue-7"):
				await _shot("7-epilogue-7")
				shot["7-epilogue-7"] = true
			await _press(&"btn_a")
		elif phase == "credits":
			for name in ["8-credits-gate", "9-credits-broken"]:
				if not shot.has(name) and _screen.has_method("glitch_level") and _screen.glitch_level() > (0.0 if name == "8-credits-gate" else 0.9):
					await _shot(name)
					shot[name] = true
			Input.action_press(&"btn_a")  # held: the credits run faster
			await process_frame
		elif phase in ["hack", "cliff"]:
			Input.action_release(&"btn_a")
			var name := "10-hacked" if phase == "hack" else "11-to-be-continued"
			if not shot.has(name):
				await _wait(1.2)
				await _shot(name)
				shot[name] = true
			await _press(&"btn_a")
		elif phase == "end":
			await _press(&"btn_a")
		else:
			Input.action_release(&"btn_a")
			await _press(&"btn_a")
	print("shots: ", shot.keys())
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://shoot_ending.json"))
	quit(0)


## Loc by duck typing: a `--script` cannot name a class that uses an autoload before the autoloads exist.
func _text(key: String) -> String:
	return (load("res://scripts/loc.gd") as GDScript).call("text", key)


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
