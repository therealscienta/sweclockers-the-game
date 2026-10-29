# res://scripts/modes/doom_sim.gd
class_name DoomSim
extends RefCounted
## Fridge Doom (docs/GDD-tech.md section 36): the rules of one page, with no node and no drawing, so the mode drives it with
## real input and tools/check_minigame_doom.gd with a bot. `step(dt, input)` moves the player, the foes, their shots and the
## doors; `cast` and `clear_line` are the raycaster both the view and the rules use. What happened in a step is appended to
## `events` ({kind, ...}) for the mode to show and sound; the mode empties it.
##
## Positions are in cells (a cell is one wall wide), y grows downward, and the angle 0 looks east (+x). The dice are the
## sim's own seeded RandomNumberGenerator. It reads its constants through `const_float` (a Callable taking a name of
## data/constants.csv, the MD_ rows) instead of the `Game` autoload, so a --script check can compile it.
##
## Foes wake when they see the player (or hear a shot near them), wait MD_WAKE_SEC, then chase: straight at their target
## while they see it, else along the grid (a breadth-first path, worked out again every PATH_SEC). A melee foe hits within
## its reach; a ranged one stands and throws a shot that flies until it meets a wall, the player or a foe. A shot never
## hurts its own camp, and a foe hurt by another camp turns on the one who hurt it until that one is down.

const PATH_SEC := 0.5
const MAX_STEPS := 96  ## the most cells a ray crosses before it gives up
const STUCK_SEC := 0.6
const EDGE := 0.001  ## how far short of a wall a blocked body stops
const PASSABLE_FOR_FOES: Array[String] = ["floor", "door"]

var map: DoomMap
var rng := RandomNumberGenerator.new()
var pos := Vector2.ZERO
var angle := 0.0
var health := 0
var ammo := 0
var keys: Dictionary[String, bool] = {}
var god := false
## {row, pos, hp, state (idle, wake, chase, dead), cool, hurt, wake, target (-1 the player, else a foe's index), path, path_left,
## stuck, stuck_dir, anim}
var foes: Array[Dictionary] = []
## {row, pos, taken}
var pickups: Array[Dictionary] = []
## {pos, vel, owner (a foe's index), damage, camp, sprite}
var shots: Array[Dictionary] = []
## How far each door or secret that has started to open is open, 0 to 1. A cell missing here is shut.
var opening: Dictionary[Vector2i, float] = {}
var events: Array[Dictionary] = []
var time := 0.0
var kills := 0
var items := 0
var secrets := 0
var done := false
var dead := false
## Distance walked, for the bob of the weapon.
var walked := 0.0
## Seconds since the last shot of the player, for the recoil frame.
var since_fire := 99.0

var _c: Callable
var _fire_cool := 0.0
var _locked_told := 0.0


func _init(page: DoomMap, const_float: Callable, seed_value: int = 0) -> void:
	map = page
	_c = const_float
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	pos = map.start
	angle = map.facing.angle()
	health = int(_k("MD_HEALTH"))
	ammo = int(_k("MD_AMMO"))
	for thing in map.things:
		var row: Dictionary = thing.row
		var at := Vector2(thing.cell) + Vector2(0.5, 0.5)
		if row.kind == "foe":
			foes.append({"row": row, "pos": at, "hp": int(row.hp), "state": &"idle", "cool": 0.0, "hurt": 0.0, "wake": 0.0, "target": -1,
				"path": [], "path_left": 0.0, "stuck": 0.0, "stuck_dir": Vector2.ZERO, "anim": rng.randf() * 2.0})
		else:
			pickups.append({"row": row, "pos": at, "taken": false})


func dir() -> Vector2:
	return Vector2.from_angle(angle)


## The camera plane: the right edge of the view at one cell's distance, as long as the tangent of half the field of view.
func plane() -> Vector2:
	return dir().rotated(PI / 2.0) * tan(deg_to_rad(_k("MD_FOV_DEG")) / 2.0)


func foe_total() -> int:
	return foes.size()


func item_total() -> int:
	return pickups.size()


func secret_total() -> int:
	return map.cells_of("secret").size()


## One tick. `input`: {move (-1 back to 1 forward), turn (-1 left to 1 right), strafe (-1 left to 1 right), fire (held)}.
func step(dt: float, input: Dictionary) -> void:
	if done or dead:
		return
	time += dt
	since_fire += dt
	_fire_cool = maxf(_fire_cool - dt, 0.0)
	_locked_told = maxf(_locked_told - dt, 0.0)
	_move_player(dt, input)
	if bool(input.get("fire", false)):
		_fire()
	_open_doors(dt)
	_take_pickups()
	for i in foes.size():
		_think(i, dt)
	_fly_shots(dt)


# ---- the raycaster ----

## The first wall a ray from `origin` along `ray` meets: {dist, side (0 a wall facing east or west, 1 north or south), u (0 to 1
## across the wall's face, left to right as the viewer sees it), glyph, cell, partials}. `dist` is along `ray` in its own units, so
## with `ray = dir() + plane() * x` it is the distance from the camera plane. `partials` are the doors and secrets on the way that
## are part open, nearest first: {dist, side, u, glyph, cell, open, kind}. Nothing within MAX_STEPS cells is {dist: INF}.
func cast(origin: Vector2, ray: Vector2) -> Dictionary:
	var cell := Vector2i(floori(origin.x), floori(origin.y))
	var delta := Vector2(absf(1.0 / ray.x) if ray.x != 0.0 else INF, absf(1.0 / ray.y) if ray.y != 0.0 else INF)
	var step_x := 1 if ray.x >= 0.0 else -1
	var step_y := 1 if ray.y >= 0.0 else -1
	var side_x := (cell.x + 1.0 - origin.x) * delta.x if ray.x >= 0.0 else (origin.x - cell.x) * delta.x
	var side_y := (cell.y + 1.0 - origin.y) * delta.y if ray.y >= 0.0 else (origin.y - cell.y) * delta.y
	var partials: Array[Dictionary] = []
	for i in MAX_STEPS:
		var side := 0
		if side_x < side_y:
			side_x += delta.x
			cell.x += step_x
		else:
			side_y += delta.y
			cell.y += step_y
			side = 1
		var k := map.kind(cell)
		if k == "floor":
			continue
		var dist := (side_x - delta.x) if side == 0 else (side_y - delta.y)
		var hit_at := origin + ray * dist
		var u := hit_at.y - floorf(hit_at.y) if side == 0 else hit_at.x - floorf(hit_at.x)
		if (side == 0 and ray.x < 0.0) or (side == 1 and ray.y > 0.0):  # y grows down, so these faces run the other way
			u = 1.0 - u
		var open: float = opening.get(cell, 0.0)
		if open >= 1.0:
			continue
		var hit := {"dist": dist, "side": side, "u": u, "glyph": map.glyph(cell), "cell": cell, "kind": k, "open": open}
		if open > 0.0:
			partials.append(hit)
			continue
		hit["partials"] = partials
		return hit
	return {"dist": INF, "side": 0, "u": 0.0, "glyph": "", "cell": cell, "kind": "", "open": 0.0, "partials": partials}


## True when nothing solid stands between `a` and `b` (a door or secret counts as open from MD_OPEN_AT).
func clear_line(a: Vector2, b: Vector2) -> bool:
	var ray := b - a
	if ray.length() < 0.001:
		return true
	var cell := Vector2i(floori(a.x), floori(a.y))
	var goal := Vector2i(floori(b.x), floori(b.y))
	var delta := Vector2(absf(1.0 / ray.x) if ray.x != 0.0 else INF, absf(1.0 / ray.y) if ray.y != 0.0 else INF)
	var step_x := 1 if ray.x >= 0.0 else -1
	var step_y := 1 if ray.y >= 0.0 else -1
	var side_x := (cell.x + 1.0 - a.x) * delta.x if ray.x >= 0.0 else (a.x - cell.x) * delta.x
	var side_y := (cell.y + 1.0 - a.y) * delta.y if ray.y >= 0.0 else (a.y - cell.y) * delta.y
	for i in MAX_STEPS:
		if cell == goal:
			return true
		if side_x < side_y:
			if side_x > 1.0:
				return true
			side_x += delta.x
			cell.x += step_x
		else:
			if side_y > 1.0:
				return true
			side_y += delta.y
			cell.y += step_y
		if solid(cell):
			return false
	return true


## A cell that stops a body: anything but floor, until a door or secret is MD_OPEN_AT open.
func solid(cell: Vector2i) -> bool:
	if map.kind(cell) == "floor":
		return false
	return opening.get(cell, 0.0) < _k("MD_OPEN_AT")


# ---- the player ----

func _move_player(dt: float, input: Dictionary) -> void:
	angle = wrapf(angle + float(input.get("turn", 0.0)) * deg_to_rad(_k("MD_TURN_SPEED")) * dt, -PI, PI)
	var forward := dir() * float(input.get("move", 0.0)) * _k("MD_WALK_SPEED")
	var side := dir().rotated(PI / 2.0) * float(input.get("strafe", 0.0)) * _k("MD_STRAFE_SPEED")
	var want := (forward + side) * dt
	if want.length_squared() == 0.0:
		return
	var before := pos
	var bumped := _slide(pos, want, _k("MD_PLAYER_RADIUS"))
	pos = bumped.pos
	walked += pos.distance_to(before)
	for cell: Vector2i in bumped.cells:
		_bump(cell)


## Moves a body of half width `radius` from `from` by `want`, one axis at a time, so it slides along a wall; a blocked axis
## comes up flush against the wall (EDGE short of it). {pos, cells}: where it ends and the solid cells that stopped it.
func _slide(from: Vector2, want: Vector2, radius: float) -> Dictionary:
	var at := from
	var cells: Array[Vector2i] = []
	for axis in 2:
		if want[axis] == 0.0:
			continue
		var next := at
		next[axis] += want[axis]
		var blocker := _blocker(next, radius)
		if blocker.x == -9999:
			at = next
			continue
		cells.append(blocker)
		next[axis] = (blocker[axis] - radius - EDGE) if want[axis] > 0.0 else (blocker[axis] + 1.0 + radius + EDGE)
		if (next[axis] - at[axis]) * want[axis] > 0.0 and _blocker(next, radius).x == -9999:
			at = next
	return {"pos": at, "cells": cells}


## The first solid cell a box of half width `radius` around `at` overlaps, or (-9999, -9999).
func _blocker(at: Vector2, radius: float) -> Vector2i:
	for y in range(floori(at.y - radius), floori(at.y + radius) + 1):
		for x in range(floori(at.x - radius), floori(at.x + radius) + 1):
			if solid(Vector2i(x, y)):
				return Vector2i(x, y)
	return Vector2i(-9999, -9999)


## The player walked into a solid cell: a door rises, a locked one asks for Modkortet, a secret sinks, the switch clears the page.
func _bump(cell: Vector2i) -> void:
	match map.kind(cell):
		"door":
			_start_open(cell)
		"locked":
			if keys.has("modkortet"):
				_start_open(cell)
			elif _locked_told <= 0.0:
				_locked_told = 2.0
				events.append({"kind": &"locked", "cell": cell})
		"secret":
			if not opening.has(cell):
				secrets += 1
				events.append({"kind": &"secret", "cell": cell})
			_start_open(cell)
		"exit":
			done = true
			events.append({"kind": &"clear", "cell": cell})


func _start_open(cell: Vector2i) -> void:
	if opening.has(cell):
		return
	opening[cell] = 0.0001
	events.append({"kind": &"door", "cell": cell})


func _open_doors(dt: float) -> void:
	for cell: Vector2i in opening:
		if opening[cell] < 1.0:
			var sec := _k("MD_SECRET_SEC") if map.kind(cell) == "secret" else _k("MD_DOOR_SEC")
			opening[cell] = minf(opening[cell] + dt / sec, 1.0)


## A held A fires every MD_FIRE_SEC: an ice cube flies straight along the view to the first foe within MD_AIM_WIDTH of the line,
## before the first wall and within MD_RANGE. Every foe within MD_HEAR_CELLS hears it.
func _fire() -> void:
	if _fire_cool > 0.0:
		return
	_fire_cool = _k("MD_FIRE_SEC")
	if ammo <= 0:
		events.append({"kind": &"dry"})
		return
	ammo -= 1
	since_fire = 0.0
	events.append({"kind": &"fire"})
	for foe: Dictionary in foes:
		if foe.state == &"idle" and foe.pos.distance_to(pos) <= _k("MD_HEAR_CELLS"):
			_wake(foe)
	var reach := minf(float(cast(pos, dir()).dist), _k("MD_RANGE"))
	var best := -1
	var best_along := INF
	for i in foes.size():
		var foe: Dictionary = foes[i]
		if foe.state == &"dead":
			continue
		var rel: Vector2 = foe.pos - pos
		var along := rel.dot(dir())
		if along <= 0.0 or along > reach or absf(rel.cross(dir())) > _k("MD_AIM_WIDTH") or along >= best_along:
			continue
		best = i
		best_along = along
	if best < 0:
		events.append({"kind": &"miss", "at": pos + dir() * reach})
		return
	var damage := int(_k("MD_SHOT_DAMAGE")) + rng.randi_range(0, int(_k("MD_SHOT_SPREAD")))
	_hurt_foe(best, damage, -1)


func _hurt_player(damage: int, by: int) -> void:
	if god or dead:
		return
	health = maxi(health - damage, 0)
	events.append({"kind": &"hurt", "damage": damage, "by": by})
	if health == 0:
		dead = true
		events.append({"kind": &"dead"})


func _take_pickups() -> void:
	for pickup: Dictionary in pickups:
		if pickup.taken or pickup.pos.distance_to(pos) > _k("MD_PICKUP_RADIUS"):
			continue
		var row: Dictionary = pickup.row
		match String(row.kind):
			"health":
				if health >= int(_k("MD_HEALTH")):
					continue
				health = mini(health + int(row.value), int(_k("MD_HEALTH")))
			"ammo":
				if ammo >= int(_k("MD_AMMO_MAX")):
					continue
				ammo = mini(ammo + int(row.value), int(_k("MD_AMMO_MAX")))
			"key":
				keys[String(row.id)] = true
		pickup.taken = true
		items += 1
		events.append({"kind": &"pickup", "id": String(row.id)})


# ---- the foes ----

func _wake(foe: Dictionary) -> void:
	foe.state = &"wake"
	foe.wake = _k("MD_WAKE_SEC")


func _think(i: int, dt: float) -> void:
	var foe: Dictionary = foes[i]
	if foe.state == &"dead":
		return
	foe.anim += dt
	foe.cool = maxf(float(foe.cool) - dt, 0.0)
	if foe.hurt > 0.0:
		foe.hurt = maxf(float(foe.hurt) - dt, 0.0)
		return
	var row: Dictionary = foe.row
	if foe.state == &"idle":
		if foe.pos.distance_to(pos) <= float(row.sight) and clear_line(foe.pos, pos):
			_wake(foe)
		return
	if foe.state == &"wake":
		foe.wake -= dt
		if foe.wake <= 0.0:
			foe.state = &"chase"
		return
	if foe.target >= 0 and foes[foe.target].state == &"dead":
		foe.target = -1
	var goal: Vector2 = pos if foe.target < 0 else foes[foe.target].pos
	var dist: float = foe.pos.distance_to(goal)
	var sees := clear_line(foe.pos, goal)
	var ranged := not String(row.shot).is_empty()
	if sees and dist <= float(row.reach):
		if foe.cool <= 0.0:
			foe.cool = float(row.cooldown_sec)
			_attack(i, goal)
		if ranged or dist <= float(row.reach) * 0.8:
			return
	_walk_foe(foe, goal, sees, dt)


func _attack(i: int, goal: Vector2) -> void:
	var foe: Dictionary = foes[i]
	var row: Dictionary = foe.row
	if String(row.shot).is_empty():
		if foe.target < 0:
			_hurt_player(int(row.damage), i)
		else:
			_hurt_foe(int(foe.target), int(row.damage), i)
		events.append({"kind": &"melee", "foe": i})
		return
	var aim: Vector2 = (goal - foe.pos).normalized()
	shots.append({"pos": foe.pos + aim * 0.4, "vel": aim * float(row.shot_speed), "owner": i, "damage": int(row.damage),
		"camp": String(row.camp), "sprite": String(row.shot)})
	events.append({"kind": &"throw", "foe": i})


func _walk_foe(foe: Dictionary, goal: Vector2, sees: bool, dt: float) -> void:
	var row: Dictionary = foe.row
	var heading := Vector2.ZERO
	if foe.stuck > 0.0:
		foe.stuck -= dt
		heading = foe.stuck_dir
	elif sees:
		heading = (goal - foe.pos).normalized()
	else:
		foe.path_left -= dt
		if foe.path_left <= 0.0 or (foe.path as Array).is_empty():
			foe.path_left = PATH_SEC
			foe.path = _path(Vector2i(foe.pos.floor()), Vector2i(goal.floor()))
		var path: Array = foe.path
		while not path.is_empty() and foe.pos.distance_to(Vector2(path[0]) + Vector2(0.5, 0.5)) < 0.1:
			path.pop_front()
		if path.is_empty():
			return
		heading = (Vector2(path[0]) + Vector2(0.5, 0.5) - foe.pos).normalized()
	var want := heading * float(row.speed) * dt
	var moved := _slide(foe.pos, want, float(row.radius))
	foe.pos = moved.pos
	for cell: Vector2i in moved.cells:
		if map.kind(cell) == "door":
			_start_open(cell)
	if (moved.cells as Array).size() == 2 and foe.stuck <= 0.0:  # blocked on both axes: try a side way for a moment
		var ways: Array[Vector2] = [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]
		foe.stuck_dir = ways[rng.randi_range(0, 3)]
		foe.stuck = STUCK_SEC


## The cells from `from` (left out) to `to` (kept) by a breadth-first search over floor and unlocked doors, or [] when there is no way.
func _path(from: Vector2i, to: Vector2i) -> Array:
	if from == to:
		return []
	var came: Dictionary[Vector2i, Vector2i] = {from: from}
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		if cell == to:
			break
		for way: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			var next := cell + way
			if came.has(next) or not (next == to or map.kind(next) in PASSABLE_FOR_FOES or not solid(next)):
				continue
			came[next] = cell
			queue.append(next)
	if not came.has(to):
		return []
	var out: Array = []
	var at := to
	while at != from:
		out.push_front(at)
		at = came[at]
	return out


## `damage` to foe `i` from the player (`by` -1) or from foe `by`. Another camp's foe turns the hurt one on it.
func _hurt_foe(i: int, damage: int, by: int) -> void:
	var foe: Dictionary = foes[i]
	foe.hp -= damage
	foe.hurt = _k("MD_HURT_SEC")
	if foe.state == &"idle":
		_wake(foe)
	if by >= 0 and by != i and foes[by].state != &"dead":
		foe.target = by
	elif by < 0:
		foe.target = -1
	if foe.hp <= 0:
		foe.state = &"dead"
		kills += 1
		events.append({"kind": &"kill", "foe": i, "by": by, "pos": foe.pos})
	else:
		events.append({"kind": &"hit", "foe": i, "by": by, "damage": damage})


func _fly_shots(dt: float) -> void:
	var kept: Array[Dictionary] = []
	for shot: Dictionary in shots:
		shot.pos += shot.vel * dt
		var radius := _k("MD_SHOT_RADIUS")
		if solid(Vector2i(shot.pos.floor())):
			events.append({"kind": &"splat", "pos": shot.pos})
			continue
		if shot.pos.distance_to(pos) <= radius + _k("MD_PLAYER_RADIUS"):
			_hurt_player(int(shot.damage), int(shot.owner))
			continue
		var landed := false
		for i in foes.size():
			var foe: Dictionary = foes[i]
			if i == shot.owner or foe.state == &"dead" or shot.pos.distance_to(foe.pos) > radius + float(foe.row.radius):
				continue
			if String(foe.row.camp) != String(shot.camp):  # a shot passes through its own camp
				_hurt_foe(i, int(shot.damage), int(shot.owner))
				landed = true
				break
		if not landed:
			kept.append(shot)
	shots = kept


func _k(key: String) -> float:
	return float(_c.call(key))
