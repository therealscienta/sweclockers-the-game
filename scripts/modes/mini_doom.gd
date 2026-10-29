# res://scripts/modes/mini_doom.gd
class_name MiniDoom
extends Control
## Fridge Doom (docs/GDD-tech.md section 36): the mode scene of the encounter row MINI_DOOM (kind `mini`), the shooter a modder
## flashed onto Kylskåpet's door screen. The whole 320x180 frame is the fridge door; the 3D view (`DoomView`) runs in its
## 192x108 screen and the magnets under it are the HUD. The rules are a `DoomSim`, stepped on the physics tick with the input
## of `input_source` (the real buttons, or a bot's): up and down walk, left and right turn, B held makes left and right strafe,
## A held fires. Doors open when walked into. The sim stands still while a dialogue box is open (the pause box, the death box,
## the Konami line) and once the page is over.
##
## The pause key opens the fridge's own box (Fortsätt, Stäng av kylskåpet), not the pause menu: the mode is in the group
## `no_pause` while it runs. A death asks to start the page over or switch off. Walking into the LÖST switch shows the tally,
## and A on it ends the encounter.
##
## A mini-game never answers `lose`, so it never costs Likes or wakes the player at the Kaffemaskin, and it hands the HP back as
## it came: its health is its own. `finished(result)`: {outcome clear | fail (switched off after a death) | flee (switched off),
## hp, page, time_sec, kills, items, secrets, likes_delta, points_delta}. Only the first clear of a page pays
## (MD_CLEAR_LIKES, MD_CLEAR_POINTS), read from `ctx.flags` (`MiniGames.clear_flag`); the Session sets that flag and keeps the
## record. `ctx.page` names the page of data/minigames/doom_pages.csv (p1 when missing) and `ctx.seed` fixes the dice.

signal finished(result: Dictionary)
## For the audio manager (S10): `{fx: "doom_<event kind>"}`, routed by the `fx` rows of data/audio_routes.csv.
signal event_played(event: Dictionary)

const MODE := "mini_doom"
const SCREEN_AT := Vector2(64, 8)
const TEXT_RISE := 3  ## see Hud.TEXT_RISE
const GUARD_SEC := 0.6
const BLINK_SEC := 0.4
const HURT_FLASH_SEC := 0.15
## Stand-ins until the forge draws the magnets (PR 2): Swec-gubben's overworld sprite and Mönsterkortet's icon.
const FACE_SHEET := "res://assets/characters/spr_player_swec_ov_idle_d.png"
const KEY_SHEET := "res://assets/items/spr_item_key_monsterkort_icon.png"
## The sim's events the player reads a line about, by kind: the text key (a pickup's is per item).
const LINES := {&"locked": "mini_doom_locked", &"secret": "mini_doom_secret", &"dry": "mini_doom_dry"}

enum Phase { PLAY, OVER, DONE }

## A Callable returning the input of this tick ({move, turn, strafe, fire}); the real buttons unless a bot sets it.
var input_source := Callable()
var sim: DoomSim
var view: DoomView
var page_id := "p1"
var phase := Phase.PLAY
var first_clear := true
var attempts := 0

var _ctx: Dictionary = {}
var _page: DoomMap
var _message: Label
var _message_left := 0.0
var _health: Label
var _ammo: Label
var _key: TextureRect
var _bezel: ColorRect
var _hurt_left := 0.0
var _tally: Control
var _tally_age := 0.0
var _more: Label
var _busy := false


func begin(ctx: Dictionary) -> void:
	_ctx = ctx
	page_id = String(ctx.get("page", "p1"))
	_page = DoomMap.load_page(page_id)
	if _page == null:
		_finish.call_deferred("fail")
		return
	first_clear = not bool(_flags().get(MiniGames.clear_flag(MODE, page_id), false))
	add_to_group(Menus.NO_PAUSE_GROUP)
	_build()
	_new_sim()
	_say_line(Loc.text(_page.title))
	print("[MD] begin %s first_clear=%s" % [page_id, first_clear])


func _exit_tree() -> void:
	remove_from_group(Menus.NO_PAUSE_GROUP)


func _new_sim() -> void:
	var seed_value := int(_ctx.get("seed", 0))
	sim = DoomSim.new(_page, Game.const_float, seed_value + attempts if seed_value != 0 else 0)
	sim.god = bool(_flags().get(Profile.FLAG_INVINCIBLE, false))
	view.setup(sim, Game.const_float)
	view.puffs.clear()
	_refresh_hud()


func _flags() -> Dictionary:
	return _ctx.get("flags", {})


# ---- the tick ----

func _physics_process(dt: float) -> void:
	if sim == null or phase != Phase.PLAY or _busy or Dialogue.active:
		return
	sim.step(dt, input_source.call() if input_source.is_valid() else read_buttons())
	_drain()
	if sim.dead:
		phase = Phase.OVER
		_on_dead()
	elif sim.done:
		phase = Phase.OVER
		_show_tally()


func _process(delta: float) -> void:
	if _message_left > 0.0:
		_message_left -= delta
		_message.visible = _message_left > 0.0
	_hurt_left = maxf(_hurt_left - delta, 0.0)
	if _bezel != null:
		_bezel.color = Palette.RED if _hurt_left > 0.0 else Palette.INK
	if _tally != null and _tally.visible:
		_tally_age += delta
		_more.visible = fmod(_tally_age, BLINK_SEC * 2.0) < BLINK_SEC
		if phase == Phase.OVER and _tally_age >= GUARD_SEC and Input.is_action_just_pressed(&"btn_a"):
			_finish("clear")
		return
	if phase == Phase.PLAY and not _busy and not Dialogue.active and Input.is_action_just_pressed(&"btn_pause"):
		_pause()


## The real buttons: up and down walk, left and right turn (strafe while B is held), A held fires.
static func read_buttons() -> Dictionary:
	var side := Input.get_axis(&"btn_left", &"btn_right")
	var strafing := Input.is_action_pressed(&"btn_b")
	return {
		"move": Input.get_axis(&"btn_down", &"btn_up"), "turn": 0.0 if strafing else side, "strafe": side if strafing else 0.0,
		"fire": Input.is_action_pressed(&"btn_a"),
	}


## What the sim reported: a sound for each, a puff where a foe was hit or fell, a line for a pickup, a locked door or a secret.
func _drain() -> void:
	for event: Dictionary in sim.events:
		var kind: StringName = event.kind
		event_played.emit({"fx": "doom_%s" % kind})
		match kind:
			&"hit":
				view.add_puff(sim.foes[event.foe].pos, &"hit")
			&"kill":
				view.add_puff(event.pos, &"kill")
			&"splat":
				view.add_puff(event.pos, &"splat")
			&"hurt":
				_hurt_left = HURT_FLASH_SEC
			&"pickup":
				_say_line(Loc.text("mini_doom_pickup_%s" % event.id))
		if LINES.has(kind):
			_say_line(Loc.text(LINES[kind]))
	sim.events.clear()
	_refresh_hud()


# ---- the boxes ----

func _pause() -> void:
	_busy = true
	var answer := await Dialogue.ask("mini_doom_pause", ["mini_doom_resume", "mini_doom_off"], {"top": true, "cancel": 0})
	_busy = false
	if answer == 1:
		_finish("flee")


func _on_dead() -> void:
	_busy = true
	var answer := await Dialogue.ask("mini_doom_dead", ["mini_doom_retry", "mini_doom_off"], {"top": true, "cancel": 1})
	_busy = false
	if answer == 0:
		attempts += 1
		_new_sim()
		phase = Phase.PLAY
		_say_line(Loc.text(_page.title))
	else:
		_finish("fail")


func _show_tally() -> void:
	var best := MiniGames.best_of(_ctx.get("minigames", {}), MODE, page_id)
	var lines: Array[String] = [
		Loc.text("mini_doom_tally_title"),
		Loc.text("mini_doom_tally_kills", {"n": sim.kills, "count": sim.foe_total()}),
		Loc.text("mini_doom_tally_items", {"n": sim.items, "count": sim.item_total()}),
		Loc.text("mini_doom_tally_secrets", {"n": sim.secrets, "count": sim.secret_total()}),
		Loc.text("mini_doom_tally_time", {"time": clock(sim.time)}),
		Loc.text("mini_doom_tally_par", {"time": clock(_page.par_sec)}),
	]
	if best >= 0.0:
		lines.append(Loc.text("mini_doom_tally_best", {"time": clock(minf(best, sim.time))}))
	(_tally.get_child(0) as Label).text = "\n".join(lines)
	_tally_age = 0.0
	_tally.visible = true
	print("[MD] clear %s time=%.1f kills=%d/%d items=%d/%d secrets=%d/%d" % [page_id, sim.time, sim.kills, sim.foe_total(), sim.items, sim.item_total(), sim.secrets, sim.secret_total()])


func _finish(outcome: String) -> void:
	if phase == Phase.DONE:
		return
	phase = Phase.DONE
	var pays := outcome == "clear" and first_clear
	var result := {
		"outcome": outcome, "tier": "", "hp": int(_ctx.get("hp", 1)), "page": page_id,
		"likes_delta": Game.const_int("MD_CLEAR_LIKES") if pays else 0, "points_delta": Game.const_int("MD_CLEAR_POINTS") if pays else 0,
	}
	if sim != null:
		result.merge({"time_sec": sim.time, "kills": sim.kills, "items": sim.items, "secrets": sim.secrets})
	print("[MD] finished ", result)
	finished.emit(result)


## m:ss
static func clock(seconds: float) -> String:
	var whole := maxi(floori(seconds), 0)
	return "%d:%02d" % [whole / 60, whole % 60]


# ---- the Konami cheat (S12) ----

func cheat_ready() -> bool:
	return phase == Phase.PLAY and not _busy and sim != null


func cheat_applied(invincible: bool) -> void:
	sim.god = invincible
	sim.health = Game.const_int("MD_HEALTH")
	_refresh_hud()


func cheat_spot() -> Vector2:
	return SCREEN_AT + Vector2(DoomView.W, DoomView.H) / 2.0


# ---- the door ----

func _build() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect(Rect2(0, 0, 320, 180), Palette.CLOUD)
	_rect(Rect2(2, 2, 316, 176), Palette.PAPER)
	_rect(Rect2(296, 28, 10, 112), Palette.MIST)  # the handle
	_bezel = _rect(Rect2(SCREEN_AT - Vector2(2, 2), Vector2(DoomView.W + 4, DoomView.H + 4)), Palette.INK)
	var clip := Control.new()
	clip.position = SCREEN_AT
	clip.size = Vector2(DoomView.W, DoomView.H)
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(clip)
	view = DoomView.new()
	clip.add_child(view)
	var fps := _label(Loc.text("mini_doom_fps", {"n": Game.const_int("MD_FPS_SHOWN")}), SCREEN_AT + Vector2(DoomView.W - 44, 2), Palette.LIME)
	fps.size.x = 42
	fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_message = _label("", Vector2(16, 121), Palette.INK)
	_message.size.x = 272
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.visible = false
	_health = _magnet(Rect2(64, 134, 64, 38))
	_ammo = _magnet(Rect2(192, 134, 64, 38))
	_picture(_magnet(Rect2(136, 134, 48, 38)), FACE_SHEET, Vector2(16, 7), 1)
	_key = _picture(_magnet(Rect2(8, 40, 48, 48)), KEY_SHEET, Vector2(8, 8), 2)
	_tally = Panel.new()
	_tally.position = SCREEN_AT + Vector2(4, 4)
	_tally.size = Vector2(DoomView.W - 8, DoomView.H - 8)
	_tally.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tally.add_theme_stylebox_override(&"panel", BattleArt.frame("box"))
	_tally.visible = false
	add_child(_tally)
	var text := _label("", Vector2(10, 10), Palette.PAPER, _tally)
	text.size.x = _tally.size.x - 20
	_tally.move_child(text, 0)
	_more = _label(char(0x2193), Vector2(_tally.size.x - 18, _tally.size.y - 16), Palette.PAPER, _tally)


func _refresh_hud() -> void:
	if sim == null or _health == null:
		return
	_health.text = Loc.text("mini_doom_hud_health", {"n": sim.health})
	_ammo.text = Loc.text("mini_doom_hud_ammo", {"n": sim.ammo})
	_key.get_parent().visible = sim.keys.has("modkortet")


## A line under the screen that stays up as long as it takes to read.
func _say_line(text: String) -> void:
	_message.text = text
	_message.visible = true
	_message_left = Game.read_sec(text)


func _rect(at: Rect2, color: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.position = at.position
	rect.size = at.size
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)
	return rect


## A magnet on the door: a small plate with one centred label, which it returns.
func _magnet(at: Rect2) -> Label:
	var plate := Panel.new()
	plate.position = at.position
	plate.size = at.size
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_theme_stylebox_override(&"panel", BattleArt.frame("plate"))
	add_child(plate)
	var label := _label("", Vector2(0, 10), Palette.PAPER, plate)
	label.size.x = at.size.x
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


## A picture on a magnet in place of its label, `scale` times its size, `at` from the magnet's corner. Returns the picture.
func _picture(magnet: Label, path: String, at: Vector2, scale: int) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = load(path) as Texture2D
	picture.position = at
	picture.size = picture.texture.get_size() * scale if picture.texture != null else Vector2.ZERO
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	magnet.get_parent().add_child(picture)
	magnet.queue_free()
	return picture


## A label whose caps sit on the pixel rows of the screen (the theme's font draws them TEXT_RISE below the top of the label).
func _label(text: String, at: Vector2, color: Color, parent: Control = self) -> Label:
	var label := Label.new()
	label.text = text
	label.position = at - Vector2(0, TEXT_RISE)
	label.add_theme_color_override(&"font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label
