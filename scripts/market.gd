# res://scripts/market.gd
class_name Market
extends Node
## Marknad and the Dagens fynd threads (S9, docs/GDD-systems.md section 7, docs/GDD-tech.md section 18): the cycle, the
## annonser and deal posts it holds, the sellers' stars, and the rules of buying, haggling, selling and returning. It holds
## state and rules and shows nothing; the screens are `Trade`'s. Likes go through `Profile` and the goods through the
## `Inventory`.
##
## A listing is an instance of a data/listings.csv template: `{id, template, item_id, venue, seller, shown, true_award,
## flag, ask, board, state, haggle, flash, staple}`. `shown` is the grade the card names, `true_award` the grade that arrives
## (`undvik` for a scam, `none` for a bot). `state` is open, sold or gone. The price is `price_of()`: the ask, less 5% from a
## five-star veteran, less the haggled share.
##
## Marknad is the members' second-hand market (legit, bargain, scam and bot annonser); the retailer threads hold only the
## shops' own new goods, each shop its speciality (legit, bargain and hype posts, all from its clerk). A hype post is a fake
## sale: a REA priced above the normal post, which delivers.
##
## One cycle counter serves Marknad and the five retailer threads (docs/GDD-systems.md section 7): it starts at the first visit,
## after each boss, and after MARKET_REFRESH_SEC of play when the player enters Marknad or Fyndtrådar.

## A new cycle has just been drawn: every listing is new.
signal cycle_started(cycle: int)
## Something in the listings, the sellers or the cycle changed (a purchase, a haggle, a new cycle).
signal changed

const SECTION := "market"
const FLAG_CRYSIS_OPEN := "crysis_open"
const KEY_CARD := "key_monsterkort"
const KEY_WARRANTY := "key_garantibevis"
const KEY_RECEIPT := "key_returkvitto"
const VENUE_MARKNAD := "marknad"
const RETAILERS: Array[String] = ["unet", "webhallon", "eljatten", "inkomplett", "netoffnet"]
const BOSSES := 4
## Flavour, not rules: how many sales a seller of each archetype starts with (the stars are REP_START_*).
const VETERAN_SALES := Vector2i(8, 40)
const LOWSTAR_SALES := Vector2i(2, 9)
const FAKEFIVE_SALES := Vector2i(0, 2)

var inventory: Inventory
var rng := RandomNumberGenerator.new()
var cycle := 0
var cycle_playtime := 0.0
var cycle_bosses := 0
var return_cycle := 0
var listings: Array[Dictionary] = []
## The four posts of the cycle's Daily find (docs/GDD-systems.md section 6): one bargain, one fake sale (hype), two legit.
## S8 reads them.
var daily_ids: Array[String] = []
## The bargain the player Gilla'd on the Dagens fynd board (S8, docs/GDD-tech.md section 13): it is held for them at its price,
## so it stays in its thread through new cycles until it is bought or the next Gilla'd bargain takes its place.
var held_id := ""
var sellers: Dictionary = {}  ## seller id -> {stars, sales}; created the first time a listing names it
var bot_names: Dictionary = {}  ## "marknad" -> the seller id of this cycle's bot account (bots are members, so Marknad only)
## A save from before the retailers kept to their own goods held posts that no longer fit their templates; they are dropped
## on load and the next visit draws a new cycle.
var stale := false

var _templates: Array[Dictionary] = []
var _seller_rows: Dictionary[String, Dictionary] = {}


func begin(bag: Inventory) -> void:
	inventory = bag
	rng.randomize()
	_load_tables()
	Save.register(SECTION, _collect, _apply)


func _exit_tree() -> void:
	Save.unregister(SECTION)


func _load_tables() -> void:
	_templates.clear()
	for row in CsvTable.rows("res://data/listings.csv"):
		row["price_multiplier_min"] = float(row.price_multiplier_min)
		row["price_multiplier_max"] = float(row.price_multiplier_max)
		_templates.append(row)
	_seller_rows.clear()
	for row in CsvTable.rows("res://data/sellers.csv"):
		_seller_rows[String(row.id)] = row


# ---- the cycle ----

## Bosses cleared so far (0 to 4).
static func bosses_cleared() -> int:
	var count := 0
	for boss in range(1, BOSSES + 1):
		count += 1 if Profile.has_boss(boss) else 0
	return count


## True when entering Marknad or a retailer thread should draw new listings: the first visit, a boss cleared since the last
## cycle (MARKET_REFRESH_ON_BOSS) or MARKET_REFRESH_SEC of play.
func is_due() -> bool:
	if cycle == 0 or stale:
		return true
	if Game.const_int("MARKET_REFRESH_ON_BOSS") == 1 and bosses_cleared() > cycle_bosses:
		return true
	return Profile.playtime_sec - cycle_playtime >= Game.const_float("MARKET_REFRESH_SEC")


## Starts a new cycle when one is due. True when it did (the caller may say `npc_marknad_refresh`).
func refresh_if_due() -> bool:
	if not is_due():
		return false
	start_cycle()
	return true


## Draws a whole new set of listings: Marknad's annonser, then each retailer's staples and other posts, then the Daily find.
func start_cycle() -> void:
	var kept := held()
	cycle += 1
	cycle_playtime = Profile.playtime_sec
	cycle_bosses = bosses_cleared()
	stale = false
	listings.clear()
	bot_names = {VENUE_MARKNAD: _pick_seller("botacct", [])}
	_draw_marknad()
	_draw_threads()
	_draw_daily()
	_carry_held(kept)
	cycle_started.emit(cycle)
	changed.emit()


func _draw_marknad() -> void:
	var pool := _templates_of(VENUE_MARKNAD)
	var picks: Array[Dictionary] = []
	var pair: Array[Dictionary] = []
	var rest: Array[Dictionary] = []
	for template in pool:
		if template.item_id == KEY_CARD:
			pair.append(template)
		else:
			rest.append(template)
	# The Crysis gate pair (docs/GDD-items.md section 3): after boss 1, until the gate is open or a Toppklass card is held.
	var wants_pair := Profile.has_boss(1) and not Profile.has_flag(FLAG_CRYSIS_OPEN) and inventory.best_grade(KEY_CARD) != "toppklass"
	if wants_pair:
		picks.append_array(pair)
	if cycle == 1:  # one cheap Undvik scam to teach the Awards
		var cheap: Array[Dictionary] = []
		for template in rest:
			if template.flag == "scam" and _top_ask(template) <= Game.const_int("MARKET_FIRST_SCAM_MAX_ASK"):
				cheap.append(template)
		_take_random(cheap, rest, picks)
	var consumables: Array[Dictionary] = []
	for template in rest:
		if template.flag == "legit" and Items.type_of(template.item_id) == "consumable":
			consumables.append(template)
	_take_random(consumables, rest, picks)
	var bargains := Game.const_int("MARKET_BARGAINS_BASE")
	if Profile.rank >= Game.const_int("BARGAIN_PERK_MIN_RANK"):
		bargains += Game.const_int("PERK_VETERAN_BARGAIN_SLOTS")
	var bargain_pool: Array[Dictionary] = []
	for template in rest:
		if template.flag == "bargain":
			bargain_pool.append(template)
	for i in bargains:
		_take_random(bargain_pool, rest, picks)
	# The rest of the board is drawn by weight, at most two annonser of one item.
	var target := Game.const_int("MARKET_LISTINGS_PER_CYCLE") + (bargains - Game.const_int("MARKET_BARGAINS_BASE"))
	while picks.size() < target:
		var candidates: Array[Dictionary] = []
		for template in rest:
			if template.flag != "bargain" and _count_item(picks, template.item_id) < 2:
				candidates.append(template)
		if candidates.is_empty():
			break
		var chosen := _weighted(candidates)
		picks.append(chosen)
		rest.erase(chosen)
	var board_load: Array[int] = []
	for i in Game.const_int("MARKET_BOARDS"):
		board_load.append(0)
	var gate_board := rng.randi_range(0, board_load.size() - 1)
	for template in picks:
		var board := 0
		if wants_pair and template.item_id == KEY_CARD:
			board = gate_board  # the real card and the decoy hang side by side
		else:
			board = _lightest(board_load)
		board_load[board] += 1
		listings.append(_make_listing(template, board))


## Each thread holds its staples and DEAL_POSTS_PER_THREAD other posts. One bargain and one fake sale a cycle, each in the
## thread of a random shop that has one; the rest of the other posts are the shop's legit ones.
func _draw_threads() -> void:
	var forced: Array[Dictionary] = []
	for flag in ["bargain", "hype"]:
		var options: Array[Dictionary] = []
		for template in _templates:
			if template.venue != VENUE_MARKNAD and template.flag == flag:
				options.append(template)
		forced.append(options[rng.randi_range(0, options.size() - 1)])
	var per_thread := Game.const_int("DEAL_POSTS_PER_THREAD")
	var webhallon_legit: Array[Dictionary] = []
	for retailer in RETAILERS:
		var staples: Array[Dictionary] = []
		var others: Array[Dictionary] = []
		for template in _templates_of(retailer):
			if _is_staple(template):
				staples.append(template)
			elif template.flag == "legit":
				others.append(template)
		var chosen: Array[Dictionary] = []
		for template in forced:
			if template.venue == retailer:
				chosen.append(template)
		while chosen.size() < per_thread and not others.is_empty():
			var template := others[rng.randi_range(0, others.size() - 1)]
			chosen.append(template)
			others.erase(template)
		for template in staples + chosen:
			var listing := _make_listing(template, -1)
			listings.append(listing)
			if retailer == "webhallon" and listing.flag == "legit":
				webhallon_legit.append(listing)
	if not webhallon_legit.is_empty():  # Webhallon's flash deal: one legit post this cycle at FLASH_DEAL_MULT of its price
		var flash := webhallon_legit[rng.randi_range(0, webhallon_legit.size() - 1)]
		flash["flash"] = true
		flash["ask"] = maxi(roundi(float(flash.ask) * Game.const_float("FLASH_DEAL_MULT")), 1)


func _draw_daily() -> void:
	daily_ids.clear()
	var posts: Array[Dictionary] = []
	for listing in listings:
		if listing.venue != VENUE_MARKNAD:
			posts.append(listing)
	for flag in ["bargain", "hype", "legit", "legit"]:
		var options: Array[Dictionary] = []
		for post in posts:
			if post.flag == flag and not daily_ids.has(post.id):
				options.append(post)
		if not options.is_empty():
			var picked := options[rng.randi_range(0, options.size() - 1)]
			daily_ids.append(String(picked.id))
	daily_ids.shuffle()


## The held bargain stays in its thread, unless the new cycle drew the same post (then that one stands) or it is gone.
func _carry_held(kept: Dictionary) -> void:
	held_id = ""
	if kept.is_empty():
		return
	for listing in listings:
		if listing.template == kept.template and listing.venue == kept.venue:
			return
	listings.append(kept)
	held_id = String(kept.id)


func _make_listing(template: Dictionary, board: int) -> Dictionary:
	var item_id := String(template.item_id)
	var shown := Items.award_of(item_id)
	var multiplier := rng.randf_range(float(template.price_multiplier_min), float(template.price_multiplier_max))
	var venue := String(template.venue)
	var archetype := String(template.seller_archetype)
	var seller := ""
	if archetype == "clerk":
		seller = "clerk_" + venue
	elif archetype == "botacct":
		seller = String(bot_names[VENUE_MARKNAD])
	else:
		seller = _pick_seller(archetype, _sellers_in_use())
	if archetype != "clerk":
		_seller(seller)
	return {
		"id": "c%d_%s" % [cycle, template.id], "template": String(template.id), "item_id": item_id, "venue": venue,
		"seller": seller, "shown": shown, "true_award": String(template.hidden_award), "flag": String(template.flag),
		"ask": maxi(roundi(Items.fair(item_id, shown) * multiplier), 1), "board": board, "state": "open",
		"haggle": 0.0, "flash": false, "staple": _is_staple(template),
	}


# ---- reading the listings ----

func find(listing_id: String) -> Dictionary:
	for listing in listings:
		if listing.id == listing_id:
			return listing
	return {}


## The open annonser of one of Marknad's four annonstavlor.
func board_listings(board: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for listing in listings:
		if listing.venue == VENUE_MARKNAD and int(listing.board) == board and listing.state == "open":
			out.append(listing)
	return out


## The open posts of a retailer's thread: its staples first, then the other posts.
func thread_listings(retailer: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for listing in listings:
		if listing.venue == retailer and listing.state == "open":
			out.append(listing)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return bool(a.staple) and not bool(b.staple))
	return out


## The Daily find's four posts (S8).
func daily_posts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in daily_ids:
		var listing := find(id)
		if not listing.is_empty():
			out.append(listing)
	return out


## Holds a retailer's open bargain for the player (S8: the Gilla on the Dagens fynd board). One at a time: a new one replaces
## the old. False for anything that is not a bargain post of a retailer's thread.
func hold(listing_id: String) -> bool:
	var listing := find(listing_id)
	if listing.is_empty() or listing.state != "open" or listing.flag != "bargain" or listing.venue == VENUE_MARKNAD:
		return false
	held_id = listing_id
	changed.emit()
	return true


## The held bargain while it is still for sale, or an empty dictionary.
func held() -> Dictionary:
	var listing := find(held_id) if held_id != "" else {}
	return listing if not listing.is_empty() and listing.state == "open" else {}


func is_clerk(listing: Dictionary) -> bool:
	return String(listing.seller).begins_with("clerk_")


func seller_name(listing: Dictionary) -> String:
	if is_clerk(listing):
		return Loc.text("npc_fynd_%s_name" % listing.venue)
	return String(_seller_rows.get(String(listing.seller), {}).get("name", listing.seller))


## Which of the six member avatars (1 to 6) the seller wears: a column of data/sellers.csv, scattered so that it says nothing
## about the archetype. 0 for a clerk, who has none.
func seller_avatar(listing: Dictionary) -> int:
	return int(_seller_rows.get(String(listing.seller), {}).get("avatar", 0))


func seller_stars(listing: Dictionary) -> int:
	return int(_seller(String(listing.seller)).get("stars", 0))


func seller_sales(listing: Dictionary) -> int:
	return int(_seller(String(listing.seller)).get("sales", 0))


func title_of(listing: Dictionary) -> String:
	return Loc.text("listing_%s_title" % String(listing.template).to_lower())


func desc_of(listing: Dictionary) -> String:
	return Loc.text("listing_%s_desc" % String(listing.template).to_lower())


## A veteran with five stars asks REP_DISCOUNT_5STAR less (docs/GDD-systems.md section 7).
func has_star_discount(listing: Dictionary) -> bool:
	return _archetype_of(String(listing.seller)) == "veteran" and seller_stars(listing) >= 5


## What the player pays now: the ask, the five-star discount and the haggled share, rounded once.
func price_of(listing: Dictionary) -> int:
	return _priced(listing, float(listing.haggle))


## The price a haggle of `percent` off the ask would give: the offer the player names.
func price_with_haggle(listing: Dictionary, percent: int) -> int:
	return _priced(listing, percent / 100.0)


func _priced(listing: Dictionary, share: float) -> int:
	var price := float(listing.ask)
	if has_star_discount(listing):
		price *= 1.0 - Game.const_float("REP_DISCOUNT_5STAR")
	return maxi(roundi(price * (1.0 - share)), 1)


# ---- haggling ----

## ok, locked (rank below Medlem), fixed (a bargain or any retailer post) or used (the one try is spent).
func haggle_state(listing: Dictionary) -> String:
	if listing.venue != VENUE_MARKNAD or listing.flag == "bargain":
		return "fixed"
	if Profile.rank < Game.const_int("HAGGLE_MIN_RANK"):
		return "locked"
	return "used" if float(listing.haggle) > 0.0 or int(listing.get("tries", 0)) >= Game.const_int("HAGGLE_MAX_TRIES") else "ok"


## The chance that `percent` (5, 10 or 15) off is accepted, for a tone (&"saklig", &"snall" or &"syrlig").
func haggle_chance(percent: int, tone: StringName) -> float:
	var chance := Game.const_float("HAGGLE_P_%d" % percent)
	if tone == &"snall":
		chance += Game.const_float("HAGGLE_TONE_SNALL")
	elif tone == &"syrlig":
		chance += Game.const_float("HAGGLE_TONE_SYRLIG")
	return clampf(chance, 0.0, 1.0)


## One try at `percent` off. `{ok, state}`: when the seller agrees the annons keeps the new price; when not, it is withdrawn.
## A listing that cannot be haggled answers `{ok: false, state: <why>}` and changes nothing.
func haggle(listing_id: String, percent: int, tone: StringName) -> Dictionary:
	var listing := find(listing_id)
	if listing.is_empty() or listing.state != "open":
		return {"ok": false, "state": "gone"}
	var state := haggle_state(listing)
	if state != "ok":
		return {"ok": false, "state": state}
	listing["tries"] = int(listing.get("tries", 0)) + 1
	var accepted := rng.randf() < haggle_chance(percent, tone)
	if accepted:
		listing["haggle"] = percent / 100.0
	else:
		listing["state"] = "gone"
	changed.emit()
	return {"ok": accepted, "state": "accepted" if accepted else "refused", "price": price_of(listing)}


# ---- buying ----

## True when a held Garantibevis can cover this purchase (Marknad only).
func can_use_warranty(listing: Dictionary) -> bool:
	return listing.venue == VENUE_MARKNAD and inventory.has_item(KEY_WARRANTY)


## Buys a listing. `{ok, reason}` with reason gone, poor (not enough Likes) or full (no room in the bag). On success:
## `outcome` is delivered (a fake sale delivers too), scam (an Undvik arrived) or bot (nothing came), `price`, `item_id`,
## `grade` (what arrived, "" for a bot), `refund` (the Garantibevis paid back), `stars` (the seller's new stars, or 0),
## `receipt` (a Returkvitto came with it) and `nocable` (Inkomplett gear without its cable).
func buy(listing_id: String, use_warranty := false) -> Dictionary:
	var listing := find(listing_id)
	if listing.is_empty() or listing.state != "open":
		return {"ok": false, "reason": "gone"}
	var price := price_of(listing)
	if Profile.likes < price:
		return {"ok": false, "reason": "poor", "price": price}
	var flag := String(listing.flag)
	var item_id := String(listing.item_id)
	var grade := "" if flag == "bot" else String(listing.true_award)
	var extra := {}
	if listing.venue == "inkomplett" and Items.is_gear(item_id):
		extra["nocable"] = true  # the cashier's gear comes without its cable
	if flag != "bot" and not inventory.can_add(item_id, grade, 1, extra):
		return {"ok": false, "reason": "full", "price": price}
	var covered := use_warranty and can_use_warranty(listing)
	Profile.spend_likes(price)
	if covered:
		inventory.remove(KEY_WARRANTY, "", 1)
	var result := {"ok": true, "price": price, "item_id": item_id, "grade": grade, "refund": 0, "stars": 0, "receipt": false, "nocable": extra.has("nocable"), "covered": covered, "outcome": "delivered"}
	match flag:
		"bot":
			result["outcome"] = "bot"
			for other in listings:  # the account is deleted, and with it every other post it had
				if other.seller == listing.seller and other.venue == listing.venue:
					other["state"] = "gone"
		"scam":
			result["outcome"] = "scam"
			inventory.add(item_id, grade, 1, extra)
			listing["state"] = "gone"
		_:
			inventory.add(item_id, grade, 1, extra)
			if listing.venue != VENUE_MARKNAD and flag != "bargain":
				pass  # a shop post stays in stock; a bargain is the last units
			else:
				listing["state"] = "gone"
			if listing.venue == VENUE_MARKNAD:
				result["stars"] = _reward_seller(listing)
			if listing.venue == "netoffnet":
				_give_receipt(item_id, grade, price)
				result["receipt"] = true
	if covered and result.outcome != "delivered":
		result["refund"] = roundi(price * Game.const_float("WARRANTY_REFUND"))
		Profile.add_likes(int(result.refund))
	changed.emit()
	return result


## The seller got a delivered purchase: one more star (to 5) and one more sale. Returns the new stars when they rose.
func _reward_seller(listing: Dictionary) -> int:
	var record := _seller(String(listing.seller))
	var stars := int(record.stars)
	record["sales"] = int(record.sales) + 1
	record["stars"] = mini(stars + Game.const_int("REP_GAIN_PURCHASE"), 5)
	return int(record.stars) if int(record.stars) > stars else 0


## Hands over the Returkvitto of a NetOffNet purchase. A full bag of receipts makes room by dropping a dead one first, then the oldest.
func _give_receipt(item_id: String, grade: String, paid: int) -> void:
	while inventory.count(KEY_RECEIPT) >= Game.const_int("BAG_RECEIPT_MAX"):
		var at := _receipt_at(false)
		if at < 0:
			at = _receipt_at(true)
		if at < 0:
			break
		_drop_receipt_at(at)
	inventory.add(KEY_RECEIPT, Items.award_of(KEY_RECEIPT), 1, {"covers": {"item_id": item_id, "grade": grade, "paid": paid}})


# ---- selling ----

## What a member offers for an item: SELL_RATE of its fair value at the true grade, plus the Hedersmedlem bonus.
func sell_value(item_id: String, grade: String) -> int:
	var rate := Game.const_float("SELL_RATE")
	if Profile.rank >= Game.const_int("SELL_BONUS_MIN_RANK"):
		rate += Game.const_float("PERK_HEDERSMEDLEM_SELL_BONUS")
	return roundi(Items.fair(item_id, grade) * rate)


## Sells one unit of a bag stack. `{ok, reason, price, item_id, grade}`. Key items are not in the bag, so they are never
## offered (the caller says `npc_marknad_sell_key` when the player points at one).
func sell(stack_index: int) -> Dictionary:
	if stack_index < 0 or stack_index >= inventory.stacks.size():
		return {"ok": false, "reason": "gone"}
	var stack := inventory.stacks[stack_index]
	var item_id := String(stack.item_id)
	var grade := String(stack.grade)
	var price := sell_value(item_id, grade)
	inventory.take_unit(stack_index)
	Profile.add_likes(price)
	changed.emit()
	return {"ok": true, "price": price, "item_id": item_id, "grade": grade}


# ---- returns (NetOffNet) ----

## The first held Returkvitto whose purchase is still in the bag or on the body, or an empty dictionary.
func receipt() -> Dictionary:
	var at := _receipt_at(true)
	return inventory.keys[at] if at >= 0 else {}


## The first held Returkvitto whose purchase is gone (sold, used or lost), or an empty dictionary. The desk offers to tear it up.
func stale_receipt() -> Dictionary:
	var at := _receipt_at(false)
	return inventory.keys[at] if at >= 0 else {}


## none (no receipt at all), stale (receipts, but none of their purchases is held any more), used (one return per cycle) or ok.
func return_state() -> String:
	if receipt().is_empty():
		return "none" if stale_receipt().is_empty() else "stale"
	return "used" if return_cycle == cycle else "ok"


## Takes the covered purchase back for RETURN_RATE of what was paid. `{ok, state, price, item_id}`.
func do_return() -> Dictionary:
	var state := return_state()
	if state != "ok":
		return {"ok": false, "state": state}
	var at := _receipt_at(true)
	var covers: Dictionary = inventory.keys[at].covers
	var refund := roundi(float(covers.paid) * Game.const_float("RETURN_RATE"))
	_take_back(String(covers.item_id), String(covers.grade))
	_drop_receipt_at(at)
	return_cycle = cycle
	Profile.add_likes(refund)
	changed.emit()
	return {"ok": true, "state": "ok", "price": refund, "item_id": covers.item_id}


## Throws away the first dead Returkvitto. True when there was one.
func discard_stale_receipt() -> bool:
	var at := _receipt_at(false)
	if at < 0:
		return false
	_drop_receipt_at(at)
	changed.emit()
	return true


## The index in `inventory.keys` of the first Returkvitto whose purchase is held (`live`) or gone, or -1.
func _receipt_at(live: bool) -> int:
	for i in inventory.keys.size():
		var key := inventory.keys[i]
		if key.item_id != KEY_RECEIPT:
			continue
		var covers: Dictionary = key.get("covers", {})
		if _holds(String(covers.get("item_id", "")), String(covers.get("grade", ""))) == live:
			return i
	return -1


func _drop_receipt_at(at: int) -> void:
	if at >= 0:
		inventory.keys.remove_at(at)
		inventory.changed.emit()


func _holds(item_id: String, grade: String) -> bool:
	if inventory.count(item_id, grade) > 0:
		return true
	for slot in inventory.equipment:
		if inventory.equipment[slot].item_id == item_id and inventory.equipment[slot].grade == grade:
			return true
	return false


func _take_back(item_id: String, grade: String) -> void:
	if inventory.remove(item_id, grade, 1) > 0:
		return
	for slot in inventory.equipment.keys():
		if inventory.equipment[slot].item_id == item_id and inventory.equipment[slot].grade == grade:
			inventory.equipment.erase(slot)
			inventory.changed.emit()
			return


# ---- sellers ----

func _seller(seller_id: String) -> Dictionary:
	if not sellers.has(seller_id):
		var stars := 0
		var sales := 0
		match _archetype_of(seller_id):
			"veteran":
				stars = rng.randi_range(Game.const_int("REP_START_LEGIT_MIN"), 4)
				sales = rng.randi_range(VETERAN_SALES.x, VETERAN_SALES.y)
			"lowstar":
				stars = rng.randi_range(1, Game.const_int("REP_START_SCAM_MAX"))
				sales = rng.randi_range(LOWSTAR_SALES.x, LOWSTAR_SALES.y)
			"fakefive":
				stars = 5
				sales = rng.randi_range(FAKEFIVE_SALES.x, FAKEFIVE_SALES.y)
		sellers[seller_id] = {"stars": stars, "sales": sales}
	return sellers[seller_id]


func _archetype_of(seller_id: String) -> String:
	return String(_seller_rows.get(seller_id, {}).get("archetype", "clerk"))


func _sellers_in_use() -> Array[String]:
	var used: Array[String] = []
	for listing in listings:
		used.append(String(listing.seller))
	return used


## A seller of an archetype that no listing of this cycle uses yet (any of them once they all are).
func _pick_seller(archetype: String, used: Array[String]) -> String:
	var free: Array[String] = []
	var all: Array[String] = []
	for id in _seller_rows:
		if _seller_rows[id].archetype == archetype:
			all.append(id)
			if not used.has(id):
				free.append(id)
	var pool := free if not free.is_empty() else all
	return pool[rng.randi_range(0, pool.size() - 1)]


# ---- draw helpers ----

func _templates_of(venue: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for template in _templates:
		if template.venue == venue:
			out.append(template)
	return out


## A staple is a legit retailer post at exactly 1.0 x the fair value: it is always in its thread (docs/GDD-items.md section 1).
static func _is_staple(template: Dictionary) -> bool:
	return template.venue != VENUE_MARKNAD and template.flag == "legit" and is_equal_approx(float(template.price_multiplier_min), 1.0) and is_equal_approx(float(template.price_multiplier_max), 1.0)


static func _top_ask(template: Dictionary) -> int:
	return roundi(Items.fair(String(template.item_id), Items.award_of(String(template.item_id))) * float(template.price_multiplier_max))


static func _count_item(picks: Array[Dictionary], item_id: String) -> int:
	var count := 0
	for pick in picks:
		count += 1 if pick.item_id == item_id else 0
	return count


## Moves a random template of `options` out of `rest` and into `picks`, if any is left.
func _take_random(options: Array[Dictionary], rest: Array[Dictionary], picks: Array[Dictionary]) -> void:
	var live: Array[Dictionary] = []
	for option in options:
		if rest.has(option) and _count_item(picks, option.item_id) < 2:
			live.append(option)
	if live.is_empty():
		return
	var chosen := live[rng.randi_range(0, live.size() - 1)]
	picks.append(chosen)
	rest.erase(chosen)
	options.erase(chosen)


func _weighted(candidates: Array[Dictionary]) -> Dictionary:
	var weights: Array[float] = []
	var total := 0.0
	for template in candidates:
		var weight := Game.const_float("MARKET_WEIGHT_" + String(template.flag).to_upper())
		weights.append(weight)
		total += weight
	var roll := rng.randf() * total
	for i in candidates.size():
		roll -= weights[i]
		if roll <= 0.0:
			return candidates[i]
	return candidates[candidates.size() - 1]


## The board with the fewest annonser so far (the first of equals, so a shuffle of the picks is the randomness).
func _lightest(load_per_board: Array[int]) -> int:
	var best: Array[int] = []
	var lowest: int = load_per_board.min()
	for i in load_per_board.size():
		if load_per_board[i] == lowest:
			best.append(i)
	return best[rng.randi_range(0, best.size() - 1)]


# ---- the save ----

func _collect() -> Dictionary:
	return {
		"cycle": cycle, "cycle_playtime": cycle_playtime, "cycle_bosses": cycle_bosses, "return_cycle": return_cycle,
		"listings": listings.duplicate(true), "daily": daily_ids.duplicate(), "sellers": sellers.duplicate(true), "bots": bot_names.duplicate(),
		"held": held_id, "stale": stale,
	}


## A missing section is a new game; a hand-edited one is read defensively (a listing needs a known item and template). A
## listing whose venue, item or flag no longer match its template (a save from before the retailers kept to their own goods) is
## dropped, and `stale` has the next visit draw a new cycle.
func _apply(data: Variant) -> void:
	stale = false
	cycle = 0
	cycle_playtime = 0.0
	cycle_bosses = 0
	return_cycle = 0
	listings.clear()
	daily_ids.clear()
	held_id = ""
	sellers.clear()
	bot_names = {}
	if not data is Dictionary:
		return
	var saved: Dictionary = data
	cycle = maxi(int(saved.get("cycle", 0)), 0)
	cycle_playtime = maxf(float(saved.get("cycle_playtime", 0.0)), 0.0)
	cycle_bosses = clampi(int(saved.get("cycle_bosses", 0)), 0, BOSSES)
	return_cycle = maxi(int(saved.get("return_cycle", 0)), 0)
	stale = bool(saved.get("stale", false))
	var known: Dictionary[String, Dictionary] = {}
	for template in _templates:
		known[String(template.id)] = template
	for entry: Variant in saved.get("listings", []):
		if entry is Dictionary and known.has(String((entry as Dictionary).get("template", ""))) and Items.exists(String((entry as Dictionary).get("item_id", ""))):
			var listing: Dictionary = (entry as Dictionary).duplicate()
			var template := known[String(listing.template)]
			if String(listing.get("venue", "")) != template.venue or String(listing.item_id) != template.item_id or String(listing.get("flag", "")) != template.flag:
				stale = true
				continue
			listing["ask"] = maxi(int(listing.get("ask", 1)), 1)
			listing["board"] = int(listing.get("board", -1))
			listing["haggle"] = clampf(float(listing.get("haggle", 0.0)), 0.0, 0.5)
			listing["staple"] = bool(listing.get("staple", false))
			listing["flash"] = bool(listing.get("flash", false))
			listings.append(listing)
	for id: Variant in saved.get("daily", []):
		if find(String(id)).is_empty() == false:
			daily_ids.append(String(id))
	var saved_held := String(saved.get("held", ""))
	if saved_held != "" and not find(saved_held).is_empty():
		held_id = saved_held
	var saved_sellers: Variant = saved.get("sellers")
	if saved_sellers is Dictionary:
		for id: Variant in saved_sellers:
			var record: Variant = (saved_sellers as Dictionary)[id]
			if _seller_rows.has(String(id)) and record is Dictionary:
				sellers[String(id)] = {"stars": clampi(int((record as Dictionary).get("stars", 0)), 0, 5), "sales": maxi(int((record as Dictionary).get("sales", 0)), 0)}
	var saved_bots: Variant = saved.get("bots")
	if saved_bots is Dictionary:
		bot_names = (saved_bots as Dictionary).duplicate()
