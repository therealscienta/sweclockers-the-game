# res://scripts/inventory.gd
class_name Inventory
extends Node
## The bag (S9, docs/GDD-tech.md section 18): up to INV_SLOTS stacks of at most STACK_MAX, the key items that live outside
## them, and the three gear slots (chip, cooler, PSU). It holds state and the rules around it and shows nothing; the
## screens are `Trade`'s. Likes, Points and HP stay `Profile`'s: the bag only tells it the gear bonus (`Profile.set_gear`).
##
## A stack is `{item_id, grade, qty}`, plus `nocable: true` on gear that came from Inkomplett without a cable. A key item is
## the same, plus `covers` on a Returkvitto (the purchase it takes back). Gear slots hold `{item_id, grade, nocable?}`.
## The grade is the item's *true* grade: a scam delivers Undvik, so the stack, the bonus and the price all use it.
##
## Main adds one node next to `Session`; it registers the save sections `inventory` and `equipment`.

signal changed

const STACKS_SECTION := "inventory"
const EQUIPMENT_SECTION := "equipment"
const KEY_CABLE := "key_kabel"
## The Turbostolen (V8, docs/GDD-tech.md section 31): a key item that no battle, listing or sale ever touches. Boss 2's first clear hands it over and sets
## `FLAG_RIDE_ITEM` in the same call (the gate atom `item:key_turbostol` reads that flag, so `Profile` stays free of the bag); the bag switches
## `FLAG_RIDE_ON`, which `Overworld.riding()` reads through `ride_check`.
const KEY_RIDE := "key_turbostol"
const FLAG_RIDE_ITEM := "item_key_turbostol"
const FLAG_RIDE_ON := "ride_on"

var stacks: Array[Dictionary] = []
var keys: Array[Dictionary] = []
var equipment: Dictionary = {}  ## slot -> {item_id, grade, nocable?}


func begin() -> void:
	Save.register(STACKS_SECTION, _collect_stacks, _apply_stacks)
	Save.register(EQUIPMENT_SECTION, _collect_equipment, _apply_equipment)
	changed.connect(_on_changed)


func _exit_tree() -> void:
	Save.unregister(STACKS_SECTION)
	Save.unregister(EQUIPMENT_SECTION)


# ---- questions ----

func stacks_used() -> int:
	return stacks.size()


func capacity() -> int:
	return Game.const_int("INV_SLOTS")


## How many of an item the bag and the key list hold, any grade (or only `grade`).
func count(item_id: String, grade := "") -> int:
	var total := 0
	for stack in _list_for(item_id):
		if stack.item_id == item_id and (grade == "" or stack.grade == grade):
			total += int(stack.qty)
	return total


func has_item(item_id: String, grade := "") -> bool:
	return count(item_id, grade) > 0


## True when `qty` more of the item fit: a stack with room, or a free stack. Key items never take a bag stack.
func can_add(item_id: String, grade: String, qty := 1, extra: Dictionary = {}) -> bool:
	var room := 0
	var list := _list_for(item_id)
	for stack in list:
		if _same(stack, item_id, grade, extra):
			room += Game.const_int("STACK_MAX") - int(stack.qty)
	if Items.is_key(item_id):
		return room + Game.const_int("STACK_MAX") >= qty
	room += (capacity() - stacks.size()) * Game.const_int("STACK_MAX")
	return room >= qty


## The best true grade held of an item, or "" (the Grindvakten asks for a Toppklass GPU).
func best_grade(item_id: String) -> String:
	for grade in Items.GRADES:
		if has_item(item_id, grade):
			return grade
	return ""


## True when a Strömkabel is held: gear from Inkomplett then runs at full power (CABLE_PENALTY no longer applies).
func has_cable() -> bool:
	return has_item(KEY_CABLE)


## What the gear adds: `{hp, atk, def}`, each item's effect at its grade (x GRADE_POWER_*), x CABLE_PENALTY for a cableless
## piece while no Strömkabel is held, rounded half up per item.
func gear_bonus() -> Dictionary:
	var bonus := {"hp": 0, "atk": 0, "def": 0}
	for slot in equipment:
		var piece: Dictionary = equipment[slot]
		var fx := Items.effects(piece.item_id)
		var mult := Items.power(piece.grade)
		if bool(piece.get("nocable", false)) and not has_cable():
			mult *= Game.const_float("CABLE_PENALTY")
		for stat in bonus:
			if fx.has(stat):
				bonus[stat] += roundi(Items.effect_value(fx[stat]) * mult)
	return bonus


## The battle's view of the bag: `ctx.inventory` (`{item_id, grade, qty}` per bag stack; a copy, the battle changes its own)
## and `ctx.equipment` (`slot -> item id`, which is all the battle reads of it).
func battle_stacks() -> Array:
	var out: Array = []
	for stack in stacks:
		out.append({"item_id": stack.item_id, "grade": stack.grade, "qty": stack.qty})
	return out


func equipment_ids() -> Dictionary:
	var out := {}
	for slot in equipment:
		out[slot] = equipment[slot].item_id
	return out


# ---- changes ----

## Puts `qty` of an item in the bag (a key item on the key list) and returns how many fit; a bag that is full takes none.
## `extra` is `nocable` or `covers`.
func add(item_id: String, grade: String, qty := 1, extra: Dictionary = {}) -> int:
	if not Items.exists(item_id) or qty <= 0:
		return 0
	var list := _list_for(item_id)
	var left := qty
	var stack_max := Game.const_int("STACK_MAX")
	if not extra.has("covers"):  # a receipt is its own entry, never merged
		for stack in list:
			if left > 0 and _same(stack, item_id, grade, extra):
				var take := mini(left, stack_max - int(stack.qty))
				stack["qty"] = int(stack.qty) + take
				left -= take
	while left > 0 and (Items.is_key(item_id) or stacks.size() < capacity()):
		var take := mini(left, stack_max)
		var fresh := {"item_id": item_id, "grade": grade, "qty": take}
		fresh.merge(extra)
		list.append(fresh)
		left -= take
	if left < qty:
		changed.emit()
	return qty - left


## Takes `qty` of an item with `grade` (any grade when empty) out of the bag or the key list; returns how many it took.
## Emptied stacks go. The bag drains from its last stack, the part-full one, so no slot is wasted; the key list from its first
## entry, so the oldest of several Returkvitton is the one that goes.
func remove(item_id: String, grade := "", qty := 1) -> int:
	var list := _list_for(item_id)
	var left := qty
	var order := range(list.size())
	if not Items.is_key(item_id):
		order.reverse()
	var emptied: Array[int] = []
	for i: int in order:
		var stack := list[i]
		if left > 0 and stack.item_id == item_id and (grade == "" or stack.grade == grade):
			var take := mini(left, int(stack.qty))
			stack["qty"] = int(stack.qty) - take
			left -= take
			if int(stack.qty) <= 0:
				emptied.append(i)
	emptied.sort()
	emptied.reverse()
	for i in emptied:
		list.remove_at(i)
	if left < qty:
		changed.emit()
	return qty - left


## Takes one unit out of a bag stack, whatever its extras (the stack goes when it is empty). False for a bad index.
func take_unit(stack_index: int) -> bool:
	if stack_index < 0 or stack_index >= stacks.size():
		return false
	var stack := stacks[stack_index]
	stack["qty"] = int(stack.qty) - 1
	if int(stack.qty) <= 0:
		stacks.remove_at(stack_index)
	changed.emit()
	return true


## Applies what an encounter reported (`items_lost` and `items_gained`, lists of `{item_id, grade, qty}`).
func apply_result(gained: Array, lost: Array) -> void:
	for entry: Dictionary in lost:
		remove(String(entry.get("item_id", "")), String(entry.get("grade", "")), int(entry.get("qty", 1)))
	for entry: Dictionary in gained:
		add(String(entry.get("item_id", "")), String(entry.get("grade", Items.award_of(String(entry.get("item_id", ""))))), int(entry.get("qty", 1)))


## Puts one unit of a bag stack into its gear slot; the piece that was there goes back to the bag. `{ok, reason}` with
## reason `full` (nowhere to put the old piece), `not_gear` or `gone`.
func equip(stack_index: int) -> Dictionary:
	if stack_index < 0 or stack_index >= stacks.size():
		return {"ok": false, "reason": "gone"}
	var stack := stacks[stack_index]
	if not Items.is_gear(stack.item_id):
		return {"ok": false, "reason": "not_gear"}
	var slot := String(Items.effects(stack.item_id).get("slot", ""))
	var piece := {"item_id": stack.item_id, "grade": stack.grade}
	if bool(stack.get("nocable", false)):
		piece["nocable"] = true
	var old: Dictionary = equipment.get(slot, {})
	# The unit leaves the stack first, so a one-unit stack frees its place for the old piece.
	stack["qty"] = int(stack.qty) - 1
	var emptied := int(stack.qty) <= 0
	if emptied:
		stacks.remove_at(stack_index)
	if not old.is_empty() and not can_add(old.item_id, old.grade, 1, _extra_of(old)):
		if emptied:
			stacks.insert(stack_index, stack)
		stack["qty"] = int(stack.qty) + 1
		return {"ok": false, "reason": "full"}
	equipment[slot] = piece
	if not old.is_empty():
		add(old.item_id, old.grade, 1, _extra_of(old))
	changed.emit()
	return {"ok": true, "slot": slot, "item_id": piece.item_id, "grade": piece.grade, "replaced": old.get("item_id", "")}


## Takes a piece off and puts it in the bag. `{ok, reason}` with reason `full` or `empty`.
func unequip(slot: String) -> Dictionary:
	if not equipment.has(slot):
		return {"ok": false, "reason": "empty"}
	var piece: Dictionary = equipment[slot]
	if not can_add(piece.item_id, piece.grade, 1, _extra_of(piece)):
		return {"ok": false, "reason": "full"}
	equipment.erase(slot)
	add(piece.item_id, piece.grade, 1, _extra_of(piece))
	changed.emit()
	return {"ok": true, "slot": slot, "item_id": piece.item_id, "grade": piece.grade}


## Uses a consumable outside a battle: a heal heals, a Repel starts. `{ok, reason, hp, steps}`; reason `hp_full`,
## `cant_use` (a battle item) or `gone`.
func use(stack_index: int) -> Dictionary:
	if stack_index < 0 or stack_index >= stacks.size():
		return {"ok": false, "reason": "gone"}
	var stack := stacks[stack_index]
	var fx := Items.effects(stack.item_id)
	if Items.type_of(stack.item_id) != "consumable" or not (fx.has("heal") or fx.has("repel")):
		return {"ok": false, "reason": "cant_use"}
	var result := {"ok": true, "item_id": stack.item_id, "grade": stack.grade, "hp": 0, "steps": 0}
	if fx.has("heal"):
		if Profile.hp >= Profile.max_hp:
			return {"ok": false, "reason": "hp_full"}
		var before := Profile.hp
		Profile.set_hp(Profile.hp + roundi(Items.effect_value(fx.heal) * Items.power(stack.grade)))
		result["hp"] = Profile.hp - before
	if fx.has("repel"):
		EncounterManager.use_repel()
		result["steps"] = Game.const_int("REPEL_STEPS")
	stack["qty"] = int(stack.qty) - 1
	if int(stack.qty) <= 0:
		stacks.remove_at(stack_index)
	changed.emit()
	return result


## Back to an empty bag (a new game).
func reset() -> void:
	stacks.clear()
	keys.clear()
	equipment.clear()
	changed.emit()


# ---- internals ----

func _list_for(item_id: String) -> Array[Dictionary]:
	return keys if Items.is_key(item_id) else stacks


static func _same(stack: Dictionary, item_id: String, grade: String, extra: Dictionary) -> bool:
	return stack.item_id == item_id and stack.grade == grade and bool(stack.get("nocable", false)) == bool(extra.get("nocable", false)) and not stack.has("covers")


static func _extra_of(piece: Dictionary) -> Dictionary:
	return {"nocable": true} if bool(piece.get("nocable", false)) else {}


func _on_changed() -> void:
	Profile.set_gear(gear_bonus())
	Save.autosave()


# ---- the save ----

func _collect_stacks() -> Dictionary:
	return {"stacks": stacks.duplicate(true), "keys": keys.duplicate(true)}


func _apply_stacks(data: Variant) -> void:
	stacks.clear()
	keys.clear()
	if data is Dictionary:
		_load_list(stacks, (data as Dictionary).get("stacks"), false)
		_load_list(keys, (data as Dictionary).get("keys"), true)
	_refresh_gear()


func _collect_equipment() -> Dictionary:
	return equipment.duplicate(true)


func _apply_equipment(data: Variant) -> void:
	equipment.clear()
	if data is Dictionary:
		for slot: String in Items.SLOTS:
			var piece: Variant = (data as Dictionary).get(slot)
			if piece is Dictionary and Items.is_gear(String((piece as Dictionary).get("item_id", ""))) and Items.GRADES.has(String((piece as Dictionary).get("grade", ""))):
				if String(Items.effects(piece.item_id).get("slot", "")) == slot:
					var kept := {"item_id": piece.item_id, "grade": piece.grade}
					if bool(piece.get("nocable", false)):
						kept["nocable"] = true
					equipment[slot] = kept
	_refresh_gear()


## Loads a saved list defensively: unknown items, bad grades, empty and oversize stacks are dropped, so a hand-edited file
## cannot break a rule (the bag never holds more than INV_SLOTS stacks).
func _load_list(into: Array[Dictionary], raw: Variant, key_list: bool) -> void:
	if not raw is Array:
		return
	for entry: Variant in raw:
		if not entry is Dictionary:
			continue
		var item_id := String((entry as Dictionary).get("item_id", ""))
		var grade := String((entry as Dictionary).get("grade", ""))
		var qty := clampi(int((entry as Dictionary).get("qty", 0)), 0, Game.const_int("STACK_MAX"))
		if not Items.exists(item_id) or Items.is_key(item_id) != key_list or not Items.GRADES.has(grade) or qty <= 0:
			continue
		if not key_list and into.size() >= capacity():
			break
		var kept := {"item_id": item_id, "grade": grade, "qty": qty}
		if bool((entry as Dictionary).get("nocable", false)):
			kept["nocable"] = true
		if (entry as Dictionary).get("covers") is Dictionary:
			kept["covers"] = (entry as Dictionary).covers
		into.append(kept)


func _refresh_gear() -> void:
	Profile.set_gear(gear_bonus())
