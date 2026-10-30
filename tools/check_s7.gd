extends SceneTree
## Headless S7 check: the boss stages. Run:
##   godot --headless --fixed-fps 60 --path . --script res://tools/check_s7.gd [-- part ...]
## "data" checks the constants and the four layouts against docs/GDD-systems.md section 5 and docs/GDD-levels.md section 3
## (read from the documents, not copied), the Swedish text and the export setup. "physics" plays the player's body over
## small test worlds: the jump numbers, run, coyote time, jump buffer, one-way tiles, moving platforms and which gaps and
## ledges can be crossed at full strength and at 90% run and 93% jump speed. "rules" plays the real `Stage` by hand, one
## 1/60 s tick at a time: every hazard, the enemies and the stomp, coins and checkpoints, lives and respawn, the fail and
## the rewards. "bosses" does the same for the four fights, tick by tick against their timings in the GDD. "clears" lets a
## look-ahead bot (tools/stage_bot.gd) with the weaker body play each stage from the door to the exit, which also proves
## that every layout can be crossed. "flow" plays stage B1 through `Main`, `EncounterManager` and `Session`: the boss link,
## the rewards, the save, a replay that pays nothing and a fail that costs nothing. "art" checks the wiring of P-06's
## sprites (docs/GDD-tech.md section 14, "Art"): the hit boxes against the asset list and the drawn silhouettes, the tileset
## slots against the Art Bible, which strip and frame each state of an enemy, a boss and the HUD asks for, and the
## fallbacks, with generated strips standing in for the art that is not drawn yet.
## With no arguments every part runs. The checks use their own save file (user://check_s7.json), never the player's.
## Prints "S7 CHECK PASS" (exit 0), or every failure (exit 1). Waits count game seconds, so --fixed-fps is optional.

## Sums the process delta; without --fixed-fps a headless frame is not 1/60 s.
class Clock extends Node:
	var seconds := 0.0

	func _process(delta: float) -> void:
		seconds += delta


const GDD_SYSTEMS := "res://docs/GDD-systems.md"
const GDD_LEVELS := "res://docs/GDD-levels.md"
const SAVE_PATH := "user://check_s7.json"
const DT := 1.0 / 60.0
const TILE := 16
const ROWS := 11
## Stage.Phase: the check reads the stage through plain properties because a --script cannot name the autoload-bound classes.
const PH_GO := 0
const PH_PLAY := 1
const PH_DYING := 2
const PH_TALK := 3
const PH_ENDING := 4
const PH_DONE := 5
const PH_DEFEAT := 6
const STAGES: Array[String] = ["B1", "B2", "B3", "B4"]
const BOSSES: Dictionary[String, String] = {"B1": "beige", "B2": "gpu", "B3": "psu", "B4": "troll"}
## The Swedish names of the GDD's enemy mix -> the ids of data/stages.csv.
const ENEMY_WORDS: Dictionary[String, String] = {
	"Betestrollet": "bait", "Spambotten": "spam", "Gnällspiken": "whiner", "Besserwissern": "pedant", "Skalpbotten": "scalper",
}
const TIERS: Array[String] = ["toppklass", "utmarkt", "bra", "missar"]
## "Every stage passes a jump simulation at full capability and at 93% jump speed and 90% run speed" (GDD-levels section 5).
const WEAK_RUN := 0.9
const WEAK_JUMP := 0.93
## Where the enemy tests put the mascot: three tiles from an enemy on (11,8), and far from it (nine tiles).
const NEAR := Vector2i(8, 8)
const FAR := Vector2i(2, 8)
const GLYPHS := "#=^FobCPXB.s~mu"
const CODE_FILES: Array[String] = [
	"res://scripts/modes/stage.gd", "res://scripts/modes/stage_actor.gd", "res://scripts/modes/stage_art.gd",
	"res://scripts/modes/stage_body.gd", "res://scripts/modes/stage_boss.gd", "res://scripts/modes/stage_bosses.gd",
	"res://scripts/modes/stage_data.gd", "res://scripts/modes/stage_enemies.gd", "res://scripts/modes/stage_hazards.gd",
	"res://scripts/modes/stage_player.gd", "res://scripts/modes/stage_view.gd", "res://scripts/modes/stage_world.gd",
	"res://scripts/ui/stage_hud.gd",
]

var _failures: PackedStringArray = []
var _facts: PackedStringArray = []
var _clock := Clock.new()
var _game: Node
var _profile: Node
var _save: Node
var _dialogue: Node
var _em: Node
var _stage_scene: PackedScene
var _bot_script: GDScript
var _spawner: GDScript
var _plans: Array = []
var _resolved: Array = []
var _results: Array = []
var _clear_likes: Dictionary[String, int] = {}  ## from the GDD's table: stage id -> first-clear Likes
var _parts_done: Dictionary[String, bool] = {}  ## a part that hits a script error stops early, so each marks its end
var _forced_rise := 2  ## tiles, from the GDD's table of section 5


func _initialize() -> void:
	root.add_child(_clock)
	await process_frame  # autoload _ready() has run after the first frame
	TranslationServer.set_locale("sv")
	_game = root.get_node("Game")
	_profile = root.get_node("Profile")
	_save = root.get_node("Save")
	_dialogue = root.get_node("Dialogue")
	_em = root.get_node("EncounterManager")
	_save.path = SAVE_PATH
	_cleanup()
	_stage_scene = load("res://scenes/modes/stage.tscn")
	_bot_script = load("res://tools/stage_bot.gd")
	_spawner = load("res://scripts/modes/stage_enemies.gd")
	var parts := OS.get_cmdline_user_args()
	var all := parts.is_empty()
	var ran: Array[String] = []
	if all or parts.has("data"):
		ran.append_array(["data", "text", "layouts"])
		_check_data()
		_check_text()
		_check_layouts()
	elif parts.has("clears") or parts.has("flow"):
		_check_data()  # the payouts are worked out from the GDD's table
	if all or parts.has("physics"):
		ran.append_array(["physics", "assists", "surfaces", "reach"])
		_check_physics()
	if all or parts.has("rules"):
		ran.append_array(["rules_start", "rules_hazards", "rules_enemies", "rules_coins", "rules_lives", "rules_rewards"])
		await _check_rules()
	if all or parts.has("bosses"):
		ran.append_array(["boss_common", "boss_beige", "boss_gpu", "boss_psu", "boss_troll"])
		await _check_bosses()
	if all or parts.has("clears"):
		ran.append("clears")
		await _check_clears()
	if all or parts.has("flow"):
		ran.append("flow")
		await _check_flow()
	if all or parts.has("art"):
		ran.append("art")
		await _check_art()
	for part in ran:
		_expect(_parts_done.has(part), "the %s check ran to its end (a script error stops it early)" % part)
	_cleanup()
	if _failures.is_empty():
		print("S7 CHECK PASS")
		for fact in _facts:
			print("  ", fact)
		quit(0)
	else:
		for f in _failures:
			printerr("S7 CHECK FAIL: ", f)
		quit(1)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)


func _near(a: float, b: float, tolerance: float) -> bool:
	return absf(a - b) <= tolerance


# ---- part 1: data, text and layouts ----

func _check_data() -> void:
	# Section 5 of the GDD names its constants with their values: `ST_RUN_SPEED` (80px/s), `ST_AIR_CONTROL` (80%) ...
	var five := _between(FileAccess.get_file_as_string(GDD_SYSTEMS), "## 5. Side-scrolling boss stages", "## 6.")
	_expect(not five.is_empty(), "section 5 of GDD-systems.md is there")
	var named := 0
	for m in RegEx.create_from_string("`([A-Z][A-Z0-9_]*)` \\(x?([0-9]+(?:\\.[0-9]+)?)(%?)").search_all(five):
		var key := m.get_string(1)
		var value := m.get_string(2).to_float() / (100.0 if m.get_string(3) == "%" else 1.0)
		named += 1
		_expect(_game.constants.has(key), "%s of the GDD is in data/constants.csv" % key)
		if _game.constants.has(key):
			_expect(is_equal_approx(_game.const_float(key), value), "%s is %s in constants.csv, the GDD says %s" % [key, _game.const_float(key), value])
	_expect(named >= 45, "the GDD names its stage constants (%d found)" % named)
	_facts.append("%d constants of GDD section 5 match constants.csv" % named)

	# The table of the four stages: tiles, clean time, par, coins, Likes of the first clear and checkpoints.
	var rows := 0
	var table := RegEx.create_from_string("^\\| (\\d) [^|]*\\| (\\d+) \\| (\\d+)s \\| (\\d+)s \\| (\\d+) \\| (\\d+) \\| (\\d+) \\|")
	for line in five.split("\n"):
		var m := table.search(line)
		if m == null:
			continue
		rows += 1
		var n := m.get_string(1)
		var stage := StageData.load_stage("B" + n)
		var want := {"TILES": m.get_string(2), "CLEAN_SEC": m.get_string(3), "PAR_SEC": m.get_string(4), "COINS": m.get_string(5), "CLEAR_LIKES": m.get_string(6), "CHECKPOINTS": m.get_string(7)}
		for suffix in want:
			var key := "ST%s_%s" % [n, suffix]
			_expect(_game.const_int(key) == int(want[suffix]), "%s is %s in constants.csv, the GDD table says %s" % [key, _game.const_int(key), want[suffix]])
		_clear_likes["B" + n] = int(want["CLEAR_LIKES"])
		_expect(stage.cols == int(want["TILES"]), "B%s is %d tiles wide, the GDD says %s" % [n, stage.cols, want["TILES"]])
		_expect(stage.coins.size() == int(want["COINS"]), "B%s has %d coins, the GDD says %s" % [n, stage.coins.size(), want["COINS"]])
		_expect(stage.checkpoints.size() == int(want["CHECKPOINTS"]), "B%s has %d checkpoints, the GDD says %s" % [n, stage.checkpoints.size(), want["CHECKPOINTS"]])
		_expect(float(want["PAR_SEC"].to_int()) > float(want["CLEAN_SEC"].to_int()), "B%s: par is above the clean time" % n)
	_expect(rows == 4, "the GDD table has the four stages (%d)" % rows)

	# GDD-levels section 3: per stage the mix of enemies, the hazards, the checkpoints, the boss and the exit.
	var three := _between(FileAccess.get_file_as_string(GDD_LEVELS), "## 3. Boss stages", "## 4.")
	var seen := 0
	for line in three.split("\n"):
		if not line.begins_with("| B"):
			continue
		var cells := line.split("|")
		if cells.size() < 8:
			continue
		var id := cells[1].strip_edges().get_slice(" ", 0)
		if not STAGES.has(id):
			continue
		seen += 1
		_check_level_row(StageData.load_stage(id), id, cells)
	_expect(seen == 4, "GDD-levels section 3 has a row for each of the four stages (%d)" % seen)

	# The rows the stage reads: stages.csv, the three tables beside it, encounters.csv, the scene, the music, the export.
	var rows_csv := CsvTable.rows("res://data/stages.csv")
	_expect(rows_csv.size() == 4, "data/stages.csv has four rows")
	var manifest := FileAccess.get_file_as_string("res://assets/audio/manifest.csv")
	for row in rows_csv:
		var id: String = row.id
		_expect(BOSSES.get(id, "") == row.boss, "%s: the boss column is %s (%s)" % [id, BOSSES.get(id, "?"), row.boss])
		_expect(FileAccess.file_exists("res://data/stages/%s" % row.file), "%s: the layout file %s exists" % [id, row.file])
		_expect(manifest.contains("music/%s.ogg" % row.music), "%s: the music %s is in the audio manifest" % [id, row.music])
	var encounter_ids := {}
	for row in CsvTable.rows("res://data/encounters.csv"):
		if STAGES.has(row.id):
			encounter_ids[row.id] = true
			# V12 turns a boss row into a battle (tools/check_boss.gd) when its boss is built; the stage stays in the repo and in this check.
			var stage_row: bool = row.mode == "stage" and row.enemy_id == "" and int(row.level) == 0
			var battle_row: bool = row.mode == "battle" and String(row.enemy_id).begins_with("boss_") and int(row.level) >= 1
			_expect(row.kind == "boss" and (stage_row or battle_row), "%s: the encounter row is a boss row that runs the stage mode, or its battle (%s)" % [row.id, row])
	_expect(encounter_ids.size() == 4, "data/encounters.csv has a row for each stage")
	_expect(FileAccess.file_exists("res://scenes/modes/stage.tscn"), "scenes/modes/stage.tscn exists")
	var presets := FileAccess.get_file_as_string("res://export_presets.cfg")
	_expect(presets.count("data/stages/*.txt") == 2, "both export presets ship data/stages/*.txt (%d)" % presets.count("data/stages/*.txt"))
	for csv in ["stages", "stage_movers", "stage_tips"]:
		_expect(FileAccess.get_file_as_string("res://data/%s.csv.import" % csv).contains("importer=\"keep\""), "data/%s.csv has its keep importer stub" % csv)
	_parts_done["data"] = true


## One row of the GDD-levels table against the layout.
func _check_level_row(stage: StageData, id: String, cells: PackedStringArray) -> void:
	# "5: Betestrollet 3, Spambotten 2"
	var counts := {}
	for word in ENEMY_WORDS:
		var m := RegEx.create_from_string(word + " (\\d+)").search(cells[3])
		if m != null:
			counts[ENEMY_WORDS[word]] = m.get_string(1).to_int()
	var have := {}
	for enemy in stage.enemies:
		have[enemy.type] = int(have.get(enemy.type, 0)) + 1
	_expect(_same_counts(have, counts), "%s: the enemy mix is %s, the GDD says %s" % [id, have, counts])
	_expect(stage.enemies.size() == cells[3].get_slice(":", 0).strip_edges().to_int(), "%s: %d trolls and bots, the GDD says %s" % [id, stage.enemies.size(), cells[3].get_slice(":", 0).strip_edges()])
	# "C x2: (37,7), (60,8) . B (75,8) . X (77,8)"
	var points: Array[Vector2i] = []
	for m in RegEx.create_from_string("\\((\\d+),(\\d+)\\)").search_all(cells[5]):
		points.append(Vector2i(m.get_string(1).to_int(), m.get_string(2).to_int()))
	var n_checkpoints := RegEx.create_from_string("C ×(\\d+)").search(cells[5]).get_string(1).to_int()
	_expect(points.size() == n_checkpoints + 2, "%s: the arena cell lists the checkpoints, B and X (%d points)" % [id, points.size()])
	if points.size() == n_checkpoints + 2:
		_expect(points.slice(0, n_checkpoints) == stage.checkpoints, "%s: the checkpoints are %s, the GDD says %s" % [id, stage.checkpoints, points.slice(0, n_checkpoints)])
		_expect(stage.boss_tile == points[n_checkpoints], "%s: the boss stands at %s, the GDD says %s" % [id, stage.boss_tile, points[n_checkpoints]])
		_expect(stage.exit_tile == points[n_checkpoints + 1], "%s: the exit is at %s, the GDD says %s" % [id, stage.exit_tile, points[n_checkpoints + 1]])
	# "spikes `^` (2)", "steam jets `s` (5)", "fire strips `F` (6, ...)", "bait coins `u` (6, ...)"
	var hazards := 0
	for m in RegEx.create_from_string("`([\\^sFu])` \\((\\d+)").search_all(cells[2]):
		hazards += 1
		var glyph := m.get_string(1)
		_expect(stage.tiles_of(glyph).size() == m.get_string(2).to_int(), "%s: %d tiles of %s, the GDD says %s" % [id, stage.tiles_of(glyph).size(), glyph, m.get_string(2)])
	_expect(hazards == 1, "%s: the theme cell names its new hazard (%d)" % [id, hazards])
	# B2: "zones at x12–21, x48–56, arena x66–73"
	var zones := {}
	for m in RegEx.create_from_string("x(\\d+)–(\\d+)").search_all(cells[2]):
		for x in range(m.get_string(1).to_int(), m.get_string(2).to_int() + 1):
			zones[x] = true
	if id == "B2":
		var shimmer := {}
		for tile in stage.shimmer:
			shimmer[tile.x] = true
		_expect(shimmer.keys().size() == zones.keys().size() and shimmer.keys().all(func(x: int) -> bool: return zones.has(x)), "B2: the heat shimmer covers the GDD's zones (%s)" % str(shimmer.keys()))
	# B3: "m1 slides right 4 tiles (x19–25), m2 lifts 3 tiles (rows 6–9), the arena platforms bob 1 tile in phase"
	if id == "B3":
		var slide := RegEx.create_from_string("slides right (\\d+) tiles \\(x(\\d+)–(\\d+)\\)").search(cells[2])
		var lift := RegEx.create_from_string("lifts (\\d+) tiles \\(rows (\\d+)–(\\d+)\\)").search(cells[2])
		var bob := RegEx.create_from_string("bob (\\d+) tile").search(cells[2])
		_expect(slide != null and lift != null and bob != null, "B3: the GDD describes m1, m2 and the bobbing arena platforms")
		if slide != null and lift != null and bob != null:
			var m1: Dictionary = {}
			var m2: Dictionary = {}
			var bobbing: Array[Dictionary] = []
			for mover in stage.movers:
				if mover.dx > 0:
					m1 = mover
				elif mover.dy < 0:
					m2 = mover
				elif mover.col >= stage.arena_col():
					bobbing.append(mover)
			_expect(not m1.is_empty() and m1.dx == slide.get_string(1).to_int() and m1.col == slide.get_string(2).to_int() and m1.col + m1.width + m1.dx - 1 == slide.get_string(3).to_int(), "B3: m1 slides right %s tiles over x%s to %s: %s" % [slide.get_string(1), slide.get_string(2), slide.get_string(3), m1])
			_expect(not m2.is_empty() and -m2.dy == lift.get_string(1).to_int() and m2.row == lift.get_string(3).to_int() and m2.row + m2.dy == lift.get_string(2).to_int(), "B3: m2 lifts %s tiles from row %s to row %s: %s" % [lift.get_string(1), lift.get_string(3), lift.get_string(2), m2])
			_expect(bobbing.size() == 3, "B3: three arena platforms (%d)" % bobbing.size())
			for mover in bobbing:
				_expect(mover.dy == bob.get_string(1).to_int() and mover.phase == bobbing[0].phase and mover.sec == bobbing[0].sec, "B3: the arena platforms bob %s tile in phase: %s" % [bob.get_string(1), mover])


func _same_counts(a: Dictionary, b: Dictionary) -> bool:
	if a.size() != b.size():
		return false
	for key in a:
		if not b.has(key) or int(b[key]) != int(a[key]):
			return false
	return true


func _between(text: String, from: String, to: String) -> String:
	var a := text.find(from)
	if a < 0:
		return ""
	var b := text.find(to, a + from.length())
	return text.substr(a, (b if b >= 0 else text.length()) - a)


# ---- text ----

func _check_text() -> void:
	var literals := 0
	var variants := RegEx.create_from_string("_remark\\(\"([a-z0-9_]+)\", (\\d+)")
	var key_literal := RegEx.create_from_string("\"((?:boss|ui)_[a-z0-9_]*[a-z0-9])\"")
	var swedish := RegEx.create_from_string("\"[^\"\\n]*[åäöÅÄÖ][^\"\\n]*\"")
	for path in CODE_FILES:
		var code := FileAccess.get_file_as_string(path)
		_expect(not code.is_empty(), "%s can be read" % path)
		for m in key_literal.search_all(code):
			var key := m.get_string(1)
			literals += 1
			_expect(Loc.has(key) or Loc.has(key + "_one") or Loc.has(key + "_1"), "%s: the text key %s exists" % [path.get_file(), key])
		for m in variants.search_all(code):
			var prefix := m.get_string(1)
			var n := m.get_string(2).to_int()
			for i in range(1, n + 1):
				_expect(Loc.has("%s_%d" % [prefix, i]), "%s: variant %s_%d exists" % [path.get_file(), prefix, i])
			_expect(not Loc.has("%s_%d" % [prefix, n + 1]), "%s: %s has no variant that the code never says (%d)" % [path.get_file(), prefix, n + 1])
		for line in code.split("\n"):
			var found := swedish.search(_code_part(line))
			_expect(found == null, "%s: no Swedish literal in code (%s)" % [path.get_file(), found.get_string() if found != null else ""])
	_expect(literals > 40, "the stage code names its text keys (%d literals)" % literals)
	for boss in BOSSES.values():
		for key in ["boss_name_%s", "boss_%s_intro", "boss_%s_defeat", "boss_%s_outro"]:
			_expect(Loc.has(key % boss), "text key %s exists" % (key % boss))
	for tier in TIERS:
		_expect(Loc.has("boss_clear_flavor_" + tier) and Loc.has("ui_award_" + tier), "the clear card has a line and an Award for %s" % tier)
	for row in CsvTable.rows("res://data/stage_tips.csv"):
		_expect(STAGES.has(row.stage) and Loc.has(row.key), "tip %s of %s exists" % [row.key, row.stage])
	for key in ["boss_clear_likes", "boss_whiner", "boss_scalper"]:
		_expect(Loc.has(key + "_one") and Loc.has(key + "_other"), "%s has a singular and a plural" % key)
	_facts.append("%d text keys of the stage code exist, no Swedish in code" % literals)
	_parts_done["text"] = true


## The code of a line without its comment (a `#` inside a string does not start one).
func _code_part(line: String) -> String:
	var quoted := false
	for i in line.length():
		if line[i] == "\"":
			quoted = not quoted
		elif line[i] == "#" and not quoted:
			return line.substr(0, i)
	return line


# ---- layouts ----

func _check_layouts() -> void:
	var movers_csv := CsvTable.rows("res://data/stage_movers.csv")
	for id in STAGES:
		var stage := StageData.load_stage(id)
		var width := stage.grid[0].length()
		_expect(stage.grid.size() == ROWS, "%s: %d rows (%d)" % [id, ROWS, stage.grid.size()])
		for y in stage.grid.size():
			_expect(stage.grid[y].length() == width, "%s: row %d is as wide as row 0" % [id, y])
			for glyph in stage.grid[y]:
				_expect(GLYPHS.contains(glyph), "%s: row %d has an unknown glyph '%s'" % [id, y, glyph])
			_expect(stage.grid[y].ends_with("#"), "%s: row %d ends in the wall" % [id, y])
		_expect(stage.tiles_of("P").size() == 1 and stage.tiles_of("X").size() == 1 and stage.tiles_of("B").size() == 1, "%s: one start, one exit, one boss" % id)
		_expect(stage.arena_col() == stage.cols - StageData.ARENA_COLS, "%s: the arena is the last %d columns, from the last C (%d of %d)" % [id, StageData.ARENA_COLS, stage.arena_col(), stage.cols])
		_expect(stage.exit_tile.x >= stage.cols - 3 and stage.boss_tile.x > stage.arena_col() and stage.boss_tile.x < stage.exit_tile.x, "%s: the boss is in the arena, the exit at its far end" % id)
		_expect(stage.enemies.size() == stage.tiles_of("b").size(), "%s: stages.csv lists a type for every b" % id)
		for tile in [stage.start, stage.exit_tile, stage.boss_tile] + stage.checkpoints:
			_expect(stage.is_solid(tile + Vector2i.DOWN) or stage.is_one_way(tile + Vector2i.DOWN), "%s: %s stands on something" % [id, tile])
			_expect(not stage.is_solid(tile), "%s: %s is not inside a wall" % [id, tile])
		for tile in stage.tiles_of("F"):
			_expect(stage.glyph(tile + Vector2i.LEFT) != "F" and stage.glyph(tile + Vector2i.RIGHT) != "F", "%s: the fire strip at %s is one tile wide" % [id, tile])
			_expect(stage.is_solid(tile + Vector2i.DOWN), "%s: the fire strip at %s burns on the floor" % [id, tile])
		for tile in stage.tiles_of("^"):
			_expect(stage.is_solid(tile + Vector2i.DOWN), "%s: the spike at %s stands on the floor" % [id, tile])
		var arena_jets := 0
		for tile in stage.jets:
			arena_jets += 1 if tile.x >= stage.arena_col() else 0
		if id == "B2":
			_expect(arena_jets >= 2, "B2: the arena has steam jets for the heat (%d)" % arena_jets)
		else:
			_expect(stage.jets.is_empty(), "%s: steam jets are B2's" % id)
		# Platforms and the table that moves them agree.
		var homes := {}
		for mover in stage.movers:
			homes["%d,%d" % [mover.col, mover.row]] = true
			_expect(mover.sec > 0.0 and mover.dwell >= 0.0, "%s: the mover at (%d,%d) has a travel time" % [id, mover.col, mover.row])
		for row in movers_csv:
			if row.stage == id:
				_expect(homes.has("%s,%s" % [row.col, row.row]), "%s: stage_movers.csv has a row for an m that is not there (%s,%s)" % [id, row.col, row.row])
		_check_ground(stage)
		_check_coins(stage)
	_parts_done["layouts"] = true


## Pits and steps along the floor (GDD-levels section 5): gaps of at most ST_MAX_GAP_TILES, a wider pit needs a platform in
## it (and then the hops from the floor to the platform count), rises of at most two tiles on the way, and the figures of
## that section's table.
func _check_ground(stage: StageData) -> void:
	var max_gap: int = _game.const_int("ST_MAX_GAP_TILES")
	var max_step: int = _game.const_int("ST_MAX_STEP_TILES")
	var widest := 0
	var forced := 0
	var crossed_widths: Array[int] = []
	var x := 0
	var previous := -1
	while x < stage.cols - 1:  # the last column is the end wall
		var top := _ground_top(stage, x)
		if top < 0:  # a pit: measure the run
			var end := x
			while end < stage.cols and _ground_top(stage, end) < 0:
				end += 1
			var width := end - x
			var in_pit := 0
			for mover in stage.movers:
				if mover.col >= x and mover.col + mover.width <= end:
					in_pit += mover.width
			if width > max_gap:
				_expect(in_pit > 0, "%s: the pit at x%d is %d wide and has no platform in it" % [stage.id, x, width])
				crossed_widths.append(width)
				widest = maxi(widest, ceili((width - in_pit) / 2.0))
			else:
				widest = maxi(widest, width)
			x = end
			previous = -1
			continue
		if previous >= 0 and top < previous:
			forced = maxi(forced, previous - top)
		previous = top
		x += 1
	_expect(forced <= max_step, "%s: a rise of %d tiles on the way is more than ST_MAX_STEP_TILES" % [stage.id, forced])
	_expect(widest <= max_gap, "%s: a hop of %d tiles is more than ST_MAX_GAP_TILES" % [stage.id, widest])
	var table := RegEx.create_from_string("^\\| %s \\| (\\d+) \\| (\\d+)([^|]*)\\| (\\d+) \\| (\\d+) \\|" % stage.id)
	for line in FileAccess.get_file_as_string(GDD_LEVELS).split("\n"):
		var m := table.search(line)
		if m != null:
			_expect(widest == m.get_string(2).to_int(), "%s: the widest pit or hop is %d tiles, the GDD says %s" % [stage.id, widest, m.get_string(2)])
			_expect(forced <= m.get_string(4).to_int(), "%s: the forced rise is %d tiles, the GDD allows %s" % [stage.id, forced, m.get_string(4)])
			var extra := RegEx.create_from_string("plus two (\\d+)-wide").search(m.get_string(3))
			var wide: Array[int] = []
			if extra != null:
				wide.append(extra.get_string(1).to_int())
				wide.append(extra.get_string(1).to_int())
			_expect(crossed_widths == wide, "%s: the pits wider than %d tiles are %s, the GDD says %s" % [stage.id, max_gap, crossed_widths, wide])
			_forced_rise = m.get_string(4).to_int()
			_facts.append("%s: %d tiles, widest pit %d, forced rise %d" % [stage.id, stage.cols, widest, forced])
			return
	_expect(false, "%s: GDD-levels section 5 has a row for the stage" % stage.id)


## The row of the top of the solid tiles that reach the bottom row of a column, or -1 for a pit.
func _ground_top(stage: StageData, x: int) -> int:
	var top := -1
	for y in range(ROWS - 1, -1, -1):
		if not stage.is_solid(Vector2i(x, y)):
			break
		top = y
	return top


## Every coin can be taken by a jump from something to stand on: a surface within four tiles under it and two beside it (a
## coin in the arc over a pit), counting every tile a moving platform passes.
func _check_coins(stage: StageData) -> void:
	var path := {}
	for mover in stage.movers:
		for x in range(mover.col, mover.col + mover.width + maxi(mover.dx, 0)):
			for y in range(mini(mover.row, mover.row + mover.dy), maxi(mover.row, mover.row + mover.dy) + 1):
				path[Vector2i(x, y)] = true
	var unreachable: Array[Vector2i] = []
	for coin in stage.coins:
		_expect(not stage.is_solid(coin), "%s: the coin at %s is not inside a wall" % [stage.id, coin])
		var found := false
		for dx in range(-2, 3):
			for dy in range(1, 5):
				var tile := coin + Vector2i(dx, dy)
				found = found or stage.is_solid(tile) or stage.is_one_way(tile) or path.has(tile)
		if not found:
			unreachable.append(coin)
	_expect(unreachable.is_empty(), "%s: coins with nothing to jump from: %s" % [stage.id, unreachable])


# ---- part 2: the body ----

func _flat(cols: int) -> Array[String]:
	var rows: Array[String] = []
	for y in ROWS:
		rows.append(("#" if y >= 9 else ".").repeat(cols))
	return rows


func _put(rows: Array[String], x: int, y: int, glyph: String, w := 1) -> void:
	for i in w:
		rows[y] = rows[y].substr(0, x + i) + glyph + rows[y].substr(x + i + 1)


func _world(rows: Array[String], movers: Array[Dictionary] = []) -> StageWorld:
	var data := StageData.new()
	data.grid = PackedStringArray(rows)
	data.cols = rows[0].length()
	data.movers = movers
	return StageWorld.new(data)


## A body standing on the floor of a test world with its feet on the tile row `at.y + 1`.
func _body(world: StageWorld, at: Vector2i) -> StageBody:
	var body := StageBody.new(Callable(_game, "const_float"))
	body.place(Vector2(at.x * TILE + 8, (at.y + 1) * TILE))
	for i in 5:
		body.step(0, false, false, DT, world)
	return body


## Height of the apex and the time in the air of one jump from the floor, the button held for `held_ticks` (-1: all the way).
func _jump(world: StageWorld, held_ticks: int) -> Dictionary:
	var body := _body(world, Vector2i(2, 8))
	var floor_y := body.pos.y
	var apex := 0.0
	var ticks := 0
	var i := 0
	while i < 200:
		var held := held_ticks < 0 or i < held_ticks
		body.step(0, i == 0, held, DT, world)
		apex = maxf(apex, floor_y - body.pos.y)
		if i > 0 and body.on_floor:
			break
		ticks += 1
		i += 1
	return {"apex": apex, "seconds": (ticks + 1) * DT}


## True when some timing of a jump, running right from tile column `start_x`, ends on the floor at or beyond `goal_x`.
func _can_cross(rows: Array[String], start_x: int, goal_x: float, goal_y: float, run: float, jump: float) -> bool:
	var world := _world(rows)
	for pre in 70:
		var body := _body(world, Vector2i(start_x, 8))
		body.run_scale = run
		body.jump_scale = jump
		for i in 220:
			body.step(1, i == pre, i >= pre, DT, world)
			if i > pre and body.on_floor:
				if body.pos.x >= goal_x and is_equal_approx(body.pos.y, goal_y):
					return true
				break
			if body.pos.y > 400.0:
				break
	return false


func _check_physics() -> void:
	var g := func(key: String) -> float: return _game.const_float(key)
	var flat := _world(_flat(60))
	# Jump: "3.5 tiles high, 0.71 s airtime" (GDD section 5).
	var full := _jump(flat, -1)
	_expect(full.apex >= 3.4 * TILE and full.apex <= 3.6 * TILE, "a jump is 3.5 tiles high (%.1f px)" % full.apex)
	_expect(_near(full.seconds, 0.71, 0.02), "a jump is in the air for 0.71 s (%.3f s)" % full.seconds)
	var tap := _jump(flat, 2)
	_expect(tap.apex > 0.0 and tap.apex < full.apex * g.call("ST_JUMP_CUT"), "letting go early cuts the jump below %.0f%% (%.1f against %.1f px)" % [g.call("ST_JUMP_CUT") * 100.0, tap.apex, full.apex])
	# Run: full speed after the acceleration, and the friction stops it.
	var body := _body(flat, Vector2i(2, 8))
	var reached := -1
	for i in 60:
		body.step(1, false, false, DT, flat)
		if reached < 0 and absf(body.vel.x - g.call("ST_RUN_SPEED")) < 0.01:
			reached = i + 1
	_expect(_near(float(reached) * DT, g.call("ST_RUN_SPEED") / g.call("ST_ACCEL"), 2.0 * DT), "the mascot reaches %.0f px/s in %.2f s (%d ticks)" % [g.call("ST_RUN_SPEED"), g.call("ST_RUN_SPEED") / g.call("ST_ACCEL"), reached])
	_expect(body.vel.x <= g.call("ST_RUN_SPEED") + 0.01, "the run speed is capped")
	var stop := 0
	while absf(body.vel.x) > 0.0 and stop < 60:
		body.step(0, false, false, DT, flat)
		stop += 1
	_expect(_near(float(stop) * DT, g.call("ST_RUN_SPEED") / g.call("ST_FRICTION"), 2.0 * DT), "the friction stops a run in %.2f s (%d ticks)" % [g.call("ST_RUN_SPEED") / g.call("ST_FRICTION"), stop])
	# Air control: the same push gains 80% as much speed in the air.
	var air := _body(flat, Vector2i(2, 8))
	air.step(0, true, true, DT, flat)
	var v0 := air.vel.x
	air.step(1, false, true, DT, flat)
	_expect(_near(air.vel.x - v0, g.call("ST_ACCEL") * g.call("ST_AIR_CONTROL") * DT, 0.01), "in the air a push is %.0f%% of the ground's (%.3f px/s)" % [g.call("ST_AIR_CONTROL") * 100.0, air.vel.x - v0])
	# Fall cap.
	var fall := _body(flat, Vector2i(2, 8))
	fall.place(Vector2(40, 16))
	var fastest := 0.0
	for i in 120:
		fall.step(0, false, false, DT, flat)
		fastest = maxf(fastest, fall.vel.y)
	_expect(_near(fastest, g.call("ST_MAX_FALL"), 0.01), "a fall is capped at %.0f px/s (%.1f)" % [g.call("ST_MAX_FALL"), fastest])
	_check_assists(flat, g)
	_check_surfaces(g)
	_check_reach()
	_parts_done["physics"] = true


## Coyote time and the jump buffer.
func _check_assists(flat: StageWorld, g: Callable) -> void:
	var rows := _flat(60)
	_put(rows, 11, 9, ".", 49)
	_put(rows, 11, 10, ".", 49)
	var ledge := _world(rows)
	var jumps := {}
	for delay in [2, 8]:
		var body := _body(ledge, Vector2i(8, 8))
		var guard := 0
		while body.on_floor and guard < 300:
			body.step(1, false, false, DT, ledge)
			guard += 1
		for i in delay:
			body.step(1, false, false, DT, ledge)
		body.step(1, true, true, DT, ledge)
		jumps[delay] = body.vel.y < -100.0
	_expect(jumps[2], "a jump pressed %.2f s after the edge still works (coyote %.2f s)" % [2.0 * DT, g.call("ST_COYOTE_SEC")])
	_expect(not jumps[8], "a jump pressed %.2f s after the edge does not (coyote %.2f s)" % [8.0 * DT, g.call("ST_COYOTE_SEC")])
	# The buffer: a press a little before the landing jumps on landing, a press long before does not.
	var landing := -1
	var probe := _body(flat, Vector2i(2, 8))
	probe.place(Vector2(40, 48))
	for i in 200:
		probe.step(0, false, false, DT, flat)
		if probe.on_floor:
			landing = i
			break
	_expect(landing > 12, "the buffer test falls long enough (%d ticks)" % landing)
	var buffered := {}
	for early in [3, 9]:
		var body := _body(flat, Vector2i(2, 8))
		body.place(Vector2(40, 48))
		var jumped := false
		for i in landing + 8:
			body.step(0, i == landing - early, false, DT, flat)
			jumped = jumped or body.vel.y < -100.0
		buffered[early] = jumped
	_expect(buffered[3], "a press %.2f s before the landing jumps (buffer %.2f s)" % [3.0 * DT, g.call("ST_JUMP_BUFFER_SEC")])
	_expect(not buffered[9], "a press %.2f s before the landing does not (buffer %.2f s)" % [9.0 * DT, g.call("ST_JUMP_BUFFER_SEC")])
	_parts_done["assists"] = true


## One-way tiles, walls, the closed arena wall, ceilings and moving platforms.
func _check_surfaces(g: Callable) -> void:
	var rows := _flat(60)
	_put(rows, 20, 6, "=", 5)
	_put(rows, 30, 6, "#", 5)
	var world := _world(rows)
	# From below a one-way tile lets you through, and you land on top of it.
	var body := _body(world, Vector2i(22, 8))
	var rose := false
	var stood := false
	for i in 100:
		body.step(0, i == 0, true, DT, world)
		rose = rose or body.pos.y < 6 * TILE
		if i > 5 and body.on_floor:
			stood = _near(body.pos.y, 6.0 * TILE, 0.01)
			break
	_expect(rose and stood, "a one-way tile is passed from below and stood on from above (rose %s, stood %s)" % [rose, stood])
	# A solid tile stops the head.
	var under := _body(world, Vector2i(32, 8))
	var highest := 999.0
	for i in 60:
		under.step(0, i == 0, true, DT, world)
		highest = minf(highest, under.pos.y)
	_expect(highest >= 7.0 * TILE + under.height - 0.01, "a ceiling stops a jump (feet no higher than %.1f)" % highest)
	# A wall stops a run, and so does the closed arena wall.
	var wall_rows := _flat(60)
	_put(wall_rows, 24, 8, "#")
	var walled := _world(wall_rows)
	var runner := _body(walled, Vector2i(20, 8))
	for i in 120:
		runner.step(1, false, false, DT, walled)
	_expect(runner.pos.x <= 24.0 * TILE - runner.width * 0.5 + 0.01 and runner.vel.x == 0.0, "a wall stops a run (x %.1f)" % runner.pos.x)
	var arena := _world(_flat(60))
	arena.wall_col = 30
	var runner_left := _body(arena, Vector2i(34, 8))
	for i in 240:
		runner_left.step(-1, false, false, DT, arena)
	_expect(runner_left.pos.x >= 31.0 * TILE + runner_left.width * 0.5 - 0.01, "the closed arena wall holds (x %.1f)" % runner_left.pos.x)
	# A moving platform carries what stands on it, stays between its ends and waits there.
	var mover := {"col": 10, "row": 8, "width": 3, "dx": 4, "dy": 0, "sec": 2.0, "dwell": 0.5, "phase": 0.0}
	var moving := _world(_flat(60), [mover] as Array[Dictionary])
	var platform: StageWorld.Platform = moving.platforms[0]
	var home := platform.rect.position
	var low := 1.0e9
	var high := -1.0e9
	var at_dwell := Vector2.ZERO
	for i in int(2.0 * 2.0 * (2.0 + 0.5) * 60.0):
		moving.advance(i * DT)
		low = minf(low, platform.rect.position.x)
		high = maxf(high, platform.rect.position.x)
		if i == int(2.25 * 60.0):
			at_dwell = platform.rect.position
	_expect(_near(low, home.x, 0.01) and _near(high, home.x + 4.0 * TILE, 0.01), "a mover stays between its ends (%.1f to %.1f)" % [low, high])
	_expect(_near(at_dwell.x, home.x + 4.0 * TILE, 0.01), "a mover waits at the far end (%.1f)" % at_dwell.x)
	moving.advance(0.0)
	var rider := StageBody.new(Callable(_game, "const_float"))
	rider.place(Vector2(platform.rect.get_center().x, platform.rect.position.y))
	var start_x := rider.pos.x
	for i in 90:
		moving.advance((i + 1) * DT)
		rider.step(0, false, false, DT, moving)
	_expect(rider.on_floor and rider.platform == platform and _near(rider.pos.x - start_x, platform.rect.position.x - home.x, 1.0), "a body on a mover is carried with it (%.1f of %.1f px)" % [rider.pos.x - start_x, platform.rect.position.x - home.x])
	_parts_done["surfaces"] = true


## What can be crossed: ST_MAX_GAP_TILES wide gaps and ST_MAX_STEP_TILES high ledges at the weaker strength, nothing absurd at full.
func _check_reach() -> void:
	var gap_tiles: int = _game.const_int("ST_MAX_GAP_TILES")
	var step_tiles: int = _game.const_int("ST_MAX_STEP_TILES")
	for strength in [[1.0, 1.0], [WEAK_RUN, WEAK_JUMP]]:
		var label := "full strength" if strength[0] == 1.0 else "at 90% run and 93% jump"
		var rows := _flat(60)
		_put(rows, 11, 9, ".", gap_tiles)
		_put(rows, 11, 10, ".", gap_tiles)
		_expect(_can_cross(rows, 8, (11 + gap_tiles) * TILE + 2.0, 9.0 * TILE, strength[0], strength[1]), "a gap of %d tiles can be crossed %s" % [gap_tiles, label])
		# The weaker body has to climb the forced rise (two tiles); the third tile is an optional rise at full strength.
		var rise: int = step_tiles if strength[0] == 1.0 else _forced_rise
		var ledge := _flat(60)
		for y in range(9 - rise, 9):
			_put(ledge, 14, y, "#", 20)
		_expect(_can_cross(ledge, 8, 14.0 * TILE + 2.0, float(9 - rise) * TILE, strength[0], strength[1]), "a ledge of %d tiles can be climbed %s" % [rise, label])
	var wide := _flat(60)
	_put(wide, 11, 9, ".", gap_tiles + 3)
	_put(wide, 11, 10, ".", gap_tiles + 3)
	_expect(not _can_cross(wide, 8, (11 + gap_tiles + 3) * TILE + 2.0, 9.0 * TILE, 1.0, 1.0), "a gap of %d tiles cannot, even at full strength" % (gap_tiles + 3))
	var tall := _flat(60)
	for y in range(9 - step_tiles - 1, 9):
		_put(tall, 14, y, "#", 20)
	_expect(not _can_cross(tall, 8, 14.0 * TILE + 2.0, float(9 - step_tiles - 1) * TILE, 1.0, 1.0), "a ledge of %d tiles cannot, even at full strength" % (step_tiles + 1))
	_parts_done["reach"] = true


# ---- part 3: the rules of the real stage ----

## A stage scene begun with `extra` merged into its context, stepped past the start call and then ticked by hand.
func _begin(id: String, extra := {}, wait := true) -> Node:
	var ctx := {"stage_id": id, "hp": 30, "max_hp": 30, "rank": 0, "flags": {}, "seed": 7}
	ctx.merge(extra, true)
	var stage: Node = _stage_scene.instantiate()
	root.add_child(stage)
	stage.begin(ctx)
	stage.set_physics_process(false)
	if wait:
		_tick(stage, ceili(_game.const_float("ST_GO_SEC") / DT) + 2)
	return stage


func _tick(stage: Node, n: int) -> void:
	for i in n:
		stage._physics_process(DT)


func _seconds(stage: Node, sec: float) -> void:
	_tick(stage, roundi(sec / DT))


func _end(stage: Node) -> void:
	if stage.phase == PH_TALK or stage.phase == PH_DEFEAT:  # a beaten boss still has its last line
		await _tap_until(func() -> bool: return stage.phase != PH_TALK and stage.phase != PH_DEFEAT and not _dialogue.active, 10.0)
	stage.queue_free()
	await process_frame


## The mascot standing on the bottom edge of `tile`, nothing in motion (the invulnerability is left as it is).
func _move(stage: Node, tile: Vector2i) -> void:
	var body: StageBody = stage.player.body
	body.place(Vector2(tile.x * TILE + 8, (tile.y + 1) * TILE))
	stage.player.position = body.pos


## The mascot falling onto `rect` from just above its top.
func _drop_on(stage: Node, rect: Rect2, speed := 150.0) -> void:
	var body: StageBody = stage.player.body
	body.pos = Vector2(rect.get_center().x, rect.position.y + 2.0)
	body.vel = Vector2(0.0, speed)
	body.on_floor = false
	body.platform = null
	stage.player.position = body.pos


func _fall(stage: Node) -> void:
	stage.player.body.pos.y = float(ROWS * TILE) + 40.0
	_tick(stage, 1)


func _clear_actors(stage: Node) -> void:
	for actor in stage.actors():
		actor.die(false)
	_tick(stage, 1)


func _spawn(stage: Node, type: String, tile: Vector2i, key: String) -> Node:
	_spawner.spawn(stage, type, tile, key)
	return stage.actors().back()


func _hp_lost(pct: float) -> int:
	return maxi(roundi(30.0 * pct), 1)


## Ticks until `cond` holds and returns the seconds it took (-1.0 if it never did within `limit` seconds).
func _wait_for(stage: Node, cond: Callable, limit: float) -> float:
	for i in roundi(limit / DT):
		if cond.call():
			return i * DT
		stage._physics_process(DT)
	return -1.0


func _check_rules() -> void:
	await _rules_start()
	await _rules_hazards()
	await _rules_enemies()
	await _rules_coins()
	await _rules_lives()
	await _rules_rewards()


func _rules_start() -> void:
	var s := _begin("B1", {"hp": 7}, false)
	_expect(s.phase == PH_GO, "a stage begins with the start call (frozen)")
	_tick(s, 20)
	_expect(s.player.body.pos.x == 2.0 * TILE + 8.0, "nothing moves during the start call")
	_seconds(s, _game.const_float("ST_GO_SEC"))
	_expect(s.phase == PH_PLAY, "after ST_GO_SEC the stage plays")
	_expect(s.hp == 30 and s.max_hp == 30, "the stage door heals fully (arrived with 7, stage HP %d)" % s.hp)
	_expect(s.lives == _game.const_int("ST_LIVES") and s.first_clear, "%d lives, and a first clear" % s.lives)
	await _end(s)
	s = _begin("B1", {"flags": {"boss_1": true}})
	_expect(not s.first_clear, "a stage whose boss has fallen is a replay")
	await _end(s)
	s = _begin("B1", {"rank": _profile.RANK_LEGEND})
	_expect(s.lives == _game.const_int("ST_LIVES") + _game.const_int("PERK_LEGEND_LIVES"), "a Legend gets one more life (%d)" % s.lives)
	await _end(s)
	_parts_done["rules_start"] = true


func _rules_hazards() -> void:
	var s := _begin("B1")
	_clear_actors(s)
	var spike: Vector2i = s.data.spikes[0]
	_move(s, spike)
	_tick(s, 1)
	_expect(s.hp == 30 - _hp_lost(0.25) and s.hits == 1, "a spike takes 25%% of max HP (%d, %d hits)" % [s.hp, s.hits])
	_expect(s.player.invuln > 1.1 and s.player.body.vel.y < 0.0, "a hit gives invulnerability and knockback (%.2f s)" % s.player.invuln)
	_move(s, spike)
	_tick(s, 5)
	_expect(s.hp == 30 - _hp_lost(0.25) and s.hits == 1, "nothing hurts during the invulnerability (%d)" % s.hp)
	_seconds(s, _game.const_float("ST_INVULN_SEC"))
	_move(s, spike)
	_tick(s, 1)
	_expect(s.hp == 30 - 2 * _hp_lost(0.25) and s.hits == 2, "after ST_INVULN_SEC the spike hurts again (%d, %d hits)" % [s.hp, s.hits])
	await _end(s)

	# Fire hurts 25% and then burns 4% of max HP a second for 3 s, and no longer.
	s = _begin("B3")
	_clear_actors(s)
	var fire: Vector2i = s.data.fires[0]
	_move(s, fire)
	_tick(s, 1)
	_expect(s.hp == 30 - _hp_lost(0.25), "a fire strip takes 25%% of max HP (%d)" % s.hp)
	_move(s, s.data.start)
	_seconds(s, 4.0)
	var burnt: int = 30 - _hp_lost(0.25) - s.hp
	_expect(burnt >= 3 and burnt <= 4, "the burn takes 4%% a second for 3 s, about 3.6 HP (%d)" % burnt)
	var after: int = s.hp
	_seconds(s, 2.0)
	_expect(s.hp == after, "the burn stops after ST_BURN_SEC (%d, then %d)" % [after, s.hp])
	# Lethal damage costs a life.
	_seconds(s, _game.const_float("ST_INVULN_SEC"))
	s.hp = 2
	_move(s, fire)
	_tick(s, 1)
	_expect(s.phase == PH_DYING and s.lives == 2, "no HP left costs a life (phase %d, lives %d)" % [s.phase, s.lives])
	await _end(s)

	# Steam: 1 s on, 2 s off, the last 0.5 s of the quiet is a warning, neighbours 0.8 s out of step; the arena waits for the boss.
	s = _begin("B2")
	_clear_actors(s)
	var runs := ""
	var on := 0
	var warn := 0
	var shifted := true
	var arena_quiet := true
	for i in 300:
		s.time = i * 0.01
		var state: int = s.jet_state(0)
		on += 1 if state == 2 else 0
		warn += 1 if state == 1 else 0
		var tag := str(state)
		if not runs.ends_with(tag):
			runs += tag
		s.time = i * 0.01 + 0.8
		shifted = shifted and s.jet_state(0) == _jet_at(s, 1, i * 0.01)
		s.time = i * 0.01
		for j in s.data.jets.size():
			if s.data.jets[j].x >= s.data.arena_col() and s.jet_state(j) != 0:
				arena_quiet = false
	_expect(on == 100 and warn == 50, "a jet is on for 1 s and warns for 0.5 s of its 3 s (on %d, warn %d hundredths)" % [on, warn])
	_expect(runs == "201", "the jet goes plume, quiet, warning (%s)" % runs)
	_expect(shifted, "the next jet is 0.8 s out of step")
	_expect(arena_quiet, "the arena's jets are quiet while GrillForce is cool")
	s.arena_hot = true
	var arena_fires := false
	for i in 300:
		s.time = i * 0.01
		for j in s.data.jets.size():
			arena_fires = arena_fires or (s.data.jets[j].x >= s.data.arena_col() and s.jet_state(j) == 2)
	_expect(arena_fires, "the arena's jets fire when it is hot")
	s.arena_hot = false
	var jet: Vector2i = s.data.jets[0]
	s.time = 31.5  # quiet
	_move(s, jet + Vector2i.UP)
	_tick(s, 3)
	_expect(s.hp == 30, "a quiet jet does not hurt (%d)" % s.hp)
	s.time = 30.1  # the plume
	_move(s, jet + Vector2i.UP)
	_tick(s, 1)
	_expect(s.hp == 30 - _hp_lost(0.15), "a plume takes 15%% of max HP (%d)" % s.hp)
	await _end(s)

	# Heat shimmer: nothing for the first second, then 5% of max HP a second; leaving starts the second again.
	s = _begin("B2")
	_clear_actors(s)
	var shimmer := Vector2i(-1, -1)
	for tile in s.data.shimmer:
		if tile.y == 8 and tile.x < s.data.arena_col() and shimmer.x < 0:
			shimmer = tile
	_move(s, shimmer)
	_seconds(s, 0.9)
	_expect(s.hp == 30, "the heat does nothing in the first second (%d)" % s.hp)
	_seconds(s, 2.1)
	_expect(s.hp >= 27 and s.hp <= 28, "then it takes 5%% of max HP a second (%d after 3 s)" % s.hp)
	_move(s, s.data.start)
	_seconds(s, 0.3)
	var cooled: int = s.hp
	_move(s, shimmer)
	_seconds(s, 0.8)
	_expect(s.hp == cooled, "leaving the heat starts its second again (%d, then %d)" % [cooled, s.hp])
	_expect(not s.shimmer_active(Vector2i(s.data.arena_col() + 2, 8)), "the arena's shimmer is off while GrillForce is cool")
	s.arena_hot = true
	_expect(s.shimmer_active(Vector2i(s.data.arena_col() + 2, 8)), "and on when it is hot")
	await _end(s)
	_parts_done["rules_hazards"] = true


func _jet_at(stage: Node, index: int, t: float) -> int:
	var saved: float = stage.time
	stage.time = t
	var state: int = stage.jet_state(index)
	stage.time = saved
	return state


func _rules_enemies() -> void:
	var s := _begin("B1")
	_clear_actors(s)
	var floor_tile := Vector2i(11, 8)  # flat floor, clear of the pit at x14 and the spikes at x22
	# A stomp kills a troll or bot in one hit and bounces: 240 px/s, or the jump's 320 with the button held.
	for type in ["pedant", "whiner", "scalper"]:
		var foe := _spawn(s, type, floor_tile, "t_" + type)
		_tick(s, 1)
		_move(s, NEAR)
		_drop_on(s, foe.hit_rect())
		_tick(s, 1)
		_expect(foe.dead and s.is_killed("t_" + type), "%s: a stomp kills it" % type)
		_expect(_near(s.player.body.vel.y, -_game.const_float("ST_STOMP_BOUNCE"), 0.01), "%s: the stomp bounces %.0f px/s (%.1f)" % [type, _game.const_float("ST_STOMP_BOUNCE"), s.player.body.vel.y])
		_expect(s.hits == 0 and s.hp == 30, "%s: a stomp costs nothing" % type)
		_clear_actors(s)
	s.player.input_source = func() -> Dictionary: return {"dir": 0, "pressed": false, "held": true}
	var held := _spawn(s, "whiner", floor_tile, "t_held")
	_move(s, NEAR)
	_drop_on(s, held.hit_rect())
	_tick(s, 1)
	_expect(_near(s.player.body.vel.y, -_game.const_float("ST_JUMP_VEL"), 0.01), "a stomp with the jump held bounces like a jump (%.1f)" % s.player.body.vel.y)
	s.player.input_source = Callable()
	_clear_actors(s)
	# A spam pack is SE_SPAM_PACK bots, each with one hit.
	var before: int = s.actors().size()
	var bot := _spawn(s, "spam", Vector2i(12, 5), "t_spam")
	_expect(s.actors().size() - before == _game.const_int("SE_SPAM_PACK"), "a Spambotten flies in a pack of %d (%d)" % [_game.const_int("SE_SPAM_PACK"), s.actors().size() - before])
	_move(s, NEAR)
	_tick(s, 1)
	_drop_on(s, bot.hit_rect())
	_tick(s, 1)
	_expect(bot.dead, "a spam bot dies to one stomp")
	_clear_actors(s)
	# From the side an enemy hurts by 20%.
	var whiner := _spawn(s, "whiner", floor_tile, "t_side")
	_move(s, NEAR)
	s.player.body.pos.x = whiner.position.x - 10.0
	_tick(s, 1)
	_expect(s.hp == 30 - _hp_lost(0.2) and s.hits == 1 and not whiner.dead, "a troll that is touched from the side takes 20%% of max HP (%d)" % s.hp)
	await _end(s)

	# Betestrollet: harmless in its mound, shakes for 0.4 s, then lunges and hurts; a stomp ends it only once it is out.
	s = _begin("B1")
	_clear_actors(s)
	var bait := _spawn(s, "bait", floor_tile, "t_bait")
	_move(s, FAR)
	_tick(s, 1)
	_expect(int(bait._state) == 0 and s.hp == 30, "a Betestrollet far away stays in its mound")
	_drop_on(s, bait.hit_rect())
	_tick(s, 2)
	_expect(not bait.dead and s.hp == 30, "a mound can neither be stomped nor hurt you")
	_move(s, NEAR)
	var tell: float = _wait_for(s, func() -> bool: return int(bait._state) == 1, 1.0)
	_expect(tell >= 0.0, "it pops up within %d tiles (tell after %.2f s)" % [_game.const_int("SE_BAIT_TRIGGER_TILES"), tell])
	var tell_time := 0.0
	_move(s, NEAR)
	while int(bait._state) == 1 and tell_time < 1.0:
		_tick(s, 1)
		tell_time += DT
		_move(s, NEAR)
	_expect(_near(tell_time, _game.const_float("SE_BAIT_TELL_SEC"), 0.05) and s.hp == 30, "it shakes for %.1f s and does not hurt meanwhile (%.2f s, hp %d)" % [_game.const_float("SE_BAIT_TELL_SEC"), tell_time, s.hp])
	_expect(int(bait._state) == 2, "then it lunges")
	var lunged := _wait_for(s, func() -> bool: return s.hits > 0, 2.0)
	_expect(lunged >= 0.0 and s.hp == 30 - _hp_lost(0.2), "the lunge hurts by 20%% of max HP (%d)" % s.hp)
	await _end(s)
	s = _begin("B1")
	_clear_actors(s)
	bait = _spawn(s, "bait", floor_tile, "t_bait2")
	_move(s, NEAR)
	_wait_for(s, func() -> bool: return int(bait._state) == 2, 2.0)
	_drop_on(s, bait.hit_rect())
	_tick(s, 1)
	_expect(bait.dead and s.hp == 30, "a Betestrollet that is out dies to a stomp")
	await _end(s)

	# Besserwissern: tells for 0.5 s, then throws a ruler that flies 100 px/s and hurts by 20%.
	s = _begin("B1")
	_clear_actors(s)
	var pedant := _spawn(s, "pedant", Vector2i(13, 8), "t_ped")
	_move(s, Vector2i(6, 8))
	var told := _wait_for(s, func() -> bool: return int(pedant._state) == 1, 3.0)
	_expect(told >= 0.0, "a Besserwissern tells before it throws (after %.2f s)" % told)
	var rulers_at := _wait_for(s, func() -> bool: return _count(s, "ruler") > 0, 1.0)
	_expect(_near(rulers_at, _game.const_float("SE_PEDANT_TELL_SEC"), 0.05), "the ruler flies %.1f s after the tell (%.2f s)" % [_game.const_float("SE_PEDANT_TELL_SEC"), rulers_at])
	var ruler: Node = _first(s, "ruler")
	if ruler != null:
		var x0: float = ruler.position.x
		_tick(s, 6)
		_expect(_near(absf(ruler.position.x - x0) / (6.0 * DT), _game.const_float("SE_PEDANT_SHOT_SPEED"), 1.0), "the ruler flies %.0f px/s" % _game.const_float("SE_PEDANT_SHOT_SPEED"))
	_wait_for(s, func() -> bool: return s.hits > 0, 2.0)
	_expect(s.hp == 30 - _hp_lost(0.2), "a ruler takes 20%% of max HP (%d)" % s.hp)
	await _end(s)
	_parts_done["rules_enemies"] = true


## How many live actors of one kind (told by what they have) the stage holds.
func _count(stage: Node, kind: String) -> int:
	var n := 0
	for actor in stage.actors():
		n += 1 if is_instance_valid(actor) and not actor.dead and _kind(actor) == kind else 0
	return n


func _first(stage: Node, kind: String) -> Node:
	for actor in stage.actors():
		if is_instance_valid(actor) and not actor.dead and _kind(actor) == kind:
			return actor
	return null


func _kind(actor: Object) -> String:
	if "hits_total" in actor:
		return "boss"
	if "floor_y" in actor:
		return "disk"
	if actor.has_method("light"):
		return "lane"
	if "index" in actor and "platform" in actor:
		return "cap"
	if "gold" in actor:
		return "coin"
	if "left_x" in actor:
		return "wall"
	if "velocity" in actor:
		return "ruler"
	return "enemy"


func _rules_coins() -> void:
	var s := _begin("B2")
	_clear_actors(s)
	var coins: Array[Vector2i] = s.data.coins
	for i in 4:
		_move(s, coins[i])
		_tick(s, 1)
		_expect(not s.coin_visible(coins[i]), "coin %d is gone once taken" % i)
	_expect(s.coin_count() == 4, "four coins taken (%d)" % s.coin_count())
	_move(s, coins[0])
	_tick(s, 3)
	_expect(s.coin_count() == 4, "a coin is taken once")
	# A checkpoint banks them and heals.
	s.hp = 9
	var cp: Vector2i = s.data.checkpoints[0]
	_move(s, cp)
	_tick(s, 1)
	_expect(s.checkpoint_active(cp) and s.hp == 30, "a checkpoint heals fully (%d)" % s.hp)
	_expect(not s.checkpoint_active(s.data.checkpoints[1]), "the next one is not reached")
	s.hp = 5
	_move(s, Vector2i(s.data.checkpoints[1].x, 1))
	_tick(s, 1)
	_expect(s.checkpoint_active(s.data.checkpoints[1]) and s.hp == 30, "a flag counts when the mascot jumps over it too (hp %d)" % s.hp)
	await _end(s)

	# Gnällspiken takes SE_WHINER_COIN_LOSS coins that no checkpoint has banked, no more.
	s = _begin("B2")
	_clear_actors(s)
	coins = s.data.coins
	for i in 4:
		_move(s, coins[i])
		_tick(s, 1)
	_move(s, s.data.checkpoints[0])
	_tick(s, 1)
	for i in range(4, 8):
		_move(s, coins[i])
		_tick(s, 1)
	_expect(s.coin_count() == 8, "eight coins, four of them banked (%d)" % s.coin_count())
	var losses: Array[int] = []
	for round in 3:
		var whiner := _spawn(s, "whiner", Vector2i(11, 8), "t_w%d" % round)
		_move(s, NEAR)
		s.player.body.pos.x = whiner.position.x - 10.0
		_tick(s, 1)
		losses.append(s.coin_count())
		whiner.die(false)
		_seconds(s, _game.const_float("ST_INVULN_SEC") + 0.1)
	_expect(losses == [5, 4, 4], "Gnällspiken takes 3, then the 1 left unbanked, then none (%s)" % str(losses))
	_seconds(s, 2.0)
	_expect(s.coin_visible(coins[7]) and s.coin_visible(coins[6]), "dropped coins lie where they were, to be taken again")
	_move(s, coins[7])
	_tick(s, 1)
	_expect(s.coin_count() == 5, "and are taken again (%d)" % s.coin_count())
	await _end(s)

	# Skalpbotten takes SE_SCALPER_COIN_STEAL coins; a stomp gets them back, a getaway leaves them lying.
	for stomped in [true, false]:
		s = _begin("B2")
		_clear_actors(s)
		coins = s.data.coins
		for i in 8:
			_move(s, coins[i])
			_tick(s, 1)
		var thief := _spawn(s, "scalper", Vector2i(11, 8), "t_s")
		_move(s, NEAR)
		s.player.body.pos.x = thief.position.x - 10.0
		_tick(s, 1)
		var steal: int = _game.const_int("SE_SCALPER_COIN_STEAL")
		_expect(s.coin_count() == 8 - steal and s.hp == 30 - _hp_lost(0.2), "Skalpbotten takes %d coins and 20%% HP (coins %d, hp %d)" % [steal, s.coin_count(), s.hp])
		_expect(int(thief._state) == 4, "and runs off with them")
		if stomped:
			_move(s, NEAR)
			_seconds(s, _game.const_float("ST_INVULN_SEC"))
			_drop_on(s, thief.hit_rect())
			_tick(s, 1)
			_expect(thief.dead and s.coin_count() == 8, "a stomp gets the coins back (%d)" % s.coin_count())
		else:
			_move(s, Vector2i(2, 8))
			_seconds(s, _game.const_float("SE_SCALPER_FLEE_SEC") + 0.2)
			_expect(s.coin_count() == 8 - steal, "a thief that gets away keeps them off your count (%d)" % s.coin_count())
			_seconds(s, 2.0)
			_expect(s.coin_visible(coins[7]) and s.coin_visible(coins[6]), "but they lie on the floor again where they were")
		await _end(s)
	_parts_done["rules_coins"] = true


func _rules_lives() -> void:
	var s := _begin("B2", {"hp": 17})
	var coins: Array[Vector2i] = s.data.coins
	var killed_before := _first_enemy(s, "e0")
	var killed_after := _first_enemy(s, "e1")
	_expect(killed_before != null and killed_after != null, "B2 has its first two enemies (e0, e1)")
	for i in 4:
		_move(s, coins[i])
		_tick(s, 1)
	_move(s, Vector2i(10, 8))
	_drop_on(s, killed_before.hit_rect())
	_tick(s, 1)
	_expect(s.is_killed("e0"), "e0 is stomped")
	var cp: Vector2i = s.data.checkpoints[0]
	_move(s, cp)
	_tick(s, 1)
	for i in range(4, 7):
		_move(s, coins[i])
		_tick(s, 1)
	_move(s, Vector2i(17, 8))
	_drop_on(s, killed_after.hit_rect())
	_tick(s, 1)
	_expect(s.is_killed("e1") and s.coin_count() == 7, "e1 is stomped and seven coins are in the bag")
	s.hp = 11
	_fall(s)
	_expect(s.phase == PH_DYING and s.lives == 2, "a pit costs a life (phase %d, lives %d)" % [s.phase, s.lives])
	var bark: String = s.hud._bark.text
	_expect(bark.contains(Loc.text("boss_life_lost", {"n": 2})) and bark.contains(Loc.text("boss_coins_dropped")), "the lives left and the dropped coins are told (%s)" % bark.replace("\n", " / "))
	_expect(s.hud._bark_left >= _game.read_sec(bark) - 0.05, "and the line stays up as long as it takes to read it (%.2f s for %d characters)" % [s.hud._bark_left, bark.length()])
	_tick(s, 30)
	_expect(s.phase == PH_DYING, "the mascot waits ST_DEATH_SEC before the respawn")
	var waited := _wait_for(s, func() -> bool: return s.phase == PH_PLAY, 2.0)
	_expect(_near(waited + 0.5, _game.const_float("ST_DEATH_SEC"), 0.05), "the respawn comes after ST_DEATH_SEC (%.2f s)" % (waited + 0.5))
	_tick(s, 1)
	_expect(s.phase == PH_PLAY and s.hp == 30, "then it is back with full HP (phase %d, hp %d)" % [s.phase, s.hp])
	_expect(_near(s.player.body.pos.x, cp.x * TILE + 8.0, 0.01) and _near(s.player.body.pos.y, (cp.y + 1) * TILE, 0.01), "at the last checkpoint (%s)" % s.player.body.pos)
	_expect(_near(s.player.invuln, _game.const_float("ST_SPAWN_INVULN_SEC"), 0.05), "with ST_SPAWN_INVULN_SEC of invulnerability (%.2f s)" % s.player.invuln)
	_expect(s.coin_count() == 4, "the coins no checkpoint banked are gone (%d)" % s.coin_count())
	_expect(s.coin_visible(coins[6]), "and lie in the stage again")
	_expect(s.is_killed("e0") and not s.is_killed("e1"), "the enemy killed before the checkpoint stays dead, the one after comes back")
	# Out of lives is a fail that pays and costs nothing, and carries the forum HP back.
	s.finished.connect(func(result: Dictionary) -> void: _results.append(result))
	_move(s, coins[5])
	_tick(s, 1)
	_expect(s.coin_count() == 5, "a coin taken after the respawn")
	for i in 2:
		_fall(s)
		_seconds(s, _game.const_float("ST_DEATH_SEC") + 0.05)
	_expect(s.phase == PH_ENDING and s.lives == 0, "no lives left: the fail card (phase %d, lives %d)" % [s.phase, s.lives])
	_expect(s.hud._card.visible, "the fail card is up")
	var done := await _tap_until(func() -> bool: return s.phase == PH_DONE, 4.0)
	_expect(done and _results.size() == 1, "a button closes the card and ends the stage")
	if not _results.is_empty():
		var result: Dictionary = _results.back()
		_expect(result.outcome == "fail" and result.likes_delta == 0 and result.points_delta == 0, "a fail pays and costs nothing (%s)" % str(result))
		_expect(result.hp == 17, "and gives back the HP the mascot came with (%d)" % result.hp)
	await _end(s)
	# The fourth life of a Legend.
	s = _begin("B1", {"rank": _profile.RANK_LEGEND})
	for i in 3:
		_fall(s)
		_seconds(s, _game.const_float("ST_DEATH_SEC") + 0.05)
	_expect(s.phase == PH_PLAY and s.lives == 1, "a Legend survives three pits (lives %d)" % s.lives)
	await _end(s)
	_parts_done["rules_lives"] = true


func _first_enemy(stage: Node, key: String) -> Node:
	for actor in stage.actors():
		if is_instance_valid(actor) and actor.key == key:
			return actor
	return null


## Presses the jump button as an input event (the dialogue boxes listen for events) every few frames until `cond` holds or
## `sec` game seconds pass; true if it held.
func _tap_until(cond: Callable, sec: float) -> bool:
	var until := _clock.seconds + sec
	var n := 0
	while _clock.seconds < until:
		if cond.call():
			return true
		if n % 8 == 0:
			await _press(&"btn_a")
		else:
			await process_frame
		n += 1
	return cond.call()


func _press(action: StringName) -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame


func _rules_rewards() -> void:
	# The first clear pays the coins, the clear bonus and the time bonus, scaled by the tier of the hits taken. The expected
	# numbers are worked out by hand from the GDD table (15, 20, 25, 35 Likes) and the multipliers 1.5, 1.25, 1.0, 0.7.
	var cases := [
		{"id": "B1", "hits": 0, "coins": 10, "time": 55.0, "tier": "toppklass", "likes": 33, "points": 320},  # 10 + 22.5 -> 23; 270 + 10 + 20 s x 2
		{"id": "B2", "hits": 1, "coins": 0, "time": 85.0, "tier": "utmarkt", "likes": 25, "points": 225},  # 20 x 1.25; 225 + par reached
		{"id": "B3", "hits": 3, "coins": 5, "time": 60.0, "tier": "bra", "likes": 30, "points": 255},  # 5 + 25; 180 + 5 + 35 s x 2
		{"id": "B2", "hits": 4, "coins": 28, "time": 20.0, "tier": "missar", "likes": 42, "points": 254},  # 28 + 14; 126 + 28 + the 100 cap
		{"id": "B4", "hits": 2, "coins": 0, "time": 400.0, "tier": "bra", "likes": 35, "points": 180},  # far over par: no time bonus, never a negative one
	]
	for case in cases:
		var s := _begin(case.id, {"flags": {}})
		for i in int(case.coins):
			_move(s, s.data.coins[i])
			_tick(s, 1)
		s.hits = case.hits
		s.run_time = case.time
		var plan: Dictionary = s.rewards()
		var label := "%s with %d hits, %d coins, %.0f s" % [case.id, case.hits, case.coins, case.time]
		_expect(plan.tier == case.tier and plan.coins == case.coins, "%s: tier %s (%s)" % [label, case.tier, plan.tier])
		_expect(plan.likes == case.likes, "%s pays %d Likes (%d)" % [label, case.likes, plan.likes])
		_expect(plan.points == case.points, "%s pays %d Points (%d)" % [label, case.points, plan.points])
		await _end(s)
		var replay := _begin(case.id, {"flags": {"boss_" + case.id.trim_prefix("B"): true}})
		for i in int(case.coins):
			_move(replay, replay.data.coins[i])
			_tick(replay, 1)
		replay.hits = case.hits
		replay.run_time = case.time
		var again: Dictionary = replay.rewards()
		_expect(again.likes == 0 and again.points == 0 and not again.first, "%s again pays nothing" % label)
		await _end(replay)
	var s := _begin("B1")
	var tiers: Array[String] = []
	for hits in 6:
		tiers.append(s.grade_for(hits))
	_expect(tiers == ["toppklass", "utmarkt", "bra", "bra", "missar", "missar"], "the grade by hits taken: 0, 1, up to 3, then more (%s)" % str(tiers))
	var par: float = _game.const_float("ST1_PAR_SEC")
	var bonus: Array[int] = []
	for run in [par, par - 0.5, par - 1.5, par - 30.0, 0.0]:
		s.run_time = run
		bonus.append(s.rewards().bonus)
	_expect(bonus == [0, 0, 2, 60, 100], "the time bonus is 2 points a whole second under par, up to the cap of 100 (%s)" % str(bonus))
	# The result a clear hands the EncounterManager.
	s.hits = 0
	s.run_time = 70.0
	s._clear()
	var result: Dictionary = s._result
	_expect(result.outcome == "clear" and result.tier == "toppklass" and result.likes_delta == 23 and result.points_delta == 270 + 10, "a clear reports its outcome, tier and what it paid (%s)" % str(result))
	_expect(s.hud._card.visible and s.phase == PH_ENDING, "and shows the clear card")
	for hits in [0, 1, 2, 4]:  # every grade's card: its 32 px badge, and no line wider than the card (the longest flavour line once ran over its rim)
		s.hits = hits
		s.hud.show_clear(s.rewards())
		await process_frame  # the card before it frees its labels at the end of the frame
		var snap := _snapshot(s)
		_expect(snap.badge != null and snap.widest <= snap.card_size.x, "%s: the clear card has its badge and its lines fit (%d px in %d)" % [s.grade_for(hits), int(snap.widest), int(snap.card_size.x)])
	await _end(s)
	_parts_done["rules_rewards"] = true


# ---- the rest: filled in below ----

# ---- part 4: the four fights ----

## A stage on its arena checkpoint, with the boss's first line read and the fight begun. Invincible by default, so that
## hazards do not end a test that times a pattern; a test of damage switches it off (`_vulnerable`).
func _arena(id: String, invincible := true) -> Node:
	var stage := _begin(id, {"debug_start": "arena", "flags": {"invincible": invincible}})
	_tick(stage, 2)  # the checkpoint arms the arena
	_move(stage, Vector2i(stage.data.arena_col() + 3, stage.data.checkpoints.back().y))
	_tick(stage, 2)  # the arena starts the intro
	await _tap_until(func() -> bool: return stage.boss != null and stage.boss.started, 12.0)
	return stage


func _vulnerable(stage: Node, on: bool) -> void:
	stage.ctx["flags"]["invincible"] = not on


## Live actors of one kind.
func _all(stage: Node, kind: String) -> Array[Node]:
	var found: Array[Node] = []
	for actor in stage.actors():
		if is_instance_valid(actor) and not actor.dead and _kind(actor) == kind:
			found.append(actor)
	return found


## [state, seconds] each time a boss's state changes over `limit` seconds, ticking the stage; `watch` runs after every tick.
func _timeline(stage: Node, limit: float, watch := Callable()) -> Array:
	var seen: Array = []
	var last := ""
	for i in roundi(limit / DT):
		stage._physics_process(DT)
		var state: String = stage.boss.state_name()
		if state != last:
			seen.append([state, i * DT])
			last = state
		if watch.is_valid():
			watch.call(i * DT, state)
	return seen


## How long the `nth` stay in `state` lasted, from a timeline (-1.0 when it did not end).
func _stay(seen: Array, state: String, nth := 0) -> float:
	var n := 0
	for i in seen.size() - 1:
		if seen[i][0] == state:
			if n == nth:
				return float(seen[i + 1][1]) - float(seen[i][1])
			n += 1
	return -1.0


func _beside(stage: Node, boss: Node) -> void:
	var body: StageBody = stage.player.body
	body.place(Vector2(boss.position.x - boss.box.x * 0.5 - 3.0, boss.position.y))
	stage.player.position = body.pos


func _check_bosses() -> void:
	await _boss_common()
	await _boss_beige()
	await _boss_gpu()
	await _boss_psu()
	await _boss_troll()


## What the four bosses share: the hits to land, the arena, the stomp that only bounces, the contact damage.
func _boss_common() -> void:
	var hits := {"B1": _game.const_int("BOSS_BEIGE_HITS"), "B2": _game.const_int("BOSS_GPU_HITS"), "B3": _game.const_int("BOSS_PSU_CAPS") + _game.const_int("BOSS_PSU_CORE_HITS"), "B4": _game.const_int("BOSS_TROLL_HITS")}
	_expect(hits == {"B1": 3, "B2": 3, "B3": 4, "B4": 3}, "the hits to land: 3, 3, 3 + 1, 3 (%s)" % str(hits))
	for id in STAGES:
		var s: Node = await _arena(id)
		var boss: Node = s.boss
		_expect(boss.started and boss.hits_total == hits[id], "%s: %d hits to land (%d)" % [id, hits[id], boss.hits_total])
		_expect(s.arena_active and s.world.wall_col == s.data.arena_col() - 1, "%s: the arena wall is shut behind the mascot" % id)
		_seconds(s, 1.0)
		_expect(s.camera_rect().position.x >= s.data.arena_col() * TILE - 0.5, "%s: the camera has settled on the arena (%.0f)" % [id, s.camera_rect().position.x])
		s.player.input_source = func() -> Dictionary: return {"dir": -1, "pressed": false, "held": false}
		_seconds(s, 3.0)
		s.player.input_source = Callable()
		_expect(s.player.body.pos.x >= s.data.arena_col() * TILE + s.player.body.width * 0.5 - 0.01, "%s: the mascot cannot leave the arena (x %.0f)" % [id, s.player.body.pos.x])
		_move(s, Vector2i(s.data.arena_col() + 3, s.data.checkpoints.back().y))
		_drop_on(s, boss.weak_rect())
		_tick(s, 1)
		_expect(boss.hits_taken == 0 and s.player.body.vel.y < 0.0, "%s: a stomp while it is not exposed only bounces (hits %d)" % [id, boss.hits_taken])
		_vulnerable(s, true)
		_seconds(s, 0.3)  # a stomp gives a moment in which the boss does not hurt (the mascot is still rising)
		s.player.invuln = 0.0
		_beside(s, boss)
		_tick(s, 1)
		_expect(s.hp == 30 - _hp_lost(0.3) and s.hits == 1, "%s: touching the boss takes 30%% of max HP (%d)" % [id, s.hp])
		await _end(s)
	_parts_done["boss_common"] = true


## Beigetornet: telegraph 2 s, a ram at 140 px/s, dazed for 3 s, 1.5 s to recover; floppy disks every 2 s, three at most.
func _boss_beige() -> void:
	var s: Node = await _arena("B1")
	var boss: Node = s.boss
	_move(s, Vector2i(s.data.cols - 2, 8))
	var tally := {"wrong": 0, "disks": 0, "max_disks": 0, "first_disk": -1.0, "ram": 0.0, "x": boss.position.x}
	var watch := func(t: float, state: String) -> void:
		if boss.vulnerable() != (state == "DAZED"):
			tally.wrong += 1
		var disks := _count(s, "disk")
		tally.max_disks = maxi(int(tally.max_disks), disks)
		if disks > 0 and float(tally.first_disk) < 0.0:
			tally.first_disk = t
		if state == "RAM" and float(tally.ram) == 0.0:
			tally.ram = (float(tally.x) - boss.position.x) / DT
		tally.x = boss.position.x
	var seen := _timeline(s, 25.0, watch)
	_expect(_near(_stay(seen, "WAIT"), _game.const_float("BOSS_START_PAUSE_SEC"), 0.05), "the first attack waits BOSS_START_PAUSE_SEC (%.2f s)" % _stay(seen, "WAIT"))
	_expect(_near(_stay(seen, "WINDUP"), _game.const_float("BOSS_BEIGE_TELEGRAPH_SEC"), 0.05), "it telegraphs for 2 s (%.2f s)" % _stay(seen, "WINDUP"))
	_expect(_near(float(tally.ram), _game.const_float("BOSS_BEIGE_CHARGE_SPEED"), 1.0), "the ram is 140 px/s (%.1f)" % float(tally.ram))
	_expect(_near(_stay(seen, "DAZED"), _game.const_float("BOSS_BEIGE_DAZE_SEC"), 0.05), "it is dazed for 3 s (%.2f s)" % _stay(seen, "DAZED"))
	_expect(_near(_stay(seen, "RECOVER"), _game.const_float("BOSS_BEIGE_RECOVER_SEC"), 0.05), "and recovers for 1.5 s (%.2f s)" % _stay(seen, "RECOVER"))
	_expect(int(tally.wrong) == 0, "it can be hit exactly while it is dazed (%d ticks wrong)" % int(tally.wrong))
	_expect(_near(float(tally.first_disk), _game.const_float("BOSS_BEIGE_DISK_SEC"), 0.1), "the first floppy disk falls after 2 s (%.2f s)" % float(tally.first_disk))
	_expect(int(tally.max_disks) == _game.const_int("BOSS_BEIGE_DISK_MAX"), "no more than %d disks at once, and that many do come (%d)" % [_game.const_int("BOSS_BEIGE_DISK_MAX"), int(tally.max_disks)])
	await _end(s)

	# Three stomps on the fan while it is dazed end it; the pattern is back at its start after a lost life.
	s = await _arena("B1")
	boss = s.boss
	_move(s, Vector2i(66, 8))
	_wait_for(s, func() -> bool: return boss.state_name() == "WINDUP", 5.0)
	_drop_on(s, boss.weak_rect())
	_tick(s, 1)
	_expect(boss.hits_taken == 0, "a stomp while it winds up does nothing")
	_wait_for(s, func() -> bool: return boss.state_name() == "DAZED", 6.0)
	_drop_on(s, boss.weak_rect())
	_tick(s, 1)
	_expect(boss.hits_taken == 1 and boss.state_name() == "RECOVER", "a stomp on the dazed fan is a hit (%d, %s)" % [boss.hits_taken, boss.state_name()])
	_expect(_near(s.player.body.vel.y, -_game.const_float("ST_STOMP_BOUNCE"), 0.01), "and bounces the mascot")
	_fall(s)
	_seconds(s, _game.const_float("ST_DEATH_SEC") + 0.1)
	_expect(s.phase == PH_PLAY and boss.hits_taken == 1 and boss.state_name() == "WAIT" and _count(s, "disk") == 0, "a lost life keeps the hit and starts the pattern over (%d, %s)" % [boss.hits_taken, boss.state_name()])
	for n in 2:
		_wait_for(s, func() -> bool: return boss.state_name() == "DAZED", 12.0)
		_drop_on(s, boss.weak_rect())
		_tick(s, 1)
	_expect(boss.finished and boss.hits_taken == 3 and s.phase == PH_DEFEAT, "the third hit ends it (hits %d, phase %d)" % [boss.hits_taken, s.phase])
	_expect(_count(s, "disk") == 0, "its floppy disks go with it")
	_seconds(s, _game.const_float("BOSS_DEFEAT_SEC") - 0.5)
	_expect(boss.visible and s.phase == PH_DEFEAT, "it blinks for BOSS_DEFEAT_SEC and the stage waits")
	_seconds(s, 0.6)
	_expect(not boss.visible and s.phase == PH_TALK, "then it is gone and it has its last line")
	_expect(not s.exit_open and _dialogue.active, "the exit stays shut while it speaks")
	var opened := await _tap_until(func() -> bool: return s.exit_open and s.phase == PH_PLAY, 12.0)
	_expect(opened and not boss.visible, "after its last line the exit opens and the boss is gone")
	await _end(s)
	_parts_done["boss_beige"] = true


## GrillForce: the heat climbs 0 to 100 in 6 s; past 50 the arena's steam and shimmer start; at 100 it throttles for 4 s
## and one stomp resets it; 3 s of cool-down before the heat climbs again.
func _boss_gpu() -> void:
	var s: Node = await _arena("B2")
	var boss: Node = s.boss
	_move(s, Vector2i(s.data.arena_col() + 2, 8))
	var vent: float = _game.const_float("BOSS_GPU_VENT_AT")
	var tally := {"rise": -1.0, "mid": -1.0, "hot_wrong": 0, "wrong": 0, "quiet_wrong": 0, "fired": false}
	var watch := func(t: float, state: String) -> void:
		if state == "RISE" and float(tally.rise) < 0.0:
			tally.rise = t
		if float(tally.rise) >= 0.0 and float(tally.mid) < 0.0 and t - float(tally.rise) >= 3.0:
			tally.mid = boss.heat
		var hot: bool = (state == "RISE" and boss.heat >= vent) or state == "THROTTLE"
		if s.arena_hot != hot:
			tally.hot_wrong += 1
		if boss.vulnerable() != (state == "THROTTLE"):
			tally.wrong += 1
		for j in s.data.jets.size():
			if s.data.jets[j].x >= s.data.arena_col():
				if not s.arena_hot and s.jet_state(j) != 0:
					tally.quiet_wrong += 1
				if s.arena_hot and s.jet_state(j) == 2:
					tally.fired = true
	var seen := _timeline(s, 24.0, watch)
	_expect(_near(_stay(seen, "RISE"), _game.const_float("BOSS_GPU_HEAT_RISE_SEC"), 0.05), "the heat climbs for 6 s (%.2f s)" % _stay(seen, "RISE"))
	_expect(_near(float(tally.mid), 50.0, 2.0), "and is at 50 half way (%.1f)" % float(tally.mid))
	_expect(_near(_stay(seen, "THROTTLE"), _game.const_float("BOSS_GPU_THROTTLE_SEC"), 0.05), "it throttles for 4 s (%.2f s)" % _stay(seen, "THROTTLE"))
	_expect(_near(_stay(seen, "RESET"), _game.const_float("BOSS_GPU_RESET_SEC"), 0.05), "then cools for BOSS_GPU_RESET_SEC (%.2f s)" % _stay(seen, "RESET"))
	_expect(int(tally.hot_wrong) == 0 and int(tally.quiet_wrong) == 0 and bool(tally.fired), "the arena is hot from heat 50 until the throttle ends, and only then do its jets fire (%d wrong, %d jets wrong)" % [int(tally.hot_wrong), int(tally.quiet_wrong)])
	_expect(int(tally.wrong) == 0, "it can be hit exactly while it throttles (%d ticks wrong)" % int(tally.wrong))
	await _end(s)

	s = await _arena("B2")
	boss = s.boss
	_move(s, Vector2i(s.data.arena_col() + 2, 8))
	_wait_for(s, func() -> bool: return boss.state_name() == "RISE", 3.0)
	_drop_on(s, boss.weak_rect())
	_tick(s, 1)
	_expect(boss.hits_taken == 0, "a stomp while the heat climbs does nothing")
	_wait_for(s, func() -> bool: return boss.state_name() == "THROTTLE", 8.0)
	_drop_on(s, boss.weak_rect())
	_tick(s, 1)
	_expect(boss.hits_taken == 1 and boss.heat == 0.0 and boss.state_name() == "RESET" and not s.arena_hot, "one stomp on the throttled card is a hit and resets the heat (%d, heat %.0f, %s)" % [boss.hits_taken, boss.heat, boss.state_name()])
	for n in 2:
		_wait_for(s, func() -> bool: return boss.state_name() == "THROTTLE", 12.0)
		_drop_on(s, boss.weak_rect())
		_tick(s, 1)
	_expect(boss.finished and not s.arena_hot, "three hits end it and cool the arena (hits %d)" % boss.hits_taken)
	await _end(s)
	_parts_done["boss_gpu"] = true


## Glödvolt: floor lanes spark 0.8 s and burn 1.2 s, in rounds of two with 1.5 s between; three capacitors on the arena's
## moving platforms, then the core.
func _boss_psu() -> void:
	var s: Node = await _arena("B3")
	var boss: Node = s.boss
	var lanes: Array[Node] = _all(s, "lane")
	var caps: Array[Node] = _all(s, "cap")
	_expect(caps.size() == _game.const_int("BOSS_PSU_CAPS"), "%d capacitors (%d)" % [_game.const_int("BOSS_PSU_CAPS"), caps.size()])
	_expect(lanes.size() == (s.data.cols - s.data.arena_col() - 4) / int(_game.const_float("BOSS_PSU_LANE_TILES")), "the floor is %d lanes of %d tiles (%d)" % [(s.data.cols - s.data.arena_col() - 4) / int(_game.const_float("BOSS_PSU_LANE_TILES")), _game.const_int("BOSS_PSU_LANE_TILES"), lanes.size()])
	_move(s, Vector2i(s.data.cols - 2, 8))
	var rounds: Array = []  # per round: [warn start, burn start, quiet again, lanes that sparked together]
	var tally := {"warn": -1.0, "burn": -1.0}
	var watch := func(t: float, _state: String) -> void:
		var warn := 0
		var burn := 0
		for lane in lanes:
			warn += 1 if int(lane._state) == 1 else 0
			burn += 1 if int(lane._state) == 2 else 0
		if warn > 0 and float(tally.warn) < 0.0:
			tally.warn = t
			tally.together = warn
		if burn > 0 and float(tally.burn) < 0.0:
			tally.burn = t
		if warn == 0 and burn == 0 and float(tally.burn) >= 0.0:
			rounds.append([float(tally.warn), float(tally.burn), t, int(tally.together)])
			tally.warn = -1.0
			tally.burn = -1.0
	_timeline(s, 9.0, watch)
	_expect(rounds.size() >= 2, "the lanes go round after round (%d rounds in 9 s)" % rounds.size())
	if rounds.size() >= 2:
		_expect(_near(rounds[0][0], _game.const_float("BOSS_START_PAUSE_SEC"), 0.05), "the first round starts after BOSS_START_PAUSE_SEC (%.2f s)" % rounds[0][0])
		_expect(int(rounds[0][3]) == _game.const_int("BOSS_PSU_LANES_LIT"), "%d lanes spark together (%d)" % [_game.const_int("BOSS_PSU_LANES_LIT"), int(rounds[0][3])])
		_expect(_near(rounds[0][1] - rounds[0][0], _game.const_float("BOSS_PSU_LANE_WARN_SEC"), 0.05), "a lane sparks for 0.8 s before it burns (%.2f s)" % (rounds[0][1] - rounds[0][0]))
		_expect(_near(rounds[0][2] - rounds[0][1], _game.const_float("BOSS_PSU_LANE_ON_SEC"), 0.05), "and burns for 1.2 s (%.2f s)" % (rounds[0][2] - rounds[0][1]))
		_expect(_near(rounds[1][0] - rounds[0][2], _game.const_float("BOSS_PSU_LANE_GAP_SEC"), 0.05), "the next round comes BOSS_PSU_LANE_GAP_SEC after the last lane went quiet (%.2f s)" % (rounds[1][0] - rounds[0][2]))
	await _end(s)

	# A lane hurts only while it burns.
	s = await _arena("B3", false)
	lanes = _all(s, "lane")
	var spark := func() -> bool:
		for lane in lanes:
			if int(lane._state) == 1:
				return true
		return false
	_wait_for(s, spark, 4.0)
	var lane: Node = null
	for candidate in lanes:
		if int(candidate._state) == 1:
			lane = candidate
	_expect(lane != null, "a lane sparks")
	if lane != null:
		var body: StageBody = s.player.body
		for i in 40:  # 0.67 s of the 0.8 s warning
			body.place(lane.position)
			s.player.position = body.pos
			_tick(s, 1)
		_expect(s.hp == 30, "a sparking lane does not hurt (%d)" % s.hp)
		for i in 30:
			body.place(lane.position)
			s.player.position = body.pos
			_tick(s, 1)
		_expect(s.hp == 30 - _hp_lost(0.25) and s.hits == 1, "a burning lane takes 25%% of max HP (%d)" % s.hp)
	await _end(s)

	# The capacitors ride their platforms; the body is hit only once they are gone; a lost life keeps what was popped.
	s = await _arena("B3")
	boss = s.boss
	caps = _all(s, "cap")
	_seconds(s, 2.0)
	var rides := true
	for cap in caps:
		var top: Rect2 = cap.platform.rect
		rides = rides and _near(cap.position.x, top.get_center().x, 1.0) and _near(cap.position.y, top.position.y, 1.0)
	_expect(rides and caps.size() == 3, "a capacitor rides its platform")
	_move(s, Vector2i(s.data.arena_col() + 3, 8))
	_drop_on(s, boss.weak_rect())
	_tick(s, 1)
	_expect(boss.hits_taken == 0 and not boss.vulnerable(), "the body is not hit while capacitors are left")
	var target: Rect2 = boss.stomp_rect()
	_drop_on(s, target)
	_tick(s, 1)
	_expect(boss.hits_taken == 1 and _count(s, "cap") == 2, "a stomp pops a capacitor and is a hit (%d)" % boss.hits_taken)
	_fall(s)
	_seconds(s, _game.const_float("ST_DEATH_SEC") + 0.1)
	_expect(s.phase == PH_PLAY and boss.hits_taken == 1 and _count(s, "cap") == 2 and _count(s, "lane") == lanes.size(), "a lost life keeps the popped capacitor and sets the lanes anew (hits %d, caps %d, lanes %d)" % [boss.hits_taken, _count(s, "cap"), _count(s, "lane")])
	for i in 2:
		_drop_on(s, boss.stomp_rect())
		_tick(s, 1)
	_expect(boss.hits_taken == 3 and boss.vulnerable() and boss.state_name() == "CORE", "with the third popped the core is exposed (%d, %s)" % [boss.hits_taken, boss.state_name()])
	_seconds(s, _game.const_float("BOSS_HIT_FLASH_SEC") + 0.1)
	_drop_on(s, boss.weak_rect())
	_tick(s, 1)
	_expect(boss.finished and boss.hits_taken == 4, "the fourth stomp finishes it (%d)" % boss.hits_taken)
	await _end(s)
	_parts_done["boss_psu"] = true


## Stortrollet: a coin every 1.6 s, 40% red; three gold caught charge a stomp; a spam wall every 8 s.
func _boss_troll() -> void:
	var s: Node = await _arena("B4")
	var boss: Node = s.boss
	_move(s, Vector2i(s.data.arena_col() + 2, 8))
	var coins := {}
	var walls := {}
	var tally := {"x0": 0.0, "wall": null}
	var watch := func(t: float, _state: String) -> void:
		for coin in _all(s, "coin"):
			if not coins.has(coin.get_instance_id()):
				coins[coin.get_instance_id()] = t
		for wall in _all(s, "wall"):
			if not walls.has(wall.get_instance_id()):
				walls[wall.get_instance_id()] = t
				tally.x0 = wall.position.x
				tally.wall = wall
	_timeline(s, 17.5, watch)
	var throws: Array = coins.values()
	_expect(throws.size() >= 8, "Stortrollet keeps throwing (%d coins in 17.5 s)" % throws.size())
	if throws.size() >= 3:
		_expect(_near(throws[0], _game.const_float("BOSS_START_PAUSE_SEC"), 0.05), "the first coin comes after BOSS_START_PAUSE_SEC (%.2f s)" % throws[0])
		_expect(_near(throws[2] - throws[1], _game.const_float("BOSS_TROLL_THROW_SEC"), 0.05), "a coin every 1.6 s (%.2f s apart)" % (throws[2] - throws[1]))
	var spawned: Array = walls.values()
	_expect(spawned.size() == 2 and _near(spawned[0], _game.const_float("BOSS_TROLL_WALL_SEC"), 0.1) and _near(spawned[1], 2.0 * _game.const_float("BOSS_TROLL_WALL_SEC"), 0.1), "a spam wall every 8 s (%s)" % str(spawned))
	await _end(s)

	# The share of red coins.
	s = await _arena("B4")
	boss = s.boss
	var red := 0
	var thrown := 300
	for i in thrown:
		boss._throw()
		red += 0 if boss._hazards.back().gold else 1
	_expect(_near(float(red) / thrown, _game.const_float("BOSS_TROLL_UNDVIK_SHARE"), 0.06), "%.0f%% of the coins are red (%d of %d)" % [_game.const_float("BOSS_TROLL_UNDVIK_SHARE") * 100.0, red, thrown])
	await _end(s)

	# Catching: three gold charge the stomp, a stomp before that only bounces, a charged one is a hit and empties the charge.
	s = await _arena("B4")
	boss = s.boss
	_move(s, Vector2i(s.data.arena_col() + 3, 8))
	_drop_on(s, boss.weak_rect())
	_tick(s, 1)
	_expect(boss.hits_taken == 0 and not boss.vulnerable() and boss.state_name() == "BAIT", "an uncharged Stortrollet is not hit")
	var need: int = _game.const_int("BOSS_TROLL_CHARGE_LIKES")
	for i in need:
		_expect(not boss.charged, "after %d gold coins it is not charged yet" % i)
		_catch(s, true)
	_expect(boss.charged and boss.vulnerable() and boss.state_name() == "CHARGED", "%d gold coins charge the stomp" % need)
	_move(s, Vector2i(s.data.arena_col() + 3, 8))
	_drop_on(s, boss.weak_rect())
	_tick(s, 1)
	_expect(boss.hits_taken == 1 and not boss.charged and boss.gold == 0, "a charged stomp is a hit and empties the charge (%d, gold %d)" % [boss.hits_taken, boss.gold])
	# A red coin hurts by 20% and charges nothing; a wall on the floor hurts only once it has warned and can be stomped as a step.
	_vulnerable(s, true)
	s.player.invuln = 0.0
	_catch(s, false)
	_expect(s.hp == 30 - _hp_lost(0.2) and boss.gold == 0, "a red coin takes 20%% of max HP and charges nothing (%d)" % s.hp)
	_seconds(s, _game.const_float("ST_INVULN_SEC") + 0.1)
	_clear_hazards_of(s)
	boss._send_wall()
	var wall: Node = _first(s, "wall")
	var wall_x: float = wall.position.x
	_move(s, Vector2i(wall.position.x / TILE, 8))
	s.player.body.pos.x = wall.position.x - wall.box.x * 0.5 - 3.0
	_tick(s, 5)
	_expect(s.hp == 30 - _hp_lost(0.2) and wall.position.x == wall_x, "the wall warns first: it does not move or hurt for BOSS_TROLL_WALL_WARN_SEC (%d)" % s.hp)
	_expect(wall.box.y <= 3.0 * TILE, "and it is low enough to jump (%d px)" % int(wall.box.y))
	_move(s, Vector2i(roundi(wall.position.x / TILE) + 2, 8))  # behind the wall, which sweeps the other way
	_seconds(s, _game.const_float("BOSS_TROLL_WALL_WARN_SEC"))
	var x1: float = wall.position.x
	_tick(s, 30)
	_expect(_near(x1 - wall.position.x, _game.const_float("BOSS_TROLL_WALL_SPEED") * 0.5, 1.0), "then it sweeps %.0f px/s (%.1f px in half a second)" % [_game.const_float("BOSS_TROLL_WALL_SPEED"), x1 - wall.position.x])
	var hp_before: int = s.hp
	_drop_on(s, wall.hit_rect())
	_tick(s, 1)
	_expect(not wall.dead and s.hp == hp_before and s.player.body.vel.y < 0.0, "a stomp on the wall bounces and does not kill it")
	_tick(s, 3)
	_expect(s.hp == hp_before, "and the wall does not hurt the mascot on its way up")
	_seconds(s, 0.3)
	_beside(s, wall)
	s.player.invuln = 0.0
	_tick(s, 1)
	_expect(s.hp == hp_before - _hp_lost(0.2), "the wall hurts from the side by 20%% (%d)" % s.hp)
	await _end(s)
	_parts_done["boss_troll"] = true


func _clear_hazards_of(stage: Node) -> void:
	for actor in stage.actors():
		if _kind(actor) != "boss":
			actor.die(false)
	_tick(stage, 1)


## A coin of Stortrollet lands on the mascot: gold (caught) or red (bait).
func _catch(stage: Node, gold: bool) -> void:
	var boss: Node = stage.boss
	boss._throw()
	var coin: Node = boss._hazards.back()
	coin.gold = gold
	coin.position = stage.player.body.pos + Vector2(0.0, -6.0)
	_tick(stage, 1)


# ---- part 5: every stage can be played from the door to the exit ----

## The plan of the bot's run: the exit when it is open, a stomp on the boss while it can be hit, else the arena.
func _steer(stage: Node, bot: RefCounted) -> void:
	var boss: Node = stage.boss
	bot.stomp_target = Callable()
	if stage.exit_open:
		bot.goal_x = stage.data.exit_tile.x * TILE + TILE * 0.5
	elif boss != null and not boss.finished and stage.phase == PH_PLAY:
		if boss.stomp_rect().size != Vector2.ZERO:
			bot.stomp_target = boss.stomp_rect
		else:
			bot.goal_x = stage.data.arena_col() * TILE + 60
	else:
		bot.goal_x = stage.data.arena_col() * TILE + 40


## True while the mascot touches a spike, a fire strip or an Undvik coin (the stage ignores that when it is invincible).
func _on_hazard(stage: Node) -> bool:
	var body: Rect2 = stage.player.rect()
	for tile: Vector2i in stage.data.spikes:
		if Rect2(tile * TILE + Vector2i(2, 8), Vector2(12, 8)).intersects(body):
			return true
	for tile: Vector2i in stage.data.fires:
		if Rect2(tile * TILE + Vector2i(3, 6), Vector2(10, 10)).intersects(body):
			return true
	for tile: Vector2i in stage.data.baits:
		if stage.bait_visible(tile) and Rect2(tile * TILE + Vector2i(3, 3), Vector2(10, 10)).intersects(body):
			return true
	return false


## Lets the bot play `stage` until it is done: boxes are read, the clear card is dismissed. `by_hand` steps the physics here
## (a stage made with `_begin`); otherwise the stage runs in real frames. Returns {ticks, touched, at_end} where `at_end` is
## what the stage held when the clear card came up.
func _drive(stage: Node, bot: RefCounted, by_hand: bool, limit: float) -> Dictionary:
	var info := {"ticks": 0, "touched": 0, "at_end": {}, "arena_at": -1.0, "defeat_at": -1.0}
	var max_ticks := roundi(limit / DT)
	while is_instance_valid(stage) and stage.phase != PH_DONE and info.ticks < max_ticks:
		if stage.phase == PH_TALK:
			await _tap_until(func() -> bool: return not is_instance_valid(stage) or stage.phase != PH_TALK, 12.0)
			continue
		if stage.phase == PH_ENDING:
			if info.at_end.is_empty():
				info.at_end = _snapshot(stage)
			await _tap_until(func() -> bool: return not is_instance_valid(stage) or stage.phase == PH_DONE, 6.0)
			continue
		_steer(stage, bot)
		if by_hand:
			stage._physics_process(DT)
		else:
			await process_frame
		if not is_instance_valid(stage):
			break
		info.ticks += 1
		if info.arena_at < 0.0 and stage.arena_active:
			info.arena_at = stage.run_time
		if info.defeat_at < 0.0 and stage.boss != null and stage.boss.finished:
			info.defeat_at = stage.run_time
		if stage.phase == PH_PLAY and _on_hazard(stage):
			info.touched += 1

	return info


## What the stage knows when the clear card comes up.
func _snapshot(stage: Node) -> Dictionary:
	var texts: Array[String] = []
	for child in stage.hud._card.get_children():
		if child is Label:
			texts.append((child as Label).text)
	var boss: Node = stage.boss
	var badge: Variant = null
	var widest := 0.0
	for child in stage.hud._card.get_children():
		if child is TextureRect:
			badge = {"texture": (child as TextureRect).texture, "rect": Rect2((child as TextureRect).position, (child as TextureRect).size)}
		elif child is Label:
			var label := child as Label
			widest = maxf(widest, label.get_theme_font(&"font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size(&"font_size")).x)
	return {
		"badge": badge, "card_size": stage.hud._card.size, "widest": widest,
		"coins": stage.coin_count(), "time": stage.run_time, "hits": stage.hits, "lives": stage.lives, "reached": stage._reached.duplicate(),
		"boss_hits": boss.hits_taken if boss != null else -1, "boss_total": boss.hits_total if boss != null else -1,
		"card": texts, "card_visible": stage.hud._card.visible, "result": stage._result.duplicate(),
	}


## The weak body of the GDD's reachability rule: 10% slower and 7% lower jumps than the design values.
func _weaken(stage: Node) -> void:
	stage.player.body.run_scale = WEAK_RUN
	stage.player.body.jump_scale = WEAK_JUMP


func _check_clears() -> void:
	for id in STAGES:
		var stage := _begin(id, {"flags": {"invincible": true}})
		var result: Array[Dictionary] = []
		stage.finished.connect(func(r: Dictionary) -> void: result.append(r))
		_weaken(stage)
		var bot: RefCounted = _bot_script.new()
		bot.setup(stage)
		var info := await _drive(stage, bot, true, 420.0)
		var end: Dictionary = info.at_end
		var what := "%s: the bot plays it from the door to the exit" % id
		_expect(not result.is_empty() and not end.is_empty(), "%s (after %.0f s the stage was in phase %d at x %.0f)" % [what, stage.time, stage.phase, stage.player.position.x])
		if result.is_empty() or end.is_empty():
			await _end(stage)
			continue
		var plan: Dictionary = result[0]
		var checkpoints: int = stage.data.checkpoints.size()
		_expect(plan.outcome == "clear", "%s: the result is a clear (%s)" % [id, plan.outcome])
		_expect(end.lives == 3, "%s: no life is lost on the way (%d left)" % [id, end.lives])
		_expect(end.reached == range(checkpoints), "%s: every one of the %d checkpoints is passed, in order (%s)" % [id, checkpoints, str(end.reached)])
		_expect(info.touched == 0, "%s: no spike, fire strip or Undvik coin is touched (%d ticks)" % [id, info.touched])
		_expect(end.boss_total > 0 and end.boss_hits == end.boss_total, "%s: the boss took all its hits (%d of %d)" % [id, end.boss_hits, end.boss_total])
		_expect(end.hits == 0 and plan.tier == "toppklass", "%s: and the run is graded %s with %d hits" % [id, plan.tier, end.hits])
		_expect(end.time > 10.0 and end.time < 400.0, "%s: the run took a sensible %.0f s" % [id, end.time])
		var n: int = stage.data.number
		var coins: int = end.coins
		var likes: int = coins * _game.const_int("ST_COIN_LIKES") + roundi(_clear_likes[id] * _game.const_float("RESULT_MULT_TOPPKLASS"))
		_expect(plan.likes_delta == likes, "%s: it pays %d coins plus the clear bonus, %d Likes (%d)" % [id, coins, likes, plan.likes_delta])
		var seconds_under := maxi(floori(_game.const_float("ST%d_PAR_SEC" % n) - end.time), 0)
		var bonus := mini(seconds_under * _game.const_int("ST_TIME_POINTS_PER_SEC"), _game.const_int("ST_TIME_POINTS_MAX"))
		var points: int = roundi(_game.const_float("ST_CLEAR_POINTS") * _game.const_float("RESULT_MULT_TOPPKLASS")) + coins * _game.const_int("ST_COIN_POINTS") + bonus
		_expect(plan.points_delta == points, "%s: and %d Points (%d)" % [id, points, plan.points_delta])
		_expect(plan.hp == 30, "%s: the forum HP it came with is the HP it gives back (%d)" % [id, plan.hp])
		_expect(end.card_visible and (end.card as Array).size() >= 7, "%s: the clear card is up with %d lines" % [id, (end.card as Array).size()])
		_expect(info.arena_at > 0.0 and info.defeat_at > info.arena_at, "%s: the boss falls after the arena opens (at %.0f s and %.0f s of the run)" % [id, info.arena_at, info.defeat_at])
		_facts.append("%s: the bot cleared it in %.0f s (par %.0f s; the boss fight %.0f s) with %d of %d coins, %d plans" % [id, end.time, _game.const_float("ST%d_PAR_SEC" % n), info.defeat_at - info.arena_at, coins, stage.data.coins.size(), bot.plans_made])
		await _end(stage)
	_parts_done["clears"] = true


# ---- part 6: through the real game: door, stage, rewards, save, the way back ----

func _check_flow() -> void:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(2)
	var ow: Node = main.get_node("ModeHost").get_child(0)
	var hud: Control = main.get_node("Ui/Hud")
	var paid: Array = []
	var plans: Array = []
	_stage_rows()  # a boss that has its battle (V12) runs the stage here: the stage is dormant, not gone
	_em.started.connect(func(plan: Dictionary) -> void: plans.append(plan))
	_em.resolved.connect(func(plan: Dictionary, result: Dictionary, rewards: Dictionary) -> void: paid.append([plan, result, rewards]))
	_expect(_profile.in_game and not _profile.has_boss(1), "a new game starts with boss 1 standing")

	# The door of D3 starts stage B1 in the stage mode, which the table of encounters names.
	ow.start("D3", Vector2i(16, 1), Vector2i.UP)
	_profile.set_hp(17)
	_profile.set_flag("invincible")
	var likes0: int = _profile.likes
	var points0: int = _profile.points
	var rank0: int = _profile.rank
	await _flow_step(ow, &"btn_up")
	_expect(await _tap_until(func() -> bool: return plans.size() == 1, 8.0), "the boss link asks first, and A on Ja starts the encounter")  # the preview types out, then Ja is the first answer
	_expect(await _until(func() -> bool: return _stage_in(ow) != null, 6.0), "it puts a stage next to the overworld")
	var stage: Node = _stage_in(ow)
	_expect(plans[0].kind == "boss" and plans[0].stage_id == "B1" and plans[0].mode == "stage", "it is the boss stage B1 in the stage mode (%s)" % str(plans[0]))
	_expect(stage != null and stage.max_hp == _profile.max_hp and stage.ctx.hp == 17, "the stage was handed the forum HP of 17")
	_expect(await _until(func() -> bool: return stage.phase == PH_PLAY, 8.0), "after the fade and the start call the mascot is free to run")
	_expect(not hud.visible, "the forum HUD gives way to the stage's own")
	_weaken(stage)
	var bot: RefCounted = _bot_script.new()
	bot.setup(stage)
	var info := await _drive(stage, bot, false, 420.0)
	var end: Dictionary = info.at_end
	_expect(not end.is_empty() and end.result.get("outcome") == "clear", "B1 is played through in real frames and clears (%d frames, touched %d)" % [info.ticks, info.touched])
	_expect(await _until(func() -> bool: return not _em.running, 10.0), "and the encounter ends")
	await _frames(2)
	var plan: Dictionary = paid[0][2] if not paid.is_empty() else {}
	_expect(paid.size() == 1 and plan.outcome == "clear" and plan.tier == "toppklass", "the encounter pays out once, a clear graded toppklass (%s)" % str(plan))
	_expect(plan.get("likes") == end.result.get("likes_delta") and plan.get("points") == end.result.get("points_delta") and plan.get("likes", 0) > 0, "and pays what the stage reported (%d Likes, %d Points)" % [plan.get("likes", -1), plan.get("points", -1)])
	_expect(_profile.likes == likes0 + plan.get("likes", -999) and _profile.points == points0 + plan.get("points", -999), "Profile got exactly that (%d Likes, %d Points)" % [_profile.likes, _profile.points])
	_expect(_profile.has_boss(1) and _profile.gate_check("boss:1"), "boss 1 has fallen and its gate answers yes")
	_expect(plan.get("hp") == 17, "the stage gave back the forum HP it was handed (%s)" % str(plan.get("hp")))
	var ranked_up: bool = _profile.rank > rank0
	_expect(_profile.hp == (_profile.max_hp if ranked_up else 17), "so the HP is 17, or full when the Points made a new rank (HP %d, rank %d to %d)" % [_profile.hp, rank0, _profile.rank])
	var hp1: int = _profile.hp
	# The first clear leaves Stortrollet's reply in the thread (Session); the player reads it, and then the overworld is theirs.
	_expect(await _until(func() -> bool: return _dialogue.active, 3.0) and _dialogue._box.speaker_name == Loc.text("boss_troll_reply_title"), "Stortrollet's reply in the thread opens (%s)" % _dialogue._box.speaker_name)
	_expect(await _tap_until(func() -> bool: return not _dialogue.active, 10.0), "and A closes it")
	await _frames(2)
	_expect(ow.visible and not ow.locked and hud.visible and ow.room.id == "D3" and ow.tile == Vector2i(16, 0), "the overworld is back on the boss link and free to move (%s %s)" % [ow.room.id, str(ow.tile)])
	var saved := _saved()
	_expect(saved.get("flags", {}).get("boss_1") == true and saved.get("likes") == float(_profile.likes) and saved.get("points") == float(_profile.points), "the clear was autosaved: the boss flag, the Likes and the Points")
	var card: String = " ".join(end.card)
	var words := [Loc.text("boss_clear_header"), Loc.text("boss_clear_grade", {"grade": Loc.text("ui_award_toppklass")}), Loc.text("boss_clear_flavor_toppklass"), Loc.plural("boss_clear_likes", plan.get("likes", 0)), Loc.text("boss_clear_points", {"points": plan.get("points", 0)})]
	_expect(words.all(func(w: String) -> bool: return card.contains(w)), "the clear card said the header, the grade, the flavour and what was paid (%s)" % card)
	var art: GDScript = load("res://scripts/modes/battle_art.gd")
	_expect(end.badge != null and end.badge.texture == art.award("toppklass", true) and end.badge.rect.size == Vector2(32, 32), "the clear card carries the 32 px Toppklass badge")
	_expect(end.badge != null and Rect2(Vector2.ZERO, end.card_size).encloses(end.badge.rect) and end.badge.rect.end.x > end.card_size.x - 16.0 and end.badge.rect.position.y < 16.0, "in its top right corner (%s in %s)" % [str(end.badge.rect if end.badge != null else null), str(end.card_size)])
	_expect(end.widest <= end.card_size.x, "and no line of the card is wider than the card (%d px in %d)" % [int(end.widest), int(end.card_size.x)])

	# A replay is a clear that pays nothing.
	var likes1: int = _profile.likes
	var points1: int = _profile.points
	_em.start({"kind": "boss", "stage_id": "B1", "debug_start": "arena"})
	_expect(await _until(func() -> bool: return _stage_in(ow) != null, 6.0), "a second go at B1 starts a stage again")
	stage = _stage_in(ow)
	_expect(await _until(func() -> bool: return stage.phase == PH_PLAY, 8.0) and not stage.first_clear and stage.ctx.hp == hp1, "it knows the boss has fallen")
	_weaken(stage)
	bot = _bot_script.new()
	bot.setup(stage)
	info = await _drive(stage, bot, false, 120.0)
	end = info.at_end
	_expect(not end.is_empty() and end.result.get("outcome") == "clear", "the arena start is cleared too (%d frames)" % info.ticks)
	_expect(await _until(func() -> bool: return not _em.running, 10.0), "and the encounter ends")
	_expect(paid.size() == 2 and paid[1][2].likes == 0 and paid[1][2].points == 0 and _profile.likes == likes1 and _profile.points == points1, "the replay pays no Likes and no Points")
	_expect(" ".join(end.card).contains(Loc.text("boss_clear_replay").split("\n")[0]), "and its card says so")

	# A failed stage costs nothing: three falls into the pits end it.
	ow.start("D3", Vector2i(16, 1), Vector2i.UP)
	_profile.flags.erase("invincible")
	await _frames(2)
	for attempt in 2:
		_em.start({"kind": "boss", "stage_id": "B2"})
		_expect(await _until(func() -> bool: return _stage_in(ow) != null and _stage_in(ow).phase == PH_PLAY, 10.0), "attempt %d: stage B2 starts" % (attempt + 1))
		stage = _stage_in(ow)
		_expect(stage.lives == 3 and stage.hits == 0 and stage.coin_count() == 0 and stage.hp == stage.max_hp and not stage.arena_active, "attempt %d: with 3 lives, no hits, no coins and full HP" % (attempt + 1))
		for life in 3:
			stage.player.body.pos.y = float(ROWS * TILE) + 40.0
			await _until(func() -> bool: return stage.phase == PH_DYING or stage.phase == PH_ENDING, 2.0)
			await _until(func() -> bool: return stage.phase == PH_PLAY or stage.phase == PH_ENDING, 4.0)
		_expect(stage.phase == PH_ENDING and stage.lives == 0, "attempt %d: the third fall ends the stage" % (attempt + 1))
		var card_text := " ".join(_snapshot(stage).card)
		_expect(card_text.contains(Loc.text("boss_fail_header")), "attempt %d: the fail card is up (%s)" % [attempt + 1, card_text])
		await _tap_until(func() -> bool: return stage.phase == PH_DONE, 6.0)
		_expect(await _until(func() -> bool: return not _em.running, 10.0), "attempt %d: the encounter ends" % (attempt + 1))
		await _frames(2)
	_expect(paid.size() == 4 and paid[2][2].outcome == "fail" and paid[3][2].outcome == "fail", "both failed attempts are reported as fails")
	_expect(_profile.likes == likes1 and _profile.points == points1 and _profile.hp == hp1 and not _profile.has_boss(2), "a fail costs no Likes, no Points and no HP, and boss 2 still stands")
	_expect(ow.visible and not ow.locked and hud.visible, "the overworld is back and free to move")
	_expect(_saved().get("flags", {}).get("boss_2") == null, "and nothing about boss 2 was saved")
	_facts.append("flow: B1 through the door paid %d Likes and %d Points (%s), a replay paid nothing, two failed B2 runs cost nothing" % [plan.get("likes", -1), plan.get("points", -1), plan.get("tier", "")])
	main.queue_free()
	await process_frame
	_em.table_path = _em.TABLE_PATH
	_em.reload_table()
	_parts_done["flow"] = true


## Loads the shipped encounter table with every boss row turned back into its side-scroll stage row (user://s7_stage_rows.csv).
func _stage_rows() -> void:
	var lines: PackedStringArray = []
	for line in FileAccess.get_file_as_string(_em.TABLE_PATH).split("\n"):
		var cols := line.split(",")
		lines.append("%s,boss,,1,0,stage" % cols[0] if cols.size() == 6 and cols[1] == "boss" else line)
	var file := FileAccess.open("user://s7_stage_rows.csv", FileAccess.WRITE)
	file.store_string("\n".join(lines))
	file.close()
	_em.table_path = "user://s7_stage_rows.csv"
	_em.reload_table()


## The stage mode scene the EncounterManager put next to the overworld, or null.
func _stage_in(ow: Node) -> Node:
	var host: Node = ow.get_parent()
	for child in host.get_children():
		if child != ow and child.has_method(&"rewards"):
			return child
	return null


## One step on the overworld by a button, waiting until the mascot stands still.
func _flow_step(ow: Node, action: StringName) -> void:
	Input.action_press(action)
	await process_frame
	Input.action_release(action)
	var until := _clock.seconds + 2.0
	while ow.is_moving() and _clock.seconds < until:
		await process_frame
	await process_frame


## Waits until `cond` holds or `sec` game seconds pass; true if it held.
func _until(cond: Callable, sec: float) -> bool:
	var until := _clock.seconds + sec
	while _clock.seconds < until:
		if cond.call():
			return true
		await process_frame
	return cond.call()


func _saved() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_save.path))
	return parsed if parsed is Dictionary else {}


func _cleanup() -> void:
	for path in [SAVE_PATH, SAVE_PATH + ".bad", SAVE_PATH + ".tmp"]:
		DirAccess.remove_absolute(path)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


# ---- art ----

var _art: GDScript
var _provided: Array[Array] = []  ## [folder, file] of every strip a part of "art" put in or pinned as missing


## Strips of `frames` square frames, standing in for a file P-06 has not drawn.
func _fake(frames: int, size := 16) -> ImageTexture:
	var image := Image.create_empty(frames * size, size, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	return ImageTexture.create_from_image(image)


## A 256x48 tileset sheet with the listed slots painted and every other slot transparent, as P-06 pads a sheet.
func _fake_sheet(slots: Array[int]) -> ImageTexture:
	var image := Image.create_empty(256, 48, false, Image.FORMAT_RGBA8)
	for slot in slots:
		image.fill_rect(Rect2i((slot % 16) * 16, (slot / 16) * 16, 16, 16), Color.WHITE)
	return ImageTexture.create_from_image(image)


## `texture` null pins the file as not drawn, so a real file landing in the repo later does not change what a part expects.
func _provide(folder: String, file_name: String, texture: Texture2D) -> void:
	_art.provide(folder, file_name, texture)
	_provided.append([folder, file_name])


func _withdraw_all() -> void:
	for entry in _provided:
		_art.withdraw(entry[0], entry[1])
	_provided.clear()


## The size of the union of the opaque pixels of every frame of the strips that exist (zero when none does).
func _silhouette(paths: Array[String]) -> Vector2:
	var union := Rect2i()
	var any := false
	for path in paths:
		if not ResourceLoader.exists(path):
			continue
		var image: Image = (load(path) as Texture2D).get_image()
		var size := image.get_height()
		for frame in image.get_width() / size:
			var used := image.get_region(Rect2i(frame * size, 0, size, size)).get_used_rect()
			if used.size == Vector2i.ZERO:
				continue
			union = used if not any else union.merge(used)
			any = true
	return Vector2(union.size) if any else Vector2.ZERO


## `anim:count;anim:count` of data/assets.csv as {anim: count}.
func _anims_of(frames: String) -> Dictionary[String, int]:
	var out: Dictionary[String, int] = {}
	for part in frames.split(";"):
		var pair := part.split(":")
		out[pair[0]] = int(pair[1])
	return out


func _check_art() -> void:
	_art = load("res://scripts/modes/stage_art.gd")
	var assets: Dictionary[String, Dictionary] = {}
	for row in CsvTable.rows("res://data/assets.csv"):
		assets[row.id] = row
	_art_boxes(assets)
	_art_tiles(assets)
	await _art_enemies(assets)
	await _art_bosses(assets)
	await _art_hud()
	_withdraw_all()
	_parts_done["art"] = true


## data/stage_boxes.csv: one box per troll, bot and boss, inside the frame the asset list gives it and, once the sprite is
## drawn, inside its silhouette and not much smaller (a box bigger than the drawing hurts for nothing).
func _art_boxes(assets: Dictionary[String, Dictionary]) -> void:
	var asset_of: Dictionary[String, String] = {
		"bait": "troll_bait_st", "pedant": "troll_pedant_st", "whiner": "troll_whiner_st", "spam": "bot_spam_st",
		"scalper": "bot_scalper_st", "beige": "boss_beige", "gpu": "boss_gpu", "psu": "boss_psu", "troll": "boss_troll",
	}
	var table: Dictionary[String, Dictionary] = {}
	for row in CsvTable.rows("res://data/stage_boxes.csv"):
		table[row.id] = row
	_expect(table.size() == asset_of.size(), "stage_boxes.csv has one row for each of the nine (%d)" % table.size())
	var drawn := 0
	for id in asset_of:
		_expect(table.has(id), "%s has a hit box in stage_boxes.csv" % id)
		if not table.has(id):
			continue
		var frame := int(String(assets[asset_of[id]]["size"]).split("x")[0])
		var box := Vector2(float(table[id].w), float(table[id].h))
		_expect(int(table[id].frame) == frame, "%s: stage_boxes.csv says a %s px frame, the asset list %d" % [id, table[id].frame, frame])
		_expect(box.x > 0.0 and box.y > 0.0 and box.x <= frame and box.y <= frame, "%s: the box %s fits the %d px frame" % [id, box, frame])
		var names: Array[String] = []
		if asset_of[id].begins_with("boss_"):
			names.append_array(["res://assets/foes/spr_boss_%s_idle.png" % asset_of[id], "res://assets/foes/spr_boss_%s_idle.png" % id])
		else:
			names.append("res://assets/foes/spr_enemy_%s_walk.png" % asset_of[id])
		var look := _silhouette(names)
		if look != Vector2.ZERO:
			drawn += 1
			_expect(box.x <= look.x and box.y <= look.y, "%s: the box %s is bigger than the drawn %s; settle it in data/stage_boxes.csv" % [id, box, look])
			_expect(box.x * box.y >= 0.5 * look.x * look.y, "%s: the box %s covers under half of the drawn %s; settle it in data/stage_boxes.csv" % [id, box, look])
	# The mascot: the stage body is inside his silhouette too.
	var mascot := _silhouette(["res://assets/characters/spr_player_swec_side_idle.png"])
	if mascot != Vector2.ZERO:
		_expect(_game.const_float("ST_BODY_W") <= mascot.x and _game.const_float("ST_BODY_H") <= mascot.y, "the stage body %sx%s is inside the mascot's %s" % [_game.const_float("ST_BODY_W"), _game.const_float("ST_BODY_H"), mascot])
	_facts.append("art: %d of the nine hit boxes are checked against a drawn silhouette, the rest against their frame" % drawn)


## Tileset slots and tile strips: the Art Bible's slot table against the constants, the asset list's animation names against
## the ones the code asks for, and the order a piece is looked for in (sheet slot, strip, code).
func _art_tiles(assets: Dictionary[String, Dictionary]) -> void:
	# The Art Bible's stage column of the slot table.
	var text := _between(FileAccess.get_file_as_string("res://docs/ART-BIBLE.md"), "Tileset slots, 16 per row.", "## 6. Font")
	var slots: Dictionary[String, Vector2i] = {}
	var cell := RegEx.create_from_string("^\\s*(\\d+)(?: to (\\d+))? (.+?)\\s*$")
	for line in text.split("\n"):
		var cells := line.split("|")
		if cells.size() >= 4 and not line.contains("---"):
			var m := cell.search(cells[2])
			if m != null:
				slots[m.get_string(3)] = Vector2i(m.get_string(1).to_int(), (m.get_string(2) if not m.get_string(2).is_empty() else m.get_string(1)).to_int())
	var consts := _art.get_script_constant_map()
	var wanted := {"ground autotile": ["SLOT_GROUND", 16], "one-way": ["SLOT_ONE_WAY", 3], "spike": ["SLOT_SPIKE", 1], "checkpoint": ["SLOT_CHECKPOINT", 4], "exit": ["SLOT_EXIT", 2]}
	for what in wanted:
		_expect(slots.has(what), "the Art Bible's stage slot table has '%s'" % what)
		if slots.has(what):
			_expect(consts[wanted[what][0]] == slots[what].x, "%s is slot %d in the Art Bible (%s)" % [wanted[what][0], slots[what].x, consts[wanted[what][0]]])
			_expect(slots[what].y - slots[what].x + 1 == wanted[what][1], "'%s' takes %d slots" % [what, wanted[what][1]])
	_expect(consts["SHEET_COLS"] == 16 and assets["st_beige"]["size"] == "256x48" and int(assets["st_beige"].frames.split(":")[1]) == 48, "a stage tileset is 48 slots, 16 to a row")
	# The animation names the code asks for are the ones of the asset list.
	var names := {
		"st_ground": ["auto"], "st_oneway": ["l", "m", "r"], "st_spike": ["idle"], "st_checkpoint": ["idle", "active"], "st_exit": ["idle"],
		"st_steam_jet": ["off", "warn", "on"], "st_moving_platform": ["l", "m", "r"], "st_undvik_coin": ["spin"], "st_floppy": ["roll"],
		"st_spam_wall": ["scroll"], "st_ruler": ["fly"], "st_capacitor": ["idle", "popped"], "st_lane": ["idle", "spark", "burn"],
	}
	for id in names:
		_expect(assets.has(id) and _anims_of(assets[id].frames).keys() == names[id], "%s: the asset list's animations are %s" % [id, names[id]])
	# Which source a piece comes from. Every tile file the test touches is pinned first.
	for file_name in ["tile_st_ground", "tile_st_oneway_l", "tile_st_oneway_m", "tile_st_oneway", "tile_st_exit", "tile_st_checkpoint_active",
			"tile_st_checkpoint", "tile_st_steam_jet_off", "tile_st_steam_jet"]:
		_provide("tiles", file_name, null)
	var sheet := _fake_sheet([0, 17])
	_expect(_art.slot_drawn(sheet, 0) and _art.slot_drawn(sheet, 17), "a painted slot of a sheet is drawn")
	_expect(not _art.slot_drawn(sheet, 1) and not _art.slot_drawn(sheet, 47) and not _art.slot_drawn(sheet, 48), "a transparent slot, and one past the sheet, are not")
	_expect(_art.piece_source(sheet, 0, "st_ground", "") == "sheet", "the sheet's slot is used when it is drawn")
	_expect(_art.piece_source(sheet, 1, "st_ground", "") == "", "a transparent slot with no strip is drawn in code")
	_expect(_art.piece_source(null, 0, "st_ground", "") == "", "no sheet and no strip is drawn in code")
	_provide("tiles", "tile_st_ground", _fake(16))
	_expect(_art.piece_source(sheet, 1, "st_ground", "") == "strip", "a transparent slot falls back on the strip")
	_expect(_art.piece_source(sheet, 0, "st_ground", "") == "sheet", "the sheet comes before the strip")
	_expect(_art.piece_source(null, 0, "st_ground", "") == "strip", "no sheet: the strip")
	_provide("tiles", "tile_st_oneway_m", _fake(1))
	_expect(_art.piece_source(null, 17, "st_oneway", "m") == "strip" and _art.piece_source(null, 16, "st_oneway", "l") == "", "a strip is found by its animation name")
	var exit_strip := _fake(2)
	_provide("tiles", "tile_st_exit", exit_strip)
	_expect(_art.tile_strip("st_exit") == exit_strip and _art.tile_strip("st_exit", "idle") == exit_strip, "a tile with one animation is the file without the animation name")
	var idle := _fake(2)
	var active := _fake(2)
	_provide("tiles", "tile_st_checkpoint", idle)
	_expect(_art.tile_strip("st_checkpoint", "active") == idle, "the plain name is the second choice")
	_provide("tiles", "tile_st_checkpoint_active", active)
	_expect(_art.tile_strip("st_checkpoint", "active") == active, "the name with the animation is the first")
	_expect(not _art.has_vent(), "no steam jet strip: the emitter is drawn in code")
	_provide("tiles", "tile_st_steam_jet_off", _fake(1))
	_expect(_art.has_vent(), "a steam jet strip: the vent animates")
	# Boss file names: the forge's doubled word first, the short name second.
	var short_name := _fake(2, 32)
	var long_name := _fake(2, 32)
	_provide("foes", "spr_boss_boss_beige_idle", null)
	_provide("foes", "spr_boss_beige_idle", short_name)
	_expect(_art.boss_strip("beige", "idle") == short_name, "a boss strip is found under the short name")
	_provide("foes", "spr_boss_boss_beige_idle", long_name)
	_expect(_art.boss_strip("beige", "idle") == long_name, "the forge's name comes first")
	# The one-way plates of every layout: a left end, middles, a right end (a lone plate counts as a left end).
	var runs := 0
	var wrong := 0
	for id in STAGES:
		var data := StageData.load_stage(id)
		for y in ROWS:
			var x := 0
			while x < data.cols:
				if data.glyph(Vector2i(x, y)) != "=":
					x += 1
					continue
				var width := 0
				while data.glyph(Vector2i(x + width, y)) == "=":
					width += 1
				runs += 1
				for i in width:
					var want := 0 if i == 0 else (2 if i == width - 1 else 1)
					wrong += 1 if data.one_way_piece(Vector2i(x + i, y)) != want else 0
				x += width
	_expect(runs > 0 and wrong == 0, "%d runs of one-way plates take a left end, middles and a right end (%d wrong)" % [runs, wrong])
	_facts.append("art: slots and tile names agree with the Art Bible and the asset list; %d one-way runs" % runs)


## Enemies: the hit box in the actor, which `act` frame each state shows, and the hurt frame left by a stomp.
func _art_enemies(assets: Dictionary[String, Dictionary]) -> void:
	var s := _begin("B1")
	_clear_actors(s)
	var tile := Vector2i(11, 8)
	var made: Dictionary[String, Node] = {}
	for type in ["bait", "pedant", "whiner", "spam", "scalper"]:
		made[type] = _spawn(s, type, tile if type != "spam" else Vector2i(12, 5), "a_" + type)
		_expect(made[type].box == StageData.box(type), "%s: the actor's box is the one of stage_boxes.csv (%s)" % [type, made[type].box])
	var bait: Node = made.bait
	var want_bait := [-1, 0, 1, -1]  # hidden, tell, lunge, rest
	for state in want_bait.size():
		bait._state = state
		_expect(bait._act_frame() == want_bait[state], "Betestrollet state %d shows act frame %d (%d)" % [state, want_bait[state], bait._act_frame()])
	var pedant: Node = made.pedant
	pedant._state = 0
	pedant._throw_pose = 0.0
	_expect(pedant._act_frame() == -1, "Besserwissern walking shows the walk strip")
	pedant._state = 1
	_expect(pedant._act_frame() == 0, "Besserwissern winding up shows act frame 0")
	pedant._state = 0
	pedant._throw_pose = 0.1
	_expect(pedant._act_frame() == 1, "Besserwissern just after the throw shows act frame 1")
	var scalper: Node = made.scalper
	var want_scalper := [-1, 0, 1, -1, -1]  # idle, tell, dash, rest, flee
	for state in want_scalper.size():
		scalper._state = state
		_expect(scalper._act_frame() == want_scalper[state], "Skalpbotten state %d shows act frame %d (%d)" % [state, want_scalper[state], scalper._act_frame()])
	for type in ["whiner", "spam"]:
		_expect(made[type]._act_frame() == -1, "%s has no act strip, so it never asks for one" % type)
	for type in ["bait", "pedant", "scalper"]:
		var anims := _anims_of(assets[made[type].sprite_id].frames)
		_expect(anims.get("act", 0) >= 2 and anims.has("walk") and anims.has("hurt"), "%s: the asset list has walk, act with two frames and hurt" % type)
	for type in ["whiner", "spam"]:
		var anims := _anims_of(assets[made[type].sprite_id].frames)
		_expect(not anims.has("act") and anims.has("walk") and anims.has("hurt"), "%s: the asset list has walk and hurt only" % type)
	# The hurt frame of a stomp.
	_clear_actors(s)
	_provide("foes", "spr_enemy_troll_whiner_st_hurt", _fake(1))
	_provide("foes", "spr_enemy_bot_scalper_st_hurt", null)
	var whiner := _spawn(s, "whiner", tile, "g_whiner")
	_tick(s, 1)
	_move(s, NEAR)
	_drop_on(s, whiner.hit_rect())
	_tick(s, 1)
	var ghost := _ghost(s)
	_expect(whiner.dead and ghost != null, "a stomp leaves the hurt frame behind")
	if ghost != null:
		_expect(ghost.position == whiner.position and not (ghost in s.actors()), "the ghost stands where the enemy stood and is no actor")
		await _frames(roundi(_game.const_float("ST_HURT_FRAME_SEC") * 60.0) + 12)
		_expect(not is_instance_valid(ghost), "and it is gone after ST_HURT_FRAME_SEC")
	_clear_actors(s)
	var plain := _spawn(s, "scalper", tile, "g_scalper")
	_tick(s, 1)
	_drop_on(s, plain.hit_rect())
	_tick(s, 1)
	_expect(plain.dead and _ghost(s) == null, "with no hurt strip drawn a stomp leaves nothing")
	var shot := _spawn(s, "whiner", tile, "g_shot")
	shot.die(false)
	_expect(_ghost(s) == null, "an enemy that goes without a stomp leaves nothing")
	await _end(s)
	_facts.append("art: act frames by state for Bait, Pedant and Skalpbot; the hurt frame of a stomp stays %.1f s" % _game.const_float("ST_HURT_FRAME_SEC"))


## The `StageArt.Ghost` in the stage, if any (the check cannot name the class): the child with a texture and a flip that
## is not an actor (an actor has a `box`).
func _ghost(stage: Node) -> Node:
	for node in stage._actors_root.get_children():
		if not node.is_queued_for_deletion() and "texture" in node and "flip" in node and "box" not in node:
			return node
	return null


## Bosses: the box, and which strip and frame each state shows, against the animations the asset list gives.
func _art_bosses(assets: Dictionary[String, Dictionary]) -> void:
	var states := {
		"B1": {"id": "beige", "asset": "boss_beige", "poses": [[0, "idle"], [1, "telegraph"], [2, "ram"], [3, "dazed"], [4, "idle"], [5, "idle"]]},
		"B2": {"id": "gpu", "asset": "boss_gpu", "poses": [[0, "idle"], [3, "idle"], [2, "throttle"]]},
		"B3": {"id": "psu", "asset": "boss_psu", "poses": []},
		"B4": {"id": "troll", "asset": "boss_troll", "poses": []},
	}
	for id in STAGES:
		var info: Dictionary = states[id]
		var s: Node = await _arena(id)
		var boss: Node = s.boss
		_expect(boss.box == StageData.box(info.id), "%s: the boss's box is the one of stage_boxes.csv (%s)" % [id, boss.box])
		var seen: Dictionary[String, bool] = {}
		for pose in info.poses:
			boss._state = pose[0]
			seen[boss._sprite_anim()] = true
			_expect(boss._sprite_anim() == pose[1], "%s: state %d shows '%s' (%s)" % [id, pose[0], pose[1], boss._sprite_anim()])
		if id == "B2":
			boss._state = 1  # rising: calm under half heat, then hot
			boss.heat = 30.0
			_expect(boss._sprite_anim() == "idle", "B2: rising at 30 heat shows idle")
			boss.heat = 50.0
			_expect(boss._sprite_anim() == "hot", "B2: rising at 50 heat shows hot")
			seen["hot"] = true
		if id == "B3":
			boss._caps_alive.fill(true)
			boss._vent_left = 0.0
			seen[boss._sprite_anim()] = true
			_expect(boss._sprite_anim() == "idle", "B3: calm shows idle")
			boss._vent_left = 0.5
			seen[boss._sprite_anim()] = true
			_expect(boss._sprite_anim() == "vent", "B3: just after a capacitor popped it vents")
			boss._lanes[0].light(0.8, 1.2)
			seen[boss._sprite_anim()] = true
			_expect(boss._sprite_anim() == "lane", "B3: a lit lane shows lane, before vent")
			boss._caps_alive.fill(false)
			seen[boss._sprite_anim()] = true
			_expect(boss._sprite_anim() == "core", "B3: the open core shows core, before lane")
		if id == "B3":
			# A stomped capacitor leaves the popped frame; without the strip nothing is left.
			var cap: Node = _first(s, "cap")
			_provide("tiles", "tile_st_capacitor_popped", null)
			var cap_two: Node = _all(s, "cap")[1]
			_move(s, Vector2i(s.data.arena_col() + 3, s.data.checkpoints.back().y))
			cap_two.stomp(s.player)
			_expect(_ghost(s) == null, "B3: a popped capacitor leaves nothing while its strip is not drawn")
			_provide("tiles", "tile_st_capacitor_popped", _fake(1))
			cap.stomp(s.player)
			var popped := _ghost(s)
			_expect(popped != null and popped.position == cap.position, "B3: a popped capacitor leaves the popped frame where it stood")
		if id == "B4":
			boss._arm = 0.0
			boss._roar = 0.0
			seen[boss._sprite_anim()] = true
			_expect(boss._sprite_anim() == "idle", "B4: calm shows idle")
			var third: float = boss.THROW_POSE_SEC / 3.0
			var frames: Array[int] = []
			for arm in [boss.THROW_POSE_SEC - 0.01, boss.THROW_POSE_SEC - third - 0.01, 0.01]:
				boss._arm = arm
				seen[boss._sprite_anim()] = true
				frames.append(boss._sprite_frame())
				_expect(boss._sprite_anim() == "throw", "B4: a throw shows throw")
			_expect(frames == [0, 1, 2], "B4: the three throw frames in order (%s)" % str(frames))
			boss._arm = 0.0
			boss._roar = 1.0
			seen[boss._sprite_anim()] = true
			_expect(boss._sprite_anim() == "taunt" and boss._sprite_frame() == 0, "B4: the spam wall shows taunt")
		var listed := _anims_of(assets[info.asset].frames)
		for anim in seen:
			_expect(listed.has(anim), "%s: '%s' is an animation of %s in the asset list" % [id, anim, info.asset])
		for anim in listed:
			_expect(anim == "hurt" or seen.has(anim), "%s: the listed animation '%s' is shown by some state" % [id, anim])
		# The hurt frame stands in for the first half of the flicker after a hit, and for the blink-out of the defeat.
		boss._flash = _game.const_float("BOSS_HIT_FLASH_SEC")
		boss.finished = false
		_provide("foes", "spr_boss_boss_%s_hurt" % info.id, null)
		_provide("foes", "spr_boss_%s_hurt" % info.id, null)
		_expect(not boss._hurt_shown(), "%s: with no hurt strip the flicker alone shows a hit" % id)
		_provide("foes", "spr_boss_boss_%s_hurt" % info.id, _fake(1, 32))
		_expect(boss._hurt_shown(), "%s: just after a hit the hurt frame shows" % id)
		boss._flash = _game.const_float("BOSS_HIT_FLASH_SEC") * 0.4
		_expect(not boss._hurt_shown(), "%s: later in the flicker the normal pose blinks again" % id)
		boss._flash = 0.0
		boss.finished = true
		_expect(boss._hurt_shown(), "%s: a beaten boss blinks out in its hurt frame" % id)
		boss.finished = false
		await _end(s)
	_facts.append("art: every state of the four bosses asks for an animation of the asset list, and every listed one is shown")


## The HUD parts: the lives, the boss's pips and the heat gauge with and without P-06's 8x8 parts, the Likes icon, the HP bar.
func _art_hud() -> void:
	for part in ["spr_ui_life_full", "spr_ui_life_empty", "spr_ui_boss_pips_full", "spr_ui_boss_pips_empty", "spr_ui_heat_meter_cap",
			"spr_ui_heat_meter_cool", "spr_ui_heat_meter_hot", "spr_ui_heat_meter_throttle", "spr_ui_heat_meter_empty"]:
		_provide("ui", part, null)
	var s := _begin("B1")
	var hud: Node = s.hud
	_expect(not hud._life_row.has_sprites() and hud._lives.visible and not hud._life_row.visible, "no life icons: the lives are text")
	_expect(hud._lives.text.contains(str(s.lives)), "the lives text shows the lives (%s)" % hud._lives.text)
	_expect(hud._coin_icon.texture != null and hud._coins.text == str(s.coin_count()), "the coins are the Likes icon and a number (%s)" % hud._coins.text)
	_expect(is_equal_approx(hud._hp_bar.value, 1.0), "a full HP bar")
	s.hp = 1
	hud.refresh()
	_expect(hud._hp_bar.value > 0.0 and hud._hp_bar.fill_width() >= 1, "one HP is still a pixel of bar")
	s.hp = 0
	hud.refresh()
	_expect(hud._hp_bar.fill_width() == 0, "no HP, no fill")
	await _end(s)
	for part in ["spr_ui_life_full", "spr_ui_life_empty"]:
		_provide("ui", part, _fake(1, 8))
	s = _begin("B1")
	hud = s.hud
	_expect(hud._life_row.has_sprites() and hud._life_row.visible and not hud._lives.visible, "life icons drawn: a row of icons, no text")
	_expect(hud._life_row.count == s.lives_start and hud._life_row.filled == s.lives and s.lives_start == _game.const_int("ST_LIVES"), "a full row of %d life icons" % _game.const_int("ST_LIVES"))
	s.lives -= 1
	hud.refresh()
	_expect(hud._life_row.count == s.lives_start and hud._life_row.filled == s.lives, "a lost life empties one icon (%d of %d)" % [hud._life_row.filled, hud._life_row.count])
	await _end(s)
	s = await _arena("B2")
	hud = s.hud
	var boss: Node = s.boss
	_expect(not hud._pip_row.has_sprites() and hud._pip_row.squares and hud._pip_row.visible, "no pip icons: squares")
	_expect(hud._pip_row.count == boss.hits_total and hud._pip_row.filled == boss.hits_total, "a pip for each of the %d hits" % boss.hits_total)
	boss.hits_taken = 1
	hud.refresh()
	_expect(hud._pip_row.filled == boss.hits_total - 1, "a hit empties a pip")
	for part in ["spr_ui_boss_pips_full", "spr_ui_boss_pips_empty"]:
		_provide("ui", part, _fake(1, 8))
	await _end(s)
	s = await _arena("B2")
	hud = s.hud
	_expect(hud._pip_row.has_sprites() and hud._pip_row.count == s.boss.hits_total, "pip icons drawn: the row uses them")
	hud.refresh()
	_expect(hud._heat.visible, "the heat gauge is up in B2")
	hud.set_heat(0.25, false)
	_expect(hud._heat.cell_kind() == "cool" and hud._heat.fill_width() == 8, "a quarter heat: cool, 8 px (%s, %d)" % [hud._heat.cell_kind(), hud._heat.fill_width()])
	hud.set_heat(0.5, false)
	_expect(hud._heat.cell_kind() == "hot" and hud._heat.fill_width() == 16, "half heat: hot, 16 px")
	hud.set_heat(1.0, true)
	_expect(hud._heat.cell_kind() == "throttle" and hud._heat.fill_width() == 32, "throttled: blue, the whole gauge")
	_expect(hud._heat._cell("cap") == null, "no heat parts drawn: rectangles")
	for part in ["cap", "cool", "hot", "throttle", "empty"]:
		_provide("ui", "spr_ui_heat_meter_" + part, _fake(1, 8))
	_expect(hud._heat._cell("cap") != null and hud._heat._cell("throttle") != null, "heat parts drawn: the gauge uses them")
	await _end(s)
	_facts.append("art: HUD parts (lives, pips, heat gauge) switch between P-06's icons and the old shapes")
