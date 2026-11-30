# res://scripts/ending.gd
class_name Ending
extends Node
## The ending sequence (S14, docs/GDD-tech.md section 21): what happens when the Stortrollet (boss stage B4) is beaten.
## The reveal of twist A (Stortrollet is Stammisen's second account: the beaten troll pulls off his troll face, Stammisen is
## under it, and the player answers him in a tone), the title card
## "Sajten är räddad!", seven epilogue boxes, the credits that break up into the cliffhanger (Sajten is hacked by fake
## moderators; "Fortsättning följer...", the act is 1.4.0's), the statistics with a verdict for the rank and a last question:
## keep exploring Sajten or go to the title. The screen does the showing (`EndingScreen`); this node decides when it starts,
## what is said, what the numbers are and what the answer does.
##
## 1.4.0 (docs/GDD-tech.md section 37): with the hack act wired (`act`), "Fortsättning följer..." goes on into the act (`HackAct`) instead
## of the statistics, and boss 5's first clear plays the finale (`play_finale`): the Moderator restores the site on the night street with
## Grindvakten and Swec-gubben, the title card "Sajten är tillbaka!", the finale's epilogue, the credits whole, then the statistics and the
## last question that the ending had. A load picks up whichever of the four is owed: the ending, the reveal, the act, the finale.
##
## Like `Trade`, `Community` and `Quests` it is a listener: the overworld and the stage know nothing of it. It starts from
## two places. `EncounterManager.resolved` for a cleared B4 starts it while the screen is still covered by the fade, so the
## overworld never shows in between. `Save.loaded` starts it for a game whose save holds boss 4 but not the flag
## `ending_done` (the player quit during the ending, or the save is from before this existed). The flag is set when the
## statistics are reached, so a replayed B4 or a later load does not play it again; an ending resumed after the reveal was
## answered (`reveal_seen`) starts at the title card, so the answer is never asked twice. A save that saw the ending before the reveal
## existed (1.2 and older: `ending_done` without `reveal_seen`) gets the reveal and the cliffhanger alone when it is loaded
## (`play_reveal`).
##
## While it runs the overworld stays locked (every frame, since `EncounterManager` unlocks it when it hands back), the
## toasts of the quest log are dropped and the pause menu does not open (the screen is in the group `no_pause`).

## The ending begins.
signal started
## The player answered the last question: `&"roam"` or `&"title"`.
signal finished(choice: StringName)

const FLAG_DONE := "ending_done"
## Set when the reveal has been answered; the tone of the answer is the flag `reveal_tone_<tone>` (post-game lines may read it).
const FLAG_REVEAL := "reveal_seen"
const FLAG_TONE := "reveal_tone_"
## Set when the cliffhanger has been seen (post-game lines read it).
const FLAG_HACK := "hack_teased"
const FINAL_STAGE := "B4"
const FINAL_BOSS := 4
const MUSIC := &"hub"
## Frames to let a loaded game settle (the title closing, the session starting) before the load-path ending starts.
const SETTLE_FRAMES := 3
## The reveal (twist A), step by step: the text key ("" for a step with no text), who speaks it ("" is the narrator) and what
## happens first: "beat" (a pause with no text), "unmask" (the troll face comes off, `EndingScreen.unmask`) or "moderator" (he
## walks in).
const REVEAL: Array[Array] = [
	["", "", "beat"],
	["ending_reveal_quiet", "", ""],
	["ending_reveal_ok", "troll", ""],
	["", "", "unmask"],
	["", "", "beat"],
	["ending_reveal_chair", "", ""],
	["ending_reveal_hello", "stammisen", ""],
	["", "", "beat"],
	["ending_reveal_mod", "moderator", "moderator"],
	["ending_reveal_why_1", "stammisen", ""],
	["ending_reveal_why_2", "stammisen", ""],
	["ending_reveal_why_3", "stammisen", ""],
	["ending_reveal_why_4", "stammisen", ""],
	["ending_reveal_why_5", "stammisen", ""],
]
## The answer to Stammisen in each tone, the game's last choice (none of them fails).
const REVEAL_TONES: Dictionary[StringName, Array] = {
	&"saklig": [["ending_reveal_saklig_1", "player"], ["ending_reveal_saklig_2", "moderator"], ["ending_reveal_saklig_3", "stammisen"]],
	&"syrlig": [["ending_reveal_syrlig_1", "player"], ["ending_reveal_syrlig_2", "stammisen"]],
	&"snall": [["ending_reveal_snall_1", "player"], ["ending_reveal_snall_2", "stammisen"], ["ending_reveal_snall_3", "player"], ["ending_reveal_snall_4", "stammisen"]],
}
## After any tone: the verdict, the Moderator's word to the player he once chased from Stortrollet's door, and Stammisen's
## last line.
const REVEAL_END: Array[Array] = [
	["ending_reveal_verdict", "moderator"], ["ending_reveal_mod_cleared", "moderator"], ["ending_reveal_bye", "stammisen"],
]
## The finale's restore (1.4.0), in REVEAL's shape: the Moderator walks in, everyone changes their password, Grindvakten owns up, the
## site is the members' again.
const RESTORE: Array[Array] = [
	["", "", "beat"],
	["hack_finale_1", "", ""],
	["", "", "moderator"],
	["hack_finale_2", "moderator", ""],
	["hack_finale_3", "moderator", ""],
	["hack_finale_4", "grindvakten", ""],
	["hack_finale_5", "moderator", ""],
	["hack_finale_6", "grindvakten", ""],
	["hack_finale_7", "moderator", ""],
	["hack_finale_8", "moderator", ""],
]
const FINALE_TITLE := "hack_finale_title"
const FINALE_EPILOGUE := "hack_epilogue"
## The name on the tab for each speaker of the reveal and the restore.
const SPEAKERS: Dictionary[String, String] = {
	"troll": "boss_name_troll", "stammisen": "npc_hub_stammisen_name", "moderator": "mod_name", "player": "ui_player_name",
	"grindvakten": "npc_grafikkort_grind_name",
}

var screen: EndingScreen
var running := false
## How many times the sequence started in this run, and what the player last chose.
var plays := 0
var choice: StringName = &""
## How many times the reveal alone played (for a save that saw the ending before it existed), and the tone of the last answer.
var reveals := 0
var reveal_tone: StringName = &""
## The act after the credits (1.4.0); null leaves the ending as 1.3 had it, statistics after the cliffhanger. `Main` sets it.
var act: HackAct
## How many times the finale started in this run.
var finales := 0

var _world: Overworld
var _quests: Quests
var _toast: QuestToast
var _menus: Menus
var _fade: Fade


func _init() -> void:
	process_priority = -100  # before the overworld, so its lock is on before it reads the keys


func begin(world: Overworld, quests: Quests, toast: QuestToast, menus: Menus, fade: Fade) -> void:
	_world = world
	_quests = quests
	_toast = toast
	_menus = menus
	_fade = fade
	screen = EndingScreen.new()
	screen.name = "EndingScreen"
	add_child(screen)
	EncounterManager.resolved.connect(_on_resolved)
	Save.loaded.connect(_on_loaded)


func _exit_tree() -> void:
	if EncounterManager.resolved.is_connected(_on_resolved):
		EncounterManager.resolved.disconnect(_on_resolved)
	if Save.loaded.is_connected(_on_loaded):
		Save.loaded.disconnect(_on_loaded)


func _process(_delta: float) -> void:
	if running and _world != null:
		_world.locked = true


## True while there is an ending the player has yet to see: boss 4 is down and the flag is not set.
func pending() -> bool:
	return Profile.has_boss(FINAL_BOSS) and not Profile.has_flag(FLAG_DONE)


## True for a save that saw the ending before the reveal was in it: the reveal is owed on its own.
func reveal_pending() -> bool:
	return Profile.has_boss(FINAL_BOSS) and Profile.has_flag(FLAG_DONE) and not Profile.has_flag(FLAG_REVEAL)


func _on_resolved(plan: Dictionary, _result: Dictionary, rewards: Dictionary) -> void:
	if running or plan.get("kind") != "boss" or rewards.get("outcome") != "clear":
		return
	var stage := String(plan.get("stage_id", ""))
	if stage == FINAL_STAGE and not Profile.has_flag(FLAG_DONE):
		play()
	elif act != null and stage == HackAct.FINAL_STAGE and not Profile.has_flag(HackAct.FLAG_DONE):
		play_finale()  # not `finale_owed()`: Session records the boss after this listener has run


func _on_loaded() -> void:
	for i in SETTLE_FRAMES:
		await get_tree().process_frame
	if running or not Profile.in_game:
		return
	if pending():
		play()
	elif reveal_pending():
		play_reveal()
	elif act != null and act.owed():
		act.start_from_load()
	elif act != null and act.finale_owed():
		play_finale()


## Plays the whole sequence. Returns when the player has answered the last question (for `&"title"` the scene is about to
## start over by then).
func play() -> void:
	if running:
		return
	running = true
	plays += 1
	_world.locked = true
	if _toast != null:
		_toast.clear()
	screen.open()
	started.emit()
	await get_tree().process_frame  # the audio director returns to the area's tune at the end of this frame; the ending's comes after
	_music()
	if not Profile.has_flag(FLAG_REVEAL):  # an ending picked up after a quit past the answer goes on at the title card
		await _reveal()
	await screen.show_title_card()
	var boxes := Loc.series("ending_epilogue")
	for i in boxes.size():
		await screen.show_epilogue(i, Loc.text(boxes[i]))
	await screen.show_credits(true)
	await _cliffhanger()
	Profile.set_flag(FLAG_DONE)  # the credits have been seen: a quit from here on does not repeat the ending
	Save.autosave()
	if act != null:  # 1.4.0: the story goes on, and the statistics wait for the finale
		await _into_act()
		return
	await _stats_and_choice()


## The statistics under the hub's tune and the last question; `&"title"` leaves for the title, `&"roam"` goes back to the overworld.
func _stats_and_choice() -> void:
	_music()  # the hub's tune again, under the statistics
	await screen.show_stats(numbers())
	choice = await screen.choose_end()
	finished.emit(choice)
	if choice == &"title":
		await _menus.leave_to_title()  # fades out and asks Main to start over; `running` stays true until then
		return
	await _back_to_world()


## The finale of the hack act (1.4.0): boss 5's first clear, while the screen is still covered. The restore, the title card "Sajten är
## tillbaka!", the finale's epilogue over the skyline, the credits whole, `hack_done`, then the statistics and the last question.
func play_finale() -> void:
	if running:
		return
	running = true
	finales += 1
	_world.locked = true
	if _toast != null:
		_toast.clear()
	screen.open()
	started.emit()
	await get_tree().process_frame  # the audio director returns to the area's tune at the end of this frame; the finale's comes after
	_music()
	await _restore()
	await screen.show_title_card(FINALE_TITLE)
	var boxes := Loc.series(FINALE_EPILOGUE)
	for i in boxes.size():
		await screen.show_epilogue(i, Loc.text(toned(boxes[i])))
	await screen.show_credits()
	Profile.set_flag(HackAct.FLAG_DONE)  # a quit from here on does not repeat the finale
	Save.autosave()
	_world.refresh_objects()  # behind the screen: Grindvakten back at his post, the Moderator out from behind the sofa
	await _stats_and_choice()


## `key` in the tone the player answered Stammisen in at the reveal (`<key>_<tone>`, 1.4.0: the finale's epilogue box about him),
## or `key` itself when it has no line for that tone or no tone was answered.
static func toned(key: String) -> String:
	for tone: StringName in REVEAL_TONES:
		if Profile.has_flag(FLAG_TONE + String(tone)) and Loc.has(key + "_" + String(tone)):
			return key + "_" + String(tone)
	return key


## The reveal and the cliffhanger alone, for a save that saw the ending before they existed: then back to the overworld, as after
## the ending.
func play_reveal() -> void:
	if running:
		return
	running = true
	reveals += 1
	_world.locked = true
	if _toast != null:
		_toast.clear()
	screen.open()
	await get_tree().process_frame
	_music()
	await _reveal()
	await _cliffhanger()
	if act != null:
		await _into_act()
		return
	await _back_to_world()


func _back_to_world() -> void:
	await _fade.fade_out()
	screen.close()
	if _toast != null:
		_toast.clear()
	_resume_area_music()
	await _fade.fade_in()
	running = false
	_world.locked = false


## From the cliffhanger into the act: the player wakes in S1 while the screen is covered, the area's tune, then the wake's boxes once the
## overworld is the player's.
func _into_act() -> void:
	await _fade.fade_out()
	screen.close()
	if _toast != null:
		_toast.clear()
	act.enter()
	_resume_area_music()
	await _fade.fade_in()
	running = false
	_world.locked = false
	await act.wake()


## The restore of the finale: the night street, Swec-gubben and Grindvakten, the Moderator walks in, and they talk.
func _restore() -> void:
	screen.show_restore()
	for line: Array in RESTORE:
		match String(line[2]):
			"beat":
				await screen.beat()
			"moderator":
				screen.enter(&"moderator")
		if not String(line[0]).is_empty():
			await screen.say(Loc.text(line[0]), _speaker(line[1]))


## Twist A, before the title card: the beaten Stortrollet pulls off his troll face and Stammisen is under it, the Moderator
## names the crime, he tells why, and the player answers in a tone. Sets `reveal_seen` and the tone's flag (and clears the other
## two, so a save holds one answer), and saves.
func _reveal() -> void:
	screen.show_reveal()
	for line: Array in REVEAL:
		match String(line[2]):
			"beat":
				await screen.beat()
			"unmask":
				await screen.unmask()
			"moderator":
				screen.enter(&"moderator")
		if not String(line[0]).is_empty():
			await screen.say(Loc.text(line[0]), _speaker(line[1]))
	var labels: Array[String] = []
	for key in Dialogue.TONE_KEYS:
		labels.append(Loc.text(key))
	var index := await screen.ask(Loc.text("ui_tone_prompt"), _speaker("player"), labels)
	reveal_tone = Dialogue.TONES[clampi(index, 0, Dialogue.TONES.size() - 1)]
	for line: Array in REVEAL_TONES[reveal_tone] + REVEAL_END:
		await screen.say(Loc.text(line[0]), _speaker(line[1]))
	for tone: StringName in REVEAL_TONES:
		Profile.set_flag(FLAG_TONE + String(tone), tone == reveal_tone)
	Profile.set_flag(FLAG_REVEAL)
	Save.autosave()


## The hack (twist E, continued in 1.4.0) after the broken credits: the music cuts to a modem's burst, the notice, "Fortsättning
## följer...". Sets `hack_teased` and saves.
func _cliffhanger() -> void:
	Audio.stop_music(0.0)
	Audio.sfx(&"dialup_burst")
	await screen.show_hacked()
	await screen.show_to_be_continued()
	Profile.set_flag(FLAG_HACK)
	Save.autosave()


func _speaker(who: String) -> String:
	return Loc.text(SPEAKERS[who]) if SPEAKERS.has(who) else ""


## The finished lines of the statistics screen, keyed time, rank, likes, points, collect, fakes (the fake moderators beaten, once the
## hack act has begun), cheat (only when the Konami cheat was used) and verdict.
func numbers() -> Dictionary:
	var stats := _quests.stats() if _quests != null else {}
	var result := {
		"time": Loc.text("ending_stats_time", {"time": Quests.format_time(Profile.playtime_sec)}),
		"rank": Loc.text("ending_stats_rank", {"rank": Profile.rank_name()}),
		"likes": Loc.text("ending_stats_likes", {"likes": Profile.likes}),
		"points": Loc.text("ending_stats_points", {"points": Profile.points}),
		"collect": Loc.text("ending_stats_collect", {"count": int(stats.get("collect", 0)), "n": int(stats.get("collect_n", 0))}),
		"verdict": Loc.text("ending_rank_%d" % (Profile.rank + 1)),
	}
	if act != null and Profile.has_flag(HackAct.FLAG_ON):
		result["fakes"] = Loc.text("hack_stats_fakes", {"count": act.fakes_down(), "n": act.fakes_total()})
	if Profile.has_flag(Cheat.FLAG_KONAMI):
		result["cheat"] = Loc.text("ending_stats_cheat")
	return result


## The Sajten theme under the epilogue and the credits (the hub's loop, until S10 has a track of its own for the ending).
func _music() -> void:
	Audio.play_music(MUSIC, -1.0, true)  # the clear card's jingle plays out under the epilogue first


## Back in the overworld: the area's music again, as the audio director picks it for a room.
func _resume_area_music() -> void:
	var director := get_parent().get_node_or_null("AudioDirector")
	if director != null and director.has_method(&"refresh"):
		director.call(&"refresh")
