# res://scripts/modes/stage_body.gd
class_name StageBody
extends RefCounted
## The player's platformer physics in a stage (S7, docs/GDD-systems.md section 5): run, jump, early-release jump cut,
## coyote time, jump buffer and landing on solid tiles, one-way tiles and moving platforms. It is plain data and maths,
## so the stage drives it with real input and tools/check_s7.gd drives it with a bot over the same layouts.
##
## It reads its constants through `const_float` (a Callable taking a constants.csv name) instead of the `Game`
## autoload, so a --script check can compile it. `pos` is the middle of the feet; y grows downward.

const EPS := 0.001
const TILE := StageData.TILE

var pos := Vector2.ZERO
var vel := Vector2.ZERO
var facing := 1
var on_floor := false
var platform: StageWorld.Platform = null  ## the moving platform being stood on, if any
## True after the tick that launched a jump from the floor (not a stomp bounce): the jump sound.
var jumped := false
## The layout check plays a weaker player: 90% run speed, 93% jump speed.
var run_scale := 1.0
var jump_scale := 1.0

var width := 10.0
var height := 14.0
var _run := 80.0
var _accel := 800.0
var _friction := 1000.0
var _air := 0.8
var _gravity := 900.0
var _jump := 320.0
var _cut := 0.5
var _max_fall := 400.0
var _coyote_sec := 0.08
var _buffer_sec := 0.1
var _coyote := 0.0
var _buffer := 0.0
var _jumping := false


func _init(const_float: Callable) -> void:
	width = const_float.call("ST_BODY_W")
	height = const_float.call("ST_BODY_H")
	_run = const_float.call("ST_RUN_SPEED")
	_accel = const_float.call("ST_ACCEL")
	_friction = const_float.call("ST_FRICTION")
	_air = const_float.call("ST_AIR_CONTROL")
	_gravity = const_float.call("ST_GRAVITY")
	_jump = const_float.call("ST_JUMP_VEL")
	_cut = const_float.call("ST_JUMP_CUT")
	_max_fall = const_float.call("ST_MAX_FALL")
	_coyote_sec = const_float.call("ST_COYOTE_SEC")
	_buffer_sec = const_float.call("ST_JUMP_BUFFER_SEC")


func rect() -> Rect2:
	return Rect2(pos.x - width * 0.5, pos.y - height, width, height)


## Puts the body down on the floor at `at` (the middle of the feet) with nothing in motion.
func place(at: Vector2) -> void:
	pos = at
	vel = Vector2.ZERO
	on_floor = false
	platform = null
	_coyote = 0.0
	_buffer = 0.0
	_jumping = false


## Copies what is in motion (not the constants) into `other`: the layout check and the bot look ahead on a copy.
func copy_state_to(other: StageBody) -> void:
	other.pos = pos
	other.vel = vel
	other.facing = facing
	other.on_floor = on_floor
	other.platform = platform
	other.run_scale = run_scale
	other.jump_scale = jump_scale
	other._coyote = _coyote
	other._buffer = _buffer
	other._jumping = _jumping


## True when the next tick would start a jump (a buffered press and a floor, or coyote time).
func can_jump() -> bool:
	return _buffer > 0.0 and _coyote > 0.0


## Launches the body upward now (a stomp bounce): the same arc as a jump from the floor, at `speed`.
func bounce(speed: float, held: bool) -> void:
	vel.y = -speed
	on_floor = false
	platform = null
	_coyote = 0.0
	_buffer = 0.0
	_jumping = held and speed >= _jump * jump_scale - EPS


## One tick. `dir` is -1, 0 or 1; `pressed` is a jump press this tick, `held` the jump button still down.
func step(dir: int, pressed: bool, held: bool, dt: float, world: StageWorld) -> void:
	jumped = false
	if platform != null:
		pos += platform.delta
	if dir != 0:
		facing = dir
	var accel := _accel if on_floor else _accel * _air
	var vx0 := vel.x
	if dir != 0:
		vel.x = move_toward(vel.x, dir * _run * run_scale, accel * dt)
	elif on_floor:
		vel.x = move_toward(vel.x, 0.0, _friction * dt)
	_buffer = maxf(_buffer - dt, 0.0)
	_coyote = maxf(_coyote - dt, 0.0)
	if pressed:
		_buffer = _buffer_sec
	if on_floor:
		_coyote = _coyote_sec
	if _buffer > 0.0 and _coyote > 0.0:
		vel.y = -_jump * jump_scale
		_buffer = 0.0
		_coyote = 0.0
		on_floor = false
		platform = null
		_jumping = true
		jumped = true
	if _jumping and not held and vel.y < 0.0:
		vel.y *= _cut
		_jumping = false
	if vel.y >= 0.0:
		_jumping = false
	# The average of the speed before and after the tick, so an arc is the exact parabola whatever the frame rate.
	var vy0 := vel.y
	vel.y = minf(vel.y + _gravity * dt, _max_fall)
	_move_x((vx0 + vel.x) * 0.5 * dt, world)
	_move_y((vy0 + vel.y) * 0.5 * dt, world)


func _move_x(dx: float, world: StageWorld) -> void:
	if dx == 0.0 and vel.x == 0.0:
		return
	var nx := pos.x + dx
	var top := pos.y - height
	var first_row := floori(top / TILE)
	var last_row := floori((pos.y - EPS) / TILE)
	var half := width * 0.5
	if dx > 0.0:
		var col := floori((nx + half - EPS) / TILE)
		for row in range(first_row, last_row + 1):
			if world.is_solid(Vector2i(col, row)):
				nx = col * TILE - half
				vel.x = 0.0
				break
	else:
		var col := floori((nx - half) / TILE)
		for row in range(first_row, last_row + 1):
			if world.is_solid(Vector2i(col, row)):
				nx = (col + 1) * TILE + half
				vel.x = 0.0
				break
	pos.x = nx


func _move_y(dy: float, world: StageWorld) -> void:
	var half := width * 0.5
	var ny := pos.y + dy
	var first_col := floori((pos.x - half) / TILE)
	var last_col := floori((pos.x + half - EPS) / TILE)
	if dy >= 0.0:
		var land := INF
		var on: StageWorld.Platform = null
		var first_row := floori((pos.y - EPS) / TILE)
		var last_row := floori(ny / TILE)
		for row in range(first_row, last_row + 1):
			var edge := float(row * TILE)
			if edge < pos.y - EPS or edge > ny + EPS:
				continue  # only a tile top the feet cross (or rest on) this tick
			for col in range(first_col, last_col + 1):
				var tile := Vector2i(col, row)
				if world.is_solid(tile) or world.is_one_way(tile):
					land = minf(land, edge)
		for p in world.platforms:
			var top := p.rect.position.y
			if pos.x + half > p.rect.position.x and pos.x - half < p.rect.end.x \
					and pos.y <= top + 0.5 + absf(p.delta.y) and ny >= top - EPS and top < land:
				land = top
				on = p
		if land < INF:
			pos.y = land
			vel.y = 0.0
			on_floor = true
			platform = on
			return
		pos.y = ny
		on_floor = false
		platform = null
	else:
		var head := ny - height
		var row := floori(head / TILE)
		for col in range(first_col, last_col + 1):
			if world.is_solid(Vector2i(col, row)):
				ny = (row + 1) * TILE + height
				vel.y = 0.0
				break
		pos.y = ny
		on_floor = false
		platform = null
