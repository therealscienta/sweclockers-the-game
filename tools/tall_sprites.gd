# res://tools/tall_sprites.gd
extends RefCounted
## Not a check: 16x24 stand-in characters for the V1 tools (check_characters.gd and shoot_characters.gd), drawn in code in the 16 colours
## until the redrawn Swec lands (A1). `install` puts them into `Art`'s cache under the file names of the real strips, so the overworld
## draws them with no code change, and `uninstall` takes them out again. Nothing here is shipped: tools/ is not in the export.
## Load it with `preload("res://tools/tall_sprites.gd")` and call it by its static functions.

const W := 16
const H := 24
const PLAYER_ANIMS: Array[String] = ["idle_d", "idle_u", "idle_r", "walk_d", "walk_u", "walk_r"]
const PLAYER_JACKET := Palette.NAVY
const PLAYER_SKIN := Palette.SAND
const PLAYER_PATH := "res://assets/characters/spr_player_swec_ov_%s.png"
const NPC_PATH := "res://assets/characters/spr_npc_%s_idle.png"


## The six strips of the stand-in Swec by anim name (`idle_d` ... `walk_r`): one frame to an idle, four to a walk.
static func player_strips() -> Dictionary:
	var strips := {}
	for anim in PLAYER_ANIMS:
		var frames := 4 if anim.begins_with("walk") else 1
		strips[anim] = _strip(anim.substr(anim.length() - 1), frames, anim.begins_with("walk"), PLAYER_JACKET, PLAYER_SKIN, false)
	return strips


## A two-frame idle strip of a 24 px person: the head sinks a pixel on the second frame and the feet stay on the bottom row.
static func npc_strip(jacket: Color) -> Texture2D:
	return _strip("d", 2, false, jacket, Palette.PAPER, true)


## A two-frame idle strip of a 16 px person, for the mixed screens: the real NPC files are 24 px since A3 (22 Oct), so a 16 px one has
## to be made. The head sinks a pixel on the second frame and the feet stay on the bottom row.
static func low_npc_strip(jacket: Color) -> Texture2D:
	var image := Image.create_empty(W * 2, 16, false, Image.FORMAT_RGBA8)
	for frame in 2:
		var x := frame * W
		var sink := frame
		image.fill_rect(Rect2i(x + 4, 12, 4, 4), Palette.INK)
		image.fill_rect(Rect2i(x + 8, 12, 4, 4), Palette.INK)
		image.fill_rect(Rect2i(x + 5, 12, 2, 3), Palette.STEEL)
		image.fill_rect(Rect2i(x + 9, 12, 2, 3), Palette.STEEL)
		image.fill_rect(Rect2i(x + 3, 7 + sink, 10, 6 - sink), Palette.INK)
		image.fill_rect(Rect2i(x + 4, 8 + sink, 8, 4 - sink), jacket)
		image.fill_rect(Rect2i(x + 4, 0 + sink, 8, 8), Palette.INK)
		image.fill_rect(Rect2i(x + 5, 1 + sink, 6, 6), Palette.PAPER)
		image.fill_rect(Rect2i(x + 6, 3 + sink, 1, 1), Palette.INK)
		image.fill_rect(Rect2i(x + 9, 3 + sink, 1, 1), Palette.INK)
	return ImageTexture.create_from_image(image)


## Puts the stand-in Swec, a 24 px strip for each id of `npcs` and a 16 px strip for each id of `low` (an NPC id of data/objects.csv
## or data/clerks.csv), where `Art` finds them.
static func install(npcs: Array = [], low: Array = []) -> void:
	var strips := player_strips()
	for anim: String in strips:
		Art._cache[PLAYER_PATH % anim] = strips[anim]
	var jackets: Array[Color] = [Palette.VIOLET, Palette.FOREST, Palette.MAROON]
	for i in npcs.size():
		Art._cache[NPC_PATH % npcs[i]] = npc_strip(jackets[i % jackets.size()])
	for i in low.size():
		Art._cache[NPC_PATH % low[i]] = low_npc_strip(jackets[i % jackets.size()])


## Forgets every stand-in: `Art` loads the real files again the next time it is asked.
static func uninstall() -> void:
	for anim in PLAYER_ANIMS:
		Art._cache.erase(PLAYER_PATH % anim)
	for path: String in Art._cache.keys():
		if path.begins_with("res://assets/characters/spr_npc_") and Art._cache[path] is ImageTexture:
			Art._cache.erase(path)


## `frames` 16x24 frames side by side. `dir` is d (front), u (back) or r (east). A walk lifts one foot on frames 1 and 3, so frame 0 has
## both on the bottom row; `bob` sinks the head and body a pixel on every second frame instead (an idle).
static func _strip(dir: String, frames: int, walk: bool, jacket: Color, skin: Color, bob: bool) -> Texture2D:
	var image := Image.create_empty(W * frames, H, false, Image.FORMAT_RGBA8)
	for frame in frames:
		var lift := 0
		if walk and frame % 2 == 1:
			lift = 1 if frame == 1 else 2  # 1 raises the left foot, 2 the right
		_figure(image, frame * W, dir, lift, 1 if bob and frame % 2 == 1 else 0, jacket, skin)
	return ImageTexture.create_from_image(image)


## One person at `x` of `image`: a dome head from the top row (so it reaches into the tile above), a jacket and tie, two legs.
static func _figure(image: Image, x: int, dir: String, lift: int, sink: int, jacket: Color, skin: Color) -> void:
	var ink := Palette.INK
	# legs and feet: the left one is raised by `lift` 1, the right one by 2
	for leg in 2:
		var left := x + 4 + leg * 4
		var up := 1 if lift == leg + 1 else 0
		image.fill_rect(Rect2i(left, 18, 4, 6 - up), ink)
		image.fill_rect(Rect2i(left + 1, 19, 2, 4 - up), Palette.STEEL)
	# jacket and arms
	image.fill_rect(Rect2i(x + 3, 10 + sink, 10, 9 - sink), ink)
	image.fill_rect(Rect2i(x + 4, 11 + sink, 8, 7 - sink), jacket)
	if dir == "d":
		image.fill_rect(Rect2i(x + 7, 11 + sink, 2, 6 - sink), Palette.RED)  # the tie
	elif dir == "r":
		image.fill_rect(Rect2i(x + 7, 12 + sink, 3, 4), Palette.MIST)  # an arm swinging
	# head
	image.fill_rect(Rect2i(x + 4, 1 + sink, 8, 9), ink)
	image.fill_rect(Rect2i(x + 5, 0 + sink, 6, 1), ink)
	image.fill_rect(Rect2i(x + 5, 1 + sink, 6, 8), skin)
	match dir:
		"d":
			image.fill_rect(Rect2i(x + 5, 4 + sink, 2, 2), Palette.PAPER)  # round glasses
			image.fill_rect(Rect2i(x + 9, 4 + sink, 2, 2), Palette.PAPER)
			image.fill_rect(Rect2i(x + 7, 4 + sink, 2, 1), ink)
			image.fill_rect(Rect2i(x + 6, 7 + sink, 4, 1), ink)  # a smile
		"u":
			image.fill_rect(Rect2i(x + 3, 3 + sink, 1, 3), Palette.PAPER)  # white tufts at the sides
			image.fill_rect(Rect2i(x + 12, 3 + sink, 1, 3), Palette.PAPER)
		"r":
			image.fill_rect(Rect2i(x + 8, 4 + sink, 2, 2), Palette.PAPER)
			image.fill_rect(Rect2i(x + 10, 6 + sink, 2, 1), ink)  # a nose
