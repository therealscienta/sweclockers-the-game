# res://scripts/modes/stage_art.gd
class_name StageArt
extends RefCounted
## What a stage looks like (S7, docs/GDD-tech.md section 14, "Art", is the contract). Every sprite the Art Bible lists for
## stages (data/assets.csv) is loaded by its asset-list name when P-06's file is in the repo, and a thing whose file is
## not there yet is drawn from palette rectangles and polygons in the final size, with an ink outline, so the real PNG
## replaces it with no code change: a strip `spr_<type>_<id>_<anim>.png` (frames side by side) is used when it exists and
## `strip()` returns null otherwise. Tiles come from the stage's own tileset sheet (`ts_<tileset>.png`, the slots of
## docs/ART-BIBLE.md section 5) first and from the single strips `tile_<id>[_<anim>].png` second; a slot P-06 left
## transparent counts as not drawn.
## All the `draw_*` functions run inside a CanvasItem's `_draw()`; `at` is the middle of the feet (the top left for tiles).

const TILE := 16
const INK := Palette.INK

## The stage tileset sheet: 16 slots to a row. Ground by neighbour mask, then the pieces the stage draws by slot.
const SHEET_COLS := 16
const SLOT_GROUND := 0  ## 0 to 15, the mask N 1, E 2, S 4, W 8
const SLOT_ONE_WAY := 16  ## left, middle, right
const SLOT_SPIKE := 19
const SLOT_CHECKPOINT := 20  ## idle 2 frames, then active 2 frames
const SLOT_EXIT := 24  ## shut, then open

static var _strips: Dictionary[String, Texture2D] = {}
static var _drawn_slots: Dictionary[String, PackedByteArray] = {}


## The animation strip `res://assets/<folder>/<name>.png`, or null while P-06 has not drawn it.
static func strip(folder: String, file_name: String) -> Texture2D:
	var path := "res://assets/%s/%s.png" % [folder, file_name]
	if not _strips.has(path):
		_strips[path] = load(path) if ResourceLoader.exists(path) else null
	return _strips[path]


## Puts `texture` where `strip()` finds `<folder>/<file_name>` (null: "not drawn") until `withdraw()`. tools/check_s7.gd uses
## it to try the art P-06 has not drawn yet, and to pin a missing file as missing.
static func provide(folder: String, file_name: String, texture: Texture2D) -> void:
	_strips["res://assets/%s/%s.png" % [folder, file_name]] = texture


## Forgets what `provide()` or an earlier look-up left for the file, so the next `strip()` looks in the repo again.
static func withdraw(folder: String, file_name: String) -> void:
	_strips.erase("res://assets/%s/%s.png" % [folder, file_name])


## The first of `names` (file names without folder and extension) that exists, or null.
static func first_strip(folder: String, names: Array[String]) -> Texture2D:
	for file_name in names:
		var texture := strip(folder, file_name)
		if texture != null:
			return texture
	return null


## A boss strip. P-06's forge writes `spr_<type>_<id>_<anim>.png` and the asset ids are `boss_beige` ..., so the file is
## `spr_boss_boss_beige_idle.png`; the shorter `spr_boss_beige_idle.png` is read too, in case P-06 drops the doubled word.
static func boss_strip(boss_id: String, anim: String) -> Texture2D:
	return first_strip("foes", ["spr_boss_boss_%s_%s" % [boss_id, anim], "spr_boss_%s_%s" % [boss_id, anim]])


## A tile strip of 16x16 frames: `tile_<id>_<anim>.png` (a tile with several animations) or `tile_<id>.png` (one animation).
static func tile_strip(tile_id: String, anim := "") -> Texture2D:
	var names: Array[String] = []
	if not anim.is_empty():
		names.append("tile_%s_%s" % [tile_id, anim])
	names.append("tile_" + tile_id)
	return first_strip("tiles", names)


## The stage tileset sheet `ts_<tileset>.png` (the `tileset` column of data/stages.csv), or null.
static func tileset(tileset_id: String) -> Texture2D:
	return strip("tiles", "ts_" + tileset_id)


## True when slot `slot` of `sheet` has any pixel: P-06 pads the slots it has not drawn with transparent cells.
static func slot_drawn(sheet: Texture2D, slot: int) -> bool:
	var key := sheet.resource_path if not sheet.resource_path.is_empty() else str(sheet.get_instance_id())
	if not _drawn_slots.has(key):
		var cells := PackedByteArray()
		var image := sheet.get_image()
		var columns := maxi(sheet.get_width() / TILE, 1)
		for cell in columns * maxi(sheet.get_height() / TILE, 1):
			var used := image == null  # a sheet the engine cannot read back is taken as drawn
			if image != null:
				var area := image.get_region(Rect2i((cell % columns) * TILE, (cell / columns) * TILE, TILE, TILE))
				used = not area.is_invisible()
			cells.append(1 if used else 0)
		_drawn_slots[key] = cells
	var cells := _drawn_slots[key]
	return slot >= 0 and slot < cells.size() and cells[slot] == 1


## Where a tile piece comes from: "sheet" (the slot is drawn in the stage's tileset), "strip" (the file
## `tile_<tile_id>[_<anim>].png` is in the repo) or "" (neither: the caller draws its own).
static func piece_source(sheet: Texture2D, slot: int, tile_id: String, anim: String) -> String:
	if sheet != null and slot_drawn(sheet, slot):
		return "sheet"
	return "strip" if tile_strip(tile_id, anim) != null else ""


## One tile piece, from the tileset slot or else from the strip (frame `frame`). False when neither is drawn yet.
static func draw_piece(ci: CanvasItem, sheet: Texture2D, slot: int, at: Vector2, tile_id: String, anim: String, frame: int) -> bool:
	var source := piece_source(sheet, slot, tile_id, anim)
	if source == "sheet":
		var columns := maxi(sheet.get_width() / TILE, 1)
		ci.draw_texture_rect_region(sheet, Rect2(at, Vector2(TILE, TILE)), Rect2((slot % columns) * TILE, (slot / columns) * TILE, TILE, TILE))
		return true
	if source.is_empty():
		return false
	draw_frame(ci, tile_strip(tile_id, anim), frame, at + Vector2(TILE * 0.5, TILE))
	return true


## Frame `index` of a strip of square frames, drawn with its bottom middle on `at`; `flip` mirrors it around that point.
static func draw_frame(ci: CanvasItem, texture: Texture2D, index: int, at: Vector2, flip := false) -> void:
	var size := texture.get_height()
	var frames := maxi(texture.get_width() / size, 1)
	var dest := Rect2(at.x - size * 0.5, at.y - size, size, size)
	if flip:
		ci.draw_set_transform(Vector2(at.x * 2.0, 0.0), 0.0, Vector2(-1.0, 1.0))
	ci.draw_texture_rect_region(texture, dest, Rect2((index % frames) * size, 0, size, size))
	if flip:
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ---- tiles ----

## The backdrop of the whole stage: a steel wall with panel seams and one thin accent band.
static func draw_backdrop(ci: CanvasItem, size: Vector2, accent: Color) -> void:
	ci.draw_rect(Rect2(0, -4, size.x, size.y + 8), Palette.STEEL)
	for x in range(0, int(size.x), 64):
		ci.draw_rect(Rect2(x, -4, 1, size.y + 8), Palette.DUSK)
		ci.draw_rect(Rect2(x + 32, 40, 1, 48), Palette.DUSK)
	ci.draw_rect(Rect2(0, 28, size.x, 4), accent)
	ci.draw_rect(Rect2(0, 32, size.x, 1), Palette.DUSK)


## A ground tile; `mask` is which neighbours are solid (N 1, E 2, S 4, W 8), as in the overworld walls.
static func draw_ground(ci: CanvasItem, at: Vector2, mask: int, accent: Color, sheet: Texture2D = null) -> void:
	if draw_piece(ci, sheet, SLOT_GROUND + mask, at, "st_ground", "", mask):
		return
	ci.draw_rect(Rect2(at, Vector2(TILE, TILE)), Palette.DUSK)
	if mask & 1 == 0:
		ci.draw_rect(Rect2(at.x, at.y, TILE, 1), INK)
		ci.draw_rect(Rect2(at.x, at.y + 1, TILE, 2), Palette.MIST)
		ci.draw_rect(Rect2(at.x, at.y + 3, TILE, 1), Palette.STEEL)
	if mask & 4 == 0:
		ci.draw_rect(Rect2(at.x, at.y + TILE - 2, TILE, 2), INK)
	if mask & 2 == 0:
		ci.draw_rect(Rect2(at.x + TILE - 1, at.y, 1, TILE), INK)
	if mask & 8 == 0:
		ci.draw_rect(Rect2(at.x, at.y, 1, TILE), INK)
	ci.draw_rect(Rect2(at.x + 3, at.y + 6, 1, 1), accent)
	ci.draw_rect(Rect2(at.x + 11, at.y + 10, 1, 1), accent)


## A one-way plate; `piece` is 0 for the left end (also a lone plate), 1 for the middle and 2 for the right end.
static func draw_one_way(ci: CanvasItem, at: Vector2, accent: Color, piece := 1, sheet: Texture2D = null) -> void:
	if draw_piece(ci, sheet, SLOT_ONE_WAY + piece, at, "st_oneway", ["l", "m", "r"][piece], 0):
		return
	ci.draw_rect(Rect2(at.x, at.y, TILE, 6), INK)
	ci.draw_rect(Rect2(at.x, at.y + 1, TILE, 3), Palette.MIST)
	ci.draw_rect(Rect2(at.x + 2, at.y + 2, 1, 1), accent)
	ci.draw_rect(Rect2(at.x + 13, at.y + 2, 1, 1), accent)


static func draw_spike(ci: CanvasItem, at: Vector2, sheet: Texture2D = null) -> void:
	if draw_piece(ci, sheet, SLOT_SPIKE, at, "st_spike", "", 0):
		return
	ci.draw_rect(Rect2(at.x, at.y + 12, TILE, 4), INK)
	for i in 3:
		var x := at.x + 1 + i * 5
		ci.draw_colored_polygon(PackedVector2Array([Vector2(x, at.y + 12), Vector2(x + 2.5, at.y + 5), Vector2(x + 5, at.y + 12)]), Palette.MIST)
		ci.draw_rect(Rect2(x + 1.5, at.y + 5, 2, 2), Palette.RED)


static func draw_checkpoint(ci: CanvasItem, at: Vector2, active: bool, t: float, sheet: Texture2D = null) -> void:
	var frame := int(t * 4.0) % 2
	if draw_piece(ci, sheet, SLOT_CHECKPOINT + (2 if active else 0) + frame, at, "st_checkpoint", "active" if active else "idle", frame):
		return
	ci.draw_rect(Rect2(at.x + 3, at.y + 1, 2, 15), INK)
	ci.draw_rect(Rect2(at.x + 4, at.y + 1, 1, 15), Palette.MIST)
	var wave := int(t * 6.0) % 2 if active else 0
	var flag := Palette.GOLD if active else Palette.STEEL
	ci.draw_rect(Rect2(at.x + 5, at.y + 1, 9 + wave, 7), INK)
	ci.draw_rect(Rect2(at.x + 5, at.y + 2, 8 + wave, 5), flag)
	ci.draw_rect(Rect2(at.x + 6, at.y + 3, 3, 1), Palette.PAPER)


static func draw_exit(ci: CanvasItem, at: Vector2, open: bool, t: float, sheet: Texture2D = null) -> void:
	if draw_piece(ci, sheet, SLOT_EXIT + (1 if open else 0), at, "st_exit", "", 1 if open else 0):
		return
	ci.draw_rect(Rect2(at.x + 1, at.y - 8, 14, 24), INK)
	ci.draw_rect(Rect2(at.x + 2, at.y - 7, 12, 23), Palette.LIME if open else Palette.MAROON)
	ci.draw_rect(Rect2(at.x + 4, at.y - 5, 8, 21), Palette.INK if open else Palette.DUSK)
	if open:
		var nudge := int(t * 4.0) % 2
		ci.draw_rect(Rect2(at.x + 5 + nudge, at.y + 3, 5, 2), Palette.LIME)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(at.x + 10 + nudge, at.y), Vector2(at.x + 13 + nudge, at.y + 4), Vector2(at.x + 10 + nudge, at.y + 8)]), Palette.LIME)


static func draw_emitter(ci: CanvasItem, at: Vector2, accent: Color) -> void:
	draw_ground(ci, at, 14, accent)
	ci.draw_rect(Rect2(at.x + 3, at.y + 1, 10, 3), INK)
	ci.draw_rect(Rect2(at.x + 4, at.y + 2, 8, 1), Palette.ORANGE)


static func draw_fire(ci: CanvasItem, at: Vector2, t: float) -> void:
	var flame := strip("fx", "spr_fx_fire_flame")
	if flame != null:
		draw_frame(ci, flame, int(t * 8.0) % 4, Vector2(at.x + TILE * 0.5, at.y + TILE))
		return
	var f := int(t * 8.0) % 4
	var h := 11 + (f % 2) * 2
	ci.draw_colored_polygon(PackedVector2Array([Vector2(at.x + 2, at.y + 16), Vector2(at.x + 4 + f % 2, at.y + 16 - h), Vector2(at.x + 8, at.y + 16 - h + 4), Vector2(at.x + 11 - f % 2, at.y + 16 - h), Vector2(at.x + 14, at.y + 16)]), INK)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(at.x + 3, at.y + 15), Vector2(at.x + 5 + f % 2, at.y + 16 - h + 2), Vector2(at.x + 8, at.y + 16 - h + 6), Vector2(at.x + 10 - f % 2, at.y + 16 - h + 2), Vector2(at.x + 13, at.y + 15)]), Palette.ORANGE)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(at.x + 5, at.y + 15), Vector2(at.x + 8, at.y + 16 - h + 6), Vector2(at.x + 11, at.y + 15)]), Palette.GOLD)


## The air of a heat-shimmer tile: dither lines that wave.
static func draw_shimmer(ci: CanvasItem, at: Vector2, t: float) -> void:
	var wave := strip("fx", "spr_fx_heat_shimmer_wave")
	if wave != null:
		draw_frame(ci, wave, int(t * 6.0) % 4, Vector2(at.x + TILE * 0.5, at.y + TILE))
		return
	var shift := int(t * 6.0) % 4
	for row in 4:
		var y := at.y + row * 4 + 1
		for x in range(0, TILE, 4):
			var off := (shift + row) % 4
			ci.draw_rect(Rect2(at.x + (x + off) % TILE, y, 2, 1), Palette.ORANGE)


## The steam jet's emitter tile (`st_steam_jet`): `off` shut, `warn` puffing (2 frames) or `on` (4 frames), for `state` 0, 1 or 2.
## False while P-06 has not drawn it; the static emitter and the code plume stand in.
static func draw_vent(ci: CanvasItem, at: Vector2, state: int, t: float) -> bool:
	var anim: String = ["off", "warn", "on"][clampi(state, 0, 2)]
	var texture := tile_strip("st_steam_jet", anim)
	if texture == null:
		return false
	draw_frame(ci, texture, int(t * (8.0 if state == 1 else 12.0)) % maxi(texture.get_width() / texture.get_height(), 1), at + Vector2(TILE * 0.5, TILE))
	return true


static func has_vent() -> bool:
	return tile_strip("st_steam_jet", "off") != null


static func draw_steam(ci: CanvasItem, rect: Rect2, state: int, t: float) -> void:
	## state 1 = warning puffs, 2 = full plume
	if state == 1:
		var puff := int(t * 8.0) % 2
		ci.draw_rect(Rect2(rect.position.x + 5, rect.end.y - 4 - puff, 6, 3), Palette.MIST)
		return
	var segment := 4.0
	var y := rect.end.y
	var i := 0
	while y > rect.position.y:
		var width := 8.0 + float((i + int(t * 10.0)) % 3) * 2.0
		ci.draw_rect(Rect2(rect.position.x + (rect.size.x - width) * 0.5, y - segment, width, segment), Palette.PAPER if i % 2 == 0 else Palette.MIST)
		y -= segment
		i += 1


static func draw_platform(ci: CanvasItem, rect: Rect2, t: float) -> void:
	var left := tile_strip("st_moving_platform", "l")
	var middle := tile_strip("st_moving_platform", "m")
	var right := tile_strip("st_moving_platform", "r")
	if left != null and middle != null and right != null:
		var pieces := maxi(int(rect.size.x / TILE), 1)
		for i in pieces:
			var texture := left if i == 0 else (right if i == pieces - 1 else middle)
			draw_frame(ci, texture, 0, rect.position + Vector2(i * TILE + TILE * 0.5, TILE))
		return
	ci.draw_rect(Rect2(rect.position, Vector2(rect.size.x, 8)), INK)
	ci.draw_rect(Rect2(rect.position.x + 1, rect.position.y + 1, rect.size.x - 2, 3), Palette.MIST)
	ci.draw_rect(Rect2(rect.position.x + 1, rect.position.y + 4, rect.size.x - 2, 3), Palette.STEEL)
	var spin := int(t * 6.0) % 2
	for i in int(rect.size.x / TILE):
		var cx := rect.position.x + i * TILE + 8
		ci.draw_rect(Rect2(cx - 2, rect.position.y + 8, 4, 2), INK)
		ci.draw_rect(Rect2(cx - 1 + spin, rect.position.y + 8, 1, 1), Palette.GOLD)


static func draw_coin(ci: CanvasItem, at: Vector2, t: float, bait := false) -> void:
	var strip_texture: Texture2D = tile_strip("st_undvik_coin") if bait else strip("items", "spr_like_likes_coin_spin")
	if strip_texture != null:
		draw_frame(ci, strip_texture, int(t * 8.0) % 4, Vector2(at.x + 8, at.y + 16))
		return
	var frame := int(t * 8.0) % 4
	var half: float = [6.0, 4.5, 1.5, 4.5][frame]
	var rim := Palette.MAROON if bait else Palette.ORANGE
	var face := Palette.RED if bait else Palette.GOLD
	var c := Vector2(at.x + 8, at.y + 8)
	ci.draw_rect(Rect2(c.x - half - 1, c.y - 7, half * 2.0 + 2.0, 14), INK)
	ci.draw_rect(Rect2(c.x - half, c.y - 6, half * 2.0, 12), rim)
	if half > 3.0:
		ci.draw_rect(Rect2(c.x - half + 1.5, c.y - 5, half * 2.0 - 3.0, 10), face)
		ci.draw_rect(Rect2(c.x - 1, c.y - 3 + (4 if bait else 0), 2, 4), Palette.PAPER)


# ---- people ----

## A simple person-shaped sprite: ink outline, a head colour, a body colour and an eye colour. `step` swings the legs.
static func draw_person(ci: CanvasItem, at: Vector2, flip: bool, body: Color, head: Color, step: int, lift := 0.0) -> void:
	var dir := -1.0 if flip else 1.0
	var y := at.y - lift
	ci.draw_rect(Rect2(at.x - 5, y - 15, 10, 8), INK)
	ci.draw_rect(Rect2(at.x - 4, y - 14, 8, 6), head)
	ci.draw_rect(Rect2(at.x + 1 * dir - 1, y - 12, 2, 2), Palette.PAPER)
	ci.draw_rect(Rect2(at.x + 2 * dir - 1, y - 11, 1, 1), INK)
	ci.draw_rect(Rect2(at.x - 5, y - 8, 10, 6), INK)
	ci.draw_rect(Rect2(at.x - 4, y - 8, 8, 5), body)
	var left := 2 if step % 2 == 0 else -1
	ci.draw_rect(Rect2(at.x - 4 + left, y - 3, 3, 3), INK)
	ci.draw_rect(Rect2(at.x + 1 - left, y - 3, 3, 3), INK)


## The mascot in profile (docs/ART-BIBLE.md section 4, `swec_side`): a bald dome, round glasses, a tie that streams back
## when he runs. `pose` is idle, run, jump, fall, stomp or hurt; `frame` counts the run cycle.
static func draw_swec(ci: CanvasItem, at: Vector2, pose: String, frame: int, flip: bool) -> void:
	var texture := strip("characters", "spr_player_swec_side_" + pose)
	if texture != null:
		draw_frame(ci, texture, frame, at, flip)
		return
	if flip:
		ci.draw_set_transform(Vector2(at.x * 2.0, 0.0), 0.0, Vector2(-1.0, 1.0))
	var y := at.y
	var bob := 1 if pose == "run" and frame % 2 == 1 else 0
	# legs
	var legs := Palette.DUSK
	match pose:
		"run":
			var spread: int = [3, 1, -2, 1][frame % 4]
			ci.draw_rect(Rect2(at.x - 5 + spread, y - 3, 4, 3), INK)
			ci.draw_rect(Rect2(at.x + 1 - spread, y - 3, 4, 3), INK)
			ci.draw_rect(Rect2(at.x - 4 + spread, y - 3, 2, 2), legs)
			ci.draw_rect(Rect2(at.x + 2 - spread, y - 3, 2, 2), legs)
		"jump":
			ci.draw_rect(Rect2(at.x - 4, y - 5, 8, 4), INK)
			ci.draw_rect(Rect2(at.x - 3, y - 4, 6, 2), legs)
		"stomp":
			ci.draw_rect(Rect2(at.x - 3, y - 6, 6, 6), INK)
			ci.draw_rect(Rect2(at.x - 2, y - 5, 4, 4), legs)
		_:
			ci.draw_rect(Rect2(at.x - 5, y - 3, 4, 3), INK)
			ci.draw_rect(Rect2(at.x + 1, y - 3, 4, 3), INK)
			ci.draw_rect(Rect2(at.x - 4, y - 3, 2, 2), legs)
			ci.draw_rect(Rect2(at.x + 2, y - 3, 2, 2), legs)
	# body and tie
	var top := y - 9 - bob
	ci.draw_rect(Rect2(at.x - 5, top, 10, 7), INK)
	ci.draw_rect(Rect2(at.x - 4, top + 1, 8, 5), Palette.MIST)
	var tie_back := 2 if pose == "run" else (-1 if pose == "fall" else 0)
	ci.draw_rect(Rect2(at.x + 1 - tie_back, top + 1, 2, 5), Palette.STEEL)
	if tie_back != 0:
		ci.draw_rect(Rect2(at.x - 1 - tie_back, top + 2, 2, 2), Palette.STEEL)
	# head
	var head := top - 7
	ci.draw_rect(Rect2(at.x - 5, head, 10, 8), INK)
	ci.draw_rect(Rect2(at.x - 4, head + 1, 8, 6), Palette.SAND)
	ci.draw_rect(Rect2(at.x - 4, head + 1, 3, 1), INK)  # the one tuft at the back
	ci.draw_rect(Rect2(at.x + 1, head + 2, 4, 4), INK)  # round glasses
	ci.draw_rect(Rect2(at.x + 2, head + 3, 2, 2), Palette.PAPER)
	if pose == "hurt":
		ci.draw_rect(Rect2(at.x + 2, head + 6, 2, 1), INK)
	if flip:
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The red exclamation mark that comes before every enemy action (`intent_marker`), above a head at `at`.
static func draw_alert(ci: CanvasItem, at: Vector2, t: float) -> void:
	var y := at.y - (int(t * 12.0) % 2)
	ci.draw_rect(Rect2(at.x - 2, y - 9, 4, 8), INK)
	ci.draw_rect(Rect2(at.x - 1, y - 8, 2, 5), Palette.RED)
	ci.draw_rect(Rect2(at.x - 1, y - 2, 2, 2), Palette.RED)


## What a stomped enemy or a popped capacitor leaves for a moment: its `hurt` or `popped` frame, flickering out. It is not an
## actor (it touches nothing and the stage does not tick it), so a respawn does not have to know it.
class Ghost extends Node2D:
	var texture: Texture2D
	var frame := 0
	var flip := false
	var _left := 0.0

	func _init() -> void:
		_left = Game.const_float("ST_HURT_FRAME_SEC")

	func _process(delta: float) -> void:
		_left -= delta
		if _left <= 0.0:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		if _left < Game.const_float("ST_HURT_FRAME_SEC") * 0.5 and int(_left * 30.0) % 2 == 0:
			return  # the flicker
		StageArt.draw_frame(self, texture, frame, Vector2.ZERO, flip)


## Puts a `Ghost` of `texture` (frame `frame`, feet at `at`) in the stage; nothing happens when the file is not drawn yet.
static func leave_ghost(stage: Stage, texture: Texture2D, frame: int, at: Vector2, flip := false) -> Ghost:
	if texture == null:
		return null
	var ghost := Ghost.new()
	ghost.texture = texture
	ghost.frame = frame
	ghost.flip = flip
	ghost.position = at
	stage.add_effect(ghost)
	return ghost
