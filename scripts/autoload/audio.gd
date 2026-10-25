# res://scripts/autoload/audio.gd
extends Node
## S10: the audio manager (docs/GDD-tech.md section 19). Two buses, Music and SFX (default_bus_layout.tres), three music
## players that crossfade and a pool of SFX players. It plays what it is asked to and decides nothing about the game:
## `AudioDirector` knows which track belongs to which place and which sound to which event. The tables are
## data/audio_music.csv and data/audio_sfx.csv; the files are assets/audio/music/<id>.ogg and sfx/<id>.wav (P-07).
##
## Music: `play_music(id)` fades the old track out as the new one fades in. A track of a sync group (the three hardware
## tunes) starts at the position of the old one when the old one is in the same group. A track with `loop` 0 is a jingle:
## the music ducks under it quickly, and it plays once. Settings: `set_volume(bus, 0..1)`, kept in user://audio.cfg.
##
## A web build may only start audio after a key press (Game.first_input): until then a music request is kept (and starts
## on the key) and a sound is dropped.
##
## A web build plays a track as a sample, which means the browser gets the whole decoded track on a start, and that costs
## a hitch of 50 to 400 ms on a slow machine (measured in Chromium under software rendering, tools/smoke_s10_web.cjs).
## So the streams are loaded and registered as samples ahead of time, from the first frame on (`_warm_next`); after that a start
## costs a few tens of milliseconds on the same machine.

## The current track changed (the id of the new one, or &"" when the music stopped).
signal music_changed(id: StringName)
signal volume_changed(bus: StringName, value: float)
## A sound was handed to a player (not one that the cooldown dropped).
signal sfx_played(id: StringName, pitch: float)
## Every track is loaded and, on the web, registered as a sample (the checks and the smoke wait for it).
signal warmed

const BUS_MUSIC := &"Music"
const BUS_SFX := &"SFX"
const MUSIC_DIR := "res://assets/audio/music/"
const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_TABLE := "res://data/audio_music.csv"
const SFX_TABLE := "res://data/audio_sfx.csv"
const SETTINGS_PATH := "user://audio.cfg"
## Headless runs (the checks) get their own file, so they never read or write a player's volumes.
const HEADLESS_SETTINGS_PATH := "user://audio_headless.cfg"
## The current track, the one fading out, and one more for a change in the middle of a fade.
const MUSIC_VOICES := 3
const SAVE_DELAY_SEC := 0.6
## A slider below this is silence (the bus is muted).
const MUTE_BELOW := 0.001
## A playback position that is more than this behind the clock is a late report, and the clock is used (`_position_of`).
const POSITION_LAG_SEC := 0.3

class Voice:
	extends RefCounted
	var player: AudioStreamPlayer
	var id: StringName = &""
	## The track's own level (gain_db of the table), the volume the player fades to.
	var gain := 1.0
	var tween: Tween
	## When the player was started (`Time.get_ticks_msec`) and from where in the stream: the clock `_position_of` falls back on.
	var started_msec := 0
	var started_from := 0.0

## data/audio_music.csv: id -> {id, path, loop, sync, gain (linear)}.
var tracks: Dictionary[StringName, Dictionary] = {}
## data/audio_sfx.csv: id -> {id, stream, gain_db, cooldown, voices, cuts, last}.
var sounds: Dictionary[StringName, Dictionary] = {}
## False in a web build until the first key press.
var unlocked := true
## Checks turn this off (or point `settings_path` elsewhere) so a test never writes the player's settings.
var persist := true
var settings_path := HEADLESS_SETTINGS_PATH if DisplayServer.get_name() == "headless" else SETTINGS_PATH

## Tracks that are loaded and registered, with how long each took (microseconds); `warm_usec` is the sum.
var warm_usec_of: Dictionary[StringName, int] = {}
var warm_usec := 0

var _voices: Array[Voice] = []
var _current: Voice
var _wanted: StringName = &""
var _wanted_fade := -1.0
## True while `_wanted` waits for the jingle that sounds (`play_music(..., true)`); `_process` starts it at the handoff.
var _waiting := false
## Every stream, kept: a stream that nothing refers to is freed, and its registered sample with it.
var _streams: Dictionary[StringName, AudioStream] = {}
## Track ids still to warm: the ones a player meets first come first.
var _warm_queue: Array[StringName] = []
var _paused := false
var _pool: Array[AudioStreamPlayer] = []
var _pool_ids: Array[StringName] = []
var _pool_msec: Array[int] = []
var _volumes: Dictionary[StringName, float] = {BUS_MUSIC: 1.0, BUS_SFX: 1.0}
var _duck_db := 0.0
var _save_timer: Timer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # the music goes on under the pause
	_load_music_table()
	_load_sfx_table()
	_warm_queue.assign(tracks.keys())  # the table's order: the title and the hub first
	for i in MUSIC_VOICES:
		var voice := Voice.new()
		voice.player = _make_player(BUS_MUSIC)
		_voices.append(voice)
	for i in maxi(Game.const_int("AUDIO_SFX_POOL"), 1):
		_pool.append(_make_player(BUS_SFX))
		_pool_ids.append(&"")
		_pool_msec.append(0)
	_save_timer = Timer.new()
	_save_timer.one_shot = true
	_save_timer.wait_time = SAVE_DELAY_SEC
	_save_timer.timeout.connect(_save_settings)
	add_child(_save_timer)
	_load_settings()
	for bus in [BUS_MUSIC, BUS_SFX]:
		if AudioServer.get_bus_index(bus) < 0:
			push_error("Audio: the bus '%s' is missing (default_bus_layout.tres)." % bus)
		_apply_bus(bus)
	Game.pause_changed.connect(_on_pause_changed)
	if OS.has_feature("web") and not Game.input_unlocked:
		unlocked = false
		Game.first_input.connect(_on_first_input, CONNECT_ONE_SHOT)


# ---- music ----

## Starts the track `id`. The old track fades out over `fade` seconds as the new one fades in; a negative `fade` takes
## the track's own `fade` of the table, else AUDIO_MUSIC_FADE_SEC (AUDIO_JINGLE_DUCK_SEC for a jingle, AUDIO_SYNC_FADE_SEC
## between two tracks of a sync group).
## Asking for the track that already loops does nothing; &"" is `stop_music`.
## With `after_jingle` a jingle that sounds is played to the end of its music first: the track waits for the jingle's `handoff`
## and starts then, with the fade it was asked for. Any later call of `play_music` or `stop_music` takes the wait off.
func play_music(id: StringName, fade := -1.0, after_jingle := false) -> void:
	if id == &"":
		stop_music(fade)
		return
	if not tracks.has(id):
		push_error("Audio: no music '%s' in %s" % [id, MUSIC_TABLE])
		return
	_wanted = id
	_wanted_fade = fade
	_waiting = false
	if not unlocked:
		return
	if after_jingle and handoff_left() > 0.0:
		_waiting = true
		return
	var track := tracks[id]
	var old := _current
	if old != null and old.id == id and bool(track.loop) and old.player.playing:
		return
	var stream := _music_stream(id)
	if stream == null:
		return
	var seconds := fade
	var from := 0.0
	if old != null and old.player.playing and track.sync != &"" and tracks[old.id].sync == track.sync:
		from = _position_of(old)
		if fade < 0.0:
			seconds = Game.const_float("AUDIO_SYNC_FADE_SEC")
	if seconds < 0.0:
		seconds = float(track.fade)
	if seconds < 0.0:
		seconds = Game.const_float("AUDIO_MUSIC_FADE_SEC" if bool(track.loop) else "AUDIO_JINGLE_DUCK_SEC")
	var voice := _free_voice()
	voice.id = id
	voice.gain = float(track.gain)
	voice.player.stream = stream
	voice.player.volume_linear = 0.0
	voice.player.play(from)
	voice.started_msec = Time.get_ticks_msec()
	voice.started_from = from
	_fade(voice, voice.gain, seconds, false)
	if old != null and old != voice:  # a track that has played out (a jingle) leaves its voice free, and the new one may be on it
		_fade(old, 0.0, seconds, true)
	_current = voice
	music_changed.emit(id)


## Fades the music out (a negative `fade` takes AUDIO_MUSIC_FADE_SEC).
func stop_music(fade := -1.0) -> void:
	_wanted = &""
	_wanted_fade = -1.0
	_waiting = false
	if _current == null:
		return
	_fade(_current, 0.0, fade if fade >= 0.0 else Game.const_float("AUDIO_MUSIC_FADE_SEC"), true)
	_current = null
	music_changed.emit(&"")


## The track that sounds now, &"" when there is none (a jingle that has ended is none).
func current_music() -> StringName:
	return _current.id if _current != null and _current.player.playing else &""


## Seconds until the jingle that sounds hands over to a track that waits for it (`play_music` with `after_jingle`): its `handoff`
## in the table, else its end, minus where it is now. 0 when no jingle sounds or it is past that point.
func handoff_left() -> float:
	if _current == null or not _current.player.playing or bool(tracks[_current.id].loop):
		return 0.0
	var at := float(tracks[_current.id].handoff)
	if at < 0.0:
		at = _current.player.stream.get_length()
	return maxf(at - _position_of(_current), 0.0)


## Seconds into the current track (0 when there is none), counted from the loop's start.
func music_position() -> float:
	if _current == null or not _current.player.playing:
		return 0.0
	return _position_of(_current)


## How many music players sound, fading ones included (the checks look at it).
func music_voices_playing() -> int:
	var n := 0
	for voice in _voices:
		n += int(voice.player.playing)
	return n


# ---- sound effects ----

## Plays the sound `id` once at `pitch`. False when it was dropped: audio is locked, the sound is unknown, or its
## cooldown has not passed. A sound that is already at its `voices` takes over its oldest player; one that finds the
## whole pool busy takes the oldest player.
func sfx(id: StringName, pitch := 1.0) -> bool:
	if not unlocked:
		return false
	if not sounds.has(id):
		push_warning("Audio: no sound '%s' in %s" % [id, SFX_TABLE])
		return false
	var sound := sounds[id]
	var now := Time.get_ticks_msec()
	if now - int(sound.last) < int(sound.cooldown):
		return false
	sound.last = now
	for other: StringName in sound.cuts:
		_cut(other)
	var slot := _sfx_slot(id, int(sound.voices))
	var player := _pool[slot]
	player.stream = sound.stream
	player.pitch_scale = pitch
	player.volume_db = float(sound.gain_db)
	player.play()
	_pool_ids[slot] = id
	_pool_msec[slot] = now
	sfx_played.emit(id, pitch)
	return true


## The fixed pitch of a speaker's dialogue blip: an empty name (the narrator) is 1.0, every other name gets one of eight
## steps between AUDIO_BLIP_PITCH_MIN and AUDIO_BLIP_PITCH_MAX, the same one every time.
func pitch_for(speaker: String) -> float:
	if speaker.is_empty():
		return 1.0
	var low := Game.const_float("AUDIO_BLIP_PITCH_MIN")
	var high := Game.const_float("AUDIO_BLIP_PITCH_MAX")
	return low + (high - low) * float(speaker.hash() % 8) / 7.0


## True while a player still sounds `id`.
func sfx_playing(id: StringName) -> bool:
	for i in _pool.size():
		if _pool_ids[i] == id and _pool[i].playing:
			return true
	return false


# ---- volume ----

## The slider of a bus, 0 (silent) to 1 (the level of AUDIO_MUSIC_GAIN_DB or AUDIO_SFX_GAIN_DB). S11's settings use it.
func get_volume(bus: StringName) -> float:
	return _volumes.get(bus, 1.0)


func set_volume(bus: StringName, value: float) -> void:
	if bus != BUS_MUSIC and bus != BUS_SFX:
		push_warning("Audio: unknown bus '%s'" % bus)
		return
	_volumes[bus] = clampf(value, 0.0, 1.0)
	_apply_bus(bus)
	volume_changed.emit(bus, _volumes[bus])
	if persist:
		_save_timer.start()  # a slider moves many times; write once it rests


func _apply_bus(bus: StringName) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index < 0:
		return
	var value := get_volume(bus)
	var base := Game.const_float("AUDIO_MUSIC_GAIN_DB" if bus == BUS_MUSIC else "AUDIO_SFX_GAIN_DB")
	AudioServer.set_bus_mute(index, value < MUTE_BELOW)
	AudioServer.set_bus_volume_db(index, base + (_duck_db if bus == BUS_MUSIC else 0.0) + linear_to_db(maxf(value, MUTE_BELOW)))


func _load_settings() -> void:
	var file := ConfigFile.new()
	if not persist or file.load(settings_path) != OK:
		return
	_volumes[BUS_MUSIC] = clampf(float(file.get_value("audio", "music", 1.0)), 0.0, 1.0)
	_volumes[BUS_SFX] = clampf(float(file.get_value("audio", "sfx", 1.0)), 0.0, 1.0)


func _save_settings() -> void:
	var file := ConfigFile.new()
	file.load(settings_path)  # keeps whatever else a later system writes beside the two sliders
	file.set_value("audio", "music", _volumes[BUS_MUSIC])
	file.set_value("audio", "sfx", _volumes[BUS_SFX])
	if file.save(settings_path) != OK:
		push_warning("Audio: cannot write %s" % settings_path)


# ---- internals ----

func _on_first_input() -> void:
	unlocked = true
	if _wanted != &"":
		play_music(_wanted, _wanted_fade)


func _on_pause_changed(is_paused: bool) -> void:
	_paused = is_paused
	_duck_db = Game.const_float("AUDIO_PAUSE_DUCK_DB") if is_paused else 0.0
	_apply_bus(BUS_MUSIC)


## A pause that did not go through `Game.set_paused` (a scene reload sets `paused` straight) still ends the duck.
func _process(_delta: float) -> void:
	if get_tree().paused != _paused:
		_on_pause_changed(get_tree().paused)
	if _waiting and handoff_left() <= 0.0:
		play_music(_wanted, _wanted_fade)
	for i in mini(Game.const_int("AUDIO_WARM_TOUCH_PER_FRAME" if Game.touch else "AUDIO_WARM_PER_FRAME"), _warm_queue.size()):
		_warm_next()


func _make_player(bus: StringName) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus
	add_child(player)
	return player


## Where `voice` is in its stream, in seconds from the start of the loop for a loop. The web's sample playback keeps counting past
## the end of a loop, so the position is folded back; and it is reported late: Chromium showed 0 for the first second and then a
## position a second behind the sound, which the audio itself did not have (the tap of tools/smoke_s10_web.cjs hears the jingle's
## music end 13.6 s after its start, as the file says). The audio plays at its own speed, so the time since the start says where it is
## too, and it is used when the report is more than POSITION_LAG_SEC behind it. A report that is in step is kept, because the
## audio device's clock does not drift from it.
func _position_of(voice: Voice) -> float:
	var length := voice.player.stream.get_length()
	var reported := voice.player.get_playback_position()
	var by_clock := voice.started_from + float(Time.get_ticks_msec() - voice.started_msec) / 1000.0
	var behind := by_clock - reported
	if bool(tracks[voice.id].loop):
		behind = fposmod(behind + length * 0.5, length) - length * 0.5  # the distance round the loop, -L/2 to L/2
		reported = fposmod(reported, length)
		by_clock = fposmod(by_clock, length)
	return minf(by_clock if behind > POSITION_LAG_SEC else reported, length)


func _music_stream(id: StringName) -> AudioStream:
	if _streams.has(id):
		return _streams[id]
	var path := String(tracks[id].path)
	var stream := load(path) as AudioStream
	if stream == null:
		push_error("Audio: cannot load %s" % path)
		return null
	if "loop" in stream:  # AudioStreamOggVorbis: the import leaves it off, the table decides
		stream.set("loop", bool(tracks[id].loop))
	_streams[id] = stream
	return stream


## Loads the next track of the queue and, on the web, hands it to the browser as a sample now and not on its first start.
## AUDIO_WARM_PER_FRAME of them a frame (0 turns the warm-up off): each is a hitch of its own, and the title screen, which waits
## for a key, is where nobody sees them.
func _warm_next() -> void:
	var id: StringName = _warm_queue.pop_front()
	var started := Time.get_ticks_usec()
	var stream := _music_stream(id)
	if stream != null and OS.has_feature("web") and not AudioServer.is_stream_registered_as_sample(stream):
		AudioServer.register_stream_as_sample(stream)
	warm_usec_of[id] = Time.get_ticks_usec() - started
	warm_usec += warm_usec_of[id]
	if _warm_queue.is_empty():
		var registered := 0
		for kept: AudioStream in _streams.values():
			registered += int(AudioServer.is_stream_registered_as_sample(kept))
		print("[S10] warmed %d tracks (%d registered as samples) in %.0f ms" % [warm_usec_of.size(), registered, warm_usec / 1000.0])
		warmed.emit()


## A music player that is not sounding; with all three busy, the quietest one that is not the current track is cut.
func _free_voice() -> Voice:
	for voice in _voices:
		if not voice.player.playing:
			_kill_tween(voice)
			return voice
	var pick: Voice
	for voice in _voices:
		if voice != _current and (pick == null or voice.player.volume_linear < pick.player.volume_linear):
			pick = voice
	_kill_tween(pick)
	pick.player.stop()
	return pick


func _fade(voice: Voice, target: float, seconds: float, stop_after: bool) -> void:
	_kill_tween(voice)
	if seconds <= 0.0:
		voice.player.volume_linear = target
		if stop_after:
			voice.player.stop()
		return
	voice.tween = create_tween()
	# Sine in and sine out make a crossfade of equal power: no dip in the middle.
	voice.tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT if target > voice.player.volume_linear else Tween.EASE_IN)
	voice.tween.tween_property(voice.player, "volume_linear", target, seconds)
	if stop_after:
		voice.tween.tween_callback(voice.player.stop)


func _kill_tween(voice: Voice) -> void:
	if voice.tween != null and voice.tween.is_valid():
		voice.tween.kill()
	voice.tween = null


## The pool slot for a new `id`: its own oldest when `voices` of it already sound, else a free one, else the oldest of all.
func _sfx_slot(id: StringName, voices: int) -> int:
	var same := 0
	var oldest_same := -1
	var free := -1
	var oldest := 0
	for i in _pool.size():
		if _pool_msec[i] < _pool_msec[oldest]:
			oldest = i
		if not _pool[i].playing:
			if free < 0:
				free = i
		elif _pool_ids[i] == id:
			same += 1
			if oldest_same < 0 or _pool_msec[i] < _pool_msec[oldest_same]:
				oldest_same = i
	if same >= voices:
		return oldest_same
	return free if free >= 0 else oldest


func _cut(id: StringName) -> void:
	for i in _pool.size():
		if _pool_ids[i] == id and _pool[i].playing:
			_pool[i].stop()


func _load_music_table() -> void:
	for row in CsvTable.rows(MUSIC_TABLE):
		var id := StringName(row.id)
		tracks[id] = {
			"id": id, "path": "%s%s.ogg" % [MUSIC_DIR, row.id], "loop": row.loop == "1", "sync": StringName(row.sync),
			"gain": db_to_linear(row.gain_db.to_float()), "fade": row.fade.to_float() if not row.fade.is_empty() else -1.0,
			"handoff": row.handoff.to_float() if not row.handoff.is_empty() else -1.0,
		}


func _load_sfx_table() -> void:
	for row in CsvTable.rows(SFX_TABLE):
		var id := StringName(row.id)
		var stream := load("%s%s.wav" % [SFX_DIR, row.id]) as AudioStreamWAV
		if stream == null:
			push_error("Audio: cannot load the sound %s" % row.id)
			continue
		stream.loop_mode = AudioStreamWAV.LOOP_DISABLED  # fan_whirr carries a loop in its file; every sound plays once
		var cuts: Array[StringName] = []
		for other in String(row.cuts).split(" ", false):
			cuts.append(StringName(other))
		sounds[id] = {
			"id": id, "stream": stream, "gain_db": row.gain_db.to_float(), "cooldown": row.cooldown_ms.to_int(),
			"voices": maxi(row.voices.to_int(), 1), "cuts": cuts, "last": -1000000,
		}
