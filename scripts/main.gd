# res://scripts/main.gd
extends Node
## Game root (docs/GDD-tech.md section 6): ModeHost holds the current mode, Ui the HUD and dialogue, Fade the ink fade.

const OVERWORLD: PackedScene = preload("res://scenes/modes/overworld.tscn")

# JavaScript callbacks must stay referenced, or the browser loses them.
var _hooks: Array = []

@onready var _mode_host: Node = $ModeHost
@onready var _fade: Fade = $Fade


func _ready() -> void:
	var overworld: Overworld = OVERWORLD.instantiate()
	overworld.fade = _fade
	overworld.room_changed.connect(func(id: String) -> void: print("[S2] room ", id, " ", overworld.tile))
	overworld.interacted.connect(func(id: String, kind: String) -> void: print("[S2] interact ", id, " ", kind))
	overworld.pickup_collected.connect(func(id: String, item: String) -> void: print("[S2] pickup ", id, " ", item))
	overworld.hazard_stepped.connect(func(pct: float) -> void: print("[S2] hazard ", pct))
	overworld.door_blocked.connect(func(gate: String) -> void: print("[S2] door blocked ", gate))
	overworld.encounter_requested.connect(_on_encounter_requested.bind(overworld))
	# `?log_steps` in the page URL logs every step: the browser smoke test (tools/smoke_web.cjs) steers by it.
	if OS.has_feature("web") and JavaScriptBridge.eval("location.search.includes('log_steps')"):
		overworld.stepped.connect(func(at: Vector2i) -> void: print("[S2] step ", at))
	_mode_host.add_child(overworld)
	var session := Session.new()
	add_child(session)
	session.begin(overworld, $Ui/Hud, _wants_new_game())  # the autosave, unless there is none or a new game is asked for
	# `?test_hooks` in the page URL logs the profile and lets tools/smoke_s6_web.cjs add Likes and Points from the page.
	if OS.has_feature("web") and JavaScriptBridge.eval("location.search.includes('test_hooks')"):
		_install_test_hooks(overworld)
	print("[S2] ready")


## Stub until S4's EncounterManager exists: an ink flash, then back to walking.
func _on_encounter_requested(encounter: Dictionary, overworld: Overworld) -> void:
	print("[S2] encounter ", encounter)
	await _fade.fade_out(Game.const_float("ENC_TRANSITION_SEC") / 2.0)
	await _fade.fade_in(Game.const_float("ENC_TRANSITION_SEC") / 2.0)
	overworld.encounter_finished()


## Until the title screen (S11) has New game: `?new_game` in the page URL or `-- --new-game` on the command line.
## A headless run (the tools/check_*.gd scripts) always starts fresh.
func _wants_new_game() -> bool:
	if DisplayServer.get_name() == "headless":
		return true
	if OS.has_feature("web"):
		return bool(JavaScriptBridge.eval("location.search.includes('new_game')"))
	return OS.get_cmdline_user_args().has("--new-game")


func _install_test_hooks(overworld: Overworld) -> void:
	var log_state := func() -> void:
		print("[S6] state likes=%d points=%d hp=%d rank=%d room=%s tile=%s" % [Profile.likes, Profile.points, Profile.hp, Profile.rank, overworld.room.id, overworld.tile])
	Save.saved.connect(log_state)
	var api: JavaScriptObject = JavaScriptBridge.create_object("Object")
	var add_likes := JavaScriptBridge.create_callback(func(args: Array) -> void: Profile.add_likes(int(args[0])))
	var add_points := JavaScriptBridge.create_callback(func(args: Array) -> void: Profile.add_points(int(args[0])))
	_hooks.append_array([add_likes, add_points])
	api.addLikes = add_likes
	api.addPoints = add_points
	JavaScriptBridge.get_interface("window").sweclockersTest = api
	log_state.call()
