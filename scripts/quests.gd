# res://scripts/quests.gd
class_name Quests
extends Node
## The quest log (S14, docs/GDD-tech.md section 21): the objectives of the run, derived from what the player has done.
## `data/quests.csv` lists the seven quests (Startsidan, Marknad, Dagens fynd and the four forum sections) and
## `data/quest_steps.csv` their steps. A step is a condition over `Profile` (flags, bosses, rank) and over a few *facts*
## this node notes itself because nothing else records them (a room entered, an annonstavla opened, an item sold). The
## player never ticks anything off: `refresh()` evaluates the conditions and keeps a step ticked once it has held.
##
## Like `Trade`, `Community` and `Session` this is a listener: the overworld, the markets and the profile know nothing of
## it. It tells `QuestToast` what to show (`toast`), the log screen (`QuestScreen`) reads `list_with()` and `stats()`, and the
## save carries the section `quests`.

## A quest started (its gate opened, or the player came to its area).
signal quest_started(quest_id: String)
## A step of a quest was ticked.
signal step_done(quest_id: String, step_id: String)
## Every step of a quest is ticked.
signal quest_done(quest_id: String)
## Something for the toast: `kind` is &"new", &"step" or &"done"; `text` is the finished Swedish line.
signal toast(kind: StringName, text: String)

const QUESTS_PATH := "res://data/quests.csv"
const STEPS_PATH := "res://data/quest_steps.csv"
const PICKUPS_PATH := "res://data/pickups.csv"
const SECTION := "quests"
const COLLECTIBLE := "collectible"
const BOSS_COUNT := 4
## The `line` of a quest that puts a marker on the map screen (V7): Startsidan and the four forum sections. Marknad and Dagens fynd are `side`.
const MAIN_LINE := "main"
## The conditions are polled this often as well as on every event: a flag the dialogue sets by itself raises no signal.
const POLL_SEC := 1.0
const STATUS_OPEN := &"open"
const STATUS_DONE := &"done"
const STATUS_LOCKED := &"locked"
const STATUS_HIDDEN := &"hidden"

var wins := 0  ## battles won, for the log's statistics

var _quests: Array[Dictionary] = []  ## {id, start, line, steps: Array[Dictionary{id, text, vars, cond, show, gate, where}]}
var _facts: Dictionary[String, bool] = {}
var _started: Dictionary[String, bool] = {}
var _done: Dictionary[String, bool] = {}
var _ticked: Dictionary[String, bool] = {}  ## "<quest>.<step>"
var _collectibles: Dictionary[String, bool] = {}  ## pickup ids of class collectible
var _world: Overworld
var _market: Market
var _queued := false
var _baseline := false  ## the next refresh records the state without telling anyone (a save that has no quest section)
var _poll := 0.0


func _ready() -> void:
	add_to_group(&"quests")  # a module that wants to tick a step reaches the node by the group, as Session's is


## Starts listening. `trade` and `community` are the nodes whose events become facts.
func begin(world: Overworld, trade: Trade, community: Community) -> void:
	_world = world
	_market = trade.market
	_load_tables()
	Save.register(SECTION, _collect, _apply)
	world.room_changed.connect(func(room_id: String) -> void:
		note("room:" + room_id)
		if world.room.house != "":  # a house, from either floor
			note("house:" + world.room.house))
	world.region_changed.connect(func(area: String) -> void: note("region:" + area))
	world.interacted.connect(func(target_id: String, _kind: String) -> void: note("used:" + target_id))
	world.encounter_requested.connect(_on_encounter_requested)
	trade.sold.connect(func(_result: Dictionary) -> void: note("sold"))
	trade.bought.connect(_on_bought)
	community.liked.connect(func(_post_id: String, flag: String, _likes: int, _points: int) -> void:
		if flag == "bargain":
			note("fynd_bargain"))
	EncounterManager.resolved.connect(_on_resolved)
	Profile.standing_changed.connect(queue_refresh)
	Profile.reset.connect(queue_refresh)
	Dialogue.finished.connect(queue_refresh)
	Save.loaded.connect(queue_refresh)


func _exit_tree() -> void:
	Save.unregister(SECTION)
	for connection: Array in [[EncounterManager.resolved, _on_resolved], [Profile.standing_changed, queue_refresh],
			[Profile.reset, queue_refresh], [Dialogue.finished, queue_refresh], [Save.loaded, queue_refresh]]:
		if (connection[0] as Signal).is_connected(connection[1]):
			(connection[0] as Signal).disconnect(connection[1])


func _process(delta: float) -> void:
	if not Profile.in_game:
		return
	_poll += delta
	if _poll >= POLL_SEC:
		_poll = 0.0
		refresh()


# ---- facts ----

## Records something the log cannot read from `Profile`: `room:M1`, `house:O3`, `used:annons_m1_1`, `stage:B1`, `sold`, `card_toppklass`,
## `fynd_bargain`, `bought_retail_gear`. A fact stays true for the rest of the game.
func note(fact: String) -> void:
	if _facts.has(fact):
		return
	_facts[fact] = true
	queue_refresh()


func has_fact(fact: String) -> bool:
	return _facts.has(fact)


func _on_encounter_requested(encounter: Dictionary) -> void:
	if encounter.get("kind") == "boss":
		note("stage:" + String(encounter.get("stage_id", "")))


func _on_bought(listing_id: String, result: Dictionary) -> void:
	var item_id := String(result.get("item_id", ""))
	if item_id == Market.KEY_CARD and String(result.get("grade", "")) == "toppklass" and String(result.get("outcome", "")) == "delivered":
		note("card_toppklass")
	var listing := _market.find(listing_id) if _market != null else {}
	if not listing.is_empty() and listing.venue != Market.VENUE_MARKNAD and Items.is_gear(item_id):
		note("bought_retail_gear")


## An encounter is over. The count of wins is the log's; the flags the result sets are Session's, so the quests read them
## on the refresh that follows.
func _on_resolved(plan: Dictionary, result: Dictionary, _rewards: Dictionary) -> void:
	if plan.get("kind") == "wild" and result.get("outcome") == "win":
		wins += 1
	queue_refresh()


# ---- conditions ----

## A condition: alternatives joined by `|`, each a list of atoms joined by `+`. An atom is `fact:NAME`, or one of the door
## gate atoms of `Profile.gate_check` (`flag:NAME`, `boss:N`, `rank:CONSTANT`). An empty condition holds.
func check(condition: String) -> bool:
	if condition.is_empty():
		return true
	for alternative in condition.split("|"):
		var all := true
		for atom in alternative.split("+"):
			all = all and _atom(atom)
		if all:
			return true
	return false


func _atom(atom: String) -> bool:
	if atom == "always":
		return true
	if atom.begins_with("fact:"):
		return _facts.has(atom.trim_prefix("fact:"))
	return Profile.gate_check(atom)


# ---- the state of the quests ----

## The quest ids in log order.
func ids() -> Array[String]:
	var out: Array[String] = []
	for quest in _quests:
		out.append(quest.id)
	return out


func has_quest(quest_id: String) -> bool:
	return not _quest(quest_id).is_empty()


## `done`, `open`, `locked` (not started and a gate step still open) or `hidden` (not started, nothing to unlock: Marknad and
## Dagens fynd until the player comes there).
func status(quest_id: String) -> StringName:
	var quest := _quest(quest_id)
	if quest.is_empty():
		return STATUS_HIDDEN
	if _done.has(quest_id):
		return STATUS_DONE
	if _started.has(quest_id):
		return STATUS_OPEN
	return STATUS_LOCKED if _has_gate(quest) else STATUS_HIDDEN


func is_step_done(quest_id: String, step_id: String) -> bool:
	return _ticked.has("%s.%s" % [quest_id, step_id])


## What the log shows of one quest: {id, title, status, steps: [{id, text, done, gate}]}. A locked quest lists its gate steps
## only; a step with a `show` condition stays out of the list until that holds (or the step is ticked).
func entry(quest_id: String) -> Dictionary:
	var quest := _quest(quest_id)
	if quest.is_empty():
		return {}
	var state := status(quest_id)
	var steps: Array[Dictionary] = []
	for step: Dictionary in quest.steps:
		var ticked := is_step_done(quest_id, step.id)
		if state == STATUS_LOCKED and not step.gate:
			continue
		if not ticked and not check(step.show):
			continue
		steps.append({"id": step.id, "text": step_text(step), "done": ticked, "gate": step.gate})
	return {"id": quest_id, "title": Loc.text("quest_%s_title" % quest_id), "status": state, "steps": steps}


## The quests that are known to the log: everything but the hidden ones, a locked quest (its gate not met) included.
func list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for quest in _quests:
		if status(quest.id) != STATUS_HIDDEN:
			out.append(entry(quest.id))
	return out


## The entries of the quests with one status, in log order: the log screen's Uppdrag tab is `list_with(STATUS_OPEN)` and its
## Avklarade tab `list_with(STATUS_DONE)`. A locked quest and a hidden one are on neither, so the player sees a quest only once it
## has started.
func list_with(wanted: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for quest in _quests:
		if status(quest.id) == wanted:
			out.append(entry(quest.id))
	return out


## What the map screen marks (V7, docs/GDD-tech.md section 29): {house, text} for the first unticked step of the main line that names a
## house in its `where` column, or {} when there is none. A quest that is not open has no say (a locked one is a gate the player cannot
## act on yet), nor does a side quest, and a step that is not listed in the log yet is not marked either.
func map_target() -> Dictionary:
	for quest in _quests:
		if quest.line != MAIN_LINE or status(quest.id) != STATUS_OPEN:
			continue
		for step: Dictionary in quest.steps:
			if step.where.is_empty() or is_step_done(quest.id, step.id) or not check(step.show):
				continue
			return {"house": step.where, "text": step_text(step)}
	return {}


func step_text(step: Dictionary) -> String:
	var vars := {}
	for key: String in step.vars:
		vars[key] = Loc.text(step.vars[key])
	return Loc.text(step.text, vars)


## The log tab's numbers: play time, collectibles found of the five, boss stages cleared of four, battles won.
func stats() -> Dictionary:
	var bosses := 0
	for boss in range(1, BOSS_COUNT + 1):
		bosses += 1 if Profile.has_boss(boss) else 0
	return {
		"time_sec": Profile.playtime_sec, "collect": collected(), "collect_n": _collectibles.size(),
		"stages": bosses, "stages_n": BOSS_COUNT, "wins": wins,
	}


## Collectibles picked up so far, counted from the overworld's collected pickup ids.
func collected() -> int:
	var count := 0
	if _world != null and _world.room != null:
		for id: String in _world.snapshot().get("collected", []):
			count += 1 if _collectibles.has(id) else 0
	return count


## "12:05", or "1:02:09" from an hour on.
static func format_time(seconds: float) -> String:
	var total := maxi(floori(seconds), 0)
	var hours := floori(total / 3600.0)
	var minutes := floori((total % 3600) / 60.0)
	var secs := total % 60
	if hours > 0:
		return "%d:%02d:%02d" % [hours, minutes, secs]
	return "%d:%02d" % [minutes, secs]


# ---- refresh ----

func queue_refresh() -> void:
	if _queued:
		return
	_queued = true
	refresh.call_deferred()


## Evaluates every condition, keeps what holds, and tells the toast what is new. Does nothing until a game runs.
func refresh() -> void:
	_queued = false
	if not Profile.in_game:
		return
	var silent := _baseline
	_baseline = false
	if silent and Profile.playtime_sec < 1.0 and Profile.points == 0 and Profile.flags.is_empty():
		silent = false  # a new game, not an old save: the first quest is news
	var started_now: Array[String] = []
	var done_now: Array[String] = []
	var ticked_now: Array[Array] = []
	for quest in _quests:
		var qid: String = quest.id
		var all_done := true
		var gate_open := true
		for step: Dictionary in quest.steps:
			var key := "%s.%s" % [qid, step.id]
			if not _ticked.has(key) and check(step.cond):
				_ticked[key] = true
				ticked_now.append([qid, step.id, check(step.show)])
			if not _ticked.has(key):
				all_done = false
				gate_open = gate_open and not step.gate
		if not _started.has(qid) and (check(quest.start) or (_has_gate(quest) and gate_open)):
			_started[qid] = true
			started_now.append(qid)
		if _started.has(qid) and all_done and not _done.has(qid):
			_done[qid] = true
			done_now.append(qid)
	if silent:
		return
	for qid in started_now:
		quest_started.emit(qid)
		toast.emit(&"new", Loc.text("quest_toast_new", {"title": Loc.text("quest_%s_title" % qid)}))
	var step_toast := false
	for tick: Array in ticked_now:
		step_done.emit(tick[0], tick[1])
		step_toast = step_toast or (tick[2] and not started_now.has(tick[0]) and not done_now.has(tick[0]))
	for qid in done_now:
		quest_done.emit(qid)
		toast.emit(&"done", Loc.text("quest_toast_done", {"title": Loc.text("quest_%s_title" % qid)}))
	if step_toast:
		toast.emit(&"step", Loc.text("quest_toast_step"))


func _has_gate(quest: Dictionary) -> bool:
	for step: Dictionary in quest.steps:
		if step.gate:
			return true
	return false


func _quest(quest_id: String) -> Dictionary:
	for quest in _quests:
		if quest.id == quest_id:
			return quest
	return {}


func _load_tables() -> void:
	_quests.clear()
	for row in CsvTable.rows(QUESTS_PATH):
		_quests.append({"id": String(row.id), "start": String(row.start), "line": String(row.line), "steps": [] as Array[Dictionary]})
	for row in CsvTable.rows(STEPS_PATH):
		var quest := _quest(String(row.quest))
		if quest.is_empty():
			push_error("%s: step %s names the quest '%s' that quests.csv does not have" % [STEPS_PATH, row.step, row.quest])
			continue
		var vars := {}
		for pair in String(row.vars).split(";", false):
			var parts := pair.split("=", true, 1)
			if parts.size() == 2:
				vars[parts[0]] = parts[1]
		quest.steps.append({
			"id": String(row.step), "text": String(row.text), "vars": vars, "cond": String(row.cond),
			"show": String(row.show), "gate": String(row.gate) == "1", "where": String(row.where),
		})
	_collectibles.clear()
	for row in CsvTable.rows(PICKUPS_PATH):
		if row.class == COLLECTIBLE:
			_collectibles[String(row.id)] = true


# ---- the save section ----

func _collect() -> Dictionary:
	return {
		"started": _started.keys(), "done": _done.keys(), "ticked": _ticked.keys(), "facts": _facts.keys(), "wins": wins,
	}


## `data` is null for a new game and for a save from before the log: both start empty, and the second records what the
## player has already done on the first refresh without a toast for each of it.
func _apply(data: Variant) -> void:
	_facts.clear()
	_started.clear()
	_done.clear()
	_ticked.clear()
	wins = 0
	_baseline = not data is Dictionary
	if not data is Dictionary:
		return
	var saved: Dictionary = data
	_read_set(saved.get("started"), _started)
	_read_set(saved.get("done"), _done)
	_read_set(saved.get("ticked"), _ticked)
	_read_set(saved.get("facts"), _facts)
	var saved_wins: Variant = saved.get("wins")
	wins = maxi(int(saved_wins), 0) if saved_wins is int or saved_wins is float else 0


static func _read_set(values: Variant, into: Dictionary[String, bool]) -> void:
	if values is Array:
		for value: Variant in values:
			if value is String:
				into[value] = true
