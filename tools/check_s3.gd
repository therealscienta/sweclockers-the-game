# res://tools/check_s3.gd
extends SceneTree
## Headless S3 check. Run: godot --headless --path . --script res://tools/check_s3.gd
## Needs locale/strings.csv assembled and imported first (tools/build.sh does both).
## Exits 1 and lists every failure; prints "S3 CHECK PASS" when all checks hold.

const STRINGS_PATH := "res://locale/strings.csv"
const TABLE_PATH := "res://data/dialogues.csv"
const FONT_PATH := "res://assets/ui/font_main.png"
## Values of DialogueBox.State (the box script cannot be named here: --script compiles before the autoloads exist).
const TYPING := 1
const WAIT := 2

var _failures: PackedStringArray = []
var _dialogue: Node
var _box: Control
var _poller: APoller
var _house_npcs_done := false  ## set by the last line of `_check_house_npcs`, so a part that stopped on a script error fails


## Polls btn_a in _process like the S2 overworld does, but only while it is not locked. `seen` counts the presses it saw.
class APoller extends Node:
	var locked: bool = false
	var seen: int = 0

	func _ready() -> void:
		add_to_group(&"overworld")

	func _process(_delta: float) -> void:
		if not locked and Input.is_action_just_pressed(&"btn_a"):
			seen += 1


## Stands in for the S2 overworld: same group, signal and property as the contract in the S3 handover.
class FakeOverworld extends Node:
	signal interacted(target_id: String, kind: String)
	var locked: bool = false
	var interact_tile_row: int = 4

	func _ready() -> void:
		add_to_group(&"overworld")


## The overworld of S2 (PR #47) has no interact_tile_row; it exposes the player's `tile` and `facing`.
class FakeTileWorld extends Node:
	signal interacted(target_id: String, kind: String)
	var locked: bool = false
	var tile: Vector2i = Vector2i(5, 4)
	var facing: Vector2i = Vector2i(0, 1)

	func _ready() -> void:
		add_to_group(&"overworld")


func _initialize() -> void:
	await process_frame  # autoload _ready() has run after the first frame
	TranslationServer.set_locale("sv")
	_dialogue = root.get_node_or_null("Dialogue")
	_expect(_dialogue != null, "Dialogue autoload is registered")
	if _dialogue == null:
		_finish()
		return
	_box = _dialogue._box
	var rows := _read_csv(STRINGS_PATH)
	rows.pop_front()  # header
	_expect(rows.size() > 900, "locale/strings.csv exists and has rows (%d); run tools/build.sh or check_strings.py --assemble" % rows.size())
	_check_text(rows)
	_check_table()
	await _check_flows()
	_check_house_npcs()
	_expect(_house_npcs_done, "the NPC part of the houses ran to its end")
	_finish()


## The NPCs of the eight new houses (V9): a first talk that sets its flag, then a rotation that always has something to say, each
## entry behind a flag playing only while the flag holds, and Nya medlemmen's errand from the first talk to the report.
func _check_house_npcs() -> void:
	var d := _dialogue
	var firsts := {"joke_s2": "met_rules_s2", "newbie_s3": "met_newbie_s3", "joke_s4": "met_bugs_s4", "joke_m3": "met_wanted_m3",
		"joke_f4": "met_receipts_f4", "joke_d4": "met_chassis_d4", "joke_g4": "met_hotcard_g4", "joke_k4": "met_paste_k4"}
	var seconds := {"joke_s4": "met_doom_s4", "joke_k4": "met_delid_k4"}
	for id: String in firsts:
		d.flags.clear()
		var row: Dictionary = d._find_row(id)
		_expect(String(row.get("kind", "")) == "boxes" and String(row.get("sets", "")) == firsts[id], "%s: the first talk is boxes that set %s" % [id, firsts[id]])
		var boxes := Loc.series(String(row.get("text", "")))
		_expect(not boxes.is_empty() and Loc.text(boxes[-1]).begins_with("Signatur: "), "%s: the first talk ends with a forum signature" % id)
		d.flags[firsts[id]] = true
		if seconds.has(id):  # a second talk said once, before the rotation: Buggjägaren's Doom suggestion, Pastamannen's Kisellotteriet
			var second: Dictionary = d._find_row(id)
			_expect(String(second.get("kind", "")) == "boxes" and String(second.get("sets", "")) == seconds[id], "%s: the second talk is boxes that set %s" % [id, seconds[id]])
			d.flags[seconds[id]] = true
		_expect(String(d._find_row(id).get("kind", "")) == "rotate", "%s: later talks are a rotation" % id)
	# Which entries a rotation plays under a set of flags: [id, flags, keys that play, keys that do not].
	var cases: Array[Array] = [
		["joke_s2", ["met_rules_s2"], ["npc_hub_rules_1", "npc_hub_rules_7"], ["npc_hub_rules_warned", "npc_hub_rules_escaped", "npc_hub_rules_saved"]],
		["joke_s2", ["met_rules_s2", "mod_warned", "mod_escaped", "boss_4"], ["npc_hub_rules_warned", "npc_hub_rules_escaped", "npc_hub_rules_saved"], []],
		["joke_s4", ["met_bugs_s4", "met_doom_s4"], ["npc_hub_bugs_1", "npc_hub_bugs_6"], ["npc_hub_bugs_cheat", "npc_hub_bugs_troll"]],
		["joke_s4", ["met_bugs_s4", "met_doom_s4", "cheat_konami", "boss_4"], ["npc_hub_bugs_cheat", "npc_hub_bugs_troll"], []],
		["joke_m3", ["met_wanted_m3"], ["npc_marknad_wanted_1", "npc_marknad_wanted_hint_tells"], ["npc_marknad_wanted_beige"]],
		["joke_m3", ["met_wanted_m3", "boss_1"], ["npc_marknad_wanted_beige"], []],
		["joke_f4", ["met_receipts_f4"], ["npc_fynd_receipts_1", "npc_fynd_receipts_hint_warranty"], []],
		["joke_d4", ["met_chassis_d4"], ["npc_stationara_chassis_hint_stairs"], ["npc_stationara_chassis_beige"]],
		["joke_d4", ["met_chassis_d4", "boss_1"], ["npc_stationara_chassis_beige"], ["npc_stationara_chassis_hint_stairs"]],
		["joke_g4", ["met_hotcard_g4"], ["npc_grafikkort_hotcard_hint_curve"], ["npc_grafikkort_hotcard_gpu"]],
		["joke_g4", ["met_hotcard_g4", "help_g2_done", "boss_2"], ["npc_grafikkort_hotcard_gpu"], ["npc_grafikkort_hotcard_hint_curve"]],
		["joke_k4", ["met_paste_k4", "met_delid_k4"], ["npc_kylning_paste_hint_film"], ["npc_kylning_paste_psu", "npc_kylning_paste_delid_after_1", "npc_kylning_paste_delid_after_2"]],
		["joke_k4", ["met_paste_k4", "met_delid_k4", "help_k2_done", "boss_3"], ["npc_kylning_paste_psu"], ["npc_kylning_paste_hint_film"]],
		["joke_k4", ["met_paste_k4", "met_delid_k4", "delid_k4_done"], ["npc_kylning_paste_delid_after_1", "npc_kylning_paste_delid_after_2"], []],
		# The silent hero: Grindvakten and Överklockaren notice that Swec-gubben says nothing.
		["grindvakten", ["met_grindvakten", "crysis_open"], ["npc_grafikkort_grind_silent", "npc_grafikkort_grind_idle_1"], []],
		["overklockaren", ["met_overklockaren"], ["npc_kylning_over_silent", "npc_kylning_over_idle_1"], []],
		# Twist A: the seeds play before the reveal, and the second look (flag reveal_seen) after it.
		["joke_s2", ["met_rules_s2"], ["npc_hub_rules_8"], ["npc_hub_rules_reveal"]],
		["joke_s2", ["met_rules_s2", "reveal_seen"], ["npc_hub_rules_8", "npc_hub_rules_reveal"], []],
		["joke_s4", ["met_bugs_s4", "met_doom_s4"], ["npc_hub_bugs_7", "npc_hub_bugs_8"], ["npc_hub_bugs_login", "npc_hub_bugs_reveal"]],
		["joke_s4", ["met_bugs_s4", "met_doom_s4", "boss_2"], ["npc_hub_bugs_login", "npc_hub_bugs_7", "npc_hub_bugs_8"], ["npc_hub_bugs_reveal"]],
		["joke_s4", ["met_bugs_s4", "met_doom_s4", "boss_4", "reveal_seen"], ["npc_hub_bugs_reveal", "npc_hub_bugs_troll"], ["npc_hub_bugs_login"]],
		["joke_m3", ["met_wanted_m3"], ["npc_marknad_wanted_alt"], ["npc_marknad_wanted_reveal"]],
		["joke_m3", ["met_wanted_m3", "reveal_seen"], ["npc_marknad_wanted_alt", "npc_marknad_wanted_reveal"], []],
		["overklockaren", ["met_overklockaren"], ["npc_kylning_over_throne"], ["npc_kylning_over_reveal"]],
		["overklockaren", ["met_overklockaren", "reveal_seen"], ["npc_kylning_over_throne", "npc_kylning_over_reveal"], []],
		["stammisen_o1", ["met_stammisen_o1"], ["npc_ovriga_stammisen_slip"], []],
		["stammisen_o1", ["met_stammisen_o1", "boss_4"], [], ["npc_ovriga_stammisen_slip"]],
		["newbie_s3", ["met_newbie_s3", "newbie_s3_done", "boss_4", "reveal_seen"], ["npc_hub_newbie_react_troll", "npc_hub_newbie_react_reveal"], []],
		# Stammisen's coffee is cold until the reveal, warm after it (epilogue box 7), so his cold-coffee line stops.
		["stammisen_s1", ["met_stammisen_s1", "news_s1_done", "heard_after_news_s1", "heard_konami_hint"], ["npc_hub_stammisen_idle_2"], []],
		["stammisen_s1", ["met_stammisen_s1", "news_s1_done", "heard_after_news_s1", "heard_konami_hint", "reveal_seen", "heard_after_reveal"], ["npc_hub_stammisen_idle_1"], ["npc_hub_stammisen_idle_2"]],
		# The hack cliffhanger's seeds, and the line after it.
		["joke_s2", ["met_rules_s2"], ["npc_hub_rules_9"], []],
		["joke_s4", ["met_bugs_s4", "met_doom_s4"], ["npc_hub_bugs_admin"], ["npc_hub_bugs_glitch"]],
		["joke_s4", ["met_bugs_s4", "met_doom_s4", "hack_teased"], ["npc_hub_bugs_admin", "npc_hub_bugs_glitch"], []],
		["grindvakten", ["met_grindvakten", "crysis_open"], [], ["npc_grafikkort_grind_after_gpu", "npc_grafikkort_grind_reveal"]],
		["grindvakten", ["met_grindvakten", "crysis_open", "boss_2"], ["npc_grafikkort_grind_after_gpu"], ["npc_grafikkort_grind_reveal"]],
		["grindvakten", ["met_grindvakten", "crysis_open", "boss_2", "boss_3", "reveal_seen"], ["npc_grafikkort_grind_reveal"], ["npc_grafikkort_grind_after_gpu"]],
		# The hack act (1.4.0): Regelryttaren and Buggrapportören while it runs, and Buggrapportören's line after it (past his Doom suggestion).
		["joke_s2", ["met_rules_s2", "hack_on"], ["hack_rules"], []],
		["joke_s2", ["met_rules_s2", "hack_on", "boss_5"], [], ["hack_rules"]],
		["joke_s4", ["met_bugs_s4", "met_doom_s4", "hack_on", "heard_bugs_hack"], [], ["hack_bugs_fixed"]],
		["joke_s4", ["met_bugs_s4", "met_doom_s4", "hack_done"], ["hack_bugs_fixed"], []],
		# The Doom quest: Buggjägaren's hint while it is open and the item not found, his two lines after it; Överklockaren's rumour once the K2 help post is closed (his film hint keeps every second talk until then) and until it is found.
		["joke_s4", ["met_bugs_s4", "met_doom_s4"], ["npc_hub_bugs_doom_wait", "npc_hub_bugs_1"], ["npc_hub_bugs_doom_after_1", "npc_hub_bugs_doom_after_2"]],
		["joke_s4", ["met_bugs_s4", "met_doom_s4", "doom_s4_done"], ["npc_hub_bugs_doom_after_1", "npc_hub_bugs_doom_after_2"], ["npc_hub_bugs_doom_wait"]],
		["overklockaren", ["met_overklockaren"], [], ["npc_kylning_over_doom"]],
		["overklockaren", ["met_overklockaren", "help_k2_done"], ["npc_kylning_over_doom"], []],
		["overklockaren", ["met_overklockaren", "help_k2_done", "item_key_kylskap"], [], ["npc_kylning_over_doom"]],
		# Gemtestet: Chassifrågaren's hint while the paperclip is not borrowed, his two lines after the test.
		["joke_d4", ["met_chassis_d4", "boss_1"], [], ["npc_stationara_chassis_gem_wait", "npc_stationara_chassis_gem_after_1", "npc_stationara_chassis_gem_after_2"]],
		["joke_d4", ["met_chassis_d4", "boss_1", "boss_3", "met_gem_d4"], ["npc_stationara_chassis_gem_wait", "npc_stationara_chassis_beige"], ["npc_stationara_chassis_gem_after_1", "npc_stationara_chassis_gem_after_2"]],
		["joke_d4", ["met_chassis_d4", "boss_1", "boss_3", "met_gem_d4", "item_key_gem", "gem_d4_done"], ["npc_stationara_chassis_gem_after_1", "npc_stationara_chassis_gem_after_2"], ["npc_stationara_chassis_gem_wait"]],
		# Nya medlemmen: the reminder follows what is left of the errand, and the reactions follow the bosses.
		["newbie_s3", ["met_newbie_s3"], ["npc_hub_newbie_wait_marknad", "npc_hub_newbie_wait_1", "npc_hub_newbie_wait_2"], ["npc_hub_newbie_wait_shops", "npc_hub_newbie_wait_unet", "npc_hub_newbie_wait_webhallon"]],
		["newbie_s3", ["met_newbie_s3", "seen_marknad_rules"], ["npc_hub_newbie_wait_shops", "npc_hub_newbie_wait_1"], ["npc_hub_newbie_wait_marknad", "npc_hub_newbie_wait_unet", "npc_hub_newbie_wait_webhallon"]],
		["newbie_s3", ["met_newbie_s3", "seen_marknad_rules", "met_rep_webhallon"], ["npc_hub_newbie_wait_unet", "npc_hub_newbie_wait_2"], ["npc_hub_newbie_wait_shops", "npc_hub_newbie_wait_webhallon"]],
		["newbie_s3", ["met_newbie_s3", "seen_marknad_rules", "met_rep_unet"], ["npc_hub_newbie_wait_webhallon", "npc_hub_newbie_wait_2"], ["npc_hub_newbie_wait_shops", "npc_hub_newbie_wait_unet"]],
		["newbie_s3", ["met_newbie_s3", "newbie_s3_done"], ["npc_hub_newbie_after_1", "npc_hub_newbie_after_2"], ["npc_hub_newbie_react_beige", "npc_hub_newbie_react_troll", "npc_hub_newbie_wait_1"]],
		["newbie_s3", ["met_newbie_s3", "newbie_s3_done", "boss_1", "boss_2", "boss_3", "boss_4"], ["npc_hub_newbie_react_beige", "npc_hub_newbie_react_gpu", "npc_hub_newbie_react_psu", "npc_hub_newbie_react_troll"], []],
	]
	for case in cases:
		var id: String = case[0]
		d.flags.clear()
		for flag: String in case[1]:
			d.flags[flag] = true
		var row: Dictionary = d._find_row(id)
		var played := {}
		var empty := false
		for talk in 40:
			var keys: Array[String] = d._next_rotation(id, String(row.get("text", "")))
			empty = empty or keys.is_empty()
			for key in keys:
				played[key] = true
		var where := "%s with %s" % [id, ", ".join(case[1])]
		_expect(String(row.get("kind", "")) == "rotate" and not empty, "%s: every talk has something to say" % where)
		for key: String in case[2]:
			_expect(played.has(key), "%s: %s plays" % [where, key])
		for key: String in case[3]:
			_expect(not played.has(key), "%s: %s does not play" % [where, key])
	# The errand: the report comes once Marknad is read and both store reps are talked to, sets the flag, and the after-talk takes over.
	d.flags.clear()
	d.flags["met_newbie_s3"] = true
	d.flags["seen_marknad_rules"] = true
	d.flags["met_rep_unet"] = true
	_expect(String(d._find_row("newbie_s3")["kind"]) == "rotate", "newbie_s3: one store rep short, the errand is still a reminder")
	d.flags["met_rep_webhallon"] = true
	var report: Dictionary = d._find_row("newbie_s3")
	_expect(String(report["kind"]) == "boxes" and String(report["sets"]) == "newbie_s3_done" and Loc.series(String(report["text"])).size() == 5, "newbie_s3: with all three done the report is five boxes that set newbie_s3_done")
	d.flags["newbie_s3_done"] = true
	_expect(String(d._find_row("newbie_s3")["kind"]) == "rotate" and String(d._find_row("newbie_s3")["text"]).contains("npc_hub_newbie_after_1"), "newbie_s3: after the report the after-talk takes over for good")
	# The Doom quest: the report comes whenever Kylskåpet is held, before the suggestion too (a player who found it first), sets
	# both flags, and the rotation takes over for good.
	for met: Array in [["met_bugs_s4"], ["met_bugs_s4", "met_doom_s4"]]:
		d.flags.clear()
		for flag: String in met:
			d.flags[flag] = true
		d.flags["item_key_kylskap"] = true
		var doom: Dictionary = d._find_row("joke_s4")
		_expect(String(doom["kind"]) == "boxes" and String(doom["text"]) == "npc_hub_bugs_doom_report" and String(doom["sets"]) == "met_doom_s4 doom_s4_done" and Loc.series(String(doom["text"])).size() == 4, "joke_s4 with %s and the item: the report, four boxes that set met_doom_s4 and doom_s4_done (%s)" % [", ".join(met), doom["text"]])
	d.flags["doom_s4_done"] = true
	_expect(String(d._find_row("joke_s4")["kind"]) == "rotate", "joke_s4: after the report the rotation takes over for good")
	d.flags.clear()
	d.flags["met_bugs_s4"] = true
	var ask: Dictionary = d._find_row("joke_s4")
	_expect(String(ask["text"]) == "npc_hub_bugs_doom_ask" and Loc.series(String(ask["text"])).size() == 4, "joke_s4: the suggestion is four boxes (%s)" % ask["text"])
	# Gemtestet: Chassifrågaren asks once boss 3 is down, Regelvakten's paperclip talk plays while the clip is not lent, and the
	# test plays once the clip is held; each then gives way to the rotation for good.
	var gem_rows: Array[Array] = [
		["joke_d4", ["boss_3"], "npc_stationara_chassis_intro", "met_chassis_d4"],
		["joke_d4", ["met_chassis_d4"], "rotate", ""],
		["joke_d4", ["met_chassis_d4", "boss_3"], "npc_stationara_chassis_gem_ask", "met_gem_d4"],
		["joke_d4", ["met_chassis_d4", "boss_3", "met_gem_d4"], "rotate", ""],
		["joke_d4", ["met_chassis_d4", "boss_3", "met_gem_d4", "item_key_gem"], "npc_stationara_chassis_gem_test", "gem_d4_done"],
		["joke_d4", ["met_chassis_d4", "boss_3", "met_gem_d4", "item_key_gem", "gem_d4_done"], "rotate", ""],
		["joke_s2", ["met_rules_s2", "boss_3"], "rotate", ""],
		["joke_s2", ["met_rules_s2", "met_gem_d4"], "npc_hub_rules_gem", "heard_gem_s2"],
		["joke_s2", ["met_rules_s2", "met_gem_d4", "heard_gem_s2", "item_key_gem"], "rotate", ""],
		["joke_s2", ["met_rules_s2", "met_gem_d4", "heard_gem_s2", "item_key_gem", "gem_d4_done"], "rotate", ""],
		["joke_s2", ["met_gem_d4"], "npc_hub_rules_intro", "met_rules_s2"],
	]
	for case in gem_rows:
		d.flags.clear()
		for flag: String in case[1]:
			d.flags[flag] = true
		var gem_row: Dictionary = d._find_row(String(case[0]))
		var what := "rotate" if String(gem_row.get("kind", "")) == "rotate" else String(gem_row.get("text", ""))
		_expect(what == case[2] and String(gem_row.get("sets", "")) == case[3], "%s with %s: %s (%s, sets %s)" % [case[0], ", ".join(case[1]), case[2], what, gem_row.get("sets", "")])
	_expect(Loc.series("npc_stationara_chassis_gem_ask").size() == 4 and Loc.series("npc_stationara_chassis_gem_test").size() == 4 and Loc.series("npc_hub_rules_gem").size() == 2, "Gemtestet's talks are four, four and two boxes")
	# Stammisen in S1 after the reveal: two boxes once, then his rotation again.
	d.flags.clear()
	d.flags["met_stammisen_s1"] = true
	d.flags["reveal_seen"] = true
	var after: Dictionary = d._find_row("stammisen_s1")
	_expect(String(after["kind"]) == "boxes" and String(after["text"]) == "npc_hub_stammisen_after_reveal" and String(after["sets"]) == "heard_after_reveal", "stammisen_s1: after the reveal he says so once (%s)" % after["text"])
	d.flags["heard_after_reveal"] = true
	_expect(String(d._find_row("stammisen_s1")["text"]) != "npc_hub_stammisen_after_reveal", "and then not again")
	# Stammisen in O1 after the reveal, where the ending hands the player back: two boxes once (boss 3's thread was his
	# question, the trolls were never all his), then his rotation again.
	d.flags.clear()
	d.flags["met_stammisen_o1"] = true
	_expect(String(d._find_row("stammisen_o1")["kind"]) == "rotate", "stammisen_o1: before the reveal his rotation")
	d.flags["reveal_seen"] = true
	var after_o1: Dictionary = d._find_row("stammisen_o1")
	_expect(String(after_o1["kind"]) == "boxes" and String(after_o1["text"]) == "npc_ovriga_stammisen_after_reveal" and String(after_o1["sets"]) == "heard_o1_after_reveal", "stammisen_o1: after the reveal he says so once (%s)" % after_o1["text"])
	_expect(Loc.series("npc_ovriga_stammisen_after_reveal").size() == 2, "in two boxes")
	d.flags["heard_o1_after_reveal"] = true
	_expect(String(d._find_row("stammisen_o1")["kind"]) == "rotate", "and then not again")
	d.flags.clear()
	_house_npcs_done = true


func _check_text(rows: Array[PackedStringArray]) -> void:
	var font := load(FONT_PATH) as FontFile
	var unresolved: PackedStringArray = []
	var mismatched: PackedStringArray = []
	var missing_glyphs := {}
	var keys := {}
	for row in rows:
		keys[row[0]] = row[1]
	for key: String in keys:
		var sv: String = keys[key]
		if not Loc.has(key):
			unresolved.append(key)
			continue
		var shown := String(TranslationServer.translate(key))
		if shown != sv.replace("\\n", "\n"):
			mismatched.append(key)
		for ch in shown:
			if ch != "\n" and font != null and not font.has_char(ch.unicode_at(0)):
				missing_glyphs[ch] = key
	_expect(unresolved.is_empty(), "every key in strings.csv resolves through tr() (unresolved: %s)" % ", ".join(unresolved.slice(0, 5)))
	_expect(mismatched.is_empty(), "tr() returns the CSV text with \\n turned into a line break (differs: %s)" % ", ".join(mismatched.slice(0, 5)))
	_expect(missing_glyphs.is_empty(), "the font has a glyph for every character in the text (missing: %s)" % str(missing_glyphs.keys()))
	var gaps: PackedStringArray = []
	for key: String in keys:
		var tail := key.get_slice("_", key.get_slice_count("_") - 1)
		if tail.is_valid_int() and int(tail) > 1:
			var stem := key.trim_suffix(tail)
			# haggle_5, ui_perk_2 and the like are not runs: a run starts at _1
			if keys.has(stem + "1") and not keys.has(stem + str(int(tail) - 1)):
				gaps.append(key)
	_expect(gaps.is_empty(), "numbered series have no gaps (%s)" % ", ".join(gaps.slice(0, 5)))
	_expect(Loc.text("npc_hub_stammisen_intro_1").contains("\n"), "\\n in the CSV is a real line break at runtime")
	_expect(Loc.text("ui_pickup_item", {"item": "Kabel"}) == "Du tog Kabel.", "{item} is filled by Loc.text")
	_expect(Loc.text("ui_rank_up_body", {"rank": "Medlem"}) == "Du är nu Medlem.\nHP fylldes på.", "{rank} is filled and the line break stays")
	_expect(Loc.plural("ui_likes", 1) == "1 upp-tumme", "plural: 1 picks _one")
	_expect(Loc.plural("ui_likes", 0) == "0 upp-tummar", "plural: 0 picks _other")
	_expect(Loc.plural("ui_likes", 12) == "12 upp-tummar", "plural: 12 picks _other")
	_expect(Loc.plural("npc_marknad_board_count", 8) == "8 annonser", "plural with another prefix")
	_expect(Loc.series("npc_hub_stammisen_intro").size() == 6, "series: intro has 6 boxes")
	_expect(Loc.series("npc_grafikkort_grind_ask").size() == 1, "series: a single key is its own series")
	_expect(Loc.series("no_such_text_at_all").is_empty(), "series: unknown prefix is empty")
	_expect(not Loc.has("no_such_text_at_all") and not Loc.has(""), "has(): unknown and empty keys are false")


func _check_table() -> void:
	var rows := _read_csv(TABLE_PATH)
	var header := rows.pop_front() as PackedStringArray
	_expect(header == PackedStringArray(["id", "when", "kind", "speaker", "text", "sets", "notes"]), "dialogues.csv header")
	var ids := {}
	var listed: Array[String] = []  # the text column of every row, rotation lists included
	for row in rows:
		var entry := {}
		for i in header.size():
			entry[header[i]] = row[i]
		var where := "%s (%s)" % [entry["id"], entry["text"]]
		_expect(entry["kind"] in ["boxes", "bark", "rotate"], "dialogues.csv kind is boxes, bark or rotate: %s" % where)
		_expect(Loc.has(entry["speaker"]), "dialogues.csv speaker is a text key: %s" % where)
		if entry["kind"] == "rotate":
			_check_rotation(entry, where)
			listed.append(entry["text"])
		else:
			var series := Loc.series(entry["text"])
			_expect(not series.is_empty(), "dialogues.csv text resolves: %s" % where)
			if entry["kind"] == "bark":
				_expect(series.size() >= 2, "dialogues.csv bark has variants: %s" % where)
			listed.append(entry["text"])
		if entry["when"].is_empty():
			ids[entry["id"]] = true
		elif not ids.has(entry["id"]):
			ids[entry["id"]] = false
	for id: String in ids:
		_expect(ids[id], "dialogues.csv: %s ends in a row without `when`, so something always plays" % id)
	_expect(_dialogue._rows.size() == ids.size(), "Dialogue loaded %d ids from dialogues.csv" % ids.size())
	_check_hints_reachable(listed)


## A `rotate` row (see the header of the Dialogue autoload): at least two entries, every key resolves, the flags of a
## condition are plain names, and one entry has no condition, so a talk always has something to play.
func _check_rotation(entry: Dictionary, where: String) -> void:
	var entries := String(entry["text"]).split(" ", false)
	_expect(entries.size() >= 2, "dialogues.csv rotation has entries: %s" % where)
	var open_entry := false
	var bad_keys: Array[String] = []
	var bad_flags: Array[String] = []
	for item in entries:
		var parts := item.split("|", true, 1)
		for key in parts[0].split(",", false):
			if Loc.series(key).is_empty():
				bad_keys.append(key)
		if parts.size() == 1:
			open_entry = true
		else:
			for flag in parts[1].split("+", false):
				if not flag.trim_prefix("!").is_valid_identifier():
					bad_flags.append(flag)
	_expect(bad_keys.is_empty(), "dialogues.csv rotation keys resolve: %s (%s)" % [where.get_slice(" (", 0), ", ".join(bad_keys)])
	_expect(bad_flags.is_empty(), "dialogues.csv rotation conditions are flag names: %s (%s)" % [where.get_slice(" (", 0), ", ".join(bad_flags)])
	_expect(open_entry, "dialogues.csv rotation has an entry without a condition: %s" % where.get_slice(" (", 0))


## Every written NPC hint (`npc_*_hint_*`) is played by something: a row of the table, or a text key that a script names.
## A hint nobody reads is a line the player never sees (v0.3.0 review, M5).
func _check_hints_reachable(listed: Array[String]) -> void:
	var used := {}
	for text in listed:
		for item in text.split(" ", false):
			for key in item.get_slice("|", 0).split(",", false):
				used[key] = true
	var source := ""
	var dirs: Array[String] = ["res://scripts"]
	while not dirs.is_empty():
		var dir: String = dirs.pop_back()
		for sub in DirAccess.get_directories_at(dir):
			dirs.append(dir + "/" + sub)
		for file in DirAccess.get_files_at(dir):
			if file.ends_with(".gd"):
				source += FileAccess.get_file_as_string(dir + "/" + file)
	var dead: Array[String] = []
	var hints := 0
	for file in DirAccess.get_files_at("res://locale/sections"):
		if not file.ends_with(".csv"):
			continue
		for row in CsvTable.rows("res://locale/sections/" + file):
			var key: String = row.key
			if not key.begins_with("npc_") or not "_hint_" in key:
				continue
			hints += 1
			# a series key (`..._hint_x_1`) counts through its prefix
			var stem := key.trim_suffix("_" + key.get_slice("_", key.get_slice_count("_") - 1)) if key.get_slice("_", key.get_slice_count("_") - 1).is_valid_int() else key
			if not used.has(key) and not used.has(stem) and not source.contains("\"%s\"" % key) and not source.contains("\"%s\"" % stem):
				dead.append(key)
	_expect(hints >= 40, "the hint check read the NPC hints of every section (%d)" % hints)
	_expect(dead.is_empty(), "every NPC hint line is played by a dialogue row or a script (never played: %s)" % ", ".join(dead))


func _check_flows() -> void:
	var d := _dialogue
	var finished_count := [0]
	d.finished.connect(func() -> void: finished_count[0] += 1)
	var blips := [0]
	d.blip.connect(func() -> void: blips[0] += 1)

	# Control: with no dialogue open a press reaches the polling overworld once.
	_poller = APoller.new()
	root.add_child(_poller)
	await process_frame
	await _press(&"btn_a")
	_expect(_poller.seen == 1, "harness: a btn_a press with no dialogue open is seen by polling code (%d)" % _poller.seen)
	_poller.seen = 0

	# First talk to Stammisen: 5 boxes, each needs one press to finish typing and one to advance.
	d.flags.clear()
	d.start_for(&"stammisen_s1")
	await process_frame
	_expect(d.active and _box.visible, "start_for opens the box")
	_expect(_box.state == TYPING, "text is typed out first")
	_expect(_box.get_node("%Tab").visible and _box.get_node("%Name").text == "Stammisen", "speaker tab shows the name")
	# The label has room for three lines with the descenders (two rows below the baseline) and the shadow of the last one,
	# or `clip_text` cuts "g" to "q" and "," to "." (v0.3.0 review, H1), and it stays inside the box.
	var label: Label = _box.get_node("%Text")
	var need := 3 * label.get_line_height() + 2 * label.get_theme_constant("line_spacing") + 3
	_expect(label.size.y >= need, "the dialogue label (%d px) is tall enough for three lines with descenders (%d px)" % [label.size.y, need])
	_expect(label.position.y + label.size.y <= _box.get_node("%Box").size.y - 2, "and it ends above the box's bottom border")
	var intro := Loc.series("npc_hub_stammisen_intro")
	for i in intro.size():
		_expect(_box.get_node("%Text").text == Loc.text(intro[i]), "box %d shows %s" % [i + 1, intro[i]])
		await _press(&"btn_a")
		_expect(_box.state == WAIT and _box.get_node("%Text").visible_characters == -1, "btn_a while typing shows the whole box (box %d)" % [i + 1])
		await _press(&"btn_a")
	await _settle()
	_expect(not d.active and not _box.visible, "the box closes after the last press")
	_expect(d.has_flag("met_stammisen_s1"), "first talk sets met_stammisen_s1")
	_expect(finished_count[0] == 1, "finished fired once")
	_expect(_poller.seen == 0, "polling code never sees a press the dialogue took, also not the one that closed the last box (%d seen)" % _poller.seen)

	# Later talks are a rotation: one entry of the row's list per talk (M5), the same text never twice in a row, and the
	# position is kept in a flag that the save carries. (S8's rows for this id play the tone hint until the news is
	# commented, the thank-you once after it and the Konami hint once; with those out of the way the rotation is what is
	# left. check_s8 covers those rows.)
	d.flags["news_s1_done"] = true
	d.flags["heard_after_news_s1"] = true
	d.flags["help_s2_done"] = true
	d.flags["heard_konami_hint"] = true
	var entries: Array[String] = []  # what the row can say with the S2 help post closed (an entry with a condition plays while it holds)
	for item in String(d._find_row("stammisen_s1")["text"]).split(" ", false):
		var parts := item.split("|", true, 1)
		if parts.size() == 1 or d._when_holds(parts[1].replace("+", " ")):
			entries.append(Loc.text(parts[0]))
	var last := ""
	var distinct := {}
	for i in entries.size() * 2:
		d.start_for(&"stammisen_s1")
		await process_frame
		var shown: String = _box.get_node("%Text").text
		_expect(shown == entries[i % entries.size()], "later talk %d is entry %d of the rotation, round and round" % [i + 1, i % entries.size() + 1])
		_expect(shown != last, "later talk %d differs from the one before" % [i + 1])
		last = shown
		distinct[shown] = true
		await _dismiss()
	_expect(distinct.size() == entries.size(), "the rotation plays all %d of its entries (%d)" % [entries.size(), distinct.size()])
	_expect(int(d.flags["rot_stammisen_s1"]) == 0, "the position is a flag, back at the start after two rounds")

	# Typewriter: partway through after a moment, whole after btn_a, and blips on the way.
	blips[0] = 0
	d.say(["npc_hub_stammisen_intro_5"])
	await create_timer(0.15).timeout
	var typed: Label = _box.get_node("%Text")
	_expect(typed.visible_characters > 0 and typed.visible_characters < typed.get_total_character_count(), "typewriter is partway after 0.15 s (%d of %d)" % [typed.visible_characters, typed.get_total_character_count()])
	_expect(blips[0] > 0, "blip signal fires while typing (%d)" % blips[0])
	await _dismiss()

	# Choices: down, wrap-around, confirm. The tone prompt is spoken by the player.
	var picked: Array = [null]
	(func() -> void: picked[0] = await d.ask_tone()).call()
	await process_frame
	_expect(_box.get_node("%Name").text == "Swec-gubben", "tone prompt is spoken by the player")
	_expect(not _box.get_node("%Choices").visible, "choices wait for the prompt to finish typing")
	await _press(&"btn_a")
	var choice_text: Label = _box.get_node("%ChoiceText")
	var cursor: Control = _box.get_node("%Cursor")
	_expect(_box.get_node("%Choices").visible and choice_text.text == " Saklig\n Syrlig\n Snäll\n Tillbaka", "three tones and a way back listed (the cursor is a sprite in the column in front)")
	_expect(_box.cursor_index == 0 and cursor.position.y == 6.0, "the first is selected, the cursor sprite on its row")
	await _press(&"btn_down")
	_expect(_box.cursor_index == 1 and cursor.position.y == 16.0, "btn_down moves the cursor")
	await _press(&"btn_up")
	await _press(&"btn_up")
	_expect(_box.cursor_index == 3 and cursor.position.y == 36.0, "btn_up wraps from the first to the last")
	await _press(&"btn_b")
	await _settle()
	_expect(picked[0] == &"", "btn_b backs out of the tone prompt: ask_tone returns an empty name (%s)" % str(picked[0]))
	_expect(not _dialogue.active, "and the dialogue is closed")
	picked[0] = null
	(func() -> void: picked[0] = await d.ask_tone()).call()
	await process_frame
	await _press(&"btn_a")
	await _press(&"btn_down")
	await _press(&"btn_down")
	await _press(&"btn_down")
	await _press(&"btn_a")
	await _settle()
	_expect(picked[0] == &"", "the row Tillbaka backs out too (%s)" % str(picked[0]))
	picked[0] = null
	(func() -> void: picked[0] = await d.ask_tone()).call()
	await process_frame
	await _press(&"btn_a")
	await _press(&"btn_up")
	await _press(&"btn_up")
	await _press(&"btn_a")
	await _settle()
	_expect(picked[0] == &"snall", "ask_tone returns &\"snall\" for the third entry (%s)" % str(picked[0]))
	var cancelled: Array = [null]
	(func() -> void: cancelled[0] = await d.ask("ui_tone_prompt", ["ui_yes", "ui_no"], {"cancel": 1})).call()
	await process_frame
	await _press(&"btn_a")
	await _press(&"btn_b")
	await _settle()
	_expect(cancelled[0] == 1, "btn_b picks the cancel index (%s)" % str(cancelled[0]))

	# A second call while a text is open is refused and does not disturb it.
	d.say(["ui_ok"])
	await process_frame
	var refused := [false]
	(func() -> void:
		var result: int = await d.ask("ui_yes", ["ui_ok"])
		refused[0] = result == -1).call()
	await process_frame
	_expect(refused[0] and _box.get_node("%Text").text == "OK", "a second call while busy is refused")
	await _dismiss()

	# Position: row 7 and below flips the box to the top.
	for case in [[{"tile_row": 6}, 130.0], [{"tile_row": 7}, 2.0], [{"top": true}, 2.0], [{}, 130.0]]:
		d.say(["ui_ok"], case[0])
		await process_frame
		_expect(_box.get_node("%Box").position.y == case[1], "box y for %s is %s" % [str(case[0]), case[1]])
		await _dismiss()

	# Overworld contract: connect on tree entry, play npc targets only, hold `locked` while open.
	var world := FakeOverworld.new()
	root.add_child(world)
	await process_frame
	await process_frame
	world.interacted.emit("news_s1", "news")
	await process_frame
	_expect(not d.active and not world.locked, "kinds other than npc are not dialogue")
	world.interacted.emit("stammisen_d1", "npc")
	await process_frame
	_expect(d.active and world.locked, "npc interact opens the dialogue and sets locked")
	_expect(_box.get_node("%Box").position.y == 130.0, "interact_tile_row 4 keeps the box at the bottom")
	await _dismiss()
	_expect(not d.active and not world.locked, "closing the dialogue clears locked")
	world.interact_tile_row = 8
	world.interacted.emit("stammisen_o1", "npc")
	await process_frame
	_expect(_box.get_node("%Box").position.y == 2.0, "interact_tile_row 8 flips the box to the top")
	await _dismiss()
	_expect(d.has_flag("met_stammisen_d1") and d.has_flag("met_stammisen_o1"), "each Stammisen room has its own first-talk flag")
	world.queue_free()
	await process_frame

	# The same from `tile` and `facing`, the way the S2 overworld offers them: the row of the target counts.
	var tile_world := FakeTileWorld.new()
	root.add_child(tile_world)
	await process_frame
	await process_frame
	for case in [[Vector2i(5, 4), Vector2i(0, 1), 130.0], [Vector2i(5, 6), Vector2i(0, 1), 2.0], [Vector2i(5, 8), Vector2i(0, -1), 2.0], [Vector2i(5, 5), Vector2i(-1, 0), 130.0]]:
		tile_world.tile = case[0]
		tile_world.facing = case[1]
		tile_world.interacted.emit("grindvakten", "npc")
		await process_frame
		_expect(_box.get_node("%Box").position.y == case[2], "tile %s facing %s puts the box at y %s" % [str(case[0]), str(case[1]), case[2]])
		await _dismiss()
	tile_world.queue_free()
	await process_frame


## Sends a press and a release of an input action. parse_input_event buffers them and the engine dispatches them at the
## start of the next frame, before `process_frame` and every _process, which is the order real key presses arrive in.
func _press(action: StringName) -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame


## Presses btn_a while the box is up, then waits until the dialogue has finished (the box hides at once, `active` and
## the overworld's `locked` hold for DIALOGUE_LOCK_SEC more).
func _dismiss() -> void:
	for i in 24:
		if not _box.visible:
			break
		await _press(&"btn_a")
	await _settle()


func _settle() -> void:
	await process_frame
	var until := Time.get_ticks_msec() + 2000
	while _dialogue.active and Time.get_ticks_msec() < until:
		await process_frame
	await process_frame


func _read_csv(path: String) -> Array[PackedStringArray]:
	var rows: Array[PackedStringArray] = []
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return rows
	while not file.eof_reached():
		var line := file.get_csv_line()
		if line.size() > 1:
			rows.append(line)
	return rows


func _finish() -> void:
	if _failures.is_empty():
		print("S3 CHECK PASS")
		quit(0)
	else:
		for f in _failures:
			printerr("S3 CHECK FAIL: ", f)
		quit(1)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)
