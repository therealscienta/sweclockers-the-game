# res://scripts/fx/strip_fx.gd
class_name StripFx
extends Node2D
## One animated strip of square frames of the juice pass (M6), played once: `cell` px a side, `fps` a second, drawn with its top
## left on the node's position. It frees itself after the last frame, or stays on it (`stay`) for whoever owns it to free. P-06's
## strips (`assets/fx/`) are what it plays; a missing file means no node at all (`make` returns null), as in the battle's effects.

const DEFAULT_FPS := 12.0

var sheet: Texture2D
var cell := 16
var frames := 4
var fps := DEFAULT_FPS
## Stays on its last frame instead of freeing itself (the +Like popup's thumbs-up; the popup frees it).
var stay := false

var _age := 0.0


## A strip of `file` (a PNG of assets/fx) with its top left at `at`, or null when the file is not drawn.
static func make(file: String, at: Vector2, frame_size := 16, speed := DEFAULT_FPS) -> StripFx:
	var path := "res://assets/fx/%s.png" % file
	if not ResourceLoader.exists(path):
		return null
	var fx := StripFx.new()
	fx.sheet = load(path)
	fx.cell = frame_size
	fx.frames = maxi(fx.sheet.get_width() / frame_size, 1)
	fx.fps = speed
	fx.position = at.floor()
	return fx


func frame() -> int:
	return mini(int(_age * fps), frames - 1)


func finished() -> bool:
	return _age >= float(frames) / fps


func advance(delta: float) -> void:
	_age += delta


func _process(delta: float) -> void:
	advance(delta)
	if finished() and not stay:
		queue_free()
	else:
		queue_redraw()


func _draw() -> void:
	if sheet != null:
		draw_texture_rect_region(sheet, Rect2(0, 0, cell, cell), Rect2(frame() * cell, 0, cell, cell))
