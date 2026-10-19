# res://scripts/modes/stage_hazards.gd
class_name StageHazards
extends RefCounted
## The things the bosses of the boss stages throw and switch on (S7): Beigetornet's floppy disks, Glödvolt's floor lanes
## and swollen capacitors, Stortrollet's bait coins and spam wall. Each one is a `StageActor` that the boss adds to the
## stage and that goes when the boss is beaten or the mascot loses a life. Each is drawn from its `st_*` tile strip
## (assets/tiles/tile_st_<id>[_<anim>].png, 16x16 frames, P-06) and from palette rectangles until that file is in the repo.



## A floppy disk: falls with a blinking shadow on the floor where it lands, then rolls and hurts. It cannot be stomped.
class Disk extends StageActor:
	enum S { FALL, ROLL }
	var floor_y := 0.0
	var left_x := 0.0
	var right_x := 0.0
	var direction := -1
	var _state := S.FALL
	var _spin := 0.0
	var _life := 10.0

	func _init() -> void:
		box = Vector2(12, 12)
		damage_pct = Game.const_float("ST_CONTACT_PCT")

	func tick(dt: float) -> void:
		_spin += dt
		_life -= dt
		if _state == S.FALL:
			position.y = minf(position.y + Game.const_float("BOSS_BEIGE_DISK_FALL_SPEED") * dt, floor_y)
			if position.y >= floor_y:
				_state = S.ROLL
				stage.sfx.emit(&"hit")
		else:
			position.x += direction * Game.const_float("BOSS_BEIGE_DISK_ROLL_SPEED") * dt
			if position.x < left_x or position.x > right_x:
				direction = -direction
		if _life <= 0.0:
			die(false)
		queue_redraw()

	func on_player_touch(_player: StagePlayer) -> void:
		stage.hurt_player(damage_pct, position.x, self)

	func _draw() -> void:
		if _state == S.FALL and int(_spin * 12.0) % 2 == 0:
			draw_rect(Rect2(-7, floor_y - position.y - 2, 14, 2), StageArt.INK)
		var tile := StageArt.tile_strip("st_floppy")  # roll: 4 frames; the falling disk shows the first
		if tile != null:
			StageArt.draw_frame(self, tile, 0 if _state == S.FALL else int(_spin * 10.0), Vector2.ZERO)
			return
		var width: float = 12.0 if _state == S.FALL else [12.0, 8.0, 4.0, 8.0][int(_spin * 10.0) % 4]
		var x: float = -width * 0.5
		draw_rect(Rect2(x - 1, -13, width + 2, 14), StageArt.INK)
		draw_rect(Rect2(x, -12, width, 12), Palette.NAVY)
		if width >= 8.0:
			draw_rect(Rect2(x + width * 0.25, -12, width * 0.5, 5), Palette.MIST)
			draw_rect(Rect2(x + width * 0.25 + 1, -11, 2, 3), StageArt.INK)
			draw_rect(Rect2(x + 1, -5, width - 2, 4), Palette.PAPER)


## A strip of the floor: it sparks (a warning), then burns, then goes quiet. It is only dangerous while it burns.
class Lane extends StageActor:
	enum S { QUIET, WARN, ON }
	var _state := S.QUIET
	var _left := 0.0
	var _burn := 0.0
	var _clock := 0.0

	func _init() -> void:
		box = Vector2(Game.const_float("BOSS_PSU_LANE_TILES") * StageData.TILE, 10)
		harmful = false
		damage_pct = Game.const_float("ST_FIRE_PCT")

	## One round: `warn` seconds of sparks, then `burn` seconds of current.
	func light(warn: float, burn: float) -> void:
		_state = S.WARN
		_left = warn
		_burn = burn

	func is_quiet() -> bool:
		return _state == S.QUIET

	func tick(dt: float) -> void:
		_clock += dt
		if _state != S.QUIET:
			_left -= dt
			if _left <= 0.0:
				if _state == S.WARN:
					_state = S.ON
					_left = _burn
					stage.sfx.emit(&"overheat_hiss")
				else:
					_state = S.QUIET
		queue_redraw()

	func on_player_touch(_player: StagePlayer) -> void:
		if _state == S.ON:
			stage.hurt_player(damage_pct, position.x, self)

	## The lane from its tile strip: one 16x16 tile per tile of width, standing on the floor line (idle 1 frame, spark and
	## burn 2). False while the strip is not drawn.
	func _draw_tiles() -> bool:
		var texture := StageArt.tile_strip("st_lane", "idle" if _state == S.QUIET else ("spark" if _state == S.WARN else "burn"))
		if texture == null:
			return false
		var frame := int(_clock * 8.0)
		for i in int(box.x / StageData.TILE):
			StageArt.draw_frame(self, texture, frame + i, Vector2(-box.x * 0.5 + (i + 0.5) * StageData.TILE, 0.0))
		return true

	func _draw() -> void:
		if _draw_tiles():
			return
		var half := box.x * 0.5
		if _state == S.QUIET:
			draw_rect(Rect2(-half, -2, box.x, 2), Palette.DUSK)
			return
		var step := int(_clock * 20.0)
		if _state == S.WARN:
			for i in 6:
				var x := -half + 4.0 + float((i * 11 + step * 7) % int(box.x - 8.0))
				draw_rect(Rect2(x, -3 - (step + i) % 3, 2, 2), Palette.GOLD)
			draw_rect(Rect2(-half, -1, box.x, 1), Palette.ORANGE)
			return
		draw_rect(Rect2(-half, -3, box.x, 3), StageArt.INK)
		draw_rect(Rect2(-half, -2, box.x, 1), Palette.SKY)
		var x := -half
		var y := -5
		while x < half:
			var w := 5.0
			draw_rect(Rect2(x, y - (10 if (int(x) + step) % 3 == 0 else 6), 2, 10), Palette.PAPER)
			draw_rect(Rect2(x + 2, y - 4, 3, 2), Palette.SKY)
			x += w + 3.0


## A swollen capacitor on a moving platform. It rides the platform; a stomp pops it and counts as a hit on the boss.
class Capacitor extends StageActor:
	var platform: StageWorld.Platform
	var index := 0
	var boss: StageBoss
	var _anim := 0.0

	func _init() -> void:
		box = Vector2(12, 16)
		stompable = true
		damage_pct = Game.const_float("ST_CONTACT_PCT")

	func tick(dt: float) -> void:
		_anim += dt
		position = Vector2(platform.rect.position.x + platform.rect.size.x * 0.5, platform.rect.position.y)
		queue_redraw()

	func stomp(player: StagePlayer) -> void:
		player.stomp_bounce()
		die(true)
		StageArt.leave_ghost(stage, StageArt.tile_strip("st_capacitor", "popped"), 0, position)
		boss.cap_popped(index)

	func _draw() -> void:
		var tile := StageArt.tile_strip("st_capacitor", "idle")  # idle: 2 frames, shaking
		if tile != null:
			StageArt.draw_frame(self, tile, int(_anim * 8.0), Vector2.ZERO)
			return
		var bulge := int(_anim * 4.0) % 2
		draw_rect(Rect2(-6, -15, 12, 15), StageArt.INK)
		draw_rect(Rect2(-5, -12, 10, 11), Palette.NAVY)
		draw_rect(Rect2(-5, -14 - bulge, 10, 3), Palette.STEEL)  # the swollen top
		draw_rect(Rect2(-4, -15 - bulge, 8, 1), StageArt.INK)
		draw_rect(Rect2(-4, -13, 2, 1), Palette.MIST)
		draw_rect(Rect2(1, -12, 2, 10), Palette.MIST)  # the stripe
		draw_rect(Rect2(-2, -4, 4, 2), Palette.GOLD)
		if bulge == 1:
			draw_rect(Rect2(-1, -17, 2, 2), Palette.ORANGE)  # a bead of leak


## A coin Stortrollet throws. Gold is caught for a charge; red is bait (an Undvik coin) and hurts.
class BaitCoin extends StageActor:
	var gold := true
	var velocity := Vector2.ZERO
	var gravity := 160.0
	var boss: StageBoss
	var _life := 5.0
	var _anim := 0.0

	func _init() -> void:
		box = Vector2(10, 10)
		harmful = false
		damage_pct = Game.const_float("ST_CONTACT_PCT")

	func tick(dt: float) -> void:
		_anim += dt
		_life -= dt
		velocity.y += gravity * dt
		position += velocity * dt
		if _life <= 0.0 or position.y > StageData.ROWS * StageData.TILE or stage.world.solid_in(Rect2(position.x - 2.0, position.y - 6.0, 4.0, 4.0)):
			die(false)
		queue_redraw()

	func on_player_touch(_player: StagePlayer) -> void:
		die(false)
		if gold:
			stage.sfx.emit(&"like_earned")
			boss.coin_caught()
		else:
			stage.hurt_player(damage_pct, position.x, self)
			boss.red_touched()

	func _draw() -> void:
		StageArt.draw_coin(self, Vector2(-8, -13), _anim, not gold)


## The spam wall: a stack of bots that sweeps along the floor. It warns first (a blinking ghost), cannot be stomped (a
## stomp on top only bounces) and is low enough to jump over.
class SpamWall extends StageActor:
	var left_x := 0.0
	var _warn := 1.0
	var _anim := 0.0

	func _init() -> void:
		box = Vector2(14, Game.const_int("BOSS_TROLL_WALL_BOTS") * StageData.TILE)
		damage_pct = Game.const_float("ST_CONTACT_PCT")
		_warn = Game.const_float("BOSS_TROLL_WALL_WARN_SEC")

	func tick(dt: float) -> void:
		_anim += dt
		if _warn > 0.0:
			_warn -= dt
		else:
			position.x -= Game.const_float("BOSS_TROLL_WALL_SPEED") * dt
			if position.x < left_x:
				die(false)
		queue_redraw()

	func on_player_touch(player: StagePlayer) -> void:
		if _warn > 0.0:
			return
		if player.can_stomp(hit_rect()):
			player.stomp_bounce()
		elif not player.recently_stomped():
			stage.hurt_player(damage_pct, position.x, self)

	func _draw() -> void:
		if _warn > 0.0:
			if int(_warn * 8.0) % 2 == 0:
				StageArt.draw_alert(self, Vector2(0, -box.y - 2.0), _anim)
				return
		var flap := int(_anim * 8.0) % 2
		var segment := StageArt.tile_strip("st_spam_wall")  # scroll: 4 frames of a segment that tiles vertically
		for i in Game.const_int("BOSS_TROLL_WALL_BOTS"):
			var y := -i * float(StageData.TILE)
			if segment != null:
				StageArt.draw_frame(self, segment, int(_anim * 8.0) + i, Vector2(0.0, y))
				continue
			draw_rect(Rect2(-7, y - 16, 14, 16), StageArt.INK)
			draw_rect(Rect2(-6, y - 15, 12, 14), Palette.PAPER if _warn <= 0.0 else Palette.MIST)
			draw_rect(Rect2(-6, y - 15, 12, 3), Palette.RED)
			draw_colored_polygon(PackedVector2Array([Vector2(-6, y - 9), Vector2(0, y - 4), Vector2(6, y - 9)]), Palette.MIST)
			draw_rect(Rect2(-9, y - 13 + flap * 2, 3, 3), StageArt.INK)
			draw_rect(Rect2(6, y - 13 + flap * 2, 3, 3), StageArt.INK)
