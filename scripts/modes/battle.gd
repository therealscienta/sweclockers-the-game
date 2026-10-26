# res://scripts/modes/battle.gd
class_name Battle
extends Control
## S5: the turn-based battle mode (docs/GDD-systems.md section 4, docs/GDD-tech.md section 15). The EncounterManager adds
## this scene to ModeHost, calls `begin(ctx)` and takes the result from `finished(result)`; the battle never touches `Profile`.
## `BattleRules` decides everything; this node shows it: the plates, the two portraits, the message box that types each event,
## the menu and the result screen. Layout is Art Bible section 7 (message box lower left, menu lower right, enemy top right,
## mascot lower left), with the message box narrow: text wraps at 17 columns and a long event is split into pages.
##
## Debug keys of the context (the S12 shortcuts and the checks use them): `seed` (a fixed dice seed), `fast` (no typing and no
## waiting). `choose()` answers the menu from code.

signal finished(result: Dictionary)
## Each event as it starts to play (`{key, keys, text, fx, view, ...}`, see `BattleRules`): the hook for the sound effects (S10).
signal event_played(event: Dictionary)
## A sound of the menus for the audio manager (S10): the name of a file of assets/audio/sfx (as the stage's `sfx`).
signal sfx(sound: StringName)
## A track that plays once, for the audio manager (S10): `victory` when the result screen of a won fight opens.
signal jingle(id: StringName)
signal _chosen(pick: Dictionary)
signal _line_done
signal _result_closed

enum State { INTRO, MENU, ITEMS, PLAYING, RESULT, DONE, SPECIALS }

const MENU_ACTIONS: Array[String] = ["attack", "defend", "special", "item", "flee"]
const MENU_KEYS: Array[String] = ["battle_menu_attack", "battle_menu_defend", "battle_menu_special", "battle_menu_item", "battle_menu_flee"]
const DESC_KEYS: Array[String] = ["battle_desc_attack", "battle_desc_defend", "battle_desc_special", "battle_desc_item", "battle_desc_flee"]
## Art Bible section 7 puts every label's caps this far below the top of a Label (see Hud.TEXT_RISE).
const TEXT_RISE := 3
const ENEMY_PLATE := Rect2(4, 4, 144, 46)
const PLAYER_PLATE := Rect2(172, 66, 144, 46)  ## its right edge is the menu box's (316)
const MESSAGE_BOX := Rect2(4, 116, 154, 64)
const MENU_BOX := Rect2(162, 116, 154, 64)
## The battle sprites are 64x64 (Art Bible section 2). A cell's top left. The mascot's feet are on row 100, so the oval
## under them clears the message box's name tab (it starts at y 102) and his head, at most 51 rows tall, clears the enemy's
## plate (it ends at y 49). The enemy's feet are on row 60, so its oval clears the mascot's plate (it starts at y 66); its
## cell starts 3 px above the screen, which a sprite of up to 60 rows never reaches. A strip of the old 32x32 size is drawn
## on the same feet, centred.
const SPRITE := 64
const ENEMY_POS := Vector2(216, -3)
const PLAYER_POS := Vector2(32, 37)
## Spambotten's 16x16 copies, around the enemy.
const COPY_SPOTS: Array[Vector2] = [Vector2(196, 6), Vector2(190, 36), Vector2(296, 26)]
## The oval under each pair of feet (the backdrops have no plinths): half width and half height.
const SHADOW_HALF := Vector2i(24, 4)
## Where the numbers and badges of an event float, from the middle of a sprite's cell.
const ENEMY_NUMBER := Vector2(26, -14)
const ENEMY_AWARD := Vector2(-52, -26)
const PLAYER_NUMBER := Vector2(26, -8)
const PLAYER_AWARD := Vector2(28, -22)
## The intent marker (8x8), from the enemy cell's top left: above the head, a little right of the middle.
const MARKER_AT := Vector2(42, 3)
const BOSS_MARKER_AT := Vector2(66, 8)  ## a boss fills its 64x64 cell, so the "!" stands beside its head
## The plates' status rows: the enemy's third line, and the mascot's first line after his name. A status icon is 8x8 and
## sits one pixel above its line's baseline, like the FOCUS pips.
const ENEMY_STATUS_AT := Vector2(8, 28)
const PLAYER_STATUS_AT := Vector2(104, 8)
const STATUS_ICON := 8
const GAUGE_CELLS := 9  ## the most cells a gauge has: GrillForce's cap and eight heat cells
const GAUGE_GAP := 4  ## between the gauge and the words after it
const STATUS_ICON_LIFT := 1
const PLAYER_STATUSES: Array[String] = ["tilt", "lagg"]
const TEXT_WIDTH := 136
const PAGE_LINES := 4
const PAGE_HEIGHT := PAGE_LINES * 10 + 3  ## a line is 10 px with its spacing; the last one needs 3 more for its descenders and shadow, or clip_text cuts them (g reads as q)
const ROW := 9
const CPS := 60.0  ## typing speed, faster than the dialogue's DIALOGUE_CPS because btn_a, not a timer, moves the text on
const BLINK_SEC := 0.4  ## the arrow that says "press btn_a" (as in the dialogue box)
const BAR_SEC := 0.35
const PIPS := 6

var state: State = State.INTRO
var rules: BattleRules
var cursor := 0

var _ctx: Dictionary = {}
var _fast := false
var _typing := false
var _revealed := 0.0
var _waiting := false  ## the page is fully typed and waits for btn_a
var _flee_hold := 0.0
var _b_released := false
var _items: Array[Dictionary] = []
var _item_cursor := 0
var _special_cursor := 0
var _tick := 0.0
var _enemy_id := ""
var _won := false

## The picture of the fight (backdrop, shadows, both sprites, the enemy's copies, the marker and the effects): the screen shake
## moves it and leaves the plates, the message box and the menu where they are, so the text stays readable.
var _scene: Control
var _shake := Shake.new()
var _backdrop: TextureRect
var _dim: TextureRect  ## the dither over the backdrop on a boss's later pages (`BattleArt.page_dim`)
var _page_shown := 0  ## the boss page the backdrop shows, 0 until a boss page is read
var _enemy: TextureRect
var _enemy_idle: AtlasTexture
var _idle_atlas: AtlasTexture  ## the enemy's idle strip, which `_enemy_idle` is again when a boss leaves a pose
var _enemy_pose := "idle"  ## the boss pose on screen (docs/GDD-bosses.md section 7)
var _enemy_size := SPRITE  ## the side of a frame of the enemy's strip (64, or 32 for an old strip)
var _enemy_home := ENEMY_POS  ## where the enemy's sprite stands: its cell's top left, moved so a smaller strip keeps its feet
var _player: TextureRect
var _player_idle: AtlasTexture
var _player_size := SPRITE
var _player_home := PLAYER_POS
var _marker: TextureRect
var _marker_atlas: AtlasTexture
var _copies: Array[TextureRect] = []
var _enemy_name: Label
var _enemy_level: Label
var _enemy_bar: HpBar
var _enemy_status: Label
var _enemy_status_icon: TextureRect
var _gauge_cells: Array[TextureRect] = []  ## a boss's gauge, in the status row in front of its words
var _player_status: Label
var _player_status_icons: Array[TextureRect] = []
var _player_bar: HpBar
var _player_numbers: Label
var _pips: Array[TextureRect] = []
var _message_box: Panel
var _message: Label
var _more: Label
var _measure: Label
var _speaker_tab: Panel
var _speaker: Label
var _menu_box: Panel
var _menu_rows: Array[Label] = []
var _menu_cursor: TextureRect
var _cursor_atlas: AtlasTexture
var _flee_fill: ColorRect
var _fx: Control
var _result_panel: Panel
var _result_lines: Control
var _result_more: Label


func begin(ctx: Dictionary) -> void:
	_ctx = ctx
	_fast = bool(ctx.get("fast", false))
	_enemy_id = String(ctx.get("enemy_id", "troll_bait"))
	rules = BattleRules.new()
	rules.setup(ctx)
	if ctx.has("seed"):
		rules.rng.seed = int(ctx.seed)
	_build()
	_apply_view(rules.view(), false)
	_run()


## Answers the menu as if the player had chosen: `action` is "attack", "defend", "special", "item" (with `item_index` in
## `rules.usable_items()`) or "flee". Ignored unless the menu is open.
func choose(action: String, item_index := -1) -> void:
	if state == State.MENU or state == State.ITEMS:
		_chosen.emit({"action": action, "item": item_index})


# ---- the flow ----

func _run() -> void:
	await _wait(0.15)
	for event in rules.intro_events():
		await _play_event(event)
	while rules.outcome.is_empty():
		var intent := rules.begin_round()
		_marker.visible = bool(intent.special)
		_open_menu(intent)
		var pick: Dictionary = await _chosen
		state = State.PLAYING
		_menu_box.visible = false
		_message_box.visible = true
		_marker.visible = false
		if rules.boss != null:
			_set_enemy_pose(rules.boss.pose())
		var events := rules.play_round(String(pick.action), int(pick.item))
		if events.size() == 1 and events[0].fx == "refused":
			await _play_event(events[0])
			continue
		for event in events:
			await _play_event(event)
	await _show_result()
	state = State.DONE
	finished.emit(rules.result())


func _open_menu(intent: Dictionary) -> void:
	print("[S5] menu round %d hp %d/%d enemy %d/%d focus %d" % [rules.round_no, rules.hp, rules.max_hp, rules.e_hp, rules.e_max_hp, rules.focus])
	state = State.MENU
	cursor = 0
	_flee_hold = 0.0
	_b_released = not Input.is_action_pressed(&"btn_b")
	_menu_box.visible = true
	_message_box.visible = true
	_speaker_tab.visible = false
	if rules.boss != null:  # the boss's state changed with the new round (its status line, its pose)
		_apply_view(rules.view(), false)
		_set_enemy_pose(String(intent.get("pose", "idle")))
	_show_text(String(intent.text) if intent.special or not rules.blocked.is_empty() or bool(intent.get("show", false)) else Loc.text("battle_prompt"))
	_refresh_menu()


func _play_event(event: Dictionary) -> void:
	event_played.emit(event)
	_apply_fx(event)
	_apply_view(event.view, true)
	await _say(String(event.text), String(event.get("speaker", "")))


func _show_result() -> void:
	state = State.RESULT
	print("[S5] result screen ", rules.outcome)
	_message_box.visible = false
	_menu_box.visible = false
	_speaker_tab.visible = false
	var result := rules.result()
	_build_result(result)
	_result_panel.visible = true
	if rules.outcome == "win":
		jingle.emit(&"victory")
	if _fast:
		await get_tree().process_frame
	else:
		await _result_closed
	_result_panel.visible = false


# ---- the Konami cheat (S12, docs/GDD-tech.md section 17) ----

## The cheat waits for a menu: while a round's events play, the rules have already decided the round.
func cheat_ready() -> bool:
	return state == State.MENU and rules != null and rules.outcome.is_empty()


## The cheat filled HP and turned invincibility on or off.
func cheat_applied(invincible: bool) -> void:
	rules.invincible = invincible
	rules.hp = rules.max_hp
	_apply_view(rules.view(), false)


## The mascot's middle on screen (his 64x64 cell), for the flash.
func cheat_spot() -> Vector2:
	return _player_center()


# ---- text ----

## Types `text` into the message box page by page. A page stays up until btn_a closes it (the first press shows the rest
## of a page that is still typing), so nothing goes by faster than the player reads. `fast` shows and closes it at once.
func _say(text: String, speaker := "") -> void:
	_speaker_tab.visible = not speaker.is_empty()
	if not speaker.is_empty():
		_fit_speaker(speaker)
	for page in _pages(text):
		_message.text = page
		_message.visible_characters = 0 if not _fast else -1
		_revealed = 0.0 if not _fast else 100000.0
		_waiting = false
		_typing = true
		await _line_done


## The name tab over the message box, as wide as the name. A long name (GrillForce Ugn 9000) pulls it left until it clears the mascot's plate.
func _fit_speaker(speaker: String) -> void:
	_speaker.text = speaker
	var width := _speaker.get_minimum_size().x + 16.0
	_speaker_tab.size = Vector2(width, 16)
	_speaker_tab.position.x = minf(MESSAGE_BOX.position.x + 4.0, PLAYER_PLATE.position.x - 2.0 - width)


## `text` split on its own line breaks into pages of at most PAGE_LINES wrapped lines.
func _pages(text: String) -> Array[String]:
	var pages: Array[String] = []
	var page: Array[String] = []
	var used := 0
	for paragraph in text.split("\n"):
		for line in _fit(paragraph):
			var count := _line_count(line)
			if used + count > PAGE_LINES and not page.is_empty():
				pages.append("\n".join(page))
				page = []
				used = 0
			page.append(line)
			used += count
	pages.append("\n".join(page))
	return pages


func _line_count(text: String) -> int:
	_measure.text = text
	return maxi(_measure.get_line_count(), 1)


## `paragraph` as pieces of at most PAGE_LINES wrapped lines each, cut between words (a text that fits comes back whole).
func _fit(paragraph: String) -> Array[String]:
	var pieces: Array[String] = []
	if _line_count(paragraph) <= PAGE_LINES:
		pieces.append(paragraph)
		return pieces
	var current := ""
	for word in paragraph.split(" "):
		var next := word if current.is_empty() else current + " " + word
		if _line_count(next) > PAGE_LINES and not current.is_empty():
			pieces.append(current)
			current = word
		else:
			current = next
	pieces.append(current)
	return pieces


## Shows `text` in the message box at once (the menu's prompt and help).
func _show_text(text: String) -> void:
	_typing = false
	_message.text = text
	_message.visible_characters = -1


func _wait(seconds: float) -> void:
	if _fast:
		await get_tree().process_frame
	else:
		await get_tree().create_timer(seconds, false).timeout


## btn_a on a page: shows the rest of it while it types, closes it once it is all there.
func _advance_text() -> void:
	if not _typing:
		return
	if _waiting:
		_typing = false
		_waiting = false
		_more.visible = false
		_line_done.emit()
	else:
		_revealed = _message.get_total_character_count()
		_message.visible_characters = -1
		_waiting = true


func _process(delta: float) -> void:
	_tick += delta
	_shake.tick(delta)
	if _scene != null:
		_scene.position = Vector2(_shake.offset())
	_animate_idle()
	if _typing and not _waiting:
		var total := _message.get_total_character_count()
		if _revealed < total:
			_revealed += delta * CPS
			_message.visible_characters = mini(int(_revealed), total)
		elif _fast:
			_typing = false
			_line_done.emit()
		else:
			_waiting = true
	if _more != null:
		_more.visible = _waiting and fmod(_tick, BLINK_SEC * 2.0) < BLINK_SEC
	if state == State.MENU:
		_update_flee(delta)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	match state:
		State.MENU:
			_menu_input(event)
		State.ITEMS:
			_items_input(event)
		State.SPECIALS:
			_specials_input(event)
		State.PLAYING, State.INTRO:
			if event.is_action_pressed(&"btn_a"):
				get_viewport().set_input_as_handled()
				_advance_text()
		State.RESULT:
			if event.is_action_pressed(&"btn_a"):
				get_viewport().set_input_as_handled()
				_result_closed.emit()


# ---- the menu ----

func _menu_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"btn_down"):
		cursor = posmod(cursor + 1, MENU_ACTIONS.size())
		_refresh_menu(true)
		sfx.emit(&"menu_move")
	elif event.is_action_pressed(&"btn_up"):
		cursor = posmod(cursor - 1, MENU_ACTIONS.size())
		_refresh_menu(true)
		sfx.emit(&"menu_move")
	elif event.is_action_pressed(&"btn_a"):
		get_viewport().set_input_as_handled()
		var action := MENU_ACTIONS[cursor]
		if action == "flee":
			_show_text(Loc.text("boss_no_flee" if rules.boss != null else _desc_key(cursor)))  # fleeing is a hold, not a press
		elif action == "item":
			sfx.emit(&"menu_select")
			_open_items()
		elif action == "special" and rules.specials.size() > 1:  # a boss has taught a second one: the row is a list
			sfx.emit(&"menu_select")
			_open_specials()
		else:
			sfx.emit(&"menu_select")
			_chosen.emit({"action": action, "item": -1})


func _refresh_menu(show_help := false) -> void:
	for i in MENU_ACTIONS.size():
		var label := _menu_rows[i]
		var blocked := rules.menu_blocked(MENU_ACTIONS[i])
		var electrified := _marked(i)
		var title := Loc.text("battle_menu_specials" if MENU_ACTIONS[i] == "special" and rules.specials.size() > 1 else MENU_KEYS[i])
		label.text = Loc.text("battle_status_blocked") if blocked else title + (" *" if electrified else "")
		label.add_theme_color_override(&"font_color", Palette.RED if blocked else (Palette.GOLD if electrified else Palette.PAPER))
	_menu_cursor.position = Vector2(MENU_BOX.position.x + 8, MENU_BOX.position.y + 8 + cursor * ROW)
	if show_help:
		if rules.boss != null and MENU_ACTIONS[cursor] == "flee":
			_show_text(Loc.text("boss_no_flee"))
		elif _marked(cursor):  # the gold star means danger or a go by boss, so the row says which (the intent line is gone by now)
			var mark := rules.boss.mark_help()
			_show_text(Loc.text(String(mark.key), mark.vars))
		elif MENU_ACTIONS[cursor] == "special" and rules.specials.size() > 1:
			_show_text(Loc.text("battle_desc_specials"))
		elif MENU_ACTIONS[cursor] == "item" and rules.quick_ready():  # Snabbsvar (V14): the first Item takes no turn
			_show_text(Loc.text("battle_desc_item_quick"))
		else:
			_show_text(Loc.text(_desc_key(cursor), {"n": Game.const_int("B_FOCUS_GAIN_DEFEND") if cursor == 1 else Game.const_int("B_SPECIAL_COST")}))


## The row is shown in gold with a star: Glödvolt's lanes, a charged Källhänvisning (V12).
func _marked(i: int) -> bool:
	return rules.boss != null and not rules.menu_blocked(MENU_ACTIONS[i]) and rules.boss.marks().has(MENU_ACTIONS[i])


## The help line of a menu row. A touch pad has no X to hold, so Flee says B there (`battle_desc_flee_touch`).
func _desc_key(i: int) -> String:
	return (DESC_KEYS[i] + "_touch") if Game.touch and MENU_ACTIONS[i] == "flee" else DESC_KEYS[i]


## Hold btn_b anywhere in the menu, or btn_a on "Lämna tråden", for B_FLEE_HOLD_SEC to try to leave.
func _update_flee(delta: float) -> void:
	if not Input.is_action_pressed(&"btn_b"):
		_b_released = true
	var holding := (Input.is_action_pressed(&"btn_b") and _b_released) or (cursor == MENU_ACTIONS.size() - 1 and Input.is_action_pressed(&"btn_a"))
	_flee_hold = _flee_hold + delta if holding else 0.0
	var share := clampf(_flee_hold / Game.const_float("B_FLEE_HOLD_SEC"), 0.0, 1.0)
	_flee_fill.size.x = float(roundi((MENU_BOX.size.x - 16.0) * share))
	if share >= 1.0:
		_flee_hold = 0.0
		_chosen.emit({"action": "flee", "item": -1})


func _open_items() -> void:
	_items = rules.usable_items()
	if _items.is_empty():
		_chosen.emit({"action": "item", "item": -1})  # play_round answers with the "no items" line
		return
	state = State.ITEMS
	_item_cursor = 0
	_refresh_items()


func _items_input(event: InputEvent) -> void:
	var count := _items.size() + 1  # the items and "Tillbaka"
	if event.is_action_pressed(&"btn_down"):
		_item_cursor = posmod(_item_cursor + 1, count)
		_refresh_items()
		sfx.emit(&"menu_move")
	elif event.is_action_pressed(&"btn_up"):
		_item_cursor = posmod(_item_cursor - 1, count)
		_refresh_items()
		sfx.emit(&"menu_move")
	elif event.is_action_pressed(&"btn_b"):
		sfx.emit(&"menu_move")
		_close_items()
	elif event.is_action_pressed(&"btn_a"):
		get_viewport().set_input_as_handled()
		if _item_cursor == _items.size():
			sfx.emit(&"menu_move")
			_close_items()
		else:
			sfx.emit(&"menu_select")
			_chosen.emit({"action": "item", "item": _item_cursor})


func _close_items() -> void:
	state = State.MENU
	_b_released = false
	_refresh_menu(true)


## The item list takes the menu's rows: the items scroll in a window of five rows, the last row is "Tillbaka".
func _refresh_items() -> void:
	var total := _items.size() + 1
	var first := clampi(_item_cursor - (MENU_ACTIONS.size() - 1), 0, maxi(total - MENU_ACTIONS.size(), 0))
	for i in MENU_ACTIONS.size():
		var at := first + i
		var label := _menu_rows[i]
		label.add_theme_color_override(&"font_color", Palette.PAPER)
		if at >= total:
			label.text = ""
		elif at == _items.size():
			label.text = Loc.text("battle_item_back")
		else:
			label.text = "%s ×%d" % [_items[at].name, _items[at].qty]
	_menu_cursor.position = Vector2(MENU_BOX.position.x + 8, MENU_BOX.position.y + 8 + (_item_cursor - first) * ROW)
	# The box is four lines of 17 columns: an item's help fills it, so the header shows only on "Tillbaka".
	var help := Loc.text("battle_item_header")
	if _item_cursor < _items.size():
		var key := "item_%s_desc" % _items[_item_cursor].item_id
		help = Loc.text(key) if Loc.has(key) else help
	_show_text(help)


# ---- the Specials list (V13) ----

func _open_specials() -> void:
	state = State.SPECIALS
	_special_cursor = 0
	_refresh_specials()


func _specials_input(event: InputEvent) -> void:
	var count := rules.specials.size() + 1  # the Specials and "Tillbaka"
	if event.is_action_pressed(&"btn_down"):
		_special_cursor = posmod(_special_cursor + 1, count)
		_refresh_specials()
		sfx.emit(&"menu_move")
	elif event.is_action_pressed(&"btn_up"):
		_special_cursor = posmod(_special_cursor - 1, count)
		_refresh_specials()
		sfx.emit(&"menu_move")
	elif event.is_action_pressed(&"btn_b"):
		sfx.emit(&"menu_move")
		_close_specials()
	elif event.is_action_pressed(&"btn_a"):
		get_viewport().set_input_as_handled()
		if _special_cursor == rules.specials.size():
			sfx.emit(&"menu_move")
			_close_specials()
		else:
			sfx.emit(&"menu_select")
			_chosen.emit({"action": "special", "item": _special_cursor})


func _close_specials() -> void:
	state = State.MENU
	_b_released = false
	_refresh_menu(true)


## The Specials take the menu's rows, one each with its FOCUS cost, and "Tillbaka" last; a row the player cannot pay for or that
## Besserwissern has blocked is dimmed or red, and the help line of the row under the cursor types into the message box.
func _refresh_specials() -> void:
	for i in MENU_ACTIONS.size():
		var label := _menu_rows[i]
		if i < rules.specials.size():
			var id := rules.specials[i]
			label.text = "%s %d" % [rules.special_name(id), rules.special_cost(id)]
			label.add_theme_color_override(&"font_color", Palette.RED if rules.special_blocked(id) else (Palette.PAPER if rules.focus >= rules.special_cost(id) else Palette.STEEL))
		elif i == rules.specials.size():
			label.text = Loc.text("battle_item_back")
			label.add_theme_color_override(&"font_color", Palette.PAPER)
		else:
			label.text = ""
	_menu_cursor.position = Vector2(MENU_BOX.position.x + 8, MENU_BOX.position.y + 8 + _special_cursor * ROW)
	var help := Loc.text("battle_special_header")
	if _special_cursor < rules.specials.size():
		var id := rules.specials[_special_cursor]
		help = Loc.text("battle_special_%s_desc" % id, {"n": rules.special_cost(id)})
	_show_text(help)


# ---- the view ----

## Shows the numbers of one event: HP bars (they run down over BAR_SEC), FOCUS pips, status lines, Spambotten's copies.
func _apply_view(view: Dictionary, animate: bool) -> void:
	_tween_bar(_enemy_bar, float(view.e_hp) / float(view.e_max_hp), animate)
	_tween_bar(_player_bar, float(view.hp) / float(view.max_hp), animate)
	_player_numbers.text = "%d/%d" % [view.hp, view.max_hp]
	for i in PIPS:
		_pips[i].texture = BattleArt.pip(i < int(view.focus))
	var player_up: Array[String] = []
	for id in PLAYER_STATUSES:
		if int(view[id]) > 0:
			player_up.append(id)
	_show_player_statuses(player_up)
	var status := ""
	var status_icon := ""
	var enemy_up := int(view.e_hp) > 0  # a beaten enemy keeps none of its tricks on the result screen
	var boss: Dictionary = view.boss
	if not boss.is_empty():
		_enemy_level.text = String(boss.tag)
		_show_page(int(boss.page))
	if enemy_up and not boss.is_empty():
		status = String(boss.status)
		status_icon = String(boss.icon)
		_set_enemy_pose(String(boss.pose))
	elif enemy_up:
		if int(view.copies) > 0:
			status = Loc.text("battle_hud_copies", {"count": view.copies})
		elif int(view.stacks) > 0:
			status = "%s ×%d" % [Loc.text("battle_status_klock"), view.stacks]
			status_icon = "overclocked"
		elif int(view.reflect) > 0:
			status = Loc.text("battle_status_reflect")
			status_icon = "reflect"
		elif not String(view.blocked).is_empty():
			status = Loc.text("battle_status_blocked")
			status_icon = "blocked"
	_enemy_status.text = status
	# A boss's gauge leads the row, then the icon, then the words: each moves right to make room. Without the part drawn the text keeps its place.
	var lead := _show_gauge(boss.gauge if enemy_up and not boss.is_empty() else {})
	var icon := BattleArt.status_icon(status_icon) if not status_icon.is_empty() else null
	_enemy_status_icon.texture = icon
	_enemy_status_icon.visible = icon != null
	_enemy_status_icon.position.x = ENEMY_STATUS_AT.x + lead
	_enemy_status.position.x = ENEMY_STATUS_AT.x + lead + (STATUS_ICON + 2 if icon != null else 0)
	for i in _copies.size():
		_copies[i].visible = enemy_up and i < int(view.copies)


## A boss's page `page` on the backdrop: its own picture when `bg_battle_<boss>_p<page>.png` is drawn, else the area's under the dither of
## `BattleArt.page_dim`. Nothing changes when the page is the one already shown.
func _show_page(page: int) -> void:
	if page == _page_shown:
		return
	_page_shown = page
	var own := BattleArt.page_backdrop(_enemy_id, page)
	_backdrop.texture = own if own != null else BattleArt.backdrop(String(_ctx.get("area", "S")))
	_dim.texture = BattleArt.page_dim(page, Game.const_int("BB_PAGE_DIM")) if own == null else null
	_dim.visible = _dim.texture != null


## Draws a boss's gauge (`BossRules.gauge()`) in the status row and returns the width it takes with its gap, 0 when there is none or a cell is not
## drawn yet.
func _show_gauge(gauge: Dictionary) -> float:
	var cells: Array[Texture2D] = []
	if not gauge.is_empty():
		var full := int(gauge.full)
		if String(gauge.kind) == "heat":
			cells.append(BattleArt.gauge_cell("cap"))
			for i in int(gauge.total):
				var id := "empty"
				if i < full:
					id = "throttle" if bool(gauge.throttle) else ("hot" if i >= int(gauge.hot_at) else "cool")
				cells.append(BattleArt.gauge_cell(id))
		else:
			for i in int(gauge.total):
				cells.append(BattleArt.gauge_cell("pip_full" if i < full else "pip_empty"))
	if cells.has(null) or cells.size() > _gauge_cells.size():
		cells.clear()
	for i in _gauge_cells.size():
		_gauge_cells[i].visible = i < cells.size()
		if i < cells.size():
			_gauge_cells[i].texture = cells[i]
	return 0.0 if cells.is_empty() else float(cells.size() * STATUS_ICON + GAUGE_GAP)


## The mascot's statuses (`tilt`, `lagg`) as a row of icons after his name: two words do not fit there, two icons do. When
## any of them is not drawn yet the row is the words, as before.
func _show_player_statuses(ids: Array[String]) -> void:
	var icons: Array[Texture2D] = []
	for id in ids:
		var icon := BattleArt.status_icon(id)
		if icon == null:
			break
		icons.append(icon)
	var as_icons := icons.size() == ids.size()
	for i in _player_status_icons.size():
		_player_status_icons[i].visible = as_icons and i < icons.size()
		if _player_status_icons[i].visible:
			_player_status_icons[i].texture = icons[i]
	var words: Array[String] = []
	if not as_icons:
		for id in ids:
			words.append(Loc.text("battle_status_%s" % id))
	_player_status.text = " ".join(words)


func _tween_bar(bar: HpBar, target: float, animate: bool) -> void:
	if not animate or _fast or is_equal_approx(bar.value, target):
		bar.value = target
		return
	var tween := create_tween()
	tween.tween_property(bar, "value", target, BAR_SEC)


## A boss on a pose (`telegraph`, `dazed` ...) shows that strip; `idle` or a pose it has none of shows the idle one again.
func _set_enemy_pose(pose: String) -> void:
	if pose == _enemy_pose or _enemy == null:
		return
	_enemy_pose = pose
	var strip: Texture2D = BattleArt.boss_pose(_enemy_id, pose) if pose != "idle" else null
	_enemy_idle = _idle_atlas if strip == null else _strip(strip)
	_enemy.texture = _enemy_idle


func _animate_idle() -> void:
	var frame := int(_tick / 0.5) % 2
	if _enemy_idle != null:
		var frames := maxi(int(_enemy_idle.atlas.get_width() / _enemy_size), 1)
		_enemy_idle.region = Rect2((frame % frames) * _enemy_size, 0, _enemy_size, _enemy_size)
	if _player_idle != null:
		_player_idle.region = Rect2((int(_tick / 0.5 + 1.0) % 2) * _player_size, 0, _player_size, _player_size)
	if _marker_atlas != null:
		_marker_atlas.region = Rect2(int(_tick / 0.25) % 2 * 8, 0, 8, 8)
	if _cursor_atlas != null:
		_cursor_atlas.region = Rect2(int(_tick / 0.4) % 2 * 8, 0, 8, 8)
	for i in _copies.size():
		_copies[i].position.y = COPY_SPOTS[i].y + (frame if i % 2 == 0 else 1 - frame)


# ---- effects ----

func _apply_fx(event: Dictionary) -> void:
	var dmg := int(event.get("dmg", 0))
	match String(event.fx):
		"player_hit", "player_special":
			_lunge(_player, Vector2(10, -4), BattleArt.player("attack"), _player_idle)
			_hurt(_enemy, BattleArt.foe(_enemy_id, true), _enemy_idle)
			_spark(_enemy_center())
			_popup("-%d" % dmg, _enemy_center() + ENEMY_NUMBER, Palette.PAPER)
			var crit := bool(event.get("crit", false))
			_jolt("B_CRIT" if crit or String(event.fx) == "player_special" else "B_HIT")
			if crit:
				_award_popup("toppklass", _enemy_center() + ENEMY_AWARD)
		"player_miss":
			_miss_popup(_enemy_center() + Vector2(-40, 0), false)
			_award_popup("missar", _enemy_center() + ENEMY_AWARD)
		"player_hit_back":
			_hurt(_player, BattleArt.player("hurt"), _player_idle)
			_popup("-%d" % dmg, _player_center() + PLAYER_NUMBER, Palette.RED)
			_jolt("B_HURT")
		"enemy_hit":
			_lunge(_enemy, Vector2(-10, 4), null, null)
			_hurt(_player, BattleArt.player("hurt"), _player_idle)
			_spark(_player_center())
			_popup("-%d" % dmg, _player_center() + PLAYER_NUMBER, Palette.RED)
			_jolt("B_HEAVY" if float(dmg) >= Game.const_float("FX_B_HEAVY_PCT") * float(rules.max_hp) else "B_HURT")
		"enemy_miss":
			_lunge(_enemy, Vector2(-10, 4), null, null)
			_miss_popup(_player_center() + Vector2(40, 0), true)
			_award_popup("missar", _player_center() + PLAYER_AWARD)
		"defend", "heal":
			if int(event.get("heal", 0)) > 0:
				_popup("+%d" % int(event.heal), _player_center() + PLAYER_NUMBER, Palette.LIME)
		"enemy_heal":
			_popup("+%d" % int(event.heal), _enemy_center() + ENEMY_NUMBER, Palette.LIME)
		"enemy_special":
			_blink(_enemy)
		"enemy_out":
			_poof()
			_jolt("B_OUT")
		"enemy_flee":
			var tween := create_tween()
			tween.tween_property(_enemy, "position:x", _enemy_home.x + 110.0, 0.4)
			tween.tween_callback(_enemy.hide)
		"flee_ok":
			var tween := create_tween()
			tween.tween_property(_player, "position:x", _player_home.x - 90.0, 0.35)
			tween.tween_callback(_player.hide)
		"player_out":
			_player.texture = BattleArt.player("hurt")
			_jolt("B_HEAVY")


## A screen shake of the sizes in `FX_<name>_PX` and `FX_<name>_SEC` (data/constants.csv), unless the fight is run in `fast`.
func _jolt(name: String) -> void:
	if _fast:
		return
	_shake.kick(Game.const_int("FX_%s_PX" % name), Game.const_float("FX_%s_SEC" % name))


func _enemy_center() -> Vector2:
	return _enemy_home + Vector2(_enemy_size, _enemy_size) / 2.0


func _player_center() -> Vector2:
	return _player_home + Vector2(_player_size, _player_size) / 2.0


## Where a cell's sprite stands: a frame smaller than SPRITE keeps the feet and the middle of the cell.
func _home(cell: Vector2, size: int) -> Vector2:
	return cell + Vector2((SPRITE - size) / 2, SPRITE - size)


## The sprite steps `offset` and back (and shows `pose` while it is out).
func _lunge(sprite: TextureRect, offset: Vector2, pose: Texture2D, idle: AtlasTexture) -> void:
	if _fast:
		return
	var home := _enemy_home if sprite == _enemy else _player_home
	if pose != null:
		sprite.texture = pose
	var tween := create_tween()
	tween.tween_property(sprite, "position", home + offset, 0.08)
	tween.tween_interval(0.08)
	tween.tween_property(sprite, "position", home, 0.08)
	tween.tween_callback(func() -> void:
		if idle != null:
			sprite.texture = idle)


## The hurt pose for 0.35 s with a shake.
func _hurt(sprite: TextureRect, pose: Texture2D, idle: AtlasTexture) -> void:
	if _fast:
		return
	var home := _enemy_home if sprite == _enemy else _player_home
	sprite.texture = pose
	HitFlash.play(sprite, Game.const_float("FX_HIT_FLASH_SEC"))
	var tween := create_tween()
	for dx in [2, -2, 2, -1, 0]:
		tween.tween_property(sprite, "position:x", home.x + dx, 0.05)
	tween.tween_interval(0.1)
	tween.tween_callback(func() -> void:
		if idle != null and sprite.visible:
			sprite.texture = idle)


func _blink(sprite: TextureRect) -> void:
	if _fast:
		return
	var tween := create_tween()
	for i in 2:
		tween.tween_property(sprite, "modulate:a", 0.3, 0.06)
		tween.tween_property(sprite, "modulate:a", 1.0, 0.06)


func _popup(text: String, at: Vector2, color: Color) -> void:
	if _fast:
		return
	var label := Label.new()
	label.text = text
	label.position = at - Vector2(0, TEXT_RISE)
	label.add_theme_color_override(&"font_color", color)
	_fx.add_child(label)
	var tween := create_tween()
	tween.tween_property(label, "position:y", label.position.y - 10.0, 0.6)
	tween.tween_callback(label.queue_free)


func _award_popup(tier: String, at: Vector2) -> void:
	if _fast:
		return
	var icon := TextureRect.new()
	icon.texture = BattleArt.award(tier)
	icon.position = at
	_fx.add_child(icon)
	var tween := create_tween()
	tween.tween_property(icon, "position:y", at.y - 8.0, 0.7)
	tween.tween_callback(icon.queue_free)


## P-06's hit spark (four 16x16 frames) over a portrait; nothing until it is drawn.
func _spark(center: Vector2) -> void:
	var strip := BattleArt.fx("hit_spark")
	if strip != null and not _fast:
		_strip_fx(strip, 4, center - Vector2(8, 8), 0.07)


## P-06's Missar målet popup (six 32x32 frames: an arrow flies past a bullseye) centred on `center`, beside the portrait it
## missed; `flip` sends the arrow from the right. Nothing until it is drawn.
func _miss_popup(center: Vector2, flip: bool) -> void:
	var strip := BattleArt.fx("miss_popup")
	if strip != null and not _fast:
		_strip_fx(strip, 6, center - Vector2(16, 16), 0.1, 32, flip)


## The enemy's exit: four poof puffs around the portrait while it fades. P-06's strip when drawn, mist squares until then.
func _poof() -> void:
	if _fast:
		_enemy.hide()
		return
	var strip := BattleArt.fx("poof")
	var center := _enemy_center()
	for spot in [Vector2(-18, -14), Vector2(18, -14), Vector2(-16, 14), Vector2(16, 14)]:
		if strip != null:
			_strip_fx(strip, 5, center + spot - Vector2(8, 8), 0.08)
		else:
			var puff := ColorRect.new()
			puff.color = Palette.MIST
			puff.size = Vector2(6, 6)
			puff.position = center + spot * 0.4
			_fx.add_child(puff)
			var tween := create_tween()
			tween.tween_property(puff, "position", center + spot * 1.6, 0.45)
			tween.tween_callback(puff.queue_free)
	var fade := create_tween()
	fade.tween_property(_enemy, "modulate:a", 0.0, 0.25)
	fade.tween_callback(_enemy.hide)


## Plays a strip of square frames (`size` px, 16 for most effects) once at `at`, `per_frame` seconds each, mirrored if `flip`.
func _strip_fx(strip: Texture2D, frames: int, at: Vector2, per_frame: float, size := 16, flip := false) -> void:
	var atlas := AtlasTexture.new()
	atlas.atlas = strip
	atlas.region = Rect2(0, 0, size, size)
	var rect := TextureRect.new()
	rect.texture = atlas
	rect.position = at
	rect.flip_h = flip
	_fx.add_child(rect)
	var tween := create_tween()
	for i in frames:
		tween.tween_callback(func() -> void: atlas.region = Rect2(i * size, 0, size, size))
		tween.tween_interval(per_frame)
	tween.tween_callback(rect.queue_free)


# ---- the result screen ----

func _build_result(result: Dictionary) -> void:
	for child in _result_lines.get_children():
		child.queue_free()
	var lines: Array[String] = []
	var tier := String(result.tier)
	var rewards := EncounterManager.rewards_for(_ctx, _ctx, result)
	match String(result.outcome):
		"clear":
			lines.append(Loc.text("boss_clear_header"))
			lines.append(Loc.text("battle_win_grade", {"grade": Loc.text("ui_award_%s" % tier)}))
			lines.append(Loc.text("battle_win_flavor_%s" % tier))
			if bool(result.first_clear):
				lines.append(Loc.plural("battle_win_likes", int(rewards.likes)))
				lines.append(Loc.text("battle_win_points", {"points": rewards.points}))
				if not String(result.get("learned", "")).is_empty():
					lines.append(Loc.text("battle_special_learned", {"special": rules.special_name(String(result.learned))}))
			else:
				lines.append(Loc.text("boss_clear_replay"))
		"fail":
			lines.append(Loc.text("boss_locked_header" if bool(result.locked) else "boss_lose_header"))
			lines.append(Loc.text("boss_fail_note"))
			if int(result.refunded) > 0:
				lines.append(Loc.text("boss_fail_items"))
		"win":
			lines.append(Loc.text("battle_win_header"))
			lines.append(Loc.text("battle_win_grade", {"grade": Loc.text("ui_award_%s" % tier)}))
			lines.append(Loc.text("battle_win_flavor_%s" % tier))
			lines.append(Loc.plural("battle_win_likes", int(rewards.likes)))
			lines.append(Loc.text("battle_win_points", {"points": rewards.points}))
			var drop: Dictionary = result.drop
			if not drop.is_empty():
				lines.append(Loc.text("battle_win_drop_full" if bool(result.drop_full) else "battle_win_drop", {"item": drop.name}))
		"lose":
			var lost := -int(rewards.likes)
			lines.append(Loc.text("battle_lose_header"))
			lines.append(Loc.plural("battle_lose_likes", lost) if lost > 0 else Loc.text("battle_lose_nothing"))
			lines.append(Loc.text("battle_lose_wake"))
		"flee":
			lines.append(Loc.text("battle_flee_header"))
			lines.append(Loc.text("battle_flee_note"))
		_:
			if rules.escaped:
				lines.append(Loc.text("battle_trick_scalper_flee", {"enemy": rules.enemy_name}))
			else:
				lines.append(Loc.text("battle_timeout_header"))
				lines.append(Loc.text("battle_timeout_note"))
	var y := 8
	var x := 8
	if tier != "" and (String(result.outcome) == "win" or String(result.outcome) == "clear"):
		var icon := TextureRect.new()
		icon.texture = BattleArt.award(tier)
		icon.position = Vector2(272, 10)
		_result_lines.add_child(icon)
	for line in lines:
		for part in line.split("\n"):
			var label := Label.new()
			label.text = part
			label.position = Vector2(x, y - TEXT_RISE)
			_result_lines.add_child(label)
			y += 10
		y += 2
	_result_panel.size.y = maxf(y + 14.0, 48.0)
	_result_panel.position.y = floorf((180.0 - _result_panel.size.y) / 2.0)
	_result_more.position = Vector2(_result_panel.size.x - 16.0, _result_panel.size.y - 14.0)


# ---- building the screen ----

func _build() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var area := String(_ctx.get("area", "S"))
	_shake = Shake.new(Game.const_float("FX_SHAKE_STEP_SEC"))
	_scene = Control.new()
	_scene.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_scene)
	_backdrop = _texture_rect(BattleArt.backdrop(area), Vector2.ZERO)
	_scene.add_child(_backdrop)
	_dim = TextureRect.new()
	_dim.size = Vector2(Game.VIEW_SIZE)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.stretch_mode = TextureRect.STRETCH_TILE
	_dim.visible = false
	_scene.add_child(_dim)
	_enemy_idle = _strip(BattleArt.foe(_enemy_id))
	_idle_atlas = _enemy_idle
	_enemy_size = BattleArt.frame_size(_enemy_idle)
	_enemy_home = _home(ENEMY_POS, _enemy_size)
	_player_idle = _strip(BattleArt.player("idle"))
	_player_size = BattleArt.frame_size(_player_idle)
	_player_home = _home(PLAYER_POS, _player_size)
	for feet in [_enemy_home + Vector2(_enemy_size / 2.0, _enemy_size), _player_home + Vector2(_player_size / 2.0, _player_size)]:
		var shadow := GroundShadow.new()
		shadow.half = SHADOW_HALF
		shadow.position = feet
		_scene.add_child(shadow)
	_enemy = _texture_rect(_enemy_idle, _enemy_home)
	_scene.add_child(_enemy)
	_player = _texture_rect(_player_idle, _player_home)
	_scene.add_child(_player)
	for spot in COPY_SPOTS:
		var copy := _texture_rect(BattleArt.spam_copy(), spot)
		copy.visible = false
		_scene.add_child(copy)
		_copies.append(copy)
	var marker_strip := BattleArt.marker()
	_marker_atlas = AtlasTexture.new()
	_marker_atlas.atlas = marker_strip
	_marker_atlas.region = Rect2(0, 0, 8, 8)
	_marker = _texture_rect(_marker_atlas, ENEMY_POS + (BOSS_MARKER_AT if rules.boss != null else MARKER_AT))
	_marker.visible = false
	_scene.add_child(_marker)
	_fx = Control.new()
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene.add_child(_fx)
	_build_plates()
	_build_message()
	_build_menu()
	_build_result_panel()


func _build_plates() -> void:
	var plate := _panel(ENEMY_PLATE, "plate")
	_enemy_name = _label(Loc.text(EncounterManager.enemy_name_key(_enemy_id)), Vector2(8, 8), plate)
	plate.size.x = maxf(ENEMY_PLATE.size.x, _enemy_name.get_minimum_size().x + 16.0)  # GrillForce Ugn 9000 is 19 characters, the plate holds 16
	_enemy_level = _label(Loc.text("battle_hud_level", {"level": int(_ctx.get("level", 1))}), Vector2(8, 18), plate)
	if rules.boss != null:
		_enemy_level.text = String(rules.boss.view().tag)
	_enemy_bar = _bar(Vector2(76, 19), plate)
	_enemy_status = _label("", ENEMY_STATUS_AT, plate)
	_enemy_status_icon = _status_icon(ENEMY_STATUS_AT, plate)
	for i in GAUGE_CELLS:
		_gauge_cells.append(_status_icon(ENEMY_STATUS_AT + Vector2(i * STATUS_ICON, 0), plate))
	var mine := _panel(PLAYER_PLATE, "plate")
	_label(Loc.text("ui_player_name"), Vector2(8, 8), mine)
	_player_status = _label("", PLAYER_STATUS_AT, mine)
	for i in PLAYER_STATUSES.size():
		_player_status_icons.append(_status_icon(PLAYER_STATUS_AT + Vector2(i * (STATUS_ICON + 1), 0), mine))
	_label(Loc.text("ui_hud_hp"), Vector2(8, 18), mine)
	_player_bar = _bar(Vector2(31, 19), mine)
	_player_numbers = _label("", Vector2(90, 18), mine)
	_label(Loc.text("battle_hud_focus"), Vector2(8, 28), mine)
	for i in PIPS:
		var pip := _texture_rect(BattleArt.pip(false), Vector2(52 + i * 8, 27))
		mine.add_child(pip)
		_pips.append(pip)


func _build_message() -> void:
	_message_box = _panel(MESSAGE_BOX, "box")
	_message = _label("", Vector2(8, 8), _message_box)
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.size = Vector2(TEXT_WIDTH, PAGE_HEIGHT)
	_message.clip_text = true
	_more = _label(char(0x2193), Vector2(MESSAGE_BOX.size.x - 14, MESSAGE_BOX.size.y - 14), _message_box)
	_more.visible = false
	_measure = Label.new()  # never shown: counts how many lines a text wraps to
	_measure.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_measure.size = Vector2(TEXT_WIDTH, 100)
	_measure.visible = false
	add_child(_measure)
	_speaker_tab = Panel.new()
	_speaker_tab.position = Vector2(MESSAGE_BOX.position.x + 4, MESSAGE_BOX.position.y - 14)
	_speaker_tab.size = Vector2(80, 16)
	_speaker_tab.add_theme_stylebox_override(&"panel", _tab_style())
	_speaker_tab.visible = false
	add_child(_speaker_tab)
	_speaker = _label("", Vector2(8, 3), _speaker_tab)


func _build_menu() -> void:
	_menu_box = _panel(MENU_BOX, "menu")
	_menu_box.visible = false
	_flee_fill = ColorRect.new()  # the hold bar: grows behind the "Lämna tråden" row while btn_b is held
	_flee_fill.color = Palette.STEEL
	_flee_fill.position = Vector2(8, 8 + (MENU_KEYS.size() - 1) * ROW)
	_flee_fill.size = Vector2(0, ROW - 1)
	_flee_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_box.add_child(_flee_fill)
	for i in MENU_KEYS.size():
		_menu_rows.append(_label(Loc.text(MENU_KEYS[i]), Vector2(16, 8 + i * ROW), _menu_box))
	_cursor_atlas = AtlasTexture.new()
	_cursor_atlas.atlas = load("res://assets/ui/spr_ui_cursor_idle.png")
	_cursor_atlas.region = Rect2(0, 0, 8, 8)
	_menu_cursor = _texture_rect(_cursor_atlas, Vector2.ZERO)
	add_child(_menu_cursor)
	_menu_cursor.visible = false
	_menu_box.visibility_changed.connect(func() -> void: _menu_cursor.visible = _menu_box.visible)


func _build_result_panel() -> void:
	_result_panel = _panel(Rect2(8, 38, 304, 104), "box")
	_result_panel.visible = false
	_result_lines = Control.new()
	_result_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result_panel.add_child(_result_lines)
	_result_more = _label(char(0x2193), Vector2(288, 90), _result_panel)


func _panel(rect: Rect2, kind: String) -> Panel:
	var panel := Panel.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override(&"panel", BattleArt.frame(kind))
	add_child(panel)
	return panel


## The speaker tab (the nameplate nine-slice: left and right caps of 8 px).
func _tab_style() -> StyleBox:
	var style := StyleBoxTexture.new()
	style.texture = load("res://assets/ui/spr_ui_nameplate_tab.png")
	style.texture_margin_left = 8
	style.texture_margin_right = 8
	return style


func _label(text: String, at: Vector2, parent: Control) -> Label:
	var label := Label.new()
	label.text = text
	label.position = at - Vector2(0, TEXT_RISE)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


## A hidden 8x8 slot on a plate for a status icon, on the line whose text starts at `at`.
func _status_icon(at: Vector2, parent: Control) -> TextureRect:
	var icon := TextureRect.new()
	icon.position = at - Vector2(0, STATUS_ICON_LIFT)
	icon.size = Vector2(STATUS_ICON, STATUS_ICON)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.stretch_mode = TextureRect.STRETCH_KEEP
	icon.visible = false
	parent.add_child(icon)
	return icon


func _bar(at: Vector2, parent: Control) -> HpBar:
	var bar := HpBar.new()
	bar.position = at
	parent.add_child(bar)
	return bar


func _texture_rect(texture: Texture2D, at: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.position = at
	rect.size = texture.get_size()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.stretch_mode = TextureRect.STRETCH_KEEP
	return rect


## A frame of a strip as an AtlasTexture whose `region` the idle animation moves (square frames, see `BattleArt.frame_size`).
func _strip(texture: Texture2D) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = texture
	var size := BattleArt.frame_size(texture)
	atlas.region = Rect2(0, 0, size, size)
	return atlas
