# res://scripts/fx/shake.gd
class_name Shake
extends RefCounted
## Screen shake for the juice pass (M6): a picture that is moved in whole pixels along a fixed zig-zag, one step per jolt
## (FX_SHAKE_STEP_SEC), with a size that falls to nothing over the shake's time. No random numbers (a shake never touches a
## mode's dice) and no fractions (the Art Bible's whole-pixel rule). A mode owns one, calls `kick()` at an impact, `tick()` once a
## frame and puts `offset()` on whatever it shakes (the battle scene, a stage's camera). Pure: it names no autoload, so a
## `--script` check can load it; the sizes and times are the constants `FX_*` that the mode passes in.
##
## `enabled` is the player's setting (Inställningar, Skärmskakning), shared by every mode: `Settings` loads and stores it.

## The jolts, in order; each is multiplied by the size of the moment (a jolt of 0 on an axis stays 0).
const ZIGZAG: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(0, 1), Vector2i(0, -1),
]

## The player's setting. A shake that is asked for while it is off is dropped; one that runs is left to run out.
static var enabled := true

var step_sec := 0.033

var _pixels := 0
var _total := 0.0
var _left := 0.0
var _clock := 0.0
var _step := 0


func _init(step_seconds := 0.033) -> void:
	step_sec = maxf(step_seconds, 0.001)


## A jolt of `pixels` that dies away over `seconds`. A weaker one than what is still shaking is ignored; a stronger one takes over.
func kick(pixels: int, seconds: float) -> void:
	if not enabled or pixels <= 0 or seconds <= 0.0:
		return
	if pixels < size():
		return
	_pixels = pixels
	_total = seconds
	_left = seconds
	_clock = 0.0


func tick(delta: float) -> void:
	if _left <= 0.0:
		return
	_left = maxf(_left - delta, 0.0)
	_clock += delta
	while _clock >= step_sec:
		_clock -= step_sec
		_step += 1


## True while the picture is still moving.
func active() -> bool:
	return _left > 0.0


## How many pixels the jolt of this moment reaches: the shake's size, ceiled so it takes the last pixel to the end.
func size() -> int:
	if _left <= 0.0:
		return 0
	return ceili(float(_pixels) * _left / _total)


## Where the picture stands now, in whole pixels from where it rests.
func offset() -> Vector2i:
	return ZIGZAG[_step % ZIGZAG.size()] * size()


## Stops at once and puts the picture back (a pause, a mode that ends).
func reset() -> void:
	_pixels = 0
	_total = 0.0
	_left = 0.0
	_clock = 0.0
