# res://scripts/ui/hud.gd
class_name Hud
extends Control
## The overworld HUD (Art Bible section 7): a 160x16 band over a wall row with the HP bar and numbers, then the Likes icon,
## Likes and Points, which give way to the rank every few seconds (160 px has no room for all of it). It sits top left, or
## bottom left in a room whose top row has doors in the band's span (S2). On the other wall row sits the status bar, a plate
## of two 8 px lines made of the band's pieces: the thread and its section when a room is entered, what a vent or a pool did
## to the HP, and the name of the link or the board the player faces. It hides while a dialogue is open, and the rank-up
## banner waits for that too. Presentation only: it reads `Profile` and listens to its signals. A mode with its own screen
## (battle, stage) sets `enabled` to false. It is drawn with P-06's run 4 parts: the band's three pieces, the battle's
## `HpBar` and the Likes icon, and the banner uses the dialogue box's nine-slice.

## The rank-up banner appeared (the rank it names); the audio manager plays the jingle from here (S10).
signal banner_shown(rank: int)

const BAND_SIZE := Vector2i(160, 16)
## Room offset in the view (Overworld/World sits at y = 2) and the height of a room.
const ROOM_TOP := 2
const ROOM_HEIGHT := 176
## The theme font draws its caps this far below the top of a Label (ascent 7 and the theme's line spacing of 2, measured
## on the web build), so the labels sit this much higher to put the caps on the band's two 8 px rows.
const TEXT_RISE := 3
const BAR_X := 20
const BAR_CELLS := 6
## The band is `cap_l`, `BAND_MIDDLES` of `mid` and `cap_r`, 8 px each (160 px).
const BAND_PIECE_PATH := "res://assets/ui/spr_ui_hud_panel_%s.png"
const BAND_MIDDLES := 18
const PIECE_WIDTH := 8
const BANNER_WIDTH_MIN := 192
const BANNER_SEC := 2.5
const TOAST_SEC := 1.0
## The Points slot of the band shows the Points this long, then the rank for RANK_SEC.
const POINTS_SEC := 4.0
const RANK_SEC := 2.5
## The status bar is a plate of the band's pieces a whole number of pieces wide, with STATUS_PAD of room at least on each side
## of its text. ENTRY_SEC and NOTICE_SEC are the least a banner or a notice stays; `Game.read_sec` takes over for a longer text.
const STATUS_PAD := 6
const ENTRY_SEC := 2.5
const NOTICE_SEC := 2.5
## A 24 px character's head reaches into the tile above (V1, GDD-tech section 26), so on the top row of a room it is under the band, or
## under the status plate when that is on top. The plate is drawn at this alpha, and takes FADE_SEC to get there and back, while the
## player's frame overlaps it; a 16 px frame only touches the plate's edge and changes nothing.
const HEAD_ALPHA := 0.3
const HEAD_FADE_SEC := 0.12
## When the Likes rise (juice, M6) the icon hops 1 px and the number turns gold for this long.
const LIKE_HOP_SEC := 0.35
const LIKE_ICON_PATH := "res://assets/ui/spr_ui_hud_like_icon.png"
## Placeholder for the 8x8 Likes icon until P-06 draws `hud_like` (palette hex digits: 0 ink, 9 orange, a gold).
const LIKE_ICON_ROWS: Array[String] = [
	"...00...", "..0aa0..", "..0aa0..", "000aaa00", "0aaaaaa0", "09aaaaa0", "09aaaa0.", ".00000..",
]

## False while a mode draws its own screen (the EncounterManager sets it for a battle or a stage).
var enabled := true

var _band: Control
var _content: Control  # the texts and bars; one pixel lower when the rim is on the band's top edge
var _band_pieces: Array[TextureRect] = []  # turned over when the band sits at the bottom, so its rim faces the floor
var _hp_bar: HpBar
var _hp_numbers: Label
var _likes: Label
var _like_icon_node: TextureRect
var _like_hop_left := 0.0
var _like_hopping := false
var _points: Label
var _toast: Label
var _rank_label: Label  # the rank, where the Points are while it is the rank's turn
var _cycle := 0.0
var _banner: Panel
var _banner_title: Label
var _banner_body: Label
var _banner_perk: Label
var _banner_next: Label
var _banners: Array[int] = []  # ranks waiting for their banner
var _banner_left := 0.0
var _toast_left := 0.0
var _overworld: Overworld
var _status: Control
var _status_pieces: Array[TextureRect] = []  # cap, the tiled middle and cap; turned over when the plate is at the bottom
var _status_rim: ColorRect  # the plate's left edge, which the left cap leaves open (the band has the screen's edge there)
var _status_lines: Array[Label] = []
var _status_on_top := false  # which wall row it sits on: the one the band is not on
var _status_shown := ""  # what the plate shows now, so it is laid out again only when that changes
var _entry_lines := PackedStringArray()
var _entry_left := 0.0
var _notice_lines := PackedStringArray()
var _notice_left := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	Profile.likes_changed.connect(func(_likes_now: int, delta: int) -> void:
		if delta > 0:
			_like_hop_left = LIKE_HOP_SEC
		_refresh())
	Profile.points_changed.connect(func(_points_now: int, _delta: int) -> void:
		_cycle = 0.0  # the Points the player just earned show first
		_refresh())
	Profile.hp_changed.connect(func(_hp_now: int, _max: int) -> void: _refresh())
	Profile.reset.connect(_refresh)
	Profile.standing_changed.connect(_refresh)  # the invincibility flag shows in the band
	Profile.rank_up.connect(_on_rank_up)
	Save.saved.connect(func() -> void: _toast_left = TOAST_SEC)
	_refresh()


## Follows an overworld: the band moves with the room, the status bar names the thread that was entered (or, on a map, the town
## the player walked into) and what the player faces.
func attach(overworld: Overworld) -> void:
	_overworld = overworld
	overworld.room_changed.connect(func(_id: String) -> void:
		place_for(overworld.room)
		_enter(overworld.room))
	overworld.region_changed.connect(_enter_region)
	if overworld.room != null:
		place_for(overworld.room)
		_enter(overworld.room)


## Puts a text (up to two lines, the second after a "\n") on the status bar until it has been up as long as it takes to read it.
## What happened just now takes the bar from the room's banner and from the name of what the player faces.
func show_notice(text: String) -> void:
	_notice_lines = text.split("\n")
	_notice_left = maxf(NOTICE_SEC, Game.read_sec(text))


## Top left unless a tile of the band's span in the top row is not wall; then bottom left. A room that scrolls always has it
## on top: its top row is on the screen's top row only at the room's edge, which is wall. The rim only borders the side
## that faces the floor (the pieces are drawn with it at the bottom and turned over for the bottom of the room), so the two
## 8 px text rows keep the whole height.
func place_for(room: RoomData) -> void:
	var cols := BAND_SIZE.x / RoomData.TILE
	var top_clear := true
	for col in cols:
		top_clear = top_clear and (room.scrolls() or room.glyph(Vector2i(col, 0)) == "#")
	var y := ROOM_TOP if top_clear else ROOM_TOP + ROOM_HEIGHT - BAND_SIZE.y
	_status_on_top = not top_clear
	_status_shown = ""
	_band.position = Vector2(0, y)
	for piece in _band_pieces:
		piece.flip_v = not top_clear
	_content.position.y = 0.0 if top_clear else 1.0
	_toast.position = Vector2(2, BAND_SIZE.y + 1 if top_clear else -9)


func _process(delta: float) -> void:
	visible = enabled and not Dialogue.active
	if not visible:
		return
	_toast_left = maxf(_toast_left - delta, 0.0)
	_toast.visible = _toast_left > 0.0
	_update_like_hop(delta)
	_cycle = fmod(_cycle + delta, POINTS_SEC + RANK_SEC)
	var rank_turn := _cycle >= POINTS_SEC
	_points.visible = not rank_turn
	_rank_label.visible = rank_turn
	_update_status(delta)
	_fade_for_head(delta)
	if _banner_left > 0.0:
		_banner_left -= delta
		_banner.visible = _banner_left > 0.0
	elif not _banners.is_empty():
		_show_banner(_banners.pop_front())


## Lets the band and the status plate fade while the player's frame is over them (a 24 px head on the top row), and come back after.
func _fade_for_head(delta: float) -> void:
	var player := Rect2()
	if _overworld != null and is_instance_valid(_overworld) and _overworld.room != null:
		player = _overworld.player_rect()
	for plate: Control in [_band, _status]:
		var covered := plate.visible and plate.get_global_rect().intersects(player)
		plate.modulate.a = move_toward(plate.modulate.a, HEAD_ALPHA if covered else 1.0, delta * (1.0 - HEAD_ALPHA) / HEAD_FADE_SEC)


## The Likes icon rises one pixel and the number is gold while a gain is fresh; both settle back by themselves.
func _update_like_hop(delta: float) -> void:
	_like_hop_left = maxf(_like_hop_left - delta, 0.0)
	var hopping := _like_hop_left > 0.0
	if hopping == _like_hopping:
		return
	_like_hopping = hopping
	_like_icon_node.position.y = 7.0 if hopping else 8.0
	if hopping:
		_likes.add_theme_color_override(&"font_color", Palette.GOLD)
	else:
		_likes.remove_theme_color_override(&"font_color")


func _on_rank_up(rank: int, _old_rank: int) -> void:
	_banners.append(rank)


## The banner of a new rank: what the member is now, what it gives and what the next one takes. It stays up as long as it takes to read.
func _show_banner(rank: int) -> void:
	_banner_title.text = Loc.text("ui_rank_up_title")
	_banner_body.text = Loc.text("ui_rank_up_body", {"rank": Profile.rank_name(rank)})
	_banner_perk.text = Profile.perk_text(rank)
	_banner_next.text = Profile.next_rank_text()
	var lines: Array[Label] = [_banner_title, _banner_body, _banner_perk, _banner_next]
	var width := float(BANNER_WIDTH_MIN)
	for label in lines:
		label.reset_size()
		width = maxf(width, label.get_combined_minimum_size().x + 16.0)
	width = ceilf(width / 2.0) * 2.0
	var y := 8.0
	for label in lines:
		label.visible = not label.text.is_empty()
		if label.visible:
			label.size.x = width
			label.position.y = y - TEXT_RISE
			y += 10.0 * (label.text.count("\n") + 1) + (2.0 if label == _banner_body else 0.0)
	_banner.size = Vector2(width, y + 6.0)
	_banner.position = Vector2((Game.VIEW_SIZE.x - width) / 2.0, 56)
	_banner_left = maxf(BANNER_SEC, Game.read_sec(" ".join([_banner_title.text, _banner_body.text, _banner_perk.text, _banner_next.text])))
	_banner.visible = true
	banner_shown.emit(rank)


## The player walked into a town of a map: its name waits on the status bar, like a town's name in a game of tall grass.
func _enter_region(area: String) -> void:
	_entry_lines = PackedStringArray([Loc.text(RoomData.AREA_KEYS[area])])
	_entry_left = maxf(ENTRY_SEC, Game.read_sec(_entry_lines[0]))
	_notice_left = 0.0


## A room was entered: the section and the thread (with its page of a thread over several rooms) wait on the status bar. A map has
## no thread of its own: it names its towns as the player walks into them (`_enter_region`).
func _enter(room: RoomData) -> void:
	if not room.regions.is_empty():
		_entry_lines = PackedStringArray()
		_entry_left = 0.0
		_notice_left = 0.0
		return
	var title := Loc.text(room.title_key())
	if room.pages > 1:
		title += " (%s)" % Loc.text("thread_page_label", {"page": room.page, "pages": room.pages})
	_entry_lines = PackedStringArray([Loc.text(room.area_key()), title])
	_entry_left = maxf(ENTRY_SEC, Game.read_sec(" ".join(_entry_lines)))
	_notice_left = 0.0


## What the status bar shows, in order: a notice (a hazard), the name of the link or board the player faces, the room's banner.
## A banner that a name covers waits for it to go. The bar sits on the wall row the band is not on, so it never covers the band.
func _update_status(delta: float) -> void:
	var lines := PackedStringArray()
	var anchor := Game.VIEW_SIZE.x / 2.0
	var heading := false  # the first line is the section's name, in gold
	if _notice_left > 0.0:
		_notice_left -= delta
		lines = _notice_lines
	else:
		var faced := _faced_name()
		if not faced.is_empty():
			lines = PackedStringArray([faced.text])
			anchor = faced.x
		elif _entry_left > 0.0:
			_entry_left -= delta
			lines = _entry_lines
			heading = true
	_status.visible = not lines.is_empty()
	if not _status.visible:
		_status_shown = ""
		return
	var shown := "%s|%d|%s" % ["\n".join(lines), int(anchor), heading]
	if shown != _status_shown:
		_status_shown = shown
		_layout_status(lines, anchor, heading)


## {text, x} of the link or the board in front of the player, x being the middle of the tile (or the screen for a door in a side
## wall); empty when there is none.
func _faced_name() -> Dictionary:
	if _overworld == null or not is_instance_valid(_overworld) or _overworld.room == null:
		return {}
	var at := _overworld.tile + _overworld.facing
	var door := _overworld.facing_door()
	if not door.is_empty():
		var in_side_wall := not _overworld.room.scrolls() and (at.x == 0 or at.x == _overworld.room.cols - 1)
		return {"text": RoomData.door_label(door), "x": Game.VIEW_SIZE.x / 2.0 if in_side_wall else _overworld.view_x(at.x)}
	var key := RoomData.object_label_key(_overworld.facing_object())
	if not key.is_empty():
		return {"text": Loc.text(key), "x": _overworld.view_x(at.x)}
	return {}


## Sizes the plate to the text (a whole number of 8 px pieces, the text in the middle), puts it on its wall row and sets the lines.
func _layout_status(lines: PackedStringArray, anchor: float, heading: bool) -> void:
	var text_width := 0.0
	for i in _status_lines.size():
		var label := _status_lines[i]
		label.visible = i < lines.size()
		if label.visible:
			label.text = lines[i]
			label.reset_size()
			text_width = maxf(text_width, label.get_combined_minimum_size().x)
			label.add_theme_color_override(&"font_color", Palette.GOLD if heading and i == 0 else Palette.PAPER)
	var width := maxi(ceili((text_width + STATUS_PAD * 2.0) / PIECE_WIDTH), 3) * PIECE_WIDTH
	var y := ROOM_TOP if _status_on_top else ROOM_TOP + ROOM_HEIGHT - BAND_SIZE.y
	_status.position = Vector2(clampf(roundf(anchor - width / 2.0), 0.0, Game.VIEW_SIZE.x - width), y)
	_status.size = Vector2(width, BAND_SIZE.y)
	_status_pieces[0].position.x = 0.0
	_status_pieces[1].position.x = PIECE_WIDTH
	_status_pieces[1].size.x = width - 2.0 * PIECE_WIDTH
	_status_pieces[2].position.x = width - PIECE_WIDTH
	for piece in _status_pieces:
		piece.flip_v = not _status_on_top
	_status_rim.position.y = 0.0 if _status_on_top else 1.0
	var rim := 0.0 if _status_on_top else 1.0
	# One line sits in the middle of the plate, two fill its two 8 px rows as they do in the band.
	var first := 0.0 if lines.size() > 1 else 4.0
	var left := floorf((width - text_width) / 2.0)
	for i in lines.size():
		_status_lines[i].position = Vector2(left, rim + first + i * 8.0 - TEXT_RISE)


func _refresh() -> void:
	if _likes == null:
		return
	var max_hp := Profile.max_hp
	_hp_bar.value = clampf(float(Profile.hp) / float(max_hp), 0.0, 1.0)
	_hp_numbers.text = Loc.text("ui_hud_invincible") if Profile.has_flag(Profile.FLAG_INVINCIBLE) else "%d/%d" % [Profile.hp, max_hp]
	_likes.text = str(Profile.likes)
	_points.text = Loc.text("ui_points", {"points": Profile.points})
	_rank_label.text = Profile.rank_name()


func _build() -> void:
	_band = Control.new()
	_band.size = Vector2(BAND_SIZE)
	_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_band)
	_build_band()
	_content = Control.new()
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_band.add_child(_content)
	_content.add_child(_label("ui_hud_hp", Vector2(2, -TEXT_RISE)))
	_hp_bar = HpBar.new()  # the battle's bar: its frame is 50 x 6, drawn from the bar's own left edge
	_hp_bar.cells = BAR_CELLS
	_hp_bar.position = Vector2(BAR_X, 2)
	_content.add_child(_hp_bar)
	_hp_numbers = _label("", Vector2(BAR_X + BAR_CELLS * HpBar.CELL + 6, -TEXT_RISE))
	_content.add_child(_hp_numbers)
	_like_icon_node = TextureRect.new()
	_like_icon_node.texture = _like_icon()
	_like_icon_node.position = Vector2(2, 8)
	_like_icon_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(_like_icon_node)
	_likes = _label("", Vector2(12, 8 - TEXT_RISE))
	_content.add_child(_likes)
	_points = _label("", Vector2(48, 8 - TEXT_RISE))
	_content.add_child(_points)
	_rank_label = _label("", Vector2(48, 8 - TEXT_RISE))
	_rank_label.add_theme_color_override(&"font_color", Palette.GOLD)
	_rank_label.visible = false
	_content.add_child(_rank_label)
	_toast = _label("ui_save_toast", Vector2.ZERO)
	_toast.visible = false
	_band.add_child(_toast)

	_build_status()

	_banner = _panel(Rect2((Game.VIEW_SIZE.x - BANNER_WIDTH_MIN) / 2.0, 56, BANNER_WIDTH_MIN, 48))
	_banner.visible = false
	add_child(_banner)
	_banner_title = _centered_label(Palette.GOLD)
	_banner_body = _centered_label(Palette.PAPER)
	_banner_perk = _centered_label(Palette.LIME)
	_banner_next = _centered_label(Palette.MIST)


## The band's cap, middles and cap as textures (the rim is in them), in a row along the band's top.
func _build_band() -> void:
	var names: Array[String] = ["cap_l"]
	for i in BAND_MIDDLES:
		names.append("mid")
	names.append("cap_r")
	for i in names.size():
		var piece := TextureRect.new()
		piece.texture = load(BAND_PIECE_PATH % names[i])
		piece.position = Vector2(i * piece.texture.get_width(), 0)
		piece.size = piece.texture.get_size()
		piece.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_band.add_child(piece)
		_band_pieces.append(piece)


## The status bar: the band's cap, one tiled middle and cap, and two lines of text. It is sized and placed when it shows something.
func _build_status() -> void:
	_status = Control.new()
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status.visible = false
	add_child(_status)
	for part in ["cap_l", "mid", "cap_r"]:
		var piece := TextureRect.new()
		piece.texture = load(BAND_PIECE_PATH % part)
		piece.stretch_mode = TextureRect.STRETCH_TILE
		piece.size = piece.texture.get_size()
		piece.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_status.add_child(piece)
		_status_pieces.append(piece)
	# The right cap has a rim up its edge; the left one has the screen's edge beside it in the band, so the plate adds its own.
	_status_rim = _rect(Rect2(0, 0, 1, BAND_SIZE.y - 1), Palette.MIST)
	_status.add_child(_status_rim)
	for i in 2:
		var line := _label("", Vector2.ZERO)
		_status.add_child(line)
		_status_lines.append(line)


func _label(key: String, at: Vector2) -> Label:
	var label := Label.new()
	label.text = Loc.text(key) if not key.is_empty() else ""
	label.position = at
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## A label of the rank-up banner: as wide as the banner, centred, in a palette colour. The banner places and sizes it.
func _centered_label(color: Color) -> Label:
	var label := _label("", Vector2.ZERO)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", color)
	_banner.add_child(label)
	return label


func _rect(area: Rect2, color: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.position = area.position
	rect.size = area.size
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## A panel in the dialogue box's frame (the nine-slice with an 8 px border and an ink shadow).
func _panel(area: Rect2) -> Panel:
	var panel := Panel.new()
	panel.position = area.position
	panel.size = area.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", BattleArt.frame("box"))
	return panel


func _like_icon() -> Texture2D:
	if ResourceLoader.exists(LIKE_ICON_PATH):
		return load(LIKE_ICON_PATH)
	var image := Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	for y in LIKE_ICON_ROWS.size():
		for x in LIKE_ICON_ROWS[y].length():
			var digit := LIKE_ICON_ROWS[y][x]
			if digit != ".":
				image.set_pixel(x, y, Palette.ALL[digit.hex_to_int()])
	return ImageTexture.create_from_image(image)
