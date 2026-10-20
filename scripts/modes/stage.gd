# res://scripts/modes/stage.gd
class_name Stage
extends Node2D
## S7: a side-scrolling boss stage (docs/GDD-systems.md section 5, docs/GDD-tech.md section 14). The EncounterManager adds
## this scene as the mode of a `boss` row of data/encounters.csv, calls `begin(ctx)` and takes the `finished(result)` back.
##
## The stage owns its camera, HP for the run, lives, Like coins, checkpoints and the clock, and reports only
## `{outcome: clear|fail, hp, likes_delta, points_delta, tier}`: it never touches `Profile`. A clear on the first win of
## a stage pays the coins, the clear bonus and the time bonus (a replay pays nothing); a fail, with all lives gone,
## pays and costs nothing.
##
## `ctx` is the EncounterManager's context with `stage_id` (B1 to B4). Debug keys: `seed` (the random numbers),
## `debug_start: "arena"` (begin at the arena checkpoint).

signal finished(result: Dictionary)
## A sound for the audio manager (S10): the names are the files of assets/audio/sfx without the extension.
signal sfx(sound: StringName)
## A track that plays once, for the audio manager (S10): `victory` when the clear card opens.
signal jingle(id: StringName)

enum Phase { GO, PLAY, DYING, TALK, ENDING, DONE, DEFEAT }

const TILE := StageData.TILE
## The stage sits this far down in the 180 px view, like the overworld rooms (176 px high).
const WORLD_TOP := 2
const VIEW := Vector2(320, 180)
const PIT_DEPTH := 24.0
const RESULT_INPUT_DELAY := 0.6

var data: StageData
var world: StageWorld
var ctx: Dictionary = {}
var player: StagePlayer
var boss: StageBoss
var hud: StageHud
var rng := RandomNumberGenerator.new()
var phase := Phase.GO
## Simulation seconds: the animations, the platforms and the steam run on it. It stops while the player talks.
var time := 0.0
## Seconds of play, for the time bonus: the whole run, retries included, without the talking.
var run_time := 0.0
var hp := 0
var max_hp := 1
var lives := 0
## The lives a run began with, for the row of life icons in the HUD.
var lives_start := 0
## Hits taken (not the damage over time): 0, 1, up to 3 or more decides the grade.
var hits := 0
var first_clear := true
var exit_open := false
var arena_active := false
## The boss sets this while GrillForce is hot: the arena's steam jets and shimmer only run then.
var arena_hot := false
var invincible: bool:
	get:
		return bool(_flags().get("invincible", false))

## The screen shake of the juice pass (M6): the camera's offset in whole pixels. The HUD is its own layer and stays put.
var shake := Shake.new()

var _frozen := false  ## the stage stands still for a beat after an impact (hit-stop)
var _view: StageView
var _world_root: Node2D
var _actors_root: Node2D
var _camera: Camera2D
var _actors: Array[StageActor] = []
var _collected: Array[Vector2i] = []  ## the coins in the bag, oldest first
var _banked: Array[Vector2i] = []  ## the first coins of the bag that a checkpoint made safe
var _stolen: Dictionary[Vector2i, bool] = {}  ## held by a Skalpbotten, hidden from the world
var _coin_block: Dictionary[Vector2i, float] = {}  ## dropped coins cannot be picked up again at once
var _killed: Dictionary[String, bool] = {}
var _killed_banked: Dictionary[String, bool] = {}
var _baits_gone: Dictionary[Vector2i, bool] = {}
var _reached: Array[int] = []
var _arena_armed := false
var _respawn_tile := Vector2i.ZERO
var _cam_x := 0.0
var _cam_min := 0.0
var _go_left := 0.0
var _dying_left := 0.0
var _defeat_left := 0.0
var _dot_carry := 0.0
var _burn_left := 0.0
var _heat_in := 0.0
var _tips_shown: Dictionary[String, bool] = {}
var _ending_left := 0.0
var _result: Dictionary = {}


func _ready() -> void:
	add_to_group(&"stage")


func begin(c: Dictionary) -> void:
	ctx = c
	data = StageData.load_stage(String(ctx.get("stage_id", "")))
	if data == null:
		_finish.call_deferred({"outcome": "fail", "hp": int(ctx.get("hp", 1))})
		return
	if ctx.has("seed"):
		rng.seed = int(ctx.seed)
	else:
		rng.randomize()
	world = StageWorld.new(data)
	max_hp = maxi(int(ctx.get("max_hp", Game.const_int("HP_BASE"))), 1)
	hp = max_hp  # the stage door heals fully
	lives = Game.const_int("ST_LIVES") + (Game.const_int("PERK_LEGEND_LIVES") if int(ctx.get("rank", 0)) >= Profile.RANK_LEGEND else 0)
	lives_start = lives
	first_clear = not bool(_flags().get("boss_%d" % data.number, false))
	_build()
	_respawn_tile = data.start
	player.place_at(data.start)
	_spawn_enemies()
	_snap_camera()
	phase = Phase.GO
	_go_left = Game.const_float("ST_GO_SEC")
	hud.bark(Loc.text("boss_start_go"), _go_left)
	if String(ctx.get("debug_start", "")) == "arena":
		_debug_to_arena()
	print("[S7] begin ", data.id, " lives ", lives, " first_clear ", first_clear)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and shake != null:  # the frozen picture under the pause menu sits still
		shake.reset()
		if _camera != null:
			_camera.offset = Vector2.ZERO


func _flags() -> Dictionary:
	return ctx.get("flags", Dialogue.flags)


func _build() -> void:
	_world_root = Node2D.new()
	_world_root.position = Vector2(0, WORLD_TOP)
	add_child(_world_root)
	_view = StageView.new()
	_world_root.add_child(_view)
	_view.setup(self)
	_actors_root = Node2D.new()
	_world_root.add_child(_actors_root)
	player = StagePlayer.new()
	_world_root.add_child(player)
	player.setup(self)
	_camera = Camera2D.new()
	add_child(_camera)
	_camera.make_current()
	shake = Shake.new(Game.const_float("FX_SHAKE_STEP_SEC"))
	hud = StageHud.new()
	add_child(hud)
	hud.setup(self)


# ---- the tick ----

func _physics_process(dt: float) -> void:
	if data == null:
		return
	match phase:
		Phase.GO:
			_go_left -= dt
			time += dt
			world.advance(time)
			if _go_left <= 0.0:
				phase = Phase.PLAY
		Phase.PLAY:
			_play(dt)
		Phase.DYING:
			_dying_left -= dt
			if _dying_left <= 0.0:
				_after_death()
		Phase.DEFEAT:
			# The mascot stands still while the beaten boss blinks out, then the boss has its last line.
			time += dt
			world.advance(time)
			boss.tick(dt)
			_defeat_left -= dt
			if _defeat_left <= 0.0:
				_boss_last_line()
	_update_camera(dt)
	hud.refresh()


func _process(delta: float) -> void:
	shake.tick(delta)
	if _camera != null:
		_camera.offset = Vector2(shake.offset())
	if phase != Phase.ENDING:
		return
	_ending_left -= delta
	if _ending_left <= 0.0 and (Input.is_action_just_pressed(&"btn_a") or Input.is_action_just_pressed(&"btn_b")):
		_finish(_result)


func _play(dt: float) -> void:
	time += dt
	run_time += dt
	world.advance(time)
	for tile in _coin_block.keys():
		_coin_block[tile] -= dt
		if _coin_block[tile] <= 0.0:
			_coin_block.erase(tile)
	player.tick(dt, world)
	if player.body.pos.y > StageData.ROWS * TILE + PIT_DEPTH:
		_lose_life(&"pit")
		return
	for actor in _actors:
		if is_instance_valid(actor) and not actor.dead:
			actor.tick(dt)
	_touch_tiles(dt)
	if phase != Phase.PLAY:
		return
	_touch_actors()
	_cleanup()
	_check_events()
	if hp <= 0 and phase == Phase.PLAY:
		_lose_life(&"hp")


## Tiles that hurt, pay or save: spikes, fire, steam, heat, coins, bait coins, checkpoints and the exit.
func _touch_tiles(dt: float) -> void:
	var body := player.rect()
	for tile in data.coins:
		if coin_visible(tile) and not _coin_block.has(tile) and Rect2(tile * TILE + Vector2i(3, 3), Vector2(10, 10)).intersects(body):
			_collected.append(tile)
			sfx.emit(&"like_earned")
			coin_fx(Vector2(tile * TILE) + Vector2(TILE, TILE) * 0.5)
	for tile in data.spikes:
		if Rect2(tile * TILE + Vector2i(2, 8), Vector2(12, 8)).intersects(body):
			if hurt_player(Game.const_float("ST_SPIKE_PCT"), tile.x * TILE + 8.0, &"spike"):
				break
	for tile in data.fires:
		if Rect2(tile * TILE + Vector2i(3, 6), Vector2(10, 10)).intersects(body):
			if hurt_player(Game.const_float("ST_FIRE_PCT"), tile.x * TILE + 8.0, &"fire"):
				_burn_left = Game.const_float("ST_BURN_SEC")
			break
	for tile in data.baits:
		if not _baits_gone.has(tile) and Rect2(tile * TILE + Vector2i(3, 3), Vector2(10, 10)).intersects(body):
			_baits_gone[tile] = true
			hurt_player(Game.const_float("ST_CONTACT_PCT"), tile.x * TILE + 8.0, &"bait")
	for i in data.jets.size():
		if jet_state(i) == 2 and jet_rect(i).intersects(body):
			hurt_player(Game.const_float("ST_STEAM_PCT"), data.jets[i].x * TILE + 8.0, &"steam")
	var in_heat := false
	for tile in data.shimmer:
		if shimmer_active(tile) and Rect2(tile * TILE, Vector2(TILE, TILE)).intersects(body):
			in_heat = true
			break
	_heat_in = _heat_in + dt if in_heat else 0.0
	var dps := 0.0
	if _heat_in >= Game.const_float("ST_HEAT_ZONE_DELAY_SEC"):
		dps += Game.const_float("ST_HEAT_ZONE_PCT_PER_SEC")
	if _burn_left > 0.0:
		_burn_left -= dt
		dps += Game.const_float("ST_BURN_PCT_PER_SEC")
	if dps > 0.0:
		_damage_over_time(dps * dt)


func _touch_actors() -> void:
	var body := player.rect()
	for actor in _actors:
		if phase != Phase.PLAY:
			return
		if is_instance_valid(actor) and not actor.dead and actor.hit_rect().intersects(body):
			actor.on_player_touch(player)


func _cleanup() -> void:
	for i in range(_actors.size() - 1, -1, -1):
		var actor := _actors[i]
		if not is_instance_valid(actor) or actor.dead:
			_actors.remove_at(i)
			if is_instance_valid(actor):
				actor.queue_free()


## Checkpoints, the arena, the exit and the tips.
func _check_events() -> void:
	var body := player.rect()
	for i in data.checkpoints.size():
		var tile := data.checkpoints[i]
		# A flag is a column of the whole stage height, so jumping over it counts.
		if not _reached.has(i) and Rect2(tile.x * TILE, 0, TILE, StageData.ROWS * TILE).intersects(body):
			_reach_checkpoint(i)
	if _arena_armed and not arena_active and player.position.x >= (data.arena_col() + 1) * TILE + 8:
		_enter_arena()
		return
	if exit_open and Rect2(data.exit_tile * TILE, Vector2(TILE, TILE)).intersects(body):
		_reach_exit()
		return
	if first_clear:
		for tip in data.tips:
			if not _tips_shown.has(tip.key) and player.position.x >= tip.col * TILE:
				_tips_shown[tip.key] = true
				toast(tip.key)
				break


# ---- coins ----

func coin_visible(tile: Vector2i) -> bool:
	return not _collected.has(tile) and not _stolen.has(tile)


func bait_visible(tile: Vector2i) -> bool:
	return not _baits_gone.has(tile)


func coin_count() -> int:
	return _collected.size()


## Takes up to `n` coins that no checkpoint has banked out of the bag, newest first. With `hold` they stay hidden (a thief
## carries them) until `give_back` or `release`; without it they lie where they were picked up.
func take_coins(n: int, hold: bool) -> Array[Vector2i]:
	var taken: Array[Vector2i] = []
	while taken.size() < n and _collected.size() > _banked.size():
		var tile: Vector2i = _collected.pop_back()
		taken.append(tile)
		if hold:
			_stolen[tile] = true
		else:
			_coin_block[tile] = 1.5
	return taken


func give_back(tiles: Array[Vector2i]) -> void:
	for tile in tiles:
		_stolen.erase(tile)
		_collected.append(tile)


func release(tiles: Array[Vector2i]) -> void:
	for tile in tiles:
		_stolen.erase(tile)
		_coin_block[tile] = 1.5


# ---- hazards that run on the clock ----

## 0 quiet, 1 warning puffs, 2 the plume. Neighbouring jets are out of step by ST_STEAM_STAGGER_SEC; the arena's jets
## wait for the boss (`arena_hot`).
func jet_state(index: int) -> int:
	var jet := data.jets[index]
	if jet.x >= data.arena_col() and not arena_hot:
		return 0
	var on := Game.const_float("ST_STEAM_ON_SEC")
	var off := Game.const_float("ST_STEAM_OFF_SEC")
	var u := fposmod(time + index * Game.const_float("ST_STEAM_STAGGER_SEC"), on + off)
	if u < on:
		return 2
	return 1 if u >= on + off - Game.const_float("ST_STEAM_WARN_SEC") else 0


func jet_rect(index: int) -> Rect2:
	var jet := data.jets[index]
	var height := Game.const_float("ST_STEAM_TILES") * TILE
	return Rect2(jet.x * TILE + 3, jet.y * TILE - height, 10, height)


func shimmer_active(tile: Vector2i) -> bool:
	return tile.x < data.arena_col() or arena_hot


func checkpoint_active(tile: Vector2i) -> bool:
	var index := data.checkpoints.find(tile)
	return index >= 0 and _reached.has(index)


# ---- damage, lives, respawn ----

## A hit of `pct` of max HP from the side of `from_x`. False while the player cannot be hit (invulnerable, cheating,
## not playing). `source` is only for the log.
func hurt_player(pct: float, from_x: float, source: Variant = null) -> bool:
	if phase != Phase.PLAY or player.invuln > 0.0 or invincible:
		return false
	hp = maxi(hp - maxi(roundi(max_hp * pct), 1), 0)
	hits += 1
	player.invuln = Game.const_float("ST_INVULN_SEC")
	player.knock_back(from_x)
	sfx.emit(&"hurt")
	jolt("ST_HURT")
	hit_stop("FX_HITSTOP_HURT_SEC")
	print("[S7] hit ", source if source is StringName else "actor", " hp ", hp, "/", max_hp, " hits ", hits)
	return true


func _damage_over_time(pct: float) -> void:
	if invincible:
		return
	_dot_carry += max_hp * pct
	var whole := floori(_dot_carry)
	if whole > 0:
		_dot_carry -= whole
		hp = maxi(hp - whole, 0)


func _lose_life(reason: StringName) -> void:
	phase = Phase.DYING
	lives -= 1
	_dying_left = Game.const_float("ST_DEATH_SEC")
	player.visible = false
	sfx.emit(&"error")
	jolt("ST_LIFE")
	var line := Loc.text("boss_life_lost", {"n": lives})
	if _collected.size() > _banked.size():
		line += "\n" + Loc.text("boss_coins_dropped")
	hud.bark(line, _dying_left)
	print("[S7] life lost (", reason, ") lives ", lives)


func _after_death() -> void:
	if lives <= 0:
		_fail()
	else:
		_respawn()


func _respawn() -> void:
	# The coins since the last checkpoint and the enemies that fell since come back; the boss keeps its hits.
	_collected = _banked.duplicate()
	_stolen.clear()
	_coin_block.clear()
	_killed = _killed_banked.duplicate()
	for actor in _actors:
		if is_instance_valid(actor) and actor != boss:
			actor.queue_free()
	_actors.clear()
	if boss != null and is_instance_valid(boss):
		_actors.append(boss)
		boss.reset_cycle()
	_spawn_enemies()
	hp = max_hp
	_dot_carry = 0.0
	_burn_left = 0.0
	_heat_in = 0.0
	player.visible = true
	player.place_at(_respawn_tile)
	player.invuln = Game.const_float("ST_SPAWN_INVULN_SEC")
	_snap_camera()
	phase = Phase.PLAY


func _reach_checkpoint(index: int) -> void:
	_reached.append(index)
	_respawn_tile = data.checkpoints[index]
	_banked = _collected.duplicate()
	_killed_banked = _killed.duplicate()
	hp = mini(hp + roundi(max_hp * Game.const_float("ST_CHECKPOINT_HEAL_PCT")), max_hp)
	sfx.emit(&"door")
	if index == data.checkpoints.size() - 1:
		_arena_armed = true
		toast("boss_arena")
	else:
		toast("boss_checkpoint")
	print("[S7] checkpoint ", index, " coins banked ", _banked.size())


# ---- enemies ----

func _spawn_enemies() -> void:
	for i in data.enemies.size():
		var spec := data.enemies[i]
		StageEnemies.spawn(self, String(spec.type), spec.tile, "e%d" % i)


func add_actor(actor: StageActor) -> void:
	actor.stage = self
	_actors.append(actor)
	_actors_root.add_child(actor)


## Something to look at that is not an actor (a `StageArt.Ghost`): it draws with the actors and looks after itself.
func add_effect(effect: Node2D) -> void:
	_actors_root.add_child(effect)


func is_killed(key: String) -> bool:
	return _killed.has(key)


func on_enemy_killed(actor: StageActor) -> void:
	if not actor.key.is_empty():
		_killed[actor.key] = true


func actors() -> Array[StageActor]:
	return _actors


func camera_rect() -> Rect2:
	return Rect2(_cam_x, -WORLD_TOP, VIEW.x, VIEW.y)


# ---- the arena and the boss ----

func _enter_arena() -> void:
	arena_active = true
	world.wall_col = data.arena_col() - 1
	_cam_min = data.arena_col() * TILE
	boss = StageBosses.create(data.boss)
	boss.position = Vector2(data.boss_tile.x * TILE + TILE * 0.5, (data.boss_tile.y + 1) * TILE)
	add_actor(boss)
	boss.defeated.connect(_on_boss_defeated, CONNECT_ONE_SHOT)
	print("[S7] arena ", data.id)
	await talk(["boss_%s_intro" % data.boss], "boss_name_%s" % data.boss)
	boss.start()


func _on_boss_defeated() -> void:
	phase = Phase.DEFEAT
	hud.clear_prompt()
	arena_hot = false
	_defeat_left = Game.const_float("BOSS_DEFEAT_SEC")


func _boss_last_line() -> void:
	phase = Phase.TALK
	await talk(["boss_%s_defeat" % data.boss], "boss_name_%s" % data.boss)
	exit_open = true
	phase = Phase.PLAY
	sfx.emit(&"door")
	print("[S7] boss defeated")


func _reach_exit() -> void:
	print("[S7] exit reached")
	await talk(["boss_%s_outro" % data.boss])
	_clear()


# ---- talking, toasts ----

## Boxes of the dialogue autoload at the top of the screen, with the stage frozen. The jump button that closes the last
## box must not also jump.
func talk(keys: Array, speaker := "", vars := {}) -> void:
	var before := phase
	phase = Phase.TALK
	var opts := {"top": true}
	if not speaker.is_empty():
		opts["speaker"] = speaker
	if not vars.is_empty():
		opts["vars"] = vars
	await Dialogue.say(keys, opts)
	player.absorb_input()
	if phase == Phase.TALK:
		phase = before if before != Phase.TALK else Phase.PLAY


func toast(key: String, vars: Dictionary = {}) -> void:
	hud.bark(Loc.text(key, vars), Game.const_float("ST_TOAST_SEC"))


# ---- juice (M6): shake, hit-stop and specks ----

## A screen shake of the sizes in `<name>_PX` and `<name>_SEC` (data/constants.csv, `FX_` rows).
func jolt(name: String) -> void:
	shake.kick(Game.const_int("FX_%s_PX" % name), Game.const_float("FX_%s_SEC" % name))


## The stage stands still for the seconds the constant `key` says (0 is off), a beat on an impact: the engine stops its physics
## ticks and a real-time timer starts them again, so the simulation itself has no idea of it (a check that drives
## `_physics_process` by hand, with the ticks switched off, never freezes). A beat that is running is left to run.
func hit_stop(key: String) -> void:
	var seconds := Game.const_float(key)
	if seconds <= 0.0 or _frozen or not is_physics_processing() or not is_inside_tree():
		return
	_frozen = true
	set_physics_process(false)
	get_tree().create_timer(seconds, true, false, true).timeout.connect(_end_hit_stop, CONNECT_ONE_SHOT)


func _end_hit_stop() -> void:
	_frozen = false
	set_physics_process(true)


## Specks of a `PixelBurst` kind at `at` (stage pixels).
func burst(kind: StringName, at: Vector2, count := -1) -> void:
	if _actors_root != null:
		PixelBurst.spawn(_actors_root, kind, at, count)


## P-06's strip `file` (assets/fx, frames of `cell` px) with its middle on `at` (stage pixels); nothing while it is not drawn.
func strip_fx(file: String, at: Vector2, cell := 16) -> void:
	var fx := StripFx.make(file, at - Vector2(cell, cell) * 0.5, cell)
	if fx != null and _actors_root != null:
		_actors_root.add_child(fx)


## A troll or a bot was stomped: `at` is the middle of its feet.
func stomped(at: Vector2) -> void:
	jolt("ST_STOMP")
	hit_stop("FX_HITSTOP_STOMP_SEC")
	burst(&"stomp", at + Vector2(0.0, -2.0))
	strip_fx("spr_fx_hit_spark_burst", at + Vector2(0.0, -8.0))


## A boss took a stomp: `at` is where the mascot's feet landed.
func boss_hit(at: Vector2) -> void:
	jolt("ST_BOSS_HIT")
	hit_stop("FX_HITSTOP_BOSS_SEC")
	burst(&"spark", at + Vector2(0.0, -2.0))
	strip_fx("spr_fx_hit_spark_burst", at + Vector2(0.0, -6.0))


## One of the blasts of a boss's defeat, centred on `at`.
func blasted(at: Vector2) -> void:
	jolt("ST_BLAST")
	burst(&"blast", at, 8)


## A Like coin was picked up, its middle at `at`.
func coin_fx(at: Vector2) -> void:
	burst(&"coin", at)
	strip_fx("spr_fx_pickup_glint_glint", at)


# ---- the Konami cheat (S12, docs/GDD-tech.md section 17) ----

## The cheat can fire while the run goes: not while the stage talks, loses a life, or shows its end.
func cheat_ready() -> bool:
	return data != null and (phase == Phase.GO or phase == Phase.PLAY)


## The cheat filled HP: this run's, and the forum HP the stage hands back. `invincible` reads the flag live.
func cheat_applied(_invincible: bool) -> void:
	hp = max_hp
	ctx["hp"] = max_hp


## The joke line, with the stage frozen like for any other talk.
func cheat_say(key: String, vars: Dictionary) -> void:
	await talk([key], "", vars)


## The mascot's middle on screen, for the flash.
func cheat_spot() -> Vector2:
	return player.get_global_transform_with_canvas().origin + Vector2(0.0, -player.body.height * 0.5)


## A toast whose text depends on a count: `<prefix>_one` or `<prefix>_other` with `{n}`.
func toast_plural(prefix: String, n: int) -> void:
	hud.bark(Loc.plural(prefix, n), Game.const_float("ST_TOAST_SEC"))


# ---- the end ----

func _clear() -> void:
	var plan := rewards()
	phase = Phase.ENDING
	_ending_left = RESULT_INPUT_DELAY
	_result = {
		"outcome": "clear", "hp": _carried_hp(), "likes_delta": plan.likes, "points_delta": plan.points, "tier": plan.tier,
	}
	hud.show_clear(plan)
	jingle.emit(&"victory")
	print("[S7] clear ", plan)


func _fail() -> void:
	phase = Phase.ENDING
	_ending_left = RESULT_INPUT_DELAY
	_result = {"outcome": "fail", "hp": _carried_hp(), "likes_delta": 0, "points_delta": 0, "tier": ""}
	hud.show_fail()
	print("[S7] fail")


func _finish(result: Dictionary) -> void:
	if phase == Phase.DONE:
		return
	phase = Phase.DONE
	hud.hide_card()
	finished.emit(result)


## The stage has its own HP (the door heals fully), so the forum HP the mascot came with is what goes back.
func _carried_hp() -> int:
	return maxi(int(ctx.get("hp", max_hp)), 1)


## What a clear pays: {coins, tier, hits, time, likes, points, bonus, first}. A replay pays nothing.
func rewards() -> Dictionary:
	var n := data.number
	var coins := _collected.size()
	var tier := grade_for(hits)
	var mult := Game.const_float("RESULT_MULT_" + tier.to_upper())
	var seconds_under := maxi(floori(Game.const_float("ST%d_PAR_SEC" % n) - run_time), 0)
	var bonus := mini(seconds_under * Game.const_int("ST_TIME_POINTS_PER_SEC"), Game.const_int("ST_TIME_POINTS_MAX"))
	var plan := {"coins": coins, "tier": tier, "hits": hits, "time": run_time, "bonus": bonus, "first": first_clear, "likes": 0, "points": 0}
	if first_clear:
		plan.likes = coins * Game.const_int("ST_COIN_LIKES") + roundi(Game.const_float("ST%d_CLEAR_LIKES" % n) * mult)
		plan.points = roundi(Game.const_float("ST_CLEAR_POINTS") * mult) + coins * Game.const_int("ST_COIN_POINTS") + bonus
	return plan


## The tier of a run from the hits taken: toppklass (0), utmarkt (1), bra (up to 3), else missar.
func grade_for(hit_count: int) -> String:
	if hit_count <= Game.const_int("ST_GRADE_HITS_TOPPKLASS"):
		return "toppklass"
	if hit_count <= Game.const_int("ST_GRADE_HITS_UTMARKT"):
		return "utmarkt"
	return "bra" if hit_count <= Game.const_int("ST_GRADE_HITS_BRA") else "missar"


# ---- camera ----

func _update_camera(dt: float) -> void:
	if player == null:
		return
	var target := clampf(player.position.x - VIEW.x * 0.5, _cam_min, data.world_size().x - VIEW.x)
	if arena_active:
		_cam_x = move_toward(_cam_x, target, Game.const_float("ST_CAM_LOCK_SPEED") * dt)
	else:
		_cam_x = target
	_camera.position = Vector2(roundf(_cam_x) + VIEW.x * 0.5, VIEW.y * 0.5)


func _snap_camera() -> void:
	_cam_x = clampf(player.position.x - VIEW.x * 0.5, _cam_min, data.world_size().x - VIEW.x)
	_camera.position = Vector2(roundf(_cam_x) + VIEW.x * 0.5, VIEW.y * 0.5)


## Debug: begin on the arena checkpoint, with the earlier checkpoints counted as reached.
func _debug_to_arena() -> void:
	for i in data.checkpoints.size() - 1:
		_reached.append(i)
	_respawn_tile = data.checkpoints.back()
	player.place_at(_respawn_tile)
	_snap_camera()
