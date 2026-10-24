# res://tools/shoot_ui.gd
extends SceneTree
## Not a check: takes screenshots of the market screens, the answer buttons and the 32 px awards in the real engine, so a layout
## can be seen in place. Needs a renderer: xvfb-run -a godot --path . --rendering-method gl_compatibility --script res://tools/shoot_ui.gd -- --out=<dir> [part ...]
## `--before` draws the market lists as text rows and the question as the dialogue box's column, the look before P-06's row strip and buttons were wired.
## Parts (none = all): `board` (Marknad's list, the cursor on each row of a long list), `thread` (each retailer's thread), `fynd` (the
## Dagens fynd board, the cursor on the first row and on the fake sale), `buttons` (the Köp, Pruta and Tillbaka question), `reveal` (what a bought annons really was) and `clear` (the stage's clear card).

const PARTS: Array[String] = ["board", "thread", "fynd", "buttons", "reveal", "clear"]

var _out := "user://shots"
var _before := false
var _main: Node
var _trade: Node
var _market: Node


func _initialize() -> void:
	await process_frame
	var parts: Array[String] = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a == "--before":
			_before = true
		else:
			parts.append(a)
	if parts.is_empty():
		parts = PARTS
	DirAccess.make_dir_recursive_absolute(_out)
	root.get_node("Audio").persist = false
	root.get_node("Save").path = "user://shoot_ui.json"
	TranslationServer.set_locale("sv")
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.show_title = false
	root.add_child(_main)
	await _wait(0.5)
	var profile := root.get_node("Profile")
	profile.new_game()
	root.get_node("Save").new_game()
	profile.likes = 300
	profile.points = 3000
	_trade = _main.get_node("Trade")
	_market = _main.get_node("Market")
	_market.rng.seed = 7  # the same annonser in every run, so a before and an after can be laid side by side
	_market.start_cycle()
	for part in parts:
		await call("_shoot_" + part)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://shoot_ui.json"))
	quit(0)


## Marknad's list: the first four annonser of the cycle (the list scrolls on past them), the cursor on the first, the second and the last row.
func _shoot_board() -> void:
	var entries: Array[Dictionary] = _market.listings.slice(0, 6)
	_trade._enter()
	_trade.screen.open("Marknad", _trade._listing_rows(entries), 4, 0, true, not _before)
	await _wait(0.2)
	await _shot("board_1")
	_trade.screen.move(1)
	await _wait(0.1)
	await _shot("board_2")
	for i in 4:
		_trade.screen.move(1)
	await _wait(0.1)
	await _shot("board_last")
	_trade._leave()


func _shoot_thread() -> void:
	for retailer: String in _market.RETAILERS:
		var entries: Array[Dictionary] = _market.thread_listings(retailer)
		_trade._enter()
		_trade.screen.open(Loc.text("npc_fynd_%s_name" % retailer), _trade._listing_rows(entries), 4, 0, true, not _before)
		await _wait(0.2)
		await _shot("thread_" + retailer)
		_trade._leave()


func _shoot_fynd() -> void:
	var community := _main.get_node("Community")
	_trade._enter()
	var posts: Array[Dictionary] = _market.daily_posts()
	_trade.screen.open("Dagens fynd", community._fynd_rows(posts), 5, 0, true)
	await _wait(0.2)
	await _shot("fynd_board")
	for i in posts.size():
		if posts[i].flag == "hype":
			for step in i:
				_trade.screen.move(1)
			await _wait(0.1)
			await _shot("fynd_board_hype")
	_trade._leave()


## The question under an annons: the buttons with the cursor on Köp, on Pruta and on Tillbaka, and again with Pruta dimmed (a new member cannot haggle).
func _shoot_buttons() -> void:
	var box: DialogueBox = root.get_node("Dialogue")._box
	var profile := root.get_node("Profile")
	var entries: Array[Dictionary] = _market.listings.filter(func(l: Dictionary) -> bool: return l.flag != "bargain").slice(0, 4)
	_trade._enter()
	_trade.screen.open("Marknad", _trade._listing_rows(entries), 4, 0, true, not _before)
	for rank in [3, 0]:
		profile.points = 3000 if rank > 0 else 0
		if _before:
			root.get_node("Dialogue").ask(_market.title_of(entries[0]), ["npc_marknad_act_buy", "npc_marknad_act_haggle", "ui_back"], {"top": false, "cancel": 2})
		else:
			_trade._annons_menu(entries[0])
		await _until(func() -> bool: return box.state == DialogueBox.State.CHOOSING, 6.0)
		await _wait(0.3)
		await _shot("buttons_rank%d_buy" % rank)
		box._move_cursor(1)
		await _wait(0.1)
		await _shot("buttons_rank%d_haggle" % rank)
		box._move_cursor(1)
		await _wait(0.1)
		await _shot("buttons_rank%d_back" % rank)
		box.chosen.emit(2)
		await _wait(0.3)
	profile.points = 3000
	_trade._leave()


## What arrived after a purchase on Marknad: a legit annons (its grade), a scam (Undvik) and a bot (nothing), with the list behind.
func _shoot_reveal() -> void:
	var dialogue := root.get_node("Dialogue")
	var box: DialogueBox = dialogue._box
	var entries: Array[Dictionary] = _market.listings.slice(0, 4)
	_trade._enter()
	_trade.screen.open("Marknad", _trade._listing_rows(entries), 4, 0, true, true)
	for flag in ["legit", "scam", "bot"]:
		var found: Array = _market.listings.filter(func(l: Dictionary) -> bool: return l.flag == flag and l.state == "open")
		if found.is_empty():
			print("no %s annons this cycle" % flag)
			continue
		_trade._buy(found[0])
		await _until(func() -> bool: return box.state == DialogueBox.State.WAIT, 6.0)
		await _wait(0.3)
		await _shot("reveal_%s_%s" % [flag, found[0].true_award])
		while dialogue.active:
			if box.state == DialogueBox.State.TYPING:
				box._finish_typing()
			elif box.state == DialogueBox.State.WAIT:
				box.advanced.emit()
			await process_frame
		await _wait(0.2)
	_trade._leave()


## The stage's clear card for each grade a clear can have, over B1's arena (first clear, so it pays), and a replay.
func _shoot_clear() -> void:
	var em := root.get_node("EncounterManager")
	em.start({"kind": "boss", "stage_id": "B1", "debug_start": "arena"})
	await _until(func() -> bool: return em.mode_node != null and em.mode_node.phase == 1, 20.0)
	var stage: Node = em.mode_node
	await _wait(0.5)
	for tier in ["toppklass", "utmarkt", "bra", "missar"]:
		stage.hud.show_clear({"coins": 14, "tier": tier, "hits": 0, "time": 71.0, "bonus": 40, "first": true, "likes": 31, "points": 120})
		await _wait(0.2)
		await _shot("clear_%s" % tier)
	stage.hud.show_clear({"coins": 14, "tier": "bra", "hits": 2, "time": 71.0, "bonus": 0, "first": false, "likes": 0, "points": 0})
	await _wait(0.2)
	await _shot("clear_replay")
	stage.hud.show_fail()
	await _wait(0.2)
	await _shot("fail")
	em.running = false


func _until(done: Callable, seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end and not done.call():
		await process_frame


## Waits `seconds` of real time, frames being as fast as the software renderer makes them.
func _wait(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [_out, name])
