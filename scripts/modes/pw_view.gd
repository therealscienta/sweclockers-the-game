# res://scripts/modes/pw_view.gd
class_name PwView
extends Control
## The field of step 2 of the password mini-game (docs/GDD-tech.md section 38): the four cables, their cells, the defences, the attacks
## on the cables, the cursor and the database with its leak meter. It only draws what a `PwSim` holds; the mode puts the labels and the
## palette around it. The sprites are the 16x16 cells of `assets/tiles/ts_pw_sprites.png` (tools/forge_art/pwgame.py). The static part
## (the cables and the slots) is drawn once into a texture, so a frame is a handful of draws, not a rect for every pixel.

const SHEET := "res://assets/tiles/ts_pw_sprites.png"
const CELL := 16
## The cells of the sheet that are not named by a table (data/minigames/pw_defences.csv and pw_attackers.csv name the defences' and attacks').
const CELL_DB := 8  ## 2x2 cells: 8, 9 above, 24, 25 below
const CELL_LOCK := 10
const CELL_OPEN := 11
const CELL_CHECK := 12
const CELL_CROSS := 13
const CELL_ALERT := 14
const CELL_PHISHED := 15
const CELL_SPARK := 16
const CELL_PUFF := 17
const CELL_GATE_CRACKED := 18
const CELL_CHIP := 19
const CELL_CRACKER := 7
## Where the field sits on the 320x180 screen, and how big a cell of it is.
const FIELD_AT := Vector2(8, 16)
const CELL_SIZE := Vector2(24, 22)
const DB_AT := Vector2(208, 28)
const DB_SCALE := 2
const METER_AT := Vector2(284, 20)
const METER_SIZE := Vector2(14, 78)
const PUFF_SEC := 0.3

var sim: PwSim
var cursor := Vector2i.ZERO  ## the cell the cursor stands on; column COLS is the database (the start button of the preparation)
var show_cursor := true
var preparing := false  ## the database blinks "start" while the player may begin the attack
var puffs: Array[Dictionary] = []  ## {at: Vector2 (screen), cell: int, age: float}

static var _cells: Dictionary[int, AtlasTexture] = {}
var _field: ImageTexture
var _age := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(320, 180)
	_field = _build_field()


## A sprite of the sheet by its cell index (an `AtlasTexture`, cached), for this view and for the icons the mode places.
static func sprite(index: int) -> AtlasTexture:
	if not _cells.has(index):
		var atlas := AtlasTexture.new()
		atlas.atlas = load(SHEET) as Texture2D
		atlas.region = Rect2((index % 16) * CELL, (index / 16) * CELL, CELL, CELL)
		_cells[index] = atlas
	return _cells[index]


## The top left of a cell of the field on the screen.
static func cell_origin(col: int, lane: int) -> Vector2:
	return FIELD_AT + Vector2(col * CELL_SIZE.x, lane * CELL_SIZE.y)


## The centre of a position on a cable: `x` in cells (0 is the left edge of the first cell).
static func lane_point(x: float, lane: int) -> Vector2:
	return FIELD_AT + Vector2(x * CELL_SIZE.x, (lane + 0.5) * CELL_SIZE.y)


func add_puff(at: Vector2, cell: int) -> void:
	puffs.append({"at": at, "cell": cell, "age": 0.0})


func _process(delta: float) -> void:
	_age += delta
	for puff in puffs:
		puff.age += delta
	puffs = puffs.filter(func(p: Dictionary) -> bool: return float(p.age) < PUFF_SEC)
	queue_redraw()


# ---- the static part ----

func _build_field() -> ImageTexture:
	var image := Image.create(int(DB_AT.x - FIELD_AT.x) + 2, int(CELL_SIZE.y) * PwSim.LANES, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	for lane in PwSim.LANES:
		var top := lane * int(CELL_SIZE.y)
		image.fill_rect(Rect2i(0, top + 1, image.get_width(), int(CELL_SIZE.y) - 2), Palette.INK)
		for col in PwSim.COLS:
			var left := col * int(CELL_SIZE.x)
			image.fill_rect(Rect2i(left + 1, top + 2, int(CELL_SIZE.x) - 2, int(CELL_SIZE.y) - 4), Palette.DUSK if (col + lane) % 2 == 0 else Palette.SLATE)
		var mid := top + int(CELL_SIZE.y) / 2
		image.fill_rect(Rect2i(0, mid - 2, image.get_width(), 4), Palette.STEEL)  # the cable
		image.fill_rect(Rect2i(0, mid - 2, image.get_width(), 1), Palette.PEWTER)
		image.fill_rect(Rect2i(0, mid + 1, image.get_width(), 1), Palette.INK)
		for col in range(1, PwSim.COLS):  # the connectors where the cells meet
			image.fill_rect(Rect2i(col * int(CELL_SIZE.x) - 1, mid - 3, 2, 6), Palette.MIST)
	return ImageTexture.create_from_image(image)


# ---- the frame ----

func _draw() -> void:
	if sim == null:
		return
	draw_texture(_field, FIELD_AT)
	_draw_database()
	for cell: Vector2i in sim.defences:
		_draw_defence(cell, sim.defences[cell])
	for a in sim.attackers:
		_draw_attacker(a)
	for puff in puffs:
		var at: Vector2 = puff.at
		draw_texture(sprite(int(puff.cell)), at - Vector2(8, 8))
	if show_cursor:
		_draw_cursor()


func _draw_database() -> void:
	for i in 4:
		var index: int = [8, 9, 24, 25][i]
		draw_texture_rect(sprite(index), Rect2(DB_AT + Vector2((i % 2) * CELL, (i / 2) * CELL) * DB_SCALE, Vector2(CELL, CELL) * DB_SCALE), false)
	# the leak meter: a vertical bar that fills from the bottom, its ticks where the tiers change
	draw_rect(Rect2(METER_AT - Vector2(2, 2), METER_SIZE + Vector2(4, 4)), Palette.INK)
	draw_rect(Rect2(METER_AT, METER_SIZE), Palette.DUSK)
	var fill := clampf(sim.leak / 100.0, 0.0, 1.0) * METER_SIZE.y
	var tier := PwSim.tier_of(sim.leak, Game.const_float)
	var color := [Palette.LIME, Palette.GOLD, Palette.ORANGE, Palette.RED][tier] as Color
	draw_rect(Rect2(METER_AT + Vector2(0, METER_SIZE.y - fill), Vector2(METER_SIZE.x, fill)), color)
	for key in ["PW_LEAK_TIER0", "PW_LEAK_TIER1", "PW_LEAK_TIER2"]:
		var y := METER_AT.y + METER_SIZE.y - Game.const_float(key) / 100.0 * METER_SIZE.y
		draw_rect(Rect2(Vector2(METER_AT.x - 2, y), Vector2(METER_SIZE.x + 4, 1)), Palette.PAPER)
	if preparing and fmod(_age, 0.8) < 0.4:  # the database asks to be started
		draw_rect(Rect2(DB_AT - Vector2(3, 3), Vector2(CELL * 2, CELL * 2) * DB_SCALE + Vector2(6, 6)), Palette.GOLD, false, 1.0)


func _draw_defence(cell: Vector2i, d: Dictionary) -> void:
	var spec := PwSim.defence_spec(String(d.id))
	var index := int(spec.cell)
	if String(d.id) == PwSim.GATE and float(d.hp) < float(spec.hp) * 0.5:
		index = CELL_GATE_CRACKED
	var at := cell_origin(cell.x, cell.y) + (CELL_SIZE - Vector2(CELL, CELL)) / 2.0
	draw_texture(sprite(index), at)
	if float(d.off) > 0.0:  # asked for its password: a red bubble over it
		draw_texture(sprite(CELL_PHISHED), at + Vector2(0, -6))
	if String(d.id) == PwSim.GATE:
		var share := clampf(float(d.hp) / float(spec.hp), 0.0, 1.0)
		draw_rect(Rect2(at + Vector2(1, CELL), Vector2(CELL - 2, 2)), Palette.INK)
		draw_rect(Rect2(at + Vector2(1, CELL), Vector2((CELL - 2) * share, 2)), Palette.LIME if share > 0.5 else Palette.RED)


func _draw_attacker(a: Dictionary) -> void:
	var spec := PwSim.attacker_spec(String(a.id))
	var centre := lane_point(float(a.x), int(a.lane))
	var at := centre - Vector2(CELL, CELL) / 2.0 + Vector2(0, -1 + (1 if int(_age * 6.0) % 2 == 0 else 0))
	draw_texture(sprite(int(spec.cell)), at)
	if float(a.hp) < float(a.max_hp):
		var share := clampf(float(a.hp) / float(a.max_hp), 0.0, 1.0)
		draw_rect(Rect2(at + Vector2(2, -2), Vector2(CELL - 4, 2)), Palette.INK)
		draw_rect(Rect2(at + Vector2(2, -2), Vector2((CELL - 4) * share, 2)), Palette.RED)


func _draw_cursor() -> void:
	var rect: Rect2
	if cursor.x >= PwSim.COLS:
		rect = Rect2(DB_AT - Vector2(3, 3), Vector2(CELL * 2, CELL * 2) * DB_SCALE + Vector2(6, 6))
	else:
		rect = Rect2(cell_origin(cursor.x, cursor.y), CELL_SIZE)
	var arm := 5.0
	var x0 := rect.position.x
	var y0 := rect.position.y
	var x1 := rect.end.x
	var y1 := rect.end.y
	for bar: Rect2 in [
		Rect2(x0, y0, arm, 1), Rect2(x0, y0, 1, arm), Rect2(x1 - arm, y0, arm, 1), Rect2(x1 - 1, y0, 1, arm),
		Rect2(x0, y1 - 1, arm, 1), Rect2(x0, y1 - arm, 1, arm), Rect2(x1 - arm, y1 - 1, arm, 1), Rect2(x1 - 1, y1 - arm, 1, arm),
	]:
		draw_rect(bar, Palette.GOLD)
