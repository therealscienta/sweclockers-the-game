# res://tools/doom_bot.gd
extends RefCounted
## A player for fridge Doom (docs/GDD-tech.md section 36), used by tools/check_minigame_doom.gd on the real `DoomSim` of a page:
## it answers `input()` each tick as the buttons would. A foe it can see within FIGHT_CELLS comes first: it stands, turns to
## it and fires once the aim is true. Otherwise it walks a breadth-first path of cells to its goal and turns to each cell's
## middle before it walks on: the nearest ice cubes when it has fewer than LOW_AMMO, the nearest health when it is under
## LOW_HEALTH, then the exit switch, through a locked door only once it holds Modkortet, and else the nearest Modkortet first.
## A door, a locked door and the switch are walked into, which is how they open. It never looks for secrets.
##
## `clumsy()` makes it a slower player: it reacts REACT_SEC after a foe comes into view, turns at half the gain and fires while
## its aim is off by up to CLUMSY_AIM, so some ice cubes go wide. The check holds that this player clears the page too.
##
## Load it at run time (`load("res://tools/doom_bot.gd").new()`).

const FIGHT_CELLS := 7.0
const AIM := 0.06  ## radians off the foe that still fires
const TURN_GAIN := 5.0
const WALK_CONE := 0.45  ## radians off the path that still walks
const STUCK_SEC := 1.5
const LOW_AMMO := 6
const LOW_HEALTH := 40
const REACT_SEC := 0.6
const CLUMSY_AIM := 0.2

var sim: DoomSim
## The goals it has walked to, in order, for the check's report: "ammo", "health", "key", "exit".
var goals: Array[String] = []
var shots_fired := 0

var _path: Array[Vector2i] = []
var _goal := ""
var _last_cell := Vector2i(-1, -1)
var _still := 0.0
var _nudge := 0.0
var _aim := AIM
var _gain := TURN_GAIN
var _react := 0.0
var _seen := -1
var _seen_for := 0.0


func setup(page_sim: DoomSim) -> void:
	sim = page_sim


func clumsy() -> void:
	_aim = CLUMSY_AIM
	_gain = TURN_GAIN / 2.0
	_react = REACT_SEC


func input() -> Dictionary:
	var foe := _target()
	if foe != _seen:
		_seen = foe
		_seen_for = 0.0
	_seen_for += 1.0 / 60.0
	if foe >= 0 and _seen_for >= _react:
		var to: Vector2 = sim.foes[foe].pos - sim.pos
		var diff := wrapf(to.angle() - sim.angle, -PI, PI)
		var fire := absf(diff) < _aim and sim.ammo > 0
		if fire:
			shots_fired += 1
		return {"move": 0.0, "turn": clampf(diff * _gain, -1.0, 1.0), "strafe": 0.0, "fire": fire}
	return _walk()


## The nearest foe it can see within FIGHT_CELLS, awake or not, or -1 (also when it has no ice cubes left).
func _target() -> int:
	if sim.ammo <= 0:
		return -1
	var best := -1
	var best_dist := FIGHT_CELLS
	for i in sim.foes.size():
		var foe: Dictionary = sim.foes[i]
		var dist: float = foe.pos.distance_to(sim.pos)
		if foe.state == &"dead" or dist > best_dist or not sim.clear_line(sim.pos, foe.pos):
			continue
		best = i
		best_dist = dist
	return best


func _walk() -> Dictionary:
	var cell := Vector2i(sim.pos.floor())
	if cell != _last_cell:
		_last_cell = cell
		_still = 0.0
		_plan(cell)
	else:
		_still += 1.0 / 60.0
	if _still > STUCK_SEC:  # wedged on a corner: side-step for a moment, then plan again
		_nudge = 0.4
		_still = 0.0
		_plan(cell)
	while not _path.is_empty() and _path[0] == cell:
		_path.pop_front()
	if _path.is_empty():
		return {"move": 0.0, "turn": 0.0, "strafe": 0.0, "fire": false}
	var aim := Vector2(_path[0]) + Vector2(0.5, 0.5)
	var diff := wrapf((aim - sim.pos).angle() - sim.angle, -PI, PI)
	var strafe := 0.0
	if _nudge > 0.0:
		_nudge -= 1.0 / 60.0
		strafe = 1.0
	return {"move": 1.0 if absf(diff) < WALK_CONE else 0.0, "turn": clampf(diff * TURN_GAIN, -1.0, 1.0), "strafe": strafe, "fire": false}


func _plan(from: Vector2i) -> void:
	_path = []
	if sim.ammo < LOW_AMMO:
		_path = _search(from, _pickups_of("ammo"))
		_goal = "ammo"
	if _path.is_empty() and sim.health < LOW_HEALTH:
		_path = _search(from, _pickups_of("health"))
		_goal = "health"
	if _path.is_empty():
		_path = _search(from, sim.map.cells_of("exit"))
		_goal = "exit"
	if _path.is_empty():
		_path = _search(from, _pickups_of("key"))
		_goal = "key"
	if not _path.is_empty() and (goals.is_empty() or goals.back() != _goal):
		goals.append(_goal)


## The cells of the pickups of `kind` still lying there.
func _pickups_of(kind: String) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for pickup: Dictionary in sim.pickups:
		if not pickup.taken and pickup.row.kind == kind:
			cells.append(Vector2i(pickup.pos.floor()))
	return cells


## The shortest way from `from` to any of `targets` over floor, doors, open secrets and (with the card) locked doors, or [].
func _search(from: Vector2i, targets: Array[Vector2i]) -> Array[Vector2i]:
	var came: Dictionary[Vector2i, Vector2i] = {from: from}
	var queue: Array[Vector2i] = [from]
	var head := 0
	var found := Vector2i(-1, -1)
	while head < queue.size():
		var cell := queue[head]
		head += 1
		if cell in targets:
			found = cell
			break
		if cell != from and not _walkable(cell):
			continue
		for way: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			var next := cell + way
			if not came.has(next) and (_walkable(next) or next in targets):
				came[next] = cell
				queue.append(next)
	var out: Array[Vector2i] = []
	if found.x < 0:
		return out
	var at := found
	while at != from:
		out.push_front(at)
		at = came[at]
	return out


func _walkable(cell: Vector2i) -> bool:
	match sim.map.kind(cell):
		"floor", "door":
			return true
		"locked":
			return sim.keys.has("modkortet")
		"secret":
			return not sim.solid(cell)
	return false
