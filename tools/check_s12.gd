extends SceneTree
## Headless S12 check: the Konami cheat and the debug shortcuts. Run:
##   godot --headless --fixed-fps 60 --path . --script res://tools/check_s12.gd
## Part 1 checks the data and the text against docs/GDD-systems.md section 8. Part 2 feeds the rolling buffer (`Konami`)
## the code, slips, gaps, other buttons and noise. Part 3 plays the real overworld through `Main` with real input events:
## the code pays 99 Likes once, fills HP and turns invincibility on, the final A talks to nobody, later codes flip the
## invincibility, and it does nothing while a dialogue is open, a screen blocks it, the overworld is locked, the game is
## paused or no game runs, after a gap of more than a second, or on a held stick; a new game pays again. Parts 4 and 5 do
## it in the menu of a real battle and in a real boss stage (HP filled, invincibility live, the stage frozen while the line
## shows, the encounter handing the full HP back). Part 6 runs the debug shortcuts. The checks use their own save file
## (user://check_s12.json) and never touch the player's.
## Prints "S12 CHECK PASS" (exit 0), or every failure (exit 1). Waits count game seconds, so --fixed-fps is optional.

## Sums the process delta; without --fixed-fps a headless frame is not 1/60 s.
class Clock extends Node:
	var seconds := 0.0

	func _process(delta: float) -> void:
		seconds += delta


const SAVE_PATH := "user://check_s12.json"
const GDD_SYSTEMS := "res://docs/GDD-systems.md"
const CODE: Array[StringName] = [
	&"btn_up", &"btn_up", &"btn_down", &"btn_down", &"btn_left", &"btn_right", &"btn_left", &"btn_right", &"btn_b", &"btn_a",
]
## Each part adds its name when it reaches its last line: a script error inside a part would otherwise end it early and
## still print PASS.
const PARTS: Array[String] = ["data", "buffer", "overworld", "battle", "stage", "debug"]

var _failures: PackedStringArray = []
var _marks: Array[String] = []
var _clock := Clock.new()
var _game: Node
var _profile: Node
var _save: Node
var _dialogue: Node
var _em: Node
var _main: Node
var _ow: Node
var _cheat: Node
var _hud: Control
var _session: Node
var _events: Array = []  # what Cheat.activated said: [first, invincible]
var _talked: Array = []  # what the overworld interacted with


func _initialize() -> void:
	root.add_child(_clock)
	await process_frame  # autoload _ready() has run after the first frame
	TranslationServer.set_locale("sv")
	_game = root.get_node("Game")
	_profile = root.get_node("Profile")
	_save = root.get_node("Save")
	_dialogue = root.get_node("Dialogue")
	_em = root.get_node("EncounterManager")
	_save.path = SAVE_PATH
	_cleanup()
	_check_data()
	_check_buffer()
	await _setup_game()
	await _check_overworld()
	await _check_battle()
	await _check_stage()
	await _check_debug()
	_cleanup()
	for part in PARTS:
		_expect(_marks.has(part), "part '%s' ran to its end" % part)
	if _failures.is_empty():
		print("S12 CHECK PASS")
		quit(0)
	else:
		for f in _failures:
			printerr("S12 CHECK FAIL: ", f)
		quit(1)


## The Likes of a new save (data/constants.csv START_LIKES), so the check follows a retune.
func _start() -> int:
	return _game.const_int("START_LIKES")


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)


# ---- part 1: data and text ----

func _check_data() -> void:
	_expect(_game.const_int("KONAMI_BUFFER_LEN") == 10, "KONAMI_BUFFER_LEN is 10")
	_expect(is_equal_approx(_game.const_float("KONAMI_TIMEOUT_SEC"), 1.0), "KONAMI_TIMEOUT_SEC is 1 s")
	_expect(_game.const_int("KONAMI_LIKES") == 99, "KONAMI_LIKES is 99")
	for key in ["ui_konami_first", "ui_konami_on", "ui_konami_off", "ui_hud_invincible", "npc_hub_stammisen_hint_konami", "ending_stats_cheat"]:
		_expect(Loc.has(key), "text key %s exists" % key)
	_expect(String(TranslationServer.translate("ui_konami_first")).contains("{n}"), "the first line has the {n} of the Likes")
	var gdd := FileAccess.get_file_as_string(GDD_SYSTEMS)
	_expect(gdd.contains("Input ↑↑↓↓←→←→ then B, A."), "GDD-systems section 8 names the code the check feeds")
	for name in ["KONAMI_BUFFER_LEN", "KONAMI_TIMEOUT_SEC", "KONAMI_LIKES"]:
		_expect(gdd.contains(name), "GDD-systems section 8 names %s" % name)
	var hint := Loc.text("npc_hub_stammisen_hint_konami")
	_expect(hint.contains("upp, upp, ner, ner, vänster, höger,\nvänster, höger, B, A"), "Stammisen's hint spells the same code")
	var strip := "res://assets/fx/spr_fx_cheat_flash_burst.png"  # P-06 run 5: four 32x32 frames side by side
	var strip_texture := load(strip) as Texture2D if ResourceLoader.exists(strip) else null
	_expect(strip_texture != null and strip_texture.get_size() == Vector2(128, 32), "P-06's cheat flash strip is in the project, 4 frames of 32x32")
	_marks.append("data")


# ---- part 2: the buffer ----

func _check_buffer() -> void:
	var k: GDScript = load("res://scripts/konami.gd")
	var seq: Array = k.SEQUENCE
	_expect(seq == CODE, "the sequence is up up down down left right left right B A")
	_expect(k.COUNTED.size() == 6 and not k.COUNTED.has(&"btn_pause"), "the buffer counts the four directions, B and A, not pause")
	# The exact code fires on its last input and on none before.
	var b = k.new(10, 1.0)
	var fired := _feed_all(b, CODE, 0.0, 0.1)
	_expect(fired == [9], "the exact code fires on the 10th input only (%s)" % str(fired))
	_expect(b.size() == 0, "the buffer is empty after a match")
	# A press after the match does not fire again; the whole code fires again.
	_expect(not b.feed(&"btn_a", 5.0), "an A after the match does nothing")
	b.clear()
	_expect(_feed_all(b, CODE, 6.0, 0.1) == [9], "the code can be entered again")
	# Rolling: slips before the code do not stop it.
	var slip: Array[StringName] = [&"btn_up", &"btn_a", &"btn_b", &"btn_up", &"btn_up", &"btn_up", &"btn_left"]
	slip.append_array(CODE)
	b.clear()
	_expect(_feed_all(b, slip, 0.0, 0.1) == [slip.size() - 1], "slips before the code do not stop it")
	# Wrong order, a missing input, B and A swapped.
	var swapped := CODE.duplicate()
	swapped[8] = &"btn_a"
	swapped[9] = &"btn_b"
	b.clear()
	_expect(_feed_all(b, swapped, 0.0, 0.1).is_empty(), "A then B is not the code")
	var short := CODE.duplicate()
	short.remove_at(3)
	b.clear()
	_expect(_feed_all(b, short, 0.0, 0.1).is_empty(), "one down missing is not the code")
	var wrong_dir := CODE.duplicate()
	wrong_dir[5] = &"btn_left"
	b.clear()
	_expect(_feed_all(b, wrong_dir, 0.0, 0.1).is_empty(), "a wrong direction is not the code")
	# The one second: more than 1 s since the last input clears, exactly 1 s does not.
	b.clear()
	_expect(_feed_all(b, CODE, 0.0, 1.0) == [9], "a gap of exactly 1 s keeps the buffer")
	b.clear()
	_expect(_feed_all(b, CODE, 0.0, 1.01).is_empty(), "a gap of more than 1 s clears it")
	b.clear()
	var half := _feed_all(b, CODE.slice(0, 5), 0.0, 0.1)
	var after_gap := _feed_all(b, CODE.slice(5), 1.5, 0.1)
	_expect(half.is_empty() and after_gap.is_empty() and b.size() == 5, "five inputs, a pause of 1.1 s, then the other five: no code (%d held)" % b.size())
	b.clear()
	_feed_all(b, CODE.slice(0, 5), 0.0, 0.1)
	_expect(_feed_all(b, CODE.slice(5), 0.9, 0.1) == [4], "the same with a pause of 0.5 s is the code")
	# Other buttons pass by: they do not clear the buffer and do not restart the clock.
	b.clear()
	_feed_all(b, CODE.slice(0, 5), 0.0, 0.1)
	_expect(not b.feed(&"btn_pause", 1.2) and b.size() == 5, "pause is not counted and does not clear")
	_expect(_feed_all(b, CODE.slice(5), 1.45, 0.1).is_empty(), "pause did not restart the second")
	b.clear()
	var with_pause: Array[StringName] = CODE.slice(0, 4)
	with_pause.append(&"btn_pause")
	with_pause.append_array(CODE.slice(4))
	_expect(_feed_all(b, with_pause, 0.0, 0.1) == [10], "a press of pause in the middle does not stop the code")
	# The buffer holds KONAMI_BUFFER_LEN inputs at most, noise included, and the code still comes after it.
	b.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var noise: Array[StringName] = []
	for i in 500:
		noise.append(k.COUNTED[rng.randi_range(0, 5)])
	_feed_all(b, noise, 0.0, 0.05)  # noise may contain the code by chance; the buffer is what is checked
	_expect(b.size() <= 10, "the buffer never holds more than 10 inputs (%d)" % b.size())
	b.clear()
	_expect(_feed_all(b, noise + CODE, 0.0, 0.05).has(noise.size() + 9), "the code fires after noise")
	# A buffer shorter than the code would never match, so it is raised to the code's length.
	_expect(k.new(3, 1.0).length == 10, "a buffer length below 10 is raised to 10")
	_marks.append("buffer")


## Feeds `inputs` at `t0`, `t0 + gap`, ... and returns the indexes at which the code fired.
func _feed_all(b: Variant, inputs: Array, t0: float, gap: float) -> Array:
	var fired := []
	var t := t0
	for i in inputs.size():
		if b.feed(inputs[i], t):
			fired.append(i)
		t += gap
	return fired


# ---- the game ----

## Main on a new game in the headless check's own save file, with its cheat and HUD.
func _setup_game() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await _frames(3)
	_ow = _main.get_node("ModeHost").get_child(0)
	_cheat = _main.get_node("Cheat")
	_hud = _main.get_node("Ui/Hud")
	_session = get_first_node_in_group(&"session")
	_cheat.activated.connect(func(first: bool, invincible: bool) -> void: _events.append([first, invincible]))
	_ow.interacted.connect(func(id: String, _kind: String) -> void: _talked.append(id))


# ---- part 3: the overworld ----

func _check_overworld() -> void:
	var p := _profile
	_expect(_main.get_child(_main.get_child_count() - 1) == _session and _session != null, "Main holds the Cheat and the Session, the Session last")
	_expect(p.in_game and p.likes == _start() and p.hp == p.max_hp and p.flags.is_empty(), "a new game: START_LIKES, full HP, no flags")
	_expect(_cheat.available(), "the cheat is available in a quiet overworld")
	_expect(not _cheat.flash.playing(), "no flash before the code")

	# The first code, next to Stammisen: the arrows go to the buffer, B and A come through the input pipeline.
	p.set_hp(10)
	_ow.start("S1", Vector2i(9, 5), Vector2i.UP)
	await _frames(2)
	for action in CODE.slice(0, 8):
		_feed(action)
	_expect(_cheat.buffer.size() == 8 and not _dialogue.active, "eight inputs wait in the buffer")
	await _press(&"btn_b")
	_expect(_cheat.buffer.size() == 9 and not _dialogue.active, "B joins them, nothing fires yet")
	await _press(&"btn_a")
	_expect(_events == [[true, true]], "the code fires once, as the first activation, with invincibility on (%s)" % str(_events))
	_expect(_talked.is_empty(), "the final A did not talk to Stammisen in front of the player (%s)" % str(_talked))
	_expect(_dialogue.active and _ow.locked, "the joke line is a dialogue and locks the overworld")
	_expect(_box_text() == Loc.text("ui_konami_first", {"n": 99}), "the line reads: Konami-koden! ... +99 upp-tummar, full HP (%s)" % _box_text().replace("\n", " / "))
	_expect(p.likes == _start() + 99, "the first code pays 99 Likes (%d)" % p.likes)
	_expect(p.hp == p.max_hp, "and fills HP (%d/%d)" % [p.hp, p.max_hp])
	_expect(p.has_flag("cheat_konami") and p.has_flag("invincible"), "and sets cheat_konami and invincible")
	_expect(_cheat.buffer.size() == 0, "the buffer is empty after the code")
	_expect(_cheat.flash.playing(), "the flash plays")
	_expect(_cheat.flash.sheet != null, "and it plays P-06's strip, not the code-drawn stand-in")
	await _close_dialogue()
	await _frames(2)
	_expect(not _ow.locked and _talked.is_empty(), "closing the line frees the overworld and talks to nobody (%s)" % str(_talked))
	_expect(_hud._hp_numbers.text == "Odödlig", "the HUD says Odödlig (%s)" % _hud._hp_numbers.text)
	await _wait(0.5)
	_expect(not _cheat.flash.playing(), "the flash is over after its four frames")
	var saved := _saved()
	_expect(saved.get("flags", {}).get("cheat_konami") == true and saved.get("flags", {}).get("invincible") == true and saved.get("likes") == float(_start() + 99), "the flags and the Likes are in the autosave")

	# Invincible in the overworld: a hazard step costs nothing.
	_expect(p.hazard(0.5) == 0 and p.damage(7) == 0, "invincible: damage and hazards are 0")

	# The second code only flips the invincibility and heals; the Likes are paid once.
	p.set_hp(5)
	await _sequence(CODE)
	_expect(_events.size() == 2 and _events[1] == [false, false], "the second code is not a first one and turns invincibility off (%s)" % str(_events))
	_expect(_box_text() == Loc.text("ui_konami_off"), "the line says Odödlighet: av (%s)" % _box_text())
	_expect(p.likes == _start() + 99 and p.hp == p.max_hp and not p.has_flag("invincible") and p.has_flag("cheat_konami"), "no Likes again, HP full, invincibility off (%d, %d)" % [p.likes, p.hp])
	await _close_dialogue()
	await _frames(2)
	_expect(_hud._hp_numbers.text == "%d/%d" % [p.max_hp, p.max_hp], "the HUD shows the HP again (%s)" % _hud._hp_numbers.text)
	_expect(p.damage(4) == 4, "the player can be hurt again")
	await _sequence(CODE)
	_expect(_events.size() == 3 and _events[2] == [false, true] and _box_text() == Loc.text("ui_konami_on"), "the third code turns it on again (%s)" % str(_events))
	_expect(p.likes == _start() + 99 and p.hp == p.max_hp, "still the same Likes and full HP")
	await _close_dialogue()
	await _frames(2)

	# V8: with the Turbostolen on, on the map, the code is typed as before: the chair adds no press, so the last B is still the code's and the bag stays shut.
	p.set_flag("item_key_turbostol")
	p.set_flag("ride_on")
	_ow.start("MAP")
	await _frames(40)
	var rolling := _events.size()
	_expect(_ow.riding() and p.has_flag("invincible"), "on the map with the chair on they ride, and the cheat is on from the third code")
	await _sequence(CODE)
	_expect(_events.size() == rolling + 1 and _events[rolling] == [false, false] and not p.has_flag("invincible"), "the code fires on the chair as it does on foot (%s)" % str(_events))
	_expect(not _main.get_node("Trade").screen.is_open, "and its last B did not open the bag")
	await _close_dialogue()
	await _frames(2)
	await _sequence(CODE)  # on again, as the next part expects
	await _close_dialogue()
	await _frames(2)
	_expect(p.has_flag("invincible"), "and the next code turns it on again")
	p.flags.erase("ride_on")
	p.flags.erase("item_key_turbostol")
	_ow.start("S1", Vector2i(9, 5), Vector2i.UP)
	await _frames(2)

	# Moments when it does nothing.
	var count := _events.size()
	_dialogue.say(["ui_ok"])
	await _frames(2)
	await _sequence(CODE)
	_expect(_events.size() == count and _cheat.buffer.size() == 0, "not while a dialogue is open, and the buffer was cleared")
	await _close_dialogue()
	await _frames(2)
	_cheat.block(&"market")
	_expect(not _cheat.available(), "a screen that blocks the cheat makes it unavailable")
	await _idle_spot()
	await _sequence(CODE)
	_expect(_events.size() == count, "not while a screen has blocked it")
	_cheat.unblock(&"market")
	await _idle_spot()
	_ow.locked = true
	await _sequence(CODE)
	_expect(_events.size() == count, "not while the overworld is locked (a menu of another system)")
	_ow.locked = false
	await _idle_spot()
	_game.set_paused(true)
	_expect(not _cheat.available(), "a paused game is not available for the cheat")
	await _sequence(CODE)
	_game.set_paused(false)
	_expect(_events.size() == count, "not while the game is paused")
	await _idle_spot()
	_profile.in_game = false
	await _sequence(CODE)
	_profile.in_game = true
	_expect(_events.size() == count, "not when no game runs (the title, the settings)")
	_ow.set("_busy", true)
	_expect(_ow.is_fading() and not _cheat.available(), "not while the screen fades through a door")
	_ow.set("_busy", false)
	_expect(_cheat.available(), "and available again after it (game %s, busy %s, dialogue %s, blocks %s, paused %s, locked %s, em %s)" % [_profile.in_game, _cheat._busy, _dialogue.active, _cheat._blocks, paused, _ow.locked, _em.running])
	await _close_dialogue()

	# The second: five inputs, a pause of 1.2 s, the other five do not make the code; without the pause they do.
	_cheat.buffer.clear()
	for action in CODE.slice(0, 5):
		_feed(action)
	await _wait(1.2)
	for action in CODE.slice(5):
		_feed(action)
	_expect(_events.size() == count and _cheat.buffer.size() == 5, "a pause of 1.2 s in the middle breaks the code (%d held)" % _cheat.buffer.size())
	_cheat.buffer.clear()
	for action in CODE:
		_feed(action)
	_expect(_events.size() == count + 1, "the same inputs without the pause fire it")
	await _close_dialogue()
	await _frames(2)
	count = _events.size()

	# A press that comes while the cheat is unavailable empties the buffer: eight inputs, a B under a lock, then B and A are no code.
	_cheat.buffer.clear()
	for action in CODE.slice(0, 8):
		_feed(action)
	_ow.locked = true
	_feed(&"btn_b")
	_ow.locked = false
	_expect(_cheat.buffer.size() == 0, "a press while the cheat is unavailable empties the buffer")
	_feed(&"btn_b")
	_feed(&"btn_a")
	_expect(_events.size() == count and _cheat.buffer.size() == 2, "the rest of a code cut short by a lock does not complete it")
	_cheat.buffer.clear()
	# A key that is held repeats as echo events; only the first press counts.
	var echo := InputEventKey.new()
	echo.physical_keycode = KEY_UP
	echo.pressed = true
	echo.echo = true
	for i in 5:
		_cheat._input(echo)
	_expect(_cheat.buffer.size() == 0, "echo events of a held key are not counted")
	var first_press := InputEventKey.new()
	first_press.physical_keycode = KEY_UP
	first_press.pressed = true
	_cheat._input(first_press)
	_expect(_cheat.buffer.size() == 1, "the first press of the key is")
	_cheat.buffer.clear()

	# A stick held past its dead zone sends event after event: only the push counts.
	_cheat.buffer.clear()
	for value in [-1.0, -1.0, -0.9, -1.0, 0.0]:
		var stick := InputEventJoypadMotion.new()
		stick.axis = JOY_AXIS_LEFT_Y
		stick.axis_value = value
		Input.parse_input_event(stick)
		await process_frame
	await _wait(0.5)
	_expect(_cheat.buffer.size() == 1, "a held stick counts as one press of up (%d)" % _cheat.buffer.size())
	_cheat.buffer.clear()

	# A new game is a new save: the code pays again.
	_session.new_game()
	await _frames(2)
	_expect(_profile.likes == _start() and not _profile.has_flag("cheat_konami") and not _profile.has_flag("invincible"), "a new game forgets the cheat")
	await _sequence(CODE)
	_expect(_events.size() == count + 1 and _events[count] == [true, true] and _profile.likes == _start() + 99, "and the code pays 99 Likes again (%d)" % _profile.likes)
	await _close_dialogue()
	await _frames(2)
	_marks.append("overworld")


# ---- part 4: a battle ----

func _check_battle() -> void:
	var p := _profile
	p.set_flag("invincible", false)
	p.set_hp(10)
	var count := _events.size()
	_em.start({"kind": "wild", "zone_id": "FIELD_A", "mode": "battle", "enemy_id": "troll_bait", "level": 1, "seed": 5, "fast": true})
	_expect(_em.running and _em.mode_node == null and not _cheat.available(), "not during the transition into the fight")
	var battle: Node = await _mode_ready()
	_expect(battle != null and battle.state == 1, "the battle opens its menu (state %s)" % str(battle.state if battle else "none"))
	if battle == null:
		_marks.append("battle")
		return
	_expect(battle.rules.hp == 10 and not battle.rules.invincible, "the battle starts with the profile's 10 HP and no invincibility")
	_expect(_cheat.available(), "the cheat is available in the menu")
	battle.state = 3  # PLAYING: the round's events show
	_expect(not _cheat.available(), "not while a round's events play")
	battle.state = 4  # RESULT
	_expect(not _cheat.available(), "not on the result screen")
	battle.state = 1
	_dialogue.say(["ui_ok"])  # a box over the menu (the battle does not lock anything itself)
	await _frames(2)
	_expect(not _cheat.available(), "not while a dialogue is open over a battle")
	await _sequence(CODE)
	_expect(_events.size() == count and _cheat.buffer.size() == 0, "the code does nothing under an open box")
	await _close_dialogue()
	await _frames(2)
	_expect(battle.state == 1 and battle.rules.round_no == 1, "the box's keys did not touch the battle menu")
	await _sequence(CODE)
	_expect(_events.size() == count + 1 and _events[count] == [false, true], "the code fires in the battle menu (%s)" % str(_events.slice(count)))
	_expect(_dialogue.active and _box_text() == Loc.text("ui_konami_on"), "with its line over the battle (%s)" % _box_text())
	_expect(battle.rules.hp == battle.rules.max_hp and battle.rules.invincible, "the battle's own HP is full and its player invincible (%d)" % battle.rules.hp)
	_expect(battle._player_numbers.text == "%d/%d" % [battle.rules.max_hp, battle.rules.max_hp], "the plate shows the full HP (%s)" % battle._player_numbers.text)
	_expect(battle.state == 1 and battle.rules.round_no == 1 and battle.rules.last_action == "", "the final A chose nothing in the menu")
	_expect(battle.cursor == 0, "the arrows walked the cursor back to the first row (%d)" % battle.cursor)
	_expect(p.likes == _start() + 99 and p.hp == p.max_hp, "no Likes again, the profile is full too")
	await _close_dialogue()
	await _frames(2)
	_expect(battle.state == 1 and battle.rules.round_no == 1 and battle.rules.last_action == "", "closing the line chose nothing either")
	# The next code turns it off in the same fight.
	await _sequence(CODE)
	_expect(_events.size() == count + 2 and _events[count + 1] == [false, false] and not battle.rules.invincible, "the second code turns the battle's invincibility off")
	await _close_dialogue()
	await _frames(2)
	await _sequence(CODE)
	_expect(battle.rules.invincible, "the third turns it on")
	await _close_dialogue()
	await _frames(2)
	# Played on: the enemy never lands a hit, and the encounter hands the full HP back.
	var guard := 0
	while _em.running and guard < 600:
		if is_instance_valid(battle) and battle.state == 1 and battle.rules.outcome.is_empty():
			battle.choose("attack")
			_expect(battle.rules.hp == battle.rules.max_hp, "invincible: the enemy's hit left HP full (%d)" % battle.rules.hp)
		await process_frame
		guard += 1
	_expect(not _em.running, "the fight ends")
	_expect(p.hp == p.max_hp, "the full HP is what the encounter handed back (%d/%d)" % [p.hp, p.max_hp])
	await _frames(3)
	_expect(_ow.visible and not _ow.locked, "the overworld is back and free")
	_marks.append("battle")


# ---- part 5: a boss stage ----

func _check_stage() -> void:
	var p := _profile
	p.set_flag("invincible", false)
	p.set_hp(12)
	var count := _events.size()
	_em.start({"kind": "boss", "stage_id": "B1", "mode": "stage"})
	var stage: Node = await _mode_ready()
	_expect(stage != null and stage.data != null, "the stage B1 runs")
	if stage == null or stage.data == null:
		_marks.append("stage")
		return
	var phases: Dictionary = stage.get_script().get_script_constant_map()["Phase"]
	_expect(_cheat.available(), "the cheat is available at the start of a stage (the GO phase)")
	var guard := 0
	while stage.phase != phases["PLAY"] and guard < 600:
		await process_frame
		guard += 1
	_expect(stage.phase == phases["PLAY"], "the stage plays")
	stage.hp = 5
	stage.phase = phases["TALK"]
	_expect(not _cheat.available(), "not while the stage talks")
	stage.phase = phases["DYING"]
	_expect(not _cheat.available(), "not while the mascot loses a life")
	stage.phase = phases["PLAY"]
	_expect(not stage.invincible and stage.hp == 5, "before the code: 5 HP and not invincible")
	await _sequence(CODE)
	_expect(_events.size() == count + 1 and _events[count] == [false, true], "the code fires in a stage (%s)" % str(_events.slice(count)))
	_expect(stage.phase == phases["TALK"] and _dialogue.active, "the stage freezes while the line shows")
	_expect(_box_text() == Loc.text("ui_konami_on"), "the line is the Odödlighet one (%s)" % _box_text())
	_expect(stage.hp == stage.max_hp and int(stage.ctx.hp) == int(stage.ctx.max_hp), "HP is full, and the HP the stage hands back too (%d, %d)" % [stage.hp, int(stage.ctx.hp)])
	_expect(stage.invincible and p.has_flag("invincible"), "the stage reads the invincibility live")
	var time_before: float = stage.time
	await _frames(20)
	_expect(is_equal_approx(stage.time, time_before), "the stage clock stood still while the line was up")
	await _close_dialogue()
	await _frames(2)
	_expect(stage.phase == phases["PLAY"], "the stage runs again when the line has closed (phase %d)" % stage.phase)
	_expect(not stage.hurt_player(0.3, 0.0, &"check") and stage.hp == stage.max_hp, "an invincible mascot cannot be hurt")
	await _sequence(CODE)
	_expect(_events.size() == count + 2 and _events[count + 1] == [false, false] and not stage.invincible, "the second code turns it off")
	await _close_dialogue()
	await _frames(2)
	stage.player.invuln = 0.0
	_expect(stage.hurt_player(0.3, 0.0, &"check") and stage.hp < stage.max_hp, "and the mascot can be hurt again")
	stage.phase = phases["ENDING"]
	_expect(not _cheat.available(), "not on the clear and fail cards")
	stage.phase = phases["PLAY"]
	# The stage ends: the forum HP that goes back is the full one.
	stage._finish({"outcome": "fail", "hp": int(stage.ctx.hp), "likes_delta": 0, "points_delta": 0, "tier": ""})
	guard = 0
	while _em.running and guard < 600:
		await process_frame
		guard += 1
	_expect(not _em.running and p.hp == p.max_hp, "the encounter hands the full HP back (%d/%d)" % [p.hp, p.max_hp])
	await _frames(3)
	_marks.append("stage")


# ---- part 6: the debug shortcuts ----

func _check_debug() -> void:
	var p := _profile
	var dbg: Node = _main.get_node_or_null("DebugKeys")
	var script: GDScript = load("res://scripts/debug_keys.gd")
	_expect(script.enabled() == OS.is_debug_build() and dbg != null, "the shortcuts are on in a debug build and Main added them")
	if dbg == null:
		_marks.append("debug")
		return
	_expect(not script.KEYS.has(KEY_F5) and not script.KEYS.has(KEY_F11) and not script.KEYS.has(KEY_F12), "no shortcut on F5, F11 or F12 (the browser's)")
	p.set_flag("invincible", false)
	_ow.start("S1")
	await _frames(2)
	# zones, likes, rank, god
	_expect(not _ow.show_zones and dbg.run(&"zones") and _ow.show_zones and dbg.run(&"zones") and not _ow.show_zones, "F2 shows and hides the encounter lanes")
	var likes: int = p.likes
	_expect(dbg.run(&"likes") and p.likes == likes + 100, "F7 gives 100 Likes")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F7
	key.pressed = true
	Input.parse_input_event(key)
	await _frames(2)
	_expect(p.likes == likes + 200, "and the key event runs it too (%d)" % p.likes)
	p.new_game()
	for rank in range(1, 6):
		_expect(dbg.run(&"rank") and p.rank == rank and p.points == p.threshold(rank), "F6 lifts the rank to %d (rank %d, %d points)" % [rank, p.rank, p.points])
	_expect(not dbg.run(&"rank") and p.rank == 5, "and does nothing at Legend")
	p.set_hp(3)
	_expect(dbg.run(&"god") and p.has_flag("invincible") and p.hp == p.max_hp and not p.has_flag("cheat_konami") and p.likes == _start(), "F8 turns invincibility on and fills HP without the Konami payout or flag")
	_expect(dbg.run(&"god") and not p.has_flag("invincible"), "and off again")
	# warp: every room in the order of rooms.csv, on a floor tile
	var ids: Array[String] = []
	for row in CsvTable_rows("res://data/rooms.csv"):
		ids.append(row.id)
	var rooms_seen := 0
	var at := ids.find(_ow.room.id)
	for i in ids.size():
		at = (at + 1) % ids.size()
		_expect(dbg.run(&"warp") and _ow.room.id == ids[at], "F9 enters %s (%s)" % [ids[at], _ow.room.id])
		_expect(_ow.room.glyph(_ow.tile) != "#" and not _ow.room.objects.has(_ow.tile) and not _ow.room.doors.has(_ow.tile), "and stands on an open tile of %s, not on a door (%s)" % [_ow.room.id, str(_ow.tile)])
		rooms_seen += 1
		await _frames(3)
		await _close_dialogue()  # Marknad's rules popup (S9) opens on the first visit to M1
	_expect(rooms_seen == ids.size() and _ow.room.id == "S1", "F9 went round all %d rooms and came back to S1" % ids.size())
	# fight: the zone's rows, one after the other
	_ow.start("MAP", Vector2i(29, 39))
	await _frames(2)
	var rows: Array = _em.rows_for("FIELD_A")
	for i in 2:
		_expect(dbg.run(&"fight") and _em.running, "F3 starts a fight %d on the map" % (i + 1))
		var battle: Node = await _mode_ready()
		_expect(battle != null and battle.has_method(&"choose") and String(battle._ctx.enemy_id) == String(rows[i].enemy_id) and int(battle._ctx.level) == int(rows[i].level), "the fight is the row %d of the zone: %s level %s" % [i, rows[i].enemy_id, rows[i].level])
		await _end_mode({"outcome": "flee", "hp": int(battle._ctx.hp)})
		await _frames(3)
		_expect(not _ow.locked and _ow.visible, "the overworld is free after the fight")
	# stage: B1, then B2 from the arena
	_expect(dbg.run(&"stage") and _em.running, "F4 starts the first boss")
	var boss: Node = await _mode_ready()
	_expect(boss != null and boss.has_method(&"choose") and String(boss._ctx.enemy_id) == "boss_beige" and String(boss._ctx.get("stage_id", "")) == "B1", "it is the battle of B1, as the table says (V12)")
	await _end_mode({"outcome": "fail", "hp": 1})
	await _frames(3)
	_expect(dbg.run(&"stage", true) and _em.running, "Shift+F4 starts the next one as a stage")
	var stage: Node = await _mode_ready()
	_expect(stage != null and stage.data != null and stage.data.id == "B2" and String(stage.ctx.get("debug_start", "")) == "arena", "it is B2 from the arena")
	await _end_mode({"outcome": "fail", "hp": 1})
	await _frames(3)
	# when it must not run
	_ow.start("S1")
	await _frames(2)
	_dialogue.say(["ui_ok"])
	await _frames(2)
	var room_before: String = _ow.room.id
	_expect(not dbg.run(&"warp") and not dbg.run(&"fight") and not dbg.run(&"stage") and not dbg.run(&"rank") and not dbg.run(&"god") and _ow.room.id == room_before and not _em.running, "no shortcut starts anything while a dialogue is open")
	await _close_dialogue()
	await _frames(2)
	_ow.locked = true
	_expect(not dbg.run(&"warp") and not dbg.run(&"stage"), "nor while the overworld is locked")
	_ow.locked = false
	p.in_game = false
	_expect(not dbg.run(&"likes") and not dbg.run(&"zones"), "nor when no game runs")
	p.in_game = true
	_expect(not dbg.run(&"nonsense"), "an unknown shortcut does nothing")
	_marks.append("debug")


# ---- helpers ----

## Rows of a res:// CSV, through the script the game uses (a script run with --script compiles before the autoloads exist).
func CsvTable_rows(path: String) -> Array:
	var script: GDScript = load("res://scripts/csv_table.gd")
	return script.rows(path)


## The mode scene the EncounterManager has put up (after the fade in the plan's own seconds), or null after a while.
func _mode_ready() -> Node:
	var guard := 0
	while guard < 900:
		await process_frame
		guard += 1
		var mode: Node = _em.mode_node
		if mode != null and is_instance_valid(mode) and mode.has_method(&"cheat_ready") and (mode.get("rules") != null or mode.get("data") != null or mode.get("phase") != null):
			if mode.get("state") != null and mode.state == 0:
				if bool(mode.get("_waiting")):
					await _press(&"btn_a")  # the opening line stays up until btn_a closes it
				continue  # the battle's intro is still showing
			return mode
	return null


## Ends the running mode with `result` and waits until the encounter is over.
func _end_mode(result: Dictionary) -> void:
	var mode: Node = _em.mode_node
	if mode != null:
		mode.finished.emit(result)
	var guard := 0
	while _em.running and guard < 600:
		await process_frame
		guard += 1


## The text of the dialogue box that shows now.
func _box_text() -> String:
	return String(_dialogue._box.get_node("%Text").text)


func _saved() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_save.path))
	return parsed if parsed is Dictionary else {}


## An input action handed straight to the Cheat node: nothing else sees it, so nothing walks.
func _feed(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	_cheat._input(event)


## A press and a release through the input pipeline, dispatched at the start of the next frames, as real keys are.
func _press(action: StringName) -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame


## An open floor tile of S1 with floor all round it, so that a press of A that the cheat did not swallow talks to nobody.
func _idle_spot() -> void:
	_ow.start("S1", Vector2i(12, 9), Vector2i.DOWN)
	await _frames(2)


## The whole code as presses, then one frame for what they started.
func _sequence(actions: Array) -> void:
	for action in actions:
		await _press(action)
	await process_frame


## Presses btn_a (skip the typing, then the next box) until no dialogue is open.
func _close_dialogue() -> void:
	var guard := 0
	while _dialogue.active and guard < 400:
		if _dialogue._box.visible:
			await _press(&"btn_a")
		else:
			await process_frame
		guard += 1
	await process_frame


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(seconds: float) -> void:
	var until := _clock.seconds + seconds
	while _clock.seconds < until:
		await process_frame


func _cleanup() -> void:
	for suffix in ["", ".bak", ".tmp", ".bad"]:
		DirAccess.remove_absolute(SAVE_PATH + suffix)
