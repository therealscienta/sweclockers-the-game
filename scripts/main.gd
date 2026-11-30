# res://scripts/main.gd
extends Node
## Game root (docs/GDD-tech.md section 6): ModeHost holds the current mode, Ui the HUD and dialogue, Fade the ink fade.

const OVERWORLD: PackedScene = preload("res://scenes/modes/overworld.tscn")

## Whether the title screen comes first. Left null it follows `_wants_title()`; a check that instances Main sets it before the
## node enters the tree.
var show_title: Variant = null

# JavaScript callbacks must stay referenced, or the browser loses them.
var _hooks: Array = []

@onready var _mode_host: Node = $ModeHost
@onready var _fade: Fade = $Fade


func _ready() -> void:
	Settings.load_settings()
	Settings.apply()
	var overworld: Overworld = OVERWORLD.instantiate()
	overworld.fade = _fade
	overworld.room_changed.connect(func(id: String) -> void: print("[S2] room ", id, " ", overworld.tile))
	overworld.region_changed.connect(func(area: String) -> void: print("[S15] region ", area))
	overworld.interacted.connect(func(id: String, kind: String) -> void: print("[S2] interact ", id, " ", kind))
	overworld.chase_started.connect(func() -> void: print("[S16] chase started"))
	overworld.chase_ended.connect(func(how: String) -> void: print("[S16] chase ended ", how))
	overworld.pickup_collected.connect(func(id: String, item: String) -> void: print("[S2] pickup ", id, " ", item))
	overworld.encounter_requested.connect(func(encounter: Dictionary) -> void: print("[S2] encounter ", encounter))
	# `?log_steps` in the page URL logs every step: the browser smoke test (tools/smoke_web.cjs) steers by it.
	if OS.has_feature("web") and JavaScriptBridge.eval("location.search.includes('log_steps')"):
		overworld.stepped.connect(func(at: Vector2i) -> void: print("[S2] step ", at))
		overworld.stepped.connect(func(_at: Vector2i) -> void: print("[S15] camera ", overworld.camera))
	_mode_host.add_child(overworld)
	EncounterManager.attach(overworld, _mode_host, _fade)
	# The bag, the markets, the trade flows and the community actions register their save sections before the session loads the game.
	var inventory := Inventory.new()
	inventory.name = "Inventory"
	add_child(inventory)
	inventory.begin()
	var market := Market.new()
	market.name = "Market"
	add_child(market)
	market.begin(inventory)
	var trade := Trade.new()
	trade.name = "Trade"
	add_child(trade)
	trade.begin(overworld, inventory, market)
	var community := Community.new()
	community.name = "Community"
	add_child(community)
	community.begin(overworld, market)
	trade.bought.connect(func(id: String, result: Dictionary) -> void: print("[S9] bought ", id, " ", result.outcome, " price=", result.price, " item=", result.item_id, " grade=", result.grade, " refund=", result.refund))
	trade.sold.connect(func(result: Dictionary) -> void: print("[S9] sold ", result.item_id, " ", result.grade, " price=", result.price))
	trade.gate_opened.connect(func() -> void: print("[S9] gate opened"))
	market.cycle_started.connect(func(cycle: int) -> void: print("[S9] cycle ", cycle))
	var cheat := Cheat.new()  # the Konami cheat; the Session stays the last child of Main
	cheat.name = "Cheat"
	add_child(cheat)
	cheat.begin(overworld)
	if DebugKeys.enabled():
		var debug_keys := DebugKeys.new()
		debug_keys.name = "DebugKeys"
		add_child(debug_keys)
		debug_keys.begin(overworld)
	var sounds := AudioDirector.new()  # music by place, sound by event (S10)
	sounds.name = "AudioDirector"
	add_child(sounds)
	sounds.begin(overworld)
	var like_fx := LikeFx.new()  # the +Likes popup and the rank-up burst (juice, M6)
	like_fx.name = "LikeFx"
	add_child(like_fx)
	like_fx.begin(overworld, $Ui/Hud, _fade)
	var quests := Quests.new()  # the quest log's rules and the toast that tells about them (S14)
	quests.name = "Quests"
	add_child(quests)
	quests.begin(overworld, trade, community)
	var toast := QuestToast.new()
	toast.name = "QuestToast"
	add_child(toast)
	quests.toast.connect(toast.push)
	var menus := Menus.new()  # the title, the pause menu, the settings and the About screen (S11)
	menus.name = "Menus"
	menus.quests = quests
	add_child(menus)
	var ending := Ending.new()  # the epilogue, the credits and the statistics after the last boss (S14)
	ending.name = "Ending"
	add_child(ending)
	ending.begin(overworld, quests, toast, menus, _fade)
	var hack := HackAct.new()  # the act after the credits (1.4.0): the fake moderators, the CAPTCHA of S5, boss 5; the finale is Ending's
	hack.name = "HackAct"
	add_child(hack)
	hack.begin(overworld, _fade)
	ending.act = hack
	var session := Session.new()
	session.name = "Session"
	session.inventory = inventory
	session.door_owner = hack.owns_door
	add_child(session)
	# Till titelskärmen (`Menus.arrive_covered`) always lands on the title, whatever the page URL asks for.
	var title_first: bool = bool(show_title) if show_title != null else Menus.arrive_covered or _wants_title()
	# The autosave, unless there is none or a new game is asked for; with the title first the player's pick starts the game.
	session.begin(overworld, $Ui/Hud, _wants_new_game(), not title_first)
	menus.map_target = quests.map_target  # the map screen's "!" is the next step of the main line (V7)
	session.moderation.been_in = func(house: String) -> bool: return quests.has_fact("house:" + house)  # a save of 1.2 that was in O3 is not stopped at its door
	session.moderation.away = func() -> bool: return HackAct.running()  # locked out during the hack act: no warning, move or guarded door
	menus.begin(overworld, session, _fade, title_first)
	quests.toast.connect(func(kind: StringName, text: String) -> void: print("[S14] toast ", kind, " ", text.replace("\n", "|")))
	quests.quest_started.connect(func(id: String) -> void: print("[S14] quest started ", id))
	quests.quest_done.connect(func(id: String) -> void: print("[S14] quest done ", id))
	ending.started.connect(func() -> void: print("[S14] ending started"))
	ending.finished.connect(func(choice: StringName) -> void: print("[S14] ending chose ", choice))
	ending.screen.phase_changed.connect(func(phase: StringName) -> void: print("[S14] ending phase ", phase))
	ending.screen.box_shown.connect(func(index: int) -> void: print("[S14] ending box ", index + 1))
	hack.began.connect(func() -> void: print("[H] act began"))
	hack.answered.connect(func(right: bool) -> void: print("[H] captcha ", "right" if right else "wrong"))
	hack.replied.connect(func(what: String) -> void: print("[H] reply ", what))
	overworld.guard_spotted.connect(func(object: Dictionary) -> void: print("[H] spotted ", object.id))
	menus.map_screen.shown.connect(func(house: String, player_in: String) -> void: print("[V7] map open ", house, " in=", player_in, " quest=", menus.map_screen.quest_house))
	menus.map_screen.moved.connect(func() -> void: print("[V7] map cursor ", menus.map_screen.selected))
	menus.map_screen.closed.connect(func() -> void: print("[V7] map closed"))
	menus.started.connect(func(kind: StringName) -> void: print("[S11] game ", kind))
	menus.settings.volume_changed.connect(func(bus: StringName, step: int) -> void: print("[S11] volume ", bus, " ", step))
	menus.to_title_requested.connect(return_to_title)
	# `?test_hooks` in the page URL logs the profile and lets tools/smoke_s6_web.cjs add Likes and Points from the page
	# and tools/smoke_s5_web.cjs start a battle.
	if OS.has_feature("web") and JavaScriptBridge.eval("location.search.includes('test_hooks')"):
		_install_test_hooks(overworld, inventory, market, trade, menus)
	print("[S2] ready")


## Starts over without the title screen: `?new_game` in the page URL or `-- --new-game` on the command line. A headless run
## (the tools/check_*.gd scripts) always starts fresh.
func _wants_new_game() -> bool:
	if DisplayServer.get_name() == "headless":
		return true
	return _asked_for("new_game")


## The title screen comes first, except where something asks for the game at once: a headless run, `?new_game` or `?continue`
## in the page URL (desktop: `-- --new-game`, `-- --continue`). The play tests use them.
func _wants_title() -> bool:
	return DisplayServer.get_name() != "headless" and not _asked_for("new_game") and not _asked_for("continue")


func _asked_for(flag: String) -> bool:
	if OS.has_feature("web"):
		return bool(JavaScriptBridge.eval("location.search.includes('%s')" % flag))
	return OS.get_cmdline_user_args().has("--" + flag.replace("_", "-"))


## Back to the title screen: the scene starts over, which drops the game that ran. The disk keeps the save.
func return_to_title() -> void:
	print("[S11] title")
	Menus.arrive_covered = true
	get_tree().paused = false
	get_tree().reload_current_scene()


func _install_test_hooks(overworld: Overworld, inventory: Inventory, market: Market, trade: Trade, menus: Menus) -> void:
	print("[S11] settings music=%d sfx=%d fullscreen=%s" % [Settings.music, Settings.sfx, Settings.fullscreen])  # what the page started with
	var log_state := func() -> void:
		print("[S6] state likes=%d points=%d hp=%d rank=%d room=%s tile=%s" % [Profile.likes, Profile.points, Profile.hp, Profile.rank, overworld.room.id, overworld.tile])
	Save.saved.connect(log_state)
	menus.started.connect(func(_kind: StringName) -> void: log_state.call())  # a game that starts from the title
	var api: JavaScriptObject = JavaScriptBridge.create_object("Object")
	var add_likes := JavaScriptBridge.create_callback(func(args: Array) -> void: Profile.add_likes(int(args[0])))
	var add_points := JavaScriptBridge.create_callback(func(args: Array) -> void: Profile.add_points(int(args[0])))
	# One won encounter against a troll_bait through the real EncounterManager (the stub battle answers after a second).
	var fight := JavaScriptBridge.create_callback(func(_args: Array) -> void: EncounterManager.start({"kind": "wild", "zone_id": "S2", "mode": "stub_battle", "enemy_id": "troll_bait", "level": 1, "stub_outcome": "win", "stub_tier": "bra"}))
	# A real battle (S5): battle(enemy_id, level, with_items). `with_items` hands the battle two coffees and a spam filter whatever the bag holds.
	var battle := JavaScriptBridge.create_callback(func(args: Array) -> void:
		var plan := {"kind": "wild", "zone_id": "S2", "mode": "battle", "enemy_id": String(args[0]), "level": int(args[1]), "seed": 5}
		if args.size() > 2 and bool(args[2]):
			plan["inventory"] = [{"item_id": "con_kaffe", "grade": "bra_produkt", "qty": 2}, {"item_id": "con_spamfilter", "grade": "toppklass", "qty": 1}]
		EncounterManager.start(plan))
	# A boss stage through the real EncounterManager: stage("B1") from the door, stage("B2", "arena") from the arena checkpoint.
	var play_stage := JavaScriptBridge.create_callback(func(args: Array) -> void: EncounterManager.start({"kind": "boss", "stage_id": String(args[0]), "mode": "stage", "debug_start": String(args[1]) if args.size() > 1 else ""}))
	var stage_state := JavaScriptBridge.create_callback(func(_args: Array) -> void:
		var node := get_tree().get_first_node_in_group(&"stage") as Stage
		if node != null and node.data != null:
			print("[S7] state phase=%d x=%d y=%d hp=%d lives=%d coins=%d hits=%d boss=%d/%d" % [node.phase, node.player.position.x, node.player.position.y, node.hp, node.lives, node.coin_count(), node.hits, node.boss.hits_taken if node.boss != null else -1, node.boss.hits_total if node.boss != null else -1]))
	# S9 (tools/smoke_s9_web.cjs): put the player at a tile, hand over an item or a boss, and log the bag and the market.
	var teleport := JavaScriptBridge.create_callback(func(args: Array) -> void:
		overworld.start(String(args[0]), Vector2i(int(args[1]), int(args[2])), Vector2i(int(args[3]), int(args[4]))))
	# S15 (tools/smoke_s15_web.cjs): where the camera stands once the player has stopped (the log with a step is a frame behind).
	var camera_now := JavaScriptBridge.create_callback(func(_args: Array) -> void: print("[S15] camera ", overworld.camera))
	var give := JavaScriptBridge.create_callback(func(args: Array) -> void:
		inventory.add(String(args[0]), String(args[1]), int(args[2])))
	var clear_boss := JavaScriptBridge.create_callback(func(args: Array) -> void: Profile.clear_boss(int(args[0])))
	var clear_bag := JavaScriptBridge.create_callback(func(_args: Array) -> void: inventory.reset())
	var bag_state := JavaScriptBridge.create_callback(func(_args: Array) -> void:
		var stacks: Array[String] = []
		for stack in inventory.stacks:
			stacks.append("%s:%s:%d" % [stack.item_id, stack.grade, stack.qty])
		var keys: Array[String] = []
		for key in inventory.keys:
			keys.append("%s:%s" % [key.item_id, key.grade])
		print("[S9] bag stacks=", ",".join(stacks), " keys=", ",".join(keys), " equip=", inventory.equipment_ids(), " gear=", Profile.gear, " likes=", Profile.likes, " hp=", Profile.hp, "/", Profile.max_hp, " screen=", trade.screen.is_open, " dialogue=", Dialogue.active, " gate=", Profile.has_flag(Market.FLAG_CRYSIS_OPEN), " room=", overworld.room.id, " tile=", overworld.tile))
	var market_state := JavaScriptBridge.create_callback(func(_args: Array) -> void:
		print("[S9] market cycle=", market.cycle, " listings=", market.listings.size())
		for board in Game.const_int("MARKET_BOARDS"):
			var posts: Array[String] = []
			for l in market.board_listings(board):
				posts.append("%s|%s|%s|%d" % [l.id, l.item_id, l.flag, market.price_of(l)])
			print("[S9] board ", board, " ", ",".join(posts)))
	# S10 (tools/smoke_s10_web.cjs): the audio state on one line, a sound, a slider step, and a log line for every tune and sound.
	var audio_state := JavaScriptBridge.create_callback(func(_args: Array) -> void:
		var music_db := AudioServer.get_bus_volume_db(AudioServer.get_bus_index(Audio.BUS_MUSIC))
		var level_db := Game.const_float("AUDIO_MUSIC_GAIN_DB") + linear_to_db(maxf(Audio.get_volume(Audio.BUS_MUSIC), Audio.MUTE_BELOW))
		print("[S10] audio music=%s voices=%d pos=%.3f unlocked=%d vol_music=%.2f vol_sfx=%.2f db_music=%.2f db_sfx=%.2f duck=%.2f" % [
			Audio.current_music() if Audio.current_music() != &"" else &"none", Audio.music_voices_playing(), Audio.music_position(), int(Audio.unlocked),
			Audio.get_volume(Audio.BUS_MUSIC), Audio.get_volume(Audio.BUS_SFX), music_db, AudioServer.get_bus_volume_db(AudioServer.get_bus_index(Audio.BUS_SFX)),
			music_db - level_db]))
	var play_sfx := JavaScriptBridge.create_callback(func(args: Array) -> void: Audio.sfx(StringName(String(args[0]))))
	# A tune at once (no fade), so the smoke can time how long its first start takes.
	var play_music := JavaScriptBridge.create_callback(func(args: Array) -> void: Audio.play_music(StringName(String(args[0])), 0.0))
	# A slider step of the settings screen, through Settings as the screen does it (it hands the volume to Audio).
	var set_volume := JavaScriptBridge.create_callback(func(args: Array) -> void:
		if String(args[0]) == "SFX":
			Settings.set_sfx(int(args[1]))
		else:
			Settings.set_music(int(args[1])))
	Audio.music_changed.connect(func(id: StringName) -> void: print("[S10] music ", id))
	Audio.sfx_played.connect(func(id: StringName, pitch: float) -> void: print("[S10] sfx ", id, " ", pitch))
	# S14 (tools/smoke_s14_web.cjs): start the ending at once, and log what the quest log holds.
	var ending_play := JavaScriptBridge.create_callback(func(_args: Array) -> void: (get_node("Ending") as Ending).play())
	# 1.4.0: the finale of the hack act at once (the restore, the title card, the epilogue, the credits, the statistics, the question).
	var finale_play := JavaScriptBridge.create_callback(func(_args: Array) -> void: (get_node("Ending") as Ending).play_finale())
	var quest_state := JavaScriptBridge.create_callback(func(_args: Array) -> void:
		var quests_node := get_node("Quests") as Quests
		var parts: Array[String] = []
		for entry: Dictionary in quests_node.list():
			var done := 0
			for step: Dictionary in entry.steps:
				done += 1 if step.done else 0
			parts.append("%s:%s:%d/%d" % [entry.id, entry.status, done, entry.steps.size()])
		print("[S14] quests ", ",".join(parts), " wins=", quests_node.wins))
	# S16 (tools/smoke_s16_web.cjs): the profile on one log line, for a check of Likes and Points that no save has logged yet.
	var state := JavaScriptBridge.create_callback(func(_args: Array) -> void: log_state.call())
	# The controller (tools/smoke_pad_web.cjs): the pad the page knows, and where the title and the browser's audio lock stand.
	var pad_state := JavaScriptBridge.create_callback(func(_args: Array) -> void:
		var pads := Input.get_connected_joypads()
		print("[PAD] state pads=%d family=%s lock_hint=%d unlocked=%d audio=%d title=%d paused=%d touch=%d" % [
			pads.size(), Pad.family(), int(Game.lock_hint), int(Game.input_unlocked), int(Audio.unlocked), menus.title.state if menus.title.is_open else -1,
			int(get_tree().paused), int(Game.touch)]))
	# Fridge Doom (docs/GDD-tech.md section 36, tools/perf_web.cjs): the mini-game through the real EncounterManager, and where it stands.
	var mini_doom := JavaScriptBridge.create_callback(func(args: Array) -> void:
		EncounterManager.start({"kind": "mini", "mini_id": "MINI_DOOM", "page": String(args[0]) if args.size() > 0 else "p1"}))
	# The password mini-game (docs/GDD-tech.md section 38, tools/smoke_pw_web.cjs): through the real EncounterManager; `step` 2 skips step 1.
	var mini_pw := JavaScriptBridge.create_callback(func(args: Array) -> void:
		var plan := {"kind": "mini", "mini_id": "MINI_PW"}
		if args.size() > 0 and int(args[0]) == 2:
			plan["step"] = 2
			plan["pass_tier"] = int(args[1]) if args.size() > 1 else 2
		EncounterManager.start(plan))
	var pw_state := JavaScriptBridge.create_callback(func(_args: Array) -> void:
		var node := EncounterManager.mode_node as MiniPw
		if node != null:
			print("[PW] state phase=%d mail=%d right=%d picks=%d cursor=%d,%d credits=%d free=%d wave=%d leak=%.1f asking=%d dialogue=%d box=%d" % [node.phase, node.mail_index, node.mails_right, node.picks.size(),
				node.cursor.x, node.cursor.y, int(node.sim.credits) if node.sim != null else -1, node.sim.free_salt if node.sim != null else -1, node.sim.wave if node.sim != null else -1, node.sim.leak if node.sim != null else -1.0, int(Dialogue.asking), int(Dialogue.active), int(Dialogue._box.state)]))
	var doom_state := JavaScriptBridge.create_callback(func(_args: Array) -> void:
		var node := EncounterManager.mode_node as MiniDoom
		if node != null and node.sim != null:
			print("[MD] state phase=%d x=%.2f y=%.2f angle=%.2f health=%d ammo=%d kills=%d time=%.1f" % [node.phase, node.sim.pos.x, node.sim.pos.y, node.sim.angle, node.sim.health, node.sim.ammo, node.sim.kills, node.sim.time]))
	_hooks.append_array([add_likes, add_points, fight, battle, play_stage, stage_state, teleport, camera_now, give, clear_boss, clear_bag, bag_state, market_state, audio_state, play_sfx, play_music, set_volume, ending_play, finale_play, quest_state, state, pad_state, mini_doom, doom_state, mini_pw, pw_state])
	api.teleport = teleport
	api.cameraNow = camera_now
	api.give = give
	api.clearBoss = clear_boss
	api.clearBag = clear_bag
	api.bagState = bag_state
	api.marketState = market_state
	api.addLikes = add_likes
	api.addPoints = add_points
	api.fight = fight
	api.battle = battle
	api.stage = play_stage
	api.stageState = stage_state
	api.audioState = audio_state
	api.sfx = play_sfx
	api.music = play_music
	api.volume = set_volume
	api.endingPlay = ending_play
	api.finalePlay = finale_play
	api.questState = quest_state
	api.state = state
	api.padState = pad_state
	api.miniDoom = mini_doom
	api.miniPw = mini_pw
	api.pwState = pw_state
	api.doomState = doom_state
	JavaScriptBridge.get_interface("window").sweclockersTest = api
	log_state.call()
