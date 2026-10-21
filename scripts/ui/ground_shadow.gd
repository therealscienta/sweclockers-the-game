# res://scripts/ui/ground_shadow.gd
class_name GroundShadow
extends Control
## The oval a battle sprite stands on. The battle backdrops have no plinths, so the battle draws one under each pair of
## feet: solid ink in the middle, a checkerboard of ink round the edge so it reads as a soft shadow on light and dark walls
## (dusk, the other dark colour, is the wall of two backdrops). Every pixel is a palette pixel (no anti-aliasing). The
## node's position is the middle of the oval; `half` is its half width and height.
##
## The pixels are drawn as one texture per `half`, not as a 1x1 rect each: about 250 rects per oval made the battle cost
## 18 ms a frame in the web build (the browser's software GL pays per instance), and the one quad costs nothing.

static var _textures: Dictionary[Vector2i, Texture2D] = {}

var half := Vector2i(24, 4):
	set(value):
		half = value
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_texture(oval(half), -Vector2(half))


## The oval of half sizes `extent` as a (2 * extent.x + 1) by (2 * extent.y + 1) texture whose middle pixel is the oval's middle.
static func oval(extent: Vector2i) -> Texture2D:
	if not _textures.has(extent):
		var image := Image.create_empty(extent.x * 2 + 1, extent.y * 2 + 1, false, Image.FORMAT_RGBA8)
		for y in range(-extent.y, extent.y + 1):
			var span_out := _span(extent, y)
			var span_in := _span(extent - Vector2i(4, 2), y)
			for x in range(-span_out, span_out + 1):
				if (absi(y) <= extent.y - 2 and absi(x) <= span_in) or (x + y) % 2 == 0:
					image.set_pixel(x + extent.x, y + extent.y, Palette.INK)
		_textures[extent] = ImageTexture.create_from_image(image)
	return _textures[extent]


## Half the width of an ellipse of half sizes `h` on row `y`, or -1 when the row is outside it.
static func _span(h: Vector2i, y: int) -> int:
	if absi(y) > h.y:
		return -1
	var t := float(y) / (h.y + 0.5)
	return roundi(h.x * sqrt(1.0 - t * t))
