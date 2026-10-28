# res://scripts/modes/boss_troll.gd
class_name BossTroll
extends BossRules
## Boss 4, Stortrollet (docs/GDD-bosses.md section 3.4). Every round he posts bait: a gold one is caught with Argumentera (a gold Like), a
## red one punishes the Argumentera that answers it. He does not listen to plain hits (they deal half); a Källhänvisning charged with
## two gold Likes always hits for a share of his max HP. Page 3 replaces his hit with a trick borrowed from a wild enemy.

const TRICKS: Array[String] = ["intal", "spam", "gnall", "pedant"]

var gold := 0  ## gold Likes held, 0 to `BB_TROLL_CHARGE_NEED`
var _red := false  ## this round's bait is the red one
var _reds_in_row := 0
var _round_page := 1  ## the page the round was prepared on; his turn follows it even when the player's hit changes the page
var _trick := 0  ## the borrowed trick of this round (an index of `TRICKS`), page 3 only
var _tricks_seen := 0
var _starved := false  ## a red bait has been left to starve in this battle: his praise (`ignored_first`) comes once


func _init() -> void:
	pages = 3


func need() -> int:
	return Game.const_int("BB_TROLL_CHARGE_NEED")


func charged() -> bool:
	return gold >= need()


## A charged Källhänvisning the player can pay for now: its menu row is shown in gold with a star.
func special_ready() -> bool:
	return charged() and r.focus >= Game.const_int("B_SPECIAL_COST")


func marks() -> Array:
	return ["special"] if special_ready() else []


## FOCUS is kept for the charged hit: an uncharged Källhänvisning only deals what an Argumentera does.
func saves_focus() -> bool:
	return true


func intro_events() -> Array[Dictionary]:
	return [r.line_event("boss_troll_tip", {}, "none")]


func _prepare() -> void:
	_round_page = page_no
	var share := Game.const_float("BB_TROLL_RED_SHARE") if _round_page == 1 else Game.const_float("BB_TROLL_P2_RED_SHARE")
	_red = _reds_in_row < Game.const_int("BB_TROLL_MAX_REDS") and r.flavor_roll() < share
	_reds_in_row = _reds_in_row + 1 if _red else 0
	if _round_page == 3:
		_trick = _tricks_seen % TRICKS.size()
		_tricks_seen += 1


## Besserwissern's block sits on the action used last turn; it is set again each time the scene asks for the round.
func _refresh() -> void:
	if _round_page == 3 and TRICKS[_trick] == "pedant":
		r.trick_block()


func intent() -> Dictionary:
	var key := "boss_troll_intent_red" if _red else "boss_troll_intent_gold"
	if _round_page == 3:  # the box has room for the bait in a word and the trick in a line
		key += "_short"
	var text := Loc.text(key)
	if _round_page == 3:
		text += "\n" + Loc.text("boss_troll_trick_%s" % TRICKS[_trick])
	return {"special": _red, "key": key, "text": text, "show": true, "pose": "telegraph", "window": false}


func player_mult(source: String) -> float:
	if source == "special" and charged():
		return 1.0
	return Game.const_float("BB_TROLL_PLAIN_MULT")


## A charged Källhänvisning does not roll: the "penalty" is a bonus that lifts the chance past 1.
func acc_penalty(source: String) -> float:
	return -1.0 if source == "special" and charged() else 0.0


## A charged Källhänvisning takes a share of his max HP whatever the roll and his DEF gave, and spends the Likes.
func take_hit(dmg: int, source: String) -> int:
	if source != "special" or not charged():
		return super(dmg, source)
	gold -= need()
	var dealt := super(roundi(float(r.e_max_hp) * Game.const_float("BB_TROLL_CHARGED_PCT")), source)
	# The bark's `view` is a snapshot, so it is made after the hit: one made before would show his HP bar back at the full value.
	var bark := r.bark_event("charged")
	bark["fx"] = "enemy_special"
	followups.append(bark)
	return dealt


func after_player(action: String, events: Array[Dictionary]) -> void:
	super(action, events)
	if r.e_hp <= 0:
		return
	if _red:
		if action == "attack":
			_bite(events)
		else:
			events.append(r.line_event("boss_troll_ignored", {}, "none"))
			if not _starved:  # the first one: sarcasm, or a mentor's pride (twist A, docs/GDD-bosses.md section 3.4)
				_starved = true
				events.append(r.bark_event("ignored_first"))
	elif action == "attack":
		_catch(events)
	if not r.outcome.is_empty():
		return
	var share := float(r.e_hp) / float(r.e_max_hp)
	if page_no == 1 and share <= Game.const_float("BB_TROLL_P2_AT"):
		page_no = 2
		events.append(_page_bark("phase2"))
	if page_no == 2 and share <= Game.const_float("BB_TROLL_P3_AT"):
		page_no = 3
		events.append(_page_bark("phase3"))


func _page_bark(kind: String) -> Dictionary:
	var event := r.bark_event(kind)
	event["fx"] = "enemy_special"
	return event


func _catch(events: Array[Dictionary]) -> void:
	if charged():
		events.append(r.line_event("boss_troll_catch_full", {}, "none"))
		return
	gold += 1
	var key := "boss_troll_catch_ready" if charged() else "boss_troll_catch"
	events.append(r.line_event(key, {"n": gold, "need": need()}, "none"))


## The Argumentera that answers a red bait: a hit nothing softens, and a gold Like less. The Konami code's invincibility skips it.
func _bite(events: Array[Dictionary]) -> void:
	if r.invincible:
		return
	var dealt := r.sure_hit_player(Game.const_float("BB_TROLL_BITE_MULT"))
	var key := "boss_troll_bite"
	if gold > 0:
		gold -= 1
	else:
		key = "boss_troll_bite_bare"
	events.append(r.line_event(key, {"hp": dealt}, "enemy_hit", {"dmg": dealt}))
	events.append(r.bark_event("bitten"))
	r.check_player_down(events)


func enemy_turn(events: Array[Dictionary]) -> void:
	var mult := Game.const_float("BB_TROLL_P2_ATK_MULT") if _round_page >= 2 else 1.0
	if _round_page != 3:
		r.plain_hit(events, mult)
		return
	match TRICKS[_trick]:
		"intal":
			r.trick_intal(events)
		"spam":
			r.trick_spam(events)
		"gnall":
			r.trick_gnall(events)
		_:
			r.plain_hit(events, mult)


## One pip for each gold Like he holds, of the `BB_TROLL_CHARGE_NEED` a charged Källhänvisning wants.
func gauge() -> Dictionary:
	return {"kind": "pips", "full": gold, "total": need()}


func status() -> Dictionary:
	var line := Loc.text("boss_troll_status_gold", {"n": gold, "need": need()})
	return {"status": line, "icon": "overclocked" if r.stacks > 0 else ""}
