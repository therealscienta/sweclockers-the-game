# res://tools/fight_policy.gd
extends RefCounted
## How the balance bots fight: `tools/balance_sim.gd` plays hundreds of careers with it and `tools/check_playthrough.gd` plays one
## through the real battle scene. Load it at run time (`load("res://tools/fight_policy.gd").new()`) and set `game` to the Game autoload.
##
## `pick(rules, kind)` answers `[action, item position]` for a `BattleRules` that has begun its round. Kinds:
##   attack   mash Attack (Defend only when the rules refuse an Attack)
##   careful  Defend under 45% HP and on the "!" of the bait and the Falsk moderator, a Special with FOCUS to spare, a heal item under 30% HP
##   volt     careful, and a Voltpryl thrown in round 1 of a fight it is healthy for

## The share of max HP at which the player eats a heal on the overworld, and at which they walk to the Kaffemaskin on entering an area.
const EAT_UNDER := 0.5
const REST_UNDER := 0.75
const CRISIS := 0.3
const DEFEND_UNDER := 0.45
## A player who sees a Defend only trades blows evenly stops after this many in a row (unless HP is in a crisis).
const MAX_DEFENDS := 2

var game: Node


func pick(r: Object, kind := "careful") -> Array:
	if r.get("boss") != null:
		return _boss_pick(r, kind)
	if kind == "attack":
		return ["attack", -1] if r.check("attack") == "" else ["defend", -1]
	var share := float(r.hp) / float(r.max_hp)
	var items: Array = r.usable_items()
	if kind == "volt" and r.round_no == 1 and r.enemy_id != "bot_scalper":
		for i in items.size():
			if items[i].item_id == "con_voltpryl" and share > 0.5:
				return ["item", i]
	if (r.enemy_id == "troll_bait" or r.enemy_id == "mod_fake") and r.intent().special and r.check("defend") == "":
		return ["defend", -1]
	if share < CRISIS:
		var heal := heal_index(items, r)
		if heal >= 0:
			return ["item", heal]
	var streak: int = r.get_meta("defends", 0)
	if share < DEFEND_UNDER and r.check("defend") == "" and (streak < MAX_DEFENDS or share < CRISIS):
		r.set_meta("defends", streak + 1)
		return ["defend", -1]
	r.set_meta("defends", 0)
	var knep := _knep(r)
	if knep >= 0:
		return ["special", knep]
	if r.focus >= int(game.const_int("B_SPECIAL_COST")) and r.check("special") == "" and not (r.enemy_id == "fan_nvidja" and r.reflect > 0):
		return ["special", -1]
	return ["attack", -1] if r.check("attack") == "" else ["defend", -1]


## The position in `items` of the heal to eat: a pizza when it fills most of what is missing, else the last coffee or pizza; -1 for none.
func heal_index(items: Array, r: Object) -> int:
	var best := -1
	var missing: int = r.max_hp - r.hp
	for i in items.size():
		var id: String = items[i].item_id
		if id == "con_pizza" and missing >= int(game.const_float("HEAL_BIG") * 0.8):
			return i
		if id == "con_kaffe" or id == "con_pizza":
			best = i
	return best


## V13: the place in `r.specials` of a Special a boss has taught, when its moment has come (docs/GDD-bosses.md section 4), else -1: Faktakoll against
## Nvidja-fanboy's Studs and on a round Besserwissern has blocked, Kylpasta at three Klockfrekvens stacks, Citera after a hit that took a tenth of
## the enemy's HP or more.
func _knep(r: Object) -> int:
	var wanted := ""
	if r.reflect > 0 or not r.blocked.is_empty():
		wanted = "faktakoll"
	elif r.stacks >= 3:
		wanted = "kylpasta"
	elif r.last_taken * 10 >= r.e_max_hp:
		wanted = "citera"
	var at: int = r.specials.find(wanted)
	return at if at >= 0 and r.check("special", at) == "" else -1


## A boss (V12, docs/GDD-bosses.md): Attack-only mashes (and eats a heal in a crisis, since a boss has no flee to fall back on); the careful player knows
## the boss's rule, Defends on its "!", spends FOCUS on the window the rule opens and stays off an action the boss has electrified.
func _boss_pick(r: Object, kind: String) -> Array:
	var pick := _boss_choice(r, kind)
	var lanes: Array = r.boss.lanes()
	if kind == "attack" or lanes.is_empty() or not lanes.has(String(pick[0])):
		return pick
	for action in ["special", "attack", "defend"]:
		if not lanes.has(action) and r.check(action) == "":
			return [action, -1]
	return pick


func _boss_choice(r: Object, kind: String) -> Array:
	var share := float(r.hp) / float(r.max_hp)
	var items: Array = r.usable_items()
	if share < CRISIS:
		var heal := heal_index(items, r)
		if heal >= 0:
			return ["item", heal]
	if kind == "attack":
		return ["attack", -1] if r.check("attack") == "" else ["defend", -1]
	if r.enemy_id == "boss_gate":
		return _gate_choice(r, share)
	var intent: Dictionary = r.intent()
	var cost: int = game.const_int("B_SPECIAL_COST")
	if r.boss.special_ready() and r.check("special") == "":  # a charged Källhänvisning (Stortrollet) beats whatever he posted
		return ["special", -1]
	if bool(intent.special) and r.check("defend") == "":
		return ["defend", -1]
	if bool(intent.get("window", false)) and r.focus >= cost and r.check("special") == "":
		return ["special", -1]
	var streak: int = r.get_meta("defends", 0)
	if share < DEFEND_UNDER and r.check("defend") == "" and (streak < MAX_DEFENDS or share < CRISIS):
		r.set_meta("defends", streak + 1)
		return ["defend", -1]
	r.set_meta("defends", 0)
	if r.focus >= game.const_int("B_FOCUS_MAX") and r.check("special") == "" and not r.boss.saves_focus():
		return ["special", -1]
	return ["attack", -1] if r.check("attack") == "" else ["defend", -1]


## Grindvakten (boss 5, 1.4.0): refuse the CAPTCHA with a Håll god ton, or with a Faktakoll when the Defend is locked; spend the logout round on
## the biggest Special; break a locked Argumentera with a Faktakoll; and never Defend the round before a CAPTCHA, which would lock the answer.
func _gate_choice(r: Object, share: float) -> Array:
	var intent: Dictionary = r.intent()
	var fakta: int = r.specials.find("faktakoll")
	var fakta_ok: bool = fakta >= 0 and r.check("special", fakta) == ""
	if bool(intent.special):
		if r.check("defend") == "":
			return ["defend", -1]
		if fakta_ok:
			return ["special", fakta]
	if bool(intent.get("window", false)):
		if r.focus >= game.const_int("B_SPECIAL_COST") and r.check("special") == "":
			return ["special", -1]
		if fakta_ok:
			return ["special", fakta]
	if r.blocked == "attack" and fakta_ok:
		return ["special", fakta]
	if share < DEFEND_UNDER and r.check("defend") == "" and not r.boss.captcha_next():
		return ["defend", -1]
	if r.check("attack") == "":
		return ["attack", -1]
	return ["special", fakta] if fakta_ok else ["defend", -1]
