# res://scripts/menus.gd
class_name Menus
extends Node
## The title screen, the pause menu, the settings and the About screen (S11, docs/GDD-tech.md section 20), and the flow
## between them and a running game. `Main` adds it before the `Session` (which stays `Main`'s last child) and calls
## `begin`. It owns no game state: a game starts and ends through `Session`, and a click on Continue is `Session.continue_game()`.
##
## At boot the title comes first (`Main` skips it when asked to start at once). Continue loads the autosave and puts the
## player back on their tile; Nytt spel asks first when a save exists, and a save that cannot be read is reported and
## replaced by a new game. In a game, `Game` pauses the tree on btn_pause and this opens the pause menu from
## `Game.pause_changed`: Fortsätt, Uppdrag (the quest log, S14), Karta (the map screen, V7), Inställningar and, when it is safe,
## Till titelskärmen, which saves, fades out and asks `Main` to start over (`to_title_requested`). The map also opens on `btn_map`.
##
## The title and its screens run with `Profile.in_game` false (the Konami cheat and the autosave rely on that), and the
## overworld stays locked until a game has started.

## A game began from the title: `&"new"` or `&"continue"`.
signal started(kind: StringName)
## The player chose Till titelskärmen and the screen is covered: `Main` reloads itself.
signal to_title_requested
## A cursor moved or a row was picked in any of the screens (`menu_move` and `menu_select` of S10's `Audio` play from these two).
signal moved
signal picked

## Frames the pause lasts after the key that ends it (see `_resume`).
const RESUME_FRAMES := 2
## A screen that must not be paused over (the ending, S14) is in this group while it is open.
const NO_PAUSE_GROUP := &"no_pause"

## Set by `Main` before it starts over: the next title fades in from the ink the last game faded out to.
static var arrive_covered := false

var title: TitleScreen
var pause_menu: PauseMenu
var settings: SettingsScreen
var about: AboutScreen
## The quest log (S14): `Main` sets `quests` before `begin`, and the log screen and the pause menu's Uppdrag row follow.
var quests: Quests
var quest_screen: QuestScreen
## The map screen (V7, docs/GDD-tech.md section 29).
var map_screen: MapScreen
## Where the quest log points on the map, `{house, text}` or empty: set by whoever knows (`Main`), read each time the map opens.
var map_target: Callable = func() -> Dictionary: return {}

var _overworld: Overworld
var _session: Session
var _fade: Fade
var _busy := false
## btn_map paused the game to open the map, so `_on_pause_changed` shows the map and not the pause menu.
var _map_pending := false


## `show_title` false starts at once (the game is already running when this is called).
func begin(world: Overworld, session: Session, fade: Fade, show_title: bool) -> void:
	_overworld = world
	_session = session
	_fade = fade
	title = _add(TitleScreen.new(), "Title") as TitleScreen
	pause_menu = _add(PauseMenu.new(), "PauseMenu") as PauseMenu
	settings = _add(SettingsScreen.new(), "Settings") as SettingsScreen
	about = _add(AboutScreen.new(), "About") as AboutScreen
	if quests != null:
		quest_screen = _add(QuestScreen.new(), "QuestLog") as QuestScreen
		quest_screen.quests = quests
	map_screen = _add(MapScreen.new(), "Map") as MapScreen
	title.chosen.connect(_on_title_chosen)
	pause_menu.chosen.connect(_on_pause_chosen)
	Game.pause_changed.connect(_on_pause_changed)
	moved.connect(func() -> void: _sound(&"menu_move"))
	picked.connect(func() -> void: _sound(&"menu_select"))
	settings.volume_changed.connect(func(bus: StringName, _step: int) -> void:
		if bus == Settings.SFX_BUS:
			_sound(&"menu_move"))  # the player hears the new level
	var lists: Array[MenuList] = [title.menu, pause_menu.menu, settings.list, settings.controls_list, about.list]
	if quest_screen != null:
		lists.append_array([quest_screen.list, quest_screen.back] as Array[MenuList])
	for list: MenuList in lists:
		list.moved.connect(moved.emit)
		list.activated.connect(func(_i: int) -> void: picked.emit())
	map_screen.moved.connect(moved.emit)
	map_screen.closed.connect(_on_map_closed)
	for box: PromptBox in [title.box, pause_menu.box]:
		box.moved.connect(moved.emit)
		box.answered.connect(func(_i: int) -> void: picked.emit())
	if show_title:
		_overworld.locked = true
		_music(&"title")
		var old_save := Save.inspect() == Save.Problem.OLDER  # an older save cannot be continued: no Fortsätt row, a notice instead
		title.show_title(Save.has_save() and not old_save, old_save)
		if arrive_covered:
			arrive_covered = false
			_fade.cover()
			_fade.fade_in()


func _exit_tree() -> void:
	if Game.pause_changed.is_connected(_on_pause_changed):
		Game.pause_changed.disconnect(_on_pause_changed)


## True while a screen of this node is up (the title, the settings, the About screen, the quest log, the map or the pause menu).
func is_open() -> bool:
	return title.is_open or pause_menu.is_open or settings.is_open or about.is_open or map_screen.is_open or (quest_screen != null and quest_screen.is_open)


# ---- the title ----

func _on_title_chosen(action: StringName) -> void:
	if _busy:
		return
	_busy = true
	title.suspend()
	match action:
		&"continue":
			await _continue()
		&"new":
			await _new_game()
		&"settings":
			await _over_title(settings)
		&"about":
			await _over_title(about)
	_busy = false


func _over_title(screen: MenuScreen) -> void:
	screen.open()
	await screen.closed
	title.resume()


## Loads the autosave under the fade. A save that cannot be read stays on the title with the notice, then a new game starts.
func _continue() -> void:
	await _fade.fade_out()
	if _session.continue_game():
		await _begin_game(&"continue")
		return
	await _fade.fade_in()
	await title.notice(Loc.text("ui_save_corrupt"))
	await _fade.fade_out()
	_session.new_game()
	await _begin_game(&"new")


func _new_game() -> void:
	var asks_first := Save.has_save() and Save.inspect() != Save.Problem.OLDER  # the notice has told an older save's owner already
	if asks_first and not await title.confirm(Loc.text("ui_new_confirm")):
		title.resume()
		return
	await get_tree().process_frame  # after the pick's own sound, which `new_game` cuts
	_sound(&"new_game")
	await _fade.fade_out()
	_session.new_game()
	await _begin_game(&"new")


## The game is running under the ink: close the title, fade in, and hand the overworld over.
func _begin_game(kind: StringName) -> void:
	title.close()
	var director := get_parent().get_node_or_null("AudioDirector")  # S10: the area's music takes over from the title's
	if director != null and director.has_method(&"refresh"):
		director.call(&"refresh")
	await _fade.fade_in()
	_overworld.locked = false
	started.emit(kind)


# ---- the pause menu ----

func _on_pause_changed(is_paused: bool) -> void:
	if not is_paused:
		pause_menu.close()
		settings.close()
		about.close()
		map_screen.close()
		if quest_screen != null:
			quest_screen.close()
		return
	if not Profile.in_game or _busy or title.is_open or get_tree().get_first_node_in_group(NO_PAUSE_GROUP) != null:
		Game.set_paused(false)  # nothing to pause on the title, while a game starts or ends, or in the ending (S14)
		return
	if _map_pending:  # btn_map paused the game for the map: no pause menu under it
		_map_pending = false
		_show_map()
		return
	var can_leave := not EncounterManager.running and not Dialogue.active  # only the way to the title cuts a coroutine off
	pause_menu.show_pause(can_leave, quest_screen != null, _map_allowed())  # reading the log leaves nothing, so it is there during a dialogue too


func _on_pause_chosen(action: StringName) -> void:
	match action:
		&"resume":
			await _resume()
		&"quests":
			pause_menu.suspend()
			quest_screen.open()
			await quest_screen.closed
			pause_menu.resume()
		&"map":
			pause_menu.suspend()
			_show_map()
			await map_screen.closed
			pause_menu.resume()
		&"settings":
			pause_menu.suspend()
			settings.open()
			await settings.closed
			pause_menu.resume()
		&"title":
			if await pause_menu.confirm_leave():
				await _leave_to_title()


# ---- the map ----

## btn_map opens the map from the overworld: the game is paused first, so the world stands still under it, and the map takes the place
## of the pause menu. The press that closes the map is read by the map itself (`MapScreen`), before this node sees it.
func _input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"btn_map") or not _map_key_allowed():
		return
	_map_pending = true
	get_viewport().set_input_as_handled()
	Game.set_paused(true)
	_map_pending = false  # still set when the pause was refused (a game that is starting or ending): nothing opens
	if map_screen.is_open:
		picked.emit()  # the menu sound, as when the row opens it


## True when the player is free on the overworld: no dialogue, encounter, chase or door fade, and no screen of its own (the bag, a market) on top.
func _map_allowed() -> bool:
	return (Profile.in_game and not EncounterManager.running and not Dialogue.active and not _overworld.chasing
			and not _overworld.locked and not _overworld.is_fading() and _overworld.room != null)


func _map_key_allowed() -> bool:
	return (_map_allowed() and not _busy and not get_tree().paused and not is_open()
			and get_tree().get_first_node_in_group(&"modal_screen") == null
			and get_tree().get_first_node_in_group(NO_PAUSE_GROUP) == null)


## The map was closed. Opened by the key it stood alone on a paused game, which resumes; opened from the pause menu it hands back to it.
func _on_map_closed() -> void:
	if get_tree().paused and not pause_menu.is_open:
		_resume()


func _show_map() -> void:
	var target: Dictionary = map_target.call()
	map_screen.show_map(_overworld.room_of(RoomData.WORLD), _overworld.room, _overworld.tile, String(target.get("house", "")), String(target.get("text", "")))


## The pause ends a few frames after the key: the press that picked Fortsätt (or cancelled) must not also be read by the
## game that wakes up (the overworld polls btn_a, the bag btn_b), and polling code sees a press for the whole frame it came in.
func _resume() -> void:
	pause_menu.suspend()
	for i in RESUME_FRAMES:
		await get_tree().process_frame
		await get_tree().physics_frame
	Game.set_paused(false)


## To the title without the question, for a screen that asked its own (the ending, S14): saves, fades out and asks `Main`
## to start over, as the pause menu's Till titelskärmen does.
func leave_to_title() -> void:
	if not _busy:
		await _leave_to_title()


func _leave_to_title() -> void:
	_busy = true
	pause_menu.suspend()
	_overworld.locked = true
	Save.write(true)  # the latest state on disk, so "from the latest autosave" is also the latest
	Game.set_paused(false)
	await _fade.fade_out()
	to_title_requested.emit()


## S10's audio manager, when this build has it (reached by name: this file compiles without it).
func _sound(id: StringName) -> void:
	var audio := Settings.audio()
	if audio != null:
		audio.sfx(id)


func _music(id: StringName) -> void:
	var audio := Settings.audio()
	if audio != null:
		audio.play_music(id)


func _add(screen: MenuScreen, node_name: String) -> MenuScreen:
	screen.name = node_name
	add_child(screen)
	return screen
