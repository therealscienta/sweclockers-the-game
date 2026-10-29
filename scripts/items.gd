# res://scripts/items.gd
class_name Items
extends RefCounted
## data/items.csv and the Award-grade rules around it (docs/GDD-systems.md section 7, docs/GDD-items.md). Static
## lookups only: the bag is `Inventory`, the prices and listings are `Market`.
##
## Grades are the `award` words of items.csv and listings.csv: toppklass, utmarkt, bra_produkt, missar_malet, undvik.

const PATH := "res://data/items.csv"
const GRADES: Array[String] = ["toppklass", "utmarkt", "bra_produkt", "missar_malet", "undvik"]
const POWER_KEYS: Dictionary[String, String] = {
	"toppklass": "GRADE_POWER_TOPPKLASS", "utmarkt": "GRADE_POWER_UTMARKT", "bra_produkt": "GRADE_POWER_BRA",
	"missar_malet": "GRADE_POWER_MISSAR", "undvik": "GRADE_POWER_UNDVIK",
}
const PRICE_KEYS: Dictionary[String, String] = {
	"toppklass": "GRADE_PRICE_TOPPKLASS", "utmarkt": "GRADE_PRICE_UTMARKT", "bra_produkt": "GRADE_PRICE_BRA",
	"missar_malet": "GRADE_PRICE_MISSAR", "undvik": "GRADE_PRICE_UNDVIK",
}
const NAME_KEYS: Dictionary[String, String] = {
	"toppklass": "ui_award_toppklass", "utmarkt": "ui_award_utmarkt", "bra_produkt": "ui_award_bra",
	"missar_malet": "ui_award_missar", "undvik": "ui_award_undvik",
}
const SLOTS: Array[String] = ["chip", "cooler", "psu"]
const SLOT_KEYS: Dictionary[String, String] = {"chip": "item_slot_chip", "cooler": "item_slot_cooler", "psu": "item_slot_psu"}

static var _table: Dictionary[String, Dictionary] = {}


## Every row of items.csv by id.
static func table() -> Dictionary[String, Dictionary]:
	if _table.is_empty():
		for row in CsvTable.rows(PATH):
			_table[String(row.id)] = row
	return _table


## The items.csv row of an item (empty for an id nobody knows).
static func get_item(item_id: String) -> Dictionary:
	return table().get(item_id, {})


static func exists(item_id: String) -> bool:
	return table().has(item_id)


## consumable, gear, key or collectible.
static func type_of(item_id: String) -> String:
	return String(get_item(item_id).get("type", ""))


## Key items live outside the 12 bag stacks (docs/GDD-items.md section 6).
static func is_key(item_id: String) -> bool:
	return type_of(item_id) == "key"


static func is_gear(item_id: String) -> bool:
	return type_of(item_id) == "gear"


## The item's own grade (items.csv `award`).
static func award_of(item_id: String) -> String:
	return String(get_item(item_id).get("award", "bra_produkt"))


static func name_of(item_id: String) -> String:
	return Loc.text("item_%s_name" % item_id)


static func grade_name(grade: String) -> String:
	return Loc.text(String(NAME_KEYS.get(grade, "ui_award_bra")))


## `effect` of items.csv as key -> raw value: "slot:chip;atk:4;camp:none" gives {slot: chip, atk: 4, camp: none}.
static func effects(item_id: String) -> Dictionary:
	var out := {}
	for token in String(get_item(item_id).get("effect", "")).split(";", false):
		var parts := token.split(":", true, 1)
		out[parts[0]] = parts[1] if parts.size() > 1 else ""
	return out


## A number, or the name of a constants.csv row ("HEAL_SMALL").
static func effect_value(raw: String) -> float:
	return raw.to_float() if raw.is_valid_float() else Game.const_float(raw)


## GRADE_POWER_*: multiplies an item's effect and a gear bonus.
static func power(grade: String) -> float:
	return Game.const_float(String(POWER_KEYS.get(grade, "GRADE_POWER_BRA")))


## GRADE_PRICE_*: multiplies the base value into a fair value.
static func price_mult(grade: String) -> float:
	return Game.const_float(String(PRICE_KEYS.get(grade, "GRADE_PRICE_BRA")))


## The fair value in Likes of an item at a grade: `fair_value_likes` times GRADE_PRICE_*.
static func fair(item_id: String, grade: String) -> int:
	return roundi(float(get_item(item_id).get("fair_value_likes", "0")) * price_mult(grade))


## A multiplier as the card writes it: "3" for 3.0, "2,5" for 2.5 (Swedish decimal comma).
static func _times(value: float) -> String:
	return str(roundi(value)) if is_equal_approx(value, roundf(value)) else ("%.1f" % value).replace(".", ",")


## Item effect lines for the bag card (heal, repel, camp and the gear bonuses at the stack's grade).
static func effect_lines(item_id: String, grade: String) -> Array[String]:
	var lines: Array[String] = []
	var fx := effects(item_id)
	if fx.has("heal"):
		lines.append(Loc.text("item_effect_heal", {"n": roundi(effect_value(fx.heal) * power(grade))}))
	if fx.has("repel"):
		lines.append(Loc.text("item_effect_repel", {"n": roundi(effect_value(fx.repel))}))
	if fx.has("cure"):
		lines.append(Loc.text("item_effect_cure"))
	if fx.has("focus"):
		lines.append(Loc.text("item_effect_focus", {"n": roundi(effect_value(fx.focus) * power(grade))}))
	if fx.has("clear_copies"):
		lines.append(Loc.text("item_effect_clear_copies"))
	if fx.has("volt"):
		lines.append(Loc.text("item_effect_volt", {"n": _times(effect_value(fx.volt))}))
	if fx.has("backfire"):
		lines.append(Loc.text("item_effect_backfire", {"percent": roundi(effect_value(fx.backfire) * 100.0), "n": roundi(Game.const_float("VOLT_BACKFIRE_PCT") * 100.0)}))
	for stat in ["atk", "def", "hp"]:
		if fx.has(stat):
			lines.append(Loc.text("item_effect_" + stat, {"n": roundi(effect_value(fx[stat]) * power(grade))}))
	if fx.has("camp"):
		lines.append(Loc.text("item_effect_camp_" + String(fx.camp)))
	for key in ["gate", "fix", "claim", "ride", "doom"]:
		if fx.has(key):
			lines.append(Loc.text("item_effect_%s_%s" % [key, fx[key]]))
	if lines.is_empty():
		lines.append(Loc.text("item_effect_none"))
	return lines
