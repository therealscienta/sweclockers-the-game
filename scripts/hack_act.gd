# res://scripts/hack_act.gd
class_name HackAct
extends Node
## The act after the credits (1.4.0, twist E: docs/STORY.md section 5, docs/GDD-tech.md section 37). Sajten is hacked: fake moderators
## stand at the roads into the towns, the real Moderator hides behind the sofa of Startsidan's pinned thread, Grindvakten has left his
## post in Grafikkort for Nya funktioner (S5, the boarded house of Startsidan), and the door of S5 asks the CAPTCHA "Kan den köra
## Crysis?". Its answer is on Grindvakten's monitor. Behind the door is boss 5, and his clear is the finale (`Ending.play_finale`).
##
## Like `Trade` and `Ending` it is a listener. The overworld knows only that some objects are not there (`object_present`), that a guard
## has seen the player (`guard_spotted`) and that a door is shut (`door_blocked`); the flags are `Profile`'s. The act starts from `Ending`
## after "Fortsättning följer..." (`enter` while the screen is covered, then `wake`), or from a load of a 1.3 save that saw the
## cliffhanger before the act existed (`start_from_load`, which `Ending` calls so the two never race at a load). Every flag is new, so an
## older save loads as it was.

## The act began: the player wakes in S1.
signal began
## The CAPTCHA at S5's door was answered (`right` for the answer from the monitor or the fridge).
signal answered(right: bool)
## One of Grindvakten's replies as "M0deratorn" is about to show (`what`: fake or captcha).
signal replied(what: String)
## The password mini-game of S5 (docs/GDD-tech.md section 38) is over: `tier` is the leak (0 Tät to 3 Totalläcka), which boss 5 carries into his fight.
signal raided(tier: int)

## Set when the act begins; the people of the act are there from then until boss 5 falls.
const FLAG_ON := "hack_on"
const FLAG_BRIEFED := "hack_briefed"
## Grindvakten's monitor read during the act: the CAPTCHA lists its right answer from then on.
const FLAG_NOTE := "hack_note_read"
## The CAPTCHA answered right: S5's front door opens (the atom `soon:hack_s5_open` of data/doors.csv).
const FLAG_S5 := "hack_s5_open"
## Set when the finale's statistics are reached: the act is over.
const FLAG_DONE := "hack_done"
## The password mini-game (section 38), the act's climax before boss 5: it starts on the first step into S5 after the CAPTCHA, until it has been
## played (a flee counts as played, with the worst leak). `hack_leak_<tier>` holds its result; no such flag is the boss's baseline.
const FLAG_PW := "hack_pw_done"
const FLAG_LEAK := "hack_leak_"
const RAID_ROOM := "S5"
const RAID_MINI := "MINI_PW"
const AFTER := "mini_pw_after_"
## A fake moderator beaten: the flag is his object id and this.
const DOWN := "_down"
const FINAL_BOSS := 5
const FINAL_STAGE := "B5"
## The encounter table's id for a fake moderator (data/encounters.csv, the Falsk moderator).
const FAKE_ZONE := "FAKE"
const GATE_S5 := RoomData.GATE_SOON + FLAG_S5
const KIND_GUARD := "guard"
## Where the player wakes: S1, on the floor behind the sofa, beside the Moderator who hides there, facing him.
const WAKE_ROOM := "S1"
const WAKE_TILE := Vector2i(3, 5)
const WAKE_FACE := Vector2i.RIGHT
## Objects of data/objects.csv that are there only while the act runs, and those that are away from their post while it does.
const ACT_ONLY: Array[String] = ["act_mod", "grindvakten_s5"]
const AWAY_IN_ACT: Array[String] = ["grindvakten"]
## The CAPTCHA's answers; the right one is listed only once the monitor is read, and the last is "Tillbaka".
const ANSWER_RIGHT := "hack_captcha_doom"
## The answer of a player who carries Kylskåpet (the Doom quest of 1.3.0): it runs Doom, so it is right too, monitor or not.
const ANSWER_FRIDGE := "hack_captcha_fridge"
const FLAG_FRIDGE := "item_key_kylskap"
## Grindvakten's replies as "M0deratorn", once each (`hack_reply_<what>`, the flag `hack_posted_<what>`): after the first fake moderator
## falls and after the CAPTCHA, as Stortrollet answers in his threads after bosses 1 to 3 (1.3.0, `Session._send_posts`).
const REPLY_TITLE := "hack_reply_title"
const FLAG_POSTED := "hack_posted_"
const ANSWERS: Array[String] = ["hack_captcha_yes", "hack_captcha_no"]
## How long the red "!" stands over a guard before he speaks.
const SPOT_SEC := 0.5

var fights := 0  ## fights with fake moderators asked for in this run (the checks read it)
var _world: Overworld
var _fade: Fade
var _guards := 0
var _raiding := false


func begin(world: Overworld, fade: Fade) -> void:
	_world = world
	_fade = fade
	_guards = RoomData.load_guards(world.data_dir).size()
	world.object_present = present
	world.guard_spotted.connect(_on_guard_spotted)
	world.door_blocked.connect(_on_door_blocked)
	world.room_changed.connect(func(_id: String) -> void: _check_raid())
	world.stepped.connect(func(_at: Vector2i) -> void: _check_raid())  # also a save that was made inside S5 before the mini-game was played
	EncounterManager.resolved.connect(_on_resolved)


func _exit_tree() -> void:
	if EncounterManager.resolved.is_connected(_on_resolved):
		EncounterManager.resolved.disconnect(_on_resolved)


## True from the wake until boss 5 falls.
static func running() -> bool:
	return Profile.has_flag(FLAG_ON) and not Profile.has_boss(FINAL_BOSS)


## True for a save that has seen the cliffhanger and not the act (a 1.3 save, or a quit between the two).
static func owed() -> bool:
	return Profile.has_flag(Ending.FLAG_HACK) and not Profile.has_flag(FLAG_ON)


## True while boss 5 is down and the finale's statistics have not been reached.
static func finale_owed() -> bool:
	return Profile.has_boss(FINAL_BOSS) and not Profile.has_flag(FLAG_DONE)


## Whether an object of data/objects.csv stands in its room now (`Overworld.object_present`): a fake moderator while the act runs and he
## is not beaten, the act's own people only while it runs, and Grindvakten off his post in G2 while it does. Static, so a tool that draws
## a bare overworld (`tools/shoot_map.gd`) can ask it too: `Callable(load("res://scripts/hack_act.gd"), "present")`.
static func present(object: Dictionary) -> bool:
	var id := String(object.id)
	if String(object.kind) == KIND_GUARD:
		return running() and not Profile.has_flag(id + DOWN)
	if ACT_ONLY.has(id):
		return running()
	if AWAY_IN_ACT.has(id):
		return not running()
	return true


## True when the password mini-game is owed: the act runs, S5's front is open and the mini-game has not been played.
static func raid_due() -> bool:
	return running() and Profile.has_flag(FLAG_S5) and not Profile.has_flag(FLAG_PW)


## The leak tier the mini-game left on the save (0 Tät to 3 Totalläcka), or -1 when it was never played (the boss then has his baseline).
static func leak_tier() -> int:
	for tier in range(3, -1, -1):
		if Profile.has_flag(FLAG_LEAK + str(tier)):
			return tier
	return -1


## True for the door the act answers itself (S5's, while it runs); `Session` then says nothing of it.
func owns_door(gate: String) -> bool:
	return gate == GATE_S5 and running()


## The fake moderators beaten, and how many stand on the map.
func fakes_down() -> int:
	var count := 0
	for id in RoomData.load_guards(_world.data_dir):
		count += 1 if Profile.has_flag(id + DOWN) else 0
	return count


func fakes_total() -> int:
	return _guards


## The act begins while the screen is covered: the flag, the player on the floor of S1, the people of the act in their rooms, a save.
func enter() -> void:
	Profile.set_flag(FLAG_ON)
	_world.start(WAKE_ROOM, WAKE_TILE, WAKE_FACE)
	Save.autosave()
	began.emit()


## The two boxes of the wake, once the screen is the player's again (after any text the room itself says first, such as the Turbostolen's
## PM on entering a house on it).
func wake() -> void:
	while Dialogue.active:
		await Dialogue.finished
	await Dialogue.say(Loc.series("hack_wake"), {"tile_row": _world.interact_tile_row})


## For a save that saw the cliffhanger before the act existed: a fade into S1 and the wake.
func start_from_load() -> void:
	_world.locked = true
	await _fade.fade_out()
	enter()
	await _fade.fade_in()
	_world.locked = false
	await wake()


# ---- the fake moderators ----

## A guard has seen the player (or been spoken to): the "!" a moment, his line, then the battle with a Falsk moderator.
func _on_guard_spotted(object: Dictionary) -> void:
	await get_tree().create_timer(SPOT_SEC).timeout
	if Dialogue.active:
		await Dialogue.finished
	await Dialogue.bark("hack_fake_spot", {"speaker": "hack_fake_name", "tile_row": _world.interact_tile_row})
	if Dialogue.active:
		await Dialogue.finished  # in the same call as Dialogue's own unlock, so the overworld never gets a free frame
	_fight(String(object.id))


## The battle with a Falsk moderator: `guard` is the id of the one who saw the player ("" after a wrong CAPTCHA). Its Likes count as the
## town's the player stands in.
func _fight(guard: String) -> void:
	fights += 1
	var area := _world.region if not _world.region.is_empty() else _world.room.area
	_world.request_encounter({"kind": "wild", "zone_id": FAKE_ZONE, "area": area, "guard": guard})


## A beaten guard leaves the map for good; any guard's fight that ends gives the overworld back without his "!".
func _on_resolved(plan: Dictionary, result: Dictionary, rewards: Dictionary) -> void:
	if String(plan.get("mini_id", "")) == RAID_MINI:
		_on_raid_done(result)
		return
	if not plan.has("guard"):
		return
	if not String(plan.guard).is_empty() and rewards.get("outcome") == "win":
		Profile.set_flag(String(plan.guard) + DOWN)
		_post("fake")
	_world.refresh_objects()


## One of Grindvakten's replies, once, when the overworld is the player's again.
func _post(what: String) -> void:
	if Profile.has_flag(FLAG_POSTED + what):
		return
	Profile.set_flag(FLAG_POSTED + what)
	while is_inside_tree() and (EncounterManager.running or _world.locked or Dialogue.active or get_tree().get_first_node_in_group(&"modal_screen") != null):
		await get_tree().process_frame
	if is_inside_tree() and running():
		replied.emit(what)
		await Dialogue.say(["hack_reply_" + what], {"speaker": REPLY_TITLE, "tile_row": _world.interact_tile_row})


# ---- the password mini-game of S5 ----

## On the first step into S5 after the CAPTCHA: three boxes of narration and the mini-game, once the overworld is the player's.
func _check_raid() -> void:
	if _raiding or not raid_due() or _world.room.id != RAID_ROOM or EncounterManager.running:
		return
	_raiding = true
	_raid()


func _raid() -> void:
	while is_inside_tree() and (_world.locked or Dialogue.active or get_tree().get_first_node_in_group(&"modal_screen") != null):
		await get_tree().process_frame
	if is_inside_tree() and raid_due() and _world.room.id == RAID_ROOM:
		await Dialogue.say(Loc.series("mini_pw_raid"), {"tile_row": _world.interact_tile_row})
		if Dialogue.active:
			await Dialogue.finished  # in the same call as Dialogue's own unlock, so the overworld never gets a free frame
		_world.request_encounter({"kind": "mini", "mini_id": RAID_MINI})
	_raiding = false


## The mini-game ended (clear, fail or flee): its leak tier is on the save, a clear and a flee alike, and the act goes on to boss 5.
func _on_raid_done(result: Dictionary) -> void:
	var tier := clampi(int(result.get("leak_tier", 3)), 0, 3)
	if not running():  # a run from the debug key, outside the act: nothing to carry
		return
	for i in 4:
		Profile.set_flag(FLAG_LEAK + str(i), i == tier)
	Profile.set_flag(FLAG_PW)
	Save.autosave()
	raided.emit(tier)
	_after_raid(tier)


func _after_raid(tier: int) -> void:
	while is_inside_tree() and (EncounterManager.running or _world.locked or Dialogue.active or get_tree().get_first_node_in_group(&"modal_screen") != null):
		await get_tree().process_frame
	if is_inside_tree() and running():
		await Dialogue.say([AFTER + str(tier)], {"tile_row": _world.interact_tile_row})


# ---- the CAPTCHA of S5 ----

func _on_door_blocked(gate: String) -> void:
	if owns_door(gate):
		await captcha()


## "Bevisa att du inte är ett troll: Kan den köra Crysis?" Ja and Nej are wrong, the answer from Grindvakten's monitor opens the door,
## and Tillbaka (or B) leaves it be. A wrong answer brings a fake moderator.
func captcha() -> void:
	var options: Array[String] = ANSWERS.duplicate()
	if Profile.has_flag(FLAG_NOTE):
		options.append(ANSWER_RIGHT)
	if Profile.has_flag(FLAG_FRIDGE):
		options.append(ANSWER_FRIDGE)
	options.append("ui_back")
	var row := _world.interact_tile_row
	var index := await Dialogue.ask("hack_captcha_ask", options, {"speaker": "hack_captcha_title", "cancel": options.size() - 1, "tile_row": row})
	if index < 0 or index == options.size() - 1:
		return
	if options[index] == ANSWER_RIGHT or options[index] == ANSWER_FRIDGE:
		Profile.set_flag(FLAG_S5)
		_world.refresh_objects()  # the boards come off the front
		Save.autosave()
		answered.emit(true)
		var first := "hack_captcha_fridge_right" if options[index] == ANSWER_FRIDGE else "hack_captcha_right_1"
		await Dialogue.say([first, "hack_captcha_right_2"], {"speaker": "hack_captcha_title", "tile_row": row})
		_post("captcha")
		return
	answered.emit(false)
	await Dialogue.say(["hack_captcha_wrong"], {"speaker": "hack_captcha_title", "tile_row": row})
	if Dialogue.active:
		await Dialogue.finished
	_fight("")
