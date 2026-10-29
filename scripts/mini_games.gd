# res://scripts/mini_games.gd
class_name MiniGames
extends RefCounted
## The records of the mini-games (docs/GDD-tech.md section 36): for each page of each mini-game, how often it was cleared and the
## best time. The Session owns one, saves it as the section `minigames` and hands a copy to every encounter as `ctx.minigames`,
## so a mini-game can show the record on its tally without reaching for the save. The first clear of a page is a Profile flag
## (`clear_flag`), which the Session sets; this only keeps the numbers. A save from before the mini-games has no section and
## starts with no records.

const SAVE_SECTION := "minigames"

## "<mode>:<page>" -> {clears, best_sec}
var records: Dictionary = {}


## The flag of the first clear of `page` of the mini-game whose mode scene is `mode`: `mini_doom_p1_clear`.
static func clear_flag(mode: String, page: String) -> String:
	return "%s_%s_clear" % [mode, page]


static func key(mode: String, page: String) -> String:
	return "%s:%s" % [mode, page]


## The best time of a page in `from` (a `records` dictionary, or `ctx.minigames`), or -1 when it was never cleared.
static func best_of(from: Dictionary, mode: String, page: String) -> float:
	var entry: Dictionary = from.get(key(mode, page), {})
	return float(entry.get("best_sec", -1.0))


## A clear of `page`: one more clear, and the time when it beats the record.
func note_clear(mode: String, page: String, seconds: float) -> void:
	var entry: Dictionary = records.get(key(mode, page), {"clears": 0, "best_sec": -1.0})
	entry.clears = int(entry.clears) + 1
	if float(entry.best_sec) < 0.0 or seconds < float(entry.best_sec):
		entry.best_sec = snappedf(seconds, 0.01)
	records[key(mode, page)] = entry


func snapshot() -> Dictionary:
	return records.duplicate(true)


func restore(data: Variant) -> void:
	records.clear()
	if data is Dictionary:
		for k: String in data:
			var entry: Variant = data[k]
			if entry is Dictionary:
				records[k] = {"clears": int(entry.get("clears", 0)), "best_sec": float(entry.get("best_sec", -1.0))}
