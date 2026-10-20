# res://scripts/ending.gd
class_name Ending
extends Node
## The ending sequence (S14, docs/GDD-tech.md section 21): what happens when the Stortrollet (boss stage B4) is beaten.
## The title card "Sajten är räddad!", six epilogue boxes, the credits, the statistics with a verdict for the rank and a last
## question: keep exploring Sajten or go to the title. The screen does the showing (`EndingScreen`); this node decides when
## it starts, what the numbers are and what the answer does.
##
## Like `Trade`, `Community` and `Quests` it is a listener: the overworld and the stage know nothing of it. It starts from
## two places. `EncounterManager.resolved` for a cleared B4 starts it while the screen is still covered by the fade, so the
## overworld never shows in between. `Save.loaded` starts it for a game whose save holds boss 4 but not the flag
## `ending_done` (the player quit during the ending, or the save is from before this existed). The flag is set when the
## statistics are reached, so a replayed B4 or a later load does not play it again.
##
## While it runs the overworld stays locked (every frame, since `EncounterManager` unlocks it when it hands back), the
## toasts of the quest log are dropped and the pause menu does not open (the screen is in the group `no_pause`).

## The ending begins.
signal started
## The player answered the last question: `&"roam"` or `&"title"`.
signal finished(choice: StringName)

const FLAG_DONE := "ending_done"
const FINAL_STAGE := "B4"
const FINAL_BOSS := 4
const MUSIC := &"hub"
## Frames to let a loaded game settle (the title closing, the session starting) before the load-path ending starts.
const SETTLE_FRAMES := 3

var screen: EndingScreen
var running := false
## How many times the sequence started in this run, and what the player last chose.
var plays := 0
var choice: StringName = &""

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


func _on_resolved(plan: Dictionary, _result: Dictionary, rewards: Dictionary) -> void:
	if running or Profile.has_flag(FLAG_DONE):
		return
	if plan.get("kind") == "boss" and String(plan.get("stage_id", "")) == FINAL_STAGE and rewards.get("outcome") == "clear":
		play()


func _on_loaded() -> void:
	for i in SETTLE_FRAMES:
		await get_tree().process_frame
	if not running and Profile.in_game and pending():
		play()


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
	await screen.show_title_card()
	for i in 6:
		await screen.show_epilogue(i, Loc.text("ending_epilogue_%d" % (i + 1)))
	await screen.show_credits()
	Profile.set_flag(FLAG_DONE)  # the credits have been seen: a quit from here on does not repeat the ending
	Save.autosave()
	await screen.show_stats(numbers())
	choice = await screen.choose_end()
	finished.emit(choice)
	if choice == &"title":
		await _menus.leave_to_title()  # fades out and asks Main to start over; `running` stays true until then
		return
	await _fade.fade_out()
	screen.close()
	if _toast != null:
		_toast.clear()
	_resume_area_music()
	await _fade.fade_in()
	running = false
	_world.locked = false


## The finished lines of the statistics screen, keyed time, rank, likes, points, collect, cheat (only when the Konami cheat
## was used) and verdict.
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
