# res://scripts/ui/dialogue_box.gd
class_name DialogueBox
extends Control
## The dialogue box (Art Bible section 7): a 304x48 box with 36 columns and 3 lines, a speaker tab and up to
## three choices. Presentation and input only; the Dialogue autoload decides what to show and in which order.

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
const TAB_OVERLAP := 2
const CHOICE_GAP := 2
const BLINK_SEC := 0.4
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

@onready var _box: Panel = %Box
@onready var _text: Label = %Text
@onready var _more: Label = %More
@onready var _tab: Panel = %Tab
@onready var _name: Label = %Name
@onready var _choices: Panel = %Choices
@onready var _choice_text: Label = %ChoiceText


func _ready() -> void:
	_more.text = char(0x2193)
	hide()


## Shows one text box and types it out. With `options` the choices open once the text is complete and `chosen`
## fires instead of `advanced`; `cancel_index` is picked by btn_b (-1: the choice cannot be cancelled).
func show_line(text: String, speaker: String, top: bool, options: Array[String] = [], cancel_index: int = -1) -> void:
	if state == State.HIDDEN:
		_opened_frame = Engine.get_process_frames()
	_warn_if_oversize(text)
	speaker_name = speaker
	_layout(top, speaker)
	_text.text = text
	_options = options
	_cancel_index = cancel_index
	_cursor = 0
	_choices.hide()
	_more.hide()
	_total = _text.get_total_character_count()
	_revealed = 0.0
	_blip_count = 0
	_text.visible_characters = 0
	state = State.TYPING
	show()


func close() -> void:
	state = State.HIDDEN
	hide()


func _process(delta: float) -> void:
	_blink += delta
	_more.visible = state == State.WAIT and fmod(_blink, BLINK_SEC * 2.0) < BLINK_SEC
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
			if event.is_action_pressed(&"btn_down"):
				_move_cursor(1)
			elif event.is_action_pressed(&"btn_up"):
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
	_choices.show()
	_layout_choices()


func _refresh_choices() -> void:
	var rows: Array[String] = []
	for i in _options.size():
		rows.append(("> " if i == _cursor else "  ") + _options[i])
	_choice_text.text = "\n".join(rows)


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
			_tab.position = Vector2(_box.position.x, _box.position.y + BOX_SIZE.y - TAB_OVERLAP)
			_tab.add_theme_stylebox_override(&"panel", tab_style_down)
		else:
			_tab.position = Vector2(_box.position.x, _box.position.y - TAB_HEIGHT + TAB_OVERLAP)
			_tab.add_theme_stylebox_override(&"panel", tab_style_up)


func _layout_choices() -> void:
	_choices.size = Vector2(_choice_text.get_minimum_size().x + 16, _options.size() * 10 + 10)
	var y := _box.position.y + BOX_SIZE.y + CHOICE_GAP if _top else _box.position.y - _choices.size.y - CHOICE_GAP
	_choices.position = Vector2(_box.position.x + BOX_SIZE.x - _choices.size.x, y)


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
