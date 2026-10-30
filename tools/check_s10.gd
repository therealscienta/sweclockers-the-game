extends SceneTree
## Headless S10 check: the audio manager. Run:
##   godot --headless --fixed-fps 60 --path . --script res://tools/check_s10.gd
## Part 1 checks the data: the buses, the three tables against the files of P-07 and its manifest (loop flags, the length of
## the hardware tunes, headroom), every route target, every sound name a mode or a screen emits, and that no sound file is
## left without a use. Part 2 plays the `Audio` autoload with the dummy driver (crossfades, the swap at the same position,
## loops and the jingle, the pool, cooldowns, cuts, the web lock) and reads the buses' peaks to see that sound reached them.
## Part 3 is the sliders and the pause. Parts 4 to 7 play the real game through `Main`: the music of every area, the door,
## a battle won and lost (the track, the jingle, the sounds of its events), two boss stages (their own music, jump, stomp,
## the jingle at the clear card), and the hooks of the dialogue, the Likes and the rank-up banner, Marknad and the cheat.
## Part 8 starts `Main` on the title (S11): the title theme, the sounds of the menus, the sliders of the settings reaching
## `Audio`, the hub tune taking over, the pause menu, and the way back to the title.
## Nothing here is heard by a person: what a track or a mix sounds like is for ears (docs/GDD-tech.md section 19).
## Prints "S10 CHECK PASS" (exit 0), or every failure (exit 1). The checks use their own settings file and save file.

## Sums the process delta (game seconds); without --fixed-fps a headless frame is not 1/60 s.
class Clock extends Node:
	var seconds := 0.0

	func _init() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS  # it counts through a pause, which the checks put on and take off

	func _process(delta: float) -> void:
		seconds += delta


const SAVE_PATH := "user://check_s10.json"
const SETTINGS_PATH := "user://check_s10_audio.cfg"
const UI_SETTINGS_PATH := "user://check_s10_settings.cfg"
const MUSIC_DIR := "res://assets/audio/music/"
const SFX_DIR := "res://assets/audio/sfx/"
## The sound keys of BattleRules (docs/GDD-tech.md section 15) plus the director's crit and "none".
const FX_KEYS: Array[String] = [
	"player_hit", "player_special", "player_miss", "player_hit_back", "enemy_hit", "enemy_miss", "enemy_special", "enemy_heal",
	"enemy_out", "enemy_flee", "defend", "heal", "item", "steal", "flee_ok", "flee_fail", "player_out", "refused", "none", "player_crit",
]
const AUDIO_CONSTANTS: Array[String] = [
	"AUDIO_MUSIC_FADE_SEC", "AUDIO_ENCOUNTER_FADE_SEC", "AUDIO_SYNC_FADE_SEC", "AUDIO_JINGLE_DUCK_SEC", "AUDIO_PAUSE_DUCK_DB",
	"AUDIO_MUSIC_GAIN_DB", "AUDIO_SFX_GAIN_DB", "AUDIO_SFX_POOL", "AUDIO_BLIP_PITCH_MIN", "AUDIO_BLIP_PITCH_MAX", "AUDIO_CHEAT_OFF_PITCH", "AUDIO_WARM_PER_FRAME",
]
## Each part adds its name when it reaches its last line: a script error inside a part would otherwise end it early and
## still print PASS.
const PARTS: Array[String] = ["data", "manager", "volume", "game", "battle", "stage", "hooks", "title"]

var _failures: PackedStringArray = []
var _marks: Array[String] = []
var _clock := Clock.new()
var _game: Node
var _profile: Node
var _save: Node
var _dialogue: Node
var _em: Node
var _audio: Node
var _settings: GDScript  # the static class Settings, loaded at run time: it names the Game autoload
var _menus: Node
var _main: Node
var _ow: Node
var _director: Node
var _hud: Control
var _trade: Node
var _cheat: Node
var _sounds: Array = []  # [id, pitch] of every sound handed to a player
var _tracks: Array = []  # the ids of music_changed


func _initialize() -> void:
	root.add_child(_clock)
	await process_frame  # autoload _ready() has run after the first frame
	TranslationServer.set_locale("sv")
	_game = root.get_node("Game")
	_profile = root.get_node("Profile")
	_save = root.get_node("Save")
	_dialogue = root.get_node("Dialogue")
	_em = root.get_node("EncounterManager")
	_audio = root.get_node_or_null("Audio")
	_expect(_audio != null, "the Audio autoload is registered")
	if _audio == null:
		_finish()
		return
	_save.path = SAVE_PATH
	_audio.persist = false
	_audio.settings_path = SETTINGS_PATH
	_settings = load("res://scripts/settings.gd")
	_settings.path = UI_SETTINGS_PATH
	_audio.sfx_played.connect(func(id: StringName, pitch: float) -> void: _sounds.append([String(id), pitch]))
	_audio.music_changed.connect(func(id: StringName) -> void: _tracks.append(String(id)))
	_cleanup()
	# The fades of the game run in game time and the streams in real time: short fades keep the waits short.
	for key in ["AUDIO_MUSIC_FADE_SEC", "AUDIO_SYNC_FADE_SEC", "AUDIO_JINGLE_DUCK_SEC", "AUDIO_ENCOUNTER_FADE_SEC"]:
		_game.constants[key] = "0.12"
	_check_data()
	await _check_manager()
	await _check_volume()
	await _setup_game()
	await _check_game()
	await _check_battle()
	await _check_stage()
	await _check_hooks()
	await _check_title()
	_audio.stop_music(0.0)
	_cleanup()
	_finish()


func _finish() -> void:
	for part in PARTS:
		if _audio != null:
			_expect(_marks.has(part), "part '%s' ran to its end" % part)
	if _failures.is_empty():
		print("S10 CHECK PASS")
		quit(0)
	else:
		for f in _failures:
			printerr("S10 CHECK FAIL: ", f)
		quit(1)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)


# ---- part 1: data ----

func _check_data() -> void:
	_expect(ProjectSettings.has_setting("autoload/Audio"), "project.godot registers the Audio autoload")
	var music_index := AudioServer.get_bus_index("Music")
	var sfx_index := AudioServer.get_bus_index("SFX")
	_expect(music_index > 0 and sfx_index > 0 and music_index != sfx_index, "the buses Music and SFX exist (%d, %d)" % [music_index, sfx_index])
	if music_index > 0 and sfx_index > 0:
		_expect(AudioServer.get_bus_send(music_index) == &"Master" and AudioServer.get_bus_send(sfx_index) == &"Master", "both buses send to Master")
	for key in AUDIO_CONSTANTS:
		_expect(_game.constants.has(key), "%s is in constants.csv" % key)
	_expect(_game.const_float("AUDIO_BLIP_PITCH_MIN") >= 0.8 and _game.const_float("AUDIO_BLIP_PITCH_MAX") <= 1.3, "the blip pitches stay in the 0.8 to 1.3 that P-07 asks for")
	var used := RegEx.create_from_string("AUDIO_[A-Z_]+")
	for path in _scripts():
		if path.ends_with("tools/check_s10.gd"):
			continue
		for m in used.search_all(FileAccess.get_file_as_string(path)):
			_expect(_game.constants.has(m.get_string()), "%s names %s, which constants.csv has" % [path.get_file(), m.get_string()])

	# The manifest of P-07: loop flags, lengths and headroom.
	var manifest: Dictionary[String, Dictionary] = {}
	for row in CsvTable.rows("res://assets/audio/manifest.csv"):
		manifest[row.file] = row
	var music_rows := CsvTable.rows("res://data/audio_music.csv")
	var sfx_rows := CsvTable.rows("res://data/audio_sfx.csv")
	var tracks: Dictionary[String, Dictionary] = {}
	var sounds: Dictionary[String, Dictionary] = {}
	for row in music_rows:
		tracks[row.id] = row
		var file := "music/%s.ogg" % row.id
		_expect(manifest.has(file), "%s is in the audio manifest" % file)
		_expect(ResourceLoader.exists(MUSIC_DIR + row.id + ".ogg"), "%s is an imported file" % file)
		if manifest.has(file):
			_expect((manifest[file].loop == "1") == (row.loop == "1"), "%s: loop is %s in the table and %s in the manifest" % [row.id, row.loop, manifest[file].loop])
			_expect(float(manifest[file].peak_db) + row.gain_db.to_float() <= -0.5, "%s: its gain of %s dB leaves the peak (%s dBFS) under -0.5" % [row.id, row.gain_db, manifest[file].peak_db])
	for row in music_rows:
		# A jingle hands over to the tune that waits for it (Audio.play_music with after_jingle) inside its file; a loop never does.
		if row.loop == "1":
			_expect(row.handoff.is_empty(), "%s loops, so it has no handoff" % row.id)
		elif manifest.has("music/%s.ogg" % row.id):
			var length := float(manifest["music/%s.ogg" % row.id].seconds)
			_expect(not row.handoff.is_empty() and row.handoff.to_float() > 0.0 and row.handoff.to_float() < length, "%s: its handoff (%s s) is inside the file (%s s)" % [row.id, row.handoff, length])
	for row in sfx_rows:
		sounds[row.id] = row
		var file := "sfx/%s.wav" % row.id
		_expect(manifest.has(file), "%s is in the audio manifest" % file)
		_expect(ResourceLoader.exists(SFX_DIR + row.id + ".wav"), "%s is an imported file" % file)
		_expect(row.voices.to_int() >= 1 and row.cooldown_ms.to_int() >= 0, "%s: voices and cooldown are numbers" % row.id)
		for other in String(row.cuts).split(" ", false):
			_expect(sounds.has(other) or _row_ids(sfx_rows).has(other), "%s cuts %s, a sound of the table" % [row.id, other])
	_expect(music_rows.size() == 13 and sfx_rows.size() == 28, "the tables name the 13 tracks and the 28 sounds of P-07, V8 and fridge Doom (%d, %d)" % [music_rows.size(), sfx_rows.size()])
	for dir_path in [MUSIC_DIR, SFX_DIR]:
		for file in DirAccess.get_files_at(dir_path):
			if file.ends_with(".ogg") or file.ends_with(".wav"):
				var id := file.get_basename()
				_expect((tracks if dir_path == MUSIC_DIR else sounds).has(id), "%s%s has a row in its table" % [dir_path, file])
	var hardware: Array[float] = []
	for row in music_rows:
		if row.sync == "hardware":
			var stream := load(MUSIC_DIR + row.id + ".ogg") as AudioStream
			hardware.append(stream.get_length() if stream != null else -1.0)
	_expect(hardware.size() == 3 and absf(hardware[0] - hardware[1]) < 0.01 and absf(hardware[1] - hardware[2]) < 0.01, "the three hardware tunes are the same length (%s)" % str(hardware))

	# The routes: every target is a row of a table, every place and mode that plays something has a row.
	var routes: Dictionary[String, Dictionary] = {}
	for row in CsvTable.rows("res://data/audio_routes.csv"):
		_expect(["area", "mode", "page", "start", "fx", "event"].has(row.kind), "route kind %s is known" % row.kind)
		if not routes.has(row.kind):
			routes[row.kind] = {}
		_expect(not routes[row.kind].has(row.key), "route %s/%s is there once" % [row.kind, row.key])
		routes[row.kind][row.key] = row.target
		for id in String(row.target).split(" ", false):
			_expect((tracks if row.kind in ["area", "mode", "page"] else sounds).has(id), "route %s/%s names %s, a row of its table" % [row.kind, row.key, id])
	var areas := {}
	for row in CsvTable.rows("res://data/rooms.csv"):
		areas[row.area] = true
	for area: String in areas:
		_expect(routes.get("area", {}).has(area), "area %s has music" % area)
	var modes := {}
	for row in CsvTable.rows("res://data/encounters.csv"):
		modes[row.mode] = true
	_expect(modes.has("battle"), "encounters.csv runs the mode battle")
	modes["stage"] = true  # no row names it since V12 (the bosses fight as battles), but the dormant stage keeps its tune
	for mode: String in modes:
		_expect(routes.get("mode", {}).has(mode), "mode %s has music" % mode)
	for kind in ["wild", "boss"]:
		_expect(routes.get("start", {}).has(kind), "the %s encounter has a start sound" % kind)
	for key in FX_KEYS:
		_expect(routes.get("fx", {}).has(key), "the battle event %s has a route" % key)
	for row in CsvTable.rows("res://data/stages.csv"):
		_expect(tracks.has(row.music), "stage %s plays %s, a row of the music table" % [row.id, row.music])

	# The names a mode or a screen emits are files of the table, and every file has a use.
	var emitted := {}
	var emit := RegEx.create_from_string("(?:sfx\\.emit|_sound)\\(&\"([a-z_]+)\"\\)")  # a mode's signal, or the menus' own `_sound`
	for path in _scripts():
		for m in emit.search_all(FileAccess.get_file_as_string(path)):
			emitted[m.get_string(1)] = path.get_file()
	for id: String in emitted:
		_expect(sounds.has(id), "%s emits the sound %s, a row of the table" % [emitted[id], id])
	for id in ["jump", "stomp", "menu_move", "menu_select"]:
		_expect(emitted.has(id), "a script emits %s" % id)
	var used_ids := {"dialogue_blip": true}  # the Dialogue blip is routed in code
	for id: String in emitted:
		used_ids[id] = true
	for kind: String in ["start", "fx", "event"]:
		for key: String in routes[kind]:
			for id in String(routes[kind][key]).split(" ", false):
				used_ids[id] = true
	for id: String in sounds:
		_expect(used_ids.has(id), "the sound %s has a use" % id)
	for id in ["victory"]:
		_expect(FileAccess.get_file_as_string("res://scripts/modes/battle.gd").contains("jingle.emit(&\"%s\")" % id) and FileAccess.get_file_as_string("res://scripts/modes/stage.gd").contains("jingle.emit(&\"%s\")" % id), "the battle and the stage ask for the %s jingle" % id)

	# The contract a mode has with the director.
	for pair in [["res://scripts/modes/battle.gd", ["event_played", "sfx", "jingle", "finished"]], ["res://scripts/modes/stage.gd", ["sfx", "jingle", "finished"]],
			["res://scripts/ui/trade_screen.gd", ["sfx"]], ["res://scripts/ui/dialogue_box.gd", ["sfx", "blip"]], ["res://scripts/ui/hud.gd", ["banner_shown"]],
			["res://scripts/autoload/encounter_manager.gd", ["mode_entered", "started", "resolved"]], ["res://scripts/autoload/dialogue.gd", ["sfx", "blip"]]]:
		var names: Array[String] = []
		for entry in (load(pair[0]) as GDScript).get_script_signal_list():
			names.append(String(entry.name))
		for signal_name: String in pair[1]:
			_expect(names.has(signal_name), "%s has the signal %s" % [String(pair[0]).get_file(), signal_name])
	_marks.append("data")


func _row_ids(rows: Array[Dictionary]) -> Array[String]:
	var ids: Array[String] = []
	for row in rows:
		ids.append(row.id)
	return ids


func _scripts() -> Array[String]:
	var out: Array[String] = []
	for dir_path in ["res://scripts", "res://scripts/autoload", "res://scripts/modes", "res://scripts/ui", "res://tools"]:
		for file in DirAccess.get_files_at(dir_path):
			if file.ends_with(".gd"):
				out.append("%s/%s" % [dir_path, file])
	return out


# ---- part 2: the manager ----

func _check_manager() -> void:
	var a := _audio
	_expect(a.tracks.size() == 13 and a.sounds.size() == 28, "Audio loaded the 13 tracks and the 28 sounds")
	_expect(a.current_music() == &"" and a.music_voices_playing() == 0, "nothing plays before a game starts")
	# The streams are loaded ahead of their first start (in a browser they are handed over as samples too): one stream each, kept.
	await _frames(14)
	_expect(a.warm_usec_of.size() == 13 and a._warm_queue.is_empty(), "the 13 tracks are warmed within a dozen frames (%d)" % a.warm_usec_of.size())
	_expect(a._streams.size() == 13 and a._music_stream(&"hub") == a._music_stream(&"hub"), "and each stream is kept, so a start finds the one that was registered")
	# Every track starts, with the loop flag its row says; the jingle plays once.
	for id: StringName in a.tracks:
		a.play_music(id, 0.0)
		var stream: AudioStream = a._current.player.stream
		_expect(a.current_music() == id, "%s starts" % id)
		_expect(bool(stream.get("loop")) == bool(a.tracks[id].loop), "%s: the stream loops exactly when its row says (%s)" % [id, str(stream.get("loop"))])
	_expect(not bool(a._current.player.stream.get("loop")) or a.current_music() != &"victory", "the jingle was the last and does not loop")
	a.stop_music(0.0)
	await _frames(2)
	_expect(a.music_voices_playing() == 0, "stop_music(0) silences at once")

	# A track plays, moves on in real time, and is not restarted by a second request.
	a.play_music(&"hub", 0.0)
	await _wall(0.6)
	var pos: float = a.music_position()
	_expect(a.current_music() == &"hub" and pos > 0.4, "hub plays and moves on (%.2f s)" % pos)
	_expect(await _bus_peak("Music", 0.2) > -50.0, "sound reaches the Music bus")
	a.play_music(&"hub")
	await _wall(0.1)
	_expect(a.music_voices_playing() == 1 and a.music_position() > pos, "asking for the track that plays does not restart it or add a voice")
	# A crossfade to a track of another group: two voices at once, the old one stops, the new one starts at 0.
	a.play_music(&"marknad")
	_expect(a.music_voices_playing() == 2 and a.current_music() == &"marknad", "a crossfade holds two voices")
	_expect(a.music_position() < 0.3, "and the new track starts from its beginning (%.2f s)" % a.music_position())
	await _gsec(0.4)
	_expect(a.music_voices_playing() == 1, "the old track has stopped once the fade ended")
	# The hardware tunes swap at the same position.
	a.play_music(&"hardware_stationara", 0.0)
	await _wall(1.2)
	var before := float(a.music_position())
	a.play_music(&"hardware_kylning")
	var after := float(a.music_position())
	_expect(before > 1.0 and absf(after - before) < 0.25, "a swap inside the hardware group keeps the position (%.2f s, then %.2f s)" % [before, after])
	await _gsec(0.3)
	_expect(a.music_voices_playing() == 1 and a.current_music() == &"hardware_kylning", "and ends with the one new voice")
	a.play_music(&"hardware_grafikkort")
	_expect(absf(float(a.music_position()) - before) > 0.0 and float(a.music_position()) > 1.0, "a second swap carries on, it does not start over (%.2f s)" % float(a.music_position()))
	await _gsec(0.3)
	# A change in the middle of a fade still ends with one voice.
	a.play_music(&"hub")
	a.play_music(&"battle")
	a.play_music(&"ovriga")
	_expect(a.music_voices_playing() <= Audio_VOICES, "three requests in a row never hold more than %d voices (%d)" % [Audio_VOICES, a.music_voices_playing()])
	await _gsec(0.4)
	_expect(a.music_voices_playing() == 1 and a.current_music() == &"ovriga", "and the last request is the one left")
	# A jingle ducks the music and plays once.
	a.play_music(&"battle", 0.0)
	a.play_music(&"victory")
	_expect(a._current.id == &"victory" and not bool(a._current.player.stream.get("loop")), "a jingle replaces the track and does not loop")
	await _gsec(0.3)
	_expect(a.music_voices_playing() == 1, "the music under it has ducked out")
	a.stop_music(0.1)
	await _gsec(0.3)
	_expect(a.music_voices_playing() == 0 and a.current_music() == &"", "stop_music fades to silence")

	# A tune asked for after a jingle waits for it: the jingle plays on, the tune comes in at its handoff and only then.
	var handoff := float(a.tracks[&"victory"].handoff)
	_expect(handoff > 10.0 and handoff < 15.7, "the victory jingle hands over at %.1f s of its 15.7" % handoff)
	a.play_music(&"hub", 0.0, true)
	_expect(a.current_music() == &"hub" and a.handoff_left() == 0.0, "after_jingle with no jingle playing starts the tune at once")
	a.play_music(&"victory")
	var first_left: float = a.handoff_left()
	_expect(first_left > handoff - 0.5 and first_left <= handoff, "a jingle that has just started has its whole handoff left (%.2f s)" % first_left)
	a.play_music(&"hub", -1.0, true)
	await _wall(0.5)  # the stream counts real seconds
	_expect(a.current_music() == &"victory" and a.music_voices_playing() == 1 and a._waiting, "the tune waits: the jingle still sounds, alone")
	_expect(a.handoff_left() < first_left, "and its wait runs down (%.2f s left)" % a.handoff_left())
	a._current.player.seek(handoff - 0.4)
	await _wall(0.1)
	_expect(a.current_music() == &"victory" and a._waiting, "0.3 s before the handoff it still waits")
	await _wall(0.6)
	_expect(a.current_music() == &"hub" and not a._waiting, "at the handoff the tune takes over")
	await _gsec(0.4)
	_expect(a.music_voices_playing() == 1, "and the jingle has faded out under it")
	# Another request ends the wait: an encounter's tune comes at once and the waiting one never starts.
	a.play_music(&"victory")
	a.play_music(&"hub", -1.0, true)
	a.play_music(&"battle", 0.0)
	_expect(a.current_music() == &"battle" and not a._waiting, "a request of another kind takes the wait off")
	await _gsec(0.3)
	a.play_music(&"victory")
	a.play_music(&"hub", -1.0, true)
	a.stop_music(0.0)
	_expect(not a._waiting and a._wanted == &"", "stop_music takes the wait off too")
	await _wall(0.2)
	_expect(a.current_music() == &"", "and nothing starts afterwards")
	# A jingle that has played out on its own does not make a tune wait.
	a.play_music(&"victory", 0.0)
	a._current.player.seek(15.6)
	await _wall(0.3)
	_expect(a.current_music() == &"" and a.handoff_left() == 0.0, "a jingle that has ended is no jingle (%s)" % a.current_music())
	a.play_music(&"hub", -1.0, true)
	_expect(a.current_music() == &"hub", "so a tune asked for after it starts at once")
	# The ended jingle's voice is the first one that is not sounding, so the tune may play on that very voice: the fade-out of the
	# old track must not take the new one down with it (a hidden browser tab hands over late enough to hit this).
	await _gsec(1.2)
	_expect(a.current_music() == &"hub" and a.music_voices_playing() == 1, "and it is still playing when the fade has run (%s, %d voices)" % [a.current_music(), a.music_voices_playing()])
	a.stop_music(0.0)
	# The web lock keeps the tune that was asked for after a jingle, as it keeps any other.
	a.unlocked = false
	a.play_music(&"hub", -1.0, true)
	_expect(a._wanted == &"hub" and not a._waiting, "locked: the tune is kept and does not wait")
	a._on_first_input()
	_expect(a.current_music() == &"hub", "and the first key starts it")
	a.stop_music(0.0)

	# The web lock: nothing plays before the first key, the wanted track starts on it.
	a.unlocked = false
	a.play_music(&"hub")
	_expect(a.music_voices_playing() == 0, "locked: the music waits")
	_expect(not a.sfx(&"hit"), "locked: a sound is dropped")
	a._on_first_input()
	_expect(a.unlocked and a.current_music() == &"hub", "the first key starts the track that was asked for")
	a.stop_music(0.0)
	# A fade asked for while locked is kept for the first key, and a track's own `fade` (the title's) is the default.
	a.unlocked = false
	a.play_music(&"hub", 3.0)
	a._on_first_input()
	await _gsec(0.3)
	_expect(float(a._current.player.volume_linear) < 0.5, "the fade asked for before the unlock is kept (%.2f at 0.3 s of 3 s)" % float(a._current.player.volume_linear))
	a.stop_music(0.0)
	_expect(is_equal_approx(float(a.tracks[&"title"].fade), 0.1) and float(a.tracks[&"hub"].fade) < 0.0, "the title has a 0.1 s fade of its own and the others use the default")

	# Sounds: cooldown, the pool, voices per sound, cuts, play once.
	_sounds.clear()
	_expect(a.sfx(&"hit") and not a.sfx(&"hit"), "a sound inside its cooldown is dropped")
	_expect(not a.sfx(&"no_such_sound"), "an unknown sound is refused")
	_expect(await _bus_peak("SFX", 0.25) > -60.0, "sound reaches the SFX bus")
	await _wall(0.2)
	var hit_voices := 0
	for i in 4:
		a.sfx(&"hit")
		await _wall(0.05)
	for i in a._pool.size():
		hit_voices += int(a._pool_ids[i] == &"hit" and a._pool[i].playing)
	_expect(hit_voices <= 2, "a sound never holds more voices than its row (%d of 2)" % hit_voices)
	await _wall(0.3)
	a.sfx(&"like_earned")
	await _wall(0.1)
	_expect(a.sfx_playing(&"like_earned"), "like_earned sounds")
	a.sfx(&"rank_up")
	_expect(not a.sfx_playing(&"like_earned") and a.sfx_playing(&"rank_up"), "rank_up cuts the like_earned under it")
	var busy := 0
	for id: StringName in a.sounds:
		a.sfx(id)
		busy += 1
	_expect(busy == 28 and a._pool.size() == _game.const_int("AUDIO_SFX_POOL"), "all 28 sounds at once need no more than the pool (%d players)" % a._pool.size())
	var playing := 0
	for player: AudioStreamPlayer in a._pool:
		playing += int(player.playing)
	_expect(playing <= a._pool.size() and playing > 0, "the pool is busy but not over its size (%d)" % playing)
	for id: StringName in a.sounds:
		_expect(a.sounds[id].stream.loop_mode == AudioStreamWAV.LOOP_DISABLED, "%s plays once (its loop mode is off)" % id)
	await _wall(1.5)
	_expect(not a.sfx_playing(&"fan_whirr") and not a.sfx_playing(&"points_tick"), "fan_whirr, which carries a loop in its file, has ended on its own")
	# Pitch per speaker.
	var names := ["Stammisen", "Moderatorn", "Grindvakten", "Kassören", "Snubben", "swec-gubben", "Mannen", "Fröken"]
	var pitches := {}
	for speaker in names:
		var pitch: float = a.pitch_for(speaker)
		pitches[snappedf(pitch, 0.001)] = true
		_expect(pitch >= 0.8 - 0.0001 and pitch <= 1.3 + 0.0001, "%s has a pitch between 0.8 and 1.3 (%.3f)" % [speaker, pitch])
		_expect(is_equal_approx(pitch, a.pitch_for(speaker)), "%s gets the same pitch every time" % speaker)
	_expect(a.pitch_for("") == 1.0, "the narrator's blip is at pitch 1")
	_expect(pitches.size() >= 4, "eight speakers share at least four different pitches (%d)" % pitches.size())
	_marks.append("manager")


## The number of music voices, from the autoload (a const of the script).
const Audio_VOICES := 3


# ---- part 3: sliders and pause ----

func _check_volume() -> void:
	var a := _audio
	var music := AudioServer.get_bus_index("Music")
	var sfx := AudioServer.get_bus_index("SFX")
	var base_music: float = _game.const_float("AUDIO_MUSIC_GAIN_DB")
	var base_sfx: float = _game.const_float("AUDIO_SFX_GAIN_DB")
	_expect(a.get_volume(&"Music") == 1.0 and a.get_volume(&"SFX") == 1.0, "the sliders start at 100%")
	_expect(is_equal_approx(AudioServer.get_bus_volume_db(music), base_music) and is_equal_approx(AudioServer.get_bus_volume_db(sfx), base_sfx), "at 100%% the buses sit at the base levels (%.1f, %.1f dB)" % [AudioServer.get_bus_volume_db(music), AudioServer.get_bus_volume_db(sfx)])
	var heard: Array = []
	a.volume_changed.connect(func(bus: StringName, value: float) -> void: heard.append([String(bus), value]))
	a.set_volume(&"Music", 0.5)
	_expect(is_equal_approx(AudioServer.get_bus_volume_db(music), base_music + linear_to_db(0.5)), "half the Music slider is -6 dB under its base (%.2f dB)" % AudioServer.get_bus_volume_db(music))
	_expect(heard == [["Music", 0.5]], "volume_changed says which bus and to what (%s)" % str(heard))
	a.set_volume(&"SFX", 0.0)
	_expect(AudioServer.is_bus_mute(sfx), "0 mutes the SFX bus")
	a.sfx(&"error")
	await _wall(0.2)
	_expect(await _bus_peak("SFX", 0.2) < -80.0, "and a sound is not heard on it")
	a.set_volume(&"SFX", 7.0)
	_expect(a.get_volume(&"SFX") == 1.0 and not AudioServer.is_bus_mute(sfx), "a value over 1 is 1 and unmutes")
	a.set_volume(&"Music", -3.0)
	_expect(a.get_volume(&"Music") == 0.0, "a value under 0 is 0")
	a.set_volume(&"Music", 1.0)
	a.set_volume(&"Nonsense", 0.3)
	_expect(a.get_volume(&"Music") == 1.0 and a.get_volume(&"Nonsense") == 1.0, "a bus that does not exist changes nothing")

	# The pause makes the music quieter and the music goes on.
	a.play_music(&"hub", 0.0)
	await _wall(0.3)
	var pos := float(a.music_position())
	_game.set_paused(true)
	_expect(is_equal_approx(AudioServer.get_bus_volume_db(music), base_music + _game.const_float("AUDIO_PAUSE_DUCK_DB")), "paused: the Music bus is %.0f dB lower (%.2f dB)" % [_game.const_float("AUDIO_PAUSE_DUCK_DB"), AudioServer.get_bus_volume_db(music)])
	await _wall(0.3)
	_expect(float(a.music_position()) > pos + 0.2, "and the music goes on under the pause")
	_game.set_paused(false)
	_expect(is_equal_approx(AudioServer.get_bus_volume_db(music), base_music), "unpaused: back to the base level")
	a.stop_music(0.0)

	# The settings file: written once the slider rests, read back, and beside what else the file holds.
	var cfg := ConfigFile.new()
	cfg.set_value("other", "kept", 5)
	cfg.save(SETTINGS_PATH)
	a.persist = true
	a.set_volume(&"SFX", 0.4)
	a.set_volume(&"SFX", 0.3)
	_expect(not FileAccess.get_file_as_string(SETTINGS_PATH).contains("sfx"), "nothing is written while the slider moves")
	await _wall(a.SAVE_DELAY_SEC + 0.3)
	cfg = ConfigFile.new()
	_expect(cfg.load(SETTINGS_PATH) == OK and is_equal_approx(float(cfg.get_value("audio", "sfx", -1.0)), 0.3) and is_equal_approx(float(cfg.get_value("audio", "music", -1.0)), 1.0), "the sliders are in the file once it rests")
	_expect(int(cfg.get_value("other", "kept", 0)) == 5, "and whatever else the file held is kept")
	a._volumes[&"SFX"] = 1.0
	a._load_settings()
	_expect(is_equal_approx(a.get_volume(&"SFX"), 0.3), "a start reads them back")
	a.persist = false
	a.set_volume(&"SFX", 1.0)
	_marks.append("volume")


# ---- the game ----

func _setup_game() -> void:
	_audio.stop_music(0.0)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await _frames(4)
	_ow = _main.get_node("ModeHost").get_child(0)
	_director = _main.get_node_or_null("AudioDirector")
	_hud = _main.get_node("Ui/Hud")
	_trade = _main.get_node("Trade")
	_cheat = _main.get_node("Cheat")


func _check_game() -> void:
	var a := _audio
	_expect(_director != null, "Main holds the AudioDirector")
	_expect(_main.get_child(_main.get_child_count() - 1).name == &"Session" and _director.get_index() < _main.get_node("Session").get_index(), "and it sits before the Session, which stays last")
	_expect(_profile.in_game and _ow.room.id == "S1", "a new game starts in S1")
	_expect(a.current_music() == &"hub", "S1 plays the hub tune (%s)" % a.current_music())
	var pos := float(a.music_position())
	await _wall(0.2)
	_ow.start("MAP", Vector2i(26, 38), Vector2i.DOWN)
	await _frames(2)
	_expect(a.current_music() == &"hub" and a.music_voices_playing() == 1 and float(a.music_position()) > pos, "the map is still the hub: the tune goes on")
	var wanted := {"M1": "marknad", "D1": "hardware_stationara", "G1": "hardware_grafikkort", "K1": "hardware_kylning", "O1": "ovriga", "F1": "hub", "M2": "marknad", "D2": "hardware_stationara", "K3": "hardware_kylning"}
	var order: Array[String] = ["M1", "D1", "G1", "K1", "O1", "F1", "M2", "D2", "K3"]
	for room_id in order:
		_sounds.clear()
		_ow.start(room_id)
		await _gsec(0.4)
		_expect(a.current_music() == StringName(wanted[room_id]) and a.music_voices_playing() == 1, "%s plays %s (%s)" % [room_id, wanted[room_id], a.current_music()])
		_expect(not _heard("door"), "entering %s by a warp is no door" % room_id)
	# The hardware rooms swap inside their group at the same position.
	_ow.start("D1")
	await _wall(1.2)
	var d_pos := float(a.music_position())
	_ow.start("G1")
	_expect(d_pos > 1.0 and absf(float(a.music_position()) - d_pos) < 0.3, "D1 to G1 keeps the position of the tune (%.2f s, then %.2f s)" % [d_pos, float(a.music_position())])
	await _gsec(0.3)
	# Real doors: the pager S1 to the map (same area, the tune goes on) and the link of the map to M1 (another area, another tune).
	for leg in [["S1", "MAP", &"hub", Vector2i(8, 9)], ["MAP", "M1", &"marknad", Vector2i(7, 38)]]:
		_ow.start(leg[0], leg[3], Vector2i.UP)
		await _gsec(0.4)
		var door := {}
		for tile: Vector2i in _ow.room.doors:
			if _ow.room.doors[tile].to == leg[1]:
				door = _ow.room.doors[tile]
		_expect(not door.is_empty(), "%s has a door to %s" % [leg[0], leg[1]])
		if door.is_empty():
			continue
		await _wall(0.15)  # a sound's cooldown counts real time, which a fixed-fps run does not match
		_sounds.clear()
		_ow._take_door(door)
		var guard := 0
		while _ow.room.id != leg[1] and guard < 300:
			await process_frame
			guard += 1
		await _gsec(0.5)
		_expect(_heard("door"), "the door from %s to %s makes the door sound (%s)" % [leg[0], leg[1], str(_sounds)])
		_expect(a.current_music() == leg[2] and a.music_voices_playing() == 1, "and %s plays behind it (%s)" % [leg[1], a.current_music()])
		await _close_dialogue()  # Marknad greets whoever walks in
	_ow.start("S1", Vector2i(3, 9), Vector2i.UP)
	await _gsec(0.4)
	_marks.append("game")


func _check_battle() -> void:
	var a := _audio
	_ow.start("D2", Vector2i(10, 9), Vector2i.UP)
	await _gsec(0.4)
	_expect(a.current_music() == &"hardware_stationara", "D2 plays the Stationära tune before the fight")
	# A fight won: the fight's own tune, the sounds of its events, the jingle at the result screen, then the area again.
	_tracks.clear()
	_sounds.clear()
	_profile.set_hp(_profile.max_hp)
	_em.start({"kind": "wild", "zone_id": "D2", "mode": "battle", "enemy_id": "troll_bait", "level": 1, "seed": 5, "fast": true})
	await _frames(2)
	_expect(_heard("error") and _director.routes["start"]["wild"] == "error", "the flash of a wild encounter has its sound")
	var battle: Node = await _mode_ready()
	_expect(battle != null, "the battle opens")
	if battle == null:
		_marks.append("battle")
		return
	_expect(_tracks == ["battle"] and a.current_music() == &"battle", "the fight plays the battle tune (%s)" % str(_tracks))
	for signal_name in [&"event_played", &"sfx", &"jingle"]:
		var wired := false
		for connection: Dictionary in battle.get_signal_connection_list(signal_name):
			wired = wired or connection.callable.get_object() == _director
		_expect(wired, "the director is wired to the battle's %s" % signal_name)
	# The menu: the cursor moves with a sound, A confirms with another.
	_sounds.clear()
	await _press(&"btn_down")
	await _press(&"btn_up")
	_expect(_heard("menu_move") and not _heard("menu_select"), "the menu cursor makes menu_move (%s)" % str(_sounds))
	var cursor_before := int(battle.cursor)
	var guard := 0
	while _em.running and guard < 900:
		if is_instance_valid(battle) and battle.state == 1 and battle.rules.outcome.is_empty():
			battle.choose("attack")
		await process_frame
		guard += 1
	_expect(not _em.running, "the fight ends (dialogue %s '%s', state %s, outcome %s)" % [_dialogue.active, String(_dialogue._box.get_node("%Text").text), battle.state if is_instance_valid(battle) else "gone", battle.rules.outcome if is_instance_valid(battle) else ""])
	await _gsec(0.4)
	_expect(cursor_before == 0, "the cursor was back on the first row")
	# The result screen was skipped at once, but the jingle is not cut: the area's tune waits for it and comes in at its handoff.
	_expect(_tracks == ["battle", "victory"] and a.current_music() == &"victory" and a._waiting and a._wanted == &"hardware_stationara", "the jingle plays on after the fight, the area tune waits (%s)" % str(_tracks))
	a._current.player.seek(float(a.tracks[&"victory"].handoff) - 0.3)
	await _wall(0.6)
	_expect(_tracks == ["battle", "victory", "hardware_stationara"], "the tunes went battle, victory, then the area again (%s)" % str(_tracks))
	_expect(a.current_music() == &"hardware_stationara", "and the area tune plays now (%s)" % a.current_music())
	_expect(_heard("hit") and _heard("enemy_defeated"), "the events of the fight made sound (%s)" % str(_sounds.map(func(s: Array) -> String: return s[0])))
	_expect(_director.unmapped.is_empty(), "no battle event was without a route (%s)" % str(_director.unmapped))

	# A fight lost: no jingle, and the tune that returns is the one of the room the player wakes in.
	_tracks.clear()
	_sounds.clear()
	_ow.start("D2", Vector2i(10, 9), Vector2i.UP)
	await _gsec(0.3)
	_em.start({"kind": "wild", "zone_id": "D2", "mode": "battle", "enemy_id": "troll_bait", "level": 1, "seed": 5, "fast": true})
	battle = await _mode_ready()
	_expect(battle != null, "a second battle opens")
	if battle != null:
		battle.rules.hp = 1
		battle.rules.e_atk = 500
		battle.rules.forced = {"hit": true, "crit": false, "var": 1.0, "flee": false, "drop": false}
		guard = 0
		while _em.running and guard < 900:
			if is_instance_valid(battle) and battle.state == 1 and battle.rules.outcome.is_empty():
				battle.choose("attack")
			await process_frame
			guard += 1
	_expect(not _em.running, "the lost fight ends")
	await _gsec(0.4)
	_expect(not _tracks.has("victory"), "a defeat has no jingle (%s)" % str(_tracks))
	_expect(_heard("award_avoid"), "the player going down makes the Undvik sound (%s, tracks %s)" % [str(_sounds.map(func(x: Array) -> String: return x[0])), str(_tracks)])
	_expect(a.current_music() == _director.area_track(_ow.room.area), "the music that returns is the one of the room the player woke in (%s in %s)" % [a.current_music(), _ow.room.id])
	_marks.append("battle")


func _check_stage() -> void:
	var a := _audio
	_ow.start("S1", Vector2i(3, 9), Vector2i.UP)
	await _gsec(0.3)
	_tracks.clear()
	_sounds.clear()
	_em.start({"kind": "boss", "stage_id": "B1", "mode": "stage"})
	await _frames(2)
	_expect(_heard("dialup_burst"), "the flash of a boss link has its own sound")
	var stage: Node = await _mode_ready()
	_expect(stage != null and stage.get("phase") != null, "boss stage 1 opens")
	if stage == null:
		_marks.append("stage")
		return
	await _gsec(0.4)
	_expect(a.current_music() == &"boss_stage" and _tracks == ["boss_stage"], "B1 plays the stage tune (%s)" % str(_tracks))
	# Jump and stomp come from the player; the stage's own names go straight to the sounds.
	var press := {"on": false}
	stage.player.input_source = func() -> Dictionary: return {"dir": 0, "pressed": press.on, "held": press.on}
	for i in 40:
		stage.player.tick(1.0 / 60.0, stage.world, true)
	_expect(stage.player.body.on_floor, "the mascot stands on the floor")
	_sounds.clear()
	press.on = true
	stage.player.tick(1.0 / 60.0, stage.world, true)
	press.on = false
	_expect(_heard("jump"), "a jump makes the jump sound (%s)" % str(_sounds))
	_sounds.clear()
	for i in 6:
		stage.player.tick(1.0 / 60.0, stage.world, true)
	_expect(not _heard("jump"), "and the jump sound is not repeated on the way up")
	stage.player.stomp_bounce()
	_expect(_heard("stomp"), "a stomp bounce makes the stomp sound")
	await _wall(0.2)
	_sounds.clear()
	stage.sfx.emit(&"hurt")
	stage.sfx.emit(&"like_earned")
	_expect(_heard("hurt") and _heard("like_earned"), "a name the stage emits plays that file (%s)" % str(_sounds))
	# The clear card brings the jingle; the area tune comes back after the stage.
	stage._clear()
	_expect(a.current_music() == &"victory" and _tracks == ["boss_stage", "victory"], "the clear card plays the victory jingle (%s)" % str(_tracks))
	await _gsec(0.8)
	await _press(&"btn_a")
	var guard := 0
	while _em.running and guard < 600:
		await process_frame
		guard += 1
	await _gsec(0.4)
	_expect(not _em.running and _tracks.back() == "victory" and a.current_music() == &"victory" and a._wanted == &"hub", "after the stage the clear card's jingle plays on, the hub tune waits (%s)" % str(_tracks))
	a._current.player.seek(float(a.tracks[&"victory"].handoff) - 0.3)
	await _wall(0.6)
	_expect(_tracks.back() == "hub" and a.current_music() == &"hub", "and the hub tune comes in at its handoff (%s)" % str(_tracks))
	# The first clear of B1 leaves Stortrollet's reply in the thread on the overworld (Session); it is read before the next stage.
	var wait := 0
	while not _dialogue.active and wait < 120:
		await process_frame
		wait += 1
	_expect(_dialogue.active and _dialogue.current_speaker() == Loc.text("boss_troll_reply_title"), "the clear leaves Stortrollet's reply on the overworld (%s)" % _dialogue.current_speaker())
	await _close_dialogue()
	# The last stage has the last tune.
	_tracks.clear()
	_em.start({"kind": "boss", "stage_id": "B4", "mode": "stage"})
	stage = await _mode_ready()
	await _gsec(0.4)
	_expect(a.current_music() == &"final_boss" and _tracks == ["final_boss"], "B4 plays the final boss tune (%s)" % str(_tracks))
	await _end_mode({"outcome": "fail", "hp": 10})
	await _gsec(0.4)
	_expect(_tracks.back() == "hub", "and a failed stage goes back to the hub tune without a jingle (%s)" % str(_tracks))
	_marks.append("stage")


func _check_hooks() -> void:
	var a := _audio
	_ow.start("S1", Vector2i(12, 9), Vector2i.DOWN)
	await _gsec(0.3)
	# The signals the director listens to are connected.
	for pair in [[_ow.door_blocked, "door_blocked"], [_ow.pickup_collected, "pickup_collected"], [_ow.pickup_blocked, "pickup_blocked"], [_ow.hazard_stepped, "hazard_stepped"],
			[_trade.bought, "Trade.bought"], [_trade.sold, "Trade.sold"], [_trade.gate_opened, "Trade.gate_opened"], [_trade.npc_gave, "Trade.npc_gave"], [_trade.screen.sfx, "TradeScreen.sfx"],
			[_cheat.activated, "Cheat.activated"], [_hud.banner_shown, "Hud.banner_shown"], [_dialogue.blip, "Dialogue.blip"], [_dialogue.sfx, "Dialogue.sfx"],
			[_profile.likes_changed, "Profile.likes_changed"], [_profile.points_changed, "Profile.points_changed"]]:
		var linked := false
		for connection: Dictionary in pair[0].get_connections():
			linked = linked or connection.callable.get_object() == _director or connection.callable.get_object() == a
			if not linked and connection.callable.is_custom():
				linked = String(connection.callable.get_method()).is_empty() and str(connection.callable).contains("audio_director")
		_expect(linked, "%s reaches the director or Audio" % pair[1])
	# Typing makes the blip, at the pitch of the speaker, and the choice makes its sounds.
	_sounds.clear()
	_dialogue.say(["ui_ok"], {"speaker": "ui_player_name"})
	await _frames(4)
	var typed: Array = _sounds.filter(func(s: Array) -> bool: return s[0] == "dialogue_blip")
	_expect(_dialogue.current_speaker() == Loc.text("ui_player_name"), "the dialogue knows the speaker (%s)" % _dialogue.current_speaker())
	await _wall(0.5)
	typed = _sounds.filter(func(s: Array) -> bool: return s[0] == "dialogue_blip")
	_expect(not typed.is_empty() and is_equal_approx(typed[0][1], a.pitch_for(Loc.text("ui_player_name"))), "typing makes dialogue_blip at the pitch of the speaker (%d blips)" % typed.size())
	await _close_dialogue()
	_sounds.clear()
	var picked := [-2]
	var ask := func() -> void: picked[0] = await _dialogue.ask("ui_tone_prompt", ["ui_tone_saklig", "ui_tone_syrlig"], {})
	ask.call()
	await _wall(1.2)
	await _press(&"btn_down")
	_expect(_heard("menu_move"), "moving the choice cursor makes menu_move")
	await _press(&"btn_a")
	_expect(_heard("menu_select") and picked[0] == 1, "choosing makes menu_select (%d)" % picked[0])
	await _close_dialogue()
	# Likes and Points: the sounds of the gains, none for a loss; a rank-up plays the jingle once its banner shows.
	_sounds.clear()
	_profile.add_likes(3)
	_expect(_heard("like_earned"), "Likes earned make like_earned")
	_sounds.clear()
	_profile.spend_likes(2)
	_expect(_sounds.is_empty(), "Likes spent make no sound")
	await _wall(0.2)
	_sounds.clear()
	_profile.add_points(1)
	_expect(_heard("points_tick"), "Points earned make points_tick")
	await _wall(0.2)
	_sounds.clear()
	var rank := int(_profile.rank)
	_profile.add_points(int(_profile.threshold(rank + 1)) - int(_profile.points))
	await _frames(6)
	_expect(_profile.rank == rank + 1 and _heard("rank_up"), "a rank-up plays the rank_up jingle with its banner (%s)" % str(_sounds.map(func(s: Array) -> String: return s[0])))
	_expect(not a.sfx_playing(&"points_tick") and not a.sfx_playing(&"like_earned"), "and it cut the gain sounds under it")
	await _wall(1.1)
	# Marknad and the gate.
	_sounds.clear()
	_trade.bought.emit("l", {"outcome": "delivered", "price": 5, "item_id": "x", "grade": "bra_produkt", "refund": 0})
	_expect(_heard("buy") and not _heard("award_avoid"), "a purchase makes buy")
	await _wall(0.15)
	_sounds.clear()
	_trade.bought.emit("l", {"outcome": "scam", "price": 5, "item_id": "x", "grade": "undvik", "refund": 0})
	_expect(_heard("award_avoid") and not _heard("buy"), "a scam makes the Undvik sound, not the purchase")
	await _wall(0.15)
	_sounds.clear()
	_trade.bought.emit("l", {"outcome": "bot", "price": 5, "item_id": "x", "grade": "", "refund": 0})
	_expect(_heard("award_avoid"), "a bot account makes the Undvik sound too")
	await _wall(0.15)
	_sounds.clear()
	_trade.sold.emit({"item_id": "x", "grade": "bra_produkt", "price": 4})
	_expect(_heard("sell"), "a sale makes sell")
	await _wall(0.15)
	_sounds.clear()
	_trade.npc_gave.emit("overklockaren", "con_voltpryl")
	_expect(_heard("like_earned") and not _heard("buy"), "the free Voltpryl sounds like a pickup and not like a purchase")
	await _wall(0.15)
	_sounds.clear()
	_trade.gate_opened.emit()
	_expect(_heard("door"), "the Crysis gate opening makes the door sound")
	await _wall(0.2)
	# The overworld's own events.
	_sounds.clear()
	_ow.door_blocked.emit("boss:1")
	_expect(_heard("error"), "a locked door makes error")
	await _wall(0.1)
	_sounds.clear()
	_ow.hazard_stepped.emit(0.1, "vent")
	_expect(_heard("hurt"), "a hazard step makes hurt")
	_expect(_director.event(&"pickup") and _director.event(&"pickup_blocked"), "pickup and pickup_blocked are events with sounds")
	await _wall(0.2)
	# The cheat: on, and the same sound lower for off.
	_sounds.clear()
	_cheat.activated.emit(true, true)
	var on: Array = _sounds.filter(func(s: Array) -> bool: return s[0] == "cheat_on")
	_expect(on.size() == 1 and is_equal_approx(on[0][1], 1.0), "the cheat turning on makes cheat_on at pitch 1")
	await _wall(0.1)
	_sounds.clear()
	_cheat.activated.emit(false, false)
	var off: Array = _sounds.filter(func(s: Array) -> bool: return s[0] == "cheat_on")
	_expect(off.size() == 1 and is_equal_approx(off[0][1], _game.const_float("AUDIO_CHEAT_OFF_PITCH")), "and turning off makes it lower (%s)" % str(off))
	await _wall(0.2)
	# The Moderator: the sting when he appears, the chime when the player gets away (not the Like sound it stood in with), the hammer when not.
	for pair in [["building", "mod_escape"], ["road", "mod_escape"], ["caught", "ban_hammer"]]:
		_sounds.clear()
		_director._on_chase_ended(pair[0])
		_expect(_heard(pair[1]) and not _heard("like_earned"), "a chase that ends '%s' makes %s (%s)" % [pair[0], pair[1], str(_sounds.map(func(s: Array) -> String: return s[0]))])
		await _wall(0.2)
	_sounds.clear()
	_director._on_chase_ended("cancelled")
	_expect(_sounds.is_empty(), "and a chase that is only cancelled makes no sound")
	_director.refresh()
	await _gsec(0.3)
	_expect(a.current_music() == _director.area_track(_ow.room.area), "the map's tune is back after the chases (%s)" % a.current_music())
	_sounds.clear()
	_director._on_chase_started()
	_expect(_heard("mod_alert") and a.current_music() == &"chase", "he appears with his sting and the chase tune")
	_director.refresh()
	await _gsec(0.3)
	# An event or a battle fx with no route is a warning and a list, not a crash.
	_expect(not _director.play_route("event", "no_such_event"), "an event without a route plays nothing")
	_director._on_battle_event({"fx": "no_such_fx"})
	_expect(_director.unmapped == ["no_such_fx"], "and a battle event without a route is listed")
	_marks.append("hooks")


# ---- part 8: the title, the menus and the settings (S11) ----

func _check_title() -> void:
	var a := _audio
	_main.queue_free()
	await _frames(3)
	a.stop_music(0.0)
	_save.delete()
	_settings.load_settings()
	_tracks.clear()
	_sounds.clear()
	await _boot(true)
	var title: Node = _menus.title
	_expect(not _profile.in_game and title.is_open, "the title runs with no game")
	_expect(a.current_music() == &"title" and _tracks == ["title"], "the title plays its own theme (%s)" % str(_tracks))
	await _key(KEY_SHIFT)  # any key leaves the prompt
	await _wall(0.1)
	_sounds.clear()
	await _key(KEY_DOWN)
	_expect(_heard("menu_move") and title.menu.index == 1, "a cursor move in the title makes menu_move (%s)" % str(_sounds))
	await _wall(0.1)
	await _key(KEY_Z)
	var settings: Node = _menus.settings
	_expect(settings.is_open and _heard("menu_select"), "Inställningar opens with menu_select")
	# The sliders hand their volume to Audio (Settings -> Audio.set_volume). The music is its own sample; the sound slider
	# plays menu_move so the new level is heard.
	await _wall(0.1)
	_sounds.clear()
	var music_step: int = _settings.music
	_expect(music_step == _game.const_int("SET_VOLUME_STEPS"), "the slider starts at the top: Audio's own 100%% (%d)" % music_step)
	await _key(KEY_LEFT)
	_expect(_settings.music == music_step - 1 and not _heard("menu_move"), "the music slider moves with no sound of its own (%s)" % str(_sounds))
	_expect(is_equal_approx(a.get_volume(&"Music"), (music_step - 1) / float(_game.const_int("SET_VOLUME_STEPS"))), "and Audio holds the new music volume (%.2f)" % a.get_volume(&"Music"))
	_expect(is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Music")), _game.const_float("AUDIO_MUSIC_GAIN_DB") + linear_to_db(a.get_volume(&"Music"))), "on the Music bus")
	await _wall(0.1)
	await _key(KEY_DOWN)
	await _wall(0.1)
	_sounds.clear()
	var sfx_step: int = _settings.sfx
	await _key(KEY_LEFT)
	_expect(_settings.sfx == sfx_step - 1 and _heard("menu_move"), "the sound slider plays a sound so the level is heard (%s)" % str(_sounds))
	_expect(is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"SFX")), _game.const_float("AUDIO_SFX_GAIN_DB") + linear_to_db((sfx_step - 1) / float(_game.const_int("SET_VOLUME_STEPS")))), "and that sound is on the SFX bus at the new step")
	await _key(KEY_X)
	_expect(not settings.is_open and title.menu.active, "B closes the settings")
	await _key(KEY_UP)
	_expect(title.menu.index == 0, "the cursor is on Nytt spel")
	await _wall(0.1)
	_sounds.clear()
	_tracks.clear()
	var started := []
	_menus.started.connect(func(kind: StringName) -> void: started.append(kind))
	await _key(KEY_Z)
	_expect(_heard("menu_select"), "Nytt spel makes menu_select")
	_expect(await _until(func() -> bool: return _heard("new_game"), 2.0) and _heard_at("menu_select") < _heard_at("new_game"), "and then its own boot chime new_game (%s)" % str(_sounds))
	_expect(await _until(func() -> bool: return started.size() == 1, 8.0), "a new game starts")
	await _gsec(0.5)
	_expect(_tracks == ["hub"] and a.current_music() == &"hub" and a.music_voices_playing() <= 2, "and the hub tune takes over from the title theme (%s)" % str(_tracks))
	await _gsec(0.5)
	_expect(a.music_voices_playing() == 1, "with one voice left")

	# A pause over the game: the menu has its sounds and the music is quieter; the pause key resumes.
	await _key(KEY_ESCAPE)
	_expect(root.get_tree().paused and _menus.pause_menu.is_open, "the pause key opens the pause menu")
	_expect(is_equal_approx(_duck_db(), _game.const_float("AUDIO_PAUSE_DUCK_DB")), "and the music is quieter under it (%.1f dB)" % _duck_db())
	await _wall(0.1)
	_sounds.clear()
	await _key(KEY_DOWN)
	_expect(_heard("menu_move"), "the pause menu's cursor makes menu_move")
	await _key(KEY_ESCAPE)
	_expect(await _until(func() -> bool: return not root.get_tree().paused, 3.0) and is_equal_approx(_duck_db(), 0.0), "the pause key resumes and the music is back at its level")

	# Back to the title: the scene starts over, the Audio node stays, and the title theme crossfades in.
	_tracks.clear()
	var old_id := _main.get_instance_id()
	_main.call("return_to_title")
	_expect(await _until(func() -> bool: return current_scene != null and current_scene.get_instance_id() != old_id, 5.0), "the scene is reloaded")
	_main = current_scene
	_attach()
	await _gsec(1.0)
	_expect(_menus.title.is_open and a.current_music() == &"title" and _tracks == ["title"], "the title theme comes back (%s)" % str(_tracks))
	_expect(a.music_voices_playing() == 1 and is_equal_approx(_duck_db(), 0.0), "with one voice and no duck")
	_marks.append("title")


# ---- helpers ----

## Where in `_sounds` the first sound `id` stands, -1 when it was not heard.
func _heard_at(id: String) -> int:
	for i in _sounds.size():
		if _sounds[i][0] == id:
			return i
	return -1


func _heard(id: String) -> bool:
	for entry: Array in _sounds:
		if entry[0] == id:
			return true
	return false


## The loudest peak the bus shows over `seconds` of real time (dB; -200 when nothing sounds).
func _bus_peak(bus: String, seconds: float) -> float:
	var index := AudioServer.get_bus_index(bus)
	var best := -200.0
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame
		best = maxf(best, maxf(AudioServer.get_bus_peak_volume_left_db(index, 0), AudioServer.get_bus_peak_volume_right_db(index, 0)))
	return best


## How far the Music bus sits under the level its slider and AUDIO_MUSIC_GAIN_DB give: the pause's duck.
func _duck_db() -> float:
	var base: float = _game.const_float("AUDIO_MUSIC_GAIN_DB") + linear_to_db(maxf(_audio.get_volume(&"Music"), 0.001))
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Music")) - base


func _frames(n: int) -> void:
	for i in n:
		await process_frame


## Game seconds: what the fades and the tweens count.
func _gsec(seconds: float) -> void:
	var until := _clock.seconds + seconds
	while _clock.seconds < until:
		await process_frame


## Real seconds: what the streams count.
func _wall(seconds: float) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame


func _mode_ready() -> Node:
	var guard := 0
	while guard < 900:
		await process_frame
		guard += 1
		var mode: Node = _em.mode_node
		if mode != null and is_instance_valid(mode) and (mode.get("rules") != null or mode.get("data") != null or mode.get("phase") != null):
			if mode.get("state") != null and mode.state == 0:
				continue  # the battle's intro is still typing
			return mode
	return null


func _end_mode(result: Dictionary) -> void:
	var mode: Node = _em.mode_node
	if mode != null:
		mode.finished.emit(result)
	var guard := 0
	while _em.running and guard < 600:
		await process_frame
		guard += 1


## A press and a release through the input pipeline, dispatched at the start of the next frames, as real keys are.
func _press(action: StringName) -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame


func _close_dialogue() -> void:
	var guard := 0
	while _dialogue.active and guard < 400:
		if _dialogue._box.visible:
			await _press(&"btn_a")
		else:
			await process_frame
		guard += 1
	await process_frame


## A new Main (with or without the title), as `tools/check_s11.gd` boots one.
func _boot(show_title: bool) -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("show_title", show_title)
	root.add_child(_main)
	current_scene = _main
	await _frames(3)
	_attach()


## Finds the parts of the running Main (after a boot or a reload).
func _attach() -> void:
	_menus = _main.get_node("Menus")
	_ow = _main.get_node("ModeHost").get_child(0)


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


## Waits until `cond` holds or `sec` game seconds pass; returns whether it held.
func _until(cond: Callable, sec: float) -> bool:
	var until := _clock.seconds + sec
	while _clock.seconds < until:
		if cond.call():
			return true
		await process_frame
	return cond.call()


func _cleanup() -> void:
	for suffix in ["", ".bak", ".tmp", ".bad"]:
		DirAccess.remove_absolute(SAVE_PATH + suffix)
		DirAccess.remove_absolute(SETTINGS_PATH + suffix)
		DirAccess.remove_absolute(UI_SETTINGS_PATH + suffix)
