# res://scripts/ui/dialogue_box.gd
class_name DialogueBox
extends Control
## The dialogue box (Art Bible section 7): a 304x48 box with 36 columns and 3 lines, a speaker tab and up to
## three choices. It is drawn with P-06's run 3 parts (the nine-slice box, the nameplate tab, the blinking arrow and the
## cursor; `scenes/ui/dialogue_box.tscn` wires them). Presentation and input only; the Dialogue autoload decides what to
## show and in which order.
##
## The choices are a column of text in a panel, or, when the question asks for `buttons` (the Marknad's Köp, Pruta and Tillbaka),
## a row of P-06's buttons above the box on the right: raised for an answer, pressed with gold text for the one under the cursor,
## flat for a `dim` one (it still answers, so the player is told why it is not offered). The arrows left and right move the
## cursor along the row, and up and down still do.

## The player closed the current text box (it was fully shown and btn_a was pressed).
signal advanced
## A choice was confirmed. `index` counts from 0 in the order given to show_line.
signal chosen(index: int)
## One typed character group appeared. Audio listens to this for the dialogue blip.
signal blip
## A sound of the box for the audio manager (S10): the name of a file of assets/audio/sfx. The Dialogue autoload relays it.
signal sfx(sound: StringName)

enum State { HIDDEN, TYPING, WAIT, CHOOSING }

const BOX_BOTTOM := Vector2(8, 130)
const BOX_TOP := Vector2(8, 2)
const BOX_SIZE := Vector2(304, 48)
const TAB_HEIGHT := 16
## The tab has no bottom edge: its last rows cover the box's top edge (P-06's note, `tools/forge_art/README.md`: 3). The
## turned-over tab under a box at the top covers one row more, the box's inner line, which its top edge has none of.
const TAB_OVERLAP := 3
const TAB_OVERLAP_BELOW := 4
## The name's Label top inside the tab: the caps sit 3 px lower, in the middle of the rows the tab leaves open.
const NAME_Y_ABOVE := 1.0
const NAME_Y_BELOW := 2.0
const CHOICE_GAP := 2
const CHOICE_PITCH := 10
## Inside the choice panel (the scene places the text at CHOICE_TEXT_TOP, a Label top, and the cursor at CURSOR_TOP, level
## with the first row's caps 3 px lower): the cursor's left edge, and the width of its two frames.
const CURSOR_X := 8
const CURSOR_TOP := 6
const CURSOR_CELL := 8
const BLINK_SEC := 0.4
## The answers as buttons: 24x16 nine-slices with 8 px caps, `BUTTON_PAD` of room each side of the text, at least `BUTTON_MIN` wide,
## `BUTTON_GAP` apart. The text's Label top sits `BUTTON_TEXT_Y` down; the caps are drawn 3 px lower, in the middle of the face.
const BUTTON_FILES: Dictionary[String, String] = {
	"up": "res://assets/ui/spr_ui_button_up.png", "down": "res://assets/ui/spr_ui_button_down.png", "disabled": "res://assets/ui/spr_ui_button_disabled.png",
}
const BUTTON_H := 16
const BUTTON_CAP := 8
const BUTTON_PAD := 10
const BUTTON_MIN := 40
const BUTTON_GAP := 4
const BUTTON_TEXT_Y := 1
const GUARDED_ACTIONS: Array[StringName] = [&"btn_a", &"btn_b", &"btn_up", &"btn_down", &"btn_left", &"btn_right"]

@export var tab_style_up: StyleBox
@export var tab_style_down: StyleBox

## Typewriter speed and blip spacing; the Dialogue autoload fills them from data/constants.csv.
var cps: float = 40.0
var blip_every: int = 2
var state: State = State.HIDDEN
## The name on the tab of the text that shows ("" when it has none); the audio manager picks the blip's pitch by it.
var speaker_name: String = ""
var _revealed: float = 0.0
var _total: int = 0
var _blip_count: int = 0
var _opened_frame: int = -1
var _blink: float = 0.0
var _options: Array[String] = []
var _cursor: int = 0
var _cancel_index: int = -1
var _top: bool = false
var _button_mode := false
var _dim: Array[int] = []
var _button_row: Control
var _button_styles: Dictionary[String, StyleBoxTexture] = {}

@onready var _box: Panel = %Box
@onready var _text: Label = %Text
@onready var _more: TextureRect = %More
@onready var _tab: Panel = %Tab
@onready var _name: Label = %Name
@onready var _choices: Panel = %Choices
@onready var _choice_text: Label = %ChoiceText
@onready var _cursor_sprite: TextureRect = %Cursor

## The choice under the cursor while the choices are open (0 when they are not).
var cursor_index: int:
	get:
		return _cursor


func _ready() -> void:
	_flip_tab_down()
	_button_row = Control.new()
	_button_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_button_row.visible = false
	add_child(_button_row)
	hide()


## Shows one text box and types it out. With `options` the choices open once the text is complete and `chosen`
## fires instead of `advanced`; `cancel_index` is picked by btn_b (-1: the choice cannot be cancelled). `buttons` draws the
## choices as a row of buttons, and `dim` lists the ones drawn flat (the button art must be in the repo, or it is the column).
func show_line(text: String, speaker: String, top: bool, options: Array[String] = [], cancel_index: int = -1, buttons := false, dim: Array[int] = []) -> void:
	if state == State.HIDDEN:
		_opened_frame = Engine.get_process_frames()
	_warn_if_oversize(text)
	speaker_name = speaker
	_layout(top, speaker)
	_text.text = text
	_options = options
	_cancel_index = cancel_index
	_cursor = 0
	_button_mode = buttons and not options.is_empty() and _button_art_drawn()
	_dim = dim
	_choices.hide()
	_button_row.hide()
	_more.hide()
	_total = _text.get_total_character_count()
	_revealed = 0.0
	_blip_count = 0
	_text.visible_characters = 0
	state = State.TYPING
	show()


func close() -> void:
	state = State.HIDDEN
	_button_row.hide()
	hide()


func _process(delta: float) -> void:
	_blink += delta
	_more.visible = state == State.WAIT and fmod(_blink, BLINK_SEC * 2.0) < BLINK_SEC
	if state == State.CHOOSING:
		# The cursor's two frames sit 1 px apart: the triangle nudges toward the option.
		(_cursor_sprite.texture as AtlasTexture).region.position.x = int(_blink / BLINK_SEC) % 2 * CURSOR_CELL
	if state != State.TYPING:
		return
	var before := int(_revealed)
	_revealed += delta * cps
	var shown := mini(int(_revealed), _total)
	_count_blips(before, shown)
	_text.visible_characters = shown
	if shown >= _total:
		_finish_typing()


func _input(event: InputEvent) -> void:
	if state == State.HIDDEN or Engine.get_process_frames() == _opened_frame:
		return
	for action in GUARDED_ACTIONS:
		if event.is_action_pressed(action, true):
			get_viewport().set_input_as_handled()
			break
	if not event.is_pressed() or event.is_echo():
		return
	match state:
		State.TYPING:
			if event.is_action_pressed(&"btn_a"):
				_consume_press(&"btn_a")
				_finish_typing()
		State.WAIT:
			if event.is_action_pressed(&"btn_a"):
				_consume_press(&"btn_a")
				advanced.emit()
		State.CHOOSING:
			if event.is_action_pressed(&"btn_down") or (_button_mode and event.is_action_pressed(&"btn_right")):
				_move_cursor(1)
			elif event.is_action_pressed(&"btn_up") or (_button_mode and event.is_action_pressed(&"btn_left")):
				_move_cursor(-1)
			elif event.is_action_pressed(&"btn_a"):
				_consume_press(&"btn_a")
				sfx.emit(&"menu_select")
				chosen.emit(_cursor)
			elif event.is_action_pressed(&"btn_b") and _cancel_index >= 0:
				_consume_press(&"btn_b")
				sfx.emit(&"menu_move")
				chosen.emit(_cancel_index)


func _finish_typing() -> void:
	_text.visible_characters = -1
	if _options.is_empty():
		state = State.WAIT
		_blink = 0.0
	else:
		state = State.CHOOSING
		_show_choices()


func _count_blips(from: int, to: int) -> void:
	var text := _text.text
	for i in range(from, to):
		if text[i] != " " and text[i] != "\n":
			_blip_count += 1
			if _blip_count % blip_every == 0:
				blip.emit()


func _move_cursor(step: int) -> void:
	_cursor = posmod(_cursor + step, _options.size())
	_refresh_choices()
	sfx.emit(&"menu_move")


func _show_choices() -> void:
	_refresh_choices()
	if _button_mode:
		_build_buttons()
		_button_row.show()
		_style_buttons()
	else:
		_choices.show()
		_layout_choices()


## One label for the options (a column of room in front of each for the cursor) and the cursor sprite on the picked row.
func _refresh_choices() -> void:
	var rows: Array[String] = []
	for option in _options:
		rows.append(" " + option)
	_choice_text.text = "\n".join(rows)
	_cursor_sprite.position = Vector2(CURSOR_X, CURSOR_TOP + _cursor * CHOICE_PITCH)
	if _button_mode and _button_row.visible:
		_style_buttons()


## Releases the action the box used, so code that polls Input.is_action_pressed (a held key that walks) does not take the
## press as its own. Input.is_action_just_pressed stays true for the rest of the frame; the Dialogue autoload keeps the
## overworld locked for DIALOGUE_LOCK_SEC after the last box for that.
func _consume_press(action: StringName) -> void:
	Input.action_release(action)


func _layout(top: bool, speaker: String) -> void:
	_top = top
	_box.position = BOX_TOP if top else BOX_BOTTOM
	_box.size = BOX_SIZE
	_tab.visible = not speaker.is_empty()
	if _tab.visible:
		_name.text = speaker
		_tab.size = Vector2(_name.get_minimum_size().x + 16, TAB_HEIGHT)
		if top:
			_tab.position = Vector2(_box.position.x, _box.position.y + BOX_SIZE.y - TAB_OVERLAP_BELOW)
			_tab.add_theme_stylebox_override(&"panel", tab_style_down)
			_name.position.y = NAME_Y_BELOW
		else:
			_tab.position = Vector2(_box.position.x, _box.position.y - TAB_HEIGHT + TAB_OVERLAP)
			_tab.add_theme_stylebox_override(&"panel", tab_style_up)
			_name.position.y = NAME_Y_ABOVE


func _layout_choices() -> void:
	_choices.size = Vector2(_choice_text.get_minimum_size().x + 16, _options.size() * CHOICE_PITCH + 10)
	var y := _box.position.y + BOX_SIZE.y + CHOICE_GAP if _top else _box.position.y - _choices.size.y - CHOICE_GAP
	_choices.position = Vector2(_box.position.x + BOX_SIZE.x - _choices.size.x, y)


func _button_art_drawn() -> bool:
	for file in BUTTON_FILES.values():
		if not ResourceLoader.exists(file):
			return false
	return true


## One button per option in a row, as wide as its text wants, ending at the box's right edge and above it (below a box at the top).
func _build_buttons() -> void:
	for child in _button_row.get_children():
		_button_row.remove_child(child)
		child.queue_free()
	var font := _choice_text.get_theme_font(&"font")
	var font_size := _choice_text.get_theme_font_size(&"font_size")
	var x := 0.0
	for option in _options:
		var width := maxf(BUTTON_MIN, font.get_string_size(option, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + BUTTON_PAD * 2)
		var button := Panel.new()
		button.position = Vector2(x, 0)
		button.size = Vector2(width, BUTTON_H)
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var label := Label.new()
		label.text = option
		label.position = Vector2(0, BUTTON_TEXT_Y)
		label.size = Vector2(width, CHOICE_PITCH)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(label)
		_button_row.add_child(button)
		x += width + BUTTON_GAP
	var y := _box.position.y + BOX_SIZE.y + CHOICE_GAP if _top else _box.position.y - BUTTON_H - CHOICE_GAP
	_button_row.position = Vector2(_box.position.x + BOX_SIZE.x - (x - BUTTON_GAP), y)


## The button under the cursor is the pressed one with gold text, a dim one is flat and steel (mist while the cursor is on it).
func _style_buttons() -> void:
	for i in _button_row.get_child_count():
		var button := _button_row.get_child(i) as Panel
		var dimmed := _dim.has(i)
		var look := "down" if i == _cursor else "disabled" if dimmed else "up"
		button.add_theme_stylebox_override(&"panel", _button_style(look))
		var color := Palette.PAPER
		if dimmed:
			color = Palette.MIST if i == _cursor else Palette.STEEL
		elif i == _cursor:
			color = Palette.GOLD
		(button.get_child(0) as Label).add_theme_color_override(&"font_color", color)


func _button_style(look: String) -> StyleBoxTexture:
	if not _button_styles.has(look):
		var style := StyleBoxTexture.new()
		style.texture = load(BUTTON_FILES[look])
		style.texture_margin_left = BUTTON_CAP
		style.texture_margin_right = BUTTON_CAP
		_button_styles[look] = style
	return _button_styles[look]


## The tab of a box at the top hangs under it, so it is the drawn nameplate turned over (the art has no flipped copy).
func _flip_tab_down() -> void:
	var style := tab_style_down as StyleBoxTexture
	if style == null or style.texture == null:
		return
	var image := style.texture.get_image()
	if image == null:
		return
	image.flip_y()
	style.texture = ImageTexture.create_from_image(image)


## Debug builds only: the text checker keeps rows inside 36 x 3, but a long placeholder value can still overflow.
func _warn_if_oversize(text: String) -> void:
	if not OS.is_debug_build():
		return
	var lines := text.split("\n")
	if lines.size() > 3:
		push_warning("Dialogue text has %d lines (3 fit): %s" % [lines.size(), text])
	for line in lines:
		if line.length() > 36:
			push_warning("Dialogue line is %d characters (36 fit): %s" % [line.length(), line])
