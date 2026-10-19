# res://scripts/modes/stage_data.gd
class_name StageData
extends RefCounted
## One boss stage (S7, docs/GDD-tech.md section 14): the text layout `data/stages/b<N>.txt` plus its rows in
## `data/stages.csv`, `data/stage_movers.csv` and `data/stage_tips.csv`. Legend (docs/GDD-levels.md section 1):
## # solid, = one-way platform, ^ spike, F fire, o Like coin, b troll or bot, C checkpoint, P start, X exit, . air,
## B boss, s steam jet (a solid emitter in the floor), ~ heat shimmer, m moving platform (home position) and u Undvik
## bait coin. The grid is 11 rows high and the boss arena is always the last 20 columns, from the last C to the X.

const TILE := 16
const ROWS := 11
const DATA := "res://data/"
const ARENA_COLS := 20
const SOLID := "#s"
const ONE_WAY := "="
## Enemy ids of data/stages.csv -> the `b` of the layout they stand for.
const ENEMY_IDS: Array[String] = ["bait", "pedant", "whiner", "spam", "scalper"]

static var _boxes: Dictionary[String, Vector2] = {}

var id := ""  ## B1 to B4
var number := 0
var boss := ""  ## beige, gpu, psu or troll
var tileset := ""  ## Art Bible stage tileset id (st_beige ...)
var music := ""
var cols := 0
var grid: PackedStringArray = []
var start := Vector2i.ZERO
var exit_tile := Vector2i.ZERO
var boss_tile := Vector2i.ZERO
var checkpoints: Array[Vector2i] = []  ## left to right; the last one is the arena entrance
var coins: Array[Vector2i] = []
var spikes: Array[Vector2i] = []
var fires: Array[Vector2i] = []
var jets: Array[Vector2i] = []  ## the emitter tiles
var shimmer: Array[Vector2i] = []
var baits: Array[Vector2i] = []  ## Undvik bait coins
var enemies: Array[Dictionary] = []  ## {type, tile}, left to right
var movers: Array[Dictionary] = []  ## {col, row, width, dx, dy, sec, dwell, phase}
var tips: Array[Dictionary] = []  ## {col, key}


static func load_stage(stage_id: String) -> StageData:
	for row in CsvTable.rows(DATA + "stages.csv"):
		if row.id == stage_id:
			var stage := StageData.new()
			stage._read(row)
			return stage
	push_error("StageData: no stage '%s' in stages.csv" % stage_id)
	return null


## The hit box of a troll, bot or boss, from data/stage_boxes.csv: sized to the sprite's silhouette, not to its frame.
static func box(actor_id: String) -> Vector2:
	if _boxes.is_empty():
		for row in CsvTable.rows(DATA + "stage_boxes.csv"):
			_boxes[row.id] = Vector2(float(row.w), float(row.h))
	if not _boxes.has(actor_id):
		push_error("StageData: no hit box '%s' in stage_boxes.csv" % actor_id)
		return Vector2(12, 12)
	return _boxes[actor_id]


static func ids() -> Array[String]:
	var out: Array[String] = []
	for row in CsvTable.rows(DATA + "stages.csv"):
		out.append(row.id)
	return out


## Which part of a run of one-way plates the tile is: 0 its left end (also a lone plate), 1 the middle, 2 its right end.
func one_way_piece(tile: Vector2i) -> int:
	if glyph(tile + Vector2i.LEFT) != ONE_WAY:
		return 0
	return 1 if glyph(tile + Vector2i.RIGHT) == ONE_WAY else 2


func glyph(tile: Vector2i) -> String:
	if tile.x < 0 or tile.y < 0 or tile.x >= cols or tile.y >= ROWS:
		return "#" if tile.y < ROWS and tile.y >= 0 else "."  # the stage edges are walls, the pit below is air
	return grid[tile.y][tile.x]


func is_solid(tile: Vector2i) -> bool:
	return SOLID.contains(glyph(tile))


func is_one_way(tile: Vector2i) -> bool:
	return glyph(tile) == ONE_WAY


## Tile column of the arena entrance (the last checkpoint) and the pixel rectangle of the arena.
func arena_col() -> int:
	return checkpoints.back().x


func arena_rect() -> Rect2:
	return Rect2(arena_col() * TILE, 0, ARENA_COLS * TILE, ROWS * TILE)


func world_size() -> Vector2:
	return Vector2(cols * TILE, ROWS * TILE)


## The tile glyph at a pixel position.
func glyph_at(pos: Vector2) -> String:
	return glyph(Vector2i(floori(pos.x / TILE), floori(pos.y / TILE)))


func tiles_of(g: String) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for y in grid.size():
		for x in grid[y].length():
			if grid[y][x] == g:
				found.append(Vector2i(x, y))
	return found


## Row of the first solid or one-way tile at or below `tile` (the floor a `b` stands on), or ROWS when it is a pit.
func floor_row(tile: Vector2i) -> int:
	for y in range(tile.y, ROWS):
		var t := Vector2i(tile.x, y)
		if is_solid(t) or is_one_way(t):
			return y
	return ROWS


func _read(row: Dictionary) -> void:
	id = row.id
	number = int(id.trim_prefix("B"))
	boss = row.boss
	tileset = row.tileset
	music = row.music
	grid = FileAccess.get_file_as_string("%sstages/%s" % [DATA, row.file]).split("\n", false)
	cols = grid[0].length()
	for y in grid.size():
		if grid[y].length() != cols:
			push_error("StageData %s: row %d is %d wide, not %d" % [id, y, grid[y].length(), cols])
	start = _first("P")
	exit_tile = _first("X")
	boss_tile = _first("B")
	checkpoints = tiles_of("C")
	checkpoints.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x)
	coins = _by_x(tiles_of("o"))
	spikes = tiles_of("^")
	fires = tiles_of("F")
	jets = tiles_of("s")
	shimmer = tiles_of("~")
	baits = tiles_of("u")
	var kinds: PackedStringArray = String(row.enemies).split("|", false)
	var spawns := _by_x(tiles_of("b"))
	if kinds.size() != spawns.size():
		push_error("StageData %s: %d enemy types for %d spawns" % [id, kinds.size(), spawns.size()])
	for i in mini(kinds.size(), spawns.size()):
		enemies.append({"type": kinds[i], "tile": spawns[i]})
	_read_movers()
	for tip in CsvTable.rows(DATA + "stage_tips.csv"):
		if tip.stage == id:
			tips.append({"col": int(tip.col), "key": tip.key})


## Platforms: every run of `m` is one platform, moved by its row in stage_movers.csv (none: it stands still).
func _read_movers() -> void:
	var rows: Dictionary[String, Dictionary] = {}
	for row in CsvTable.rows(DATA + "stage_movers.csv"):
		if row.stage == id:
			rows["%s,%s" % [row.col, row.row]] = row
	for y in grid.size():
		var x := 0
		while x < cols:
			if grid[y][x] != "m":
				x += 1
				continue
			var width := 0
			while x + width < cols and grid[y][x + width] == "m":
				width += 1
			var mover := {"col": x, "row": y, "width": width, "dx": 0, "dy": 0, "sec": 1.0, "dwell": 0.0, "phase": 0.0}
			var spec: Dictionary = rows.get("%d,%d" % [x, y], {})
			if not spec.is_empty():
				mover.merge({
					"dx": int(spec.dx), "dy": int(spec.dy), "sec": float(spec.sec),
					"dwell": float(spec.dwell), "phase": float(spec.phase),
				}, true)
			movers.append(mover)
			x += width


func _first(g: String) -> Vector2i:
	var found := tiles_of(g)
	if found.size() != 1:
		push_error("StageData %s: expected one '%s', found %d" % [id, g, found.size()])
	return found[0] if not found.is_empty() else Vector2i.ZERO


## Left to right, and top to bottom within one column (the order stages.csv lists enemies in).
func _by_x(list: Array[Vector2i]) -> Array[Vector2i]:
	var out := list.duplicate()
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x or (a.x == b.x and a.y < b.y))
	return out
