# res://scripts/modes/stage_world.gd
class_name StageWorld
extends RefCounted
## What a body in a stage collides with (S7): the solid and one-way tiles of the layout, the closed arena wall and the
## moving platforms. Moving platforms are one-way: you stand on their top and jump up through them. The player's
## physics (StageBody), the enemies and the layout check all ask this one object, so the check plays the real rules.

## A moving platform. `rect` is where it is now, `delta` how far it moved in the last tick (a body standing on it is
## carried by that much).
class Platform extends RefCounted:
	var home := Vector2.ZERO  ## top left at rest, in pixels
	var size := Vector2.ZERO
	var offset := Vector2.ZERO  ## total travel in pixels (dx, dy of the table times the tile size)
	var sec := 1.0  ## one way
	var dwell := 0.0  ## wait at each end
	var phase := 0.0
	var rect := Rect2()
	var delta := Vector2.ZERO

	## Where the platform is `t` seconds into its cycle (out, dwell, back, dwell), eased.
	func place(t: float) -> void:
		var before := rect.position
		var cycle := 2.0 * (sec + dwell)
		var u := fposmod(t + phase * cycle, cycle)
		var amount := 0.0
		if u < sec:
			amount = u / sec
		elif u < sec + dwell:
			amount = 1.0
		elif u < 2.0 * sec + dwell:
			amount = 1.0 - (u - sec - dwell) / sec
		amount = smoothstep(0.0, 1.0, amount)
		rect = Rect2((home + offset * amount).round(), size)
		delta = rect.position - before

var data: StageData
## Column of the arena's closed left wall, or -1 while it is open.
var wall_col := -1
var platforms: Array[Platform] = []


func _init(stage: StageData) -> void:
	data = stage
	for mover in stage.movers:
		var platform := Platform.new()
		platform.home = Vector2(mover.col, mover.row) * StageData.TILE
		platform.size = Vector2(mover.width * StageData.TILE, StageData.TILE)
		platform.offset = Vector2(mover.dx, mover.dy) * StageData.TILE
		platform.sec = maxf(mover.sec, 0.1)
		platform.dwell = mover.dwell
		platform.phase = mover.phase
		platform.rect = Rect2(platform.home, platform.size)
		platforms.append(platform)


## Moves every platform to its place `t` seconds into the stage.
func advance(t: float) -> void:
	for platform in platforms:
		platform.place(t)


func is_solid(tile: Vector2i) -> bool:
	if tile.x == wall_col and tile.y >= 0 and tile.y < StageData.ROWS:
		return true
	return data.is_solid(tile)


func is_one_way(tile: Vector2i) -> bool:
	return data.is_one_way(tile)


## True when any solid tile overlaps the rectangle (platforms excluded).
func solid_in(rect: Rect2) -> bool:
	var first := Vector2i(floori(rect.position.x / StageData.TILE), floori(rect.position.y / StageData.TILE))
	var last := Vector2i(floori((rect.end.x - 0.001) / StageData.TILE), floori((rect.end.y - 0.001) / StageData.TILE))
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			if is_solid(Vector2i(x, y)):
				return true
	return false


## True when something to stand on lies under the pixel (x, y): a solid or one-way tile, or a platform top.
func supports(x: float, y: float) -> bool:
	var tile := Vector2i(floori(x / StageData.TILE), floori(y / StageData.TILE))
	if is_solid(tile) or is_one_way(tile):
		return true
	for platform in platforms:
		if x >= platform.rect.position.x and x < platform.rect.end.x and absf(y - platform.rect.position.y) < 2.0:
			return true
	return false
