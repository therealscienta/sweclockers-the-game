# res://scripts/modes/boss_gate.gd
class_name BossGate
extends BossRules
## Boss 5, Grindvakten (1.4.0, docs/GDD-bosses.md section 3.5): the gatekeeper who took the moderators' accounts while the site watched
## the troll war. His rule is Behörighet. Every round he locks the menu row the player used last (Besserwissern's block, `trick_block`),
## and Faktakoll, which boss 1 taught, is never locked and breaks the lock for the next round. Every `BB_GATE_CAPTCHA_PERIOD` rounds
## (the red "!") he asks the CAPTCHA, "Kan den köra Crysis?": a Håll god ton or a Faktakoll refuses to answer, which logs him out for
## the next round (he skips his turn and the player's hits deal BB_GATE_LOGOUT_MULT); anything else is a wrong answer, a hit of
## BB_GATE_CAPTCHA_MULT that takes BB_GATE_CAPTCHA_FOCUS FOCUS. So the lock and the CAPTCHA pull against each other: a player who
## defended the round before the CAPTCHA has the Defend locked when it comes, and Faktakoll is the way out. Page 2, Adminläge (at
## BB_GATE_P2_AT of his HP), asks the CAPTCHA every BB_GATE_P2_CAPTCHA_PERIOD rounds and hits harder. A Faktakoll always deals
## BB_GATE_FAKTA_MULT: he has admin rights on a gate, not on a whole site.

## The leak of the password mini-game that boss 5 carries into his fight (section 38, the flags `hack_leak_<tier>` of `HackAct`): 0 Tät to 3 Totalläcka,
## -1 when it was never played, which is the baseline of GDD-bosses section 3.5 (the numbers of tier 1).
var leak_tier := -1
var _kind := "plain"  ## this round: "plain", "captcha" or "logout"
var _count := 0  ## the rounds since the last CAPTCHA (it comes when this reaches the period)
var _logout_next := false  ## the CAPTCHA was refused: the next round he is logged out


func _init() -> void:
	pages = 2


## The leak scales his HP and his hits (BB_GATE_LEAK_HP_<tier> and BB_GATE_LEAK_ATK_<tier>); the numbers of tier 1 are 1.0, the old balance.
func setup(ctx: Dictionary) -> void:
	var flags: Variant = ctx.get("flags", {})
	leak_tier = -1
	if flags is Dictionary:
		for tier in range(3, -1, -1):
			if bool((flags as Dictionary).get("hack_leak_%d" % tier, false)):
				leak_tier = tier
				break
	if leak_tier < 0:
		return
	r.e_max_hp = roundi(r.e_max_hp * Game.const_float("BB_GATE_LEAK_HP_%d" % leak_tier))
	r.e_hp = r.e_max_hp
	r.e_atk *= Game.const_float("BB_GATE_LEAK_ATK_%d" % leak_tier)


## The line that says what the password mini-game of S5 left him with, when it was played.
func intro_events() -> Array[Dictionary]:
	var events := super()
	if leak_tier >= 0:
		events.append(r.line_event("boss_gate_leak_%d" % leak_tier, {}, "none"))
	return events


func _period() -> int:
	return Game.const_int("BB_GATE_CAPTCHA_PERIOD") if page_no == 1 else Game.const_int("BB_GATE_P2_CAPTCHA_PERIOD")


func _prepare() -> void:
	if _logout_next:
		_logout_next = false
		_kind = "logout"
		return
	_count += 1
	if _count >= _period():
		_count = 0
		_kind = "captcha"
	else:
		_kind = "plain"


## The lock is set again each time the scene asks for the round (BattleRules clears its own block first): the row used last, from round 2,
## unless that was a Faktakoll (it clears the last action). A logged-out Grindvakten locks nothing.
func _refresh() -> void:
	if _kind == "logout":
		r.blocked = ""
	else:
		r.trick_block()


func intent() -> Dictionary:
	var key := "battle_intent_plain"
	var vars := {"enemy": r.enemy_name}
	var special := false
	var pose := "idle"
	match _kind:
		"captcha":
			key = "boss_gate_intent_captcha"
			special = true
			pose = "telegraph"
		"logout":
			key = "boss_gate_intent_logout"
			pose = "dazed"
		_:
			if not r.blocked.is_empty():
				key = "boss_gate_intent_lock"
				vars["first"] = Loc.text("battle_menu_" + r.blocked)
	return {"special": special, "key": key, "text": Loc.text(key, vars), "show": key != "battle_intent_plain", "pose": pose, "window": _kind == "logout"}


func player_mult(source: String) -> float:
	var mult := Game.const_float("BB_GATE_LOGOUT_MULT") if _kind == "logout" else 1.0
	if source == "faktakoll":
		mult *= Game.const_float("BB_GATE_FAKTA_MULT")
	return mult


func after_player(action: String, events: Array[Dictionary]) -> void:
	super(action, events)
	if page_no == 1 and r.e_hp > 0 and float(r.e_hp) <= float(r.e_max_hp) * Game.const_float("BB_GATE_P2_AT"):
		page_no = 2
		r.e_atk *= Game.const_float("BB_GATE_P2_ATK_MULT")
		_count = mini(_count, _period() - 1)  # the next CAPTCHA is never further off than the new period
		var event := r.bark_event("phase2")
		event["fx"] = "enemy_special"
		events.append(event)


func enemy_turn(events: Array[Dictionary]) -> void:
	match _kind:
		"captcha":
			_captcha(events)
		"logout":
			events.append(r.line_event("boss_gate_logged_out", {}, "none"))
		_:
			r.plain_hit(events)


## The CAPTCHA: refused with a Håll god ton or a Faktakoll, answered (wrongly) with anything else.
func _captcha(events: Array[Dictionary]) -> void:
	var action := r.last_player_action()
	if action == "defend" or (action == "special" and r.special_id == "faktakoll"):
		_logout_next = true
		events.append(r.line_event("boss_gate_captcha_refused", {}, "enemy_special"))
		return
	var dealt := r.sure_hit_player(Game.const_float("BB_GATE_CAPTCHA_MULT"))
	var lost := mini(Game.const_int("BB_GATE_CAPTCHA_FOCUS"), r.focus)
	r.focus -= lost
	events.append(r.line_event("boss_gate_captcha_wrong", {"hp": dealt, "n": lost}, "enemy_hit", {"dmg": dealt}))


## True when the next round is the CAPTCHA (a Håll god ton now would lock the answer). The fight policy reads it.
func captcha_next() -> bool:
	return not _logout_next and _kind != "captcha" and _count == _period() - 1


func status() -> Dictionary:
	if _logout_next or _kind == "logout":
		return {"status": Loc.text("boss_gate_status_logout"), "icon": ""}
	if _kind == "captcha":
		return {"status": Loc.text("boss_gate_status_captcha"), "icon": ""}
	if page_no == 2:
		return {"status": Loc.text("boss_gate_status_admin"), "icon": ""}
	return {"status": "", "icon": ""}


## The CAPTCHA's countdown: a pip for each round since the last one, all of them in the round it is asked; none while he is logged out.
func gauge() -> Dictionary:
	var full := 0
	if _kind == "captcha":
		full = _period()
	elif _kind != "logout" and not _logout_next:
		full = _count
	return {"kind": "pips", "full": full, "total": _period()}


func pose() -> String:
	if _logout_next or _kind == "logout":
		return "dazed"
	return "telegraph" if _kind == "captcha" else "idle"
