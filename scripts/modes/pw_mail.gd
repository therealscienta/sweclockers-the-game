# res://scripts/modes/pw_mail.gd
class_name PwMail
extends RefCounted
## Step 1 of the password mini-game, the private messages (docs/GDD-tech.md section 38): a run sorts PW_MAILS messages, PW_MAIL_FAKES of them
## from a fake moderator and the rest from the real one, into "Äkta" and "Falsk". The pool is data/minigames/pw_mail.csv (`id,fake,badge`);
## the texts are `mini_pw_mail_<id>_from`, `_subject`, `_body` and `_tell` (what gives a fake away, or why a real one is real). The tells of
## a fake are the same four as in the fake moderators' battle: a badge that is not the violet Moderator one (a paper "MOD", Medlem, or a
## misspelt Moderater), a rush, spelling mistakes, and above all that he asks for a password, which no real moderator does (rule twelve).
##
## Sorting at least PW_MAIL_NEED right unlocks Märkeskontroll in step 2. Marking everything fake gets PW_MAIL_FAKES right, which is fewer, so
## guessing one way never unlocks it.

const POOL_PATH := "res://data/minigames/pw_mail.csv"

static var _pool: Array[Dictionary] = []  ## {id, fake, badge}


static func pool() -> Array[Dictionary]:
	if _pool.is_empty():
		for row in CsvTable.rows(POOL_PATH):
			_pool.append({"id": String(row.id), "fake": int(row.fake) == 1, "badge": String(row.badge)})
	return _pool


## The run's messages: PW_MAIL_FAKES fake and the rest real, picked from the pool and shuffled by `rng`.
static func pick(rng: RandomNumberGenerator, number: Callable) -> Array[Dictionary]:
	var fakes: Array[Dictionary] = []
	var reals: Array[Dictionary] = []
	for row in pool():
		(fakes if row.fake else reals).append(row)
	_shuffle(fakes, rng)
	_shuffle(reals, rng)
	var want_fake := mini(int(number.call("PW_MAIL_FAKES")), fakes.size())
	var want_real := mini(int(number.call("PW_MAILS")) - want_fake, reals.size())
	var out: Array[Dictionary] = []
	out.append_array(fakes.slice(0, want_fake))
	out.append_array(reals.slice(0, want_real))
	_shuffle(out, rng)
	return out


static func _shuffle(list: Array[Dictionary], rng: RandomNumberGenerator) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var held := list[i]
		list[i] = list[j]
		list[j] = held


## True when marking `row` as fake (`said_fake`) or as real was right.
static func right(row: Dictionary, said_fake: bool) -> bool:
	return bool(row.fake) == said_fake


static func unlocks(right_count: int, number: Callable) -> bool:
	return right_count >= int(number.call("PW_MAIL_NEED"))
