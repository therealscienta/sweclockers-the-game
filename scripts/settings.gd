# res://scripts/settings.gd
class_name Settings
extends RefCounted
## The player's settings (S11, docs/GDD-tech.md section 20): music volume, sound-effect volume and fullscreen. They have
## their own file, `user://settings.cfg`, and not the save: a new game deletes the save, and how loud the music is belongs
## to the player and not to the game. Nothing here is a node. `Main` loads and applies them once; the settings screen
## changes them through the setters, which apply and store each change at once.
##
## Volume is a step from 0 to SET_VOLUME_STEPS. With the audio manager (S10, the autoload `Audio`) a step is
## `Audio.set_volume(bus, step / steps)`, and `Audio` keeps the two volumes itself (`user://audio.cfg`), so this file then
## holds only fullscreen. A build without it sets the buses named `Music` and `SFX` directly: the top step is 0 dB, 0
## mutes, the steps between are linear in amplitude, a bus that does not exist yet is skipped and gets its step the moment
## it appears (`AudioServer.bus_layout_changed`), and the steps are kept in this file. `Audio` is reached by name at run
## time, so this file compiles with or without it.

const MUSIC_BUS := &"Music"
const SFX_BUS := &"SFX"
const PATH := "user://settings.cfg"
## Headless runs (the checks) get their own file, so they never touch a player's settings.
const HEADLESS_PATH := "user://settings_headless.cfg"
const SECTION_AUDIO := "audio"
const SECTION_DISPLAY := "display"

static var path := ""
## The slider steps the screen shows (`Audio`'s volumes in steps when it exists).
static var music := -1
static var sfx := -1
## What the player asked for. The window can differ (Esc leaves browser fullscreen): `is_fullscreen()` asks the window.
static var fullscreen := false

static var _bound := false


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
	music = Game.const_int("SET_VOLUME_DEFAULT")
	sfx = Game.const_int("SET_VOLUME_DEFAULT")
	fullscreen = false
	var file := ConfigFile.new()
	if file.load(config_path()) == OK:
		music = _step(file.get_value(SECTION_AUDIO, "music", music), music)
		sfx = _step(file.get_value(SECTION_AUDIO, "sfx", sfx), sfx)
		var wanted: Variant = file.get_value(SECTION_DISPLAY, "fullscreen", false)
		fullscreen = wanted is bool and wanted
	var manager := audio()
	if manager != null:  # its own volumes win: it loaded them from its file
		music = _to_step(manager.get_volume(MUSIC_BUS))
		sfx = _to_step(manager.get_volume(SFX_BUS))


static func save_settings() -> bool:
	var file := ConfigFile.new()
	if audio() == null:
		file.set_value(SECTION_AUDIO, "music", music)
		file.set_value(SECTION_AUDIO, "sfx", sfx)
	file.set_value(SECTION_DISPLAY, "fullscreen", fullscreen)
	var err := file.save(config_path())
	if err != OK:
		push_warning("Cannot write %s (error %d)" % [config_path(), err])
	return err == OK


## Puts the stored settings to work: the volume of the two buses and the window mode.
static func apply() -> void:
	apply_audio()
	apply_fullscreen()


static func apply_audio() -> void:
	if audio() != null:
		return  # the audio manager applies its own volumes
	if not _bound:
		_bound = true
		AudioServer.bus_layout_changed.connect(apply_audio)
	_set_bus(MUSIC_BUS, music)
	_set_bus(SFX_BUS, sfx)


## Windowed or fullscreen. In a browser the request only works right after a key press or click (the toggle in the
## settings is one, and so is the first key of the title screen).
static func apply_fullscreen() -> void:
	var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != want:
		DisplayServer.window_set_mode(want)


static func set_music(step: int) -> void:
	music = clampi(step, 0, steps())
	_push(MUSIC_BUS, music)
	save_settings()


static func set_sfx(step: int) -> void:
	sfx = clampi(step, 0, steps())
	_push(SFX_BUS, sfx)
	save_settings()


static func set_fullscreen(on: bool) -> void:
	fullscreen = on
	apply_fullscreen()
	save_settings()


## Whether the window is fullscreen right now. A headless run has no window, so it answers with the request.
static func is_fullscreen() -> bool:
	if DisplayServer.get_name() == "headless":
		return fullscreen
	var mode := DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


## The volume in dB of a step: amplitude step / SET_VOLUME_STEPS, so the top step is 0 dB. Step 0 is -INF, and the bus
## is muted as well.
static func volume_db(step: int) -> float:
	return linear_to_db(clampf(float(step) / float(steps()), 0.0, 1.0))


## One volume to where it sounds: the audio manager, or the bus.
static func _push(bus: StringName, step: int) -> void:
	var manager := audio()
	if manager == null:
		apply_audio()
	else:
		manager.set_volume(bus, float(step) / float(steps()))


static func _to_step(volume: float) -> int:
	return clampi(roundi(volume * steps()), 0, steps())


static func _set_bus(bus: StringName, step: int) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index < 0 or step < 0:
		return
	AudioServer.set_bus_mute(index, step == 0)
	AudioServer.set_bus_volume_db(index, volume_db(maxi(step, 1)))


static func _step(value: Variant, fallback: int) -> int:
	if value is int or value is float:
		return clampi(int(value), 0, steps())
	return fallback
