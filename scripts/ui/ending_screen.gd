# res://scripts/ui/ending_screen.gd
class_name EndingScreen
extends MenuScreen
## The screen of the ending (S14, docs/GDD-tech.md section 21): the reveal of twist A (the beaten Stortrollet on his throne pulls
## off his troll face and Stammisen is under it; he, the Moderator and Swec-gubben talk on the night street in the game's own
## dialogue box), the title card "Sajten är räddad!", the seven epilogue boxes
## over a skyline that lights up window by window, the credits roll that breaks up into a glitch, the hacked notice and
## "Fortsättning följer..." (the cliffhanger), the statistics with the verdict for the rank, and the last screen with the
## choice to go on exploring or to leave for the title. The finale of 1.4.0's hack act reuses the street (`show_restore`: the Moderator,
## Swec-gubben and Grindvakten, no throne), the title card with its own words, the epilogue boxes and the credits whole. It shows and
## waits; `Ending` decides when it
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
## Grindvakten's role in the finale's credits (1.4.0), in place of the second line of `ending_cast_gate`.
const FINALE_GATE_ROLE := "hack_credits_gate"
const CAST_KEYS: Array[String] = [
	"ending_cast_player", "ending_cast_stammisen", "ending_cast_gate", "ending_cast_over", "ending_cast_clerks",
	"ending_cast_members", "ending_cast_trolls", "ending_cast_bots", "ending_cast_camps", "ending_cast_bosses",
]
const MASCOT_FPS := 2.0
## What the sky does over the seven epilogue boxes: the share of windows that are lit and the colour behind the skyline.
const LIT: Array[float] = [0.1, 0.2, 0.35, 0.5, 0.7, 0.9, 1.0]
const SKY: Array[Color] = [Palette.INK, Palette.INK, Palette.INK, Palette.DUSK, Palette.DUSK, Palette.NAVY, Palette.NAVY]
## The reveal: Swec-gubben and the Moderator are their overworld sprites at three times their size, their feet a row above the
## street's edge (so the speaker tab of the box, which reaches up to y 117, never covers one), the left edge of each when it
## stands, and the Moderator's walk in.
const BOX_SCENE: PackedScene = preload("res://scenes/ui/dialogue_box.tscn")
const CAST_SCALE := 3
const CAST_FEET_Y := 117
const CAST_X: Dictionary[StringName, int] = {&"moderator": 16, &"player": 96, &"grindvakten": 224}
const WALK_SEC := 1.0
const WALK_FPS := 4.0
## Stortrollet on his throne, at twice the size of his battle sprite, low on the street so his face and his lap stay above the box (it covers his
## legs while a line shows). His strip's frame 0 is the beaten troll; `unmask` holds frames 1 to 3 (a hand to the jaw, the troll
## face coming up, held up beside his own face) for the times in `UNMASK_SEC` and ends on frame 4, Stammisen with the troll face
## in his lap, which stays. A beat is a pause with no text.
const TROLL_PATH := "res://assets/foes/spr_enemy_boss_troll_reveal_unmask.png"
const TROLL_FRAME := 80
const TROLL_SCALE := 2
const TROLL_AT := Vector2(150, 8)
const UNMASK_SEC: Array[float] = [0.7, 0.6, 1.0]
const FACE_OFF_FRAME := 3
const BEAT_SEC := 1.0
## The cliffhanger: bars of palette colours, a new set every `GLITCH_STEP_SEC` (eight a second: a flicker, never a strobe). They
## come now and then at `GLITCH_SUBTLE` once Grindvakten's credit line has risen to `GLITCH_FROM_Y`, grow to 1 over
## `GLITCH_RAMP_SEC` after the last line rests, and stay at `GLITCH_NOTICE` over the hacked notice. From half the full level the
## credits tear sideways in whole pixels, unless the player turned Skärmskakning off.
const GLITCH_STEP_SEC := 0.125
const GLITCH_SUBTLE := 0.15
const GLITCH_NOTICE := 0.3
const GLITCH_RAMP_SEC := 1.5
const GLITCH_FROM_Y := 100
const GLITCH_BARS := 16
const GLITCH_COLORS: Array[Color] = [Palette.RED, Palette.LIME, Palette.SKY, Palette.MIST, Palette.VIOLET, Palette.STEEL]
const HACK_MARGIN := 12.0
const NOTICE_MIN_SEC := 1.0
const CLIFF_MIN_SEC := 1.5

## The last choice was made: `&"roam"` or `&"title"`.
signal chose(choice: StringName)
## Another part came on screen (`phase`), and an epilogue box began (`index` 0 to 5): the web smoke test follows the log.
signal phase_changed(phase: StringName)
signal box_shown(index: int)

## Which part is on screen: &"reveal", &"title", &"epilogue", &"credits", &"hack", &"cliff", &"stats" or &"end".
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
var _troll: TextureRect
## The frame of Stortrollet's strip on screen (0 the beaten troll, 4 Stammisen with the troll face in his lap).
var troll_frame := 0
var _talk: DialogueBox
var _walk_left := 0.0
var _gate_y := 0.0  ## Grindvakten's credit line, from the top of the credits
var _gate_role: Label  ## the second line of Grindvakten's credit: his Crysis question, or his plain rights in the credits whole (the finale)
var _hack: Control
var _cliff: Control
var _glitch: Glitch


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


## Bars of palette colours over the whole screen, a new set for each step of `GLITCH_STEP_SEC`. The set is seeded by the step
## (no RNG of the game's, the dice untouched) and drawn with at most `GLITCH_BARS` and a few blocks, so the web build pays a
## handful of rects eight times a second. Below a third of the full level a step shows bars only now and then.
class Glitch extends Control:
	var level := 0.0
	var step := 0
	var _rng := RandomNumberGenerator.new()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(Game.VIEW_SIZE)

	func set_time(seconds: float) -> void:
		var now := floori(seconds / GLITCH_STEP_SEC)
		if now != step:
			step = now
			queue_redraw()

	func set_level(value: float) -> void:
		if value != level:
			level = value
			queue_redraw()

	## Whether this step shows any bars: every step from a third of the full level up, some steps below it.
	func showing() -> bool:
		_rng.seed = step * 7919 + 17
		return level > 0.0 and _rng.randf() < level * 3.0

	func _draw() -> void:
		if not showing():
			return
		var bars := maxi(1, roundi(level * GLITCH_BARS))
		for i in bars:
			var height := _rng.randi_range(1, 1 + roundi(level * 5.0))
			var width := _rng.randi_range(12, 24 + roundi(level * 220.0))
			var at := Vector2(_rng.randi_range(-16, Game.VIEW_SIZE.x - 8), _rng.randi_range(0, Game.VIEW_SIZE.y - height))
			draw_rect(Rect2(at, Vector2(width, height)), GLITCH_COLORS[_rng.randi_range(0, GLITCH_COLORS.size() - 1)])
		if level > 0.6:  # square blocks, like a texture that did not load
			for i in roundi(level * 6.0):
				var side := _rng.randi_range(4, 12)
				var at := Vector2(_rng.randi_range(0, Game.VIEW_SIZE.x - side), _rng.randi_range(0, Game.VIEW_SIZE.y - side))
				draw_rect(Rect2(at, Vector2(side, side)), GLITCH_COLORS[_rng.randi_range(0, GLITCH_COLORS.size() - 1)])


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
	_build_hack()
	_cliff = Control.new()
	_cliff.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_cliff)
	var cliff := make_label(_cliff, Loc.text("ending_to_be_continued"), Vector2(0, 86), Palette.GOLD)
	cliff.size = Vector2(Game.VIEW_SIZE.x, LINE)
	cliff.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.move_child(_arrow, -1)  # the waiting arrow over the panels of the statistics and the notice
	_glitch = Glitch.new()
	root.add_child(_glitch)  # over everything


## The reveal's people, Stortrollet on his throne and its dialogue box: the box is the game's own (`Dialogue` draws its box on layer 11, under this
## screen), with its blips and cursor sounds sent on through `Dialogue`'s signals to the audio director.
func _build_cast() -> void:
	_cast = Control.new()
	_cast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_cast)
	_actors[&"moderator"] = _actor(Art.moderator("walk_r"))
	_actors[&"player"] = _actor(Art.player("idle_r"))
	_actors[&"grindvakten"] = _actor(Art.npc("grindvakten"))  # the finale's (1.4.0): he stands where the throne was
	var atlas := AtlasTexture.new()
	atlas.atlas = load(TROLL_PATH) as Texture2D
	atlas.region = Rect2(0, 0, TROLL_FRAME, TROLL_FRAME)
	_troll = TextureRect.new()
	_troll.texture = atlas
	_troll.size = atlas.region.size
	_troll.scale = Vector2.ONE * TROLL_SCALE
	_troll.position = TROLL_AT
	_troll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cast.add_child(_troll)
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


## The credits are built once: the title, the ten cast entries (name over role), the thanks and the closing joke, centred,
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
		if key == "ending_cast_gate":
			_gate_y = y
		var parts := Loc.text(key).split("\n")
		for i in parts.size():
			var line := _credit_line(parts[i], Vector2(0, y + i * LINE), Palette.GOLD if i == 0 else Palette.MIST)
			if key == "ending_cast_gate" and i == 1:
				_gate_role = line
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


## The hacked notice: the ban notice's panel and layout (`scripts/modes/ban.gd`) with a red heading, the fake moderators' words, their
## signature and the CAPTCHA every door of the hacked site will ask.
func _build_hack() -> void:
	_hack = Control.new()
	_hack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hack)
	var panel := make_panel(_hack, PANEL_AT, PANEL_SIZE)
	var heading := ColorRect.new()
	heading.color = Palette.RED
	heading.position = Vector2(FRAME, FRAME)
	heading.size = Vector2(PANEL_SIZE.x - FRAME * 2, 14)
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(heading)
	var title := make_label(heading, Loc.text("ending_hack_title"), Vector2(0, 2), Palette.PAPER)
	title.size.x = heading.size.x
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	make_label(panel, Loc.text("ending_hack_body"), Vector2(HACK_MARGIN, 30), Palette.PAPER)
	make_label(panel, Loc.text("ending_hack_thanks"), Vector2(HACK_MARGIN, 56), Palette.MIST)
	make_label(panel, Loc.text("ending_hack_sign"), Vector2(HACK_MARGIN, 82), Palette.GOLD)
	var captcha := ColorRect.new()
	captcha.color = Palette.DUSK
	captcha.position = Vector2(HACK_MARGIN, 96)
	captcha.size = Vector2(PANEL_SIZE.x - HACK_MARGIN * 2, 28)
	captcha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(captcha)
	make_label(captcha, Loc.text("ending_hack_captcha"), Vector2(6, 5), Palette.PAPER)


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
	for part: CanvasItem in [_sky, _mascot, _cast, _card, _box_panel, _box_label, _arrow, _credits, _stats, _end, _hack, _cliff]:
		part.visible = false
	_talk.close()
	_glitch.set_level(0.0)
	_typing = false
	menu.active = false


# ---- the parts, each awaitable ----

## The reveal of twist A begins: the night street with Swec-gubben and the beaten Stortrollet on his throne; `enter` brings in
## the Moderator.
func show_reveal() -> void:
	_hide_all()
	phase = &"reveal"
	_sky.visible = true
	_sky.set_state(0.0, Palette.INK)
	_cast.visible = true
	_troll.visible = true
	for who in _actors:
		_actors[who].visible = who == &"player"
		_actors[who].position.x = CAST_X[who]
	_set_troll(0)
	_walk_left = 0.0


## The finale of the hack act (1.4.0) begins: the same night street, Swec-gubben and Grindvakten, no throne; `enter` brings in the
## Moderator, and the windows light up a little as the site comes back.
func show_restore() -> void:
	_hide_all()
	phase = &"restore"
	_sky.visible = true
	_sky.set_state(LIT[1], SKY[1])
	_cast.visible = true
	_troll.visible = false
	for who in _actors:
		_actors[who].visible = who != &"moderator"
		_actors[who].position.x = CAST_X[who]
	_walk_left = 0.0


## `who` (&"moderator") walks onto the street from the left.
func enter(who: StringName) -> void:
	_actors[who].visible = true
	if who == &"moderator":
		_walk_left = WALK_SEC
		_actors[who].position.x = -Art.TILE * CAST_SCALE


## Who is on the street now, from the left: the Moderator, Swec-gubben, Grindvakten (the finale's), and on the throne &"troll" until his
## face is off, then &"stammisen".
func cast_shown() -> Array[StringName]:
	var shown: Array[StringName] = []
	if not _cast.visible:
		return shown
	for who in CAST_X:
		if _actors[who].visible:
			shown.append(who)
	if _troll.visible:
		shown.append(&"stammisen" if troll_frame >= FACE_OFF_FRAME else &"troll")
	return shown


## A pause with no text: the box closes and the street holds still for `seconds`.
func beat(seconds := BEAT_SEC) -> void:
	_talk.close()
	await get_tree().create_timer(seconds, true).timeout


## Stortrollet lifts a hand to his jaw, pulls the troll face off and lays it in his lap: Stammisen's own face is under it. No
## text, nothing to press.
func unmask() -> void:
	_talk.close()
	for i in UNMASK_SEC.size():
		_set_troll(i + 1)
		await get_tree().create_timer(UNMASK_SEC[i], true).timeout
	_set_troll(UNMASK_SEC.size() + 1)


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


## "Sajten är räddad!" on the ink, for a few seconds (a press after the first moment shortens it); the finale's card says its own `key`.
func show_title_card(key := "ending_title") -> void:
	_hide_all()
	phase = &"title"
	for label: Label in _card.get_children():
		label.text = Loc.text(key)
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


## The credits roll up from below the screen until the last line rests; btn_a speeds them up and btn_b skips to the end. With
## `broken` they glitch from Grindvakten's line on and fall apart while the last line rests (the cliffhanger).
## The credits whole (`broken` false) are the finale's (1.4.0): there Grindvakten's role is his plain rights (`FINALE_GATE_ROLE`), not
## the Crysis question the glitch of the broken ones starts on.
func show_credits(broken := false) -> void:
	_hide_all()
	phase = &"credits"
	if _gate_role != null:
		_gate_role.text = Loc.text("ending_cast_gate").split("\n")[1] if broken else Loc.text(FINALE_GATE_ROLE)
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
		if broken:
			_glitch.set_level(GLITCH_SUBTLE if Game.VIEW_SIZE.y - scroll + _gate_y <= GLITCH_FROM_Y else 0.0)
		_apply_scroll()
	_skip_credits = false
	if not broken:
		await get_tree().create_timer(Game.const_float("CREDITS_END_HOLD_SEC"), true).timeout
		return
	var from := _glitch.level
	var held := 0.0
	while held < maxf(Game.const_float("CREDITS_END_HOLD_SEC"), GLITCH_RAMP_SEC) and is_open:
		await get_tree().process_frame
		held += get_process_delta_time()
		_glitch.set_level(1.0 if held >= GLITCH_RAMP_SEC else lerpf(from, 1.0, held / GLITCH_RAMP_SEC))
		_apply_scroll()


## The notice that cuts in after the broken credits: Sajten is taken over, signed M0deratorerna, with the CAPTCHA. The glitch
## goes on over it, lower. Waits for btn_a.
func show_hacked() -> void:
	_hide_all()
	phase = &"hack"
	_hack.visible = true
	_glitch.set_level(GLITCH_NOTICE)
	_arrow.position = PANEL_AT + PANEL_SIZE - Vector2(16, 13)
	await _wait_press(NOTICE_MIN_SEC)
	_glitch.set_level(0.0)


## "Fortsättning följer..." alone on the ink: the act after the credits is 1.4.0's. Waits for btn_a.
func show_to_be_continued() -> void:
	_hide_all()
	phase = &"cliff"
	_cliff.visible = true
	_arrow.position = Vector2(Game.VIEW_SIZE) - Vector2(24, 20)
	await _wait_press(CLIFF_MIN_SEC)


## How broken the screen is now, 0 to 1.
func glitch_level() -> float:
	return _glitch.level


## The statistics and the verdict. `numbers` holds the finished strings: time, rank, likes, points, collect, fakes (the hack act's,
## 1.4.0), cheat (empty when the Konami cheat was not used) and verdict.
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
	for key in ["time", "rank", "likes", "points", "collect", "fakes", "cheat"]:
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
	if _glitch.level > 0.0:
		_glitch.set_time(_time)
		if phase == &"credits":
			_apply_scroll()
	if _typing:
		_chars += Game.const_float("DIALOGUE_CPS") * delta
		var count := mini(floori(_chars), _box_label.text.length())
		_box_label.visible_characters = count
		if count >= _box_label.text.length():
			_typing = false
	if _arrow.visible:
		_arrow.modulate.a = 1.0 if fmod(_time, 0.8) < 0.5 else 0.0


## The Moderator's two-frame walk until he stands at his place.
func _animate_cast(delta: float) -> void:
	var mod := _actors[&"moderator"]
	if _walk_left > 0.0:
		_walk_left = maxf(_walk_left - delta, 0.0)
		var from := -Art.TILE * CAST_SCALE
		mod.position.x = roundf(lerpf(CAST_X[&"moderator"], from, _walk_left / WALK_SEC))
	_set_frame(&"moderator", int(_time * WALK_FPS) % 2 if _walk_left > 0.0 else 0)


func _set_troll(frame: int) -> void:
	troll_frame = frame
	(_troll.texture as AtlasTexture).region.position.x = frame * TROLL_FRAME


func _set_frame(who: StringName, frame: int) -> void:
	var atlas := _actors[who].texture as AtlasTexture
	var frames := atlas.atlas.get_width() / Art.TILE
	atlas.region.position.x = (frame % frames) * Art.TILE


func _input(event: InputEvent) -> void:
	if not is_open or Engine.get_process_frames() <= _armed_frame or phase == &"reveal" or phase == &"restore":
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
	_credits.position = Vector2(_tear(), Game.VIEW_SIZE.y - roundf(scroll))


## The sideways tear of the credits while the glitch is strong: whole pixels, picked by the glitch's step (no RNG of the game's).
func _tear() -> float:
	if not Shake.enabled or _glitch.level < 0.5 or not _glitch.showing():
		return 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = _glitch.step * 31 + 5
	return float(rng.randi_range(-3, 3) * 2)
