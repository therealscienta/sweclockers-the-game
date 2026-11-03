# res://tools/shoot_hack.gd
extends SceneTree
## Not a check: takes screenshots of the hack act (1.4.0, docs/STORY.md section 5, docs/GDD-tech.md section 37) in the
## real engine, played with key presses, so each new screen can be looked at in its first frames. Needs a renderer:
##   xvfb-run -a godot --path . --rendering-method gl_compatibility --script res://tools/shoot_hack.gd -- --out=<dir>
## The shots: the wake in S1 and the Moderator's brief from behind the sofa, Grindvakten's monitor in G2, a fake moderator's "!" and his
## line on the road, S5's boarded front, its CAPTCHA and its right answer, S5 open and Grindvakten inside, the finale (the street, the
## Moderator, the title card, an epilogue box, the credits, the statistics), and S1 and G2 after it. The fights run as stub modes (the
## battle screens are `tools/shoot_battle.gd -- mod_fake boss_gate`, the map with the guards `tools/shoot_map.gd -- --act`). Its own save
## file, never the player's.

const SAVE_PATH := "user://shoot_hack.json"
const TABLE_PATH := "user://shoot_hack_encounters.csv"

var _out := "user://shots"
var _main: Node
var _ow: Node
var _dialogue: Node
var _profile: Node
var _ending: Node
var _em: Node
var _shots: Array[String] = []


func _initialize() -> void:
	await process_frame
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	root.get_node("Audio").persist = false
	root.get_node("Save").path = SAVE_PATH
	TranslationServer.set_locale("sv")
	_dialogue = root.get_node("Dialogue")
	_profile = root.get_node("Profile")
	_em = root.get_node("EncounterManager")
	var lines := FileAccess.get_file_as_string("res://data/encounters.csv").split("\n")
	for i in lines.size():
		if lines[i].begins_with("FAKE,"):
			lines[i] = "FAKE,wild,mod_fake,1,10,stub_battle"
		elif lines[i].begins_with("B5,"):
			lines[i] = "B5,boss,boss_gate,1,1,stub_stage"
	var file := FileAccess.open(TABLE_PATH, FileAccess.WRITE)
	file.store_string("\n".join(lines))
	file.close()
	_em.table_path = TABLE_PATH
	_em.reload_table()
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.show_title = false
	root.add_child(_main)
	await _wait(0.5)
	_ow = _main.get_node("ModeHost").get_child(0)
	_ending = _main.get_node("Ending")
	for flag in ["boss_1", "boss_2", "boss_3", "boss_4", "ending_done", "reveal_seen", "reveal_tone_snall", "hack_teased", "crysis_open", "item_key_turbostol", "met_grindvakten",
			"item_key_kylskap", "met_stammisen_s1", "heard_after_reveal"]:
		_profile.set_flag(flag)
	var hack: Node = _main.get_node("HackAct")
	# The wake and the brief.
	hack.enter()
	hack.wake()
	await _typed()
	await _shot("01-wake")
	await _read()
	await _press(&"btn_a")
	await _typed()
	await _shot("02-brief")
	await _read()
	# Stammisen in the tone of the reveal's answer (Snäll here).
	_dialogue.start_for("stammisen_s1")
	await _typed()
	await _shot("02b-stammisen-snall")
	await _read()
	# Grindvakten's monitor.
	_ow.start("G2", Vector2i(10, 2), Vector2i.UP)
	await _wait(1.0)
	await _shot("03-g2-monitor")
	await _press(&"btn_a")
	await _typed()
	await _shot("03b-monitor-note")
	await _read()
	# A fake moderator sees the player.
	_ow.start("MAP", Vector2i(44, 50), Vector2i.RIGHT)
	await _wait(0.4)
	await _shot("04-spotted")
	await _typed()
	await _shot("04b-fake-line")
	await _read()
	var until_reply := Time.get_ticks_msec() + 8000
	while not (_dialogue.active and _dialogue.current_speaker() == "Svar från M0deratorn") and Time.get_ticks_msec() < until_reply:
		await process_frame
	await _typed()
	await _shot("04c-reply-fake")
	await _read()
	await _wait(1.0)
	# S5's front, the CAPTCHA, the door open.
	_ow.start("MAP", Vector2i(51, 60), Vector2i.UP)
	await _wait(1.0)
	await _shot("05-s5-boarded")
	await _press(&"btn_up")
	await _typed()
	if not _dialogue._box._choices.visible:
		await _press(&"btn_a")  # the rest of the prompt, then the answers
	await _until_choices()
	await _shot("05b-captcha")
	for i in 2:
		await _press(&"btn_down")
	await _wait(0.3)
	await _shot("05c-captcha-answer")
	await _press(&"btn_a")
	await _typed()
	await _shot("05d-captcha-right")
	var until_captcha := Time.get_ticks_msec() + 8000
	while not (_dialogue.active and _dialogue.current_speaker() == "Svar från M0deratorn") and Time.get_ticks_msec() < until_captcha:
		if _dialogue.active and _dialogue._box.visible and not _dialogue.asking:
			await _press(&"btn_a")  # the CAPTCHA's own boxes, up to the reply
		else:
			await process_frame
	await _typed()
	await _shot("05d2-reply-captcha")
	await _read()
	await _shot("05e-s5-open")
	# Grindvakten in S5.
	_ow.start("S5", Vector2i(5, 3), Vector2i.UP)
	await _wait(1.0)
	await _shot("06-s5-inside")
	await _press(&"btn_a")
	await _typed()
	await _shot("06b-grindvakten")
	await _read()
	# Boss 5 down: the finale.
	_ow.start("S5", Vector2i(4, 1), Vector2i.UP)
	await _wait(0.3)
	_em.start({"kind": "boss", "stage_id": "B5"})
	var screen: Node = _ending.screen
	var taken := {}
	var until := Time.get_ticks_msec() + 240000
	while (not _ending.running or screen.phase != &"end") and Time.get_ticks_msec() < until:
		var phase := String(screen.phase)
		var name := ""
		if phase == "restore" and not screen._typing and not String(screen.box_text).is_empty():
			name = "07-restore-" + String(screen.box_text).left(12).validate_filename()
		elif phase == "title":
			name = "08-finale-title"
		elif phase == "epilogue" and not screen._typing:
			name = "09-epilogue"
		elif phase == "credits" and screen.has_method("glitch_level"):
			name = "10-credits"
		elif phase == "stats":
			name = "11-stats"
		if not name.is_empty() and not taken.has(name):
			await _wait(1.0 if phase in ["title", "credits", "stats"] else 0.2)
			await _shot(name)
			taken[name] = true
		if phase == "credits":
			Input.action_press(&"btn_a")  # held: the credits run faster
			await process_frame
		else:
			Input.action_release(&"btn_a")
			await _press(&"btn_a")
	await _wait(0.5)
	await _shot("12-finale-question")
	await _press(&"btn_a")
	await _wait(2.0)
	_ow.start("S1", Vector2i(3, 5), Vector2i.RIGHT)
	await _wait(1.0)
	await _shot("13-s1-after")
	_ow.start("G2", Vector2i(10, 3), Vector2i.UP)
	await _wait(1.0)
	await _shot("14-g2-after")
	print("shots: ", _shots)
	for path in [SAVE_PATH, TABLE_PATH]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	quit(0)


## Waits until the open box has typed its text out (or a second has gone).
func _typed() -> void:
	var end := Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < end and not (_dialogue.active and _dialogue._box.visible and int(_dialogue._box.state) >= 2):
		await process_frame
	await _wait(0.1)


func _until_choices() -> void:
	var end := Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < end and not _dialogue._box._choices.visible:
		await process_frame
	await _wait(0.2)


## Presses A through the open dialogue until it is gone.
func _read() -> void:
	var end := Time.get_ticks_msec() + 20000
	while _dialogue.active and Time.get_ticks_msec() < end:
		if _dialogue._box.visible and not _dialogue.asking:
			await _press(&"btn_a")
		else:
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
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [_out, name])
	_shots.append(name)
