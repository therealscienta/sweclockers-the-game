extends SceneTree
## Headless S9 check: the bag and the markets. Run:
##   godot --headless --fixed-fps 60 --path . --script res://tools/check_s9.gd
## Part 1 checks the data against docs/GDD-items.md and docs/GDD-systems.md section 7: items.csv and listings.csv against
## their text keys, the price bands against MIN_BUY_RATIO and SELL_RATE (no buy-and-sell loop pays), the pickups, the
## annonstavlor and deal posts of data/objects.csv. Part 2 runs the rules on the real `Inventory` and `Market` nodes of
## `Main`: the 12 stacks, gear and the cable, use, the cycle (8 annonser, two per item, one cheap scam in cycle 1, the Crysis
## pair), the threads (each shop's own posts, one bargain and one fake sale a cycle), buying a legit, a scam and a bot annons
## (the scam penalises), the Garantibevis, haggling, selling, the Returkvitto, the Daily find, and the save (an old save's
## posts that no longer fit their templates are dropped and draw a new cycle). Part 3 plays the real overworld with real key presses: a pickup into the bag and one that
## stays when the bag is full, the Marknad rules popup, an annonstavla (buy, haggle), the sell spot, the five deal threads,
## Grindvakten's gate, the bag screen (equip, use) and a battle's items. Part 6 is Överklockaren's Voltpryl: its row and card,
## the offer after every talk, a sale, the Likes, a poor player, a full bag, and the free sample after the K2 help post.
## The checks use their own save file (user://check_s9.json) and never touch the player's.
## Prints "S9 CHECK PASS" (exit 0), or every failure (exit 1). Waits count game seconds, so --fixed-fps is optional.

## Sums the process delta; without --fixed-fps a headless frame is not 1/60 s.
class Clock extends Node:
	var seconds := 0.0

	func _process(delta: float) -> void:
		seconds += delta


const SAVE_PATH := "user://check_s9.json"
const GRADES: Array[String] = ["toppklass", "utmarkt", "bra_produkt", "missar_malet", "undvik"]
const RETAILERS: Array[String] = ["unet", "webhallon", "eljatten", "inkomplett", "netoffnet"]
const SLOTS: Array[String] = ["chip", "cooler", "psu"]
const FLAGS: Array[String] = ["legit", "bargain", "scam", "bot", "hype"]
const ARCHETYPES: Array[String] = ["veteran", "lowstar", "fakefive", "botacct", "clerk"]
const TYPES: Array[String] = ["consumable", "gear", "key", "collectible"]

var _failures: PackedStringArray = []
var _clock := Clock.new()
var _game: Node
var _profile: Node
var _save: Node
var _dialogue: Node
var _encounters: Node
var _items: GDScript  # Items, Inventory, Market and Trade use the autoloads: loaded at run time, never named here
var _main: Node
var _ow: Node
var _bag: Node
var _market: Node
var _trade: Node
var _session: Node
var _rooms: Dictionary = {}
var _played := false
var _rows_checked := false  ## the row layout part ran to its end


func _initialize() -> void:
	root.add_child(_clock)
	await process_frame  # autoload _ready() has run after the first frame
	TranslationServer.set_locale("sv")
	_game = root.get_node("Game")
	_profile = root.get_node("Profile")
	_save = root.get_node("Save")
	_dialogue = root.get_node("Dialogue")
	_encounters = root.get_node("EncounterManager")
	_save.path = SAVE_PATH
	_items = load("res://scripts/items.gd")
	_cleanup()
	_check_data()
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await _frames(3)
	_ow = _main.get_node("ModeHost").get_child(0)
	_bag = _main.get_node("Inventory")
	_market = _main.get_node("Market")
	_trade = _main.get_node("Trade")
	_session = _main.get_node("Session")
	_rooms = (load("res://scripts/modes/room_data.gd") as GDScript).load_all()
	_check_inventory()
	_check_market_cycle()
	_check_market_trading()
	_check_save()
	await _check_play()
	_expect(_played, "the overworld part ran to the end")
	await _check_card_layout()
	_check_price_lengths()
	_check_strip_layout()
	await _check_row_layout()
	_expect(_rows_checked, "the row layout part ran to the end")
	await _check_review_d()
	await _check_volt()
	_main.queue_free()
	await _frames(2)
	_cleanup()
	if _failures.is_empty():
		print("S9 CHECK PASS")
		quit(0)
	else:
		for f in _failures:
			printerr("S9 CHECK FAIL: ", f)
		quit(1)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)


# ---- part 1: data and text ----

func _check_data() -> void:
	var g := _game
	_expect(g.const_int("B_DROPS_ENABLED") == 1, "battle drops are on since S9")
	_expect(g.const_int("INV_SLOTS") == 12 and g.const_int("STACK_MAX") == 9, "the bag is 12 stacks of 9")
	_expect(g.const_int("MARKET_BOARDS") == 4 and g.const_int("MARKET_LISTINGS_PER_CYCLE") == 8, "Marknad has 4 boards and 8 annonser a cycle")
	_expect(g.const_float("SELL_RATE") + g.const_float("PERK_ENTUSIAST_SELL_BONUS") < g.const_float("MIN_BUY_RATIO"), "selling at the best rate stays below the lowest buy ratio")

	var items := CsvTable.rows("res://data/items.csv")
	var item_ids: Dictionary = {}
	for row in items:
		var id: String = row.id
		item_ids[id] = row
		_expect(Loc.has("item_%s_name" % id) and Loc.has("item_%s_desc" % id), "%s: name and description exist" % id)
		_expect(row.type in TYPES, "%s: type %s is known" % [id, row.type])
		_expect(row.award in GRADES, "%s: award %s is a grade" % [id, row.award])
		_expect(int(row.fair_value_likes) > 0 or id in ["key_returkvitto", "key_turbostol"], "%s: fair value is above zero (only the free Returkvitto and the Turbostolen, a gift, have none)" % id)
		for line: String in _items.effect_lines(id, row.award):
			_expect(not line.begins_with("item_effect_"), "%s: effect line resolves (%s)" % [id, line])
		var fx: Dictionary = _items.effects(id)
		if row.type == "gear":
			_expect(fx.get("slot", "") in SLOTS and (fx.has("atk") or fx.has("def") or fx.has("hp")), "%s: gear names a slot and a stat" % id)
		if row.type == "consumable":
			_expect(fx.has("heal") or fx.has("repel") or fx.has("cure") or fx.has("focus") or fx.has("clear_copies") or fx.has("volt"), "%s: a consumable has an effect (%s)" % [id, row.effect])
	for grade in GRADES:
		_expect(_items.power(grade) > 0.0 and _items.price_mult(grade) > 0.0 and Loc.has(_items.NAME_KEYS[grade]), "grade %s has a power, a price and a name" % grade)

	var sellers := CsvTable.rows("res://data/sellers.csv")
	var archetypes: Dictionary = {}
	for row in sellers:
		archetypes[row.archetype] = true
	var min_buy: float = g.const_float("MIN_BUY_RATIO")
	var stock: Dictionary = {}
	for retailer in RETAILERS:
		stock[retailer] = {"staples": 0, "others": 0}
	var marknad := 0
	var scams_cheap := 0
	var templates: Dictionary = {}
	var shop_of: Dictionary = {}  # item id -> the one retailer that sells it
	for row in CsvTable.rows("res://data/listings.csv"):
		var id: String = row.id
		templates[id] = row
		_expect(Loc.has("listing_%s_title" % id.to_lower()) and Loc.has("listing_%s_desc" % id.to_lower()), "%s: title and description exist" % id)
		_expect(item_ids.has(row.item_id), "%s: item %s exists" % [id, row.item_id])
		_expect(row.flag in FLAGS and row.seller_archetype in ARCHETYPES, "%s: flag and seller archetype are known" % id)
		_expect(row.seller_archetype == "clerk" or archetypes.has(row.seller_archetype), "%s: sellers.csv has a %s" % [id, row.seller_archetype])
		_expect((row.flag == "scam") == (row.hidden_award == "undvik") and (row.flag == "bot") == (row.hidden_award == "none"), "%s: the hidden award follows the flag (%s, %s)" % [id, row.flag, row.hidden_award])
		_expect(row.flag != "hype" or row.hidden_award == item_ids[row.item_id].award, "%s: a fake sale delivers the item as shown (%s)" % [id, row.hidden_award])
		_expect((row.flag == "bot") == (row.seller_archetype == "botacct"), "%s: bots are the bot accounts" % id)
		var lo := float(row.price_multiplier_min)
		var hi := float(row.price_multiplier_max)
		_expect(lo <= hi and lo > 0.0, "%s: the price band is a band" % id)
		if row.venue == "marknad":
			marknad += 1
			_expect(row.seller_archetype != "clerk", "%s: Marknad is sold by members" % id)
			_expect(row.flag != "hype", "%s: a fake sale is a shop's, never a member's" % id)
			if row.flag == "scam":
				var top: int = roundi(_items.fair(row.item_id, item_ids[row.item_id].award) * hi)
				scams_cheap += 1 if top <= g.const_int("MARKET_FIRST_SCAM_MAX_ASK") else 0
		else:
			# The shops sell only their own new goods (Dennis, 24 Oct): no member, no bot, no scam in Fyndtrådar.
			_expect(row.venue in RETAILERS and row.seller_archetype == "clerk", "%s: a retailer post is its clerk's" % id)
			_expect(row.flag in ["legit", "bargain", "hype"], "%s: a shop posts legit goods, a bargain or a fake sale, never a bot or a scam (%s)" % [id, row.flag])
			if row.venue in RETAILERS:
				var staple: bool = row.flag == "legit" and is_equal_approx(lo, 1.0) and is_equal_approx(hi, 1.0)
				stock[row.venue]["staples" if staple else "others"] += 1
				stock[row.venue][row.flag] = int(stock[row.venue].get(row.flag, 0)) + 1
				_expect(row.venue != "unet" or row.flag != "hype", "%s: Unet never posts a fake sale" % id)
				# Each shop has its speciality: an item is sold by one shop, and items.csv names it (staple:<shop> or deal:<shop>).
				_expect(shop_of.get(row.item_id, row.venue) == row.venue, "%s: %s is sold by %s only, not also by %s" % [id, row.item_id, shop_of.get(row.item_id, ""), row.venue])
				shop_of[row.item_id] = row.venue
				var source: PackedStringArray = String(item_ids[row.item_id].source).split(";")
				_expect(source.has("staple:" + row.venue) if staple else (source.has("deal:" + row.venue) or source.has("staple:" + row.venue)), "%s: items.csv names %s as the shop of %s (%s)" % [id, row.venue, row.item_id, item_ids[row.item_id].source])
			if row.flag == "hype":
				_expect(lo >= g.const_float("ASK_HYPE_MIN") - 0.0001 and hi <= g.const_float("ASK_HYPE_MAX") + 0.0001, "%s: a fake sale asks ASK_HYPE_MIN to ASK_HYPE_MAX of fair (%.2f to %.2f)" % [id, lo, hi])
		# No buy-and-sell loop: the lowest price a player can pay for the shown grade stays above what a member offers.
		if row.flag == "legit" or row.flag == "bargain":
			var discount := 0.95 if row.venue == "marknad" else 1.0
			if row.venue == "marknad" and row.flag == "legit":
				discount *= 0.85  # the biggest haggle
			_expect(lo * discount >= min_buy - 0.0001, "%s: the cheapest price %.3f of fair is not under MIN_BUY_RATIO %.2f" % [id, lo * discount, min_buy])
	_expect(marknad >= 20, "Marknad has a pool of annonser to draw from (%d)" % marknad)
	_expect(scams_cheap >= 1, "a cheap scam exists for cycle 1")
	var bargains := 0
	var hypes := 0
	for retailer in RETAILERS:
		_expect(stock[retailer].staples >= 1, "%s has a staple" % retailer)
		_expect(stock[retailer].staples + stock[retailer].others >= 3, "%s has posts to draw from" % retailer)
		bargains += int(stock[retailer].get("bargain", 0))
		hypes += int(stock[retailer].get("hype", 0))
	_expect(bargains >= 2 and hypes >= 2, "the cycle's one bargain and one fake sale have shops to land in (%d, %d)" % [bargains, hypes])
	for item_id in item_ids:
		for part in String(item_ids[item_id].get("source", "")).split(";"):
			if part.begins_with("staple:") or part.begins_with("deal:"):
				_expect(shop_of.get(item_id, "") == part.get_slice(":", 1), "%s: items.csv says %s sells it, and listings.csv agrees (%s)" % [item_id, part, shop_of.get(item_id, "nobody")])
	_expect(templates.has("M01"), "the Monsterkortet annons M01 exists")

	var pickups := CsvTable.rows("res://data/pickups.csv")
	for row in pickups:
		_expect(item_ids.has(row.item_id), "pickup %s: item %s exists" % [row.id, row.item_id])
		_expect(row.get("class", "") == item_ids.get(row.item_id, {}).get("type", "?"), "pickup %s: class %s matches the item type" % [row.id, row.get("class", "")])

	var boards := 0
	var sells := 0
	var deals: Array[String] = []
	for row in CsvTable.rows("res://data/objects.csv"):
		boards += 1 if row.kind == "annons" else 0
		sells += 1 if row.kind == "sell" else 0
		if row.kind == "deal":
			deals.append(row.id.trim_prefix("deal_"))
	deals.sort()
	var wanted := RETAILERS.duplicate()
	wanted.sort()
	_expect(boards == g.const_int("MARKET_BOARDS") and sells == 1, "four annonstavlor and one sell spot on the map (%d, %d)" % [boards, sells])
	_expect(deals == wanted, "one deal post for each of the five retailers (%s)" % str(deals))
	for key in ["trade_use_heal", "trade_use_repel", "trade_nocable", "trade_nocable_note", "trade_receipt_covers_one", "trade_receipt_covers_other", "trade_sell_bid", "trade_grind_wait_1", "trade_grind_wait_3"]:
		_expect(Loc.has(key), "text key %s exists" % key)


# ---- part 2: the rules on the real nodes ----

func _fresh_game() -> void:
	_profile.new_game()
	_save.new_game()
	_encounters.repel_steps = 0
	_profile.likes = 1000


func _check_inventory() -> void:
	var bag := _bag
	var p := _profile
	_fresh_game()
	_expect(bag.stacks.is_empty() and bag.keys.is_empty() and bag.equipment.is_empty(), "a new game starts with an empty bag")
	_expect(p.gear == {"hp": 0, "atk": 0, "def": 0}, "and no gear bonus")

	# Stacks: 9 to a stack, 12 stacks, key items outside them.
	_expect(bag.add("con_kaffe", "bra_produkt", 9) == 9 and bag.stacks.size() == 1, "nine coffees are one stack")
	_expect(bag.add("con_kaffe", "bra_produkt", 1) == 1 and bag.stacks.size() == 2 and bag.count("con_kaffe") == 10, "the tenth starts a second stack")
	_expect(bag.add("con_kaffe", "toppklass", 1) == 1 and bag.stacks.size() == 3, "another grade is its own stack")
	var fillers: Array[String] = []
	for id: String in _items.table():
		if _items.type_of(id) == "consumable" and id != "con_kaffe":
			fillers.append(id)
	for id in fillers:
		if bag.stacks.size() < 12:
			bag.add(id, "bra_produkt", 1)
	var n := 0
	while bag.stacks.size() < 12:
		bag.add("col_flakt" if n % 2 == 0 else "col_diskett", "toppklass" if n < 2 else GRADES[n % GRADES.size()], 1)
		n += 1
		if n > 40:
			break
	_expect(bag.stacks.size() == 12 and bag.stacks_used() == bag.capacity(), "the bag fills to 12 stacks (%d)" % bag.stacks.size())
	_expect(not bag.can_add("gear_does_not_exist", "bra_produkt") and bag.add("chip_quadcore", "bra_produkt", 1) == 0, "a full bag takes no new stack and an unknown item never")
	_expect(bag.can_add("con_kaffe", "bra_produkt") and bag.add("con_kaffe", "bra_produkt", 1) == 1, "but a stack with room still takes more")
	_expect(bag.add("key_kabel", "bra_produkt") == 1 and bag.keys.size() == 1 and bag.stacks.size() == 12, "a key item goes on the key list, not into a stack, even in a full bag")
	_expect(bag.has_cable() and bag.count("key_kabel") == 1, "a held Strömkabel is seen")
	bag.remove("key_kabel", "", 1)
	_expect(not bag.has_cable() and bag.keys.is_empty(), "and gone when removed")
	_fresh_game()

	# Gear: effect x grade power, rounded per item; the cable.
	for slot_item in [["chip_quadcore", "toppklass"], ["cool_orkan", "bra_produkt"], ["psu_stabil", "utmarkt"]]:
		_expect(bag.add(slot_item[0], slot_item[1], 1) == 1, "%s goes in the bag" % slot_item[0])
	var expect_bonus := {"hp": 0, "atk": 0, "def": 0}
	for i in range(bag.stacks.size() - 1, -1, -1):
		var item: String = bag.stacks[i].item_id
		var grade: String = bag.stacks[i].grade
		var fx: Dictionary = _items.effects(item)
		_expect(bag.equip(i).ok, "%s is put on" % item)
		for stat in expect_bonus:
			if fx.has(stat):
				expect_bonus[stat] += roundi(_items.effect_value(fx[stat]) * _items.power(grade))
	_expect(bag.stacks.is_empty() and bag.equipment.size() == 3, "three slots are worn and the stacks are gone")
	_expect(bag.gear_bonus() == expect_bonus and p.gear == expect_bonus, "the gear bonus is effect x grade power and Profile has it (%s)" % str(p.gear))
	var atk_before: int = p.atk
	_expect(bag.equipment_ids().size() == 3 and bag.equipment_ids().chip == "chip_quadcore", "the battle sees the worn ids")
	# A better piece in a slot sends the old one back to the bag.
	bag.add("chip_quadcore", "undvik", 1)
	_expect(bag.equip(bag.stacks.size() - 1).ok and bag.equipment.chip.grade == "undvik" and bag.count("chip_quadcore", "toppklass") == 1, "a new chip replaces the old one, which goes back to the bag")
	_expect(p.atk < atk_before, "and an Undvik chip is a worse bonus than a Toppklass one (%d)" % p.atk)
	_expect(bag.unequip("chip").ok and bag.count("chip_quadcore", "undvik") == 1 and not bag.equipment.has("chip"), "a piece comes off into the bag")
	_expect(not bag.unequip("chip").ok, "an empty slot has nothing to take off")
	# A swap in a full bag: the unit leaves its stack first, so a one-unit stack frees the place for the old piece.
	_fresh_game()
	bag.add("chip_quadcore", "bra_produkt", 1)
	bag.equip(0)
	var g := 0
	while bag.stacks.size() < 11:
		bag.add(fillers[g % fillers.size()], GRADES[(g / fillers.size()) % 5], 1)
		g += 1
	bag.add("chip_amdo", "bra_produkt", 1)
	_expect(bag.stacks.size() == 12, "the bag is full for the swap test (%d)" % bag.stacks.size())
	_expect(bag.equip(11).ok and bag.equipment.chip.item_id == "chip_amdo" and bag.count("chip_quadcore") == 1 and bag.stacks.size() == 12, "a swap in a full bag works when the new piece frees its stack")
	bag.add("chip_intal", "bra_produkt", 2)
	var two_unit := -1
	for i in bag.stacks.size():
		if bag.stacks[i].item_id == "chip_intal":
			two_unit = i
	_expect(bag.stacks.size() == 12 or two_unit == -1, "the bag is still full")
	if two_unit >= 0:
		var worn_before: String = bag.equipment.chip.item_id
		_expect(not bag.equip(two_unit).ok and bag.equipment.chip.item_id == worn_before and bag.count("chip_intal") == 2, "a swap that has nowhere to put the old piece changes nothing")
	# A full bag keeps a piece worn rather than losing it.
	var blocked: Dictionary = bag.unequip("chip")
	_expect(not blocked.ok and blocked.reason == "full" and bag.equipment.has("chip"), "a full bag refuses to take a piece off, which stays worn")
	_fresh_game()

	# The cable: Inkomplett gear runs at CABLE_PENALTY until a Strömkabel is held.
	bag.add("chip_quadcore", "bra_produkt", 1, {"nocable": true})
	bag.add("chip_quadcore", "bra_produkt", 1)
	_expect(bag.stacks.size() == 2 and bag.stacks[0].get("nocable", false) and not bag.stacks[1].get("nocable", false), "cableless gear is its own stack")
	bag.remove("chip_quadcore", "bra_produkt", 1)
	for i in bag.stacks.size():
		if not bag.stacks[i].get("nocable", false):
			bag.stacks.remove_at(i)
			break
	var full_atk := roundi(_items.effect_value(_items.effects("chip_quadcore").atk) * _items.power("bra_produkt"))
	bag.equip(0)
	var cut_atk := roundi(_items.effect_value(_items.effects("chip_quadcore").atk) * _items.power("bra_produkt") * _game.const_float("CABLE_PENALTY"))
	_expect(p.gear.atk == cut_atk and cut_atk < full_atk, "without a cable the chip gives %d, not %d (%d)" % [cut_atk, full_atk, p.gear.atk])
	bag.add("key_kabel", "bra_produkt")
	_expect(p.gear.atk == full_atk, "with a Strömkabel it gives the full %d (%d)" % [full_atk, p.gear.atk])
	bag.remove("key_kabel", "", 1)
	_expect(p.gear.atk == cut_atk, "and the cable going again takes it back")
	_fresh_game()

	# Using a consumable outside a battle.
	bag.add("con_kaffe", "bra_produkt", 2)
	bag.add("con_ignorelista", "bra_produkt", 1)
	p.hp = p.max_hp
	_expect(bag.use(0).reason == "hp_full" and bag.count("con_kaffe") == 2, "a heal at full HP is refused and kept")
	p.set_hp(5)
	var healed: Dictionary = bag.use(0)
	var small := roundi(_game.const_float("HEAL_SMALL") * _items.power("bra_produkt"))
	_expect(healed.ok and p.hp == mini(5 + small, p.max_hp) and bag.count("con_kaffe") == 1, "a coffee heals HEAL_SMALL and is used up (%s, hp %d)" % [str(healed), p.hp])
	var repel_index := -1
	for i in bag.stacks.size():
		if bag.stacks[i].item_id == "con_ignorelista":
			repel_index = i
	var repelled: Dictionary = bag.use(repel_index)
	_expect(repelled.ok and _encounters.repel_steps == _game.const_int("REPEL_STEPS") and repelled.steps == _game.const_int("REPEL_STEPS"), "an Ignoreringslista starts REPEL_STEPS of Repel")
	_expect(not bag.use(99).ok, "a bad index uses nothing")
	_encounters.repel_steps = 0
	# The battle is handed a copy.
	var seen: Array = bag.battle_stacks()
	seen[0]["qty"] = 0
	_expect(bag.stacks[0].qty == 1, "the battle's list is a copy")
	# What an encounter reports.
	bag.apply_result([{"item_id": "con_pizza", "grade": "bra_produkt", "qty": 2}], [{"item_id": "con_kaffe", "grade": "bra_produkt", "qty": 1}])
	_expect(bag.count("con_pizza") == 2 and bag.count("con_kaffe") == 0, "used and won items change the bag")
	bag.apply_result([], [{"item_id": "con_pizza", "grade": "bra_produkt", "qty": 5}])
	_expect(bag.count("con_pizza") == 0, "losing more than there is empties it")
	# The save: what is saved comes back, and a hand-edited file breaks no rule.
	bag.add("key_garantibevis", "bra_produkt")
	bag.add("chip_amdo", "utmarkt", 1)
	bag.equip(bag.stacks.size() - 1)
	var before_stacks: Array = bag.stacks.duplicate(true)
	var before_keys: Array = bag.keys.duplicate(true)
	var before_equipment: Dictionary = bag.equipment.duplicate(true)
	var saved_stacks: Variant = JSON.parse_string(JSON.stringify(bag._collect_stacks()))
	var saved_equipment: Variant = JSON.parse_string(JSON.stringify(bag._collect_equipment()))
	bag.reset()
	_expect(bag.stacks.is_empty() and bag.equipment.is_empty() and p.gear.atk == 0, "reset empties the bag and the gear bonus")
	bag._apply_stacks(saved_stacks)
	bag._apply_equipment(saved_equipment)
	_expect(_same_list(bag.stacks, before_stacks) and _same_list(bag.keys, before_keys) and str(bag.equipment) == str(before_equipment), "the bag and the worn gear come back from the save")
	_expect(p.gear.atk > 0, "and the gear bonus with them")
	var hostile := {"stacks": [{"item_id": "nope", "grade": "bra_produkt", "qty": 3}, {"item_id": "con_kaffe", "grade": "bra_produkt", "qty": 99}, {"item_id": "con_kaffe", "grade": "gold", "qty": 1}, {"item_id": "con_pizza", "grade": "bra_produkt", "qty": -4}, 7, "x"], "keys": [{"item_id": "con_kaffe", "grade": "bra_produkt", "qty": 1}]}
	for i in 20:
		hostile.stacks.append({"item_id": "con_energi" if i % 2 == 0 else "con_omstart", "grade": GRADES[i % 5], "qty": 1})
	bag._apply_stacks(hostile)
	_expect(bag.stacks.size() <= 12 and bag.stacks[0].qty <= 9 and bag.keys.is_empty(), "a hand-edited bag keeps the rules: no unknown items, qty clamped, at most 12 stacks (%d)" % bag.stacks.size())
	bag._apply_equipment({"chip": {"item_id": "psu_stabil", "grade": "toppklass"}, "psu": 5, "cooler": {"item_id": "nope", "grade": "bra_produkt"}})
	_expect(bag.equipment.is_empty(), "a piece in the wrong slot or an unknown one is not worn")
	bag._apply_stacks(null)
	bag._apply_equipment(null)
	_expect(bag.stacks.is_empty() and bag.equipment.is_empty(), "a missing section is an empty bag")
	_fresh_game()


func _same_list(a: Array, b: Array) -> bool:
	return JSON.stringify(a) == JSON.stringify(b)


func _check_market_cycle() -> void:
	var m := _market
	var p := _profile
	var bag := _bag
	_fresh_game()
	_expect(m.cycle == 0 and m.is_due() and m.listings.is_empty(), "before the first visit there is no cycle and one is due")
	m.rng.seed = 1
	_expect(m.refresh_if_due() and m.cycle == 1 and not m.is_due(), "the first visit starts cycle 1, and none is due after it")
	_expect(not m.refresh_if_due(), "and a second look draws nothing new")

	var by_item_max := 0
	var scam_cheap_seen := 0
	for seed_value in range(1, 61):
		_fresh_game()
		m.rng.seed = seed_value
		m.start_cycle()
		var on_marknad := _of_venue(m, "marknad")
		_expect(on_marknad.size() == 8, "seed %d: cycle 1 has 8 annonser (%d)" % [seed_value, on_marknad.size()])
		var per_item: Dictionary = {}
		var bargains := 0
		var consumable := false
		var cheap_scam := false
		for l in on_marknad:
			per_item[l.item_id] = per_item.get(l.item_id, 0) + 1
			bargains += 1 if l.flag == "bargain" else 0
			consumable = consumable or (l.flag == "legit" and _items.type_of(l.item_id) == "consumable")
			if l.flag == "scam" and l.ask <= _game.const_int("MARKET_FIRST_SCAM_MAX_ASK"):
				cheap_scam = true
			_expect(l.board >= 0 and l.board < 4 and l.state == "open", "seed %d: %s hangs on a board" % [seed_value, l.id])
			_expect(l.shown == _items.award_of(l.item_id), "seed %d: an annons shows its item's own grade" % seed_value)
			_expect(l.flag != "scam" or l.true_award == "undvik", "seed %d: a scam delivers Undvik" % seed_value)
			_expect(l.ask >= 1, "seed %d: every ask is positive" % seed_value)
		for id in per_item:
			by_item_max = maxi(by_item_max, per_item[id])
		_expect(bargains == 1, "seed %d: one bargain at Nybörjare (%d)" % [seed_value, bargains])
		_expect(consumable, "seed %d: a legit consumable is up" % seed_value)
		_expect(cheap_scam, "seed %d: cycle 1 holds a cheap Undvik scam" % seed_value)
		scam_cheap_seen += 1 if cheap_scam else 0
		for retailer in RETAILERS:
			var thread: Array = m.thread_listings(retailer)
			var staples := 0
			for l in thread:
				staples += 1 if l.staple else 0
				if l.staple:
					var fair_ask: int = _items.fair(l.item_id, l.shown)
					if l.flash:
						fair_ask = maxi(roundi(fair_ask * _game.const_float("FLASH_DEAL_MULT")), 1)
					_expect(l.flag == "legit" and l.ask == fair_ask and l.seller == "clerk_" + retailer, "seed %d: the %s staple %s costs its fair value (%d against %d)" % [seed_value, retailer, l.item_id, l.ask, fair_ask])
			_expect(staples >= 1 and thread.size() >= staples, "seed %d: %s keeps a staple (%d of %d posts)" % [seed_value, retailer, staples, thread.size()])
			for l in thread:
				_expect(l.seller == "clerk_" + retailer and l.flag in ["legit", "bargain", "hype"], "seed %d: %s's thread holds only its own posts (%s, %s)" % [seed_value, retailer, l.seller, l.flag])
			_expect(thread.size() <= staples + _game.const_int("DEAL_POSTS_PER_THREAD"), "seed %d: %s has at most %d posts" % [seed_value, retailer, staples + _game.const_int("DEAL_POSTS_PER_THREAD")])
		# Webhallon's flash deal: exactly one legit post, at 0.75 of what it would ask.
		var flashes := 0
		for l in m.thread_listings("webhallon"):
			flashes += 1 if l.flash else 0
		_expect(flashes == 1, "seed %d: one Webhallon flash deal (%d)" % [seed_value, flashes])
		# One bargain and one fake sale a cycle, across the five threads.
		var thread_flags: Dictionary = {}
		for l in m.listings:
			if l.venue != "marknad":
				thread_flags[l.flag] = int(thread_flags.get(l.flag, 0)) + 1
		_expect(thread_flags.get("bargain", 0) == 1 and thread_flags.get("hype", 0) == 1, "seed %d: the threads hold one bargain and one fake sale (%s)" % [seed_value, str(thread_flags)])
		# The Daily find: 1 bargain, 1 fake sale, 2 legit, from the retailer posts.
		var flags: Array = []
		for l in m.daily_posts():
			flags.append(l.flag)
			_expect(l.venue != "marknad", "seed %d: the Daily find is a retailer post" % seed_value)
		flags.sort()
		_expect(flags == ["bargain", "hype", "legit", "legit"], "seed %d: the Daily find is 1 bargain, 1 fake sale and 2 legit (%s)" % [seed_value, str(flags)])
	_expect(by_item_max <= 2, "no item hangs more than twice in a cycle (%d)" % by_item_max)

	# The Crysis pair: after boss 1, side by side, until the gate is open or a Toppklass card is held.
	_fresh_game()
	for round in 12:
		_profile.flags.erase("boss_1")
		m.rng.seed = 100 + round
		m.cycle = 1
		m.start_cycle()
		_expect(_cards(m).is_empty(), "round %d: before boss 1 no Monsterkort is for sale" % round)
		_profile.clear_boss(1)
		m.start_cycle()
		var cards: Array = _cards(m)
		_expect(cards.size() == 2 and cards[0].board == cards[1].board, "round %d: after boss 1 the Monsterkort pair hangs on one board (%d)" % [round, cards.size()])
		if cards.size() == 2:
			var legit: Dictionary = cards[0] if cards[0].flag == "legit" else cards[1]
			var decoy: Dictionary = cards[1] if cards[0].flag == "legit" else cards[0]
			_expect(legit.flag == "legit" and legit.true_award == "toppklass" and decoy.flag == "scam" and decoy.true_award == "undvik", "round %d: one real Toppklass card and one Undvik decoy" % round)
			_expect(decoy.shown == legit.shown, "round %d: both show the same grade" % round)
		bag.add("key_monsterkort", "toppklass")
		m.start_cycle()
		_expect(_cards(m).is_empty(), "round %d: a held Toppklass card ends the pair" % round)
		bag.remove("key_monsterkort", "", 1)
		bag.add("key_monsterkort", "undvik")
		m.start_cycle()
		_expect(_cards(m).size() == 2, "round %d: a held decoy does not" % round)
		bag.remove("key_monsterkort", "", 1)
		_profile.set_flag("crysis_open")
		m.start_cycle()
		_expect(_cards(m).is_empty(), "round %d: an open gate ends the pair" % round)
		_profile.flags.erase("crysis_open")
		_profile.flags.erase("boss_1")

	# Veteran adds a bargain.
	_fresh_game()
	_profile.points = _profile.threshold(2)
	_expect(_profile.rank == 2, "2 ranks of Points is Veteran")
	m.rng.seed = 7
	m.cycle = 1
	m.start_cycle()
	var veteran_bargains := 0
	for l in _of_venue(m, "marknad"):
		veteran_bargains += 1 if l.flag == "bargain" else 0
	_expect(veteran_bargains == 2 and _of_venue(m, "marknad").size() == 9, "a Veteran sees 2 bargains among 9 annonser (%d, %d)" % [veteran_bargains, _of_venue(m, "marknad").size()])

	# When a cycle is due: a boss, 300 s of play.
	_fresh_game()
	m.cycle = 0
	m.refresh_if_due()
	_expect(not m.is_due(), "a fresh cycle is not due")
	_profile.playtime_sec += _game.const_float("MARKET_REFRESH_SEC") - 1.0
	_expect(not m.is_due(), "299 s of play later it is not due")
	_profile.playtime_sec += 2.0
	_expect(m.is_due(), "300 s later it is")
	m.refresh_if_due()
	_expect(not m.is_due(), "and not again after the new cycle")
	_profile.clear_boss(1)
	_expect(m.is_due(), "a boss defeat makes a cycle due")
	m.refresh_if_due()
	_profile.flags.erase("boss_1")
	_fresh_game()


func _of_venue(m: Node, venue: String) -> Array:
	var out: Array = []
	for l in m.listings:
		if l.venue == venue:
			out.append(l)
	return out


func _cards(m: Node) -> Array:
	var out: Array = []
	for l in m.listings:
		if l.item_id == "key_monsterkort":
			out.append(l)
	return out


## A listing of the shape Market draws, for the trade rules to buy.
func _craft(id: String, item_id: String, venue: String, seller: String, flag: String, ask: int, extra: Dictionary = {}) -> Dictionary:
	var shown: String = _items.award_of(item_id)
	var listing := {
		"id": id, "template": "L01" if venue != "marknad" else "M03", "item_id": item_id, "venue": venue, "seller": seller,
		"shown": shown, "true_award": shown if flag != "scam" else "undvik", "flag": flag, "ask": ask, "board": 0 if venue == "marknad" else -1,
		"state": "open", "haggle": 0.0, "flash": false, "staple": false,
	}
	if flag == "bot":
		listing["true_award"] = "none"
	listing.merge(extra, true)
	return listing


func _check_market_trading() -> void:
	var m := _market
	var p := _profile
	var bag := _bag
	_fresh_game()
	m.cycle = 1
	m.cycle_playtime = p.playtime_sec
	m.cycle_bosses = 0
	m.sellers = {"s01": {"stars": 4, "sales": 12}, "s10": {"stars": 1, "sales": 3}, "s14": {"stars": 5, "sales": 1}, "s18": {"stars": 2, "sales": 4}, "s02": {"stars": 5, "sales": 20}}
	m.listings.assign([
		_craft("t_legit", "chip_quadcore", "marknad", "s01", "legit", 100),
		_craft("t_scam", "chip_intal", "marknad", "s14", "scam", 80),
		_craft("t_bot", "chip_amdo", "marknad", "s18", "bot", 90),
		_craft("t_bot2", "con_pizza", "marknad", "s18", "bot", 30),
		_craft("t_vet5", "con_kaffe", "marknad", "s02", "legit", 40),
		_craft("t_bargain", "psu_stabil", "marknad", "s01", "bargain", 60),
	])
	var likes: int = p.likes
	# A legit annons delivers what it shows, the seller gains a star and a sale.
	var legit: Dictionary = m.find("t_legit")
	_expect(m.price_of(legit) == 100 and not m.has_star_discount(legit), "a four-star seller asks the ask")
	var r: Dictionary = m.buy("t_legit")
	_expect(r.ok and r.outcome == "delivered" and r.price == 100 and p.likes == likes - 100, "a legit annons costs its price (%s)" % str(r))
	_expect(bag.count("chip_quadcore", "bra_produkt") == 1 and legit.state == "gone", "and delivers the item at its shown grade, the annons gone")
	_expect(r.stars == 5 and m.sellers.s01.stars == 5 and m.sellers.s01.sales == 13, "the seller has a star and a sale more")
	_expect(m.price_of(m.find("t_bargain")) == 57, "and a five-star veteran now asks 5%% less (%d)" % m.price_of(m.find("t_bargain")))
	_expect(m.buy("t_legit").reason == "gone", "a sold annons cannot be bought again")
	# A five-star veteran of the start gives the discount and cannot gain more.
	var vet5: Dictionary = m.find("t_vet5")
	_expect(m.has_star_discount(vet5) and m.price_of(vet5) == 38, "a five-star veteran asks 5%% less (%d)" % m.price_of(vet5))
	likes = p.likes
	r = m.buy("t_vet5")
	_expect(r.ok and p.likes == likes - 38 and r.stars == 0, "paying that price gives no more stars (%s)" % str(r))
	# A scam delivers Undvik and does not reward the seller.
	likes = p.likes
	var scam: Dictionary = m.find("t_scam")
	r = m.buy("t_scam")
	_expect(r.ok and r.outcome == "scam" and r.grade == "undvik" and p.likes == likes - 80, "a scam costs its price and delivers Undvik (%s)" % str(r))
	_expect(bag.count("chip_intal", "undvik") == 1 and bag.count("chip_intal", "bra_produkt") == 0 and scam.state == "gone", "the junk is in the bag")
	_expect(m.sellers.s14.stars == 5 and m.sellers.s14.sales == 1, "the scammer's numbers do not move")
	# The junk is worth little: selling it returns SELL_RATE of an Undvik's price, not of what was paid.
	var junk_value: int = m.sell_value("chip_intal", "undvik")
	_expect(junk_value == roundi(_items.fair("chip_intal", "undvik") * _game.const_float("SELL_RATE")) and junk_value < 80 / 4, "a scam's Undvik sells for far less than was paid (%d for 80)" % junk_value)
	# A bot takes the money, sends nothing, and the account takes its other posts down.
	likes = p.likes
	var bot_count: int = bag.stacks.size()
	r = m.buy("t_bot")
	_expect(r.ok and r.outcome == "bot" and p.likes == likes - 90 and bag.stacks.size() == bot_count, "a bot annons takes the Likes and sends nothing (%s)" % str(r))
	_expect(m.find("t_bot").state == "gone" and m.find("t_bot2").state == "gone", "and the account's other annonser go too")
	# Poor and full.
	p.likes = 10
	r = m.buy("t_bargain")
	_expect(not r.ok and r.reason == "poor" and p.likes == 10 and m.find("t_bargain").state == "open", "too few Likes buys nothing and charges nothing")
	p.likes = 1000
	var fillers: Array[String] = []
	for id: String in _items.table():
		if _items.type_of(id) == "consumable":
			fillers.append(id)
	_bag.reset()
	var g := 0
	while bag.stacks.size() < 12 and g < 80:
		bag.add(fillers[g % fillers.size()], GRADES[(g / fillers.size()) % 5], 1)
		g += 1
	_expect(bag.stacks.size() == 12, "the bag is full for the next test")
	r = m.buy("t_bargain")
	_expect(not r.ok and r.reason == "full" and p.likes == 1000 and m.find("t_bargain").state == "open", "a full bag refuses a purchase before charging")
	_bag.reset()

	# The Garantibevis: one use, Marknad only, 80% back on a scam or a bot, used up either way.
	m.listings.assign([
		_craft("w_scam", "chip_intal", "marknad", "s14", "scam", 80),
		_craft("w_bot", "chip_amdo", "marknad", "s18", "bot", 90),
		_craft("w_legit", "con_pizza", "marknad", "s01", "legit", 26),
		_craft("w_shop", "con_kaffe", "unet", "clerk_unet", "legit", 12, {"staple": true}),
	])
	m.sellers.s01 = {"stars": 3, "sales": 5}
	_expect(not m.can_use_warranty(m.find("w_scam")), "without a Garantibevis there is nothing to use")
	bag.add("key_garantibevis", "bra_produkt")
	_expect(m.can_use_warranty(m.find("w_scam")) and not m.can_use_warranty(m.find("w_shop")), "a held one covers a Marknad annons, not a shop post")
	likes = p.likes
	r = m.buy("w_scam", true)
	_expect(r.ok and r.covered and r.refund == roundi(80 * _game.const_float("WARRANTY_REFUND")) and p.likes == likes - 80 + r.refund, "a covered scam pays back 80%% (%s)" % str(r))
	_expect(not bag.has_item("key_garantibevis") and bag.count("chip_intal", "undvik") == 1, "the Garantibevis is used up and the junk is still delivered")
	bag.add("key_garantibevis", "bra_produkt")
	likes = p.likes
	r = m.buy("w_bot", true)
	_expect(r.ok and r.refund == 72 and p.likes == likes - 90 + 72, "a covered bot pays back 80%% too (%d)" % r.refund)
	bag.add("key_garantibevis", "bra_produkt")
	likes = p.likes
	r = m.buy("w_legit", true)
	_expect(r.ok and r.refund == 0 and p.likes == likes - 26 and not bag.has_item("key_garantibevis"), "a covered delivered purchase refunds nothing and the Garantibevis is gone")
	bag.add("key_garantibevis", "bra_produkt")
	m.listings[3]["state"] = "open"
	r = m.buy("w_shop", true)
	_expect(r.ok and not r.covered and bag.has_item("key_garantibevis"), "a shop post is not covered, and keeps the Garantibevis")
	_bag.reset()

	# Haggling.
	m.listings.assign([_craft("h_a", "chip_quadcore", "marknad", "s01", "legit", 100), _craft("h_b", "chip_quadcore", "marknad", "s01", "bargain", 100), _craft("h_c", "con_kaffe", "netoffnet", "clerk_netoffnet", "legit", 12)])
	p.points = 0
	_expect(m.haggle_state(m.find("h_a")) == "locked" and not m.haggle("h_a", 5, &"saklig").ok, "a Nybörjare cannot haggle")
	p.points = p.threshold(1)
	_expect(p.rank == 1 and m.haggle_state(m.find("h_a")) == "ok", "a Medlem can")
	_expect(m.haggle_state(m.find("h_b")) == "fixed" and m.haggle_state(m.find("h_c")) == "fixed", "a bargain and a shop post are fixed")
	_expect(m.haggle("h_c", 5, &"saklig").state == "fixed" and m.find("h_c").state == "open", "haggling a shop post changes nothing")
	_expect(m.price_with_haggle(m.find("h_a"), 10) == 90 and m.price_with_haggle(m.find("h_a"), 15) == 85, "the offer is the ask less the share")
	for pair in [[5, &"saklig", 0.8], [10, &"saklig", 0.55], [15, &"saklig", 0.3], [10, &"snall", 0.65], [10, &"syrlig", 0.45], [15, &"snall", 0.4], [5, &"snall", 0.9]]:
		_expect(is_equal_approx(m.haggle_chance(pair[0], pair[1]), pair[2]), "haggle chance %d%% %s is %.2f (%.2f)" % [pair[0], pair[1], pair[2], m.haggle_chance(pair[0], pair[1])])
	m.rng.seed = 42
	for pair in [[5, &"saklig", 0.8], [10, &"saklig", 0.55], [15, &"saklig", 0.3], [10, &"syrlig", 0.45]]:
		var accepted := 0
		var trials := 2000
		for i in trials:
			m.listings[0] = _craft("h_a", "chip_quadcore", "marknad", "s01", "legit", 100)
			var result: Dictionary = m.haggle("h_a", pair[0], pair[1])
			accepted += 1 if result.ok else 0
			var listing: Dictionary = m.find("h_a")
			if result.ok:
				_expect(listing.state == "open" and is_equal_approx(listing.haggle, pair[0] / 100.0) and m.price_of(listing) == 100 - pair[0], "an accepted haggle keeps the annons at the new price")
			else:
				_expect(listing.state == "gone", "a refused haggle withdraws the annons")
		_expect(absf(float(accepted) / trials - pair[2]) < 0.04, "%d%% haggled %s is accepted %.0f%% of the time (%.1f%%)" % [pair[0], pair[1], pair[2] * 100.0, 100.0 * accepted / trials])
	m.listings[0] = _craft("h_a", "chip_quadcore", "marknad", "s01", "legit", 100)
	m.rng.seed = 3
	var tries := 0
	while tries < 20 and m.find("h_a").state == "open":
		var result: Dictionary = m.haggle("h_a", 5, &"snall")
		tries += 1
		if result.ok:
			_expect(m.haggle("h_a", 5, &"snall").state == "used", "the one try is spent after an accepted haggle")
			break
	# Buying at a haggled price.
	m.listings[0] = _craft("h_a", "chip_quadcore", "marknad", "s01", "legit", 100, {"haggle": 0.1})
	likes = p.likes
	r = m.buy("h_a")
	_expect(r.ok and r.price == 90 and p.likes == likes - 90, "a haggled annons is bought at its new price")
	_bag.reset()

	# Selling.
	_fresh_game()
	bag.add("chip_quadcore", "utmarkt", 2)
	bag.add("key_kabel", "bra_produkt")
	var fair: int = _items.fair("chip_quadcore", "utmarkt")
	_expect(m.sell_value("chip_quadcore", "utmarkt") == roundi(fair * 0.5), "a member offers SELL_RATE of the fair value at the true grade (%d of %d)" % [m.sell_value("chip_quadcore", "utmarkt"), fair])
	likes = p.likes
	r = m.sell(0)
	_expect(r.ok and r.price == roundi(fair * 0.5) and p.likes == likes + r.price and bag.count("chip_quadcore") == 1, "selling pays and takes one unit")
	_expect(not m.sell(5).ok and bag.keys.size() == 1, "a bad index sells nothing, and key items are not in the list")
	p.points = p.threshold(3)
	_expect(p.rank == 3 and m.sell_value("chip_quadcore", "utmarkt") == roundi(fair * 0.55), "an Entusiast is offered 5% more")
	p.points = 0
	_fresh_game()

	# The cashier's gear, the cable and the Returkvitto.
	m.cycle = 1
	m.listings.assign([
		_craft("n_gear", "chip_quadcore", "inkomplett", "clerk_inkomplett", "legit", 40, {"staple": true}),
		_craft("n_cable", "key_kabel", "inkomplett", "clerk_inkomplett", "legit", 6, {"staple": true}),
		_craft("n_buy", "con_kaffe", "netoffnet", "clerk_netoffnet", "legit", 12, {"staple": true}),
		_craft("n_buy2", "con_pizza", "netoffnet", "clerk_netoffnet", "legit", 24, {"staple": true}),
	])
	r = m.buy("n_gear")
	_expect(r.ok and r.nocable and bag.stacks[0].get("nocable", false), "Inkomplett's gear comes without its cable")
	_expect(m.find("n_gear").state == "open", "and the staple stays in stock")
	r = m.buy("n_buy")
	_expect(r.ok and r.receipt and bag.has_item("key_returkvitto") and m.receipt().covers.item_id == "con_kaffe", "a NetOffNet purchase brings a Returkvitto for it")
	_expect(m.return_state() == "ok", "and the return is open")
	r = m.buy("n_buy2")
	_expect(bag.count("key_returkvitto") == 1 and m.receipt().covers.item_id == "con_pizza", "a new purchase replaces the old receipt (BAG_RECEIPT_MAX)")
	likes = p.likes
	r = m.do_return()
	_expect(r.ok and r.price == roundi(24 * 0.8) and p.likes == likes + r.price and bag.count("con_pizza") == 0 and not bag.has_item("key_returkvitto"), "a return takes the pizza back for 80%% of what was paid (%s)" % str(r))
	m.buy("n_buy")
	_expect(m.return_state() == "used" and not m.do_return().ok, "one return per cycle")
	m.cycle += 1
	_expect(m.return_state() == "ok", "and a new cycle opens it again")
	bag.remove("con_kaffe", "", 9)
	_expect(m.receipt().is_empty() and m.return_state() == "stale" and m.stale_receipt().covers.item_id == "con_kaffe", "a receipt for something that is gone is stale, not missing")
	_expect(not m.do_return().ok and m.do_return().state == "stale", "and returns nothing")
	_expect(m.discard_stale_receipt() and not bag.has_item("key_returkvitto") and m.return_state() == "none", "tearing it up leaves no receipt")
	_expect(not m.discard_stale_receipt(), "and there is nothing more to tear up")
	_fresh_game()

	# Several receipts (BAG_RECEIPT_MAX raised): a dead one in front does not hide a good one behind it.
	var receipt_max: String = _game.constants["BAG_RECEIPT_MAX"]
	_game.constants["BAG_RECEIPT_MAX"] = "3"
	m.cycle = 1
	m.return_cycle = 0
	m.listings.append_array([
		_craft("r_a", "con_kaffe", "netoffnet", "clerk_netoffnet", "legit", 12, {"staple": true}),
		_craft("r_b", "con_pizza", "netoffnet", "clerk_netoffnet", "legit", 24, {"staple": true}),
		_craft("r_c", "cool_orkan", "netoffnet", "clerk_netoffnet", "legit", 50, {"staple": true}),
	])
	m.buy("r_a")
	m.buy("r_b")
	_expect(bag.count("key_returkvitto") == 2, "two receipts fit with BAG_RECEIPT_MAX 3 (%d)" % bag.count("key_returkvitto"))
	bag.remove("con_kaffe", "", 9)
	_expect(m.receipt().covers.item_id == "con_pizza" and m.return_state() == "ok", "the dead first receipt does not hide the good second one")
	_expect(m.stale_receipt().covers.item_id == "con_kaffe", "and the dead one is still found")
	likes = p.likes
	r = m.do_return()
	_expect(r.ok and r.item_id == "con_pizza" and p.likes == likes + roundi(24 * 0.8) and bag.count("con_pizza") == 0, "the return takes the pizza back")
	_expect(bag.count("key_returkvitto") == 1 and m.stale_receipt().covers.item_id == "con_kaffe", "and spends the receipt it used, not the dead one in front (%d)" % bag.count("key_returkvitto"))
	m.return_cycle = 0
	m.buy("r_b")
	m.buy("r_c")
	_expect(bag.count("key_returkvitto") == 3, "three receipts are the limit (%d)" % bag.count("key_returkvitto"))
	bag.remove("con_pizza", "", 9)  # the pizza receipt is dead now; the coffee bought below makes the first one good again
	m.buy("r_a")
	var covered: Array[String] = []
	for key in bag.keys:
		covered.append(String(key.covers.item_id))
	_expect(covered == ["con_kaffe", "cool_orkan", "con_kaffe"], "a fourth makes room by dropping the dead receipt, not the oldest (%s)" % str(covered))
	_game.constants["BAG_RECEIPT_MAX"] = receipt_max
	_fresh_game()


func _check_save() -> void:
	var m := _market
	var p := _profile
	_fresh_game()
	m.rng.seed = 11
	m.cycle = 0
	m.start_cycle()
	m.find(m.listings[0].id).haggle = 0.05
	var copy: Variant = JSON.parse_string(JSON.stringify(m._collect()))
	var before: Array = m.listings.duplicate(true)
	var cycle: int = m.cycle
	var daily: Array = m.daily_ids.duplicate()
	m._apply(null)
	_expect(m.cycle == 0 and m.listings.is_empty() and m.daily_ids.is_empty() and m.sellers.is_empty(), "a missing section is a new game")
	m._apply(copy)
	_expect(m.cycle == cycle and m.listings.size() == before.size() and m.daily_ids == daily, "the cycle, the listings and the Daily find come back")
	var same := true
	for i in before.size():
		for key in ["id", "item_id", "ask", "flag", "board", "true_award", "seller"]:
			same = same and before[i][key] == m.listings[i][key]
	_expect(same and is_equal_approx(m.listings[0].haggle, 0.05), "each listing and a haggle come back exactly")
	_expect(not m.is_due(), "and no new cycle is due just because of a load")
	_expect(not m.stale, "a load of this game's own save is not stale")
	m._apply({"cycle": "x", "listings": [{"template": "nope", "item_id": "con_kaffe"}, 5, {"template": "L01", "item_id": "nope"}, {"template": "L01", "item_id": "chip_quadcore", "id": "g1", "ask": -5, "haggle": 7.0, "venue": "unet", "seller": "clerk_unet", "state": "open", "flag": "legit", "shown": "bra_produkt", "true_award": "bra_produkt"}], "daily": ["g1", "zz"], "sellers": {"s01": {"stars": 99, "sales": -4}, "zz": 4}, "bots": 5})
	_expect(m.listings.size() == 1 and m.listings[0].ask >= 1 and m.listings[0].haggle <= 0.5 and m.daily_ids == ["g1"], "a hand-edited market keeps the rules: unknown items and templates dropped, ask and haggle clamped")
	_expect(not m.stale, "and a post that fits its template does not make the market stale")
	_expect(m.sellers.size() == 1 and m.sellers.s01.stars <= 5 and m.sellers.s01.sales >= 0, "and the sellers' stars stay between 0 and 5")
	# A save from before the shops kept to their own goods: a bot post in a thread and a coffee where L01 now sells the quadcore.
	m._apply({"cycle": 3, "cycle_playtime": _profile.playtime_sec, "cycle_bosses": m.bosses_cleared(), "listings": [
		{"template": "L01", "item_id": "chip_quadcore", "id": "c3_L01", "ask": 60, "venue": "unet", "seller": "clerk_unet", "state": "open", "flag": "legit", "shown": "bra_produkt", "true_award": "bra_produkt", "staple": true},
		{"template": "L09", "item_id": "chip_quadcore", "id": "c3_L09", "ask": 54, "venue": "webhallon", "seller": "s18", "state": "open", "flag": "bot", "shown": "bra_produkt", "true_award": "none"},
		{"template": "L12", "item_id": "chip_karnkraft", "id": "c3_L12", "ask": 110, "venue": "eljatten", "seller": "clerk_eljatten", "state": "open", "flag": "legit", "shown": "utmarkt", "true_award": "utmarkt"},
	], "daily": ["c3_L09", "c3_L01"], "held": "c3_L09"})
	_expect(m.listings.size() == 1 and m.daily_ids == ["c3_L01"] and m.held_id == "", "an old save's posts that no longer fit their templates are dropped (%d left)" % m.listings.size())
	_expect(m.stale and m.is_due(), "and the next visit draws a new cycle")
	_expect(bool(m._collect().stale), "which a save before that visit keeps")
	m.start_cycle()
	_expect(not m.stale and m.cycle == 4, "a new cycle clears it")
	m._apply(null)
	_fresh_game()
	p.likes = 20


# ---- part 3: the real overworld ----

func _check_play() -> void:
	var p := _profile
	var m := _market
	var bag := _bag
	_fresh_game()
	_session.new_game()
	await _frames(3)
	p.likes = 20
	_expect(p.in_game and bag.stacks.is_empty() and m.cycle == 0, "Main starts a game with an empty bag and no cycle")

	# A pickup goes into the bag.
	await _stand(Vector2i(46, 60), Vector2i.RIGHT, "MAP")
	await _walk(&"btn_right", Vector2i(47, 60))
	var boxes := await _talk_through()
	_expect(boxes.size() == 1 and boxes[0].text == Loc.text("ui_pickup_item", {"item": "Kopp kaffe"}), "stepping on the coffee says what you took (%s)" % _texts(boxes))
	_expect(bag.count("con_kaffe", "bra_produkt") == 1, "and the coffee is in the bag")
	await _walk(&"btn_left", Vector2i(46, 60))
	await _walk(&"btn_right", Vector2i(47, 60))
	_expect(bag.count("con_kaffe") == 1 and not _dialogue.active, "walking over the empty tile takes nothing more")
	# A collectible has its own line.
	await _stand(Vector2i(17, 8), Vector2i.RIGHT, "S1")
	await _walk(&"btn_right", Vector2i(18, 8))
	boxes = await _talk_through()
	_expect(boxes.size() == 1 and boxes[0].text.begins_with("Ett samlarobjekt!"), "a collectible is announced (%s)" % _texts(boxes))
	_expect(bag.count("col_forsta_gilla") == 1, "and goes in the bag")

	# A full bag leaves the pickup where it is.
	bag.reset()
	var fillers: Array[String] = []
	for id: String in _items.table():
		if _items.type_of(id) == "consumable" and id != "con_kaffe":
			fillers.append(id)
	var g := 0
	while bag.stacks.size() < 12 and g < 80:
		bag.add(fillers[g % fillers.size()], GRADES[(g / fillers.size()) % 5], 1)
		g += 1
	_expect(bag.stacks.size() == 12, "the bag is full")
	await _stand(Vector2i(17, 9), Vector2i.RIGHT, "D2")
	await _walk(&"btn_right", Vector2i(18, 9))
	boxes = await _talk_through()
	_expect(boxes.size() == 1 and boxes[0].text == Loc.text("ui_pickup_full", {"item": "Kopp kaffe"}), "a full bag says so (%s)" % _texts(boxes))
	_expect(bag.count("con_kaffe") == 0 and not _ow._collected.has("p06") and _ow._pickup_sprites.has(Vector2i(18, 9)), "and the coffee stays on its tile")
	bag.remove(fillers[0], "", 99)
	await _walk(&"btn_left", Vector2i(17, 9))
	await _walk(&"btn_right", Vector2i(18, 9))
	await _talk_through()
	_expect(bag.count("con_kaffe") == 1 and _ow._collected.has("p06"), "with room again the next step takes it")
	bag.reset()

	# Marknad: the rules popup once, then the cycle.
	p.likes = 500
	await _stand(Vector2i(10, 9), Vector2i.UP, "M1")
	boxes = await _talk_through(5.0)
	_expect(boxes.size() == 5 and boxes[0].text == Loc.text("npc_marknad_rules_1") and p.has_flag("seen_marknad_rules"), "the first visit to Marknad shows the 5 rules boxes (%d)" % boxes.size())
	_expect(m.cycle == 1 and _of_venue(m, "marknad").size() == 8, "and the first cycle is drawn")
	await _stand(Vector2i(10, 9), Vector2i.UP, "M1")
	await _frames(30)
	_expect(not _dialogue.active, "the rules are shown only once")

	# An annonstavla: the intro bark, the list, a card per annons.
	var board_tile := _tile_of("M1", "annons_m1_1")
	await _stand(board_tile + Vector2i.DOWN, Vector2i.UP, "M1")
	var listings: Array = m.board_listings(0)
	await _tap(&"btn_a")
	boxes = await _talk_through()
	_expect(boxes.size() == 1 and boxes[0].text in _variants("npc_marknad_board_intro"), "the board greets with one of its two lines (%s)" % _texts(boxes))
	await _wait_screen()
	var screen: CanvasLayer = _trade.screen
	_expect(screen.is_open and screen.rows.size() == listings.size() and _ow.locked, "the list opens with one row per annons and the overworld locked (%d rows)" % screen.rows.size())
	_expect(screen.card_text().contains(Loc.text("npc_marknad_card_seller", {"seller": m.seller_name(listings[0])})), "the card names the seller")
	_expect(screen.card_text().contains(Loc.plural("npc_marknad_card_ask", m.price_of(listings[0]))) and screen.card_text().contains("Betyg:"), "and the ask and the grade (%s)" % screen.card_text().replace("\n", " / "))
	_expect(screen.heading == Loc.plural("npc_marknad_board_count", listings.size()), "the header counts the annonser")
	var second_card := ""
	if listings.size() > 1:
		await _tap(&"btn_down")
		second_card = screen.card_text()
		_expect(screen.cursor == 1 and second_card != "" and second_card.contains(m.seller_name(listings[1])), "the cursor moves to the next annons and the card follows")
		await _tap(&"btn_up")
	# Köp on the first one.
	var first: Dictionary = listings[0]
	var price: int = m.price_of(first)
	var likes_before: int = p.likes
	await _tap(&"btn_a")
	boxes = await _talk_through([0])  # Köp
	_expect(boxes.size() >= 2 and boxes[0].options.contains("Köp") and boxes[0].options.contains("Pruta") and boxes[0].options.contains("Tillbaka"), "A on an annons offers Köp, Pruta and Tillbaka (%s)" % _texts(boxes))
	_expect(boxes[0].buttons and boxes[0].button_texts == ["Köp", "Pruta", "Tillbaka"], "the three answers are buttons, in a row (%s)" % str(boxes[0].button_texts))
	_expect(boxes[0].button_dim == [1], "and Pruta is the flat one while the player is a Nybörjare (%s)" % str(boxes[0].button_dim))
	var row: Rect2 = boxes[0].button_rect
	_expect(row.position.x >= 0.0 and row.end.x <= 312.0 and row.end.y <= boxes[0].box_top and row.position.y >= 0.0, "the row of buttons is on the screen and clear of the dialogue box (%s over a box at %d)" % [str(row), int(boxes[0].box_top)])
	_expect(boxes[0].list_shown == false and boxes[0].card_top == 14.0, "while the menu is open the card moves up under the title and the list steps aside, so the menu cannot cover the price (%s, %s)" % [str(boxes[0].list_shown), str(boxes[0].card_top)])
	_expect(boxes[1].list_shown == true and boxes[1].card_top > 14.0, "and once the question is answered the list is back over the card (%s, %s)" % [str(boxes[1].list_shown), str(boxes[1].card_top)])
	_expect(p.likes == likes_before - price, "buying costs the price (%d to %d, price %d)" % [likes_before, p.likes, price])
	_expect(boxes[1].reveal == (first.flag != "bot"), "the grade that arrived is shown as a badge while the purchase is told, but not for a bot's empty parcel (%s)" % str(boxes[1].reveal))
	_expect(not screen._reveal.visible and not boxes[1].buttons, "and the badge and the buttons are gone once it is told")
	_expect(first.state == "gone", "and the annons is gone")
	match first.flag:
		"bot":
			_expect(bag.stacks.is_empty() and boxes[1].text == Loc.text("npc_marknad_buy_bot"), "a bot sends nothing and says so (%s)" % _texts(boxes))
		"scam":
			_expect(bag.count(first.item_id, "undvik") == 1 and boxes[1].text.contains("Undvik"), "a scam delivers an Undvik and says so (%s)" % _texts(boxes))
		_:
			_expect(bag.count(first.item_id, first.true_award) >= 1, "a legit annons delivers its item (%s)" % _texts(boxes))
	await _wait_screen()
	_expect(screen.rows.size() == listings.size() - 1, "the list shrinks by the sold annons")
	# Pruta on the next one (a Nybörjare is told to wait for Medlem).
	if m.board_listings(0).size() > 0:
		var next: Dictionary = m.board_listings(0)[0]
		await _tap(&"btn_a")
		boxes = await _talk_through([1, 2])  # Pruta, then Tillbaka
		_expect(boxes.size() == 3 and boxes[1].text == Loc.text("npc_marknad_haggle_locked"), "a Nybörjare is told haggling needs Medlem, and is back at the menu (%s)" % _texts(boxes))
		await _wait_screen()
		_expect(next.state == "open", "and the annons stays")
	await _close_screen()
	_expect(not screen.is_open, "B closes the list")
	await _frames(40)
	_expect(not _ow.locked and not _dialogue.active, "and gives the overworld back")

	# As a Medlem: haggle on a board's legit annons.
	p.points = p.threshold(1)
	var legit_board := -1
	for board in 4:
		for l in m.board_listings(board):
			if l.flag == "legit" and legit_board < 0:
				legit_board = board
	_expect(legit_board >= 0, "some board holds a legit annons to haggle")
	if legit_board >= 0:
		var target: Dictionary = {}
		var index := 0
		for l in m.board_listings(legit_board):
			if l.flag == "legit" and target.is_empty():
				target = l
				index = m.board_listings(legit_board).find(l)
		var offer_5: int = m.price_with_haggle(target, 5)
		await _stand_at_board(legit_board)
		await _tap(&"btn_a")
		await _talk_through()
		await _wait_screen()
		for i in index:
			await _tap(&"btn_down")
		await _tap(&"btn_a")
		boxes = await _talk_through([1, 0, 0, 2])  # Pruta, 5 %, Saklig, and Tillbaka if the annons is still up
		var texts := _texts(boxes)
		_expect(boxes.size() >= 4 and boxes[1].options.contains("5 %") and boxes[2].options.contains("Saklig"), "Pruta asks how much and in which tone (%s)" % texts)
		_expect(boxes.size() >= 4 and boxes[3].text == Loc.text("npc_marknad_haggle_say_saklig", {"price": offer_5}), "the player names the discounted price (%s)" % texts)
		_expect(target.state == "gone" or is_equal_approx(target.haggle, 0.05), "the seller either accepts the 5% or withdraws the annons")
		await _wait_screen()
		_expect(_trade.screen.rows.size() == m.board_listings(legit_board).size(), "the list follows the board (%d rows, %d annonser)" % [_trade.screen.rows.size(), m.board_listings(legit_board).size()])
		await _close_screen()
	await _frames(40)

	# The sell spot.
	bag.reset()
	await _stand(_tile_of("M1", "sell_m1") + Vector2i.DOWN, Vector2i.UP, "M1")
	await _tap(&"btn_a")
	boxes = await _talk_through()
	_expect(boxes.size() == 1 and boxes[0].text == Loc.text("npc_marknad_sell_none"), "with nothing to sell the spot says so (%s)" % _texts(boxes))
	await _frames(40)
	bag.add("chip_quadcore", "utmarkt", 1)
	bag.add("key_kabel", "bra_produkt")
	await _tap(&"btn_a")
	await _talk_through()
	await _wait_screen()
	_expect(screen.rows.size() == 2 and screen.rows[0].right == Loc.text("trade_sell_bid", {"n": m.sell_value("chip_quadcore", "utmarkt")}), "the sell list shows the offer on each stack, and the key items dimmed (%d rows)" % screen.rows.size())
	await _tap(&"btn_down")
	await _tap(&"btn_a")
	boxes = await _talk_through()
	_expect(boxes.size() == 1 and boxes[0].text == Loc.text("npc_marknad_sell_key"), "a key item cannot be sold (%s)" % _texts(boxes))
	await _wait_screen()
	await _tap(&"btn_up")
	likes_before = p.likes
	var offer: int = m.sell_value("chip_quadcore", "utmarkt")
	await _wait_screen()
	await _tap(&"btn_a")
	boxes = await _talk_through([1])  # the offer, Nej
	_expect(boxes.size() == 1 and boxes[0].text == Loc.plural("npc_marknad_sell_offer", offer, {"item": "Hyfsad quadcore"}), "an offer is made (%s)" % _texts(boxes))
	_expect(p.likes == likes_before and bag.count("chip_quadcore") == 1, "Nej sells nothing")
	await _wait_screen()
	await _tap(&"btn_a")
	boxes = await _talk_through([0])  # Ja
	_expect(p.likes == likes_before + offer and bag.count("chip_quadcore") == 0, "Ja sells the unit for the offer (%d)" % offer)
	_expect(boxes[boxes.size() - 1].text == Loc.plural("npc_marknad_sell_done", offer), "and says so (%s)" % _texts(boxes))
	await _frames(40)
	_expect(not screen.is_open and not _ow.locked, "with nothing left to sell the list closes by itself")
	bag.reset()

	await _check_threads()
	await _check_gate()
	await _check_bag_screen()
	await _check_battle_items()
	_played = true


func _check_threads() -> void:
	var p := _profile
	var m := _market
	var bag := _bag
	p.likes = 1000
	p.points = 0
	await _stand(Vector2i(2, 5), Vector2i.RIGHT, "F1")
	# Unet: the greeting, the list with the staples first, a purchase and the thanks.
	var unet_staples: Array = []
	for l in m.thread_listings("unet"):
		if l.staple:
			unet_staples.append(l)
	_expect(unet_staples.size() >= 1 and m.thread_listings("unet")[0].staple, "Unet's staples head its list")
	await _stand(_tile_of("F1", "deal_unet") + Vector2i.DOWN, Vector2i.UP, "F1")
	await _tap(&"btn_a")
	var boxes := await _talk_through()
	_expect(boxes.size() == 1 and boxes[0].text == Loc.text("npc_fynd_unet_greet") and boxes[0].speaker == "Unet-expediten", "the Unet clerk greets first (%s)" % _texts(boxes))
	await _wait_screen()
	var screen: CanvasLayer = _trade.screen
	_expect(screen.rows.size() == m.thread_listings("unet").size(), "the list shows Unet's posts")
	var bought: Dictionary = m.thread_listings("unet")[0]
	var likes_before: int = p.likes
	await _tap(&"btn_a")
	boxes = await _talk_through([0])  # Köp
	_expect(boxes.size() >= 3 and boxes[0].options.contains("Köp") and not boxes[0].options.contains("Pruta"), "a shop post offers Köp and Tillbaka, no haggling (%s)" % _texts(boxes))
	_expect(p.likes == likes_before - bought.ask and bag.count(bought.item_id) == 1, "buying at Unet costs the fixed price and delivers (%d)" % (likes_before - p.likes))
	_expect(boxes[1].text == Loc.text("ui_trade_bought", {"item": _items.name_of(bought.item_id)}) and boxes[2].text in _variants("npc_fynd_unet_thanks"), "the clerk confirms and thanks (%s)" % _texts(boxes))
	_expect(bought.state == "open", "a staple stays in stock")
	await _wait_screen()
	await _close_screen()
	await _frames(40)
	# Back to the list: the greeting is a bark the second time in a cycle.
	await _tap(&"btn_a")
	boxes = await _talk_through()
	_expect(boxes.size() == 1 and boxes[0].text in _variants("npc_fynd_unet_idle"), "the second visit in a cycle is a bark (%s)" % _texts(boxes))
	await _wait_screen()
	await _close_screen()
	await _frames(40)

	# Eljätten: the upsell, and the Garantibevis explained once; then the key is in the key list.
	await _stand(_tile_of("F1", "deal_eljatten") + Vector2i.DOWN, Vector2i.UP, "F1")
	await _tap(&"btn_a")
	await _talk_through()
	await _wait_screen()
	var warranty_row := _row_of("eljatten", "key_garantibevis")
	_expect(warranty_row >= 0, "Eljätten sells the Garantibevis")
	for i in warranty_row:
		await _tap(&"btn_down")
	await _tap(&"btn_a")
	boxes = await _talk_through([0])
	_expect(bag.has_item("key_garantibevis") and bag.keys.size() == 1, "the Garantibevis goes on the key list")
	_expect(boxes.size() >= 5 and boxes[boxes.size() - 1].text == Loc.text("npc_fynd_eljatten_warranty_2") and p.has_flag("heard_warranty"), "and the clerk explains it, once (%s)" % _texts(boxes))
	await _wait_screen()
	await _tap(&"btn_a")
	boxes = await _talk_through([0])
	var plain_buy := _texts(boxes)
	_expect(boxes[boxes.size() - 1].text == Loc.text("npc_fynd_eljatten_upsell") or not boxes[boxes.size() - 1].text.contains("Garantibevis gäller"), "a second purchase gets the upsell, not the explanation (%s)" % plain_buy)
	await _wait_screen()
	await _close_screen()
	await _frames(40)

	# Webhallon: the flash deal is announced.
	await _stand(_tile_of("F1", "deal_webhallon") + Vector2i.DOWN, Vector2i.UP, "F1")
	await _tap(&"btn_a")
	boxes = await _talk_through()
	var flash: Dictionary = {}
	for l in m.thread_listings("webhallon"):
		if l.flash:
			flash = l
	_expect(boxes.size() == 2 and boxes[1].text == Loc.plural("npc_fynd_webhallon_flash", m.price_of(flash), {"item": _items.name_of(flash.item_id)}), "Webhallon announces the flash deal (%s)" % _texts(boxes))
	await _wait_screen()
	await _close_screen()
	await _frames(40)

	# Inkomplett: gear comes without a cable; the cashier explains and offers one.
	await _stand(_tile_of("F1", "deal_inkomplett") + Vector2i.DOWN, Vector2i.UP, "F1")
	await _tap(&"btn_a")
	await _talk_through()
	await _wait_screen()
	var gear_row := _row_of("inkomplett", "psu_stabil")
	_expect(gear_row >= 0, "Inkomplett sells the Nätagg")
	for i in gear_row:
		await _tap(&"btn_down")
	await _tap(&"btn_a")
	boxes = await _talk_through([0, 0])  # Köp, then Ja to the cable
	var cableless := false
	for stack in bag.stacks:
		cableless = cableless or (stack.item_id == "psu_stabil" and stack.get("nocable", false))
	_expect(cableless, "the gear comes in the bag marked as cableless (%s)" % _texts(boxes))
	_expect(bag.has_cable(), "and the cashier's offer buys the Strömkabel (%s)" % _texts(boxes))
	await _wait_screen()
	await _close_screen()
	await _frames(40)

	# NetOffNet: a purchase brings the receipt, and the return desk takes it back.
	await _stand(_tile_of("F1", "deal_netoffnet") + Vector2i.DOWN, Vector2i.UP, "F1")
	await _tap(&"btn_a")
	await _talk_through()
	await _wait_screen()
	likes_before = p.likes
	await _tap(&"btn_a")
	boxes = await _talk_through([0])
	_expect(bag.has_item("key_returkvitto") and boxes[boxes.size() - 1].text == Loc.text("npc_fynd_netoffnet_receipt"), "a NetOffNet purchase hands over the Returkvitto (%s)" % _texts(boxes))
	await _wait_screen()
	await _close_screen()
	await _frames(40)
	var paid: int = m.receipt().covers.paid
	await _tap(&"btn_a")
	boxes = await _talk_through([0])  # the bark, then the return prompt: Ja
	_expect(boxes.size() >= 2 and boxes[boxes.size() - 1].text == Loc.plural("npc_fynd_netoffnet_return_done", roundi(paid * 0.8)), "the desk takes it back for 80%% (%s)" % _texts(boxes))
	_expect(not bag.has_item("key_returkvitto"), "and keeps the receipt")
	await _frames(40)
	bag.reset()


func _check_gate() -> void:
	var p := _profile
	var m := _market
	var bag := _bag
	p.flags.erase("crysis_open")
	p.flags.erase("met_grindvakten")
	_dialogue.flags.erase("met_grindvakten")
	var grind: Vector2i = _tile_of("G2", "grindvakten")
	var aside: Vector2i = grind + Vector2i.RIGHT
	var stairs := Vector2i(11, 1)
	_expect(grind == stairs + Vector2i.DOWN, "Grindvakten holds the foot of the stairs of G2, at (11,2)")
	await _stand(grind + Vector2i.LEFT, Vector2i.RIGHT, "G2")
	# No card: the greeting, the question, and the refusal with the hint.
	await _tap(&"btn_a")
	var boxes := await _talk_through([1])  # Nej
	_expect(boxes.size() == 4 and boxes[0].text == Loc.text("npc_grafikkort_grind_greet_1") and boxes[2].text == Loc.text("npc_grafikkort_grind_ask"), "the first talk is the greeting and the question (%s)" % _texts(boxes))
	_expect(boxes[3].text == Loc.text("npc_grafikkort_grind_refuse_1") and not p.has_flag("crysis_open"), "Nej is refused at once")
	await _frames(40)
	# The stairs of G2 lead on to G3 past him on the side, so they open with his gate.
	await _stand(stairs + Vector2i.LEFT, Vector2i.RIGHT, "G2")
	await _tap(&"btn_right")
	var shut := await _talk_through()
	_expect(_ow.room.id == "G2" and _ow.tile == stairs + Vector2i.LEFT and shut.size() == 1 and shut[0].speaker == Loc.text("thread_locked_title"), "the stairs of G2 are shut while the gate is (%s)" % _texts(shut))
	await _frames(40)
	await _stand(grind + Vector2i.LEFT, Vector2i.RIGHT, "G2")
	await _tap(&"btn_a")
	boxes = await _talk_through([0])  # Ja, no card
	_expect(boxes.size() >= 3 and boxes[0].text in _variants("trade_grind_wait") and boxes[1].text == Loc.text("npc_grafikkort_grind_ask"), "later talks are a bark and the question (%s)" % _texts(boxes))
	_expect(boxes[2].text in [Loc.text("npc_grafikkort_grind_refuse_2"), Loc.text("npc_grafikkort_grind_refuse_3")] and boxes[boxes.size() - 1].text == Loc.text("npc_grafikkort_grind_hint_marknad"), "Ja without a card is refused, and the hint points to Marknad (%s)" % _texts(boxes))
	await _frames(40)
	# The decoy: Undvik is named for what it is.
	bag.add("key_monsterkort", "undvik")
	await _tap(&"btn_a")
	boxes = await _talk_through([0])
	_expect(boxes[boxes.size() - 1].text == Loc.text("npc_grafikkort_grind_fail_undvik") and boxes[boxes.size() - 2].text == Loc.text("npc_grafikkort_grind_check_prompt") and not p.has_flag("crysis_open"), "the Undvik decoy is turned down by name (%s)" % _texts(boxes))
	await _frames(40)
	# A real GPU that is not Toppklass.
	bag.reset()
	bag.add("key_monsterkort", "utmarkt")
	await _tap(&"btn_a")
	boxes = await _talk_through([0])
	_expect(boxes[boxes.size() - 1].text == Loc.text("npc_grafikkort_grind_fail_grade") and not p.has_flag("crysis_open"), "a card below Toppklass is turned down (%s)" % _texts(boxes))
	await _frames(40)
	# The Toppklass card opens the gate, and he steps aside.
	bag.reset()
	bag.add("key_monsterkort", "toppklass")
	await _tap(&"btn_a")
	boxes = await _talk_through([0])
	_expect(boxes[boxes.size() - 2].text == Loc.text("npc_grafikkort_grind_pass_1") and boxes[boxes.size() - 1].text == Loc.text("npc_grafikkort_grind_pass_2") and p.has_flag("crysis_open"), "the real card opens the gate (%s)" % _texts(boxes))
	await _frames(10)
	_expect(not _ow.room.objects.has(grind) and _ow.room.objects.has(aside) and _ow.room.objects[aside].id == "grindvakten", "Grindvakten steps aside to (12,2)")
	await _frames(40)
	await _walk(&"btn_right", grind)  # the tile east of it is where he stands now, so a held key stops here
	_expect(_ow.tile == grind, "and the player walks up to the foot of the stairs (%s)" % str(_ow.tile))
	await _stand(stairs + Vector2i.LEFT, Vector2i.RIGHT, "G2")
	await _tap(&"btn_right")
	_expect(await _until(func() -> bool: return _ow.room.id == "G3", 3.0) and _ow.tile == Vector2i(11, 2), "and the stairs of G2 are open now: they lead up to G3 (%s %s)" % [_ow.room.id, str(_ow.tile)])
	await _frames(40)
	await _stand(grind + Vector2i.LEFT, Vector2i.RIGHT, "G2")
	# He keeps standing aside after a reload of the room, and talks in barks.
	await _stand(aside + Vector2i.DOWN, Vector2i.UP, "G2")
	_expect(_ow.room.objects.has(aside) and not _ow.room.objects.has(grind), "he stays aside when the room is entered again")
	# S8's rows: the dust hint at the G2 help post comes first, and the barks are what is left once that post is closed.
	await _tap(&"btn_a")
	boxes = await _talk_through()
	_expect(boxes.size() == 1 and boxes[0].text == Loc.text("npc_grafikkort_grind_hint_dust"), "he first hints at the G2 help post (%s)" % _texts(boxes))
	p.set_flag("help_g2_done")
	await _tap(&"btn_a")
	boxes = await _talk_through()
	_expect(boxes.size() == 1 and boxes[0].text in _variants("npc_grafikkort_grind_idle"), "and says an idle line (%s)" % _texts(boxes))
	# A new game puts him back.
	_fresh_game()
	_profile.flags.erase("crysis_open")
	_profile.standing_changed.emit()
	await _frames(3)
	_expect(_ow.room.objects.has(grind), "a new game puts him back in the gap")
	# Setting the flag moves him in the room you stand in, and a load brings the gate and the bag back with him.
	p.set_flag("crysis_open")
	await _frames(3)
	_expect(_ow.room.objects.has(aside), "setting the flag moves him in the room you stand in")
	bag.add("chip_amdo", "toppklass", 1)
	bag.equip(0)
	bag.add("con_kaffe", "utmarkt", 4)
	bag.add("key_garantibevis", "bra_produkt")
	m.rng.seed = 5
	m.cycle = 0
	m.start_cycle()
	p.set_hp(p.max_hp)
	var max_hp: int = p.max_hp
	var gear: Dictionary = p.gear.duplicate()
	var stacks: Array = bag.stacks.duplicate(true)
	var listings: Array = m.listings.duplicate(true)
	_expect(_save.write(true), "the game is written")
	var file := _saved()
	_expect(file.has("inventory") and file.has("equipment") and file.has("market") and file.flags.get("crysis_open") == true, "the file has the bag, the gear, the market and the gate flag")
	p.in_game = false  # a new game would autosave over the file we are about to load
	_fresh_game()
	await _frames(3)
	_expect(bag.stacks.is_empty() and not p.has_flag("crysis_open") and _ow.room.objects.has(grind), "a new game empties the bag, shuts the gate and puts him back")
	_expect(_save.load_game(), "the save loads")
	p.in_game = true
	await _frames(3)
	_expect(_same_list(bag.stacks, stacks) and bag.has_item("key_garantibevis") and bag.equipment.chip.item_id == "chip_amdo", "the bag, the key items and the worn chip come back")
	_expect(p.gear == gear and p.max_hp == max_hp and p.hp == max_hp, "and so do the gear bonus and the HP that the gear raised (%d of %d)" % [p.hp, p.max_hp])
	_expect(_same_list(m.listings, listings) and m.cycle == 1, "the market comes back with the same annonser")
	_expect(p.has_flag("crysis_open") and _ow.room.objects.has(aside), "the gate is open and Grindvakten is aside")
	_fresh_game()
	await _frames(3)


func _saved() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_save.path))
	return parsed if parsed is Dictionary else {}


func _check_bag_screen() -> void:
	var p := _profile
	var bag := _bag
	_fresh_game()
	await _stand(Vector2i(10, 5), Vector2i.UP, "S1")
	bag.add("chip_quadcore", "toppklass", 1)
	bag.add("con_kaffe", "bra_produkt", 2)
	bag.add("col_flakt", "bra_produkt", 1)
	bag.add("key_kabel", "bra_produkt")
	p.set_hp(5)
	await _tap(&"btn_b")
	await _wait_screen()
	var screen: CanvasLayer = _trade.screen
	_expect(screen.is_open and _ow.locked, "B opens the bag and locks the overworld")
	var labels: Array[String] = []
	for row in screen.rows:
		labels.append(row.label)
	_expect(labels[0] == "Utrustning" and labels.size() >= 9, "the bag lists the gear slots, then the stacks and the key items (%s)" % str(labels))
	_expect(screen.cursor == 1, "the cursor starts on the first slot, past the heading")
	# Equip the chip: move down to it and press A.
	var chip_row := -1
	for i in screen.rows.size():
		if screen.rows[i].label == "Hyfsad quadcore":
			chip_row = i
	_expect(chip_row >= 0, "the chip is listed")
	await _cursor_to(chip_row)
	_expect(screen.card_text().contains(_items.effect_lines("chip_quadcore", "toppklass")[0]), "its card shows the effect (%s)" % screen.card_text().replace("\n", " / "))
	await _tap(&"btn_a")
	await _frames(5)
	_expect(bag.equipment.has("chip") and bag.count("chip_quadcore") == 0 and p.gear.atk > 0, "A on gear puts it on and the bonus counts (atk %d)" % p.gear.atk)
	# Use the coffee.
	var coffee_row := -1
	for i in screen.rows.size():
		if screen.rows[i].label == "Kopp kaffe":
			coffee_row = i
	await _cursor_to(coffee_row)
	var hp_before: int = p.hp
	await _tap(&"btn_a")
	var boxes := await _talk_through()
	_expect(boxes.size() == 1 and boxes[0].text.begins_with("Du använde Kopp kaffe") and p.hp > hp_before and bag.count("con_kaffe") == 1, "A on a coffee heals and says so (%s, hp %d to %d)" % [_texts(boxes), hp_before, p.hp])
	await _wait_screen()
	# A key item and a collectible only show their card.
	var flakt_row := -1
	for i in screen.rows.size():
		if screen.rows[i].label.begins_with("Fläkt") or screen.rows[i].label.begins_with("Gammal"):
			flakt_row = i
	if flakt_row >= 0:
		await _cursor_to(flakt_row)
		await _tap(&"btn_a")
		await _frames(5)
		_expect(bag.count("col_flakt") == 1 and not _dialogue.active, "A on a collectible does nothing")
	# Take the chip off again by its slot.
	await _cursor_to(1)
	await _tap(&"btn_a")
	await _frames(5)
	_expect(not bag.equipment.has("chip") and bag.count("chip_quadcore") == 1 and p.gear.atk == 0, "A on a worn slot takes it off")
	await _close_screen()
	await _frames(40)
	_expect(not _ow.locked and not screen.is_open, "B closes the bag and gives the overworld back")
	# The cableless chip is marked in the bag until the cable is held.
	bag.remove("key_kabel", "", 1)
	bag.add("chip_amdo", "bra_produkt", 1, {"nocable": true})
	await _tap(&"btn_b")
	await _wait_screen()
	var tagged := false
	for row in screen.rows:
		tagged = tagged or String(row.label).contains(Loc.text("trade_nocable"))
	_expect(tagged, "cableless gear carries a tag in the bag")
	await _close_screen()
	await _frames(40)
	# The B of the Konami code (S12) is the code's, not a request for the bag: the code still fires.
	for action in [&"btn_up", &"btn_up", &"btn_down", &"btn_down", &"btn_left", &"btn_right", &"btn_left", &"btn_right", &"btn_b"]:
		await _press(action)
	await _frames(3)
	_expect(not _trade.screen.is_open and not _ow.locked, "the B that ends the Konami code's first nine inputs does not open the bag")
	await _press(&"btn_a")
	await _frames(3)
	_expect(_dialogue.active and _profile.has_flag("cheat_konami"), "and the A after it fires the code")
	await _talk_through()
	await _frames(40)
	await _tap(&"btn_b")
	await _wait_screen()
	_expect(_trade.screen.is_open, "a plain B opens the bag again afterwards")
	await _close_screen()
	# One B too many after backing out of the bag is not a request for it (L16): LEFT_GUARD_SEC, not only the frame it closed in.
	await _frames(12)
	await _tap(&"btn_b")
	await _frames(5)
	_expect(not _trade.screen.is_open and not _ow.locked, "a B tapped 0.2 s after the bag closed does not open it again")
	await _frames(40)
	await _tap(&"btn_b")
	await _wait_screen()
	_expect(_trade.screen.is_open, "and a B after the guard does")
	await _close_screen()
	await _frames(40)
	_fresh_game()


## Part 4: no line of a card is drawn over another. The effect line of a collectible ("Ingen effekt, bara stolthet") once ran
## under the value beside it, and no check could see it, so this measures the real labels of every item at every grade, with
## and without a count, and of this cycle's annonser and fynd posts.
func _check_card_layout() -> void:
	_fresh_game()
	var screen: Node = _trade.screen
	var cards: Array[Dictionary] = []
	var names: Array[String] = []
	for row in CsvTable.rows("res://data/items.csv"):
		for grade in GRADES:
			for counted in [false, true]:
				var stack := {"item_id": row.id, "grade": grade}
				if counted:
					stack["qty"] = 9
				cards.append(_trade._item_card(stack))
				names.append("%s %s%s" % [row.id, grade, " x9" if counted else ""])
			if _items.is_gear(row.id):
				cards.append(_trade._item_card({"item_id": row.id, "grade": grade, "nocable": true}))
				names.append("%s %s without the cable" % [row.id, grade])
	var posts: Array = _market.listings.duplicate()
	posts.append_array(_market.daily_posts())
	for listing: Dictionary in posts:
		cards.append(_trade._listing_card(listing))
		names.append("annons %s" % listing.id)
	_expect(cards.size() > 60, "the layout check has cards to look at (%d)" % cards.size())
	var card_height: float = _game.VIEW_SIZE.y - 4 - (screen.LIST_TOP + 7 * screen.ROW + screen.FRAME * 2 + screen.CARD_GAP)
	var stacked := 0
	for i in cards.size():
		screen._draw_card(cards[i])
		var left: PackedStringArray = screen._left.text.split("\n")
		var right: PackedStringArray = screen._right.text.split("\n") if screen._right.text != "" else PackedStringArray()
		if right.is_empty() and (cards[i].get("right", []) as Array).size() > 0:
			stacked += 1
		for row in mini(left.size(), right.size()):
			_expect(right[row] == "" or screen.FRAME + screen.text_width(left[row]) <= screen._right.position.x, "%s: the left line '%s' stays clear of '%s'" % [names[i], left[row], right[row]])
		var head_width: float = screen.text_width(screen._head.text)
		if screen._head_right.text != "":
			_expect(screen.FRAME + head_width < screen._head_right.position.x + screen._head_right.size.x - screen.text_width(screen._head_right.text), "%s: the name '%s' stays clear of the type" % [names[i], screen._head.text])
		if screen._icon.visible:
			_expect(screen.FRAME + head_width <= screen._icon.position.x, "%s: the name '%s' stays clear of the grade icon" % [names[i], screen._head.text])
		var body: PackedStringArray = screen._body.text.split("\n")
		for line in body:
			_expect(screen.text_width(line) <= screen.LIST_WIDTH - screen.FRAME * 2, "%s: the line '%s' fits the width of the card" % [names[i], line])
		_expect(screen._body.position.y + screen.TEXT_RISE + body.size() * screen.LINE <= card_height - 4, "%s: the text ends above the bottom of the card (%d lines from y %d, card %d)" % [names[i], body.size(), int(screen._body.position.y), int(card_height)])
		_expect_inside_card(screen, names[i])
	_expect(stacked > 0, "a card with a long effect puts its value on a line of its own (%d did)" % stacked)
	screen._draw_card({})


## Nothing a card draws on its left or right column, or its stars, reaches past the card's inner edge (`LIST_WIDTH - FRAME`, as far
## from the border as the text is on the left), and the stars keep `COLUMN_GAP` from the right column on their row. The price of an annons
## ("Pris: 100 upp-tummar") once ran out of the box, and the check above only compared the two columns with each other.
func _expect_inside_card(screen: Node, name: String) -> void:
	var edge: float = screen.LIST_WIDTH - screen.FRAME
	var left: PackedStringArray = screen._left.text.split("\n") if screen._left.text != "" else PackedStringArray()
	var right: PackedStringArray = screen._right.text.split("\n") if screen._right.text != "" else PackedStringArray()
	for line in left:
		_expect(screen.FRAME + screen.text_width(line) <= edge, "%s: the left line '%s' ends inside the card" % [name, line])
	for row in right.size():
		_expect(screen._right.position.x + screen.text_width(right[row]) <= edge, "%s: the right line '%s' ends inside the card (x %d, %d px wide, edge %d)" % [name, right[row], int(screen._right.position.x), int(screen.text_width(right[row])), int(edge)])
	var first_star: Control = screen._star_icons[0]
	if first_star.visible:
		var last_star: Control = screen._star_icons[screen.STARS - 1]
		_expect(last_star.position.x + last_star.size.x <= edge, "%s: the stars end inside the card" % name)
		var star_row := int(round((first_star.position.y - screen.STAR_DROP - screen._left.position.y) / screen.LINE))
		if star_row < right.size() and right[star_row] != "":
			_expect(last_star.position.x + last_star.size.x + screen.COLUMN_GAP <= screen._right.position.x, "%s: the stars keep clear of '%s'" % [name, right[star_row]])


## Part 4a: an annons card at every length of price. "Pris: 100 upp-tummar" is wider than the half of the card its column starts at,
## and the card once drew it out of the box, so this takes a member's annons (with and without the five-star discount, whose note is
## the longest left line), a clerk's post and every shown grade, and gives each the price of one digit, two, three and four. Up to three
## digits (the dearest annons of any cycle is a Toppklass gear piece, 308 at most) the right column stays beside the left one; longer, it
## goes below it, and in both nothing is drawn past the card's edge.
func _check_price_lengths() -> void:
	_fresh_game()
	var screen: Node = _trade.screen
	var member := {}
	var discounted := {}
	var clerk := {}
	var highest := 0
	for seed_value in range(1, 41):
		_market.rng.seed = seed_value
		_market.start_cycle()
		var posts: Array = _market.listings.duplicate()
		for retailer in RETAILERS:
			posts.append_array(_market.thread_listings(retailer))
		for listing: Dictionary in posts:
			highest = maxi(highest, _market.price_of(listing))
			if _market.is_clerk(listing):
				clerk = listing if clerk.is_empty() else clerk
			elif _market._archetype_of(String(listing.seller)) == "veteran" and discounted.is_empty():
				discounted = listing  # a veteran reaches five stars by selling: this one has them now, and asks 5 % less
				_market.seller_stars(listing)
				_market.sellers[String(listing.seller)]["stars"] = 5
			elif member.is_empty() and not _market.has_star_discount(listing):
				member = listing
	_expect(highest <= 999, "no annons of any cycle asks four digits (the dearest asks %d), so the card's columns always sit side by side" % highest)
	var found: bool = not member.is_empty() and not discounted.is_empty() and not clerk.is_empty() and _market.has_star_discount(discounted)
	_expect(found, "40 cycles hold a member's annons, a five-star veteran's (with the discount note) and a clerk's post to measure")
	var drawn := 0
	if not found:
		return
	for base: Dictionary in [member, discounted, clerk]:
		for grade in GRADES:
			for ask in [1, 2, 9, 10, 15, 99, 100, 150, 308, 999, 1000, 1234, 9999, 99999]:
				var listing := base.duplicate()
				listing["ask"] = ask
				listing["haggle"] = 0.0
				listing["shown"] = grade
				var price: int = _market.price_of(listing)
				var name := "%s annons, shown %s, asks %d" % [_market.seller_name(listing), grade, price]
				screen._draw_card(_trade._listing_card(listing))
				drawn += 1
				_expect(screen.card_text().contains(Loc.plural("npc_marknad_card_ask", price)), "%s: the card says the price (%s)" % [name, screen.card_text().replace("\n", " / ")])
				_expect_inside_card(screen, name)
				if price <= 999:
					_expect(screen._right.text != "", "%s: the price stays in the right column" % name)
	_expect(drawn == 3 * GRADES.size() * 14, "every length of price was drawn on every kind of card (%d)" % drawn)
	screen._draw_card({})


## Part 4b: the list of Marknad's boards and the retailers' threads on the row strip. Every title of every cycle fits beside its price
## (a clipped title would hide the joke), the four rows and the card under them fit the view, and a screen without strips (the bag,
## the sell spot, the Dagens fynd board) still has its text rows where they were.
func _check_strip_layout() -> void:
	_fresh_game()
	var screen: Node = _trade.screen
	var worst_gap := 1000.0
	var worst_title := ""
	var seen := 0
	for seed_value in range(1, 41):
		_market.rng.seed = seed_value
		_market.start_cycle()
		var posts: Array = _market.listings.duplicate()
		for retailer in RETAILERS:
			posts.append_array(_market.thread_listings(retailer))
		for listing: Dictionary in posts:
			var room: float = screen.strip_title_room(str(_market.price_of(listing)))
			var gap: float = room - screen.text_width(_market.title_of(listing))
			seen += 1
			if gap < worst_gap:
				worst_gap = gap
				worst_title = "%s at %d" % [_market.title_of(listing), _market.price_of(listing)]
	_expect(seen > 600 and worst_gap >= 0.0, "every title on a strip fits beside its price, in 40 cycles (%d listings, the tightest '%s' with %d px to spare)" % [seen, worst_title, int(worst_gap)])
	var entries: Array[Dictionary] = _market.listings.slice(0, 5)
	screen.open("Marknad", _trade._listing_rows(entries), 4, 0, true, true)
	_expect(screen._strip_mode and screen._list.size.y == 4 * screen.STRIP_H + screen.STRIP_PAD * 2, "a strip list is four rows of 16 px in its panel (%d px)" % int(screen._list.size.y))
	var min_card: float = _game.VIEW_SIZE.y - 4 - (screen.LIST_TOP + 7 * screen.ROW + screen.FRAME * 2 + screen.CARD_GAP)
	_expect(screen._card.size.y >= min_card, "and the card under it is as tall as the one under the bag's seven text rows (%d, least %d)" % [int(screen._card.size.y), int(min_card)])
	var drawn := 0
	for i in 4:
		if screen._strips[i].visible and screen._row_labels[i].text == _market.title_of(entries[i]) and screen._row_rights[i].text == str(_market.price_of(entries[i])) and screen._strip_icons[i].visible:
			drawn += 1
	_expect(drawn == 4 and not screen._strips[4].visible and not screen._cursor_sprite.visible, "each of the four rows shows its strip, item icon, title and price, and the cursor arrow is not drawn (%d)" % drawn)
	_expect(screen._strips[0].texture != screen._strips[1].texture and screen._strips[1].texture == screen._strips[2].texture, "the row under the cursor is on the brown strip, the others on the plain one")
	_expect(screen._more_down.visible and not screen._more_up.visible, "a fifth annons shows the arrow down")
	screen.close()
	var rows: Array[Dictionary] = []
	for stack in [{"label": "Hyfsad quadcore", "right": "Bud: 30", "card": {}}, {"label": "Kopp kaffe", "right": "Bud: 3", "card": {}}]:
		rows.append(stack)
	screen.open("Marknad", rows, 6, 0, true)
	_expect(not screen._strip_mode and not screen._strips[0].visible and screen._list.size.y == 6 * screen.ROW + screen.FRAME * 2, "a market list opened without strips stays text rows (%d px)" % int(screen._list.size.y))
	_expect(screen._row_labels[0].position == Vector2(screen.TEXT_X, screen.FRAME - screen.TEXT_RISE) and not screen._row_labels[0].clip_text and screen._cursor_sprite.visible, "with its text and cursor where they were")
	screen.close()


## Part 4c: no text row of the bag runs into its right-hand text. "Kylare: Kompressorkylare VapoKyl" once ran under "Utrustad"
## on the equipment list (29 Oct) and neither could be read: a worn piece's row has no tag and shows every gear name whole, and a
## row too long for its room (a cableless piece, a long name beside its count) is cut with an ellipsis, measured on the labels the
## screen draws.
func _check_row_layout() -> void:
	var screen: Node = _trade.screen
	var cut := 0
	for item in CsvTable.rows("res://data/items.csv"):
		if not _items.is_gear(item.id):
			continue
		var slot := String(_items.effects(item.id).slot)
		for cable in [true, false]:
			_fresh_game()
			if cable:
				_bag.add("key_kabel", "bra_produkt")
			_bag.add(item.id, "toppklass", 1, {} if cable else {"nocable": true})
			_bag.equip(_bag.stacks.size() - 1)
			var rows: Array[Dictionary] = _trade._bag_rows()
			var slot_row: Dictionary = {}
			for i in rows.size():
				if _trade._targets[i].kind == "slot" and _trade._targets[i].slot == slot:
					slot_row = rows[i]
			var label := String(slot_row.get("label", ""))
			var shown: String = screen.fit_text(label, screen.row_room(slot_row))
			if cable:
				_expect(String(slot_row.get("right", "?")) == "" and shown == label and label.contains(Loc.text("item_%s_name" % item.id)), "%s worn: its row shows the whole name with no tag ('%s')" % [item.id, shown])
			elif shown != label:
				cut += 1
				_expect(shown.ends_with(screen.ELLIPSIS) and screen.text_width(shown) <= screen.row_room(slot_row), "%s worn without the cable: the row is cut to its room ('%s')" % [item.id, shown])
	_expect(cut > 0, "some cableless pieces are cut to fit (%d)" % cut)
	# The drawn labels: a worn VapoKyl whole, a worn cableless Stabil 750 cut, a cableless dualcore beside its count.
	_fresh_game()
	await _stand(Vector2i(10, 5), Vector2i.UP, "S1")
	for entry in [["cool_vapokyl", "toppklass", 1, {}], ["psu_stabil", "bra_produkt", 1, {"nocable": true}]]:
		_bag.add(entry[0], entry[1], entry[2], entry[3])
		_bag.equip(_bag.stacks.size() - 1)
	_bag.add("chip_dualcore", "missar_malet", _game.const_int("STACK_MAX"), {"nocable": true})
	await _tap(&"btn_b")
	await _wait_screen()
	var whole := "%s: %s" % [Loc.text(_items.SLOT_KEYS["cooler"]), Loc.text("item_cool_vapokyl_name")]
	var drawn: Array[String] = []
	var ellipses := 0
	for i in screen.MAX_ROWS:
		var label: Label = screen._row_labels[i]
		if not label.visible:
			continue
		drawn.append(label.text)
		ellipses += 1 if label.text.ends_with(screen.ELLIPSIS) else 0
		var right: String = screen._row_rights[i].text
		var limit: float = screen.RIGHT_EDGE - (screen.text_width(right) + screen.ROW_GAP if right != "" else 0.0)
		_expect(label.position.x + screen.text_width(label.text) <= limit, "the row '%s' ends clear of '%s' (%d px, limit %d)" % [label.text, right, int(label.position.x + screen.text_width(label.text)), int(limit)])
	_expect(drawn.has(whole), "the cooler's row reads '%s' whole (%s)" % [whole, str(drawn)])
	_expect(ellipses >= 1, "and a row too long is cut with an ellipsis (%s)" % str(drawn))
	await _close_screen()
	await _frames(40)
	_fresh_game()
	_rows_checked = true


func _check_battle_items() -> void:
	var bag := _bag
	_fresh_game()
	bag.add("con_kaffe", "bra_produkt", 3)
	bag.add("chip_amdo", "toppklass", 1)
	bag.equip(1)
	var state: Dictionary = _session._player_state()
	_expect(state.inventory.size() == 1 and state.inventory[0].item_id == "con_kaffe" and state.inventory[0].qty == 3, "the battle gets the bag's stacks (%s)" % str(state.inventory))
	_expect(state.equipment.chip == "chip_amdo" and state.atk == _profile.atk, "and the worn ids and the geared attack")
	_profile.likes = 50
	_session._on_resolved({"kind": "wild"}, {}, {"outcome": "win", "hp": _profile.hp, "likes": 7, "points": 5, "items_gained": [{"item_id": "con_pizza", "grade": "utmarkt", "qty": 1}], "items_lost": [{"item_id": "con_kaffe", "grade": "bra_produkt", "qty": 2}], "respawn": false})
	_expect(bag.count("con_kaffe") == 1 and bag.count("con_pizza", "utmarkt") == 1 and _profile.likes == 57, "what a battle used and won goes to the bag")
	_fresh_game()


# ---- helpers ----

## Part 5: the fixes of the v0.3.0 review for Marknad, the retailers and the bag (batch D): the singular upp-tumme (M7), the
## Returkvitto whose purchase is gone (M8), the lines that were written but never played (M5), the wording of L8, L10 and L13.
func _check_review_d() -> void:
	var m := _market
	var bag := _bag
	_fresh_game()
	for prefix: String in ["npc_marknad_card_ask", "npc_marknad_warranty_refund", "npc_marknad_sell_offer", "npc_marknad_sell_done", "npc_fynd_webhallon_flash", "npc_fynd_netoffnet_return_done", "trade_receipt_covers"]:
		var one := Loc.plural(prefix, 1, {"item": "Kopp kaffe"}).replace("\n", " ")
		var many := Loc.plural(prefix, 7, {"item": "Kopp kaffe"}).replace("\n", " ")
		_expect(Loc.has(prefix + "_one") and Loc.has(prefix + "_other") and not Loc.has(prefix), "%s is a singular and a plural" % prefix)
		_expect(one.contains("1 upp-tumme") and not one.contains("upp-tummar") and many.contains("7 upp-tummar"), "%s says 1 upp-tumme and 7 upp-tummar (%s | %s)" % [prefix, one, many])
	_expect(Loc.text("listing_l11_desc") == Loc.text("item_key_garantibevis_desc"), "the Garantibevis listing says what the item says (%s)" % Loc.text("listing_l11_desc").replace("\n", " / "))
	_expect(Loc.text("community_fynd_confirm").contains("Dagens fynd"), "the Dagens fynd confirmation capitalises the name")
	_expect(Loc.text("npc_marknad_rules_3").contains("Få affärer men fem stjärnor?"), "Regel 2 keeps the contrast of few sales and five stars")
	# The Vitvaror theme is the forum's own, so no retailer mentions it: Eljätten's fourth bark, its see-also, went with the Doom quest
	# (Dennis, 29 Oct).
	_expect(Loc.series("npc_fynd_eljatten_idle").size() == 3 and not Loc.has("npc_fynd_unet_stock") and not Loc.has("npc_fynd_eljatten_vitvaror"), "Eljätten has three barks and no Vitvaror line, and Unet has no stock line to play")

	# Inventory.remove: the bag drains its part-full stack first, the key list its oldest entry (a receipt is its own entry).
	bag.add("con_kaffe", "bra_produkt", 10)
	_expect(bag.stacks.size() == 2 and bag.remove("con_kaffe", "", 1) == 1 and bag.stacks.size() == 1 and bag.stacks[0].qty == 9, "the bag drains the part-full stack first, so no slot is wasted (%s)" % str(bag.stacks))
	var award: String = _items.award_of("key_returkvitto")
	bag.add("key_returkvitto", award, 1, {"covers": {"item_id": "con_kaffe", "grade": "bra_produkt", "paid": 12}})
	bag.add("key_returkvitto", award, 1, {"covers": {"item_id": "con_pizza", "grade": "bra_produkt", "paid": 24}})
	_expect(bag.remove("key_returkvitto", "", 1) == 1 and bag.keys.size() == 1 and bag.keys[0].covers.item_id == "con_pizza", "the key list gives up its oldest receipt first (%s)" % str(bag.keys))
	_fresh_game()

	# Trade._haggle on an annons that is gone (rank Medlem, so the rank is not what stops it).
	_profile.points = _profile.threshold(_game.const_int("HAGGLE_MIN_RANK"))
	var withdrawn := _craft("d_withdrawn", "con_kaffe", "marknad", "s01", "legit", 20, {"state": "gone"})
	m.listings.append(withdrawn)
	_trade._haggle(withdrawn)
	var gone_boxes := await _talk_through()
	_expect(gone_boxes.size() == 1 and gone_boxes[0].text == Loc.text("npc_marknad_gone"), "haggling on an annons that is gone says so, not a refusal (%s)" % _texts(gone_boxes))
	_fresh_game()

	# M7 in the flow: an Undvik tub of paste fetches 1 upp-tumme, and the offer and the receipt of the sale say so.
	_expect(m.sell_value("col_kylpasta", "undvik") == 1, "a Tom tub kylpasta of grade Undvik fetches 1 upp-tumme (%d)" % m.sell_value("col_kylpasta", "undvik"))
	bag.add("col_kylpasta", "undvik", 1)
	_profile.set_flag("seen_marknad_rules")
	await _stand(_tile_of("M1", "sell_m1") + Vector2i.DOWN, Vector2i.UP, "M1")
	await _tap(&"btn_a")
	await _talk_through()
	await _wait_screen()
	_expect(_trade.screen.rows[0].right == "Bud: 1", "the sell list labels the offer (%s)" % _trade.screen.rows[0].right)
	await _tap(&"btn_a")
	var boxes := await _talk_through([0])
	_expect(boxes[0].text == "En medlem bjuder 1 upp-tumme\nför Tom tub kylpasta.", "the offer says 1 upp-tumme (%s)" % _texts(boxes))
	_expect(boxes[boxes.size() - 1].text == "Sålt! Du fick 1 upp-tumme.", "and so does the sale (%s)" % _texts(boxes))
	await _frames(40)

	# M8: the return desk with a receipt whose purchase is gone.
	_fresh_game()
	var slip := {"covers": {"item_id": "con_kaffe", "grade": "bra_produkt", "paid": 12}}
	bag.add("key_returkvitto", _items.award_of("key_returkvitto"), 1, slip)
	await _stand(_tile_of("F1", "deal_netoffnet") + Vector2i.DOWN, Vector2i.UP, "F1")
	await _tap(&"btn_a")
	boxes = await _talk_through([1])  # the greeting, then Nej to tearing it up
	_expect(boxes.size() == 2 and boxes[1].text == "Kvittot gäller Kopp kaffe.\nVaran är borta. Ska jag riva det?", "the clerk says the purchase is gone and offers to tear the receipt up (%s)" % _texts(boxes))
	_expect(bag.has_item("key_returkvitto"), "Nej keeps the receipt")
	await _wait_screen()
	await _close_screen()
	await _frames(40)
	await _tap(&"btn_a")
	boxes = await _talk_through([0])  # a bark, then Ja
	_expect(boxes.size() == 3 and boxes[2].text == Loc.text("npc_fynd_netoffnet_return_torn"), "Ja has it torn up, and the clerk says so (%s)" % _texts(boxes))
	_expect(not bag.has_item("key_returkvitto") and m.return_state() == "none", "and the receipt is gone")
	await _wait_screen()
	await _close_screen()
	await _frames(40)
	bag.add("key_returkvitto", _items.award_of("key_returkvitto"), 1, slip)
	bag.add("con_kaffe", "bra_produkt", 1)
	await _tap(&"btn_a")
	boxes = await _talk_through([1])  # a good receipt gets the ordinary return prompt
	_expect(boxes[boxes.size() - 1].text == Loc.text("npc_fynd_netoffnet_return_prompt"), "a receipt whose purchase is held still gets the ordinary prompt (%s)" % _texts(boxes))
	await _wait_screen()
	await _close_screen()
	await _frames(40)

	# M5: an annons that is gone says so, and Unet's last unit sells out.
	_fresh_game()
	var gone := _craft("d_gone", "con_kaffe", "marknad", "s01", "legit", 20, {"state": "gone"})
	m.listings.append(gone)
	_trade._buy(gone)
	boxes = await _talk_through()
	_expect(boxes.size() == 1 and boxes[0].text == Loc.text("npc_marknad_gone") and bag.count("con_kaffe") == 0, "buying an annons that is gone says so (%s)" % _texts(boxes))
	var last := _craft("d_last", "chip_intal", "unet", "clerk_unet", "bargain", 40)
	m.listings.append(last)
	_trade._buy(last)
	boxes = await _talk_through()
	_expect(boxes.size() == 3 and boxes[2].text == Loc.text("npc_fynd_unet_soldout") and boxes[2].speaker == "Unet-expediten" and last.state != "open", "the last unit of a post at Unet sells out, and the clerk counts it (%s)" % _texts(boxes))
	await _frames(40)
	_fresh_game()


## Part 6: Överklockaren's Voltpryl (docs/GDD-items.md, the volt gear of the Concept Pack). The row and the card say what the
## battle does, no drop and no retailer or annons carries it, and he sells it: the offer comes after the talk, a Ja pays the
## fair value and asks again, a Nej or a poor player or a full bag ends it, and selling one back loses Likes.
func _check_volt() -> void:
	var p := _profile
	var m := _market
	var bag := _bag
	_fresh_game()
	var row: Dictionary = _items.get_item("con_voltpryl")
	_expect(row.get("type") == "consumable" and row.get("award") == "bra_produkt" and int(row.get("fair_value_likes", "0")) == 20, "con_voltpryl is a Bra produkt consumable of 20 upp-tummar (%s)" % str(row))
	_expect(String(row.get("source", "")) == "npc:overklockaren" and not String(row.get("source", "")).split(";").has("drop"), "and only Överklockaren has it, no drop (%s)" % row.get("source", ""))
	var lines: Array = _items.effect_lines("con_voltpryl", "bra_produkt")
	var want_lines := ["%d gånger skadan av Argumentera" % roundi(_game.const_float("VOLT_POWER")), "Smäller %d %%: -%d %% av max HP" % [roundi(_game.const_float("VOLT_BACKFIRE_CHANCE") * 100.0), roundi(_game.const_float("VOLT_BACKFIRE_PCT") * 100.0)]]
	_expect(lines == want_lines, "the card says how many times an Argumentera and the odds (%s)" % str(lines))
	_expect(_items.effects("con_voltpryl").has("volt") and _items.effects("con_voltpryl").has("backfire"), "and the effect names the hit and the backfire")
	for listing in CsvTable.rows("res://data/listings.csv"):
		_expect(listing.item_id != "con_voltpryl", "%s does not sell the Voltpryl" % listing.id)
	for pickup in CsvTable.rows("res://data/pickups.csv"):
		_expect(pickup.item_id != "con_voltpryl", "pickup %s does not hold the Voltpryl" % pickup.id)
	_expect(m.sell_value("con_voltpryl", "bra_produkt") < _items.fair("con_voltpryl", "bra_produkt"), "a member offers less than the shop asks (%d against %d)" % [m.sell_value("con_voltpryl", "bra_produkt"), _items.fair("con_voltpryl", "bra_produkt")])
	bag.add("con_voltpryl", "bra_produkt", 1)
	_expect(bag.use(0).get("reason") == "cant_use" and bag.count("con_voltpryl") == 1, "outside a battle it cannot be used and is kept")
	bag.reset()

	var sales: Array[int] = []
	_trade.npc_bought.connect(func(npc: String, item: String, price: int) -> void: sales.append(price if npc == "overklockaren" and item == "con_voltpryl" else -1))
	_profile.flags.erase("met_overklockaren")
	_dialogue.flags.erase("met_overklockaren")
	p.likes = 100
	var over: Vector2i = _tile_of("K1", "overklockaren")
	var ask := Loc.text("npc_kylning_over_shop_ask", {"price": 20})
	var more := Loc.text("npc_kylning_over_shop_more", {"price": 20})
	await _stand(over + Vector2i.DOWN, Vector2i.UP, "K1")
	# The first talk: five boxes of greeting, then the offer. Nej.
	await _tap(&"btn_a")
	var boxes := await _talk_through([1])
	_expect(boxes.size() == 6 and boxes[0].text == Loc.text("npc_kylning_over_greet_1") and boxes[4].text == Loc.text("npc_kylning_over_greet_5") and boxes[5].text == ask, "the first talk is five boxes of greeting and the offer (%s)" % _texts(boxes))
	_expect(boxes[5].speaker == "Överklockaren" and bag.stacks.is_empty() and p.likes == 100 and sales.is_empty(), "the offer is his, and Nej buys nothing")
	await _frames(40)
	# A later talk: his line, the offer, Ja, his thanks, the offer again, Nej.
	await _tap(&"btn_a")
	boxes = await _talk_through([0, 1])
	var at := boxes.size() - 1
	_expect(at >= 3 and boxes[at].text == more and boxes[at - 1].text in _variants("npc_kylning_over_shop_sold") and boxes[at - 2].text == ask, "a later talk offers one, thanks for it and offers one more (%s)" % _texts(boxes))
	_expect(bag.count("con_voltpryl", "bra_produkt") == 1 and bag.stacks.size() == 1 and p.likes == 80 and sales == [20], "Ja pays 20 and puts one Voltpryl in the bag (%d Likes, %s)" % [p.likes, str(sales)])
	await _frames(40)
	# Ja twice: two in one stack.
	await _tap(&"btn_a")
	boxes = await _talk_through([0, 0, 1])
	_expect(bag.count("con_voltpryl") == 3 and bag.stacks.size() == 1 and p.likes == 40 and sales == [20, 20, 20], "he asks again after a sale, so two Ja buy two (%d in the bag, %d Likes)" % [bag.count("con_voltpryl"), p.likes])
	await _frames(40)
	# Too few upp-tummar: his line, and nothing is taken.
	p.likes = 19
	await _tap(&"btn_a")
	boxes = await _talk_through([0])
	_expect(boxes[boxes.size() - 1].text == Loc.text("npc_kylning_over_shop_poor") and p.likes == 19 and bag.count("con_voltpryl") == 3, "19 upp-tummar buy nothing and he says why (%s)" % _texts(boxes))
	await _frames(40)
	# A full bag: his line, and nothing is taken.
	bag.reset()
	p.likes = 100
	for grade in GRADES:
		for id: String in _items.table():
			if bag.stacks.size() < 12 and _items.type_of(id) == "collectible":
				bag.add(id, grade, 1)
	_expect(bag.stacks.size() == 12 and not bag.can_add("con_voltpryl", "bra_produkt"), "the bag is full for the next test")
	await _tap(&"btn_a")
	boxes = await _talk_through([0])
	_expect(boxes[boxes.size() - 1].text == Loc.text("npc_kylning_over_shop_full") and p.likes == 100 and sales.size() == 3, "a full bag takes none and he says so (%s)" % _texts(boxes))
	await _frames(40)
	# Eight in the bag: the ninth fills the stack, the tenth starts another, and the talk leaves the overworld free again.
	bag.reset()
	bag.add("con_voltpryl", "bra_produkt", 8)
	p.likes = 100
	await _tap(&"btn_a")
	boxes = await _talk_through([0, 0, 1])
	_expect(bag.count("con_voltpryl") == 10 and bag.stacks.size() == 2 and p.likes == 60, "the ninth fills a stack and the tenth starts a second (%d, %d stacks, %d Likes)" % [bag.count("con_voltpryl"), bag.stacks.size(), p.likes])
	_expect(not _ow.locked and not _trade._busy, "and the overworld is free when the talk is over")
	await _check_volt_sample(over, ask)
	_fresh_game()
	await _frames(3)


## The free sample (not a quest step): the talk after the K2 help post is answered right hands over one Voltpryl, once.
## With a full bag he says so and the sample waits for the next talk with room.
func _check_volt_sample(over: Vector2i, ask: String) -> void:
	var p := _profile
	var bag := _bag
	_fresh_game()
	await _frames(3)
	var gifts: Array[String] = []
	var sales: Array[int] = []
	_trade.npc_gave.connect(func(npc: String, item: String) -> void: gifts.append("%s:%s" % [npc, item]))
	_trade.npc_bought.connect(func(_npc: String, _item: String, price: int) -> void: sales.append(price))
	for key in ["npc_kylning_over_sample_1", "npc_kylning_over_sample_2", "npc_kylning_over_sample_got", "npc_kylning_over_sample_full"]:
		_expect(Loc.has(key), "the sample text %s exists" % key)
	var sample_1 := Loc.text("npc_kylning_over_sample_1")
	var sample_2 := Loc.text("npc_kylning_over_sample_2")
	var got := Loc.text("npc_kylning_over_sample_got", {"item": _items.name_of("con_voltpryl")})
	var full := Loc.text("npc_kylning_over_sample_full")
	var thanks := Loc.text("npc_kylning_over_after_help")
	_expect(got == "Du fick en Voltpryl.", "the receipt names the item (%s)" % got)
	p.likes = 100
	p.set_flag("met_overklockaren")
	await _stand(over + Vector2i.DOWN, Vector2i.UP, "K1")
	# The post is closed unsolved (or open): no sample, however often he is asked.
	p.set_flag("help_k2_done")
	var boxes: Array[Dictionary] = []
	for i in 2:
		await _tap(&"btn_a")
		boxes = await _talk_through([1])
		_expect(not _said(boxes, sample_1) and not _said(boxes, thanks) and not p.has_flag("got_volt_sample") and bag.stacks.is_empty() and gifts.is_empty(), "talk %d before the post is solved: no sample (%s)" % [i + 1, _texts(boxes)])
		await _frames(40)
	# Solved: his thanks, the two sample boxes, the receipt, then the offer as always. Nej.
	p.set_flag("help_k2_solved")
	await _tap(&"btn_a")
	boxes = await _talk_through([1])
	_expect(boxes.size() == 5 and boxes[0].text == thanks and boxes[1].text == sample_1 and boxes[2].text == sample_2 and boxes[3].text == got and boxes[4].text == ask, "the thanks talk is his thanks, the sample, the receipt and the offer (%s)" % _texts(boxes))
	_expect(boxes.size() == 5 and boxes[1].speaker == "Överklockaren" and boxes[2].speaker == "Överklockaren" and boxes[3].speaker == "" and boxes[4].speaker == "Överklockaren", "the sample is his and the receipt is not (%s)" % [str(boxes.map(func(b: Dictionary) -> String: return b.speaker))])
	_expect(bag.count("con_voltpryl", "bra_produkt") == 1 and bag.stacks.size() == 1 and p.likes == 100, "one Voltpryl is in the bag and it cost nothing (%d, %d Likes)" % [bag.count("con_voltpryl"), p.likes])
	_expect(p.has_flag("got_volt_sample") and p.has_flag("heard_after_help_k2") and gifts == ["overklockaren:con_voltpryl"] and sales.is_empty(), "it is remembered, announced as a gift and not as a sale (%s, %s)" % [str(gifts), str(sales)])
	_expect(not _ow.locked and not _trade._busy, "and the overworld is free when the talk is over")
	await _frames(40)
	# Once: later talks only offer.
	for i in 3:
		await _tap(&"btn_a")
		boxes = await _talk_through([1])
		_expect(not _said(boxes, sample_1) and not _said(boxes, got) and bag.count("con_voltpryl") == 1 and gifts.size() == 1, "later talk %d gives no second sample (%s)" % [i + 1, _texts(boxes)])
		await _frames(40)
	# A full bag at the thanks talk: he says so, nothing is given and the flag stays down.
	bag.reset()
	gifts.clear()
	p.flags.erase("got_volt_sample")
	p.flags.erase("heard_after_help_k2")
	for grade in GRADES:
		for id: String in _items.table():
			if bag.stacks.size() < 12 and _items.type_of(id) == "collectible":
				bag.add(id, grade, 1)
	_expect(bag.stacks.size() == 12 and not bag.can_add("con_voltpryl", "bra_produkt"), "the bag is full for the sample test")
	await _tap(&"btn_a")
	boxes = await _talk_through([1])
	_expect(boxes.size() == 3 and boxes[0].text == thanks and boxes[1].text == full and boxes[1].speaker == "Överklockaren" and boxes[2].text == ask, "with a full bag he thanks, says there is no room and offers (%s)" % _texts(boxes))
	_expect(bag.count("con_voltpryl") == 0 and not p.has_flag("got_volt_sample") and gifts.is_empty() and p.has_flag("heard_after_help_k2"), "nothing was given, and he does not thank twice")
	await _frames(40)
	# Room again: the next talk hands it over after whatever he says first.
	bag.reset()
	await _tap(&"btn_a")
	boxes = await _talk_through([1])
	var at := _index_of(boxes, sample_1)
	_expect(at >= 0 and boxes.size() == at + 4 and boxes[at + 1].text == sample_2 and boxes[at + 2].text == got and boxes[at + 3].text == ask and not _said(boxes, thanks), "with room he gives it in the next talk (%s)" % _texts(boxes))
	_expect(bag.count("con_voltpryl", "bra_produkt") == 1 and p.has_flag("got_volt_sample") and gifts == ["overklockaren:con_voltpryl"], "and it is given once (%s)" % str(gifts))
	await _frames(40)
	# The sample does not replace the shop: the next Voltpryl costs 20 as before.
	await _tap(&"btn_a")
	boxes = await _talk_through([0, 1])
	_expect(bag.count("con_voltpryl") == 2 and p.likes == 80 and sales == [20] and gifts.size() == 1, "after the sample he still sells at 20 (%d in the bag, %d Likes, %s)" % [bag.count("con_voltpryl"), p.likes, str(sales)])


func _said(boxes: Array[Dictionary], text: String) -> bool:
	return _index_of(boxes, text) >= 0


func _index_of(boxes: Array[Dictionary], text: String) -> int:
	for i in boxes.size():
		if boxes[i].text == text:
			return i
	return -1


func _texts(boxes: Array[Dictionary]) -> String:
	var out: Array[String] = []
	for b in boxes:
		out.append(String(b.text).replace("\n", " / "))
	return " | ".join(out)


func _variants(prefix: String) -> Array[String]:
	var out: Array[String] = []
	for key in Loc.series(prefix):
		out.append(Loc.text(key))
	return out


func _tile_of(room_id: String, object_id: String) -> Vector2i:
	var room: RefCounted = _rooms[room_id]
	for row in CsvTable.rows("res://data/objects.csv"):
		if row.room == room_id and row.id == object_id:
			return Vector2i(int(row.col), int(row.row))
	_expect(false, "%s has %s" % [room_id, object_id])
	return Vector2i.ZERO


func _row_of(retailer: String, item_id: String) -> int:
	var posts: Array = _market.thread_listings(retailer)
	for i in posts.size():
		if posts[i].item_id == item_id:
			return i
	return -1


func _stand_at_board(board: int) -> void:
	var ids := ["annons_m1_1", "annons_m1_2", "annons_m2_1", "annons_m2_2"]
	var rooms := ["M1", "M1", "M2", "M2"]
	await _stand(_tile_of(rooms[board], ids[board]) + Vector2i.DOWN, Vector2i.UP, rooms[board])


func _stand(at: Vector2i, facing: Vector2i, room_id: String) -> void:
	_ow.start(room_id, at, facing)
	await _frames(3)


## Holds a direction until the player stands on `to` (or a second passes).
func _walk(action: StringName, to: Vector2i) -> void:
	Input.action_press(action)
	var until := _clock.seconds + 1.5
	while _clock.seconds < until and _ow.tile != to:
		await process_frame
	Input.action_release(action)
	await _frames(2)
	await _until(func() -> bool: return not _ow.is_moving(), 1.0)


## Plays the dialogue that opens within `wait` s (or is open) with real key presses and returns the boxes in the order they
## were read, each as {speaker, text, options}. At each choice `picks` gives the option to take (default the first).
func _talk_through(arg: Variant = [], wait := 1.0) -> Array[Dictionary]:
	var picks: Array = []
	if arg is Array:
		picks = (arg as Array).duplicate()
	else:
		wait = float(arg)
	var seen: Array[Dictionary] = []
	var box: DialogueBox = _dialogue._box
	await _until(func() -> bool: return _dialogue.active, wait)
	var until := _clock.seconds + 90.0
	while _dialogue.active and _clock.seconds < until:
		match box.state:
			DialogueBox.State.TYPING:
				await _press(&"btn_a")
			DialogueBox.State.WAIT:
				seen.append(_snapshot(box))
				await _press(&"btn_a")
			DialogueBox.State.CHOOSING:
				seen.append(_snapshot(box))
				var pick: int = int(picks.pop_front()) if not picks.is_empty() else 0
				for i in pick:
					await _press(&"btn_down")
				await _press(&"btn_a")
			_:
				await process_frame
	return seen


func _snapshot(box: DialogueBox) -> Dictionary:
	var screen: Variant = _trade.screen if _trade != null else null
	return {
		"speaker": box.get_node("%Name").text if box.get_node("%Tab").visible else "",
		"text": box.get_node("%Text").text,
		"options": box.get_node("%ChoiceText").text if box.state == DialogueBox.State.CHOOSING else "",
		# The answers drawn as buttons (the Marknad's questions): their texts, the flat ones, where the row is, and the box it must stay clear of.
		"buttons": box._button_mode and box._button_row.visible,
		"button_texts": box._button_row.get_children().map(func(b: Node) -> String: return (b.get_child(0) as Label).text),
		"button_dim": box._dim.duplicate(),
		"button_rect": Rect2(box._button_row.position, Vector2(box._button_row.get_children().back().position.x + box._button_row.get_children().back().size.x, 16)) if box._button_row.get_child_count() > 0 else Rect2(),
		"box_top": box.get_node("%Box").position.y,
		"reveal": screen._reveal.visible if screen != null else null,
		# Where the trade screen's list and card are while this box is up (null before the screen exists).
		"list_shown": screen._list.visible if screen != null else null,
		"card_top": screen._card.position.y if screen != null else null,
	}


## Waits until the trade screen is open and listening (no dialogue, every key let go).
func _wait_screen() -> void:
	var ok := await _until(func() -> bool: return _trade.screen.is_open and _trade.screen._waiting and _trade.screen._armed and not _dialogue.active, 6.0)
	_expect(ok, "the trade screen is open and waiting")


## Moves the list cursor to `row` with real key presses (headings are skipped, so it counts rows, not presses).
func _cursor_to(row: int) -> void:
	var guard := 0
	while _trade.screen.cursor != row and guard < 40:
		await _tap(&"btn_down" if _trade.screen.cursor < row else &"btn_up")
		guard += 1


func _close_screen() -> void:
	await _wait_screen()
	await _tap(&"btn_b")
	await _until(func() -> bool: return not _trade.screen.is_open, 2.0)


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


func _cleanup() -> void:
	for path in [SAVE_PATH, SAVE_PATH + ".bad", SAVE_PATH + ".tmp"]:
		DirAccess.remove_absolute(path)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


## Waits until `cond` holds or `sec` game seconds pass; returns whether it held.
func _until(cond: Callable, sec: float) -> bool:
	var until := _clock.seconds + sec
	while _clock.seconds < until:
		if cond.call():
			return true
		await process_frame
	return cond.call()
