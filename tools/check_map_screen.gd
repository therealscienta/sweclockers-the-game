extends SceneTree
## Headless V7 check: the map screen (docs/GDD-tech.md section 29). Run: godot --headless --fixed-fps 60 --path . --script res://tools/check_map_screen.gd
## Part 1 (`model`) holds `MapModel` to the real data: the image is the grid's size and draws only palette colours, every house of
## houses.csv has its footprint on it and looks like every other house of its town and size (so the picture says nothing of what is
## inside one or whether its door opens), the towns have their frame, the cursor reaches every house from every house and always goes
## the way it was pressed, the scroll keeps the window on the picture. It also builds a small world of three houses by hand and breaks
## its rules one at a time. Part 2 (`screen`) plays the real `Main` with real key presses: the key opens the map over a paused game on
## the house the player is in, the cursor moves and the address under it follows, B and the key close it and nothing underneath hears
## them, a dialogue, an encounter, a chase or a screen of its own keeps it shut, the pause menu's Karta row opens it and hands back to
## the menu, Esc closes everything, and the player's marker is on the map or on their house, also from a second floor. Part 3 (`texts`)
## reads the text keys and measures every house's address against the label. Part 4 (`target`) holds the quest marker to the data and to
## the real `Quests`: every `where` of quest_steps.csv names a house of the map, `Main` wires `Quests.map_target` to the screen, the marker
## follows the main line step by step (and stays off for a side quest, a quest that is not open and a step the log does not list yet), and
## every step text it can show fits the line it is shown on. Each part adds its name when it reaches its last line.
## The check uses its own save file (user://check_map_screen.json) and never touches the player's.
## Prints "MAP SCREEN CHECK PASS" (exit 0), or every failure (exit 1).

## Sums the process delta; without --fixed-fps a headless frame is not 1/60 s.
class Clock extends Node:
	var seconds := 0.0

	func _process(delta: float) -> void:
		seconds += delta


const SAVE_PATH := "user://check_map_screen.json"
const PARTS: Array[String] = ["model", "screen", "texts", "target"]
const WAIT := 8.0
const TEXT_KEYS: Array[String] = ["map_title", "map_you_are_here", "map_close_hint", "ui_pause_map"]
## The width the address label has: the panel's inside.
const LABEL_WIDTH := 300.0
const DIRS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

var _failures: PackedStringArray = []
var _marks: Array[String] = []
var _clock := Clock.new()
var _profile: Node
var _save: Node
var _dialogue: Node
var _em: Node
var _main: Node
var _menus: Node
var _ow: Node
var _trade: Node
var _wired: Callable  ## what `Main` gave `Menus.map_target`


func _initialize() -> void:
	_clock.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(_clock)
	await process_frame  # autoload _ready() has run after the first frame
	TranslationServer.set_locale("sv")
	_profile = root.get_node("Profile")
	_save = root.get_node("Save")
	_dialogue = root.get_node("Dialogue")
	_em = root.get_node("EncounterManager")
	var audio: Node = root.get_node("Audio")  # it must not write the player's settings while the check boots Main
	audio.set("persist", false)
	audio.set("settings_path", "user://check_map_screen_audio.cfg")
	_save.path = SAVE_PATH
	_cleanup()
	_check_model()
	_marks.append("model")
	await _boot()
	await _check_screen()
	_marks.append("screen")
	await _check_texts()
	_marks.append("texts")
	await _check_target()
	_marks.append("target")
	if _marks != PARTS:
		_failures.append("a part ended early (marks: %s)" % ", ".join(_marks))
	_cleanup()
	if _failures.is_empty():
		print("MAP SCREEN CHECK PASS")
		quit(0)
	else:
		for f in _failures:
			printerr("MAP SCREEN CHECK FAIL: ", f)
		quit(1)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)


# ---- part 1: the model, on the real data and on a world made by hand ----

func _check_model() -> void:
	var rooms := RoomData.load_all()
	var world: RoomData = rooms["MAP"]
	var listed := RoomData.load_houses()
	_expect(world.houses.size() == listed.size() and listed.size() > 0, "every row of houses.csv stands on the map (%d of %d)" % [world.houses.size(), listed.size()])
	var img := MapModel.image(world)
	_expect(img.get_width() == world.cols * MapModel.PX and img.get_height() == world.rows * MapModel.PX, "the image is the grid at %d px a tile (%dx%d)" % [MapModel.PX, img.get_width(), img.get_height()])
	var off_palette := 0
	for y in img.get_height():
		for x in img.get_width():
			if not Palette.ALL.has(img.get_pixel(x, y)):
				off_palette += 1
	_expect(off_palette == 0, "the image draws only the 16 colours (%d pixels are not)" % off_palette)
	_check_houses_look_alike(world, img)
	_check_towns(world, img)
	_check_cursor(world)
	_check_scroll()
	_check_start_and_player(world, rooms)
	_check_texture_cache(world)
	_check_synthetic()


## A house is a roof in its town's colour, paper walls and an ink door, and so are all houses of its town and size: a locked house, a shop and a
## boss's house cannot be told apart, which is the rule that the map shows addresses and not contents.
func _check_houses_look_alike(world: RoomData, img: Image) -> void:
	var seen: Dictionary = {}
	for id: String in world.houses:
		var house: Dictionary = world.houses[id]
		var rect := MapModel.house_px(house)
		_expect(Rect2i(Vector2i.ZERO, img.get_size()).encloses(rect), "%s: its footprint is on the picture (%s)" % [id, str(rect)])
		var colors: Dictionary = {}
		var pixels := PackedColorArray()
		for y in rect.size.y:
			for x in rect.size.x:
				var c := img.get_pixel(rect.position.x + x, rect.position.y + y)
				colors[c] = true
				pixels.append(c)
		var accent: Color = MapModel.ACCENTS[house.town]
		for c: Color in colors:
			_expect(c in [MapModel.HOUSE, accent, MapModel.DOOR], "%s: only paper, the town's roof and the door are drawn on it (%s)" % [id, str(c)])
		var key := "%s%s" % [house.town, house.size]
		if seen.has(key):
			_expect(seen[key][1] == pixels, "%s looks like %s: the same town and size, the same picture" % [id, seen[key][0]])
		else:
			seen[key] = [id, pixels]
		var door: Vector2i = house.door
		_expect(img.get_pixel(door.x * MapModel.PX + 1, door.y * MapModel.PX + 1) == MapModel.DOOR, "%s: the door is on the tile of houses.csv" % id)
		_expect(img.get_pixel(rect.position.x, rect.position.y) == accent, "%s: the roof is the town's colour" % id)


func _check_towns(world: RoomData, img: Image) -> void:
	_expect(world.regions.size() >= 7, "the map has its towns (%d)" % world.regions.size())
	for region: Dictionary in world.regions:
		var rect: Rect2i = region.rect
		var at := rect.position * MapModel.PX
		_expect(img.get_pixel(at.x, at.y) == MapModel.ACCENTS[region.area], "town %s has a frame in its colour" % region.area)
	for area: String in RoomData.AREA_KEYS:
		_expect(MapModel.ACCENTS.has(area), "town %s has a colour" % area)


func _check_cursor(world: RoomData) -> void:
	var ids: Array = world.houses.keys()
	for from: String in ids:
		var reach := MapModel.reachable(world, from)
		_expect(reach.size() == ids.size(), "the cursor reaches every house from %s (%d of %d)" % [from, reach.size(), ids.size()])
		for dir in DIRS:
			var to := MapModel.next_house(world, from, dir)
			if to == from:
				continue
			var delta := MapModel.center(world.houses[to]) - MapModel.center(world.houses[from])
			_expect(delta.x * dir.x + delta.y * dir.y > 0.0, "%s %s goes to %s, the way it was pressed" % [from, str(dir), to])
	_expect(MapModel.next_house(world, "nowhere", Vector2i.UP) == "nowhere", "a cursor on no house stays")


func _check_scroll() -> void:
	var image_size := Vector2i(360, 256)
	var view := Vector2i(320, 132)
	_expect(MapModel.scroll_for(image_size, view, Vector2(0, 0)) == Vector2i(0, 0), "a cursor in the corner shows the corner")
	_expect(MapModel.scroll_for(image_size, view, Vector2(360, 256)) == Vector2i(40, 124), "and the other corner stops at the edge of the picture")
	_expect(MapModel.scroll_for(image_size, view, Vector2(180, 128)) == Vector2i(20, 62), "a cursor in the middle is in the middle of the window")
	var small := MapModel.scroll_for(Vector2i(100, 60), view, Vector2(50, 30))
	_expect(small.x < 0 and small.y < 0, "a picture smaller than the window sits inside it (%s)" % str(small))


func _check_start_and_player(world: RoomData, rooms: Dictionary) -> void:
	var some: String = world.houses.keys()[0]
	_expect(MapModel.start_house(world, some, Vector2i.ZERO) == some, "the cursor starts on the house the player is in")
	var near := MapModel.start_house(world, "", Vector2i(41, 56))
	_expect(near == "S1", "outdoors it starts on the nearest house (%s)" % near)
	_expect(MapModel.player_at(world, world, Vector2i(10, 20)) == Vector2(10.5, 20.5), "the marker is on the tile the player stands on")
	var s1: RoomData = rooms["S1"]
	_expect(MapModel.player_at(world, s1, Vector2i(3, 9)) == MapModel.center(world.houses["S1"]), "and in a house it is on the house")
	var upstairs: RoomData = rooms["D3"]
	_expect(upstairs.house == "D2" and MapModel.player_at(world, upstairs, Vector2i(3, 3)) == MapModel.center(world.houses["D2"]), "from a second floor too")
	_expect(MapModel.player_at(world, null, Vector2i.ZERO).x < 0.0, "a player in no room has no marker")


func _check_texture_cache(world: RoomData) -> void:
	var first := MapModel.texture(world)
	_expect(first != null and MapModel.texture(world) == first, "the picture is built once")
	var other := _synthetic_world()
	_expect(MapModel.texture(other) != first, "and again for another world")


## A world of three houses made by hand: a small and a medium one on a street and a small one above them.
func _synthetic_world() -> RoomData:
	var world := RoomData.new()
	world.id = "MAP"
	world.cols = 24
	world.rows = 12
	var grid := PackedStringArray()
	for y in world.rows:
		var line := ""
		for x in world.cols:
			if x == 0 or y == 0 or x == world.cols - 1 or y == world.rows - 1:
				line += "#"
			else:
				line += "R" if y == 9 else "."
		grid.append(line)
	world.grid = grid
	world.regions = [{"rect": Rect2i(1, 1, 22, 10), "area": "S"}]
	world.houses = {
		"A": {"id": "A", "town": "S", "size": "S", "door": Vector2i(4, 8), "class": "A", "up": "", "landmark": ""},
		"B": {"id": "B", "town": "S", "size": "M", "door": Vector2i(11, 8), "class": "B", "up": "", "landmark": ""},
		"C": {"id": "C", "town": "S", "size": "S", "door": Vector2i(18, 4), "class": "L", "up": "", "landmark": ""},
	}
	return world


func _check_synthetic() -> void:
	var world := _synthetic_world()
	var img := MapModel.image(world)
	_expect(img.get_pixel(0, 0) == MapModel.WALL and img.get_pixel(0, 0) != img.get_pixel(1 * 4 + 2, 1 * 4 + 2), "the hand-made world draws: its rim is wall and its inside is not")
	_expect(img.get_pixel(5 * 4, 9 * 4) == MapModel.ROAD and img.get_pixel(5 * 4, 3 * 4) == MapModel.FLOOR, "a road is light and a floor is steel")
	_expect(MapModel.next_house(world, "A", Vector2i.RIGHT) == "B" and MapModel.next_house(world, "B", Vector2i.RIGHT) == "C", "right goes along the street, and on to the house above")
	_expect(MapModel.next_house(world, "C", Vector2i.LEFT) == "B" and MapModel.next_house(world, "A", Vector2i.LEFT) == "A", "left goes back, and stays at the end")
	_expect(MapModel.next_house(world, "A", Vector2i.UP) == "C", "a house that is only a little way up still answers up")
	_expect(MapModel.reachable(world, "A").size() == 3, "all three are reached")
	# Break it: a house no direction leads to is a house the check must find.
	world.houses["D"] = {"id": "D", "town": "S", "size": "S", "door": Vector2i(4, 8), "class": "C", "up": "", "landmark": ""}
	_expect(MapModel.next_house(world, "D", Vector2i.RIGHT) == "B", "a house on top of another still moves on")
	world.houses.erase("B")
	world.houses.erase("D")
	_expect(MapModel.reachable(world, "A").size() == 2, "with B gone A and C still reach each other")
	world.houses.erase("C")
	_expect(MapModel.reachable(world, "A") == ["A"] and MapModel.next_house(world, "A", Vector2i.DOWN) == "A", "a world of one house has a cursor that stays")
	world.houses.clear()
	_expect(MapModel.start_house(world, "", Vector2i(3, 3)) == "", "and a world with none has no start")


# ---- part 2: the real game ----

func _check_screen() -> void:
	var screen: Node = _menus.map_screen
	var pause: Node = _menus.pause_menu
	var world: RoomData = _ow.room_of("MAP")
	_wired = _menus.map_target
	_menus.map_target = func() -> Dictionary: return {}  # the map on its own; the marker is part 4
	# The key opens the map over a paused game, on the house the player is in. A new game starts in S1.
	_ow.start("S1")
	await _frames(5)
	var at: Vector2i = _ow.tile
	_expect(not screen.is_open and not paused, "the map is shut at the start")
	await _key(KEY_M)
	_expect(screen.is_open and paused, "M opens the map and pauses the game")
	_expect(not pause.is_open, "with no pause menu under it")
	_expect(screen.visible and screen.layer == 30 and screen.is_in_group(&"modal_screen"), "a full screen over the HUD (layer %d)" % screen.layer)
	await _frames(3)
	var ink: ColorRect = screen.root.get_child(0)
	_expect(ink.color == Palette.INK and ink.size == Vector2(320, 180), "it covers the whole screen, the HUD with it")
	_expect(screen.selected == "S1" and screen.player_house == "S1", "the cursor is on the house the player is in (%s)" % screen.selected)
	_expect(screen.address_label.text == Loc.text("thread_s1_title") and screen.town_label.text == Loc.text("thread_area_startsidan"), "its address and town are under it (%s, %s)" % [screen.address_label.text, screen.town_label.text])
	_expect(screen._here.visible, "and it says the player is there")
	_expect(screen.player_at == MapModel.center(world.houses["S1"]), "the marker is on the house")
	# The cursor goes from house to house, and the label follows.
	var moves := 0
	var here: String = screen.selected
	for key: Key in [KEY_RIGHT, KEY_DOWN, KEY_LEFT, KEY_UP]:
		var dir: Vector2i = {KEY_RIGHT: Vector2i.RIGHT, KEY_DOWN: Vector2i.DOWN, KEY_LEFT: Vector2i.LEFT, KEY_UP: Vector2i.UP}[key]
		var want := MapModel.next_house(world, here, dir)
		await _key(key)
		_expect(screen.selected == want, "%s goes from %s to %s (%s)" % [OS.get_keycode_string(key), here, want, screen.selected])
		_expect(screen.address_label.text == Loc.text("thread_%s_title" % want.to_lower()), "the address follows the cursor (%s)" % screen.address_label.text)
		_expect(screen._here.visible == (want == "S1"), "and the tag with it")
		if want != here:
			moves += 1
		here = screen.selected
	_expect(moves >= 2, "the cursor really moved (%d times)" % moves)
	await _key(KEY_D)
	await _key(KEY_A)
	await _key(KEY_X)
	_expect(not screen.is_open, "B closes it")
	_expect(await _until(func() -> bool: return not paused, WAIT), "and the game goes on")
	_expect(_ow.tile == at and not _trade.screen.is_open and not _dialogue.active, "nothing moved or opened underneath (%s)" % str(_ow.tile))
	_expect((_main.get_node("Ui/Hud") as Control).visible, "the HUD is back")
	# The key closes it too; Esc closes it and resumes.
	await _key(KEY_M)
	_expect(screen.is_open, "M opens it again")
	await _key(KEY_M)
	_expect(not screen.is_open and await _until(func() -> bool: return not paused, WAIT), "M closes it")
	await _key(KEY_M)
	await _key(KEY_ESCAPE)
	_expect(not screen.is_open and not paused, "Esc closes it and resumes at once")
	await _frames(4)
	# A dialogue, an encounter, a chase or a screen of its own keeps it shut.
	_dialogue.say(["ui_coffee_use"])
	await _frames(3)
	_expect(_dialogue.active, "a dialogue is running")
	await _key(KEY_M)
	_expect(not screen.is_open and not paused, "M does nothing during a dialogue")
	await _key(KEY_ESCAPE)
	_expect(paused and pause.is_open and not _labels(pause.menu).has("Karta"), "and its pause menu has no Karta row (%s)" % str(_labels(pause.menu)))
	await _key(KEY_ESCAPE)
	await _frames(2)
	await _close_dialogue()
	_expect(await _until(func() -> bool: return not _dialogue.active, WAIT), "the dialogue is over")
	_expect(_menus._map_allowed(), "the map is allowed on a free overworld")
	_em.set("running", true)
	_expect(not _menus._map_allowed() and not _menus._map_key_allowed(), "an encounter keeps it shut")
	_em.set("running", false)
	_ow.chasing = true
	_expect(not _menus._map_allowed(), "a chase keeps it shut")
	_ow.chasing = false
	_ow.locked = true
	_expect(not _menus._map_allowed(), "a screen of its own (a locked overworld) keeps it shut")
	_ow.locked = false
	_expect(_menus._map_allowed(), "and it opens again when they are over")
	# The press that opened it is not also a press in it: a B that arrives in the frame it opened does not close it.
	screen.show_map(world, _ow.room, _ow.tile)
	var early := InputEventAction.new()
	early.action = &"btn_b"
	early.pressed = true
	screen._input(early)
	_expect(screen.is_open, "a press in the frame it opened is ignored")
	await _frames(2)
	screen._input(early)
	_expect(not screen.is_open, "and the same press a frame later closes it")
	# The pause menu's Karta row.
	await _key(KEY_ESCAPE)
	_expect(paused and pause.is_open and _labels(pause.menu).has("Karta"), "the pause menu has a Karta row (%s)" % str(_labels(pause.menu)))
	await _key(KEY_M)
	_expect(not screen.is_open and pause.is_open, "M does nothing over the pause menu")
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	_expect(String(pause.menu.rows[pause.menu.index].label) == "Karta", "the cursor goes to it")
	await _key(KEY_Z)
	_expect(screen.is_open and pause.is_open and not pause.menu.active, "Z opens the map over the pause menu")
	await _key(KEY_X)
	_expect(not screen.is_open and pause.is_open and pause.menu.active and paused, "B closes it and the pause menu has the cursor again")
	await _key(KEY_Z)
	_expect(screen.is_open, "Karta opens it again")
	await _key(KEY_ESCAPE)
	await _frames(2)
	_expect(not screen.is_open and not pause.is_open and not paused, "Esc closes the map and the pause menu together")
	# Outdoors the marker is on the player's tile, and the cursor on the nearest house.
	_ow.start("MAP")
	await _frames(5)
	var tile: Vector2i = _ow.tile
	await _key(KEY_M)
	_expect(screen.is_open and screen.player_house == "" and screen.player_at == Vector2(tile) + Vector2(0.5, 0.5), "outdoors the marker is on the player's tile (%s)" % str(screen.player_at))
	_expect(screen.selected == MapModel.start_house(world, "", tile) and not screen._here.visible, "the cursor is on the nearest house (%s)" % screen.selected)
	await _key(KEY_X)
	await _until(func() -> bool: return not paused, WAIT)
	# A second floor is its house.
	_ow.start("D3")
	await _frames(5)
	await _key(KEY_M)
	_expect(screen.is_open and screen.selected == "D2" and screen.player_house == "D2" and screen._here.visible, "upstairs in D3 the player is in the house D2 (%s)" % screen.selected)
	await _key(KEY_X)
	await _until(func() -> bool: return not paused, WAIT)
	# A quest marker is on the house it names, and only on a house the map has.
	_menus.map_target = func() -> Dictionary: return {"house": "D2", "text": "Ta trappan i \"Intal eller AMDÖ?\""}
	await _key(KEY_M)
	_expect(screen.quest_house == "D2" and screen.quest_text != "", "a quest target marks its house")
	screen.selected = "D2"
	screen._refresh_labels()
	_expect(screen.town_label.text == screen.quest_text, "and its text is on the line under the address")
	await _key(KEY_X)
	await _until(func() -> bool: return not paused, WAIT)
	_menus.map_target = func() -> Dictionary: return {"house": "NOWHERE", "text": "x"}
	await _key(KEY_M)
	_expect(screen.quest_house == "" and screen.quest_text == "", "a target that is no house marks nothing")
	await _key(KEY_X)
	await _until(func() -> bool: return not paused, WAIT)
	_menus.map_target = _wired


# ---- part 3: the texts ----

func _check_texts() -> void:
	for key in TEXT_KEYS:
		_expect(Loc.has(key), "text key %s exists" % key)
	var screen: Node = _menus.map_screen
	_ow.start("MAP")
	await _frames(5)
	await _key(KEY_M)
	var world: RoomData = _ow.room_of("MAP")
	for id: String in world.houses:
		screen.selected = id
		screen._refresh_labels()
		_expect(Loc.has("thread_%s_title" % id.to_lower()), "%s has an address" % id)
		var width: float = screen.address_label.get_combined_minimum_size().x
		_expect(width <= LABEL_WIDTH, "%s: the address '%s' fits its line (%d px)" % [id, screen.address_label.text, int(width)])
		_expect(screen.town_label.text != "", "%s: its town is named" % id)
	await _key(KEY_X)
	await _until(func() -> bool: return not paused, WAIT)


# ---- part 4: the quest marker ----

func _check_target() -> void:
	var quests: Node = _main.get_node("Quests")
	var screen: Node = _menus.map_screen
	var world: RoomData = _ow.room_of("MAP")
	# The data: a `where` is a house of the map or empty, and a quest is on the main line or a side line.
	var marked := 0
	for quest: Dictionary in quests._quests:
		_expect(quest.line in ["main", "side"], "quest %s: its line is main or side ('%s')" % [quest.id, quest.line])
		for step: Dictionary in quest.steps:
			if step.where.is_empty():
				continue
			marked += 1
			_expect(world.houses.has(step.where), "%s.%s: its where '%s' is a house of the map" % [quest.id, step.id, step.where])
	_expect(marked >= 10, "the steps name their houses (%d)" % marked)
	_expect(_wired == quests.map_target, "Main gives the map screen the quest log's target")
	# The main line, step by step, from a new game in S1.
	_ow.start("S1")
	await _frames(5)
	_profile.new_game()
	quests._apply({})
	quests.refresh()
	_expect(quests.status("s") == &"open", "a new game has Startsidan open")
	_expect(quests.map_target() == {"house": "S1", "text": Loc.text("quest_s_talk")}, "first the guide in S1 (%s)" % str(quests.map_target()))
	await _key(KEY_M)
	_expect(screen.quest_house == "S1" and screen.quest_text == Loc.text("quest_s_talk"), "the map opens with that marker (%s)" % screen.quest_house)
	_expect(screen.town_label.text == Loc.text("quest_s_talk"), "and its text on the line under the address")
	await _key(KEY_X)
	await _until(func() -> bool: return not paused, WAIT)
	_profile.set_flag("met_stammisen_s1")
	quests.refresh()
	_expect(quests.map_target() == {"house": "S1", "text": Loc.text("quest_step_news")}, "then the news board, once the guide is talked to (%s)" % str(quests.map_target()))
	_profile.set_flag("news_s1_done")
	quests.refresh()
	_expect(quests.map_target().is_empty(), "then none: the steps left on Startsidan have no house (%s)" % str(quests.map_target()))
	quests.note("region:D")
	quests.refresh()
	_expect(quests.status("d") == &"open", "Stationära datorer opens on the first step into it")
	_expect(quests.map_target() == {"house": "D1", "text": Loc.text("quest_step_news")}, "and the marker goes there: the rank gate before it has no house (%s)" % str(quests.map_target()))
	# What stays off the map: a side quest, a quest that is not open yet and a step the log does not list yet.
	var d: Dictionary = quests._quest("d")
	d.line = "side"
	_expect(quests.map_target().is_empty(), "a side quest puts out no marker, and Grafikkort, not open, none either (%s)" % str(quests.map_target()))
	d.line = "main"
	var m: Dictionary = quests._quest("m")
	var gpu: Dictionary = m.steps[m.steps.size() - 1]
	var line: String = m.line
	var where: String = gpu.where
	m.line = "main"
	gpu.where = "M1"
	quests.note("region:M")
	_profile.set_flag("seen_marknad_rules")
	quests.refresh()
	_expect(quests.status("m") == &"open" and not quests.check(gpu.show), "Marknad is open and its Toppklass step is not listed yet")
	_expect(quests.map_target().get("house") == "D1", "a step the log does not list yet is not marked (%s)" % str(quests.map_target()))
	_profile.clear_boss(1)
	quests.refresh()
	_expect(quests.map_target().get("house") == "M1", "and is once it is, as Marknad comes before Stationära datorer (%s)" % str(quests.map_target()))
	m.line = line
	gpu.where = where
	# Every text it shows fits the line under the address.
	_ow.start("MAP")
	await _frames(5)
	await _key(KEY_M)
	for quest: Dictionary in quests._quests:
		for step: Dictionary in quest.steps:
			if step.where.is_empty():
				continue
			screen.quest_house = step.where
			screen.quest_text = quests.step_text(step)
			screen.selected = step.where
			screen._refresh_labels()
			var width: float = screen.town_label.get_combined_minimum_size().x
			_expect(width <= LABEL_WIDTH, "%s.%s: '%s' fits its line (%d px)" % [quest.id, step.id, screen.quest_text, int(width)])
	await _key(KEY_X)
	await _until(func() -> bool: return not paused, WAIT)
	_profile.new_game()
	quests._apply({})


# ---- helpers ----

func _boot() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("show_title", false)
	root.add_child(_main)
	current_scene = _main
	_menus = _main.get_node("Menus")
	_ow = _main.get_node("ModeHost").get_child(0)
	_trade = _main.get_node("Trade")
	await _frames(3)


func _labels(list: Node) -> Array[String]:
	var out: Array[String] = []
	for row: Dictionary in list.rows:
		out.append(String(row.label))
	return out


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


func _cleanup() -> void:
	for path in [SAVE_PATH, SAVE_PATH + ".bad", SAVE_PATH + ".tmp"]:
		DirAccess.remove_absolute(path)
