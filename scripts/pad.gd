# res://scripts/pad.gd
class_name Pad
extends RefCounted
## The controller's names (docs/GDD-tech.md section 4). The game's buttons are the actions of the input map (`btn_a` is the pad's
## bottom button, `btn_b` the right one, `btn_pause` its menu button, `btn_map` its select button), the same on every pad; what the pad's own face calls them
## depends on its family, and the Kontroller list in the settings says so. Nothing here reads input.

const XBOX := &"xbox"
const PLAYSTATION := &"playstation"
const NINTENDO := &"nintendo"
const FAMILIES: Array[StringName] = [XBOX, PLAYSTATION, NINTENDO]
## The buttons the list names: the text keys are `pad_<button>_<family>`.
const BUTTONS: Array[StringName] = [&"a", &"b", &"start", &"map"]

## Lower-case pieces of the name a pad reports (`Input.get_joy_name`; in a browser the Gamepad API's id, which also carries the
## vendor id in hex: Sony 054c, Nintendo 057e). Anything else is taken for an Xbox-style pad.
const PLAYSTATION_NAMES: Array[String] = ["playstation", "dualshock", "dualsense", "ps3", "ps4", "ps5", "sony", "054c"]
const NINTENDO_NAMES: Array[String] = ["nintendo", "switch", "joy-con", "pro controller", "057e"]
## The rows of the controller list. `pad_jump` belongs to the dormant boss stages and is not shown, like `ui_controls_jump`.
const ROW_KEYS: Array[String] = ["pad_move", "pad_a", "pad_b", "pad_flee", "pad_pause"]


## The family a pad of this name belongs to.
static func family_of(joy_name: String) -> StringName:
	var lower := joy_name.to_lower()
	for piece in PLAYSTATION_NAMES:
		if lower.contains(piece):
			return PLAYSTATION
	for piece in NINTENDO_NAMES:
		if lower.contains(piece):
			return NINTENDO
	return XBOX


## True while a pad is connected. A browser lists none until the player has pressed a button on it.
static func connected() -> bool:
	return not Input.get_connected_joypads().is_empty()


## The family of the first connected pad, Xbox when there is none.
static func family() -> StringName:
	var pads := Input.get_connected_joypads()
	return family_of(Input.get_joy_name(pads[0])) if not pads.is_empty() else XBOX


## What a pad of `of` calls the game's button (`a`, `b`, `start` or `map`): "A", "Cirkel (B)", "Plus", "Minus".
static func button_name(button: StringName, of: StringName) -> String:
	return Loc.text("pad_%s_%s" % [button, of])


## The texts of the controller list for a pad of `of`, in the order of `ROW_KEYS`.
static func lines(of: StringName) -> Array[String]:
	var names := {"a": button_name(&"a", of), "b": button_name(&"b", of), "start": button_name(&"start", of), "map": button_name(&"map", of)}
	var out: Array[String] = []
	for key in ROW_KEYS:
		out.append(Loc.text(key, names))
	return out
