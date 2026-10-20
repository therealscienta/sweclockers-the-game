# res://scripts/modes/overworld.gd
class_name Overworld
extends Node2D
## S2 overworld mode (docs/GDD-tech.md section 10). Walking is tile-stepped: one step is one 16 px tile at OW_SPEED,
## the unit the P-03 route model and the encounter counters use. The mode keeps only its position and the collected
## pickups. HP, items, dialogue and fights belong to other systems that listen to the signals below. A room of one screen
## has a fixed view; a bigger one, the world map (S15, section 22), is followed by a camera that keeps the player at
## RoomData.FOLLOW_COL, FOLLOW_ROW of the screen and stops at the room's edges.

signal room_changed(room_id: String)
## Every finished step, with the tile the player now stands on.
signal stepped(at: Vector2i)
## The player stepped into another town of a map (the letter of its map_regions.csv rectangle); also what `region` holds.
signal region_changed(area: String)
## `kind` is npc, news, help, fynd, annons, sell, deal, kaffe or sign; `target_id` is the id in data/objects.csv.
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
## The folder the rooms are read from. A check that wants its own rooms sets it before the node enters the tree.
var data_dir := RoomData.DATA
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
## The letter of the town of a map the player stands in ("" in a thread, and on a road before the first town).
var region := ""
## The top left of what the screen shows of the room, in pixels (zero in a room of one screen).
var camera := Vector2i.ZERO
## The row of the screen that the player, or the tile they face if it is lower, stands on: where the dialogue box goes.
var interact_tile_row: int:
	get:
		return view_row(maxi(tile.y, tile.y + facing.y))

var _rooms: Dictionary[String, RoomData] = {}
var _moves: Dictionary[String, String] = {}
var _world_home := Vector2.ZERO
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

@onready var _world: Node2D = $World
@onready var _view: RoomView = $World/View
@onready var _props: Node2D = $World/Props
@onready var _player: Sprite2D = $World/Player
@onready var _prompt: Sprite2D = $World/Prompt


func _ready() -> void:
	add_to_group(&"overworld")
	_rooms = RoomData.load_all(data_dir)
	_moves = RoomData.load_moves(data_dir)
	_world_home = _world.position
	_step_sec = TILE / Game.const_float("OW_SPEED")
	_prompt.texture = Art.prompt()
	_prompt.hframes = _prompt.texture.get_width() / TILE
	_view.show_zones = show_zones


## Enters a room at a tile. With no tile it is the room's `P` start, so `start()` begins a new game in S1. A room that has moved
## (room_moves.csv: S2 became the map) is entered at its new room's start, whatever tile was given.
func start(room_id := "S1", at := RoomData.NO_TILE, face := Vector2i.DOWN) -> void:
	if not _rooms.has(room_id) and _moves.has(room_id):
		room_id = _moves[room_id]
		at = RoomData.NO_TILE
	room = _rooms[room_id]
	tile = room.start if at == RoomData.NO_TILE else at
	facing = face
	region = room.region_at(tile)
	_stepping = false
	_view.set_room(room)
	_build_props()
	_roller.enter_room()
	_update_player()
	room_changed.emit(room_id)
	if region != "":  # a map is entered in a town
		region_changed.emit(region)


## A room by its id (the debug warp reads where a door leads).
func room_of(room_id: String) -> RoomData:
	return _rooms[room_id]


## True while a step or a door fade is running.
func is_moving() -> bool:
	return _stepping or _busy


## True while the screen fades through a door: the player is not walking but cannot act either.
func is_fading() -> bool:
	return _busy


## The middle of the player's sprite on screen, where effects such as the cheat flash go.
func player_center() -> Vector2:
	return _player.global_position + Vector2(TILE, TILE) * 0.5


## The row of the screen a row of the room is on (the camera's first row subtracted).
func view_row(tile_y: int) -> int:
	return tile_y - floori(camera.y / float(TILE))


## The x on screen of the middle of a column of the room.
func view_x(tile_x: int) -> float:
	return float(tile_x * TILE + TILE / 2 - camera.x)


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
	var way := RoomData.inward(tile, Vector2i(room.cols, room.rows))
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
	if not _rooms.has(room_id) and _moves.has(room_id):  # a save from before the room moved: the new room's start
		start(room_id)
		return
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
	_enter_region()
	var glyph := room.glyph(tile)
	if glyph == "I" and room.pickups.has(tile):
		_collect(tile)
	elif glyph == "~":
		hazard_stepped.emit(Game.const_float("OW_HAZARD_PCT"), room.hazard_sprite.trim_prefix("ov_"))
	if room.doors.has(tile) and room.doors[tile].kind != "barrier":  # a barrier whose gate is open is only floor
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
	var arrival := _rooms[door.to].arrival(door.to_tile, door.way)
	start(door.to, arrival.tile, arrival.facing)
	if fade:
		await fade.fade_in()
	_busy = false


func _request(encounter: Dictionary) -> void:
	encounter["room"] = room.id
	encounter["area"] = room.area
	locked = true
	encounter_requested.emit(encounter)


## A on the tile ahead: a breadcrumb sign takes its door (the sign's row in doors.csv), anything else is told to the systems
## that listen to `interacted`.
func _interact() -> void:
	var target := tile + facing
	if not room.objects.has(target):
		return
	var object := room.objects[target]
	if object.kind == "crumb" and room.doors.has(target):
		_take_door(room.doors[target])
	else:
		interacted.emit(object.id, object.kind)


## Says which town of a map the player has walked into. A tile in no region (a road) keeps the town the player was in.
func _enter_region() -> void:
	var area := room.region_at(tile)
	if area != "" and area != region:
		region = area
		region_changed.emit(area)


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
		_add_prop(t, Art.npc(object.sprite) if object.kind == "npc" else Art.tile(object.sprite, room.tileset), 2.0)
	for t in room.doors:
		var door := room.doors[t]
		var barrier: bool = door.kind == "barrier"
		var art := RoomData.door_art(t, door.kind, Vector2i(room.cols, room.rows))
		if art != "":
			var sprite := _add_prop(t, Art.tile(art, room.tileset), 0.0 if barrier else 2.0)
			if barrier:  # the barrier is its own padlock: it is there while the gate is shut
				_lock_sprites[t] = sprite
		if door.gate != "" and not barrier:
			_lock_sprites[t] = _add_prop(t, Art.tile("ov_lock", room.tileset), 0.0)
	for t in room.pickups:
		if not _collected.has(room.pickups[t].id):
			_pickup_sprites[t] = _add_prop(t, Art.tile("ov_pickup_base", room.tileset), 4.0)
			_add_prop(Vector2i.ZERO, Art.item(room.pickups[t].item_id), 0.0, _pickup_sprites[t]).position.y = -2.0
	if room.hazard_sprite != "":
		for t in room.tiles_of("~"):
			_add_prop(t, Art.tile(room.hazard_sprite, room.tileset), 6.0)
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
	_follow(Vector2i(_player.position))
	var side := "d" if facing.y > 0 else ("u" if facing.y < 0 else "r")
	_player.texture = Art.player(("walk_" if _stepping else "idle_") + side)
	_player.hframes = _player.texture.get_width() / TILE
	_player.frame = int(_time * WALK_FPS) % _player.hframes if _stepping else 0
	_player.flip_h = facing.x < 0
	var target := tile + facing
	_prompt.visible = not _stepping and not locked and not _busy and room.objects.has(target)
	_prompt.position = Vector2(target * TILE) + Vector2(0, -12)
	_prompt.frame = int(_time * 4.0) % _prompt.hframes


## Puts the camera on the player (`RoomData.camera_for`). It moves in whole pixels, so the room scrolls as smoothly as a step.
func _follow(at: Vector2i) -> void:
	camera = RoomData.camera_for(room.pixel_size(), at)
	_world.position = _world_home - Vector2(camera)
	_view.set_view(Vector2i(floori(camera.x / float(TILE)), floori(camera.y / float(TILE))))
