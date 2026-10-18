# res://scripts/autoload/profile.gd
extends Node
## The member's profile (docs/GDD-systems.md sections 2, 9 and 10): Likes, Points, rank, HP, the repel counter, story
## flags and playtime, with the rules that go with them. It holds state and answers questions. The disk is Save's job
## and the overworld wiring is Session's, so a mode or a system only ever calls `Profile`.

signal likes_changed(likes: int, delta: int)
signal points_changed(points: int, delta: int)
signal hp_changed(hp: int, max_hp: int)
## A rank threshold was crossed and HP is already full. Indexes run from 0 (Nybörjare) to 5 (Legend). A jump over
## several ranks emits once, with the rank it ended on.
signal rank_up(rank: int, old_rank: int)
## A boss fell. `boss` counts from 1 (stage B1 is boss 1).
signal boss_cleared(boss: int)
## Rank, a boss flag or the repel changed: what the overworld reads (door gates, encounter chance) needs a refresh.
signal standing_changed
## The whole state was replaced (a new game or a load): everything that shows it redraws.
signal reset

const RANK_COUNT := 6
const RANK_ENTUSIAST := 4
const RANK_LEGEND := 5
## Constant of the Points threshold for each rank index; Nybörjare starts at 0.
const RANK_POINTS: Array[String] = [
	"", "RANK_POINTS_MEDLEM", "RANK_POINTS_VETERAN", "RANK_POINTS_HEDERSMEDLEM", "RANK_POINTS_ENTUSIAST", "RANK_POINTS_LEGEND",
]
const FLAG_INVINCIBLE := "invincible"

var likes := 0
var points := 0
var hp := 0
var playtime_sec := 0.0
## Steps of the Repel item left (REPEL_STEPS when it is used). S9 starts it with `start_repel()`.
var repel_steps := 0
## Story flags: `met_stammisen_s1`, `boss_1`, `cheat_konami`, `invincible` and so on. The dictionary is never replaced,
## only cleared and refilled, so `Dialogue.flags` (the same object) stays valid across a load.
var flags: Dictionary = {}
## Where the player wakes after a defeat: the tile beside the last Kaffemaskin used, {room, col, row, facing}.
var rest: Dictionary = {}
## Bonus from equipped gear, set by S9 whenever the equipment changes. Not saved: S9 derives it from the equipment.
var gear: Dictionary = {"hp": 0, "atk": 0, "def": 0}
## True while a game runs (Session sets it): playtime counts and Save autosaves.
var in_game := false

var rank: int:
	get:
		return rank_for(points)
var max_hp: int:
	get:
		return Game.const_int("HP_BASE") + Game.const_int("HP_PER_RANK") * rank + int(gear.hp)
var atk: int:
	get:
		return Game.const_int("ATK_BASE") + Game.const_int("ATK_PER_RANK") * rank + int(gear.atk)
var def: int:
	get:
		return Game.const_int("DEF_BASE") + floori(rank / Game.const_float("DEF_RANK_STEP")) + int(gear.def)


func _ready() -> void:
	Dialogue.flags = flags  # one dictionary for both; autoload order: Game, Dialogue, Profile
	new_game()


func _process(delta: float) -> void:
	if in_game:
		playtime_sec += delta


# ---- rank ----

## The Points needed for a rank index.
func threshold(rank_index: int) -> int:
	return 0 if rank_index <= 0 else Game.const_int(RANK_POINTS[clampi(rank_index, 0, RANK_COUNT - 1)])


func rank_for(total_points: int) -> int:
	var result := 0
	for i in range(1, RANK_COUNT):
		if total_points >= threshold(i):
			result = i
	return result


## Swedish rank name; the current rank when no index is given.
func rank_name(rank_index := -1) -> String:
	return Loc.text("ui_rank_%d" % ((rank if rank_index < 0 else rank_index) + 1))


## Points still missing for the next rank, or -1 at Legend.
func points_to_next() -> int:
	return -1 if rank >= RANK_COUNT - 1 else threshold(rank + 1) - points


## Encounter chance multiplier: Entusiast x0.8 (PERK_ENTUSIAST_ENC_REDUCTION), Repel x0.3 (REPEL_MULT).
func chance_mult() -> float:
	var mult := 1.0
	if rank >= RANK_ENTUSIAST:
		mult *= 1.0 - Game.const_float("PERK_ENTUSIAST_ENC_REDUCTION")
	if repel_steps > 0:
		mult *= Game.const_float("REPEL_MULT")
	return mult


## Lives in a boss stage attempt: ST_LIVES, plus PERK_LEGEND_LIVES at Legend.
func stage_lives() -> int:
	return Game.const_int("ST_LIVES") + (Game.const_int("PERK_LEGEND_LIVES") if rank >= RANK_LEGEND else 0)


# ---- Likes and Points ----

## Adds (or, when negative, takes) Likes. The balance never drops below 0. Returns the change that happened.
func add_likes(amount: int) -> int:
	var applied := maxi(amount, -likes)
	if applied == 0:
		return 0
	likes += applied
	likes_changed.emit(likes, applied)
	return applied


## Pays `cost` Likes if they are there; false (and nothing taken) when they are not.
func spend_likes(cost: int) -> bool:
	if cost < 0 or cost > likes:
		return false
	add_likes(-cost)
	return true


## Likes lost on a battle defeat: DEFEAT_LIKES_PCT of the balance, at most DEFEAT_LIKES_CAP. S4 and S5 apply it.
func defeat_likes_loss() -> int:
	return mini(floori(likes * Game.const_float("DEFEAT_LIKES_PCT")), Game.const_int("DEFEAT_LIKES_CAP"))


## Points only rise. A rank-up heals fully (GDD-systems section 2) and emits `rank_up`.
func add_points(amount: int) -> int:
	if amount < 0:
		push_warning("Points never fall; add_points(%d) is ignored." % amount)
		return 0
	if amount == 0:
		return 0
	var old_rank := rank
	points += amount
	points_changed.emit(points, amount)
	if rank > old_rank:
		hp = max_hp
		hp_changed.emit(hp, max_hp)
		rank_up.emit(rank, old_rank)
		standing_changed.emit()
	return amount


## A mode's result (GDD-systems section 3, step 4): `hp` is absolute, the deltas are signed. Items are S9's.
func apply_result(result: Dictionary) -> void:
	if result.has("hp"):
		set_hp(int(result["hp"]))
	add_likes(int(result.get("likes_delta", 0)))
	add_points(maxi(int(result.get("points_delta", 0)), 0))


# ---- HP ----

func set_hp(value: int) -> void:
	var clamped := clampi(value, 0, max_hp)
	if clamped != hp:
		hp = clamped
		hp_changed.emit(hp, max_hp)


func heal_full() -> void:
	set_hp(max_hp)


## HP lost. The invincibility flag of the Konami cheat turns damage to 0. Returns what was lost.
func damage(amount: int) -> int:
	if amount <= 0 or has_flag(FLAG_INVINCIBLE):
		return 0
	var before := hp
	set_hp(hp - amount)
	return before - hp


## One step onto a `~` tile (OW_HAZARD_PCT of max HP, at least 1). It hurts but never knocks out: 1 HP stays.
func hazard(pct: float) -> int:
	if has_flag(FLAG_INVINCIBLE) or hp <= 1:
		return 0
	var before := hp
	set_hp(maxi(hp - maxi(roundi(max_hp * pct), 1), 1))
	return before - hp


## After a defeat: full HP and the tile beside the last Kaffemaskin (the S1 one on a new game).
func wake_at_rest() -> Dictionary:
	heal_full()
	return rest.duplicate()


## Remembers the Kaffemaskin the player just used.
func set_rest(room: String, col: int, row: int, facing: Vector2i) -> void:
	rest = {"room": room, "col": col, "row": row, "facing": [facing.x, facing.y]}


# ---- repel ----

func start_repel(steps := -1) -> void:
	repel_steps = Game.const_int("REPEL_STEPS") if steps < 0 else steps
	standing_changed.emit()


## One overworld step. The multiplier returns to normal on the step the Repel runs out.
func repel_tick() -> void:
	if repel_steps > 0:
		repel_steps -= 1
		if repel_steps == 0:
			standing_changed.emit()


# ---- flags, bosses and gates ----

func has_flag(flag: String) -> bool:
	return bool(flags.get(flag, false))


## Sets a story flag. Gates can ask about flags, so a change counts as a change of standing.
func set_flag(flag: String, value := true) -> void:
	if flags.get(flag) == value:
		return
	flags[flag] = value
	standing_changed.emit()


func has_boss(boss: int) -> bool:
	return has_flag("boss_%d" % boss)


func clear_boss(boss: int) -> void:
	if has_boss(boss):
		return
	set_flag("boss_%d" % boss)
	boss_cleared.emit(boss)


## Answers one atom of a door's `gate` in doors.csv for `Overworld.gate_check`: `boss:N` (boss N fell),
## `rank:GATE_RANK_*` (a constant of data/constants.csv, or a rank index) and `flag:NAME`. An atom nobody knows stays
## closed, so a typo in the data shows as a padlock and an error, not as an open door.
func gate_check(atom: String) -> bool:
	var parts := atom.split(":", true, 1)
	if parts.size() == 2:
		match parts[0]:
			"boss":
				return has_boss(int(parts[1]))
			"flag":
				return has_flag(parts[1])
			"rank":
				if parts[1].is_valid_int():
					return rank >= int(parts[1])
				if Game.constants.has(parts[1]):
					return rank >= Game.const_int(parts[1])
	push_error("Unknown gate atom '%s'" % atom)
	return false


# ---- new game and the save ----

## A fresh game: START_LIKES, no Points, full HP at Nybörjare, no flags. The Kaffemaskin rest point is S1's.
func new_game() -> void:
	likes = Game.const_int("START_LIKES")
	points = 0
	playtime_sec = 0.0
	repel_steps = 0
	flags.clear()
	rest = _default_rest()
	hp = max_hp
	_announce_reset()


func to_dict() -> Dictionary:
	return {
		"likes": likes, "points": points, "hp": hp, "playtime_sec": playtime_sec, "repel_steps": repel_steps,
		"flags": flags.duplicate(), "rest": rest.duplicate(),
	}


## Replaces the state from a save dictionary. A missing or wrongly typed field falls back to the new-game value, and the
## numbers are clamped (Likes and Points at 0 or more, HP between 1 and max), so a hand-edited file cannot break a rule.
func from_dict(data: Dictionary) -> void:
	likes = maxi(int(_number(data, "likes", Game.const_int("START_LIKES"))), 0)
	points = maxi(int(_number(data, "points", 0)), 0)
	playtime_sec = maxf(float(_number(data, "playtime_sec", 0.0)), 0.0)
	repel_steps = maxi(int(_number(data, "repel_steps", 0)), 0)
	flags.clear()
	var saved_flags: Variant = data.get("flags")
	if saved_flags is Dictionary:
		flags.merge(saved_flags, true)
	var saved_rest: Variant = data.get("rest")
	rest = (saved_rest as Dictionary).duplicate() if saved_rest is Dictionary and not (saved_rest as Dictionary).is_empty() else _default_rest()
	hp = clampi(int(_number(data, "hp", max_hp)), 1, max_hp)
	_announce_reset()


## The tile below the S1 Kaffemaskin, facing it.
static func _default_rest() -> Dictionary:
	return {"room": "S1", "col": 2, "row": 2, "facing": [0, -1]}


func _announce_reset() -> void:
	reset.emit()
	hp_changed.emit(hp, max_hp)
	standing_changed.emit()


static func _number(data: Dictionary, key: String, fallback: Variant) -> Variant:
	var value: Variant = data.get(key)
	return value if value is int or value is float else fallback
