# res://scripts/ui/ending_screen.gd
class_name EndingScreen
extends MenuScreen
## The screen of the ending (S14, docs/GDD-tech.md section 21): the reveal of twist A (Stammisen, the Moderator and Swec-gubben
## on the night street, talking in the game's own dialogue box), the title card "Sajten är räddad!", the seven epilogue boxes
## over a skyline that lights up window by window, the credits roll, the statistics with the verdict for the rank, and the
## last screen with the choice to go on exploring or to leave for the title. It shows and waits; `Ending` decides when it
## starts, what is said, what the numbers are and what the choice does.
##
## Input: btn_a shows the rest of a box and then moves on, holds the credits up to `CREDITS_FAST_MULT` times faster and
## leaves the statistics; btn_b skips the credits. A press only counts a moment after a screen came up, so the one that
## closed the stage's clear card does not skip the title card. In the reveal the dialogue box takes the keys itself.

## One above the other screens (30): a game that loads into the ending closes the title under it.
const LAYER_ABOVE := 31
const FLOOR_Y := 118
const BOX_AT := Vector2(8, 130)
const BOX_SIZE := Vector2(304, 48)
const PANEL_AT := Vector2(8, 14)
const PANEL_SIZE := Vector2(304, 136)
const STATS_PITCH := 12
const TITLE_MIN_SEC := 1.2
const TITLE_MAX_SEC := 3.5
## The credits' last line comes to rest this far from the top of the screen.
const CREDITS_REST_Y := 110
const CREDITS_GAP := 12
const CAST_KEYS: Array[String] = [
	"ending_cast_player", "ending_cast_stammisen", "ending_cast_gate", "ending_cast_clerks", "ending_cast_members",
	"ending_cast_trolls", "ending_cast_bots", "ending_cast_camps", "ending_cast_bosses",
]
const MASCOT_FPS := 2.0
## What the sky does over the seven epilogue boxes: the share of windows that are lit and the colour behind the skyline.
const LIT: Array[float] = [0.1, 0.2, 0.35, 0.5, 0.7, 0.9, 1.0]
const SKY: Array[Color] = [Palette.INK, Palette.INK, Palette.INK, Palette.DUSK, Palette.DUSK, Palette.NAVY, Palette.NAVY]
## The reveal: the overworld sprites at three times their size, their feet a row above the street's edge (so the speaker tab
## of the box, which reaches up to y 117, never covers one), the left edge of each when it stands, and the Moderator's walk in.
const BOX_SCENE: PackedScene = preload("res://scenes/ui/dialogue_box.tscn")
const CAST_SCALE := 3
const CAST_FEET_Y := 117
const CAST_X: Dictionary[StringName, int] = {&"moderator": 16, &"player": 96, &"stammisen": 184}
const WALK_SEC := 1.0
const WALK_FPS := 4.0

## The last choice was made: `&"roam"` or `&"title"`.
signal chose(choice: StringName)
## Another part came on screen (`phase`), and an epilogue box began (`index` 0 to 5): the web smoke test follows the log.
signal phase_changed(phase: StringName)
signal box_shown(index: int)

## Which part is on screen: &"reveal", &"title", &"epilogue", &"credits", &"stats" or &"end".
var phase: StringName = &"": set = _set_phase
## The finished text of the epilogue box on screen and what of it has been typed so far, for the checks.
var box_text := ""
var menu: MenuList
var stats_lines: Array[String] = []
## The credits' scroll position, in pixels, and the distance to the resting place.
var scroll := 0.0
var scroll_end := 0.0

var _sky: Skyline
var _mascot: TextureRect
var _atlas: AtlasTexture
var _frame := 32  ## the side of a frame of the mascot's strip (64, or 32 for the old art)
var _card: Control
var _box_panel: Panel
var _box_label: Label
var _arrow: Control
var _credits: Control
var _credits_height := 0.0
var _stats: Control
var _end: Control
var _end_label: Label
var _time := 0.0
var _chars := 0.0
var _typing := false
var _pressed := false
var _press_ok_at := 0.0
var _armed_frame := -1
var _cast: Control
var _actors: Dictionary[StringName, TextureRect] = {}
var _talk: DialogueBox
var _walk_left := 0.0


## The backdrop: a skyline of dusk buildings whose windows light up as the story is told.
class Skyline extends Control:
	var lit := 0.0
	var sky := Palette.INK
	var _buildings: Array[Rect2] = []
	var _windows: Array[Array] = []  ## [Rect2, threshold 0..1, bright]
	var _stars: Array[Vector2] = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rng := RandomNumberGenerator.new()
		rng.seed = 27
		var x := 0
		while x < Game.VIEW_SIZE.x:
			var width := rng.randi_range(16, 30)
			var height := rng.randi_range(18, 62)
			_buildings.append(Rect2(x, FLOOR_Y - height, width - 2, height))
			for wy in range(FLOOR_Y - height + 4, FLOOR_Y - 4, 7):
				for wx in range(x + 3, x + width - 6, 6):
					_windows.append([Rect2(wx, wy, 2, 3), rng.randf(), rng.randf() < 0.7])
			x += width
		for i in 28:
			_stars.append(Vector2(rng.randi_range(2, Game.VIEW_SIZE.x - 2), rng.randi_range(2, 60)))

	func set_state(new_lit: float, new_sky: Color) -> void:
		lit = new_lit
		sky = new_sky
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(0, 0, Game.VIEW_SIZE.x, FLOOR_Y), sky)
		if sky == Palette.INK or sky == Palette.DUSK:
			for star in _stars:
				draw_rect(Rect2(star, Vector2.ONE), Palette.STEEL if sky == Palette.DUSK else Palette.MIST)
		for building in _buildings:
			draw_rect(building, Palette.DUSK if sky != Palette.DUSK else Palette.INK)
		for window: Array in _windows:
			var on: bool = float(window[1]) < lit
			var color := Palette.INK if sky != Palette.DUSK else Palette.DUSK
			if on:
				color = Palette.GOLD if window[2] else Palette.MIST
			draw_rect(window[0], color)
		draw_rect(Rect2(0, FLOOR_Y, Game.VIEW_SIZE.x, Game.VIEW_SIZE.y - FLOOR_Y), Palette.DUSK)
		draw_rect(Rect2(0, FLOOR_Y, Game.VIEW_SIZE.x, 1), Palette.STEEL)


func _init() -> void:
	super()  # a subclass `_init` does not run the base one by itself: the base hides the screen and keeps it running while paused
	layer = LAYER_ABOVE  # over the title screen, whichever of the two `Main` added first


func _build() -> void:
	make_ink(root)
	_sky = Skyline.new()
	_sky.size = Vector2(Game.VIEW_SIZE)
	root.add_child(_sky)
	_atlas = AtlasTexture.new()
	_atlas.atlas = BattleArt.player("idle")
	_frame = BattleArt.frame_size(_atlas.atlas)  # 64, or 32 for the old art, which is shown at 2x as before
	var frame := _frame
	_atlas.region = Rect2(0, 0, frame, frame)
	_mascot = TextureRect.new()
	_mascot.texture = _atlas
	_mascot.size = Vector2(frame, frame)
	_mascot.scale = Vector2(2, 2) * (32.0 / frame)
	_mascot.position = Vector2(roundf((Game.VIEW_SIZE.x - 64) / 2.0), FLOOR_Y - 62)
	_mascot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_mascot)
	_build_cast()
	_build_card()
	_build_box()
	_build_credits()
	_stats = Control.new()
	_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_stats)
	_build_end()


## The reveal's three people and its dialogue box: the box is the game's own (`Dialogue` draws its box on layer 11, under this
## screen), with its blips and cursor sounds sent on through `Dialogue`'s signals to the audio director.
func _build_cast() -> void:
	_cast = Control.new()
	_cast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_cast)
	_actors[&"moderator"] = _actor(Art.moderator("walk_r"))
	_actors[&"player"] = _actor(Art.player("idle_r"))
	_actors[&"stammisen"] = _actor(Art.npc("stammisen"))
	_talk = BOX_SCENE.instantiate() as DialogueBox
	root.add_child(_talk)
	_talk.cps = Game.const_float("DIALOGUE_CPS")
	_talk.blip_every = maxi(1, Game.const_int("DIALOGUE_BLIP_EVERY"))
	_talk.blip.connect(Dialogue.blip.emit)
	_talk.sfx.connect(Dialogue.sfx.emit)


## One sprite of the reveal: the first 16 px frame of its strip, scaled up, standing on the street.
func _actor(texture: Texture2D) -> TextureRect:
	var atlas := AtlasTexture.new()
	atlas.atlas = texture
	atlas.region = Rect2(0, 0, Art.TILE, texture.get_height())
	var actor := TextureRect.new()
	actor.texture = atlas
	actor.size = atlas.region.size
	actor.scale = Vector2.ONE * CAST_SCALE
	actor.position = Vector2(0, CAST_FEET_Y - texture.get_height() * CAST_SCALE)
	actor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cast.add_child(actor)
	return actor


func _build_card() -> void:
	_card = Control.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_card)
	var text := Loc.text("ending_title")
	for shadow in [true, false]:
		var at := Vector2(2, 74) if shadow else Vector2(0, 72)
		var label := make_label(_card, text, at, Palette.MAROON if shadow else Palette.GOLD)
		label.size = Vector2(Game.VIEW_SIZE.x / 2.0, LINE)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.scale = Vector2(2, 2)


func _build_box() -> void:
	_box_panel = make_panel(root, BOX_AT, BOX_SIZE)
	_box_label = make_label(root, "", BOX_AT + Vector2(8, 8))
	_box_label.size = Vector2(BOX_SIZE.x - 16, BOX_SIZE.y - 16)
	_arrow = Control.new()
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow.position = BOX_AT + Vector2(BOX_SIZE.x - 16, BOX_SIZE.y - 13)
	root.add_child(_arrow)
	for row in 3:  # a small triangle pointing down
		var bar := ColorRect.new()
		bar.color = Palette.GOLD
		bar.position = Vector2(row, row)
		bar.size = Vector2(5 - row * 2, 1)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_arrow.add_child(bar)


## The credits are built once: the title, the nine cast entries (name over role), the thanks and the closing joke, centred,
## from y = 0 down. `scroll` moves the whole block up from below the screen.
func _build_credits() -> void:
	_credits = Control.new()
	_credits.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_credits)
	var y := 0
	for shadow in [true, false]:
		var label := _credit_line(Loc.text("ending_credits_title"), Vector2(0, y + (2 if shadow else 0)), Palette.MAROON if shadow else Palette.GOLD)
		label.size = Vector2(Game.VIEW_SIZE.x / 2.0, LINE)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.scale = Vector2(2, 2)
	y += 28
	for key in CAST_KEYS:
		var parts := Loc.text(key).split("\n")
		for i in parts.size():
			_credit_line(parts[i], Vector2(0, y + i * LINE), Palette.GOLD if i == 0 else Palette.MIST)
		y += parts.size() * LINE + CREDITS_GAP
	y += 8
	for line in Loc.text("ending_thanks").split("\n"):
		_credit_line(line, Vector2(0, y), Palette.PAPER)
		y += LINE
	y += CREDITS_GAP
	_credit_line(Loc.text("ending_vote"), Vector2(0, y), Palette.GOLD)
	y += LINE
	_credits_height = y
	scroll_end = Game.VIEW_SIZE.y - CREDITS_REST_Y + _credits_height


func _credit_line(text: String, at: Vector2, color: Color) -> Label:
	var label := make_label(_credits, text, at, color)
	label.size = Vector2(Game.VIEW_SIZE.x, LINE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _build_end() -> void:
	_end = Control.new()
	_end.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_end)
	_end_label = make_label(_end, Loc.text("ending_the_end"), Vector2(0, 62), Palette.GOLD)
	_end_label.size = Vector2(Game.VIEW_SIZE.x, LINE)
	_end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu = MenuList.new()
	menu.position = Vector2(80, 92)
	menu.wrap = true
	menu.activated.connect(func(i: int) -> void: chose.emit(StringName(menu.rows[i].get("id", &""))))
	_end.add_child(menu)


func _opened() -> void:
	add_to_group(Menus.NO_PAUSE_GROUP)
	_armed_frame = Engine.get_process_frames()
	_time = 0.0
	phase = &""
	_hide_all()


func _closed() -> void:
	remove_from_group(Menus.NO_PAUSE_GROUP)
	menu.active = false
	_pressed = true  # frees a wait that nobody will answer


func _hide_all() -> void:
	for part: CanvasItem in [_sky, _mascot, _cast, _card, _box_panel, _box_label, _arrow, _credits, _stats, _end]:
		part.visible = false
	_talk.close()
	_typing = false
	menu.active = false


# ---- the parts, each awaitable ----

## The reveal of twist A begins: the night street with Swec-gubben alone on it; `enter` brings in the others.
func show_reveal() -> void:
	_hide_all()
	phase = &"reveal"
	_sky.visible = true
	_sky.set_state(0.0, Palette.INK)
	_cast.visible = true
	for who in _actors:
		_actors[who].visible = who == &"player"
		_actors[who].position.x = CAST_X[who]
	_walk_left = 0.0


## `who` (&"stammisen" or &"moderator") steps onto the street: Stammisen is there at once, the Moderator walks in from the left.
func enter(who: StringName) -> void:
	_actors[who].visible = true
	if who == &"moderator":
		_walk_left = WALK_SEC
		_actors[who].position.x = -Art.TILE * CAST_SCALE


## Who stands on the street now, in the order of `CAST_X`.
func cast_shown() -> Array[StringName]:
	var shown: Array[StringName] = []
	for who in CAST_X:
		if _cast.visible and _actors[who].visible:
			shown.append(who)
	return shown


## One box of the reveal, typed in the dialogue box with `speaker` on its tab ("" for the narrator). Returns when it is read.
func say(text: String, speaker := "") -> void:
	box_text = text
	_talk.show_line(text, speaker, false)
	await _talk.advanced


## A question in the same box, with its answers beside it; nothing cancels it. Returns the index of the answer.
func ask(prompt: String, speaker: String, options: Array[String]) -> int:
	box_text = prompt
	_talk.show_line(prompt, speaker, false, options)
	var index: int = await _talk.chosen
	return index


## "Sajten är räddad!" on the ink, for a few seconds (a press after the first moment shortens it).
func show_title_card() -> void:
	_hide_all()
	phase = &"title"
	_card.visible = true
	await _wait_press(TITLE_MIN_SEC, TITLE_MAX_SEC)


## One epilogue box, number `index`: the skyline has lit up `index` steps, the text types and waits for btn_a.
func show_epilogue(index: int, text: String) -> void:
	if phase != &"epilogue":
		_hide_all()
		phase = &"epilogue"
		_sky.visible = true
		_mascot.visible = true
		_box_panel.visible = true
		_box_label.visible = true
	var step := clampi(index, 0, LIT.size() - 1)
	_sky.set_state(LIT[step], SKY[step])
	box_shown.emit(index)
	box_text = text
	_box_label.text = text
	_box_label.visible_characters = 0
	_chars = 0.0
	_typing = true
	_arrow.visible = false
	while _typing:
		await get_tree().process_frame
	await _wait_press()


## The credits roll up from below the screen until the last line rests; btn_a speeds them up and btn_b skips to the end.
func show_credits() -> void:
	_hide_all()
	phase = &"credits"
	_sky.visible = false
	_credits.visible = true
	scroll = 0.0
	_pressed = false
	_skip_credits = false
	_apply_scroll()
	while scroll < scroll_end:
		await get_tree().process_frame
		if not is_open:
			return
		var speed := Game.const_float("CREDITS_SPEED")
		if Input.is_action_pressed(&"btn_a"):
			speed *= Game.const_float("CREDITS_FAST_MULT")
		scroll = minf(scroll + speed * get_process_delta_time(), scroll_end)
		if _pressed and _skip_credits:
			scroll = scroll_end
		_apply_scroll()
	_skip_credits = false
	await get_tree().create_timer(Game.const_float("CREDITS_END_HOLD_SEC"), true).timeout


## The statistics and the verdict. `numbers` holds the finished strings: time, rank, likes, points, collect, cheat (empty when
## the Konami cheat was not used) and verdict.
func show_stats(numbers: Dictionary) -> void:
	_hide_all()
	phase = &"stats"
	_stats.visible = true
	for child in _stats.get_children():
		child.queue_free()
	make_panel(_stats, PANEL_AT, PANEL_SIZE)
	var title := make_label(_stats, Loc.text("ending_stats_title"), PANEL_AT + Vector2(FRAME, FRAME), Palette.GOLD)
	title.size.x = PANEL_SIZE.x - FRAME * 2
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats_lines.clear()
	var y := PANEL_AT.y + FRAME + 18
	for key in ["time", "rank", "likes", "points", "collect", "cheat"]:
		var line := String(numbers.get(key, ""))
		if line.is_empty():
			continue
		stats_lines.append(line)
		make_label(_stats, line, Vector2(PANEL_AT.x + FRAME + 8, y))
		y += STATS_PITCH
	var verdict := make_label(_stats, String(numbers.get("verdict", "")), Vector2(PANEL_AT.x + FRAME, PANEL_AT.y + PANEL_SIZE.y - FRAME - LINE), Palette.GOLD)
	verdict.size.x = PANEL_SIZE.x - FRAME * 2
	verdict.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_arrow.position = PANEL_AT + PANEL_SIZE - Vector2(16, 13)
	await _wait_press(0.6)


## "Slut. Tack för att du spelade." and the two answers. Returns `&"roam"` or `&"title"`.
func choose_end() -> StringName:
	_hide_all()
	phase = &"end"
	_end.visible = true
	var rows: Array[Dictionary] = [
		{"label": Loc.text("ending_roam"), "id": &"roam"},
		{"label": Loc.text("ui_pause_to_title"), "id": &"title"},
	]
	menu.set_rows(rows, 160)
	menu.active = true
	var choice: StringName = await chose
	menu.active = false
	return choice


# ---- waiting and input ----

var _skip_credits := false


## Waits for a press of btn_a that counts, no sooner than `min_sec` after the call and, with `max_sec`, at most that long.
func _wait_press(min_sec := 0.0, max_sec := 0.0) -> void:
	_pressed = false
	_press_ok_at = _time + min_sec
	var until := _time + max_sec
	_arrow.visible = phase != &"title" and phase != &"credits"
	while not _pressed and is_open and (max_sec <= 0.0 or _time < until):
		await get_tree().process_frame
	_arrow.visible = false


func _process(delta: float) -> void:
	if not is_open:
		return
	_time += delta
	_atlas.region = Rect2(int(_time * MASCOT_FPS) % 2 * _frame, 0, _frame, _frame)
	if _cast.visible:
		_animate_cast(delta)
	if _typing:
		_chars += Game.const_float("DIALOGUE_CPS") * delta
		var count := mini(floori(_chars), _box_label.text.length())
		_box_label.visible_characters = count
		if count >= _box_label.text.length():
			_typing = false
	if _arrow.visible:
		_arrow.modulate.a = 1.0 if fmod(_time, 0.8) < 0.5 else 0.0


## Stammisen's idle loop, and the Moderator's two-frame walk until he stands at his place.
func _animate_cast(delta: float) -> void:
	_set_frame(&"stammisen", int(_time * MASCOT_FPS) % 2)
	var mod := _actors[&"moderator"]
	if _walk_left > 0.0:
		_walk_left = maxf(_walk_left - delta, 0.0)
		var from := -Art.TILE * CAST_SCALE
		mod.position.x = roundf(lerpf(CAST_X[&"moderator"], from, _walk_left / WALK_SEC))
	_set_frame(&"moderator", int(_time * WALK_FPS) % 2 if _walk_left > 0.0 else 0)


func _set_frame(who: StringName, frame: int) -> void:
	var atlas := _actors[who].texture as AtlasTexture
	var frames := atlas.atlas.get_width() / Art.TILE
	atlas.region.position.x = (frame % frames) * Art.TILE


func _input(event: InputEvent) -> void:
	if not is_open or Engine.get_process_frames() <= _armed_frame or phase == &"reveal":
		return
	if event.is_action_pressed(&"btn_b", false) and phase == &"credits":
		_skip_credits = true
		_pressed = true
		get_viewport().set_input_as_handled()
		return
	if not event.is_action_pressed(&"btn_a", false) or phase == &"end":
		return
	get_viewport().set_input_as_handled()
	if _typing:
		_chars = float(_box_label.text.length())  # the rest of the box at once
	elif _time >= _press_ok_at:
		_pressed = true


func _set_phase(value: StringName) -> void:
	phase = value
	if value != &"":
		phase_changed.emit(value)


func _apply_scroll() -> void:
	_credits.position = Vector2(0, Game.VIEW_SIZE.y - roundf(scroll))
