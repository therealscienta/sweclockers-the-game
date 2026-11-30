# res://scripts/modes/mini_pw.gd
class_name MiniPw
extends Control
## The password mini-game (docs/GDD-tech.md section 38, 1.4.0): the mode scene of the encounter row MINI_PW (kind `mini`), the admin console of
## Swec-databasen that the hack act's kids have logged in on and the player takes over. Two steps in one console:
##   1  Ditt konto: sort PW_MAILS private messages into Äkta and Falsk (the fake moderators ask for a password, rush, misspell and wear the wrong
##      badge), then build a passphrase from PW_WORDS_PICK words of the forum and watch the cracker bot try it. Sorting PW_MAIL_NEED right unlocks
##      Märkeskontroll in step 2; the passphrase's tier gives free Saltkar at its start.
##   2  Databasen: four cables lead to the database. Brute force-bots, Falska moderatorer and SQL-maskar come down them; the player puts Saltkar,
##      Hastighetsbegränsare, 2FA-grindar and Märkeskontroll in the cells (rules: `PwSim`, picture: `PwView`). The share of the database that
##      leaks is the leak meter, and its tier (Tät, Liten läcka, Stor läcka, Totalläcka) is what the act hands on to boss 5.
## The tiers are kept by `HackAct` (flags `hack_leak_<tier>`); this mode only reports them.
##
## Never a real password: the player only picks words from a bank, the screen says so, and only the strength tier and the leak tier leave the
## mode. Controls: the cross moves, A chooses (and places and takes away), B steps back or cycles the defence, Paus opens the console's own box.
## Every screen is a tree of nodes on the 320x180 screen, so the page around the game's touch pad plays it by the same keys.
##
## `finished(result)`: {outcome clear | fail | flee, hp, page, time_sec, likes_delta, points_delta, leak_tier, leak_pct, pass_tier, mails_right,
## badge}. A clear is a database that held with a leak of Liten läcka or better (or Stor läcka when the player chose to stop there); a fail is a
## Totalläcka the player did not try again; flee is the box's Avbryt, which counts as the worst leak. Only the first clear pays (PW_CLEAR_LIKES,
## PW_CLEAR_POINTS). `ctx.seed` fixes the messages' order. It never answers `lose` and hands the HP back as it came, like every mini-game.

signal finished(result: Dictionary)
## For the audio manager (S10): `{fx: "pw_<what>"}`, routed by the `fx` rows of data/audio_routes.csv.
signal event_played(event: Dictionary)

const MODE := "mini_pw"
const PAGE := "p1"
const GUARD_SEC := 0.35
const REPEAT_FIRST := 0.3
const REPEAT_EVERY := 0.11
const TEXT_RISE := 3  ## see Hud.TEXT_RISE
const RETRY_FROM_TIER := 2  ## from this leak tier on, the report asks whether to try step 2 again
const REPORT_WAIT_SEC := 1.2
const BANNER_SEC := 2.6
const ASK_GUARD_SEC := 0.25  ## the buttons are ignored this long after a box closes: the A that picked its answer must not also press here
const TIER_COLORS: Array[Color] = [Palette.LIME, Palette.GOLD, Palette.ORANGE, Palette.RED]  ## by leak tier: Tät is the good end
const PASS_COLORS: Array[Color] = [Palette.RED, Palette.ORANGE, Palette.GOLD, Palette.LIME]  ## by passphrase tier: Starkt is the good end
const NAV: Dictionary[StringName, Vector2i] = {
	&"btn_up": Vector2i.UP, &"btn_down": Vector2i.DOWN, &"btn_left": Vector2i.LEFT, &"btn_right": Vector2i.RIGHT,
}
## The badge plates of a message by their kind: the fill and the text colour.
const BADGES := {
	"mod": [Palette.VIOLET, Palette.PAPER], "paper": [Palette.PAPER, Palette.INK], "member": [Palette.PEWTER, Palette.INK],
	"typo": [Palette.VIOLET, Palette.PAPER],
}
## Where things sit on the 320x180 screen (the field's own are `PwView`'s).
const PASS_LIST_AT := Vector2(8, 41)
const PASS_ROW_H := 10
const PASS_RIGHT_X := 134
const PLATES_AT := Vector2(6, 114)
const PLATE_SIZE := Vector2(76, 30)

enum Phase { CARD1, MAIL, FEEDBACK, MAIL_END, PASS, CRACK, CARD2, PREP, PLAY, REPORT, DONE }

## A Callable returning the buttons of this tick; the real ones unless a bot sets it. {nav: Vector2i, a, b, pause, hold_a: bool}
var input_source := Callable()
var phase := Phase.CARD1
var sim: PwSim
var view: PwView
var rng := RandomNumberGenerator.new()
var attempts := 0  ## how many times step 2 was tried
var first_clear := true
## Step 1's results, which step 2 starts from.
var mails: Array[Dictionary] = []
var mail_index := 0
var mails_right := 0
var picks: Array[String] = []  ## the ids of the chosen words, in order
var pass_tier := 0
var badge_open := false
## Step 2's state.
var cursor := Vector2i(3, 1)
var selected := 0  ## index into `defence_order`
var defence_order: Array[String] = []
var leak_tier := 0

var _ctx: Dictionary = {}
var _stage: Control  ## the screen of the phase: rebuilt for each
var _age := 0.0  ## seconds in this phase
var _busy := false
var _holding := Vector2i.ZERO
var _hold_t := 0.0
var _mail_choice := 0  ## 0 Äkta, 1 Falsk
var _word_cursor := 0
var _crack_t := 0.0
var _crack_total := 0.0  ## seconds of the animation until the cracker is through (or gives up)
var _crack_done := false
var _crack_cracked := false
var _crack_words: Array[String] = []  ## the words of the run as the cracker sees them
var _crack_order: Array[Vector2i] = []  ## (word, letter) pairs in the order the cracker reveals them
var _crack_shown := -1
var _message: Label
var _message_left := 0.0
var _banner: Panel
var _banner_text: Label
var _banner_left := 0.0
var _hud_wave: Label
var _hud_credits: Label
var _hud_free: Label
var _hud_hint: Label
var _hud_leak: Label
var _plates: Array[Panel] = []
var _plate_names: Array[Label] = []
var _plate_costs: Array[Label] = []
var _plate_icons: Array[TextureRect] = []
var _plate_afford: Array[bool] = []
var _desc: Label
var _report_wait := 0.0
var _reported := false
var _time_total := 0.0
var _input_guard := 0.0


func begin(ctx: Dictionary) -> void:
	_ctx = ctx
	var seed_value := int(ctx.get("seed", 0))
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	first_clear = not bool(_flags().get(MiniGames.clear_flag(MODE, PAGE), false))
	defence_order = PwSim.defence_ids()
	add_to_group(Menus.NO_PAUSE_GROUP)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if int(ctx.get("step", 1)) == 2:  # the debug key's shortcut (Shift+F1): step 1 as a good player leaves it
		badge_open = true
		mails_right = Game.const_int("PW_MAILS")
		pass_tier = clampi(int(ctx.get("pass_tier", 2)), 0, 3)
		_enter(Phase.CARD2)
	else:
		_enter(Phase.CARD1)
	print("[PW] begin first_clear=%s step=%s" % [first_clear, ctx.get("step", 1)])


func _exit_tree() -> void:
	remove_from_group(Menus.NO_PAUSE_GROUP)


func _flags() -> Dictionary:
	return _ctx.get("flags", {})


# ---- the tick ----

func _physics_process(dt: float) -> void:
	if phase != Phase.PLAY or sim == null or _busy or Dialogue.active:
		return
	sim.step(dt)
	_time_total += dt
	_drain()
	if sim.done:
		_enter(Phase.REPORT)


func _process(delta: float) -> void:
	_age += delta
	if _message_left > 0.0:
		_message_left -= delta
		if _message != null and _message_left <= 0.0:
			_message.visible = false
	if _banner_left > 0.0:
		_banner_left -= delta
		if _banner != null and _banner_left <= 0.0:
			_banner.visible = false
	if _busy or Dialogue.active or phase == Phase.DONE:
		return
	var buttons := _read(delta)
	if _input_guard > 0.0:
		_input_guard -= delta
		return
	if bool(buttons.pause) and phase != Phase.REPORT:
		_pause()
		return
	match phase:
		Phase.CARD1, Phase.MAIL_END, Phase.CARD2:
			if bool(buttons.a) and _age >= GUARD_SEC:
				_next_card()
		Phase.MAIL:
			_tick_mail(buttons)
		Phase.FEEDBACK:
			if bool(buttons.a) and _age >= GUARD_SEC:
				_next_mail()
		Phase.PASS:
			_tick_pass(buttons)
		Phase.CRACK:
			_tick_crack(delta, buttons)
		Phase.PREP, Phase.PLAY:
			_tick_field(buttons)
		Phase.REPORT:
			_tick_report(delta, buttons)


## The buttons of this tick: {nav (a press, repeating while held), a, b, pause, hold_a}.
func _read(delta: float) -> Dictionary:
	if input_source.is_valid():
		return input_source.call()
	var nav := Vector2i.ZERO
	var pressed := false
	for action: StringName in NAV:
		if Input.is_action_just_pressed(action):
			nav = NAV[action]
			_holding = nav
			_hold_t = REPEAT_FIRST
			pressed = true
			break
	if not pressed and _holding != Vector2i.ZERO:
		if _is_held(_holding):
			_hold_t -= delta
			if _hold_t <= 0.0:
				_hold_t = REPEAT_EVERY
				nav = _holding
		else:
			_holding = Vector2i.ZERO
	return {
		"nav": nav, "a": Input.is_action_just_pressed(&"btn_a"), "b": Input.is_action_just_pressed(&"btn_b"),
		"pause": Input.is_action_just_pressed(&"btn_pause"), "hold_a": Input.is_action_pressed(&"btn_a"),
	}


func _is_held(direction: Vector2i) -> bool:
	for action: StringName in NAV:
		if NAV[action] == direction:
			return Input.is_action_pressed(action)
	return false


func _sound(what: String) -> void:
	event_played.emit({"fx": "pw_%s" % what})


# ---- phases ----

## A fresh screen for the next phase (the old one goes).
func _new_stage() -> void:
	if _stage != null:
		_stage.queue_free()
	_stage = Control.new()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.size = Vector2(320, 180)
	add_child(_stage)
	_message = null
	_banner = null
	_hud_hint = null


func _enter(next: Phase) -> void:
	phase = next
	_age = 0.0
	if next != Phase.REPORT:  # the report waits on the field as the attack left it
		_new_stage()
	match next:
		Phase.CARD1:
			_card("mini_pw_s1_title", ["mini_pw_s1_body", "mini_pw_s1_safe"])
		Phase.MAIL:
			mails = PwMail.pick(rng, Game.const_float)
			mail_index = 0
			mails_right = 0
			_show_mail()
		Phase.MAIL_END:
			badge_open = PwMail.unlocks(mails_right, Game.const_float)
			_sound("unlock" if badge_open else "wrong")
			_card("mini_pw_mail_end_title", [
				Loc.text("mini_pw_mail_score", {"n": mails_right, "count": mails.size()}),
				Loc.text("mini_pw_mail_unlock") if badge_open else Loc.text("mini_pw_mail_locked", {"need": Game.const_int("PW_MAIL_NEED")}),
			])
		Phase.PASS:
			picks.clear()
			_word_cursor = 0
			_show_pass()
		Phase.CRACK:
			_show_crack()
		Phase.CARD2:
			_card("mini_pw_s2_title", [
				"mini_pw_s2_body",
				Loc.text("mini_pw_s2_salt", {"n": PwPass.salt_for(pass_tier, Game.const_float)}),
				"mini_pw_s2_badge_on" if badge_open else "mini_pw_s2_badge_off",
			])
		Phase.PREP:
			_show_field()
		Phase.REPORT:
			_report_wait = REPORT_WAIT_SEC
			_reported = false
		Phase.PLAY, Phase.DONE:
			pass


func _next_card() -> void:
	match phase:
		Phase.CARD1:
			_enter(Phase.MAIL)
		Phase.MAIL_END:
			_enter(Phase.PASS)
		Phase.CARD2:
			_enter(Phase.PREP)


# ---- step 1: the messages ----

func _show_mail() -> void:
	var row := mails[mail_index]
	_window("mini_pw_mail_title", Loc.text("mini_pw_mail_count", {"n": mail_index + 1, "count": mails.size()}))
	var card := _plate(Rect2(8, 18, 304, 100))
	var colors: Array = BADGES.get(String(row.badge), BADGES.mod)
	var badge := _rect(Rect2(10, 10, 84, 12), colors[0], card)
	_label(Loc.text("mini_pw_badge_%s" % row.badge), Vector2(0, 2), colors[1], badge, 84, HORIZONTAL_ALIGNMENT_CENTER)
	_label(Loc.text("mini_pw_mail_%s_from" % row.id), Vector2(102, 12), Palette.PAPER, card)
	_label(Loc.text("mini_pw_mail_%s_subject" % row.id), Vector2(10, 30), Palette.GOLD, card)
	_label(Loc.text("mini_pw_mail_%s_body" % row.id), Vector2(10, 46), Palette.PAPER, card).add_theme_constant_override(&"line_spacing", 3)
	_mail_choice = 0
	_draw_verdict()
	_hint("mini_pw_mail_hint")


func _draw_verdict() -> void:
	for child in _stage.get_children():
		if child.has_meta(&"verdict"):
			child.queue_free()
	for i in 2:
		var at := Rect2(52 + i * 112, 126, 104, 20)
		var picked := i == _mail_choice
		var plate := _rect(at, Palette.GOLD if picked else Palette.STEEL)
		plate.set_meta(&"verdict", true)
		var inner := _rect(Rect2(1, 1, at.size.x - 2, at.size.y - 2), Palette.SLATE if picked else Palette.DUSK, plate)
		_label(Loc.text("mini_pw_mail_real" if i == 0 else "mini_pw_mail_fake"), Vector2(0, 6), Palette.PAPER if picked else Palette.MIST, inner, at.size.x - 2, HORIZONTAL_ALIGNMENT_CENTER)


func _tick_mail(buttons: Dictionary) -> void:
	var nav: Vector2i = buttons.nav
	if nav.x != 0:
		_mail_choice = clampi(_mail_choice + nav.x, 0, 1)
		_draw_verdict()
		_sound("move")
	if bool(buttons.a):
		_answer_mail(_mail_choice == 1)


func _answer_mail(said_fake: bool) -> void:
	var row := mails[mail_index]
	var right := PwMail.right(row, said_fake)
	mails_right += 1 if right else 0
	_sound("right" if right else "wrong")
	phase = Phase.FEEDBACK
	_age = 0.0
	for child in _stage.get_children():
		if child.has_meta(&"verdict"):
			child.queue_free()
	var plate := _plate(Rect2(8, 122, 304, 42))
	_icon(PwView.CELL_CHECK if right else PwView.CELL_CROSS, Vector2(8, 13), plate)
	_label(Loc.text("mini_pw_mail_right" if right else "mini_pw_mail_wrong"), Vector2(32, 8), Palette.LIME if right else Palette.RED, plate)
	_label(Loc.text("mini_pw_mail_%s_tell" % row.id), Vector2(32, 20), Palette.PAPER, plate).add_theme_constant_override(&"line_spacing", 1)
	_hint("mini_pw_press_a")


func _next_mail() -> void:
	mail_index += 1
	if mail_index >= mails.size():
		_enter(Phase.MAIL_END)
		return
	phase = Phase.MAIL
	_age = 0.0
	_new_stage()
	_show_mail()


# ---- step 1: the passphrase ----

func _show_pass() -> void:
	_window("mini_pw_pass_title", "")
	var warn := _rect(Rect2(0, 14, 320, 12), Palette.MAROON)
	_label(Loc.text("mini_pw_pass_warn"), Vector2(0, 2), Palette.PAPER, warn, 320, HORIZONTAL_ALIGNMENT_CENTER)
	_label(Loc.text("mini_pw_pass_bank"), Vector2(PASS_LIST_AT.x, 30), Palette.MIST)
	_label(Loc.text("mini_pw_pass_yours"), Vector2(PASS_RIGHT_X, 30), Palette.MIST)
	_redraw_pass()
	_hint("mini_pw_pass_hint")


func _redraw_pass() -> void:
	for child in _stage.get_children():
		if child.has_meta(&"pass"):
			child.queue_free()
	var words := PwPass.words()
	var want := Game.const_int("PW_WORDS_PICK")
	for i in words.size():
		var id: String = words[i].id
		var used := picks.has(id)
		var at := Rect2(PASS_LIST_AT + Vector2(0, i * PASS_ROW_H), Vector2(118, PASS_ROW_H))
		var holder := _rect(at, Palette.GOLD if i == _word_cursor else Palette.INK)
		holder.set_meta(&"pass", true)
		var fill := _rect(Rect2(1, 1, at.size.x - 2, at.size.y - 2), Palette.INK if used else Palette.SLATE, holder)
		_label(Loc.text("mini_pw_word_%s" % id), Vector2(4, 1), Palette.STEEL if used else Palette.PAPER, fill)
		if used:
			_label(str(picks.find(id) + 1), Vector2(at.size.x - 11, 1), Palette.GOLD, fill)
	for slot in want:
		var at := Rect2(PASS_RIGHT_X, 41 + slot * 12, 178, 11)
		var holder := _rect(at, Palette.STEEL)
		holder.set_meta(&"pass", true)
		var fill := _rect(Rect2(1, 1, at.size.x - 2, at.size.y - 2), Palette.INK, holder)
		var text := "%d. %s" % [slot + 1, Loc.text("mini_pw_word_%s" % picks[slot])] if slot < picks.size() else "%d. -" % [slot + 1]
		_label(text, Vector2(4, 1), Palette.PAPER if slot < picks.size() else Palette.STEEL, fill)
	var tier := PwPass.tier_of(PwPass.bits_of(picks), Game.const_float)
	var any := not picks.is_empty()
	var strength := _label(Loc.text("mini_pw_pass_strength"), Vector2(PASS_RIGHT_X, 96), Palette.MIST)
	strength.set_meta(&"pass", true)
	for seg in 4:
		var bar := _rect(Rect2(PASS_RIGHT_X + 56 + seg * 30, 95, 28, 8), PASS_COLORS[tier] if any and seg <= tier else Palette.INK)
		bar.set_meta(&"pass", true)
	var name_label := _label(Loc.text("mini_pw_tier_%d" % tier) if any else "-", Vector2(PASS_RIGHT_X, 108), PASS_COLORS[tier] if any else Palette.STEEL)
	name_label.set_meta(&"pass", true)
	var tip := _label(_word_tip(words), Vector2(PASS_RIGHT_X, 120), Palette.MIST)
	tip.set_meta(&"pass", true)
	tip.add_theme_constant_override(&"line_spacing", 1)
	var test := Rect2(PASS_RIGHT_X, 146, 178, 16)
	var ready := picks.size() == want
	var holder := _rect(test, Palette.GOLD if _word_cursor == words.size() else Palette.INK)
	holder.set_meta(&"pass", true)
	var fill := _rect(Rect2(1, 1, test.size.x - 2, test.size.y - 2), Palette.FOREST if ready else Palette.DUSK, holder)
	_label(Loc.text("mini_pw_pass_test"), Vector2(0, 4), Palette.PAPER if ready else Palette.STEEL, fill, test.size.x - 2, HORIZONTAL_ALIGNMENT_CENTER)


func _word_tip(words: Array[Dictionary]) -> String:
	if _word_cursor < words.size():
		return Loc.text("mini_pw_word_%s_hint" % words[_word_cursor].id)
	var want := Game.const_int("PW_WORDS_PICK")
	return Loc.text("mini_pw_pass_ready") if picks.size() == want else Loc.text("mini_pw_pass_need", {"n": want - picks.size()})


func _tick_pass(buttons: Dictionary) -> void:
	var words := PwPass.words()
	var want := Game.const_int("PW_WORDS_PICK")
	var nav: Vector2i = buttons.nav
	if nav.y != 0:
		_word_cursor = wrapi(_word_cursor + nav.y, 0, words.size() + 1)
		_sound("move")
		_redraw_pass()
	if bool(buttons.b) and not picks.is_empty():
		picks.pop_back()
		_sound("remove")
		_redraw_pass()
	elif bool(buttons.a):
		if _word_cursor == words.size():
			if picks.size() == want:
				_enter(Phase.CRACK)
			else:
				_sound("denied")
			return
		var id: String = words[_word_cursor].id
		if picks.has(id):
			picks.erase(id)
			_sound("remove")
		elif picks.size() < want:
			picks.append(id)
			_sound("pick")
			if picks.size() == want:
				_word_cursor = words.size()
		else:
			_sound("denied")
		_redraw_pass()


# ---- step 1: the cracker ----

func _show_crack() -> void:
	_window("mini_pw_crack_title", "")
	var bits := PwPass.bits_of(picks)
	var secs := PwPass.crack_sec(bits, Game.const_float)
	var limit := Game.const_float("PW_CRACK_LIMIT_SEC")
	_crack_cracked = secs < limit
	_crack_total = Game.const_float("PW_CRACK_ANIM_SEC") * (secs / limit if _crack_cracked else 1.0)
	_crack_t = 0.0
	_crack_done = false
	_crack_shown = -1
	_crack_words.clear()
	for id in picks:
		_crack_words.append(Loc.text("mini_pw_word_%s" % id))
	var all: Array[Vector2i] = []
	for w in _crack_words.size():
		for l in _crack_words[w].length():
			all.append(Vector2i(w, l))
	for i in range(all.size() - 1, 0, -1):  # the letters fall in an order the run's dice shuffled
		var j := rng.randi_range(0, i)
		var held := all[i]
		all[i] = all[j]
		all[j] = held
	_crack_order = all
	var robot := TextureRect.new()
	robot.texture = PwView.sprite(PwView.CELL_CRACKER)
	robot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	robot.stretch_mode = TextureRect.STRETCH_SCALE
	robot.size = Vector2(48, 48)
	robot.position = Vector2(16, 30)
	robot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(robot)
	_label(Loc.text("mini_pw_crack_run"), Vector2(8, 90), Palette.LIME)
	_label(Loc.text("mini_pw_crack_time"), Vector2(8, 104), Palette.MIST)
	_redraw_crack()
	_hint("mini_pw_crack_hint")


## How many of the letters the cracker has found at this point of the animation.
func _crack_found() -> int:
	var total := _crack_order.size()
	if _crack_cracked:
		return total if _crack_total <= 0.0 else mini(floori(float(total) * _crack_t / _crack_total), total)
	# A passphrase that holds: the cracker finds the share of it that its time bought, which is less than all, then gives up
	var share := clampf(PwPass.crack_sec(PwPass.bits_of(picks), Game.const_float) / PwPass.crack_sec(Game.const_float("PW_BITS_T3"), Game.const_float), 0.0, 1.0)
	share = clampf(Game.const_float("PW_BITS_T3") / maxf(PwPass.bits_of(picks), 1.0), 0.0, 1.0) * 0.6
	return mini(floori(float(total) * share * clampf(_crack_t / _crack_total, 0.0, 1.0)), total - 1)


func _redraw_crack() -> void:
	for child in _stage.get_children():
		if child.has_meta(&"crack"):
			child.queue_free()
	var found := _crack_found()
	_crack_shown = found
	var revealed: Dictionary = {}
	for i in found:
		revealed[_crack_order[i]] = true
	for w in _crack_words.size():
		var text := ""
		for l in _crack_words[w].length():
			text += _crack_words[w][l] if revealed.has(Vector2i(w, l)) else "*"
		var row := _rect(Rect2(80, 30 + w * 14, 232, 13), Palette.INK)
		row.set_meta(&"crack", true)
		var fill := _rect(Rect2(1, 1, 230, 11), Palette.SLATE, row)
		_label(text, Vector2(4, 2), Palette.LIME if found > 0 else Palette.PAPER, fill)
	var left := clampf(1.0 - _crack_t / Game.const_float("PW_CRACK_ANIM_SEC"), 0.0, 1.0)
	var bar := _rect(Rect2(80, 102, 232, 12), Palette.INK)
	bar.set_meta(&"crack", true)
	_rect(Rect2(1, 1, 230, 10), Palette.SLATE, bar)
	_rect(Rect2(1, 1, 230.0 * left, 10), Palette.LIME if left > 0.4 else (Palette.GOLD if left > 0.2 else Palette.RED), bar)


func _tick_crack(delta: float, buttons: Dictionary) -> void:
	if _crack_done:
		return
	var speed := Game.const_float("PW_CRACK_SPEEDUP") if bool(buttons.hold_a) else 1.0
	_crack_t += delta * speed
	var end := _crack_total if _crack_cracked else Game.const_float("PW_CRACK_ANIM_SEC")
	if _crack_t >= end:
		_crack_t = end
		_crack_done = true
		_redraw_crack()
		_after_crack()
		return
	if _crack_found() != _crack_shown or floori(_crack_t * 8.0) != floori((_crack_t - delta * speed) * 8.0):
		_redraw_crack()


func _after_crack() -> void:
	_busy = true
	var bits := PwPass.bits_of(picks)
	var tier := PwPass.tier_of(bits, Game.const_float)
	var secs := PwPass.crack_sec(bits, Game.const_float)
	_sound("cracked" if _crack_cracked else "held")
	var banner := _plate(Rect2(8, 116, 304, 50))
	var head := Loc.text("mini_pw_crack_cracked", {"time": roundi(secs)}) if _crack_cracked else Loc.text("mini_pw_crack_held")
	_label(head, Vector2(10, 7), Palette.RED if _crack_cracked else Palette.LIME, banner)
	_label(Loc.text("mini_pw_crack_tier_%d" % tier), Vector2(10, 19), Palette.PAPER, banner).add_theme_constant_override(&"line_spacing", 1)
	_label(Loc.text("mini_pw_crack_salt", {"n": PwPass.salt_for(tier, Game.const_float)}), Vector2(10, 39), Palette.GOLD, banner)
	await get_tree().create_timer(0.6, true, false, true).timeout
	var can_change := tier < 3
	var options: Array = ["mini_pw_keep", "mini_pw_change"] if can_change else ["mini_pw_keep"]
	var answer := await Dialogue.ask("mini_pw_keep_ask", options, {"top": true, "cancel": 1 if can_change else -1})
	_busy = false
	_input_guard = ASK_GUARD_SEC
	if can_change and answer != 0:
		_enter(Phase.PASS)
		return
	pass_tier = tier
	_enter(Phase.CARD2)


# ---- step 2: the defence ----

func _show_field() -> void:
	_window("mini_pw_field_title", "")
	view = PwView.new()
	_stage.add_child(view)
	sim = PwSim.new(Game.const_float, PwPass.salt_for(pass_tier, Game.const_float), badge_open)
	view.sim = sim
	view.preparing = true
	cursor = Vector2i(3, 1)
	selected = 0
	view.cursor = cursor
	_hud_wave = _label("", Vector2(112, 3), Palette.SKY, _stage, 120, HORIZONTAL_ALIGNMENT_CENTER)
	_hud_free = _label("", Vector2(210, 3), Palette.LIME, _stage, 70, HORIZONTAL_ALIGNMENT_RIGHT)
	_icon(PwView.CELL_CHIP, Vector2(285, -2), _stage)
	_hud_credits = _label("", Vector2(302, 3), Palette.GOLD, _stage, 16, HORIZONTAL_ALIGNMENT_LEFT)
	_hud_leak = _label("", Vector2(270, 102), Palette.MIST, _stage, 44, HORIZONTAL_ALIGNMENT_CENTER)
	_plates.clear()
	_plate_names.clear()
	_plate_costs.clear()
	_plate_icons.clear()
	_plate_afford.clear()
	for i in defence_order.size():
		var plate := Panel.new()
		plate.position = PLATES_AT + Vector2(i * (PLATE_SIZE.x + 2), 0)
		plate.size = PLATE_SIZE
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stage.add_child(plate)
		_plates.append(plate)
		_plate_icons.append(_icon(0, Vector2(3, 2), plate))
		_plate_costs.append(_label("", Vector2(24, 7), Palette.GOLD, plate))
		_plate_names.append(_label("", Vector2(3, 20), Palette.PAPER, plate))
		_plate_afford.append(true)
	_desc = _label("", Vector2(8, 148), Palette.PAPER, _stage)
	_desc.add_theme_constant_override(&"line_spacing", 2)
	_banner = _plate(Rect2(14, 34, 180, 32))
	_banner.visible = false
	_banner_text = _label("", Vector2(0, 7), Palette.GOLD, _banner, 180, HORIZONTAL_ALIGNMENT_CENTER)
	_banner_text.add_theme_constant_override(&"line_spacing", 2)
	_message = _label("", Vector2(8, 105), Palette.PAPER, _stage, 262, HORIZONTAL_ALIGNMENT_CENTER)
	_message.visible = false
	_hint("mini_pw_hint_prep")
	_refresh_plates()
	_refresh_hud()
	_say(Loc.text("mini_pw_prep_line"))


func _refresh_plates() -> void:
	for i in _plates.size():
		var id := defence_order[i]
		var spec := PwSim.defence_spec(id)
		var locked := String(spec.unlock) == "mail" and not badge_open
		var picked := i == selected
		_plates[i].add_theme_stylebox_override(&"panel", _flat(Palette.GOLD if picked else Palette.STEEL, Palette.SLATE if picked else Palette.DUSK))
		_plate_icons[i].texture = PwView.sprite(PwView.CELL_LOCK if locked else int(spec.cell))
		_plate_names[i].text = Loc.text("mini_pw_def_%s_name" % id)
		_plate_names[i].add_theme_color_override(&"font_color", Palette.STEEL if locked else Palette.PAPER)
		var free := id == PwSim.SALT and sim.free_salt > 0
		_plate_costs[i].text = "" if locked else (Loc.text("mini_pw_def_free") if free else "%d" % int(spec.cost))
		_plate_afford[i] = true
		_plate_costs[i].add_theme_color_override(&"font_color", Palette.LIME if free else Palette.GOLD)
	var chosen := defence_order[selected]
	var chosen_locked := String(PwSim.defence_spec(chosen).unlock) == "mail" and not badge_open
	_desc.text = Loc.text("mini_pw_def_locked") if chosen_locked else Loc.text("mini_pw_def_%s_desc" % chosen)
	view.cursor = cursor


## The numbers and colours that change as the attack runs: the wave, the bandwidth, the leak and which plates can be paid.
func _refresh_hud() -> void:
	if sim == null or _hud_credits == null:
		return
	_hud_wave.text = Loc.text("mini_pw_hud_wave", {"n": maxi(sim.wave, 1), "count": PwSim.waves()}) if phase != Phase.PREP else Loc.text("mini_pw_hud_ready")
	_hud_credits.text = "%d" % floori(sim.credits)
	_hud_free.text = Loc.text("mini_pw_hud_free", {"n": sim.free_salt}) if sim.free_salt > 0 else ""
	_hud_leak.text = Loc.text("mini_pw_hud_leak") if phase == Phase.PREP else "%d %%" % roundi(sim.leak)
	for i in _plates.size():
		var id := defence_order[i]
		var spec := PwSim.defence_spec(id)
		var affordable := sim.cost_of(id) <= floori(sim.credits + 0.0001)
		if affordable != _plate_afford[i]:
			_plate_afford[i] = affordable
			_plate_costs[i].add_theme_color_override(&"font_color", Palette.GOLD if affordable else Palette.RED)
		if id == PwSim.SALT and sim.free_salt > 0 and _plate_costs[i].text != Loc.text("mini_pw_def_free"):
			_plate_costs[i].text = Loc.text("mini_pw_def_free")
		elif id == PwSim.SALT and sim.free_salt == 0 and _plate_costs[i].text == Loc.text("mini_pw_def_free"):
			_plate_costs[i].text = "%d" % int(spec.cost)
			_plate_costs[i].add_theme_color_override(&"font_color", Palette.GOLD if affordable else Palette.RED)


func _flat(border: Color, fill: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(1)
	return box


func _tick_field(buttons: Dictionary) -> void:
	var nav: Vector2i = buttons.nav
	if nav != Vector2i.ZERO:
		var next := cursor + nav
		var reach := PwSim.COLS if phase == Phase.PREP else PwSim.COLS - 1
		cursor = Vector2i(clampi(next.x, 0, reach), clampi(next.y, 0, PwSim.LANES - 1))
		view.cursor = cursor
		_sound("move")
	if bool(buttons.b):
		selected = (selected + 1) % defence_order.size()
		_sound("pick")
		_refresh_plates()
	if bool(buttons.a):
		if cursor.x >= PwSim.COLS:
			_start_attack()
		else:
			_use_cell()
	_refresh_hud()


func _start_attack() -> void:
	if phase != Phase.PREP:
		return
	phase = Phase.PLAY
	sim.start()
	view.preparing = false
	_hint("mini_pw_hint_play")
	_say(Loc.text("mini_pw_start_line"))
	_sound("start")


func _use_cell() -> void:
	if sim.defences.has(cursor):
		if sim.remove(cursor):
			_say(Loc.text("mini_pw_msg_removed"))
	else:
		var id := defence_order[selected]
		match sim.place_error(id, cursor):
			"poor":
				_say(Loc.text("mini_pw_msg_poor"))
			"locked":
				_say(Loc.text("mini_pw_msg_locked"))
		sim.place(id, cursor)
	_drain()
	_refresh_plates()


## What the sim reported: a sound for each, a puff where it hit, a line for what matters.
func _drain() -> void:
	if sim == null:
		return
	for event: Dictionary in sim.events:
		match String(event.kind):
			"place":
				_sound("place")
			"remove":
				_sound("remove")
			"denied":
				_sound("denied")
			"hit":
				view.add_puff(PwView.lane_point(float(event.x), int(event.lane)), PwView.CELL_SPARK)
			"kill":
				view.add_puff(PwView.lane_point(float(event.x), int(event.lane)), PwView.CELL_PUFF)
				_sound("kill")
			"badge":
				view.add_puff(PwView.lane_point(float(event.x), int(event.lane)), PwView.CELL_PUFF)
				_sound("badge")
			"leak":
				_sound("leak")
				view.add_puff(PwView.lane_point(float(PwSim.COLS) - 0.2, int(event.lane)), PwView.CELL_ALERT)
				_say(Loc.text("mini_pw_msg_leak", {"n": roundi(float(event.pct))}))
			"phish":
				_sound("phish")
				_say(Loc.text("mini_pw_msg_phish"))
			"gate_down":
				_sound("gate_down")
				_say(Loc.text("mini_pw_msg_gate"))
			"wave":
				var n := int(event.n)
				_banner_text.text = "%s\n%s" % [Loc.text("mini_pw_wave_%d" % n), Loc.text("mini_pw_wave_tip_%d" % n)]
				_banner_left = BANNER_SEC
				_banner.visible = true
				_sound("wave")
			"lost":
				_sound("lost")
	sim.events.clear()
	_refresh_plates_if_free_changed()


var _last_free := -1


func _refresh_plates_if_free_changed() -> void:
	if sim.free_salt != _last_free:
		_last_free = sim.free_salt
		_refresh_plates()


# ---- step 2: the report ----

func _tick_report(delta: float, buttons: Dictionary) -> void:
	if not _reported:
		_report_wait -= delta
		if _report_wait <= 0.0:
			_reported = true
			_show_report()
		return
	if bool(buttons.a) and _age >= GUARD_SEC:
		_conclude()


func _show_report() -> void:
	_age = 0.0
	leak_tier = int(sim.result().tier)
	_new_stage()
	_window("mini_pw_console", "")
	var plate := _plate(Rect2(24, 22, 272, 124))
	_label(Loc.text("mini_pw_report_title"), Vector2(0, 10), Palette.GOLD, plate, 272, HORIZONTAL_ALIGNMENT_CENTER)
	_label(Loc.text("mini_pw_report_pct", {"n": roundi(sim.leak)}), Vector2(0, 26), Palette.PAPER, plate, 272, HORIZONTAL_ALIGNMENT_CENTER)
	_label(Loc.text("mini_pw_leak_tier_%d" % leak_tier), Vector2(0, 40), TIER_COLORS[leak_tier], plate, 272, HORIZONTAL_ALIGNMENT_CENTER)
	_label(Loc.text("mini_pw_report_boss_%d" % leak_tier), Vector2(12, 60), Palette.PAPER, plate).add_theme_constant_override(&"line_spacing", 2)
	if leak_tier < RETRY_FROM_TIER and first_clear:
		_label(Loc.text("mini_pw_report_pay", {"likes": Game.const_int("PW_CLEAR_LIKES"), "points": Game.const_int("PW_CLEAR_POINTS")}), Vector2(12, 102), Palette.LIME, plate)
	_sound("clear" if leak_tier < 3 else "fail")
	_hint("mini_pw_press_a")


func _conclude() -> void:
	if leak_tier >= RETRY_FROM_TIER:
		_busy = true
		var answer := await Dialogue.ask("mini_pw_retry_ask_%d" % leak_tier, ["mini_pw_retry_yes", "mini_pw_retry_no"], {"top": true, "cancel": 1})
		_busy = false
		_input_guard = ASK_GUARD_SEC
		if answer == 0:
			attempts += 1
			_enter(Phase.CARD2)
			return
	_finish("clear" if leak_tier < 3 else "fail")


# ---- the box ----

func _pause() -> void:
	_busy = true
	var answer := await Dialogue.ask("mini_pw_pause", ["mini_pw_resume", "mini_pw_off"], {"top": true, "cancel": 0})
	if answer == 1:
		var sure := await Dialogue.ask("mini_pw_off_sure", ["ui_yes", "ui_no"], {"top": true, "cancel": 1})
		if sure == 0:
			_busy = false
			_finish("flee")
			return
	_busy = false
	_input_guard = ASK_GUARD_SEC


func _finish(outcome: String) -> void:
	if phase == Phase.DONE:
		return
	phase = Phase.DONE
	var pays := outcome == "clear" and first_clear and leak_tier < RETRY_FROM_TIER
	var fled := outcome == "flee"
	var result := {
		"outcome": outcome, "tier": "", "hp": int(_ctx.get("hp", 1)), "page": PAGE, "time_sec": _time_total,
		"likes_delta": Game.const_int("PW_CLEAR_LIKES") if pays else 0, "points_delta": Game.const_int("PW_CLEAR_POINTS") if pays else 0,
		"leak_tier": 3 if fled else leak_tier, "leak_pct": 100 if fled or sim == null else roundi(sim.leak),
		"pass_tier": pass_tier, "mails_right": mails_right, "badge": badge_open,
	}
	print("[PW] finished ", result)
	finished.emit(result)


# ---- the Konami cheat (S12): none in here ----

func cheat_ready() -> bool:
	return false


func cheat_spot() -> Vector2:
	return Vector2(160, 90)


# ---- the console ----

## The window every screen has: a title bar with the title and a right-hand note, the console's dusk behind, a hint bar under.
func _window(title_key: String, note: String) -> void:
	_rect(Rect2(0, 0, 320, 180), Palette.DUSK)
	_rect(Rect2(0, 0, 320, 13), Palette.NAVY)
	_label(Loc.text(title_key), Vector2(6, 3), Palette.PAPER)
	if not note.is_empty():
		_label(note, Vector2(0, 3), Palette.SKY, null, 314, HORIZONTAL_ALIGNMENT_RIGHT)
	_rect(Rect2(0, 168, 320, 12), Palette.INK)
	_hud_hint = _label("", Vector2(6, 170), Palette.MIST)


func _hint(key: String) -> void:
	if _hud_hint != null:
		_hud_hint.text = Loc.text(key)


## A title card: a big gold title and the lines (text keys, or ready text) below it. A continues.
func _card(title_key: String, lines: Array) -> void:
	_rect(Rect2(0, 0, 320, 180), Palette.DUSK)
	_rect(Rect2(0, 0, 320, 13), Palette.NAVY)
	_label(Loc.text("mini_pw_console"), Vector2(6, 3), Palette.PAPER)
	var plate := _plate(Rect2(24, 26, 272, 120))
	_label(Loc.text(title_key), Vector2(0, 12), Palette.GOLD, plate, 272, HORIZONTAL_ALIGNMENT_CENTER)
	var y := 34
	for line in lines:
		var text := Loc.text(String(line)) if Loc.has(String(line)) else String(line)
		var label := _label(text, Vector2(0, y), Palette.PAPER, plate, 272, HORIZONTAL_ALIGNMENT_CENTER)
		label.add_theme_constant_override(&"line_spacing", 2)
		y += 11 * (text.count("\n") + 1) + 10
	_rect(Rect2(0, 168, 320, 12), Palette.INK)
	_hud_hint = _label(Loc.text("mini_pw_press_a"), Vector2(6, 170), Palette.MIST)


func _say(text: String) -> void:
	if _message == null:
		return
	_message.text = text
	_message.visible = true
	_message_left = Game.read_sec(text)


func _icon(index: int, at: Vector2, parent: Control) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = PwView.sprite(index)
	icon.position = at
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(icon)
	return icon


func _rect(at: Rect2, color: Color, parent: Control = null) -> ColorRect:
	var rect := ColorRect.new()
	rect.position = at.position
	rect.size = at.size
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(parent if parent != null else _stage).add_child(rect)
	return rect


## A box of the game's frame (the nine-slice of the dialogue box) at `at`.
func _plate(at: Rect2) -> Panel:
	var panel := Panel.new()
	panel.position = at.position
	panel.size = at.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override(&"panel", BattleArt.frame("plate"))
	_stage.add_child(panel)
	return panel


## A label whose caps sit on the pixel rows of the screen (the theme's font draws them TEXT_RISE below the top of the label).
func _label(text: String, at: Vector2, color: Color, parent: Control = null, width := 0.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text
	label.position = at - Vector2(0, TEXT_RISE)
	label.add_theme_color_override(&"font_color", color)
	label.horizontal_alignment = align
	if width > 0.0:
		label.size.x = width
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(parent if parent != null else _stage).add_child(label)
	return label
