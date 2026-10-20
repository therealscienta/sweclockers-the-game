# res://scripts/modes/stage_enemies.gd
class_name StageEnemies
extends RefCounted
## The five trolls and bots of the boss stages (S7, docs/GDD-systems.md section 5). Each has 1 HP (one stomp), and each
## shows a tell (a shake, a crouch, a wind-up, a red mark) before it acts. The layout only says `b`; `data/stages.csv`
## lists the types left to right, and `spawn()` makes the actors. Sprites are the `spr_enemy_<id>_st_<anim>.png` strips
## in assets/foes/ (P-06): `walk`, `act` (the tell and the action, frame by state) and `hurt` (left behind for a moment
## when a stomp lands). An enemy whose strip is missing draws a placeholder of palette rectangles. Hit boxes are in
## data/stage_boxes.csv, sized to the silhouettes.

const TILE := StageData.TILE


## Makes the enemy (a pack of `SE_SPAM_PACK` for a Spambotten) of one `b` tile, unless its key was stomped since the
## last checkpoint.
static func spawn(stage: Stage, type: String, tile: Vector2i, key: String) -> void:
	var floor_y := float(stage.data.floor_row(tile) * TILE)
	var centre := Vector2(tile.x * TILE + TILE * 0.5, floor_y)
	match type:
		"bait":
			_place(stage, Bait.new(), centre, key)
		"pedant":
			_place(stage, Pedant.new(), centre, key)
		"whiner":
			_place(stage, Whiner.new(), centre, key)
		"scalper":
			_place(stage, Scalper.new(), centre, key)
		"spam":
			var pack := Game.const_int("SE_SPAM_PACK")
			for i in pack:
				var bot := SpamBot.new()
				bot.phase = float(i) / float(pack)
				_place(stage, bot, Vector2(centre.x + i * Game.const_float("SE_SPAM_GAP"), tile.y * TILE + TILE), "%s.%d" % [key, i])
		_:
			push_error("StageEnemies: unknown enemy type '%s'" % type)


static func _place(stage: Stage, enemy: Enemy, at: Vector2, key: String) -> void:
	if stage.is_killed(key):
		enemy.free()
		return
	enemy.key = key
	enemy.position = at
	enemy.home = at
	stage.add_actor(enemy)
	enemy.ready_up()


## Shared by all five: facing, the walk that turns at walls and edges, the sight tests and the drawing switch.
class Enemy extends StageActor:
	var sprite_id := ""
	var facing := -1
	var home := Vector2.ZERO
	var _state := 0
	var _t := 0.0
	var _anim := 0.0

	func _init() -> void:
		stompable = true
		damage_pct = Game.const_float("ST_CONTACT_PCT")

	func ready_up() -> void:
		pass

	func _near() -> bool:
		return stage.camera_rect().grow(Game.const_float("SE_ACTIVE_MARGIN")).has_point(Vector2(position.x, position.y - 8.0))

	func _dist() -> Vector2:
		return stage.player.position - position

	func _face_player() -> void:
		facing = 1 if stage.player.position.x >= position.x else -1

	## Within `tiles` tiles sideways and about the same height.
	func _sees_player(tiles: float, height := 40.0) -> bool:
		var d := _dist()
		return absf(d.x) <= tiles * TILE and absf(d.y) <= height

	## One step in `facing` at `speed`; turns round and returns false at a wall or an edge.
	func _walk(speed: float, dt: float) -> bool:
		var step := speed * dt
		var lead := position.x + facing * (box.x * 0.5 + step)
		var blocked := stage.world.solid_in(Rect2(lead - 1.0, position.y - box.y + 1.0, 2.0, box.y - 2.0))
		if blocked or not stage.world.supports(lead, position.y + 1.0):
			facing = -facing
			return false
		position.x += facing * step
		return true

	## The strip `spr_enemy_<id>_st_<anim>.png` in assets/foes, or null.
	func _strip(anim: String) -> Texture2D:
		return StageArt.strip("foes", "spr_enemy_%s_%s" % [sprite_id, anim])

	## A stomp leaves the `hurt` frame behind for a moment.
	func die(by_player := false) -> void:
		var was_dead := dead
		super(by_player)
		if by_player and not was_dead:
			StageArt.leave_ghost(stage, _strip("hurt"), 0, position, facing < 0)

	## Which frame of the `act` strip the state calls for (the tell, then the action), or -1 for the `walk` strip.
	func _act_frame() -> int:
		return -1

	## The `act` frame of the state when it is drawn, or false while the strip is missing and the `walk` frames stand in.
	func _draw_act() -> bool:
		var texture := _strip("act")
		var index := _act_frame()
		if texture == null or index < 0:
			return false
		StageArt.draw_frame(self, texture, mini(index, texture.get_width() / texture.get_height() - 1), Vector2.ZERO, facing < 0)
		return true

	func _draw() -> void:
		var step := int(_anim * 8.0)
		_paint(step)

	func _paint(_step: int) -> void:
		pass


class Bait extends Enemy:
	enum S { HIDDEN, TELL, LUNGE, REST }

	func _init() -> void:
		super()
		sprite_id = "troll_bait_st"
		box = StageData.box("bait")
		harmful = false
		stompable = false

	func tick(dt: float) -> void:
		_anim += dt
		match _state:
			S.HIDDEN:
				if _near() and _sees_player(Game.const_float("SE_BAIT_TRIGGER_TILES"), 24.0):
					_state = S.TELL
					_t = Game.const_float("SE_BAIT_TELL_SEC")
					_face_player()
			S.TELL:
				_t -= dt
				if _t <= 0.0:
					_state = S.LUNGE
					_t = Game.const_float("SE_BAIT_LUNGE_SEC")
					harmful = true
					stompable = true
					_face_player()
			S.LUNGE:
				_t -= dt
				var moved := _walk(Game.const_float("SE_BAIT_LUNGE_SPEED"), dt)
				if not moved or _t <= 0.0:
					_state = S.REST
					_t = Game.const_float("SE_BAIT_REST_SEC")
			S.REST:
				_t -= dt
				if _t <= 0.0:
					if _sees_player(Game.const_float("SE_BAIT_TRIGGER_TILES"), 24.0):
						_state = S.TELL
						_t = Game.const_float("SE_BAIT_TELL_SEC")
						_face_player()
					else:
						_state = S.HIDDEN
						harmful = false
						stompable = false
		queue_redraw()

	## act: the pop-out for the tell, the lunge for the lunge.
	func _act_frame() -> int:
		return 0 if _state == S.TELL else (1 if _state == S.LUNGE else -1)

	func _paint(step: int) -> void:
		if _draw_act():
			if _state == S.TELL:
				StageArt.draw_alert(self, Vector2(0, -box.y - 2.0), _anim)
			return
		if _state == S.HIDDEN or _state == S.TELL:
			var shake := (int(_anim * 30.0) % 2) * 2 - 1 if _state == S.TELL else 0
			draw_rect(Rect2(-6 + shake, -4, 12, 4), StageArt.INK)
			draw_rect(Rect2(-5 + shake, -3, 10, 2), Palette.SAND)
			draw_rect(Rect2(-2 + shake, -4, 4, 1), Palette.BROWN)
			if _state == S.TELL:
				StageArt.draw_alert(self, Vector2(0, -6), _anim)
			return
		var texture := _strip("walk")
		if texture != null:
			StageArt.draw_frame(self, texture, step, Vector2.ZERO, facing < 0)
			return
		StageArt.draw_person(self, Vector2.ZERO, facing < 0, Palette.FOREST, Palette.LIME, step)
		draw_rect(Rect2(facing * 2 - 1, -13, 3, 1), Palette.RED)  # a frown


class Pedant extends Enemy:
	const THROW_POSE_SEC := 0.2
	enum S { WALK, TELL }
	var _cooldown := 1.2
	var _throw_pose := 0.0

	func _init() -> void:
		super()
		sprite_id = "troll_pedant_st"
		box = StageData.box("pedant")

	func tick(dt: float) -> void:
		_anim += dt
		_throw_pose = maxf(_throw_pose - dt, 0.0)
		match _state:
			S.WALK:
				_walk(Game.const_float("SE_PEDANT_SPEED"), dt)
				_cooldown -= dt
				if _cooldown <= 0.0 and _near() and _sees_player(Game.const_float("SE_PEDANT_SIGHT_TILES")):
					_state = S.TELL
					_t = Game.const_float("SE_PEDANT_TELL_SEC")
					_face_player()
			S.TELL:
				_t -= dt
				if _t <= 0.0:
					var ruler := Ruler.new()
					ruler.velocity = Vector2(facing * Game.const_float("SE_PEDANT_SHOT_SPEED"), 0.0)
					ruler.position = position + Vector2(facing * 9.0, -6.0)
					stage.add_actor(ruler)
					_throw_pose = THROW_POSE_SEC
					_state = S.WALK
					_cooldown = Game.const_float("SE_PEDANT_SHOT_SEC")
		queue_redraw()

	## act: the wind-up for the tell, the throw for a moment after the ruler leaves.
	func _act_frame() -> int:
		return 0 if _state == S.TELL else (1 if _throw_pose > 0.0 else -1)

	func _paint(step: int) -> void:
		var texture := _strip("walk")
		if _draw_act():
			pass
		elif texture != null:
			StageArt.draw_frame(self, texture, step, Vector2.ZERO, facing < 0)
		else:
			StageArt.draw_person(self, Vector2.ZERO, facing < 0, Palette.NAVY, Palette.PAPER, step if _state == S.WALK else 0)
			draw_rect(Rect2(facing * 2 - 1, -12, 3, 3), Palette.GOLD)  # the monocle
			var raised := -4 if _state == S.TELL else 0
			draw_rect(Rect2(facing * 6 - 1, -10 + raised, 2, 9), StageArt.INK)
			draw_rect(Rect2(facing * 6, -9 + raised, 1, 7), Palette.GOLD)
		if _state == S.TELL:
			StageArt.draw_alert(self, Vector2(0, -16), _anim)


## The ruler a Besserwissern throws: flies straight, hurts, cannot be stomped.
class Ruler extends StageActor:
	var velocity := Vector2.ZERO
	var _life := 4.0
	var _spin := 0.0

	func _init() -> void:
		box = Vector2(10, 4)
		damage_pct = Game.const_float("ST_CONTACT_PCT")

	func tick(dt: float) -> void:
		position += velocity * dt
		_life -= dt
		_spin += dt
		var out := not stage.camera_rect().grow(48.0).has_point(position)
		if _life <= 0.0 or out or stage.world.solid_in(hit_rect()):
			die(false)
		queue_redraw()

	func _draw() -> void:
		var tile := StageArt.tile_strip("st_ruler")  # fly: 2 frames of 16x16, drawn facing right, mirrored for a throw to the left
		if tile != null:
			StageArt.draw_frame(self, tile, int(_spin * 12.0), Vector2(0.0, 6.0), velocity.x < 0.0)
			return
		var tick_row := int(_spin * 12.0) % 2
		draw_rect(Rect2(-5, -4, 10, 4), StageArt.INK)
		draw_rect(Rect2(-4, -3, 8, 2), Palette.GOLD)
		for i in 4:
			draw_rect(Rect2(-3 + i * 2, -3 + tick_row, 1, 1), StageArt.INK)


class Whiner extends Enemy:
	func _init() -> void:
		super()
		sprite_id = "troll_whiner_st"
		box = StageData.box("whiner")

	func tick(dt: float) -> void:
		_anim += dt
		var limit := Game.const_float("SE_WHINER_RANGE_TILES") * TILE
		if absf(position.x - home.x) >= limit:
			facing = -1 if position.x > home.x else 1
		_walk(Game.const_float("SE_WHINER_SPEED"), dt)
		queue_redraw()

	func on_player_touch(player: StagePlayer) -> void:
		if player.can_stomp(hit_rect()):
			stomp(player)
		elif stage.hurt_player(damage_pct, position.x, self):
			var lost := stage.take_coins(Game.const_int("SE_WHINER_COIN_LOSS"), false)
			if not lost.is_empty():
				stage.toast_plural("boss_whiner", lost.size())

	func _paint(step: int) -> void:
		var texture := _strip("walk")
		if texture != null:
			StageArt.draw_frame(self, texture, step, Vector2.ZERO, facing < 0)
			return
		var bob := step % 2
		draw_rect(Rect2(-7, -8 + bob, 14, 8 - bob), StageArt.INK)
		draw_rect(Rect2(-6, -7 + bob, 12, 6 - bob), Palette.VIOLET)
		draw_rect(Rect2(facing * 3 - 1, -6, 2, 2), Palette.PAPER)
		draw_rect(Rect2(facing * 3, -5, 1, 1), StageArt.INK)
		# a small rain cloud follows it
		draw_rect(Rect2(-6, -15, 12, 5), StageArt.INK)
		draw_rect(Rect2(-5, -14, 10, 3), Palette.MIST)
		draw_rect(Rect2(-3 + (step % 3) * 2, -9, 1, 2), Palette.SKY)


class SpamBot extends Enemy:
	var phase := 0.0
	var _base_y := 0.0
	var _wave := 0.0
	var _active := false

	func _init() -> void:
		super()
		sprite_id = "bot_spam_st"
		box = StageData.box("spam")

	func ready_up() -> void:
		_base_y = position.y - 6.0

	func tick(dt: float) -> void:
		_anim += dt
		if not _active:
			_active = stage.camera_rect().end.x + 8.0 >= position.x
			if not _active:
				return
		position.x -= Game.const_float("SE_SPAM_SPEED") * dt
		_wave += dt
		position.y = _base_y + Game.const_float("SE_SPAM_AMPLITUDE") * sin(TAU * (_wave / Game.const_float("SE_SPAM_WAVE_SEC") + phase)) + 6.0
		if position.x < stage.camera_rect().position.x - 32.0:
			die(false)
		queue_redraw()

	func _paint(step: int) -> void:
		var texture := _strip("walk")
		if texture != null:
			StageArt.draw_frame(self, texture, step, Vector2.ZERO, true)
			return
		var flap := step % 2
		draw_rect(Rect2(-6, -10, 12, 9), StageArt.INK)
		draw_rect(Rect2(-5, -9, 10, 7), Palette.PAPER)
		draw_rect(Rect2(-5, -9, 10, 2), Palette.RED)
		draw_colored_polygon(PackedVector2Array([Vector2(-5, -4), Vector2(0, -1), Vector2(5, -4)]), Palette.MIST)
		draw_rect(Rect2(-9, -11 + flap * 2, 3, 3), StageArt.INK)
		draw_rect(Rect2(6, -11 + flap * 2, 3, 3), StageArt.INK)


class Scalper extends Enemy:
	enum S { IDLE, TELL, DASH, REST, FLEE }
	var _held: Array[Vector2i] = []

	func _init() -> void:
		super()
		sprite_id = "bot_scalper_st"
		box = StageData.box("scalper")

	func tick(dt: float) -> void:
		_anim += dt
		match _state:
			S.IDLE:
				if _near() and _sees_player(Game.const_float("SE_SCALPER_SIGHT_TILES"), 24.0):
					_state = S.TELL
					_t = Game.const_float("SE_SCALPER_TELL_SEC")
					_face_player()
			S.TELL:
				_t -= dt
				if _t <= 0.0:
					_state = S.DASH
					_t = Game.const_float("SE_SCALPER_DASH_SEC")
					_face_player()
			S.DASH:
				_t -= dt
				if not _walk(Game.const_float("SE_SCALPER_SPEED"), dt) or _t <= 0.0:
					_state = S.REST
					_t = Game.const_float("SE_SCALPER_REST_SEC")
			S.REST:
				_t -= dt
				if _t <= 0.0:
					_state = S.IDLE
			S.FLEE:
				_t -= dt
				_walk(Game.const_float("SE_SCALPER_SPEED"), dt)
				if _t <= 0.0:
					stage.release(_held)
					_held.clear()
					die(false)
		queue_redraw()

	func on_player_touch(player: StagePlayer) -> void:
		if player.can_stomp(hit_rect()):
			if not _held.is_empty():
				stage.give_back(_held)
				_held.clear()
				stage.toast("boss_scalper_recover")
			stomp(player)
		elif _state != S.FLEE and stage.hurt_player(damage_pct, position.x, self):
			_held = stage.take_coins(Game.const_int("SE_SCALPER_COIN_STEAL"), true)
			if not _held.is_empty():
				stage.toast_plural("boss_scalper", _held.size())
				_state = S.FLEE
				_t = Game.const_float("SE_SCALPER_FLEE_SEC")
				facing = -1 if stage.player.position.x >= position.x else 1

	## act: the crouch for the tell, the dash for the dash.
	func _act_frame() -> int:
		return 0 if _state == S.TELL else (1 if _state == S.DASH else -1)

	func _paint(step: int) -> void:
		if _draw_act():
			if _state == S.TELL:
				StageArt.draw_alert(self, Vector2(0, -box.y - 2.0), _anim)
			return
		var texture := _strip("walk")
		if texture != null:
			StageArt.draw_frame(self, texture, step, Vector2.ZERO, facing < 0)
			return
		var low := 3 if _state == S.TELL else 0
		draw_rect(Rect2(-7, -9 + low, 14, 7 - low), StageArt.INK)
		draw_rect(Rect2(-6, -8 + low, 12, 5 - low), Palette.ORANGE)
		draw_rect(Rect2(facing * 3 - 1, -7 + low, 3, 2), Palette.GOLD)
		draw_rect(Rect2(-6, -3, 4, 3), StageArt.INK)
		draw_rect(Rect2(2, -3, 4, 3), StageArt.INK)
		if _state == S.TELL:
			StageArt.draw_alert(self, Vector2(0, -10), _anim)
		if not _held.is_empty():
			draw_rect(Rect2(-3, -13, 6, 4), StageArt.INK)
			draw_rect(Rect2(-2, -12, 4, 2), Palette.GOLD)
