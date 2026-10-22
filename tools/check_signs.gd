# res://tools/check_signs.gd
extends SceneTree
## Headless check of A5's town signs (docs/GDD-tech.md section 34, docs/ART-BIBLE.md section 12.4). Run:
## godot --headless --fixed-fps 60 --path . --script res://tools/check_signs.gd   (`-- data` or `engine` runs one part)
## Part `data` reads data/town_signs.csv and the tileset: each of the seven towns has one sign, hung on two tiles of hedge directly above
## the town's own yard, a strip of two frames of 2x1 tiles in the 16 colours that differ (the detail that moves), none on a door, a prop or
## a front. Part `engine` plays the real Overworld: the map has a sprite for each sign, two frames of 32x16, stepped at 2 fps with the other
## animated props, and a room that is not the map has none. What is drawn is shoot_map.gd's to say.
## Prints "SIGNS CHECK PASS" (exit 0), or every failure (exit 1).

const PARTS: Array[String] = ["data", "engine"]
const TILE := 16
const TOWNS: Array[String] = ["S", "M", "F", "D", "G", "K", "O"]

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
	if "data" in wanted:
		_data()
	if "engine" in wanted:
		await _engine()
	if _marks != wanted:
		_failures.append("a part ended early (marks: %s)" % ", ".join(_marks))
	if _failures.is_empty():
		print("SIGNS CHECK PASS")
		quit(0)
	else:
		for f in _failures:
			printerr("SIGNS CHECK FAIL: ", f)
		quit(1)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)


func _in_palette(c: Color) -> bool:
	for p in Palette.ALL:
		if c.is_equal_approx(p):
			return true
	return false


# ---- part 1: the data ----

func _data() -> void:
	var rooms := RoomData.load_all()
	var map: RoomData = rooms[RoomData.WORLD]
	_expect(map.signs.size() == TOWNS.size(), "the map has %d signs, one for each town (%d)" % [TOWNS.size(), map.signs.size()])
	var seen: Dictionary[String, Vector2i] = {}
	for tile: Vector2i in map.signs:
		var id: String = map.signs[tile]
		var town := id.trim_prefix("ov_town_sign_").to_upper()
		_expect(town in TOWNS and not seen.has(town), "%s: a sign of a town, once" % id)
		seen[town] = tile
		for dx in 2:
			var at := tile + Vector2i(dx, 0)
			_expect(map.glyph(at) == "#" and not map.props.has(at) and not map.clerks.has(at) and not map.doors.has(at) and not map.objects.has(at), "%s: its tile %s is plain hedge" % [id, str(at)])
			_expect(map.region_at(at + Vector2i.DOWN) == town and map.glyph(at + Vector2i.DOWN) == ".", "%s: it hangs above the yard of its own town at %s" % [id, str(at)])
		# the picture: a strip of two frames of two tiles, whole palette pixels, and the frames differ
		var strip := Art.tile(id, "MAP")
		_expect(strip != null and strip.get_width() == 4 * TILE and strip.get_height() == TILE, "%s is a strip of 4 cells" % id)
		if strip == null:
			continue
		var image := strip.get_image()
		var halves: Array[PackedByteArray] = []
		for frame in 2:
			halves.append(image.get_region(Rect2i(frame * 2 * TILE, 0, 2 * TILE, TILE)).get_data())
		_expect(halves[0] != halves[1], "%s: its two frames differ, one detail moves" % id)
		var whole := true
		for y in TILE:
			for x in image.get_width():
				var at := image.get_pixel(x, y)
				whole = whole and (at.a == 0.0 or (at.a == 1.0 and _in_palette(at)))
		_expect(whole, "%s is whole palette pixels" % id)
	_expect(seen.size() == TOWNS.size(), "every town has its sign (%s)" % ", ".join(seen.keys()))
	for tile: Vector2i in map.signs:  # two signs never touch
		for other: Vector2i in map.signs:
			_expect(tile == other or absi(tile.x - other.x) > 1 or tile.y != other.y, "%s and %s do not overlap" % [str(tile), str(other)])
	_marks.append("data")


# ---- part 2: the engine ----

func _engine() -> void:
	_ow = (load("res://scenes/modes/overworld.tscn") as PackedScene).instantiate()
	root.add_child(_ow)
	await process_frame
	_ow.start(RoomData.WORLD, Vector2i(9, 5), Vector2i.UP)
	await process_frame
	await process_frame
	var props: Node = _ow.get_node("World/Props")
	var signs: Array[Sprite2D] = []
	for child in props.get_children():
		if child is Sprite2D and (child as Sprite2D).texture.get_width() == 4 * TILE:
			signs.append(child)
	var map: RoomData = _ow.room
	_expect(signs.size() == map.signs.size(), "a sprite for each sign (%d of %d)" % [signs.size(), map.signs.size()])
	for sprite in signs:
		_expect(sprite.hframes == 2 and not sprite.centered and map.signs.has(Vector2i(sprite.position / TILE)), "a sign is two frames drawn from its tile's top left (%s)" % str(sprite.position))
		_expect(is_equal_approx(float(sprite.get_meta(&"fps")), 2.0) and _ow._anim_sprites.has(sprite), "and stepped at 2 fps with the animated props")
	# it moves: the frame follows the clock, and both frames are shown
	var shown: Dictionary[int, bool] = {}
	for step in 8:
		_ow._time = step * 0.25
		_ow._process(0.0)
		shown[signs[0].frame] = true
	_expect(shown.size() == 2, "both frames of a sign are shown over a few seconds (%s)" % str(shown.keys()))
	# a house interior has no sign
	_ow.start("M1", Vector2i(9, 5), Vector2i.DOWN)
	await process_frame
	await process_frame
	var wide := 0
	for child in props.get_children():
		if child is Sprite2D and (child as Sprite2D).texture.get_width() == 4 * TILE:
			wide += 1
	_expect(wide == 0, "a room that is not the map hangs no sign")
	_marks.append("engine")
