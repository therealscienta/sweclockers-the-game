# res://scripts/audio_director.gd
class_name AudioDirector
extends Node
## S10: which music belongs to where the player is and which sound to what happens (docs/GDD-tech.md section 19). It
## listens to the overworld, the EncounterManager, `Profile`, `Dialogue` and the nodes `Main` adds beside it (`Trade`,
## `Cheat`, the HUD), and asks the `Audio` autoload to play. Every choice is a row of data/audio_routes.csv
## (`kind,key,target`): `area` (the music of an area letter of rooms.csv), `mode` (the music of a mode), `start` (the sound
## at the flash of an encounter), `fx` (the sound of a battle event), `event` (the sound of everything else), `page` (the
## music of a boss battle's page, key `boss_id:page`; a page with no row keeps the tune before it). A target is
## one id or several, separated by spaces. The music of a boss stage is the `music` column of data/stages.csv.
##
## The area's tune is always asked for after a jingle (`Audio.play_music(..., true)`): a victory jingle plays to the end of its music
## even when the player skips the result screen at once, and the tune comes in when it hands over (`handoff` in data/audio_music.csv).
##
## A mode scene may have these signals, all optional, and is wired to them when the EncounterManager enters it:
##   event_played(event)  the battle: `event.fx` picks a row of kind `fx`
##   sfx(sound)           the boss stage: the name of a sound file
##   jingle(id)           a track of data/audio_music.csv that plays once (the battle's result screen, the stage's clear card)

const ROUTES_PATH := "res://data/audio_routes.csv"
const STAGES_PATH := "res://data/stages.csv"

## The route rows: kind -> key -> target (a String).
var routes: Dictionary[String, Dictionary] = {}
## Battle events whose `fx` has no row; the checks read it, and a first one is a warning.
var unmapped: Array[String] = []

var _ow: Overworld
var _boss := ""  ## the enemy of the battle that runs, for its page tunes
var _boss_page := 0  ## the boss page the music is on, 0 when no boss battle runs
var _stage_music: Dictionary[String, String] = {}


func _ready() -> void:
	_load_routes()
	for row in CsvTable.rows(STAGES_PATH):
		_stage_music[String(row.id)] = String(row.music)


## Starts listening. `Trade`, `Cheat` and the HUD are found beside this node (and under `Ui`); one that is missing is left out.
func begin(world: Overworld) -> void:
	_ow = world
	world.room_changed.connect(_on_room_changed)
	world.door_blocked.connect(func(_gate: String) -> void: event(&"door_blocked"))
	world.pickup_collected.connect(func(_id: String, _item: String) -> void: event(&"pickup"))
	world.pickup_blocked.connect(func(_id: String, _item: String) -> void: event(&"pickup_blocked"))
	world.hazard_stepped.connect(func(_pct: float, _kind: String) -> void: event(&"hazard"))
	world.chase_started.connect(_on_chase_started)
	world.chase_ended.connect(_on_chase_ended)
	EncounterManager.started.connect(_on_encounter_started)
	EncounterManager.mode_entered.connect(_on_mode_entered)
	EncounterManager.resolved.connect(_on_resolved)
	Profile.likes_changed.connect(_on_likes_changed)
	Profile.points_changed.connect(_on_points_changed)
	Dialogue.blip.connect(_on_blip)
	Dialogue.sfx.connect(_on_sfx)  # Dialogue outlives Main: a method, so a reload of Main does not connect twice
	var trade := get_node_or_null(^"../Trade") as Trade
	if trade != null:
		trade.screen.sfx.connect(Audio.sfx)
		trade.bought.connect(_on_bought)
		trade.sold.connect(func(_result: Dictionary) -> void: event(&"sell"))
		trade.npc_bought.connect(func(_npc: String, _item: String, _price: int) -> void: event(&"buy"))
		trade.npc_gave.connect(func(_npc: String, _item: String) -> void: event(&"pickup"))
		trade.gate_opened.connect(func() -> void: event(&"gate_open"))
		trade.ride_toggled.connect(func(on: bool) -> void: if on: event(&"ride_on"))  # off is the menu_select of the A press itself
	var cheat := get_node_or_null(^"../Cheat") as Cheat
	if cheat != null:
		cheat.activated.connect(_on_cheat)
	var hud := get_node_or_null(^"../Ui/Hud") as Hud
	if hud != null:
		hud.banner_shown.connect(func(_rank: int) -> void: event(&"rank_up"))


## Plays the sounds of the route `kind`/`key`. False when the route has no sound (a missing row is a warning).
func play_route(kind: String, key: String, pitch := 1.0) -> bool:
	if not routes.get(kind, {}).has(key):
		push_warning("AudioDirector: no %s route '%s' in %s" % [kind, key, ROUTES_PATH])
		return false
	var played := false
	for id in String(routes[kind][key]).split(" ", false):
		played = Audio.sfx(StringName(id), pitch) or played
	return played


func event(key: StringName, pitch := 1.0) -> bool:
	return play_route("event", String(key), pitch)


## The music of an area letter of rooms.csv; &"" for a letter with no row.
func area_track(area: String) -> StringName:
	return StringName(routes["area"].get(area, ""))


## The area's tune, once a jingle that sounds has played out.
func _play_area() -> void:
	Audio.play_music(area_track(_ow.room.area), -1.0, true)


## The music of an encounter: the `music` of its stage, else the row of its mode. &"" for a mode with none.
func encounter_track(plan: Dictionary) -> StringName:
	var stage := String(plan.get("stage_id", ""))
	if not stage.is_empty() and _stage_music.has(stage):
		return StringName(_stage_music[stage])
	return StringName(routes["mode"].get(String(plan.get("mode", "")), ""))


## The music of a boss battle's page; &"" for a page with no row.
func page_track(enemy_id: String, page: int) -> StringName:
	return StringName(routes["page"].get("%s:%d" % [enemy_id, page], ""))


## The music of the room the player stands in, when a game runs and no encounter does.
func refresh() -> void:
	if _ow == null or _ow.room == null or not Profile.in_game or EncounterManager.running:
		return
	_play_area()


func _on_room_changed(_room_id: String) -> void:
	if _ow.is_fading():  # a door: the fade is running, and a warp or a load is not one
		event(&"door")
	refresh()


## S16: the Moderator appears. His sting plays, and the chase tune (the row `mode,chase`) takes over from the map's with the fade of its
## own row, a fast one, because he moves 0.6 s later.
func _on_chase_started() -> void:
	event(&"mod_chase_start")
	var track := StringName(routes["mode"].get("chase", ""))
	if track != &"":
		Audio.play_music(track)


## A catch is the hammer and then silence: the ban notice has no music, and the area's tune comes back when the player wakes (the
## `resolved` path). An escape plays its chime and gives the map's tune back, and so does every other end (the player put in another
## room, the Moderator sent away by the invincibility).
func _on_chase_ended(how: String) -> void:
	match how:
		"caught":
			event(&"mod_ban")
			Audio.stop_music(Game.const_float("AUDIO_ENCOUNTER_FADE_SEC"))
		"building", "road":
			event(&"mod_chase_end")
			refresh()
		_:
			refresh()


func _on_encounter_started(plan: Dictionary) -> void:
	var start_key := String(plan.get("kind", "wild"))
	var by_mode := "%s:%s" % [start_key, plan.get("mode", "")]  # a mini-game may have its own start sound (`mini:mini_pw`)
	play_route("start", by_mode if routes["start"].has(by_mode) else start_key)
	var track := encounter_track(plan)
	_boss = String(plan.get("enemy_id", "")) if String(plan.get("mode", "")) == "battle" else ""  # the pages are a battle's; a stage has one tune
	_boss_page = 0
	if page_track(_boss, 1) != &"":
		track = page_track(_boss, 1)
	if track != &"":
		Audio.play_music(track, Game.const_float("AUDIO_ENCOUNTER_FADE_SEC"))


## The screen is covered and the mode is gone. The Session still moves the player after a defeat, so the area is read
## once it has: later in the frame.
func _on_resolved(_plan: Dictionary, _result: Dictionary, _rewards: Dictionary) -> void:
	_back_to_area.call_deferred()


func _back_to_area() -> void:
	if _ow != null and _ow.room != null and Profile.in_game:
		_play_area()


func _on_mode_entered(mode: Node) -> void:
	if mode.has_signal(&"event_played"):
		mode.connect(&"event_played", _on_battle_event)
	if mode.has_signal(&"sfx"):
		mode.connect(&"sfx", _on_sfx)
	if mode.has_signal(&"jingle"):
		mode.connect(&"jingle", _on_mode_jingle)


func _on_sfx(sound: StringName) -> void:
	Audio.sfx(sound)


func _on_mode_jingle(id: StringName) -> void:
	Audio.play_music(id)


func _on_battle_event(battle_event: Dictionary) -> void:
	_on_boss_page(battle_event)
	var key := String(battle_event.get("fx", "none"))
	if key == "player_hit" and bool(battle_event.get("crit", false)):
		key = "player_crit"
	if not routes["fx"].has(key):
		if not unmapped.has(key):
			unmapped.append(key)
		push_warning("AudioDirector: no fx route '%s' for a battle event" % key)
		return
	play_route("fx", key)


## A boss's page changed in this event: the tune of the new page, when the table has one.
func _on_boss_page(battle_event: Dictionary) -> void:
	var boss: Dictionary = battle_event.get("view", {}).get("boss", {})
	if boss.is_empty() or int(boss.page) == _boss_page:
		return
	_boss_page = int(boss.page)
	var track := page_track(_boss, _boss_page)
	if track != &"" and _boss_page > 1:
		Audio.play_music(track, Game.const_float("AUDIO_ENCOUNTER_FADE_SEC"))


func _on_likes_changed(_likes: int, delta: int) -> void:
	if delta > 0 and Profile.in_game:
		event(&"likes")


func _on_points_changed(_points: int, delta: int) -> void:
	if delta > 0 and Profile.in_game:
		event(&"points")


func _on_blip() -> void:
	Audio.sfx(&"dialogue_blip", Audio.pitch_for(Dialogue.current_speaker()))


func _on_bought(_listing_id: String, result: Dictionary) -> void:
	event(&"buy_scam" if result.outcome == "scam" or result.outcome == "bot" else &"buy")


func _on_cheat(_first: bool, invincible: bool) -> void:
	if invincible:
		event(&"cheat_on")
	else:
		event(&"cheat_off", Game.const_float("AUDIO_CHEAT_OFF_PITCH"))


func _load_routes() -> void:
	routes = {"area": {}, "mode": {}, "start": {}, "fx": {}, "event": {}, "page": {}}
	for row in CsvTable.rows(ROUTES_PATH):
		if not routes.has(row.kind):
			push_error("AudioDirector: unknown route kind '%s' in %s" % [row.kind, ROUTES_PATH])
			continue
		routes[row.kind][row.key] = row.target
