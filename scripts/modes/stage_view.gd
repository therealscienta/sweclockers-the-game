# res://scripts/modes/stage_view.gd
class_name StageView
extends Node2D
## Draws a stage's backdrop and tiles (S7). The ground, one-way plates, emitters and spikes never change, so they sit in a
## child node that redraws only when the layout does (the closed arena wall); everything that moves or animates is
## drawn here every frame, only for the columns the camera can see. Presentation only: all state comes from `Stage`.

const TILE := StageData.TILE
const ACCENTS: Array[Color] = [Palette.SAND, Palette.ORANGE, Palette.GOLD, Palette.VIOLET]  # B1 to B4

var stage: Stage
## The stage's tileset sheet (`ts_<data.tileset>.png`), or null until P-06 draws it.
var sheet: Texture2D
var _tiles: Node2D


## A child that draws the unchanging tiles once and keeps the commands.
class StaticTiles extends Node2D:
	var stage: Stage
	var sheet: Texture2D

	func _draw() -> void:
		if stage == null:
			return
		var data := stage.data
		var accent: Color = ACCENTS[data.number - 1]
		StageArt.draw_backdrop(self, data.world_size(), accent)
		for y in StageData.ROWS:
			for x in data.cols:
				var tile := Vector2i(x, y)
				var at := Vector2(tile * TILE)
				match data.glyph(tile):
					"#":
						StageArt.draw_ground(self, at, _mask(tile), accent, sheet)
					"s":
						if not StageArt.has_vent():  # the vent sprite animates, so the view draws it every frame
							StageArt.draw_emitter(self, at, accent)
					"=":
						StageArt.draw_one_way(self, at, accent, data.one_way_piece(tile), sheet)
					"^":
						StageArt.draw_spike(self, at, sheet)

	func _mask(tile: Vector2i) -> int:
		var mask := 0
		var sides: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
		for bit in sides.size():
			if stage.data.is_solid(tile + sides[bit]):
				mask |= 1 << bit
		return mask


func setup(owner_stage: Stage) -> void:
	stage = owner_stage
	sheet = StageArt.tileset(stage.data.tileset)
	_tiles = StaticTiles.new()
	_tiles.stage = stage
	_tiles.sheet = sheet
	_tiles.show_behind_parent = true  # a child draws over its parent unless told to sit behind it
	add_child(_tiles)
	_tiles.queue_redraw()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if stage == null or stage.data == null:
		return
	var data := stage.data
	var t := stage.time
	var view := stage.camera_rect()
	var first := maxi(floori(view.position.x / TILE) - 1, 0)
	var last := mini(ceili(view.end.x / TILE) + 1, data.cols - 1)
	for x in range(first, last + 1):
		for y in StageData.ROWS:
			var tile := Vector2i(x, y)
			var at := Vector2(tile * TILE)
			match data.glyph(tile):
				"o":
					if stage.coin_visible(tile):
						StageArt.draw_coin(self, at, t + x * 0.13)
				"u":
					if stage.bait_visible(tile):
						StageArt.draw_coin(self, at, t + x * 0.13, true)
				"F":
					StageArt.draw_fire(self, at, t + x * 0.21)
				"~":
					if stage.shimmer_active(tile):
						StageArt.draw_shimmer(self, at, t)
				"C":
					StageArt.draw_checkpoint(self, at, stage.checkpoint_active(tile), t, sheet)
				"X":
					StageArt.draw_exit(self, at, stage.exit_open, t, sheet)
	for platform in stage.world.platforms:
		if platform.rect.intersects(view):
			StageArt.draw_platform(self, platform.rect, t)
	for i in data.jets.size():
		var jet := data.jets[i]
		var state := stage.jet_state(i)
		if jet.x >= first and jet.x <= last:
			StageArt.draw_vent(self, Vector2(jet * TILE), state, t)
			if state > 0:
				StageArt.draw_steam(self, stage.jet_rect(i), state, t)
	if stage.world.wall_col >= 0:
		for y in StageData.ROWS:
			StageArt.draw_ground(self, Vector2(stage.world.wall_col * TILE, y * TILE), 15, ACCENTS[data.number - 1], sheet)
