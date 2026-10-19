# res://tools/stage_bot.gd
extends RefCounted
## A look-ahead player for the boss stages (S7), used by tools/check_s7.gd: it plays the real `Stage` through
## `StagePlayer.input_source`. Every time it stands on something it tries a list of plans (run on, wait, jump after some
## ticks of running, hold the jump long or short) on a copy of the body, over the real tiles and the real moving
## platforms, and takes the plan that ends nearest its goal without falling into a pit or touching a spike, a fire strip
## or an Undvik coin. With a stomp target it prefers the plan that lands on it. Enemies, shots and the boss are not
## modelled: the check makes the mascot invincible when it only wants to know that the stage can be played through.
##
## Load it at run time (`load("res://tools/stage_bot.gd").new()`): it reads the `Game` autoload.

const DT := 1.0 / 60.0
const HORIZON := 100
const SETTLE := 45
const FAIL := -1.0e9
const PRES: Array[int] = [0, 2, 4, 6, 8, 10, 12, 15, 18, 21, 25, 30, 36, 44, 52, 60]
const HOLDS: Array[int] = [26, 12, 6]
const RUN_PLAN_TICKS := 6

var stage: Stage
## Where to be: the bot runs towards it and stops on it.
var goal_x := 0.0
## A Callable returning the Rect2 of a weak point to land on (called after the platforms moved), or an empty one.
var stomp_target := Callable()
## Plans tried since the start, for the check's report.
var plans_made := 0

var _sim: StageBody
var _land: StageBody
var _end_time := 0.0
var _plan: Dictionary = {}
var _n := 0
var _tick := -1.0
var _out := {"dir": 0, "pressed": false, "held": false}
var _hazards: Array[Rect2] = []
var _last_pos := Vector2.ZERO
var _last_vy := 0.0
var _saved: Array[Array] = []


func setup(owner_stage: Stage) -> void:
	stage = owner_stage
	_sim = StageBody.new(Game.const_float)
	_land = StageBody.new(Game.const_float)
	for tile in stage.data.spikes:
		_hazards.append(Rect2(Vector2(tile * StageData.TILE + Vector2i(2, 8)), Vector2(12, 8)))
	for tile in stage.data.fires:
		_hazards.append(Rect2(Vector2(tile * StageData.TILE + Vector2i(3, 6)), Vector2(10, 10)))
	for tile in stage.data.baits:
		_hazards.append(Rect2(Vector2(tile * StageData.TILE + Vector2i(3, 3)), Vector2(10, 10)))
	stage.player.input_source = input


## The input of this physics tick (the same answer however often it is asked within one tick). The tick is told by the
## stage's clock, so the bot also plays a stage that a check steps by hand.
func input() -> Dictionary:
	if stage.time != _tick:
		_tick = stage.time
		_out = _decide()
	return _out


func _decide() -> Dictionary:
	var body := stage.player.body
	if body.pos.distance_to(_last_pos) > 40.0:
		_plan = {}  # a respawn or a bounce off the map: start over
	elif not body.on_floor and body.vel.y < _last_vy - 100.0:
		_plan = {}  # kicked upward in the air (a stomp bounce the plan did not count on)
	if _plan.is_empty() or _finished(body):
		_plan = _choose(body)
		_n = 0
		plans_made += 1
	var out := _input_of(_plan, _n)
	_n += 1
	_last_pos = body.pos
	_last_vy = body.vel.y
	return out


func _finished(body: StageBody) -> bool:
	if _plan.jump:
		return (_n > int(_plan.pre) + 3 and body.on_floor) or _n > int(_plan.pre) + 140
	return _n >= RUN_PLAN_TICKS


func _input_of(plan: Dictionary, n: int) -> Dictionary:
	var dir: int = plan.dir
	if not plan.jump:
		return {"dir": dir, "pressed": false, "held": false}
	var pre: int = plan.pre
	return {"dir": dir, "pressed": n == pre, "held": n >= pre and n < pre + int(plan.hold)}


func _choose(body: StageBody) -> Dictionary:
	var goal := _goal()
	var to_goal := goal - body.pos.x
	var goal_dir := 0 if absf(to_goal) < 3.0 else (1 if to_goal > 0.0 else -1)
	var dirs: Array[int] = [goal_dir]
	if goal_dir != 0:
		dirs.append(0)
		dirs.append(-goal_dir)
	else:
		dirs.append(1)
		dirs.append(-1)
	var scored: Array[Array] = []
	_save_platforms()
	for d in dirs:
		for jump in [false, true]:
			for pre in (PRES if jump else [0] as Array[int]):
				for hold in (HOLDS if jump else [0] as Array[int]):
					var plan := {"dir": d, "jump": jump, "pre": pre, "hold": hold}
					var score := _evaluate(plan, body, goal)
					if jump:
						score -= 0.5
					if d != goal_dir:
						score -= 0.25
					scored.append([score, scored.size(), plan])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] or (a[0] == b[0] and a[1] < b[1]))
	var best_plan: Dictionary = scored[0][2]
	for entry in scored:
		if entry[0] <= FAIL / 2.0:
			break
		var plan: Dictionary = entry[2]
		if entry[0] > 500.0 or not plan.jump or _lands_safe(plan, body, goal):
			best_plan = plan
			break
	_restore_platforms()
	return best_plan


## A jump is only worth it when the mascot can stand again where it lands: some plan without a jump (stop, go on, back off)
## must not end in a pit or a hazard, or it lands on the edge of a fire strip with too much speed to stop.
func _lands_safe(plan: Dictionary, body: StageBody, goal: float) -> bool:
	_evaluate(plan, body, goal)
	_sim.copy_state_to(_land)
	var from := _end_time
	for d in [1, 0, -1]:
		if _evaluate({"dir": d, "jump": false, "pre": 0, "hold": 0}, _land, goal, from) > FAIL / 2.0:
			return true
	return false


func _goal() -> float:
	var target := _target()
	if target.size != Vector2.ZERO:
		return target.get_center().x
	return goal_x


func _target() -> Rect2:
	return stomp_target.call() if stomp_target.is_valid() else Rect2()


## How good a plan is: a stomp on the target beats everything, else how near the goal it ends. FAIL when it dies.
func _evaluate(plan: Dictionary, body: StageBody, goal: float, start_t := -1.0) -> float:
	body.copy_state_to(_sim)
	_restore_platforms()
	var world := stage.world
	var t0 := stage.time if start_t < 0.0 else start_t
	if start_t >= 0.0:
		world.advance(t0 - DT)
		world.advance(t0)
	var ticks := 0
	var fail_y := StageData.ROWS * StageData.TILE + 8.0
	var jumped := false
	for i in HORIZON:
		ticks = i
		if i > 0:
			world.advance(t0 + i * DT)
		var input := _input_of(plan, i)
		_sim.step(input.dir, input.pressed, input.held, DT, world)
		if _sim.pos.y > fail_y or _hits_hazard(_sim.rect()):
			return FAIL
		var target := _target()
		if target.size != Vector2.ZERO and _stomps(_sim, target):
			return 1000.0 - i
		if plan.jump:
			if not _sim.on_floor:
				jumped = true
			elif jumped:
				break  # a jump plan ends where it lands: the next plan starts from there
	var k := 0
	while not _sim.on_floor and k < SETTLE:
		ticks += 1
		world.advance(t0 + ticks * DT)
		_sim.step(int(plan.dir), false, false, DT, world)
		if _sim.pos.y > fail_y or _hits_hazard(_sim.rect()):
			return FAIL
		k += 1
	if not _sim.on_floor:
		return FAIL
	_end_time = t0 + ticks * DT
	var aim := _target()
	if aim.size != Vector2.ZERO:
		# Height counts too: a weak point up on a platform is reached by climbing, not by standing under it.
		return -Vector2(_sim.pos.x - aim.get_center().x, _sim.pos.y - aim.position.y).length()
	return -absf(_sim.pos.x - goal)


func _stomps(body: StageBody, target: Rect2) -> bool:
	var margin := Game.const_float("ST_STOMP_MARGIN") + maxf(body.vel.y, 0.0) / 60.0
	return body.vel.y > 0.0 and body.rect().intersects(target) and body.pos.y <= target.position.y + margin


func _hits_hazard(rect: Rect2) -> bool:
	for hazard in _hazards:
		if hazard.intersects(rect):
			return true
	return false


func _save_platforms() -> void:
	_saved.clear()
	for platform in stage.world.platforms:
		_saved.append([platform.rect, platform.delta])


func _restore_platforms() -> void:
	for i in stage.world.platforms.size():
		stage.world.platforms[i].rect = _saved[i][0]
		stage.world.platforms[i].delta = _saved[i][1]
