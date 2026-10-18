# res://scripts/main.gd
extends Node
## Game root (docs/GDD-tech.md section 6): ModeHost holds the current mode, Ui the HUD and dialogue, Fade the ink fade.

const OVERWORLD: PackedScene = preload("res://scenes/modes/overworld.tscn")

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
	overworld.start()
	print("[S2] ready")


## Stub until S4's EncounterManager exists: an ink flash, then back to walking.
func _on_encounter_requested(encounter: Dictionary, overworld: Overworld) -> void:
	print("[S2] encounter ", encounter)
	await _fade.fade_out(Game.const_float("ENC_TRANSITION_SEC") / 2.0)
	await _fade.fade_in(Game.const_float("ENC_TRANSITION_SEC") / 2.0)
	overworld.encounter_finished()
