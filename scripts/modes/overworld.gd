# res://scripts/modes/overworld.gd
class_name Overworld
extends Node2D
## S2 overworld mode (docs/GDD-tech.md section 10). Walking is tile-stepped: one step is one 16 px tile at OW_SPEED,
## the unit the P-03 route model and the encounter counters use. The mode keeps only its position and the collected
## pickups. HP, items, dialogue and fights belong to other systems that listen to the signals below.

signal room_changed(room_id: String)
## Every finished step, with the tile the player now stands on.
signal stepped(at: Vector2i)
## `kind` is npc, news, help, fynd, annons, sell, deal or kaffe; `target_id` is the id in data/objects.csv.
signal interacted(target_id: String, kind: String)
signal pickup_collected(pickup_id: String, item_id: String)
## The player stepped on a pickup that `pickup_check` refused (the bag is full); it stays where it is.
signal pickup_blocked(pickup_id: String, item_id: String)
## Share of max HP for one step onto a `~` tile (OW_HAZARD_PCT), and what kind of tile it is (`vent` or `pool`, the room's
## hazard sprite without its `ov_`). Whoever owns HP applies it and says what happened.
signal hazard_stepped(damage_pct: float, kind: String)
## The player pushed against a door that `gate_check` refused, with the gate string from doors.csv.
signal door_blocked(gate: String)
## {kind: "wild", zone_id, room, area} from a hidden zone, or {kind: "boss", stage_id, room, area, confirm: true} from a boss
## link (`confirm` asks the player first; a handler that turns the link down calls `back_off()`). The overworld locks itself;
## the handler calls `encounter_finished()` when it hands control back.
signal encounter_requested(encounter: Dictionary)

const TILE := RoomData.TILE
const WALK_FPS := 8.0
const DIRS: Dictionary[StringName, Vector2i] = {
	&"btn_up": Vector2i.UP, &"btn_down": Vector2i.DOWN, &"btn_left": Vector2i.LEFT, &"btn_right": Vector2i.RIGHT,
}

var fade: Fade
## Blocks new steps, interaction and encounter rolls (dialogue, menus). A step already begun still finishes.
var locked := false
## Takes one gate atom from doors.csv ("boss:1", "rank:GATE_RANK_STATIONARA") and says whether it is met. S6 supplies it.
var gate_check: Callable = func(_atom: String) -> bool: return true
## Multiplies the zone chance: Entusiast x0.8 and Repel x0.3 (S4 and S6 set it).
var chance_mult := 1.0
## Takes one pickup row ({id, item_id, class}) and says whether the player can take it (S9: there is room in the bag).
var pickup_check: Callable = func(_pickup: Dictionary) -> bool: return true
## Takes one object row ({kind, id, sprite, home}) and answers the tile it stands on now (S9: Grindvakten steps aside once
## the gate is open). `home` is the tile of data/objects.csv.
var place_object: Callable = func(object: Dictionary) -> Vector2i: return object.home
var show_zones := false: set = _set_show_zones
var room: RoomData
var tile := Vector2i.ZERO
var facing := Vector2i.DOWN

var _rooms: Dictionary[String, RoomData] = {}
var _roller := EncounterRoller.new()
var _collected: Dictionary[String, bool] = {}
var _pickup_sprites: Dictionary[Vector2i, Sprite2D] = {}
var _lock_sprites: Dictionary[Vector2i, Sprite2D] = {}
var _anim_sprites: Array[Sprite2D] = []
var _stepping := false
var _step_to := Vector2i.ZERO
var _step_t := 0.0
var _step_sec := 0.25
var _busy := false  # fading through a door
var _time := 0.0
var _latest := Vector2i.ZERO
var _fresh := false  # the held direction was pressed this frame

@onready var _view: RoomView = $World/View
@onready var _props: Node2D = $World/Props
@onready var _player: Sprite2D = $World/Player
@onready var _prompt: Sprite2D = $World/Prompt


func _ready() -> void:
	add_to_group(&"overworld")
	_rooms = RoomData.load_all()
	_step_sec = TILE / Game.const_float("OW_SPEED")
	_prompt.texture = Art.prompt()
	_prompt.hframes = _prompt.texture.get_width() / TILE
	_view.show_zones = show_zones


## Enters a room at a tile. With no tile it is the room's `P` start, so `start()` begins a new game in S1.
func start(room_id := "S1", at := RoomData.NO_TILE, face := Vector2i.DOWN) -> void:
	room = _rooms[room_id]
	tile = room.start if at == RoomData.NO_TILE else at
	facing = face
	_stepping = false
	_view.set_room(room)
	_build_props()
	_roller.enter_room()
	_update_player()
	room_changed.emit(room_id)


## True while a step or a door fade is running.
func is_moving() -> bool:
	return _stepping or _busy


## True while the screen fades through a door: the player is not walking but cannot act either.
func is_fading() -> bool:
	return _busy


## The middle of the player's sprite on screen (the overworld's camera is fixed), where effects such as the cheat flash go.
func player_center() -> Vector2:
	return _player.global_position + Vector2(TILE, TILE) * 0.5


## Unlocks the overworld after an encounter or a stage and starts the post-fight cooldown.
func encounter_finished() -> void:
	locked = false
	_roller.fight_finished()


## The door on the tile the player faces, as its doors.csv row; empty when there is none, or the player is mid-step or fading
## through a door. The HUD names it.
func facing_door() -> Dictionary:
	if room == null or _stepping or _busy:
		return {}
	return room.doors.get(tile + facing, {})


## The object (an objects.csv row) on the tile the player faces; empty when there is none or the player is mid-step.
func facing_object() -> Dictionary:
	if room == null or _stepping or _busy:
		return {}
	return room.objects.get(tile + facing, {})


## Steps off the boss link the player turned down: one tile into the room, facing in, and free to walk on.
func back_off() -> void:
	var way := RoomData.inward(tile)
	facing = way
	_step_to = tile + way
	_step_t = 0.0
	_stepping = true
	locked = false


## Redraws the padlocks after a gate opened while the player stands in the room (a boss was cleared).
func refresh_gates() -> void:
	for t in _lock_sprites:
		_lock_sprites[t].visible = not _gate_open(room.doors[t].gate)


## Puts the objects back on the tiles `place_object` names and redraws them (after a flag changed where one stands).
func refresh_objects() -> void:
	if room != null:
		_build_props()


func snapshot() -> Dictionary:
	return {"room": room.id, "col": tile.x, "row": tile.y, "facing": [facing.x, facing.y], "collected": _collected.keys()}


## Puts the player back where `snapshot()` found them. A save names a room or a tile that does not exist (a hand-edited
## file, an older build) falls back to a new game's start, with the pickups already collected kept.
func restore(data: Dictionary) -> void:
	_collected.clear()
	for id: String in data.get("collected", []):
		_collected[id] = true
	var room_id := str(data.get("room", ""))
	var at := Vector2i(int(data.get("col", -1)), int(data.get("row", -1)))
	if not _rooms.has(room_id) or _rooms[room_id].glyph(at) == "#":  # glyph() answers "#" outside the grid
		start()
		return
	var face: Array = data.get("facing", [0, 1])
	start(room_id, at, Vector2i(int(face[0]), int(face[1])))


func _set_show_zones(value: bool) -> void:
	show_zones = value
	if is_node_ready():
		_view.show_zones = value


func _process(delta: float) -> void:
	if room == null:
		return
	_time += delta
	for sprite in _anim_sprites:
		sprite.frame = int(_time * float(sprite.get_meta(&"fps"))) % sprite.hframes
	for base in _pickup_sprites.values():  # the icon bobs with its shadow
		base.get_child(0).position.y = -2.0 - base.frame
	var dir := _read_direction()
	var can_act := not locked and not _busy
	if _stepping:
		_step_t += delta
		if _step_t >= _step_sec:
			var carry := _step_t - _step_sec
			_finish_step()
			# Time left over carries into the next step, so a held key keeps the full OW_SPEED.
			if dir != Vector2i.ZERO and not locked and not _busy and _try_step(dir):
				_step_t = carry
	elif can_act:
		if Input.is_action_just_pressed(&"btn_a"):
			_interact()
		elif dir != Vector2i.ZERO:
			_try_step(dir)
	_update_player()


## The held direction; when two are held the most recent press wins.
func _read_direction() -> Vector2i:
	var held: Array[Vector2i] = []
	_fresh = false
	for action in DIRS:
		if Input.is_action_just_pressed(action):
			_latest = DIRS[action]
			_fresh = true
		if Input.is_action_pressed(action):
			held.append(DIRS[action])
	if held.is_empty():
		_latest = Vector2i.ZERO
	elif not held.has(_latest):
		_latest = held[0]
	return _latest


## Faces `dir` and starts a step when the tile ahead is open. Pushing into a blocker only turns the player.
func _try_step(dir: Vector2i) -> bool:
	facing = dir
	var to := tile + dir
	if room.glyph(to) == "#" or room.objects.has(to):
		return false
	if room.doors.has(to) and not _gate_open(room.doors[to].gate):
		if _fresh:
			door_blocked.emit(room.doors[to].gate)
		return false
	_step_to = to
	_step_t = 0.0
	_stepping = true
	return true


func _finish_step() -> void:
	_stepping = false
	tile = _step_to
	stepped.emit(tile)
	var glyph := room.glyph(tile)
	if glyph == "I" and room.pickups.has(tile):
		_collect(tile)
	elif glyph == "~":
		hazard_stepped.emit(Game.const_float("OW_HAZARD_PCT"), room.hazard_sprite.trim_prefix("ov_"))
	if room.doors.has(tile):
		_take_door(room.doors[tile])
	elif _roller.step(glyph == "Z", Game.const_float("ENC_CHANCE_STEP") * room.zone_scale * chance_mult):
		_request({"kind": "wild", "zone_id": room.zone_id(tile)})


func _take_door(door: Dictionary) -> void:
	if door.kind == "boss":
		_request({"kind": "boss", "stage_id": door.to, "confirm": true})
		return
	_busy = true
	if fade:
		await fade.fade_out()
	var way_in := RoomData.inward(door.to_tile)
	start(door.to, door.to_tile + way_in, way_in)
	if fade:
		await fade.fade_in()
	_busy = false


func _request(encounter: Dictionary) -> void:
	encounter["room"] = room.id
	encounter["area"] = room.area
	locked = true
	encounter_requested.emit(encounter)


func _interact() -> void:
	var target := tile + facing
	if room.objects.has(target):
		interacted.emit(room.objects[target].id, room.objects[target].kind)


func _collect(at: Vector2i) -> void:
	var pickup := room.pickups[at]
	if _collected.has(pickup.id):
		return
	if not pickup_check.call(pickup):
		pickup_blocked.emit(pickup.id, pickup.item_id)
		return
	_collected[pickup.id] = true
	_anim_sprites.erase(_pickup_sprites[at])
	_pickup_sprites[at].queue_free()
	_pickup_sprites.erase(at)
	pickup_collected.emit(pickup.id, pickup.item_id)


func _gate_open(gate: String) -> bool:
	for atom in gate.split("+", false):
		if not gate_check.call(atom):
			return false
	return true


func _build_props() -> void:
	for child in _props.get_children():
		child.free()
	_place_objects()
	_anim_sprites.clear()
	_pickup_sprites.clear()
	_lock_sprites.clear()
	for t in room.objects:
		var object := room.objects[t]
		_add_prop(t, Art.npc(object.sprite) if object.kind == "npc" else Art.tile(object.sprite, room.area), 2.0)
	for t in room.doors:
		var door := room.doors[t]
		_add_prop(t, Art.tile(RoomData.door_art(t, door.kind), room.area), 2.0)
		if door.gate != "":
			_lock_sprites[t] = _add_prop(t, Art.tile("ov_lock", room.area), 0.0)
	for t in room.pickups:
		if not _collected.has(room.pickups[t].id):
			_pickup_sprites[t] = _add_prop(t, Art.tile("ov_pickup_base", room.area), 4.0)
			_add_prop(Vector2i.ZERO, Art.item(room.pickups[t].item_id), 0.0, _pickup_sprites[t]).position.y = -2.0
	if room.hazard_sprite != "":
		for t in room.tiles_of("~"):
			_add_prop(t, Art.tile(room.hazard_sprite, room.area), 6.0)
	refresh_gates()


## Re-keys the room's objects by the tile each stands on now. An object that has nowhere to go stays on its home tile.
func _place_objects() -> void:
	var placed: Dictionary[Vector2i, Dictionary] = {}
	for object in room.objects.values():
		var at: Vector2i = place_object.call(object)
		if placed.has(at) or (at != object.home and room.objects.has(at) and room.objects[at] != object):
			at = object.home
		placed[at] = object
	room.objects = placed


func _add_prop(at: Vector2i, texture: Texture2D, fps: float, parent: Node = _props) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.hframes = texture.get_width() / TILE
	sprite.centered = false
	sprite.position = Vector2(at * TILE)
	sprite.set_meta(&"fps", fps)
	parent.add_child(sprite)
	if fps > 0.0 and sprite.hframes > 1:
		_anim_sprites.append(sprite)
	return sprite


func _update_player() -> void:
	var pos := Vector2(tile * TILE)
	if _stepping:
		pos = pos.lerp(Vector2(_step_to * TILE), clampf(_step_t / _step_sec, 0.0, 1.0))
	_player.position = pos.round()
	var side := "d" if facing.y > 0 else ("u" if facing.y < 0 else "r")
	_player.texture = Art.player(("walk_" if _stepping else "idle_") + side)
	_player.hframes = _player.texture.get_width() / TILE
	_player.frame = int(_time * WALK_FPS) % _player.hframes if _stepping else 0
	_player.flip_h = facing.x < 0
	var target := tile + facing
	_prompt.visible = not _stepping and not locked and not _busy and room.objects.has(target)
	_prompt.position = Vector2(target * TILE) + Vector2(0, -12)
	_prompt.frame = int(_time * 4.0) % _prompt.hframes
