# res://scripts/ui/title_screen.gd
class_name TitleScreen
extends MenuScreen
## The title screen (S11, docs/GDD-tech.md section 20, Art Bible section 7): the logo on top, the mascot on the left, the
## menu on the right (Fortsätt when a save exists, Nytt spel, Inställningar, Om spelet) and the version at the bottom. The
## first thing it shows is "Tryck på valfri tangent": the first key of a browser page is also what lets the page play
## sound and go fullscreen, so the menu waits for it. It shows rows and reports a pick (`chosen`); starting a game, the
## settings and the About screen are `Menus`'s. A press on a controller also leaves the prompt, but a browser does not count
## it as a click or a key (nor Shift or Esc): while that is all the page has had (`Game.lock_hint`), the menu says how to get the sound.
##
## P-06's `spr_ui_title_logo_logo.png` (160x48) and `bg_title_screen.png` (320x180) are used when they exist. Until then
## the logo is the title in big letters and the backdrop a low skyline, both drawn here in palette colours.

## A row of the menu was picked: `&"continue"`, `&"new"`, `&"settings"` or `&"about"`.
signal chosen(action: StringName)

const LOGO_PATH := "res://assets/ui/spr_ui_title_logo_logo.png"
const BACKDROP_PATH := "res://assets/backdrops/bg_title_screen.png"
const LOGO_TOP := 14
const LOGO_SIZE := Vector2(160, 48)
const MASCOT_AT := Vector2(44, 84)
const MASCOT_SCALE := 2.0
const MASCOT_FPS := 2.0
const MENU_AT := Vector2(150, 84)
const MENU_WIDTH := 132
const PROMPT_Y := 150
const BLINK_SEC := 0.5
const VERSION_AT := Vector2(4, 170)

enum State { PROMPT, MENU }

## True once a title screen has shown its prompt in this run: a title the game comes back to (from the pause menu) goes
## straight to the menu, since the page already has its first key.
static var prompt_seen := false

var state := State.PROMPT
var menu: MenuList
var box: PromptBox

var _prompt: Label
var _sound_hint: Label
var _mascot: TextureRect
var _atlas: AtlasTexture
var _frame := 32  ## the side of a frame of the mascot's strip (64, or 32 for the old art)
var _time := 0.0
var _armed_frame := -1
var _old_save_pending := false


func _build() -> void:
	var backdrop := TextureRect.new()
	backdrop.texture = _backdrop()
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(backdrop)
	_build_logo()
	_atlas = AtlasTexture.new()
	_atlas.atlas = BattleArt.player("idle")
	_frame = BattleArt.frame_size(_atlas.atlas)  # 64, or 32 for the old art, which is shown at 2x as before
	var frame := _frame
	_atlas.region = Rect2(0, 0, frame, frame)
	_mascot = TextureRect.new()
	_mascot.texture = _atlas
	_mascot.size = Vector2(frame, frame)
	_mascot.scale = Vector2(MASCOT_SCALE, MASCOT_SCALE) * (32.0 / frame)
	_mascot.position = MASCOT_AT
	_mascot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_mascot)
	menu = MenuList.new()
	menu.position = MENU_AT
	menu.wrap = true
	menu.activated.connect(func(i: int) -> void: chosen.emit(StringName(menu.rows[i].get("id", &""))))
	root.add_child(menu)
	_prompt = make_label(root, Loc.text("ui_title_press_touch" if Game.touch else "ui_title_press"), Vector2(0, PROMPT_Y))
	_prompt.size = Vector2(Game.VIEW_SIZE.x, LINE)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sound_hint = make_label(root, Loc.text("pad_sound_hint_touch" if Game.touch else "pad_sound_hint"), Vector2(0, PROMPT_Y), Palette.MIST)
	_sound_hint.size = Vector2(Game.VIEW_SIZE.x, LINE * 2)
	_sound_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sound_hint.visible = false
	make_label(root, Game.version_string(), VERSION_AT, Palette.MIST)
	box = PromptBox.new()
	root.add_child(box)
	if not Game.input_unlocked:
		Game.first_input.connect(Settings.apply_fullscreen, CONNECT_ONE_SHOT)  # a controller press cannot ask for it: the first key can


## Shows the title. `has_save` adds Fortsätt as the first row and puts the cursor on it. `old_save` says that the file on
## disk is from an older version (Fortsätt is not offered for it): the menu opens with a notice that says so (S11, V6).
func show_title(has_save: bool, old_save := false) -> void:
	var rows: Array[Dictionary] = []
	if has_save:
		rows.append({"label": Loc.text("ui_menu_continue"), "id": &"continue"})
	rows.append({"label": Loc.text("ui_menu_new"), "id": &"new"})
	rows.append({"label": Loc.text("ui_menu_settings"), "id": &"settings"})
	rows.append({"label": Loc.text("ui_menu_about"), "id": &"about"})
	menu.set_rows(rows, MENU_WIDTH)
	state = State.MENU if prompt_seen else State.PROMPT
	_old_save_pending = old_save
	open()
	_apply_state()


## Takes the menu out of play while a screen or a question is on top of it, and gives it back.
func suspend() -> void:
	menu.active = false


func resume() -> void:
	menu.active = is_open and state == State.MENU


## True while the menu waits for a pick (not on the prompt, not under a question or a screen).
func is_waiting() -> bool:
	return is_open and state == State.MENU and menu.active


## A question with Ja and Nej; the cursor starts on Nej, and btn_b is Nej. True for Ja.
func confirm(text: String) -> bool:
	suspend()
	var answer := await box.ask(text, [Loc.text("ui_yes"), Loc.text("ui_no")] as Array[String], 1, 1)
	return answer == 0


## A notice with OK.
func notice(text: String) -> void:
	suspend()
	await box.ask(text, [Loc.text("ui_ok")] as Array[String], 0, 0)


func _opened() -> void:
	_armed_frame = Engine.get_process_frames()


func _process(delta: float) -> void:
	if not is_open:
		return
	_time += delta
	_atlas.region = Rect2(int(_time * MASCOT_FPS) % 2 * _frame, 0, _frame, _frame)
	if state == State.PROMPT:
		_prompt.visible = fmod(_time, BLINK_SEC * 2.0) < BLINK_SEC
	_sound_hint.visible = state == State.MENU and Game.lock_hint and not Game.input_unlocked


func _input(event: InputEvent) -> void:
	if not is_open or state != State.PROMPT or Engine.get_process_frames() <= _armed_frame:
		return
	if _is_gesture(event):
		prompt_seen = true
		state = State.MENU
		_apply_state()
		if not Game.lock_hint:
			Settings.apply_fullscreen()  # a browser only goes fullscreen right after a key press (`Game.first_input` asks again after a controller's)


func _apply_state() -> void:
	_prompt.visible = state == State.PROMPT
	menu.visible = state == State.MENU
	menu.active = is_open and state == State.MENU
	if _old_save_pending and menu.active:
		_old_save_pending = false
		_announce_old_save()


## The one notice of an older save, once the menu is up. It waits a frame, so the key that left the prompt is not also its OK.
func _announce_old_save() -> void:
	suspend()
	await get_tree().process_frame
	await notice(Loc.text("ui_save_old_version"))
	resume()


func _is_gesture(event: InputEvent) -> bool:
	if event is InputEventKey:
		return event.pressed and not event.echo
	return (event is InputEventMouseButton or event is InputEventJoypadButton or event is InputEventScreenTouch) and event.pressed


func _build_logo() -> void:
	if ResourceLoader.exists(LOGO_PATH):
		var logo := TextureRect.new()
		logo.texture = load(LOGO_PATH)
		logo.position = Vector2((Game.VIEW_SIZE.x - LOGO_SIZE.x) / 2.0, LOGO_TOP)
		logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(logo)
		return
	# No drawn logo yet: the name in big letters, one line before the colon and one after, each with a hard shadow.
	var parts := Loc.text("ui_title").split(": ")
	var colors: Array[Color] = [Palette.GOLD, Palette.PAPER]
	var shadows: Array[Color] = [Palette.MAROON, Palette.NAVY]
	for i in parts.size():
		var y := LOGO_TOP + 4 + i * 20
		for shadow in [true, false]:
			var at := Vector2(2, y + 2) if shadow else Vector2(0, y)
			var label := make_label(root, parts[i], at, shadows[i % 2] if shadow else colors[i % 2])
			label.size = Vector2(Game.VIEW_SIZE.x / 2.0, LINE)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.scale = Vector2(2, 2)


## The drawn backdrop when it exists, else a low skyline: dusk buildings with a few lit windows on ink, and a dusk floor.
func _backdrop() -> Texture2D:
	if ResourceLoader.exists(BACKDROP_PATH):
		return load(BACKDROP_PATH)
	var image := Image.create_empty(Game.VIEW_SIZE.x, Game.VIEW_SIZE.y, false, Image.FORMAT_RGBA8)
	image.fill(Palette.INK)
	var floor_top := PROMPT_Y - 6
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var x := 0
	while x < Game.VIEW_SIZE.x:
		var width := rng.randi_range(14, 28)
		var height := rng.randi_range(12, 34)
		image.fill_rect(Rect2i(x, floor_top - height, width - 2, height), Palette.DUSK)
		for wy in range(floor_top - height + 3, floor_top - 3, 6):
			for wx in range(x + 3, x + width - 5, 6):
				if rng.randf() < 0.3:
					image.fill_rect(Rect2i(wx, wy, 2, 3), Palette.GOLD if rng.randf() < 0.7 else Palette.MIST)
		x += width
	image.fill_rect(Rect2i(0, floor_top, Game.VIEW_SIZE.x, Game.VIEW_SIZE.y - floor_top), Palette.DUSK)
	image.fill_rect(Rect2i(0, floor_top, Game.VIEW_SIZE.x, 1), Palette.STEEL)
	return ImageTexture.create_from_image(image)
