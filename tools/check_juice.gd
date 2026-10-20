# res://tools/check_juice.gd
extends SceneTree
## Headless check of the juice pass (M6): screen shake, hit-stop, the pixel specks, the hit flash, the +Likes popup and the
## rank-up burst. Run: godot --headless --fixed-fps 60 --path . --script res://tools/check_juice.gd
## Part 1 checks the data (every shake the code asks for has its two constants, small whole pixels and short times, the text, the
## strips). Part 2 plays `Shake` and `PixelBurst` on their own: whole pixels, the zig-zag, the decay, the setting, the palette.
## Part 3 plays the setting (stored in its own file, off and on). Part 4 plays a battle: what shakes (the picture, never the
## plates, the box or the menu), how much, and the hit flash. Part 5 plays a stage: a stomp, a hit, a boss's hit and the three
## blasts of its defeat, the hit-stop, and that none of it touches the stage's dice. Part 6 plays `Main`: the +Likes popup (where,
## how long, held under the ink, merged, dropped under a screen) and the rank-up burst, the HUD's hop and the settings row.
## A headless run cannot see what is drawn: tools/shoot_juice.gd takes the screenshots. Prints "JUICE CHECK PASS" (exit 0), or
## every failure (exit 1). The classes that name autoloads are loaded with load() on purpose, as in the other checks.

## Sums the process delta; without --fixed-fps a headless frame is not 1/60 s.
class Clock extends Node:
	var seconds := 0.0

	func _process(delta: float) -> void:
		seconds += delta


const DT := 1.0 / 60.0
const SETTINGS_PATH := "user://check_juice.cfg"
const SAVE_PATH := "user://check_juice.json"
const SHAKES: Array[String] = [
	"B_HIT", "B_CRIT", "B_HURT", "B_HEAVY", "B_OUT", "ST_STOMP", "ST_HURT", "ST_BOSS_HIT", "ST_BLAST", "ST_RAM", "ST_LIFE",
]
const HITSTOPS: Array[String] = ["FX_HITSTOP_STOMP_SEC", "FX_HITSTOP_BOSS_SEC", "FX_HITSTOP_HURT_SEC"]
## The scripts that ask for a shake; every name they pass must be in SHAKES.
const CODE_FILES: Array[String] = [
	"res://scripts/modes/battle.gd", "res://scripts/modes/stage.gd", "res://scripts/modes/stage_boss.gd", "res://scripts/modes/stage_bosses.gd",
	"res://scripts/modes/stage_actor.gd",
]
## The strips of assets/fx the pass plays and the frame size and count each is drawn with.
const STRIPS: Dictionary[String, Vector2i] = {
	"spr_fx_like_plus_pop": Vector2i(16, 4), "spr_fx_pickup_glint_glint": Vector2i(16, 4), "spr_fx_hit_spark_burst": Vector2i(16, 4),
	"spr_fx_rankup_burst": Vector2i(32, 6),
}
const STEPS: Array[String] = ["data", "shake", "burst", "flash", "settings", "battle", "stage", "boss", "likes", "rank", "hud", "screen"]

var _failures: PackedStringArray = []
var _steps: Dictionary[String, bool] = {}
var _checks := 0
var _clock := Clock.new()
var _game: Node
var _profile: Node
var _em: Node
var _save: Node
var _shake_script: GDScript
var _burst_script: GDScript
var _flash_script: GDScript
var _settings: GDScript
var _stage_scene: PackedScene
var _main: Node
var _ow: Node


func _initialize() -> void:
	root.add_child(_clock)
	await process_frame  # autoload _ready() has run after the first frame
	TranslationServer.set_locale("sv")
	_game = root.get_node("Game")
	_profile = root.get_node("Profile")
	_em = root.get_node("EncounterManager")
	_save = root.get_node("Save")
	root.get_node("Audio").persist = false
	_shake_script = load("res://scripts/fx/shake.gd")
	_burst_script = load("res://scripts/fx/pixel_burst.gd")
	_flash_script = load("res://scripts/fx/hit_flash.gd")
	_settings = load("res://scripts/settings.gd")
	_stage_scene = load("res://scenes/modes/stage.tscn")
	_settings.path = SETTINGS_PATH
	_save.path = SAVE_PATH
	_cleanup()
	_check_data()
	_check_shake()
	_check_burst()
	_check_flash()
	_check_settings()
	await _check_battle()
	await _check_stage()
	await _check_main()
	for step in STEPS:
		_expect(_steps.has(step), "the step '%s' ran to its end" % step)
	_expect(_checks >= 150, "the run made its checks (%d)" % _checks)
	_shake_script.enabled = true
	_cleanup()
	if _failures.is_empty():
		print("JUICE CHECK PASS")
		quit(0)
	else:
		for f in _failures:
			printerr("JUICE CHECK FAIL: ", f)
		quit(1)


func _expect(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(what)


## Records that a part ran to its last line (a runtime error ends a part quietly).
func _done(step: String) -> void:
	_steps[step] = true


func _cleanup() -> void:
	for path in [SETTINGS_PATH, SAVE_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _until(done: Callable, timeout: float) -> bool:
	var end := _clock.seconds + timeout
	while _clock.seconds < end:
		if done.call():
			return true
		await process_frame
	return bool(done.call())


func _wait(seconds: float) -> void:
	var end := _clock.seconds + seconds
	while _clock.seconds < end:
		await process_frame


func _source(path: String) -> String:
	return FileAccess.get_file_as_string(path)


# ---- 1. data ----

func _check_data() -> void:
	var step: float = _game.const_float("FX_SHAKE_STEP_SEC")
	_expect(step >= 1.0 / 60.0 and step <= 0.1, "a jolt lasts between one frame and a tenth of a second (%.3f)" % step)
	for name in SHAKES:
		var px: int = _game.const_int("FX_%s_PX" % name)
		var sec: float = _game.const_float("FX_%s_SEC" % name)
		_expect(px >= 1 and px <= 3, "FX_%s_PX is one to three whole pixels (%d): a small shake, in the retro look" % [name, px])
		_expect(sec >= 0.08 and sec <= 0.4, "FX_%s_SEC is a short shake (%.2f s)" % [name, sec])
	for key in HITSTOPS:
		var sec: float = _game.const_float(key)
		_expect(sec >= 0.0 and sec <= 0.1, "%s is a beat of at most a tenth of a second (%.2f)" % [key, sec])
	_expect(_game.const_float("FX_HITSTOP_BOSS_SEC") >= _game.const_float("FX_HITSTOP_STOMP_SEC"), "the boss's beat is at least the stomp's")
	var heavy: float = _game.const_float("FX_B_HEAVY_PCT")
	_expect(heavy > 0.0 and heavy < 1.0, "a heavy hit is a share of max HP (%.2f)" % heavy)
	_expect(_game.const_float("FX_HIT_FLASH_SEC") > 0.0 and _game.const_float("FX_HIT_FLASH_SEC") <= 0.1, "the white-out is a blink (%.2f s)" % _game.const_float("FX_HIT_FLASH_SEC"))
	_expect(_game.const_float("FX_LIKE_POP_SEC") >= 0.5, "the +Likes popup stays at least half a second")
	_expect(_game.const_int("FX_LIKE_SPECKS") >= 1 and _game.const_int("FX_LIKE_SPECKS") <= 16, "a +Like pop throws a handful of specks")
	# Every shake the code asks for has its constants and is one this check knows.
	var asked: Dictionary[String, bool] = {}
	var pattern := RegEx.create_from_string("\"((?:B|ST)_[A-Z_]+)\"")
	for path in CODE_FILES:
		for line in _source(path).split("\n"):
			if not line.contains("jolt("):
				continue
			for match in pattern.search_all(line):
				var name := match.get_string(1)
				asked[name] = true
				_expect(_game.constants.has("FX_%s_PX" % name) and _game.constants.has("FX_%s_SEC" % name), "%s: the shake %s has its two constants" % [path, name])
	_expect(asked.size() >= SHAKES.size() - 1, "the code asks for the shakes it should (%d found)" % asked.size())
	for name in asked:
		_expect(SHAKES.has(name), "the shake %s is one the check knows" % name)
	_expect(Loc.has("ui_settings_shake") and Loc.text("ui_settings_shake") == "Skärmskakning", "the setting is named in Swedish")
	for file in STRIPS:
		var path := "res://assets/fx/%s.png" % file
		_expect(ResourceLoader.exists(path), "%s is in the repo" % path)
		if ResourceLoader.exists(path):
			var texture: Texture2D = load(path)
			var cell := STRIPS[file].x
			_expect(texture.get_height() == cell and texture.get_width() == cell * STRIPS[file].y, "%s has %d frames of %d px (%dx%d)" % [file, STRIPS[file].y, cell, texture.get_width(), texture.get_height()])
	_done("data")


# ---- 2. Shake and PixelBurst ----

func _check_shake() -> void:
	_shake_script.enabled = true
	var shake: RefCounted = _shake_script.new(0.033)
	_expect(not shake.active() and shake.offset() == Vector2i.ZERO and shake.size() == 0, "a new shake is still")
	shake.kick(3, 0.3)
	_expect(shake.active() and shake.size() == 3, "a kick of 3 px starts at 3 px (%d)" % shake.size())
	var seen: Dictionary[Vector2i, bool] = {}
	var biggest := 0
	var last_size := 99
	var steady := true
	var ticks := 0
	while shake.active() and ticks < 200:
		var offset: Vector2i = shake.offset()
		seen[offset] = true
		biggest = maxi(biggest, maxi(absi(offset.x), absi(offset.y)))
		steady = steady and shake.size() <= last_size
		last_size = shake.size()
		shake.tick(DT)
		ticks += 1
	_expect(biggest == 3 and steady, "the picture moves up to 3 px, and the size never grows (%d, %s)" % [biggest, steady])
	_expect(seen.size() >= 4, "it goes to different places (%d)" % seen.size())
	_expect(not shake.active() and shake.offset() == Vector2i.ZERO, "and it comes to rest, back where it was")
	_expect(absf(float(ticks) * DT - 0.3) < 0.05, "in the time it was given (%d ticks)" % ticks)
	# The same kick always gives the same shake: no random numbers.
	var one: RefCounted = _shake_script.new(0.033)
	var two: RefCounted = _shake_script.new(0.033)
	one.kick(2, 0.2)
	two.kick(2, 0.2)
	var same := true
	for i in 20:
		same = same and one.offset() == two.offset()
		one.tick(DT)
		two.tick(DT)
	_expect(same, "the same kick moves the picture the same way")
	# A weaker kick does not cut a stronger one short; a stronger one takes over.
	var strong: RefCounted = _shake_script.new(0.033)
	strong.kick(3, 0.3)
	strong.kick(1, 0.1)
	_expect(strong.size() == 3, "a weaker kick leaves the stronger one alone")
	strong.tick(0.25)
	strong.kick(2, 0.2)
	_expect(strong.size() == 2, "a stronger one than what is left takes over (%d)" % strong.size())
	strong.reset()
	_expect(not strong.active() and strong.offset() == Vector2i.ZERO, "a reset stops it at once")
	var empty: RefCounted = _shake_script.new(0.033)
	empty.kick(0, 0.3)
	empty.kick(2, 0.0)
	_expect(not empty.active(), "a kick of nothing is nothing")
	# The player's setting: a kick that is asked for while it is off is dropped.
	_shake_script.enabled = false
	var off: RefCounted = _shake_script.new(0.033)
	off.kick(3, 0.3)
	_expect(not off.active() and off.offset() == Vector2i.ZERO, "with the setting off nothing shakes")
	_shake_script.enabled = true
	var running: RefCounted = _shake_script.new(0.033)
	running.kick(3, 0.3)
	_shake_script.enabled = false
	running.tick(DT)
	_expect(running.active(), "a shake that runs when the setting is turned off runs out")
	_shake_script.enabled = true
	_done("shake")


func _check_burst() -> void:
	var kinds: Array = _burst_script.KINDS.keys()
	_expect(kinds.size() == 5 and kinds.has(&"like") and kinds.has(&"coin") and kinds.has(&"stomp") and kinds.has(&"spark") and kinds.has(&"blast"), "the five kinds of specks (%s)" % str(kinds))
	var palette := PackedColorArray()
	for colour in load("res://scripts/palette.gd").ALL:
		palette.append(colour)
	for kind in kinds:
		var burst: Node2D = _burst_script.new()
		burst.launch(kind)
		var spec: Dictionary = _burst_script.KINDS[kind]
		_expect(burst.specks.size() == int(spec.count), "%s throws %d specks (%d)" % [kind, int(spec.count), burst.specks.size()])
		var in_palette := true
		for colour in spec.colors:
			in_palette = in_palette and palette.has(colour)
		_expect(in_palette, "%s: every colour of its specks is in the 16-colour palette" % kind)
		var longest := 0.0
		for speck in burst.specks:
			longest = maxf(longest, float(speck.life))
			in_palette = in_palette and palette.has(speck.color)
		_expect(in_palette and longest <= 1.0 and longest >= 0.2, "%s: its specks live a moment, not long (%.2f s)" % [kind, longest])
		# Sizes: 2 px, then 1 px, then the blink; never anything else, never a fraction.
		var sizes: Dictionary[int, bool] = {}
		var speck: Dictionary = burst.specks[0]
		for i in 60:
			sizes[burst.speck_size(speck)] = true
			speck.age = float(speck.life) * float(i) / 60.0
		_expect(sizes.keys().all(func(n: int) -> bool: return n == 0 or n == 1 or n == 2), "%s: a speck is 2 px, 1 px or blinking out (%s)" % [kind, str(sizes.keys())])
		_expect(sizes.has(2) and sizes.has(1) and sizes.has(0), "%s: it shrinks and blinks out (%s)" % [kind, str(sizes.keys())])
		for i in 120:
			burst.advance(DT)
		_expect(burst.specks.is_empty(), "%s: every speck is gone within two seconds" % kind)
		burst.free()
	var count: Node2D = _burst_script.new()
	count.launch(&"like", 3)
	_expect(count.specks.size() == 3, "a count asked for is the count thrown")
	count.free()
	_expect(_burst_script.spawn(self.root, &"no_such_kind", Vector2.ZERO) == null, "a kind that does not exist makes nothing")
	# The specks never use a mode's dice: the global generator's state is the same after a burst.
	seed(11)
	var first := randi()
	seed(11)
	var burst2: Node2D = _burst_script.new()
	burst2.launch(&"blast")
	_expect(randi() == first, "a burst leaves the global dice alone")
	burst2.free()
	# Whole pixels: the parent of a spawn is given a rounded position.
	var holder := Node2D.new()
	root.add_child(holder)
	var spawned: Node2D = _burst_script.spawn(holder, &"coin", Vector2(10.6, 20.4))
	_expect(spawned != null and spawned.position == Vector2(10, 20), "a burst is placed on whole pixels (%s)" % str(spawned.position))
	holder.free()
	_done("burst")


func _check_flash() -> void:
	var shader: Shader = _flash_script.shader()
	_expect(shader != null and shader.code.contains("uniform float flash") and shader.code.contains("c.a"), "the white-out is a small shader that leaves the alpha alone")
	var rect := TextureRect.new()
	root.add_child(rect)
	_flash_script.play(rect, 0.05)
	var material := rect.material as ShaderMaterial
	_expect(material != null and float(material.get_shader_parameter(&"flash")) == 1.0, "a hit sprite is solid paper at first")
	_expect(material != null and material.get_shader_parameter(&"paper") == load("res://scripts/palette.gd").PAPER, "and the paper is the palette's")
	rect.free()
	_done("flash")


# ---- 3. the setting ----

func _check_settings() -> void:
	_shake_script.enabled = true
	_settings.load_settings()
	_expect(_shake_script.enabled, "with no file the shake is on")
	_settings.set_shake(false)
	_expect(not _shake_script.enabled, "turned off")
	_shake_script.enabled = true
	_settings.load_settings()
	_expect(not _shake_script.enabled, "the file remembers it")
	_settings.set_shake(true)
	_settings.load_settings()
	_expect(_shake_script.enabled, "and turned on again")
	var file := ConfigFile.new()
	file.set_value("display", "shake", "nonsense")
	file.save(SETTINGS_PATH)
	_settings.load_settings()
	_expect(_shake_script.enabled, "a hand-edited value falls back to on")
	file.set_value("display", "fullscreen", false)
	file.set_value("display", "shake", false)
	file.save(SETTINGS_PATH)
	_settings.load_settings()
	_expect(not _shake_script.enabled and not _settings.fullscreen, "the shake and the fullscreen are kept apart")
	_settings.set_shake(true)
	_done("settings")


# ---- 4. the battle ----

func _battle_ctx(extra := {}) -> Dictionary:
	var ctx := {"hp": 30, "max_hp": 30, "atk": 8, "def": 2, "likes": 40, "rank": 0, "enemy_id": "troll_bait", "level": 1, "inventory": [], "equipment": {}, "flags": {}, "seed": 3, "area": "S"}
	ctx.merge(extra, true)
	return ctx


func _check_battle() -> void:
	_shake_script.enabled = true
	var battle: Control = (load("res://scenes/modes/battle.tscn") as PackedScene).instantiate()
	root.add_child(battle)
	battle.begin(_battle_ctx())
	await process_frame
	var box_at: Vector2 = battle._message_box.position
	var menu_at: Vector2 = battle._menu_box.position
	_expect(battle._scene != null and battle._backdrop.get_parent() == battle._scene and battle._enemy.get_parent() == battle._scene and battle._player.get_parent() == battle._scene and battle._fx.get_parent() == battle._scene, "the picture of the fight sits in the node that shakes")
	_expect(battle._message_box.get_parent() == battle and battle._menu_box.get_parent() == battle and battle._enemy_bar.get_parent() != battle._scene, "the plates, the message box and the menu do not")
	_expect(battle._scene.position == Vector2.ZERO, "the picture rests at 0, 0")
	# The mascot lands a hit: a small shake.
	battle._apply_fx({"fx": "player_hit", "dmg": 5, "crit": false})
	_expect(battle._shake.size() == _game.const_int("FX_B_HIT_PX"), "a hit shakes %d px (%d)" % [_game.const_int("FX_B_HIT_PX"), battle._shake.size()])
	await process_frame
	await process_frame
	var moved: bool = battle._scene.position != Vector2.ZERO
	var whole: bool = battle._scene.position == battle._scene.position.floor()
	var still: bool = battle._message_box.position == box_at and battle._menu_box.position == menu_at
	_expect(moved and whole and still, "the picture moves in whole pixels and the text box does not (%s)" % str(battle._scene.position))
	var material := battle._enemy.material as ShaderMaterial
	_expect(material != null and float(material.get_shader_parameter(&"flash")) == 1.0, "the enemy that is hit turns paper")
	await _wait(_game.const_float("FX_HIT_FLASH_SEC") + 0.1)
	_expect(float(material.get_shader_parameter(&"flash")) == 0.0, "and is itself again a blink later")
	await _wait(_game.const_float("FX_B_HIT_SEC") + 0.1)
	_expect(not battle._shake.active() and battle._scene.position == Vector2.ZERO, "the picture comes to rest")
	# A crit and the Special hit harder; the enemy's hits too; a heavy one most.
	battle._apply_fx({"fx": "player_hit", "dmg": 9, "crit": true})
	_expect(battle._shake.size() == _game.const_int("FX_B_CRIT_PX"), "a Toppklass hit shakes %d px (%d)" % [_game.const_int("FX_B_CRIT_PX"), battle._shake.size()])
	await _wait(_game.const_float("FX_B_CRIT_SEC") + 0.1)
	battle._apply_fx({"fx": "player_special", "dmg": 9})
	_expect(battle._shake.size() == _game.const_int("FX_B_CRIT_PX"), "so does the Special (%d)" % battle._shake.size())
	await _wait(_game.const_float("FX_B_CRIT_SEC") + 0.1)
	battle._apply_fx({"fx": "enemy_hit", "dmg": 2})
	_expect(battle._shake.size() == _game.const_int("FX_B_HURT_PX"), "a hit on the mascot shakes %d px (%d)" % [_game.const_int("FX_B_HURT_PX"), battle._shake.size()])
	await _wait(_game.const_float("FX_B_HURT_SEC") + 0.1)
	var heavy := int(ceil(_game.const_float("FX_B_HEAVY_PCT") * 30.0))
	battle._apply_fx({"fx": "enemy_hit", "dmg": heavy})
	_expect(battle._shake.size() == _game.const_int("FX_B_HEAVY_PX"), "a hit of %d of 30 HP is heavy and shakes %d px (%d)" % [heavy, _game.const_int("FX_B_HEAVY_PX"), battle._shake.size()])
	await _wait(_game.const_float("FX_B_HEAVY_SEC") + 0.1)
	battle._apply_fx({"fx": "enemy_hit", "dmg": heavy - 1})
	_expect(battle._shake.size() == _game.const_int("FX_B_HURT_PX"), "one point less is not (%d)" % battle._shake.size())
	await _wait(_game.const_float("FX_B_HURT_SEC") + 0.1)
	battle._apply_fx({"fx": "player_hit_back", "dmg": 3})
	_expect(battle._shake.size() == _game.const_int("FX_B_HURT_PX"), "a backfire hurts like a hit (%d)" % battle._shake.size())
	await _wait(_game.const_float("FX_B_HURT_SEC") + 0.1)
	battle._apply_fx({"fx": "player_miss"})
	battle._apply_fx({"fx": "defend", "heal": 0})
	_expect(not battle._shake.active(), "a miss and a Defend do not shake")
	battle._apply_fx({"fx": "player_out"})
	_expect(battle._shake.size() == _game.const_int("FX_B_HEAVY_PX"), "the knock-out shakes the most (%d)" % battle._shake.size())
	await _wait(_game.const_float("FX_B_HEAVY_SEC") + 0.1)
	# The setting and `fast`.
	_shake_script.enabled = false
	battle._apply_fx({"fx": "player_hit", "dmg": 5, "crit": true})
	_expect(not battle._shake.active(), "with the setting off the battle does not shake")
	_shake_script.enabled = true
	battle._fast = true
	battle._apply_fx({"fx": "player_hit", "dmg": 5, "crit": true})
	_expect(not battle._shake.active(), "a battle in `fast` (the checks, the debug shortcuts) does not shake")
	battle._fast = false
	battle.queue_free()
	await process_frame
	_done("battle")


# ---- 5. the stage ----

func _begin_stage(id: String, extra := {}) -> Node:
	var ctx := {"stage_id": id, "hp": 30, "max_hp": 30, "rank": 0, "flags": {}, "seed": 7}
	ctx.merge(extra, true)
	var stage: Node = _stage_scene.instantiate()
	root.add_child(stage)
	stage.begin(ctx)
	stage.set_physics_process(false)  # the check drives the ticks
	for i in ceili(_game.const_float("ST_GO_SEC") / DT) + 2:
		stage._physics_process(DT)
	return stage


func _children_of(parent: Node, script: GDScript) -> Array[Node]:
	var found: Array[Node] = []
	for child in parent.get_children():
		if child.get_script() == script:
			found.append(child)
	return found


func _check_stage() -> void:
	_shake_script.enabled = true
	var stage: Node = await _begin_stage("B1")
	var effects: Node = stage._actors_root
	var dice: int = stage.rng.state
	var strip_script: GDScript = load("res://scripts/fx/strip_fx.gd")
	_expect(stage.shake != null and stage._camera.offset == Vector2.ZERO, "a stage rests with its camera at 0, 0")
	# A stomp on an enemy.
	var enemy: Node = stage.actors()[0]
	var feet: Vector2 = enemy.position
	enemy.stomp(stage.player)
	_expect(stage.shake.size() == _game.const_int("FX_ST_STOMP_PX"), "a stomp shakes %d px (%d)" % [_game.const_int("FX_ST_STOMP_PX"), stage.shake.size()])
	_expect(_children_of(effects, _burst_script).size() == 1, "and throws dust (%d)" % _children_of(effects, _burst_script).size())
	_expect(_children_of(effects, _burst_script)[0].kind == &"stomp" and _children_of(effects, _burst_script)[0].position.floor() == _children_of(effects, _burst_script)[0].position, "stomp dust, on whole pixels")
	_expect(_children_of(effects, strip_script).size() == 1, "and a hit spark")
	_expect(not enemy.is_queued_for_deletion() or enemy.dead, "the enemy is dead (the stomp itself is unchanged)")
	await process_frame
	await process_frame
	_expect(stage._camera.offset != Vector2.ZERO and stage._camera.offset == stage._camera.offset.floor(), "the camera is moved, by whole pixels (%s)" % str(stage._camera.offset))
	_expect(stage.rng.state == dice, "none of it used the stage's dice")
	await _wait(_game.const_float("FX_ST_STOMP_SEC") + 0.1)
	_expect(stage._camera.offset == Vector2.ZERO, "and the camera comes back")
	# Hit-stop: only when the engine drives the ticks (here the check does, and nothing freezes).
	stage.hit_stop("FX_HITSTOP_BOSS_SEC")
	_expect(not stage._frozen and not stage.is_physics_processing(), "a stage whose ticks are driven by hand never freezes")
	stage.set_physics_process(true)
	var time_before: float = stage.time
	stage.hit_stop("FX_HITSTOP_BOSS_SEC")
	_expect(stage._frozen and not stage.is_physics_processing(), "a boss's hit stops the stage's ticks")
	await process_frame
	_expect(is_equal_approx(stage.time, time_before), "and the clock stands still")
	await _wait(_game.const_float("FX_HITSTOP_BOSS_SEC") + 0.1)
	_expect(not stage._frozen and stage.is_physics_processing(), "then it goes on")
	stage.set_physics_process(false)
	# The mascot is hit.
	stage.player.invuln = 0.0
	var hurt: bool = stage.hurt_player(0.2, 0.0)
	_expect(hurt and stage.shake.size() == _game.const_int("FX_ST_HURT_PX"), "a hit on the mascot shakes %d px (%d)" % [_game.const_int("FX_ST_HURT_PX"), stage.shake.size()])
	await _wait(_game.const_float("FX_ST_HURT_SEC") + 0.1)
	stage.shake.kick(2, 0.2)
	_shake_script.enabled = false
	stage.shake.reset()
	stage.player.invuln = 0.0
	stage.hurt_player(0.2, 0.0)
	_expect(not stage.shake.active(), "with the setting off the stage does not shake")
	_shake_script.enabled = true
	# A life lost, and a coin.
	stage._lose_life(&"test")
	_expect(stage.shake.size() == _game.const_int("FX_ST_LIFE_PX"), "a lost life shakes %d px (%d)" % [_game.const_int("FX_ST_LIFE_PX"), stage.shake.size()])
	stage.coin_fx(Vector2(40, 40))
	_expect(_children_of(effects, _burst_script).any(func(b: Node) -> bool: return b.kind == &"coin"), "a coin throws gold specks")
	var glints := 0
	for strip in _children_of(effects, strip_script):
		glints += int(strip.cell == 16 and strip.frames == 4 and strip.position == Vector2(32, 32))
	_expect(glints == 1, "and a glint over the coin")
	# The pause: a frozen picture sits still.
	stage.shake.kick(3, 0.3)
	stage.notification(Node.NOTIFICATION_PAUSED)
	_expect(not stage.shake.active() and stage._camera.offset == Vector2.ZERO, "a pause puts the picture back")
	await _end_stage(stage)
	_done("stage")
	await _check_boss()


func _end_stage(stage: Node) -> void:
	stage.queue_free()
	await process_frame


func _check_boss() -> void:
	_shake_script.enabled = true
	var stage: Node = await _begin_stage("B1")
	var effects: Node = stage._actors_root
	var boss := _make_boss(stage)
	# A hit that does not end the fight.
	boss._take_hit()
	_expect(stage.shake.size() == _game.const_int("FX_ST_BOSS_HIT_PX"), "a hit on a boss shakes %d px (%d)" % [_game.const_int("FX_ST_BOSS_HIT_PX"), stage.shake.size()])
	_expect(_children_of(effects, _burst_script).any(func(b: Node) -> bool: return b.kind == &"spark"), "and throws sparks")
	await _wait(_game.const_float("FX_ST_BOSS_HIT_SEC") + 0.1)
	boss._flash = 0.0
	boss._take_hit()
	boss._flash = 0.0
	boss._take_hit()
	_expect(boss.finished and boss._blasts_fired == 0, "the last hit ends the fight, the blasts have not gone off yet")
	# The defeat: three blasts, each when its explosion starts.
	var sizes: Array[int] = []
	var bursts_before := _children_of(effects, _burst_script).size()
	var fired: Array[float] = []
	var seen := 0
	var elapsed := 0.0
	while elapsed < _game.const_float("BOSS_DEFEAT_SEC") + DT:
		boss.tick(DT)
		stage.shake.tick(DT)
		elapsed += DT
		if boss._blasts_fired > seen:
			seen = boss._blasts_fired
			fired.append(elapsed)
			sizes.append(stage.shake.size())
	_expect(boss._blasts_fired == 3 and fired.size() == 3, "three blasts go off (%d)" % boss._blasts_fired)
	var want: Array[float] = [0.0, 0.25, 0.45]
	for i in mini(fired.size(), 3):
		_expect(absf(fired[i] - want[i]) <= 0.05, "blast %d goes off at %.2f s, with its explosion (%.2f)" % [i + 1, want[i], fired[i]])
		_expect(sizes[i] == _game.const_int("FX_ST_BLAST_PX"), "blast %d shakes %d px (%d)" % [i + 1, _game.const_int("FX_ST_BLAST_PX"), sizes[i]])
	_expect(_children_of(effects, _burst_script).size() >= bursts_before + 3, "each throws a burst")
	# Whole-pixel offsets all through.
	var shake: RefCounted = stage.shake
	shake.kick(3, 0.3)
	var whole := true
	for i in 30:
		whole = whole and Vector2(shake.offset()) == Vector2(shake.offset()).floor()
		shake.tick(DT)
	_expect(whole, "every offset is whole pixels")
	await _end_stage(stage)
	# The boss's own dice (its remarks) come out the same with the juice on and off: the specks never touch them.
	var with_juice := await _boss_dice(true)
	var without := await _boss_dice(false)
	_expect(with_juice == without and with_juice != 0, "the stage's dice are the same with the shake on and off (%d, %d)" % [with_juice, without])
	_shake_script.enabled = true
	_done("boss")


## A Beigetornet put in the stage and started, at the right of the mascot.
func _make_boss(stage: Node) -> Node:
	var boss: Node = (load("res://scripts/modes/stage_bosses.gd")).create("beige")
	boss.position = Vector2(200, 160)
	stage.add_actor(boss)
	boss.start()
	stage.player.position = Vector2(180, 150)
	return boss


## Takes the three hits and runs the defeat with the shake on or off; returns the state of the stage's dice at the end.
func _boss_dice(shake_on: bool) -> int:
	_shake_script.enabled = shake_on
	var stage: Node = await _begin_stage("B1")
	var boss := _make_boss(stage)
	for i in 3:
		boss._flash = 0.0
		boss._take_hit()
	for i in 90:
		boss.tick(DT)
		stage.shake.tick(DT)
	var state: int = stage.rng.state
	await _end_stage(stage)
	return state


# ---- 6. Main: the +Likes popup, the rank-up burst, the HUD and the settings ----

func _check_main() -> void:
	_shake_script.enabled = true
	_settings.path = SETTINGS_PATH
	_settings.load_settings()
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.show_title = false
	root.add_child(_main)
	await process_frame
	_ow = _main.get_node("ModeHost").get_child(0)
	var fx: Node = _main.get_node("LikeFx")
	var hud: Node = _main.get_node("Ui/Hud")
	var fade: Node = _main.get_node("Fade")
	var strip_script: GDScript = load("res://scripts/fx/strip_fx.gd")
	_expect(fx.get_index() < _main.get_node("Session").get_index() and _main.get_child(_main.get_child_count() - 1).name == &"Session", "LikeFx sits before the Session, which stays last")
	_expect(fx.layer == 12, "above the dialogue box, below the quest toast")
	_profile.in_game = true
	await _wait(0.3)
	var pop_script: GDScript = fx.get_script()
	# +7: one popup over the mascot.
	var center: Vector2 = _ow.player_center()
	_profile.add_likes(7)
	await process_frame
	await process_frame
	_expect(fx.pops == 1, "+7 Likes make a popup (%d)" % fx.pops)
	var pop: Node2D = _pop_of(fx)
	_expect(pop != null and pop.label.text == "+7", "that says +7")
	if pop != null:
		var label_text: String = pop.label.text
		_expect(pop.hold >= _game.const_float("FX_LIKE_POP_SEC") and pop.hold >= _game.read_sec(label_text), "it stays as long as it takes to read (%.2f s)" % pop.hold)
		_expect(absf(pop.position.x + 17.0 - center.x) <= 1.0 and pop.position.y < center.y and center.y - pop.position.y < 40.0, "over the mascot (%s, he is at %s)" % [str(pop.position), str(center)])
		_expect(pop.position == pop.position.floor() and pop.position.x >= 0.0 and pop.position.y >= 0.0 and pop.position.x + 26.0 <= 320.0, "on whole pixels and on the screen")
		var thumb := pop.get_children().filter(func(n: Node) -> bool: return n.get_script() == strip_script)
		_expect(thumb.size() == 1 and thumb[0].stay and thumb[0].frames == 4 and thumb[0].cell == 16, "with P-06's thumbs-up, which stays on its last frame")
	var specks := _children_of(fx, _burst_script)
	_expect(specks.size() == 1 and specks[0].kind == &"like" and specks[0].specks.size() == _game.const_int("FX_LIKE_SPECKS"), "and a burst of gold specks")
	# The HUD's icon hops, then settles.
	_expect(hud._like_hopping and hud._like_icon_node.position.y == 7.0, "the HUD's Likes icon hops one pixel")
	_expect(hud._likes.has_theme_color_override(&"font_color"), "and the number is gold")
	await _wait(hud.LIKE_HOP_SEC + 0.15)
	_expect(not hud._like_hopping and hud._like_icon_node.position.y == 8.0 and not hud._likes.has_theme_color_override(&"font_color"), "then both settle")
	_done("hud")
	# It goes away by itself.
	await _until(func() -> bool: return _pop_of(fx) == null, 3.0)
	_expect(_pop_of(fx) == null and _children_of(fx, _burst_script).is_empty(), "the popup and its specks free themselves")
	# Two gains in one frame are one popup.
	var before: int = fx.pops
	_profile.add_likes(5)
	_profile.add_likes(2)
	await process_frame
	await process_frame
	_expect(fx.pops == before + 1 and _pop_of(fx) != null and _pop_of(fx).label.text == "+7", "two gains in the same frame are one popup (+7)")
	await _until(func() -> bool: return _pop_of(fx) == null, 3.0)
	# Spending and nothing.
	before = fx.pops
	_profile.spend_likes(3)
	_profile.add_likes(0)
	await process_frame
	await process_frame
	_expect(fx.pops == before, "spending Likes makes no popup")
	# A game that is not running (the title) makes none either.
	_profile.in_game = false
	_profile.add_likes(4)
	await process_frame
	await process_frame
	_expect(fx.pops == before, "and neither does a change on the title screen")
	_profile.in_game = true
	# Under the ink the popup waits.
	fade.cover()
	_profile.add_likes(3)
	await process_frame
	await process_frame
	_expect(fx.pops == before and fade.covered(), "a gain under the ink waits (%d)" % fx.pops)
	await fade.fade_in(0.1)
	await process_frame
	await process_frame
	_expect(fx.pops == before + 1 and _pop_of(fx) != null and _pop_of(fx).label.text == "+3", "and shows when the ink is gone, as one +3")
	await _until(func() -> bool: return _pop_of(fx) == null, 3.0)
	# A screen that covers the world.
	var screen := Node.new()
	screen.add_to_group(&"modal_screen")
	root.add_child(screen)
	before = fx.pops
	_profile.add_likes(2)
	await process_frame
	await process_frame
	_expect(fx.pops == before and fx._pending == 0, "a full-screen screen with no spot of its own gets no popup, and nothing waits for it")
	screen.free()
	var spot_screen := _SpotScreen.new()
	spot_screen.add_to_group(&"modal_screen")
	root.add_child(spot_screen)
	_profile.add_likes(2)
	await process_frame
	await process_frame
	_expect(fx.pops == before + 1 and _pop_of(fx) != null and absf(_pop_of(fx).position.x - (spot_screen.spot.x - 17.0)) <= 1.0, "one that says where its Likes are gets the popup there")
	spot_screen.free()
	await _until(func() -> bool: return _pop_of(fx) == null, 3.0)
	# Near the edge the popup stays on the screen.
	var edge: Node2D = fx.pop(Vector2(2, 2), 123)
	_expect(edge.position.x >= 0.0 and edge.position.y >= 0.0, "a popup at the corner of the screen is kept on it (%s)" % str(edge.position))
	var far: Node2D = fx.pop(Vector2(319, 179), 123)
	_expect(far.position.x + 16 + 2 + 3 * 8 <= 320.0 and far.position.y + 16 <= 180.0, "and at the other corner (%s)" % str(far.position))
	edge.free()
	far.free()
	_done("likes")
	# The rank-up burst: the banner comes up, the burst round the mascot.
	var ranks: int = fx.rank_bursts
	_profile.add_points(1000)
	await _until(func() -> bool: return fx.rank_bursts > ranks, 3.0)
	_expect(fx.rank_bursts == ranks + 1, "a rank-up bursts round the mascot (%d)" % fx.rank_bursts)
	var rank_strips := _children_of(fx, strip_script).filter(func(n: Node) -> bool: return n.cell == 32)
	_expect(rank_strips.size() == 1 and rank_strips[0].frames == 6, "with P-06's six frames of 32 px")
	if rank_strips.size() == 1:
		var middle: Vector2 = rank_strips[0].position + Vector2(16, 16)
		_expect(middle.distance_to(_ow.player_center()) <= 1.0, "centred on him (%s, %s)" % [str(middle), str(_ow.player_center())])
	await _until(func() -> bool: return _children_of(fx, strip_script).is_empty(), 3.0)
	_expect(_children_of(fx, strip_script).is_empty(), "and it frees itself")
	_done("rank")
	await _check_settings_screen()
	_main.queue_free()
	await process_frame


## A node of the pass's popup class under `fx`, or null.
func _pop_of(fx: Node) -> Node2D:
	for child in fx.get_children():
		if child.get_class() == "Node2D" and child.get("label") != null:
			return child
	return null


## A full-screen screen that says where its Likes are.
class _SpotScreen extends Node:
	var spot := Vector2(280, 24)

	func like_spot() -> Vector2:
		return spot


func _check_settings_screen() -> void:
	var screen: Node = (load("res://scripts/ui/settings_screen.gd") as GDScript).new()
	root.add_child(screen)
	screen.open()
	await process_frame
	var ids: Array = screen.list.rows.map(func(row: Dictionary) -> Variant: return row.get("id", &""))
	_expect(ids == [&"music", &"sfx", &"fullscreen", &"shake", &"controls", &"back"], "the settings list has the shake row after the fullscreen one (%s)" % str(ids))
	var at := ids.find(&"shake")
	_expect(at == screen.ROW_SHAKE and screen.list.rows[at].value == Loc.text("ui_settings_on"), "it says På (%s)" % str(screen.list.rows[at]))
	screen._on_activated(at)
	_expect(not _shake_script.enabled and screen.list.rows[at].value == Loc.text("ui_settings_off"), "Enter on it turns the shake off, and it says Av")
	screen._on_adjusted(at, 1)
	_expect(_shake_script.enabled and screen.list.rows[at].value == Loc.text("ui_settings_on"), "left or right toggles it back on")
	var file := ConfigFile.new()
	file.load(SETTINGS_PATH)
	_expect(file.get_value("display", "shake", false) == true, "and the file has it")
	screen.close()
	screen.queue_free()
	await process_frame
	_done("screen")
