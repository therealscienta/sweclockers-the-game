# res://scripts/ui/about_screen.gd
class_name AboutScreen
extends MenuScreen
## The About screen (S11, docs/GDD-tech.md section 20): what the game is, whose entry it is, the parody note, the credit
## lines, the version and the contest code. The contest gives its top 3 a personal code that has to be in the project and
## shown (plan section 1, finding 6): it is the constant `CONTEST_CODE` in data/constants.csv, empty until it exists, and
## this screen shows it, or "(ingen kod ännu)" while it is empty. Nothing else on the screen changes with it.

const PANEL_AT := Vector2(8, 14)
const PANEL_SIZE := Vector2(304, 140)
const TITLE_Y := 4
const BLOCKS: Array[Array] = [
	["ui_about_fan", "ui_about_contest", "ui_about_parody"],
	["ui_about_credits", "ui_about_engine"],
]
const BLOCK_GAP := 4
const CODE_KEY := "CONTEST_CODE"

var list: MenuList
## The code label's value, for the checks: what the screen shows after "Tävlingskod".
var code_label: Label


func _build() -> void:
	make_ink(root)
	var heading := make_label(root, Loc.text("ui_about_title"), Vector2(0, TITLE_Y), Palette.GOLD)
	heading.size = Vector2(Game.VIEW_SIZE.x, LINE)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	make_panel(root, PANEL_AT, PANEL_SIZE)
	var y := PANEL_AT.y + FRAME
	var x := PANEL_AT.x + FRAME
	for block in BLOCKS:
		for key: String in block:
			var text := Loc.text(key)
			make_label(root, text, Vector2(x, y))
			y += LINE * text.split("\n").size()
		y += BLOCK_GAP
	make_label(root, Game.version_string(), Vector2(x, y), Palette.MIST)
	y += LINE + BLOCK_GAP
	make_label(root, Loc.text("ui_about_code_label"), Vector2(x, y), Palette.MIST)
	var code := Game.const_text(CODE_KEY)
	code_label = make_label(root, code if not code.is_empty() else Loc.text("ui_about_code_none"), Vector2(x + 12 * 8, y), Palette.GOLD if not code.is_empty() else Palette.STEEL)
	list = MenuList.new()
	list.position = Vector2(PANEL_AT.x + FRAME, PANEL_AT.y + PANEL_SIZE.y + 4)
	list.activated.connect(func(_i: int) -> void: close())
	list.cancelled.connect(close)
	root.add_child(list)
	list.set_rows([{"label": Loc.text("ui_back")}] as Array[Dictionary], 120)


func _opened() -> void:
	list.set_index(0)
	list.active = true


func _closed() -> void:
	list.active = false
