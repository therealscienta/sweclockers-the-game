# res://scripts/ui/hp_bar.gd
class_name HpBar
extends Control
## The HP bar of Art Bible section 7: a steel bracket frame of `cells` 8 px cells, 6 px high, filled from the left in lime
## above half, gold above a quarter and red below (colour and pattern, so it reads without colour). It draws P-06's
## cells (`spr_ui_hp_bar_*`) and, until they are in the repo, plain rectangles of the same size. `value` is the filled share 0 to 1.

const CELL := 8
const HEIGHT := 6

@export var cells := 6:
	set(count):
		cells = maxi(count, 1)
		custom_minimum_size = Vector2(cells * CELL + 2, HEIGHT)
		size = custom_minimum_size
		queue_redraw()

## The filled share, 0 to 1. Any value above 0 shows at least one pixel, so a nearly empty bar is never mistaken for an empty one.
var value := 1.0:
	set(share):
		value = clampf(share, 0.0, 1.0)
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(cells * CELL + 2, HEIGHT)
	size = custom_minimum_size


## The width in pixels the fill covers.
func fill_width() -> int:
	var inner := cells * CELL
	if value <= 0.0:
		return 0
	return clampi(roundi(inner * value), 1, inner)


func _draw() -> void:
	var inner := cells * CELL
	var width := fill_width()
	var fill_name := "fill_hi" if value > 0.5 else ("fill_mid" if value > 0.25 else "fill_lo")
	var left := BattleArt.hp_cell("cap_l")
	var tray := BattleArt.hp_cell("empty")
	var fill := BattleArt.hp_cell(fill_name)
	if left == null or tray == null or fill == null:
		draw_rect(Rect2(0, 0, inner + 2, HEIGHT), Palette.STEEL)
		draw_rect(Rect2(1, 1, inner, HEIGHT - 2), Palette.DUSK)
		var color := Palette.LIME if value > 0.5 else (Palette.GOLD if value > 0.25 else Palette.RED)
		if width > 0:
			draw_rect(Rect2(1, 1, width, HEIGHT - 2), color)
		return
	# cap_l's last column is the frame's first, cap_r's first column its last; the cells sit between them (rows 1 to 6 of each).
	draw_texture(left, Vector2(-(CELL - 1), -1))
	for i in cells:
		draw_texture(tray, Vector2(1 + i * CELL, -1))
	draw_texture(BattleArt.hp_cell("cap_r"), Vector2(1 + inner, -1))
	var x := 0
	while x < width:
		var part := mini(CELL, width - x)
		draw_texture_rect_region(fill, Rect2(1 + x, -1, part, CELL), Rect2(0, 0, part, CELL))
		x += CELL
