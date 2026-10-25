extends SceneTree
## Headless S11 check: the title screen, the settings, the About screen and the pause menu. Run:
##   godot --headless --fixed-fps 60 --path . --script res://tools/check_s11.gd
## Part 1 checks the data. Part 2 checks `Settings` (volume steps with and without an audio manager, the file that holds only fullscreen, a hand-edited file). Part 3 plays
## the real `Main` from the title with real key presses: the prompt, the menu, the settings and the About screen, a new game.
## Part 4 pauses (the pause menu, the settings over it, a dialogue, the question before Till titelskärmen) and leaves for the
## title, where Continue puts the player back on their tile and Nytt spel asks before it deletes. Part 5 starts from a save
## that cannot be read. The checks use their own save and settings files (user://check_s11*) and never touch the player's.
## Prints "S11 CHECK PASS" (exit 0), or every failure (exit 1).

## Sums the process delta; without --fixed-fps a headless frame is not 1/60 s.
class Clock extends Node:
	var seconds := 0.0

	func _process(delta: float) -> void:
		seconds += delta


## Stands in for S10's `Audio` autoload: the part of its surface the menus and `Settings` use, and a record of what they ask for.
## The real autoload steps aside (see `_initialize`) so that `Settings.audio()` finds only what this check puts there.
class FakeAudio extends Node:
	const BUS_MUSIC := &"Music"
	const BUS_SFX := &"SFX"
	var volumes: Dictionary = {&"Music": 1.0, &"SFX": 1.0}
	var sounds: Array[StringName] = []
	var music: StringName = &""

	func get_volume(bus: StringName) -> float:
		return float(volumes.get(bus, 1.0))

	func set_volume(bus: StringName, value: float) -> void:
		volumes[bus] = value

	func sfx(id: StringName, _pitch := 1.0) -> bool:
		sounds.append(id)
		return true

	func play_music(id: StringName, _fade := -1.0) -> void:
		music = id


const SAVE_PATH := "user://check_s11.json"
const SETTINGS_PATH := "user://check_s11.cfg"
## A real save of the v0.4.0 build (SAVE_VERSION 1), which the 1.0.0 build refuses with a notice (V6, GDD-tech section 30).
const SAVE_040 := "res://tools/fixtures/save_0.4.0.json"
## Where the stand-in audio manager starts: the music slider at step 3 and the sound effects at step 8.
const START_MUSIC := 3
const START_SFX := 8
const TEXT_KEYS: Array[String] = [
	"ui_title", "ui_title_press", "ui_menu_continue", "ui_menu_new", "ui_menu_settings", "ui_menu_about", "ui_new_confirm",
	"ui_yes", "ui_no", "ui_back", "ui_ok", "ui_save_corrupt", "ui_save_old_version", "ui_pause_title", "ui_pause_resume", "ui_pause_to_title",
	"ui_pause_quit_confirm", "ui_settings_title", "ui_settings_music", "ui_settings_sfx", "ui_settings_fullscreen", "ui_settings_shake",
	"ui_settings_on", "ui_settings_off", "ui_settings_controls", "ui_controls_move", "ui_controls_a", "ui_controls_jump",
	"ui_controls_b", "ui_controls_flee", "ui_controls_pause", "ui_about_title", "ui_about_fan", "ui_about_contest", "ui_about_parody", "ui_about_credits",
	"ui_about_engine", "ui_about_code_label", "ui_about_code_none",
]
const PARTS := 6
const WAIT := 6.0

var _failures: PackedStringArray = []
var _clock := Clock.new()
var _game: Node
var _profile: Node
var _save: Node
var _dialogue: Node
var _settings: GDScript  # Settings and the rest are loaded at run time: they name autoloads
var _menus_script: GDScript
var _title_script: GDScript
var _about_script: GDScript
var _main: Node
var _menus: Node
var _ow: Node
var _started: Array[StringName] = []
var _volumes: Array = []
var _audio: FakeAudio
var _real_audio: Node
var _parts := 0


func _initialize() -> void:
	_clock.process_mode = Node.PROCESS_MODE_ALWAYS  # the waits below also run while the game is paused
	root.add_child(_clock)
	await process_frame  # autoload _ready() has run after the first frame
	TranslationServer.set_locale("sv")
	_game = root.get_node("Game")
	_profile = root.get_node("Profile")
	_save = root.get_node("Save")
	_dialogue = root.get_node("Dialogue")
	_real_audio = root.get_node_or_null("Audio")  # S10's, when this build has it: renamed while the check runs, still in the tree
	if _real_audio != null:
		_real_audio.name = "AudioAside"
		_real_audio.set("persist", false)
		_real_audio.set("settings_path", "user://check_s11_audio.cfg")
	_settings = load("res://scripts/settings.gd")
	_menus_script = load("res://scripts/menus.gd")
	_title_script = load("res://scripts/ui/title_screen.gd")
	_about_script = load("res://scripts/ui/about_screen.gd")
	_save.path = SAVE_PATH
	_settings.path = SETTINGS_PATH
	_cleanup()
	_check_data()
	await _check_settings()
	await _check_title()
	await _check_pause_and_leave()
	await _check_corrupt_save()
	await _check_old_save()
	_expect(_parts == PARTS, "all %d parts ran to their end (%d)" % [PARTS, _parts])
	if _real_audio != null:
		_real_audio.name = "Audio"
	_cleanup()
	if _failures.is_empty():
		print("S11 CHECK PASS")
		quit(0)
	else:
		for f in _failures:
			printerr("S11 CHECK FAIL: ", f)
		quit(1)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)


# ---- part 1: data ----

func _check_data() -> void:
	for key in TEXT_KEYS:
		_expect(Loc.has(key), "text key %s exists" % key)
	_expect(_game.const_int("SET_VOLUME_STEPS") >= 2, "SET_VOLUME_STEPS is at least 2")
	_expect(_game.constants.has("CONTEST_CODE"), "CONTEST_CODE is a row of constants.csv (the About screen shows it)")
	_expect(_game.const_text("CONTEST_CODE") == _game.const_text("CONTEST_CODE").strip_edges(), "CONTEST_CODE has no stray spaces")
	# The window title carries the title screen's spelling, not config/name's (which names the user:// folder).
	_expect(root.title.begins_with(Loc.text("ui_title")) and root.title.contains(_game.version_string()), "the window title is the game title and the version (%s)" % root.title)
	# Enter confirms in most games, so it does not pause: the pause keys are Esc and P (and Start on a pad).
	var pause_keys: Array[int] = []
	for event in InputMap.action_get_events(&"btn_pause"):
		if event is InputEventKey:
			pause_keys.append((event as InputEventKey).physical_keycode)
	_expect(pause_keys == [KEY_ESCAPE, KEY_P], "btn_pause is Esc and P, not Enter (%s)" % str(pause_keys))
	_parts += 1


# ---- part 2: the settings ----

func _check_settings() -> void:
	var s := _settings
	var steps: int = s.steps()
	_expect(steps == 10, "the sliders have 10 steps (%d)" % steps)
	_expect(s.audio() == null, "no audio manager at the start of this part")

	# No audio manager: the steps are only remembered, from the top one, and nothing breaks.
	DirAccess.remove_absolute(SETTINGS_PATH)
	s.load_settings()
	_expect(s.music == steps and s.sfx == steps and not s.fullscreen, "no file, no manager: the top step and a window (%d, %d, %s)" % [s.music, s.sfx, s.fullscreen])
	s.set_music(5)
	_expect(s.music == 5 and s.sfx == steps, "a step is remembered with no manager (%d, %d)" % [s.music, s.sfx])
	s.set_music(99)
	_expect(s.music == steps, "a step above the top is the top (%d)" % s.music)
	s.set_music(-4)
	_expect(s.music == 0, "a step below 0 is 0")

	# With the audio manager (S10) the volumes are its: they are read from it, and a step goes to Audio.set_volume.
	var fake := FakeAudio.new()
	fake.name = "Audio"
	fake.volumes = {&"Music": 0.3, &"SFX": 1.0}
	root.add_child(fake)
	s.load_settings()
	_expect(s.music == 3 and s.sfx == steps, "Audio's volumes are the steps the screen shows (%d, %d)" % [s.music, s.sfx])
	s.set_music(6)
	s.set_sfx(0)
	_expect(is_equal_approx(fake.volumes[&"Music"], 0.6) and is_zero_approx(fake.volumes[&"SFX"]), "a step reaches Audio.set_volume as step / steps (%s)" % str(fake.volumes))
	s.set_music(99)
	s.set_sfx(-4)
	_expect(is_equal_approx(fake.volumes[&"Music"], 1.0) and is_zero_approx(fake.volumes[&"SFX"]), "a step beyond the ends is the end (%s)" % str(fake.volumes))
	fake.volumes = {&"Music": 0.34, &"SFX": 0.96}
	s.load_settings()
	_expect(s.music == 3 and s.sfx == steps, "a volume between two steps rounds to the nearest (%d, %d)" % [s.music, s.sfx])

	# The file holds only fullscreen: a round trip, then a hand-edited one, then an old one with volumes in it.
	s.set_fullscreen(true)
	_expect(s.is_fullscreen(), "a headless run answers with the preference")
	s.fullscreen = false
	s.load_settings()
	_expect(s.fullscreen, "the file keeps fullscreen")
	var stored := ConfigFile.new()
	stored.load(SETTINGS_PATH)
	_expect(not stored.has_section("audio") and stored.get_value("display", "fullscreen") == true, "and nothing else: the volumes are Audio's")
	s.set_fullscreen(false)
	_write(SETTINGS_PATH, "[audio]\nmusic=\"loud\"\nsfx=99\n[display]\nfullscreen=\"yes\"\n")
	fake.volumes = {&"Music": 0.5, &"SFX": 0.5}
	s.load_settings()
	_expect(not s.fullscreen and s.music == 5 and s.sfx == 5, "a hand-edited file falls back to a window, and its old [audio] keys are ignored (%s, %d, %d)" % [s.fullscreen, s.music, s.sfx])
	_write(SETTINGS_PATH, "this is { not a settings file")
	s.load_settings()
	_expect(not s.fullscreen, "a file that is not a settings file gives a window")
	fake.free()
	_cleanup()
	_parts += 1


# ---- part 3: the title, the settings and the About screen, a new game ----

func _check_title() -> void:
	_title_script.prompt_seen = false
	_save.delete()
	_audio = FakeAudio.new()  # the build has an audio manager from here on
	_audio.name = "Audio"
	_audio.volumes = {&"Music": START_MUSIC / 10.0, &"SFX": START_SFX / 10.0}
	root.add_child(_audio)
	_settings.load_settings()
	await _boot(true)
	var title: Node = _menus.title
	_expect(not _profile.in_game, "the title runs with no game (Profile.in_game is false)")
	_expect(_ow.locked, "the overworld is locked behind the title")
	_expect(title.is_open and title.state == 0, "the title starts on the prompt")
	_expect(not title.menu.visible, "the menu waits for the first key")
	_expect(not _hud_visible(), "the HUD is hidden behind the title")
	_expect(_settings.music == START_MUSIC and _settings.sfx == START_SFX, "Main reads the volumes from the audio manager at start (%d, %d)" % [_settings.music, _settings.sfx])
	_expect(_has_label(title.root, _game.version_string()), "the title shows the version (%s)" % _game.version_string())
	_expect(not root.get_node("Game").input_unlocked, "no key yet: audio still locked")
	_expect(not _main.get_node("Cheat").available(), "the Konami cheat is off on the title")
	await _key(KEY_ESCAPE)  # a key like any other for the prompt, and a pause for Game
	_expect(title.state == 1 and title.menu.visible and title.menu.active, "a key leaves the prompt for the menu")
	_expect(root.get_node("Game").input_unlocked, "the first key still unlocks the audio (the prompt does not swallow it)")
	_expect(not paused, "a pause on the title is reverted")
	await _key(KEY_ESCAPE)
	_expect(not paused and title.menu.active, "and again on the menu")
	_expect(_labels(title.menu) == ["Nytt spel", "Inställningar", "Om spelet"], "no save: Nytt spel, Inställningar, Om spelet (%s)" % str(_labels(title.menu)))
	_expect(title.menu.index == 0, "the cursor starts on the first row")
	await _key(KEY_UP)
	_expect(title.menu.index == 2, "Up from the first row wraps to the last")
	await _key(KEY_DOWN)
	_expect(title.menu.index == 0, "Down from the last row wraps to the first")

	# The settings.
	await _key(KEY_DOWN)
	await _key(KEY_Z)
	var settings: Node = _menus.settings
	_expect(settings.is_open and settings.list.active and not title.menu.active, "Inställningar opens the settings over the title")
	_expect(settings.list.rows[0].bar == START_MUSIC and settings.list.rows[1].bar == START_SFX, "the sliders show the stored volumes")
	_expect(settings.list.rows[2].value == "Av", "fullscreen reads Av")
	settings.volume_changed.connect(func(bus: StringName, step: int) -> void: _volumes.append([bus, step]))
	await _key(KEY_RIGHT)
	_expect(_settings.music == START_MUSIC + 1 and settings.list.rows[0].bar == START_MUSIC + 1, "Right raises the music one step (%d)" % _settings.music)
	_expect(_volumes == [[&"Music", START_MUSIC + 1]], "volume_changed says which bus and the new step (%s)" % str(_volumes))
	_expect(is_equal_approx(_audio.volumes[&"Music"], (START_MUSIC + 1) / 10.0), "the audio manager follows the slider at once (%s)" % str(_audio.volumes))
	for i in 8:
		await _key(KEY_RIGHT)
	_expect(_settings.music == 10, "the slider stops at the top (%d)" % _settings.music)
	_expect(_volumes.size() == 10 - START_MUSIC, "a press at the top step changes nothing and says nothing (%d)" % _volumes.size())
	await _key(KEY_DOWN)
	await _key(KEY_LEFT)
	_expect(_settings.sfx == START_SFX - 1 and _settings.music == 10, "Left lowers the sound effects only")
	_expect(is_equal_approx(_audio.volumes[&"Music"], 1.0) and is_equal_approx(_audio.volumes[&"SFX"], (START_SFX - 1) / 10.0), "and the audio manager has both (%s)" % str(_audio.volumes))
	await _key(KEY_DOWN)
	await _key(KEY_Z)
	_expect(_settings.fullscreen and settings.list.rows[2].value == "På", "Z on Helskärm turns it on")
	await _key(KEY_Z)
	_expect(not _settings.fullscreen and settings.list.rows[2].value == "Av", "and off again")
	await _key(KEY_DOWN)
	_expect(settings.list.rows[3].value == "På" and _shake_on(), "Skärmskakning (the juice pass) reads På")
	await _key(KEY_Z)
	_expect(settings.list.rows[3].value == "Av" and not _shake_on(), "Z on it turns the shake off")
	await _key(KEY_Z)
	_expect(settings.list.rows[3].value == "På" and _shake_on(), "and on again")
	await _key(KEY_DOWN)
	await _key(KEY_Z)
	_expect(settings.controls_list.active and not settings.list.active and settings._controls_view.visible, "Kontroller opens the controls list")
	_check_controls_text(settings)
	await _key(KEY_X)
	_expect(settings.is_open and settings.list.active and not settings._controls_view.visible, "X closes the controls list, not the settings")
	await _key(KEY_X)
	_expect(not settings.is_open and title.menu.active and title.menu.index == 1, "X closes the settings and the title menu has the cursor where it was")

	# The About screen with and without a contest code.
	await _key(KEY_DOWN)
	await _key(KEY_Z)
	var about: Node = _menus.about
	var code: String = _game.const_text("CONTEST_CODE")
	_expect(about.is_open and about.list.active and not title.menu.active, "Om spelet opens the About screen")
	_expect(about.code_label.text == (code if not code.is_empty() else Loc.text("ui_about_code_none")), "About shows the contest code constant (%s)" % about.code_label.text)
	await _key(KEY_Z)
	_expect(not about.is_open and title.menu.active, "Tillbaka closes it")
	var saved_code: String = _game.constants.get("CONTEST_CODE", "")
	_game.constants["CONTEST_CODE"] = " SWC-TEST-0001 "
	var fresh: Node = _about_script.new()
	root.add_child(fresh)
	await _frames(2)
	_expect(fresh.code_label.text == "SWC-TEST-0001", "a code in constants.csv shows on the About screen, trimmed (%s)" % fresh.code_label.text)
	_game.constants["CONTEST_CODE"] = ""
	var empty: Node = _about_script.new()
	root.add_child(empty)
	await _frames(2)
	_expect(empty.code_label.text == Loc.text("ui_about_code_none"), "no code: the screen says so (%s)" % empty.code_label.text)
	_game.constants["CONTEST_CODE"] = saved_code
	fresh.free()
	empty.free()

	# Nytt spel with no save starts at once.
	await _key(KEY_UP)
	await _key(KEY_UP)
	_expect(title.menu.index == 0, "the cursor is back on Nytt spel")
	_audio.sounds.clear()
	await _key(KEY_Z)
	_expect(await _until(func() -> bool: return _profile.in_game and _started.size() == 1, WAIT), "Nytt spel starts a game")
	_expect(_audio.sounds.has(&"new_game") and _audio.sounds.find(&"menu_select") < _audio.sounds.find(&"new_game"), "Nytt spel plays its boot chime after the pick's own sound (%s)" % str(_audio.sounds))
	_expect(_started == [&"new"] and not title.is_open and not _ow.locked, "the title is gone and the overworld is free (%s)" % str(_started))
	_expect(_ow.room.id == "S1" and _ow.tile == Vector2i(3, 9), "a new game starts in S1 (%s %s)" % [_ow.room.id, _ow.tile])
	_expect(_profile.likes == _game.const_int("START_LIKES") and _save.has_save(), "with the starting Likes and a save on disk")
	_parts += 1


## The screen shake setting (`Shake.enabled`, loaded at run time like the other classes that name no autoload here).
func _shake_on() -> bool:
	return bool(load("res://scripts/fx/shake.gd").enabled)


## The Kontroller rows say which keys the game's A and B are and name the bag and the flee (the jump of the dormant stages
## is not shown); each fits the panel.
func _check_controls_text(settings: Node) -> void:
	var keys: Array = settings.CONTROL_KEYS
	_expect(keys.size() == 5, "the controls list has five rows (%d)" % keys.size())
	var all := ""
	var widest := 0.0
	var panel: Control = null
	for child in settings._controls_view.get_children():
		if child is Panel:
			panel = child
	_expect(panel != null, "the controls list has a panel")
	var probe := Label.new()
	settings.root.add_child(probe)
	for key: String in keys:
		var text := Loc.text(key)
		all += text + "\n"
		_expect(_has_label(settings._controls_view, text), "%s is on the screen (%s)" % [key, text])
		probe.text = text
		widest = maxf(widest, probe.get_combined_minimum_size().x)
	probe.free()
	_expect(widest > 100.0 and widest <= panel.size.x - 16.0, "the longest row fits the panel (%d of %d px)" % [widest, panel.size.x - 16.0])
	_expect(Loc.text("ui_controls_a").contains("(A)") and Loc.text("ui_controls_a").contains("Z"), "the A row says Z is A")
	_expect(Loc.text("ui_controls_b").contains("(B)") and Loc.text("ui_controls_b").contains("X"), "the B row says X is B")
	_expect(Loc.text("ui_controls_b").to_lower().contains("väskan"), "the B row names the bag")
	_expect(Loc.text("ui_controls_flee").contains("(B)") and Loc.text("ui_controls_flee").to_lower().contains("lämna"), "the flee row says hold B to leave")
	_expect(not keys.has("ui_controls_jump"), "no row names the jump of the dormant boss stages")
	_expect(not all.contains("Enter"), "no row names Enter")
	_expect(panel.position.y + panel.size.y <= 180.0, "the panel fits the screen (bottom at %d)" % (panel.position.y + panel.size.y))


# ---- part 4: the pause menu, Till titelskärmen, Continue, a new game over a save ----

func _check_pause_and_leave() -> void:
	var pause: Node = _menus.pause_menu
	var title: Node = _menus.title
	await _frames(5)
	_audio.sounds.clear()
	_expect(not pause.visible and pause.layer == 30, "the closed pause menu is hidden and sits above the HUD (visible %s, layer %d)" % [str(pause.visible), pause.layer])
	for enter: Key in [KEY_ENTER, KEY_KP_ENTER]:
		await _key(enter)
		_expect(not paused and not pause.is_open, "%s does not pause: it confirms in most games" % OS.get_keycode_string(enter))
	await _key(KEY_P)
	_expect(paused and pause.is_open, "P pauses")
	await _key(KEY_P)
	await _frames(2)
	_expect(not paused and not pause.is_open, "and resumes")
	await _key(KEY_ESCAPE)
	_expect(paused and pause.is_open and pause.menu.active, "Esc pauses and opens the pause menu")
	_expect(_labels(pause.menu) == ["Fortsätt", "Uppdrag", "Karta", "Inställningar", "Till titelskärmen"], "Fortsätt, Uppdrag, Karta, Inställningar, Till titelskärmen (%s)" % str(_labels(pause.menu)))
	_expect(_hud_visible(), "the HUD stays up beside the pause menu (HP and Likes stay readable)")
	_expect(not _main.get_node("Cheat").available(), "the Konami cheat is off while paused")
	await _key(KEY_ESCAPE)
	await _frames(2)
	_expect(not paused and not pause.is_open, "Esc again resumes at once and closes the menu")

	await _key(KEY_ESCAPE)
	await _key(KEY_Z)
	_expect(await _until(func() -> bool: return not paused, WAIT), "Fortsätt resumes (after the key that picked it is over)")
	_expect(not pause.is_open and not _dialogue.active, "and the pick did not start a dialogue in the game")
	await _key(KEY_ESCAPE)
	await _key(KEY_X)
	_expect(await _until(func() -> bool: return not paused, WAIT), "X in the pause menu resumes too")

	# Settings over the pause menu; Esc closes both.
	await _key(KEY_ESCAPE)
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	await _key(KEY_Z)
	_expect(_menus.settings.is_open and not pause.menu.active, "Inställningar opens over the pause menu")
	await _key(KEY_X)
	_expect(not _menus.settings.is_open and pause.menu.active and pause.is_open, "X goes back to the pause menu")
	await _key(KEY_Z)
	_expect(_menus.settings.is_open, "the settings open again")
	await _key(KEY_ESCAPE)
	await _frames(2)
	_expect(not paused and not _menus.settings.is_open and not pause.is_open, "Esc closes the settings and the pause menu together")
	_expect(_audio.sounds.has(&"menu_move") and _audio.sounds.has(&"menu_select"), "a cursor move plays menu_move and a pick menu_select (%s)" % str(_audio.sounds.slice(0, 3)))

	# The row to the title is left out while a dialogue runs.
	_dialogue.say(["ui_coffee_use"])
	await _frames(3)
	_expect(_dialogue.active, "a dialogue is running")
	await _key(KEY_ESCAPE)
	_expect(paused and pause.is_open and _labels(pause.menu) == ["Fortsätt", "Uppdrag", "Inställningar"], "no Till titelskärmen during a dialogue, but Uppdrag stays (%s)" % str(_labels(pause.menu)))
	await _key(KEY_ESCAPE)
	await _frames(2)
	await _close_dialogue()
	_expect(not _dialogue.active and not paused, "the dialogue ends normally after the pause")

	# Till titelskärmen: the question, Nej, an abandoned question, Ja.
	await _key(KEY_ESCAPE)
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	await _key(KEY_Z)
	_expect(pause.box.is_asking() and not pause.menu.active, "Till titelskärmen asks first")
	_expect(pause.box._list.index == 1 and _labels(pause.box._list) == ["Ja", "Nej"], "with the cursor on Nej (%d)" % pause.box._list.index)
	await _key(KEY_X)
	_expect(not pause.box.is_asking() and pause.menu.active and paused and pause.menu.visible, "X answers Nej: the pause menu is back")
	_expect(pause.menu.index == 4, "with the cursor where it was (%d)" % pause.menu.index)
	await _key(KEY_UP)
	await _key(KEY_UP)
	await _key(KEY_UP)
	await _key(KEY_UP)
	await _key(KEY_Z)
	_expect(await _until(func() -> bool: return not paused, WAIT), "and Fortsätt still works after it")
	await _key(KEY_ESCAPE)
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	await _key(KEY_Z)
	_expect(pause.box.is_asking(), "the question is up again")
	await _key(KEY_ESCAPE)
	await _frames(2)
	_expect(not paused and not pause.box.is_asking() and not pause.is_open, "Esc over the question closes it with the pause menu")
	await _key(KEY_ESCAPE)
	_expect(pause.is_open and pause.menu.visible and pause.menu.active and not pause.box.is_asking(), "the next pause menu is whole again")
	await _key(KEY_Z)
	await _until(func() -> bool: return not paused, WAIT)

	# Leave from a state that only the leave itself saves: a counter set with no signal, so nothing autosaves it.
	_profile.add_points(30)
	_ow.start("MAP", Vector2i(30, 39), Vector2i.LEFT)
	await _frames(3)
	_profile.likes += 3
	var likes: int = _profile.likes
	var points: int = _profile.points
	_expect(_saved().get("likes") != float(likes), "the Likes are not on disk yet")
	var old_main := _main.get_instance_id()
	await _key(KEY_ESCAPE)
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	await _key(KEY_Z)
	await _key(KEY_UP)
	_expect(pause.box._list.index == 0, "Up moves the cursor to Ja")
	await _key(KEY_Z)
	_expect(await _until(_reloaded.bind(old_main), WAIT), "Ja starts the game over: Main reloads")
	await _frames(3)
	_main = current_scene
	_attach()
	title = _menus.title
	_expect(not paused, "the new title is not paused")
	_expect(not _profile.in_game and _ow.locked, "no game runs on the title it came back to")
	_expect(title.is_open and title.state == 1 and title.menu.visible, "it opens on the menu (the page has had its first key)")
	_expect(not _menus_script.arrive_covered, "and takes the fade-in flag")
	_expect(_labels(title.menu) == ["Fortsätt", "Nytt spel", "Inställningar", "Om spelet"], "with a save there is a Fortsätt row (%s)" % str(_labels(title.menu)))
	_expect(title.menu.index == 0, "the cursor starts on Fortsätt")
	var data := _saved()
	_expect(data.get("likes") == float(likes) and data.get("position", {}).get("room") == "MAP", "the leave wrote the latest state (%s, %s)" % [str(data.get("likes")), str(data.get("position"))])

	# Nytt spel over a save asks first; Nej keeps it.
	await _key(KEY_DOWN)
	await _key(KEY_Z)
	_expect(title.box.is_asking() and title.box._list.index == 1, "Nytt spel over a save asks, the cursor on Nej")
	await _key(KEY_X)
	_expect(not title.box.is_asking() and _save.has_save() and title.menu.active and title.menu.index == 1, "X is Nej: the save stays and the menu is back")
	_expect(_started.is_empty(), "no game started")

	# Continue.
	await _key(KEY_UP)
	await _key(KEY_Z)
	_expect(await _until(func() -> bool: return _started.size() == 1, WAIT), "Fortsätt starts a game")
	_expect(_started == [&"continue"] and _profile.in_game and not title.is_open and not _ow.locked, "from the autosave, the title gone, the overworld free (%s)" % str(_started))
	_expect(_ow.room.id == "MAP" and _ow.tile == Vector2i(30, 39) and _ow.facing == Vector2i.LEFT, "the player is back on their tile (%s %s %s)" % [_ow.room.id, _ow.tile, _ow.facing])
	_expect(_profile.likes == likes and _profile.points == points, "with their Likes and Points (%d, %d)" % [_profile.likes, _profile.points])

	# Back to the title and Nytt spel with Ja: the save is replaced.
	await _frames(3)
	old_main = _main.get_instance_id()
	await _key(KEY_ESCAPE)
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	await _key(KEY_Z)
	await _key(KEY_UP)
	await _key(KEY_Z)
	_expect(await _until(_reloaded.bind(old_main), WAIT), "the second trip to the title works")
	await _frames(3)
	_main = current_scene
	_attach()
	title = _menus.title
	await _key(KEY_DOWN)
	await _key(KEY_Z)
	await _key(KEY_UP)
	await _key(KEY_Z)
	_expect(await _until(func() -> bool: return _started.size() == 1, WAIT), "Nytt spel with Ja starts a game")
	_expect(_started == [&"new"] and _profile.likes == _game.const_int("START_LIKES") and _ow.room.id == "S1" and _ow.tile == Vector2i(3, 9), "from scratch: S1, the starting Likes (%d)" % _profile.likes)
	_expect(_saved().get("likes") == float(_game.const_int("START_LIKES")), "and the old save is gone")

	# The autoloads outlive Main: the third Main talks and fights as the first one did.
	var em: Node = root.get_node("EncounterManager")
	_ow.start("S1", Vector2i(9, 6), Vector2i.UP)
	await _tap(&"btn_up")
	await _tap(&"btn_a")
	await _frames(2)
	_expect(_dialogue.active, "the overworld of the third game still talks to the NPCs")
	await _close_dialogue()
	await _frames(2)
	var likes0: int = _profile.likes
	_ow.start("MAP", Vector2i(29, 39), Vector2i.UP)
	em.start({"kind": "wild", "zone_id": "FIELD_A", "mode": "stub_battle", "enemy_id": "troll_bait", "level": 1, "stub_outcome": "win", "stub_tier": "bra"})
	_expect(await _until(func() -> bool: return em.running, 3.0), "an encounter starts in the third game")
	_expect(await _until(func() -> bool: return not em.running, 8.0), "and ends")
	await _frames(2)
	_expect(_profile.likes > likes0 and not _ow.locked, "its reward went through the new Session and the overworld is free (%d to %d)" % [likes0, _profile.likes])
	_parts += 1


# ---- part 5: a save that cannot be read ----

func _check_corrupt_save() -> void:
	_main.queue_free()
	await _frames(3)
	_write(SAVE_PATH, "{ this is not a save")
	_audio.music = &""
	await _boot(true)
	var title: Node = _menus.title
	_expect(_audio.music == &"title", "the title asks the audio manager for its music (%s)" % _audio.music)
	await _key(KEY_SHIFT)
	_expect(_labels(title.menu)[0] == "Fortsätt", "a file on disk gives a Fortsätt row (%s)" % str(_labels(title.menu)))
	await _key(KEY_Z)
	_expect(await _until(func() -> bool: return title.box.is_asking(), WAIT), "Fortsätt on a broken save tells the player")
	_expect(_save.error == _save.Problem.CORRUPT and not _profile.in_game, "Save.error says CORRUPT and no game started")
	_expect(not _started.is_empty() == false and FileAccess.file_exists(SAVE_PATH + ".bad"), "the broken file is kept as .bad (%s)" % str(_started))
	await _key(KEY_Z)
	_expect(await _until(func() -> bool: return _started.size() == 1, WAIT), "OK starts a new game")
	_expect(_started == [&"new"] and _profile.in_game and _ow.room.id == "S1" and _profile.likes == _game.const_int("START_LIKES"), "a fresh game in S1 (%s)" % str(_started))
	_expect(_save.has_save(), "with a new save on disk")
	_parts += 1
	_main.queue_free()
	await _frames(3)


# ---- part 6: a save from an older version ----

func _check_old_save() -> void:
	_title_script.prompt_seen = false
	DirAccess.remove_absolute(SAVE_PATH + ".bad")  # part 5 left its broken file here
	_write(SAVE_PATH, FileAccess.get_file_as_string(SAVE_040))
	_expect(_save.inspect() == _save.Problem.OLDER, "the v0.4.0 save reads as OLDER")
	await _boot(true)
	var title: Node = _menus.title
	var notice := Loc.text("ui_save_old_version")
	_expect(title.state == 0 and not title.box.is_asking(), "the title waits on its prompt first, with no notice over it")
	await _key(KEY_Z)  # the key that leaves the prompt is not also the notice's OK
	_expect(await _until(func() -> bool: return title.box.is_asking(), WAIT), "the menu opens with the notice")
	await _frames(5)
	_expect(title.box.is_asking() and _has_label(title.box, notice), "which stays up and says the save is from an older version (%s)" % notice.replace("\n", " "))
	_expect(_labels(title.menu) == ["Nytt spel", "Inställningar", "Om spelet"], "there is no Fortsätt row (%s)" % str(_labels(title.menu)))
	_expect(not title.menu.active, "the menu waits behind the notice")
	await _key(KEY_Z)
	_expect(await _until(func() -> bool: return not title.box.is_asking() and title.menu.active, WAIT), "OK gives the menu back")
	_expect(title.menu.index == 0 and _save.inspect() == _save.Problem.OLDER and not _profile.in_game, "on Nytt spel, the old file still there and no game started")
	await _key(KEY_Z)
	_expect(await _until(func() -> bool: return _started.size() == 1, WAIT), "Nytt spel starts at once, with no question about the old file")
	_expect(_started == [&"new"] and _profile.in_game and _ow.room.id == "S1" and _profile.likes == _game.const_int("START_LIKES"), "a fresh game in S1 (%s, %d Likes)" % [str(_started), _profile.likes])
	_expect(_save.inspect() == _save.Problem.NONE and int(_saved().get("version", 0)) == _game.const_int("SAVE_VERSION"), "the old file is replaced by a save of this build (version %s)" % str(_saved().get("version")))
	_expect(not FileAccess.file_exists(SAVE_PATH + ".bad"), "and nothing of it is kept as .bad")
	_parts += 1
	_main.queue_free()
	await _frames(3)

	# Back on the title with the new save: Fortsätt is there and no notice.
	_title_script.prompt_seen = true
	await _boot(true)
	title = _menus.title
	await _frames(5)
	_expect(not title.box.is_asking() and _labels(title.menu)[0] == "Fortsätt", "with a save of this build the title offers Fortsätt and no notice (%s)" % str(_labels(title.menu)))
	_main.queue_free()
	await _frames(3)


# ---- helpers ----

func _boot(show_title: bool) -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("show_title", show_title)
	root.add_child(_main)
	current_scene = _main
	await _frames(3)
	_attach()


## True once the scene is another one than the Main with this instance id (`reload_current_scene` frees the old one).
func _reloaded(old_id: int) -> bool:
	return current_scene != null and current_scene.get_instance_id() != old_id


## Finds the parts of the running Main (after a boot or a reload).
func _attach() -> void:
	_menus = _main.get_node("Menus")
	_ow = _main.get_node("ModeHost").get_child(0)
	_started.clear()
	_menus.started.connect(func(kind: StringName) -> void: _started.append(kind))


func _hud_visible() -> bool:
	return (_main.get_node("Ui/Hud") as Control).visible


func _labels(list: Node) -> Array[String]:
	var out: Array[String] = []
	for row: Dictionary in list.rows:
		out.append(String(row.label))
	return out


func _has_label(node: Node, text: String) -> bool:
	if node is Label and (node as Label).text == text:
		return true
	for child in node.get_children():
		if _has_label(child, text):
			return true
	return false


## A real key press and release, as the browser sends them.
func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	await _frames(2)


## One tap of an input action: down for exactly one frame of the overworld's polling, then the started step finishes.
func _tap(action: StringName) -> void:
	Input.action_press(action)
	await process_frame
	Input.action_release(action)
	var until := _clock.seconds + 2.0
	while _ow.is_moving() and _clock.seconds < until:
		await process_frame
	await process_frame


func _frames(n: int) -> void:
	for i in n:
		await process_frame


## Waits until `cond` holds or `sec` game seconds pass; returns whether it held.
func _until(cond: Callable, sec: float) -> bool:
	var until := _clock.seconds + sec
	while _clock.seconds < until:
		if cond.call():
			return true
		await process_frame
	return cond.call()


func _close_dialogue() -> void:
	var until := _clock.seconds + 10.0
	while _dialogue.active and _clock.seconds < until:
		if _dialogue._box.visible:
			for pressed in [true, false]:
				var event := InputEventAction.new()
				event.action = &"btn_a"
				event.pressed = pressed
				Input.parse_input_event(event)
				await process_frame
		else:
			await process_frame
	await process_frame


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _saved() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	return parsed if parsed is Dictionary else {}


func _cleanup() -> void:
	for path in [SAVE_PATH, SAVE_PATH + ".bad", SAVE_PATH + ".tmp", SETTINGS_PATH]:
		DirAccess.remove_absolute(path)
	if _audio != null and is_instance_valid(_audio):
		_audio.free()
		_audio = null
