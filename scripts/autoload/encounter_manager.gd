# res://scripts/autoload/encounter_manager.gd
extends Node
## S4: runs every encounter (docs/GDD-tech.md section 7). The overworld asks with `encounter_requested`; the roll is
## the overworld's. This node picks the enemy, level and mode from data/encounters.csv, plays the transition, swaps
## the overworld for the mode scene `res://scenes/modes/<mode>.tscn`, takes the result back, works out the rewards,
## hands the overworld back and calls its `encounter_finished()`. Changing a `mode` in the table swaps the mode with
## no code change.
##
## A mode scene root implements `begin(ctx: Dictionary)` and emits `finished(result: Dictionary)`.
##   ctx     {hp, max_hp, likes, points, rank, inventory, equipment, flags} from `player_state`, plus the encounter
##           {kind, zone_id | stage_id, room, area, mode, enemy_id, level} and `repeat_mult` (this win's repeat decay,
##           for the drop chance).
##   result  {outcome, hp, likes_delta, points_delta, items_gained, items_lost, tier}; every key is optional.
##           outcome: win, lose, flee, timeout (battle) or clear, fail (stage). tier: toppklass, utmarkt, bra, missar.
##
## Rewards (docs/GDD-systems.md section 3 step 5): a `win` pays the enemy's E_*_LIKES and E_*_POINTS times the result
## tier, the repeat decay and the area multiplier, rounded half up, plus whatever `likes_delta` and `points_delta` the
## mode reports (steals and returns). Every other outcome pays the mode's deltas as they are, and a `lose` also costs
## DEFEAT_LIKES_PCT of the Likes held, at most DEFEAT_LIKES_CAP. The Moderator's ban (S16, kind `mod`, mode `ban`) is a `lose` that costs
## MOD_BAN_LIKES_PCT, at most MOD_BAN_LIKES_CAP, or nothing when the plan says `free` (a catch in the chase from a guarded house's door),
## and the ctx the mode gets carries that number as `ban_likes`.
##
## A mini-game (kind `mini`, a `MINI_*` row such as MINI_DOOM, started with `{kind: "mini", mini_id: "MINI_DOOM"}`: docs/GDD-tech.md
## section 36) answers `clear`, `fail` or `flee` and never `lose`, so it costs nothing; a clear pays the mode's deltas, and the
## Session notes the clear (its flag and record) from the result's `page`.

## An encounter was accepted; `plan` is the encounter with the mode, enemy_id and level filled in.
signal started(plan: Dictionary)
## The mode scene is in `ModeHost` and its `begin(ctx)` has not run yet: whoever listens to a mode's own signals (the
## audio manager, S10) connects here.
signal mode_entered(mode: Node)
## The mode is gone and the screen is still covered. Whoever owns Likes, Points, HP, flags and the save applies
## `rewards` here (once), autosaves, and on `rewards.respawn` moves the player to the last Kaffemaskin. Handlers must
## not await: the fade back starts right after this signal.
signal resolved(plan: Dictionary, result: Dictionary, rewards: Dictionary)
signal _mode_done
signal _line_over

const TABLE_PATH := "res://data/encounters.csv"
const MODE_DIR := "res://scenes/modes/"
## Above the Fade (layer 100), so the line shows on the covered screen.
const BANNER_LAYER := 101
## Shares of ENC_TRANSITION_SEC: ink fade out, the line on the ink, ink fade in on the mode (the shares add up to 1).
const SHARE_FLASH := 0.25
const SHARE_LINE := 0.5
## A btn_a press this soon after the line came up is not a reply to it: it was meant for the overworld or still on its way.
const LINE_GUARD_SEC := 0.4
## Rank index of Hedersmedlem, the first rank with the encounter perk (docs/GDD-systems.md section 2).
const RANK_HEDERSMEDLEM := 4
const OUTCOMES: Array[String] = ["win", "lose", "flee", "timeout", "clear", "fail"]
const TIER_MULT_KEYS: Dictionary[String, String] = {
	"toppklass": "RESULT_MULT_TOPPKLASS", "utmarkt": "RESULT_MULT_UTMARKT", "bra": "RESULT_MULT_BRA", "missar": "RESULT_MULT_MISSAR",
}
## Area letter (rooms.csv) -> constant. Fyndtrådar (F) has no encounters and no multiplier.
const AREA_MULT_KEYS: Dictionary[String, String] = {
	"S": "AREA_MULT_STARTSIDAN", "M": "AREA_MULT_MARKNAD", "D": "AREA_MULT_STATIONARA",
	"G": "AREA_MULT_GRAFIKKORT", "K": "AREA_MULT_KYLNING", "O": "AREA_MULT_OVRIGA",
}

## Returns the player's state as {hp, max_hp, likes, points, rank, inventory, equipment, flags}; any key may be left
## out. S6 supplies it. Until then a new save's numbers are used.
var player_state: Callable
var table_path := TABLE_PATH
var rng := RandomNumberGenerator.new()
## Steps left of a Repel (REPEL_STEPS). Counts down on every step the overworld takes.
var repel_steps := 0
var running := false
## The mode scene that runs now, null between the fade out and the mode's first frame and when no encounter runs. Systems
## that act on a running mode (the Konami cheat, S12) ask it for their optional hooks.
var mode_node: Node

var _overworld: Overworld
var _mode_host: Node
var _fade: Fade
var _rows: Dictionary[String, Array] = {}
var _repeat: Dictionary[String, int] = {}  ## wins per "area:enemy_id"
var _banner: Label
var _have_result := false
var _result: Dictionary = {}
var _holding_line := false
var _line_ticket := 0
var _line_age := 0.0


func _ready() -> void:
	rng.randomize()
	reload_table()
	var layer := CanvasLayer.new()
	layer.layer = BANNER_LAYER
	add_child(layer)
	_banner = Label.new()
	_banner.set_anchors_preset(Control.PRESET_FULL_RECT)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.add_theme_color_override(&"font_color", Palette.PAPER)
	_banner.visible = false
	layer.add_child(_banner)


## Takes over an overworld that lives in `mode_host`: every `encounter_requested` it emits runs through `start`.
func attach(overworld: Overworld, mode_host: Node, fade: Fade) -> void:
	if is_instance_valid(_overworld):
		_overworld.encounter_requested.disconnect(start)
		_overworld.stepped.disconnect(_on_stepped)
		_overworld.room_changed.disconnect(_on_room_changed)
	_overworld = overworld
	_mode_host = mode_host
	_fade = fade
	overworld.encounter_requested.connect(start)
	overworld.stepped.connect(_on_stepped)
	overworld.room_changed.connect(_on_room_changed)
	refresh_chance()


## Loads data/encounters.csv (`id,kind,enemy_id,weight,level,mode`): the rows of one zone id (a zone of map_regions.csv or rooms.csv, `YARD_D_W`, ...) or
## stage id (`B1` ...) are the weighted choices for that zone.
func reload_table() -> void:
	_rows.clear()
	for row in CsvTable.rows(table_path):
		var entry := {
			"kind": row.kind, "enemy_id": row.enemy_id, "weight": maxi(int(row.weight), 1),
			"level": int(row.level), "mode": row.mode,
		}
		var list: Array = _rows.get(row.id, [])
		list.append(entry)
		_rows[row.id] = list


## The table rows of a zone or stage id (empty when it has none).
func rows_for(id: String) -> Array:
	return _rows.get(id, [])


func zone_ids() -> Array:
	return _rows.keys()


## The encounter with `mode`, `enemy_id` and `level` filled in from the table. Keys the encounter already holds win
## (a debug start can name its own mode). An empty dictionary, and an error, when nothing says which mode to run.
func resolve(encounter: Dictionary) -> Dictionary:
	var id := String(encounter.get("zone_id", encounter.get("stage_id", encounter.get("mini_id", ""))))
	var plan := encounter.duplicate()
	plan.erase("confirm")
	var rows := rows_for(id)
	if not rows.is_empty():
		var row := _pick(rows)
		if row.kind != String(encounter.get("kind", "")):
			push_error("EncounterManager: %s is a %s row but the request is %s" % [id, row.kind, encounter.get("kind", "")])
			return {}
		for key in ["mode", "enemy_id", "level"]:
			if not plan.has(key):
				plan[key] = row[key]
	if not plan.has("mode"):
		push_error("EncounterManager: no encounter row for '%s'" % id)
		return {}
	if is_instance_valid(_overworld) and _overworld.room != null:
		plan["room"] = plan.get("room", _overworld.room.id)
		plan["area"] = plan.get("area", _overworld.room.area)
	return plan


## Runs one encounter. The overworld's request lands here; a debug shortcut (S12) can call it with its own dictionary.
## A request with `confirm` (a boss link) asks the player first, and the overworld steps back off the link on Nej.
func start(encounter: Dictionary) -> void:
	if running:
		push_warning("EncounterManager: an encounter is already running, the request is ignored.")
		return
	running = true
	if encounter.get("confirm", false) and not await _confirm_boss(encounter):
		running = false
		_overworld.back_off()
		return
	var plan := resolve(encounter)
	if plan.is_empty():
		await _hand_back(encounter)
		return
	print("[S4] start ", plan)
	started.emit(plan)
	var ctx := make_ctx(plan)
	var seconds := Game.const_float("ENC_TRANSITION_SEC")
	await _fade_out(seconds * SHARE_FLASH)
	_banner.text = _line(plan)
	_banner.visible = true
	print("[S4] line ", _banner.text)
	await _hold_line(_banner.text, seconds * SHARE_LINE)
	var mode := _spawn(String(plan.mode))
	if mode == null:
		_banner.visible = false
		await _hand_back(encounter)
		return
	_set_overworld_active(false)
	_mode_host.add_child(mode)
	mode_node = mode
	mode_entered.emit(mode)
	_have_result = false
	_result = {}
	mode.connect(&"finished", _on_mode_finished)
	mode.call(&"begin", ctx)
	_banner.visible = false
	print("[S4] mode ", plan.mode)
	await _fade_in(seconds * SHARE_FLASH)
	if not _have_result:
		await _mode_done
	var result := normalize(_result, ctx)
	print("[S4] result ", result)
	while Dialogue.active:  # a box the mode left open
		await get_tree().process_frame
	var rewards := rewards_for(plan, ctx, result)
	await _fade_out(Fade.FADE_SEC)
	mode_node = null
	mode.queue_free()
	_set_overworld_active(true)
	if result.outcome == "win" and not String(plan.get("enemy_id", "")).is_empty():
		var key := repeat_key(plan)
		_repeat[key] = _repeat.get(key, 0) + 1
	print("[S4] rewards ", rewards)
	resolved.emit(plan, result, rewards)
	await _hand_back(plan)


## The state a mode receives: the player's numbers, the encounter and `repeat_mult`.
func make_ctx(plan: Dictionary) -> Dictionary:
	var ctx := _state()
	ctx.merge(plan, true)
	ctx["repeat_mult"] = repeat_mult(plan)
	if plan.get("kind") == "mod":
		ctx["ban_likes"] = ban_likes(plan, int(ctx.likes))
	return ctx


## `result` with every key present and typed, and an unknown outcome turned into the neutral "fail".
func normalize(raw: Dictionary, ctx: Dictionary) -> Dictionary:
	var out := {"outcome": "fail", "hp": int(ctx.hp), "likes_delta": 0, "points_delta": 0, "items_gained": [], "items_lost": [], "tier": ""}
	out.merge(raw, true)
	out.outcome = String(out.outcome)
	if not OUTCOMES.has(out.outcome):
		push_warning("EncounterManager: unknown outcome '%s', treated as fail." % out.outcome)
		out.outcome = "fail"
	out.hp = clampi(int(out.hp), 0, int(ctx.max_hp))
	out.likes_delta = int(out.likes_delta)
	out.points_delta = int(out.points_delta)
	out.tier = String(out.tier)
	return out


## What to apply for a finished encounter: {outcome, tier, likes, points, hp, items_gained, items_lost, respawn} plus
## the factors {tier_mult, repeat_mult, area_mult}. Does not change any counter.
func rewards_for(plan: Dictionary, ctx: Dictionary, result: Dictionary) -> Dictionary:
	var tier_mult := 0.0
	var area_mult := 1.0
	var repeat := repeat_mult(plan)
	var likes := int(result.likes_delta)
	var points := int(result.points_delta)
	var enemy := String(plan.get("enemy_id", ""))
	if result.outcome == "win" and not enemy.is_empty():
		tier_mult = Game.const_float(TIER_MULT_KEYS.get(result.tier, "RESULT_MULT_BRA"))
		area_mult = Game.const_float(AREA_MULT_KEYS[plan.area]) if AREA_MULT_KEYS.has(plan.get("area", "")) else 1.0
		var upper := enemy.to_upper()
		var likes_mult := tier_mult * area_mult * maxf(repeat, Game.const_float("REPEAT_FLOOR_LIKES"))
		var points_mult := 0.0 if repeat < Game.const_float("REPEAT_POINTS_CUTOFF") else tier_mult * area_mult * repeat
		likes += round_half_up(Game.const_float("E_%s_LIKES" % upper) * likes_mult)
		points += round_half_up(Game.const_float("E_%s_POINTS" % upper) * points_mult)
	if result.outcome == "lose":
		likes -= ban_likes(plan, int(ctx.likes)) if plan.get("kind") == "mod" else defeat_cost(int(ctx.likes))
	return {
		"outcome": result.outcome, "tier": result.tier, "likes": maxi(likes, -int(ctx.likes)), "points": points,
		"hp": result.hp, "items_gained": result.items_gained, "items_lost": result.items_lost,
		"respawn": result.outcome == "lose",
		"tier_mult": tier_mult, "repeat_mult": repeat, "area_mult": area_mult,
	}


## What a battle defeat costs of `likes_held` Likes: DEFEAT_LIKES_PCT of them, at most DEFEAT_LIKES_CAP.
func defeat_cost(likes_held: int) -> int:
	return mini(floori(float(likes_held) * Game.const_float("DEFEAT_LIKES_PCT")), Game.const_int("DEFEAT_LIKES_CAP"))


## What the Moderator's ban costs of `likes_held` Likes: MOD_BAN_LIKES_PCT of them, at most MOD_BAN_LIKES_CAP. Never the rank.
func ban_cost(likes_held: int) -> int:
	return mini(floori(float(likes_held) * Game.const_float("MOD_BAN_LIKES_PCT")), Game.const_int("MOD_BAN_LIKES_CAP"))


## What the ban of `plan` takes of `likes_held` Likes: `ban_cost`, or none for a `free` one.
func ban_likes(plan: Dictionary, likes_held: int) -> int:
	return 0 if bool(plan.get("free", false)) else ban_cost(likes_held)


func repeat_key(plan: Dictionary) -> String:
	return "%s:%s" % [plan.get("area", ""), plan.get("enemy_id", "")]


## REPEAT_DECAY to the power of the wins so far over this enemy in this area (1.0 for the first).
func repeat_mult(plan: Dictionary) -> float:
	return pow(Game.const_float("REPEAT_DECAY"), _repeat.get(repeat_key(plan), 0))


static func round_half_up(value: float) -> int:
	return floori(value + 0.5)


## Wins per "area:enemy_id" and the Repel steps left; S6 stores this in the save (`repeat`).
func snapshot() -> Dictionary:
	return {"repeat": _repeat.duplicate(), "repel_steps": repel_steps}


func restore(data: Dictionary) -> void:
	_repeat.clear()
	var saved: Dictionary = data.get("repeat", {})
	for key: String in saved:
		_repeat[key] = int(saved[key])
	repel_steps = int(data.get("repel_steps", 0))
	refresh_chance()


## The Repel item: REPEL_MULT on the encounter chance for REPEL_STEPS steps.
func use_repel() -> void:
	repel_steps = Game.const_int("REPEL_STEPS")
	refresh_chance()


## The roll multiplier the overworld gets: the Hedersmedlem perk and a running Repel. Call it after a rank-up.
func chance_mult() -> float:
	var mult := 1.0
	if int(_state().rank) >= RANK_HEDERSMEDLEM:
		mult *= 1.0 - Game.const_float("PERK_HEDERSMEDLEM_ENC_REDUCTION")
	if repel_steps > 0:
		mult *= Game.const_float("REPEL_MULT")
	return mult


func refresh_chance() -> void:
	if is_instance_valid(_overworld):
		_overworld.chance_mult = chance_mult()


func _on_stepped(_at: Vector2i) -> void:
	if repel_steps > 0:
		repel_steps -= 1
		if repel_steps == 0:
			refresh_chance()


func _on_room_changed(_id: String) -> void:
	refresh_chance()


## Keeps the line on the ink for `minimum` seconds or as long as it takes to read it (`Game.read_sec`), whichever is longer.
## btn_a ends it early once LINE_GUARD_SEC have passed.
func _hold_line(text: String, minimum: float) -> void:
	_line_ticket += 1
	var ticket := _line_ticket
	get_tree().create_timer(maxf(minimum, Game.read_sec(text)), false).timeout.connect(func() -> void:
		if ticket == _line_ticket:
			_line_over.emit())
	_line_age = 0.0
	_holding_line = true
	await _line_over
	_holding_line = false


func _process(delta: float) -> void:
	if _holding_line:
		_line_age += delta


func _unhandled_input(event: InputEvent) -> void:
	if _holding_line and event.is_action_pressed(&"btn_a") and _line_age >= LINE_GUARD_SEC:
		get_viewport().set_input_as_handled()
		_line_over.emit()


func _on_mode_finished(result: Dictionary) -> void:
	_result = result
	_have_result = true
	_mode_done.emit()


func _state() -> Dictionary:
	var max_hp := Game.const_int("HP_BASE")
	var state := {
		"hp": max_hp, "max_hp": max_hp, "likes": Game.const_int("START_LIKES"), "points": 0, "rank": 0,
		"inventory": [], "equipment": {}, "flags": Dialogue.flags,
	}
	if player_state.is_valid():
		state.merge(player_state.call(), true)
	return state


func _pick(rows: Array) -> Dictionary:
	var total := 0
	for row: Dictionary in rows:
		total += row.weight
	var roll := rng.randi_range(1, total)
	for row: Dictionary in rows:
		roll -= row.weight
		if roll <= 0:
			return row
	return rows.back()


## The transition line: a wild encounter names the enemy, a boss link names the stage and the thread it opens, the Moderator's catch
## is his own line and a mini-game boots.
func _line(plan: Dictionary) -> String:
	if plan.get("kind") == "mod":
		return Loc.text("mod_catch")
	if plan.get("kind") == "mini":  # the mini-game's boot line: mini_doom_boot
		return Loc.text("%s_boot" % plan.get("mode", ""))
	if plan.get("kind") == "boss":
		var n := String(plan.get("stage_id", "")).trim_prefix("B")
		return "%s\n%s" % [Loc.text("boss_intro_battle" if plan.get("mode") == "battle" else "boss_intro_stage", {"n": n}), Loc.text("thread_b%s_title" % n)]
	var keys := Loc.series("battle_encounter")
	return Loc.text(keys[rng.randi_range(0, keys.size() - 1)], {"enemy": Loc.text(enemy_name_key(String(plan.get("enemy_id", ""))))})


## `troll_bait` -> `enemy_bait_name`, `fan_intal` -> `enemy_intal_name` (locale/sections/enemy_barks.csv).
static func enemy_name_key(enemy_id: String) -> String:
	if enemy_id.begins_with("boss_"):  # `boss_beige` -> `boss_name_beige` (locale/sections/boss_stage.csv)
		return "boss_name_%s" % enemy_id.get_slice("_", 1)
	return "enemy_%s_name" % enemy_id.get_slice("_", 1)


func _spawn(mode: String) -> Node:
	var path := "%s%s.tscn" % [MODE_DIR, mode]
	if mode.is_empty() or not mode.is_valid_filename() or not ResourceLoader.exists(path):
		push_error("EncounterManager: no mode scene %s" % path)
		return null
	var node := (load(path) as PackedScene).instantiate()
	if not node.has_method(&"begin") or not node.has_signal(&"finished"):
		push_error("EncounterManager: %s needs begin(ctx) and a finished(result) signal." % path)
		node.free()
		return null
	return node


## Asks at a boss link: the thread's title on the tab, its preview and "Öppna tråden?" with Ja and Nej (B is Nej). True on Ja.
## The overworld is unlocked by the box closing, so a Ja locks it again for the fade.
func _confirm_boss(encounter: Dictionary) -> bool:
	var n := String(encounter.get("stage_id", "")).trim_prefix("B")
	var opts := {"speaker": "thread_b%s_title" % n, "cancel": 1}
	if is_instance_valid(_overworld):
		opts["tile_row"] = _overworld.view_row(_overworld.tile.y)
	var text := "%s\n%s" % [Loc.text("boss_b%s_preview" % n), Loc.text("boss_enter_prompt")]
	var answer := await Dialogue.ask(text, ["ui_yes", "ui_no"], opts)
	while Dialogue.active:
		await get_tree().process_frame
	if answer == 0 and is_instance_valid(_overworld):
		_overworld.locked = true
	return answer == 0


## Hides and stops the overworld while a mode runs. It stays in the tree, so the player comes back to the same tile.
func _set_overworld_active(active: bool) -> void:
	_overworld.visible = active
	_overworld.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	# The overworld's fixed camera would stay the current one and a side-scroll stage's camera would not take over.
	for camera: Camera2D in _overworld.find_children("*", "Camera2D", true, false):
		camera.enabled = active


## Fade back to the overworld and give control back: gates redrawn after a stage, then `encounter_finished()`.
func _hand_back(plan: Dictionary) -> void:
	_banner.visible = false
	if not _overworld.visible:
		_set_overworld_active(true)
	await _fade_in(Fade.FADE_SEC)
	if plan.get("kind") == "boss":
		_overworld.refresh_gates()
	_overworld.encounter_finished()
	print("[S4] done")
	running = false


func _fade_out(seconds: float) -> void:
	if _fade != null:
		await _fade.fade_out(seconds)


func _fade_in(seconds: float) -> void:
	if _fade != null:
		await _fade.fade_in(seconds)
