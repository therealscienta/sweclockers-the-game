# res://scripts/modes/boss_beige.gd
class_name BossBeige
extends BossRules
## Boss 1, Beigetornet (docs/GDD-bosses.md section 3.1). Four rounds, the "Självtest": a hit, a floppy disk that chips FOCUS, a wind-up with
## no attack, and the ram. A Defend on the ram's round (the red "!") makes it ram the wall: it is dazed for the next round, in which the
## player's damage is doubled. Page 2 (at half HP) rams harder and its disks chip more.

const KINDS: Array[String] = ["hit", "disk", "windup", "ram"]

var _step := 0  ## the position in KINDS the next ordinary round has
var _kind := "hit"  ## this round: one of KINDS, or "dazed"
var _daze_next := false  ## the ram hit the wall: the next round is the daze round


func _init() -> void:
	pages = 2


func _prepare() -> void:
	if _daze_next:
		_kind = "dazed"
		_daze_next = false
	else:
		_kind = KINDS[_step]


func intent() -> Dictionary:
	var key := "battle_intent_plain"
	var special := false
	var pose := "idle"
	match _kind:
		"disk":
			key = "boss_beige_intent_disk"
		"windup":
			key = "boss_beige_telegraph_1"
			pose = "telegraph"
		"ram":
			key = "boss_beige_intent_ram"
			special = true
			pose = "telegraph"
		"dazed":
			key = "boss_beige_intent_dazed"
			pose = "dazed"
	return {"special": special, "key": key, "text": Loc.text(key, {"enemy": r.enemy_name}), "show": _kind != "hit", "pose": pose, "window": _kind == "dazed"}


func player_mult(_source: String) -> float:
	return Game.const_float("BB_BEIGE_DAZE_MULT") if _kind == "dazed" else 1.0


func after_player(action: String, events: Array[Dictionary]) -> void:
	super(action, events)
	if page_no == 1 and r.e_hp > 0 and float(r.e_hp) <= float(r.e_max_hp) * Game.const_float("BB_BEIGE_P2_AT"):
		page_no = 2
		var event := r.bark_event("phase2")
		event["fx"] = "enemy_special"
		events.append(event)


func enemy_turn(events: Array[Dictionary]) -> void:
	match _kind:
		"hit":
			r.plain_hit(events)
		"disk":
			_disk(events)
		"windup":
			events.append(r.line_event("boss_beige_telegraph_2", {}, "enemy_special"))
		"ram":
			_ram(events)
		"dazed":
			events.append(r.line_event("boss_beige_dazed", {}, "none"))
	if _kind != "dazed":
		_step = (_step + 1) % KINDS.size()


## A floppy disk: a lighter hit; one that lands chips the player's FOCUS.
func _disk(events: Array[Dictionary]) -> void:
	var dealt := r.roll_hit_player(Game.const_float("BB_BEIGE_DISK_MULT"))
	if dealt < 0:
		events.append(r.line_event("boss_beige_disk_miss", {}, "enemy_miss"))
		return
	var chip := Game.const_int("BB_BEIGE_DISK_FOCUS") if page_no == 1 else Game.const_int("BB_BEIGE_P2_DISK_FOCUS")
	var lost := mini(chip, r.focus)
	r.focus -= lost
	events.append(r.line_event("boss_beige_disk_hit", {"hp": dealt, "n": lost}, "enemy_hit", {"dmg": dealt}))


## The ram always lands (it is not a roll): a Defend halves it, as for every hit, and makes the boss ram the wall.
func _ram(events: Array[Dictionary]) -> void:
	var mult := Game.const_float("BB_BEIGE_RAM_MULT") if page_no == 1 else Game.const_float("BB_BEIGE_P2_RAM_MULT")
	var dealt := r.sure_hit_player(mult)
	var key := "boss_beige_ram_hit"
	if r.last_player_action() == "defend":
		_daze_next = true
		key = "boss_beige_ram_blocked"
	events.append(r.line_event(key, {"hp": dealt}, "enemy_hit", {"dmg": dealt}))


func status() -> Dictionary:
	if _daze_next or _kind == "dazed":
		return {"status": Loc.text("boss_beige_status_dazed"), "icon": ""}
	match _kind:
		"windup":
			return {"status": Loc.text("boss_beige_status_windup"), "icon": ""}
		"ram":
			return {"status": Loc.text("boss_beige_status_ram"), "icon": ""}
	return {"status": "", "icon": ""}


## Two pips: the wind-up fills the first, the round of the ram the second, and a boss that rammed the wall (or is dazed) has none.
func gauge() -> Dictionary:
	var full := 0
	if not _daze_next:
		full = 1 if _kind == "windup" else (2 if _kind == "ram" else 0)
	return {"kind": "pips", "full": full, "total": 2}


func pose() -> String:
	return "dazed" if _daze_next or _kind == "dazed" else "idle"
