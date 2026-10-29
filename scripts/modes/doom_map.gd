# res://scripts/modes/doom_map.gd
class_name DoomMap
extends RefCounted
## Fridge Doom (docs/GDD-tech.md section 36): one page of the shooter on Kylskåpet's door screen, read from its row of
## data/minigames/doom_pages.csv and its grid data/minigames/doom/<file>. A cell is one wall wide. The glyphs of the grid:
##   .  floor
##   @  the start, on the floor, facing the page's `facing` (N, E, S or W)
##   a glyph of data/minigames/doom_walls.csv: a wall (`wall`), a door that rises (`door`), a door that needs Modkortet (`locked`),
##      a secret wall that sinks (`secret`) or the exit switch (`exit`); every one of them is solid until it opens
##   a glyph of data/minigames/doom_things.csv: a foe or a pickup, standing on the floor in the middle of its cell
## Anything outside the grid is solid wall. The map is data only: what is open, alive or taken is the `DoomSim`'s.

const DIR := "res://data/minigames/"
const FLOOR := "."
const START := "@"
const FACINGS := {"N": Vector2.UP, "E": Vector2.RIGHT, "S": Vector2.DOWN, "W": Vector2.LEFT}

static var _walls: Dictionary[String, Dictionary] = {}
static var _things: Dictionary[String, Dictionary] = {}

var id := ""
var title := ""  ## the text key of the page's name
var par_sec := 0.0
var cols := 0
var rows := 0
var grid: PackedStringArray = []
var start := Vector2.ZERO  ## the middle of the start cell
var facing := Vector2.RIGHT
## Every foe and pickup of the grid in reading order: {glyph, cell, row}, where `row` is its line of doom_things.csv.
var things: Array[Dictionary] = []


## The page `page_id` of doom_pages.csv, or null (and an error) when it has none or its grid is broken.
static func load_page(page_id: String) -> DoomMap:
	for row in CsvTable.rows(DIR + "doom_pages.csv"):
		if row.id == page_id:
			var page := DoomMap.new()
			return page if page._read(row) else null
	push_error("DoomMap: no page '%s' in doom_pages.csv" % page_id)
	return null


## A page from a grid given as text rows, for the checks: the same glyphs and rules as a page file.
static func from_rows(lines: PackedStringArray, look := "E", par := 60.0) -> DoomMap:
	var page := DoomMap.new()
	return page if page._read({"id": "test", "title": "", "par_sec": par, "facing": look}, lines) else null


static func page_ids() -> Array[String]:
	var out: Array[String] = []
	for row in CsvTable.rows(DIR + "doom_pages.csv"):
		out.append(row.id)
	return out


## The rows of doom_walls.csv by glyph: {glyph, kind, file, col, row}.
static func walls() -> Dictionary[String, Dictionary]:
	if _walls.is_empty():
		for row in CsvTable.rows(DIR + "doom_walls.csv"):
			_walls[row.glyph] = row
	return _walls


## The rows of doom_things.csv by glyph, with the numbers as numbers.
static func thing_rows() -> Dictionary[String, Dictionary]:
	if _things.is_empty():
		for row in CsvTable.rows(DIR + "doom_things.csv"):
			var entry := row.duplicate()
			for key in ["hp", "damage", "frames", "value"]:
				entry[key] = int(row[key])
			for key in ["speed", "reach", "cooldown_sec", "sight", "radius", "scale", "shot_speed"]:
				entry[key] = float(row[key])
			_things[row.glyph] = entry
	return _things


func glyph(cell: Vector2i) -> String:
	if cell.x < 0 or cell.y < 0 or cell.x >= cols or cell.y >= rows:
		return "#"
	return grid[cell.y][cell.x]


## The kind of a cell: `floor`, or the doom_walls.csv kind (`wall`, `door`, `locked`, `secret`, `exit`). Outside the grid is `wall`.
func kind(cell: Vector2i) -> String:
	var g := glyph(cell)
	if g == "#":
		return "wall"
	if walls().has(g):
		return String(walls()[g].kind)
	return "floor"


func cells_of(wall_kind: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in rows:
		for x in cols:
			if kind(Vector2i(x, y)) == wall_kind:
				out.append(Vector2i(x, y))
	return out


func _read(row: Dictionary, lines: PackedStringArray = PackedStringArray()) -> bool:
	id = row.id
	title = row.title
	par_sec = float(row.par_sec)
	facing = FACINGS.get(String(row.facing), Vector2.RIGHT)
	grid = lines if not lines.is_empty() else FileAccess.get_file_as_string("%sdoom/%s" % [DIR, row.file]).split("\n", false)
	rows = grid.size()
	cols = grid[0].length() if rows > 0 else 0
	var ok := rows > 0
	var starts := 0
	for y in rows:
		if grid[y].length() != cols:
			push_error("DoomMap %s: row %d is %d wide, not %d" % [id, y, grid[y].length(), cols])
			ok = false
		for x in grid[y].length():
			var g := grid[y][x]
			if g == START:
				start = Vector2(x + 0.5, y + 0.5)
				starts += 1
			elif thing_rows().has(g):
				things.append({"glyph": g, "cell": Vector2i(x, y), "row": thing_rows()[g]})
			elif g != FLOOR and not walls().has(g):
				push_error("DoomMap %s: unknown glyph '%s' at %d,%d" % [id, g, x, y])
				ok = false
	if starts != 1:
		push_error("DoomMap %s: %d start cells, not one" % [id, starts])
		ok = false
	return ok
