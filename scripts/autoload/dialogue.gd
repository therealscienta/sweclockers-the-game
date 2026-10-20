# res://scripts/autoload/dialogue.gd
extends Node
## Runs dialogue on its own CanvasLayer (11): text boxes with a typewriter, choices, the tone prompt and the NPC table
## (data/dialogues.csv). Every function that shows something can be awaited; call it without `await` to fire and forget.
##
## opts, all optional:
##   speaker  String   key (or literal text) of the name tab
##   vars     Dictionary  values for {placeholders}, applied to every text of the call
##   top      bool     show the box at the top of the screen
##   tile_row int      row of the player or speaker; the box flips to the top from DIALOGUE_FLIP_ROW down
##
## A row of data/dialogues.csv has a `kind`: `boxes` (the series of its text, in order), `bark` (one variant of the series,
## picked at random) or `rotate`. The text of a `rotate` row is a space separated list of entries, and each talk plays the
## next one, round and round, so an NPC gives all his hints and not just one. An entry is `key`, or `key,key` for two
## texts in one talk, and may end in `|flag+!flag`: it plays only while those flags hold (the `when` rules, `+` for a
## space), so a hint about a post or a boss is skipped once that is done. The position is the int flag `rot_<id>`, saved
## with the other flags. An entry that does not hold is passed over and the next one that does plays.
##
## The overworld (group "overworld", signal interacted(target_id, kind), bool property `locked`) needs no wiring:
## this node connects to it when it enters the tree, plays the dialogue of every "npc" target and holds `locked`
## true while any dialogue is open. The box flips to the top from the tile row of the player or the target
## (the overworld's `tile` and `facing`), or from an int property `interact_tile_row` if it has one.

signal started
signal finished
## Typewriter tick for the dialogue blip SFX (S10 connects this).
signal blip
## A sound of the box (the choice cursor and its answers) for the audio manager (S10): the name of a file of assets/audio/sfx.
signal sfx(sound: StringName)

const TABLE_PATH := "res://data/dialogues.csv"
const BOX_SCENE: PackedScene = preload("res://scenes/ui/dialogue_box.tscn")
## Above the HUD (layer 10) and below the Fade (layer 100).
const UI_LAYER := 11
const TONES: Array[StringName] = [&"saklig", &"syrlig", &"snall"]
const TONE_KEYS: Array[String] = ["ui_tone_saklig", "ui_tone_syrlig", "ui_tone_snall"]
## The flag that keeps the position of a `rotate` row: ROTATION_FLAG + the row's id.
const ROTATION_FLAG := "rot_"

## True from the first box of a dialogue until DIALOGUE_LOCK_SEC after its last box closed. Overworld input and the
## Konami buffer ignore the player while this is set.
var active: bool = false
## True from `ask()` showing its text until the answer: a screen under the box can step aside for the choices (S9's trade
## screen shows the card alone, so the answer menu never covers the price).
var asking: bool = false
## Story flags (`met_stammisen_s1`, ...). S6 replaces this with the save's dictionary at load; both share it by reference.
var flags: Dictionary = {}

var _box: DialogueBox
var _busy: bool = false
var _lock_sec: float = 0.15
var _close_ticket: int = 0
var _rows: Dictionary[String, Array] = {}
var _last_bark: Dictionary[String, int] = {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	var layer := CanvasLayer.new()
	layer.layer = UI_LAYER
	add_child(layer)
	_box = BOX_SCENE.instantiate() as DialogueBox
	layer.add_child(_box)
	_box.cps = Game.const_float("DIALOGUE_CPS")
	_box.blip_every = maxi(1, Game.const_int("DIALOGUE_BLIP_EVERY"))
	_lock_sec = Game.const_float("DIALOGUE_LOCK_SEC")
	_box.blip.connect(blip.emit)
	_box.sfx.connect(sfx.emit)
	started.connect(_lock_overworld.bind(true))
	finished.connect(_lock_overworld.bind(false))
	get_tree().node_added.connect(_on_node_added)
	_rows = _load_table(TABLE_PATH)
	if not Loc.has("ui_ok"):
		push_error("No game text: run `python3 tools/check_strings.py --assemble` and reimport (tools/build.sh does both).")


## Shows the texts one box after the other. `keys` is an Array of Strings; text that is not a key is shown as it is.
## (A plain Array, so callers with an untyped array literal work too.)
func say(keys: Array, opts: Dictionary = {}) -> void:
	if not _begin():
		return
	var vars: Dictionary = opts.get("vars", {})
	for key in keys:
		_box.show_line(Loc.text(str(key), vars), _speaker(opts), _on_top(opts))
		await _box.advanced
	_end()


## Shows `prompt` and, once it is typed, the options next to it. Returns the chosen index, or -1 when the call
## was refused. opts.cancel is the index btn_b picks (default: none). opts.buttons draws the options as a row of buttons
## (the Marknad's Köp, Pruta and Tillbaka) and opts.dim, an Array of indexes, draws some of them flat: they still answer.
func ask(prompt: String, options: Array, opts: Dictionary = {}) -> int:
	if not _begin():
		return -1
	var vars: Dictionary = opts.get("vars", {})
	var labels: Array[String] = []
	for option in options:
		labels.append(Loc.text(str(option), vars))
	var dim: Array[int] = []
	for index: int in opts.get("dim", []):
		dim.append(index)
	asking = true
	_box.show_line(Loc.text(prompt, vars), _speaker(opts), _on_top(opts), labels, int(opts.get("cancel", -1)), bool(opts.get("buttons", false)), dim)
	var index: int = await _box.chosen
	asking = false
	_end()
	return index


## The mascot is silent, so every talk offers a tone. Returns &"saklig", &"syrlig" or &"snall", or &"" when the player
## backed out (the row "Tillbaka" or btn_b) or the call was refused because another text was showing.
func ask_tone(opts: Dictionary = {}) -> StringName:
	var o := opts.duplicate()
	if not o.has("speaker"):
		o["speaker"] = "ui_player_name"
	o["cancel"] = TONES.size()
	var keys := TONE_KEYS.duplicate()
	keys.append("ui_back")
	var index := await ask("ui_tone_prompt", keys, o)
	return TONES[index] if index >= 0 and index < TONES.size() else &""


## All boxes of `prefix` in order: the key itself, or prefix_1, prefix_2, ... Ignored while another text is showing.
func start(prefix: String, opts: Dictionary = {}) -> void:
	if _busy:
		return
	var keys := Loc.series(prefix)
	if keys.is_empty():
		push_error("No text for dialogue key '%s'" % prefix)
		return
	await say(keys, opts)


## One variant of prefix_1, prefix_2, ... picked at random, never the one shown last time.
func bark(prefix: String, opts: Dictionary = {}) -> void:
	if _busy:
		return
	var keys := Loc.series(prefix)
	if keys.is_empty():
		push_error("No text for bark key '%s'" % prefix)
		return
	var pick := _rng.randi_range(0, keys.size() - 1)
	if keys.size() > 1 and pick == _last_bark.get(prefix, -1):
		pick = (pick + 1) % keys.size()
	_last_bark[prefix] = pick
	await say([keys[pick]], opts)


## Starts the dialogue for a target id from the overworld's interact signal. The first row of data/dialogues.csv for
## the id whose `when` holds is played. An id with no row is tried as a text key, so `start_for("npc_hub_news_s1_body")` works.
func start_for(target_id: StringName, opts: Dictionary = {}) -> void:
	if _busy:
		return
	var row := _find_row(String(target_id))
	if row.is_empty():
		if Loc.series(String(target_id)).is_empty():
			push_warning("No dialogue row or text for target '%s'" % target_id)
			return
		await start(String(target_id), opts)
		return
	var o := opts.duplicate()
	if not o.has("speaker") and not String(row["speaker"]).is_empty():
		o["speaker"] = row["speaker"]
	match String(row["kind"]):
		"bark":
			await bark(row["text"], o)
		"rotate":
			var keys := _next_rotation(String(target_id), String(row["text"]))
			if keys.is_empty():
				push_warning("Rotation '%s' has no entry that holds" % target_id)
				return
			await say(keys, o)
		_:
			await start(row["text"], o)
	for name in String(row["sets"]).split(" ", false):
		flags[name] = true


func has_flag(name: String) -> bool:
	return bool(flags.get(name, false))


## The name on the tab of the text that shows ("" for the narrator); the audio manager gives each speaker a blip pitch.
func current_speaker() -> String:
	return _box.speaker_name if _box != null else ""


## Connect to the overworld's `interacted(target_id, kind)`. Only "npc" targets are dialogue; news boards, help posts,
## shops and the Kaffemaskin are handled by the systems that own them (S8, S9, S6), which listen to the same signal.
func on_interacted(target_id: String, kind: String) -> void:
	if kind != "npc":
		return
	var opts := {}
	for node in get_tree().get_nodes_in_group(&"overworld"):
		if "interact_tile_row" in node:
			opts["tile_row"] = int(node.get("interact_tile_row"))
		elif node.get("tile") is Vector2i and node.get("facing") is Vector2i:
			opts["tile_row"] = maxi(node.tile.y, node.tile.y + node.facing.y)
	await start_for(StringName(target_id), opts)


func _begin() -> bool:
	if _busy:
		push_warning("Dialogue is already showing a text; the call is ignored.")
		return false
	_busy = true
	_close_ticket += 1
	if not active:
		active = true
		started.emit()
	return true


## The box hides one frame after the last text, so a call that follows at once (the next step of a flow) does not flicker.
## `active` and with it the overworld's `locked` hold for DIALOGUE_LOCK_SEC more. Input is dispatched at the start of a
## frame, before `process_frame`, and Input.action_release does not clear is_action_just_pressed, so an overworld that
## polls btn_a in _process would see the press that closed the last box (or a mashed one) once `locked` was clear and
## start the talk again.
func _end() -> void:
	_busy = false
	var ticket := _close_ticket
	await get_tree().process_frame
	if ticket != _close_ticket:
		return
	_box.close()
	await get_tree().create_timer(_lock_sec).timeout
	if ticket != _close_ticket:
		return
	active = false
	finished.emit()


func _on_node_added(node: Node) -> void:
	if node.has_signal(&"interacted"):
		_wire.call_deferred(node)  # deferred: the node's own _ready may still add it to the group


func _wire(node: Node) -> void:
	if is_instance_valid(node) and node.is_in_group(&"overworld") and not node.is_connected(&"interacted", on_interacted):
		node.connect(&"interacted", on_interacted)


func _lock_overworld(locked: bool) -> void:
	for node in get_tree().get_nodes_in_group(&"overworld"):
		if "locked" in node:
			node.set(&"locked", locked)


func _speaker(opts: Dictionary) -> String:
	var key := String(opts.get("speaker", ""))
	return Loc.text(key) if not key.is_empty() else ""


func _on_top(opts: Dictionary) -> bool:
	if opts.has("top"):
		return bool(opts["top"])
	return int(opts.get("tile_row", -1)) >= Game.const_int("DIALOGUE_FLIP_ROW") and opts.has("tile_row")


func _find_row(id: String) -> Dictionary:
	for row: Dictionary in _rows.get(id, []):
		if _when_holds(String(row["when"])):
			return row
	return {}


## The texts of the next entry of a `rotate` row (see the header), from the position kept in `ROTATION_FLAG + id`.
## Empty when no entry holds, which the checker of the table rules out by asking for one without a condition.
func _next_rotation(id: String, entries_text: String) -> Array[String]:
	var entries := entries_text.split(" ", false)
	var start_at := int(flags.get(ROTATION_FLAG + id, 0))
	var keys: Array[String] = []
	for step in entries.size():
		var index := (start_at + step) % entries.size()
		var parts := entries[index].split("|", true, 1)
		if parts.size() == 2 and not _when_holds(parts[1].replace("+", " ")):
			continue
		flags[ROTATION_FLAG + id] = (index + 1) % entries.size()
		for key in parts[0].split(",", false):
			keys.append_array(Loc.series(key))
		break
	return keys


## `when` is a space separated list of flag names that must all be set; a leading ! asks for "not set".
func _when_holds(when: String) -> bool:
	for token in when.split(" ", false):
		var wanted := not token.begins_with("!")
		if has_flag(token.trim_prefix("!")) != wanted:
			return false
	return true


func _load_table(path: String) -> Dictionary[String, Array]:
	var table: Dictionary[String, Array] = {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Cannot open %s (error %d)" % [path, FileAccess.get_open_error()])
		return table
	var header := file.get_csv_line()  # id,when,kind,speaker,text,sets
	while not file.eof_reached():
		var line := file.get_csv_line()
		if line.size() < header.size() or line[0].is_empty():
			continue
		var row := {}
		for i in header.size():
			row[header[i]] = line[i]
		var rows: Array = table.get(line[0], [])
		rows.append(row)
		table[line[0]] = rows
	return table
