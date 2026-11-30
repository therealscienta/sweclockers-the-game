# res://tools/pw_bot.gd
class_name PwBot
extends RefCounted
## The player of the check of the password mini-game's step 2 (docs/GDD-tech.md section 38): it reads the attack as the player does (what is on the
## cables and what the wave banners announce, `lead` seconds ahead), and puts defences where a person who has understood them would:
## a Hastighetsbegränsare and Saltkar against Brute force-bots, Saltkar and a gate against SQL-maskar, Märkeskontroll (or a gate) against
## Falska moderatorer. `lead` is how far ahead it looks (a sharp player 10 s, a careless one 3 s), `pause` how many seconds it takes between
## two placings. It is deterministic, so a check can ask the same player for the same result.

const SALT := "salt"
const RATE := "rate"
const GATE := "gate"
const BADGE := "badge"

var lead := 10.0
var pause := 0.4
var layouts := true  ## false: puts everything in a lane's first free cell, like a player who has not understood the cells
var _wait := 0.0


func _init(look_ahead := 10.0, seconds_between := 0.4, smart_layout := true) -> void:
	lead = look_ahead
	pause = seconds_between
	layouts = smart_layout


## Called every tick of the check (`dt` seconds); places at most one defence each `pause` seconds.
func act(sim: PwSim, dt: float) -> void:
	_wait -= dt
	if _wait > 0.0 or sim.done:
		return
	var lanes := _threats(sim)
	var order: Array[int] = [0, 1, 2, 3]
	order.sort_custom(func(a: int, b: int) -> bool: return lanes[a].danger > lanes[b].danger)
	for lane in order:
		if float(lanes[lane].danger) <= 0.0:
			continue
		for want in _wishes(sim, lane, lanes[lane]):
			var why := sim.place_error(want.id, want.cell)
			if why == "taken" or why == "locked":
				continue
			if why == "poor":  # it saves for the best thing it wants in the most dangerous lane, unless something is already on the cable
				if int(lanes[lane].here) > 0:
					continue
				return
			if sim.place(want.id, want.cell):
				_wait = pause
				return


func _threats(sim: PwSim) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for lane in PwSim.LANES:
		out.append({"brute": 0, "fake": 0, "worm": 0, "danger": 0.0, "here": 0})
	for a in sim.attackers:
		var t: Dictionary = out[int(a.lane)]
		t[a.id] = int(t[a.id]) + 1
		t.here = int(t.here) + 1
		t.danger = float(t.danger) + 3.0 * float(PwSim.attacker_spec(String(a.id)).leak)
	for q in sim.upcoming(lead):
		var t: Dictionary = out[int(q.lane)]
		t[q.id] = int(t[q.id]) + 1
		t.danger = float(t.danger) + float(PwSim.attacker_spec(String(q.id)).leak)
	return out


## The defences this lane would like, best first.
func _wishes(sim: PwSim, lane: int, t: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not layouts:
		for col in [6, 5, 4, 3, 2, 1, 0, 7]:
			out.append({"id": SALT if int(t.worm) > 0 or int(t.brute) == 0 else RATE, "cell": Vector2i(col, lane)})
		return out
	if int(t.fake) > 0:
		if sim.badge_unlocked:
			var row := 1 if lane <= 1 else 2
			out.append({"id": BADGE, "cell": Vector2i(3, row)})
			out.append({"id": BADGE, "cell": Vector2i(4, row)})
		else:
			out.append({"id": GATE, "cell": Vector2i(4, lane)})
	if int(t.worm) > 0:
		out.append({"id": SALT, "cell": Vector2i(5, lane)})
		out.append({"id": SALT, "cell": Vector2i(3, lane)})
		out.append({"id": GATE, "cell": Vector2i(4, lane)})
		out.append({"id": SALT, "cell": Vector2i(6, lane)})
	if int(t.brute) > 0:
		out.append({"id": RATE, "cell": Vector2i(5, lane)})
		out.append({"id": SALT, "cell": Vector2i(4, lane)})
		out.append({"id": SALT, "cell": Vector2i(6, lane)})
		out.append({"id": RATE, "cell": Vector2i(3, lane)})
	return out


## A whole attack with this player: the result {leak, tier, kills, time}, and the sim for anyone who wants to look.
static func play(sim: PwSim, bot: PwBot, dt := 0.05, limit := 400.0) -> Dictionary:
	bot.act(sim, 0.0)  # the preparation: everything free is placed before the start
	for i in 40:
		bot.act(sim, 1.0)
	sim.start()
	while not sim.done and sim.time < limit:
		bot.act(sim, dt)
		sim.step(dt)
		sim.events.clear()
	return sim.result()
