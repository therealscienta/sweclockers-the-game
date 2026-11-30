# res://scripts/modes/pw_pass.gd
class_name PwPass
extends RefCounted
## Step 1 of the password mini-game, the passphrase (docs/GDD-tech.md section 38): the rules, with no node. The player picks
## PW_WORDS_PICK words from the bank of data/minigames/pw_words.csv, and each word has `bits`, how hard it is to guess (a top-ten password
## 1 or 2, the site's own name 4, an ordinary word 10 to 12, a made-up compound 17). The sum is the passphrase's guessing bits; the cracker
## bot needs bits / PW_BITS_PER_SEC seconds and gives up after PW_CRACK_LIMIT_SEC, so only a passphrase of PW_BITS_T3 bits or more holds out.
## The tier (0 Dåligt, 1 Svagt, 2 Okej, 3 Starkt) is what step 2 gets from it: the free Saltkar at the start (PW_SALT_T0 to T3).
##
## Nothing here is typed and nothing is a real password: the player only chooses from the bank, and only the tier is kept. The numbers
## come through a Callable (the Game autoload's const_float), so a `--script` check compiles it.

const WORDS_PATH := "res://data/minigames/pw_words.csv"

static var _words: Array[Dictionary] = []  ## {id, bits}


static func words() -> Array[Dictionary]:
	if _words.is_empty():
		for row in CsvTable.rows(WORDS_PATH):
			_words.append({"id": String(row.id), "bits": float(row.bits)})
	return _words


static func bits_of_word(id: String) -> float:
	for w in words():
		if w.id == id:
			return float(w.bits)
	return 0.0


## The guessing bits of a passphrase, the ids of its words.
static func bits_of(ids: Array) -> float:
	var sum := 0.0
	for id: String in ids:
		sum += bits_of_word(id)
	return sum


static func tier_of(bits: float, number: Callable) -> int:
	if bits >= float(number.call("PW_BITS_T3")):
		return 3
	if bits >= float(number.call("PW_BITS_T2")):
		return 2
	if bits >= float(number.call("PW_BITS_T1")):
		return 1
	return 0


## How long the cracker needs, in seconds of its own clock (it gives up at PW_CRACK_LIMIT_SEC).
static func crack_sec(bits: float, number: Callable) -> float:
	return bits / float(number.call("PW_BITS_PER_SEC"))


static func holds(bits: float, number: Callable) -> bool:
	return crack_sec(bits, number) >= float(number.call("PW_CRACK_LIMIT_SEC"))


## The free Saltkar at the start of step 2 for a passphrase of `tier`.
static func salt_for(tier: int, number: Callable) -> int:
	return int(number.call("PW_SALT_T%d" % clampi(tier, 0, 3)))
