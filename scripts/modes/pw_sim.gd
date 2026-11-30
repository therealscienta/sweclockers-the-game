# res://scripts/modes/pw_sim.gd
class_name PwSim
extends RefCounted
## Step 2 of the password mini-game (docs/GDD-tech.md section 38): the rules of the defence of Swec-databasen, with no node and no drawing, so
## a check can run a whole attack in a blink. Four cables (lanes) run from the left edge to the database on the right; each has COLS cells
## where the player can put a defence. Attacks come down the cables at the speed of their kind: a Brute force-bot (many, fast and frail), a
## Falsk moderator (slow, takes nothing but the badge check's glare and a 2FA-grind's "wrong code", and asks the defences it passes for
## their passwords) and an SQL-masken (tough, deaf to the rate limiter, chews gates, hates salt). One that gets to the database leaks that
## much of it (`leak`, in percent); at 100 the database is gone.
##
## The defences (data/minigames/pw_defences.csv) and the attacks (pw_attackers.csv) are rows, and how a defence fares against an attack is
## the table pw_matchups.csv (`dmg` a factor on the defence's damage, `slow` a factor on its slowing). What a defence does is code, by its id:
##   salt   hurts every attack in its range (the cells ahead of it, toward the edge, and its own) every `rate` seconds
##   rate   slows every attack in range to `1 - slow * matchup slow` of its speed (the strongest slow counts, they do not stack) and hurts them
##   gate   stands in the way (a gate has `hp`): an attack stops at its edge and chews it by its `chew` a second, while the gate's `dmg` a
##          second (times the matchup) hurts it; a gate with no hp left is gone
##   badge  Märkeskontroll (unlocked by step 1): every `rate` seconds it removes the attack in range with the greatest damage factor above
##          nothing (so a fake moderator, and nothing else), in its lane and the lanes beside it
## A fake moderator that walks into a cell holding a salt shaker or a rate limiter asks it for its password: that defence is off for
## PW_PHISH_SEC. Gates and the badge check never answer.
##
## Everything is deterministic: no dice, so a bot and a person get the same attack. The sim reads its numbers through a Callable (the Game
## autoload's const_float), so a `--script` check compiles it. `events` is what happened since the mode last cleared it:
## {kind: place | remove | denied | spawn | hit | kill | leak | phish | badge | gate_down | wave | done | lost, ...}.

const LANES := 4
const COLS := 8
const DEFENCES_PATH := "res://data/minigames/pw_defences.csv"
const ATTACKERS_PATH := "res://data/minigames/pw_attackers.csv"
const MATCHUPS_PATH := "res://data/minigames/pw_matchups.csv"
const WAVES_PATH := "res://data/minigames/pw_waves.csv"
## An attack that stops at a gate stands this far short of its edge.
const GATE_GAP := 0.05
## Attacks come in from just outside the first cell.
const SPAWN_X := -0.3
## The banner of a wave goes up this long before its first attack comes in.
const WAVE_LEAD_SEC := 2.5
const SALT := "salt"
const RATE := "rate"
const GATE := "gate"
const BADGE := "badge"

static var _defs: Dictionary = {}  ## id -> {id, cell, cost, hp, range, rate, dmg, slow, adjacent, immune, unlock}
static var _atts: Dictionary = {}  ## id -> {id, cell, hp, speed, leak, chew, phish}
static var _match: Dictionary = {}  ## "defence:attack" -> {dmg, slow}
static var _spawns: Array[Dictionary] = []  ## {wave, at, lane, attacker, count, gap}, in the file's order

var consts: Callable
var defences: Dictionary = {}  ## Vector2i(col, lane) -> {id, hp, cd, off, age, free}
var attackers: Array[Dictionary] = []  ## {id, lane, x, hp, max_hp, cell, blocked}
var events: Array[Dictionary] = []
var credits := 0.0
var free_salt := 0
var leak := 0.0
var time := 0.0
var running := false
var done := false
var lost := false
var badge_unlocked := false
var wave := 0  ## the wave whose banner went up last (0 before the first)
var kills := 0
var _queue: Array[Dictionary] = []  ## {t, lane, id, wave}, by time
var _next := 0
var _wave_starts: Array[Dictionary] = []  ## {wave, t}: when each banner goes up
var _wave_next := 0


## `free_salt_count` free Saltkar (from the passphrase) and the badge check unlocked or not (from the messages).
func _init(number: Callable, free_salt_count: int, badge_unlocked_by_mail: bool) -> void:
	load_tables()
	consts = number
	free_salt = free_salt_count
	badge_unlocked = badge_unlocked_by_mail
	credits = float(consts.call("PW_CREDITS_START"))
	_build_queue()


## Reads the tables once.
static func load_tables() -> void:
	if not _defs.is_empty():
		return
	for row in CsvTable.rows(DEFENCES_PATH):
		_defs[String(row.id)] = {
			"id": String(row.id), "cell": int(row.cell), "cost": int(row.cost), "hp": float(row.hp), "range": float(row.range), "rate": float(row.rate),
			"dmg": float(row.dmg), "slow": float(row.slow), "adjacent": int(row.adjacent) == 1, "immune": int(row.immune) == 1, "unlock": String(row.unlock),
		}
	for row in CsvTable.rows(ATTACKERS_PATH):
		_atts[String(row.id)] = {
			"id": String(row.id), "cell": int(row.cell), "hp": float(row.hp), "speed": float(row.speed), "leak": float(row.leak), "chew": float(row.chew),
			"phish": int(row.phish) == 1,
		}
	for row in CsvTable.rows(MATCHUPS_PATH):
		_match["%s:%s" % [row.defence, row.attacker]] = {"dmg": float(row.dmg), "slow": float(row.slow)}
	for row in CsvTable.rows(WAVES_PATH):
		_spawns.append({
			"wave": int(row.wave), "at": float(row.at), "lane": int(row.lane), "attacker": String(row.attacker), "count": int(row.count), "gap": float(row.gap),
		})


static func defence_ids() -> Array[String]:
	load_tables()
	var out: Array[String] = []
	for id: String in _defs:
		out.append(id)
	return out


static func attacker_ids() -> Array[String]:
	load_tables()
	var out: Array[String] = []
	for id: String in _atts:
		out.append(id)
	return out


static func defence_spec(id: String) -> Dictionary:
	load_tables()
	return _defs.get(id, {})


static func attacker_spec(id: String) -> Dictionary:
	load_tables()
	return _atts.get(id, {})


## `dmg` and `slow` of a defence against an attack (a pair with no row does nothing).
static func matchup(defence: String, attacker: String) -> Dictionary:
	load_tables()
	return _match.get("%s:%s" % [defence, attacker], {"dmg": 0.0, "slow": 0.0})


static func waves() -> int:
	load_tables()
	var most := 0
	for row in _spawns:
		most = maxi(most, int(row.wave))
	return most


## The spawn rows of the table, as the checks read them.
static func spawn_rows() -> Array[Dictionary]:
	load_tables()
	return _spawns


## The tier (0 Tät, 1 Liten läcka, 2 Stor läcka, 3 Totalläcka) of a leak in percent.
static func tier_of(leak_pct: float, number: Callable) -> int:
	if leak_pct <= float(number.call("PW_LEAK_TIER0")):
		return 0
	if leak_pct <= float(number.call("PW_LEAK_TIER1")):
		return 1
	if leak_pct <= float(number.call("PW_LEAK_TIER2")):
		return 2
	return 3


func _c(key: String) -> float:
	return float(consts.call(key))


func _build_queue() -> void:
	_queue.clear()
	var starts: Dictionary = {}
	for row in _spawns:
		for i in int(row.count):
			_queue.append({"t": float(row.at) + float(row.gap) * i, "lane": int(row.lane), "id": String(row.attacker), "wave": int(row.wave)})
		starts[int(row.wave)] = minf(float(starts.get(int(row.wave), 1.0e9)), float(row.at))
	_queue.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.t < b.t if a.t != b.t else a.lane < b.lane)
	_wave_starts.clear()
	for n: int in starts:
		_wave_starts.append({"wave": n, "t": maxf(float(starts[n]) - WAVE_LEAD_SEC, 0.0)})
	_wave_starts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.wave < b.wave)


## How many attacks the whole attack holds.
func total_attacks() -> int:
	return _queue.size()


## The attacks that come in within the next `within` seconds, as {t, lane, id}.
func upcoming(within: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in range(_next, _queue.size()):
		if float(_queue[i].t) > time + within:
			break
		out.append(_queue[i])
	return out


## The attack begins: the clock starts, the bandwidth comes in.
func start() -> void:
	running = true


# ---- placing ----

func cost_of(id: String) -> int:
	var spec: Dictionary = _defs.get(id, {})
	if spec.is_empty():
		return 0
	return 0 if id == SALT and free_salt > 0 else int(spec.cost)


## Why `id` cannot go on `cell` now: "" when it can, else bounds, taken, locked, poor or unknown.
func place_error(id: String, cell: Vector2i) -> String:
	if not _defs.has(id):
		return "unknown"
	if cell.x < 0 or cell.x >= COLS or cell.y < 0 or cell.y >= LANES:
		return "bounds"
	if defences.has(cell):
		return "taken"
	if String(_defs[id].unlock) == "mail" and not badge_unlocked:
		return "locked"
	if float(cost_of(id)) > credits + 0.0001:
		return "poor"
	return ""


func place(id: String, cell: Vector2i) -> bool:
	var why := place_error(id, cell)
	if not why.is_empty():
		events.append({"kind": "denied", "why": why, "id": id, "cell": cell})
		return false
	var free := id == SALT and free_salt > 0
	if free:
		free_salt -= 1
	else:
		credits -= float(_defs[id].cost)
	defences[cell] = {"id": id, "hp": float(_defs[id].hp), "cd": 0.0, "off": 0.0, "age": 0.0, "free": free}
	events.append({"kind": "place", "id": id, "cell": cell})
	return true


## Takes a defence away: half of what it cost comes back, a free Saltkar goes back to the stock. Not within PW_REMOVE_GUARD_SEC of placing it.
func remove(cell: Vector2i) -> bool:
	if not defences.has(cell):
		return false
	var d: Dictionary = defences[cell]
	if float(d.age) < _c("PW_REMOVE_GUARD_SEC"):
		events.append({"kind": "denied", "why": "guard", "id": d.id, "cell": cell})
		return false
	if bool(d.free):
		free_salt += 1
	else:
		credits = minf(credits + float(_defs[d.id].cost) * _c("PW_REFUND_PCT") / 100.0, _c("PW_CREDITS_MAX"))
	defences.erase(cell)
	events.append({"kind": "remove", "id": d.id, "cell": cell})
	return true


# ---- the tick ----

func step(dt: float) -> void:
	for d: Dictionary in defences.values():
		d.age += dt
	if not running or done:
		return
	time += dt
	credits = minf(credits + _c("PW_CREDITS_INCOME") * dt, _c("PW_CREDITS_MAX"))
	_banners()
	_spawn()
	for d: Dictionary in defences.values():
		d.cd = maxf(float(d.cd) - dt, 0.0)
		d.off = maxf(float(d.off) - dt, 0.0)
	_move(dt)
	_act()
	_reap()
	if lost:
		done = true
		events.append({"kind": "lost"})
	elif _next >= _queue.size() and attackers.is_empty():
		done = true
		events.append({"kind": "done"})


func _banners() -> void:
	while _wave_next < _wave_starts.size() and time >= float(_wave_starts[_wave_next].t):
		wave = int(_wave_starts[_wave_next].wave)
		events.append({"kind": "wave", "n": wave})
		_wave_next += 1


func _spawn() -> void:
	while _next < _queue.size() and time >= float(_queue[_next].t):
		var q: Dictionary = _queue[_next]
		_next += 1
		var spec: Dictionary = _atts[q.id]
		attackers.append({"id": q.id, "lane": int(q.lane), "x": SPAWN_X, "hp": float(spec.hp), "max_hp": float(spec.hp), "cell": -1, "blocked": false})
		events.append({"kind": "spawn", "id": q.id, "lane": int(q.lane)})


## Whether `a` stands where a defence at column `col` of lane `lane` reaches (`range` cells toward the edge, and its own cell).
func _in_reach(a: Dictionary, col: int, lane: int, reach: float, adjacent: bool) -> bool:
	if int(a.lane) != lane and not (adjacent and absi(int(a.lane) - lane) == 1):
		return false
	return float(a.x) >= float(col) - reach and float(a.x) < float(col + 1)


func _slow_factor(a: Dictionary) -> float:
	var factor := 1.0
	for cell: Vector2i in defences:
		var d: Dictionary = defences[cell]
		var spec: Dictionary = _defs[d.id]
		if float(spec.slow) <= 0.0 or float(d.off) > 0.0 or not _in_reach(a, cell.x, cell.y, float(spec.range), false):
			continue
		factor = minf(factor, 1.0 - float(spec.slow) * float(matchup(String(d.id), String(a.id)).slow))
	return factor


## The nearest gate in `a`'s lane that it has not yet entered, as its column, or -1.
func _gate_ahead(a: Dictionary) -> int:
	var best := -1
	for cell: Vector2i in defences:
		if cell.y == int(a.lane) and String(defences[cell].id) == GATE and float(a.x) < float(cell.x) and (best < 0 or cell.x < best):
			best = cell.x
	return best


func _move(dt: float) -> void:
	for a: Dictionary in attackers:
		var spec: Dictionary = _atts[a.id]
		var new_x: float = float(a.x) + float(spec.speed) * _slow_factor(a) * dt
		a.blocked = false
		var g := _gate_ahead(a)
		if g >= 0 and new_x >= float(g) - GATE_GAP:
			new_x = float(g) - GATE_GAP
			a.blocked = true
			var cell := Vector2i(g, int(a.lane))
			var gate: Dictionary = defences[cell]
			gate.hp = float(gate.hp) - float(spec.chew) * dt
			a.hp = float(a.hp) - float(_defs[GATE].dmg) * float(matchup(GATE, String(a.id)).dmg) * dt
			if float(gate.hp) <= 0.0:
				defences.erase(cell)
				events.append({"kind": "gate_down", "cell": cell})
		a.x = new_x
		var in_cell := floori(new_x)
		if in_cell != int(a.cell):
			a.cell = in_cell
			if bool(spec.phish):
				_phish(Vector2i(in_cell, int(a.lane)))


func _phish(cell: Vector2i) -> void:
	if not defences.has(cell):
		return
	var d: Dictionary = defences[cell]
	if bool(_defs[d.id].immune):
		return
	d.off = _c("PW_PHISH_SEC")
	events.append({"kind": "phish", "cell": cell})


func _act() -> void:
	var cells: Array = defences.keys()
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x if a.x != b.x else a.y < b.y)
	for cell: Vector2i in cells:
		var d: Dictionary = defences[cell]
		var spec: Dictionary = _defs[d.id]
		if String(d.id) == GATE or float(d.off) > 0.0 or float(d.cd) > 0.0:
			continue
		var hit: Array[Dictionary] = []
		for a: Dictionary in attackers:
			if float(a.hp) > 0.0 and _in_reach(a, cell.x, cell.y, float(spec.range), bool(spec.adjacent)) and float(matchup(String(d.id), String(a.id)).dmg) > 0.0:
				hit.append(a)
		if hit.is_empty():
			continue
		d.cd = float(spec.rate)
		if String(d.id) == BADGE:
			var best: Dictionary = hit[0]
			for a in hit:
				if float(a.x) > float(best.x):
					best = a
			best.hp = 0.0
			events.append({"kind": "badge", "cell": cell, "lane": int(best.lane), "x": float(best.x)})
			continue
		for a in hit:
			a.hp = float(a.hp) - float(spec.dmg) * float(matchup(String(d.id), String(a.id)).dmg)
			events.append({"kind": "hit", "cell": cell, "lane": int(a.lane), "x": float(a.x)})


func _reap() -> void:
	var keep: Array[Dictionary] = []
	for a in attackers:
		if float(a.hp) <= 0.0:
			kills += 1
			events.append({"kind": "kill", "id": a.id, "lane": int(a.lane), "x": float(a.x)})
		elif float(a.x) >= float(COLS):
			var gone: float = float(_atts[a.id].leak)
			leak = minf(leak + gone, 100.0)
			events.append({"kind": "leak", "id": a.id, "lane": int(a.lane), "pct": gone})
			if leak >= 100.0:
				lost = true
		else:
			keep.append(a)
	attackers = keep


## The result of the attack as it stands: {leak, tier, kills, time}.
func result() -> Dictionary:
	return {"leak": leak, "tier": tier_of(leak, consts), "kills": kills, "time": time}
