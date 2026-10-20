# res://scripts/cheat.gd
class_name Cheat
extends Node
## S12: the Konami cheat (docs/GDD-systems.md section 8, docs/GDD-tech.md section 17). Up, up, down, down, left, right,
## left, right, B, A works in the overworld, in the menus of a battle and in a boss stage, while a game runs. It pays
## KONAMI_LIKES Likes the first time per save, fills HP, turns the invincibility flag on (first time) or flips it (later),
## sets `cheat_konami`, and shows a joke line.
##
## The buffer (`Konami`) counts presses only while the cheat is available: no game running, a dialogue open, a screen that
## locks the overworld or called `block()`, a fade, or a mode that is not at a calm moment all clear it. The final A is
## swallowed (`set_input_as_handled`, so a battle menu does not select), and the joke line is a dialogue box opened in the
## same input event, which locks the overworld and freezes a stage before either polls the button.
##
## Main adds one node, next to Session. Other systems reach it through the group "cheat":
## `get_tree().call_group(&"cheat", "block", &"market")` while a screen of theirs is open, `unblock` after it.
##
## A mode scene may implement these, all optional (the stub modes have none):
##   cheat_ready() -> bool          false while the cheat must wait (a battle outside its menus, a stage that talks or ends)
##   cheat_applied(invincible)      the cheat refilled HP and set the invincibility; the mode updates its own copy
##   cheat_say(key, vars)           shows the joke line the mode's way, awaitable (a stage freezes while it talks)
##   cheat_spot() -> Vector2        screen position of the mascot, for the flash

## The cheat fired. `first` is the activation that paid the Likes, `invincible` what the flag is now. S10 plays the cheat-on
## jingle (`assets/audio/sfx/cheat_on.wav`) from here.
signal activated(first: bool, invincible: bool)

const FLAG_KONAMI := "cheat_konami"
const KEY_FIRST := "ui_konami_first"
const KEY_ON := "ui_konami_on"
const KEY_OFF := "ui_konami_off"
## Where the flash lands when nothing says where the mascot is.
const SCREEN_CENTER := Vector2(160, 90)

var overworld: Overworld
var buffer: Konami
var flash: CheatFlash

var _now := 0.0
var _blocks: Dictionary[StringName, bool] = {}
var _busy := false


func _ready() -> void:
	add_to_group(&"cheat")
	buffer = Konami.new(Game.const_int("KONAMI_BUFFER_LEN"), Game.const_float("KONAMI_TIMEOUT_SEC"))
	flash = CheatFlash.new()
	add_child(flash)


## Wires the overworld: its tile row places the joke line, and it says when the player cannot act.
func begin(world: Overworld) -> void:
	overworld = world


func _process(delta: float) -> void:
	_now += delta


## A screen that must not be cheated in (the Marketplace, settings) calls this while it is open.
func block(reason: StringName) -> void:
	_blocks[reason] = true
	buffer.clear()


func unblock(reason: StringName) -> void:
	_blocks.erase(reason)


func _input(event: InputEvent) -> void:
	if not event.is_pressed():
		return
	var action := _pressed_action(event)
	if action.is_empty():
		return
	if not available():
		buffer.clear()
		return
	if buffer.feed(action, _now):
		get_viewport().set_input_as_handled()  # the final A must not also select, jump or talk
		activate()


## True when a press may count toward the code and the code may fire.
func available() -> bool:
	if not Profile.in_game or _busy or Dialogue.active or not _blocks.is_empty() or get_tree().paused:
		return false
	if EncounterManager.running:
		var mode := EncounterManager.mode_node
		return is_instance_valid(mode) and (not mode.has_method(&"cheat_ready") or bool(mode.call(&"cheat_ready")))
	return overworld == null or (is_instance_valid(overworld) and not overworld.locked and not overworld.is_fading())


## The effects, then the joke line (awaitable: it returns when the box has closed). Everything before the line is
## synchronous, so the dialogue locks the overworld in the input event of the final A.
func activate() -> void:
	if _busy:
		return
	_busy = true
	var mode := _mode()
	var first := not Profile.has_flag(FLAG_KONAMI)
	var on := first or not Profile.has_flag(Profile.FLAG_INVINCIBLE)
	var likes := Game.const_int("KONAMI_LIKES")
	Profile.set_flag(FLAG_KONAMI)
	Profile.set_flag(Profile.FLAG_INVINCIBLE, on)
	if first:
		Profile.add_likes(likes)
	Profile.heal_full()
	if mode != null and mode.has_method(&"cheat_applied"):
		mode.call(&"cheat_applied", on)
	print("[S12] konami first=%s invincible=%s likes=%d hp=%d" % [first, on, Profile.likes, Profile.hp])
	activated.emit(first, on)
	flash.play(_spot(mode))
	var key := KEY_FIRST if first else (KEY_ON if on else KEY_OFF)
	var vars := {"n": likes} if first else {}
	if mode != null and mode.has_method(&"cheat_say"):
		await mode.call(&"cheat_say", key, vars)
	else:
		await Dialogue.say([key], _box_opts(mode, vars))
	_busy = false


## The mode that runs, or null in the overworld.
func _mode() -> Node:
	var mode := EncounterManager.mode_node
	return mode if EncounterManager.running and is_instance_valid(mode) else null


func _spot(mode: Node) -> Vector2:
	if mode != null and mode.has_method(&"cheat_spot"):
		return mode.call(&"cheat_spot")
	if mode == null and is_instance_valid(overworld) and overworld.room != null:
		return overworld.player_center()
	return SCREEN_CENTER


## The box at the top of a mode's screen; in the overworld the usual rule (the bottom, flipped up from the player's row).
func _box_opts(mode: Node, vars: Dictionary) -> Dictionary:
	var opts := {"vars": vars}
	if mode != null:
		opts["top"] = true
	elif is_instance_valid(overworld) and overworld.room != null:
		opts["tile_row"] = overworld.view_row(overworld.tile.y)
	return opts


## The counted action this event presses, or empty. A held key repeats as echo events, which `is_action_pressed(action,
## false)` leaves out, and a stick held past its dead zone sends event after event: only the one that pressed counts.
func _pressed_action(event: InputEvent) -> StringName:
	for action in Konami.COUNTED:
		if event.is_action_pressed(action, false):
			if event is InputEventJoypadMotion and not Input.is_action_just_pressed(action):
				return &""
			return action
	return &""
