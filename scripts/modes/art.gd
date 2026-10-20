# res://scripts/modes/art.gd
class_name Art
extends RefCounted
## Textures by their Art Bible file names. A sprite that P-06 has not drawn yet gets a code-drawn placeholder in the
## same size and frame count, so the real PNG replaces it with no code change.

const TILE := 16
## Overworld tileset per area, baked by tools/forge.py (`ts_<id>[_<area>].png`). An area whose set is not drawn yet uses the
## Startsidan tile files, so the look improves as sprite runs land and no code changes.
const TILESETS: Dictionary[String, String] = {
	"S": "ts_ov_hub_S", "F": "ts_ov_hub_F", "M": "ts_ov_marknad", "D": "ts_ov_stationara",
	"G": "ts_ov_grafikkort", "K": "ts_ov_kylning", "O": "ts_ov_ovriga",
}
## Tile id -> [first slot, frame count] in an overworld tileset (slot table in tools/forge_art/README.md). Frames sit in
## consecutive slots; a slot is column + 16 * row. The boss link slots 37 to 40 stay empty until that sprite is drawn.
const SLOTS: Dictionary[String, Array] = {
	"ov_wall": [0, 16], "ov_floor": [16, 4],
	"ov_door_pager_e": [20, 2], "ov_door_pager_w": [22, 2], "ov_door_link_n": [24, 2], "ov_door_link_s": [26, 2],
	"ov_lock": [28, 1], "ov_pickup_base": [29, 2], "ov_kaffemaskin": [31, 2], "ov_board_news": [33, 2],
	"ov_board_help": [35, 2], "ov_boss_link": [37, 4],
}
## Id prefix -> [fill, accent] of the placeholder crate. Anything not listed is drawn as a person.
const CRATES: Dictionary[String, Array] = {
	"ov_kaffemaskin": [Palette.MIST, Palette.LIME],
	"ov_board_news": [Palette.PAPER, Palette.GOLD],
	"ov_board_help": [Palette.PAPER, Palette.SKY],
	"ov_board_fynd": [Palette.PAPER, Palette.ORANGE],
	"ov_shop": [Palette.BROWN, Palette.ORANGE],
	"ov_boss_link": [Palette.MAROON, Palette.RED],
	"ov_vent": [Palette.STEEL, Palette.ORANGE],
	"ov_pool": [Palette.NAVY, Palette.SKY],
	"ov_pickup": [Palette.GOLD, Palette.PAPER],
	"ov_lock": [Palette.GOLD, Palette.INK],
	"interact_prompt": [Palette.GOLD, Palette.PAPER],
}
const PEOPLE: Array[Color] = [Palette.RED, Palette.ORANGE, Palette.NAVY, Palette.FOREST, Palette.VIOLET, Palette.STEEL]

static var _cache: Dictionary[String, Texture2D] = {}


## A tile strip: from the area's tileset when it has the tile, else the `tile_<id>.png` file, else a placeholder.
static func tile(id: String, area := "") -> Texture2D:
	var strip := _from_tileset(id, area)
	return strip if strip != null else _load("res://assets/tiles/tile_%s.png" % id, id)


## The area's whole overworld tileset (the props and decor of slots 41 to 63 are drawn from it), or null while it is not drawn.
static func tileset(area: String) -> Texture2D:
	var path := "res://assets/tiles/%s.png" % TILESETS.get(area, "")
	return load(path) if TILESETS.has(area) and ResourceLoader.exists(path) else null


## Where a slot sits in a tileset image: 16 slots to a row.
static func slot_rect(slot: int) -> Rect2:
	return Rect2(slot % 16 * TILE, floori(slot / 16.0) * TILE, TILE, TILE)


static func npc(id: String) -> Texture2D:
	return _load("res://assets/characters/spr_npc_%s_idle.png" % id, id)


## `anim` is idle_d, idle_u, idle_r, walk_d, walk_u or walk_r; west is the east frame flipped by the caller.
static func player(anim: String) -> Texture2D:
	return _load("res://assets/characters/spr_player_swec_ov_%s.png" % anim, "player")


## The item icon floated over a pickup; `spr_item_<item_id>_icon.png`.
static func item(item_id: String) -> Texture2D:
	return _load("res://assets/items/spr_item_%s_icon.png" % item_id, "ov_pickup")


static func prompt() -> Texture2D:
	return _load("res://assets/ui/spr_ui_interact_prompt_bob.png", "interact_prompt")


static func _from_tileset(id: String, area: String) -> Texture2D:
	var path := "res://assets/tiles/%s.png" % TILESETS.get(area, "")
	if not SLOTS.has(id) or not TILESETS.has(area) or not ResourceLoader.exists(path):
		return null
	var key := "%s:%s" % [path, id]
	if not _cache.has(key):
		var slots: Array = SLOTS[id]
		var sheet := (load(path) as Texture2D).get_image()
		var strip := Image.create_empty(TILE * slots[1], TILE, false, Image.FORMAT_RGBA8)
		for i in slots[1]:
			var slot: int = slots[0] + i
			strip.blit_rect(sheet, Rect2i(slot % 16 * TILE, floori(slot / 16.0) * TILE, TILE, TILE), Vector2i(i * TILE, 0))
		_cache[key] = null if strip.is_invisible() else ImageTexture.create_from_image(strip)
	return _cache[key]


static func _load(path: String, id: String) -> Texture2D:
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else _placeholder(id)
	return _cache[path]


## Two frames side by side; the second sits 1 px higher so placeholders bob like the real idle loops.
static func _placeholder(id: String) -> Texture2D:
	var image := Image.create_empty(TILE * 2, TILE, false, Image.FORMAT_RGBA8)
	var style: Array = []
	if id == "ov_pickup_base":  # only the shadow under a floating icon
		image.fill_rect(Rect2i(3, 13, 10, 2), Palette.INK)
		image.fill_rect(Rect2i(TILE + 4, 13, 8, 2), Palette.INK)
		return ImageTexture.create_from_image(image)
	for prefix in CRATES:
		if id.begins_with(prefix):
			style = CRATES[prefix]
	for frame in 2:
		var x := frame * TILE
		var y := 1 - frame
		if style.is_empty():
			image.fill_rect(Rect2i(x + 4, y + 1, 8, 7), Palette.INK)
			image.fill_rect(Rect2i(x + 5, y + 2, 6, 5), Palette.SAND)
			image.fill_rect(Rect2i(x + 3, y + 8, 10, 7), Palette.INK)
			image.fill_rect(Rect2i(x + 4, y + 9, 8, 5), PEOPLE[id.hash() % PEOPLE.size()])
		else:
			image.fill_rect(Rect2i(x + 1, y, 14, 14), Palette.INK)
			image.fill_rect(Rect2i(x + 2, y + 1, 12, 12), style[0])
			image.fill_rect(Rect2i(x + 5, y + 4, 6, 6), style[1])
	return ImageTexture.create_from_image(image)
