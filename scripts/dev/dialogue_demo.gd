# res://scripts/dev/dialogue_demo.gd
extends Control
## S3 demo screen (open scenes/dev/dialogue_demo.tscn and press F6). Not part of the game.
## btn_a: talk to Stammisen (first talk, then barks). btn_b: a news comment as S8 will run it (box, tone choice, reply).
## btn_up: a count with its plural. btn_down: Grindvakten with the box flipped to the top.

var _count: int = 0


func _ready() -> void:
	Dialogue.started.connect(func() -> void: print("[S3] dialogue started"))
	Dialogue.finished.connect(func() -> void: print("[S3] dialogue finished"))
	print("[S3] ready ", {"locale": TranslationServer.get_locale(), "has_text": Loc.has("npc_hub_stammisen_intro_1")})


func _unhandled_input(event: InputEvent) -> void:
	if Dialogue.active:
		return
	if event.is_action_pressed(&"btn_a"):
		Dialogue.start_for(&"stammisen_s1")
	elif event.is_action_pressed(&"btn_b"):
		_news_comment()
	elif event.is_action_pressed(&"btn_up"):
		_count_likes()
	elif event.is_action_pressed(&"btn_down"):
		Dialogue.start_for(&"grindvakten", {"tile_row": 8})


func _news_comment() -> void:
	await Dialogue.say(Loc.series("npc_hub_news_s1_body"))
	var tone := await Dialogue.ask_tone()
	print("[S3] tone ", tone)
	if tone == &"":
		return
	await Dialogue.say(["npc_hub_news_s1_reply_%s" % tone], {"speaker": "ui_player_name"})
	await Dialogue.say(["npc_hub_news_s1_react_%s" % tone])


func _count_likes() -> void:
	_count = (_count + 1) % 4
	await Dialogue.say([Loc.plural("ui_likes", _count)], {"speaker": "ui_hud_likes"})
