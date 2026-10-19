# res://scripts/ui/menu_screen.gd
class_name MenuScreen
extends CanvasLayer
## The base of the screens `Menus` shows (S11, docs/GDD-tech.md section 20): the title, the pause menu, the settings and
## the About screen. A screen is a CanvasLayer above the dialogue box (11), the cheat flash (12) and the HUD (10) and below
## the ink fade (100), so a fade can cover it. It runs while the tree is paused, and while it is open it is in the group
## "modal_screen", which hides the HUD (`Session`), unless the screen leaves it up (`hides_hud` false, the pause menu).
##
## A subclass fills `root` in `_build()` (a 320x180 Control, mouse-transparent) and calls `open()` and `close()`. Its
## lists (`MenuList`) are `active` only while it is open and on top.

signal closed

const LAYER := 30
const FRAME := 8
## The theme font draws its caps this far below the top of a Label.
const TEXT_RISE := 3
const LINE := 10

## False for a screen that is a small box over the game: the HUD stays beside it.
var hides_hud := true
var is_open := false
var root: Control


func _init() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func _ready() -> void:
	root = Control.new()
	root.size = Vector2(Game.VIEW_SIZE)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build()


func open() -> void:
	is_open = true
	visible = true
	if hides_hud:
		add_to_group(&"modal_screen")
	_opened()


func close() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	remove_from_group(&"modal_screen")
	_closed()
	closed.emit()


func _build() -> void:
	pass


func _opened() -> void:
	pass


func _closed() -> void:
	pass


## A framed box (the dialogue box's nine-slice).
static func make_panel(parent: Control, at: Vector2, panel_size: Vector2) -> Panel:
	var panel := Panel.new()
	panel.position = at
	panel.size = panel_size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override(&"panel", BattleArt.frame("box"))
	parent.add_child(panel)
	return panel


## A text label whose caps sit on `at`'s row. `color` is a palette colour; null keeps the theme's paper.
static func make_label(parent: Control, text: String, at: Vector2, color: Variant = null) -> Label:
	var label := Label.new()
	label.text = text
	label.position = at - Vector2(0, TEXT_RISE)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if color is Color:
		label.add_theme_color_override(&"font_color", color)
	parent.add_child(label)
	return label


## A solid ink backdrop for a screen that covers the game.
static func make_ink(parent: Control) -> ColorRect:
	var ink := ColorRect.new()
	ink.color = Palette.INK
	ink.size = Vector2(Game.VIEW_SIZE)
	ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(ink)
	return ink
