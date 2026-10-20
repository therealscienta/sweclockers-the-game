# res://scripts/fx/pixel_burst.gd
class_name PixelBurst
extends Node2D
## A handful of square specks that fly out of a point and fall: the juice pass's particles (M6). They are drawn the way the
## Art Bible allows: palette colours only (the specks of a kind are `Palette` constants), whole-pixel positions, no alpha
## and no rotation. A speck is 2 px and shrinks to 1 px in its last part, then blinks out, which is how an 8-bit game fades.
## The numbers come from a generator of its own, seeded by a counter, so a burst never uses (or moves) a mode's dice and the
## same burst always looks the same. Presentation only: whoever spawns it decides where, a burst frees itself when it is out.
##
## Kinds: `like` (gold, orange and paper, up and out: a +Like), `coin` (gold and paper: a stage coin), `stomp` (mist and
## steel dust), `spark` (paper, gold and orange: a hit on a boss) and `blast` (orange, red, gold and paper: a boss's defeat).

const KINDS: Dictionary[StringName, Dictionary] = {
	&"like": {
		"colors": [Palette.GOLD, Palette.GOLD, Palette.ORANGE, Palette.PAPER], "count": 8, "speed": Vector2(14.0, 44.0),
		"lift": 34.0, "gravity": 120.0, "life": Vector2(0.45, 0.8),
	},
	&"coin": {
		"colors": [Palette.GOLD, Palette.PAPER, Palette.GOLD], "count": 5, "speed": Vector2(10.0, 30.0),
		"lift": 26.0, "gravity": 110.0, "life": Vector2(0.3, 0.55),
	},
	&"stomp": {
		"colors": [Palette.MIST, Palette.PAPER, Palette.STEEL], "count": 6, "speed": Vector2(14.0, 40.0),
		"lift": 18.0, "gravity": 100.0, "life": Vector2(0.25, 0.45),
	},
	&"spark": {
		"colors": [Palette.PAPER, Palette.GOLD, Palette.ORANGE], "count": 8, "speed": Vector2(20.0, 56.0),
		"lift": 24.0, "gravity": 90.0, "life": Vector2(0.3, 0.6),
	},
	&"blast": {
		"colors": [Palette.ORANGE, Palette.RED, Palette.GOLD, Palette.PAPER], "count": 12, "speed": Vector2(24.0, 70.0),
		"lift": 30.0, "gravity": 80.0, "life": Vector2(0.4, 0.8),
	},
}
## A speck is this big for the first LARGE_SHARE of its life, then 1 px, and blinks for the last BLINK_SHARE.
const LARGE_SIZE := 2
const LARGE_SHARE := 0.5
const BLINK_SHARE := 0.25
const BLINK_HZ := 20.0

## Seeds the bursts one after the other, so each has its own pattern and a run is repeatable.
static var _serial := 0

## The specks left: `{pos: Vector2, vel: Vector2, life: float, age: float, color: Color}` each.
var specks: Array[Dictionary] = []
var kind: StringName = &"like"

var _gravity := 100.0


## A burst of `kind` at `at` (in the parent's coordinates), `count` specks (the kind's own number when it is -1). A kind that
## does not exist makes nothing.
static func spawn(parent: Node, kind_id: StringName, at: Vector2, count := -1) -> PixelBurst:
	if not KINDS.has(kind_id) or parent == null:
		return null
	var burst := PixelBurst.new()
	burst.position = at.floor()
	burst.launch(kind_id, count)
	parent.add_child(burst)
	return burst


## Throws the specks. Public so a check can build a burst without a tree.
func launch(kind_id: StringName, count := -1) -> void:
	kind = kind_id
	var spec: Dictionary = KINDS[kind_id]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 * (_serial + 1)
	_serial += 1
	var colors: Array = spec.colors
	var speed: Vector2 = spec.speed
	var life: Vector2 = spec.life
	_gravity = float(spec.gravity)
	var total: int = int(spec.count) if count < 0 else count
	specks.clear()
	for i in total:
		# Evenly spread round the circle with a little jitter, so the burst reads as a burst and not as a clump.
		var angle := (float(i) + rng.randf_range(-0.3, 0.3)) / float(maxi(total, 1)) * TAU
		var velocity := Vector2.RIGHT.rotated(angle) * rng.randf_range(speed.x, speed.y)
		velocity.y -= float(spec.lift)
		specks.append({
			"pos": Vector2.ZERO, "vel": velocity, "life": rng.randf_range(life.x, life.y), "age": 0.0,
			"color": colors[rng.randi() % colors.size()],
		})


func _process(delta: float) -> void:
	advance(delta)
	if specks.is_empty():
		queue_free()
	else:
		queue_redraw()


## Moves the specks `delta` seconds on and drops the ones that are out of life.
func advance(delta: float) -> void:
	for i in range(specks.size() - 1, -1, -1):
		var speck := specks[i]
		speck.age = float(speck.age) + delta
		if speck.age >= speck.life:
			specks.remove_at(i)
			continue
		var velocity: Vector2 = speck.vel
		velocity.y += _gravity * delta
		speck.vel = velocity
		speck.pos = Vector2(speck.pos) + velocity * delta


## How big a speck is now (0 while it is in a blink's gap): 2 px, then 1 px.
func speck_size(speck: Dictionary) -> int:
	var share: float = float(speck.age) / float(speck.life)
	if share >= 1.0 - BLINK_SHARE and int(float(speck.age) * BLINK_HZ) % 2 == 0:
		return 0
	return LARGE_SIZE if share < LARGE_SHARE else 1


func _draw() -> void:
	for speck in specks:
		var size := speck_size(speck)
		if size > 0:
			draw_rect(Rect2(Vector2(speck.pos).floor(), Vector2(size, size)), speck.color)
