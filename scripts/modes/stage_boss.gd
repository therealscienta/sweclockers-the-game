# res://scripts/modes/stage_boss.gd
class_name StageBoss
extends StageActor
## What the four bosses of the boss stages share (S7, docs/GDD-systems.md section 5): the hit count the HUD shows, the
## stomp rules, the flicker after a hit, the defeat and the hazards a boss throws (which die with it and come back with
## `reset_cycle()` after a lost life). `StageBosses` has the four bosses and the factory.
##
## A stomp on the weak point while the boss is `vulnerable()` is a hit; a stomp at any other time only bounces the mascot;
## anything else that touches the body hurts by `ST_BOSS_HIT_PCT`. The boss keeps its hits when the mascot loses a life.

signal defeated

## The blasts of the defeat: x and y from the middle of the body, and the seconds after the last hit that each one starts.
const BLASTS: Array[Vector3] = [Vector3(0, 0, 0.0), Vector3(-9, -5, 0.25), Vector3(9, 4, 0.45)]
const BLAST_FPS := 12.0

var boss_id := ""
var hits_total := 3
var hits_taken := 0
var started := false
var finished := false
var facing := -1
var home := Vector2.ZERO
var _t := 0.0
var _anim := 0.0
var _flash := 0.0
var _blasts_fired := 0
var _hazards: Array[StageActor] = []


## The fight begins: after a short pause the first attack.
func start() -> void:
	started = true
	home = position
	_t = Game.const_float("BOSS_START_PAUSE_SEC")
	_on_start()


## After a lost life: the pattern begins again from its start, with the hits kept.
func reset_cycle() -> void:
	_clear_hazards()
	_flash = 0.0
	if started and not finished:
		_on_reset()


## True while a stomp on the weak point counts as a hit.
func vulnerable() -> bool:
	return false


## The name of the pattern state the boss is in (tools/check_s7.gd reads it).
func state_name() -> String:
	return ""


## Where a stomp counts (the top of the body unless a boss says otherwise).
func weak_rect() -> Rect2:
	return hit_rect()


## Where the mascot should land next to score a hit, or an empty rectangle while nothing can be hit (the bot of
## tools/check_s7.gd steers by it).
func stomp_rect() -> Rect2:
	return weak_rect() if started and not finished and vulnerable() else Rect2()


func tick(dt: float) -> void:
	_anim += dt
	_flash = maxf(_flash - dt, 0.0)
	if finished:
		_t -= dt
		_fire_blasts()
		if _t <= 0.0:
			visible = false
	elif started:
		_fight(dt)
	queue_redraw()


func on_player_touch(player: StagePlayer) -> void:
	if finished or not started:
		return
	if player.can_stomp(weak_rect()):
		player.stomp_bounce()
		if vulnerable() and _flash <= 0.0:
			_take_hit()
		else:
			stage.sfx.emit(&"hit")
	elif _contact_harms() and not player.recently_stomped():
		stage.hurt_player(Game.const_float("ST_BOSS_HIT_PCT"), position.x, self)


func _take_hit() -> void:
	hits_taken += 1
	_flash = Game.const_float("BOSS_HIT_FLASH_SEC")
	stage.sfx.emit(&"enemy_defeated")
	stage.boss_hit(stage.player.position)
	if hits_taken >= hits_total:
		_defeat()
	else:
		_on_hit()


## The shake, the specks and the hit-stop of each blast of the defeat, when its explosion starts (`_paint_blasts` draws them).
func _fire_blasts() -> void:
	var elapsed := Game.const_float("BOSS_DEFEAT_SEC") - _t
	while _blasts_fired < BLASTS.size() and elapsed >= BLASTS[_blasts_fired].z:
		var spec := BLASTS[_blasts_fired]
		stage.blasted(position + Vector2(spec.x, spec.y - box.y * 0.5))
		_blasts_fired += 1


func _defeat() -> void:
	finished = true
	_blasts_fired = 0
	_t = Game.const_float("BOSS_DEFEAT_SEC")
	_clear_hazards()
	stage.hud.clear_prompt()
	_on_defeat()
	print("[S7] boss defeated ", boss_id, " hits ", hits_taken)
	defeated.emit()


func _contact_harms() -> bool:
	return true


func _on_start() -> void:
	pass


func _on_reset() -> void:
	pass


func _on_hit() -> void:
	pass


func _on_defeat() -> void:
	pass


func _fight(_dt: float) -> void:
	pass


func _add_hazard(hazard: StageActor) -> void:
	stage.add_actor(hazard)
	_hazards.append(hazard)


func _clear_hazards() -> void:
	for hazard in _hazards:
		if is_instance_valid(hazard):
			hazard.die(false)
	_hazards.clear()


## How many of the hazards of one kind (a script) still exist.
func _count_hazards(kind: Script) -> int:
	var n := 0
	for hazard in _hazards:
		if is_instance_valid(hazard) and not hazard.dead and hazard.get_script() == kind:
			n += 1
	return n


## The boss's remark: `prefix` plus a number from 1 to `variants`, in the line under the HUD band.
func _remark(prefix: String, variants: int, seconds := 2.0) -> void:
	stage.hud.bark(Loc.text("%s_%d" % [prefix, stage.rng.randi_range(1, variants)]), seconds)


func _face_player() -> void:
	facing = 1 if stage.player.position.x >= position.x else -1


## The sprite P-06 draws for `anim` (`idle`, the attack poses, `hurt`), or null while the file is not in the repo.
func _strip(anim: String) -> Texture2D:
	return StageArt.boss_strip(boss_id, anim)


## The strip a boss shows in the state it is in (a boss overrides these three). The sprites face left, toward the mascot
## walking in, and are mirrored only if `facing` turns right.
func _sprite_anim() -> String:
	return "idle"


func _sprite_frame() -> int:
	return int(_anim * 3.0)


## Where the sprite is nudged from the feet (the shaking of a wind-up).
func _sprite_offset() -> Vector2:
	return Vector2.ZERO


## True while the `hurt` frame stands in for the boss: the first half of the flicker after a hit, and the blink-out of
## the defeat. (The second half flickers the normal pose, so the grace time still reads.) Needs the strip to be drawn.
func _hurt_shown() -> bool:
	return _strip("hurt") != null and (finished or _flash > Game.const_float("BOSS_HIT_FLASH_SEC") * 0.5)


func _draw() -> void:
	_draw_body()
	if finished:
		_paint_blasts()


## The blasts of the defeat, over the blinking boss: P-06's `explosion` strip (32x32, six frames at 12 a second), three times, on the
## middle of the body and a little to each side, each starting later than the one before. Nothing while the strip is not drawn.
func _paint_blasts() -> void:
	var blast := StageArt.strip("fx", "spr_fx_explosion_boom")
	if blast == null:
		return
	var elapsed := Game.const_float("BOSS_DEFEAT_SEC") - _t
	var frames := maxi(blast.get_width() / blast.get_height(), 1)
	for spec in BLASTS:
		var frame := int((elapsed - spec.z) * BLAST_FPS)
		if frame >= 0 and frame < frames:
			StageArt.draw_frame(self, blast, frame, Vector2(spec.x, spec.y - box.y * 0.5 + blast.get_height() * 0.5))


func _draw_body() -> void:
	if finished and int(_t * 14.0) % 2 == 0:
		return  # the blink-out of the defeat
	if _hurt_shown():
		StageArt.draw_frame(self, _strip("hurt"), 0, Vector2.ZERO, facing > 0)
		return
	if _flash > 0.0 and not finished and int(_flash * 16.0) % 2 == 0:
		return
	_paint()


## The sprite if it is drawn, otherwise the placeholder, then the marks that go on either (`_paint_overlay`).
func _paint() -> void:
	var texture := _strip(_sprite_anim())
	if texture != null:
		StageArt.draw_frame(self, texture, _sprite_frame(), _sprite_offset(), facing > 0)
	else:
		_paint_code()
	_paint_overlay()


## The boss drawn from palette rectangles in the size of its frame.
func _paint_code() -> void:
	pass


## The red mark over a boss that is about to act or can be stomped.
func _paint_overlay() -> void:
	pass
