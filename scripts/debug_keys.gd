# res://scripts/debug_keys.gd
class_name DebugKeys
extends Node
## S12: developer shortcuts for playtests (docs/GDD-tech.md section 17). They exist only in a debug build or when the page
## URL has `?debug` (desktop: `-- --debug`), so a release build plays without them. Each one is a function key that runs a
## named action; every action prints a `[S12] debug ...` line, and `run(id)` answers whether it did anything.
##
##   F2  zones   shows or hides the encounter lanes of the room
##   F3  fight   a wild battle with the next enemy of the zone under the player (a tile in no zone takes the room's first zone)
##   F4  stage   the next boss, B1 to B4: its battle where it has one (V12), else its stage (Shift+F4: the dormant side-scroll
##               stage, from the arena checkpoint)
##   F6  rank    the Points for the next rank
##   F7  likes   +DEBUG_LIKES Likes
##   F8  god     flips invincibility and fills HP, without the Konami payout or its flag
##   F9  warp    the next room, in the order of data/rooms.csv, at the tile inside its first door
##   F10 mini    fridge Doom (docs/GDD-tech.md section 36), the mini-game of Kylskåpet, page 1
##   F1  pw      the password mini-game (section 38) from step 1 (Shift+F1: straight to step 2 with Modkoll open and an Okej passphrase);
##               it plays without the hack act, and a run started here only pays its first clear and sets no act flag unless the act runs
##
## Everything but F2 and F7 waits for a free overworld (no dialogue, fight, step or fade), so a shortcut never lands on
## top of a running screen.

const KEYS: Dictionary[int, StringName] = {
	KEY_F1: &"pw", KEY_F2: &"zones", KEY_F3: &"fight", KEY_F4: &"stage", KEY_F6: &"rank", KEY_F7: &"likes", KEY_F8: &"god", KEY_F9: &"warp",
	KEY_F10: &"mini",
}
const STAGES: Array[String] = ["B1", "B2", "B3", "B4"]
const DEBUG_LIKES := 100

var overworld: Overworld

var _fight_index := -1
var _stage_index := -1


## True in a debug build, with `?debug` in the page URL or `-- --debug` on the command line.
static func enabled() -> bool:
	if OS.is_debug_build():
		return true
	if OS.has_feature("web"):
		return bool(JavaScriptBridge.eval("location.search.includes('debug')"))
	return OS.get_cmdline_user_args().has("--debug")


func begin(world: Overworld) -> void:
	overworld = world


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or not KEYS.has(key.physical_keycode):
		return
	if run(KEYS[key.physical_keycode], key.shift_pressed):
		get_viewport().set_input_as_handled()


## Runs a shortcut by its name. False when it is not one, or the game is not ready for it.
func run(id: StringName, shift := false) -> bool:
	if not Profile.in_game or not is_instance_valid(overworld):
		return false
	var done := false
	match id:
		&"zones":
			overworld.show_zones = not overworld.show_zones
			done = true
		&"likes":
			done = Profile.add_likes(DEBUG_LIKES) > 0
		&"rank":
			done = _rank() if _free() else false
		&"god":
			done = _god() if _free() else false
		&"fight":
			done = _fight() if _free() else false
		&"stage":
			done = _stage(shift) if _free() else false
		&"warp":
			done = _warp() if _free() else false
		&"mini":
			done = _mini() if _free() else false
		&"pw":
			done = _pw(shift) if _free() else false
	print("[S12] debug %s %s" % [id, "ok" if done else "ignored"])
	return done


func _free() -> bool:
	return not EncounterManager.running and not Dialogue.active and not overworld.locked and not overworld.is_moving()


func _rank() -> bool:
	if Profile.rank >= Profile.RANK_LEGEND:
		return false
	Profile.add_points(Profile.threshold(Profile.rank + 1) - Profile.points)
	return true


func _god() -> bool:
	Profile.set_flag(Profile.FLAG_INVINCIBLE, not Profile.has_flag(Profile.FLAG_INVINCIBLE))
	Profile.heal_full()
	return true


## The rows of the zone the player stands in, one enemy after the other, so that every enemy of a zone can be reached. A tile in no
## zone takes the room's first, so the shortcut works anywhere in a room that has one.
func _fight() -> bool:
	var zone: String = overworld.room.zone_at(overworld.tile).get("id", "")
	if zone == "":
		var ids := overworld.room.zone_ids()
		zone = ids[0] if not ids.is_empty() else ""
	var rows := EncounterManager.rows_for(zone)
	if rows.is_empty():
		return false
	_fight_index = (_fight_index + 1) % rows.size()
	var row: Dictionary = rows[_fight_index]
	overworld.locked = true  # a fight the overworld rolled would have locked it; encounter_finished() unlocks
	EncounterManager.start({"kind": "wild", "zone_id": zone, "enemy_id": row.enemy_id, "level": row.level, "mode": row.mode})
	return true


func _stage(from_arena: bool) -> bool:
	_stage_index = (_stage_index + 1) % STAGES.size()
	var plan := {"kind": "boss", "stage_id": STAGES[_stage_index]}
	if from_arena:  # the side-scroll stage the table no longer names for a boss that has its battle
		plan["mode"] = "stage"
		plan["debug_start"] = "arena"
	overworld.locked = true
	EncounterManager.start(plan)
	return true


func _mini() -> bool:
	overworld.locked = true
	EncounterManager.start({"kind": "mini", "mini_id": "MINI_DOOM"})
	return true


## The password mini-game (section 38); `step2` skips the messages and the passphrase (Modkoll open, an Okej passphrase's free Saltkar).
func _pw(step2: bool) -> bool:
	overworld.locked = true
	var plan := {"kind": "mini", "mini_id": "MINI_PW"}
	if step2:
		plan["step"] = 2
		plan["pass_tier"] = 2
	EncounterManager.start(plan)
	return true


## The next room of data/rooms.csv, entered the way the first door that leads to it does (one tile inside the door).
func _warp() -> bool:
	var ids: Array[String] = []
	for row in CsvTable.rows("res://data/rooms.csv"):
		ids.append(row.id)
	var id := ids[(ids.find(overworld.room.id) + 1) % ids.size()]
	for door in CsvTable.rows("res://data/doors.csv"):
		if door.to == id:
			var arrival := overworld.room_of(id).arrival(Vector2i(int(door.to_col), int(door.to_row)), door.get("way", ""))
			overworld.start(id, arrival.tile, arrival.facing)
			return true
	overworld.start(id)  # no door leads here: the room's own start tile
	return true
