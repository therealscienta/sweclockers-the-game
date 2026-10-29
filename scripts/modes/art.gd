# res://scripts/modes/art.gd
class_name Art
extends RefCounted
## Textures by their Art Bible file names. A sprite that P-06 has not drawn yet gets a code-drawn placeholder in the
## same size and frame count, so the real PNG replaces it with no code change.

const TILE := 16
## Overworld tileset per area, baked by tools/forge.py (`ts_<id>[_<area>].png`), and `MAP`, the world map's own (a room names it
## in the `tileset` column of rooms.csv). An area whose set is not drawn yet uses the Startsidan tile files, so the look improves as
## sprite runs land and no code changes.
const TILESETS: Dictionary[String, String] = {
	"S": "ts_ov_hub_S", "F": "ts_ov_hub_F", "M": "ts_ov_marknad", "D": "ts_ov_stationara",
	"G": "ts_ov_grafikkort", "K": "ts_ov_kylning", "O": "ts_ov_ovriga", "MAP": "ts_ov_map",
}
## Tile id -> [first slot, frame count] in an overworld tileset (slot table in tools/forge_art/README.md). Frames sit in
## consecutive slots; a slot is column + 16 * row. The boss link slots 37 to 40 stay empty until that sprite is drawn.
const SLOTS: Dictionary[String, Array] = {
	"ov_wall": [0, 16], "ov_floor": [16, 4],
	"ov_door_pager_e": [20, 2], "ov_door_pager_w": [22, 2], "ov_door_link_n": [24, 2], "ov_door_link_s": [26, 2],
	"ov_lock": [28, 1], "ov_pickup_base": [29, 2], "ov_kaffemaskin": [31, 2], "ov_board_news": [33, 2],
	"ov_board_help": [35, 2], "ov_boss_link": [37, 4],
	# The map's own tiles (`ts_ov_map.png` only; the other sets leave these slots empty and fall back to the `tile_<id>.png` files).
	"ov_road": [124, 4], "ov_tangle": [140, 2], "ov_barrier": [142, 1], "ov_door_building": [143, 1], "ov_sign_door": [156, 2],
	# A4: the boarded door of a locked house, the closed sign beside it, the notice on a stub road's gate (the map set), and the stairs
	# of the three sets that have a second floor (D, G and K, slots 64 and 65).
	"ov_door_boarded": [172, 1], "ov_sign_closed": [173, 2], "ov_barrier_stub": [175, 1], "ov_stairs_up": [64, 1], "ov_stairs_down": [65, 1],
	# A5: the ground of each town of the map, eight tiles (`Art.ground`; tools/forge_art/town_ground.py).
	"ov_ground_s": [256, 8], "ov_ground_m": [264, 8], "ov_ground_f": [272, 8], "ov_ground_d": [280, 8], "ov_ground_g": [288, 8],
	"ov_ground_k": [296, 8], "ov_ground_o": [304, 8],
	# The sci-fi map (23 Oct): the wall autotile of each town (`Art.town_wall`, tools/forge_art/map_looks.py); slots 0 to 15 are the walls between them.
	"ov_wall_s": [384, 16], "ov_wall_m": [400, 16], "ov_wall_f": [416, 16], "ov_wall_d": [432, 16], "ov_wall_g": [448, 16],
	"ov_wall_k": [464, 16], "ov_wall_o": [480, 16],
	# A5: the skin of an interior, in the seven interior sets (slots 80 to 99; tools/forge_art/interiors.py): the wall autotile and four floors.
	"ov_wall_skin": [80, 16], "ov_floor_skin": [96, 4],
	# A5: the sign of each town of the map, two frames of 2x1 tiles (four cells; tools/forge_art/town_signs.py).
	"ov_town_sign_s": [312, 4], "ov_town_sign_m": [316, 4], "ov_town_sign_f": [320, 4], "ov_town_sign_d": [324, 4],
	"ov_town_sign_g": [328, 4], "ov_town_sign_k": [332, 4], "ov_town_sign_o": [336, 4],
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
	"ov_sign_crumb": [Palette.PAPER, Palette.GOLD],
	"ov_sign_door": [Palette.PAPER, Palette.ORANGE],
	"ov_sign_closed": [Palette.ORANGE, Palette.INK],
	"interact_prompt": [Palette.GOLD, Palette.PAPER],
}
## Palette index -> the index it turns to on a used board (`used`): the dark accents go to steel and the light ones to mist, ink,
## dusk, steel, mist and paper stay, so the board keeps its shape and reads as switched off in every area. The world's mid-tones do the
## same by their lightness (under L* 50 to steel, from 50 up to mist), the neutral ones too, so a used board is in the five greys.
const USED_GREY: Array[int] = [0, 1, 2, 3, 4, 2, 3, 2, 2, 2, 3, 2, 3, 2, 3, 2, 2, 3, 3, 2, 2, 3, 2, 3, 2, 3, 2, 3, 3, 3, 2, 3]
const PEOPLE: Array[Color] = [Palette.RED, Palette.ORANGE, Palette.NAVY, Palette.FOREST, Palette.VIOLET, Palette.STEEL]

static var _cache: Dictionary[String, Texture2D] = {}


## A tile strip: from the tileset (an area letter, or `MAP`) when it has the tile, else the `tile_<id>.png` file, else a placeholder.
static func tile(id: String, area := "") -> Texture2D:
	var strip := _from_tileset(id, area)
	return strip if strip != null else _load("res://assets/tiles/tile_%s.png" % id, id)


## The paving of a town of the map (`town` is its area letter): a strip of eight tiles in the map's tileset, or null for a set that does not
## draw it (the thread tilesets have one floor and no towns).
static func ground(town: String, area := "MAP") -> Texture2D:
	return _from_tileset("ov_ground_" + town.to_lower(), area)


## The walls of a town of the map (`town` is its area letter): a strip of the 16 frames of the wall autotile in the map's tileset, or null
## for a set that does not draw it, which keeps its one wall.
static func town_wall(town: String, area := "MAP") -> Texture2D:
	return _from_tileset("ov_wall_" + town.to_lower(), area)


## The skin of an interior (`id` is `ov_wall_skin` or `ov_floor_skin`): a strip from the area's tileset, or null for a set that does not draw it,
## and the room then keeps the plain wall and floor. Only the seven interior sets have it: the map's slots 80 to 99 are the house kit.
static func skin(id: String, area: String) -> Texture2D:
	return _from_tileset(id, area)


## A board that has paid out: the last frame of its strip with the accents turned grey, one frame that stands still. Whatever the
## area drew the board in, it stays in the palette (`USED_GREY`). `id` is the board's tile id, as `tile` takes it.
static func used(id: String, area := "") -> Texture2D:
	var key := "used:%s:%s" % [id, area]
	if not _cache.has(key):
		var strip := tile(id, area).get_image()
		var look := Image.create_empty(TILE, TILE, false, Image.FORMAT_RGBA8)
		look.blit_rect(strip, Rect2i(strip.get_width() - TILE, 0, TILE, TILE), Vector2i.ZERO)
		for y in TILE:
			for x in TILE:
				var at := look.get_pixel(x, y)
				for i in Palette.ALL.size():
					if at.is_equal_approx(Palette.ALL[i]):
						look.set_pixel(x, y, Palette.ALL[USED_GREY[i]])
						break
		_cache[key] = ImageTexture.create_from_image(look)
	return _cache[key]


## The area's whole overworld tileset (the props and decor of slots 41 to 63 are drawn from it), or null while it is not drawn.
static func tileset(area: String) -> Texture2D:
	var path := "res://assets/tiles/%s.png" % TILESETS.get(area, "")
	return load(path) if TILESETS.has(area) and ResourceLoader.exists(path) else null


## Where a slot sits in a tileset image: 16 slots to a row.
static func slot_rect(slot: int) -> Rect2:
	return Rect2(slot % 16 * TILE, floori(slot / 16.0) * TILE, TILE, TILE)


## Puts a character strip on a sprite so that its feet are on the bottom edge of the tile the sprite's node stands on (docs/GDD-tech.md
## section 26). The frames are `TILE` wide and as tall as the texture, 16 or 24 px, so the node stays at the tile's top left and a
## taller frame reaches up into the tile north of it. Every character sprite of the overworld is placed by this, and the node's y is
## the sort key of its feet.
## With `bust` it shows only the top `TILE` rows of the frame, on the tile, so a person behind a counter on a room's top row has his head
## on the screen instead of above it (the counter hides the legs it leaves out).
static func stand(sprite: Sprite2D, texture: Texture2D, bust := false) -> void:
	sprite.texture = texture
	sprite.hframes = texture.get_width() / TILE
	sprite.centered = false
	sprite.region_enabled = bust
	if bust:
		sprite.region_rect = Rect2(0, 0, texture.get_width(), TILE)
		sprite.offset = Vector2.ZERO
	else:
		sprite.offset = Vector2(0, -rise(texture))


## How many pixels a character frame reaches above its tile: 0 for a 16 px frame, 8 for a 24 px one (none for no texture).
static func rise(texture: Texture2D) -> int:
	return maxi(texture.get_height() - TILE, 0) if texture != null else 0


static func npc(id: String) -> Texture2D:
	return _load("res://assets/characters/spr_npc_%s_idle.png" % id, id)


## `anim` is idle_d, idle_u, idle_r, walk_d, walk_u or walk_r; west is the east frame flipped by the caller.
static func player(anim: String) -> Texture2D:
	return _load("res://assets/characters/spr_player_swec_ov_%s.png" % anim, "player")


## The Swec on the Turbostolen (V8, section 31): idle_d, idle_u, idle_r (one frame) and roll_d, roll_u, roll_r (two), 16x24 like the walk
## set, so `stand`, `rise` and the HUD fade need nothing new. West is the east frame flipped by the caller.
static func player_ride(anim: String) -> Texture2D:
	return _load("res://assets/characters/spr_player_swec_ride_%s.png" % anim, "player")


## The item icon floated over a pickup; `spr_item_<item_id>_icon.png`.
static func item(item_id: String) -> Texture2D:
	return _load("res://assets/items/spr_item_%s_icon.png" % item_id, "ov_pickup")


static func prompt() -> Texture2D:
	return _load("res://assets/ui/spr_ui_interact_prompt_bob.png", "interact_prompt")


## The strip of a character of the overworld that looks one way (`spr_npc_<id>_walk_<d|u|l|r>.png`): a fake moderator of the hack act
## (1.4.0) on his watch, `ov_fake_mod` of data/assets.csv (tools/forge_art/hackers.py).
static func facing(id: String, way: Vector2i) -> Texture2D:
	var side := "d" if way.y > 0 else ("u" if way.y < 0 else ("l" if way.x < 0 else "r"))
	return _load("res://assets/characters/spr_npc_%s_walk_%s.png" % [id, side], "%s_walk_%s" % [id, side])


## The Moderator's strip for `anim`: walk_d, walk_u, walk_l, walk_r (two frames each) or swing (one), `ov_moderator` of
## data/assets.csv, drawn by P-06 (tools/forge_art/moderator.py).
static func moderator(anim: String) -> Texture2D:
	return _load("res://assets/characters/spr_npc_ov_moderator_%s.png" % anim, "ov_moderator_" + anim)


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
	var stand_in := _stand_in(id)
	if stand_in != null:
		return ImageTexture.create_from_image(stand_in)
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


## Tiles of the world map that P-06 has not drawn: a strip of 16x16 frames, or null for an id that is not one of them. Each one is
## replaced by `tile_<id>.png` (or a slot of the map tileset) with no code change; a strip with several frames is read by
## position (the floors) or animated (the objects).
static func _stand_in(id: String) -> Image:
	match id:
		"ov_road":
			return _road_strip()
		"ov_tangle":
			return _tangle_strip()
		"ov_barrier":
			return _barrier_strip()
		"ov_door_building":
			return _door_strip()
		"ov_stairs_up":
			return _stairs_strip(true)
		"ov_stairs_down":
			return _stairs_strip(false)
	return null


## Four road tiles: steel with mist specks, a different scatter each.
static func _road_strip() -> Image:
	var image := Image.create_empty(TILE * 4, TILE, false, Image.FORMAT_RGBA8)
	image.fill(Palette.STEEL)
	for frame in 4:
		for i in 7:
			var h := hash(Vector2i(frame, i))
			image.set_pixel(frame * TILE + posmod(h, 15) + 0, posmod(h >> 8, 15), Palette.MIST)
	return image


## Two cable-tangle tiles on the dark ground: lime and forest strands, the second a pixel off the first.
static func _tangle_strip() -> Image:
	var image := Image.create_empty(TILE * 2, TILE, false, Image.FORMAT_RGBA8)
	image.fill(Palette.DUSK)
	for frame in 2:
		var x := frame * TILE
		for t in TILE - 4:
			var wave := roundi(sin(t * 0.9 + frame) * 2.0)
			image.set_pixel(x + 2 + t, 4 + wave, Palette.LIME)
			image.set_pixel(x + 2 + t, 8 + wave + frame, Palette.FOREST)
			image.set_pixel(x + 2 + t, 12 - wave, Palette.LIME if t % 3 == 0 else Palette.FOREST)
	return image


## A closed road: a red and paper bar across the tile, on two ink posts.
static func _barrier_strip() -> Image:
	var image := Image.create_empty(TILE, TILE, false, Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(1, 3, 3, 12), Palette.INK)
	image.fill_rect(Rect2i(12, 3, 3, 12), Palette.INK)
	image.fill_rect(Rect2i(0, 5, TILE, 6), Palette.INK)
	for x in range(1, TILE - 1):
		image.fill_rect(Rect2i(x, 6, 1, 4), Palette.RED if (x / 3) % 2 == 0 else Palette.PAPER)
	return image


## A building's door: a brown door in an ink frame with a gold handle.
static func _door_strip() -> Image:
	var image := Image.create_empty(TILE, TILE, false, Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(2, 1, 12, 15), Palette.INK)
	image.fill_rect(Rect2i(3, 2, 10, 14), Palette.BROWN)
	image.fill_rect(Rect2i(4, 3, 8, 5), Palette.SAND)
	image.fill_rect(Rect2i(10, 10, 2, 2), Palette.GOLD)
	return image


## The stairs of a house, until the interior sets draw theirs (A4): four treads in an ink frame that narrow away from the player, so
## the flight reads as going up (`up`) or down, with a gold chevron on the far tread.
static func _stairs_strip(up: bool) -> Image:
	var image := Image.create_empty(TILE, TILE, false, Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(1, 1, 14, 14), Palette.INK)
	for step in 4:
		var width := 6 + 2 * (step if up else 3 - step)
		var y := 2 + 3 * step
		image.fill_rect(Rect2i(8 - width / 2, y, width, 2), Palette.MIST)
		image.fill_rect(Rect2i(8 - width / 2, y + 2, width, 1), Palette.STEEL)
	var tip := 3 if up else 11
	image.fill_rect(Rect2i(7, tip, 2, 1), Palette.GOLD)
	return image
