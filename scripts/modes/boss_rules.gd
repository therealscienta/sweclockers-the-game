# res://scripts/modes/boss_rules.gd
class_name BossRules
extends RefCounted
## V12: what makes a boss battle (docs/GDD-bosses.md). `BattleRules` builds one of these for an enemy id that starts with `boss_` and asks it
## at the seams a wild enemy's pattern uses: the round's intent, the player's damage, the boss's whole turn, the end of the round, the view.
## The base class is a boss with no rule of its own (it hits every turn); `boss_beige.gd` and its siblings, one file per boss, override
## the hooks. Every number is a `BB_*` or `E_BOSS_*` row of data/constants.csv.

## Enemy id -> the number of its boss stage (the `boss_N` flag, the `BB<N>_CLEAR_LIKES` row).
const NUMBERS: Dictionary[String, int] = {"boss_beige": 1, "boss_gpu": 2, "boss_psu": 3, "boss_troll": 4}

var r: BattleRules
var page_no := 1  ## the page (phase) the fight is on, 1 to `pages`
var pages := 2
## Events a hit on the boss left behind (a popped capacitor, a page change): `after_player` appends them after the player's own event.
var followups: Array[Dictionary] = []
var _hit_this_turn := false
var _prepared := 0  ## the round `_prepare` last ran for


## The boss for `enemy_id`, or null for a wild enemy. The subclass is loaded by file name (`boss_beige.gd` for `boss_beige`), so this
## base class never names its children.
static func make(enemy_id: String, rules: BattleRules) -> BossRules:
	if not NUMBERS.has(enemy_id):
		return null
	var path := "res://scripts/modes/%s.gd" % enemy_id
	var script: GDScript = load(path) if ResourceLoader.exists(path) else load("res://scripts/modes/boss_rules.gd")
	var boss: BossRules = script.new()
	boss.r = rules
	return boss


func number() -> int:
	return NUMBERS.get(r.enemy_id, 0)


## Called once from `BattleRules.setup`, after the stats are set.
func setup(_ctx: Dictionary) -> void:
	pass


## Lines before the first round (the base: the boss's opening line is `BattleRules`'s).
func intro_events() -> Array[Dictionary]:
	return []


## Opens a round: works out what the boss will do in it. The scene may ask again after a refused action, so it runs once a round.
func begin_round() -> void:
	if _prepared != r.round_no:
		_prepared = r.round_no
		_prepare()
	_refresh()


## What has to be set again every time the scene asks for the round (it asks again after a refused action, and `BattleRules` clears
## its own block before it does).
func _refresh() -> void:
	pass


## The boss's work at the start of a round (a subclass overrides this, not `begin_round`).
func _prepare() -> void:
	pass


## What the player sees before choosing: `{special, key, text, show, pose, window}`. `special` is the red "!"; `show` makes the scene type
## the text in the message box instead of "Vad svarar du?"; `pose` is the boss's pose while the menu is open (idle, telegraph, dazed ...);
## `window` is true in a round the boss gives the player's damage a bonus (a daze, a throttle), which the fight policy spends a Special on.
func intent() -> Dictionary:
	return {"special": false, "key": "battle_intent_plain", "text": Loc.text("battle_intent_plain", {"enemy": r.enemy_name}), "show": false, "pose": "idle", "window": false}


## The actions the boss has electrified this round (Glödvolt's lanes; the careful policy stays off them); none for a boss without lanes.
func lanes() -> Array:
	return []


## The actions whose menu rows are shown in gold with a star: the lanes, or for Stortrollet a Källhänvisning that is charged.
func marks() -> Array:
	return lanes()


## What the help line says while the cursor is on a marked row, as `{key, vars}` (none for a boss without marks). The gold star means
## danger for Glödvolt and a go for Stortrollet, and the round's intent line is gone as soon as the cursor moves, so the row says it.
func mark_help() -> Dictionary:
	return {}


## True while the boss's rule asks the player to keep FOCUS for a better Special than the one in hand (the fight policy then does not
## spend it at a full bar).
func saves_focus() -> bool:
	return false


## True when the boss's rule says a Special is worth its FOCUS now (a charged Källhänvisning); the policies spend it.
func special_ready() -> bool:
	return false


## Why `action` cannot be taken now ("" when it can). Fleeing is never possible from a boss.
func refuse(action: String) -> String:
	return "boss" if action == "flee" else ""


## The factor on the damage of the player's Attack, Special and Voltpryl (`source` is "attack", "special" or "volt").
func player_mult(_source: String) -> float:
	return 1.0


## Taken off the hit chance of the player's Attack and Special.
func acc_penalty(_source: String) -> float:
	return 0.0


## The player's hit lands on the boss: `dmg` after every factor. Returns the damage the boss took.
func take_hit(dmg: int, _source: String) -> int:
	var dealt := mini(dmg, r.e_hp)
	r.e_hp -= dealt
	_hit_this_turn = dealt > 0
	return dealt


## After the player's action, before a beaten boss is declared: the page check, the barks, the events `take_hit` left behind.
func after_player(_action: String, events: Array[Dictionary]) -> void:
	if _hit_this_turn and r.e_hp > 0 and r.flavor_roll() < BattleRules.BARK_CHANCE:
		events.append(r.bark_event("hit_%d" % r.flavor_int(1, 2)))
	_hit_this_turn = false
	events.append_array(followups)
	followups.clear()


## The boss's whole turn.
func enemy_turn(events: Array[Dictionary]) -> void:
	r.plain_hit(events)


## After both acted (the heat tick, the cycle step).
func end_round(_events: Array[Dictionary]) -> void:
	pass


## What the enemy plate shows beyond the HP bar: `{status, icon}`, the one status line and its icon id ("" for none).
func status() -> Dictionary:
	return {"status": "", "icon": ""}


## The gauge the enemy plate draws in front of the status words: `{kind: "pips", full, total}` for a row of pips, `{kind: "heat", full, total, hot_at,
## throttle}` for GrillForce's meter (cells from `hot_at` on are the steam), `{}` for a boss with none.
func gauge() -> Dictionary:
	return {}


## The pose the boss rests in after this event.
func pose() -> String:
	return "idle"


## The boss part of `BattleRules.view()`.
func view() -> Dictionary:
	var line := status()
	return {"page": page_no, "pages": pages, "tag": Loc.text("boss_hud_page", {"n": page_no, "count": pages}), "status": line.status, "icon": line.icon, "pose": pose(),
		"gauge": gauge()}


## Extra turn-limit result: a boss that is still up after `BB_TURN_LIMIT` rounds locks the thread.
func limit() -> int:
	return Game.const_int("BB_TURN_LIMIT")
