# res://scripts/ui/settings_screen.gd
class_name SettingsScreen
extends MenuScreen
## The settings (S11, docs/GDD-tech.md section 20), from the title or the pause menu: music volume, sound-effect volume,
## fullscreen, screen shake, the controls list and Tillbaka. A slider moves in steps (btn_left and btn_right) and a change
## applies and is stored at once (`Settings`). Fullscreen shows the window's real state, so a browser that left fullscreen on
## Esc says Av. It covers the whole view, so it hides the title or the frozen game behind it.

## A slider moved: `bus` is `Settings.MUSIC_BUS` or `Settings.SFX_BUS`. S10 plays a short sound from this.
signal volume_changed(bus: StringName, step: int)

const PANEL_AT := Vector2(48, 38)
const PANEL_WIDTH := 224
const TITLE_Y := 18
const CONTROLS_AT := Vector2(8, 38)
const CONTROL_PITCH := 14
## The game text says A and B; these rows say which keys they are, and what else the keys do (the bag, the flee). The jump row of the dormant boss stages
## (`ui_controls_jump`) is not shown: no mode of 1.0 jumps.
const CONTROL_KEYS: Array[String] = [
	"ui_controls_move", "ui_controls_a", "ui_controls_b", "ui_controls_flee", "ui_controls_pause",
]
## The same five rows for a touch device (`Game.touch`), where the keyboard's page is the touch pad's (`ui_controls_touch_jump` is
## left out like `ui_controls_jump`). Both lists fill the same labels, so they keep the same length.
const CONTROL_TOUCH_KEYS: Array[String] = [
	"ui_controls_touch_move", "ui_controls_touch_a", "ui_controls_touch_b", "ui_controls_touch_flee", "ui_controls_touch_pause",
]
## The indexes of the rows when the list offers fullscreen. A touch device leaves that row out: the game's own fullscreen would hide the
## page's touch pad, so the pad page has a button for it where the browser has the call (`_row_of` finds a row by its id).
const ROW_FULLSCREEN := 2
const ROW_SHAKE := 3
## The controls list has two pages, the keyboard's and the controller's (`Pad`); it opens on the controller's when a pad is
## connected. Its rows are the switch (btn_left, btn_right or btn_a) and Tillbaka, which the cursor starts on.
const ROW_PAGE := 0
const ROW_BACK := 1

var list: MenuList
var controls_list: MenuList

var _list_view: Control
var _controls_view: Control
var _control_labels: Array[Label] = []
var _showing_pad := false
var _shown_fullscreen := false


func _build() -> void:
	make_ink(root)
	_list_view = Control.new()
	_list_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_list_view)
	_heading(_list_view, "ui_settings_title")
	make_panel(_list_view, PANEL_AT, Vector2(PANEL_WIDTH, FRAME * 2 + _rows().size() * MenuList.ROW))
	list = MenuList.new()
	list.position = PANEL_AT + Vector2(FRAME, FRAME)
	list.adjusted.connect(_on_adjusted)
	list.activated.connect(_on_activated)
	list.cancelled.connect(close)
	_list_view.add_child(list)
	_controls_view = Control.new()
	_controls_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_controls_view)
	_heading(_controls_view, "ui_settings_controls")
	make_panel(_controls_view, CONTROLS_AT, Vector2(PromptBox.WIDTH, FRAME * 2 + CONTROL_KEYS.size() * CONTROL_PITCH + 2 * MenuList.ROW))
	for i in CONTROL_KEYS.size():
		_control_labels.append(make_label(_controls_view, Loc.text(CONTROL_KEYS[i]), CONTROLS_AT + Vector2(FRAME, FRAME + i * CONTROL_PITCH)))
	controls_list = MenuList.new()
	controls_list.position = CONTROLS_AT + Vector2(FRAME, FRAME + CONTROL_KEYS.size() * CONTROL_PITCH)
	_controls_view.add_child(controls_list)
	controls_list.set_rows(_control_rows(), PromptBox.WIDTH - FRAME * 2)
	controls_list.activated.connect(_on_controls_activated)
	controls_list.adjusted.connect(func(i: int, _step: int) -> void:
		if i == ROW_PAGE:
			_switch_page())
	controls_list.cancelled.connect(_show_list)
	_controls_view.visible = false


func _opened() -> void:
	list.set_rows(_rows(), PANEL_WIDTH - FRAME * 2)
	_show_list()


func _closed() -> void:
	list.active = false
	controls_list.active = false


func _process(_delta: float) -> void:
	if is_open and list.active and not Game.touch and Settings.is_fullscreen() != _shown_fullscreen:
		_refresh_row(ROW_FULLSCREEN)


## The rows with the stored values: two sliders, the fullscreen and screen shake toggles (no fullscreen on a touch device), the
## controls list and Tillbaka.
func _rows() -> Array[Dictionary]:
	_shown_fullscreen = Settings.is_fullscreen()
	var rows: Array[Dictionary] = [
		{"label": Loc.text("ui_settings_music"), "bar": Settings.music, "id": &"music"},
		{"label": Loc.text("ui_settings_sfx"), "bar": Settings.sfx, "id": &"sfx"},
	]
	if not Game.touch:
		rows.append({"label": Loc.text("ui_settings_fullscreen"), "value": Loc.text("ui_settings_on" if _shown_fullscreen else "ui_settings_off"), "id": &"fullscreen"})
	rows.append({"label": Loc.text("ui_settings_shake"), "value": Loc.text("ui_settings_on" if Shake.enabled else "ui_settings_off"), "id": &"shake"})
	rows.append({"label": Loc.text("ui_settings_controls"), "id": &"controls"})
	rows.append({"label": Loc.text("ui_back"), "id": &"back"})
	return rows


## The index of the row with this id in the list that shows.
func _row_of(id: StringName) -> int:
	for i in list.rows.size():
		if StringName(list.rows[i].get("id", &"")) == id:
			return i
	return -1


func _show_list() -> void:
	_controls_view.visible = false
	_list_view.visible = true
	controls_list.active = false
	list.bar_steps = Settings.steps()
	list.active = is_open


func _show_controls() -> void:
	list.active = false
	_list_view.visible = false
	_controls_view.visible = true
	_showing_pad = Pad.connected()
	_fill_controls()
	controls_list.set_index(ROW_BACK)
	controls_list.active = true


## The five lines of the page that shows (`_showing_pad`) and the switch's value.
func _fill_controls() -> void:
	var texts: Array[String] = []
	if _showing_pad:
		texts = Pad.lines(Pad.family())
	else:
		for key in (CONTROL_TOUCH_KEYS if Game.touch else CONTROL_KEYS):
			texts.append(Loc.text(key))
	for i in _control_labels.size():
		_control_labels[i].text = texts[i]
	controls_list.set_row(ROW_PAGE, _control_rows()[ROW_PAGE])


func _control_rows() -> Array[Dictionary]:
	return [
		{"label": Loc.text("pad_show"), "value": Loc.text("pad_page_pad" if _showing_pad else ("pad_page_touch" if Game.touch else "pad_page_keys"))},
		{"label": Loc.text("ui_back")},
	]


func _switch_page() -> void:
	_showing_pad = not _showing_pad
	_fill_controls()


func _on_controls_activated(i: int) -> void:
	if i == ROW_PAGE:
		_switch_page()
	else:
		_show_list()


func _on_adjusted(i: int, step: int) -> void:
	match StringName(list.rows[i].get("id", &"")):
		&"music":
			var before := Settings.music
			Settings.set_music(before + step)
			if Settings.music != before:
				_refresh_row(i)
				volume_changed.emit(Settings.MUSIC_BUS, Settings.music)
		&"sfx":
			var before := Settings.sfx
			Settings.set_sfx(before + step)
			if Settings.sfx != before:
				_refresh_row(i)
				volume_changed.emit(Settings.SFX_BUS, Settings.sfx)
		&"fullscreen":
			_toggle_fullscreen()
		&"shake":
			_toggle_shake()


func _on_activated(i: int) -> void:
	match StringName(list.rows[i].get("id", &"")):
		&"fullscreen":
			_toggle_fullscreen()
		&"shake":
			_toggle_shake()
		&"controls":
			_show_controls()
		&"back":
			close()


func _toggle_fullscreen() -> void:
	Settings.set_fullscreen(not Settings.is_fullscreen())
	_refresh_row(_row_of(&"fullscreen"))


func _toggle_shake() -> void:
	Settings.set_shake(not Shake.enabled)
	_refresh_row(_row_of(&"shake"))


func _refresh_row(i: int) -> void:
	list.set_row(i, _rows()[i])


func _heading(parent: Control, key: String) -> void:
	var heading := make_label(parent, Loc.text(key), Vector2(0, TITLE_Y), Palette.GOLD)
	heading.size = Vector2(Game.VIEW_SIZE.x, LINE)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
