# res://scripts/ui/trade_screen.gd
class_name TradeScreen
extends CanvasLayer
## The list screen of the bag and the markets (S9, docs/GDD-tech.md section 18): a title and the Likes on top, a framed
## list with a cursor, and under it the card of the row the cursor is on. It shows rows and reports a pick; what a pick
## means (buy, sell, use) is `Trade`'s, and its questions and answers are `Dialogue` boxes at the bottom of the same view.
##
## A row is `{label, right, card, selectable, dim}`. `card` is `{head, head_right, left, right, body, grade, item, avatar}`: a headline with
## text on its right, two columns of lines, and the body text, all already Swedish; `grade` names an Award icon and `item` the
## item whose icon stands in front of the headline, and `stars` (0 to 5) the seller's rating, drawn as star icons after the card's
## left-column line `stars_line`, and `avatar` (1 to 6) a member picture beside the grade badge. A screen opened with `market` set
## (Marknad, the deal threads, the sell spot) is framed in the market panel, sand and brown, instead of the dialogue box's mist and
## steel. A row that is not selectable is a heading. Layer 10 like the HUD, added after it, so it covers the HUD band; the group
## "modal_screen" tells the Konami buffer (S12) that a screen is open. While `Dialogue` asks something over a row with a
## card, the list steps aside and the card moves up (`_detail`): the answer menu sits above the box on the right, and
## over the lower card it would hide the grade and the price.

## The cursor row was confirmed (btn_a), or -1 for btn_b. Only while `wait_pick()` is running.
signal picked(index: int)
## A sound of the screen for the audio manager (S10): the name of a file of assets/audio/sfx.
signal sfx(sound: StringName)

const LIST_TOP := 14
const ROW := 9
const FRAME := 8
const LINE := 10
const TEXT_RISE := 3
const LIST_LEFT := 4
const LIST_WIDTH := 312
## Inside the list panel: the cursor, the row text, and the right edge of the right-hand text (the scroll arrows sit past it).
const CURSOR_X := 8
const TEXT_X := 18
const RIGHT_EDGE := 296
const ARROW_X := 298
const CARD_GAP := 2
## An item icon on a card: 16x16 at the card's left edge, up so that its foot clears the first line of the card's left column,
## and the headline moves right by `ITEM_ICON_SHIFT` to make room.
const ITEM_ICON_Y := 2
const ITEM_ICON_SHIFT := 18
## The seller's stars on a card: five 8x8 icons in a row, `STAR_GAP` after the text of their line.
const STARS := 5
const STAR_GAP := 6
const STAR_DROP := 2
## A seller's avatar on an annons card: 16x16 beside the grade badge, `AVATAR_GAP` to its left.
const AVATAR_FILE := "res://assets/ui/spr_ui_avatar_member_a%d.png"
const AVATAR_GAP := 4
const MARKET_PANEL := "res://assets/ui/spr_ui_market_panel_nine.png"
const STAR_FILES: Array[String] = ["res://assets/ui/spr_ui_stars_empty.png", "res://assets/ui/spr_ui_stars_full.png"]
## The least space between a line of the card's left column and a line of its right column on the same row.
const COLUMN_GAP := 8
const MAX_ROWS := 8
const ACTIONS: Array[StringName] = [&"btn_a", &"btn_b", &"btn_up", &"btn_down"]
const GRADE_TIER: Dictionary[String, String] = {
	"toppklass": "toppklass", "utmarkt": "utmarkt", "bra_produkt": "bra", "missar_malet": "missar", "undvik": "undvik",
}

var rows: Array[Dictionary] = []
var cursor := 0
var first := 0  ## the first row in view
var heading := ""
var is_open := false
var visible_rows := 4

var _detail := false  ## a question is open over a row with a card: the card alone, under the title
var _waiting := false
var _armed := false
var _arm_frame := 0
var _title: Label
var _likes: Label
var _list: Panel
var _card: Panel
var _row_labels: Array[Label] = []
var _row_rights: Array[Label] = []
var _cursor_sprite: TextureRect
var _more_up: Label
var _more_down: Label
var _head: Label
var _head_right: Label
var _left: Label
var _right: Label
var _body: Label
var _icon: TextureRect
var _item_icon: TextureRect
var _star_icons: Array[TextureRect] = []
var _avatar_icon: TextureRect
var _market := false


func _ready() -> void:
	layer = 10
	visible = false
	var root := Control.new()
	root.size = Vector2(Game.VIEW_SIZE)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var ink := ColorRect.new()
	ink.color = Palette.INK
	ink.size = root.size
	ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ink)
	_title = _label("", Vector2(LIST_LEFT + 4, 2), root)
	_likes = _label("", Vector2(LIST_LEFT + LIST_WIDTH - 4 - 150, 2), root)
	_likes.size = Vector2(150, LINE)
	_likes.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_list = _panel(root)
	_card = _panel(root)
	for i in MAX_ROWS:
		_row_labels.append(_label("", Vector2(TEXT_X, FRAME + i * ROW), _list))
		var right := _label("", Vector2(RIGHT_EDGE - 120, FRAME + i * ROW), _list)
		right.size = Vector2(120, LINE)
		right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_row_rights.append(right)
	var atlas := AtlasTexture.new()
	atlas.atlas = load("res://assets/ui/spr_ui_cursor_idle.png")
	atlas.region = Rect2(0, 0, 8, 8)
	_cursor_sprite = TextureRect.new()
	_cursor_sprite.texture = atlas
	_cursor_sprite.size = Vector2(8, 8)
	_cursor_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.add_child(_cursor_sprite)
	_more_up = _label(char(0x2191), Vector2(ARROW_X, FRAME), _list)
	_more_down = _label(char(0x2193), Vector2(ARROW_X, FRAME), _list)
	_head = _label("", Vector2(FRAME, FRAME), _card)
	_head_right = _label("", Vector2(LIST_WIDTH - FRAME - 150 - 24, FRAME), _card)
	_head_right.size = Vector2(150, LINE)
	_head_right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_left = _label("", Vector2(FRAME, FRAME + LINE + 2), _card)
	_right = _label("", Vector2(LIST_WIDTH / 2.0, FRAME + LINE + 2), _card)
	_body = _label("", Vector2(FRAME, FRAME + LINE * 4 + 6), _card)
	_icon = TextureRect.new()
	_icon.size = Vector2(16, 16)
	_icon.position = Vector2(LIST_WIDTH - FRAME - 16, FRAME - 4)
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(_icon)
	_avatar_icon = TextureRect.new()
	_avatar_icon.size = Vector2(16, 16)
	_avatar_icon.position = Vector2(_icon.position.x - 16 - AVATAR_GAP, _icon.position.y)
	_avatar_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_avatar_icon.visible = false
	_card.add_child(_avatar_icon)
	_item_icon = TextureRect.new()
	_item_icon.size = Vector2(16, 16)
	_item_icon.position = Vector2(FRAME, ITEM_ICON_Y)
	_item_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(_item_icon)
	for i in STARS:
		var star := TextureRect.new()
		star.size = Vector2(8, 8)
		star.mouse_filter = Control.MOUSE_FILTER_IGNORE
		star.visible = false
		_card.add_child(star)
		_star_icons.append(star)
	Profile.likes_changed.connect(func(_now: int, _delta: int) -> void: _refresh_likes())


## The card of a listing (an annons or a deal post): who sells it, the grade and the price, and the text of the post. `Trade`
## shows it under Marknad's and the retailers' lists, and `Community` under the Dagens fynd board's.
static func listing_card(market: Market, listing: Dictionary) -> Dictionary:
	# The seller (a long handle) and the discount note take the width of the card; the grade and the price sit in the right
	# column from the second line on, so they never meet it.
	var left: Array[String] = [Loc.text("npc_marknad_card_seller", {"seller": market.seller_name(listing)})]
	if not market.is_clerk(listing):
		left.append(Loc.text("npc_marknad_card_stars"))
		left.append(Loc.plural("npc_marknad_card_sales", market.seller_sales(listing)))
		if market.has_star_discount(listing):
			left.append(Loc.text("npc_marknad_discount_5star", {"percent": roundi(Game.const_float("REP_DISCOUNT_5STAR") * 100.0)}))
	var right: Array[String] = [
		"",
		Loc.text("npc_marknad_card_grade", {"grade": Items.grade_name(String(listing.shown))}),
		Loc.plural("npc_marknad_card_ask", market.price_of(listing)),
	]
	return {"head": market.title_of(listing), "left": left, "right": right, "body": market.desc_of(listing).split("\n"), "grade": listing.shown, "item": listing.item_id,
			"avatar": 0 if market.is_clerk(listing) else market.seller_avatar(listing),
			"stars": -1 if market.is_clerk(listing) else market.seller_stars(listing), "stars_line": 1}


# ---- opening and closing ----

## Shows the screen with `new_rows`, `rows_in_view` of them at a time (up to 8; the card takes the rest of the view).
func open(new_heading: String, new_rows: Array[Dictionary], rows_in_view := 4, start := 0, market := false) -> void:
	heading = new_heading
	_market = market
	_apply_frames()
	rows = new_rows
	visible_rows = clampi(rows_in_view, 1, MAX_ROWS)
	first = 0
	cursor = _nearest_selectable(clampi(start, 0, maxi(rows.size() - 1, 0)), 1)
	_detail = false
	_arrange()
	is_open = true
	visible = true
	add_to_group(&"modal_screen")
	_redraw()


func close() -> void:
	is_open = false
	_waiting = false
	_detail = false
	visible = false
	remove_from_group(&"modal_screen")


## Replaces the rows (after a purchase) and keeps the cursor on the same place, or the nearest row that is still there.
func set_rows(new_rows: Array[Dictionary], new_heading := "") -> void:
	rows = new_rows
	if new_heading != "":
		heading = new_heading
	cursor = _nearest_selectable(clampi(cursor, 0, maxi(rows.size() - 1, 0)), -1)
	_scroll_to_cursor()
	_redraw()


## Waits for the player to pick a row (its index) or press btn_b (-1). Input counts once every key has been let go, so the
## press that opened the screen, or closed a box, is not read as a pick.
func wait_pick() -> int:
	_waiting = true
	_armed = false
	_arm_frame = Engine.get_process_frames()
	var index: int = await picked
	_waiting = false
	return index


## Moves the cursor like the up and down keys do (the checks use it with real key presses too).
func move(step: int) -> void:
	if rows.is_empty():
		return
	var to := _nearest_selectable(clampi(cursor + step, 0, rows.size() - 1), step)
	if rows[to].get("selectable", true):
		if to != cursor:
			sfx.emit(&"menu_move")
		cursor = to
	_scroll_to_cursor()
	_redraw()


## The card text of the row under the cursor, joined, for the checks.
func card_text() -> String:
	return "\n".join([_head.text, _head_right.text, _left.text, _right.text, _body.text])


func _process(_delta: float) -> void:
	_follow_question()
	if not is_open or not _waiting or Dialogue.active:
		return
	if not _armed:
		if Engine.get_process_frames() > _arm_frame and not _any_pressed():
			_armed = true
		return
	if Input.is_action_just_pressed(&"btn_up"):
		move(-1)
	elif Input.is_action_just_pressed(&"btn_down"):
		move(1)
	elif Input.is_action_just_pressed(&"btn_a"):
		if not rows.is_empty() and rows[cursor].get("selectable", true):
			sfx.emit(&"menu_select")
			picked.emit(cursor)
	elif Input.is_action_just_pressed(&"btn_b"):
		sfx.emit(&"menu_move")
		picked.emit(-1)


func _any_pressed() -> bool:
	for action in ACTIONS:
		if Input.is_action_pressed(action):
			return true
	return false


# ---- drawing ----

## The list and the card: the list on top and the card under it, or the card alone from the top while a question is open.
func _arrange() -> void:
	_list.position = Vector2(LIST_LEFT, LIST_TOP)
	_list.size = Vector2(LIST_WIDTH, visible_rows * ROW + FRAME * 2)
	_list.visible = not _detail
	var top: float = float(LIST_TOP) if _detail else LIST_TOP + _list.size.y + CARD_GAP
	_card.position = Vector2(LIST_LEFT, top)
	_card.size = Vector2(LIST_WIDTH, Game.VIEW_SIZE.y - 4 - top)


func _follow_question() -> void:
	var want: bool = is_open and Dialogue.asking and not rows.is_empty() and not (rows[cursor].get("card", {}) as Dictionary).is_empty()
	if want != _detail:
		_detail = want
		_arrange()


func _redraw() -> void:
	_title.text = heading
	_refresh_likes()
	for i in MAX_ROWS:
		var index := first + i
		var show := i < visible_rows and index < rows.size()
		_row_labels[i].visible = show
		_row_rights[i].visible = show
		if show:
			var row := rows[index]
			var color := Palette.PAPER
			if not row.get("selectable", true):
				color = Palette.MIST
			elif row.get("dim", false):
				color = Palette.STEEL
			_row_labels[i].text = String(row.get("label", ""))
			_row_rights[i].text = String(row.get("right", ""))
			_row_labels[i].add_theme_color_override(&"font_color", color)
			_row_rights[i].add_theme_color_override(&"font_color", color)
			_row_labels[i].position.x = TEXT_X if row.get("selectable", true) else CURSOR_X
	_cursor_sprite.visible = not rows.is_empty() and cursor >= first and cursor < first + visible_rows
	_cursor_sprite.position = Vector2(CURSOR_X, FRAME + (cursor - first) * ROW)
	_more_up.visible = first > 0
	_more_down.visible = first + visible_rows < rows.size()
	_more_down.position.y = FRAME + (visible_rows - 1) * ROW - TEXT_RISE
	_draw_card(rows[cursor].get("card", {}) if not rows.is_empty() else {})


func _draw_card(card: Dictionary) -> void:
	_head.text = String(card.get("head", ""))
	var item := String(card.get("item", ""))
	_item_icon.visible = item != ""
	if _item_icon.visible:
		var atlas := AtlasTexture.new()  # the strip is 16 px wide once drawn; a stand-in has two frames, the first one is shown
		atlas.atlas = Art.item(item)
		atlas.region = Rect2(0, 0, 16, 16)
		_item_icon.texture = atlas
	_head.position.x = FRAME + (ITEM_ICON_SHIFT if _item_icon.visible else 0)
	var head_right := String(card.get("head_right", ""))
	var left: Array = card.get("left", [])
	var right: Array = card.get("right", [])
	if head_right != "" and _head.position.x + text_width(_head.text) + COLUMN_GAP > _head_right.position.x + _head_right.size.x - text_width(head_right):
		# A long headline (shifted right by the item icon) would run into the type beside it: the type goes on the first line below.
		left = left.duplicate()
		left.insert(0, head_right)
		head_right = ""
	_head_right.text = head_right
	if _columns_collide(left, right):
		# A long line on the left (an effect such as "Ingen effekt, bara stolthet") would be drawn over the value beside it:
		# the right column goes below it, on one line.
		var tail := PackedStringArray()
		for line in right:
			if String(line) != "":
				tail.append(String(line))
		left = left.duplicate()
		left.append("   ".join(tail))
		right = []
	_left.text = "\n".join(left)
	_right.text = "\n".join(right)
	_body.text = "\n".join(card.get("body", []))
	var columns := maxi(left.size(), right.size())
	_body.position.y = FRAME + LINE + 2 + columns * LINE + 3 - TEXT_RISE
	_draw_stars(card, left)
	var avatar := int(card.get("avatar", 0))
	_avatar_icon.visible = avatar > 0 and ResourceLoader.exists(AVATAR_FILE % avatar)
	if _avatar_icon.visible:
		_avatar_icon.texture = load(AVATAR_FILE % avatar)
	var grade := String(card.get("grade", ""))
	_icon.visible = GRADE_TIER.has(grade)
	if _icon.visible:
		_icon.texture = BattleArt.award(GRADE_TIER[grade])


## The seller's stars after the text of the card's line `stars_line`, when it has them and the star art is drawn.
func _draw_stars(card: Dictionary, left: Array) -> void:
	var count := int(card.get("stars", -1))
	var line := int(card.get("stars_line", -1))
	var show := count >= 0 and line >= 0 and line < left.size() and ResourceLoader.exists(STAR_FILES[0]) and ResourceLoader.exists(STAR_FILES[1])
	for i in STARS:
		_star_icons[i].visible = show
		if show:
			_star_icons[i].texture = load(STAR_FILES[1 if i < count else 0])
			_star_icons[i].position = Vector2(FRAME + text_width(String(left[line])) + STAR_GAP + i * 9, _left.position.y + line * LINE + STAR_DROP)


## True when a line of the left column of a card would run into a line of its right column on the same row.
func _columns_collide(left: Array, right: Array) -> bool:
	var room := LIST_WIDTH / 2.0 - FRAME - COLUMN_GAP
	for i in mini(left.size(), right.size()):
		if String(right[i]) != "" and text_width(String(left[i])) > room:
			return true
	return false


## The width in pixels of `text` in the card's font.
func text_width(text: String) -> float:
	var font := _left.get_theme_font(&"font")
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _left.get_theme_font_size(&"font_size")).x


func _refresh_likes() -> void:
	if _likes != null:
		_likes.text = Loc.plural("ui_likes", Profile.likes)


func _scroll_to_cursor() -> void:
	if cursor < first:
		first = cursor
	elif cursor >= first + visible_rows:
		first = cursor - visible_rows + 1
	# A heading just above the cursor belongs in view with it.
	if cursor > 0 and first == cursor and not rows[cursor - 1].get("selectable", true):
		first = cursor - 1
	first = clampi(first, 0, maxi(rows.size() - visible_rows, 0))


## The closest selectable row from `index` in direction `step` (back the other way when there is none).
func _nearest_selectable(index: int, step: int) -> int:
	if rows.is_empty():
		return 0
	for direction in [signi(step) if step != 0 else 1, -(signi(step) if step != 0 else 1)]:
		var i := index
		while i >= 0 and i < rows.size():
			if rows[i].get("selectable", true):
				return i
			i += direction
	return index


# ---- building ----

func _panel(parent: Control) -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override(&"panel", BattleArt.frame("box"))
	parent.add_child(panel)
	return panel


## The list and the card take the market panel while a market screen is open (the dialogue box's frame until it is drawn).
func _apply_frames() -> void:
	var style: StyleBox = BattleArt.frame("box")
	if _market and ResourceLoader.exists(MARKET_PANEL):
		var texture := StyleBoxTexture.new()
		texture.texture = load(MARKET_PANEL)
		texture.texture_margin_left = 8
		texture.texture_margin_top = 8
		texture.texture_margin_right = 8
		texture.texture_margin_bottom = 8
		style = texture
	for panel in [_list, _card]:
		panel.add_theme_stylebox_override(&"panel", style)


func _label(text: String, at: Vector2, parent: Control) -> Label:
	var label := Label.new()
	label.text = text
	label.position = at - Vector2(0, TEXT_RISE)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label
