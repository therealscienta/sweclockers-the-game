# res://scripts/modes/doom_view.gd
class_name DoomView
extends Node2D
## Fridge Doom (docs/GDD-tech.md section 36): the 3D view of a `DoomSim` on Kylskåpet's door screen, W by H pixels from this
## node's position, drawn 1:1 so its pixels are as big as the rest of the game's. One ray per screen column finds the wall
## (`DoomSim.cast`), and the wall is one textured slice a column, cut from one atlas: one texture on one canvas item, so the
## renderer batches every slice (a separate `draw_rect` costs in the web build). Floor and ceiling are two flat colours, as in
## 1992. A wall that faces north or south, or stands MD_DARK_CELLS away or more, takes the atlas's dark row: the same pixels one
## step down the palette's ramps (`CastShadow.SHADE_OF`), so no colour outside the palette is ever drawn. A door rises into
## the ceiling and a secret wall sinks into the floor, drawn over what stands behind them. Foes, pickups, shots and the
## short puffs of a hit or a kill are billboards, drawn far to near and clipped column by column against the walls' depth;
## a run of columns that shows is one draw. The weapon stands at the bottom of the screen and bobs as the player walks.

const W := 192
const H := 108
const TEX := 16
const CEILING := Palette.DUSK
const FLOOR := Palette.SLATE
const FX_SHEETS := {
	&"hit": "res://assets/fx/spr_fx_hit_spark_burst.png",
	&"kill": "res://assets/fx/spr_fx_poof_poof.png",
	&"splat": "res://assets/fx/spr_fx_hit_spark_burst.png",
}
const FX_SEC := 0.3
## Stand-in until the forge draws Isbitskanonen (PR 2): the Orkan cooler, three times its size.
const WEAPON_SHEET := "res://assets/items/spr_item_cool_orkan_icon.png"
const WEAPON_SCALE := 3
const FLASH_SHEET := "res://assets/fx/spr_fx_hit_spark_burst.png"
const RECOIL_SEC := 0.12

var sim: DoomSim
## The focal length in pixels: a thing one cell tall at one cell's distance is this many pixels tall.
var focal := 1.0
var dark_cells := 7.0
## Short puffs at a place in the world: {pos, kind, age}.
var puffs: Array[Dictionary] = []

var _atlas: Texture2D
var _slot: Dictionary[String, int] = {}
var _sheets: Dictionary[String, Texture2D] = {}
var _depth := PackedFloat32Array()


func setup(page_sim: DoomSim, const_float: Callable) -> void:
	sim = page_sim
	focal = (W / 2.0) / tan(deg_to_rad(float(const_float.call("MD_FOV_DEG"))) / 2.0)
	dark_cells = float(const_float.call("MD_DARK_CELLS"))
	_depth.resize(W)
	_build_atlas()


func add_puff(at: Vector2, kind: StringName) -> void:
	puffs.append({"pos": at, "kind": kind, "age": 0.0})


func _process(delta: float) -> void:
	for puff: Dictionary in puffs:
		puff.age += delta
	puffs = puffs.filter(func(p: Dictionary) -> bool: return p.age < FX_SEC)
	queue_redraw()


func _draw() -> void:
	if sim == null:
		return
	draw_rect(Rect2(0, 0, W, H / 2.0), CEILING)
	draw_rect(Rect2(0, H / 2.0, W, H / 2.0), FLOOR)
	var d := sim.dir()
	var p := sim.plane()
	for x in W:
		var ray := d + p * (2.0 * (x + 0.5) / W - 1.0)
		var hit := sim.cast(sim.pos, ray)
		var depth: float = hit.dist
		if is_finite(depth):
			_slice(x, hit)
		var partials: Array = hit.partials
		for i in range(partials.size() - 1, -1, -1):  # far to near, over the wall behind
			_slice(x, partials[i])
			depth = minf(depth, float(partials[i].dist))
		_depth[x] = depth
	_draw_billboards(d, p)
	_draw_weapon()


## One wall slice: column `x` of the wall `hit`, a door risen or a secret sunk by its `open`, clipped to the screen.
func _slice(x: int, hit: Dictionary) -> void:
	if _atlas == null:
		return
	var dist := maxf(float(hit.dist), 0.0001)
	var tall := focal / dist
	var y0 := H / 2.0 - tall / 2.0
	var y1 := y0 + tall
	var v0 := 0.0
	var v1 := 1.0
	var open := float(hit.open)
	if open > 0.0:
		if hit.kind == "secret":  # sinks: its top comes down, and the texture with it
			y0 += open * tall
			v1 = 1.0 - open
		else:  # rises: its foot goes up, and the texture with it
			y1 -= open * tall
			v0 = open
	var top := maxf(y0, 0.0)
	var bottom := minf(y1, H)
	if bottom <= top:
		return
	var scale := (v1 - v0) / (y1 - y0)
	var u := clampi(int(float(hit.u) * TEX), 0, TEX - 1)
	var row := TEX if hit.side == 1 or dist >= dark_cells else 0
	var src := Rect2(_slot.get(String(hit.glyph), 0) * TEX + u, row + (v0 + (top - y0) * scale) * TEX, 1, (bottom - top) * scale * TEX)
	draw_texture_rect_region(_atlas, Rect2(x, top, 1, bottom - top), src)


func _draw_billboards(d: Vector2, p: Vector2) -> void:
	var items: Array[Dictionary] = []
	for pickup: Dictionary in sim.pickups:
		if not pickup.taken:
			items.append({"pos": pickup.pos, "sheet": String(pickup.row.sprite), "frames": 1, "frame": 0, "scale": float(pickup.row.scale), "lift": 0.0})
	for foe: Dictionary in sim.foes:
		if foe.state == &"dead":
			continue
		var row: Dictionary = foe.row
		var sheet := String(row.sprite)
		var frames := int(row.frames)
		var frame := int(float(foe.anim) * 2.0) % maxi(frames, 1)
		if foe.hurt > 0.0:
			sheet = sheet.replace("_idle", "_hurt")
			frames = 1
			frame = 0
		items.append({"pos": foe.pos, "sheet": sheet, "frames": frames, "frame": frame, "scale": float(row.scale), "lift": 0.0})
	for shot: Dictionary in sim.shots:
		items.append({"pos": shot.pos, "sheet": String(shot.sprite), "frames": 1, "frame": 0, "scale": 0.22, "lift": 0.4})
	for puff: Dictionary in puffs:
		var sheet: String = FX_SHEETS.get(puff.kind, FX_SHEETS[&"hit"])
		var tex := _sheet(sheet)
		var frames := maxi(tex.get_width() / maxi(tex.get_height(), 1), 1) if tex != null else 1
		items.append({"pos": puff.pos, "sheet": sheet, "frames": frames, "frame": mini(int(float(puff.age) / FX_SEC * frames), frames - 1), "scale": 0.4, "lift": 0.3})
	var inv := 1.0 / (p.x * d.y - d.x * p.y)
	for item: Dictionary in items:
		var rel: Vector2 = item.pos - sim.pos
		item["tx"] = inv * (d.y * rel.x - d.x * rel.y)
		item["ty"] = inv * (-p.y * rel.x + p.x * rel.y)
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.ty > b.ty)
	for item: Dictionary in items:
		if item.ty > 0.1:
			_billboard(item)


## A billboard standing on the floor (lifted by `lift` of a cell), `scale` of a cell tall, its columns clipped by the walls.
func _billboard(item: Dictionary) -> void:
	var tex := _sheet(String(item.sheet))
	if tex == null:
		return
	var ty: float = item.ty
	var cell_px := focal / ty
	var frames := maxi(int(item.frames), 1)
	var frame_w := tex.get_width() / frames
	var frame_h := tex.get_height()
	var tall := cell_px * float(item.scale)
	var wide := tall * frame_w / frame_h
	var mid_x := W / 2.0 * (1.0 + float(item.tx) / ty)
	var foot := H / 2.0 + cell_px / 2.0 - float(item.lift) * cell_px
	var left := mid_x - wide / 2.0
	var x0 := maxi(floori(left), 0)
	var x1 := mini(ceili(left + wide), W)
	var run_start := -1
	for x in range(x0, x1 + 1):
		var shows := x < x1 and ty < _depth[x]
		if shows and run_start < 0:
			run_start = x
		elif not shows and run_start >= 0:
			var u0 := (run_start - left) / wide
			var u1 := (x - left) / wide
			var src := Rect2(int(item.frame) * frame_w + u0 * frame_w, 0, (u1 - u0) * frame_w, frame_h)
			var top := foot - tall
			var clip_top := maxf(top, 0.0)
			var clip_bottom := minf(foot, H)
			if clip_bottom > clip_top:
				src.position.y = (clip_top - top) / tall * frame_h
				src.size.y = (clip_bottom - clip_top) / tall * frame_h
				draw_texture_rect_region(tex, Rect2(run_start, clip_top, x - run_start, clip_bottom - clip_top), src)
			run_start = -1


## Isbitskanonen at the bottom of the screen: it bobs with the steps and kicks down with a spark on a shot.
func _draw_weapon() -> void:
	var tex := _sheet(WEAPON_SHEET)
	if tex == null:
		return
	var size := Vector2(tex.get_width(), tex.get_height()) * WEAPON_SCALE
	var bob := Vector2(roundf(sin(sim.walked * 4.0) * 3.0), roundf(absf(cos(sim.walked * 4.0)) * 2.0))
	var kick := Vector2(0, 4) if sim.since_fire < RECOIL_SEC else Vector2.ZERO
	var at := Vector2(roundf((W - size.x) / 2.0), H - size.y + 6) + bob + kick
	draw_texture_rect(tex, Rect2(at, size), false)
	if sim.since_fire < RECOIL_SEC:
		var flash := _sheet(FLASH_SHEET)
		if flash != null:
			var fw := flash.get_width() / maxi(flash.get_width() / maxi(flash.get_height(), 1), 1)
			draw_texture_rect_region(flash, Rect2(at + Vector2((size.x - fw) / 2.0, -flash.get_height() / 2.0), Vector2(fw, flash.get_height())), Rect2(0, 0, fw, flash.get_height()))


func _sheet(path: String) -> Texture2D:
	if not _sheets.has(path):
		_sheets[path] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _sheets[path]


## The wall atlas: a TEX-wide column for each glyph of doom_walls.csv, the light row on top and the dark row below. Each cell is
## laid on ink first, so a transparent pixel of a stand-in tile shows ink and never the ceiling.
func _build_atlas() -> void:
	var walls := DoomMap.walls()
	var atlas := Image.create_empty(TEX * maxi(walls.size(), 1), TEX * 2, false, Image.FORMAT_RGBA8)
	atlas.fill(Palette.INK)
	var column := 0
	for glyph: String in walls:
		var row: Dictionary = walls[glyph]
		_slot[glyph] = column
		var source := _sheet(String(row.file))
		var image := source.get_image() if source != null else null
		if image != null and not image.is_empty():
			if image.is_compressed():
				image.decompress()
			image.convert(Image.FORMAT_RGBA8)
			var cell := image.get_region(Rect2i(int(row.col) * TEX, int(row.row) * TEX, TEX, TEX))
			for y in TEX:
				for x in TEX:
					var c := cell.get_pixel(x, y)
					if c.a < 0.5:
						continue
					atlas.set_pixel(column * TEX + x, y, c)
					atlas.set_pixel(column * TEX + x, TEX + y, Palette.ALL[CastShadow.SHADE_OF[_palette_index(c)]])
		column += 1
	_atlas = ImageTexture.create_from_image(atlas)


static func _palette_index(c: Color) -> int:
	var best := 0
	var best_d := INF
	for i in Palette.ALL.size():
		var p := Palette.ALL[i]
		var dist := (p.r - c.r) ** 2 + (p.g - c.g) ** 2 + (p.b - c.b) ** 2
		if dist < best_d:
			best_d = dist
			best = i
	return best
