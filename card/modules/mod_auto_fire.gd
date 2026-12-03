extends CardModule
## AUTO-FIRE (CONTROL): the weapon in hand fires by itself at the nearest enemy it can see
## (within Tuning.card_autofire_range, no wall between); the held gun turns to that target.
## It takes manual fire's place: the fire button does nothing while it is slotted (the mouse
## still aims the dash). Magazines and reloads are the weapon's own.
## Ejected: manual fire is back.

var target: Node2D
var aim := Vector2.ZERO      ## toward the target (ZERO: none in sight)
var shots := 0
var _fired_until := -1.0


func on_slot() -> void:
	game.player.set(&"fire_locked", true)


func on_eject() -> void:
	if is_instance_valid(game.player):
		game.player.set(&"fire_locked", false)
	target = null
	aim = Vector2.ZERO


## The nearest enemy in range with a clear line (null: none).
func pick() -> Node2D:
	var me := game.player as Node2D
	var best: Node2D = null
	var best_d := Tuning.card_autofire_range * Tuning.card_autofire_range
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		var n := e as Node2D
		if n == null or n.is_queued_for_deletion():
			continue
		var d := me.global_position.distance_squared_to(n.global_position)
		if d < best_d and not EnemyCommon.ray_hits_world(me, me.global_position, n.global_position):
			best_d = d
			best = n
	return best


func tick(_delta: float) -> void:
	aim = Vector2.ZERO
	target = pick() if is_instance_valid(game.player) else null
	if target == null:
		return
	aim = (target.global_position - game.player.global_position).normalized()
	var lo := game.loadout()
	if lo.can_fire() and lo.try_fire(aim, true):
		shots += 1
		_fired_until = RunState.real_time() + 0.3


func widget_state() -> Dictionary:
	return {"off": aim == Vector2.ZERO, "fire": RunState.real_time() < _fired_until}
