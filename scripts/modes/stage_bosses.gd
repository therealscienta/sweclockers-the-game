# res://scripts/modes/stage_bosses.gd
class_name StageBosses
extends RefCounted
## The four bosses of the boss stages (S7, docs/GDD-systems.md section 5). The boss of a stage is the `boss` column of
## data/stages.csv; `create()` makes it and the `Stage` adds it to the arena. Each has a pattern with a tell before every
## attack, a weak point that only counts while `vulnerable()` and the hazards of `StageHazards`. The sprites are P-06's
## strips (`StageArt.boss_strip`: `idle`, the attack poses and `hurt`; 32x32 frames, Stortrollet 48x48); each boss names
## the one it shows in `_sprite_anim()` and draws palette rectangles of the same size until the file is in the repo. Hit
## boxes are in data/stage_boxes.csv, smaller than the frames so the feet, the fan housing and the throne are free.

const TILE := StageData.TILE


static func create(boss_id: String) -> StageBoss:
	match boss_id:
		"beige":
			return Beige.new()
		"gpu":
			return Gpu.new()
		"psu":
			return Psu.new()
		"troll":
			return Troll.new()
	push_error("StageBosses: unknown boss '%s'" % boss_id)
	return null


## Beigetornet: winds up (beeps and shakes), rams the arena's left wall, is dazed with the top fan open, recovers and walks
## back. Floppy disks fall from the ceiling every 2 s and roll along the floor. Three stomps on the fan.
class Beige extends StageBoss:
	enum S { WAIT, WINDUP, RAM, DAZED, RECOVER, RETURN }
	var _state := S.WAIT
	var _disk_t := 0.0
	var _stop_x := 0.0

	func _init() -> void:
		boss_id = "beige"
		hits_total = Game.const_int("BOSS_BEIGE_HITS")
		box = StageData.box("beige")

	func state_name() -> String:
		return S.keys()[_state]

	func vulnerable() -> bool:
		return _state == S.DAZED

	func _contact_harms() -> bool:
		return _state != S.DAZED

	func _on_start() -> void:
		_stop_x = (stage.world.wall_col + 1) * TILE + box.x * 0.5 + 1.0
		_disk_t = Game.const_float("BOSS_BEIGE_DISK_SEC")

	func _on_reset() -> void:
		position.x = home.x
		_state = S.WAIT
		_t = Game.const_float("BOSS_START_PAUSE_SEC")
		_disk_t = Game.const_float("BOSS_BEIGE_DISK_SEC")
		stage.hud.clear_prompt()

	func _on_hit() -> void:
		_remark("boss_beige_hit", 2)
		stage.hud.clear_prompt()
		_state = S.RECOVER
		_t = Game.const_float("BOSS_BEIGE_RECOVER_SEC")

	func _fight(dt: float) -> void:
		_disk_t -= dt
		if _disk_t <= 0.0:
			_disk_t = Game.const_float("BOSS_BEIGE_DISK_SEC")
			_drop_disk()
		match _state:
			S.WAIT:
				_t -= dt
				if _t <= 0.0:
					_state = S.WINDUP
					_t = Game.const_float("BOSS_BEIGE_TELEGRAPH_SEC")
					_remark("boss_beige_telegraph", 2, _t)
					stage.sfx.emit(&"fan_whirr")
			S.WINDUP:
				_t -= dt
				if _t <= 0.0:
					_state = S.RAM
			S.RAM:
				position.x -= Game.const_float("BOSS_BEIGE_CHARGE_SPEED") * dt
				if position.x <= _stop_x:
					position.x = _stop_x
					_state = S.DAZED
					_t = Game.const_float("BOSS_BEIGE_DAZE_SEC")
					stage.hud.bark(Loc.text("boss_beige_dazed"), 2.0)
					stage.hud.prompt(Loc.text("boss_prompt_stomp_fan"))
					stage.sfx.emit(&"hit")
					stage.jolt("ST_RAM")
					stage.burst(&"stomp", position + Vector2(-box.x * 0.5, -2.0), 10)
			S.DAZED:
				_t -= dt
				if _t <= 0.0:
					_state = S.RECOVER
					_t = Game.const_float("BOSS_BEIGE_RECOVER_SEC")
					stage.hud.clear_prompt()
			S.RECOVER:
				_t -= dt
				if _t <= 0.0:
					_state = S.RETURN
			S.RETURN:
				position.x += Game.const_float("BOSS_BEIGE_CHARGE_SPEED") * dt
				if position.x >= home.x:
					position.x = home.x
					_state = S.WAIT
					_t = 0.3

	func _drop_disk() -> void:
		if _count_hazards(StageHazards.Disk) >= Game.const_int("BOSS_BEIGE_DISK_MAX"):
			return
		var left := (stage.data.arena_col() + 1) * TILE + 8.0
		var right := stage.data.world_size().x - TILE - 8.0
		var disk := StageHazards.Disk.new()
		disk.floor_y = home.y
		disk.left_x = left
		disk.right_x = right
		disk.position = Vector2(clampf(stage.player.position.x + stage.rng.randf_range(-40.0, 40.0), left, right), stage.camera_rect().position.y - 8.0)
		disk.direction = 1 if stage.player.position.x >= disk.position.x else -1
		_add_hazard(disk)

	func _sprite_anim() -> String:
		match _state:
			S.WINDUP:
				return "telegraph"
			S.RAM:
				return "ram"
			S.DAZED:
				return "dazed"
		return "idle"

	func _sprite_frame() -> int:
		match _state:
			S.RAM:
				return int(_anim * 12.0)
			S.DAZED:
				return int(_anim * 6.0)
		return int(_anim * 3.0)

	func _sprite_offset() -> Vector2:
		return Vector2(float((int(_anim * 40.0) % 2) * 2 - 1), 0.0) if _state == S.WINDUP else Vector2.ZERO

	func _paint_overlay() -> void:
		if _state == S.WINDUP:
			StageArt.draw_alert(self, Vector2(0, -box.y - 4.0), _anim)

	func _paint_code() -> void:
		var dazed := _state == S.DAZED
		var x := _sprite_offset().x
		draw_rect(Rect2(x - 14, -30, 28, 30), StageArt.INK)
		draw_rect(Rect2(x - 13, -29, 26, 27), Palette.SAND)
		draw_rect(Rect2(x - 13, -29, 26, 2), Palette.PAPER)
		draw_rect(Rect2(x - 13, -4, 26, 3), Palette.BROWN)
		# the fan on top: the weak point
		var rim := Palette.GOLD if dazed and int(_anim * 6.0) % 2 == 0 else StageArt.INK
		draw_rect(Rect2(x - 9, -30, 18, 5), rim)
		draw_rect(Rect2(x - 8, -29, 16, 3), Palette.DUSK)
		var blade := int(_anim * (3.0 if dazed else 14.0)) % 3
		for i in 3:
			draw_rect(Rect2(x - 7 + ((i + blade) % 3) * 5, -29, 2, 3), Palette.MIST)
		# the face: two eyes and the floppy slot
		var eye := Palette.RED if _state == S.WINDUP or _state == S.RAM else Palette.PAPER
		for e in 2:
			var ex := x - 9 + e * 9
			draw_rect(Rect2(ex, -23, 7, 7), StageArt.INK)
			draw_rect(Rect2(ex + 1, -22, 5, 5), eye)
			if dazed:
				draw_rect(Rect2(ex + 1, -20, 5, 1), StageArt.INK)  # swirl eyes: a bar
			else:
				draw_rect(Rect2(ex + (2 if facing < 0 else 3), -21, 2, 3), StageArt.INK)
		draw_rect(Rect2(x - 9, -13, 18, 4), StageArt.INK)
		draw_rect(Rect2(x - 8, -12, 16, 1), Palette.DUSK)
		draw_rect(Rect2(x - 3, -11, 8, 2), Palette.NAVY)  # a disk stuck in the slot
		draw_rect(Rect2(x - 11, -7, 6, 2), Palette.MIST)
		draw_rect(Rect2(x + 6, -7, 3, 2), Palette.LIME if _state != S.WINDUP else Palette.RED)  # the LED
		if dazed:
			for st in 3:
				var a := _anim * 5.0 + st * TAU / 3.0
				draw_rect(Rect2(cos(a) * 12.0 - 1, -36 + sin(a) * 3.0, 3, 3), Palette.GOLD)

## GrillForce Ugn 9000: its heat climbs from 0 to 100 in 6 s. Past 50 the arena's steam jets fire and the shimmer in front of
## it burns; at 100 it throttles (blue) for 4 s, and one stomp then resets the heat and counts as a hit.
class Gpu extends StageBoss:
	enum S { WAIT, RISE, THROTTLE, RESET }
	var heat := 0.0
	var _state := S.WAIT
	var _vented := false

	func _init() -> void:
		boss_id = "gpu"
		hits_total = Game.const_int("BOSS_GPU_HITS")
		box = StageData.box("gpu")

	func state_name() -> String:
		return S.keys()[_state]

	func vulnerable() -> bool:
		return _state == S.THROTTLE

	func _on_start() -> void:
		stage.hud.show_heat(true)
		_cool()

	func _on_reset() -> void:
		_cool()

	func _on_hit() -> void:
		_remark("boss_gpu_hit", 2)
		stage.hud.clear_prompt()
		heat = 0.0
		_cool(false)

	func _on_defeat() -> void:
		stage.arena_hot = false
		stage.hud.show_heat(false)

	func _cool(wait := true) -> void:
		_state = S.RESET if not wait else S.WAIT
		_t = Game.const_float("BOSS_GPU_RESET_SEC") if not wait else Game.const_float("BOSS_START_PAUSE_SEC")
		heat = 0.0
		_vented = false
		stage.arena_hot = false
		stage.hud.clear_prompt()
		stage.hud.set_heat(0.0, false)

	func _fight(dt: float) -> void:
		match _state:
			S.WAIT, S.RESET:
				_t -= dt
				if _t <= 0.0:
					_state = S.RISE
			S.RISE:
				heat = minf(heat + 100.0 / Game.const_float("BOSS_GPU_HEAT_RISE_SEC") * dt, 100.0)
				if not _vented and heat >= Game.const_float("BOSS_GPU_VENT_AT"):
					_vented = true
					stage.arena_hot = true
					_remark("boss_gpu_vent", 2)
					stage.sfx.emit(&"overheat_hiss")
				if heat >= 100.0:
					_state = S.THROTTLE
					_t = Game.const_float("BOSS_GPU_THROTTLE_SEC")
					stage.hud.bark(Loc.text("boss_gpu_throttle"), 2.0)
					stage.hud.prompt(Loc.text("boss_prompt_stomp_gpu"))
			S.THROTTLE:
				_t -= dt
				if _t <= 0.0:
					_cool(false)
		stage.hud.set_heat(heat / 100.0, _state == S.THROTTLE)

	func _sprite_anim() -> String:
		if _state == S.THROTTLE:
			return "throttle"
		return "hot" if _state == S.RISE and heat >= 50.0 else "idle"

	func _sprite_frame() -> int:
		match _state:
			S.THROTTLE:
				return int(_anim * 4.0)
			S.RISE:
				return int(_anim * (3.0 + 9.0 * clampf(heat / 100.0, 0.0, 1.0)))
		return int(_anim * 3.0)

	func _paint_overlay() -> void:
		if _state == S.THROTTLE:
			StageArt.draw_alert(self, Vector2(0, -box.y - 6.0), _anim)

	func _paint_code() -> void:
		var throttled := _state == S.THROTTLE
		var hot := clampf(heat / 100.0, 0.0, 1.0)
		var shell := Palette.SKY if throttled else (Palette.RED if hot > 0.85 else (Palette.ORANGE if hot > 0.5 else Palette.FOREST))
		draw_rect(Rect2(-15, -22, 30, 22), StageArt.INK)
		draw_rect(Rect2(-14, -21, 28, 20), Palette.DUSK)
		draw_rect(Rect2(-14, -21, 28, 2), shell)
		draw_rect(Rect2(-14, -3, 28, 2), shell)
		draw_rect(Rect2(-17, -18, 2, 15), Palette.MIST)  # the bracket
		var spin := _anim * (2.0 if throttled else 6.0 + 18.0 * hot)
		for f in 3:  # a triple-fan card
			var cx := -10.0 + f * 10.0
			draw_rect(Rect2(cx - 5, -19, 10, 10), StageArt.INK)
			draw_rect(Rect2(cx - 4, -18, 8, 8), Palette.STEEL)
			var a := spin + f
			draw_rect(Rect2(cx - 3 + roundf(cos(a) * 2.0), -15 + roundf(sin(a) * 2.0), 2, 2), Palette.MIST)
			draw_rect(Rect2(cx - 3 - roundf(cos(a) * 2.0), -15 - roundf(sin(a) * 2.0), 2, 2), Palette.MIST)
			draw_rect(Rect2(cx - 1, -15, 2, 2), Palette.RED if not throttled else Palette.PAPER)  # the eye
		draw_rect(Rect2(-8, -7, 16, 3), shell)
		if _state == S.RISE and hot > 0.5 and int(_anim * 10.0) % 2 == 0:
			draw_rect(Rect2(-12 + (int(_anim * 7.0) % 3) * 10, -29, 3, 5), Palette.PAPER)  # steam from the shroud

## Glödvolt 850: lanes of the floor spark and burn in rounds. Three swollen capacitors sit on the arena's moving
## platforms; popping all of them exposes the core, which the fourth stomp finishes.
class Psu extends StageBoss:
	const VENT_POSE_SEC := 1.2
	var _lanes: Array[StageHazards.Lane] = []
	var _caps_alive: Array[bool] = []
	var _cap_platforms: Array[StageWorld.Platform] = []
	var _lane_t := 0.0
	var _rounds := 0
	var _vent_left := 0.0  ## the second after a capacitor pops, when the casing vents (the `vent` pose)

	func _init() -> void:
		boss_id = "psu"
		hits_total = Game.const_int("BOSS_PSU_CAPS") + Game.const_int("BOSS_PSU_CORE_HITS")
		box = StageData.box("psu")

	func state_name() -> String:
		return "CORE" if _caps_left() == 0 else "CAPS"

	func vulnerable() -> bool:
		return _caps_left() == 0

	func _caps_left() -> int:
		return _caps_alive.count(true)

	func _on_start() -> void:
		var arena_x := stage.data.arena_col() * TILE
		for platform in stage.world.platforms:
			if platform.home.x >= arena_x:
				_cap_platforms.append(platform)
		_cap_platforms.sort_custom(func(a: StageWorld.Platform, b: StageWorld.Platform) -> bool: return a.home.x < b.home.x)
		for i in mini(_cap_platforms.size(), Game.const_int("BOSS_PSU_CAPS")):
			_caps_alive.append(true)
		_build_hazards()
		_lane_t = Game.const_float("BOSS_START_PAUSE_SEC")
		stage.hud.prompt(Loc.text("boss_prompt_stomp_cap"))

	func _on_reset() -> void:
		_build_hazards()
		_vent_left = 0.0
		_lane_t = Game.const_float("BOSS_START_PAUSE_SEC")

	## Lanes across the floor and a capacitor on each platform that still has one.
	func _build_hazards() -> void:
		_lanes.clear()
		var lanes := (stage.data.cols - stage.data.arena_col() - 4) / int(Game.const_float("BOSS_PSU_LANE_TILES"))
		for i in lanes:
			var lane := StageHazards.Lane.new()
			lane.position = Vector2(stage.data.arena_col() * TILE + (i + 0.5) * Game.const_float("BOSS_PSU_LANE_TILES") * TILE, home.y)
			_lanes.append(lane)
			_add_hazard(lane)
		for i in _caps_alive.size():
			if _caps_alive[i]:
				var cap := StageHazards.Capacitor.new()
				cap.platform = _cap_platforms[i]
				cap.index = i
				cap.boss = self
				cap.position = Vector2(cap.platform.rect.get_center().x, cap.platform.rect.position.y)
				_add_hazard(cap)

	## The next capacitor to pop, where its platform is now, or the core once they are gone.
	func stomp_rect() -> Rect2:
		if not started or finished:
			return Rect2()
		for i in _caps_alive.size():
			if _caps_alive[i]:
				var p := _cap_platforms[i].rect
				return Rect2(p.get_center().x - 6.0, p.position.y - 16.0, 12.0, 16.0)
		return weak_rect()

	func cap_popped(index: int) -> void:
		_caps_alive[index] = false
		_take_hit()

	func _on_hit() -> void:
		if _caps_left() == 0:
			stage.hud.bark(Loc.text("boss_psu_core"), 2.5)
			stage.hud.prompt(Loc.text("boss_prompt_stomp_core"))
		else:
			stage.hud.bark(Loc.text("boss_psu_cap"), 2.0)
		_vent_left = VENT_POSE_SEC

	func _lanes_busy() -> bool:
		for lane in _lanes:
			if is_instance_valid(lane) and not lane.is_quiet():
				return true
		return false

	func _fight(dt: float) -> void:
		_vent_left = maxf(_vent_left - dt, 0.0)
		if _lanes_busy():
			return
		_lane_t -= dt
		if _lane_t > 0.0:
			return
		_lane_t = Game.const_float("BOSS_PSU_LANE_GAP_SEC")
		var pick: Array[int] = []
		for i in _lanes.size():
			pick.append(i)
		for n in mini(Game.const_int("BOSS_PSU_LANES_LIT"), pick.size()):
			var at := stage.rng.randi_range(0, pick.size() - 1)
			_lanes[pick[at]].light(Game.const_float("BOSS_PSU_LANE_WARN_SEC"), Game.const_float("BOSS_PSU_LANE_ON_SEC"))
			pick.remove_at(at)
		if _rounds % 3 == 0:
			_remark("boss_psu_lane", 2)
		_rounds += 1
		stage.sfx.emit(&"fan_whirr")

	func _sprite_anim() -> String:
		if vulnerable():
			return "core"
		if _lanes_busy():
			return "lane"
		return "vent" if _vent_left > 0.0 else "idle"

	func _sprite_frame() -> int:
		match _sprite_anim():
			"core":
				return 0
			"lane":
				return int(_anim * 8.0)
			"vent":
				return int(_anim * 6.0)
		return int(_anim * 3.0)

	func _paint_overlay() -> void:
		if vulnerable():
			StageArt.draw_alert(self, Vector2(0, -box.y - 4.0), _anim)

	func _paint_code() -> void:
		var open := vulnerable()
		draw_rect(Rect2(-15, -28, 30, 28), StageArt.INK)
		draw_rect(Rect2(-14, -27, 28, 25), Palette.STEEL)
		draw_rect(Rect2(-14, -27, 28, 2), Palette.MIST)
		draw_rect(Rect2(-14, -4, 28, 2), Palette.DUSK)
		# the grille with a fan, the label and the cables
		draw_rect(Rect2(-11, -22, 12, 12), StageArt.INK)
		draw_rect(Rect2(-10, -21, 10, 10), Palette.DUSK)
		var a := _anim * 8.0
		draw_rect(Rect2(-6 + roundf(cos(a) * 2.0), -17 + roundf(sin(a) * 2.0), 2, 2), Palette.MIST)
		draw_rect(Rect2(-6 - roundf(cos(a) * 2.0), -17 - roundf(sin(a) * 2.0), 2, 2), Palette.MIST)
		draw_rect(Rect2(4, -22, 9, 4), Palette.GOLD)
		draw_rect(Rect2(5, -21, 7, 1), StageArt.INK)
		draw_rect(Rect2(5, -19, 4, 1), StageArt.INK)
		draw_rect(Rect2(6, -10, 3, 7), Palette.RED)
		draw_rect(Rect2(10, -10, 3, 7), Palette.GOLD)
		# the core: a hatch that is shut until the capacitors are gone
		if open:
			var glow := Palette.ORANGE if int(_anim * 8.0) % 2 == 0 else Palette.GOLD
			draw_rect(Rect2(-8, -28, 16, 6), StageArt.INK)
			draw_rect(Rect2(-7, -27, 14, 4), glow)
		else:
			draw_rect(Rect2(-8, -28, 16, 3), StageArt.INK)
			draw_rect(Rect2(-7, -27, 14, 1), Palette.DUSK)
		# smoke
		var puff := int(_anim * 3.0) % 4
		draw_rect(Rect2(-12 + puff * 3, -33 - puff * 2, 3, 3), Palette.MIST)

## Stortrollet: stands on the pedestal and throws a bait coin every 1.6 s, gold or red. Three gold coins caught charge a
## stomp; the stomp costs it a hit and empties the charge. A wall of spam bots sweeps the floor every 8 s.
class Troll extends StageBoss:
	## How long the throw pose lasts: `_arm` is set to it for a throw.
	const THROW_POSE_SEC := 0.3
	var gold := 0
	var charged := false
	var _throw_t := 0.0
	var _arm := 0.0
	var _wall_t := 0.0
	var _roar := 0.0

	func _init() -> void:
		boss_id = "troll"
		hits_total = Game.const_int("BOSS_TROLL_HITS")
		box = StageData.box("troll")

	func state_name() -> String:
		return "CHARGED" if charged else "BAIT"

	func vulnerable() -> bool:
		return charged

	func _on_start() -> void:
		_reset_timers()
		stage.hud.bark(Loc.text("boss_prompt_red"), 3.0)

	func _on_reset() -> void:
		gold = 0
		charged = false
		_reset_timers()
		stage.hud.clear_prompt()

	func _reset_timers() -> void:
		_throw_t = Game.const_float("BOSS_START_PAUSE_SEC")
		_wall_t = Game.const_float("BOSS_TROLL_WALL_SEC")
		_arm = 0.0
		_roar = 0.0

	func _on_hit() -> void:
		_remark("boss_troll_hit", 2)
		gold = 0
		charged = false
		stage.hud.clear_prompt()

	func coin_caught() -> void:
		if charged:
			return
		gold += 1
		var need := Game.const_int("BOSS_TROLL_CHARGE_LIKES")
		if gold >= need:
			charged = true
			stage.hud.bark(Loc.text("boss_troll_charged"), 2.5)
			stage.hud.prompt(Loc.text("boss_prompt_charged"))
		else:
			stage.hud.prompt(Loc.text("boss_prompt_catch", {"count": gold, "n": need}))

	func red_touched() -> void:
		stage.hud.bark(Loc.text("boss_troll_red"), 2.0)

	func _fight(dt: float) -> void:
		_arm = maxf(_arm - dt, 0.0)
		_roar = maxf(_roar - dt, 0.0)
		_throw_t -= dt
		if _throw_t <= 0.0:
			_throw_t = Game.const_float("BOSS_TROLL_THROW_SEC")
			_throw()
		_wall_t -= dt
		if _wall_t <= 0.0:
			_wall_t = Game.const_float("BOSS_TROLL_WALL_SEC")
			_send_wall()

	func _throw() -> void:
		var coin := StageHazards.BaitCoin.new()
		coin.boss = self
		coin.gold = stage.rng.randf() >= Game.const_float("BOSS_TROLL_UNDVIK_SHARE")
		coin.gravity = Game.const_float("BOSS_TROLL_COIN_GRAVITY")
		var start := position + Vector2(-16.0, -34.0)
		var aim := stage.player.position + Vector2(0.0, -6.0)
		var flight := Game.const_float("BOSS_TROLL_COIN_FLIGHT_SEC")
		coin.position = start
		coin.velocity = Vector2((aim.x - start.x) / flight, (aim.y - start.y - 0.5 * coin.gravity * flight * flight) / flight)
		_add_hazard(coin)
		_arm = THROW_POSE_SEC
		if stage.rng.randi() % 3 == 0:
			_remark("boss_troll_throw", 3)

	func _send_wall() -> void:
		var wall := StageHazards.SpamWall.new()
		wall.position = Vector2(stage.data.boss_tile.x * TILE - 3.0 * TILE, (StageData.ROWS - 2) * TILE)
		wall.left_x = (stage.data.arena_col() + 1) * TILE
		_add_hazard(wall)
		_roar = 1.0
		stage.hud.bark(Loc.text("boss_troll_wall"), 2.0)
		stage.hud.prompt(Loc.text("boss_prompt_wall") if not charged else Loc.text("boss_prompt_charged"))

	func _sprite_anim() -> String:
		if _arm > 0.0:
			return "throw"
		return "taunt" if _roar > 0.0 else "idle"

	func _sprite_frame() -> int:
		if _arm > 0.0:  # three frames across the throw: wind-up, release, follow-through
			return clampi(int((THROW_POSE_SEC - _arm) / THROW_POSE_SEC * 3.0), 0, 2)
		return 0 if _roar > 0.0 else int(_anim * 3.0)

	func _paint_overlay() -> void:
		if charged:
			StageArt.draw_alert(self, Vector2(0, -box.y - 6.0), _anim)

	func _paint_code() -> void:
		var glow := charged and int(_anim * 8.0) % 2 == 0
		var bob := int(_anim * 3.0) % 2
		# hoodie body
		draw_rect(Rect2(-18, -26 + bob, 36, 26 - bob), StageArt.INK)
		draw_rect(Rect2(-17, -25 + bob, 34, 25 - bob), Palette.GOLD if glow else Palette.VIOLET)
		draw_rect(Rect2(-17, -25 + bob, 34, 2), Palette.MIST)
		draw_rect(Rect2(-6, -12, 12, 7), Palette.DUSK)  # the hoodie pocket
		# arms: the left one throws
		var lift := -12 if _arm > 0.0 or _roar > 0.0 else 0
		draw_rect(Rect2(-24, -24 + lift, 8, 16), StageArt.INK)
		draw_rect(Rect2(-23, -23 + lift, 6, 14), Palette.LIME)
		draw_rect(Rect2(16, -24 + (lift if _roar > 0.0 else 0), 8, 16), StageArt.INK)
		draw_rect(Rect2(17, -23 + (lift if _roar > 0.0 else 0), 6, 14), Palette.LIME)
		# the head: a wide grin under the hood
		draw_rect(Rect2(-13, -44 + bob, 26, 20), StageArt.INK)
		draw_rect(Rect2(-12, -43 + bob, 24, 18), Palette.DUSK)
		draw_rect(Rect2(-10, -41 + bob, 20, 15), Palette.LIME)
		draw_rect(Rect2(-8, -38 + bob, 5, 4), Palette.GOLD)
		draw_rect(Rect2(3, -38 + bob, 5, 4), Palette.GOLD)
		draw_rect(Rect2(-7, -37 + bob, 2, 2), StageArt.INK)
		draw_rect(Rect2(4, -37 + bob, 2, 2), StageArt.INK)
		draw_rect(Rect2(-8, -32 + bob, 16, 5), StageArt.INK)
		draw_rect(Rect2(-7, -31 + bob, 14, 3), Palette.MAROON)
		for tooth in 4:
			draw_rect(Rect2(-6 + tooth * 4, -31 + bob, 2, 2), Palette.PAPER)

