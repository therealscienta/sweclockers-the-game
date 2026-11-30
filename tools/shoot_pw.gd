extends SceneTree
## Not a check: takes screenshots of the password mini-game (docs/GDD-tech.md section 38) in the real engine, started the way the debug key F1
## starts it and played through the controls (`input_source`), so the first frame of each screen can be looked at. Needs a renderer:
##   xvfb-run -a godot --path . --rendering-method gl_compatibility --script res://tools/shoot_pw.gd -- --out=<dir>
## Shots: `pw_card1`, `pw_mail`, `pw_mail_answer`, `pw_mail_end`, `pw_pass_empty`, `pw_pass_full`, `pw_crack`, `pw_crack_result`, `pw_card2`,
## `pw_field_prep`, `pw_field_wave` (a wave banner), `pw_field_fight`, `pw_report`, `pw_pause`.

var _out := "user://shots"
var _em: Node
var _mode: Node
var _queue: Array[Dictionary] = []
var _taken: Dictionary[String, bool] = {}


func _initialize() -> void:
	await process_frame
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	root.get_node("Audio").persist = false
	root.get_node("Save").path = "user://shoot_pw.json"
	TranslationServer.set_locale("sv")
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.show_title = false
	root.add_child(main)
	await _wait(0.5)
	root.get_node("Profile").new_game()
	root.get_node("Save").new_game()
	_em = root.get_node("EncounterManager")
	var dialogue: Node = root.get_node("Dialogue")
	_em.start({"kind": "mini", "mini_id": "MINI_PW", "seed": 7})
	while _em.mode_node == null or _em._holding_line:
		await process_frame
	_mode = _em.mode_node
	_mode.input_source = _source
	await _wait(0.3)
	await _shot("pw_card1")
	await _tap({"a": true})
	await _wait(0.5)
	# the messages: answer each right, with a shot of the first question and the first answer
	await _shot("pw_mail")
	for i in 5:
		var fake: bool = bool(_mode.mails[i].fake)
		if fake:
			await _tap({"nav": Vector2i.RIGHT})
		await _tap({"a": true})
		await _wait(0.4)
		if i == 0:
			await _shot("pw_mail_answer")
		await _tap({"a": true})
		await _wait(0.4)
	await _wait(0.4)
	await _shot("pw_mail_end")
	await _tap({"a": true})
	await _wait(0.4)
	await _shot("pw_pass_empty")
	var ids: Array[String] = ["turboskrivare", "gurkmoped", "pastaflakt", "kabelkorv"]
	var words: Array[Dictionary] = (load("res://scripts/modes/pw_pass.gd") as GDScript).call("words")
	var at := 0
	for id in ids:
		var index := 0
		for i in words.size():
			if words[i].id == id:
				index = i
		while at < index:
			await _tap({"nav": Vector2i.DOWN})
			at += 1
		await _tap({"a": true})
	await _wait(0.3)
	await _shot("pw_pass_full")
	await _tap({"a": true})  # Testa
	await _wait(0.3)
	var total: float = _mode._crack_total
	while _mode._crack_t < total * 0.6 and not _mode._crack_done:
		await process_frame
	await _shot("pw_crack")
	while not _mode._crack_done:
		await process_frame
	await _wait(1.6)
	await _shot("pw_crack_result")
	await _press(&"btn_a")  # Behåll
	await _wait(0.6)
	await _shot("pw_card2")
	await _tap({"a": true})
	await _wait(0.4)
	await _shot("pw_field_prep")
	# put a few defences down by hand, then start the attack and let the bot play with shots on the way
	for cell in [Vector2i(1, 0), Vector2i(1, 1)]:
		while _mode.cursor != cell:
			var d: Vector2i = cell - _mode.cursor
			await _tap({"nav": Vector2i(signi(d.x), 0) if d.x != 0 else Vector2i(0, signi(d.y))})
		await _tap({"a": true})
	while _mode.cursor.x < 8:
		await _tap({"nav": Vector2i.RIGHT})
	await _tap({"a": true})
	var bot: RefCounted = (load("res://tools/pw_bot.gd") as GDScript).new(10.0, 0.4, true)
	Engine.time_scale = 4.0
	var sim: RefCounted = _mode.sim
	var end := Time.get_ticks_msec() + 120000
	while _mode.phase != 9 and Time.get_ticks_msec() < end:  # Phase.REPORT
		await physics_frame
		bot.act(sim, 1.0 / 60.0)
		if not _taken.has("pw_field_wave") and sim.wave >= 2 and sim.time > 21.0:
			Engine.time_scale = 1.0
			await _wait(0.3)
			await _shot("pw_field_wave")
			Engine.time_scale = 4.0
		if not _taken.has("pw_field_fight") and sim.wave >= 3 and sim.attackers.size() >= 3:
			Engine.time_scale = 1.0
			await _wait(0.2)
			await _shot("pw_field_fight")
			Engine.time_scale = 4.0
	Engine.time_scale = 1.0
	await _wait(1.8)
	await _shot("pw_report")
	await _tap({"a": true})
	await _wait(0.8)
	while dialogue.active:
		await _press(&"btn_b")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://shoot_pw.json"))
	# the pause box on a fresh start
	_em.start({"kind": "mini", "mini_id": "MINI_PW", "seed": 7})
	while _em.mode_node == null or _em._holding_line or _em.mode_node == _mode:
		await process_frame
	_mode = _em.mode_node
	_mode.input_source = _source
	await _wait(0.4)
	await _tap({"pause": true})
	await _wait(1.5)
	await _shot("pw_pause")
	quit(0)


func _source() -> Dictionary:
	if _queue.is_empty():
		return {"nav": Vector2i.ZERO, "a": false, "b": false, "pause": false, "hold_a": false}
	return _queue.pop_front()


func _tap(buttons: Dictionary) -> void:
	var full := {"nav": Vector2i.ZERO, "a": false, "b": false, "pause": false, "hold_a": false}
	full.merge(buttons, true)
	_queue.append(full)
	while not _queue.is_empty():
		await process_frame
	await _wait(0.12)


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
	print("[PW] shot ", name)
