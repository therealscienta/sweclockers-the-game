# res://scripts/moderation.gd
class_name Moderation
extends Node
## S16: the Moderator's side of the game (docs/GDD-tech.md section 23): what the player is told and what it costs. The `Overworld` runs
## the derail door, the throw-out, the chase and the catch and only emits signals; this node, a child of the `Session`, answers them:
## the warning after the first derail link, the line before the player is thrown out, the shouts on the status bar, the lines and the
## 30 Points of an escape (the first one in a save), and the ban after a catch, through the EncounterManager like any encounter (the
## `ban` mode, `ban_cost` and the wake-up are the defeat path's). `mod_warned` is the memory of the warning: a ban clears it (the
## Session does, in the same step that takes the Likes), and so does an escape: he lost them, so the next derail link is warned again before
## he comes back (30 Oct, Dennis: a looming threat, not a hurdle to solve to get into a house; while an escape kept the warning, every later
## visit to a house the player had been in was a chase until a ban). `mod_seen_o1` and `mod_seen_o2` are the memory of the houses
## the player has been in: a warned player is let into a house they have not been in, once, and a ban does not clear them. A house he
## guards (1.3.0, Dennis 29 Oct: O3, Stortrollet's hall, so every player has met him before he walks in at the reveal) stops the player at
## its door until `mod_seen_o3` is set, which the stop itself does: he chases them once, whether they get away or not. A save that has
## been inside that house before (boss 4 beaten, or the quest log's fact `house:O3`, from a save of 1.2 that never had the flag) is let in,
## and a catch in that chase costs no Likes (`free` in the encounter): the player broke no rule, so the ban is a warning with a notice.

const FLAG_WARNED := "mod_warned"
## Set by the first escape, which is the only one that pays.
const FLAG_ESCAPED := "mod_escaped"
## `mod_seen_` and the house id in lower case, set by the first time the player walks in at that house's front door.
const FLAG_SEEN := "mod_seen_"
## A save that has beaten this boss has been through the door of the house he guards (Stortrollet's, boss 4) before 1.3.0 put him there.
const GUARD_UNTIL_BOSS := 4
const SPEAKER := "mod_name"
const BARKS := 3

var overworld: Overworld
## True for a house the player has been inside in this save: the quest log's facts, which `Main` wires here (`Quests.has_fact`).
var been_in: Callable = func(_house: String) -> bool: return false
## True while the Moderator is off the map: the hack act (1.4.0) locked him out of his account and took his hammer, so while it runs no
## derail link is warned or moved and no door is guarded; the fake moderators are the act's threat. `Main` wires it to `HackAct.running`.
var away: Callable = func() -> bool: return false

var _hud: Hud
var _barks := 0
var _reason := "ban_reason"  ## the ban notice's reason for a catch in this chase: off topic after a warning, or the guarded house's own
var _free := false  ## a catch in this chase takes no Likes: the chase from a guarded house's door, which no warning came before


func begin(world: Overworld, hud: Hud) -> void:
	overworld = world
	_hud = hud
	world.derail_warned = func() -> bool: return Profile.has_flag(FLAG_WARNED) and not away.call()
	world.derail_seen = func(house: String) -> bool: return Profile.has_flag(FLAG_SEEN + house.to_lower())
	world.mod_guards = func(house: String) -> bool:
		return not Profile.has_flag(FLAG_SEEN + house.to_lower()) and not Profile.has_boss(GUARD_UNTIL_BOSS) and not been_in.call(house) and not away.call()
	world.derail_entered.connect(func(house: String) -> void: Profile.set_flag(FLAG_SEEN + house.to_lower()))
	world.derail_warning.connect(_on_warning)
	world.derail_moved.connect(_on_moved)
	world.guard_stopped.connect(_on_guard)
	world.chase_bark.connect(_on_bark)
	world.chase_ended.connect(_on_chase_ended)
	world.moderator_caught.connect(_on_caught)


## The first derail link: the door worked, and the Moderator says it will not the next time (not while he is `away`).
func _on_warning() -> void:
	if away.call():
		return
	Profile.set_flag(FLAG_WARNED)
	await Dialogue.say(["mod_warning"], _box())


## A derail link after the warning: "Ditt inlägg har flyttats", then out onto the map.
func _on_moved(_door: Dictionary) -> void:
	_reason = "ban_reason"
	_free = false
	await Dialogue.say(["mod_moved"], _box())
	while Dialogue.active:  # the box holds the overworld for a moment after its last text
		await get_tree().process_frame
	await overworld.throw_out()


## The door of a house he guards, the first time: his line (`mod_guard_<house>`), then out onto the map with him behind; a catch in this
## chase is banned for `ban_reason_<house>` and costs no Likes. The house counts as seen from the stop, so a catch does not bring him back
## to the door.
func _on_guard(door: Dictionary) -> void:
	var house := String(door.to).to_lower()
	Profile.set_flag(FLAG_SEEN + house)
	_reason = "ban_reason_" + house
	_free = true
	await Dialogue.say(["mod_guard_" + house], _box())
	while Dialogue.active:
		await get_tree().process_frame
	await overworld.throw_out()


## One of his shouts on the status bar, round and round; the first when he appears and one each time he closes in.
func _on_bark() -> void:
	if _hud == null:
		return
	_barks += 1
	_hud.show_notice(Loc.text("mod_bark_%d" % (1 + (_barks - 1) % BARKS)))


## An escape says how it went and clears the warning; the first one in a save also pays MOD_ESCAPE_POINTS Points. A catch and a cancelled
## chase say nothing here, and a dismissed one (the invincibility) keeps the warning.
func _on_chase_ended(how: String) -> void:
	if how != "building" and how != "road":
		return
	Profile.set_flag(FLAG_WARNED, false)
	var boxes: Array = ["mod_escape_building" if how == "building" else "mod_escape_road"]
	var points := Game.const_int("MOD_ESCAPE_POINTS")
	if not Profile.has_flag(FLAG_ESCAPED):
		Profile.set_flag(FLAG_ESCAPED)
		Profile.add_points(points)
		boxes.append("mod_escape_reward")
	await Dialogue.say(boxes, {"vars": {"points": points}, "tile_row": overworld.interact_tile_row})


## The hammer is down. The ban is a defeat that costs more: an encounter of kind `mod` (free after a guarded door, `_free`). With the
## invincibility on (the Konami code or F8) he finds no ban button, leaves, and nothing is lost; the player stays warned.
func _on_caught() -> void:
	if Profile.has_flag(Profile.FLAG_INVINCIBLE):
		await Dialogue.say(["mod_invincible"], _box())
		overworld.dismiss_moderator()
		return
	await EncounterManager.start({"kind": "mod", "zone_id": "MOD", "reason": _reason, "free": _free})


## A box in his name, placed by the player's row like any dialogue of the overworld.
func _box() -> Dictionary:
	return {"speaker": SPEAKER, "tile_row": overworld.interact_tile_row}
