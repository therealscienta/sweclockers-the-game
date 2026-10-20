# res://tools/shoot_juice.gd
extends SceneTree
## Not a check: records the juice pass (screen shake, hit flash, hit-stop, specks, the +Likes popup, the rank-up burst) as
## frame sequences from the real engine, so the feel can be judged at the size the player sees it. Needs a renderer and a fixed
## frame rate, so that every frame is exactly 1/60 s:
##   xvfb-run -a godot --path . --rendering-method gl_compatibility --fixed-fps 60 --script res://tools/shoot_juice.gd -- --out=<dir> [take ...]
## A take is `battle`, `stomp`, `boss`, `coin`, `likes`, `rank` or `settings` (no take = all). Each writes <dir>/<take>/0000.png,
## 0001.png, ... one per frame (the 320x180 view), and `settings` writes <dir>/settings.png. tools/juice_gif.py turns a folder
## of frames, or two (before and after), into a GIF. The script only uses what `main` also has (the shake is looked up by file), so
## the same take can be recorded on an older checkout for the "before".

const TAKES: Array[String] = ["battle", "stomp", "boss", "coin", "likes", "rank", "settings"]
const DT := 1.0 / 60.0

var _out := "user://juice"
var _take := ""
var _frame := 0
var _recording := false
var _main: Node


func _initialize() -> void:
	await process_frame
	var wanted: Array[String] = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		else:
			wanted.append(a)
	if wanted.is_empty():
		wanted = TAKES
	DirAccess.make_dir_recursive_absolute(_out)
	root.get_node("Audio").persist = false
	root.get_node("Save").path = "user://shoot_juice.json"
	TranslationServer.set_locale("sv")
	for take in wanted:
		match take:
			"battle":
				await _battle()
			"stomp":
				await _stomp()
			"boss":
				await _boss()
			"coin":
				await _coin()
			"likes":
				await _likes()
			"rank":
				await _rank()
			"settings":
				await _settings()
			_:
				push_error("unknown take " + take)
	quit(0)


# ---- recording ----

## Starts the numbering of a take; every `_hold` after it writes a frame.
func _start(take: String) -> void:
	_take = take
	_frame = 0
	DirAccess.make_dir_recursive_absolute("%s/%s" % [_out, take])
	_recording = true


func _stop() -> void:
	_recording = false


## `seconds` of frames, each saved when it is drawn.
func _hold(seconds: float) -> void:
	for i in roundi(seconds / DT):
		await process_frame
		await RenderingServer.frame_post_draw
		if _recording:
			root.get_viewport().get_texture().get_image().save_png("%s/%s/%04d.png" % [_out, _take, _frame])
			_frame += 1


## Frames that are not saved (setting a scene up).
func _skip(seconds: float) -> void:
	var was := _recording
	_recording = false
	await _hold(seconds)
	_recording = was


func _still(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, name])


func _shake_file_exists() -> bool:
	return ResourceLoader.exists("res://scripts/fx/shake.gd")


# ---- the takes ----

func _battle() -> void:
	var battle: Control = (load("res://scenes/modes/battle.tscn") as PackedScene).instantiate()
	root.add_child(battle)
	battle.begin({"hp": 30, "max_hp": 30, "atk": 8, "def": 2, "likes": 40, "rank": 0, "enemy_id": "troll_bait", "level": 3, "inventory": [], "equipment": {}, "flags": {}, "seed": 3, "area": "S"})
	await _skip(1.2)
	_start("battle")
	await _hold(0.2)
	battle._apply_fx({"fx": "player_hit", "dmg": 12, "crit": true})
	await _hold(0.6)
	battle._apply_fx({"fx": "enemy_hit", "dmg": 4})
	await _hold(0.6)
	battle._apply_fx({"fx": "enemy_hit", "dmg": 12})
	await _hold(0.7)
	battle._apply_fx({"fx": "enemy_out"})
	await _hold(0.7)
	_stop()
	battle.queue_free()
	await process_frame


func _stage(id: String, extra := {}) -> Node:
	var st: Node = (load("res://scenes/modes/stage.tscn") as PackedScene).instantiate()
	root.add_child(st)
	var ctx := {"stage_id": id, "seed": 5, "max_hp": 100, "hp": 100, "flags": {}}
	ctx.merge(extra, true)
	st.begin(ctx)
	await _skip(1.2)  # the go phase
	return st


func _stomp() -> void:
	var st := await _stage("B1")
	var enemy: Node = _first_stompable(st)
	var body = st.player.body
	body.pos = Vector2(enemy.position.x, enemy.position.y - 22.0)
	body.vel = Vector2(0.0, 150.0)
	body.on_floor = false
	st.player.position = body.pos
	st._snap_camera()
	_start("stomp")
	await _hold(0.9)
	st.player.invuln = 0.0
	st.hurt_player(0.2, st.player.position.x + 10.0)
	await _hold(0.8)
	_stop()
	st.queue_free()
	await process_frame


## The first enemy of the stage that is not a Betestroll (it hides and cannot be stomped while it lies in wait).
func _first_stompable(st: Node) -> Node:
	for i in st.data.enemies.size():
		if String(st.data.enemies[i].type) == "bait":
			continue
		for actor in st.actors():
			if actor.key == "e%d" % i or actor.key.begins_with("e%d." % i):  # a Spambotten comes in a pack: e2.0, e2.1, ...
				return actor
	return st.actors()[0]


func _boss() -> void:
	var st := await _stage("B1", {"debug_start": "arena", "flags": {"invincible": true}})
	await _skip(0.1)
	st.player.place_at(Vector2i(st.data.arena_col() + 3, st.data.checkpoints.back().y))
	st._snap_camera()
	# The boss's intro box: tap btn_a until the fight starts.
	for i in 400:
		if st.boss != null and st.boss.started:
			break
		_tap(&"btn_a")
		await _skip(0.1)
	await _skip(1.2)
	st.player.position = st.boss.position + Vector2(-30.0, -10.0)
	st.player.body.pos = st.player.position
	_start("boss")
	await _hold(0.2)
	st.boss._take_hit()
	await _hold(1.0)
	st.boss._flash = 0.0
	st.boss._take_hit()
	await _hold(0.8)
	st.boss._flash = 0.0
	st.boss._take_hit()
	await _hold(2.0)
	_stop()
	st.queue_free()
	await process_frame


func _coin() -> void:
	var st := await _stage("B1")
	var tile: Vector2i = st.data.coins[0]
	st.player.place_at(Vector2i(tile.x - 3, tile.y))
	st._snap_camera()
	await _skip(0.1)
	_start("coin")
	await _hold(0.2)
	st.player.place_at(tile)
	await _hold(1.0)
	_stop()
	st.queue_free()
	await process_frame


func _boot_main() -> Node:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.show_title = false
	root.add_child(main)
	await _skip(0.8)
	root.get_node("Profile").in_game = true
	return main


func _likes() -> void:
	var main := await _boot_main()
	var profile := root.get_node("Profile")
	_start("likes")
	await _hold(0.3)
	profile.add_likes(12)
	await _hold(1.6)
	_stop()
	main.queue_free()
	await process_frame


func _rank() -> void:
	var main := await _boot_main()
	var profile := root.get_node("Profile")
	_start("rank")
	await _hold(0.3)
	profile.add_points(400)
	await _hold(3.2)
	_stop()
	main.queue_free()
	await process_frame


func _settings() -> void:
	var screen: Node = (load("res://scripts/ui/settings_screen.gd") as GDScript).new()
	root.add_child(screen)
	screen.open()
	await _skip(0.3)
	await _still("settings")
	screen.queue_free()
	await process_frame


## A tap of an action: pressed now, released next frame.
func _tap(action: StringName) -> void:
	var press := InputEventAction.new()
	press.action = action
	press.pressed = true
	Input.parse_input_event(press)
	var release := InputEventAction.new()
	release.action = action
	release.pressed = false
	Input.parse_input_event.call_deferred(release)
