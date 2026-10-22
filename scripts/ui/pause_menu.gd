# res://scripts/ui/pause_menu.gd
class_name PauseMenu
extends MenuScreen
## The pause menu (S11, docs/GDD-tech.md section 20): "Pausad" over the frozen game with Fortsätt, Uppdrag (the quest log,
## S14), Inställningar and, when it is safe to leave, Till titelskärmen. `Game` pauses the tree on btn_pause (Esc or P; Enter
## does not, because players press it to confirm) and `Menus` opens this menu from `Game.pause_changed`; the same key closes
## it again, and so does btn_b. Only the row to the title is left out while a dialogue or an encounter runs: they are
## coroutines that cannot be cut off, and the next ones would never start. Reading the log leaves nothing, so Uppdrag stays. The
## map (Karta) is for the overworld only, so its row is left out while a dialogue, an encounter or a chase runs.

## A row was picked: `&"resume"`, `&"quests"`, `&"map"`, `&"settings"` or `&"title"`.
signal chosen(action: StringName)

const WIDTH := 176
const TITLE_GAP := 4

var menu: MenuList
var box: PromptBox

var _panel: Panel
var _heading: Label


func _init() -> void:
	super()  # without it the base `_init` never ran: the menu sat at layer 1 with its box drawn in the top left corner from the start
	hides_hud = false  # a small box in the middle: HP and Likes stay readable beside it


func _build() -> void:
	_panel = make_panel(root, Vector2.ZERO, Vector2(WIDTH, 40))
	_heading = make_label(root, Loc.text("ui_pause_title"), Vector2.ZERO, Palette.GOLD)
	_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu = MenuList.new()
	menu.activated.connect(func(i: int) -> void: chosen.emit(StringName(menu.rows[i].get("id", &""))))
	menu.cancelled.connect(func() -> void: chosen.emit(&"resume"))
	root.add_child(menu)
	box = PromptBox.new()
	root.add_child(box)


## Opens the menu; `can_leave` adds the row to the title, `has_log` the row to the quest log (Uppdrag, after Fortsätt) and `has_map`
## the row to the map screen (Karta, after Uppdrag).
func show_pause(can_leave: bool, has_log := false, has_map := false) -> void:
	var rows: Array[Dictionary] = [{"label": Loc.text("ui_pause_resume"), "id": &"resume"}]
	if has_log:
		rows.append({"label": Loc.text("quest_menu_title"), "id": &"quests"})
	if has_map:
		rows.append({"label": Loc.text("ui_pause_map"), "id": &"map"})
	rows.append({"label": Loc.text("ui_menu_settings"), "id": &"settings"})
	if can_leave:
		rows.append({"label": Loc.text("ui_pause_to_title"), "id": &"title"})
	var height := FRAME * 2 + LINE + TITLE_GAP + rows.size() * MenuList.ROW
	var at := Vector2(roundf((Game.VIEW_SIZE.x - WIDTH) / 2.0), roundf((Game.VIEW_SIZE.y - height) / 2.0))
	_panel.position = at
	_panel.size = Vector2(WIDTH, height)
	_panel.visible = true
	_heading.position = at + Vector2(0, FRAME - TEXT_RISE)
	_heading.size = Vector2(WIDTH, LINE)
	_heading.visible = true
	menu.position = at + Vector2(FRAME, FRAME + LINE + TITLE_GAP)
	menu.set_rows(rows, WIDTH - FRAME * 2)
	open()
	menu.active = true


## Takes the menu out of play while the settings are on top of it, and gives it back.
func suspend() -> void:
	menu.active = false


func resume() -> void:
	menu.active = is_open


## "Tillbaka till titelskärmen?" with Ja and Nej, the cursor on Nej. True for Ja. The menu steps aside while it is up.
func confirm_leave() -> bool:
	suspend()
	_panel.visible = false
	_heading.visible = false
	menu.visible = false
	var answer := await box.ask(Loc.text("ui_pause_quit_confirm"), [Loc.text("ui_yes"), Loc.text("ui_no")] as Array[String], 1, 1)
	_panel.visible = true
	_heading.visible = true
	menu.visible = true
	resume()
	return answer == 0


func _closed() -> void:
	menu.active = false
	box.dismiss()
