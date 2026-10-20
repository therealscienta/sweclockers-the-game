# res://scripts/fx/like_fx.gd
class_name LikeFx
extends CanvasLayer
## The overlay of the juice pass (M6) that says "you got something": a +N Likes popup over the mascot (P-06's `like_plus` strip, the
## thumbs-up rising 6 px, with the number in the font beside it) and a burst of gold specks, and the rank-up burst round the
## mascot when the banner comes up. Presentation only: it listens to `Profile.likes_changed` and the HUD's `banner_shown`, and
## the nodes it makes free themselves.
##
## A change in the Likes that happens under the ink (an encounter pays while the screen is covered) waits for the fade to lift,
## so the player sees it. Where it shows follows the Konami flash: the running mode's `cheat_spot()`, else the overworld's
## `player_center()`; a full-screen screen that is open says where its own Likes are with `like_spot()` or, with no such hook,
## gets no popup (the world is hidden behind it). A text that goes away by itself stays up as long as it takes to read.

const LAYER_NUMBER := 12  # with the Konami flash: above the dialogue box (11), below the quest toast (13)
const LIKE_CELL := 16
const RANK_CELL := 32
## The popup's top left is this far above the mascot's middle, so it clears his head.
const POP_LIFT := 26.0
## The last part of a popup blinks out, as a speck does.
const BLINK_SEC := 0.25
const GAP := 2

var overworld: Overworld

var _hud: Hud
var _fade: Fade
var _pending := 0  ## Likes gained that wait for the screen to be seen
var _rank_waiting := false
## What the last flush made (a check reads them).
var pops := 0
var rank_bursts := 0


## The +N popup: the thumbs-up strip with the number beside it; stays `hold` seconds, the last BLINK_SEC of them blinking.
class Pop extends Node2D:
	var strip: StripFx
	var label: Label
	var hold := 1.0
	var _age := 0.0

	func advance(delta: float) -> void:
		_age += delta
		visible = not (_age > hold - BLINK_SEC and int(_age * 20.0) % 2 == 0)

	func finished() -> bool:
		return _age >= hold

	func _process(delta: float) -> void:
		advance(delta)
		if finished():
			queue_free()


func _ready() -> void:
	layer = LAYER_NUMBER
	process_mode = Node.PROCESS_MODE_ALWAYS


## Listens to the Likes and the rank banner. `fade` is the ink fade whose cover holds a pop back.
func begin(world: Overworld, hud: Hud, fade: Fade) -> void:
	overworld = world
	_hud = hud
	_fade = fade
	Profile.likes_changed.connect(_on_likes_changed)
	if hud != null:
		hud.banner_shown.connect(func(_rank: int) -> void: _rank_waiting = true)


func _on_likes_changed(_likes: int, delta: int) -> void:
	if delta > 0 and Profile.in_game:
		_pending += delta


func _process(_delta: float) -> void:
	if _pending <= 0 and not _rank_waiting:
		return
	if _fade != null and _fade.covered():
		return
	var spot: Variant = spot_for_likes()
	if _pending > 0:
		if spot != null:
			pop(spot, _pending)
		_pending = 0
	if _rank_waiting:
		_rank_waiting = false
		var mascot: Variant = mascot_spot()
		if mascot != null:
			rank_burst(mascot)


## Where the Likes show: the open screen's own spot, nothing when a screen without one covers the world, else the mascot.
func spot_for_likes() -> Variant:
	var screen := get_tree().get_first_node_in_group(&"modal_screen") if is_inside_tree() else null
	if screen != null:
		return screen.call(&"like_spot") if screen.has_method(&"like_spot") else null
	return mascot_spot()


## The middle of the mascot on screen, or null when there is none to point at (no mode and no room).
func mascot_spot() -> Variant:
	var mode: Node = EncounterManager.mode_node if EncounterManager.running else null
	if is_instance_valid(mode) and mode.has_method(&"cheat_spot"):
		return mode.call(&"cheat_spot")
	if is_instance_valid(overworld) and overworld.room != null:
		return overworld.player_center()
	return null


## +`amount` over `spot` (screen pixels): the strip, the number and a burst of specks. Returns the popup.
func pop(spot: Vector2, amount: int) -> Pop:
	var text := "+%d" % amount
	var popup := Pop.new()
	popup.hold = maxf(Game.const_float("FX_LIKE_POP_SEC"), Game.read_sec(text))
	var label := Label.new()
	label.text = text
	label.add_theme_color_override(&"font_color", Palette.GOLD)
	label.size = Vector2(text.length() * 8, 8)
	var width := float(LIKE_CELL + GAP + text.length() * 8)
	var origin := Vector2(floorf(spot.x - width * 0.5), floorf(spot.y - POP_LIFT))
	origin.x = clampf(origin.x, 0.0, Game.VIEW_SIZE.x - width)
	origin.y = clampf(origin.y, 0.0, Game.VIEW_SIZE.y - float(LIKE_CELL))
	popup.position = origin
	var strip := StripFx.make("spr_fx_like_plus_pop", Vector2.ZERO, LIKE_CELL)
	if strip != null:
		strip.stay = true
		popup.strip = strip
		popup.add_child(strip)
	label.position = Vector2(LIKE_CELL + GAP, 4 - 3)  # the font's caps sit 3 px below the top of a Label (Hud.TEXT_RISE)
	popup.label = label
	popup.add_child(label)
	add_child(popup)
	PixelBurst.spawn(self, &"like", origin + Vector2(LIKE_CELL * 0.5, LIKE_CELL * 0.5), Game.const_int("FX_LIKE_SPECKS"))
	pops += 1
	return popup


## The rank-up burst, centred on the mascot (the strip is drawn for the 16x16 mascot's middle).
func rank_burst(spot: Vector2) -> StripFx:
	var strip := StripFx.make("spr_fx_rankup_burst", spot - Vector2(RANK_CELL, RANK_CELL) * 0.5, RANK_CELL)
	if strip == null:
		return null
	add_child(strip)
	rank_bursts += 1
	return strip
