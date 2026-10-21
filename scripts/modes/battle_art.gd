# res://scripts/modes/battle_art.gd
class_name BattleArt
extends RefCounted
## The battle screen's textures by their Art Bible file names. A part that P-06 has not drawn yet (a foe, a backdrop, the
## plate nine-slices, the FOCUS pips, the effects) falls back to the nearest drawn one or to a code-drawn stand-in in the
## same size, so the real PNG replaces it with no code change (the same rule as `Art` for the overworld).

const BACKDROPS: Dictionary[String, String] = {
	"S": "forum", "M": "forum", "F": "forum", "D": "stationara", "G": "hardware", "K": "hardware", "O": "ovriga",
}
## Stand-in colours for a foe that is not drawn yet: [body, trim].
const FOE_COLORS: Dictionary[String, Array] = {
	"troll_whiner": [Palette.STEEL, Palette.SKY], "bot_scalper": [Palette.BROWN, Palette.GOLD], "fan_nvidja": [Palette.FOREST, Palette.LIME],
}
const AWARD_FILES: Dictionary[String, String] = {
	"toppklass": "toppklass", "utmarkt": "utmarkt", "bra": "bra_produkt", "missar": "missar_malet", "undvik": "undvik",
}

## The order the dither of `page_dim` fills a 4x4 tile in (a Bayer matrix).
const BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

static var _cache: Dictionary[String, Texture2D] = {}
static var _styles: Dictionary[String, StyleBox] = {}


## The 320x180 backdrop of an area, the forum thread when that area's is not drawn yet.
static func backdrop(area: String) -> Texture2D:
	var path := "res://assets/backdrops/bg_battle_%s.png" % BACKDROPS.get(area, "forum")
	if not ResourceLoader.exists(path):
		path = "res://assets/backdrops/bg_battle_forum.png"
	return _load(path)


## A boss page's own 320x180 backdrop, `bg_battle_<boss>_p<page>.png` (`boss_gpu` page 2 is `bg_battle_gpu_p2.png`). Null when it is not
## drawn, and the page then keeps its area's backdrop under `page_dim`.
static func page_backdrop(enemy_id: String, page: int) -> Texture2D:
	var path := "res://assets/backdrops/bg_battle_%s_p%d.png" % [enemy_id.trim_prefix("boss_"), page]
	return _load(path) if ResourceLoader.exists(path) else null


## The dither over a backdrop on a boss's page `page`: a 4x4 tile of INK pixels on a Bayer pattern that the scene tiles over the screen
## (page 2 a quarter dark, page 3 half: `step` sixteenths of the pixels for each page after the first, `BB_PAGE_DIM`, at most half). Null on
## page 1. The step comes from the caller because a `--script` check that loads this class compiles it before the autoloads exist.
static func page_dim(page: int, step: int) -> Texture2D:
	var level := mini((page - 1) * step, 8)
	if level <= 0:
		return null
	var key := "dim:%d" % level
	if not _cache.has(key):
		var image := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
		for i in 16:
			var x := i % 4
			var y := i / 4
			if BAYER[y * 4 + x] < level:
				image.set_pixel(x, y, Palette.INK)
		_cache[key] = ImageTexture.create_from_image(image)
	return _cache[key]


## The side of one frame of a strip of square frames: its height (64 for a battle sprite, 32 for the old 32x32 art).
static func frame_size(texture: Texture2D) -> int:
	return texture.get_height()


## A foe's idle strip (two 64x64 frames) or its hurt frame (64x64). Always returns something (a code-drawn 32x32 stand-in
## when the PNG is missing).
static func foe(enemy_id: String, hurt := false) -> Texture2D:
	if enemy_id.begins_with("boss_"):
		var pose := boss_pose(enemy_id, "hurt" if hurt else "idle")
		if pose != null:
			return pose
	var path := "res://assets/foes/spr_enemy_%s_%s.png" % [enemy_id, "hurt" if hurt else "idle"]
	if ResourceLoader.exists(path):
		return _load(path)
	var key := "foe:%s:%s" % [enemy_id, hurt]
	if not _cache.has(key):
		_cache[key] = _foe_stand_in(enemy_id, hurt)
	return _cache[key]


## V12: the stage boss file each boss pose is scaled from until its 64x64 battle PNG (`spr_enemy_<id>_<pose>.png`, docs/GDD-bosses.md
## section 7) is drawn: pose -> the file name's last part in `spr_boss_<id>_<part>.png`. The 32x32 stage frames are scaled x2.
const STAGE_BOSS_POSES: Dictionary[String, Dictionary] = {
	"boss_beige": {"idle": "idle", "hurt": "hurt", "telegraph": "telegraph", "dazed": "dazed"},
	"boss_gpu": {"idle": "idle", "hurt": "hurt", "telegraph": "hot", "throttle": "throttle"},
	"boss_psu": {"idle": "idle", "hurt": "hurt", "telegraph": "lane", "core": "core"},
	"boss_troll": {"idle": "idle", "hurt": "hurt", "telegraph": "taunt"},
}


## A boss's strip for `pose` (`idle` two frames, the others one or two, `hurt` one), or null when the boss has no such pose.
static func boss_pose(enemy_id: String, pose: String) -> Texture2D:
	var path := "res://assets/foes/spr_enemy_%s_%s.png" % [enemy_id, pose]
	if ResourceLoader.exists(path):
		return _load(path)
	var part: String = (STAGE_BOSS_POSES.get(enemy_id, {}) as Dictionary).get(pose, "")
	var source := "res://assets/foes/spr_boss_%s_%s.png" % [enemy_id, part]
	if part.is_empty() or not ResourceLoader.exists(source):
		return null
	var key := "boss:%s:%s" % [enemy_id, pose]
	if not _cache.has(key):
		var image := (load(source) as Texture2D).get_image()
		if image.get_height() <= 32:
			image.resize(image.get_width() * 2, image.get_height() * 2, Image.INTERPOLATE_NEAREST)
		_cache[key] = ImageTexture.create_from_image(image)
	return _cache[key]


## The mascot's `idle` (two frames), `attack` or `hurt` (one frame), each 64x64.
static func player(anim: String) -> Texture2D:
	return _load("res://assets/characters/spr_player_swec_battle_%s.png" % anim)


## The Award icon of a result tier (`toppklass`, `utmarkt`, `bra`, `missar`, `undvik`), 16x16, or with `big` the 32x32 badge of
## the stage's clear card and the Marknad's purchase reveal (null while that one is not drawn).
static func award(tier: String, big := false) -> Texture2D:
	var file: String = AWARD_FILES.get(tier, "bra_produkt")
	if not big:
		return _load("res://assets/items/spr_award_%s_icon.png" % file)
	var path := "res://assets/items/spr_award_%s_big_icon.png" % file
	return _load(path) if ResourceLoader.exists(path) else null


## The effect strip `id` (`hit_spark` 4 frames, `poof` 5, `like_plus` 4, all 16x16; `miss_popup` 6 frames, 32x32), or null
## when it is not drawn yet.
static func fx(id: String) -> Texture2D:
	var file := {"hit_spark": "burst", "poof": "poof", "like_plus": "pop", "miss_popup": "miss"}.get(id, id) as String
	var path := "res://assets/fx/spr_fx_%s_%s.png" % [id, file]
	return _load(path) if ResourceLoader.exists(path) else null


## One FOCUS pip (8x8).
static func pip(full: bool) -> Texture2D:
	var path := "res://assets/ui/spr_ui_focus_pips_%s.png" % ("full" if full else "empty")
	if ResourceLoader.exists(path):
		return _load(path)
	var key := "pip:%s" % full
	if not _cache.has(key):
		var image := Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
		image.fill_rect(Rect2i(1, 1, 6, 6), Palette.INK)
		image.fill_rect(Rect2i(2, 2, 4, 4), Palette.SKY if full else Palette.DUSK)
		_cache[key] = ImageTexture.create_from_image(image)
	return _cache[key]


## One 8x8 cell of a boss's gauge in the enemy plate: `pip_full` and `pip_empty` (the boss pips), or `cap`, `cool`, `hot`, `throttle` and `empty`
## (GrillForce's heat meter). Null when it is not drawn, and the plate then keeps the words alone.
static func gauge_cell(id: String) -> Texture2D:
	var path := "res://assets/ui/spr_ui_boss_pips_%s.png" % id.trim_prefix("pip_") if id.begins_with("pip_") else "res://assets/ui/spr_ui_heat_meter_%s.png" % id
	return _load(path) if ResourceLoader.exists(path) else null


## A status icon (8x8) by id: `tilt`, `lagg`, `overclocked`, `reflect` or `blocked`. Null when it is not drawn yet, and the
## plate then shows the status as text alone.
static func status_icon(id: String) -> Texture2D:
	var path := "res://assets/ui/spr_ui_status_icons_%s.png" % id
	return _load(path) if ResourceLoader.exists(path) else null


## The red "!" over an enemy that is about to use a special move: two 8x8 frames.
static func marker() -> Texture2D:
	var path := "res://assets/ui/spr_ui_intent_marker_idle.png"
	if ResourceLoader.exists(path):
		return _load(path)
	if not _cache.has("marker"):
		var image := Image.create_empty(16, 8, false, Image.FORMAT_RGBA8)
		for frame in 2:
			var x := frame * 8
			image.fill_rect(Rect2i(x + 2, frame, 4, 5), Palette.INK)
			image.fill_rect(Rect2i(x + 3, frame, 2, 4), Palette.RED)
			image.fill_rect(Rect2i(x + 3, frame + 5, 2, 2), Palette.RED)
		_cache["marker"] = ImageTexture.create_from_image(image)
	return _cache["marker"]


## The 16x16 copy Spambotten adds (the stage sprite when it is drawn, an envelope until then).
static func spam_copy() -> Texture2D:
	if not _cache.has("spam_copy"):
		var image := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
		image.fill_rect(Rect2i(1, 3, 14, 10), Palette.INK)
		image.fill_rect(Rect2i(2, 4, 12, 8), Palette.PAPER)
		image.fill_rect(Rect2i(9, 5, 3, 3), Palette.RED)
		image.fill_rect(Rect2i(3, 9, 5, 1), Palette.MIST)
		_cache["spam_copy"] = ImageTexture.create_from_image(image)
	return _cache["spam_copy"]


## A nine-slice frame (margin 8): `box` (the dialogue box), `menu` (the box that takes input) or `plate` (name and HP).
## `menu` and `plate` use the dialogue box until their own nine-slices are drawn.
static func frame(kind: String) -> StyleBox:
	if not _styles.has(kind):
		var path := "res://assets/ui/spr_ui_battle_%s_nine.png" % kind
		if kind == "box" or not ResourceLoader.exists(path):
			path = "res://assets/ui/spr_ui_dialogue_box_nine.png"
		var style := StyleBoxTexture.new()
		style.texture = _load(path)
		style.texture_margin_left = 8
		style.texture_margin_top = 8
		style.texture_margin_right = 8
		style.texture_margin_bottom = 8
		_styles[kind] = style
	return _styles[kind]


## One 8x8 cell of the HP bar (`cap_l`, `cap_r`, `empty`, `fill_hi`, `fill_mid`, `fill_lo`), or null when it is not drawn yet.
static func hp_cell(name: String) -> Texture2D:
	var path := "res://assets/ui/spr_ui_hp_bar_%s.png" % name
	return _load(path) if ResourceLoader.exists(path) else null


static func _load(path: String) -> Texture2D:
	if not _cache.has(path):
		_cache[path] = load(path)
	return _cache[path]


## A 32x32 blob with an eye bar, two frames (idle) or one (hurt), for a foe that has no PNG yet.
static func _foe_stand_in(enemy_id: String, hurt: bool) -> Texture2D:
	var colors: Array = FOE_COLORS.get(enemy_id, [Palette.STEEL, Palette.MIST])
	var frames := 1 if hurt else 2
	var image := Image.create_empty(32 * frames, 32, false, Image.FORMAT_RGBA8)
	for frame in frames:
		var x := frame * 32
		var y := 1 - frame if not hurt else 0
		image.fill_rect(Rect2i(x + 7, y + 6, 18, 24), Palette.INK)
		image.fill_rect(Rect2i(x + 8, y + 7, 16, 22), colors[0])
		image.fill_rect(Rect2i(x + 8, y + 20, 16, 3), colors[1])
		image.fill_rect(Rect2i(x + 11, y + 12, 3, 3), Palette.PAPER if not hurt else Palette.RED)
		image.fill_rect(Rect2i(x + 18, y + 12, 3, 3), Palette.PAPER if not hurt else Palette.RED)
	return ImageTexture.create_from_image(image)
