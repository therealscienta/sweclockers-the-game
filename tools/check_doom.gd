# res://tools/check_doom.gd
extends SceneTree
## Headless check of the Doom quest, "Kan den köra Doom?" (docs/GDD-tech.md section 21, "The Doom quest"). Run:
##   godot --headless --fixed-fps 60 --path . --script res://tools/check_doom.gd   (`-- data`, `find`, `full`, `ask` or `bag` runs one part)
## `data`: Kylskåpet in items.csv (a key item that runs Doom and nothing else) with its icon, its pickup on the map at the closed
## gate of the Modifikationer stub road, out of reach until boss 2 and the rank Entusiast have opened the road to Kylning, the quest, its
## three steps, the errand, the reward (the cooler Kompressorkylare VapoKyl) and every text key. `find`: the real `Main` with real key presses: the step onto the fridge says the modder's
## note and what was taken, puts it on the key list, sets `item_key_kylskap` and opens the quest with the find ticked; Buggjägaren's first
## talk is his intro, the next one runs Doom on it (the report, before any suggestion), the payout box pays the errand once, the
## quest is done and he gives his cooler at Toppklass; after that his rotation is back. `full`: with no room in the bag the cooler
## waits, and the next talk with room gives it. `ask`: a new game: his second talk is the Doom suggestion, which opens the quest with
## the talk ticked and the find open, and his rotation then carries the hint. `bag`: the fridge's row in the bag, its card, and A:
## not while the Moderator chases, Nej keeps the bag, and Ja shuts it and starts fridge Doom (docs/GDD-tech.md section 36), which
## switched off hands the player back with the fridge, HP and Likes as before. Each part ends with a mark, and a part that stops early fails the run.
## Prints "DOOM CHECK PASS" (exit 0), or every failure (exit 1). The check uses its own save file and never touches the player's. A
## `--script` run compiles before the autoloads exist, so everything that uses one is met at run time (`load`, `get_node`).

const PARTS: Array[String] = ["data", "find", "full", "ask", "bag"]
const SAVE_PATH := "user://check_doom.json"
const KEY := "key_kylskap"
const ITEM_FLAG := "item_key_kylskap"
const PICKUP := "p29"
const PICKUP_TILE := Vector2i(80, 12)
const STUB_GATE: Array[Vector2i] = [Vector2i(80, 11), Vector2i(81, 11)]
const NPC := "joke_s4"
const GIFT := "cool_vapokyl"
const GIFT_FLAG := "got_doom_gift"
const TEXTS: Array[String] = [
	"item_key_kylskap_name", "item_key_kylskap_desc", "item_effect_doom_runs", "item_key_kylskap_found_1", "item_key_kylskap_found_2",
	"item_key_kylskap_ask", "item_key_kylskap_chase", "quest_doom_title", "quest_doom_talk", "quest_doom_find", "quest_doom_show", "npc_hub_bugs_doom_wait",
	"npc_hub_bugs_doom_after_1", "npc_hub_bugs_doom_after_2", "npc_kylning_over_doom", "item_cool_vapokyl_name", "item_cool_vapokyl_desc",
	"npc_hub_bugs_doom_thanks_1", "npc_hub_bugs_doom_thanks_2", "npc_hub_bugs_doom_gift_got", "npc_hub_bugs_doom_gift_full",
]
## The atoms the gates of the map have met at the steps of the unlock graph that matter here (docs/WORLD-1.0.md section 6).
const BEFORE_KYLNING: Array[String] = ["rank:GATE_RANK_STATIONARA", "boss:1", "flag:crysis_open", "boss:2", "item:key_turbostol"]
const ALL_MET: Array[String] = ["rank:GATE_RANK_STATIONARA", "boss:1", "flag:crysis_open", "boss:2", "item:key_turbostol", "rank:GATE_RANK_KYLNING", "boss:3"]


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
var _rooms: Dictionary = {}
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
	_rooms = (load("res://scripts/modes/room_data.gd") as GDScript).load_all()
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
	if "find" in wanted:
		await _check_find()
		_marks.append("find")
	if "full" in wanted:
		await _check_full()
		_marks.append("full")
	if "ask" in wanted:
		await _check_ask()
		_marks.append("ask")
	if "bag" in wanted:
		await _check_bag()
		_marks.append("bag")
	if _main != null:
		_main.queue_free()
		await _frames(2)
	_remove_saves()
	if _marks != wanted:
		_failures.append("a part ended early (marks: %s)" % ", ".join(_marks))
	if _failures.is_empty():
		print("DOOM CHECK PASS (%d checks)" % _checks)
		quit(0)
	else:
		for f in _failures:
			printerr("DOOM CHECK FAIL: ", f)
		quit(1)


func _expect(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(what)


# ---- part 1: the data ----

func _check_data() -> void:
	var row: Dictionary = _items.get_item(KEY)
	_expect(_items.is_key(KEY) and row.get("award") == "toppklass" and row.get("source") == "pickup", "Kylskåpet is a Toppklass key item found on the ground (%s)" % str(row))
	_expect(_items.effects(KEY) == {"doom": "runs"} and _items.effect_lines(KEY, "toppklass") == [Loc.text("item_effect_doom_runs")], "it runs Doom and does nothing else (%s)" % str(_items.effect_lines(KEY, "toppklass")))
	for key in TEXTS:
		_expect(Loc.has(key), "text key %s exists" % key)
	for prefix in ["npc_hub_bugs_doom_ask", "npc_hub_bugs_doom_report"]:
		_expect(Loc.series(prefix).size() == 4, "%s is four boxes (%d)" % [prefix, Loc.series(prefix).size()])
	_expect(Loc.series("item_key_kylskap_found").size() == 2, "the find is two boxes before the pickup line")
	var icon := load("res://assets/items/spr_item_key_kylskap_icon.png") as Texture2D
	_expect(icon != null and icon.get_size() == Vector2(16, 16), "its icon is 16x16 (%s)" % (str(icon.get_size()) if icon != null else "missing"))
	_expect(CsvTable.rows("res://data/assets.csv").any(func(asset: Dictionary) -> bool: return asset.id == KEY and asset.type == "item"), "data/assets.csv has its row")
	for listing in CsvTable.rows("res://data/listings.csv"):
		_expect(listing.item_id != KEY and listing.item_id != GIFT, "listing %s sells neither it nor the reward" % listing.id)

	# The reward: the best cooler there is, from no shop.
	var gift: Dictionary = _items.get_item(GIFT)
	_expect(_items.is_gear(GIFT) and _items.effects(GIFT).get("slot") == "cooler" and gift.get("award") == "toppklass" and gift.get("rarity") == "unique" and gift.get("source") == "gift:doom_s4", "the reward is a unique Toppklass cooler that only the quest gives (%s)" % str(gift))
	var gift_def := roundi(_items.effect_value(_items.effects(GIFT).def) * _items.power("toppklass"))
	var best_def := 0
	for item in CsvTable.rows("res://data/items.csv"):
		if item.id != GIFT and _items.is_gear(item.id) and _items.effects(item.id).get("slot") == "cooler":
			best_def = maxi(best_def, roundi(_items.effect_value(_items.effects(item.id).def) * _items.power("toppklass")))
	_expect(gift_def > best_def, "and it guards better than any other cooler at its best grade (%d against %d)" % [gift_def, best_def])
	_expect(_items.effect_lines(GIFT, "toppklass").has(Loc.text("item_effect_def", {"n": gift_def})), "its card says Försvar +%d (%s)" % [gift_def, str(_items.effect_lines(GIFT, "toppklass"))])
	var gift_icon := load("res://assets/items/spr_item_cool_vapokyl_icon.png") as Texture2D
	_expect(gift_icon != null and gift_icon.get_size() == Vector2(16, 16), "its icon is 16x16")
	_expect(CsvTable.rows("res://data/assets.csv").any(func(asset: Dictionary) -> bool: return asset.id == GIFT and asset.type == "item"), "data/assets.csv has the reward's row")
	_expect(Loc.series("npc_hub_bugs_doom_thanks").size() == 2, "his thanks are two boxes")

	# One pickup, on the road in front of the stub's closed gate.
	var pickups := CsvTable.rows("res://data/pickups.csv").filter(func(pickup: Dictionary) -> bool: return pickup.item_id == KEY)
	_expect(pickups.size() == 1 and pickups[0].id == PICKUP and pickups[0].room == "MAP" and Vector2i(int(pickups[0].col), int(pickups[0].row)) == PICKUP_TILE and pickups[0]["class"] == "key", "one pickup, %s on the map at %s (%s)" % [PICKUP, PICKUP_TILE, str(pickups)])
	var map: RefCounted = _rooms["MAP"]
	_expect(map.glyph(PICKUP_TILE) == "I" and map.pickups.has(PICKUP_TILE), "its tile is a pickup tile")
	for gate in STUB_GATE:
		_expect(map.doors.has(gate) and map.doors[gate].kind == "barrier" and map.doors[gate].gate == "locked_road" and map.doors[gate].place == "thread_area_stub_ne", "the tile north of it is the closed gate of Modifikationer (%s)" % str(map.doors.get(gate, {})))
	_expect(map.zone_at(PICKUP_TILE).is_empty(), "no fight waits on the tile")
	# Out of reach until the road to Kylning is open, then reachable.
	_expect(not _reach(BEFORE_KYLNING).has(PICKUP_TILE), "it cannot be reached before boss 2 and Entusiast open the road to Kylning")
	_expect(_reach(BEFORE_KYLNING + ["rank:GATE_RANK_KYLNING"]).has(PICKUP_TILE), "and it can once they have")
	_expect(not _reach(ALL_MET).has(STUB_GATE[0]), "the gate itself never opens")

	# The quest, its steps and the errand.
	var quest := CsvTable.rows("res://data/quests.csv").filter(func(q: Dictionary) -> bool: return q.id == "doom")
	_expect(quest.size() == 1 and quest[0].line == "side" and quest[0].start == "flag:met_doom_s4|flag:%s" % ITEM_FLAG, "the quest doom is a side quest that starts on the suggestion or the find (%s)" % str(quest))
	var steps := CsvTable.rows("res://data/quest_steps.csv").filter(func(s: Dictionary) -> bool: return s.quest == "doom")
	var conds: Array = steps.map(func(s: Dictionary) -> String: return "%s=%s" % [s.step, s.cond])
	_expect(conds == ["talk=flag:met_doom_s4", "find=flag:%s" % ITEM_FLAG, "show=flag:doom_s4_done"], "three steps: the talk, the find and the report (%s)" % str(conds))
	var errand := CsvTable.rows("res://data/errands.csv").filter(func(e: Dictionary) -> bool: return e.id == "doom_s4")
	_expect(errand.size() == 1 and errand[0].flag == "doom_s4_done" and errand[0].likes == "ERRAND_DOOM_LIKES" and errand[0].points == "ERRAND_DOOM_POINTS", "the errand doom_s4 pays on doom_s4_done (%s)" % str(errand))
	_expect(_game.const_int("ERRAND_DOOM_LIKES") > _game.const_int("ERRAND_NEWBIE_LIKES") and _game.const_int("ERRAND_DOOM_POINTS") > _game.const_int("ERRAND_NEWBIE_POINTS"), "it pays more than Nya medlemmen's early errand")


## The map tiles the start can walk to when the gates whose atoms are all in `met` are open (a closed gate of a stub road never is).
## Doors into houses are not walked through: a house has one door and leads nowhere else.
func _reach(met: Array) -> Dictionary:
	var map: RefCounted = _rooms["MAP"]
	var start := Vector2i(-1, -1)
	for y in map.grid.size():
		var x := String(map.grid[y]).find("P")
		if x >= 0:
			start = Vector2i(x, y)
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var at: Vector2i = queue.pop_front()
		for step: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			var to: Vector2i = at + step
			if seen.has(to) or map.glyph(to) == "#" or map.objects.has(to):
				continue
			if map.doors.has(to):
				var door: Dictionary = map.doors[to]
				if door.kind != "barrier" or not Array(String(door.gate).split("+")).all(func(atom: String) -> bool: return atom in met):
					continue
			seen[to] = true
			queue.append(to)
	return seen


# ---- part 2: found first, then shown ----

func _boot() -> void:
	_fresh_game()
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await _frames(3)
	_ow = _main.get_node("ModeHost").get_child(0)
	_bag = _main.get_node("Inventory")
	_trade = _main.get_node("Trade")
	_quests = _main.get_node("Quests")


func _check_find() -> void:
	await _new_game()
	_expect(_quests.status("doom") == &"hidden", "a new game has the quest out of the log")
	await _stand(PICKUP_TILE + Vector2i.DOWN, Vector2i.UP, "MAP")
	await _walk(&"btn_up", PICKUP_TILE)
	var boxes := await _talk_through()
	var want := [Loc.text("item_key_kylskap_found_1"), Loc.text("item_key_kylskap_found_2"), Loc.text("ui_pickup_item", {"item": "Kylskåpet"})]
	_expect(_texts_of(boxes) == want, "the step onto it says the note and what was taken (%s)" % " | ".join(_texts_of(boxes)))
	_expect(boxes.all(func(box: Dictionary) -> bool: return box.speaker == ""), "in the narrator's voice")
	_expect(_bag.count(KEY, "toppklass") == 1 and _bag.keys.size() == 1 and _bag.stacks.is_empty(), "it goes on the key list, at Toppklass")
	_expect(_profile.has_flag(ITEM_FLAG) and _ow._collected.has(PICKUP), "it sets %s and the tile is empty" % ITEM_FLAG)
	_expect(await _until(func() -> bool: return _quests.status("doom") == &"open", 3.0), "the find opens the quest")
	_expect(_quests.is_step_done("doom", "find") and not _quests.is_step_done("doom", "talk") and not _quests.is_step_done("doom", "show"), "with the find ticked and the talk and the report to go")
	await _walk(&"btn_up", PICKUP_TILE + Vector2i.UP)
	boxes = await _talk_through()
	_expect(_ow.tile == PICKUP_TILE and _texts_of(boxes) == [Loc.text("thread_locked_road")], "the gate behind it stays shut (%s)" % " | ".join(_texts_of(boxes)))

	# Buggjägaren: his intro first, then the report, which pays.
	var tile := _tile_of("S4", NPC)
	await _stand(tile + Vector2i.DOWN, Vector2i.UP, "S4")
	await _tap(&"btn_a")
	boxes = await _talk_through()
	_expect(_texts_of(boxes) == _series("npc_hub_bugs_intro"), "his first talk is his intro (%s)" % " | ".join(_texts_of(boxes)))
	await _frames(30)
	var likes: int = _profile.likes
	var points: int = _profile.points
	await _tap(&"btn_a")
	boxes = await _talk_through()
	var paid_likes: int = _game.const_int("ERRAND_DOOM_LIKES")
	var paid_points: int = _game.const_int("ERRAND_DOOM_POINTS")
	var report := _series("npc_hub_bugs_doom_report")
	_expect(_texts_of(boxes).slice(0, report.size()) == report and boxes[0].speaker == Loc.text("npc_hub_bugs_name"), "the next one runs Doom on it, before any suggestion (%s)" % " | ".join(_texts_of(boxes)))
	_expect(_profile.has_flag("doom_s4_done") and _profile.has_flag("met_doom_s4"), "and sets doom_s4_done and met_doom_s4")
	_expect(_texts_of(boxes).slice(report.size()) == [Loc.plural("community_paid", paid_likes, {"points": paid_points})] and boxes[-1].speaker == "", "then, as the talk closes, the payout box (%s)" % " | ".join(_texts_of(boxes).slice(report.size())))
	_expect(_profile.likes == likes + paid_likes and _profile.points == points + paid_points and _profile.has_flag("doom_s4_paid"), "which pays %d Likes and %d Points once (%d, %d)" % [paid_likes, paid_points, _profile.likes - likes, _profile.points - points])
	_expect(await _until(func() -> bool: return _quests.status("doom") == &"done", 3.0), "the quest is done, all three steps")
	_expect(_bag.count(KEY) == 1, "and the player keeps the fridge")
	boxes = await _talk_through()
	_expect(_texts_of(boxes) == _gift_texts() and boxes[0].speaker == Loc.text("npc_hub_bugs_name") and boxes[-1].speaker == "", "then he gives his cooler, and the narrator says what was given (%s)" % " | ".join(_texts_of(boxes)))
	_expect(_bag.count(GIFT, "toppklass") == 1 and _profile.has_flag(GIFT_FLAG), "the VapoKyl is in the bag at Toppklass")
	await _frames(30)
	await _tap(&"btn_a")
	boxes = await _talk_through()
	_expect(boxes.size() == 1 and not _texts_of(boxes).has(Loc.text("npc_hub_bugs_doom_report_1")) and _profile.likes == likes + paid_likes, "a later talk is his rotation and pays nothing (%s)" % " | ".join(_texts_of(boxes)))
	boxes = await _talk_through()
	_expect(boxes.is_empty() and _bag.count(GIFT) == 1, "and gives nothing more (%s)" % " | ".join(_texts_of(boxes)))


# ---- part 3: the reward with a full bag ----

func _check_full() -> void:
	await _new_game()
	_bag.add(KEY, "toppklass")
	_profile.set_flag(ITEM_FLAG)
	_profile.set_flag("met_bugs_s4")
	var fill := 0
	for item_id in ["con_kaffe", "con_pizza", "con_energi"]:
		for grade in ["toppklass", "utmarkt", "bra_produkt", "missar_malet", "undvik"]:
			if fill < _game.const_int("INV_SLOTS"):
				_bag.add(item_id, grade)
				fill += 1
	_expect(not _bag.can_add(GIFT, "toppklass"), "the bag is full (%d stacks)" % _bag.stacks.size())
	var tile := _tile_of("S4", NPC)
	await _stand(tile + Vector2i.DOWN, Vector2i.UP, "S4")
	await _tap(&"btn_a")
	await _talk_through()  # the report and the payout box
	_expect(_profile.has_flag("doom_s4_paid"), "the report is given and paid")
	var boxes := await _talk_through()
	_expect(_texts_of(boxes) == [Loc.text("npc_hub_bugs_doom_gift_full")], "with no room he says the cooler waits (%s)" % " | ".join(_texts_of(boxes)))
	_expect(_bag.count(GIFT) == 0 and not _profile.has_flag(GIFT_FLAG), "and gives nothing")
	_bag.remove("con_kaffe", "toppklass")
	await _frames(30)
	await _tap(&"btn_a")
	await _talk_through()  # his rotation
	boxes = await _talk_through()
	_expect(_texts_of(boxes) == _gift_texts(), "the next talk with room gives it (%s)" % " | ".join(_texts_of(boxes)))
	_expect(_bag.count(GIFT, "toppklass") == 1 and _profile.has_flag(GIFT_FLAG), "once, at Toppklass")


func _gift_texts() -> Array:
	return _series("npc_hub_bugs_doom_thanks") + [Loc.text("npc_hub_bugs_doom_gift_got", {"item": Loc.text("item_cool_vapokyl_name")})]


# ---- part 4: asked first ----

func _check_ask() -> void:
	await _new_game()
	var tile := _tile_of("S4", NPC)
	await _stand(tile + Vector2i.DOWN, Vector2i.UP, "S4")
	await _tap(&"btn_a")
	await _talk_through()
	await _frames(30)
	await _tap(&"btn_a")
	var boxes := await _talk_through()
	_expect(_texts_of(boxes) == _series("npc_hub_bugs_doom_ask"), "his second talk is the Doom suggestion (%s)" % " | ".join(_texts_of(boxes)))
	_expect(_profile.has_flag("met_doom_s4") and not _profile.has_flag("doom_s4_done"), "which sets met_doom_s4")
	_expect(await _until(func() -> bool: return _quests.status("doom") == &"open", 3.0), "and opens the quest")
	_expect(_quests.is_step_done("doom", "talk") and not _quests.is_step_done("doom", "find"), "with the talk ticked and the find open")
	var hint := Loc.text("npc_hub_bugs_doom_wait")
	var heard := 0
	for talk in 8:
		await _frames(30)
		await _tap(&"btn_a")
		boxes = await _talk_through()
		heard += 1 if _texts_of(boxes).has(hint) else 0
		_expect(not _texts_of(boxes).has(Loc.text("npc_hub_bugs_doom_ask_1")), "the suggestion is not repeated")
	_expect(heard >= 2, "his rotation repeats the hint while the item is not found (%d of 8 talks)" % heard)
	_expect(_quests.status("doom") == &"open" and not _profile.has_flag("doom_s4_done"), "talking does not finish the quest")


# ---- part 5: the bag ----

func _check_bag() -> void:
	await _new_game()
	_bag.add(KEY, "toppklass")
	_profile.set_flag(ITEM_FLAG)
	_ow.start("S1", Vector2i(10, 5), Vector2i.UP)
	await _frames(40)
	await _tap(&"btn_b")
	var screen: Node = _trade.screen
	_expect(await _until(func() -> bool: return screen.is_open and screen._waiting and screen._armed, 6.0), "B opens the bag")
	var row := -1
	for i in screen.rows.size():
		if screen.rows[i].label == Loc.text("item_key_kylskap_name"):
			row = i
	_expect(row >= 0, "the fridge has a row under the key items")
	var guard := 0
	while screen.cursor != row and guard < 40:
		await _tap(&"btn_down")
		guard += 1
	var card: String = screen.card_text()
	_expect(card.contains(Loc.text("item_effect_doom_runs")) and card.contains(Loc.text("item_key_kylskap_desc").split("\n")[0]), "its card says it runs Doom and what it is (%s)" % card.replace("\n", " / "))
	var hp: int = _profile.hp
	var likes: int = _profile.likes
	# not while the Moderator chases (the bag holds the overworld, so he stands still for the moment the flag is up)
	_ow.chasing = true
	await _tap(&"btn_a")
	var boxes := await _talk_through()
	_ow.chasing = false
	_expect(_texts_of(boxes) == [Loc.text("item_key_kylskap_chase")], "while the Moderator chases, A says not now (%s)" % " | ".join(_texts_of(boxes)))
	_expect(await _until(func() -> bool: return screen.is_open and screen._waiting, 3.0) and not _encounters.running, "and the bag is back, with nothing started")
	# Nej keeps the bag
	await _tap(&"btn_a")
	_expect(await _answer(1) == Loc.text("item_key_kylskap_ask"), "A asks whether to start Doom")
	_expect(await _until(func() -> bool: return screen.is_open and screen._waiting, 3.0) and not _encounters.running, "Nej keeps the bag open and starts nothing")
	# Ja shuts the bag and starts fridge Doom
	await _tap(&"btn_a")
	await _answer(0)
	_expect(await _until(func() -> bool: return _encounters.running, 3.0) and not screen.is_open, "Ja shuts the bag and starts an encounter")
	_expect(await _until(func() -> bool: return _encounters.mode_node != null and _encounters.mode_node.get("sim") != null and not _encounters._holding_line, 8.0), "fridge Doom runs")
	var mode: Node = _encounters.mode_node
	_expect(mode != null and mode.scene_file_path == "res://scenes/modes/mini_doom.tscn" and mode.page_id == "p1", "on its first page (%s)" % (mode.scene_file_path if mode != null else "none"))
	# switched off from its own pause box, the player is back on the overworld
	await _press(&"btn_pause")
	await _answer(1)
	_expect(await _until(func() -> bool: return not _encounters.running, 8.0), "Stäng av kylskåpet ends it")
	await _frames(3)
	_expect(_bag.count(KEY) == 1 and _profile.hp == hp and _profile.likes == likes and not _ow.locked and not screen.is_open, "back on the overworld with the fridge, HP and Likes as before, the bag shut")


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
func _talk_through(wait := 1.0) -> Array[Dictionary]:
	var seen: Array[Dictionary] = []
	var box: DialogueBox = _dialogue._box
	await _until(func() -> bool: return _dialogue.active, wait)
	var until := _clock.seconds + 60.0
	while _dialogue.active and _clock.seconds < until:
		match box.state:
			DialogueBox.State.TYPING:
				await _press(&"btn_a")
			DialogueBox.State.WAIT:
				seen.append({"speaker": box.get_node("%Name").text if box.get_node("%Tab").visible else "", "text": box.get_node("%Text").text})
				await _press(&"btn_a")
			_:
				await process_frame
	return seen


## Answers the open question with option `index` (A types it out, down moves the cursor, A picks) and returns the question's text.
func _answer(index: int) -> String:
	var box: DialogueBox = _dialogue._box
	await _until(func() -> bool: return _dialogue.active, 2.0)
	var guard := 0
	while box.state != DialogueBox.State.CHOOSING and guard < 30:
		await _press(&"btn_a")
		guard += 1
	var text: String = box.get_node("%Text").text
	for i in index:
		await _press(&"btn_down")
	await _press(&"btn_a")
	await _frames(2)
	return text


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
