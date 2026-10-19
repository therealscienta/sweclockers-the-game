# res://scripts/settings.gd
class_name Settings
extends RefCounted
## The player's settings (S11, docs/GDD-tech.md section 20): music volume, sound-effect volume and fullscreen. They have
## their own file, `user://settings.cfg`, and not the save: a new game deletes the save, and how loud the music is belongs
## to the player and not to the game. Nothing here is a node. `Main` loads and applies them once; the settings screen
## changes them through the setters, which apply and store each change at once.
##
## Volume is a step from 0 to SET_VOLUME_STEPS. The top step is the bus at 0 dB, 0 mutes it, and the steps between are
## linear in amplitude. The sliders move the volume of the buses named `Music` and `SFX` (S10 creates them). A bus that
## does not exist yet is skipped, and the step is applied the moment one appears (`AudioServer.bus_layout_changed`), so
## the order in which the game and the audio manager start does not matter. Settings is the only owner of those two
## buses' volume: S10 balances levels in its players or streams, not on the buses.

const MUSIC_BUS := &"Music"
const SFX_BUS := &"SFX"
const PATH := "user://settings.cfg"
## Headless runs (the checks) get their own file, so they never touch a player's settings.
const HEADLESS_PATH := "user://settings_headless.cfg"
const SECTION_AUDIO := "audio"
const SECTION_DISPLAY := "display"

static var path := ""
static var music := -1
static var sfx := -1
## What the player asked for. The window can differ (Esc leaves browser fullscreen): `is_fullscreen()` asks the window.
static var fullscreen := false

static var _bound := false


static func steps() -> int:
	return maxi(Game.const_int("SET_VOLUME_STEPS"), 1)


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
	if file.load(config_path()) != OK:
		return
	music = _step(file.get_value(SECTION_AUDIO, "music", music), music)
	sfx = _step(file.get_value(SECTION_AUDIO, "sfx", sfx), sfx)
	var wanted: Variant = file.get_value(SECTION_DISPLAY, "fullscreen", false)
	fullscreen = wanted is bool and wanted


static func save_settings() -> bool:
	var file := ConfigFile.new()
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
	apply_audio()
	save_settings()


static func set_sfx(step: int) -> void:
	sfx = clampi(step, 0, steps())
	apply_audio()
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
