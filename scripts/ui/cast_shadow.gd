# res://scripts/ui/cast_shadow.gd
class_name CastShadow
extends RefCounted
## The shadows of the overworld (A5, docs/ART-BIBLE.md section 12.5 and docs/GDD-tech.md section 34): a prop's silhouette cast down and
## to the right (the light comes from the top left), the shade a wall leaves on the floor under and beside it, and the oval under a
## character's feet. Each is a palette colour, never blended: the shade of what it falls on (`shade_of`, the ramp of the Art Bible's
## section 1), one step darker than the floor.
##
## Every one is a small texture drawn once and kept, never a run of `draw_rect` calls: the web build pays for each instance
## (`GroundShadow.oval` made the battle's two shadows cost 18 ms a frame that way), and a quad costs nothing.

## The palette index of the shade of each palette colour, by the ramps of the Art Bible's section 1 (shade, base, light): ink and dusk
## shade to ink, steel to dusk, mist to steel, paper to mist, sand to brown, and a brown floor to maroon (the warm shade the mock-ups
## lay under props on Marknad's and Stationära's planks); the colours of a camp to the dark end of their ramp. The world's mid-tones
## (16 to 31) shade one step down the world's ramps: slate to dusk, pewter to steel, cloud to mist, walnut to ink, oak to brown, cream to
## sand, rust to maroon, ochre to oak, pine to ink, leaf to forest, teal to pine, aqua to teal, azure to navy, ice to sky, plum to ink and
## lilac to violet.
const SHADE_OF: Array[int] = [0, 0, 1, 2, 3, 7, 5, 0, 7, 8, 9, 0, 11, 1, 13, 1, 1, 2, 3, 0, 5, 6, 7, 20, 0, 11, 24, 26, 13, 14, 0, 15]
const TILE := RoomData.TILE
const OPAQUE := 0.5

static var _images: Dictionary[int, Image] = {}
static var _textures: Dictionary[String, Texture2D] = {}
static var _shades: Dictionary[int, Color] = {}


## The shade of what falls on a strip: the colour that most of its first tile is, one step down its ramp.
static func shade_on(strip: Texture2D) -> Color:
	var key := strip.get_instance_id()
	if not _shades.has(key):
		var image := _image(strip)
		var counts: Array[int] = []
		counts.resize(Palette.ALL.size())
		counts.fill(0)
		for y in mini(TILE, image.get_height()):
			for x in mini(TILE, image.get_width()):
				var at := image.get_pixel(x, y)
				if at.a >= OPAQUE:
					var i := _palette_index(at)
					if i >= 0:
						counts[i] += 1
		_shades[key] = Palette.ALL[SHADE_OF[counts.find(counts.max())]]
	return _shades[key]


static func _palette_index(color: Color) -> int:
	for i in Palette.ALL.size():
		if color.is_equal_approx(Palette.ALL[i]):
			return i
	return -1


## The opaque pixels of `region` of `texture` as a silhouette in `shade`, moved `offset` right and down: a texture of the region's size
## plus the offset, to be drawn on the tile's top left. Null when the region has no opaque pixel. Kept per texture, region and colour.
static func silhouette(texture: Texture2D, region: Rect2i, shade: Color, offset: Vector2i) -> Texture2D:
	var key := "s:%d:%d,%d:%s:%s" % [texture.get_instance_id(), region.position.x, region.position.y, shade.to_html(), offset]
	if not _textures.has(key):
		var source := _image(texture)
		var image := Image.create_empty(region.size.x + offset.x, region.size.y + offset.y, false, Image.FORMAT_RGBA8)
		for y in region.size.y:
			for x in region.size.x:
				if source.get_pixel(region.position.x + x, region.position.y + y).a >= OPAQUE:
					image.set_pixel(x + offset.x, y + offset.y, shade)
		_textures[key] = null if image.is_invisible() else ImageTexture.create_from_image(image)
	return _textures[key]


## The shade a wall leaves on the floor of one tile: `top` rows along the tile's north edge when a wall stands north of it and `side`
## columns along its west edge when one stands west. Null for neither.
static func band(top: int, side: int, wall_north: bool, wall_west: bool, shade: Color) -> Texture2D:
	if not wall_north and not wall_west:
		return null
	var key := "b:%d:%d:%s:%s:%s" % [top, side, wall_north, wall_west, shade.to_html()]
	if not _textures.has(key):
		var image := Image.create_empty(TILE, TILE, false, Image.FORMAT_RGBA8)
		if wall_north:
			image.fill_rect(Rect2i(0, 0, TILE, top), shade)
		if wall_west:
			image.fill_rect(Rect2i(0, 0, side, TILE), shade)
		_textures[key] = ImageTexture.create_from_image(image)
	return _textures[key]


## The oval under a character's feet, `half` wide and tall from its middle pixel: solid, in one colour, with its corners cut so it
## reads as round at 5 rows.
static func oval(half: Vector2i, shade: Color) -> Texture2D:
	var key := "o:%s:%s" % [half, shade.to_html()]
	if not _textures.has(key):
		var image := Image.create_empty(half.x * 2 + 1, half.y * 2 + 1, false, Image.FORMAT_RGBA8)
		for y in range(-half.y, half.y + 1):
			var span := roundi(half.x * sqrt(1.0 - pow(float(y) / (half.y + 0.5), 2.0)))
			image.fill_rect(Rect2i(half.x - span, y + half.y, span * 2 + 1, 1), shade)
		_textures[key] = ImageTexture.create_from_image(image)
	return _textures[key]


## Puts the oval under a character sprite (a child drawn behind it, so it follows every step and sorts with its owner). `feet` is the
## middle of the oval on the tile the sprite's node stands at the top left of.
static func attach_oval(actor: Sprite2D, half: Vector2i, shade: Color, feet := Vector2(TILE / 2.0, TILE - 3.0)) -> Sprite2D:
	var oval_sprite := Sprite2D.new()
	oval_sprite.name = &"Shadow"
	oval_sprite.texture = oval(half, shade)
	oval_sprite.centered = true
	oval_sprite.show_behind_parent = true
	oval_sprite.position = feet.floor() + Vector2(0.5, 0.5)
	actor.add_child(oval_sprite)
	return oval_sprite


static func _image(texture: Texture2D) -> Image:
	var key := texture.get_instance_id()
	if not _images.has(key):
		_images[key] = texture.get_image()
	return _images[key]
