# res://tools/shoot_battle.gd
extends SceneTree
## Not a check: takes screenshots of the battle screen in the real engine, one per enemy, so a layout or a sprite can be seen
## in place. Needs a renderer: xvfb-run -a godot --path . --rendering-method gl_compatibility --script res://tools/shoot_battle.gd -- --out=<dir> [enemy ...]
## (no enemy ids = all eight; a boss_ id fights its boss battle and shoots its poses too; `mod_fake`, the hack act's Falsk moderator, fights at
## level 10 as on the map). The enemy plays its first line, then the shot is taken once the intro typed out; `hurt` also
## takes the hit pose of both sides, and `fx` plays an attack so the spark and the damage number are in the frame.

const BOSSES: Array[String] = ["boss_beige", "boss_gpu", "boss_psu", "boss_troll", "boss_gate"]
## The area whose room a boss's link is in, which is the area the fight reports (and so the backdrop it stands on).
const BOSS_AREAS: Array[String] = ["D", "G", "K", "O", "S"]
const ENEMIES: Array[String] = ["troll_bait", "troll_pedant", "troll_whiner", "bot_spam", "bot_scalper", "fan_intal", "fan_amdo", "fan_nvidja"]

var _out := "user://shots"


func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var ids: Array[String] = []
	for a in args:
		if a.begins_with("--out="):
			_out = a.substr(6)
		else:
			ids.append(a)
	if ids.is_empty():
		ids = ENEMIES
	DirAccess.make_dir_recursive_absolute(_out)
	root.get_node("Audio").persist = false
	TranslationServer.set_locale("sv")
	var art: GDScript = load("res://scripts/modes/battle_art.gd")
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.show_title = false
	root.add_child(main)
	await process_frame
	var em := root.get_node("EncounterManager")
	for id in ids:
		var boss := id.begins_with("boss_")
		if boss:
			em.start({"kind": "boss", "stage_id": "B%d" % (BOSSES.find(id) + 1), "mode": "battle", "level": 1, "enemy_id": id, "seed": 5, "area": BOSS_AREAS[BOSSES.find(id)]})
		else:
			em.start({"kind": "wild", "zone_id": "S2", "mode": "battle", "level": 10 if id == "mod_fake" else 3, "enemy_id": id, "seed": 5, "area": "S"})
		await _wait(func() -> bool: return em.mode_node != null, 30.0)
		var battle: Node = em.mode_node
		await _wait(func() -> bool: return false, 1.5)
		await _shot("%s_intro" % id)
		if boss:
			for pose in ["telegraph", "dazed"]:
				battle._set_enemy_pose(pose)
				await process_frame
				await _shot("%s_pose_%s" % [id, pose])
			battle._set_enemy_pose("idle")
		battle._marker.visible = true
		if id == "bot_spam":
			for copy in battle._copies:
				copy.visible = true
		await process_frame
		await _shot("%s_marker" % id)
		battle._marker.visible = false
		for copy in battle._copies:
			copy.visible = false
		battle._enemy.texture = art.foe(id, true)
		battle._player.texture = art.player("hurt")
		await process_frame
		await _shot("%s_hurt" % id)
		battle._player.texture = art.player("attack")
		await process_frame
		await _shot("%s_attack" % id)
		battle._enemy.texture = battle._enemy_idle
		battle._player.texture = battle._player_idle
		battle._apply_fx({"fx": "player_hit", "dmg": 12, "crit": true})
		await _wait(func() -> bool: return false, 0.25)
		await _shot("%s_fx" % id)
		battle._apply_fx({"fx": "enemy_hit", "dmg": 7})
		await _wait(func() -> bool: return false, 0.25)
		await _shot("%s_hit_me" % id)
		battle._apply_fx({"fx": "enemy_miss"})
		await _wait(func() -> bool: return false, 0.4)
		await _shot("%s_miss_me" % id)
		battle._apply_fx({"fx": "player_miss"})
		await _wait(func() -> bool: return false, 0.4)
		await _shot("%s_miss_it" % id)
		battle._apply_fx({"fx": "enemy_out"})
		await _wait(func() -> bool: return false, 0.2)
		await _shot("%s_poof" % id)
		battle.queue_free()
		em.running = false
		await _wait(func() -> bool: return false, 0.3)
	quit(0)


## Waits for `done` or `seconds` of real time, frames being as fast as the software renderer makes them.
func _wait(done: Callable, seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end and not done.call():
		await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [_out, name])
