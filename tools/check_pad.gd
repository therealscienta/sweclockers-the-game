extends SceneTree
## Headless controller check: what a pad does in the game, with real pad events (`InputEventJoypadButton` and
## `InputEventJoypadMotion`), not the actions the other checks press. Run:
##   godot --headless --fixed-fps 60 --path . --script res://tools/check_pad.gd
## Part 1 reads the input map (the pad's buttons and sticks of each action, and that no button has two jobs). Part 2 checks `Pad`
## (the family of a pad by the name it reports, the controller list's texts). Part 3 checks the browser rule of `Game`: a pad press
## is not a gesture that unlocks audio until the page has had a key, a click or a touch. Part 4 plays a boss stage with a pad (jump
## on A, on D-pad up and on the stick, run on the D-pad and the stick). Part 5 plays the real `Main`: Start pauses and resumes, the
## pause menu and the settings are reached with the D-pad and A, the Kontroller list switches page, B opens the bag, the D-pad and
## the stick walk, and a battle is left by holding B.
## The check uses its own save file (user://check_pad.json) and never touches the player's.
## Prints "PAD CHECK PASS" (exit 0), or every failure (exit 1).

## Sums the process delta; without --fixed-fps a headless frame is not 1/60 s.
class Clock extends Node:
	var seconds := 0.0

	func _process(delta: float) -> void:
		seconds += delta


const SAVE_PATH := "user://check_pad.json"
const DT := 1.0 / 60.0
const PARTS: Array[String] = ["map", "names", "gate", "stage", "live"]
## What the input map must hold: the pad buttons of each action, and its stick: [axis, sign].
const BUTTONS := {
	&"btn_up": [JOY_BUTTON_DPAD_UP], &"btn_down": [JOY_BUTTON_DPAD_DOWN], &"btn_left": [JOY_BUTTON_DPAD_LEFT],
	&"btn_right": [JOY_BUTTON_DPAD_RIGHT], &"btn_a": [JOY_BUTTON_A], &"btn_b": [JOY_BUTTON_B], &"btn_pause": [JOY_BUTTON_START],
	&"btn_map": [JOY_BUTTON_BACK],
}
const STICKS := {
	&"btn_up": [JOY_AXIS_LEFT_Y, -1], &"btn_down": [JOY_AXIS_LEFT_Y, 1], &"btn_left": [JOY_AXIS_LEFT_X, -1], &"btn_right": [JOY_AXIS_LEFT_X, 1],
}
## Names as a pad reports them: a desktop's and a browser's (the Gamepad API id carries the vendor id).
const NAMES := {
	"Xbox 360 Controller (XInput STANDARD GAMEPAD)": &"xbox",
	"Xbox 360 Controller (STANDARD GAMEPAD Vendor: 045e Product: 028e)": &"xbox",
	"DualSense Wireless Controller": &"playstation",
	"Wireless Controller (STANDARD GAMEPAD Vendor: 054c Product: 09cc)": &"playstation",
	"PS4 Controller": &"playstation",
	"Nintendo Switch Pro Controller": &"nintendo",
	"Pro Controller (STANDARD GAMEPAD Vendor: 057e Product: 2009)": &"nintendo",
	"8BitDo SN30 Pro": &"xbox",
	"": &"xbox",
}

var _failures: PackedStringArray = []
var _marks: Array[String] = []
var _clock := Clock.new()
var _game: Node
var _profile: Node
var _save: Node
var _dialogue: Node
var _em: Node
var _stage_scene: PackedScene
var _pad: GDScript  # Pad and the rest use the autoloads: loaded at run time, never named here
var _main: Node
var _ow: Node
var _menus: Node
var _trade: Node
var _resolved: Array = []


func _initialize() -> void:
	_clock.process_mode = Node.PROCESS_MODE_ALWAYS  # the waits below also run while the game is paused
	root.add_child(_clock)
	await process_frame  # autoload _ready() has run after the first frame
	TranslationServer.set_locale("sv")
	_game = root.get_node("Game")
	_profile = root.get_node("Profile")
	_save = root.get_node("Save")
	_dialogue = root.get_node("Dialogue")
	_em = root.get_node("EncounterManager")
	root.get_node("Audio").set("persist", false)
	_save.path = SAVE_PATH
	_pad = load("res://scripts/pad.gd")
	_stage_scene = load("res://scenes/modes/stage.tscn")
	_cleanup()
	_check_map()
	_check_names()
	await _check_gate()
	await _check_stage()
	await _check_live()
	_cleanup()
	for part in PARTS:
		_expect(_marks.has(part), "part '%s' ran to its end" % part)
	if _failures.is_empty():
		print("PAD CHECK PASS")
		quit(0)
	else:
		for f in _failures:
			printerr("PAD CHECK FAIL: ", f)
		quit(1)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)


# ---- part 1: the input map ----

func _check_map() -> void:
	var owner_of: Dictionary = {}
	for action: StringName in BUTTONS:
		var buttons: Array = []
		var sticks: Array = []
		for event in InputMap.action_get_events(action):
			if event is InputEventJoypadButton:
				buttons.append(event.button_index)
				_expect(event.device == -1, "%s: the pad button works on any pad (device %d)" % [action, event.device])
				_expect(not owner_of.has(event.button_index) or owner_of[event.button_index] == action, "%s: pad button %d is also %s's" % [action, event.button_index, owner_of.get(event.button_index)])
				owner_of[event.button_index] = action
			elif event is InputEventJoypadMotion:
				sticks.append([event.axis, int(signf(event.axis_value))])
		buttons.sort()
		var want: Array = BUTTONS[action].duplicate()
		want.sort()
		_expect(buttons == want, "%s is on pad button(s) %s (%s)" % [action, str(want), str(buttons)])
		if STICKS.has(action):
			_expect(sticks == [STICKS[action]], "%s is also the left stick, %s (%s)" % [action, str(STICKS[action]), str(sticks)])
		else:
			_expect(sticks.is_empty(), "%s has no stick" % action)
	_expect(InputMap.action_get_deadzone(&"btn_up") == 0.5, "the stick has a dead zone of 0.5")
	_marks.append("map")


# ---- part 2: the pad's names ----

func _check_names() -> void:
	for pad_name: String in NAMES:
		_expect(_pad.family_of(pad_name) == NAMES[pad_name], "'%s' is a %s pad (%s)" % [pad_name, NAMES[pad_name], _pad.family_of(pad_name)])
	_expect(not _pad.connected() and _pad.family() == &"xbox", "no pad connected in a headless run, and then the family is Xbox")
	var a_names: Array[String] = []
	var all_rows: Array[String] = []
	for family: StringName in _pad.FAMILIES:
		var lines: Array[String] = _pad.lines(family)
		_expect(lines.size() == _pad.ROW_KEYS.size() and lines.size() == 5, "%s: five lines (%d)" % [family, lines.size()])
		for line in lines:
			all_rows.append(line)
			_expect(not line.is_empty() and not line.contains("{") and not line.begins_with("pad_"), "%s: '%s' is a finished line" % [family, line])
			_expect(line.length() <= 36, "%s: '%s' fits a line of 36 characters (%d)" % [family, line, line.length()])
		for button: StringName in _pad.BUTTONS:
			_expect(Loc.has("pad_%s_%s" % [button, family]), "pad_%s_%s has a text" % [button, family])
		a_names.append(_pad.button_name(&"a", family))
	_expect(a_names[0] == "A" and a_names[1].begins_with("Kryss") and a_names[2].begins_with("B"), "the bottom button is A, Kryss and B (%s)" % str(a_names))
	_expect(_pad.button_name(&"start", &"nintendo") == "Plus" and _pad.button_name(&"start", &"playstation") == "Options", "the menu button is Plus and Options")
	_expect(_pad.lines(&"xbox")[1] == "A: välj, prata" and _pad.lines(&"xbox")[4] == "Start: paus, View: karta", "the Xbox list reads A: välj, prata and Start: paus, View: karta")
	_expect(_pad.button_name(&"map", &"playstation") == "Share/Create" and _pad.button_name(&"map", &"nintendo") == "Minus", "the select button is View, Share/Create and Minus")
	_expect(Loc.text("pad_sound_hint").split("\n").size() == 2, "the sound hint is two lines")
	_marks.append("names")


# ---- part 3: the browser's rule for a pad press ----

func _check_gate() -> void:
	var g := _game
	var was_browser: bool = g.browser
	var was_activated: Callable = g.activated
	var was_unlocked: bool = g.input_unlocked
	var firsts: Array[int] = []
	var count := func() -> void: firsts.append(1)
	g.first_input.connect(count)
	# A browser that has had no key, click or touch: a pad press unlocks nothing, but is remembered.
	g.browser = true
	g.activated = func() -> bool: return false
	_reset_gate()
	await _tap_button(JOY_BUTTON_A)
	_expect(not g.input_unlocked and g.lock_hint and firsts.is_empty(), "browser, no click yet: a pad press does not unlock the audio, and Game remembers it")
	await _tap_button(JOY_BUTTON_B)
	await _tap_button(JOY_BUTTON_START)
	g.set_paused(false)  # there is no pause menu here, but Start still toggled the tree's pause
	_expect(not g.input_unlocked and g.lock_hint and firsts.is_empty(), "nor does a second one, B or Start")
	await _push_stick(JOY_AXIS_LEFT_X, 1.0)
	await _push_stick(JOY_AXIS_LEFT_X, 0.0)
	_expect(not g.input_unlocked and firsts.is_empty(), "nor the stick")
	g.activated = func() -> bool: return true  # what the browser says once a real key came: the page is active
	await _tap_key(KEY_SPACE)
	_expect(g.input_unlocked and not g.lock_hint and firsts.size() == 1, "the next key unlocks it, once, and Game forgets the pad press")
	await _tap_button(JOY_BUTTON_A)
	await _tap_key(KEY_Z)
	_expect(firsts.size() == 1, "and no later press says it again")
	# A key that the browser does not count (Shift, Ctrl, Esc) is no more of a gesture than a pad press: the page has none yet.
	g.activated = func() -> bool: return false
	_reset_gate()
	firsts.clear()
	for code in [KEY_SHIFT, KEY_CTRL, KEY_ESCAPE]:
		await _tap_key(code)
		g.set_paused(false)  # Esc toggles the tree's pause too
	_expect(not g.input_unlocked and g.lock_hint and firsts.is_empty(), "a browser that has had no click: Shift, Ctrl and Esc do not unlock the audio either")
	g.activated = func() -> bool: return true
	await _tap_key(KEY_Z)
	_expect(g.input_unlocked and not g.lock_hint and firsts.size() == 1, "and the next real key does")
	g.activated = func() -> bool: return false
	# A touch is counted as it always was: the browser only calls it a gesture when the finger lifts.
	_reset_gate()
	firsts.clear()
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	Input.parse_input_event(touch)
	await process_frame
	_expect(g.input_unlocked and firsts.size() == 1, "a touch unlocks it")
	# A browser that cannot say (no navigator.userActivation): a key or a click counts as it always did, a pad press does not.
	g.activated = func() -> Variant: return null
	_reset_gate()
	firsts.clear()
	await _tap_button(JOY_BUTTON_A)
	_expect(not g.input_unlocked and g.lock_hint, "a browser that cannot say: a pad press does not unlock the audio")
	await _tap_key(KEY_SHIFT)
	_expect(g.input_unlocked and firsts.size() == 1, "but a key does, as it always did")
	g.activated = func() -> bool: return false
	# A click is a gesture too: the browser counts it, and so says `activated` once it came.
	_reset_gate()
	firsts.clear()
	await _tap_button(JOY_BUTTON_A)
	g.activated = func() -> bool: return true
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		Input.parse_input_event(click)
		await process_frame
	_expect(g.input_unlocked and not g.lock_hint and firsts.size() == 1, "a click after a pad press unlocks it")
	# A page that has been clicked already (the browser says so): the pad press counts.
	_reset_gate()
	firsts.clear()
	await _tap_button(JOY_BUTTON_A)
	_expect(g.input_unlocked and not g.lock_hint and firsts.size() == 1, "browser that has had a click: a pad press unlocks it")
	# Not a browser: a pad press is a gesture, whatever `activated` says.
	g.browser = false
	g.activated = func() -> bool: return false
	_reset_gate()
	firsts.clear()
	await _tap_button(JOY_BUTTON_A)
	_expect(g.input_unlocked and not g.lock_hint and firsts.size() == 1, "not a browser: a pad press unlocks it at once")
	g.first_input.disconnect(count)
	g.browser = was_browser
	g.activated = was_activated
	g.input_unlocked = was_unlocked
	g.lock_hint = false
	_marks.append("gate")


func _reset_gate() -> void:
	_game.input_unlocked = false
	_game.lock_hint = false


# ---- part 4: a boss stage with a pad ----

func _check_stage() -> void:
	var stage: Node = _stage_scene.instantiate()
	root.add_child(stage)
	stage.begin({"stage_id": "B1", "hp": 30, "max_hp": 30, "rank": 0, "flags": {}, "seed": 7})
	stage.set_physics_process(false)
	_tick(stage, ceili(_game.const_float("ST_GO_SEC") / DT) + 2)
	var body = stage.player.body
	_expect(body.on_floor, "the mascot stands on the floor when the stage starts")
	# Jump: A, D-pad up and the stick up. Each lifts the mascot and each lets it land again.
	for how in ["A", "D-pad up", "stick up"]:
		_expect(await _land(stage), "%s: the mascot is on the floor before the jump" % how)
		var y: float = body.pos.y
		_hold(how)
		await process_frame  # Input takes a parsed event at the start of the next frame
		_tick(stage, 4)
		_expect(body.vel.y < -100.0 and body.pos.y < y, "%s: jumps (vel %.0f, %.1f px up)" % [how, body.vel.y, y - body.pos.y])
		_release(how)
		await process_frame
		_tick(stage, 2)
		_expect(await _land(stage), "%s: and comes down" % how)
	# Run: the D-pad and the stick.
	var x: float = body.pos.x
	for how in ["D-pad right", "stick right"]:
		x = body.pos.x
		_hold(how)
		await process_frame
		_tick(stage, 20)
		_release(how)
		await process_frame
		_expect(body.pos.x > x + 8.0, "%s: runs right (%.1f px)" % [how, body.pos.x - x])
		_tick(stage, 30)
	for how in ["D-pad left", "stick left"]:
		x = body.pos.x
		_hold(how)
		await process_frame
		_tick(stage, 20)
		_release(how)
		await process_frame
		_expect(body.pos.x < x - 8.0, "%s: runs left (%.1f px)" % [how, x - body.pos.x])
		_tick(stage, 30)
	stage.queue_free()
	await process_frame
	_marks.append("stage")


## One pad input down. `how` names the button or the stick.
func _hold(how: String) -> void:
	_pad_input(how, true)


func _release(how: String) -> void:
	_pad_input(how, false)


func _pad_input(how: String, down: bool) -> void:
	match how:
		"A", "B", "Start", "D-pad up", "D-pad down", "D-pad left", "D-pad right":
			var index: int = {"A": JOY_BUTTON_A, "B": JOY_BUTTON_B, "Start": JOY_BUTTON_START, "D-pad up": JOY_BUTTON_DPAD_UP, "D-pad down": JOY_BUTTON_DPAD_DOWN, "D-pad left": JOY_BUTTON_DPAD_LEFT, "D-pad right": JOY_BUTTON_DPAD_RIGHT}[how]
			var event := InputEventJoypadButton.new()
			event.device = 0
			event.button_index = index
			event.pressed = down
			Input.parse_input_event(event)
		"stick up", "stick down", "stick left", "stick right":
			var event := InputEventJoypadMotion.new()
			event.device = 0
			event.axis = JOY_AXIS_LEFT_Y if how in ["stick up", "stick down"] else JOY_AXIS_LEFT_X
			event.axis_value = (1.0 if how in ["stick down", "stick right"] else -1.0) if down else 0.0
			Input.parse_input_event(event)


## Ticks until the mascot is on the floor with nothing in the air (a second at most).
func _land(stage: Node) -> bool:
	for i in 60:
		if stage.player.body.on_floor:
			return true
		_tick(stage, 1)
	return stage.player.body.on_floor


func _tick(stage: Node, n: int) -> void:
	for i in n:
		stage._physics_process(DT)


# ---- part 5: the real game ----

func _check_live() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	await _frames(3)
	_ow = _main.get_node("ModeHost").get_child(0)
	_menus = _main.get_node("Menus")
	_trade = _main.get_node("Trade")
	_em.resolved.connect(func(plan: Dictionary, result: Dictionary, rewards: Dictionary) -> void: _resolved.append([plan, result, rewards]))
	_expect(_profile.in_game and not _ow.locked, "a game is running with the overworld free")
	await _frames(30)
	await _check_walk()
	await _check_pause()
	await _check_bag()
	await _check_map_button()
	await _check_flee()
	_marks.append("live")


## The D-pad and the stick walk the mascot (right, left, up, down: out and back): each holds a direction until the tile changes.
func _check_walk() -> void:
	for how in ["D-pad right", "stick left", "D-pad up", "stick down"]:
		var from: Vector2i = _ow.tile
		_hold(how)
		var until := _clock.seconds + 1.5
		while _clock.seconds < until and _ow.tile == from:
			await process_frame
		_release(how)
		await _until(func() -> bool: return not _ow.is_moving(), 1.0)
		_expect(_ow.tile != from, "%s: the mascot walks (%s to %s)" % [how, from, _ow.tile])
	await _frames(5)


## Start pauses and resumes; the pause menu, the settings and the controls list work with the D-pad, A and B.
func _check_pause() -> void:
	var pause: Node = _menus.pause_menu
	var settings: Node = _menus.settings
	await _tap_button(JOY_BUTTON_START)
	_expect(paused and pause.is_open and pause.menu.active, "Start pauses and opens the pause menu")
	await _tap_button(JOY_BUTTON_START)
	_expect(not paused and not pause.is_open, "Start again resumes")
	await _frames(5)
	await _tap_button(JOY_BUTTON_START)
	_expect(paused and pause.is_open, "and pauses again")
	await _tap_button(JOY_BUTTON_DPAD_DOWN)
	await _tap_button(JOY_BUTTON_DPAD_DOWN)
	_expect(String(pause.menu.rows[pause.menu.index].label) == "Karta", "the D-pad moves the cursor to Karta (%s)" % pause.menu.rows[pause.menu.index].label)
	await _tap_button(JOY_BUTTON_A)
	_expect(_menus.map_screen.is_open and not pause.menu.active, "A opens the map over the pause menu")
	await _tap_button(JOY_BUTTON_B)
	_expect(not _menus.map_screen.is_open and pause.menu.active and paused, "B closes the map and the pause menu has the cursor")
	await _tap_button(JOY_BUTTON_DPAD_DOWN)
	_expect(String(pause.menu.rows[pause.menu.index].label) == "Inställningar", "and the D-pad moves on to Inställningar (%s)" % pause.menu.rows[pause.menu.index].label)
	await _tap_button(JOY_BUTTON_A)
	_expect(settings.is_open and settings.list.active, "A opens the settings")
	for i in 8:  # down to the Kontroller row, wherever the list puts it
		if StringName(settings.list.rows[settings.list.index].get("id", &"")) == &"controls":
			break
		await _tap_button(JOY_BUTTON_DPAD_DOWN)
	await _tap_button(JOY_BUTTON_A)
	_expect(settings.controls_list.active and settings._controls_view.visible, "A on Kontroller opens the controls list")
	_expect(not settings._showing_pad and _has_label(settings._controls_view, Loc.text("ui_controls_a")), "with no pad connected it opens on the keyboard's page")
	_expect(settings.controls_list.index == settings.ROW_BACK, "the cursor starts on Tillbaka")
	await _tap_button(JOY_BUTTON_DPAD_UP)
	_expect(settings.controls_list.index == settings.ROW_PAGE, "the D-pad moves it to the switch")
	await _tap_button(JOY_BUTTON_DPAD_RIGHT)
	var lines: Array[String] = _pad.lines(&"xbox")
	_expect(settings._showing_pad and _has_label(settings._controls_view, lines[1]) and _has_label(settings._controls_view, lines[4]), "right shows the controller's page (%s, %s)" % [lines[1], lines[4]])
	_expect(not _has_label(settings._controls_view, Loc.text("ui_controls_a")), "and no longer the keyboard's")
	_expect(String(settings.controls_list.rows[settings.ROW_PAGE].value) == Loc.text("pad_page_pad"), "the switch says Handkontroll")
	for line in lines:
		_expect(_text_width(settings.root, line) <= PromptBox.WIDTH - 16, "'%s' fits the panel (%d px)" % [line, _text_width(settings.root, line)])
	await _tap_button(JOY_BUTTON_A)
	_expect(not settings._showing_pad, "A on the switch goes back to the keyboard's page")
	await _tap_button(JOY_BUTTON_DPAD_LEFT)
	_expect(settings._showing_pad, "and left switches again")
	await _tap_button(JOY_BUTTON_DPAD_DOWN)
	await _tap_button(JOY_BUTTON_A)
	_expect(settings.list.active and not settings._controls_view.visible, "A on Tillbaka leaves the controls list for the settings")
	await _tap_button(JOY_BUTTON_B)
	_expect(not settings.is_open and pause.menu.active, "B closes the settings and the pause menu has the cursor")
	await _tap_button(JOY_BUTTON_B)
	_expect(await _until(func() -> bool: return not paused, 3.0), "B in the pause menu resumes the game")
	await _frames(30)


## B opens the bag (Väskan) on the map and closes it again.
func _check_bag() -> void:
	_expect(not _trade.screen.is_open and not _ow.locked, "the map is free")
	await _tap_button(JOY_BUTTON_B)
	_expect(await _until(func() -> bool: return _trade.screen.is_open and _trade.screen._waiting, 3.0), "B opens the bag")
	await _frames(10)
	await _tap_button(JOY_BUTTON_B)
	_expect(await _until(func() -> bool: return not _trade.screen.is_open, 3.0), "B closes it")
	await _frames(40)


## The select button (View) opens the map screen and closes it again, and B closes it too; the game stands still under it and goes on after.
func _check_map_button() -> void:
	var screen: Node = _menus.map_screen
	var at: Vector2i = _ow.tile
	await _tap_button(JOY_BUTTON_BACK)
	_expect(screen.is_open and paused, "View opens the map and pauses the game")
	await _tap_button(JOY_BUTTON_BACK)
	_expect(await _until(func() -> bool: return not screen.is_open and not paused, 3.0), "View closes it and the game goes on")
	await _tap_button(JOY_BUTTON_BACK)
	await _tap_button(JOY_BUTTON_B)
	_expect(await _until(func() -> bool: return not screen.is_open and not paused, 3.0), "B closes it too")
	_expect(_ow.tile == at and not _trade.screen.is_open, "and nothing moved or opened underneath (%s)" % str(_ow.tile))
	await _frames(20)


## Hold B in a battle for B_FLEE_HOLD_SEC: the fight ends in a flee. A closes the lines of the fight.
func _check_flee() -> void:
	var before := _resolved.size()
	_em.start({"kind": "wild", "zone_id": "FIELD_A", "mode": "battle", "enemy_id": "troll_bait", "level": 1, "seed": 5, "fast": true, "inventory": []})
	var host := _main.get_node("ModeHost")
	_expect(await _until(func() -> bool: return host.get_child_count() == 2, 6.0), "the fight comes up")
	var b: Node = host.get_child(1) if host.get_child_count() == 2 else null
	if b == null:
		return
	_expect(await _read_until(b, 1, 30.0), "A reads the lines up to the menu")
	b.rules.forced["flee"] = true
	_hold("B")
	var start := _clock.seconds
	var fled := await _until(func() -> bool: return b.state != 1, 3.0)
	_release("B")
	var held := _clock.seconds - start
	var need: float = _game.const_float("B_FLEE_HOLD_SEC")
	_expect(fled and held >= need - 0.1 and held <= need + 0.4, "holding B for %.1f s flees (%.2f s)" % [need, held])
	_expect(await _read_until(b, 4, 30.0), "the result screen opens after the flee line")
	await _tap_button(JOY_BUTTON_A)
	_expect(await _until(func() -> bool: return _resolved.size() > before and not _em.running, 6.0), "A closes it and the encounter ends")
	_expect(_resolved.size() > before and _resolved[before][1].outcome == "flee", "as a flee")


## Presses A through the battle's lines until it is in `state` (or `timeout` seconds pass).
func _read_until(b: Node, state: int, timeout: float) -> bool:
	var end := _clock.seconds + timeout
	while _clock.seconds < end:
		if b.state == state:
			return true
		if b._waiting:
			await _tap_button(JOY_BUTTON_A)
		else:
			await process_frame
	return b.state == state


# ---- helpers ----

## One press of a pad button, down for a frame (the polling code sees it) and then up.
func _tap_button(index: JoyButton) -> void:
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = 0
		event.button_index = index
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	await _frames(2)


func _push_stick(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = 0
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
	await process_frame


## A real key press and release, as the browser sends them.
func _tap_key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	await _frames(2)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


## Waits until `cond` holds or `sec` game seconds pass; returns whether it held.
func _until(cond: Callable, sec: float) -> bool:
	var until := _clock.seconds + sec
	while _clock.seconds < until:
		if cond.call():
			return true
		await process_frame
	return cond.call()


func _has_label(node: Node, text: String) -> bool:
	if node is Label and (node as Label).text == text:
		return true
	for child in node.get_children():
		if _has_label(child, text):
			return true
	return false


func _text_width(under: Node, text: String) -> float:
	var probe := Label.new()
	under.add_child(probe)
	probe.text = text
	var width := probe.get_combined_minimum_size().x
	probe.free()
	return width


func _cleanup() -> void:
	for path in [SAVE_PATH, SAVE_PATH + ".bad", SAVE_PATH + ".tmp"]:
		DirAccess.remove_absolute(path)
