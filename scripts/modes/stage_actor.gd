# res://scripts/modes/stage_actor.gd
class_name StageActor
extends Node2D
## Anything in a stage that moves and can touch the player (S7): enemies, shots, a boss and the things it throws. The
## node's position is the middle of its feet, `box` its hit box. `Stage` calls `tick()` once per physics tick and
## `on_player_touch()` when the hit box overlaps the player's. Subclasses override those two and `_draw()`.

var stage: Stage
var box := Vector2(12, 12)
## Removed at the end of the tick it is set in.
var dead := false
## The player is hurt on contact, by `damage_pct` of max HP.
var harmful := true
var damage_pct := 0.2
## Landing on it while falling kills it (every stage troll and bot has 1 HP).
var stompable := false
## Identifies a stage enemy for the checkpoint bookkeeping; empty for shots and anything that never comes back.
var key := ""


func hit_rect() -> Rect2:
	return Rect2(position.x - box.x * 0.5, position.y - box.y, box.x, box.y)


func tick(_dt: float) -> void:
	pass


## The default contact: a stomp from above kills it, anything else hurts. Subclasses with their own rules override this.
func on_player_touch(player: StagePlayer) -> void:
	if dead:
		return
	if stompable and player.can_stomp(hit_rect()):
		stomp(player)
	elif harmful:
		stage.hurt_player(damage_pct, position.x, self)


func stomp(player: StagePlayer) -> void:
	player.stomp_bounce()
	die(true)
	stage.stomped(position)


## `by_player` is a stomp; a shot that left the stage just goes.
func die(by_player := false) -> void:
	if dead:
		return
	dead = true
	if by_player:
		stage.sfx.emit(&"enemy_defeated")
		stage.on_enemy_killed(self)
