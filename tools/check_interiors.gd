# res://tools/check_interiors.gd
extends SceneTree
## Headless check of A5's interior skins (docs/GDD-tech.md section 34, docs/ART-BIBLE.md section 12.5). Run:
## godot --headless --fixed-fps 60 --path . --script res://tools/check_interiors.gd   (`-- sheets` or `view` runs one part)
## Part `sheets` is the art: each of the seven interior tilesets is 16 slots wide and 11 rows tall (the last four are the furniture kit
## of the physical forum, from slot 112), with a wall autotile of 16 frames in slots 80 to 95 and four different floors in 96 to 99, all
## in the 32 colours with no half-transparent pixel, a face (the
## wall seen from inside, mask 11) that is not the fill (mask 15), 12 different pictures among the wall frames (the face has its own top, so a
## north lip is drawn only where the south side is solid), and the plain wall and floor of slots 0 to 19 still drawn. Part `view` is
## the engine: the skin is worn by the rooms of the houses whose size `skin_sizes` lets through (large, then medium, then small, the cut order of
## the roadmap), never by the map, and a set with no skin drawn keeps the plain tiles. What is drawn is shoot_room.gd's to say.
## Prints "INTERIORS CHECK PASS" (exit 0), or every failure (exit 1).

const PARTS: Array[String] = ["sheets", "view"]
const TILE := 16
const SETS: Array[String] = ["S", "F", "M", "D", "G", "K", "O"]
const FACE_MASK := 11  # a wall with floor to its south (N, E and W solid)
const FILL_MASK := 15

var _failures: PackedStringArray = []
var _marks: Array[String] = []


func _initialize() -> void:
	await process_frame
	TranslationServer.set_locale("sv")
	var wanted: Array[String] = PARTS.duplicate()
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		wanted = [args[0]]
	if "sheets" in wanted:
		_sheets()
	if "view" in wanted:
		_view()
	if _marks != wanted:
		_failures.append("a part ended early (marks: %s)" % ", ".join(_marks))
	if _failures.is_empty():
		print("INTERIORS CHECK PASS")
		quit(0)
	else:
		for f in _failures:
			printerr("INTERIORS CHECK FAIL: ", f)
		quit(1)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)


func _in_palette(c: Color) -> bool:
	for p in Palette.ALL:
		if c.is_equal_approx(p):
			return true
	return false


# ---- part 1: the sheets ----

func _frame(strip: Image, i: int) -> PackedByteArray:
	return strip.get_region(Rect2i(i * TILE, 0, TILE, TILE)).get_data()


func _sheets() -> void:
	for area in SETS:
		var sheet := Art.tileset(area)
		_expect(sheet != null and sheet.get_width() == 16 * TILE and sheet.get_height() == 11 * TILE, "%s: the tileset is 16 slots wide and 11 rows tall" % area)
		var wall := Art.skin("ov_wall_skin", area)
		var floors := Art.skin("ov_floor_skin", area)
		_expect(wall != null and wall.get_width() == 16 * TILE and wall.get_height() == TILE, "%s: the wall skin is 16 frames" % area)
		_expect(floors != null and floors.get_width() == 4 * TILE and floors.get_height() == TILE, "%s: the floor skin is 4 frames" % area)
		if wall == null or floors == null:
			continue
		var seen: Dictionary[int, int] = {}
		var wall_image := wall.get_image()
		for i in 16:
			seen[_frame(wall_image, i).hex_encode().hash()] = i
		# a wall with floor to its south is its face, which has a top of its own, so those eight masks differ only in their east and west lip
		_expect(seen.size() == 12, "%s: the 16 wall frames are 12 different pictures (%d)" % [area, seen.size()])
		_expect(_frame(wall_image, FACE_MASK) != _frame(wall_image, FILL_MASK), "%s: the face of the north wall is not the fill" % area)
		seen.clear()
		var floor_image := floors.get_image()
		for i in 4:
			var key := _frame(floor_image, i).hex_encode().hash()
			_expect(not seen.has(key), "%s: floor %d is not the same picture as floor %d" % [area, i, seen.get(key, -1)])
			seen[key] = i
		for image in [wall_image, floor_image]:
			for y in TILE:
				for x in image.get_width():
					var at: Color = image.get_pixel(x, y)
					_expect(at.a == 1.0 and _in_palette(at), "%s: a skin pixel is opaque and one of the 32 colours" % area)
					if at.a != 1.0 or not _in_palette(at):
						break
		_expect(Art.tile("ov_wall", area).get_width() == 16 * TILE and Art.tile("ov_floor", area).get_width() == 4 * TILE, "%s: the plain wall and floor are still drawn" % area)
		_expect(_frame(Art.skin("ov_wall_skin", area).get_image(), FILL_MASK) != _frame(Art.tile("ov_wall", area).get_image(), FILL_MASK), "%s: the skin is not the plain wall" % area)
	_marks.append("sheets")  # the last step: a script error above leaves it out and fails the run


# ---- part 2: the view ----

func _view() -> void:
	var rooms := RoomData.load_all()
	var houses := RoomData.load_houses()
	var sizes: Dictionary[String, bool] = {}
	var built: Array[Dictionary] = []  # the houses that have a room (a locked house, class L, has none)
	for house: Dictionary in houses.values():
		sizes[house.size] = true
		if not rooms.has(house.id):
			continue
		built.append(house)
		_expect(rooms[house.id].house == house.id and rooms[house.id].house_size == house.size, "%s knows its house and its size" % house.id)
		if house.up != "":
			_expect(rooms[house.up].house_size == house.size, "%s, the second floor, has its house's size" % house.up)
	_expect(sizes.size() == 3, "the houses come in the three sizes")
	_expect(rooms[RoomData.WORLD].house == "" and rooms[RoomData.WORLD].house_size == "", "the map is no house")
	# a ranking: how many sizes wear the skin, counted large, medium, small
	for count in 4:
		var wearing := 0
		for house in built:
			var view := RoomView.new()
			view.skin_sizes = count
			view.set_room(rooms[house.id])
			var wears := view._wall == Art.skin("ov_wall_skin", rooms[house.id].tileset) and view._floor == Art.skin("ov_floor_skin", rooms[house.id].tileset)
			_expect(wears == (RoomData.SIZE_RANK[house.size] < count), "%s (%s) with %d sizes of skin: it %s" % [house.id, house.size, count, "wears it" if wears else "keeps the plain look"])
			if wears:
				wearing += 1
			view.free()
		_expect((wearing == 0) == (count == 0), "skin_sizes %d: %d houses wear it" % [count, wearing])
	# the default: all three
	var view := RoomView.new()
	view.set_room(rooms["S2"])
	_expect(view._wall == Art.skin("ov_wall_skin", "S"), "a small house wears the skin by default")
	view.free()
	# the map never does, and neither does a thread that no house owns
	var map_view := RoomView.new()
	map_view.set_room(rooms[RoomData.WORLD])
	_expect(map_view._wall == Art.tile("ov_wall", rooms[RoomData.WORLD].tileset), "the map keeps its hedge of racks")
	map_view.free()
	var orphan := RoomData.new()
	orphan.id = "X1"
	orphan.area = "M"
	orphan.tileset = "M"
	var orphan_view := RoomView.new()
	orphan_view.set_room(orphan)
	_expect(orphan_view._wall == Art.tile("ov_wall", "M"), "a room that no house owns keeps the plain look")
	orphan_view.free()
	_marks.append("view")
