# res://scripts/session.gd
class_name Session
extends Node
## One running game. It starts it, as a new game or from the autosave, and ties the overworld to `Profile`, `Save`, the
## HUD and the EncounterManager (docs/GDD-tech.md section 12). The overworld stays a mode that knows nothing of Likes or
## the disk: it only gets its `gate_check` here, and Profile answers its hazard and Kaffemaskin signals. The
## EncounterManager (S4) asks for the player's numbers (`_player_state`) and hands back what an encounter paid, which
## `_on_resolved` applies.
##
## Other systems reach it through the group "session" (`get_tree().call_group(&"session", "wake_at_rest")`) or just call
## `Profile` and `Save.autosave()` and never need it.

## The key of the EncounterManager's repeat counters and Repel in the save file.
const SAVE_SECTION := "encounters"
## The boss whose first clear hands over the Turbostolen (V8, docs/GDD-tech.md section 31): boss 2, GrillForce Ugn 9000.
const RIDE_GIFT_BOSS := 2
## The bosses whose first clear Stortrollet answers in their thread (`boss_troll_reply_b<N>`, docs/STORY.md): the three
## hardware bosses, whose threads he started. Boss 4 is his own, and the ending follows it.
const TROLL_REPLY_BOSSES: Array[int] = [1, 2, 3]

var overworld: Overworld
## The bag (S9): Main adds it before the session and sets it here, so the battle gets its stacks and gives its items back.
var inventory: Inventory
## The Moderator's lines and ban (S16), a child of this node.
var moderation: Moderation
## Whether a story door's push (a `soon:` gate, 1.4.0) is answered by the story itself: `Main` sets it to `HackAct.owns_door`, which takes
## S5's door while the hack act runs (the CAPTCHA). Otherwise the door reads as a locked house's.
var door_owner: Callable = func(_gate: String) -> bool: return false
## The mini-games' records (docs/GDD-tech.md section 36), saved as their own section.
var mini_games := MiniGames.new()
var _hud: Hud
var _loading := false
var _ride_pm_due := false  ## the Turbostolen was handed over inside a running encounter: Stammisen's PM waits for the overworld
var _troll_reply_due := 0  ## a hardware boss fell inside a running encounter: Stortrollet's reply waits for the overworld


func _ready() -> void:
	add_to_group(&"session")


func _exit_tree() -> void:
	Profile.in_game = false
	Save.unregister(SAVE_SECTION)
	Save.unregister(MiniGames.SAVE_SECTION)
	if EncounterManager.player_state == _player_state:
		EncounterManager.player_state = Callable()


## The HUD gives way to a battle or a stage while one runs, and to a full screen of its own (the bag and the markets: group
## "modal_screen"), and returns (with a waiting rank-up banner) when the overworld is handed back.
func _process(_delta: float) -> void:
	if _hud != null:
		_hud.enabled = not EncounterManager.running and get_tree().get_first_node_in_group(&"modal_screen") == null


## Wires the overworld and starts the game: from the autosave unless `fresh`, or when there is none (or it is unusable).
## With `start` false it only wires, and the title screen (S11, `Menus`) starts the game with `continue_game()` or `new_game()`.
func begin(world: Overworld, hud: Hud, fresh := false, start := true) -> void:
	overworld = world
	_hud = hud
	world.gate_check = Profile.gate_check
	world.ride_check = func() -> bool: return Profile.has_flag(Inventory.FLAG_RIDE_ON)
	world.hazard_stepped.connect(_on_hazard)
	world.door_blocked.connect(_on_door_blocked)
	world.interacted.connect(_on_interacted)
	world.room_changed.connect(_on_room_changed)
	# Connected to this node's own methods, so they go when the session does (the autoloads outlive it).
	Profile.standing_changed.connect(_on_standing_changed)
	Profile.boss_cleared.connect(_on_boss_cleared)
	Profile.likes_changed.connect(_on_counter_changed)
	Profile.points_changed.connect(_on_counter_changed)
	EncounterManager.player_state = _player_state
	EncounterManager.resolved.connect(_on_resolved)
	Save.register(SAVE_SECTION, EncounterManager.snapshot, _restore_encounters)
	Save.register(MiniGames.SAVE_SECTION, mini_games.snapshot, mini_games.restore)
	hud.attach(world)
	moderation = Moderation.new()
	moderation.name = "Moderation"
	add_child(moderation)
	moderation.begin(world, hud)
	if start and (fresh or not continue_game()):
		new_game()


## A new game over whatever was saved: START_LIKES, S1, and the first autosave right away.
func new_game() -> void:
	Save.delete()
	Profile.new_game()
	Save.new_game()
	Profile.in_game = true
	_start_overworld(false)
	Save.write(true)  # silent: no "Sparat." toast for a game that has just begun


## Loads the autosave and puts the player back on their tile. False when there is no usable save (`Save.error` says why).
func continue_game() -> bool:
	if not Save.load_game():
		return false
	Profile.in_game = true
	_start_overworld(true)
	if _ride_owed():  # a save made after boss 2 and before the chair existed gets it, and the PM, when the game opens
		_grant_ride()
		_send_ride_pm()
	return true


## After a defeat: full HP, back on the tile beside the last Kaffemaskin used.
func wake_at_rest() -> void:
	var rest := Profile.wake_at_rest()
	var face: Array = rest.get("facing", [0, -1])
	overworld.start(String(rest.get("room", "S1")), Vector2i(int(rest.get("col", 2)), int(rest.get("row", 2))), Vector2i(int(face[0]), int(face[1])))
	Save.autosave()


func _start_overworld(from_save: bool) -> void:
	_loading = true  # entering the saved room is not news worth a write
	if from_save:
		overworld.restore(Save.position)
	else:
		overworld.start()
	_loading = false
	_sync_overworld()


## What the overworld reads from Profile: the padlocks and, through the EncounterManager, the encounter chance (rank
## perk and Repel).
func _sync_overworld() -> void:
	EncounterManager.refresh_chance()
	if overworld.room != null:
		overworld.refresh_gates()


## The numbers an encounter's mode starts from (`ctx` in docs/GDD-tech.md section 7). The bag stacks and the worn gear
## come from the `Inventory` (S9); `atk` and `def` are extra keys so the battle (S5) does not have to reach for Profile.
func _player_state() -> Dictionary:
	return {
		"hp": Profile.hp, "max_hp": Profile.max_hp, "likes": Profile.likes, "points": Profile.points, "rank": Profile.rank,
		"atk": Profile.atk, "def": Profile.def, "flags": Profile.flags,
		"inventory": inventory.battle_stacks() if inventory != null else [],
		"equipment": inventory.equipment_ids() if inventory != null else {},
		"minigames": mini_games.snapshot(),
	}


## An encounter is over and the screen is still covered (EncounterManager.resolved): apply what it paid, once. HP first,
## so a rank-up from the new Points still heals fully; a defeat wakes the player at the last Kaffemaskin. The Likes of a
## defeat are already in `rewards.likes`. The items the battle used, lost and won go to the bag first, since a heal of the
## gear can change the HP ceiling.
func _on_resolved(plan: Dictionary, result: Dictionary, rewards: Dictionary) -> void:
	if inventory != null:
		inventory.apply_result(rewards.get("items_gained", []), rewards.get("items_lost", []))
	Profile.set_hp(int(rewards.hp))
	Profile.add_likes(int(rewards.likes))
	Profile.add_points(maxi(int(rewards.points), 0))
	if plan.get("kind") == "boss" and rewards.outcome == "clear":
		Profile.clear_boss(String(plan.get("stage_id", "B0")).trim_prefix("B").to_int())
	if plan.get("kind") == "mod" and rewards.outcome == "lose":  # a ban clears the warning: the next derail link warns again
		Profile.set_flag(Moderation.FLAG_WARNED, false)
	if plan.get("kind") == "mini" and rewards.outcome == "clear":  # the page's first-clear flag, which stops it paying again, and its record
		var page := String(result.get("page", ""))
		Profile.set_flag(MiniGames.clear_flag(String(plan.get("mode", "")), page))
		mini_games.note_clear(String(plan.get("mode", "")), page, float(result.get("time_sec", 0.0)))
	if rewards.respawn:
		wake_at_rest()
	Save.autosave()
	if _troll_reply_due > 0 or _ride_pm_due:
		_send_posts(_troll_reply_due, _ride_pm_due)
		_troll_reply_due = 0
		_ride_pm_due = false


## The first clear of boss 2 hands over the Turbostolen: the key item in the bag, the flag the gate atom `item:key_turbostol` reads, and `ride_on`
## (it rolls from the first step, the bag turns it off). Key items sit outside the 12 stacks, so a full bag cannot refuse it and nothing sells or
## loses it, which is why the flag cannot go stale. Every path to `Profile.boss_cleared` gets the chair, the debug keys and the cheat among them;
## only a clear that an encounter resolves also gets the PM, and Stortrollet's reply for bosses 1 to 3.
func _on_boss_cleared(boss: int) -> void:
	if boss in TROLL_REPLY_BOSSES and EncounterManager.running:
		_troll_reply_due = boss
	if boss == RIDE_GIFT_BOSS and _ride_owed():
		_grant_ride()
		_ride_pm_due = EncounterManager.running


## True while boss 2 is down and the chair has not been handed over: a first clear, or a save from before the Turbostolen.
func _ride_owed() -> bool:
	return inventory != null and Profile.has_boss(RIDE_GIFT_BOSS) and not Profile.has_flag(Inventory.FLAG_RIDE_ITEM)


func _grant_ride() -> void:
	inventory.add(Inventory.KEY_RIDE, Items.award_of(Inventory.KEY_RIDE))
	Profile.set_flag(Inventory.FLAG_RIDE_ITEM)
	Profile.set_flag(Inventory.FLAG_RIDE_ON)


## What the first clear of a boss thread leaves on the overworld once the fade is over: Stortrollet's reply in the thread
## (bosses 1 to 3), then, after boss 2, Stammisen's PM. The PM comes right after the reply on purpose: both open with "Ugnen
## är släckt", a twist A seed (docs/STORY.md section 3.1).
func _send_posts(troll_boss: int, ride_pm: bool) -> void:
	if troll_boss > 0:
		await _overworld_free()
		if is_inside_tree():
			await Dialogue.say(["boss_troll_reply_b%d" % troll_boss], {"speaker": "boss_troll_reply_title", "tile_row": overworld.interact_tile_row})
	if ride_pm:
		await _send_ride_pm()


## Stammisen's PM, a forum private message (the boxes `ride_gift_1`, `ride_gift_2`, ...), once the fade is over and the overworld
## is the player's again.
func _send_ride_pm() -> void:
	await _overworld_free()
	if is_inside_tree():
		await Dialogue.say(Loc.series("ride_gift"), {"speaker": "ride_gift_title", "tile_row": overworld.interact_tile_row})


## Returns once the overworld is the player's: no encounter, no lock, no dialogue and no full-screen screen.
func _overworld_free() -> void:
	while is_inside_tree() and (EncounterManager.running or overworld.locked or Dialogue.active or get_tree().get_first_node_in_group(&"modal_screen") != null):
		await get_tree().process_frame


func _restore_encounters(data: Variant) -> void:
	EncounterManager.restore(data if data is Dictionary else {})


func _on_standing_changed() -> void:
	_sync_overworld()
	Save.autosave()


func _on_counter_changed(_value: int, _delta: int) -> void:
	Save.autosave()


func _on_room_changed(_room_id: String) -> void:
	if not _loading:
		Save.autosave()


## A `~` step: Profile takes the HP, and the HUD says what hit and what it cost (nothing is said when no HP went).
func _on_hazard(pct: float, kind: String) -> void:
	var lost := Profile.hazard(pct)
	if lost > 0 and _hud != null:
		_hud.show_notice(Loc.text("ui_hazard_" + kind, {"hp": lost}))


## A push against a padlocked link: a box titled "Ingen behörighet" that says what the link asks for, "Krävs: rangen Medlem."
## and "Krävs: besegra Beigetornet." One need goes under the notice; two (the way to Kylning och överklockning) get a box of their own.
func _on_door_blocked(gate: String) -> void:
	if gate == Overworld.GATE_MODERATOR:  # the building the Moderator locked: no reason to read, only who did it
		await Dialogue.say(["thread_locked_mod"], {"speaker": "thread_locked_title", "tile_row": overworld.interact_tile_row})
		return
	if gate.begins_with(RoomData.GATE_SOON) and door_owner.call(gate):
		return
	if gate == Overworld.GATE_LOCKED or gate.begins_with(RoomData.GATE_SOON):  # the front of a house that is not built (or not opened) yet: its own line (`thread_<id>_locked`), else the general one
		var own := String(overworld.facing_door().get("label", "")).replace("_title", "_locked")
		await Dialogue.say([own if Loc.has(own) else "thread_locked_house"], {"speaker": "thread_locked_title", "tile_row": overworld.interact_tile_row})
		return
	if gate == Overworld.GATE_LOCKED_ROAD:  # the closed gate at the end of a stub road
		await Dialogue.say(["thread_locked_road"], {"speaker": "thread_locked_title", "tile_row": overworld.interact_tile_row})
		return
	var needs: Array[String] = []
	for atom in Profile.gate_lacks(gate):
		var need := Profile.gate_need(atom)
		if not need.is_empty():
			needs.append(need)
	var body := Loc.text("thread_locked_body")
	var boxes: Array = [body]
	if needs.size() == 1:
		boxes = [body + "\n" + needs[0]]
	elif needs.size() > 1:
		boxes.append("\n".join(needs))
	await Dialogue.say(boxes, {"speaker": "thread_locked_title", "tile_row": overworld.interact_tile_row})


func _on_interacted(target_id: String, kind: String) -> void:
	if kind == "kaffe":
		await _drink_coffee()
	elif kind == "sign":  # a sign at a building's door: one box, no speaker; its text key is the object id under `thread_`
		var key := overworld.sign_key(target_id)
		if overworld.sign_open(target_id) and Loc.has(key + "_open"):  # a house the story has opened (S5) has a sign of its own for it
			key += "_open"
		await Dialogue.say([key], {"tile_row": overworld.interact_tile_row})


## The free Kaffemaskin of an area's pinned thread: full HP, and this tile is where a defeat wakes the player. Each pinned
## thread's machine has its own line (`ui_coffee_use_<room>`, such as `ui_coffee_use_d1`), and `ui_coffee_use` covers any other.
## After the reveal a machine with a `_reveal` line says that one: S1's coffee is warm at last (docs/STORY.md section 3.2). While the hack
## act runs a machine with a `_hack` line says that one instead (1.4.0: S1's coffee has gone cold again, and the machine wants a password).
func _drink_coffee() -> void:
	Profile.set_rest(overworld.room.id, overworld.tile.x, overworld.tile.y, overworld.facing)
	Profile.heal_full()
	Save.autosave()
	var own := "ui_coffee_use_" + overworld.room.id.to_lower()
	if HackAct.running() and Loc.has(own + "_hack"):
		own += "_hack"
	elif Profile.has_flag(Ending.FLAG_REVEAL) and Loc.has(own + "_reveal"):
		own += "_reveal"
	await Dialogue.say([own if Loc.has(own) else "ui_coffee_use"], {"tile_row": overworld.interact_tile_row})
