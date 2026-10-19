# res://scripts/konami.gd
class_name Konami
extends RefCounted
## The rolling input buffer of the Konami cheat (docs/GDD-systems.md section 8, docs/GDD-tech.md section 17). It keeps the
## last `length` counted inputs (the four directions, btn_b and btn_a), forgets them after `timeout_sec` without one, and
## says when the last ten are the code. It knows no node and no autoload, so a check can feed it any inputs at any times.

## Up, up, down, down, left, right, left, right, B, A.
const SEQUENCE: Array[StringName] = [
	&"btn_up", &"btn_up", &"btn_down", &"btn_down", &"btn_left", &"btn_right", &"btn_left", &"btn_right", &"btn_b", &"btn_a",
]
## The inputs the buffer takes in. Pause and everything else pass by without clearing it.
const COUNTED: Array[StringName] = [&"btn_up", &"btn_down", &"btn_left", &"btn_right", &"btn_b", &"btn_a"]

var length: int
var timeout_sec: float

var _inputs: Array[StringName] = []
var _last_at := -INF


## `buffer_len` is KONAMI_BUFFER_LEN and `timeout` KONAMI_TIMEOUT_SEC. A buffer shorter than the code could never match,
## so it is never shorter.
func _init(buffer_len := 10, timeout := 1.0) -> void:
	length = maxi(buffer_len, SEQUENCE.size())
	timeout_sec = timeout


static func counts(action: StringName) -> bool:
	return COUNTED.has(action)


## Takes one press at `now` (seconds). True when it completes the code, and the buffer is empty again. A gap of more
## than `timeout_sec` since the last counted input empties it first; the buffer rolls, so a slip before the code does not
## stop it.
func feed(action: StringName, now: float) -> bool:
	if not counts(action):
		return false
	if now - _last_at > timeout_sec:
		_inputs.clear()
	_last_at = now
	_inputs.append(action)
	if _inputs.size() > length:
		_inputs.pop_front()
	if _ends_with_code():
		clear()
		return true
	return false


## True when the counted inputs end with the code up to its B, so the next A completes it. A system that also answers
## a B press (the bag, S9) leaves that press alone while this holds, or the code could never reach its A.
func awaiting_final() -> bool:
	var n := SEQUENCE.size() - 1
	var offset := _inputs.size() - n
	if offset < 0:
		return false
	for i in n:
		if _inputs[offset + i] != SEQUENCE[i]:
			return false
	return true


func clear() -> void:
	_inputs.clear()
	_last_at = -INF


func size() -> int:
	return _inputs.size()


func _ends_with_code() -> bool:
	var offset := _inputs.size() - SEQUENCE.size()
	if offset < 0:
		return false
	for i in SEQUENCE.size():
		if _inputs[offset + i] != SEQUENCE[i]:
			return false
	return true
