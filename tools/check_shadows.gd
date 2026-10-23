# res://tools/check_shadows.gd
extends SceneTree
## Headless check of A5's shadows and shade (docs/GDD-tech.md section 34, docs/ART-BIBLE.md section 12.5). Run:
## godot --headless --fixed-fps 60 --path . --script res://tools/check_shadows.gd   (`-- ramp`, `textures`, `view` or `engine` runs one part)
## Part `ramp` is the shade of each palette colour (a palette colour that is darker than, or as dark as, the one it falls on). Part `textures`
## is what `CastShadow` makes: a silhouette moved by its offset in one colour, the band under a wall, the oval, each kept once and in the 16
## colours with no half-transparent pixel. Part `view` reads what `RoomView` says about real rooms: which colour falls on which floor, that
## the picture is the same tiles with shadows off, and that a room's props and objects are what casts. Part `engine` plays the real
## Overworld: the player, a person and the Moderator stand on an oval of the floor's shade, a clerk behind a counter does not, and the oval
## changes colour with the ground. What is drawn is shoot_room.gd's and shoot_map.gd's to say (they need a display).
## Prints "SHADOWS CHECK PASS" (exit 0), or every failure (exit 1).

const PARTS: Array[String] = ["ramp", "textures", "view", "engine"]
const TILE := 16

var _failures: PackedStringArray = []
var _marks: Array[String] = []
var _ow: Node  # the Overworld uses autoloads: a --script file compiles before they exist, so it is met at run time


func _initialize() -> void:
	await process_frame  # autoload _ready() has run after the first frame
	TranslationServer.set_locale("sv")
	var wanted: Array[String] = PARTS.duplicate()
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		wanted = [args[0]]
	if "ramp" in wanted:
		_ramp()
		_marks.append("ramp")
	if "textures" in wanted:
		_textures()
		_marks.append("textures")
	if "view" in wanted:
		await _view()
		_marks.append("view")
	if "engine" in wanted:
		await _engine()
		_marks.append("engine")
	if _marks != wanted:
		_failures.append("a part ended early (marks: %s)" % ", ".join(_marks))
	if _failures.is_empty():
		print("SHADOWS CHECK PASS")
		quit(0)
	else:
		for f in _failures:
			printerr("SHADOWS CHECK FAIL: ", f)
		quit(1)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)


func _luma(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b


func _in_palette(c: Color) -> bool:
	for p in Palette.ALL:
		if c.is_equal_approx(p):
			return true
	return false


# ---- part 1: the ramp ----

func _ramp() -> void:
	_expect(CastShadow.SHADE_OF.size() == Palette.ALL.size(), "the ramp has a shade for each of the 32 colours")
	for i in Palette.ALL.size():
		var shade: Color = Palette.ALL[CastShadow.SHADE_OF[i]]
		_expect(_luma(shade) <= _luma(Palette.ALL[i]) + 0.0001, "the shade of palette colour %d is no lighter than it" % i)
	_expect(Palette.ALL[CastShadow.SHADE_OF[5]] == Palette.MAROON, "a brown floor (Marknad's, Stationära's) is shaded maroon, the warm shade of the mock-ups")
	_expect(Palette.ALL[CastShadow.SHADE_OF[1]] == Palette.INK and Palette.ALL[CastShadow.SHADE_OF[0]] == Palette.INK, "dusk and ink floors are shaded ink")
	_expect(Palette.ALL[CastShadow.SHADE_OF[2]] == Palette.DUSK, "a steel road is shaded dusk")


# ---- part 2: the textures ----

func _blob() -> Texture2D:
	var image := Image.create_empty(TILE, TILE, false, Image.FORMAT_RGBA8)
	image.set_pixel(3, 4, Palette.PAPER)
	image.set_pixel(4, 4, Palette.PAPER)
	image.set_pixel(15, 15, Palette.GOLD)
	return ImageTexture.create_from_image(image)


func _textures() -> void:
	var blob := _blob()
	var offset := Vector2i(1, 2)
	var shadow := CastShadow.silhouette(blob, Rect2i(0, 0, TILE, TILE), Palette.MAROON, offset)
	_expect(shadow != null and shadow.get_size() == Vector2(TILE + 1, TILE + 2), "a silhouette is the region plus its offset (17x18)")
	if shadow != null:
		var image := shadow.get_image()
		var lit: Array[Vector2i] = []
		for y in image.get_height():
			for x in image.get_width():
				var at := image.get_pixel(x, y)
				if at.a > 0.0:
					lit.append(Vector2i(x, y))
					_expect(at.is_equal_approx(Palette.MAROON), "every shadow pixel is the shade, %s" % str(at))
		_expect(lit.size() == 3 and Vector2i(4, 6) in lit and Vector2i(5, 6) in lit and Vector2i(16, 17) in lit, "the shadow is the opaque pixels moved 1 right and 2 down (%s)" % str(lit))
	_expect(CastShadow.silhouette(blob, Rect2i(0, 0, TILE, TILE), Palette.MAROON, offset) == shadow, "a silhouette is made once and kept")
	_expect(CastShadow.silhouette(blob, Rect2i(0, 0, TILE, TILE), Palette.INK, offset) != shadow, "another colour is another texture")
	var empty := ImageTexture.create_from_image(Image.create_empty(TILE, TILE, false, Image.FORMAT_RGBA8))
	_expect(CastShadow.silhouette(empty, Rect2i(0, 0, TILE, TILE), Palette.INK, offset) == null, "a region with no opaque pixel casts nothing")
	# the band under a wall
	_expect(CastShadow.band(3, 2, false, false, Palette.INK) == null, "no wall north or west, no band")
	for case in [[true, false], [false, true], [true, true]]:
		var band := CastShadow.band(3, 2, case[0], case[1], Palette.INK)
		_expect(band != null and band.get_size() == Vector2(TILE, TILE), "a band is one tile")
		if band == null:
			continue
		var image := band.get_image()
		for y in TILE:
			for x in TILE:
				var want: bool = (case[0] and y < 3) or (case[1] and x < 2)
				_expect((image.get_pixel(x, y).a > 0.0) == want and (not want or image.get_pixel(x, y).is_equal_approx(Palette.INK)), "band %s: pixel (%d, %d) is %s" % [str(case), x, y, "shade" if want else "clear"])
	# the oval
	var oval := CastShadow.oval(Vector2i(6, 2), Palette.MAROON)
	_expect(oval.get_size() == Vector2(13, 5) and CastShadow.oval(Vector2i(6, 2), Palette.MAROON) == oval, "the oval is 13x5 and kept")
	var disc := oval.get_image()
	var rows: Array[int] = []
	for y in 5:
		var n := 0
		for x in 13:
			var at := disc.get_pixel(x, y)
			if at.a > 0.0:
				n += 1
				_expect(at.is_equal_approx(Palette.MAROON), "the oval is one palette colour")
				_expect(disc.get_pixel(12 - x, y).a > 0.0 and disc.get_pixel(x, 4 - y).a > 0.0, "the oval is symmetric")
		rows.append(n)
	_expect(rows[2] == 13 and rows[0] < rows[1] and rows[1] < rows[2] and rows[0] >= 5, "the oval is widest in its middle row and rounded at the ends (%s)" % str(rows))
	# the real tilesets: every pixel of a silhouette is a palette colour
	for area in ["M", "D", "S"]:
		var sheet := Art.tileset(area)
		for slot in [41, 45, 49, 50]:
			var piece := CastShadow.silhouette(sheet, Rect2i(Art.slot_rect(slot)), Palette.INK, offset)
			_expect(piece != null, "slot %d of the %s set casts a shadow" % [slot, area])
			if piece != null:
				var image := piece.get_image()
				for y in image.get_height():
					for x in image.get_width():
						var at := image.get_pixel(x, y)
						_expect(at.a == 0.0 or (at.a == 1.0 and _in_palette(at)), "the shadow of slot %d is whole palette pixels" % slot)
	# every palette colour is its own ground colour: a strip of one colour shades by the ramp
	for i in Palette.ALL.size():
		var plain := Image.create_empty(TILE, TILE, false, Image.FORMAT_RGBA8)
		plain.fill(Palette.ALL[i])
		_expect(CastShadow.shade_on(ImageTexture.create_from_image(plain)) == Palette.ALL[CastShadow.SHADE_OF[i]], "a floor of palette colour %d is shaded by the ramp" % i)


# ---- part 3: the view ----

func _rooms() -> Dictionary[String, RoomData]:
	return RoomData.load_all()


func _view() -> void:
	var rooms := _rooms()
	# one row a room, so each area's redraw (docs/ART-BIBLE.md section 12.9) changes its own line
	var want := {
		"S1": Palette.MIST,
		"F1": Palette.STEEL,
		"M1": Palette.MAROON,
		"M2": Palette.MAROON,
		"D1": Palette.BROWN,
		"G1": Palette.DUSK,
		"K1": Palette.STEEL,
		"O1": Palette.INK,
	}
	for id: String in want:
		var view := RoomView.new()
		view.set_room(rooms[id])
		var open := rooms[id].tiles_of(".")
		_expect(not open.is_empty() and view.shade_at(open[0]) == want[id], "%s: the shade on its floor is %s" % [id, str(want[id])])
		view.free()
	# the map: a town's yard is paved in its own ground, and the shade on it is the shade of that paving
	var map: RoomData = rooms[RoomData.WORLD]
	var map_view := RoomView.new()
	map_view.set_room(map)
	# the pavings of the sci-fi map (23 Oct): white tiles shade mist, brick at night maroon, the mist deck steel, the motherboard ink,
	# slate diamond plate dusk, moon dust steel, the neon grid ink
	var paving: Dictionary[String, Color] = {"S": Palette.MIST, "M": Palette.MAROON, "F": Palette.STEEL, "D": Palette.INK, "G": Palette.DUSK, "K": Palette.STEEL, "O": Palette.INK}
	var seen: Dictionary[String, bool] = {}
	for town: String in paving:
		var strip := Art.ground(town)
		_expect(strip != null and strip.get_width() == 8 * TILE, "town %s has a strip of eight paving tiles" % town)
		var yard := Vector2i(-1, -1)
		for region in map.regions:
			if region.area == town and yard == Vector2i(-1, -1):
				for tile in map.tiles_of("."):
					if region.rect.has_point(tile) and map.region_at(tile) == town and yard == Vector2i(-1, -1):
						yard = tile
		_expect(yard != Vector2i(-1, -1), "town %s has a yard tile" % town)
		if yard != Vector2i(-1, -1):
			_expect(map_view.shade_at(yard) == paving[town], "town %s: the shade on its paving is %s" % [town, str(paving[town])])
	for tile in map.tiles_of("R"):
		_expect(map_view.shade_at(tile) == Palette.INK, "the road, the dusk data lane, is shaded ink")
		break
	for town in paving:  # every town's paving is its own picture
		var key := Art.ground(town).get_image().get_data()
		_expect(not seen.has(str(key.hex_encode().hash())), "town %s's paving is not another town's" % town)
		seen[str(key.hex_encode().hash())] = true
	map_view.free()
	# the same tiles with shadows off
	var m1 := RoomView.new()
	m1.set_room(rooms["M1"])
	root.add_child(m1)
	await process_frame
	var with_shadows := m1.drawn
	m1.shadows = false
	await process_frame
	_expect(m1.drawn == with_shadows and with_shadows == 20 * 11, "shadows off draws the same %d tiles" % with_shadows)
	m1.queue_free()


# ---- part 4: the engine ----

func _world() -> void:
	if _ow != null:
		_ow.queue_free()
		await process_frame
	_ow = (load("res://scenes/modes/overworld.tscn") as PackedScene).instantiate()
	root.add_child(_ow)
	await process_frame


## The oval under a sprite: its child `Shadow`, or null.
func _oval(sprite: Node) -> Sprite2D:
	return sprite.get_node_or_null("Shadow") as Sprite2D


## The colour of an oval's middle pixel, which is the shade it was made in.
func _tint(oval: Sprite2D) -> Color:
	return oval.texture.get_image().get_pixel(oval.texture.get_width() / 2, oval.texture.get_height() / 2)


func _actor_on(tile: Vector2i) -> Sprite2D:
	for child in _ow.get_node("World/Actors").get_children():
		if child is Sprite2D and (child as Sprite2D).position == Vector2(tile * TILE) and child != _ow.get_node("World/Actors/Player"):
			return child
	return null


func _engine() -> void:
	await _world()
	var player: Sprite2D = _ow.get_node("World/Actors/Player")
	var view: RoomView = _ow.get_node("World/View")
	# the numbers are the SHADE_* rows of data/constants.csv
	_expect(view.shade_top == 3 and view.shade_side == 2 and view.shadow_offset == Vector2i(1, 2), "the view takes its sizes from constants.csv (%d, %d, %s)" % [view.shade_top, view.shade_side, str(view.shadow_offset)])
	var oval := _oval(player)
	_expect(oval != null and oval.show_behind_parent and oval.texture.get_size() == Vector2(13, 5), "the player stands on a 13x5 oval drawn behind him")
	_expect(oval != null and oval.get_parent() == player and oval.position == Vector2(8.5, 13.5), "under his feet, in the tile (%s)" % str(oval.position if oval != null else null))
	# M1 (planks): maroon, S1 (white slabs): mist
	_ow.start("M1", Vector2i(9, 5), Vector2i.DOWN)
	await process_frame
	await process_frame
	_expect(_tint(_oval(player)) == Palette.MAROON, "on Marknad's planks the oval is maroon")
	_ow.start("S1", Vector2i(9, 5), Vector2i.DOWN)
	await process_frame
	await process_frame
	_expect(_tint(_oval(player)) == Palette.MIST, "on Startsidan's white slabs it is mist")
	# objects cast, people do not: the view's cast is every object of the room that is not an NPC
	var room: RoomData = _ow.room
	var cast: Array = view._cast.keys()
	for tile: Vector2i in room.objects:
		var is_npc: bool = room.objects[tile].kind == "npc"
		_expect(cast.has(tile) == not is_npc, "S1 %s: %s" % [str(tile), "a person casts no object shadow" if is_npc else "an object does"])
	_expect(not cast.is_empty(), "S1 has objects that cast")
	# a person has an oval, a clerk behind a counter has none
	var npc_tile := Vector2i(-1, -1)
	for tile: Vector2i in room.objects:
		if room.objects[tile].kind == "npc":
			npc_tile = tile
	var npc := _actor_on(npc_tile)
	_expect(npc != null and _oval(npc) != null and _oval(npc).get_parent() == npc, "a person has an oval")
	_ow.start("F1", Vector2i(9, 5), Vector2i.UP)
	await process_frame
	var clerks: Array = _ow.room.clerks.keys()
	_expect(not clerks.is_empty(), "F1 has clerks")
	for tile: Vector2i in clerks:
		var clerk := _actor_on(tile)
		_expect(clerk != null and _oval(clerk) == null, "the clerk at %s stands behind a counter and has no oval" % str(tile))
	# the Moderator has one, in the shade of the ground he stands on, and it is gone with him
	_ow.start("MAP", Vector2i(44, 59), Vector2i.DOWN)
	await process_frame
	var map: RoomData = _ow.room
	var door: Vector2i = map.houses["O1"].door
	_ow.start("MAP", door + Vector2i.DOWN, Vector2i.UP)
	_ow._derail_door = map.doors[door]
	_ow._derail_tile = door
	await _ow.throw_out()
	var mod: Sprite2D = _ow.chase
	_expect(mod != null and _oval(mod) != null and _oval(mod).texture.get_size() == Vector2(13, 5), "the Moderator stands on an oval")
	_ow._clear_chase()
	await process_frame
	_expect(_ow.chase == null, "and it goes with him")
	_ow.queue_free()
	await process_frame
