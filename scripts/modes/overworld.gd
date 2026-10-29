# res://scripts/modes/overworld.gd
class_name Overworld
extends Node2D
## S2 overworld mode (docs/GDD-tech.md section 10). Walking is tile-stepped: one step is one 16 px tile at OW_SPEED,
## the unit the P-03 route model and the encounter counters use. The mode keeps only its position and the collected
## pickups. HP, items, dialogue and fights belong to other systems that listen to the signals below. A room of one screen
## has a fixed view; a bigger one, the world map (S15, section 22), is followed by a camera that keeps the player at
## RoomData.FOLLOW_COL, FOLLOW_ROW of the screen and stops at the room's edges.
##
## V1 (section 26): the characters (the player, the NPCs, the clerks and the Moderator) are sprites of the `Actors` node, which draws
## its children by their y, so one nearer to the viewer is in front; props, doors and pickups are in `Props` below it. A character frame
## is 16 px wide and 16 or 24 px tall, and `Art.stand` puts its feet on the bottom edge of its tile.
##
## S16 (sections 23 and 28): the front door of a derail house (O1, O2) is an ordinary house door the first time, and the first time into each
## house (`derail_seen` says whether the player has been in). Once `derail_warned` says the player has been told off, a house they have
## been in does not take them in again: the overworld locks itself and asks (`derail_moved`), and when its handler calls
## `throw_out()` the player stands at the house's landing tile (data/derail_landings.csv), the house is locked, and a `Moderator` appears
## `MOD_SPAWN_STEPS` path tiles away and chases them. The chase ends by a catch (`moderator_caught`) or an escape (`chase_ended`); the
## overworld knows nothing of Likes, flags or bans. A plain house with a landing tile is one he guards (1.3.0: Stortrollet's hall, O3): while
## `mod_guards` says so its front door stops the player the same way (`guard_stopped`), so every player has met him before the reveal.
##
## 1.4.0 (section 36): an object of kind `guard` is a fake moderator of the hack act. It stands facing one way of its row in data/guards.csv,
## turns to the next every FAKE_TURN_SEC, and when the player stands in its line of sight (straight ahead, up to `sight` tiles, nothing solid
## between) the overworld locks, a red "!" goes up over it and `guard_spotted` asks for the fight. `object_present` keeps the people of the act
## off the rooms until it lets them in (and the ones it is over for out again).
##
## V8 (section 31): with the Turbostolen switched on (`ride_check`) the player rolls on the map at OW_RIDE_SPEED, double the walk. `riding()`
## is derived and never stored: the chair is on, the room scrolls (only the map does, so a house, a stair and a second floor are on foot)
## and the Moderator is not chasing (his pace was tuned against 0.25 s a tile). A step takes the pace that `riding()` gave when it began.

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
## {kind: "wild", zone_id, room, area} from a zone (`RoomData.zone_at`), or {kind: "boss", stage_id, room, area, confirm: true} from a boss
## link (`confirm` asks the player first; a handler that turns the link down calls `back_off()`). The overworld locks itself;
## the handler calls `encounter_finished()` when it hands control back.
signal encounter_requested(encounter: Dictionary)
## The player took a derail link for the first time: it worked as a link and they stand on the other side. The Moderator warns them.
signal derail_warning
## The player walked into a derail house or a house he guards through its front door (the first time, or in escaping a chase): `house` is
## its room id. The handler remembers it, and `derail_seen` and `mod_guards` answer for it from then on.
signal derail_entered(house: String)
## The player took a derail link after the warning. The overworld is locked; the handler says the post was moved and calls `throw_out()`.
signal derail_moved(door: Dictionary)
## The player walked to the front door of a house the Moderator guards (`mod_guards`). The overworld is locked; the handler says his line
## and calls `throw_out()`, and the chase is the derail one from that house's landing tile.
signal guard_stopped(door: Dictionary)
## The Moderator is on the map and has begun to chase (the sting and the chase tune play from here).
signal chase_started
## The chase is over: `how` is `building` (the player went into the other building), `road` (out of the town), `caught`,
## `cancelled` (the player was put in another room, a defeat's wake-up or a warp) or `dismissed` (he left after a catch that cost
## nothing). The music goes back to the map's, except after a catch, where it goes on under the ban notice.
signal chase_ended(how: String)
## The Moderator is within reach again after a while: a line for the status bar.
signal chase_bark
## He caught the player and the hammer has come down. The overworld stays locked until `dismiss_moderator()` or the next `start()`.
signal moderator_caught
## A fake moderator (an object of kind `guard`, 1.4.0) saw the player, or the player spoke to one. The overworld is locked and the "!" is up;
## the handler runs the fight and calls `encounter_finished()` as for any encounter (or unlocks it). A guard that saw the player does not see
## them again until they have left its line once, so a fight that was fled is not asked for at once again.
signal guard_spotted(object: Dictionary)

const TILE := RoomData.TILE
const WALK_FPS := 8.0
## The frames a second of the Turbostolen's wheels (two frames a roll strip).
const ROLL_FPS := 12.0
## The frames of a town's sign on the map (A5): the strip is two frames side by side, each two tiles wide.
const SIGN_FRAMES := 2
## The `door_blocked` gate of a building the Moderator has locked.
const GATE_MODERATOR := "moderator"
## The `door_blocked` gate of the front of a locked house (houses.csv class L): a gate that never opens.
const GATE_LOCKED := RoomData.GATE_LOCKED
## The `door_blocked` gate of the closed gate at the end of a stub road: it never opens either.
const GATE_LOCKED_ROAD := RoomData.GATE_LOCKED_ROAD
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
## Says whether the player has had the Moderator's warning (S16: Session answers with the flag `mod_warned`). Until then a derail door is a
## plain link that warns on arrival; after it, it starts a chase.
var derail_warned: Callable = func() -> bool: return false
## Takes the id of a derail house ("O1") and says whether the player has been in it (S16: Session answers from the flags `mod_seen_o1` and
## `mod_seen_o2`). A house they have not been in is entered freely at its front door, warned or not: its content is theirs to reach once. A data
## folder without the answer (a check's own overworld) counts every house as seen.
var derail_seen: Callable = func(_house: String) -> bool: return true
## Takes the id of a house whose front door is a plain door with a landing tile in data/derail_landings.csv (O3, Stortrollet's hall) and
## says whether the Moderator stops the player there now (Session answers: the first time, until `derail_entered` or the stop itself has set
## `mod_seen_o3`). A data folder without the answer guards nothing.
var mod_guards: Callable = func(_house: String) -> bool: return false
## Says whether the Turbostolen is switched on in the bag (S9: the flag `ride_on`). `riding()` adds where the player is.
var ride_check: Callable = func() -> bool: return false
## Multiplies the zone chance: Hedersmedlem x0.8 and Repel x0.3 (S4 and S6 set it).
var chance_mult := 1.0
## Takes one pickup row ({id, item_id, class}) and says whether the player can take it (S9: there is room in the bag).
var pickup_check: Callable = func(_pickup: Dictionary) -> bool: return true
## Takes one object row ({kind, id, sprite, home}) and answers the tile it stands on now (S9: Grindvakten steps aside once
## the gate is open). `home` is the tile of data/objects.csv.
var place_object: Callable = func(object: Dictionary) -> Vector2i: return object.home
## Takes one object row and answers true once it has paid out and should look used: a board is then drawn grey and still
## (`Art.used`). Whoever owns what the boards give says so (Community) and calls `refresh_objects()` when it changes.
var object_used: Callable = func(_object: Dictionary) -> bool: return false
## Takes one object row and says whether it is in its room now (1.4.0: the people of the hack act are there only while it runs, and
## Grindvakten leaves his post for it). An absent object is not drawn and does not block; the next build of the room asks again.
var object_present: Callable = func(_object: Dictionary) -> bool: return true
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

## The Moderator while a chase runs or a catch is being played out, else null. `chasing` is true from the throw-out to the catch or the escape.
var chase: Moderator
var chasing := false

var _rooms: Dictionary[String, RoomData] = {}
var _landings: Dictionary[String, Dictionary] = {}
var _derail_door: Dictionary = {}  ## the front door the Moderator is throwing the player out of, from `derail_moved` to `throw_out()`
var _derail_tile := RoomData.NO_TILE
var _mod_lock := RoomData.NO_TILE  ## the front door of the house the player was thrown out of, shut while the Moderator is there
var _mod_lock_room := ""  ## the id of that house
var _mod_lock_sprite: Sprite2D
var _chase_id := 0  ## counts the chases and the ends of one, so a swing that outlives its chase says nothing
var _moves: Dictionary[String, String] = {}
var _world_home := Vector2.ZERO
var _roller := EncounterRoller.new()
var _collected: Dictionary[String, bool] = {}
var _pickup_sprites: Dictionary[Vector2i, Sprite2D] = {}
var _lock_sprites: Dictionary[Vector2i, Sprite2D] = {}
var _anim_sprites: Array[Sprite2D] = []
var _npc_sprites: Array[Sprite2D] = []  ## the NPCs and clerks of the room, in `_actors` beside the player
var _stepping := false
var _step_to := Vector2i.ZERO
var _step_t := 0.0
var _step_sec := 0.25
var _walk_sec := 0.25  ## the time of a step on foot (TILE / OW_SPEED) and on the chair (TILE / OW_RIDE_SPEED)
var _ride_sec := 0.125
var _busy := false  # fading through a door
var _time := 0.0
var _latest := Vector2i.ZERO
var _fresh := false  # the held direction was pressed this frame
var _oval_half := Vector2i(6, 2)  ## the oval under every character's feet (A5): SHADE_OVAL_HALF_W and _H
var _player_oval: Sprite2D
var _player_shade_at := RoomData.NO_TILE  ## the tile whose floor the player's oval was last coloured for
var _mod_oval: Sprite2D
var _mod_shade_at := RoomData.NO_TILE
var _guard_rows: Dictionary[String, Dictionary] = {}  ## data/guards.csv: the ways each fake moderator looks and how far
var _guards: Array[Dictionary] = []  ## the fake moderators of the room: {object, tile, sprite, facings, turn, t, sight}
var _guard_latch: Dictionary[String, bool] = {}  ## the guards that saw the player, until the player has left their line (kept over a rebuild)
var _turn_sec := 2.0

@onready var _world: Node2D = $World
@onready var _view: RoomView = $World/View
@onready var _props: Node2D = $World/Props
@onready var _actors: Node2D = $World/Actors
@onready var _player: Sprite2D = $World/Actors/Player
@onready var _prompt: Sprite2D = $World/Prompt


func _ready() -> void:
	add_to_group(&"overworld")
	_rooms = RoomData.load_all(data_dir)
	_moves = RoomData.load_moves(data_dir)
	_landings = RoomData.load_derail_landings(data_dir)
	_guard_rows = RoomData.load_guards(data_dir)
	_turn_sec = Game.const_float("FAKE_TURN_SEC")
	_world_home = _world.position
	_walk_sec = TILE / Game.const_float("OW_SPEED")
	_ride_sec = TILE / Game.const_float("OW_RIDE_SPEED")
	_step_sec = _walk_sec
	_prompt.texture = Art.prompt()
	_prompt.hframes = _prompt.texture.get_width() / TILE
	_view.show_zones = show_zones
	_view.shade_top = Game.const_int("SHADE_TOP_PX")
	_view.shade_side = Game.const_int("SHADE_SIDE_PX")
	_view.shadow_offset = Vector2i(Game.const_int("SHADE_PROP_DX"), Game.const_int("SHADE_PROP_DY"))
	_view.skin_sizes = Game.const_int("SKIN_SIZES")
	_oval_half = Vector2i(Game.const_int("SHADE_OVAL_HALF_W"), Game.const_int("SHADE_OVAL_HALF_H"))
	_player_oval = CastShadow.attach_oval(_player, _oval_half, Palette.INK)


## Enters a room at a tile. With no tile it is the room's `P` start, so `start()` begins a new game in S1. A room that has moved
## (room_moves.csv: S2 became the map) is entered at its new room's start, whatever tile was given.
func start(room_id := "S1", at := RoomData.NO_TILE, face := Vector2i.DOWN) -> void:
	if not _rooms.has(room_id) and _moves.has(room_id):
		room_id = _moves[room_id]
		at = RoomData.NO_TILE
	var interrupted := chasing  # a chase belongs to the map: a room entered by any other way ends it
	_clear_chase()
	room = _rooms[room_id]
	_guard_latch.clear()
	tile = room.start if at == RoomData.NO_TILE else at
	facing = face
	region = room.region_at(tile)
	_stepping = false
	_player_shade_at = RoomData.NO_TILE
	_view.set_room(room)
	_build_props()
	_roller.enter_room()
	_update_player()
	room_changed.emit(room_id)
	if region != "":  # a map is entered in a town
		region_changed.emit(region)
	if interrupted:
		chase_ended.emit("cancelled")


## A room by its id (the debug warp reads where a door leads).
func room_of(room_id: String) -> RoomData:
	return _rooms[room_id]


## True while the player rolls on the Turbostolen: it is switched on, the room is the map (the one room that scrolls) and no Moderator
## chases them. Never stored, so there is nothing to dismount and nothing to go stale; a door's fade swaps the sets on the first frame
## of the next room.
func riding() -> bool:
	return room != null and room.scrolls() and not chasing and ride_check.call()


## True while a step or a door fade is running.
func is_moving() -> bool:
	return _stepping or _busy


## True while the screen fades through a door: the player is not walking but cannot act either.
func is_fading() -> bool:
	return _busy


## The middle of the player's sprite on screen, where effects such as the cheat flash go: the middle of the tile for a 16 px frame
## and 4 px higher for a 24 px one.
func player_center() -> Vector2:
	return _player.global_position + Vector2(TILE, TILE - Art.rise(_player.texture)) * 0.5


## The rectangle on screen that the player's frame covers: 16 px wide, 16 or 24 px tall, the feet on the bottom edge of the tile.
## The HUD reads it to let go of its plates while a head is under one.
func player_rect() -> Rect2:
	return Rect2(_player.global_position + _player.offset, Vector2(TILE, TILE + Art.rise(_player.texture)))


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
	var door: Dictionary = room.doors.get(tile + facing, {})
	if not door.is_empty() and tile + facing == _mod_lock:  # the Moderator has locked it: its name says so (`<label>_locked`)
		door = door.merged({"label": String(door.label) + "_locked"}, true)
	return door


## The object (an objects.csv row) on the tile the player faces; empty when there is none or the player is mid-step.
func facing_object() -> Dictionary:
	if room == null or _stepping or _busy:
		return {}
	return room.objects.get(tile + facing, {})


## The text key of what a sign says: `thread_<id>`, but the locked title (`thread_o1_title_locked`) on the sign of the building the
## Moderator has locked.
func sign_key(target_id: String) -> String:
	if _mod_lock != RoomData.NO_TILE and target_id == "sign_" + _mod_lock_room.to_lower():
		return "thread_%s_title_locked" % _mod_lock_room.to_lower()
	return "thread_" + target_id


## True when the sign `target_id` (`sign_<house>`) stands at a house the story has opened: its front door's gate is a `soon:` atom that holds
## now (S5 after the hack act's CAPTCHA). `Session` then reads the sign's `_open` text.
func sign_open(target_id: String) -> bool:
	var house: Dictionary = room.houses.get(target_id.trim_prefix("sign_").to_upper(), {}) if room != null else {}
	var door: Dictionary = room.doors.get(house.get("door", RoomData.NO_TILE), {}) if not house.is_empty() else {}
	return String(door.get("gate", "")).begins_with(RoomData.GATE_SOON) and _gate_open(door.gate)


## Steps off the boss link the player turned down: one tile into the room, facing in, and free to walk on.
func back_off() -> void:
	var way := RoomData.inward(tile, Vector2i(room.cols, room.rows))
	facing = way
	_step_to = tile + way
	_step_t = 0.0
	_step_sec = _ride_sec if riding() else _walk_sec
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
	if chasing and can_act:  # he stands still while a text, a menu or a fade has the overworld
		_tick_chase(delta)
	elif can_act and not _stepping and not _guards.is_empty():
		_tick_guards(delta)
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
	if chasing and to == chase.tile:  # walking into him
		_caught()
		return false
	if to == _mod_lock:
		if _fresh:
			door_blocked.emit(GATE_MODERATOR)
		return false
	if room.doors.has(to) and not _gate_open(room.doors[to].gate):
		if _fresh:
			door_blocked.emit(room.doors[to].gate)
		return false
	_step_to = to
	_step_t = 0.0
	_step_sec = _ride_sec if riding() else _walk_sec
	_stepping = true
	return true


func _finish_step() -> void:
	_stepping = false
	tile = _step_to
	stepped.emit(tile)
	if chasing and chase.tile == tile:
		_caught()
		return
	_enter_region()
	if chasing and room.region_at(tile) != chase.area:  # out of the town he moderates
		_end_chase("road")
	var glyph := room.glyph(tile)
	if glyph == "I" and room.pickups.has(tile):
		_collect(tile)
	elif glyph == "~":
		hazard_stepped.emit(Game.const_float("OW_HAZARD_PCT"), room.hazard_sprite.trim_prefix("ov_"))
	var seer := {} if chasing else _spotted_by()
	if not seer.is_empty():  # walking into a fake moderator's line: the fight comes before a door or a roll
		_spot(seer)
		return
	if room.doors.has(tile) and room.doors[tile].kind != "barrier":  # a barrier whose gate is open is only floor
		var door := room.doors[tile]
		if chasing:  # a door while he chases is the way out, whoever's it is
			_take_door(door)
		elif _derail_live(door) and derail_warned.call() and derail_seen.call(String(door.to)):
			_hold_at(door)
			derail_moved.emit(door)
		elif _guarded(door):
			_hold_at(door)
			guard_stopped.emit(door)
		else:
			_take_door(door)
	else:
		var zone := {} if chasing else room.zone_at(tile)  # the Moderator's chase never rolls a fight, even in a zone that covers the town
		if _roller.step(not zone.is_empty(), Game.const_float("ENC_CHANCE_STEP") * float(zone.get("scale", 0.0)) * chance_mult):
			_request({"kind": "wild", "zone_id": zone.id, "area": zone.area})


func _take_door(door: Dictionary) -> void:
	if door.kind == "boss":
		_request({"kind": "boss", "stage_id": door.to, "confirm": true})
		return
	var escape := ""
	if chasing:  # a door while he chases is the other building: he does not follow
		chasing = false
		escape = "building"
	var warn: bool = door.kind == "derail" and _derail_live(door)
	_busy = true
	if fade:
		await fade.fade_out()
	var arrival := _rooms[door.to].arrival(door.to_tile, door.way)
	start(door.to, arrival.tile, arrival.facing)
	if _derail_live(door) or _guarded_house(door):
		derail_entered.emit(String(door.to))
	if fade:
		await fade.fade_in()
	_busy = false
	if escape != "":
		chase_ended.emit(escape)
	elif warn:
		derail_warning.emit()


## Asks for an encounter that a system outside the overworld starts (the fight of a fake moderator of the hack act, 1.4.0): the overworld
## locks and hands it on as it does a roll of its own.
func request_encounter(encounter: Dictionary) -> void:
	_request(encounter)


func _request(encounter: Dictionary) -> void:
	encounter["room"] = room.id
	encounter["area"] = encounter.get("area", room.area)
	locked = true
	encounter_requested.emit(encounter)


## True for the front door of a house with a landing tile (data/derail_landings.csv): the doors of O1 and O2. A data folder without the file
## (a check's fixture) has plain doors, and no warning.
func _derail_live(door: Dictionary) -> bool:
	return door.kind == "derail" and _landings.has(String(door.to))


## True for the front door of a plain house with a landing tile: one the Moderator can guard (O3).
func _guarded_house(door: Dictionary) -> bool:
	return door.kind == "house" and _landings.has(String(door.to))


## True when the Moderator stops the player at this door now: a house he guards that `mod_guards` still guards.
func _guarded(door: Dictionary) -> bool:
	return _guarded_house(door) and mod_guards.call(String(door.to))


## The player stands on the door tile `tile` of `door` and the overworld waits for the Moderator's line; `throw_out()` takes it from here.
func _hold_at(door: Dictionary) -> void:
	locked = true
	_derail_door = door
	_derail_tile = tile


## The Moderator moves the player's post: out of the house whose door they stepped on (a derail house, or one he guards), to its landing
## tile on the map. The house stays locked until the chase is over, and he stands `MOD_SPAWN_STEPS` path tiles away. Awaitable; the handler
## of `derail_moved` or `guard_stopped` calls it once its line has been read.
func throw_out() -> void:
	var door := _derail_door
	var door_tile := _derail_tile
	_derail_door = {}
	_derail_tile = RoomData.NO_TILE
	if door.is_empty() or not _landings.has(String(door.to)):
		locked = false
		return
	_busy = true
	if fade:
		await fade.fade_out()
	var landing: Dictionary = _landings[String(door.to)]
	start(room.id, landing.tile, landing.facing)
	_begin_chase(String(door.to), door_tile)
	if fade:
		await fade.fade_in()
	_busy = false
	locked = false
	chase_started.emit()
	chase_bark.emit()


## Locks the house `from` at its front door and puts the Moderator on his spawn tile in the town the player landed in.
func _begin_chase(from: String, door_tile: Vector2i) -> void:
	_mod_lock = door_tile
	_mod_lock_room = from
	_mod_lock_sprite = _add_prop(door_tile, Art.tile("ov_lock", room.tileset), 0.0)
	_chase_id += 1
	chase = Moderator.new()
	_actors.add_child(chase)  # in front of the player when he stands south of him and behind when north, over him on his tile
	_mod_shade_at = RoomData.NO_TILE
	var town := room.region_at(tile)
	chase.begin(room, Moderator.spawn_for(room, tile, town, Game.const_int("MOD_SPAWN_STEPS")), town)
	_mod_oval = CastShadow.attach_oval(chase, _oval_half, _view.shade_at(chase.tile))
	chase.closing_in.connect(chase_bark.emit)
	chasing = true


## One frame of the chase: he walks, and meeting the player is a catch. He walks to the tile the player is stepping onto, not the one they
## are leaving: aimed at the tile behind them he would start every step only when theirs ended, and never gain on a runner, which his
## top speed (faster than the player's after about 18 s) is meant to do.
func _tick_chase(delta: float) -> void:
	chase.advance(delta, _step_to if _stepping else tile)
	if chase.tile != _mod_shade_at:
		_mod_shade_at = chase.tile
		_mod_oval.texture = CastShadow.oval(_oval_half, _view.shade_at(chase.tile))
	if chase.tile == tile and not _stepping:
		_caught()


## He is on the player's tile, or the player walked into him: the overworld locks, the hammer comes down, and `moderator_caught` says
## it is time for the ban.
func _caught() -> void:
	if not chasing:
		return
	chasing = false
	locked = true
	chase.swing()
	var id := _chase_id
	chase_ended.emit("caught")
	await get_tree().create_timer(Game.const_float("MOD_SWING_SEC"), false).timeout
	if id == _chase_id:
		moderator_caught.emit()


## The chase is over by the player's own doing (the road); he goes and the building opens.
func _end_chase(how: String) -> void:
	if not chasing:
		return
	_clear_chase()
	chase_ended.emit(how)


## He leaves after a catch that cost nothing (the Konami invincibility): the building opens and the player walks on.
func dismiss_moderator() -> void:
	_clear_chase()
	locked = false
	chase_ended.emit("dismissed")


## No Moderator, no lock, no chase.
func _clear_chase() -> void:
	chasing = false
	_chase_id += 1
	if is_instance_valid(chase):
		chase.queue_free()
	chase = null
	if is_instance_valid(_mod_lock_sprite):
		_mod_lock_sprite.queue_free()
	_mod_lock_sprite = null
	_mod_lock = RoomData.NO_TILE
	_mod_lock_room = ""


## A on the tile ahead: a breadcrumb sign takes its door (the sign's row in doors.csv), anything else is told to the systems
## that listen to `interacted`.
func _interact() -> void:
	var target := tile + facing
	if not room.objects.has(target):
		return
	var object := room.objects[target]
	if object.kind == "crumb" and room.doors.has(target):
		_take_door(room.doors[target])
	elif object.kind == "guard":  # speaking to a fake moderator is a fight, wherever he looks
		for guard in _guards:
			if guard.object == object:
				_spot(guard)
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
		if atom == GATE_LOCKED or atom == GATE_LOCKED_ROAD or not gate_check.call(atom):
			return false
	return true


func _build_props() -> void:
	for child in _props.get_children():
		child.free()
	for sprite in _npc_sprites:
		sprite.free()
	_npc_sprites.clear()
	_guards.clear()
	_place_objects()
	_anim_sprites.clear()
	_pickup_sprites.clear()
	_lock_sprites.clear()
	var cast: Dictionary[Vector2i, Texture2D] = {}  # the objects that throw a shadow (A5): everything but a person
	for t in room.objects:
		var object := room.objects[t]
		if object.kind == "npc":
			_add_actor(t, Art.npc(object.sprite), 2.0)
		elif object.kind == "guard":
			_add_guard(t, object)
		elif object_used.call(object):
			cast[t] = Art.used(object.sprite, room.tileset)
			_add_prop(t, cast[t], 0.0)
		else:
			cast[t] = Art.tile(object.sprite, room.tileset)
			_add_prop(t, cast[t], 2.0)
	_view.set_cast(cast)
	for t in room.clerks:
		_add_actor(t, Art.npc(room.clerks[t]), 2.0, true)
	for t in room.signs:  # a town's sign: two frames of two tiles that blink, sway or turn at 2 fps (A5)
		var sign_sprite := _add_prop(t, Art.tile(room.signs[t], room.tileset), 2.0)
		sign_sprite.hframes = SIGN_FRAMES
	for t in room.doors:
		var door := room.doors[t]
		var barrier: bool = door.kind == "barrier"
		var soon: bool = String(door.gate).begins_with(RoomData.GATE_SOON)
		var art := RoomData.door_art(t, door.kind, Vector2i(room.cols, room.rows), room.glyph(t), "" if soon and _gate_open(door.gate) else door.gate)
		if art != "":
			var sprite := _add_prop(t, Art.tile(art, room.tileset), 0.0 if barrier else 2.0)
			if barrier:  # the barrier is its own padlock: it is there while the gate is shut
				_lock_sprites[t] = sprite
		if door.gate != "" and not barrier and door.gate != RoomData.GATE_LOCKED and not soon:  # a boarded door is its own padlock
			_lock_sprites[t] = _add_prop(t, Art.tile("ov_lock", room.tileset), 0.0)
	for t in room.pickups:
		if not _collected.has(room.pickups[t].id):
			_pickup_sprites[t] = _add_prop(t, Art.tile("ov_pickup_base", room.tileset), 4.0)
			_add_prop(Vector2i.ZERO, Art.item(room.pickups[t].item_id), 0.0, _pickup_sprites[t]).position.y = -2.0
	if room.hazard_sprite != "":
		for t in room.tiles_of("~"):
			_add_prop(t, Art.tile(room.hazard_sprite, room.tileset), 6.0)
	refresh_gates()


## Re-keys the room's objects by the tile each stands on now. An object that has nowhere to go stays on its home tile. One that
## `object_present` keeps out waits in `room.absent`, and so does one whose tile the player stands on (it comes with the next build).
func _place_objects() -> void:
	var placed: Dictionary[Vector2i, Dictionary] = {}
	var away: Array[Dictionary] = []
	for object: Dictionary in room.objects.values() + room.absent:
		if not object_present.call(object):
			away.append(object)
			continue
		var at: Vector2i = place_object.call(object)
		if placed.has(at) or (at != object.home and room.objects.has(at) and room.objects[at] != object):
			at = object.home
		if at == tile or placed.has(at):
			away.append(object)
			continue
		placed[at] = object
	room.objects = placed
	room.absent = away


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


## A fake moderator on his tile, looking the first way of his row in data/guards.csv.
func _add_guard(at: Vector2i, object: Dictionary) -> void:
	var row: Dictionary = _guard_rows.get(String(object.id), {})
	var facings: Array = row.get("facings", [Vector2i.DOWN])
	var sprite := _add_actor(at, Art.facing(String(object.sprite), facings[0]), 2.0)
	_guards.append({"object": object, "tile": at, "sprite": sprite, "facings": facings, "turn": 0, "t": 0.0, "sight": int(row.get("sight", 0))})


## The guards turn to their next way every FAKE_TURN_SEC, and one that sees the player calls for the fight.
func _tick_guards(delta: float) -> void:
	for guard in _guards:
		if guard.facings.size() > 1:
			guard.t += delta
			if guard.t >= _turn_sec:
				guard.t -= _turn_sec
				guard.turn = (guard.turn + 1) % guard.facings.size()
				var texture := Art.facing(String(guard.object.sprite), guard.facings[guard.turn])
				guard.sprite.texture = texture
				guard.sprite.hframes = texture.get_width() / TILE
	var seer := _spotted_by()
	if not seer.is_empty():
		_spot(seer)


## The first guard that sees the player and has not seen them already; a guard whose line the player has left forgets them.
func _spotted_by() -> Dictionary:
	var found := {}
	for guard in _guards:
		var id := String(guard.object.id)
		if not _sees(guard):
			_guard_latch.erase(id)
		elif found.is_empty() and not _guard_latch.has(id):
			found = guard
	return found


## True when the player stands straight ahead of `guard`, within its sight, and every tile between is open floor with no object on it.
func _sees(guard: Dictionary) -> bool:
	var way: Vector2i = guard.facings[guard.turn]
	for i in range(1, int(guard.sight) + 1):
		var at: Vector2i = guard.tile + way * i
		if at == tile:
			return true
		if room.glyph(at) == "#" or room.objects.has(at) or room.doors.has(at):
			return false
	return false


## The guard has the player: the overworld locks, the player turns to him, the "!" goes up over his head and the fight is asked for.
func _spot(guard: Dictionary) -> void:
	_guard_latch[String(guard.object.id)] = true
	locked = true
	var to: Vector2i = guard.tile - tile
	if absi(to.x) + absi(to.y) > 0:
		facing = Vector2i(signi(to.x), 0) if to.y == 0 else Vector2i(0, signi(to.y))
		var texture := Art.facing(String(guard.object.sprite), -facing)  # he turns to the player he caught (spoken to from his side)
		guard.sprite.texture = texture
		guard.sprite.hframes = texture.get_width() / TILE
	var marker := Sprite2D.new()
	marker.texture = BattleArt.marker()
	marker.hframes = marker.texture.get_width() / 8
	marker.centered = false
	marker.position = Vector2(4, -9 - Art.rise(guard.sprite.texture))
	marker.set_meta(&"fps", 4.0)
	guard.sprite.add_child(marker)
	_anim_sprites.append(marker)
	guard_spotted.emit(guard.object)


## A person standing on a tile: a sprite of `Actors`, which sorts it with the player and the Moderator by the row of its feet. A clerk
## behind a counter (`bust`) is shown from the waist up, so a 24 px one on the top row does not lose its head above the screen.
func _add_actor(at: Vector2i, texture: Texture2D, fps: float, bust := false) -> Sprite2D:
	var sprite := _add_prop(at, texture, fps, _actors)
	Art.stand(sprite, texture, bust)
	if not bust:  # the counter hides a clerk's feet
		CastShadow.attach_oval(sprite, _oval_half, _view.shade_at(at))
	_npc_sprites.append(sprite)
	return sprite


func _update_player() -> void:
	var pos := Vector2(tile * TILE)
	if _stepping:
		pos = pos.lerp(Vector2(_step_to * TILE), clampf(_step_t / _step_sec, 0.0, 1.0))
	_player.position = pos.round()
	_follow(Vector2i(_player.position))
	if tile != _player_shade_at:  # the oval is the shade of the floor the player stands on
		_player_shade_at = tile
		_player_oval.texture = CastShadow.oval(_oval_half, _view.shade_at(tile))
	var side := "d" if facing.y > 0 else ("u" if facing.y < 0 else "r")
	if riding():
		Art.stand(_player, Art.player_ride(("roll_" if _stepping else "idle_") + side))
		_player.frame = int(_time * ROLL_FPS) % _player.hframes if _stepping else 0
	else:
		Art.stand(_player, Art.player(("walk_" if _stepping else "idle_") + side))
		_player.frame = int(_time * WALK_FPS) % _player.hframes if _stepping else 0
	_player.flip_h = facing.x < 0
	var target := tile + facing
	_prompt.visible = not _stepping and not locked and not _busy and room.objects.has(target)
	_prompt.position = Vector2(target * TILE) + Vector2(0, -12 - _rise_at(target))
	_prompt.frame = int(_time * 4.0) % _prompt.hframes


## How far above its tile the sprite of the object on `at` reaches: the head of a 24 px NPC. A board or a 16 px person does not.
func _rise_at(at: Vector2i) -> int:
	var object: Dictionary = room.objects.get(at, {})
	return Art.rise(Art.npc(object.sprite)) if object.get("kind", "") in ["npc", "guard"] else 0


## Puts the camera on the player (`RoomData.camera_for`). It moves in whole pixels, so the room scrolls as smoothly as a step.
func _follow(at: Vector2i) -> void:
	camera = RoomData.camera_for(room.pixel_size(), at)
	_world.position = _world_home - Vector2(camera)
	_view.set_view(Vector2i(floori(camera.x / float(TILE)), floori(camera.y / float(TILE))))
