# res://scripts/settings.gd
class_name Settings
extends RefCounted
## The player's settings (S11, docs/GDD-tech.md section 20): music volume, sound-effect volume and fullscreen. They have
## their own file, `user://settings.cfg`, and not the save: a new game deletes the save, and how loud the music is belongs
## to the player and not to the game. Nothing here is a node. `Main` loads and applies them once; the settings screen
## changes them through the setters, which apply and store each change at once.
##
## Screen shake (the juice pass, M6) is one more setting of the same file, `[display] shake`: on by default, and `Shake.enabled`
## holds it for every mode.
##
## Volume is a step from 0 to SET_VOLUME_STEPS and it is the audio manager's (S10, the autoload `Audio`): a step is
## `Audio.set_volume(bus, step / steps)`, `Audio` keeps the two volumes (`user://audio.cfg`) and puts them on the buses
## `Music` and `SFX`, and this file holds only fullscreen. `Audio` is reached by name at run time, so this file compiles in
## a `--script` check, before the autoloads exist; with none the steps are only remembered, from the top one.

const MUSIC_BUS := &"Music"
const SFX_BUS := &"SFX"
const PATH := "user://settings.cfg"
## Headless runs (the checks) get their own file, so they never touch a player's settings.
const HEADLESS_PATH := "user://settings_headless.cfg"
const SECTION_DISPLAY := "display"

static var path := ""
## The slider steps the screen shows (`Audio`'s volumes in steps).
static var music := -1
static var sfx := -1
## What the player asked for. The window can differ (Esc leaves browser fullscreen): `is_fullscreen()` asks the window.
static var fullscreen := false


static func steps() -> int:
	return maxi(Game.const_int("SET_VOLUME_STEPS"), 1)


## The audio manager (S10) when this build has one.
static func audio() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("Audio") if tree != null else null


static func config_path() -> String:
	if path.is_empty():
		path = HEADLESS_PATH if DisplayServer.get_name() == "headless" else PATH
	return path


## Reads the file; a missing, unreadable or hand-edited one falls back to the defaults, key by key.
static func load_settings() -> void:
	music = steps()
	sfx = steps()
	fullscreen = false
	Shake.enabled = true
	var file := ConfigFile.new()
	if file.load(config_path()) == OK:
		var wanted: Variant = file.get_value(SECTION_DISPLAY, "fullscreen", false)
		fullscreen = wanted is bool and wanted
		var shaking: Variant = file.get_value(SECTION_DISPLAY, "shake", true)
		Shake.enabled = shaking if shaking is bool else true
	var manager := audio()
	if manager != null:  # the volumes are its: it loaded them from its file
		music = _to_step(manager.get_volume(MUSIC_BUS))
		sfx = _to_step(manager.get_volume(SFX_BUS))


static func save_settings() -> bool:
	var file := ConfigFile.new()
	file.set_value(SECTION_DISPLAY, "fullscreen", fullscreen)
	file.set_value(SECTION_DISPLAY, "shake", Shake.enabled)
	var err := file.save(config_path())
	if err != OK:
		push_warning("Cannot write %s (error %d)" % [config_path(), err])
	return err == OK


## Puts the stored settings to work: the window mode (the audio manager applies its own volumes).
static func apply() -> void:
	apply_fullscreen()


## Windowed or fullscreen. In a browser the request only works right after a key press or click (the toggle in the
## settings is one, and so is the first key of the title screen).
static func apply_fullscreen() -> void:
	if Game.touch:
		return  # the page around the game goes fullscreen as a whole, so that its touch pad stays on screen
	var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != want:
		DisplayServer.window_set_mode(want)


static func set_music(step: int) -> void:
	music = clampi(step, 0, steps())
	_push(MUSIC_BUS, music)


static func set_sfx(step: int) -> void:
	sfx = clampi(step, 0, steps())
	_push(SFX_BUS, sfx)


static func set_fullscreen(on: bool) -> void:
	fullscreen = on
	apply_fullscreen()
	save_settings()


## Screen shake on or off, stored at once.
static func set_shake(on: bool) -> void:
	Shake.enabled = on
	save_settings()


## Whether the window is fullscreen right now. A headless run has no window, so it answers with the request.
static func is_fullscreen() -> bool:
	if DisplayServer.get_name() == "headless":
		return fullscreen
	var mode := DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


## One volume to where it sounds: the audio manager.
static func _push(bus: StringName, step: int) -> void:
	var manager := audio()
	if manager != null:
		manager.set_volume(bus, float(step) / float(steps()))


static func _to_step(volume: float) -> int:
	return clampi(roundi(volume * steps()), 0, steps())
