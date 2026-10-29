# res://scripts/modes/battle_rules.gd
class_name BattleRules
extends RefCounted
## S5: the rules of one turn-based battle (docs/GDD-systems.md section 4, docs/GDD-tech.md section 15). It holds no nodes:
## the `Battle` scene asks for the round's `intent()`, passes the player's choice to `play_round()` and shows the events
## that come back, and `tools/check_s5.gd` plays thousands of fights on it. Every number is a row of data/constants.csv
## (`B_*`, `TRICK_*`, `TILT_*`, `E_<ENEMY>_*` ...); what is code is each enemy's one pattern.
##
## A round: the enemy shows its intent (`intent()`, "!" for a special move), the player chooses, then both act, the higher
## SPD first (a tie goes to the player). `play_round` returns the events in the order they happened, each
## `{key, text, fx, view}` plus extras (`dmg`, `crit`, `speaker`): `text` is the finished Swedish line, `fx` names the
## animation, `view` is the state shown after that event, so a scene can replay a round event by event while the rules
## are already at its end. Timed statuses (Tilt, Lagg, Studs) count the player's actions: one applied by the enemy
## covers the next TILT_ROUNDS or LAGG_ROUNDS actions of the player, however the speeds fall.

const ACTIONS: Array[String] = ["attack", "defend", "special", "item"]
const SPECIALS_PATH := "res://data/specials.csv"
const OUTCOME_WIN := "win"
const OUTCOME_LOSE := "lose"
const OUTCOME_FLEE := "flee"
const OUTCOME_TIMEOUT := "timeout"
const ITEMS_PATH := "res://data/items.csv"
## The enemy ids that belong to a faction camp (the Chip slot can carry one).
const CAMPS: Dictionary[String, String] = {"fan_intal": "intal", "fan_amdo": "amdo", "fan_nvidja": "nvidja"}
## Intal beats AMDÖ, AMDÖ beats Nvidja, Nvidja beats Intal (docs/GDD-systems.md section 4).
const BEATS: Dictionary[String, String] = {"intal": "amdo", "amdo": "nvidja", "nvidja": "intal"}
## items.csv `award` (or a tier name) -> the GRADE_POWER_* constant.
const GRADE_POWER_KEYS: Dictionary[String, String] = {
	"toppklass": "GRADE_POWER_TOPPKLASS", "utmarkt": "GRADE_POWER_UTMARKT", "bra_produkt": "GRADE_POWER_BRA", "bra": "GRADE_POWER_BRA",
	"missar_malet": "GRADE_POWER_MISSAR", "missar": "GRADE_POWER_MISSAR", "undvik": "GRADE_POWER_UNDVIK",
}
## Flavour only (not in constants.csv): a bark line in this share of the enemy's turns and one when its HP falls under this share.
const BARK_CHANCE := 0.25
const LOW_HP_SHARE := 0.25

## The test hook: forces dice. `hit` (bool: every accuracy roll), `crit` (bool), `var` (float: the damage variance), `flee`
## (bool), `drop` (bool), `volt` (bool: the Voltpryl backfires), `retry` (bool: the roll of Andra chansen). Empty in the game.
var forced: Dictionary = {}
## The dice. Flavour (which variant of a line, a bark) has its own, so a seed gives the same fight with or without text.
var rng := RandomNumberGenerator.new()

# the player
var hp := 0
var max_hp := 0
var atk := 0
var def := 0
var focus := 0
var tilt := 0
var lagg := 0
var rank := 0
var invincible := false
var likes := 0  ## what Gnällspiken and Skalpbotten can still take
var last_action := ""  ## the last action that took the turn; Besserwissern blocks it
var blocked := ""  ## the action Besserwissern has blocked this round
var camp := ""  ## the Chip slot's camp, "" for none
# the enemy
var enemy_id := ""
var enemy_name := ""
var level := 1
var e_max_hp := 0
var e_hp := 0
var e_atk := 0.0
var e_def := 0
var e_spd := 0
var e_camp := ""
var copies := 0  ## Spambotten
var stacks := 0  ## Intal Klockfrekvens
var reflect := 0  ## Nvidja Exklusiv funktion: player actions it still covers
var staggered := false  ## Betestrollet after a Defend on "!"
var exposed := false  ## Falsk moderator (1.4.0) after a Defend on "Ange lösenord": the player's hits deal TRICK_FAKE_EXPOSED_MULT
var e_actions := 0
## V12: the boss's own rules when the enemy is a boss (docs/GDD-bosses.md), null for a wild enemy.
var boss: BossRules
## A boss clear pays its Likes and Points on the first clear only (`flags.boss_N` unset at the start).
var first_clear := true
# the battle
var round_no := 1
var outcome := ""
var tier := ""
var stolen_likes := 0
var stolen_item: Dictionary = {}
var escaped := false  ## Skalpbotten got away with its loot
var items_used: Array[Dictionary] = []
var drop: Dictionary = {}
var drop_full := false
var inventory: Array[Dictionary] = []
## V13: the Specials the player knows, in menu order (the first is Källhänvisning; a boss clear teaches the next, docs/GDD-bosses.md section 4).
var specials: Array[String] = []
var special_id := ""  ## the Special the round uses
var last_taken := 0  ## the damage the player took since his previous action, which Citera throws back
var learned := ""  ## the Special this boss's first clear teaches (`result()`)

var _flavor := RandomNumberGenerator.new()
var _action := ""
var _begun := false
var _low_said := false
var _repeat_mult := 1.0
var _taken_since := 0
var _refused_special := ""
## V14: the rank perks of a battle, each spent once (docs/GDD-bosses.md section 5). Veteran's Fokus is not here, it is only the start.
var _quick_spent := false
var _retry_spent := false
var _last_stand_spent := false
var _last_stand_fired := false  ## a hit was cut to leave 1 HP and its line has not been told yet
static var _items: Dictionary[String, Dictionary] = {}
static var _specials: Array[Dictionary] = []


# ---- setup ----

## Starts a battle from the mode context (docs/GDD-tech.md section 7): `hp`, `max_hp`, `atk`, `def`, `likes`, `rank`, `inventory`
## (`{item_id, grade, qty}`), `equipment` (`{chip, ...}`), `flags`, `enemy_id`, `level`, `repeat_mult`.
func setup(ctx: Dictionary) -> void:
	rng.randomize()
	_flavor.randomize()
	max_hp = int(ctx.get("max_hp", Game.const_int("HP_BASE")))
	hp = clampi(int(ctx.get("hp", max_hp)), 1, max_hp)
	atk = int(ctx.get("atk", Game.const_int("ATK_BASE")))
	def = int(ctx.get("def", Game.const_int("DEF_BASE")))
	rank = int(ctx.get("rank", 0))
	likes = int(ctx.get("likes", 0))
	var flags: Variant = ctx.get("flags", {})
	invincible = flags is Dictionary and bool((flags as Dictionary).get(Profile.FLAG_INVINCIBLE, false))
	_repeat_mult = float(ctx.get("repeat_mult", 1.0))
	specials.clear()
	for row in _special_table():
		if String(row.flag).is_empty() or (flags is Dictionary and bool((flags as Dictionary).get(String(row.flag), false))):
			specials.append(String(row.id))
	last_taken = 0
	_taken_since = 0
	focus = mini(Game.const_int("B_FOCUS_START") + (Game.const_int("PERK_VETERAN_FOCUS") if rank >= Game.const_int("FOCUS_PERK_MIN_RANK") else 0), Game.const_int("B_FOCUS_MAX"))
	_quick_spent = false
	_retry_spent = false
	_last_stand_spent = false
	_last_stand_fired = false
	inventory.clear()
	for stack: Variant in ctx.get("inventory", []):
		if stack is Dictionary and int((stack as Dictionary).get("qty", 0)) > 0:
			inventory.append((stack as Dictionary).duplicate())
	var equipment: Variant = ctx.get("equipment", {})
	camp = _camp_of_item(String((equipment as Dictionary).get("chip", ""))) if equipment is Dictionary else ""
	enemy_id = String(ctx.get("enemy_id", "troll_bait"))
	level = maxi(int(ctx.get("level", 1)), 1)
	enemy_name = Loc.text(EncounterManager.enemy_name_key(enemy_id))
	var up := float(level - 1)
	var upper := enemy_id.to_upper()
	e_max_hp = roundi(Game.const_float("E_%s_HP" % upper) * (1.0 + Game.const_float("LVL_HP_STEP") * up))
	e_hp = e_max_hp
	e_atk = Game.const_float("E_%s_ATK" % upper) * (1.0 + Game.const_float("LVL_ATK_STEP") * up)
	e_def = Game.const_int("E_%s_DEF" % upper) + floori(up / Game.const_float("LVL_DEF_STEP"))
	e_spd = Game.const_int("E_%s_SPD" % upper)
	e_camp = CAMPS.get(enemy_id, "")
	boss = BossRules.make(enemy_id, self)
	if boss != null:
		first_clear = not (flags is Dictionary and bool((flags as Dictionary).get("boss_%d" % boss.number(), false)))
		learned = _taught_by(boss.number()) if first_clear else ""
		boss.setup(ctx)
	exposed = false
	round_no = 1
	outcome = ""
	tier = ""


## Lines before the first round: the enemy's opening line, and the camp match-up when the Chip carries one.
func intro_events() -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	events.append(_bark("intro"))
	if boss != null:
		events.append_array(boss.intro_events())
	var mult := _faction()
	if mult > 1.0:
		events.append(_ev("battle_faction_adv"))
	elif mult < 1.0:
		events.append(_ev("battle_faction_dis"))
	return events


# ---- a round ----

## Opens a round: works out the block Besserwissern puts on the action the player used last, and returns `intent()`.
func begin_round() -> Dictionary:
	_begun = true
	blocked = last_action if enemy_id == "troll_pedant" and round_no >= 2 and ACTIONS.has(last_action) else ""
	if boss != null:
		boss.begin_round()
	return intent()


## What the enemy shows before the player chooses: `{special, key, text}`. `special` is the "!" over its head.
func intent() -> Dictionary:
	if boss != null:
		return boss.intent()
	var next := e_actions + 1
	var key := "battle_intent_plain"
	var special := false
	match enemy_id:
		"troll_bait":
			if next % Game.const_int("TRICK_BAIT_PERIOD") == 0:
				special = true
				key = "battle_trick_bait_intent"
		"troll_whiner":
			special = next % Game.const_int("TRICK_WHINER_PERIOD") == 0
		"fan_nvidja":
			special = next % Game.const_int("TRICK_NVIDJA_PERIOD") == 0
		"bot_scalper":
			if next == Game.const_int("TRICK_SCALPER_STEAL_ROUND"):
				special = true
			elif next < Game.const_int("TRICK_SCALPER_STEAL_ROUND"):
				key = "battle_trick_scalper_aim"
		"troll_pedant":
			if not blocked.is_empty():
				key = "battle_trick_pedant_block"
		"mod_fake":
			if next % Game.const_int("TRICK_FAKE_PERIOD") == 0:
				special = true
				key = "battle_trick_fake_intent"
	if special and key == "battle_intent_plain":
		key = "battle_intent_special"
	return {"special": special, "key": key, "text": Loc.text(key, {"enemy": enemy_name})}


## Why `action` cannot be taken now: "blocked" (Besserwissern), "focus" (Special without enough FOCUS), "quote" (Citera before there is
## anything to quote), "items" (nothing to use),
## "" when it can. A refused action does not take the turn.
func check(action: String, item_index := -1) -> String:  # `item_index` is also the Special's place in `specials`
	if boss != null:
		var why := boss.refuse(action)
		if not why.is_empty():
			return why
	if action == "flee":
		return ""
	if action == "special":
		var id := special_at(item_index)
		_refused_special = id
		if special_blocked(id):
			return "blocked"
		if focus < special_cost(id):
			return "focus"
		if id == "citera" and round_no < Game.const_int("SPECIAL_CITERA_MIN_ROUND"):
			return "quote"
		return ""
	if action == blocked and not blocked.is_empty():
		return "blocked"
	if action == "item":
		var items := usable_items()
		if items.is_empty() or item_index >= items.size():
			return "items"
	return ""


## The consumables the Item menu offers: `{item_id, grade, qty, name, index}` (`index` is the stack in `inventory`).
## The Ignoreringslista is for the overworld and is left out.
func usable_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in inventory.size():
		var stack := inventory[i]
		var item := _item(String(stack.get("item_id", "")))
		if item.is_empty() or item.type != "consumable" or int(stack.get("qty", 0)) <= 0:
			continue
		var effects := _effects(String(item.effect))
		if effects.has("repel") and effects.size() == 1:
			continue
		out.append({"item_id": stack.item_id, "grade": String(stack.get("grade", "bra_produkt")), "qty": int(stack.qty), "name": Loc.text("item_%s_name" % stack.item_id), "index": i})
	return out


## Plays one round with the player's choice ("attack", "defend", "special", "item" with the position in `usable_items()`,
## or "flee") and returns the events. A refused action returns one event with `fx` "refused" and changes nothing.
func play_round(action: String, item_index := -1) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if not outcome.is_empty():
		return events
	if not _begun:
		begin_round()
	var reason := check(action, item_index)
	if not reason.is_empty():
		events.append(_refusal(reason))
		return events
	_begun = false
	_action = action
	if action == "item" and quick_ready():
		_quick_item(item_index, events)
		return events
	if e_spd > Game.const_int("SPD_PLAYER"):
		_enemy_turn(events)
		if outcome.is_empty():
			_player_turn(action, item_index, events)
	else:
		_player_turn(action, item_index, events)
		if outcome.is_empty():
			_enemy_turn(events)
	if outcome.is_empty():
		_end_round(events)
	return events


## The numbers a scene shows, as they are now.
func view() -> Dictionary:
	return {
		"hp": hp, "max_hp": max_hp, "focus": focus, "tilt": tilt, "lagg": lagg,
		"e_hp": e_hp, "e_max_hp": e_max_hp, "copies": copies, "stacks": stacks, "reflect": reflect, "staggered": staggered, "exposed": exposed,
		"blocked": blocked, "round": round_no, "boss": boss.view() if boss != null else {},
	}


## The result for the EncounterManager (`{outcome, hp, likes_delta, points_delta, items_gained, items_lost, tier}`), plus
## `rounds` and `drop` for the result screen. The manager adds the enemy's Likes and Points and the defeat cost itself.
func result() -> Dictionary:
	if boss != null:
		return _boss_result()
	var lost: Array[Dictionary] = []
	for used in items_used:
		lost.append(used.duplicate())
	if escaped and not stolen_item.is_empty():
		lost.append(stolen_item.duplicate())
	var gained: Array[Dictionary] = []
	if outcome == OUTCOME_WIN and not drop.is_empty() and not drop_full:
		gained.append({"item_id": drop.item_id, "grade": drop.grade, "qty": 1})
	var likes_delta := 0
	if outcome == OUTCOME_LOSE or escaped:
		likes_delta = -stolen_likes
	return {
		"outcome": outcome, "hp": hp, "likes_delta": likes_delta, "points_delta": 0, "items_gained": gained, "items_lost": lost,
		"tier": tier, "rounds": round_no, "drop": drop.duplicate(), "drop_full": drop_full,
	}


## The result tier of a win by the HP share left and the rounds it took (docs/GDD-systems.md section 4).
func tier_for(hp_left: int, rounds: int) -> String:
	var share := float(hp_left) / float(max_hp)
	if share >= Game.const_float("B_TIER_TOPPKLASS_HP") and rounds <= Game.const_int("B_TIER_TOPPKLASS_ROUNDS"):
		return "toppklass"
	if share >= Game.const_float("B_TIER_UTMARKT_HP") and rounds <= Game.const_int("B_TIER_UTMARKT_ROUNDS"):
		return "utmarkt"
	if share >= Game.const_float("B_TIER_BRA_HP") and rounds <= Game.const_int("B_TIER_BRA_ROUNDS"):
		return "bra"
	return "missar"


## A boss battle's result (docs/GDD-bosses.md section 2): `clear` on a win and `fail` on a defeat or a locked thread. A fail costs nothing:
## full HP, the items the try used are not lost. A clear pays the boss's Likes and Points times the tier, on the first clear only.
func _boss_result() -> Dictionary:
	var cleared := outcome == OUTCOME_WIN
	var likes_delta := 0
	var points_delta := 0
	var lost: Array[Dictionary] = []
	if cleared:
		for used in items_used:
			lost.append(used.duplicate())
		if first_clear:
			var mult := Game.const_float(EncounterManager.TIER_MULT_KEYS.get(tier, "RESULT_MULT_BRA"))
			likes_delta = EncounterManager.round_half_up(Game.const_float("BB%d_CLEAR_LIKES" % boss.number()) * mult)
			points_delta = EncounterManager.round_half_up(Game.const_float("BB_CLEAR_POINTS") * mult)
	return {
		"outcome": "clear" if cleared else "fail", "hp": hp if cleared else max_hp, "likes_delta": likes_delta, "points_delta": points_delta,
		"items_gained": [], "items_lost": lost, "tier": tier if cleared else "", "rounds": round_no, "drop": {}, "drop_full": false,
		"first_clear": first_clear, "locked": outcome == OUTCOME_TIMEOUT, "refunded": 0 if cleared else _items_used_count(),
		"learned": learned if cleared else "",
	}


func _items_used_count() -> int:
	var count := 0
	for used in items_used:
		count += int(used.qty)
	return count


## The tier of a boss clear: the HP share left alone, a boss fight has no round budget (`BB_TIER_*`).
func boss_tier_for(hp_left: int) -> String:
	var share := float(hp_left) / float(max_hp)
	if share >= Game.const_float("BB_TIER_TOPPKLASS_HP"):
		return "toppklass"
	if share >= Game.const_float("BB_TIER_UTMARKT_HP"):
		return "utmarkt"
	return "bra" if share >= Game.const_float("BB_TIER_BRA_HP") else "missar"


# ---- the player's turn ----

func _player_turn(action: String, item_index: int, events: Array[Dictionary]) -> void:
	var tilt_on := tilt > 0
	var lagg_on := lagg > 0
	var reflect_on := reflect > 0
	last_action = action
	last_taken = _taken_since
	_taken_since = 0
	if action == "special":
		special_id = special_at(item_index)
	match action:
		"attack":
			_player_attack(events, tilt_on, lagg_on)
		"defend":
			_player_defend(events)
		"special":
			_player_special(events, tilt_on, lagg_on, reflect_on)
		"item":
			_player_item(item_index, events)
		"flee":
			_player_flee(events)
	_tell_last_stand(events)
	if boss != null:
		boss.after_player(action, events)
	if outcome.is_empty() and e_hp <= 0:
		_enemy_down(events)
	if not outcome.is_empty():
		return
	if tilt_on and tilt > 0:  # an Omstartsknapp used this turn already cleared it
		tilt -= 1
		if tilt == 0:
			events.append(_ev("battle_status_tilt_off"))
	if lagg_on and lagg > 0:
		lagg -= 1
		if lagg == 0:
			events.append(_ev("battle_status_lagg_off"))
	if reflect_on:
		reflect = maxi(reflect - 1, 0)
	if boss == null and e_hp > 0 and not _low_said and float(e_hp) / float(e_max_hp) < LOW_HP_SHARE:
		_low_said = true
		events.append(_bark("low"))


func _player_attack(events: Array[Dictionary], tilt_on: bool, lagg_on: bool) -> void:
	var acc := Game.const_float("B_ACC_ATTACK") - (Game.const_float("TILT_ACC_PENALTY") if tilt_on else 0.0)
	if boss != null:
		acc -= boss.acc_penalty("attack")
	if not _roll_hit(acc) and not _second_chance(acc, events, ""):
		events.append(_ev(_variant("battle_log_miss"), {}, "player_miss"))
		return
	var crit := _roll_crit()
	var mult := _variance() * _faction()
	if crit:
		mult *= Game.const_float("B_CRIT_MULT")
	if lagg_on:
		mult *= 1.0 - Game.const_float("LAGG_DAMAGE_PENALTY")
	if staggered:
		mult *= Game.const_float("TRICK_BAIT_STAGGER_MULT")
		staggered = false
	if boss != null:
		mult *= boss.player_mult("attack")
	var dmg := _damage(float(atk), 1.0 * mult, e_def)
	dmg = _deal(dmg, "attack")
	events.append(_ev("battle_log_crit" if crit else _variant("battle_log_attack"), {"n": dmg}, "player_hit", {"dmg": dmg, "crit": crit}))


func _player_defend(events: Array[Dictionary]) -> void:
	var heal := mini(maxi(roundi(max_hp * Game.const_float("B_DEFEND_HEAL_PCT")), 2), max_hp - hp)
	hp += heal
	var gained := mini(Game.const_int("B_FOCUS_GAIN_DEFEND"), Game.const_int("B_FOCUS_MAX") - focus)
	focus += gained
	# The line tells only what fitted: at full HP "+0 HP" would be a lie, and so would "+2 Fokus" at a full bar.
	var key := "battle_log_defend"
	if heal == 0 and gained == 0:
		key = "battle_log_defend_both_full"
	elif heal == 0:
		key = "battle_log_defend_full"
	elif gained == 0:
		key = "battle_log_defend_focus_full"
	var keys: Array[String] = [key]
	if stacks > 0:
		stacks = 0
		keys.append("battle_trick_intal_reset")
	events.append(_ev(keys, {"hp": heal, "n": gained}, "defend", {"heal": heal}))


func _player_special(events: Array[Dictionary], tilt_on: bool, lagg_on: bool, reflect_on: bool) -> void:
	var id := special_id
	focus -= special_cost(id)
	if id == "citera":
		_citera(events, reflect_on)
		return
	var row := special_row(id)
	var source := "special" if id == "kallhanvisning" else id  # a boss tells Källhänvisning (Stortrollet's charge) from the others by it
	var extra: Array[String] = []
	if id == "kylpasta":  # it cools first, so the Tilt it cures does not spoil its own roll
		if stacks > 0:
			stacks = 0
			extra.append("battle_trick_intal_reset")
		if tilt > 0:
			tilt = 0
			tilt_on = false
			extra.append("battle_status_tilt_off")
		if lagg > 0:
			lagg = 0
			lagg_on = false
			extra.append("battle_status_lagg_off")
	var acc := Game.const_float(String(row.accuracy)) - (Game.const_float("TILT_ACC_PENALTY") if tilt_on else 0.0)
	if boss != null:
		acc -= boss.acc_penalty(source)
	if id == "faktakoll":  # it breaks Besserwissern's block for the next round and goes through Nvidja-fanboy's Studs, which it ends
		if enemy_id == "troll_pedant":
			extra.append("battle_log_faktakoll_pedant")
		last_action = ""
		if reflect > 0:
			reflect = 0
			reflect_on = false
			extra.append("battle_log_faktakoll_studs")
	if not _roll_hit(acc) and not _second_chance(acc, events, id):
		var missed: Array[String] = [_special_key(id, "_miss")]
		missed.append_array(extra)
		events.append(_ev(missed, {}, "player_miss"))
		return
	var mult := Game.const_float(String(row.power)) * _variance() * _faction()
	if lagg_on:
		mult *= 1.0 - Game.const_float("LAGG_DAMAGE_PENALTY")
	if boss != null:
		mult *= boss.player_mult(source)
	var dmg := _damage(float(atk), mult, e_def)
	if reflect_on:  # Exklusiv funktion: the Special bounces back at full damage
		var taken := _hurt_player(dmg)
		events.append(_ev("battle_trick_nvidja_reflect", {"hp": taken}, "player_hit_back", {"dmg": taken}))
		return
	dmg = _deal(dmg, source)
	var keys: Array[String] = [_special_key(id, "")]
	if id == "kallhanvisning" and copies > 0:
		copies = 0
		keys.append("battle_log_special_clear")
	keys.append_array(extra)
	events.append(_ev(keys, {"n": dmg}, "player_special", {"dmg": dmg}))


## Citera: the hit the enemy last landed, thrown back; it never misses, ignores DEF and the dice, is at least 1 (docs/GDD-bosses.md section 4).
func _citera(events: Array[Dictionary], reflect_on: bool) -> void:
	var dmg := maxi(last_taken, 1)
	if boss != null:
		dmg = maxi(roundi(float(dmg) * boss.player_mult("citera")), 1)
	if reflect_on:
		var taken := _hurt_player(dmg)
		events.append(_ev("battle_trick_nvidja_reflect", {"hp": taken}, "player_hit_back", {"dmg": taken}))
		return
	dmg = _deal(dmg, "citera")
	events.append(_ev("battle_log_citera", {"n": dmg}, "player_special", {"dmg": dmg}))


## The log line of a Special: Källhänvisning keeps the keys it always had.
func _special_key(id: String, suffix: String) -> String:
	return "battle_log_special" + suffix if id == "kallhanvisning" else "battle_log_%s%s" % [id, suffix]


func _player_item(item_index: int, events: Array[Dictionary]) -> void:
	var picked := usable_items()[clampi(item_index, 0, usable_items().size() - 1)]
	var stack := inventory[int(picked.index)]
	var item := _item(String(picked.item_id))
	var power := _grade_power(String(picked.grade))
	var keys: Array[String] = ["battle_log_item_use"]
	var vars := {"item": picked.name}
	var healed := 0
	var effects := _effects(String(item.effect))
	if effects.has("heal"):
		healed = mini(roundi(_const_or_number(String(effects.heal)) * power), max_hp - hp)
		hp += healed
		if healed > 0:
			keys.append("battle_log_item_heal")
		vars["hp"] = healed
	if effects.has("cure"):
		var had_tilt := tilt > 0
		var had_lagg := lagg > 0
		tilt = 0
		lagg = 0
		if had_tilt and had_lagg:
			keys.append("battle_log_item_cure_both")
		elif had_tilt:
			keys.append("battle_log_item_cure_tilt")
		elif had_lagg:
			keys.append("battle_log_item_cure_lagg")
	if effects.has("focus"):
		var focus_before := focus
		focus = mini(focus + roundi(_const_or_number(String(effects.focus)) * power), Game.const_int("B_FOCUS_MAX"))
		vars["n"] = focus - focus_before
		if focus > focus_before:
			keys.append("battle_log_item_focus")
	if effects.has("clear_copies") and copies > 0:
		copies = 0
		keys.append("battle_log_special_clear")
	stack["qty"] = int(stack.qty) - 1
	_note_used(String(picked.item_id), String(picked.grade))
	events.append(_ev(keys, vars, "heal" if healed > 0 else "item", {"heal": healed}))
	if enemy_id == "fan_amdo":  # Värde för pengarna
		var back := mini(roundi(e_max_hp * Game.const_float("TRICK_AMDO_HEAL_PCT")), e_max_hp - e_hp)
		e_hp += back
		if back > 0:
			events.append(_ev("battle_trick_amdo_heal", {"hp": back}, "enemy_heal", {"heal": back}))
	if effects.has("volt"):  # after the heal, so a Voltpryl that kills is not undone by it
		_volt(effects, events)


## The Voltpryl (con_voltpryl, sold by Överklockaren): it hits for VOLT_POWER times an Attack, cannot miss and is not an
## Attack or a Special (Betestrollet's counter and Nvidja's Studs leave it alone). With VOLT_BACKFIRE_CHANCE it backfires
## instead: no hit, and the player takes VOLT_BACKFIRE_PCT of max HP, never more than leaves 1 HP. Lagg and the camp
## match-up count like they do for every other hit; Tilt does not, there is no aim.
func _volt(effects: Dictionary, events: Array[Dictionary]) -> void:
	var blows := bool(forced.volt) if forced.has("volt") else rng.randf() < _const_or_number(String(effects.get("backfire", "0")))
	if blows:
		var dmg := mini(maxi(roundi(max_hp * Game.const_float("VOLT_BACKFIRE_PCT")), 1), maxi(hp - 1, 0))
		var taken := _hurt_player(dmg)
		events.append(_ev("item_con_voltpryl_boom" if taken > 0 else "item_con_voltpryl_boom_safe", {"hp": taken}, "player_hit_back", {"dmg": taken}))
		return
	var mult := _const_or_number(String(effects.volt)) * _variance() * _faction()
	if lagg > 0:
		mult *= 1.0 - Game.const_float("LAGG_DAMAGE_PENALTY")
	if boss != null:
		mult *= boss.player_mult("volt")
	var hit := _damage(float(atk), mult, e_def)
	hit = _deal(hit, "volt")
	events.append(_ev("item_con_voltpryl_hit", {"n": hit}, "player_hit", {"dmg": hit, "crit": false}))


func _player_flee(events: Array[Dictionary]) -> void:
	var ok := bool(forced.flee) if forced.has("flee") else rng.randf() < Game.const_float("B_FLEE_CHANCE")
	if ok:
		events.append(_ev("battle_log_flee_ok", {}, "flee_ok"))
		_finish(OUTCOME_FLEE)
	else:
		events.append(_ev("battle_log_flee_fail", {}, "flee_fail"))


func _enemy_down(events: Array[Dictionary]) -> void:
	events.append(_ev("battle_log_enemy_out", {}, "enemy_out"))
	events.append(_bark("defeat"))
	_finish(OUTCOME_WIN)
	if not stolen_item.is_empty():
		events.append(_ev("battle_trick_scalper_recover_item", {"item": Loc.text("item_%s_name" % stolen_item.item_id)}))
		stolen_item = {}
	elif stolen_likes > 0:
		events.append(_ev("battle_trick_scalper_recover_likes"))
		stolen_likes = 0


# ---- the enemy's turn ----

func _enemy_turn(events: Array[Dictionary]) -> void:
	e_actions += 1
	if boss != null:
		boss.enemy_turn(events)
		_enemy_turn_over(events)
		return
	match enemy_id:
		"troll_bait":
			if e_actions % Game.const_int("TRICK_BAIT_PERIOD") == 0:
				_bait(events)
			else:
				_hit(events)
		"troll_whiner":
			if e_actions % Game.const_int("TRICK_WHINER_PERIOD") == 0:
				trick_gnall(events)
			else:
				var dealt := _hit(events)
				if dealt > 0 and hp > 0 and _action != "defend":
					_whiner_steal(events)
		"bot_spam":
			_spam(events)
		"bot_scalper":
			_scalper(events)
		"fan_intal":
			trick_intal(events)
		"fan_nvidja":
			if e_actions % Game.const_int("TRICK_NVIDJA_PERIOD") == 0:
				reflect = Game.const_int("TRICK_NVIDJA_REFLECT_ROUNDS")
				events.append(_ev("battle_trick_nvidja_up", {}, "enemy_special"))
			else:
				_hit(events)
		"mod_fake":
			if e_actions % Game.const_int("TRICK_FAKE_PERIOD") == 0:
				trick_password(events)
			else:
				_hit(events)
		_:  # Besserwissern and the AMDÖ-fanboy hit every turn
			_hit(events)
	_enemy_turn_over(events)


## The wild enemies' tricks that Stortrollet borrows on his last page (docs/GDD-bosses.md section 3.4): the same code, so every answer the
## player learned in the wild fights still works (Defend resets the stack, a Special wipes the copies, an Omstartsknapp cures Tilt).
func trick_intal(events: Array[Dictionary]) -> void:
	_hit(events, 1.0 + Game.const_float("TRICK_INTAL_STACK_DMG") * stacks)
	if hp > 0 and stacks < Game.const_int("TRICK_INTAL_STACK_MAX"):
		stacks += 1
		events.append(_ev("battle_trick_intal_stack", {}, "enemy_special"))


func trick_spam(events: Array[Dictionary]) -> void:
	_spam(events)


## Falsk moderator's "!" turn, "Ange lösenord" (1.4.0): the only right answer is to refuse. A Defend refuses: no hit, and from then on the
## player's hits deal TRICK_FAKE_EXPOSED_MULT, since a moderator who asks for a password is no moderator (rule twelve of S2). Anything
## else gives it away: every FOCUS point goes and a hit of TRICK_FAKE_PHISH_MULT lands. Grindvakten (boss 5) asks the same in his CAPTCHA.
func trick_password(events: Array[Dictionary]) -> void:
	if _action == "defend":
		var again := exposed
		exposed = true
		events.append(_ev("battle_trick_fake_refuse_again" if again else "battle_trick_fake_refuse", {}, "enemy_special"))
		return
	var lost := focus
	focus = 0
	var dealt := 0
	if _roll_enemy_hit():
		dealt = _hurt_player(_enemy_damage(e_atk * Game.const_float("TRICK_FAKE_PHISH_MULT")))
	events.append(_ev("battle_trick_fake_phish", {"n": lost, "hp": dealt}, "enemy_hit" if dealt > 0 else "steal", {"dmg": dealt}))


## Gnällspiken's Gnäll turn: Tilt and no damage.
func trick_gnall(events: Array[Dictionary]) -> void:
	tilt = Game.const_int("TILT_ROUNDS")
	events.append(_ev(["battle_trick_whiner_gnall", "battle_status_tilt_on"], {"n": Game.const_int("TILT_ROUNDS")}, "enemy_special"))


## Besserwissern's block on the action used last turn (`begin_round` sets it for him; a boss that borrows it sets it after).
func trick_block() -> void:
	blocked = last_action if round_no >= 2 and ACTIONS.has(last_action) else ""


## After the enemy's move: the player's defeat, or the enemy's bark (a boss has its barks on the player's hits instead).
func _enemy_turn_over(events: Array[Dictionary]) -> void:
	_tell_last_stand(events)
	if hp <= 0 and outcome.is_empty():
		events.append(_bark("win", "player_out"))
		_finish(OUTCOME_LOSE)
	elif boss == null and outcome.is_empty() and _flavor.randf() < BARK_CHANCE:
		var barks := maxi(Loc.series("enemy_%s_bark" % enemy_id.get_slice("_", 1)).size(), 1)  # two, or three (Spambotten)
		events.append(_bark("bark_%d" % _flavor.randi_range(1, barks)))


## An ordinary hit: ACC_ENEMY to land, damage from the enemy's ATK, halved while the player defends. Returns the damage
## dealt (0 when it missed). `atk_mult` and `extra` are the move's own factors.
func _hit(events: Array[Dictionary], atk_mult := 1.0, emit := true) -> int:
	var dealt := 0
	if _roll_enemy_hit():
		dealt = _hurt_player(_enemy_damage(e_atk * atk_mult))
	if emit:
		events.append(_hit_event(dealt))
	return dealt


func _hit_event(dealt: int) -> Dictionary:
	if dealt > 0:
		return _ev(_variant("battle_log_enemy_hit"), {"hp": dealt}, "enemy_hit", {"dmg": dealt})
	return _ev(_variant("battle_log_enemy_miss"), {}, "enemy_miss")


## Betestrollet's "!" turn: a plain Attack is countered at TRICK_BAIT_COUNTER_MULT, a Defend staggers it (the next Attack
## deals TRICK_BAIT_STAGGER_MULT), anything else leaves the bait hanging.
func _bait(events: Array[Dictionary]) -> void:
	if _action == "attack" and not invincible:
		var dmg := _hurt_player(_enemy_damage(e_atk * Game.const_float("TRICK_BAIT_COUNTER_MULT")))
		events.append(_ev("battle_trick_bait_counter", {"hp": dmg}, "enemy_hit", {"dmg": dmg}))
	elif _action == "defend":
		staggered = true
		events.append(_ev("battle_trick_bait_stagger", {}, "enemy_special"))
	else:
		events.append(_hit_event(0))


func _whiner_steal(events: Array[Dictionary]) -> void:
	var taken := mini(Game.const_int("TRICK_WHINER_STEAL"), likes - stolen_likes)
	if taken > 0:
		stolen_likes += taken
		events.append(_ev("battle_trick_whiner_steal_one" if taken == 1 else "battle_trick_whiner_steal_other", {"n": taken}, "steal", {"n": taken}))


## Spambotten hits with itself and every copy it already has (one line, the sum), then adds a copy; the third applies Lagg.
func _spam(events: Array[Dictionary]) -> void:
	var dealt := 0
	if _roll_enemy_hit():
		dealt += _hurt_player(_enemy_damage(e_atk))
	var copy_atk := Game.const_float("TRICK_SPAM_COPY_ATK") * (1.0 + Game.const_float("LVL_ATK_STEP") * float(level - 1))
	for i in copies:
		if _roll_enemy_hit():
			dealt += _hurt_player(_enemy_damage(copy_atk))
	events.append(_hit_event(dealt))
	if hp > 0 and copies < Game.const_int("TRICK_SPAM_COPY_MAX"):
		copies += 1
		events.append(_ev("battle_trick_spam_clone", {}, "enemy_special"))
		if copies == Game.const_int("TRICK_SPAM_COPY_MAX"):
			lagg = Game.const_int("LAGG_ROUNDS")
			events.append(_ev(["battle_trick_spam_lagg", "battle_status_lagg_on"], {"n": Game.const_int("LAGG_ROUNDS")}, "enemy_special"))


## Skalpbotten: round 1 it lines up, in round TRICK_SCALPER_STEAL_ROUND it snatches an item (or Likes when the bag has no
## consumable), then it leaves at the end of that round unless the player has beaten it.
func _scalper(events: Array[Dictionary]) -> void:
	if e_actions != Game.const_int("TRICK_SCALPER_STEAL_ROUND"):
		return
	var pool: Array[int] = []
	for i in inventory.size():
		var item := _item(String(inventory[i].get("item_id", "")))
		if not item.is_empty() and item.type == "consumable" and int(inventory[i].qty) > 0:
			pool.append(i)
	if not pool.is_empty():
		var stack := inventory[pool[_flavor.randi_range(0, pool.size() - 1)]]
		stack["qty"] = int(stack.qty) - 1
		stolen_item = {"item_id": stack.item_id, "grade": String(stack.get("grade", "bra_produkt")), "qty": 1}
		events.append(_ev("battle_trick_scalper_steal_item", {"item": Loc.text("item_%s_name" % stack.item_id)}, "steal"))
	else:
		var amount := mini(mini(maxi(floori(likes * Game.const_float("TRICK_SCALPER_LIKES_PCT")), 1), Game.const_int("TRICK_SCALPER_LIKES_CAP")), likes)
		if amount > 0:
			stolen_likes += amount
			events.append(_ev("battle_trick_scalper_steal_likes_one" if amount == 1 else "battle_trick_scalper_steal_likes_other", {"n": amount}, "steal", {"n": amount}))


# ---- the end of a round ----

func _end_round(events: Array[Dictionary]) -> void:
	if boss != null:
		boss.end_round(events)
	if enemy_id == "bot_scalper" and e_actions >= Game.const_int("TRICK_SCALPER_STEAL_ROUND"):
		escaped = true
		events.append(_ev("battle_trick_scalper_flee", {}, "enemy_flee"))
		_finish(OUTCOME_TIMEOUT)
		return
	if _action != "defend":  # a Defend already gained its FOCUS
		focus = mini(focus + Game.const_int("B_FOCUS_GAIN"), Game.const_int("B_FOCUS_MAX"))
	round_no += 1
	var limit := boss.limit() if boss != null else Game.const_int("B_TURN_LIMIT")
	if round_no > limit:
		round_no = limit
		events.append(_ev("boss_locked" if boss != null else "battle_log_turn_limit", {}, "enemy_flee"))
		_finish(OUTCOME_TIMEOUT)


func _finish(result_outcome: String) -> void:
	outcome = result_outcome
	_begun = false
	if outcome == OUTCOME_WIN:
		tier = boss_tier_for(hp) if boss != null else tier_for(hp, round_no)
		if boss == null:
			_roll_drop()
	elif outcome == OUTCOME_FLEE or (outcome == OUTCOME_TIMEOUT and not escaped):
		# no reward and no penalty: what Gnällspiken took comes back
		stolen_likes = 0
		if not stolen_item.is_empty():
			_give_back(stolen_item)
			stolen_item = {}


## The win's consumable (docs/GDD-systems.md section 4): DROP_CHANCE times the repeat decay, uniform over the six consumables.
## Off until the inventory (S9) exists to take it (`B_DROPS_ENABLED`).
func _roll_drop() -> void:
	drop = {}
	drop_full = false
	if Game.const_int("B_DROPS_ENABLED") == 0 and not forced.has("drop"):
		return
	var lucky := bool(forced.drop) if forced.has("drop") else rng.randf() < Game.const_float("DROP_CHANCE") * _repeat_mult
	if not lucky:
		return
	var pool: Array[String] = []
	for item_id in _item_table():
		var item := _item_table()[item_id]
		if item.type == "consumable" and String(item.source).split(";").has("drop"):
			pool.append(item_id)
	if pool.is_empty():
		return
	var picked := pool[rng.randi_range(0, pool.size() - 1)]
	drop = {"item_id": picked, "grade": String(_item(picked).award), "name": Loc.text("item_%s_name" % picked)}
	drop_full = _inventory_full(picked)


## No free stack and no stack of that item with room (INV_SLOTS stacks of at most STACK_MAX).
func _inventory_full(item_id: String) -> bool:
	for stack in inventory:
		if stack.get("item_id") == item_id and int(stack.get("qty", 0)) < Game.const_int("STACK_MAX"):
			return false
	var stacks_held := 0
	for stack in inventory:
		if int(stack.get("qty", 0)) > 0:
			stacks_held += 1
	return stacks_held >= Game.const_int("INV_SLOTS")


# ---- dice and damage ----

func _roll_hit(chance: float) -> bool:
	if forced.has("hit"):
		return bool(forced.hit)
	return rng.randf() < clampf(chance, 0.05, 1.0)


func _roll_enemy_hit() -> bool:
	if invincible:
		return false
	return _roll_hit(Game.const_float("B_ACC_ENEMY"))


func _roll_crit() -> bool:
	if forced.has("crit"):
		return bool(forced.crit)
	return rng.randf() < Game.const_float("B_CRIT_CHANCE")


func _variance() -> float:
	if forced.has("var"):
		return float(forced["var"])
	return rng.randf_range(Game.const_float("B_VAR_MIN"), Game.const_float("B_VAR_MAX"))


## floor(ATK x power x variance x crit x faction x k / (k + DEF)), at least 1; `mult` carries every factor but ATK and DEF.
func _damage(attack: float, mult: float, defence: int) -> int:
	var k := Game.const_float("B_DEF_K")
	return maxi(floori(attack * mult * k / (k + float(defence))), 1)


## The damage an enemy move deals to the player: the camp factor (their camp against yours), the Defend reduction.
func _enemy_damage(attack: float) -> int:
	var mult := _variance() * _enemy_faction()
	if _action == "defend":
		mult *= Game.const_float("B_DEFEND_REDUCTION")
	return _damage(attack, mult, def)


func _hurt_player(dmg: int) -> int:
	if invincible:
		return 0
	var taken := mini(dmg, hp)
	if taken >= hp and not _last_stand_spent and rank >= Game.const_int("LAST_STAND_PERK_MIN_RANK"):  # Sista ordet
		_last_stand_spent = true
		_last_stand_fired = true
		taken = hp - 1
	hp -= taken
	_taken_since += taken
	return taken


## The player's damage factor: TRI_ADV when the Chip's camp beats the enemy's, TRI_DIS when it loses, 1 otherwise.
func _faction() -> float:
	if Game.const_int("TRI_ENABLED") == 0 or camp.is_empty() or e_camp.is_empty() or camp == e_camp:
		return 1.0
	return Game.const_float("TRI_ADV") if BEATS.get(camp) == e_camp else Game.const_float("TRI_DIS")


## The enemy's damage factor is the other side of the same match-up: x0.8 against a camp it loses to, x1.25 against one that beats it.
func _enemy_faction() -> float:
	var mine := _faction()
	if mine > 1.0:
		return Game.const_float("TRI_DIS")
	if mine < 1.0:
		return Game.const_float("TRI_ADV")
	return 1.0


## The player's hit lands on the enemy (a boss decides where: Glödvolt's capacitors take it first). Returns the damage taken.
func _deal(dmg: int, source: String) -> int:
	if exposed:
		dmg = roundi(float(dmg) * Game.const_float("TRICK_FAKE_EXPOSED_MULT"))
	if boss != null:
		return boss.take_hit(dmg, source)
	e_hp = maxi(e_hp - dmg, 0)
	return dmg


# ---- the rank perks of a battle (V14) ----

## True while Snabbsvar (Entusiast) is unspent: the next Item does not take the turn.
func quick_ready() -> bool:
	return not _quick_spent and rank >= Game.const_int("QUICK_PERK_MIN_RANK")


## Snabbsvar: the Item is used and the round goes on as it was, so the enemy does not act, the statuses do not count down and Besserwissern's
## block, the last action and the damage Citera throws back stay what they were. What an Item does to the boss still counts.
func _quick_item(item_index: int, events: Array[Dictionary]) -> void:
	_quick_spent = true
	_player_item(item_index, events)
	events.append(_ev("battle_perk_quick"))
	_tell_last_stand(events)
	if boss != null:
		boss.after_player("item", events)
	if outcome.is_empty() and e_hp <= 0:
		_enemy_down(events)


## Andra chansen (Hedersmedlem): the first Attack or Special of a battle that misses is rolled once more. True when the second roll hits.
## The first miss is told in full (its own line and the "Missar målet" popup, `special` names the Special or is "" for an Attack), then
## the line of the perk, then the hit's or the miss's line of the second roll, so the player sees the try that failed before the new one.
func _second_chance(acc: float, events: Array[Dictionary], special: String) -> bool:
	if _retry_spent or rank < Game.const_int("RETRY_PERK_MIN_RANK"):
		return false
	_retry_spent = true
	events.append(_ev(_variant("battle_log_miss") if special.is_empty() else _special_key(special, "_miss"), {}, "player_miss"))
	events.append(_ev("battle_perk_retry"))
	return bool(forced.retry) if forced.has("retry") else _roll_hit(acc)


## Sista ordet (Legend): the line of a hit that `_hurt_player` cut to leave 1 HP, told after the hit's own line.
func _tell_last_stand(events: Array[Dictionary]) -> void:
	if _last_stand_fired:
		_last_stand_fired = false
		events.append(_ev("battle_perk_last_stand"))


# ---- what the bosses use (V12) ----

## The enemy's plain hit, with its line.
func plain_hit(events: Array[Dictionary], atk_mult := 1.0) -> int:
	return _hit(events, atk_mult)


## A hit that has to roll to land: the damage it dealt, or -1 for a miss.
func roll_hit_player(atk_mult: float) -> int:
	if not _roll_enemy_hit():
		return -1
	return _hurt_player(_enemy_damage(e_atk * atk_mult))


## A hit that always lands (a telegraphed move); the Defend reduction and the Konami invincibility still apply.
func sure_hit_player(atk_mult: float) -> int:
	return _hurt_player(_enemy_damage(e_atk * atk_mult))


## A hit that ignores the player's DEF and the Defend (a boss's shock, section 3.3 of docs/GDD-bosses.md): the HP it took.
func shock_player(dmg: int) -> int:
	return _hurt_player(dmg)


## Ends the fight when the player is down (after a shock in the player's own turn); the boss's line comes after the hit's.
func check_player_down(events: Array[Dictionary]) -> void:
	_enemy_turn_over(events)


## The line of an ordinary hit that dealt `dealt` (a miss line for 0).
func hit_event(dealt: int) -> Dictionary:
	return _hit_event(dealt)


## The action the player took this round ("attack", "defend" ...).
func last_player_action() -> String:
	return _action


## An event with the finished line of one or more string keys (the enemy's name is `{enemy}`).
func line_event(keys: Variant, vars: Dictionary = {}, fx := "none", extra: Dictionary = {}) -> Dictionary:
	return _ev(keys, vars, fx, extra)


## The boss's own line (`boss_<x>_<kind>`: intro, defeat, win, hit_1, phase2 ...), with its name on the tab.
func bark_event(kind: String, fx := "none") -> Dictionary:
	return _bark(kind, fx)


func flavor_roll() -> float:
	return _flavor.randf()


func flavor_int(low: int, high: int) -> int:
	return _flavor.randi_range(low, high)


# ---- the Specials (V13) ----

static func _special_table() -> Array[Dictionary]:
	if _specials.is_empty():
		for row in CsvTable.rows(SPECIALS_PATH):
			_specials.append(row)
	return _specials


func special_row(id: String) -> Dictionary:
	for row in _special_table():
		if row.id == id:
			return row
	return _special_table()[0]


## The Special at place `index` of `specials` (the first, Källhänvisning, for -1 or a place that is not there).
func special_at(index: int) -> String:
	return specials[index] if index >= 0 and index < specials.size() else specials[0]


func special_cost(id: String) -> int:
	return Game.const_int(String(special_row(id).cost))


func special_name(id: String) -> String:
	return Loc.text("battle_menu_special" if id == "kallhanvisning" else "battle_special_name_%s" % id)


## Besserwissern's block stops every Special but Faktakoll, which breaks it.
func special_blocked(id: String) -> bool:
	return blocked == "special" and id != "faktakoll"


## True when the menu row of `action` is blocked (a Special row opens a list, so it is blocked only while every Special in it is).
func menu_blocked(action: String) -> bool:
	if action == "special":
		for id in specials:
			if not special_blocked(id):
				return false
		return not blocked.is_empty()
	return action == blocked and not blocked.is_empty()


## The Special that clearing boss `number` teaches, "" for none (docs/GDD-bosses.md section 4).
static func _taught_by(number: int) -> String:
	for row in _special_table():
		if row.flag == "boss_%d" % number:
			return String(row.id)
	return ""


# ---- items ----

static func _item_table() -> Dictionary[String, Dictionary]:
	if _items.is_empty():
		for row in CsvTable.rows(ITEMS_PATH):
			_items[row.id] = row
	return _items


static func _item(item_id: String) -> Dictionary:
	return _item_table().get(item_id, {})


## `heal:HEAL_SMALL;cure:tilt+lagg` -> {heal: "HEAL_SMALL", cure: "tilt+lagg"}; a bare token (`clear_copies`) maps to "".
static func _effects(effect: String) -> Dictionary:
	var out := {}
	for token in effect.split(";", false):
		var parts := token.split(":", true, 1)
		out[parts[0]] = parts[1] if parts.size() > 1 else ""
	return out


static func _const_or_number(value: String) -> float:
	return value.to_float() if value.is_valid_float() else Game.const_float(value)


static func _grade_power(grade: String) -> float:
	return Game.const_float(GRADE_POWER_KEYS.get(grade, "GRADE_POWER_BRA"))


static func _camp_of_item(item_id: String) -> String:
	var camp_value := String(_effects(String(_item(item_id).get("effect", ""))).get("camp", ""))
	return "" if camp_value == "none" else camp_value


func _note_used(item_id: String, grade: String) -> void:
	for used in items_used:
		if used.item_id == item_id and used.grade == grade:
			used["qty"] = int(used.qty) + 1
			return
	items_used.append({"item_id": item_id, "grade": grade, "qty": 1})


func _give_back(stolen: Dictionary) -> void:
	for stack in inventory:
		if stack.get("item_id") == stolen.item_id and String(stack.get("grade", "")) == String(stolen.grade):
			stack["qty"] = int(stack.qty) + 1
			return
	inventory.append(stolen.duplicate())


# ---- events and text ----

func _ev(keys: Variant, vars: Dictionary = {}, fx := "none", extra: Dictionary = {}) -> Dictionary:
	var all_keys: Array = keys if keys is Array else [keys]
	var full := vars.duplicate()
	full["enemy"] = enemy_name
	var lines: PackedStringArray = []
	for key: String in all_keys:
		lines.append(Loc.text(key, full))
	var event := {"key": all_keys[0], "keys": all_keys, "text": "\n".join(lines), "fx": fx, "view": view()}
	event.merge(extra, true)
	return event


func _refusal(reason: String) -> Dictionary:
	match reason:
		"blocked":
			var own := "boss_%s_blocked" % enemy_id.get_slice("_", 1)  # a boss that blocks has its own words for it (Grindvakten, 1.4.0)
			return _ev(own if boss != null and Loc.has(own) else "battle_trick_pedant_blocked", {}, "refused", {"reason": reason})
		"focus":
			if _refused_special != "kallhanvisning" and not _refused_special.is_empty():
				return _ev("battle_log_focus_low_special", {"special": special_name(_refused_special), "n": special_cost(_refused_special)}, "refused", {"reason": reason})
			return _ev("battle_log_focus_low", {"n": Game.const_int("B_SPECIAL_COST")}, "refused", {"reason": reason})
		"quote":
			return _ev("battle_log_citera_none", {}, "refused", {"reason": reason})
		"boss":
			return _ev("boss_no_flee", {}, "refused", {"reason": reason})
	return _ev("battle_log_item_none", {}, "refused", {"reason": reason})


## One of `<prefix>_1`, `<prefix>_2`, ... for the enemy's own flavour or a log line.
func _variant(prefix: String) -> String:
	var keys := Loc.series(prefix)
	return keys[_flavor.randi_range(0, keys.size() - 1)] if not keys.is_empty() else prefix


## The enemy's own line (`enemy_<x>_<kind>`: intro, low, defeat, win, bark_1, bark_2), with its name on the tab.
func _bark(kind: String, fx := "none") -> Dictionary:
	var prefix := "boss" if boss != null else "enemy"
	var event := _ev("%s_%s_%s" % [prefix, enemy_id.get_slice("_", 1), kind], {}, fx)
	event["speaker"] = enemy_name
	return event

