# res://scripts/modes/boss_gpu.gd
class_name BossGpu
extends BossRules
## Boss 2, GrillForce Ugn 9000 (docs/GDD-bosses.md section 3.2). The state is the Heat gauge, nothing is hidden: it rises every round, a
## Defend cools it, and from the steam line it costs the player accuracy and makes the boss hit harder. The round in which the heat will
## reach 100 is shown in advance (the red "!", the Kokning, a blast a Defend halves), and the heat then resets and the boss is throttled
## for a round: it loses its turn and the player's damage is raised. Page 2 (half HP) heats faster and blasts harder.

const HEAT_CELLS := 8  ## the cells of the meter in the enemy plate, each 100 / this Heat

var heat := 0  ## 0 to 99; the boil-over resets it
var _boil := false  ## this round the heat will reach 100 by its end
var _throttled := false  ## this round is the throttle round
var _throttle_next := false
var _vent_at := 50  ## the steam line; a worn Cooler moves it up
var _steam_said := false


func _init() -> void:
	pages = 2


func setup(ctx: Dictionary) -> void:
	var equipment: Variant = ctx.get("equipment", {})
	var cooled := equipment is Dictionary and not String((equipment as Dictionary).get("cooler", "")).is_empty()
	_vent_at = Game.const_int("BB_GPU_VENT_AT") + (Game.const_int("BB_GPU_COOLER_SHIFT") if cooled else 0)


## The heat the end of a round adds.
func rise() -> int:
	var base := Game.const_int("BB_GPU_HEAT_RISE")
	return roundi(float(base) * Game.const_float("BB_GPU_P2_RISE_MULT")) if page_no == 2 else base


func steam() -> bool:
	return heat >= _vent_at


func _prepare() -> void:
	_throttled = _throttle_next
	_throttle_next = false
	_boil = not _throttled and heat + rise() >= 100


func intent() -> Dictionary:
	var key := "battle_intent_plain"
	var special := false
	var pose := "idle"
	var show := false
	if _throttled:
		key = "boss_gpu_intent_throttle"
		pose = "throttle"
		show = true
	elif _boil:
		key = "boss_gpu_intent_boil"
		special = true
		pose = "telegraph"
		show = true
	elif steam():
		key = "boss_gpu_intent_steam"
		show = true
	return {"special": special, "key": key, "text": Loc.text(key, {"enemy": r.enemy_name}), "show": show, "pose": pose, "window": _throttled}


func player_mult(_source: String) -> float:
	return Game.const_float("BB_GPU_THROTTLE_MULT") if _throttled else 1.0


func acc_penalty(source: String) -> float:
	return Game.const_float("BB_GPU_STEAM_ACC") if steam() and source != "volt" else 0.0


func after_player(action: String, events: Array[Dictionary]) -> void:
	if action == "defend":
		heat = maxi(heat - Game.const_int("BB_GPU_DEFEND_COOL"), 0)
	super(action, events)
	if page_no == 1 and r.e_hp > 0 and float(r.e_hp) <= float(r.e_max_hp) * Game.const_float("BB_GPU_P2_AT"):
		page_no = 2
		var event := r.bark_event("phase2")
		event["fx"] = "enemy_special"
		events.append(event)


func enemy_turn(events: Array[Dictionary]) -> void:
	if _throttled:
		events.append(r.bark_event("throttle"))
		events.append(r.line_event("boss_gpu_throttled", {}, "none"))
	elif _boil:
		var mult := Game.const_float("BB_GPU_BLAST_MULT") if page_no == 1 else Game.const_float("BB_GPU_P2_BLAST_MULT")
		var dealt := r.sure_hit_player(mult)
		events.append(r.line_event("boss_gpu_blast", {"hp": dealt}, "enemy_hit", {"dmg": dealt}))
	else:
		r.plain_hit(events, 1.0 + Game.const_float("BB_GPU_HEAT_ATK") * float(heat) / 100.0 if steam() else 1.0)


func end_round(events: Array[Dictionary]) -> void:
	if _throttled:  # cold: the gauge stays at the bottom for the round
		return
	if _boil:
		heat = 0
		_throttle_next = true
		_steam_said = false
		return
	heat = mini(heat + rise(), 99)  # a page change in the round can add more than the round was counted for
	if steam() and not _steam_said:
		_steam_said = true
		events.append(r.bark_event("vent_%d" % r.flavor_int(1, 2)))
	elif not steam():
		_steam_said = false


func status() -> Dictionary:
	if _throttled or _throttle_next:
		return {"status": Loc.text("boss_gpu_status_throttle"), "icon": ""}
	return {"status": Loc.text("boss_gpu_status_heat", {"n": heat}), "icon": ""}  # the steam is the hot cells of the meter and the round's intent line


## The heat meter: `HEAT_CELLS` cells for 100 Heat, the cells from the steam line on are hot, and the throttle round shows them all as throttled.
func gauge() -> Dictionary:
	var throttle := _throttled or _throttle_next
	return {"kind": "heat", "full": HEAT_CELLS if throttle else ceili(float(heat * HEAT_CELLS) / 100.0), "total": HEAT_CELLS, "hot_at": ceili(float(_vent_at * HEAT_CELLS) / 100.0), "throttle": throttle}


func pose() -> String:
	if _throttled or _throttle_next:
		return "throttle"
	return "telegraph" if _boil else "idle"
