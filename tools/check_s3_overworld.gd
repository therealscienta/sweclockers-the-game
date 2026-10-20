extends SceneTree
## Headless check of the Dialogue autoload (S3) on the real overworld (S2): the hook needs no wiring, an npc target talks
## in Swedish, `locked` is set and cleared, the press that closes the last box does not start the talk again, and
## walking works afterwards. Run: godot --headless --fixed-fps 60 --path . --script res://tools/check_s3_overworld.gd

var _fails: int = 0
var _ow: Node


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL: ", what)


func _initialize() -> void:
	await process_frame  # autoload _ready() has run after the first frame
	TranslationServer.set_locale("sv")
	var d: Node = root.get_node_or_null("Dialogue")
	_expect(d != null, "Dialogue autoload is registered")
	if d == null:
		_finish()
		return
	_ow = (load("res://scenes/modes/overworld.tscn") as PackedScene).instantiate()
	root.add_child(_ow)
	await process_frame
	await process_frame
	_ow.start("S1", Vector2i(9, 6), Vector2i.UP)
	await _step(&"btn_up")
	_expect(_ow.tile == Vector2i(9, 5), "the player stands below Stammisen")

	await _press(&"btn_a")
	_expect(d.active and _ow.locked, "A next to Stammisen opens the dialogue and locks the overworld")
	var box: Control = d._box
	_expect(box.get_node("%Name").text == "Stammisen", "the name tab reads Stammisen (%s)" % box.get_node("%Name").text)
	_expect(box.get_node("%Text").text.begins_with("Ett nytt ansikte"), "the first box is Swedish text from strings.csv")
	await _close(d)
	_expect(not d.active and not _ow.locked, "closing the last box clears locked")
	_expect(d.has_flag("met_stammisen_s1"), "the first talk sets met_stammisen_s1")
	_expect(_ow.tile == Vector2i(9, 5), "the player did not move while talking")
	await process_frame
	_expect(not d.active, "the press that closed the last box did not start the talk again")

	await _press(&"btn_a")
	_expect(d.active, "the second A starts a bark")
	await _close(d)
	_expect(not d.active and not _ow.locked, "the bark closes and unlocks")
	await _step(&"btn_down")
	_expect(_ow.tile == Vector2i(9, 6), "walking works again after the dialogue (%s)" % str(_ow.tile))

	_ow.start("MAP", Vector2i(51, 22), Vector2i.UP)  # Grindvakten holds the street at the doorstep of G2
	await _press(&"btn_a")
	_expect(d.active and box.get_node("%Name").text == "Grindvakten", "the Grindvakten of objects.csv talks")
	await _close(d)
	_finish()


## One step of the overworld, started by an action held for a frame, then until the step is finished.
func _step(action: StringName) -> void:
	Input.action_press(action)
	await process_frame
	Input.action_release(action)
	var guard := 0
	while _ow.is_moving() and guard < 120:
		await process_frame
		guard += 1
	await process_frame


## A press and a release through the input pipeline. They are dispatched at the start of the next frame, before
## `process_frame` and the overworld's _process, which is the order real key presses arrive in.
func _press(action: StringName) -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	await process_frame


## Presses btn_a (skip the typing, then next box) while the box is up, then waits until the dialogue has finished.
func _close(d: Node) -> void:
	var guard := 0
	while d.active and guard < 400:
		if d._box.visible:
			await _press(&"btn_a")
		else:
			await process_frame
		guard += 1
	await process_frame


func _finish() -> void:
	print("S3 OVERWORLD CHECK ", "PASS" if _fails == 0 else "FAIL (%d)" % _fails)
	quit(1 if _fails > 0 else 0)
