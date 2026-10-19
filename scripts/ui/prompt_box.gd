# res://scripts/ui/prompt_box.gd
class_name PromptBox
extends Control
## A question or a notice in a framed box with answers under it (S11, docs/GDD-tech.md section 20): "Nytt spel raderar din
## sparfil. Vill du fortsätta?" with Ja and Nej, or "Sparfilen gick inte att läsa." with OK. `await ask(...)` returns the
## index of the answer. The text is up to three lines of 36 characters, like a dialogue box.

## The answer picked (also what `ask` returns).
signal answered(index: int)
## The cursor moved between the answers.
signal moved

const WIDTH := 304
const FRAME := 8
const LINE := 10
const GAP := 4

var _panel: Panel
var _text: Label
var _list: MenuList
var _cancel := -1


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_list = MenuList.new()
	_list.wrap = false
	_list.activated.connect(func(i: int) -> void: answered.emit(i))
	_list.cancelled.connect(func() -> void:
		if _cancel >= 0:
			answered.emit(_cancel))
	_list.moved.connect(func() -> void: moved.emit())
	add_child(_list)


## Shows `text` and the answers, and waits. `start` is the answer the cursor begins on (the safe one for a question that
## deletes something), `cancel` the one btn_b picks (-1: none).
func ask(text: String, answers: Array[String], start := 0, cancel := -1) -> int:
	_cancel = cancel
	for old: Node in [_panel, _text]:
		if old != null:
			old.queue_free()
			remove_child(old)
	var lines := text.split("\n").size()
	var height := FRAME * 2 + lines * LINE + GAP + answers.size() * MenuList.ROW
	position = Vector2((Game.VIEW_SIZE.x - WIDTH) / 2.0, roundf((Game.VIEW_SIZE.y - height) / 2.0))
	size = Vector2(WIDTH, height)
	_panel = MenuScreen.make_panel(self, Vector2.ZERO, size)
	_text = MenuScreen.make_label(self, text, Vector2(FRAME, FRAME))
	_text.size = Vector2(WIDTH - FRAME * 2, lines * LINE)
	var rows: Array[Dictionary] = []
	for answer in answers:
		rows.append({"label": answer})
	_list.position = Vector2(FRAME, FRAME + lines * LINE + GAP)
	move_child(_list, get_child_count() - 1)  # above the panel it was made before
	_list.set_rows(rows, WIDTH - FRAME * 2, start)
	visible = true
	_list.active = true
	var picked: int = await answered
	_list.active = false
	visible = false
	return picked


## True while a question is up.
func is_asking() -> bool:
	return visible and _list != null and _list.active


## Closes a question that nobody answered (its screen went away): `ask` returns -1.
func dismiss() -> void:
	if is_asking():
		answered.emit(-1)
