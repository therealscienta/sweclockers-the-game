# res://scripts/trade.gd
class_name Trade
extends Node
## Everything the player does with the bag and the markets (S9, docs/GDD-tech.md section 18), as a listener on the
## overworld like `Community` and `Session`: the annonstavlor and the sell spot of Marknad, the deal posts of the five
## retailers in Fyndtrådar, the bag (btn_b), pickups, and Grindvakten's Crysis gate. The overworld knows nothing of any of
## it; the rules are `Market` and `Inventory`, the list is `TradeScreen`, every question and answer is a `Dialogue` box.
##
## While a flow runs the overworld is locked, and it is locked again whenever a dialogue closes inside the flow
## (`Dialogue` unlocks it at the end of each text, and the list screen stays open between texts).

signal bought(listing_id: String, result: Dictionary)
signal sold(result: Dictionary)
## Something was bought from a person and not from a listing: the Voltpryl of Överklockaren.
signal npc_bought(npc_id: String, item_id: String, price: int)
## Something was given by a person for nothing: the free Voltpryl of Överklockaren, Buggjägaren's cooler for the Doom quest,
## Pastamannen's Guldexemplaret for Kisellotteriet (a chip goes the other way first).
signal npc_gave(npc_id: String, item_id: String)
signal gate_opened
## The bag switched the Turbostolen on or off (`ride_on`), for the sound (AudioDirector).
signal ride_toggled(on: bool)

const GRIND_ID := "grindvakten"
const OVER_ID := "overklockaren"
const VOLT_ITEM := "con_voltpryl"
const BUGS_ID := "joke_s4"
## Buggjägaren's thanks for the Doom quest (docs/GDD-tech.md section 21): a gear piece, given once his report is given.
const DOOM_GIFT := "cool_vapokyl"
const PASTE_ID := "joke_k4"
## Pastamannen's Kisellotteriet (docs/GDD-tech.md section 21): any chip from the bag goes in, this one comes back.
const DELID_GIFT := "chip_guld"
const RULES_ID := "joke_s2"
const CHASSIS_ID := "joke_d4"
## Gemtestet (docs/GDD-tech.md section 21): Regelvakten lends the paperclip, Chassifrågaren keeps it and gives his spare.
const GEM_ITEM := "key_gem"
const GEM_GIFT := "psu_platina"
## The mini-game Kylskåpet runs (A on it in the bag): fridge Doom, docs/GDD-tech.md section 36.
const DOOM_MINI := "MINI_DOOM"
## Where he steps to from his post, in order of preference: east first, away from the side the road from Stationära datorer arrives on.
const ASIDE_STEPS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(1, 1), Vector2i(-1, 1)]
## Object id of an annonstavla -> its board number (M1 twice, then M2 twice; docs/GDD-levels.md section 7).
const BOARDS: Dictionary[String, int] = {"annons_m1_1": 0, "annons_m1_2": 1, "annons_m2_1": 2, "annons_m2_2": 3}
const FLAG_RULES := "seen_marknad_rules"
const FLAG_WARRANTY := "heard_warranty"
const FLAG_GRIND_HINT := "heard_grind_hint"
## The K2 help post is answered right (`Community`: thread id + "_solved").
const FLAG_HELP_K2_SOLVED := "help_k2_solved"
## The free Voltpryl of Överklockaren is in the bag. Set once, so it is given once.
const FLAG_VOLT_SAMPLE := "got_volt_sample"
## Buggjägaren's report on Kylskåpet is given (data/dialogues.csv), and his cooler is in the bag.
const FLAG_DOOM_DONE := "doom_s4_done"
const FLAG_DOOM_GIFT := "got_doom_gift"
## Pastamannen has asked for a processor to delid (data/dialogues.csv), and he has delidded one: the quest is done.
const FLAG_DELID_ASKED := "met_delid_k4"
const FLAG_DELID_DONE := "delid_k4_done"
## Regelvakten's paperclip talk has played, he has lent the clip (set with the key list, and kept once the clip is gone,
## since the quest's step reads it), Chassifrågaren's test is done, and his spare power supply is in the bag.
const FLAG_GEM_HEARD := "heard_gem_s2"
const FLAG_GEM_LENT := "item_key_gem"
const FLAG_GEM_DONE := "gem_d4_done"
const FLAG_GEM_GIFT := "got_gem_gift"
## After a flow ends, a btn_b this soon is one tap too many of the player backing out (question, list, list), not a request for the bag.
const LEFT_GUARD_SEC := 0.35

var screen: TradeScreen
var market: Market
var inventory: Inventory

var _ow: Overworld
var _busy := false
var _since_left := LEFT_GUARD_SEC  ## game seconds since a flow ended, so a check at a fixed frame rate sees the same
var _notice_pending := false
var _rules_pending := false
var _greeted: Dictionary[String, int] = {}  ## retailer -> the cycle it greeted the player in
var _seen_boards: Dictionary[int, int] = {}  ## board -> the cycle its intro bark played in
var _gate_was_open := false
var _targets: Array[Dictionary] = []


## Starts listening to `world`.
func begin(world: Overworld, bag: Inventory, shop: Market) -> void:
	_ow = world
	inventory = bag
	market = shop
	screen = TradeScreen.new()
	add_child(screen)
	world.interacted.connect(_on_interacted)
	world.room_changed.connect(_on_room_changed)
	world.pickup_collected.connect(_on_pickup)
	world.pickup_blocked.connect(_on_pickup_blocked)
	world.pickup_check = _can_take
	world.place_object = _place_object
	Profile.standing_changed.connect(_on_standing_changed)
	Profile.reset.connect(_on_standing_changed)
	Dialogue.finished.connect(_relock)
	_gate_was_open = Profile.has_flag(Market.FLAG_CRYSIS_OPEN)


func _exit_tree() -> void:
	if Dialogue.finished.is_connected(_relock):
		Dialogue.finished.disconnect(_relock)


func _process(delta: float) -> void:
	_since_left += delta
	if _ow == null or _ow.room == null or not Profile.in_game or _busy or Dialogue.active or _ow.locked or _ow.is_moving() or EncounterManager.running or get_tree().paused:
		return
	if _rules_pending:
		_rules_pending = false
		_say_rules()
	elif _notice_pending and _ow.room.area == "M":
		_notice_pending = false
		_notice()
	elif Input.is_action_just_pressed(&"btn_b") and _since_left >= LEFT_GUARD_SEC and not _is_code_b():
		open_bag()


## The B of the Konami code (S12) is not a request for the bag: the Cheat counted it a moment ago in its input handler.
func _is_code_b() -> bool:
	var cheat := get_tree().get_first_node_in_group(&"cheat") as Cheat
	return cheat != null and cheat.buffer.awaiting_final()


# ---- the overworld listener ----

func _on_interacted(target_id: String, kind: String) -> void:
	match kind:
		"annons":
			if BOARDS.has(target_id):
				await visit_board(BOARDS[target_id])
		"sell":
			await visit_sell_spot()
		"deal":
			await visit_deal(target_id.trim_prefix("deal_"))
		"npc":
			if target_id == GRIND_ID:
				await _grind_gate()
			elif target_id == OVER_ID:
				await _volt_shop()
			elif target_id == BUGS_ID:
				await _doom_gift()
			elif target_id == PASTE_ID:
				await _delid()
			elif target_id == RULES_ID:
				await _gem_clip()
			elif target_id == CHASSIS_ID:
				await _gem_gift()


func _on_room_changed(room_id: String) -> void:
	var area := _ow.room.area
	if area == "M" or area == "F":
		if market.refresh_if_due() and market.cycle > 1:
			_notice_pending = true
	if room_id == "M1" and not Profile.has_flag(FLAG_RULES):
		_rules_pending = true


func _on_standing_changed() -> void:
	var open := Profile.has_flag(Market.FLAG_CRYSIS_OPEN)
	if open != _gate_was_open:
		_gate_was_open = open
		_ow.refresh_objects()


func _notice() -> void:
	if not _enter():
		_notice_pending = true
		return
	await _say(["npc_marknad_refresh"])
	_leave()


func _say_rules() -> void:
	if not _enter():
		_rules_pending = true
		return
	Profile.set_flag(FLAG_RULES)
	await Dialogue.start("npc_marknad_rules", {"top": false})
	_leave()


# ---- a flow's frame ----

## Takes the overworld for a flow. False when something else (a dialogue, an encounter, another flow) has it.
func _enter(allow_dialogue := false) -> bool:
	if _busy or EncounterManager.running or (Dialogue.active and not allow_dialogue):
		return false
	_busy = true
	_ow.locked = true
	return true


func _leave() -> void:
	screen.close()
	_busy = false
	_since_left = 0.0
	if not Dialogue.active:
		_ow.locked = false


## A dialogue inside a flow ends and `Dialogue` unlocks the overworld; the list is still up, so lock it again.
func _relock() -> void:
	if _busy and _ow != null:
		_ow.locked = true


func _say(keys: Array, vars: Dictionary = {}, speaker := "") -> void:
	var opts := {"top": false, "vars": vars}
	if speaker != "":
		opts["speaker"] = speaker
	await Dialogue.say(keys, opts)


func _ask(prompt: String, options: Array, cancel := -1, speaker := "", vars: Dictionary = {}) -> int:
	var opts := {"top": false, "cancel": cancel, "vars": vars}
	if speaker != "":
		opts["speaker"] = speaker
	return await Dialogue.ask(prompt, options, opts)


## What to do with an annons or a deal post (Köp, Pruta, Tillbaka), the answers as buttons. Pruta is drawn flat while the listing
## cannot be haggled (a locked rank, a fixed price, the try spent); it still answers, with the reason.
func _ask_actions(listing: Dictionary, options: Array, cancel: int) -> int:
	var dim: Array[int] = []
	var haggle := options.find("npc_marknad_act_haggle")
	if haggle >= 0 and market.haggle_state(listing) != "ok":
		dim.append(haggle)
	return await Dialogue.ask(market.title_of(listing), options, {"top": false, "cancel": cancel, "buttons": true, "dim": dim})


func _bark(prefix: String, speaker := "") -> void:
	var opts := {"top": false}
	if speaker != "":
		opts["speaker"] = speaker
	await Dialogue.bark(prefix, opts)


# ---- Marknad: the annonstavlor ----

func visit_board(board: int) -> void:
	if not _enter():
		return
	market.refresh_if_due()
	if _seen_boards.get(board, 0) != market.cycle:
		_seen_boards[board] = market.cycle
		await _bark("npc_marknad_board_intro")
	var entries := market.board_listings(board)
	if entries.is_empty():
		await _say(["npc_marknad_empty"])
		_leave()
		return
	screen.open(Loc.plural("npc_marknad_board_count", entries.size()), _listing_rows(entries), 4, 0, true, true)
	while true:
		var pick := await screen.wait_pick()
		if pick < 0 or pick >= entries.size():
			break
		await _annons_menu(entries[pick])
		entries = market.board_listings(board)
		if entries.is_empty():
			break
		screen.set_rows(_listing_rows(entries), Loc.plural("npc_marknad_board_count", entries.size()))
	_leave()


## The Köp / Pruta / Tillbaka menu under an annons, until the player buys, leaves or the annons is gone.
func _annons_menu(listing: Dictionary) -> void:
	while market.find(listing.id).state == "open":
		var pick := await _ask_actions(listing, ["npc_marknad_act_buy", "npc_marknad_act_haggle", "ui_back"], 2)
		if pick == 0:
			await _buy(listing)
			return
		if pick == 1:
			await _haggle(listing)
			screen.set_rows(_listing_rows(_listing_entries(listing)))
		else:
			return


func _listing_entries(listing: Dictionary) -> Array[Dictionary]:
	return market.board_listings(int(listing.board)) if listing.venue == Market.VENUE_MARKNAD else market.thread_listings(String(listing.venue))


func _haggle(listing: Dictionary) -> void:
	if not _is_open(listing):
		await _say(["npc_marknad_gone"])
		return
	match market.haggle_state(listing):
		"locked":
			await _say(["npc_marknad_haggle_locked"])
			return
		"fixed", "used":
			await _say(["npc_marknad_haggle_fixed"])
			return
	var percent := 0
	var tone: StringName = &""
	while tone == &"":  # backing out of the tone prompt goes back to the percentages
		var pick := await _ask("npc_marknad_haggle_pick", ["npc_marknad_haggle_5", "npc_marknad_haggle_10", "npc_marknad_haggle_15", "ui_back"], 3)
		if pick < 0 or pick > 2:
			return
		percent = [5, 10, 15][pick]
		tone = await Dialogue.ask_tone({"top": false})
	var offer := market.price_with_haggle(listing, percent)
	await _say(["npc_marknad_haggle_say_%s" % tone], {"price": offer}, "ui_player_name")
	var result := market.haggle(String(listing.id), percent, tone)
	var seller := market.seller_name(listing)
	if result.ok:
		await _bark_as("npc_marknad_haggle_ok", seller)
	else:
		await _bark_as("npc_marknad_haggle_fail", seller)


## False when the annons was sold or withdrawn while the player was looking at it.
func _is_open(listing: Dictionary) -> bool:
	return market.find(String(listing.id)).get("state", "gone") == "open"


func _bark_as(prefix: String, speaker: String) -> void:
	await Dialogue.bark(prefix, {"top": false, "speaker": speaker})


## One purchase, from either kind of venue: checks, the Garantibevis question, the deal, and what the seller says.
func _buy(listing: Dictionary) -> void:
	if not _is_open(listing):
		await _say(["npc_marknad_gone"])
		return
	var price := market.price_of(listing)
	if Profile.likes < price:
		await _say(["ui_trade_poor"])
		return
	var extra := {"nocable": true} if listing.venue == "inkomplett" and Items.is_gear(String(listing.item_id)) else {}
	if listing.flag != "bot" and not inventory.can_add(String(listing.item_id), String(listing.true_award), 1, extra):
		await _say(["ui_trade_full"])
		return
	var use_warranty := false
	if market.can_use_warranty(listing):
		use_warranty = await _ask("npc_marknad_warranty_ask", ["ui_yes", "ui_no"], 1) == 0
	var result := market.buy(String(listing.id), use_warranty)
	if not result.ok:
		await _say(["npc_marknad_gone" if result.reason == "gone" else "ui_trade_poor" if result.reason == "poor" else "ui_trade_full"])
		return
	bought.emit(String(listing.id), result)
	var item_name := Items.name_of(String(result.item_id))
	if listing.venue == Market.VENUE_MARKNAD:
		screen.show_reveal(String(result.grade))  # the grade that arrived, over the list while it is told (nothing for a bot's empty parcel)
		match result.outcome:
			"delivered":
				await _say(["npc_marknad_buy_ok"], {"item": item_name})
				if int(result.stars) > 0:
					await _say(["npc_marknad_stars_up"], {"stars": result.stars})
			"scam":
				await _say(["npc_marknad_buy_scam"], {"item": item_name})
			"bot":
				await _say(["npc_marknad_buy_bot"])
		if int(result.refund) > 0:
			await _say([Loc.plural("npc_marknad_warranty_refund", int(result.refund))])
		screen.hide_reveal()
	else:
		await _after_retail_purchase(listing, result, item_name)


## The clerk's thanks and the retailer's quirk (docs/GDD-systems.md section 7).
func _after_retail_purchase(listing: Dictionary, result: Dictionary, item_name: String) -> void:
	var retailer := String(listing.venue)
	var clerk := "npc_fynd_%s_name" % retailer
	await _say(["ui_trade_bought"], {"item": item_name})
	await _bark("npc_fynd_%s_thanks" % retailer, clerk)
	match retailer:
		"unet":
			if market.find(String(listing.id)).state != "open":  # the last unit of a lagerrensning post
				await _say(["npc_fynd_unet_soldout"], {}, clerk)
		"eljatten":
			if listing.item_id == Market.KEY_WARRANTY and not Profile.has_flag(FLAG_WARRANTY):
				Profile.set_flag(FLAG_WARRANTY)
				await Dialogue.say(Loc.series("npc_fynd_eljatten_warranty"), {"top": false, "speaker": clerk})
			else:
				await _say(["npc_fynd_eljatten_upsell"], {}, clerk)
		"inkomplett":
			if result.nocable and not inventory.has_cable():
				await _say(["npc_fynd_inkomplett_cable_note"], {}, clerk)
				await _offer_cable(clerk)
		"netoffnet":
			if result.receipt:
				await _say(["npc_fynd_netoffnet_receipt"], {}, clerk)


## The cashier's "do you want a cable with that": Ja buys the thread's cheapest Strömkabel (never its REA) for its price.
func _offer_cable(clerk: String) -> void:
	var cable: Dictionary = {}
	for post in market.thread_listings("inkomplett"):
		if post.item_id == Inventory.KEY_CABLE and (cable.is_empty() or market.price_of(post) < market.price_of(cable)):
			cable = post
	if cable.is_empty():
		return
	if await _ask("npc_fynd_inkomplett_cable_ask", ["ui_yes", "ui_no"], 1, clerk) != 0:
		return
	if Profile.likes < market.price_of(cable):
		await _say(["ui_trade_poor"])
		return
	var result := market.buy(String(cable.id))
	if result.ok:
		bought.emit(String(cable.id), result)
		await _say(["ui_trade_bought"], {"item": Items.name_of(Inventory.KEY_CABLE)})


# ---- Marknad: the sell spot ----

func visit_sell_spot() -> void:
	if not _enter():
		return
	if inventory.stacks.is_empty():
		await _say(["npc_marknad_sell_none"])
		_leave()
		return
	await _say(["npc_marknad_sell_intro"])
	screen.open(Loc.text("ui_player_name"), _sell_rows(), 6, 0, true)
	while true:
		var pick := await screen.wait_pick()
		if pick < 0:
			break
		var target := _targets[pick]
		if target.kind == "key":
			await _say(["npc_marknad_sell_key"])
		elif target.kind == "stack":
			var stack := inventory.stacks[int(target.index)]
			var offer := market.sell_value(stack.item_id, stack.grade)
			if await _ask(Loc.plural("npc_marknad_sell_offer", offer, {"item": Items.name_of(stack.item_id)}), ["ui_yes", "ui_no"], 1) == 0:
				var result := market.sell(int(target.index))
				sold.emit(result)
				await _say([Loc.plural("npc_marknad_sell_done", int(result.price))])
		if inventory.stacks.is_empty():
			break
		screen.set_rows(_sell_rows())
	_leave()


func _sell_rows() -> Array[Dictionary]:
	_targets.clear()
	var rows: Array[Dictionary] = []
	for i in inventory.stacks.size():
		var stack := inventory.stacks[i]
		var offer := market.sell_value(stack.item_id, stack.grade)
		rows.append({"label": _stack_label(stack), "right": Loc.text("trade_sell_bid", {"n": offer}), "card": _item_card(stack)})
		_targets.append({"kind": "stack", "index": i})
	for key in inventory.keys:
		rows.append({"label": Items.name_of(key.item_id), "right": "", "dim": true, "card": _item_card(key)})
		_targets.append({"kind": "key"})
	return rows


# ---- Fyndtrådar: the deal posts ----

func visit_deal(retailer: String) -> void:
	if not RETAILER_OK.has(retailer) or not _enter():
		return
	market.refresh_if_due()
	var clerk := "npc_fynd_%s_name" % retailer
	if _greeted.get(retailer, 0) != market.cycle:
		_greeted[retailer] = market.cycle
		await _say(["npc_fynd_%s_greet" % retailer], {}, clerk)
	else:
		await _bark("npc_fynd_%s_idle" % retailer, clerk)
	if retailer == "webhallon":
		for post in market.thread_listings(retailer):
			if post.flash:
				await _say([Loc.plural("npc_fynd_webhallon_flash", market.price_of(post), {"item": Items.name_of(post.item_id)})], {}, clerk)
	if retailer == "netoffnet" and await _offer_return(clerk):
		_leave()
		return
	var entries := market.thread_listings(retailer)
	screen.open(Loc.text(clerk), _listing_rows(entries), 4, 0, true, true)
	while true:
		var pick := await screen.wait_pick()
		if pick < 0 or pick >= entries.size():
			break
		var listing := entries[pick]
		var choice := await _ask_actions(listing, ["npc_marknad_act_buy", "ui_back"], 1)
		if choice == 0:
			await _buy(listing)
		entries = market.thread_listings(retailer)
		if entries.is_empty():
			break
		screen.set_rows(_listing_rows(entries), Loc.text(clerk))
	_leave()


const RETAILER_OK: Array[String] = ["unet", "webhallon", "eljatten", "inkomplett", "netoffnet"]


## NetOffNet's return desk. True when the player returned something (the visit ends there). When every Returkvitto held covers
## a purchase that is gone, the clerk says so and offers to tear one up.
func _offer_return(clerk: String) -> bool:
	match market.return_state():
		"none":
			return false
		"stale":
			await _tear_up_stale(clerk)
			return false
	if await _ask("npc_fynd_netoffnet_return_prompt", ["ui_yes", "ui_no"], 1, clerk) != 0:
		return false
	var result := market.do_return()
	if result.ok:
		await _say([Loc.plural("npc_fynd_netoffnet_return_done", int(result.price))], {}, clerk)
		return true
	await _say(["npc_fynd_netoffnet_return_used" if result.state == "used" else "npc_fynd_netoffnet_return_none"], {}, clerk)
	return false


func _tear_up_stale(clerk: String) -> void:
	var covers: Dictionary = market.stale_receipt().get("covers", {})
	var vars := {"item": Items.name_of(String(covers.get("item_id", "")))}
	if await _ask("npc_fynd_netoffnet_return_stale", ["ui_yes", "ui_no"], 1, clerk, vars) == 0:
		market.discard_stale_receipt()
		await _say(["npc_fynd_netoffnet_return_torn"], {}, clerk)


# ---- listing rows and cards ----

func _listing_rows(entries: Array[Dictionary]) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for listing in entries:
		var price := market.price_of(listing)
		rows.append({"label": market.title_of(listing), "right": str(price), "dim": Profile.likes < price, "card": _listing_card(listing)})
	return rows


func _listing_card(listing: Dictionary) -> Dictionary:
	return TradeScreen.listing_card(market, listing)


# ---- the bag ----

func open_bag() -> void:
	if not _enter():
		return
	screen.open(_bag_title(), _bag_rows(), 7)
	var mini := ""
	while true:
		var pick := await screen.wait_pick()
		if pick < 0:
			break
		mini = await _bag_action(_targets[pick])
		if not mini.is_empty():
			break
		screen.set_rows(_bag_rows(), _bag_title())
	_leave()
	if not mini.is_empty():  # the bag is shut: the overworld goes to the encounter locked, as for a rolled fight
		_ow.locked = true
		EncounterManager.start({"kind": "mini", "mini_id": mini})


func _bag_title() -> String:
	return "%s   %s %d/%d" % [Loc.text("ui_player_name"), Loc.text("ui_hud_hp"), Profile.hp, Profile.max_hp]


func _bag_rows() -> Array[Dictionary]:
	_targets.clear()
	var rows: Array[Dictionary] = []
	rows.append({"label": Loc.text("ui_inv_gear_title"), "selectable": false})
	_targets.append({"kind": "heading"})
	for slot in Items.SLOTS:
		var piece: Dictionary = inventory.equipment.get(slot, {})
		var label := "%s: %s" % [Loc.text(Items.SLOT_KEYS[slot]), _stack_label(piece) if not piece.is_empty() else Loc.text("ui_inv_slot_empty")]
		# No Utrustad tag here: the heading says it, and the tag took the room of a long name (Kompressorkylare VapoKyl).
		rows.append({"label": label, "right": "", "card": _item_card(piece) if not piece.is_empty() else {"head": Loc.text(Items.SLOT_KEYS[slot]), "body": [Loc.text("ui_inv_slot_empty")]}})
		_targets.append({"kind": "slot", "slot": slot})
	rows.append({"label": Loc.text("ui_inv_title", {"count": inventory.stacks_used(), "n": inventory.capacity()}), "selectable": false})
	_targets.append({"kind": "heading"})
	if inventory.stacks.is_empty():
		rows.append({"label": Loc.text("ui_inv_empty"), "selectable": false})
		_targets.append({"kind": "heading"})
	for i in inventory.stacks.size():
		var stack := inventory.stacks[i]
		rows.append({"label": _stack_label(stack), "right": "x%d" % int(stack.qty), "card": _item_card(stack)})
		_targets.append({"kind": "stack", "index": i})
	if not inventory.keys.is_empty():
		rows.append({"label": Loc.text("item_type_key"), "selectable": false})
		_targets.append({"kind": "heading"})
		for key in inventory.keys:
			var worn: bool = key.item_id == Inventory.KEY_RIDE and Profile.has_flag(Inventory.FLAG_RIDE_ON)  # a switched-on chair is tagged like worn gear
			rows.append({"label": Items.name_of(key.item_id), "right": Loc.text("ui_inv_equipped") if worn else "", "card": _item_card(key)})
			_targets.append({"kind": "key", "item_id": key.item_id})
	return rows


## What a press on a bag row does: take a piece off, put gear on, use a consumable, switch the Turbostolen, start Doom on
## Kylskåpet. Anything else only shows its card. Returns the `mini_id` of a mini-game to start once the bag is shut, else "".
func _bag_action(target: Dictionary) -> String:
	match target.kind:
		"key":
			if target.item_id == Inventory.KEY_RIDE:  # no stats, no slot: A flips the flag that `Overworld.riding()` reads
				var on := not Profile.has_flag(Inventory.FLAG_RIDE_ON)
				Profile.set_flag(Inventory.FLAG_RIDE_ON, on)
				ride_toggled.emit(on)
			elif Items.effects(target.item_id).has("doom"):  # Ja starts fridge Doom; not while the Moderator chases
				if _ow.chasing:
					await _say(["item_%s_chase" % target.item_id])
				elif await _ask("item_%s_ask" % target.item_id, ["ui_yes", "ui_no"], 1) == 0:
					return DOOM_MINI
		"slot":
			var result := inventory.unequip(String(target.slot))
			if not result.ok and result.reason == "full":
				await _say(["ui_inv_full"])
		"stack":
			var stack := inventory.stacks[int(target.index)]
			if Items.is_gear(stack.item_id):
				var result := inventory.equip(int(target.index))
				if not result.ok and result.reason == "full":
					await _say(["ui_inv_full"])
			else:
				var item_name := Items.name_of(stack.item_id)
				var result := inventory.use(int(target.index))
				if result.ok:
					if int(result.steps) > 0:
						await _say(["trade_use_repel"], {"item": item_name, "n": result.steps})
					else:
						await _say(["trade_use_heal"], {"item": item_name, "hp": result.hp})
				else:
					await _say(["ui_inv_hp_full" if result.reason == "hp_full" else "ui_inv_cant_use"])
	return ""


func _stack_label(stack: Dictionary) -> String:
	var label := Items.name_of(String(stack.item_id))
	if bool(stack.get("nocable", false)) and not inventory.has_cable():
		label += " (%s)" % Loc.text("trade_nocable")
	return label


## The card of a stack, a key item or a worn piece: name and grade, its effects, value and count, then the description.
func _item_card(stack: Dictionary) -> Dictionary:
	var item_id := String(stack.item_id)
	var grade := String(stack.grade)
	var right: Array[String] = [Loc.text("ui_inv_value", {"price": Items.fair(item_id, grade)})]
	if stack.has("qty"):
		right.append(Loc.text("ui_inv_qty", {"n": stack.qty}))
	var left := Items.effect_lines(item_id, grade)
	if bool(stack.get("nocable", false)) and not inventory.has_cable():
		left.append(Loc.text("trade_nocable_note", {"percent": roundi(Game.const_float("CABLE_PENALTY") * 100.0)}))
	var body: Array[String] = []
	body.append_array(Loc.text("item_%s_desc" % item_id).split("\n"))
	if stack.get("covers") is Dictionary:
		body.append_array(Loc.plural("trade_receipt_covers", int(stack.covers.paid), {"item": Items.name_of(String(stack.covers.item_id))}).split("\n"))
	return {"head": Items.name_of(item_id), "head_right": Loc.text("item_type_" + Items.type_of(item_id)), "left": left, "right": right, "body": body, "grade": grade, "item": item_id}


# ---- pickups ----

func _can_take(pickup: Dictionary) -> bool:
	var item_id := String(pickup.item_id)
	return inventory.can_add(item_id, Items.award_of(item_id))


## A key item found on the ground also sets `item_<id>`, the flag the gate atom `item:<id>` and the quest steps read (Kylskåpet of
## the Doom quest), and an item with its own find text (`item_<id>_found_1`, `_2`: the note at the gate) says it before what was taken.
func _on_pickup(_pickup_id: String, item_id: String) -> void:
	inventory.add(item_id, Items.award_of(item_id), 1)
	if Items.is_key(item_id):
		Profile.set_flag("item_" + item_id)
	var key := "ui_pickup_collectible" if Items.type_of(item_id) == "collectible" else "ui_pickup_item"
	var keys := Loc.series("item_%s_found" % item_id)
	keys.append(key)
	await Dialogue.say(keys, {"vars": {"item": Items.name_of(item_id)}, "tile_row": _tile_row()})


func _on_pickup_blocked(_pickup_id: String, item_id: String) -> void:
	await Dialogue.say(["ui_pickup_full"], {"vars": {"item": Items.name_of(item_id)}, "tile_row": _tile_row()})


func _tile_row() -> int:
	return _ow.interact_tile_row


# ---- Grindvakten's gate ----

## Where Grindvakten stands: on his post in the street at the doorstep of G2, or a step beside it once the gate is open.
func _place_object(object: Dictionary) -> Vector2i:
	if object.id != GRIND_ID or not Profile.has_flag(Market.FLAG_CRYSIS_OPEN):
		return object.home
	for step in ASIDE_STEPS:
		var aside: Vector2i = object.home + step
		if _ow.room != null and _ow.room.glyph(aside) in [".", "R"] and not _ow.room.doors.has(aside) and aside != _ow.tile:
			return aside
	return object.home


## The talk with Grindvakten, after `Dialogue` has played his table row (the first greeting, or a hint): the question, the
## card check, and the gate. Once the gate is open his idle barks are the whole talk.
func _grind_gate() -> void:
	if Profile.has_flag(Market.FLAG_CRYSIS_OPEN):
		return
	await get_tree().process_frame  # Dialogue's own handler starts the table row first
	if Dialogue.active:
		await Dialogue.finished
	if not _enter():
		return
	var grind := "npc_grafikkort_grind_name"
	var answer := await _ask("npc_grafikkort_grind_ask", ["ui_yes", "ui_no"], 1, grind)
	if answer != 0:
		await _say(["npc_grafikkort_grind_refuse_1"], {}, grind)
	elif not inventory.has_item(Market.KEY_CARD):
		await _say(["npc_grafikkort_grind_refuse_%d" % randi_range(2, 3)], {}, grind)
		if not Profile.has_flag(FLAG_GRIND_HINT):
			Profile.set_flag(FLAG_GRIND_HINT)
			await _say(["npc_grafikkort_grind_hint_marknad"], {}, grind)
	else:
		await _say(["npc_grafikkort_grind_check_prompt"], {}, grind)
		var best := inventory.best_grade(Market.KEY_CARD)
		if best == Game.constants.get("GATE_CRYSIS_GRADE", "toppklass"):
			await Dialogue.say(Loc.series("npc_grafikkort_grind_pass"), {"top": false, "speaker": grind})
			Profile.set_flag(Market.FLAG_CRYSIS_OPEN)
			gate_opened.emit()
		elif best == "undvik":
			await _say(["npc_grafikkort_grind_fail_undvik"], {}, grind)
		else:
			await _say(["npc_grafikkort_grind_fail_grade"], {}, grind)
	_leave()


## The talk with Överklockaren, after `Dialogue` has played his table row: the free sample once the K2 help post is solved,
## then the offer of a Voltpryl at its fair value, asked again after every sale ("Mer volt?") until the answer is no, the
## Likes run out or the bag is full. B is no.
func _volt_shop() -> void:
	await get_tree().process_frame  # Dialogue's own handler starts the table row first
	if Dialogue.active:
		await Dialogue.finished
	if not _enter():
		return
	var over := "npc_kylning_over_name"
	var grade := Items.award_of(VOLT_ITEM)
	var price := Items.fair(VOLT_ITEM, grade)
	if Profile.has_flag(FLAG_HELP_K2_SOLVED) and not Profile.has_flag(FLAG_VOLT_SAMPLE):
		await _volt_sample(over, grade)
	var offer := "npc_kylning_over_shop_ask"
	while await _ask(offer, ["ui_yes", "ui_no"], 1, over, {"price": price}) == 0:
		if Profile.likes < price:
			await _say(["npc_kylning_over_shop_poor"], {}, over)
			break
		if not inventory.can_add(VOLT_ITEM, grade):
			await _say(["npc_kylning_over_shop_full"], {}, over)
			break
		Profile.spend_likes(price)
		inventory.add(VOLT_ITEM, grade)
		npc_bought.emit(OVER_ID, VOLT_ITEM, price)
		await _bark("npc_kylning_over_shop_sold", over)
		offer = "npc_kylning_over_shop_more"
	_leave()


## Buggjägaren's thanks for the Doom quest, after the talk whose report set `FLAG_DOOM_DONE` and the errand's payout box that
## `Community` shows when that talk closes: his VapoKyl at its award, then what was given. With no room in the bag he says
## so, and it waits for the next talk with him. Given once (`FLAG_DOOM_GIFT`).
func _doom_gift() -> void:
	await get_tree().process_frame  # Dialogue's own handler starts the table row first
	while Dialogue.active:  # his row, then the payout box, which starts as the row closes
		await Dialogue.finished
		await get_tree().process_frame
	if not Profile.has_flag(FLAG_DOOM_DONE) or Profile.has_flag(FLAG_DOOM_GIFT) or not _enter():
		return
	var bugs := "npc_hub_bugs_name"
	var grade := Items.award_of(DOOM_GIFT)
	if not inventory.can_add(DOOM_GIFT, grade):
		await _say(["npc_hub_bugs_doom_gift_full"], {}, bugs)
	else:
		inventory.add(DOOM_GIFT, grade)
		Profile.set_flag(FLAG_DOOM_GIFT)
		await _say(Loc.series("npc_hub_bugs_doom_thanks"), {}, bugs)
		npc_gave.emit(BUGS_ID, DOOM_GIFT)
		await _say(["npc_hub_bugs_doom_gift_got"], {"item": Items.name_of(DOOM_GIFT)})
	_leave()


## Pastamannen's Kisellotteriet, after his table row while the quest is open: the question, the list of the chips in the bag
## (one worn on the body is not offered), and for the one picked a single chip out and Guldexemplaret in, once
## (`FLAG_DELID_DONE`). No chip in the bag, a no, or B on the list leaves it for the next talk; so does a full bag when the chip
## picked does not free its stack.
func _delid() -> void:
	await get_tree().process_frame  # Dialogue's own handler starts the table row first
	if Dialogue.active:
		await Dialogue.finished
	if not Profile.has_flag(FLAG_DELID_ASKED) or Profile.has_flag(FLAG_DELID_DONE) or not _enter():
		return
	var paste := "npc_kylning_paste_name"
	var chips: Array[int] = []
	for i in inventory.stacks.size():
		if Items.effects(String(inventory.stacks[i].item_id)).get("slot", "") == "chip":
			chips.append(i)
	if chips.is_empty():
		await _say(["npc_kylning_paste_delid_none"], {}, paste)
	elif await _ask("npc_kylning_paste_delid_offer", ["ui_yes", "ui_no"], 1, paste) != 0:
		await _say(["npc_kylning_paste_delid_later"], {}, paste)
	else:
		var rows: Array[Dictionary] = []
		for i in chips:
			rows.append({"label": _stack_label(inventory.stacks[i]), "right": "", "card": _item_card(inventory.stacks[i])})
		screen.open(Loc.text("npc_kylning_paste_delid_pick"), rows, 4)
		var pick := await screen.wait_pick()
		screen.close()
		var grade := Items.award_of(DELID_GIFT)
		if pick < 0 or pick >= chips.size():
			await _say(["npc_kylning_paste_delid_later"], {}, paste)
		elif int(inventory.stacks[chips[pick]].qty) > 1 and not inventory.can_add(DELID_GIFT, grade):
			await _say(["npc_kylning_paste_delid_full"], {}, paste)
		else:
			inventory.take_unit(chips[pick])
			inventory.add(DELID_GIFT, grade)
			Profile.set_flag(FLAG_DELID_DONE)
			await _say(Loc.series("npc_kylning_paste_delid_done"), {}, paste)
			npc_gave.emit(PASTE_ID, DELID_GIFT)
			await _say(["npc_kylning_paste_delid_got"], {"item": Items.name_of(DELID_GIFT)})
	_leave()


## Regelvakten's paperclip for Gemtestet, after his paperclip talk (`FLAG_GEM_HEARD`, so his intro is never followed by it): the
## clip on the key list, once (`FLAG_GEM_LENT`, which also ends that talk's row). The key list always has room.
func _gem_clip() -> void:
	await get_tree().process_frame  # Dialogue's own handler starts the table row first
	if Dialogue.active:
		await Dialogue.finished
	if not Profile.has_flag(FLAG_GEM_HEARD) or Profile.has_flag(FLAG_GEM_LENT) or Profile.has_flag(FLAG_GEM_DONE) or not _enter():
		return
	inventory.add(GEM_ITEM, Items.award_of(GEM_ITEM))
	Profile.set_flag(FLAG_GEM_LENT)
	npc_gave.emit(RULES_ID, GEM_ITEM)
	await _say(["npc_hub_rules_gem_got"])
	_leave()


## Chassifrågaren's thanks for Gemtestet, after the talk whose test set `FLAG_GEM_DONE`: the paperclip leaves the key list (it
## stays in his power supply, said once, as it goes) and his spare Nätagg Platina 1000 goes in the bag at its award. With no
## room in the bag he says so, and the gift waits for the next talk with him. Given once (`FLAG_GEM_GIFT`).
func _gem_gift() -> void:
	await get_tree().process_frame  # Dialogue's own handler starts the table row first
	if Dialogue.active:
		await Dialogue.finished
	if not Profile.has_flag(FLAG_GEM_DONE) or Profile.has_flag(FLAG_GEM_GIFT) or not _enter():
		return
	var kept := inventory.remove(GEM_ITEM) > 0
	var grade := Items.award_of(GEM_GIFT)
	if not inventory.can_add(GEM_GIFT, grade):
		await _say(["npc_stationara_chassis_gem_full"], {}, "npc_stationara_chassis_name")
	else:
		inventory.add(GEM_GIFT, grade)
		Profile.set_flag(FLAG_GEM_GIFT)
		npc_gave.emit(CHASSIS_ID, GEM_GIFT)
		await _say(["npc_stationara_chassis_gem_got"], {"item": Items.name_of(GEM_GIFT)})
	if kept:
		await _say(["npc_stationara_chassis_gem_kept"])
	_leave()


## The first Voltpryl is a gift (a sample, not a quest step) in the talk after the K2 help post is answered right. It is in
## the bag and `FLAG_VOLT_SAMPLE` is set before he speaks, so it is given once; with no room he says so and it waits for the
## next talk. Dialogue has already played his after-help row, so this is the line that follows it.
func _volt_sample(over: String, grade: String) -> void:
	if not inventory.can_add(VOLT_ITEM, grade):
		await _say(["npc_kylning_over_sample_full"], {}, over)
		return
	inventory.add(VOLT_ITEM, grade)
	Profile.set_flag(FLAG_VOLT_SAMPLE)
	await _say(["npc_kylning_over_sample_1", "npc_kylning_over_sample_2"], {}, over)
	npc_gave.emit(OVER_ID, VOLT_ITEM)
	await _say(["npc_kylning_over_sample_got"], {"item": Items.name_of(VOLT_ITEM)})
