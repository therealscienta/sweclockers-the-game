# res://scripts/modes/stage_player.gd
class_name StagePlayer
extends Node2D
## The mascot in a stage (S7): reads the buttons, steps its `StageBody` and draws the pose. Jump is btn_a (or btn_up).
## It knows nothing of HP or lives: `Stage` hurts, heals and respawns it. A bot (tools/check_s7.gd) sets `input_source`,
## a Callable returning {dir, pressed, held}, instead of using the keyboard.

var stage: Stage
var body: StageBody
var input_source := Callable()
## Seconds of invulnerability left (a hit gives ST_INVULN_SEC, a respawn ST_SPAWN_INVULN_SEC); the sprite flickers.
var invuln := 0.0
var _hurt_left := 0.0
var _stomp_left := 0.0
var _anim := 0.0
var _was_held := false

const HURT_POSE_SEC := 0.3
const STOMP_POSE_SEC := 0.15


func setup(owner_stage: Stage) -> void:
	stage = owner_stage
	body = StageBody.new(Game.const_float)


## Standing at `tile` (a layout tile), feet on its bottom edge.
func place_at(tile: Vector2i) -> void:
	body.place(Vector2(tile.x * StageData.TILE + StageData.TILE * 0.5, (tile.y + 1) * StageData.TILE))
	invuln = 0.0
	_hurt_left = 0.0
	_stomp_left = 0.0
	position = body.pos
	queue_redraw()


func rect() -> Rect2:
	return body.rect()


func tick(dt: float, world: StageWorld, controllable := true) -> void:
	var input := _read_input() if controllable else {"dir": 0, "pressed": false, "held": false}
	body.step(int(input.dir), bool(input.pressed), bool(input.held), dt, world)
	if body.jumped and stage != null:
		stage.sfx.emit(&"jump")
	position = body.pos
	invuln = maxf(invuln - dt, 0.0)
	_hurt_left = maxf(_hurt_left - dt, 0.0)
	_stomp_left = maxf(_stomp_left - dt, 0.0)
	_anim += dt
	queue_redraw()


## Falling, with the feet no lower than `margin` px under the top of `target`: a stomp (the margin grows with the speed).
func can_stomp(target: Rect2) -> bool:
	var margin := Game.const_float("ST_STOMP_MARGIN") + maxf(body.vel.y, 0.0) / 60.0
	return body.vel.y > 0.0 and body.pos.y <= target.position.y + margin


func stomp_bounce() -> void:
	if stage != null:
		stage.sfx.emit(&"stomp")
	body.bounce(Game.const_float("ST_JUMP_VEL") if _jump_held() else Game.const_float("ST_STOMP_BOUNCE"), _jump_held())
	_stomp_left = STOMP_POSE_SEC


## True for a moment after a stomp: the mascot is still rising out of what it landed on, so a thing that survives the stomp
## (a boss, the spam wall) does not hurt it on the way up.
func recently_stomped() -> bool:
	return _stomp_left > 0.0


func knock_back(from_x: float) -> void:
	var away := 1.0 if body.pos.x >= from_x else -1.0
	body.vel = Vector2(away * Game.const_float("ST_KNOCKBACK_X"), -Game.const_float("ST_KNOCKBACK_Y"))
	body.on_floor = false
	body.platform = null
	_hurt_left = HURT_POSE_SEC


func _read_input() -> Dictionary:
	if input_source.is_valid():
		return input_source.call()
	var left := Input.is_action_pressed(&"btn_left")
	var right := Input.is_action_pressed(&"btn_right")
	var held := _jump_held()
	var pressed := held and not _was_held
	_was_held = held
	return {"dir": int(right) - int(left), "pressed": pressed, "held": held}


func _jump_held() -> bool:
	if input_source.is_valid():
		return bool(input_source.call().held)
	return Input.is_action_pressed(&"btn_a") or Input.is_action_pressed(&"btn_up")


func pose() -> String:
	if _hurt_left > 0.0:
		return "hurt"
	if _stomp_left > 0.0:
		return "stomp"
	if not body.on_floor:
		return "jump" if body.vel.y < 0.0 else "fall"
	return "run" if absf(body.vel.x) > 8.0 else "idle"


func _draw() -> void:
	if body == null:
		return
	if invuln > 0.0 and int(invuln * 14.0) % 2 == 0:
		return  # the flicker
	StageArt.draw_swec(self, Vector2.ZERO, pose(), int(_anim * 10.0), body.facing < 0)


## After a box of text: the button that closed it must not count as a jump press.
func absorb_input() -> void:
	_was_held = _jump_held()
