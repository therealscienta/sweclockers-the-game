# res://scripts/ui/ground_shadow.gd
class_name GroundShadow
extends Control
## The oval a battle sprite stands on. The battle backdrops have no plinths, so the battle draws one under each pair of
## feet: solid ink in the middle, a checkerboard of ink round the edge so it reads as a soft shadow on light and dark walls
## (dusk, the other dark colour, is the wall of two backdrops). Every pixel is a
## 1x1 rect of the palette (no anti-aliasing). The node's position is the middle of the oval; `half` is its half width and height.

var half := Vector2i(24, 4):
	set(value):
		half = value
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	for y in range(-half.y, half.y + 1):
		var span_out := _span(half, y)
		var span_in := _span(half - Vector2i(4, 2), y)
		for x in range(-span_out, span_out + 1):
			if absi(y) <= half.y - 2 and absi(x) <= span_in:
				draw_rect(Rect2(x, y, 1, 1), Palette.INK)
			elif (x + y) % 2 == 0:
				draw_rect(Rect2(x, y, 1, 1), Palette.INK)


## Half the width of an ellipse of half sizes `h` on row `y`, or -1 when the row is outside it.
func _span(h: Vector2i, y: int) -> int:
	if absi(y) > h.y:
		return -1
	var t := float(y) / (h.y + 0.5)
	return roundi(h.x * sqrt(1.0 - t * t))
