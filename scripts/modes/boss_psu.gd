# res://scripts/modes/boss_psu.gd
class_name BossPsu
extends BossRules
## Boss 3, Glödvolt 850 (docs/GDD-bosses.md section 3.3). Targets and lanes: three capacitors take every hit before the core does, and each
## live one zaps the player on the boss's turn; every round the boss electrifies one of the actions the player can take, which the menu shows
## in gold with a star, and taking it costs a shock that ignores Håll god ton. An Överspänning every fourth round electrifies two and
## zaps harder. With the capacitors gone (page 2) the core hits harder and electrifies two actions every round.

const ACTION_KEYS: Dictionary[String, String] = {
	"attack": "battle_menu_attack", "defend": "battle_menu_defend", "special": "battle_menu_special", "item": "battle_menu_item",
}

var _caps: Array = []  ## the HP of each live capacitor, the front one first
var _lanes: Array = []  ## the actions that are electrified this round
var _surge := false


func _init() -> void:
	pages = 2


## The capacitors' HP is part of the bar the plate shows: the fight reads as one bar going down.
func setup(_ctx: Dictionary) -> void:
	for i in Game.const_int("BB_PSU_CAPS"):
		_caps.append(Game.const_int("BB_PSU_CAP_HP"))
	r.e_max_hp += Game.const_int("BB_PSU_CAP_HP") * _caps.size()
	r.e_hp = r.e_max_hp


func caps_left() -> int:
	return _caps.size()


## The actions that are electrified this round (the menu marks their rows).
func lanes() -> Array:
	return _lanes


## The HP an electrified action costs: a share of the max HP, at least 3.
func shock_hp() -> int:
	return maxi(roundi(float(r.max_hp) * Game.const_float("BB_PSU_SHOCK_PCT")), 3)


func mark_help() -> Dictionary:
	return {"key": "boss_psu_mark_help", "vars": {"hp": shock_hp()}}


## The line that says what a gold row is: Överklockaren's hint is optional and the intent line goes when the cursor moves.
func intro_events() -> Array[Dictionary]:
	return [r.line_event("boss_psu_tip", {}, "none")]


func _prepare() -> void:
	_surge = r.round_no % Game.const_int("BB_PSU_SURGE_PERIOD") == 0
	var options: Array = ["attack", "defend"]
	if r.focus >= Game.const_int("B_SPECIAL_COST"):
		options.append("special")
	if not r.usable_items().is_empty():
		options.append("item")
	var count := (2 if page_no == 2 else 1) + (1 if _surge else 0)
	_lanes = []
	while _lanes.size() < count and not options.is_empty():
		var pick: String = options[r.flavor_int(0, options.size() - 1)]
		_lanes.append(pick)
		options.erase(pick)


func intent() -> Dictionary:
	var vars := {}
	for i in _lanes.size():
		vars[["first", "second", "third"][i]] = Loc.text(ACTION_KEYS[_lanes[i]])
	var key := ("boss_psu_intent_surge%d" if _surge else "boss_psu_intent_lane%d") % maxi(_lanes.size(), 1)
	return {"special": _surge, "key": key, "text": Loc.text(key, vars), "show": true, "pose": pose(), "window": false}


## A hit lands on the front capacitor, and what is more than it had left is lost; the core takes hits only when none is left.
func take_hit(dmg: int, _source: String) -> int:
	_hit_this_turn = dmg > 0
	if _caps.is_empty():
		var rest := mini(dmg, r.e_hp)
		r.e_hp -= rest
		return rest
	var dealt := mini(dmg, _caps[0])
	_caps[0] -= dealt
	r.e_hp -= dealt
	if _caps[0] <= 0:
		_caps.pop_front()
		followups.append(r.line_event("boss_psu_cap", {}, "enemy_special"))
		if _caps.is_empty():
			page_no = 2
			var core := r.bark_event("core")
			core["fx"] = "enemy_special"
			followups.append(core)
	return dealt


## The action the player took was on a lane: the shock ignores Håll god ton and DEF. A hit that ends the fight does not shock.
func after_player(action: String, events: Array[Dictionary]) -> void:
	super(action, events)
	if r.invincible or r.e_hp <= 0 or not _lanes.has(action):
		return
	var dealt := r.shock_player(shock_hp())
	events.append(r.line_event("boss_psu_shock", {"hp": dealt}, "enemy_hit", {"dmg": dealt}))
	r.check_player_down(events)


## The core hits harder; while a capacitor lives, each adds a zap of its own (summed into one line, as Spambotten's copies are).
func enemy_turn(events: Array[Dictionary]) -> void:
	if _caps.is_empty():
		r.plain_hit(events, Game.const_float("BB_PSU_P2_ATK_MULT"))
		return
	var total := 0
	var zapped := false
	var main := r.roll_hit_player(1.0)
	total += maxi(main, 0)
	var zap_mult := Game.const_float("BB_PSU_CAP_ATK") / r.e_atk * (Game.const_float("BB_PSU_SURGE_MULT") if _surge else 1.0)
	for i in _caps.size():
		var zap := r.roll_hit_player(zap_mult)
		if zap >= 0:
			total += zap
			zapped = true
	if zapped:
		events.append(r.line_event("boss_psu_zap", {"hp": total}, "enemy_hit", {"dmg": total}))
	else:
		events.append(r.hit_event(total if main >= 0 else 0))


func status() -> Dictionary:
	if _caps.is_empty():
		return {"status": Loc.text("boss_psu_status_core"), "icon": ""}
	return {"status": Loc.text("boss_psu_status_caps", {"n": _caps.size()}), "icon": ""}


## One pip for each live capacitor, of `BB_PSU_CAPS`; with the core bare the pips are all empty.
func gauge() -> Dictionary:
	return {"kind": "pips", "full": _caps.size(), "total": Game.const_int("BB_PSU_CAPS")}


func pose() -> String:
	if page_no == 2:
		return "core"
	return "telegraph" if _surge else "idle"
