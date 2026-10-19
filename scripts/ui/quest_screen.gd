# res://scripts/ui/quest_screen.gd
class_name QuestScreen
extends MenuScreen
## The quest log (S14, docs/GDD-tech.md section 21): the screen behind "Uppdrag" in the pause menu. Two tabs, Uppdrag and
## Logg (Left and Right switch). Uppdrag lists the quests with their status (Pågår, Klart, Låst) and the step the player is
## on; A opens one quest with its steps ticked off, Left and Right then move to the next or previous quest, B goes back.
## Logg shows the run's numbers: play time, collectibles, boss stages, battles won. B on the list closes the screen.
##
## It reads `Quests` (`list()`, `entry()`, `stats()`) when it opens and owns nothing.

enum View { LIST, DETAIL, LOG }

## The panel is nearly as wide as the screen: a step is up to 36 characters of 8 px, and its checkbox comes before it.
const PANEL_AT := Vector2(2, 20)
const PANEL_SIZE := Vector2(316, 126)
const TABS_Y := 5
const INNER_AT := Vector2(10, 28)
const STEP_PITCH := 11
const BOX := 7
const NEXT_Y := 152
const BACK_AT := Vector2(10, 160)
const LIST_WIDTH := 296
## The checkbox is BOX wide and the text starts BOX_GAP after it.
const BOX_GAP := 4

var quests: Quests
var view := View.LIST
## The list of quests, the one-row list under a detail or the log, and the quest the detail shows.
var list: MenuList
var back: MenuList
var current := ""
## The lines the screen shows now, for the checks.
var step_labels: Array[Label] = []

var _tab_quests: Label
var _tab_log: Label
var _arrow_left: Label
var _arrow_right: Label
var _underline: ColorRect
var _panel: Panel
var _empty: Label
var _next: Label
var _detail: Control
var _detail_title: Label
var _detail_status: Label
var _log: Control
var _log_lines: Array[Label] = []
var _entries: Array[Dictionary] = []


func _build() -> void:
	make_ink(root)
	_arrow_left = make_label(root, "<", Vector2.ZERO, Palette.STEEL)
	_tab_quests = make_label(root, Loc.text("quest_menu_title"), Vector2.ZERO)
	_tab_log = make_label(root, Loc.text("quest_menu_log"), Vector2.ZERO)
	_arrow_right = make_label(root, ">", Vector2.ZERO, Palette.STEEL)
	_underline = ColorRect.new()
	_underline.color = Palette.GOLD
	_underline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_underline)
	_panel = make_panel(root, PANEL_AT, PANEL_SIZE)
	list = MenuList.new()
	list.position = INNER_AT
	list.activated.connect(_on_list_activated)
	list.cancelled.connect(close)
	list.adjusted.connect(func(_i: int, step: int) -> void: _switch_tab(step))
	list.moved.connect(_show_next)
	root.add_child(list)
	_empty = make_label(root, Loc.text("quest_empty"), INNER_AT, Palette.STEEL)
	_next = make_label(root, "", Vector2(PANEL_AT.x + 4, NEXT_Y), Palette.GOLD)
	_detail = Control.new()
	_detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_detail)
	_detail_title = make_label(_detail, "", INNER_AT, Palette.GOLD)
	_detail_status = make_label(_detail, "", INNER_AT)
	_detail_status.size.x = LIST_WIDTH
	_detail_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_log = Control.new()
	_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_log)
	for i in 4:
		_log_lines.append(make_label(_log, "", INNER_AT + Vector2(0, i * 14)))
	back = MenuList.new()
	back.position = BACK_AT
	back.activated.connect(func(_i: int) -> void: _on_back())
	back.cancelled.connect(_on_back)
	back.adjusted.connect(func(_i: int, step: int) -> void: _step_view(step))
	root.add_child(back)


func _opened() -> void:
	_place_tabs()
	_entries = quests.list() if quests != null else []
	_show_list(0)


func _closed() -> void:
	list.active = false
	back.active = false


# ---- the views ----

func _show_list(start: int) -> void:
	view = View.LIST
	current = ""
	_set_tab(true)
	_detail.visible = false
	_log.visible = false
	back.visible = false
	back.active = false
	var rows: Array[Dictionary] = []
	for entry in _entries:
		rows.append({"label": entry.title, "value": _tag(entry.status)})
	_empty.visible = rows.is_empty()
	list.visible = not rows.is_empty()
	if not rows.is_empty():
		list.set_rows(rows, LIST_WIDTH, clampi(start, 0, rows.size() - 1))
	list.active = not rows.is_empty()
	_show_next()


## The step the player is on, under the panel: the first one not ticked, or nothing for a finished quest.
func _show_next() -> void:
	_next.text = ""
	if view != View.LIST or _entries.is_empty():
		return
	for step: Dictionary in _entries[list.index].steps:
		if not step.done:
			_next.text = step.text
			return


func _show_detail(index: int) -> void:
	view = View.DETAIL
	index = posmod(index, _entries.size())
	var entry := _entries[index]
	current = entry.id
	list.active = false
	list.visible = false
	_empty.visible = false
	_log.visible = false
	_next.text = ""
	_clear_detail()
	_detail.visible = true
	_detail_title.text = entry.title
	_detail_status.text = _tag(entry.status)
	_detail_status.add_theme_color_override(&"font_color", _tag_color(entry.status))
	var y := INNER_AT.y + 16.0
	for step: Dictionary in entry.steps:
		_add_box(Vector2(INNER_AT.x, y + 1), step.done)
		var label := make_label(_detail, step.text, Vector2(INNER_AT.x + BOX + BOX_GAP, y), Palette.MIST if step.done else Palette.PAPER)
		step_labels.append(label)
		y += STEP_PITCH
	back.set_rows([{"label": Loc.text("ui_back")}] as Array[Dictionary], 120)
	back.visible = true
	back.active = true


func _show_log() -> void:
	view = View.LOG
	_set_tab(false)
	list.active = false
	list.visible = false
	_empty.visible = false
	_detail.visible = false
	_next.text = ""
	var stats := quests.stats() if quests != null else {}
	var texts: Array[String] = [
		Loc.text("quest_stat_time", {"time": Quests.format_time(float(stats.get("time_sec", 0.0)))}),
		Loc.text("quest_stat_collect", {"count": int(stats.get("collect", 0)), "n": int(stats.get("collect_n", 0))}),
		Loc.text("quest_stat_stages", {"count": int(stats.get("stages", 0)), "n": int(stats.get("stages_n", 0))}),
		Loc.text("quest_stat_wins", {"count": int(stats.get("wins", 0))}),
	]
	for i in _log_lines.size():
		_log_lines[i].text = texts[i]
	_log.visible = true
	back.set_rows([{"label": Loc.text("ui_back")}] as Array[Dictionary], 120)
	back.visible = true
	back.active = true


# ---- input ----

func _on_list_activated(index: int) -> void:
	_show_detail(index)


func _on_back() -> void:
	if view == View.DETAIL:
		var index := _index_of(current)
		_clear_detail()
		_show_list(index)
	else:
		close()


## Left and Right under a detail move to the neighbouring quest; under the log they go back to the list.
func _step_view(step: int) -> void:
	if view == View.DETAIL:
		_clear_detail()
		_show_detail(_index_of(current) + step)
	elif view == View.LOG:
		_switch_tab(step)


func _switch_tab(step: int) -> void:
	if view == View.LIST and step > 0:
		_show_log()
	elif view == View.LOG and step < 0:
		_show_list(0)


func _clear_detail() -> void:
	for node in _detail.get_children():
		if node != _detail_title and node != _detail_status:
			node.queue_free()
	step_labels.clear()


func _index_of(quest_id: String) -> int:
	for i in _entries.size():
		if _entries[i].id == quest_id:
			return i
	return 0


# ---- drawing helpers ----

## The two tab names side by side in the middle of the top row, with an arrow beyond each end.
func _place_tabs() -> void:
	var gap := 16.0
	var w1 := _tab_quests.get_combined_minimum_size().x
	var w2 := _tab_log.get_combined_minimum_size().x
	var x := roundf((Game.VIEW_SIZE.x - (w1 + gap + w2)) / 2.0)
	_tab_quests.position = Vector2(x, TABS_Y - TEXT_RISE)
	_tab_log.position = Vector2(x + w1 + gap, TABS_Y - TEXT_RISE)
	_arrow_left.position = Vector2(x - 14, TABS_Y - TEXT_RISE)
	_arrow_right.position = Vector2(x + w1 + gap + w2 + 6, TABS_Y - TEXT_RISE)


func _set_tab(quests_tab: bool) -> void:
	_tab_quests.add_theme_color_override(&"font_color", Palette.GOLD if quests_tab else Palette.MIST)
	_tab_log.add_theme_color_override(&"font_color", Palette.MIST if quests_tab else Palette.GOLD)
	var tab := _tab_quests if quests_tab else _tab_log
	var width := tab.get_combined_minimum_size().x
	_underline.position = Vector2(tab.position.x, TABS_Y + 9)
	_underline.size = Vector2(width, 1)


func _add_box(at: Vector2, ticked: bool) -> void:
	for part in [[Vector2.ZERO, Vector2(BOX, BOX), Palette.STEEL], [Vector2.ONE, Vector2(BOX - 2, BOX - 2), Palette.LIME if ticked else Palette.INK]]:
		var rect := ColorRect.new()
		rect.position = at + part[0]
		rect.size = part[1]
		rect.color = part[2]
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_detail.add_child(rect)


static func _tag(status: StringName) -> String:
	match status:
		Quests.STATUS_DONE:
			return Loc.text("quest_status_done")
		Quests.STATUS_LOCKED:
			return Loc.text("quest_status_locked")
	return Loc.text("quest_status_open")


static func _tag_color(status: StringName) -> Color:
	match status:
		Quests.STATUS_DONE:
			return Palette.LIME
		Quests.STATUS_LOCKED:
			return Palette.STEEL
	return Palette.GOLD
