# res://scripts/ui/cheat_flash.gd
class_name CheatFlash
extends CanvasLayer
## The cheat-on flash (Art Bible row `cheat_flash`): four 32x32 frames at 12 fps, gold and sky rays round the mascot. P-06's
## strip `assets/fx/spr_fx_cheat_flash_burst.png` is played when it exists; until then the same burst is drawn in code, in
## the same size and colours, so the PNG replaces it with no code change. Presentation only: the Cheat node decides when
## and where.

const SHEET_PATH := "res://assets/fx/spr_fx_cheat_flash_burst.png"
const CELL := 32
const FRAMES := 4
const FPS := 12.0
## Above the dialogue box (11) and below the Fade (100).
const LAYER_NUMBER := 12
## How far the code-drawn rays reach in each frame; the last frame is the rays breaking into dashes.
const REACH: Array[float] = [9.0, 13.0, 16.0, 14.0]

## The strip to play; the PNG when it exists, set it for a test.
var sheet: Texture2D

var _burst: Burst
var _elapsed := 0.0


## The flash itself: one frame of the strip, or the code-drawn burst when there is no strip.
class Burst extends Node2D:
	var sheet: Texture2D
	var frame := 0

	func _draw() -> void:
		if sheet != null:
			draw_texture_rect_region(sheet, Rect2(0, 0, CELL, CELL), Rect2(frame * CELL, 0, CELL, CELL))
			return
		var centre := Vector2(CELL, CELL) * 0.5
		var reach := REACH[frame]
		for k in 8:
			var dir := Vector2.RIGHT.rotated(k * TAU / 8.0)
			var colour := Palette.GOLD if k % 2 == 0 else Palette.SKY
			for r in range(2, int(reach) + 1):
				if frame == FRAMES - 1 and r < 11:  # the last frame is dashes
					continue
				var width := maxi(roundi(lerpf(4.0, 1.0, float(r) / reach)), 1)
				var at := (centre + dir * float(r)).floor() - Vector2(width, width) * 0.5
				draw_rect(Rect2(at.floor(), Vector2(width, width)), colour)
		var core := 2 + frame if frame < FRAMES - 1 else 2
		draw_rect(Rect2(centre - Vector2(core, core), Vector2(core, core) * 2.0), Palette.PAPER)


func _ready() -> void:
	layer = LAYER_NUMBER
	_burst = Burst.new()
	_burst.visible = false
	add_child(_burst)
	set_process(false)


## True while the frames run.
func playing() -> bool:
	return _burst != null and _burst.visible


## The frame on show (0 to FRAMES - 1), or -1 when nothing plays.
func frame() -> int:
	return _burst.frame if playing() else -1


## Plays the burst once, centred on `at` (screen pixels).
func play(at: Vector2) -> void:
	if sheet == null and ResourceLoader.exists(SHEET_PATH):
		sheet = load(SHEET_PATH)
	_burst.sheet = sheet
	_burst.position = (at - Vector2(CELL, CELL) * 0.5).floor()
	_show(0)
	_elapsed = 0.0
	set_process(true)


func _process(delta: float) -> void:
	_elapsed += delta
	var index := int(_elapsed * FPS)
	if index >= FRAMES:
		_burst.visible = false
		set_process(false)
	elif index != _burst.frame:
		_show(index)


func _show(index: int) -> void:
	_burst.frame = index
	_burst.visible = true
	_burst.queue_redraw()
