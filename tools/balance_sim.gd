# res://tools/balance_sim.gd
extends SceneTree
## The balance pass's instrument (P-10, M6). It plays the typical first run of `tools/route_model.py` hundreds of times on the
## real rules: every wild fight is a `BattleRules` fight against a row of data/encounters.csv, paid by `EncounterManager.rewards_for`;
## the news comments, help threads, Dagens fynd, gear and the Toppklass GPU are the Likes and Points of the same constants the game
## reads, and each of the four bosses is a boss battle (V12) fought with the same policy and tried again after a defeat, as the game
## does it. It prints Markdown tables, so a retune can be read as a before and an after.
##
## Run:  godot --headless --fixed-fps 60 --path . --script res://tools/balance_sim.gd -- [options]
##   --mode=career|compact|economy|matrix|scalper|volt|voltgrid|rules   what to print (default career; compact is one line per area for the
##                    competent player (careful, perfect) and the button masher (attack, casual), for comparing two settings)
##   --runs=N         careers (career mode) or fights per cell (matrix, scalper, volt, rules); default 400
##   --seed=N         the dice (default 1)
##   --policy=attack|careful|volt   how the player fights (default careful: Defend under 45% HP and on the bait's "!", a Special
##                    with FOCUS to spare, a heal item under 30% HP; volt also throws a Voltpryl at the start of a fight it can afford)
##   --skill=perfect|casual   news tones and help answers: perfect always takes the best tone and the right answer; casual takes
##                    Saklig and the first answer (default perfect). A boss is fought by the policy in both.
##   --route=PATH     a timeline from `route_model.py --json` (default res://tools/fixtures/route_typical.json)
##   --set=NAME=V,NAME=V   constants.csv overrides for this run only ("what if VOLT_POWER were 4"); the files are not touched
##   --psu=N          the Nätagg's HP at Bra produkt for this run only
##   --lvl=ZONE=N,ZONE=N   every encounter row of the zone at level N (FIELD_A=2,YARD_M=3)
##   --buy=chip,psu,cooler   the order the player buys gear in when Likes allow (default chip,psu,cooler)
##   --volts=N        Voltpryl bought at Överklockaren on the volt policy (default 2)
##   --gifts=chip,cooler,psu,pay   the optional quests' rewards for a player who does them all (default none: the typical run does no
##                    optional quest). chip is Guldexemplaret (Kisellotteriet) and cooler the VapoKyl (the Doom quest), both taken once
##                    boss 2 is down; psu is Nätagg Platina 1000 (Gemtestet), taken once boss 3 is down; pay is the Doom quest's errand,
##                    the first Doom page and the Moderator's first escape, in Likes and Points, after boss 2. all takes every part.
## The player's fights follow tools/fight_policy.gd (the same policy `tools/check_playthrough.gd` plays through the real battle scene);
## the route is tools/route_model.py's typical run. The output of a default run is what the balance hand-over quotes. This is a
## tool and not a check: it asserts nothing (`check_s5` holds the sanity bands, `check_playthrough` the end to end run).
## The rules are loaded with load(): a `--script` run compiles its dependencies before the autoloads exist.

const ENEMIES: Array[String] = ["troll_bait", "troll_pedant", "troll_whiner", "bot_spam", "bot_scalper", "fan_intal", "fan_amdo", "fan_nvidja"]
const AREAS: Array[String] = ["S", "M", "D", "G", "K", "O"]
const AREA_NAMES: Dictionary[String, String] = {"S": "Kartan (Startsidan)", "M": "Marknad", "D": "Stationära datorer", "G": "Grafikkort", "K": "Kylning och överklockning", "O": "Övriga ämnen"}
const POWER_KEYS: Dictionary[String, String] = {
	"toppklass": "GRADE_POWER_TOPPKLASS", "utmarkt": "GRADE_POWER_UTMARKT", "bra_produkt": "GRADE_POWER_BRA",
	"missar_malet": "GRADE_POWER_MISSAR", "undvik": "GRADE_POWER_UNDVIK",
}
## The slot of each gear piece the player shops for, and the retail it is bought at (fair value, 1.0 at a staple): Unet's chip,
## Inkomplett's PSU and Eljätten's cooler.
const SHOP: Dictionary[String, String] = {"chip": "chip_quadcore", "psu": "psu_stabil", "cooler": "cool_orkan"}
## Inkomplett sends the PSU without its cable, so the player buys the Strömkabel with it (the cashier offers it) and the PSU
## runs at full power.
const CABLE_WITH: Dictionary[String, String] = {"psu": "key_kabel"}
## The Toppklass GPU: Marknad's legit annons asks 0.9 to 1.0 of its fair value (55 x GRADE_PRICE_TOPPKLASS), the player pays the middle.
const GPU_PRICE_SHARE := 0.95
## The boss battles of the four threads (data/encounters.csv B1 to B4), the rank the design plays each at (docs/GDD-bosses.md: Veteran, Entusiast,
## Hedersmedlem, Legend) and how many times a player tries one before the model calls them stuck (a defeat costs nothing, so most players go on).
const BOSSES: Array[String] = ["boss_beige", "boss_gpu", "boss_psu", "boss_troll"]
const BOSS_NAMES: Array[String] = ["Beigetornet", "GrillForce Ugn 9000", "Glödvolt 850", "Stortrollet"]
const BOSS_DESIGN_RANK: Array[int] = [2, 3, 4, 5]
const BOSS_TRIES_MAX := 30
## The gear the optional quests give (--gifts): the slot it takes, its item and the boss that has to be down before the quest opens.
const GIFTS: Dictionary[String, Array] = {"chip": ["chip_guld", 2], "cooler": ["cool_vapokyl", 2], "psu": ["psu_platina", 3]}
## A player who has lost BOSS_GRIND_AFTER tries in a row goes back out and fights BOSS_GRIND_FIGHTS wild fights in the boss's own thread (Points, loot, a
## rank-up that heals fully) (and the shop, with the Likes they brought) before the next try. The fights are booked apart (not in the fight tables, which stay the typical run) and shown per boss.
const BOSS_GRIND_AFTER := 3
const BOSS_GRIND_FIGHTS := 3
const BOSS_GRIND_ZONE: Array[String] = ["FIELD_B", "FIELD_C", "FIELD_D", "OVR"]

var _g: Node
var _fight_policy: RefCounted
var _em: Node
var _profile: Node
var _rules_script: GDScript
var _rng := RandomNumberGenerator.new()
var _opts: Dictionary[String, String] = {}
var _items: Dictionary[String, Dictionary] = {}
var _zones: Dictionary[String, Array] = {}
var _zone_area: Dictionary = {}
var _timeline: Array = []
var _policy := "careful"
var _skill := "perfect"
var _buy: Array = ["chip", "psu", "cooler"]
var _volts := 2
var _enemy_names: Dictionary[String, String] = {}


func _initialize() -> void:
	await process_frame  # autoload _ready() has run after the first frame
	TranslationServer.set_locale("sv")
	_g = root.get_node("Game")
	_em = root.get_node("EncounterManager")
	_profile = root.get_node("Profile")
	_rules_script = load("res://scripts/modes/battle_rules.gd")
	_fight_policy = load("res://tools/fight_policy.gd").new()
	_fight_policy.game = _g
	_read_options()
	_load_data()
	var runs := int(_opts.get("runs", "400"))
	match _opts.get("mode", "career"):
		"career":
			_career_report(runs)
		"compact":
			_compact_report(runs)
		"economy":
			_economy_report(runs)
		"matrix":
			_matrix_report(runs)
		"scalper":
			_scalper_report(runs)
		"volt":
			_volt_report(runs)
		"voltgrid":
			_volt_grid(runs)
		"rules":
			_rules_report(runs)
		_:
			printerr("unknown --mode ", _opts.get("mode"))
			quit(1)
			return
	quit(0)


# ---- setup ----

func _read_options() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--") and arg.contains("="):
			var parts := arg.trim_prefix("--").split("=", true, 1)
			_opts[parts[0]] = parts[1]
	_rng.seed = int(_opts.get("seed", "1"))
	_policy = _opts.get("policy", "careful")
	_skill = _opts.get("skill", "perfect")
	_volts = int(_opts.get("volts", "2"))
	if _opts.has("buy"):
		_buy = Array(_opts["buy"].split(",", false))
	for pair in String(_opts.get("set", "")).split(",", false):
		var kv: PackedStringArray = pair.split("=", true, 1)
		if kv.size() == 2 and _g.constants.has(kv[0]):
			_g.constants[kv[0]] = kv[1]
		else:
			printerr("--set: unknown constant ", pair)


func _load_data() -> void:
	for row in CsvTable.rows("res://data/items.csv"):
		_items[String(row.id)] = row
	if _opts.has("psu"):
		_items["psu_stabil"]["effect"] = "slot:psu;hp:%s" % _opts["psu"]
	var overrides := {}
	for pair in String(_opts.get("lvl", "")).split(",", false):
		var kv: PackedStringArray = pair.split("=", true, 1)
		if kv.size() == 2:
			overrides[kv[0]] = int(kv[1])
	for row in CsvTable.rows("res://data/encounters.csv"):
		if row.kind != "wild":
			continue
		var level := int(overrides.get(String(row.id), int(row.level)))
		var list: Array = _zones.get(String(row.id), [])
		list.append({"enemy_id": String(row.enemy_id), "weight": maxi(int(row.weight), 1), "level": level})
		_zones[String(row.id)] = list
	var path := String(_opts.get("route", "res://tools/fixtures/route_typical.json"))
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		printerr("cannot read the route ", path)
		quit(1)
		return
	_timeline = (parsed as Dictionary)["timeline"]
	_zone_area = (parsed as Dictionary)["zone_area"]
	for enemy in ENEMIES:
		_enemy_names[enemy] = Loc.text(_em.enemy_name_key(enemy))


# ---- the hero ----

func _new_hero() -> Dictionary:
	return {
		"points": 0, "likes": _g.const_int("START_LIKES"), "hp": _g.const_int("HP_BASE"), "bag": [] as Array[Dictionary],
		"gear": {}, "keys": {}, "boss": {}, "boss_rec": {}, "stuck": 0, "repeat": {}, "defeats": 0, "grind_defeats": 0, "lost_likes": 0, "gpu_short": 0, "gates_short": [],
		"fights": [], "snap": {}, "earned": 0, "volts_thrown": 0, "volts_bought": 0, "heals_used": 0, "rests": 0, "stolen": 0,
	}


func _rank(h: Dictionary) -> int:
	return _profile.rank_for(int(h.points))


func _gear_bonus(h: Dictionary) -> Dictionary:
	var bonus := {"hp": 0, "atk": 0, "def": 0}
	for slot in h.gear:
		var piece: Dictionary = h.gear[slot]
		var fx := _effects(String(_items[piece.item_id].effect))
		var mult: float = _g.const_float(POWER_KEYS[piece.grade])
		for stat in bonus:
			if fx.has(stat):
				bonus[stat] += roundi(_num(String(fx[stat])) * mult)
	return bonus


func _max_hp(h: Dictionary) -> int:
	return _g.const_int("HP_BASE") + _g.const_int("HP_PER_RANK") * _rank(h) + int(_gear_bonus(h).hp)


func _atk(h: Dictionary) -> int:
	return _g.const_int("ATK_BASE") + _g.const_int("ATK_PER_RANK") * _rank(h) + int(_gear_bonus(h).atk)


func _def(h: Dictionary) -> int:
	return _g.const_int("DEF_BASE") + floori(_rank(h) / _g.const_float("DEF_RANK_STEP")) + int(_gear_bonus(h).def)


func _effects(effect: String) -> Dictionary:
	var out := {}
	for token in effect.split(";", false):
		var parts := token.split(":", true, 1)
		out[parts[0]] = parts[1] if parts.size() > 1 else ""
	return out


func _num(value: String) -> float:
	return value.to_float() if value.is_valid_float() else _g.const_float(value)


func _gain_points(h: Dictionary, amount: int) -> void:
	var before := _rank(h)
	h.points += amount
	if _rank(h) > before:
		h.hp = _max_hp(h)  # a rank-up heals fully


func _gain_likes(h: Dictionary, amount: int) -> void:
	h.likes = maxi(int(h.likes) + amount, 0)
	if amount > 0:
		h.earned += amount


func _fair(item_id: String, grade := "") -> int:
	var g := grade if grade != "" else String(_items[item_id].award)
	var price_key: String = {"toppklass": "GRADE_PRICE_TOPPKLASS", "utmarkt": "GRADE_PRICE_UTMARKT", "bra_produkt": "GRADE_PRICE_BRA", "missar_malet": "GRADE_PRICE_MISSAR", "undvik": "GRADE_PRICE_UNDVIK"}[g]
	return roundi(float(_items[item_id].fair_value_likes) * _g.const_float(price_key))


func _add_item(h: Dictionary, item_id: String, grade: String, qty := 1) -> void:
	for stack: Dictionary in h.bag:
		if stack.item_id == item_id and stack.grade == grade and int(stack.qty) < _g.const_int("STACK_MAX"):
			stack["qty"] = int(stack.qty) + qty
			return
	if (h.bag as Array).size() < _g.const_int("INV_SLOTS"):
		(h.bag as Array).append({"item_id": item_id, "grade": grade, "qty": qty})


func _count(h: Dictionary, item_id: String) -> int:
	var n := 0
	for stack: Dictionary in h.bag:
		if stack.item_id == item_id:
			n += int(stack.qty)
	return n


func _take(h: Dictionary, item_id: String) -> void:
	for stack: Dictionary in h.bag:
		if stack.item_id == item_id and int(stack.qty) > 0:
			stack["qty"] = int(stack.qty) - 1
			break
	h.bag = (h.bag as Array).filter(func(s: Dictionary) -> bool: return int(s.qty) > 0)


# ---- the route ----

func _play_career() -> Dictionary:
	var h := _new_hero()
	_em.restore({"repeat": {}})
	for item: Dictionary in _timeline:
		if item.has("fights"):
			var zones: Array = (item.fights as Dictionary).keys()
			_shuffle(zones)
			for zone: String in zones:
				var expected := float(item.fights[zone]) * _enc_factor(h)
				var n := floori(expected) + (1 if _rng.randf() < expected - floorf(expected) else 0)
				for i in n:
					_fight(h, zone)
		else:
			_act(h, String(item.act), String(item.arg))
	h.snap["end"] = _snapshot(h)
	return h


## The fights the route model expects, with the Hedersmedlem perk (a rank of 4 or more rolls at x(1 - PERK_HEDERSMEDLEM_ENC_REDUCTION)): a zone step
## then takes (cooldown + 1/p') steps instead of (cooldown + 1/p) per fight, where p is the roll of a zone of scale 0.9 (the mean of the
## world's zones). The route model itself knows no rank, so this keeps the simulator's fight count honest for the late towns.
func _enc_factor(h: Dictionary) -> float:
	if _rank(h) < 4:
		return 1.0
	var p: float = _g.const_float("ENC_CHANCE_STEP") * 0.9
	var cd: float = _g.const_float("ENC_COOLDOWN_STEPS")
	return (cd + 1.0 / p) / (cd + 1.0 / (p * (1.0 - _g.const_float("PERK_HEDERSMEDLEM_ENC_REDUCTION"))))


## The order of the zones within one stretch of the walk is not fixed; Array.shuffle() would use the global dice and not --seed.
func _shuffle(list: Array) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var keep: Variant = list[i]
		list[i] = list[j]
		list[j] = keep


func _snapshot(h: Dictionary) -> Dictionary:
	return {"points": h.points, "likes": h.likes, "earned": h.earned, "rank": _rank(h), "max_hp": _max_hp(h), "atk": _atk(h), "def": _def(h), "hp": h.hp,
		"heals": _count(h, "con_kaffe") + _count(h, "con_pizza"), "gear": (h.gear as Dictionary).keys().size()}


func _act(h: Dictionary, kind: String, arg: String) -> void:
	match kind:
		"pickup":
			if String(_items[arg].type) == "consumable":
				_add_item(h, arg, String(_items[arg].award))
		"news":
			_news(h, arg)
		"help":
			_help(h, arg)
		"errand":
			_gain_likes(h, _g.const_int("ERRAND_NEWBIE_LIKES"))
			_gain_points(h, _g.const_int("ERRAND_NEWBIE_POINTS"))
		"fynd":
			var worth := roundi(_g.const_float("DAILY_LIKES_BASE") * (1.0 + _g.const_float("DAILY_RANK_BONUS") * _rank(h)))
			_gain_likes(h, worth)
			_gain_points(h, _g.const_int("DAILY_POINTS_BASE"))
		"enter_area":
			_rest_if_low(h)
			h.snap[arg] = _snapshot(h)
			if arg == "D" and _rank(h) < _g.const_int("GATE_RANK_STATIONARA"):
				(h.gates_short as Array).append("D")
			if arg == "K" and _rank(h) < _g.const_int("GATE_RANK_KYLNING"):
				(h.gates_short as Array).append("K")
		"shop":
			_shop(h)
			if arg == "overklockaren" and _policy == "volt":
				for i in _volts:
					if int(h.likes) >= _fair("con_voltpryl") + 10:
						_gain_likes(h, -_fair("con_voltpryl"))
						_add_item(h, "con_voltpryl", "bra_produkt")
						h.volts_bought += 1
		"gpu":
			var price := roundi(_fair("key_monsterkort") * GPU_PRICE_SHARE)
			if int(h.likes) < price:
				h.gpu_short += price - int(h.likes)  # the player grinds the rest elsewhere: the model books the shortfall and moves on
			_gain_likes(h, -price)
			h.keys["gpu"] = true
		"stage":
			_boss(h, arg)


func _news(h: Dictionary, board: String) -> void:
	var best := _best_tone(board)
	var tone := best if _skill == "perfect" else "saklig"
	var best_hit := tone == best
	var mult: float = _g.const_float("NEWS_MULT_%s_%s" % ["BEST" if best_hit else "OTHER", tone.to_upper()])
	if mult <= 0.0:
		_gain_likes(h, -_g.const_int("NEWS_FAIL_LIKES"))
		return
	_gain_likes(h, roundi(_g.const_float("NEWS_LIKES_BASE") * mult))
	_gain_points(h, roundi(_g.const_float("NEWS_POINTS_BASE") * mult))


func _help(h: Dictionary, thread: String) -> void:
	var row := _help_row(thread)
	var area := _help_area(thread)
	var mult: float = _g.const_float(_em.AREA_MULT_KEYS[area])
	var tones := ["saklig", "syrlig", "snall"]
	var order: Array = [String(row.correct_tone)] if _skill == "perfect" else tones
	var second := false
	for tone: String in order:
		if tone == String(row.correct_tone):
			var m: float = mult * (_g.const_float("HELP_SECOND_TRY_MULT") if second else 1.0) * (_g.const_float("HELP_TONE_MATCH_MULT") if tone == String(row.asker_tone) else 1.0)
			_gain_likes(h, floori(_g.const_float("HELP_LIKES_BASE") * m + 0.5 + 0.000001))
			_gain_points(h, floori(_g.const_float("HELP_POINTS_BASE") * m + 0.5 + 0.000001))
			if thread == "help_k2":
				_add_item(h, "con_voltpryl", "bra_produkt")  # the free sample
			return
		if second:
			return  # two wrong answers: the asker moves on
		second = true


var _board_rows: Dictionary = {}
var _help_rows: Dictionary = {}
var _help_areas: Dictionary = {}


func _best_tone(board: String) -> String:
	if _board_rows.is_empty():
		for row in CsvTable.rows("res://data/news.csv"):
			_board_rows[String(row.id)] = row
	return String(_board_rows[board].best_tone)


func _help_row(thread: String) -> Dictionary:
	if _help_rows.is_empty():
		for row in CsvTable.rows("res://data/help.csv"):
			_help_rows[String(row.id)] = row
		var room_area := {}
		for row in CsvTable.rows("res://data/rooms.csv"):
			room_area[String(row.id)] = String(row.area)
		for row in CsvTable.rows("res://data/objects.csv"):
			if row.kind == "help":
				_help_areas[String(row.id)] = room_area[String(row.room)]
	return _help_rows[thread]


func _help_area(thread: String) -> String:
	_help_row(thread)
	return String(_help_areas[thread])


## Boss `stage_id` the way the game plays it (docs/GDD-bosses.md section 2): the policy fights the battle with the hero as they stand, a
## defeat costs nothing (full HP, the items of the try back) and the player tries again until it falls, and a clear pays its tier's Likes
## and Points on the first clear. A player who has failed BOSS_TRIES_MAX times is stuck: the report counts it and the run goes on unpaid.
func _boss(h: Dictionary, stage_id: String) -> void:
	var n := int(stage_id.trim_prefix("B"))
	var plan := {"kind": "boss", "stage_id": stage_id}
	h.snap["B%d_in" % n] = _snapshot(h)
	var rec: Dictionary = {}
	var tries := 0
	var grinds := 0
	while tries < BOSS_TRIES_MAX:
		tries += 1
		rec = _play(h, BOSSES[n - 1], 1, plan)
		if rec.outcome == "clear":
			break
		if tries % BOSS_GRIND_AFTER == 0 and tries < BOSS_TRIES_MAX:
			for i in BOSS_GRIND_FIGHTS:
				_fight(h, BOSS_GRIND_ZONE[n - 1], true)
			grinds += BOSS_GRIND_FIGHTS
			_shop(h)  # and spends the Likes the trip brought on the gear it was short of
	var stuck: bool = rec.outcome != "clear"
	if stuck:
		h.stuck += 1
	else:
		_gain_likes(h, int(rec.rewards.likes))
		_gain_points(h, int(rec.rewards.points))
	rec["tries"] = tries
	rec["grinds"] = grinds
	rec["stuck"] = stuck
	rec["rank_in"] = int(h.snap["B%d_in" % n].rank)
	rec["points_in"] = int(h.snap["B%d_in" % n].points)
	h.boss[n] = true
	(h.boss_rec as Dictionary)[n] = rec
	h.snap["B%d" % n] = _snapshot(h)
	if _opts.has("gifts"):
		_take_gifts(h, n)


## --gifts: a gift takes the place of the piece in its slot (the quests give gear and nothing else), and `pay` is what the Doom quest, its
## Doom page and the Moderator's first escape pay, the Doom quest's item lying past boss 2.
func _take_gifts(h: Dictionary, boss: int) -> void:
	var wanted := String(_opts.get("gifts", "")).split(",", false)
	var all := wanted.has("all")
	for slot: String in GIFTS:
		var gift: Array = GIFTS[slot]
		if boss == int(gift[1]) and (all or wanted.has(slot)):
			var item_id: String = gift[0]
			h.gear[slot] = {"item_id": item_id, "grade": String(_items[item_id].award)}
	if boss == 2 and (all or wanted.has("pay")):
		_gain_likes(h, _g.const_int("ERRAND_DOOM_LIKES") + _g.const_int("MD_CLEAR_LIKES"))
		_gain_points(h, _g.const_int("ERRAND_DOOM_POINTS") + _g.const_int("MD_CLEAR_POINTS") + _g.const_int("MOD_ESCAPE_POINTS"))


func _rest_if_low(h: Dictionary) -> void:
	if float(h.hp) < _fight_policy.REST_UNDER * float(_max_hp(h)):
		h.hp = _max_hp(h)
		h.rests += 1


## Gear first, in the player's order, when the Likes are there; the Toppklass GPU's price is kept back once boss 1 is down.
func _shop(h: Dictionary) -> void:
	for slot: String in _buy:
		if h.gear.has(slot):
			continue
		var item_id: String = SHOP[slot]
		var price := _fair(item_id) + (_fair(CABLE_WITH[slot]) if CABLE_WITH.has(slot) and not h.keys.has("cable") else 0)
		var reserve := roundi(_fair("key_monsterkort") * GPU_PRICE_SHARE) if (h.boss.has(1) and not h.keys.has("gpu")) else 0
		if int(h.likes) >= price + reserve and (slot != "cooler" or h.boss.has(1)):  # Eljätten's cooler is a stop on the way back from the first boss
			_gain_likes(h, -price)
			h.gear[slot] = {"item_id": item_id, "grade": String(_items[item_id].award)}
			if CABLE_WITH.has(slot):
				h.keys["cable"] = true


## A heal item on the overworld when HP is low.
func _eat(h: Dictionary) -> void:
	var guard := 0
	while float(h.hp) <= _fight_policy.EAT_UNDER * float(_max_hp(h)) and guard < 3:
		guard += 1
		var missing := _max_hp(h) - int(h.hp)
		var pick := ""
		if _count(h, "con_pizza") > 0 and missing >= roundi(_g.const_float("HEAL_BIG")):
			pick = "con_pizza"
		elif _count(h, "con_kaffe") > 0:
			pick = "con_kaffe"
		elif _count(h, "con_pizza") > 0:
			pick = "con_pizza"
		if pick == "":
			return
		_take(h, pick)
		h.hp = mini(int(h.hp) + roundi(_g.const_float("HEAL_BIG" if pick == "con_pizza" else "HEAL_SMALL")), _max_hp(h))
		h.heals_used += 1


# ---- a fight ----

func _pick_row(zone: String) -> Dictionary:
	var rows: Array = _zones[zone]
	var total := 0
	for row: Dictionary in rows:
		total += row.weight
	var roll := _rng.randi_range(1, total)
	for row: Dictionary in rows:
		roll -= row.weight
		if roll <= 0:
			return row
	return rows.back()


func _fight(h: Dictionary, zone: String, grind := false) -> void:
	var area: String = _zone_area[zone]
	var row := _pick_row(zone)
	var key := "%s:%s" % [area, row.enemy_id]
	_em.restore({"repeat": h.repeat})
	var plan := {"kind": "wild", "enemy_id": row.enemy_id, "area": area, "level": row.level}
	var rec := _play(h, row.enemy_id, int(row.level), plan)
	var rewards: Dictionary = rec.rewards
	if rec.outcome == "win":
		h.repeat[key] = int(h.repeat.get(key, 0)) + 1
	_gain_likes(h, int(rewards.likes))
	if int(rewards.points) > 0:
		_gain_points(h, int(rewards.points))
	if rec.outcome == "lose":
		h.grind_defeats += 1 if grind else 0
		h.defeats += 0 if grind else 1
		h.lost_likes += 0 if grind else -int(rewards.likes)
		h.hp = _max_hp(h)
	if not grind:
		rec["zone"] = zone
		rec["area"] = area
		rec["rank"] = _rank(h)
		(h.fights as Array).append(rec)
	_eat(h)


## One fight of the hero's against `enemy_id` at `level`, with the policy. Updates the hero's HP and bag; returns the record.
func _play(h: Dictionary, enemy_id: String, level: int, plan: Dictionary) -> Dictionary:
	var flags := {}  # the bosses down, which also teach the Specials (data/specials.csv)
	for n: int in h.boss:
		flags["boss_%d" % n] = true
	var ctx := {
		"hp": h.hp, "max_hp": _max_hp(h), "atk": _atk(h), "def": _def(h), "likes": h.likes, "rank": _rank(h), "enemy_id": enemy_id, "level": level,
		"inventory": (h.bag as Array).duplicate(true), "flags": flags, "repeat_mult": _em.repeat_mult(plan),
		"equipment": {"chip": (h.gear.chip.item_id if h.gear.has("chip") else "")} if h.gear.has("chip") else {},
	}
	var boss: bool = plan.get("kind") == "boss"
	if boss:
		ctx["kind"] = "boss"
		ctx["stage_id"] = plan.stage_id
	var r: Object = _rules_script.new()
	r.setup(ctx)
	r.rng.seed = _rng.randi()
	r._flavor.seed = r.rng.seed + 1  # the Skalpbotten's pick of what to take
	var start_hp: int = r.hp
	var spent := 0
	while r.outcome == "" and spent < 60:
		r.begin_round()
		var pick := _choose(r)
		r.play_round(pick[0], pick[1])
		spent += 1
	var result: Dictionary = r.result()
	var rewards: Dictionary = _em.rewards_for(plan, ctx, result)
	h.hp = int(result.hp)
	if not (boss and result.outcome == "fail"):  # a lost boss try gives the items back
		h.bag = (r.inventory as Array).filter(func(s: Dictionary) -> bool: return int(s.qty) > 0)
	if result.outcome == "win" and not (result.items_gained as Array).is_empty():
		var got: Dictionary = result.items_gained[0]
		_add_item(h, String(got.item_id), String(got.grade))
	var used_volt := 0
	for lost: Dictionary in result.items_lost:
		if lost.item_id == "con_voltpryl":
			used_volt += int(lost.qty)
	h.volts_thrown += used_volt
	if result.outcome == "timeout" and r.escaped:
		h.stolen += 1
	return {
		"enemy": enemy_id, "level": level, "outcome": String(result.outcome) if not r.escaped else "escaped", "tier": String(result.tier), "rounds": int(result.rounds),
		"start": start_hp, "end": int(result.hp), "max": r.max_hp, "rewards": rewards, "volt": used_volt,
	}


## The policy: [action, item position]. See the header and tools/fight_policy.gd.
func _choose(r: Object) -> Array:
	return _fight_policy.pick(r, _policy)


# ---- reports: the career ----

func _career_report(runs: int) -> void:
	var careers: Array[Dictionary] = []
	for i in runs:
		careers.append(_play_career())
	print("# Career: %d runs, policy %s, skill %s" % [runs, _policy, _skill])
	print("")
	print(_settings_line())
	print("")
	_table_fights(careers)
	_table_bosses(careers)
	_table_entry(careers)
	_table_totals(careers)


func _settings_line() -> String:
	var parts: Array[String] = []
	for key in ["set", "psu", "lvl", "buy", "volts", "route", "gifts"]:
		if _opts.has(key):
			parts.append("%s=%s" % [key, _opts[key]])
	return "Overrides: " + (", ".join(parts) if not parts.is_empty() else "none (the files as they stand)")


func _table_fights(careers: Array[Dictionary]) -> void:
	print("## Wild fights by area and zone")
	print("")
	print("| Zone | Area | Fights per run | Won | Lost | Escaped / timeout | HP lost per fight | Toppklass of wins | Mean rounds |")
	print("|---|---|---|---|---|---|---|---|---|")
	var by_zone: Dictionary = {}
	var order: Array[String] = []
	for c in careers:
		for f: Dictionary in c.fights:
			if not by_zone.has(f.zone):
				by_zone[f.zone] = []
				order.append(f.zone)
			(by_zone[f.zone] as Array).append(f)
	order.sort_custom(func(a: String, b: String) -> bool: return AREAS.find(_zone_area[a]) < AREAS.find(_zone_area[b]) or (_zone_area[a] == _zone_area[b] and a < b))
	var all: Array = []
	for zone in order:
		var line := _fight_line(by_zone[zone], careers.size())
		print("| %s | %s | %s |" % [zone, _zone_area[zone], line])
		all.append_array(by_zone[zone])
	print("| **all** | | %s |" % _fight_line(all, careers.size()))
	print("")
	print("By area (the rewards' area multiplier is the room's area; the map is Startsidan):")
	print("")
	print("| Area | Fights per run | Won | Lost | Escaped / timeout | HP lost per fight | Toppklass of wins | Mean rounds |")
	print("|---|---|---|---|---|---|---|---|")
	for area in AREAS:
		var rows: Array = []
		for c in careers:
			for f: Dictionary in c.fights:
				if f.area == area:
					rows.append(f)
		if not rows.is_empty():
			print("| %s | %s |" % [AREA_NAMES[area], _fight_line(rows, careers.size())])
	print("")


func _fight_line(fights: Array, careers: int) -> String:
	var won := 0
	var lost := 0
	var other := 0
	var top := 0
	var rounds := 0
	var lost_hp := 0.0
	for f: Dictionary in fights:
		match f.outcome:
			"win":
				won += 1
				rounds += int(f.rounds)
				if f.tier == "toppklass":
					top += 1
			"lose":
				lost += 1
			_:
				other += 1
		lost_hp += float(int(f.start) - int(f.end)) / float(f.max) if f.outcome != "lose" else float(f.start) / float(f.max)
	var n := float(fights.size())
	return "%.2f | %.1f%% | %.1f%% | %.1f%% | %.0f%% | %.0f%% | %.1f" % [n / careers, 100.0 * won / n, 100.0 * lost / n, 100.0 * other / n, 100.0 * lost_hp / n, 100.0 * top / maxf(won, 1), float(rounds) / maxf(won, 1)]


func _table_bosses(careers: Array[Dictionary]) -> void:
	print("## The four boss battles (the policy fights; a defeat is a free retry)")
	print("")
	print("| Boss | Rank at the door | At the rank it was tuned for | Points at the door | Tries | Cleared first try | Grind fights | Stuck | Toppklass / Utmärkt / Bra / Missar | HP left | Rounds | Likes | Points |")
	print("|---|---|---|---|---|---|---|---|---|---|---|---|---|")
	for n in range(1, 5):
		var recs: Array = []
		for c in careers:
			if (c.boss_rec as Dictionary).has(n):
				recs.append(c.boss_rec[n])
		if recs.is_empty():
			continue
		var tries := 0.0
		var first := 0
		var stuck := 0
		var grinds := 0.0
		var design := 0
		var rank_in := 0.0
		var points_in := 0.0
		var tiers := {"toppklass": 0, "utmarkt": 0, "bra": 0, "missar": 0}
		var hp_left := 0.0
		var rounds := 0.0
		var likes := 0.0
		var points := 0.0
		var cleared := 0
		for rec: Dictionary in recs:
			tries += float(rec.tries)
			grinds += float(rec.grinds)
			first += 1 if int(rec.tries) == 1 else 0
			stuck += 1 if bool(rec.stuck) else 0
			design += 1 if int(rec.rank_in) >= BOSS_DESIGN_RANK[n - 1] else 0
			rank_in += float(rec.rank_in)
			points_in += float(rec.points_in)
			if not bool(rec.stuck):
				cleared += 1
				tiers[rec.tier] = int(tiers[rec.tier]) + 1
				hp_left += float(int(rec.end)) / float(rec.max)
				rounds += float(rec.rounds)
				likes += float(rec.rewards.likes)
				points += float(rec.rewards.points)
		var k := float(maxi(cleared, 1))
		var m := float(recs.size())
		print("| %s | %.1f | %.0f%% | %.0f | %.2f | %.0f%% | %.1f | %.1f%% | %.0f / %.0f / %.0f / %.0f%% | %.0f%% | %.1f | %.0f | %.0f |" % [BOSS_NAMES[n - 1], rank_in / m, 100.0 * design / m, points_in / m, tries / m, 100.0 * first / m, grinds / m, 100.0 * stuck / m, 100.0 * tiers.toppklass / k, 100.0 * tiers.utmarkt / k, 100.0 * tiers.bra / k, 100.0 * tiers.missar / k, 100.0 * hp_left / k, rounds / k, likes / k, points / k])
	print("")
	var split_rows: Array[String] = []
	for n in range(1, 5):
		var stuck_snaps: Array = []
		var clear_snaps: Array = []
		for c in careers:
			if (c.boss_rec as Dictionary).has(n):
				(stuck_snaps if bool(c.boss_rec[n].stuck) else clear_snaps).append(c.snap["B%d_in" % n])
		if stuck_snaps.is_empty() or clear_snaps.is_empty():
			continue
		for pair: Array in [["stuck", stuck_snaps], ["cleared", clear_snaps]]:
			var snaps: Array = pair[1]
			split_rows.append("| %s | %s | %d | %s | %s | %s | %s | %s | %s |" % [BOSS_NAMES[n - 1], pair[0], snaps.size(), _mean(snaps, "points", 0), _mean(snaps, "max_hp", 1), _mean(snaps, "atk", 1), _mean(snaps, "def", 1), _mean(snaps, "heals", 1), _mean(snaps, "gear", 1)])
	if not split_rows.is_empty():
		print("Who gets stuck (the hero at the door, means):")
		print("")
		print("| Boss | | Careers | Points | Max HP | ATK | DEF | Heals in bag | Gear pieces |")
		print("|---|---|---|---|---|---|---|---|---|")
		for row in split_rows:
			print(row)
		print("")
	print("The rank each boss was tuned for (`docs/GDD-bosses.md`): Veteran, Entusiast, Hedersmedlem, Legend. Rounds, HP left and the pay are of the clearing try. After %d lost tries in a row the player fights %d wild fights in the boss's thread before the next try (Grind fights, a mean over all careers); stuck is %d tries without a clear." % [BOSS_GRIND_AFTER, BOSS_GRIND_FIGHTS, BOSS_TRIES_MAX])
	print("")


func _table_entry(careers: Array[Dictionary]) -> void:
	print("## The hero at each area's door (mean, with the 10th and 90th percentile of Points and Likes)")
	print("")
	print("| At | Points | Likes | Rank | Max HP | ATK | DEF | Heals in bag | Gear pieces |")
	print("|---|---|---|---|---|---|---|---|---|")
	for key in ["M", "F", "D", "B1_in", "B1", "G", "B2_in", "B2", "K", "B3_in", "B3", "O", "B4_in", "B4", "end"]:
		var snaps: Array = []
		for c in careers:
			if (c.snap as Dictionary).has(key):
				snaps.append(c.snap[key])
		if snaps.is_empty():
			continue
		var label: String = {"M": "Marknad", "F": "Fyndtrådar", "D": "Stationära datorer", "G": "Grafikkort", "K": "Kylning och överklockning", "O": "Övriga ämnen", "end": "Slutet (efter B4)"}.get(key, ("Före " + key.trim_suffix("_in")) if key.ends_with("_in") else "Efter " + key)
		print("| %s | %s | %s | %s | %s | %s | %s | %s | %s |" % [label, _spread(snaps, "points"), _spread(snaps, "likes"), _mean(snaps, "rank", 1), _mean(snaps, "max_hp", 0), _mean(snaps, "atk", 1), _mean(snaps, "def", 1), _mean(snaps, "heals", 1), _mean(snaps, "gear", 1)])
	print("")


func _table_totals(careers: Array[Dictionary]) -> void:
	var defeats := 0
	var grind_defeats := 0
	var lost_likes := 0
	var gpu_short := 0
	var gpu_short_n := 0
	var gates := {"D": 0, "K": 0}
	var stolen := 0
	var volts := 0
	var rests := 0
	var heals := 0
	var fights := 0
	var earned := 0
	for c in careers:
		defeats += int(c.defeats)
		grind_defeats += int(c.grind_defeats)
		lost_likes += int(c.lost_likes)
		gpu_short += int(c.gpu_short)
		gpu_short_n += 1 if int(c.gpu_short) > 0 else 0
		for g: String in c.gates_short:
			gates[g] += 1
		stolen += int(c.stolen)
		volts += int(c.volts_thrown)
		rests += int(c.rests)
		heals += int(c.heals_used)
		fights += (c.fights as Array).size()
		earned += int(c.snap.end.earned)
	var n := float(careers.size())
	print("## Per run")
	print("")
	print("| Wild fights | Likes earned | Defeats | Defeats while stuck at a boss | Likes lost to defeats | Skalpbotten got away | Heal items eaten | Kaffemaskin stops | Voltpryl thrown | Runs short of Likes for the GPU | Mean shortfall then | Runs below the Medlem gate at D | Runs below the Entusiast gate at K |")
	print("|---|---|---|---|---|---|---|---|---|---|---|---|---|")
	print("| %.2f | %.0f | %.2f | %.2f | %.1f | %.2f | %.2f | %.2f | %.2f | %.1f%% | %.0f | %.1f%% | %.1f%% |" % [fights / n, earned / n, defeats / n, grind_defeats / n, lost_likes / n, stolen / n, heals / n, rests / n, volts / n, 100.0 * gpu_short_n / n, float(gpu_short) / maxf(gpu_short_n, 1), 100.0 * gates.D / n, 100.0 * gates.K / n])
	print("")


func _mean(snaps: Array, key: String, digits: int) -> String:
	var total := 0.0
	for s: Dictionary in snaps:
		total += float(s[key])
	return str(snappedf(total / snaps.size(), pow(10.0, -digits)))


func _spread(snaps: Array, key: String) -> String:
	var values: Array = []
	for s: Dictionary in snaps:
		values.append(float(s[key]))
	values.sort()
	var total := 0.0
	for v: float in values:
		total += v
	return "%.0f (%.0f to %.0f)" % [total / values.size(), values[int(values.size() * 0.1)], values[mini(int(values.size() * 0.9), values.size() - 1)]]


# ---- reports: compact ----

## The two ends of the player base on one table: the competent player (careful fights, best tones, no-hit stages) and the
## button masher (Attack only, Saklig and the first answer, 2 to 5 hits a stage). For comparing a setting with the files.
func _compact_report(runs: int) -> void:
	var kinds: Array = [["competent", "careful", "perfect"], ["masher", "attack", "casual"]]
	var all: Dictionary = {}
	var keep_policy := _policy
	var keep_skill := _skill
	for kind: Array in kinds:
		_policy = kind[1]
		_skill = kind[2]
		var careers: Array[Dictionary] = []
		for i in runs:
			careers.append(_play_career())
		all[kind[0]] = careers
	_policy = keep_policy
	_skill = keep_skill
	print("# Compact: %d runs each" % runs)
	print("")
	print(_settings_line())
	print("")
	print("| Area | Fights | Competent: win / lost / away | HP lost | Rounds | Toppklass | Masher: win / lost / away | HP lost | Rounds |")
	print("|---|---|---|---|---|---|---|---|---|")
	for area in AREAS + ["all"]:
		var a := _area_stats(all["competent"], area)
		var b := _area_stats(all["masher"], area)
		print("| %s | %.2f | %.0f%% / %.1f%% / %.1f%% | %.0f%% | %.1f | %.0f%% | %.0f%% / %.1f%% / %.1f%% | %.0f%% | %.1f |" % [
			AREA_NAMES.get(area, "alla"), a.fights, a.win * 100, a.lose * 100, a.other * 100, a.lost * 100, a.rounds, a.top * 100,
			b.win * 100, b.lose * 100, b.other * 100, b.lost * 100, b.rounds])
	print("")
	print("| Player | Defeats per run | Likes lost | Skalpbotten away | Rank at the end | Points at the end | Below the Entusiast gate at K | Short of Likes for the GPU |")
	print("|---|---|---|---|---|---|---|---|")
	for kind: Array in kinds:
		var careers: Array = all[kind[0]]
		var n := float(careers.size())
		var defeats := 0.0
		var lost := 0.0
		var away := 0.0
		var gate := 0.0
		var short := 0.0
		var rank_end := 0.0
		var points_end := 0.0
		for c: Dictionary in careers:
			defeats += c.defeats
			lost += c.lost_likes
			away += c.stolen
			gate += 1.0 if (c.gates_short as Array).has("K") else 0.0
			short += 1.0 if int(c.gpu_short) > 0 else 0.0
			rank_end += float(c.snap.end.rank)
			points_end += float(c.snap.end.points)
		print("| %s | %.2f | %.1f | %.2f | %.1f | %.0f | %.1f%% | %.1f%% |" % [kind[0], defeats / n, lost / n, away / n, rank_end / n, points_end / n, 100.0 * gate / n, 100.0 * short / n])
	print("")


## Fights of one area (or "all") over the careers: per fight shares, per run counts.
func _area_stats(careers: Array, area: String) -> Dictionary:
	var fights := 0
	var won := 0
	var lost := 0
	var other := 0
	var top := 0
	var rounds := 0
	var hp := 0.0
	for c: Dictionary in careers:
		for f: Dictionary in c.fights:
			if area != "all" and f.area != area:
				continue
			fights += 1
			match f.outcome:
				"win":
					won += 1
					rounds += int(f.rounds)
					if f.tier == "toppklass":
						top += 1
				"lose":
					lost += 1
				_:
					other += 1
			hp += float(f.start) / float(f.max) if f.outcome == "lose" else float(int(f.start) - int(f.end)) / float(f.max)
	var n := maxf(fights, 1)
	return {"fights": float(fights) / careers.size(), "win": won / n, "lose": lost / n, "other": other / n, "lost": hp / n, "rounds": float(rounds) / maxf(won, 1), "top": float(top) / maxf(won, 1)}


# ---- reports: the economy ----

## Likes earned and Points at the end of each stage, the table of docs/GDD-systems.md section 1, for the two player types.
func _economy_report(runs: int) -> void:
	print("# Economy: %d runs each" % runs)
	print("")
	print(_settings_line())
	print("")
	print("Likes earned are the gross gains (battles, comments, help, Gillas, stages); what was spent on gear and the GPU is not taken off. The rank is the mean rank index (0 Nybörjare, 1 Medlem, 2 Veteran, 3 Entusiast, 4 Hedersmedlem, 5 Legend).")
	print("")
	print("| After | Competent: Likes earned | Points (10th to 90th) | Rank | Masher: Likes earned | Points (10th to 90th) | Rank |")
	print("|---|---|---|---|---|---|---|")
	var kinds: Array = [["careful", "perfect"], ["attack", "casual"]]
	var all: Array = []
	var keep_policy := _policy
	var keep_skill := _skill
	for kind: Array in kinds:
		_policy = kind[0]
		_skill = kind[1]
		var careers: Array = []
		for i in runs:
			careers.append(_play_career())
		all.append(careers)
	_policy = keep_policy
	_skill = keep_skill
	for key in ["B1", "B2", "B3", "B4"]:
		var cells: Array[String] = []
		for careers: Array in all:
			var snaps: Array = []
			for c: Dictionary in careers:
				snaps.append(c.snap[key])
			cells.append("%s | %s | %s" % [_mean(snaps, "earned", 0), _spread(snaps, "points"), _mean(snaps, "rank", 1)])
		print("| %s | %s | %s |" % [{"B1": "Stationära datorer (B1)", "B2": "Grafikkort (B2)", "B3": "Kylning och överklockning (B3)", "B4": "Övriga ämnen (B4)"}[key], cells[0], cells[1]])
	print("")


# ---- reports: the matrix, one enemy at a time ----

## Every enemy at every level its zones use, for a player of the stats the career gives at that level's area (the mean of the
## career snapshots), `runs` fights per cell.
func _matrix_report(runs: int) -> void:
	var careers: Array[Dictionary] = []
	for i in 200:
		careers.append(_play_career())
	var stats := _stat_profiles(careers)
	print("# Matrix: %d fights per cell, policy %s" % [runs, _policy])
	print("")
	print(_settings_line())
	print("")
	print("Player stats are the career means at the door of each area (`_stat_profiles`); levels are the ones the zones use. HP lost is the share of max HP; `win` counts wins only (a Skalpbotten that gets away is not a win).")
	print("")
	var levels_by_area: Dictionary = {}
	for zone in _zones:
		var area: String = _zone_area.get(zone, _area_of_zone(zone))
		for row: Dictionary in _zones[zone]:
			var key: Array = levels_by_area.get(area, [])
			if not key.has([row.enemy_id, row.level]):
				key.append([row.enemy_id, row.level])
			levels_by_area[area] = key
	for area in AREAS:
		if not levels_by_area.has(area):
			continue
		var p: Dictionary = stats[area]
		print("## %s: HP %d, ATK %d, DEF %d, rank %d" % [AREA_NAMES[area], p.max_hp, p.atk, p.def, p.rank])
		print("")
		print("| Enemy | Level | Win | Defeat | Away/timeout | HP lost per fight | Toppklass of wins | Rounds | Policy attack-only: win | attack-only HP lost |")
		print("|---|---|---|---|---|---|---|---|---|---|")
		var cells: Array = levels_by_area[area]
		cells.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1] or (a[1] == b[1] and a[0] < b[0]))
		for cell: Array in cells:
			var a := _cell(String(cell[0]), int(cell[1]), p, runs, _policy)
			var b := _cell(String(cell[0]), int(cell[1]), p, runs, "attack")
			print("| %s | %d | %.0f%% | %.1f%% | %.1f%% | %.0f%% | %.0f%% | %.1f | %.0f%% | %.0f%% |" % [_enemy_names[cell[0]], cell[1], a.win * 100, a.lose * 100, a.other * 100, a.lost * 100, a.top * 100, a.rounds, b.win * 100, b.lost * 100])
		print("")


func _area_of_zone(zone: String) -> String:
	for row in CsvTable.rows("res://data/rooms.csv"):
		if zone.begins_with(String(row.id)):
			return String(row.area)
	return "S"


## The mean stats at the door of each area over the careers (the map and Marknad share the first door).
func _stat_profiles(careers: Array[Dictionary]) -> Dictionary:
	var out: Dictionary = {}
	var door := {"S": "M", "M": "M", "D": "D", "G": "G", "K": "K", "O": "O"}
	for area in AREAS:
		var snaps: Array = []
		for c in careers:
			if (c.snap as Dictionary).has(door[area]):
				snaps.append(c.snap[door[area]])
		out[area] = {"max_hp": roundi(float(_mean(snaps, "max_hp", 1))), "atk": roundi(float(_mean(snaps, "atk", 1))), "def": roundi(float(_mean(snaps, "def", 1))), "rank": roundi(float(_mean(snaps, "rank", 1)))}
	return out


## `runs` fights of `enemy` at `level` for a player with the given stats and full HP, one policy.
func _cell(enemy: String, level: int, p: Dictionary, runs: int, policy: String) -> Dictionary:
	var keep := _policy
	_policy = policy
	var win := 0
	var lose := 0
	var other := 0
	var top := 0
	var rounds := 0
	var lost := 0.0
	for i in runs:
		var h := _new_hero()
		h.hp = int(p.max_hp)
		h["fixed"] = p
		var r: Object = _rules_script.new()
		r.setup({"hp": p.max_hp, "max_hp": p.max_hp, "atk": p.atk, "def": p.def, "likes": 60, "rank": p.rank, "enemy_id": enemy, "level": level, "inventory": [], "equipment": {}, "flags": {}, "repeat_mult": 1.0})
		r.rng.seed = _rng.randi()
		r._flavor.seed = r.rng.seed + 1  # the Skalpbotten's pick of what to take
		var spent := 0
		while r.outcome == "" and spent < 60:
			r.begin_round()
			var pick := _choose(r)
			r.play_round(pick[0], pick[1])
			spent += 1
		match r.outcome:
			"win":
				win += 1
				rounds += r.round_no
				if r.tier == "toppklass":
					top += 1
			"lose":
				lose += 1
			_:
				other += 1
		lost += float(p.max_hp - r.hp) / float(p.max_hp)
	_policy = keep
	return {"win": float(win) / runs, "lose": float(lose) / runs, "other": float(other) / runs, "top": float(top) / maxf(win, 1), "rounds": float(rounds) / maxf(win, 1), "lost": lost / runs}


# ---- reports: Skalpbotten ----

## The Skalpbotten at every level a zone uses, for the knob TRICK_SCALPER_STEAL_ROUND at 2 (as shipped) and 3, by what the player does.
func _scalper_report(runs: int) -> void:
	var careers: Array[Dictionary] = []
	for i in 200:
		careers.append(_play_career())
	var stats := _stat_profiles(careers)
	print("# Skalpbotten: %d fights per cell" % runs)
	print("")
	print(_settings_line())
	print("")
	print("The player of each area's door (career means). `Attack only` never uses the Special, `Special first` opens with it when there is FOCUS (the careful policy does this), `Volt` throws a Voltpryl first. Chance to beat it before it leaves.")
	print("")
	print("| Area | Level | Its HP | Steal round | Attack only | Special first | Volt first | A win keeps the item |")
	print("|---|---|---|---|---|---|---|---|")
	var seen: Array = []
	for zone in _zones:
		for row: Dictionary in _zones[zone]:
			if row.enemy_id == "bot_scalper":
				var area: String = _zone_area.get(zone, _area_of_zone(zone))
				if not seen.has([area, row.level]):
					seen.append([area, row.level])
	seen.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
	var keep := String(_g.constants["TRICK_SCALPER_STEAL_ROUND"])
	for pair: Array in seen:
		var p: Dictionary = stats[pair[0]]
		for steal in [2, 3]:
			_g.constants["TRICK_SCALPER_STEAL_ROUND"] = str(steal)
			var odds: Array[float] = []
			for mode in ["attack", "special", "volt"]:
				var wins := 0
				for i in runs:
					var r: Object = _rules_script.new()
					var bag: Array = [{"item_id": "con_voltpryl", "grade": "bra_produkt", "qty": 1}] if mode == "volt" else []
					r.setup({"hp": p.max_hp, "max_hp": p.max_hp, "atk": p.atk, "def": p.def, "likes": 60, "rank": p.rank, "enemy_id": "bot_scalper", "level": pair[1], "inventory": bag, "equipment": {}, "flags": {}})
					r.rng.seed = _rng.randi()
					r._flavor.seed = r.rng.seed + 1  # the Skalpbotten's pick of what to take
					var spent := 0
					while r.outcome == "" and spent < 20:
						r.begin_round()
						var action := ["attack", -1]
						if mode == "special" and r.check("special") == "":
							action = ["special", -1]
						elif mode == "volt" and not r.usable_items().is_empty():
							action = ["item", 0]
						r.play_round(action[0], action[1])
						spent += 1
					wins += 1 if r.outcome == "win" else 0
				odds.append(float(wins) / runs)
			var hp := roundi(_g.const_float("E_BOT_SCALPER_HP") * (1.0 + _g.const_float("LVL_HP_STEP") * (int(pair[1]) - 1)))
			print("| %s | %d | %d | %d | %.0f%% | %.0f%% | %.0f%% | %s |" % [AREA_NAMES[pair[0]], pair[1], hp, steal, odds[0] * 100, odds[1] * 100, odds[2] * 100, "yes" if odds[1] > 0.5 else "no"])
	_g.constants["TRICK_SCALPER_STEAL_ROUND"] = keep
	print("")


# ---- reports: the Voltpryl ----

## What a Voltpryl is worth in a fight: the same fight with and without throwing one first, per enemy, for the K and O doors.
func _volt_report(runs: int) -> void:
	var careers: Array[Dictionary] = []
	for i in 200:
		careers.append(_play_career())
	var stats := _stat_profiles(careers)
	print("# Voltpryl: %d fights per cell" % runs)
	print("")
	print(_settings_line())
	print("VOLT_POWER %s, VOLT_BACKFIRE_CHANCE %s, VOLT_BACKFIRE_PCT %s, price %d Likes (sells back at %d)." % [_g.constants["VOLT_POWER"], _g.constants["VOLT_BACKFIRE_CHANCE"], _g.constants["VOLT_BACKFIRE_PCT"], _fair("con_voltpryl"), roundi(_fair("con_voltpryl") * _g.const_float("SELL_RATE"))])
	print("")
	print("| Area | Enemy | Level | Without: win / HP lost / Toppklass / Likes per fight | With one thrown first: win / HP lost / Toppklass / Likes per fight | Net Likes of throwing one (after its price) | Net Points |")
	print("|---|---|---|---|---|---|---|")
	for area in ["D", "G", "K", "O"]:
		var p: Dictionary = stats[area]
		var cells: Array = []
		for zone in _zones:
			if _zone_area.get(zone, _area_of_zone(zone)) == area:
				for row: Dictionary in _zones[zone]:
					if row.enemy_id != "bot_scalper" and not cells.has([row.enemy_id, row.level]):
						cells.append([row.enemy_id, row.level])
		cells.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1] or (a[1] == b[1] and a[0] < b[0]))
		for cell: Array in cells:
			var plain := _volt_cell(String(cell[0]), int(cell[1]), p, runs, area, false)
			var volt := _volt_cell(String(cell[0]), int(cell[1]), p, runs, area, true)
			print("| %s | %s | %d | %.0f%% / %.0f%% / %.0f%% / %.1f | %.0f%% / %.0f%% / %.0f%% / %.1f | %+.1f | %+.1f |" % [
				AREA_NAMES[area], _enemy_names[cell[0]], cell[1], plain.win * 100, plain.lost * 100, plain.top * 100, plain.likes,
				volt.win * 100, volt.lost * 100, volt.top * 100, volt.likes, volt.likes - plain.likes - _fair("con_voltpryl"), volt.points - plain.points])
	print("")


## Voltpryl settings side by side: for the fights of the K and O zones, weighted by how often the route meets them, one Voltpryl thrown
## first against none. Each row is a setting of VOLT_POWER / VOLT_BACKFIRE_CHANCE / VOLT_BACKFIRE_PCT and the price.
func _volt_grid(runs: int) -> void:
	var careers: Array[Dictionary] = []
	for i in 200:
		careers.append(_play_career())
	var stats := _stat_profiles(careers)
	var per_run: Dictionary = {}
	for item: Dictionary in _timeline:
		if item.has("fights"):
			for zone: String in item.fights:
				per_run[zone] = float(per_run.get(zone, 0.0)) + float(item.fights[zone])
	var settings: Array = [[3.0, 0.3, 0.2, 20], [4.0, 0.3, 0.2, 20], [4.0, 0.25, 0.15, 20], [4.0, 0.2, 0.15, 20], [5.0, 0.3, 0.2, 20], [3.0, 0.2, 0.15, 20], [3.0, 0.3, 0.2, 12], [4.0, 0.25, 0.15, 14]]
	if _opts.has("grid"):
		settings = []
		for chunk in String(_opts["grid"]).split(";", false):
			var f := chunk.split(",", false)
			settings.append([float(f[0]), float(f[1]), float(f[2]), int(f[3])])
	print("# Voltpryl settings: %d fights per cell" % runs)
	print("")
	print(_settings_line())
	print("")
	print("Fights of Kylning och överklockning and Övriga ämnen (the Skalpbotten left out, it is not fought with an item), weighted by the route. Win, HP lost and Toppklass are the share of those fights; Rounds are the mean of the wins; Likes and Points are the reward per fight; Net is what one Voltpryl earns beyond its price.")
	print("")
	print("| POWER | Backfire chance | Backfire HP | Price | Win without / with | HP lost without / with | Toppklass without / with | Rounds without / with | Net Likes | Net Points | Backfires in a thrown Voltpryl |")
	print("|---|---|---|---|---|---|---|---|---|---|---|")
	var keep_power: String = _g.constants["VOLT_POWER"]
	var keep_chance: String = _g.constants["VOLT_BACKFIRE_CHANCE"]
	var keep_pct: String = _g.constants["VOLT_BACKFIRE_PCT"]
	var keep_value: String = _items["con_voltpryl"]["fair_value_likes"]
	for set: Array in settings:
		_g.constants["VOLT_POWER"] = str(set[0])
		_g.constants["VOLT_BACKFIRE_CHANCE"] = str(set[1])
		_g.constants["VOLT_BACKFIRE_PCT"] = str(set[2])
		_items["con_voltpryl"]["fair_value_likes"] = str(set[3])
		var sums := {"w0": 0.0, "w1": 0.0, "l0": 0.0, "l1": 0.0, "t0": 0.0, "t1": 0.0, "r0": 0.0, "r1": 0.0, "li0": 0.0, "li1": 0.0, "p0": 0.0, "p1": 0.0, "n": 0.0}
		for zone in _zones:
			var area: String = _zone_area.get(zone, _area_of_zone(zone))
			if area != "K" and area != "O":
				continue
			var total := 0
			for row: Dictionary in _zones[zone]:
				total += int(row.weight)
			for row: Dictionary in _zones[zone]:
				if row.enemy_id == "bot_scalper":
					continue
				var weight: float = float(per_run.get(zone, 0.0)) * float(row.weight) / float(total)
				var plain := _volt_cell(String(row.enemy_id), int(row.level), stats[area], runs, area, false)
				var volt := _volt_cell(String(row.enemy_id), int(row.level), stats[area], runs, area, true)
				sums.n += weight
				for pair in [["w", "win"], ["l", "lost"], ["t", "top"], ["r", "rounds"], ["li", "likes"], ["p", "points"]]:
					sums[pair[0] + "0"] += weight * float(plain[pair[1]])
					sums[pair[0] + "1"] += weight * float(volt[pair[1]])
		var n: float = sums.n
		var backfire := float(set[1])
		print("| %s | %.0f%% | %.0f%% | %d | %.1f%% / %.1f%% | %.1f%% / %.1f%% | %.1f%% / %.1f%% | %.2f / %.2f | %+.1f | %+.1f | %.0f%% |" % [
			set[0], set[1] * 100, set[2] * 100, set[3], sums.w0 / n * 100, sums.w1 / n * 100, sums.l0 / n * 100, sums.l1 / n * 100, sums.t0 / n * 100, sums.t1 / n * 100,
			sums.r0 / n, sums.r1 / n, (sums.li1 - sums.li0) / n - set[3], (sums.p1 - sums.p0) / n, backfire * 100])
	_g.constants["VOLT_POWER"] = keep_power
	_g.constants["VOLT_BACKFIRE_CHANCE"] = keep_chance
	_g.constants["VOLT_BACKFIRE_PCT"] = keep_pct
	_items["con_voltpryl"]["fair_value_likes"] = keep_value
	print("")


func _volt_cell(enemy: String, level: int, p: Dictionary, runs: int, area: String, with_volt: bool) -> Dictionary:
	var win := 0
	var top := 0
	var lost := 0.0
	var likes := 0.0
	var points := 0.0
	var rounds := 0
	var keep := _policy
	_policy = "volt" if with_volt else "careful"
	for i in runs:
		var bag: Array = [{"item_id": "con_voltpryl", "grade": "bra_produkt", "qty": 1}] if with_volt else []
		var ctx := {"hp": p.max_hp, "max_hp": p.max_hp, "atk": p.atk, "def": p.def, "likes": 60, "rank": p.rank, "enemy_id": enemy, "level": level, "inventory": bag, "equipment": {}, "flags": {}, "repeat_mult": 1.0}
		var r: Object = _rules_script.new()
		r.setup(ctx)
		r.rng.seed = _rng.randi()
		r._flavor.seed = r.rng.seed + 1  # the Skalpbotten's pick of what to take
		var spent := 0
		while r.outcome == "" and spent < 60:
			r.begin_round()
			var pick := _choose(r)
			r.play_round(pick[0], pick[1])
			spent += 1
		var rewards: Dictionary = _em.rewards_for({"kind": "wild", "enemy_id": enemy, "area": area}, ctx, r.result())
		if r.outcome == "win":
			win += 1
			rounds += r.round_no
			if r.tier == "toppklass":
				top += 1
		lost += float(p.max_hp - r.hp) / float(p.max_hp)
		likes += float(rewards.likes)
		points += float(rewards.points)
	_policy = keep
	return {"win": float(win) / runs, "top": float(top) / runs, "lost": lost / runs, "likes": likes / runs, "points": points / runs, "rounds": float(rounds) / maxf(win, 1)}


# ---- reports: the assumed rules ----

## The faction triangle (S5 reads it as symmetric: the right chip raises the player's damage and cuts the fanboy's) against the
## numbers of docs/GDD-systems.md section 4 ("about 30% of HP lost per fight with the right chip, 45% neutral, 75% with the wrong
## one" at Övriga ämnen), for the player at that door.
func _rules_report(runs: int) -> void:
	var careers: Array[Dictionary] = []
	for i in 200:
		careers.append(_play_career())
	var stats := _stat_profiles(careers)
	var p: Dictionary = stats["O"]
	print("# The faction triangle at Övriga ämnen: %d fights per cell, HP %d, ATK %d, DEF %d" % [runs, p.max_hp, p.atk, p.def])
	print("")
	print(_settings_line())
	print("")
	print("| Fanboy | Level | Right chip: win / HP lost | No chip: win / HP lost | Wrong chip: win / HP lost |")
	print("|---|---|---|---|---|")
	var right := {"fan_intal": "chip_nvidja", "fan_amdo": "chip_intal", "fan_nvidja": "chip_amdo"}
	var wrong := {"fan_intal": "chip_amdo", "fan_amdo": "chip_nvidja", "fan_nvidja": "chip_intal"}
	var sums := {"r": 0.0, "n": 0.0, "w": 0.0, "k": 0.0}
	for enemy in ["fan_intal", "fan_amdo", "fan_nvidja"]:
		for level in [9, 10]:
			var a := _equipped_cell(enemy, level, p, runs, String(right[enemy]))
			var b := _equipped_cell(enemy, level, p, runs, "")
			var c := _equipped_cell(enemy, level, p, runs, String(wrong[enemy]))
			print("| %s | %d | %.0f%% / %.0f%% | %.0f%% / %.0f%% | %.0f%% / %.0f%% |" % [_enemy_names[enemy], level, a.win * 100, a.lost * 100, b.win * 100, b.lost * 100, c.win * 100, c.lost * 100])
			sums.r += a.lost
			sums.n += b.lost
			sums.w += c.lost
			sums.k += 1.0
	print("| **mean** | | | | |")
	print("")
	print("Mean HP lost per fanboy fight at Övriga ämnen: right chip %.0f%%, no chip %.0f%%, wrong chip %.0f%% (the design text says 30, 45 and 75)." % [sums.r / sums.k * 100, sums.n / sums.k * 100, sums.w / sums.k * 100])
	print("")


func _equipped_cell(enemy: String, level: int, p: Dictionary, runs: int, chip: String) -> Dictionary:
	var win := 0
	var lost := 0.0
	for i in runs:
		var r: Object = _rules_script.new()
		r.setup({"hp": p.max_hp, "max_hp": p.max_hp, "atk": p.atk, "def": p.def, "likes": 60, "rank": p.rank, "enemy_id": enemy, "level": level, "inventory": [], "equipment": {"chip": chip} if chip != "" else {}, "flags": {}})
		r.rng.seed = _rng.randi()
		r._flavor.seed = r.rng.seed + 1  # the Skalpbotten's pick of what to take
		var spent := 0
		while r.outcome == "" and spent < 60:
			r.begin_round()
			var pick := _choose(r)
			r.play_round(pick[0], pick[1])
			spent += 1
		win += 1 if r.outcome == "win" else 0
		lost += float(p.max_hp - r.hp) / float(p.max_hp)
	return {"win": float(win) / runs, "lost": lost / runs}
