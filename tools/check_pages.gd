# res://tools/check_pages.gd
extends SceneTree
## Headless check of the boss pages on the battle screen and in the music (V12 extra 2, docs/GDD-bosses.md section 6). Run: godot --headless --fixed-fps 60 --path . --script res://tools/check_pages.gd
## One part for the data (the dither tile, the `page` rows of data/audio_routes.csv) and one that plays Beigetornet and Stortrollet on the real
## battle scene through the EncounterManager: the backdrop is dimmed from page 2 on, a deeper dim on page 3, and the tune changes where a row says so.
## Exits 1 and lists every failure; prints "PAGES CHECK PASS" when all checks hold. Warnings are expected in the output.
## What is drawn is not checked here (a headless run cannot see it): look at a screenshot of a page change.

const STEPS: Array[String] = ["data", "beige", "troll"]

class Clock extends Node:
	var seconds := 0.0

	func _process(delta: float) -> void:
		seconds += delta


var _failures: PackedStringArray = []
var _steps: Dictionary[String, bool] = {}
var _checks := 0
var _clock := Clock.new()
var _em: Node
var _audio: Node
var _main: Node
var _tracks: Array[String] = []
var _resolved := 0


func _initialize() -> void:
	root.add_child(_clock)
	await process_frame  # autoload _ready() has run after the first frame
	TranslationServer.set_locale("sv")
	_em = root.get_node("EncounterManager")
	_audio = root.get_node("Audio")
	_audio.persist = false
	_check_data()
	await _check_scene()
	for step in STEPS:
		_expect(_steps.has(step), "the step '%s' ran to its end" % step)
	if _failures.is_empty():
		print("PAGES CHECK PASS (%d checks)" % _checks)
		quit(0)
	else:
		for f in _failures:
			printerr("PAGES CHECK FAIL: ", f)
		quit(1)


func _done(step: String) -> void:
	_steps[step] = true


func _expect(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(what)


func _until(done: Callable, timeout: float) -> bool:
	var end := _clock.seconds + timeout
	while _clock.seconds < end:
		if done.call():
			return true
		await process_frame
	return bool(done.call())


## The pixels of an image that are INK, and whether every other one is clear.
func _ink_count(texture: Texture2D) -> int:
	var image := texture.get_image()
	var count := 0
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			if c == Palette.INK:
				count += 1
			else:
				_expect(c.a == 0.0, "a dither pixel is INK or clear (%s)" % str(c))
	return count


# ---- part 1: data ----

func _check_data() -> void:
	var art: GDScript = load("res://scripts/modes/battle_art.gd")
	var step: int = root.get_node("Game").const_int("BB_PAGE_DIM")
	_expect(step > 0 and step * 2 <= 8, "BB_PAGE_DIM is a quarter of the pixels (%d of 16)" % step)
	_expect(art.page_dim(1, step) == null, "page 1 has no dither")
	var two: Texture2D = art.page_dim(2, step)
	var three: Texture2D = art.page_dim(3, step)
	_expect(two != null and three != null and two != three, "pages 2 and 3 have a dither each")
	if two != null and three != null:
		_expect(two.get_size() == Vector2(4, 4), "the dither is a 4x4 tile the scene repeats (%s)" % str(two.get_size()))
		_expect(_ink_count(two) == step, "page 2 darkens %d of 16 pixels" % step)
		_expect(_ink_count(three) == mini(step * 2, 8), "page 3 darkens %d of 16 pixels" % mini(step * 2, 8))
	_expect(art.page_dim(2, step) == two, "the tile is drawn once")
	_expect(art.page_dim(9, step) != null and _ink_count(art.page_dim(9, step)) == 8, "a late page darkens no more than half")
	_expect(art.page_backdrop("boss_beige", 2) == null or art.page_backdrop("boss_beige", 2) is Texture2D, "a page's own backdrop is a texture when drawn, else null")
	var pages: Dictionary[String, int] = {}
	for row in CsvTable.rows("res://data/encounters.csv"):
		if String(row.enemy_id).begins_with("boss_"):
			pages[String(row.enemy_id)] = 3 if row.enemy_id == "boss_troll" else 2
	var music := CsvTable.rows("res://data/audio_music.csv").map(func(r: Dictionary) -> String: return String(r.id))
	var rows := 0
	for row in CsvTable.rows("res://data/audio_routes.csv"):
		if row.kind != "page":
			continue
		rows += 1
		var boss := String(row.key).get_slice(":", 0)
		var page := int(String(row.key).get_slice(":", 1))
		_expect(pages.has(boss) and page >= 1 and page <= int(pages.get(boss, 0)), "the page row '%s' names a page of a boss" % row.key)
		_expect(music.has(String(row.target)), "the page row '%s' plays a track of audio_music.csv (%s)" % [row.key, row.target])
	_expect(rows > 0, "the table has page rows")
	_done("data")


# ---- part 2: the real battle scene ----

## Starts the boss battle of `stage` and returns the Battle node once its first menu is open (null when it does not come up).
func _open(stage: String) -> Node:
	var host := _main.get_node("ModeHost")
	_tracks.clear()
	_em.start({"kind": "boss", "stage_id": stage, "area": "O", "fast": true, "seed": 5})
	if not await _until(func() -> bool: return host.get_child_count() == 2 and host.get_child(1).state == 1, 6.0):
		_expect(false, "the %s battle opens its menu" % stage)
		return null
	return host.get_child(1)


## One round of Attack at the boss when it has `share` of its HP left; returns once the menu is open again.
func _round_at(b: Node, share: float) -> void:
	b.rules.hp = b.rules.max_hp
	b.rules.forced = {"hit": true, "crit": false}
	b.rules.e_hp = floori(float(b.rules.e_max_hp) * share)
	var round_no: int = b.rules.round_no
	b.choose("attack")
	await _until(func() -> bool: return (b.state == 1 and b.rules.round_no > round_no) or not b.rules.outcome.is_empty(), 10.0)


## Ends the fight in a defeat (free for a boss) and waits for the manager to be done.
func _lose(b: Node) -> void:
	var guard := 0
	while b.rules.outcome.is_empty() and guard < 30:
		b.rules.hp = 1
		b.rules.forced = {"hit": true, "crit": false}
		b.choose("defend")
		var round_no: int = b.rules.round_no
		await _until(func() -> bool: return (b.state == 1 and b.rules.round_no > round_no) or not b.rules.outcome.is_empty(), 10.0)
		guard += 1
	_expect(await _until(func() -> bool: return not _em.running, 8.0), "the battle resolves")
	await process_frame


func _check_scene() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await process_frame
	_audio.music_changed.connect(func(id: StringName) -> void: _tracks.append(String(id)))
	var art: GDScript = load("res://scripts/modes/battle_art.gd")
	var game := root.get_node("Game")
	var step: int = game.const_int("BB_PAGE_DIM")
	# Beigetornet: two pages, a dim on the second and the same tune throughout (it has no page row).
	var b: Node = await _open("B1")
	if b != null:
		_expect(b._page_shown == 1 and not b._dim.visible and b._dim.texture == null, "Beigetornet's first page is the plain backdrop")
		_expect(b._dim.get_index() == b._backdrop.get_index() + 1, "the dither lies right on the backdrop, under the sprites")
		_expect(_tracks == ["boss_stage"], "Beigetornet plays the stage tune (%s)" % str(_tracks))
		await _round_at(b, game.const_float("BB_BEIGE_P2_AT"))
		_expect(b.rules.boss.page_no == 2 and b._page_shown == 2, "the hit takes Beigetornet to page 2 (%d, %d)" % [b.rules.boss.page_no, b._page_shown])
		_expect(b._dim.visible and b._dim.texture == art.page_dim(2, step), "page 2 dims the backdrop")
		_expect(b._enemy_level.text == Loc.text("boss_hud_page", {"n": 2, "count": 2}), "the plate tag says the page (%s)" % b._enemy_level.text)
		_expect(_tracks == ["boss_stage"], "and the tune stays (%s)" % str(_tracks))
		await _lose(b)
	_done("beige")
	# Stortrollet: three pages, the calmer tune first and the final boss tune from page 2, a deeper dim on page 3.
	b = await _open("B4")
	if b != null:
		_expect(b.rules.boss.pages == 3 and b._page_shown == 1 and not b._dim.visible, "Stortrollet opens on page 1 of 3 with the plain backdrop")
		_expect(_tracks == ["boss_stage"], "his first page plays the page row's tune and not the stage's (%s)" % str(_tracks))
		await _round_at(b, game.const_float("BB_TROLL_P2_AT"))
		_expect(b.rules.boss.page_no == 2 and b._page_shown == 2 and b._dim.texture == art.page_dim(2, step), "page 2 dims the backdrop (page %d)" % b.rules.boss.page_no)
		_expect(_tracks == ["boss_stage", "final_boss"], "and brings the final boss tune in (%s)" % str(_tracks))
		await _round_at(b, game.const_float("BB_TROLL_P3_AT"))
		_expect(b.rules.boss.page_no == 3 and b._page_shown == 3 and b._dim.visible and b._dim.texture == art.page_dim(3, step), "page 3 dims it deeper (page %d)" % b.rules.boss.page_no)
		_expect(b._dim.texture != art.page_dim(2, step), "page 3's dither is not page 2's")
		_expect(_tracks == ["boss_stage", "final_boss"], "a page with no row keeps the tune before it (%s)" % str(_tracks))
		await _lose(b)
	_done("troll")
