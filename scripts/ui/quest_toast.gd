# res://scripts/ui/quest_toast.gd
class_name QuestToast
extends CanvasLayer
## The toast of the quest log (S14, docs/GDD-tech.md section 21): a small framed box under the HUD band with "Nytt uppdrag:"
## and the title, "Uppdraget har uppdaterats." or "Uppdrag klart:" and the title. `Quests` raises them (`Quests.toast`);
## they wait in a short queue until the game is free to show one, so a step ticked in a fight or in a dialogue is read
## after it. Layer 13: above the dialogue box (11) and the cheat flash (12), below the screens of `Menus` (30) and the fade.

const LAYER := 13
const BOX_Y := 24
const PAD := Vector2(8, 4)
const LINE := 10
## The theme font draws its caps this far below the top of a Label (the HUD and the menus compensate the same way).
const TEXT_RISE := 3
const GAP_SEC := 0.25
const QUEUE_MAX := 4

var _queue: Array[Dictionary] = []
var _left := 0.0
var _hold := 0.0  ## how long the toast on screen stays: QUEST_TOAST_SEC, or its reading time when that is longer
var _gap := 0.0
var _box: Panel
var _lines: Array[Label] = []
## What the box shows now, for the checks: the lines of the toast on screen, empty when none.
var shown: PackedStringArray = []


func _init() -> void:
	layer = LAYER
	add_to_group(&"quest_toast")


func _ready() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Palette.DUSK
	style.set_border_width_all(1)
	style.border_color = Palette.MIST
	style.anti_aliasing = false
	_box = Panel.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_theme_stylebox_override(&"panel", style)
	_box.visible = false
	add_child(_box)
	for i in 2:
		var label := Label.new()
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_box.add_child(label)
		_lines.append(label)
	_lines[0].add_theme_color_override(&"font_color", Palette.GOLD)


## Queues a toast. `kind` is &"new", &"step" or &"done"; the first line of a two-line text is the heading.
func push(kind: StringName, text: String) -> void:
	if _queue.size() >= QUEUE_MAX:
		_queue.pop_front()
	_queue.append({"kind": kind, "text": text})


## Forgets the queue and the toast on screen (the ending is about to start).
func clear() -> void:
	_queue.clear()
	_left = 0.0
	_hide()


func is_showing() -> bool:
	return _box != null and _box.visible


func queued() -> int:
	return _queue.size()


func _process(delta: float) -> void:
	if not _can_show():
		if _box.visible:
			_box.visible = false  # the toast on screen waits too; it starts over when the game is free
			_left = _hold
		return
	if _box.visible:
		_left -= delta
		if _left <= 0.0:
			_hide()
			_gap = GAP_SEC
		return
	_gap = maxf(_gap - delta, 0.0)
	if _gap <= 0.0 and not _queue.is_empty():
		_show(_queue.pop_front())


## Free means: a game runs, nothing is paused, no dialogue, no encounter and no full screen (the log, a market list, the ending).
func _can_show() -> bool:
	return Profile.in_game and not get_tree().paused and not Dialogue.active and not EncounterManager.running \
			and get_tree().get_first_node_in_group(&"modal_screen") == null


func _show(toast: Dictionary) -> void:
	var parts := String(toast.text).split("\n")
	var width := 0.0
	for i in _lines.size():
		var label := _lines[i]
		label.visible = i < parts.size()
		if not label.visible:
			continue
		label.text = parts[i]
		label.reset_size()
		width = maxf(width, label.get_combined_minimum_size().x)
	for i in parts.size():
		var label := _lines[i]
		var w := label.get_combined_minimum_size().x
		label.position = Vector2(roundf(PAD.x + (width - w) / 2.0), PAD.y + i * LINE - TEXT_RISE)
	# A one-line toast is all paper; a two-line one has the heading in gold.
	_lines[0].add_theme_color_override(&"font_color", Palette.GOLD if parts.size() > 1 else Palette.PAPER)
	var size := Vector2(width + PAD.x * 2.0, parts.size() * LINE + PAD.y * 2.0)
	_box.size = size
	_box.position = Vector2(roundf((Game.VIEW_SIZE.x - size.x) / 2.0), BOX_Y)
	_box.visible = true
	_hold = maxf(Game.const_float("QUEST_TOAST_SEC"), Game.read_sec(" ".join(parts)))
	_left = _hold
	shown = parts


func _hide() -> void:
	if _box != null:
		_box.visible = false
	shown = PackedStringArray()
