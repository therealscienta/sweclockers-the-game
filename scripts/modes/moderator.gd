# res://scripts/modes/moderator.gd
class_name Moderator
extends Sprite2D
## S16: the forum Moderator, who chases the player through the town of Övriga ämnen on the map after a second derail door
## (docs/GDD-tech.md section 23). The overworld owns him: it makes him with `begin`, lets him walk with `advance` while it is not
## locked, and tests for a catch and an escape, so he knows nothing of Likes, bans or the player's sprite.
##
## He moves on the room's grid like the player, one tile at a time, on the shortest path to the player's tile. He never passes a wall,
## a prop, an object or a door (so he never enters a building and never crosses a barrier), and he never leaves the town he
## moderates (`area`, a map_regions.csv letter): he only moderates Övriga ämnen. He waits MOD_WAIT_SEC before the first step, takes
## MOD_STEP_SEC per tile at first and MOD_SPEEDUP_STEP less every MOD_SPEEDUP_SEC of chase time, down to MOD_STEP_MIN_SEC. The player's
## tile takes 0.25 s, so he is the slower one at first and the faster one after about 18 s, and circling never works.
##
## `advance` is plain arithmetic on a `RoomData`, so tools/check_s16.gd runs a whole chase on the real map without a scene.

## Came within NEAR tiles of the player after being at least FAR tiles away: the overworld shouts a line on the status bar.
signal closing_in

const TILE := RoomData.TILE
const STAND := ".ZIPR"  ## glyphs he can stand on, the player's STAND of the checks
const DIRS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
const NEAR := 3
const FAR := 5
const WALK_FPS := 8.0

var room: RoomData
## The letter of the town he moderates.
var area := ""
var tile := Vector2i.ZERO
var facing := Vector2i.DOWN
## Chase time in seconds (a stop for text or a menu does not count), which the speed-up reads.
var time := 0.0
## The red exclamation mark is up while he waits and takes his first step.
var alert := true

var _wait_left := 0.0
var _stepping := false
var _step_to := Vector2i.ZERO
var _step_t := 0.0
var _step_sec := 0.0
var _far := true
var _swinging := false
var _marker: Sprite2D


## Puts him on `at`, in the town `town`, with his pause before the first step.
func begin(world: RoomData, at: Vector2i, town: String) -> void:
	room = world
	area = town
	tile = at
	facing = Vector2i.DOWN
	time = 0.0
	alert = true
	_wait_left = Game.const_float("MOD_WAIT_SEC")
	_stepping = false
	_swinging = false
	_far = true
	centered = false
	if _marker == null:
		_marker = Sprite2D.new()
		_marker.texture = BattleArt.marker()
		_marker.hframes = _marker.texture.get_width() / 8
		_marker.centered = false
		_marker.position = Vector2(4, -9)
		add_child(_marker)
	_update_visual()


## Time per tile after `at` seconds of chase.
static func step_sec_at(at: float) -> float:
	var faster := floorf(at / Game.const_float("MOD_SPEEDUP_SEC")) * Game.const_float("MOD_SPEEDUP_STEP")
	return maxf(Game.const_float("MOD_STEP_SEC") - faster, Game.const_float("MOD_STEP_MIN_SEC"))


## True while he is between two tiles.
func is_moving() -> bool:
	return _stepping


## The tile he is walking onto; his own tile when he stands still.
func target_tile() -> Vector2i:
	return _step_to if _stepping else tile


## Lets `delta` seconds of chase go by, walking toward `player`, the tile the player stands on. He stops on the player's tile or when
## there is no way to it, and the caller decides what a meeting is (a catch).
func advance(delta: float, player: Vector2i) -> void:
	if _swinging:
		return
	var left := delta
	if _wait_left > 0.0:
		var used := minf(left, _wait_left)
		_wait_left -= used
		time += used
		left -= used
		if _wait_left > 0.0:
			_update_visual()
			return
	while left > 0.0:
		if not _stepping:
			var next := next_tile(player)
			if next == RoomData.NO_TILE:
				time += left  # standing still is chase time too: the speed-up goes on
				break
			_begin_step(next)
		var used := minf(left, _step_sec - _step_t)
		_step_t += used
		time += used
		left -= used
		if _step_t >= _step_sec - 0.0000001:
			_finish_step(player)
	_update_visual()


## The first tile of the shortest path from him to `player`; RoomData.NO_TILE when he is on it or cannot reach it. Ties go up, down,
## left, right, so the same chase always plays the same way.
func next_tile(player: Vector2i) -> Vector2i:
	if player == tile:
		return RoomData.NO_TILE
	var dist := distances_from(player)
	var best := RoomData.NO_TILE
	for dir in DIRS:
		var near := tile + dir
		if dist.has(near) and (best == RoomData.NO_TILE or dist[near] < dist[best]):
			best = near
	return best


## Steps from `from` to every tile he could reach, over the tiles he may stand on (`from` itself is 0 whatever it is).
func distances_from(from: Vector2i) -> Dictionary[Vector2i, int]:
	var dist: Dictionary[Vector2i, int] = {from: 0}
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var at := queue[head]
		head += 1
		for dir in DIRS:
			var near := at + dir
			if not dist.has(near) and is_open(near):
				dist[near] = dist[at] + 1
				queue.append(near)
	return dist


## Steps from `a` to `b` on his paths; -1 when there is none.
func distance(a: Vector2i, b: Vector2i) -> int:
	return distances_from(b).get(a, -1)


## True for a tile he may stand on: floor of his own town with nothing on it. A door is never open, whoever's it is.
func is_open(at: Vector2i) -> bool:
	return can_stand(room, area, at)


## The same rule for any map: the tiles of the town `town` where a Moderator can stand.
static func can_stand(world: RoomData, town: String, at: Vector2i) -> bool:
	return STAND.contains(world.glyph(at)) and world.region_at(at) == town and not world.objects.has(at) and not world.doors.has(at)


## Where he appears for a player who lands on `landing`: a tile of the town `steps` tiles from it on his paths, the first one in reading order
## (row by row, left to right), so the same landing always gives the same chase. When no tile is that far, the farthest one there is.
static func spawn_for(world: RoomData, landing: Vector2i, town: String, steps: int) -> Vector2i:
	var dist: Dictionary[Vector2i, int] = {landing: 0}
	var queue: Array[Vector2i] = [landing]
	var head := 0
	while head < queue.size():
		var at := queue[head]
		head += 1
		for dir in DIRS:
			var near := at + dir
			if not dist.has(near) and can_stand(world, town, near):
				dist[near] = dist[at] + 1
				queue.append(near)
	var best := landing
	for tile_at: Vector2i in dist:
		var d := dist[tile_at]
		if d > steps:
			continue
		if d > dist[best] or (d == dist[best] and (tile_at.y < best.y or (tile_at.y == best.y and tile_at.x < best.x))):
			best = tile_at
	return best


## The hammer comes down for the catch; he stands still from now on.
func swing() -> void:
	_swinging = true
	alert = false
	_update_visual()


func is_swinging() -> bool:
	return _swinging


func _begin_step(next: Vector2i) -> void:
	facing = next - tile
	_step_to = next
	_step_t = 0.0
	_step_sec = step_sec_at(time)
	_stepping = true


func _finish_step(player: Vector2i) -> void:
	_stepping = false
	_step_t = 0.0
	tile = _step_to
	alert = false
	var left := distance(tile, player)
	if _far and left >= 0 and left <= NEAR:
		_far = false
		closing_in.emit()
	elif left < 0 or left >= FAR:
		_far = true


func _update_visual() -> void:
	var pos := Vector2(tile * TILE)
	if _stepping:
		pos = pos.lerp(Vector2(_step_to * TILE), clampf(_step_t / _step_sec, 0.0, 1.0))
	position = pos.round()
	var anim := "swing"
	if not _swinging:
		anim = "walk_d" if facing.y > 0 else ("walk_u" if facing.y < 0 else ("walk_l" if facing.x < 0 else "walk_r"))
	Art.stand(self, Art.moderator(anim))  # 16x24 since the cohesion pass: the offset lifts the cowl into the tile above
	frame = 0 if _swinging or not _stepping else int(time * WALK_FPS) % hframes
	if _marker != null:
		_marker.position = Vector2(4, -9 - Art.rise(texture))  # over the cowl, whatever the strip's height
		_marker.visible = alert
		_marker.frame = int(time * 4.0) % _marker.hframes
