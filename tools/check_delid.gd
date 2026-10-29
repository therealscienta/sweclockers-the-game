# res://tools/check_delid.gd
extends SceneTree
## Headless check of Kisellotteriet, Pastamannen's chip quest (docs/GDD-tech.md section 21, "Kisellotteriet"). Run:
##   godot --headless --fixed-fps 60 --path . --script res://tools/check_delid.gd   (`-- data`, `give` or `full` runs one part)
## `data`: Guldexemplaret in items.csv (a unique Toppklass chip from no shop, better than any other chip at its own grade) with its
## icon and asset row, the quest and its two steps, Pastamannen's rows in their order, and every text key. `give`: the real `Main`
## with real key presses: his first talk is his intro, the second asks for a processor and opens the quest, and with no chip in the
## bag he says where to get one; with chips, Nej waits, Ja lists the chips in the bag (not the one worn), and the one picked goes and
## Guldexemplaret comes back once; the quest is done and his rotation carries two lines after it. `full`: a full bag and a chip from
## a stack of two leaves everything as it was, B on the list waits, and a chip whose stack goes frees the room it needs.
## Each part ends with a mark, and a part that stops early fails the run. Prints "DELID CHECK PASS" (exit 0), or every failure
## (exit 1). The check uses its own save file and never touches the player's. A `--script` run compiles before the autoloads exist,
## so everything that uses one is met at run time (`load`, `get_node`).

const PARTS: Array[String] = ["data", "give", "full"]
const SAVE_PATH := "user://check_delid.json"
const GIFT := "chip_guld"
const NPC := "joke_k4"
const ROOM := "K4"
const TEXTS: Array[String] = [
	"item_chip_guld_name", "item_chip_guld_desc", "quest_delid_title", "quest_delid_talk", "quest_delid_give",
	"npc_kylning_paste_delid_ask_1", "npc_kylning_paste_delid_ask_2", "npc_kylning_paste_delid_ask_3", "npc_kylning_paste_delid_offer",
	"npc_kylning_paste_delid_pick", "npc_kylning_paste_delid_none", "npc_kylning_paste_delid_later", "npc_kylning_paste_delid_full",
	"npc_kylning_paste_delid_done_1", "npc_kylning_paste_delid_done_2", "npc_kylning_paste_delid_done_3", "npc_kylning_paste_delid_got",
	"npc_kylning_paste_delid_after_1", "npc_kylning_paste_delid_after_2",
]


class Clock extends Node:
	var seconds := 0.0

	func _process(delta: float) -> void:
		seconds += delta


var _failures: PackedStringArray = []
var _marks: Array[String] = []
var _checks := 0
var _clock := Clock.new()
var _game: Node
var _profile: Node
var _save: Node
var _dialogue: Node
var _encounters: Node
var _items: GDScript
var _main: Node
var _ow: Node
var _bag: Node
var _trade: Node
var _quests: Node


func _initialize() -> void:
	root.add_child(_clock)
	await process_frame  # autoload _ready() has run after the first frame
	TranslationServer.set_locale("sv")
	_game = root.get_node("Game")
	_profile = root.get_node("Profile")
	_save = root.get_node("Save")
	_dialogue = root.get_node("Dialogue")
	_encounters = root.get_node("EncounterManager")
	root.get_node("Audio").persist = false
	_save.path = SAVE_PATH
	_items = load("res://scripts/items.gd")
	_remove_saves()
	var wanted: Array[String] = PARTS.duplicate()
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		wanted = [args[0]]
	if "data" in wanted:
		_check_data()
		_marks.append("data")
	if wanted.any(func(part: String) -> bool: return part != "data"):
		await _boot()
	if "give" in wanted:
		await _check_give()
		_marks.append("give")
	if "full" in wanted:
		await _check_full()
		_marks.append("full")
	if _main != null:
		_main.queue_free()
		await _frames(2)
	_remove_saves()
	if _marks != wanted:
		_failures.append("a part ended early (marks: %s)" % ", ".join(_marks))
	if _failures.is_empty():
		print("DELID CHECK PASS (%d checks)" % _checks)
		quit(0)
	else:
		for f in _failures:
			printerr("DELID CHECK FAIL: ", f)
		quit(1)


func _expect(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(what)


# ---- part 1: the data ----

func _check_data() -> void:
	var row: Dictionary = _items.get_item(GIFT)
	var fx: Dictionary = _items.effects(GIFT)
	_expect(_items.is_gear(GIFT) and fx.get("slot") == "chip" and fx.get("camp") == "none" and row.get("award") == "toppklass" and row.get("rarity") == "unique" and row.get("source") == "gift:delid_k4", "Guldexemplaret is a unique neutral Toppklass chip that only the quest gives (%s)" % str(row))
	var atk := roundi(_items.effect_value(fx.atk) * _items.power("toppklass"))
	var best := 0
	for item in CsvTable.rows("res://data/items.csv"):
		if item.id != GIFT and _items.is_gear(item.id) and _items.effects(item.id).get("slot") == "chip":
			best = maxi(best, roundi(_items.effect_value(_items.effects(item.id).atk) * _items.power(String(item.award))))
	_expect(atk > best, "it hits harder than any other chip at its own grade (%d against %d)" % [atk, best])
	_expect(_items.effect_lines(GIFT, "toppklass").has(Loc.text("item_effect_atk", {"n": atk})), "its card says Attack +%d (%s)" % [atk, str(_items.effect_lines(GIFT, "toppklass"))])
	for key in TEXTS:
		_expect(Loc.has(key), "text key %s exists" % key)
	for prefix in ["npc_kylning_paste_delid_ask", "npc_kylning_paste_delid_done"]:
		_expect(Loc.series(prefix).size() == 3, "%s is three boxes (%d)" % [prefix, Loc.series(prefix).size()])
	var icon := load("res://assets/items/spr_item_chip_guld_icon.png") as Texture2D
	_expect(icon != null and icon.get_size() == Vector2(16, 16), "its icon is 16x16 (%s)" % (str(icon.get_size()) if icon != null else "missing"))
	_expect(CsvTable.rows("res://data/assets.csv").any(func(asset: Dictionary) -> bool: return asset.id == GIFT and asset.type == "item"), "data/assets.csv has its row")
	for listing in CsvTable.rows("res://data/listings.csv"):
		_expect(listing.item_id != GIFT, "listing %s does not sell it" % listing.id)
	var quest := CsvTable.rows("res://data/quests.csv").filter(func(q: Dictionary) -> bool: return q.id == "delid")
	_expect(quest.size() == 1 and quest[0].line == "side" and quest[0].start == "flag:met_delid_k4", "the quest delid is a side quest that starts on his question (%s)" % str(quest))
	var steps := CsvTable.rows("res://data/quest_steps.csv").filter(func(s: Dictionary) -> bool: return s.quest == "delid")
	var conds: Array = steps.map(func(s: Dictionary) -> String: return "%s=%s" % [s.step, s.cond])
	_expect(conds == ["talk=flag:met_delid_k4", "give=flag:delid_k4_done"], "two steps: the talk and the chip (%s)" % str(conds))
	var rows := CsvTable.rows("res://data/dialogues.csv").filter(func(d: Dictionary) -> bool: return d.id == NPC)
	var kinds: Array = rows.map(func(d: Dictionary) -> String: return "%s:%s" % [d.kind, d.sets])
	_expect(kinds == ["boxes:met_paste_k4", "boxes:met_delid_k4", "rotate:"], "his rows: the intro, the question once, the rotation (%s)" % str(kinds))
	_expect(String(rows[2].text).contains("npc_kylning_paste_delid_after_1|delid_k4_done") and String(rows[2].text).contains("npc_kylning_paste_delid_after_2|delid_k4_done"), "his rotation has two lines after the quest")


# ---- part 2: asked, then given ----

func _boot() -> void:
	_fresh_game()
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await _frames(3)
	_ow = _main.get_node("ModeHost").get_child(0)
	_bag = _main.get_node("Inventory")
	_trade = _main.get_node("Trade")
	_quests = _main.get_node("Quests")


func _check_give() -> void:
	await _new_game()
	_expect(_quests.status("delid") == &"hidden", "a new game has the quest out of the log")
	await _face_him()
	await _tap(&"btn_a")
	var boxes := await _talk_through()
	_expect(_texts_of(boxes) == _series("npc_kylning_paste_intro"), "his first talk is his intro (%s)" % " | ".join(_texts_of(boxes)))
	await _frames(30)
	await _tap(&"btn_a")
	boxes = await _talk_through()
	var ask := _series("npc_kylning_paste_delid_ask")
	_expect(_texts_of(boxes).slice(0, ask.size()) == ask and boxes[0].speaker == Loc.text("npc_kylning_paste_name"), "his second asks for a processor to delid (%s)" % " | ".join(_texts_of(boxes)))
	_expect(_profile.has_flag("met_delid_k4") and await _until(func() -> bool: return _quests.status("delid") == &"open", 3.0), "which opens the quest")
	_expect(_quests.is_step_done("delid", "talk") and not _quests.is_step_done("delid", "give"), "with the talk ticked and the chip to go")
	_expect(_texts_of(boxes).slice(ask.size()) == [Loc.text("npc_kylning_paste_delid_none")], "and with no chip in the bag he says where to get one, in the same talk (%s)" % " | ".join(_texts_of(boxes).slice(ask.size())))

	# A chip on the body is not offered; two in the bag are.
	_bag.add("chip_quadcore", "bra_produkt")
	_bag.equip(_bag.stacks.size() - 1)
	await _frames(30)
	await _tap(&"btn_a")
	boxes = await _talk_through()  # his rotation, then the chips
	_expect(boxes.size() == 2 and _texts_of(boxes)[1] == Loc.text("npc_kylning_paste_delid_none"), "a chip worn is not one in the bag (%s)" % " | ".join(_texts_of(boxes)))
	_bag.add("chip_dualcore", "missar_malet")
	_bag.add("chip_amdo", "bra_produkt", 2)
	await _frames(30)
	await _tap(&"btn_a")
	boxes = await _talk_through([1])  # Nej
	_expect(_texts_of(boxes).slice(1) == [Loc.text("npc_kylning_paste_delid_offer"), Loc.text("npc_kylning_paste_delid_later")], "after his line he asks, and Nej waits (%s)" % " | ".join(_texts_of(boxes)))
	_expect(_bag.count("chip_dualcore") == 1 and not _profile.has_flag("delid_k4_done"), "and changes nothing")
	await _frames(30)
	await _tap(&"btn_a")
	boxes = await _talk_through([0])  # Ja
	_expect(_texts_of(boxes).slice(1) == [Loc.text("npc_kylning_paste_delid_offer")], "Ja (%s)" % " | ".join(_texts_of(boxes)))
	var screen: Node = _trade.screen
	_expect(await _until(func() -> bool: return screen.is_open and screen._waiting and screen._armed, 6.0), "opens the list")
	var labels: Array = screen.rows.map(func(r: Dictionary) -> String: return String(r.label))
	_expect(screen.heading == Loc.text("npc_kylning_paste_delid_pick") and labels == [Loc.text("item_chip_dualcore_name"), Loc.text("item_chip_amdo_name")], "of the chips in the bag (%s)" % str(labels))
	await _tap(&"btn_a")
	boxes = await _talk_through()
	var want := _series("npc_kylning_paste_delid_done") + [Loc.text("npc_kylning_paste_delid_got", {"item": Loc.text("item_chip_guld_name")})]
	_expect(_texts_of(boxes) == want and boxes[-1].speaker == "", "he delids it, and the narrator says what came back (%s)" % " | ".join(_texts_of(boxes)))
	_expect(_bag.count("chip_dualcore") == 0 and _bag.count("chip_amdo") == 2 and _bag.count(GIFT, "toppklass") == 1, "the chip picked went and Guldexemplaret came back at Toppklass")
	_expect(_profile.has_flag("delid_k4_done") and await _until(func() -> bool: return _quests.status("delid") == &"done", 3.0), "the quest is done")
	var after := [Loc.text("npc_kylning_paste_delid_after_1"), Loc.text("npc_kylning_paste_delid_after_2")]
	var heard := 0
	for talk in 8:  # one lap of his rotation as it stands (no K2 help post, no boss 3)
		await _frames(30)
		await _tap(&"btn_a")
		boxes = await _talk_through()
		heard += 1 if after.has(_texts_of(boxes)[0] if not boxes.is_empty() else "") else 0
		_expect(boxes.size() == 1, "a later talk is one line of his rotation (%s)" % " | ".join(_texts_of(boxes)))
		boxes = await _talk_through(0.5)
		_expect(boxes.is_empty(), "and asks for nothing more (%s)" % " | ".join(_texts_of(boxes)))
	_expect(heard == 2 and _bag.count(GIFT) == 1, "his two lines after it come round once in a lap (%d)" % heard)


# ---- part 3: a full bag ----

func _check_full() -> void:
	await _new_game()
	for flag in ["met_paste_k4", "met_delid_k4"]:
		_profile.set_flag(flag)
	_bag.add("chip_quadcore", "bra_produkt", 2)
	var fill := 1
	for item_id in ["con_kaffe", "con_pizza", "con_energi"]:
		for grade in ["toppklass", "utmarkt", "bra_produkt", "missar_malet", "undvik"]:
			if fill < _game.const_int("INV_SLOTS"):
				_bag.add(item_id, grade)
				fill += 1
	_expect(not _bag.can_add(GIFT, "toppklass"), "the bag is full (%d stacks)" % _bag.stacks.size())
	await _face_him()
	await _tap(&"btn_a")
	var boxes := await _talk_through([0])
	var screen: Node = _trade.screen
	_expect(await _until(func() -> bool: return screen.is_open and screen._waiting and screen._armed, 6.0), "Ja lists the chips")
	await _tap(&"btn_a")
	boxes = await _talk_through()
	_expect(_texts_of(boxes) == [Loc.text("npc_kylning_paste_delid_full")], "one of a stack of two, and no room for what comes back: he says so (%s)" % " | ".join(_texts_of(boxes)))
	_expect(_bag.count("chip_quadcore") == 2 and _bag.count(GIFT) == 0 and not _profile.has_flag("delid_k4_done"), "and nothing changes")
	await _frames(30)
	await _tap(&"btn_a")
	await _talk_through([0])
	_expect(await _until(func() -> bool: return screen.is_open and screen._waiting and screen._armed, 6.0), "the list again")
	await _tap(&"btn_b")
	boxes = await _talk_through()
	_expect(_texts_of(boxes) == [Loc.text("npc_kylning_paste_delid_later")] and _bag.count("chip_quadcore") == 2, "B on the list waits (%s)" % " | ".join(_texts_of(boxes)))
	_bag.take_unit(0)
	await _frames(30)
	await _tap(&"btn_a")
	await _talk_through([0])
	_expect(await _until(func() -> bool: return screen.is_open and screen._waiting and screen._armed, 6.0), "and once more")
	await _tap(&"btn_a")
	boxes = await _talk_through()
	_expect(_texts_of(boxes).size() == 4 and _bag.count("chip_quadcore") == 0 and _bag.count(GIFT, "toppklass") == 1 and _profile.has_flag("delid_k4_done"), "the last of a stack frees the room it needs (%s)" % " | ".join(_texts_of(boxes)))


func _face_him() -> void:
	var tile := _tile_of(ROOM, NPC)
	await _stand(tile + Vector2i.DOWN, Vector2i.UP, ROOM)


# ---- helpers ----

func _fresh_game() -> void:
	_profile.new_game()
	_save.new_game()
	_encounters.repel_steps = 0


func _new_game() -> void:
	_fresh_game()
	_main.get_node("Session").new_game()
	await _frames(3)


func _stand(at: Vector2i, facing: Vector2i, room_id: String) -> void:
	_ow.start(room_id, at, facing)
	await _frames(3)


## Holds a direction until the player stands on `to` (or 1.5 s pass).
func _walk(action: StringName, to: Vector2i) -> void:
	Input.action_press(action)
	var until := _clock.seconds + 1.5
	while _clock.seconds < until and _ow.tile != to:
		await process_frame
	Input.action_release(action)
	await _frames(2)
	await _until(func() -> bool: return not _ow.is_moving(), 1.0)


## Plays the dialogue that opens within `wait` s (or is open) with real key presses and returns the boxes, each {speaker, text}.
## `arg` is either the wait or the answers to the questions on the way, in order (an index each; none means the first).
func _talk_through(arg: Variant = [], wait := 1.0) -> Array[Dictionary]:
	var picks: Array = []
	if arg is Array:
		picks = (arg as Array).duplicate()
	else:
		wait = float(arg)
	var seen: Array[Dictionary] = []
	var box: DialogueBox = _dialogue._box
	await _until(func() -> bool: return _dialogue.active, wait)
	var until := _clock.seconds + 60.0
	while _dialogue.active and _clock.seconds < until:
		match box.state:
			DialogueBox.State.TYPING:
				await _press(&"btn_a")
			DialogueBox.State.WAIT, DialogueBox.State.CHOOSING:
				var choosing := box.state == DialogueBox.State.CHOOSING
				seen.append({"speaker": box.get_node("%Name").text if box.get_node("%Tab").visible else "", "text": box.get_node("%Text").text})
				if choosing:
					var pick: int = int(picks.pop_front()) if not picks.is_empty() else 0
					for i in pick:
						await _press(&"btn_down")
				await _press(&"btn_a")
			_:
				await process_frame
	return seen


func _texts_of(boxes: Array[Dictionary]) -> Array:
	return boxes.map(func(box: Dictionary) -> String: return String(box.text))


func _series(prefix: String) -> Array:
	return Loc.series(prefix).map(func(key: String) -> String: return Loc.text(key))


func _tile_of(room_id: String, object_id: String) -> Vector2i:
	for row in CsvTable.rows("res://data/objects.csv"):
		if row.room == room_id and row.id == object_id:
			return Vector2i(int(row.col), int(row.row))
	_expect(false, "%s has %s" % [room_id, object_id])
	return Vector2i.ZERO


func _remove_saves() -> void:
	for path in [SAVE_PATH, SAVE_PATH + ".bad", SAVE_PATH + ".tmp"]:
		DirAccess.remove_absolute(path)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _until(done: Callable, timeout: float) -> bool:
	var end := _clock.seconds + timeout
	while _clock.seconds < end:
		if done.call():
			return true
		await process_frame
	return bool(done.call())


func _press(action: StringName) -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame


## One tap that the polling code sees: the action is down for exactly one frame.
func _tap(action: StringName) -> void:
	Input.action_press(action)
	await process_frame
	Input.action_release(action)
	await process_frame
