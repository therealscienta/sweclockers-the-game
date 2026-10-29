# res://tools/check_gem.gd
extends SceneTree
## Headless check of Gemtestet, Chassifrågaren's power supply quest (docs/GDD-tech.md section 21, "Gemtestet"). Run:
##   godot --headless --fixed-fps 60 --path . --script res://tools/check_gem.gd   (`-- data`, `give` or `full` runs one part)
## `data`: Nätagg Platina 1000 in items.csv (a unique Toppklass power supply from no shop, Max HP +20 on its card and more than any
## power supply on sale) and Gem (a key item from no shop) with their icons and asset rows, the quest and its three steps, the rows
## of Chassifrågaren and Regelvakten in their order, and every text key. `give`: the real `Main` with real key presses: boss 3 down
## puts the quest in the log, Chassifrågaren's first talk is his intro and the next asks for the paperclip test; Regelvakten's
## first talk is his intro with no clip after it, the next is his paperclip talk and the clip on the key list, once; back in D4 the
## test takes the clip and gives the power supply once, worn it adds 20 to max HP, and his rotation carries two lines after it.
## `full`: a full bag keeps the clip from coming back but not the test; the power supply waits for a talk with room, said each time.
## Each part ends with a mark, and a part that stops early fails the run. Prints "GEM CHECK PASS" (exit 0), or every failure
## (exit 1). The check uses its own save file and never touches the player's. A `--script` run compiles before the autoloads exist,
## so everything that uses one is met at run time (`load`, `get_node`).

const PARTS: Array[String] = ["data", "give", "full"]
const SAVE_PATH := "user://check_gem.json"
const GIFT := "psu_platina"
const CLIP := "key_gem"
const CHASSIS := "joke_d4"
const RULES := "joke_s2"
const HP_BONUS := 20  ## Dennis, 29 Oct: +20, not +30
const TEXTS: Array[String] = [
	"item_psu_platina_name", "item_psu_platina_desc", "item_key_gem_name", "item_key_gem_desc",
	"quest_gem_title", "quest_gem_talk", "quest_gem_clip", "quest_gem_test",
	"npc_stationara_chassis_gem_ask_1", "npc_stationara_chassis_gem_ask_2", "npc_stationara_chassis_gem_ask_3",
	"npc_stationara_chassis_gem_ask_4", "npc_stationara_chassis_gem_wait", "npc_stationara_chassis_gem_test_1",
	"npc_stationara_chassis_gem_test_2", "npc_stationara_chassis_gem_test_3", "npc_stationara_chassis_gem_test_4",
	"npc_stationara_chassis_gem_got", "npc_stationara_chassis_gem_kept", "npc_stationara_chassis_gem_full",
	"npc_stationara_chassis_gem_after_1", "npc_stationara_chassis_gem_after_2",
	"npc_hub_rules_gem_1", "npc_hub_rules_gem_2", "npc_hub_rules_gem_got",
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
var _toasts: Array[Array] = []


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
		print("GEM CHECK PASS (%d checks)" % _checks)
		quit(0)
	else:
		for f in _failures:
			printerr("GEM CHECK FAIL: ", f)
		quit(1)


func _expect(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(what)


# ---- part 1: the data ----

func _check_data() -> void:
	var row: Dictionary = _items.get_item(GIFT)
	var fx: Dictionary = _items.effects(GIFT)
	_expect(_items.is_gear(GIFT) and fx.get("slot") == "psu" and row.get("award") == "toppklass" and row.get("rarity") == "unique" and row.get("source") == "gift:gem_d4", "Nätagg Platina 1000 is a unique Toppklass power supply that only the quest gives (%s)" % str(row))
	var hp := roundi(_items.effect_value(fx.hp) * _items.power("toppklass"))
	_expect(hp == HP_BONUS, "it adds %d max HP at its grade (%d)" % [HP_BONUS, hp])
	_expect(_items.effect_lines(GIFT, "toppklass").has(Loc.text("item_effect_hp", {"n": HP_BONUS})), "its card says Max HP +%d (%s)" % [HP_BONUS, str(_items.effect_lines(GIFT, "toppklass"))])
	var best := 0
	for listing in CsvTable.rows("res://data/listings.csv"):
		var id := String(listing.item_id)
		_expect(id != GIFT and id != CLIP, "listing %s sells neither" % listing.id)
		if _items.is_gear(id) and _items.effects(id).get("slot") == "psu":
			best = maxi(best, roundi(_items.effect_value(_items.effects(id).hp) * _items.power(String(listing.hidden_award))))
	_expect(best > 0 and hp > best, "it adds more than any power supply on sale (%d against %d)" % [hp, best])
	var clip: Dictionary = _items.get_item(CLIP)
	_expect(_items.is_key(CLIP) and clip.get("rarity") == "unique" and clip.get("source") == "gift:rules_s2" and _items.effect_lines(CLIP, String(clip.award)) == [Loc.text("item_effect_none")], "Gem is a key item that only Regelvakten gives, and does nothing (%s)" % str(clip))
	for pickup in CsvTable.rows("res://data/pickups.csv"):
		_expect(pickup.get("item_id", "") != GIFT and pickup.get("item_id", "") != CLIP, "pickup %s is neither" % pickup.get("id", "?"))
	for key in TEXTS:
		_expect(Loc.has(key), "text key %s exists" % key)
	for prefix in ["npc_stationara_chassis_gem_ask", "npc_stationara_chassis_gem_test"]:
		_expect(Loc.series(prefix).size() == 4, "%s is four boxes (%d)" % [prefix, Loc.series(prefix).size()])
	_expect(Loc.series("npc_hub_rules_gem").size() == 2, "npc_hub_rules_gem is two boxes")
	for id in [GIFT, CLIP]:
		var icon := load("res://assets/items/spr_item_%s_icon.png" % id) as Texture2D
		_expect(icon != null and icon.get_size() == Vector2(16, 16), "the icon of %s is 16x16 (%s)" % [id, str(icon.get_size()) if icon != null else "missing"])
		_expect(CsvTable.rows("res://data/assets.csv").any(func(asset: Dictionary) -> bool: return asset.id == id and asset.type == "item"), "data/assets.csv has the row of %s" % id)
	var quest := CsvTable.rows("res://data/quests.csv").filter(func(q: Dictionary) -> bool: return q.id == "gem")
	_expect(quest.size() == 1 and quest[0].line == "side" and quest[0].start == "boss:3|flag:met_gem_d4", "the quest gem is a side quest that starts with boss 3 down (%s)" % str(quest))
	var steps := CsvTable.rows("res://data/quest_steps.csv").filter(func(s: Dictionary) -> bool: return s.quest == "gem")
	var conds: Array = steps.map(func(s: Dictionary) -> String: return "%s=%s@%s" % [s.step, s.cond, s.where])
	_expect(conds == ["talk=flag:met_gem_d4@D4", "clip=flag:item_key_gem@S2", "test=flag:gem_d4_done@D4"], "three steps: the talk, the clip, the test (%s)" % str(conds))
	var rows := CsvTable.rows("res://data/dialogues.csv").filter(func(d: Dictionary) -> bool: return d.id == CHASSIS)
	var kinds: Array = rows.map(func(d: Dictionary) -> String: return "%s:%s" % [d.kind, d.sets])
	_expect(kinds == ["boxes:met_chassis_d4", "boxes:gem_d4_done", "boxes:met_gem_d4", "rotate:"], "his rows: the intro, the test, the ask, the rotation (%s)" % str(kinds))
	_expect(String(rows[3].text).contains("npc_stationara_chassis_gem_after_1|gem_d4_done") and String(rows[3].text).contains("npc_stationara_chassis_gem_after_2|gem_d4_done"), "his rotation has two lines after the quest")
	rows = CsvTable.rows("res://data/dialogues.csv").filter(func(d: Dictionary) -> bool: return d.id == RULES)
	kinds = rows.map(func(d: Dictionary) -> String: return "%s:%s" % [d.kind, d.sets])
	_expect(kinds == ["boxes:met_rules_s2", "boxes:heard_gem_s2", "rotate:"], "Regelvakten's rows: the intro, the paperclip talk, the rotation (%s)" % str(kinds))


# ---- part 2: asked, lent, tested ----

func _boot() -> void:
	_fresh_game()
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await _frames(3)
	_ow = _main.get_node("ModeHost").get_child(0)
	_bag = _main.get_node("Inventory")
	_trade = _main.get_node("Trade")
	_quests = _main.get_node("Quests")
	_quests.toast.connect(func(kind: StringName, text: String) -> void: _toasts.append([kind, text]))


func _check_give() -> void:
	await _new_game()
	_expect(_quests.status("gem") == &"hidden", "a new game has the quest out of the log")
	_toasts.clear()
	for flag in ["boss_1", "boss_2", "boss_3"]:
		_profile.set_flag(flag)
	_expect(await _until(func() -> bool: return _quests.status("gem") == &"open", 3.0), "boss 3 down puts it in the log")
	_expect(not _quests.is_step_done("gem", "talk"), "with the talk to go, so the log points to him")
	_expect(_toasts.any(func(t: Array) -> bool: return t[0] == &"new" and t[1] == Loc.text("quest_toast_new", {"title": Loc.text("quest_gem_title")})), "with Nytt uppdrag (%s)" % str(_toasts))

	await _face(CHASSIS, "D4")
	await _tap(&"btn_a")
	var boxes := await _talk_through()
	_expect(_texts_of(boxes) == _series("npc_stationara_chassis_intro"), "his first talk is his intro (%s)" % " | ".join(_texts_of(boxes)))
	await _frames(30)
	await _tap(&"btn_a")
	boxes = await _talk_through()
	_expect(_texts_of(boxes) == _series("npc_stationara_chassis_gem_ask") and boxes[0].speaker == Loc.text("npc_stationara_chassis_name"), "his second asks for the paperclip test (%s)" % " | ".join(_texts_of(boxes)))
	_expect(_profile.has_flag("met_gem_d4") and await _until(func() -> bool: return _quests.is_step_done("gem", "talk"), 3.0) and not _quests.is_step_done("gem", "clip"), "which ticks the talk, with the clip to go")
	await _frames(30)
	await _tap(&"btn_a")
	boxes = await _talk_through()
	_expect(boxes.size() == 1 and _bag.count(CLIP) == 0 and not _profile.has_flag("gem_d4_done"), "with no clip a later talk is one line of his rotation (%s)" % " | ".join(_texts_of(boxes)))

	# Regelvakten: his intro comes first even with the quest open, and the clip only after his paperclip talk.
	await _face(RULES, "S2")
	await _tap(&"btn_a")
	boxes = await _talk_through()
	_expect(_texts_of(boxes) == _series("npc_hub_rules_intro"), "Regelvakten's first talk is his intro (%s)" % " | ".join(_texts_of(boxes)))
	boxes = await _talk_through(0.5)
	_expect(boxes.is_empty() and _bag.count(CLIP) == 0 and not _profile.has_flag("item_key_gem"), "with no clip after it (%s)" % " | ".join(_texts_of(boxes)))
	await _frames(30)
	await _tap(&"btn_a")
	boxes = await _talk_through()
	var want := _series("npc_hub_rules_gem") + [Loc.text("npc_hub_rules_gem_got")]
	_expect(_texts_of(boxes) == want and boxes[0].speaker == Loc.text("npc_hub_rules_name") and boxes[-1].speaker == "", "his second is the paperclip talk, and the narrator says what came (%s)" % " | ".join(_texts_of(boxes)))
	_expect(_bag.count(CLIP) == 1 and _bag.stacks.all(func(s: Dictionary) -> bool: return s.item_id != CLIP), "the clip is on the key list, not in the bag")
	_expect(_profile.has_flag("item_key_gem") and await _until(func() -> bool: return _quests.is_step_done("gem", "clip"), 3.0) and _quests.status("gem") == &"open", "which ticks the clip, with the test to go")
	await _frames(30)
	await _tap(&"btn_a")
	boxes = await _talk_through()
	_expect(boxes.size() == 1 and _bag.count(CLIP) == 1, "a later talk is one line of his rotation and no second clip (%s)" % " | ".join(_texts_of(boxes)))

	# The test: the clip goes, the power supply comes, once.
	await _face(CHASSIS, "D4")
	var max_before: int = _profile.max_hp
	await _tap(&"btn_a")
	boxes = await _talk_through()
	want = _series("npc_stationara_chassis_gem_test") + [Loc.text("npc_stationara_chassis_gem_got", {"item": Loc.text("item_psu_platina_name")}), Loc.text("npc_stationara_chassis_gem_kept")]
	_expect(_texts_of(boxes) == want and boxes[-1].speaker == "" and boxes[-2].speaker == "", "the test, then the narrator says what came and where the clip stays (%s)" % " | ".join(_texts_of(boxes)))
	_expect(_bag.count(CLIP) == 0 and _bag.count(GIFT, "toppklass") == 1 and _profile.has_flag("got_gem_gift"), "the clip went and Nätagg Platina 1000 came at Toppklass")
	_expect(_profile.has_flag("gem_d4_done") and await _until(func() -> bool: return _quests.status("gem") == &"done", 3.0), "the quest is done")
	_expect(_quests.is_step_done("gem", "clip"), "and the clip step stays ticked with the clip gone")
	var index := -1
	for i in _bag.stacks.size():
		if _bag.stacks[i].item_id == GIFT:
			index = i
	_expect(index >= 0 and bool(_bag.equip(index).ok), "it can be worn")
	_expect(int(_bag.gear_bonus().hp) == HP_BONUS and _profile.max_hp == max_before + HP_BONUS, "worn it adds %d to max HP (%d -> %d)" % [HP_BONUS, max_before, _profile.max_hp])
	var after := [Loc.text("npc_stationara_chassis_gem_after_1"), Loc.text("npc_stationara_chassis_gem_after_2")]
	var heard := 0
	for talk in 9:  # one lap of his rotation as it stands (bosses 1 to 3 down, the quest done)
		await _frames(30)
		await _tap(&"btn_a")
		boxes = await _talk_through()
		heard += 1 if after.has(_texts_of(boxes)[0] if not boxes.is_empty() else "") else 0
		_expect(boxes.size() == 1, "a later talk is one line of his rotation (%s)" % " | ".join(_texts_of(boxes)))
		boxes = await _talk_through(0.5)
		_expect(boxes.is_empty(), "and gives nothing more (%s)" % " | ".join(_texts_of(boxes)))
	_expect(heard == 2 and _bag.count(GIFT) == 0 and _bag.equipment_ids().get("psu") == GIFT, "his two lines after it come round once in a lap, and no second power supply (%d)" % heard)
	await _face(RULES, "S2")
	await _tap(&"btn_a")
	boxes = await _talk_through()
	_expect(boxes.size() == 1 and _bag.count(CLIP) == 0, "and Regelvakten lends no clip after the test (%s)" % " | ".join(_texts_of(boxes)))


# ---- part 3: a full bag ----

func _check_full() -> void:
	await _new_game()
	for flag in ["boss_1", "boss_2", "boss_3", "met_chassis_d4", "met_gem_d4", "met_rules_s2", "heard_gem_s2", "item_key_gem"]:
		_profile.set_flag(flag)
	_bag.add(CLIP, "bra_produkt")
	var fill := 0
	for item_id in ["con_kaffe", "con_pizza", "con_energi"]:
		for grade in ["toppklass", "utmarkt", "bra_produkt", "missar_malet", "undvik"]:
			if fill < _game.const_int("INV_SLOTS"):
				_bag.add(item_id, grade)
				fill += 1
	_expect(not _bag.can_add(GIFT, "toppklass"), "the bag is full (%d stacks)" % _bag.stacks.size())
	await _face(CHASSIS, "D4")
	await _tap(&"btn_a")
	var boxes := await _talk_through()
	var full := Loc.text("npc_stationara_chassis_gem_full")
	var want := _series("npc_stationara_chassis_gem_test") + [full, Loc.text("npc_stationara_chassis_gem_kept")]
	_expect(_texts_of(boxes) == want and boxes[-2].speaker == Loc.text("npc_stationara_chassis_name"), "the test still happens; with no room he says so, and the clip stays with him (%s)" % " | ".join(_texts_of(boxes)))
	_expect(_bag.count(CLIP) == 0 and _bag.count(GIFT) == 0 and _profile.has_flag("gem_d4_done") and not _profile.has_flag("got_gem_gift"), "the clip went and nothing came")
	await _frames(30)
	await _tap(&"btn_a")
	boxes = await _talk_through()
	_expect(boxes.size() == 2 and _texts_of(boxes)[1] == full, "a talk still full: one line of his rotation and the same answer, the clip not named again (%s)" % " | ".join(_texts_of(boxes)))
	_bag.take_unit(_bag.stacks.size() - 1)
	await _frames(30)
	await _tap(&"btn_a")
	boxes = await _talk_through()
	_expect(boxes.size() == 2 and _texts_of(boxes)[1] == Loc.text("npc_stationara_chassis_gem_got", {"item": Loc.text("item_psu_platina_name")}), "with room: his line, then the power supply (%s)" % " | ".join(_texts_of(boxes)))
	_expect(_bag.count(GIFT, "toppklass") == 1 and _profile.has_flag("got_gem_gift"), "in the bag at Toppklass")
	await _frames(30)
	await _tap(&"btn_a")
	boxes = await _talk_through()
	_expect(boxes.size() == 1 and _bag.count(GIFT) == 1, "once (%s)" % " | ".join(_texts_of(boxes)))


func _face(npc: String, room_id: String) -> void:
	var tile := _tile_of(room_id, npc)
	await _stand(tile + Vector2i.DOWN, Vector2i.UP, room_id)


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
