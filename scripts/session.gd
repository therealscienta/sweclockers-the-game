# res://scripts/session.gd
class_name Session
extends Node
## One running game. It starts it, as a new game or from the autosave, and ties the overworld to `Profile`, `Save` and the
## HUD (docs/GDD-tech.md section 12). The overworld stays a mode that knows nothing of Likes or the disk: it only gets its
## `gate_check` and `chance_mult` here, and Profile answers its hazard and Kaffemaskin signals.
##
## Other systems reach it through the group "session" (`get_tree().call_group(&"session", "wake_at_rest")`) or just call
## `Profile` and `Save.autosave()` and never need it.

var overworld: Overworld
var _loading := false


func _ready() -> void:
	add_to_group(&"session")


func _exit_tree() -> void:
	Profile.in_game = false


## Wires the overworld and starts the game: from the autosave unless `fresh`, or when there is none (or it is unusable).
func begin(world: Overworld, hud: Hud, fresh := false) -> void:
	overworld = world
	world.gate_check = Profile.gate_check
	world.hazard_stepped.connect(Profile.hazard)
	world.interacted.connect(_on_interacted)
	world.stepped.connect(_on_stepped)
	world.room_changed.connect(_on_room_changed)
	# Connected to this node's own methods, so they go when the session does (Profile and Save outlive it).
	Profile.standing_changed.connect(_on_standing_changed)
	Profile.likes_changed.connect(_on_counter_changed)
	Profile.points_changed.connect(_on_counter_changed)
	hud.attach(world)
	if fresh or not continue_game():
		new_game()


## A new game over whatever was saved: START_LIKES, S1, and the first autosave right away.
func new_game() -> void:
	Save.delete()
	Profile.new_game()
	Save.new_game()
	Profile.in_game = true
	_start_overworld(false)
	Save.write(true)  # silent: no "Sparat." toast for a game that has just begun


## Loads the autosave and puts the player back on their tile. False when there is no usable save (`Save.error` says why).
func continue_game() -> bool:
	if not Save.load_game():
		return false
	Profile.in_game = true
	_start_overworld(true)
	return true


## After a defeat (S4): full HP, back on the tile beside the last Kaffemaskin used.
func wake_at_rest() -> void:
	var rest := Profile.wake_at_rest()
	var face: Array = rest.get("facing", [0, -1])
	overworld.start(String(rest.get("room", "S1")), Vector2i(int(rest.get("col", 2)), int(rest.get("row", 2))), Vector2i(int(face[0]), int(face[1])))
	Save.autosave()


func _start_overworld(from_save: bool) -> void:
	_loading = true  # entering the saved room is not news worth a write
	if from_save:
		overworld.restore(Save.position)
	else:
		overworld.start()
	_loading = false
	_sync_overworld()


## What the overworld reads from Profile: the padlocks and the encounter chance (rank and Repel).
func _sync_overworld() -> void:
	overworld.chance_mult = Profile.chance_mult()
	if overworld.room != null:
		overworld.refresh_gates()


func _on_standing_changed() -> void:
	_sync_overworld()
	Save.autosave()


func _on_counter_changed(_value: int, _delta: int) -> void:
	Save.autosave()


func _on_room_changed(_room_id: String) -> void:
	if not _loading:
		Save.autosave()


func _on_stepped(_at: Vector2i) -> void:
	Profile.repel_tick()


func _on_interacted(_target_id: String, kind: String) -> void:
	if kind == "kaffe":
		await _drink_coffee()


## The free Kaffemaskin of an area's pinned thread: full HP, and this tile is where a defeat wakes the player.
func _drink_coffee() -> void:
	Profile.set_rest(overworld.room.id, overworld.tile.x, overworld.tile.y, overworld.facing)
	Profile.heal_full()
	Save.autosave()
	await Dialogue.say(["ui_coffee_use"], {"tile_row": maxi(overworld.tile.y, overworld.tile.y + overworld.facing.y)})
