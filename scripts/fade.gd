# res://scripts/fade.gd
class_name Fade
extends CanvasLayer
## Full-screen ink fade for room changes and, later, encounter transitions: `await fade_out()`, change the scene,
## `await fade_in()`. The alpha moves in quarter steps so no colour outside the palette ramp shows for long.

const FADE_SEC := 0.15
const ALPHA_STEP := 0.25

@onready var _rect: ColorRect = $Rect


func fade_out(sec := FADE_SEC) -> void:
	await _fade_to(1.0, sec)


func fade_in(sec := FADE_SEC) -> void:
	await _fade_to(0.0, sec)


## Covers the view at once (a scene that starts under the ink, such as the title after Till titelskärmen).
func cover() -> void:
	_set_alpha(1.0)


## True while the ink shows at all: whatever happens on the screen now is not seen (the juice pass holds its popups back).
func covered() -> bool:
	return _rect.color.a > 0.0


func _fade_to(alpha: float, sec: float) -> void:
	var tween := create_tween()
	tween.tween_method(_set_alpha, _rect.color.a, alpha, sec)
	await tween.finished


func _set_alpha(alpha: float) -> void:
	_rect.color.a = snappedf(alpha, ALPHA_STEP)
