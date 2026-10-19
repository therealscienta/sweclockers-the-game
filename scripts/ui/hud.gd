# res://scripts/ui/hud.gd
class_name Hud
extends Control
## The overworld HUD (Art Bible section 7): a 160x16 band over a wall row with the HP bar and numbers, then the Likes icon,
## Likes and Points. It sits top left, or bottom left in a room whose top row has doors in the band's span (S2). It hides
## while a dialogue is open, and the rank-up banner waits for that too. Presentation only: it reads `Profile` and listens
## to its signals. A mode with its own screen (battle, stage) sets `enabled` to false.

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
const BAR_WIDTH := 48
const BAR_HEIGHT := 4
const BANNER_SIZE := Vector2i(192, 48)
const BANNER_SEC := 2.5
const TOAST_SEC := 1.0
const LIKE_ICON_PATH := "res://assets/ui/spr_ui_hud_like_icon.png"
## Placeholder for the 8x8 Likes icon until P-06 draws `hud_like` (palette hex digits: 0 ink, 9 orange, a gold).
const LIKE_ICON_ROWS: Array[String] = [
	"...00...", "..0aa0..", "..0aa0..", "000aaa00", "0aaaaaa0", "09aaaaa0", "09aaaa0.", ".00000..",
]

## False while a mode draws its own screen (the EncounterManager sets it for a battle or a stage).
var enabled := true

var _band: Control
var _content: Control  # the texts and bars; one pixel lower when the rim is on the band's top edge
var _band_style: StyleBoxFlat
var _hp_bar: ColorRect
var _hp_numbers: Label
var _likes: Label
var _points: Label
var _toast: Label
var _banner: Panel
var _banner_title: Label
var _banner_body: Label
var _banners: Array[int] = []  # ranks waiting for their banner
var _banner_left := 0.0
var _toast_left := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	Profile.likes_changed.connect(func(_likes_now: int, _delta: int) -> void: _refresh())
	Profile.points_changed.connect(func(_points_now: int, _delta: int) -> void: _refresh())
	Profile.hp_changed.connect(func(_hp_now: int, _max: int) -> void: _refresh())
	Profile.reset.connect(_refresh)
	Profile.standing_changed.connect(_refresh)  # the invincibility flag shows in the band
	Profile.rank_up.connect(_on_rank_up)
	Save.saved.connect(func() -> void: _toast_left = TOAST_SEC)
	_refresh()


## Follows an overworld: the band moves with the room.
func attach(overworld: Overworld) -> void:
	overworld.room_changed.connect(func(_id: String) -> void: place_for(overworld.room))
	if overworld.room != null:
		place_for(overworld.room)


## Top left unless a tile of the band's span in the top row is not wall; then bottom left. The rim only borders the side
## that faces the floor, so the two 8 px text rows keep the whole height.
func place_for(room: RoomData) -> void:
	var cols := BAND_SIZE.x / RoomData.TILE
	var top_clear := true
	for col in cols:
		top_clear = top_clear and room.glyph(Vector2i(col, 0)) == "#"
	var y := ROOM_TOP if top_clear else ROOM_TOP + ROOM_HEIGHT - BAND_SIZE.y
	_band.position = Vector2(0, y)
	_band_style.border_width_bottom = 1 if top_clear else 0
	_band_style.border_width_top = 0 if top_clear else 1
	_content.position.y = 0.0 if top_clear else 1.0
	_toast.position = Vector2(2, BAND_SIZE.y + 1 if top_clear else -9)


func _process(delta: float) -> void:
	visible = enabled and not Dialogue.active
	if not visible:
		return
	_toast_left = maxf(_toast_left - delta, 0.0)
	_toast.visible = _toast_left > 0.0
	if _banner_left > 0.0:
		_banner_left -= delta
		_banner.visible = _banner_left > 0.0
	elif not _banners.is_empty():
		var rank: int = _banners.pop_front()
		_banner_title.text = Loc.text("ui_rank_up_title")
		_banner_body.text = Loc.text("ui_rank_up_body", {"rank": Profile.rank_name(rank)})
		_banner_left = maxf(BANNER_SEC, Game.read_sec(_banner_title.text + " " + _banner_body.text))
		_banner.visible = true
		banner_shown.emit(rank)


func _on_rank_up(rank: int, _old_rank: int) -> void:
	_banners.append(rank)


func _refresh() -> void:
	if _likes == null:
		return
	var max_hp := Profile.max_hp
	var ratio := clampf(float(Profile.hp) / float(max_hp), 0.0, 1.0)
	var width := roundi(BAR_WIDTH * ratio)
	_hp_bar.size.x = float(maxi(width, 1) if Profile.hp > 0 else 0)
	_hp_bar.color = Palette.LIME if ratio > 0.5 else (Palette.GOLD if ratio > 0.25 else Palette.RED)
	_hp_numbers.text = Loc.text("ui_hud_invincible") if Profile.has_flag(Profile.FLAG_INVINCIBLE) else "%d/%d" % [Profile.hp, max_hp]
	_likes.text = str(Profile.likes)
	_points.text = Loc.text("ui_points", {"points": Profile.points})


func _build() -> void:
	_band = Control.new()
	_band.size = Vector2(BAND_SIZE)
	_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_band)
	_band_style = StyleBoxFlat.new()
	_band_style.bg_color = Palette.INK
	_band_style.border_color = Palette.MIST
	_band_style.border_width_right = 1
	_band_style.border_width_bottom = 1
	_band_style.anti_aliasing = false
	var panel := Panel.new()
	panel.size = Vector2(BAND_SIZE)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _band_style)
	_band.add_child(panel)
	_content = Control.new()
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_band.add_child(_content)
	_content.add_child(_label("ui_hud_hp", Vector2(2, -TEXT_RISE)))
	_content.add_child(_rect(Rect2(BAR_X, 2, BAR_WIDTH + 2, BAR_HEIGHT + 2), Palette.STEEL))
	_content.add_child(_rect(Rect2(BAR_X + 1, 3, BAR_WIDTH, BAR_HEIGHT), Palette.DUSK))
	_hp_bar = _rect(Rect2(BAR_X + 1, 3, BAR_WIDTH, BAR_HEIGHT), Palette.LIME)
	_content.add_child(_hp_bar)
	_hp_numbers = _label("", Vector2(BAR_X + BAR_WIDTH + 6, -TEXT_RISE))
	_content.add_child(_hp_numbers)
	var icon := TextureRect.new()
	icon.texture = _like_icon()
	icon.position = Vector2(2, 8)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(icon)
	_likes = _label("", Vector2(12, 8 - TEXT_RISE))
	_content.add_child(_likes)
	_points = _label("", Vector2(48, 8 - TEXT_RISE))
	_content.add_child(_points)
	_toast = _label("ui_save_toast", Vector2.ZERO)
	_toast.visible = false
	_band.add_child(_toast)

	_banner = _panel(Rect2((320 - BANNER_SIZE.x) / 2.0, 56, BANNER_SIZE.x, BANNER_SIZE.y), Palette.DUSK, Palette.MIST)
	_banner.visible = false
	add_child(_banner)
	_banner_title = _label("", Vector2(0, 8 - TEXT_RISE))
	_banner_title.size.x = BANNER_SIZE.x
	_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_title.add_theme_color_override("font_color", Palette.GOLD)
	_banner.add_child(_banner_title)
	_banner_body = _label("", Vector2(0, 20 - TEXT_RISE))
	_banner_body.size.x = BANNER_SIZE.x
	_banner_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_child(_banner_body)


func _label(key: String, at: Vector2) -> Label:
	var label := Label.new()
	label.text = Loc.text(key) if not key.is_empty() else ""
	label.position = at
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _rect(area: Rect2, color: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.position = area.position
	rect.size = area.size
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## A flat panel: fill colour with a 1 px rim, as the dialogue box does it (StyleBoxFlat, no smoothing).
func _panel(area: Rect2, fill: Color, rim: Color) -> Panel:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_border_width_all(1)
	style.border_color = rim
	style.anti_aliasing = false
	var panel := Panel.new()
	panel.position = area.position
	panel.size = area.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", style)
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
