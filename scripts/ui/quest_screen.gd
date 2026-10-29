# res://scripts/ui/quest_screen.gd
class_name QuestScreen
extends MenuScreen
## The quest log (S14, docs/GDD-tech.md section 21): the screen behind "Uppdrag" in the pause menu. Three tabs, Uppdrag,
## Avklarade and Logg (Left and Right switch). Uppdrag lists the quests that are under way (Pågår) and the step the player is
## on; a quest that has not started is not there, nor anywhere, until it does. Avklarade lists the finished ones (Klart). A opens
## one quest with its steps ticked off, Left and Right then move to the next or previous quest of that tab, B goes back.
## Logg shows the run's numbers: play time, collectibles, boss stages, battles won. B on a list closes the screen.
##
## It reads `Quests` (`list_with()`, `stats()`) when it opens and owns nothing.

enum View { LIST, DETAIL, LOG }
## The tab that is shown, or that a quest in detail was opened from.
enum Tab { OPEN, DONE, LOG }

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
var tab := Tab.OPEN
## The lines the screen shows now, for the checks.
var step_labels: Array[Label] = []

var _tabs: Array[Label] = []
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
var _open_entries: Array[Dictionary] = []
var _done_entries: Array[Dictionary] = []
## The quests of the tab that is shown.
var _entries: Array[Dictionary] = []


func _build() -> void:
	make_ink(root)
	_arrow_left = make_label(root, "<", Vector2.ZERO, Palette.STEEL)
	for key in ["quest_menu_title", "quest_menu_done", "quest_menu_log"]:
		_tabs.append(make_label(root, Loc.text(key), Vector2.ZERO))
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
	_empty = make_label(root, "", INNER_AT, Palette.STEEL)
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
	_open_entries = quests.list_with(Quests.STATUS_OPEN) if quests != null else []
	_done_entries = quests.list_with(Quests.STATUS_DONE) if quests != null else []
	_show_list(Tab.OPEN, 0)


func _closed() -> void:
	list.active = false
	back.active = false


# ---- the views ----

func _show_list(which: Tab, start: int) -> void:
	view = View.LIST
	tab = which
	_entries = _open_entries if which == Tab.OPEN else _done_entries
	current = ""
	_set_tab()
	_detail.visible = false
	_log.visible = false
	var rows: Array[Dictionary] = []
	for entry in _entries:
		rows.append({"label": entry.title, "value": _tag(entry.status)})
	var has_rows := not rows.is_empty()
	_empty.text = Loc.text("quest_empty" if which == Tab.OPEN else "quest_empty_done")
	_empty.visible = not has_rows
	list.visible = has_rows
	if has_rows:
		list.set_rows(rows, LIST_WIDTH, clampi(start, 0, rows.size() - 1))
	list.active = has_rows
	# A tab with no quest has no row for the cursor, so the Tillbaka row takes Left, Right and B.
	if not has_rows:
		back.set_rows([{"label": Loc.text("ui_back")}] as Array[Dictionary], 120)
	back.visible = not has_rows
	back.active = not has_rows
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
	tab = Tab.LOG
	_set_tab()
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
		_show_list(tab, index)
	else:
		close()


## Left and Right under a detail move to the neighbouring quest of its tab; under the log, or a tab with no quest, they switch tab.
func _step_view(step: int) -> void:
	if view == View.DETAIL:
		_clear_detail()
		_show_detail(_index_of(current) + step)
	else:
		_switch_tab(step)


func _switch_tab(step: int) -> void:
	var to := clampi(tab + step, Tab.OPEN, Tab.LOG) as Tab
	if to == tab:
		return
	if to == Tab.LOG:
		_show_log()
	else:
		_show_list(to, 0)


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

## The tab names side by side in the middle of the top row, with an arrow beyond each end.
func _place_tabs() -> void:
	var gap := 16.0
	var total := gap * (_tabs.size() - 1)
	for label in _tabs:
		total += label.get_combined_minimum_size().x
	var x := roundf((Game.VIEW_SIZE.x - total) / 2.0)
	_arrow_left.position = Vector2(x - 14, TABS_Y - TEXT_RISE)
	for label in _tabs:
		label.position = Vector2(x, TABS_Y - TEXT_RISE)
		x += label.get_combined_minimum_size().x + gap
	_arrow_right.position = Vector2(x - gap + 6, TABS_Y - TEXT_RISE)


func _set_tab() -> void:
	for i in _tabs.size():
		_tabs[i].add_theme_color_override(&"font_color", Palette.GOLD if i == tab else Palette.MIST)
	var label := _tabs[tab]
	_underline.position = Vector2(label.position.x, TABS_Y + 9)
	_underline.size = Vector2(label.get_combined_minimum_size().x, 1)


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
	return Loc.text("quest_status_open")


static func _tag_color(status: StringName) -> Color:
	match status:
		Quests.STATUS_DONE:
			return Palette.LIME
	return Palette.GOLD
