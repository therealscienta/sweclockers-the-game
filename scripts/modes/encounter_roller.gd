# res://scripts/modes/encounter_roller.gd
class_name EncounterRoller
extends RefCounted
## Step counters behind hidden wild encounters (docs/GDD-systems.md section 3). Pure logic: the overworld feeds it
## every step and acts on the answer. S4 owns what an encounter becomes; this only says when one starts.

var rng := RandomNumberGenerator.new()
var grace := 0  ## steps left with no roll after entering a room
var cooldown := 0  ## steps left with no roll after a fight
var zone_steps := 0  ## zone tiles stepped on since the last fight


func enter_room() -> void:
	grace = Game.const_int("ENC_ROOM_GRACE_STEPS")


func fight_finished() -> void:
	cooldown = Game.const_int("ENC_COOLDOWN_STEPS")
	zone_steps = 0


## One finished step. `chance` is the roll for this tile (ENC_CHANCE_STEP x zone scale x perks). True starts an encounter.
func step(on_zone: bool, chance: float) -> bool:
	var quiet := grace > 0 or cooldown > 0
	grace = maxi(grace - 1, 0)
	cooldown = maxi(cooldown - 1, 0)
	if not on_zone:
		return false
	zone_steps += 1
	if quiet:
		return false
	if zone_steps >= Game.const_int("ENC_PITY_STEPS") or rng.randf() < chance:
		zone_steps = 0
		return true
	return false
