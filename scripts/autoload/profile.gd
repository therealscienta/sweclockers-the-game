# res://scripts/autoload/profile.gd
extends Node
## The member's profile (docs/GDD-systems.md sections 2, 9 and 10): Likes, Points, rank, HP, story flags and playtime, with the rules that go with them. It holds state and answers questions. The disk is Save's job
## and the overworld wiring is Session's, so a mode or a system only ever calls `Profile`.

signal likes_changed(likes: int, delta: int)
signal points_changed(points: int, delta: int)
signal hp_changed(hp: int, max_hp: int)
## A rank threshold was crossed and HP is already full. Indexes run from 0 (Nybörjare) to 5 (Legend). A jump over
## several ranks emits once, with the rank it ended on.
signal rank_up(rank: int, old_rank: int)
## A boss fell. `boss` counts from 1 (stage B1 is boss 1).
signal boss_cleared(boss: int)
## Rank or a flag changed (a boss fell, a door opened): what the overworld reads (door gates, encounter chance) needs a refresh.
signal standing_changed
## The whole state was replaced (a new game or a load): everything that shows it redraws.
signal reset

const RANK_COUNT := 6
const RANK_LEGEND := 5
## Constant of the Points threshold for each rank index; Nybörjare starts at 0.
const RANK_POINTS: Array[String] = [
	"", "RANK_POINTS_MEDLEM", "RANK_POINTS_VETERAN", "RANK_POINTS_ENTUSIAST", "RANK_POINTS_HEDERSMEDLEM", "RANK_POINTS_LEGEND",
]
const FLAG_INVINCIBLE := "invincible"
const STAGES_PATH := "res://data/stages.csv"

var likes := 0
var points := 0
var hp := 0
var playtime_sec := 0.0
## Story flags: `met_stammisen_s1`, `boss_1`, `cheat_konami`, `invincible` and so on. The dictionary is never replaced,
## only cleared and refilled, so `Dialogue.flags` (the same object) stays valid across a load.
var flags: Dictionary = {}
## Where the player wakes after a defeat: the tile beside the last Kaffemaskin used, {room, col, row, facing}.
var rest: Dictionary = {}
## Bonus from equipped gear, set by S9 whenever the equipment changes. Not saved: S9 derives it from the equipment.
var gear: Dictionary = {"hp": 0, "atk": 0, "def": 0}
## True while a game runs (Session sets it): playtime counts and Save autosaves.
var in_game := false

var _boss_names: Dictionary[String, String] = {}  ## stage id (`B1`) -> the key of its boss's name, from data/stages.csv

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


## "Nästa rang om 40 inlägg", or "" at Legend.
func next_rank_text() -> String:
	var missing := points_to_next()
	return "" if missing < 0 else Loc.text("ui_rank_next", {"points": missing})


## What a rank gives, as a line for the rank-up banner: "Du kan pruta på Marknad." for Medlem. Nybörjare gives nothing, so "".
func perk_text(rank_index: int) -> String:
	if rank_index < 1 or rank_index >= RANK_COUNT:
		return ""
	return Loc.text("ui_perk_%d" % (rank_index + 1), {"percent": roundi(Game.const_float("PERK_ENTUSIAST_SELL_BONUS") * 100.0)})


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


# ---- HP ----

## The gear bonus changed (S9 calls it whenever the equipment, the cable or a grade does). Max HP follows, so HP is held
## to the new maximum, and the HUD redraws either way.
func set_gear(bonus: Dictionary) -> void:
	gear = {"hp": int(bonus.get("hp", 0)), "atk": int(bonus.get("atk", 0)), "def": int(bonus.get("def", 0))}
	hp = clampi(hp, 0, max_hp)
	hp_changed.emit(hp, max_hp)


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
## `rank:GATE_RANK_*` (a constant of data/constants.csv, or a rank index), `flag:NAME` and `item:ID` (a key item that was handed over: the
## flag `item_<ID>`, set in the call that puts it in the bag, so this stays free of `Inventory`). An atom nobody knows stays
## closed, so a typo in the data shows as a padlock and an error, not as an open door.
func gate_check(atom: String) -> bool:
	var parts := atom.split(":", true, 1)
	if parts.size() == 2:
		match parts[0]:
			"boss":
				return has_boss(int(parts[1]))
			"flag", "soon":  # `soon:` is the boarded front of a house the story opens (RoomData.GATE_SOON)
				return has_flag(parts[1])
			"item":
				return has_flag("item_" + parts[1])
			"rank":
				var needed := _gate_rank(parts[1])
				if needed >= 0:
					return rank >= needed
	push_error("Unknown gate atom '%s'" % atom)
	return false


## The atoms of a door's `gate` that are not met yet, in the gate's order. An empty gate lacks nothing.
func gate_lacks(gate: String) -> Array[String]:
	var lacks: Array[String] = []
	for atom in gate.split("+", false):
		if not gate_check(atom):
			lacks.append(atom)
	return lacks


## What one atom asks for, as the line of the locked-link notice: "Krävs: rangen Medlem.", "Krävs: besegra Beigetornet." or "Krävs: Turbostolen.".
## An atom with no words (a story flag) answers "".
func gate_need(atom: String) -> String:
	var parts := atom.split(":", true, 1)
	if parts.size() != 2:
		return ""
	match parts[0]:
		"boss":
			var key := _boss_name_key(int(parts[1]))
			return Loc.text("thread_locked_need_boss", {"boss": Loc.text(key)}) if not key.is_empty() else ""
		"rank":
			var needed := _gate_rank(parts[1])
			return Loc.text("thread_locked_need_rank", {"rank": rank_name(needed)}) if needed >= 0 else ""
		"item":
			return Loc.text("thread_locked_need_item", {"item": Loc.text("item_%s_name" % parts[1])})
	return ""


## The rank index a `rank:` atom names: a constant of data/constants.csv or a plain index; -1 for anything else.
func _gate_rank(value: String) -> int:
	if value.is_valid_int():
		return int(value)
	return Game.const_int(value) if Game.constants.has(value) else -1


## `B1` is Beigetornet: the key of the boss's name plate (`boss_name_beige`), read once from data/stages.csv.
func _boss_name_key(boss: int) -> String:
	if _boss_names.is_empty():
		for row in CsvTable.rows(STAGES_PATH):
			_boss_names[String(row.id)] = "boss_name_" + String(row.boss)
	return _boss_names.get("B%d" % boss, "")


# ---- new game and the save ----

## A fresh game: START_LIKES, no Points, full HP at Nybörjare, no flags. The Kaffemaskin rest point is S1's.
func new_game() -> void:
	likes = Game.const_int("START_LIKES")
	points = 0
	playtime_sec = 0.0
	flags.clear()
	rest = _default_rest()
	hp = max_hp
	_announce_reset()


func to_dict() -> Dictionary:
	return {
		"likes": likes, "points": points, "hp": hp, "playtime_sec": playtime_sec,
		"flags": flags.duplicate(), "rest": rest.duplicate(),
	}


## Replaces the state from a save dictionary. A missing or wrongly typed field falls back to the new-game value, and the
## numbers are clamped (Likes and Points at 0 or more, HP between 1 and max), so a hand-edited file cannot break a rule.
func from_dict(data: Dictionary) -> void:
	likes = maxi(int(_number(data, "likes", Game.const_int("START_LIKES"))), 0)
	points = maxi(int(_number(data, "points", 0)), 0)
	playtime_sec = maxf(float(_number(data, "playtime_sec", 0.0)), 0.0)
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
