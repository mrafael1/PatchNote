extends CardModule
## AUTO-FIRE (CONTROL): the weapon in hand fires by itself at the nearest enemy it can see
## (within Tuning.card_autofire_range, no wall between); the held gun turns to that target.
## It takes manual fire's place: the fire button does nothing while it is slotted (the mouse
## still aims the dash). Magazines and reloads are the weapon's own.
## Ejected: manual fire is back.
## M74 states: PROTOTYPE it fires at Tuning.card_autofire_proto_rate of the weapon's rate; 1.0 at
## the full rate; OVERCLOCKED the other held gun fires too, at Tuning.card_autofire_other_rate
## of its own rate (its rounds and reloads are its own).
## M77d EVOLVED (Evolve overclocked): the holstered gun fires at its FULL rate (in every state it
## is evolved in), a small lime sign over the player as it fires.

var target: Node2D
var aim := Vector2.ZERO      ## toward the target (ZERO: none in sight)
var shots := 0
var other_shots := 0         ## shots of the gun that is not in hand (overclocked)
var _fired_until := -1.0
var _other_in := 0.0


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
	var reach := Tuning.card_autofire_range * (1.0 + game.card.boost("autofire_range"))   # M89 LOCK-ON
	var best_d := reach * reach
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		var n := e as Node2D
		if not EnemyCommon.targetable(n) or n.has_meta(&"card_ally"):   # M77d: not a Swarm ally
			continue
		var d := me.global_position.distance_squared_to(n.global_position)
		if d < best_d and not EnemyCommon.ray_hits_world(me, me.global_position, n.global_position):
			best_d = d
			best = n
	return best


func tick(delta: float) -> void:
	aim = Vector2.ZERO
	_other_in = maxf(0.0, _other_in - delta)
	if game.beast() or game.turn_fight():
		target = null
		return   # M109: the guns wait in beast form; M128: in a STRATEGY MODE fight your SHOT aims
	target = pick() if is_instance_valid(game.player) else null
	if target == null:
		return
	aim = (target.global_position - game.player.global_position).normalized()
	var lo := game.loadout()
	if lo.can_fire() and lo.try_fire(aim, true):
		shots += 1
		_fired_until = RunState.real_time() + 0.3
		if state == PROTOTYPE and lo.current() != null:
			lo.current().ready_in /= maxf(0.05, Tuning.card_autofire_proto_rate)
	if state >= OVERCLOCKED or evolved():
		_fire_other(lo)


## Overclocked: the gun that is not in hand fires at the same target, slowly.
func _fire_other(lo: Loadout) -> void:
	if lo.slots.size() < 2 or _other_in > 0.0:
		return
	var o := lo.slots[(lo.active + 1) % lo.slots.size()]
	var s := lo.shooter()
	if o == null or s == null or o.reloading() or CardGuns.is_blade(o):   # M108: the blade never fires
		return
	var fired := s.fire(o, aim, true, 1.0, 0.0, &"", HotReload.shot_params(o))
	if fired.is_empty():
		return
	o.attach(fired, s.faction)
	HotReload.spent(o)
	o.shots += 1
	o.spend_round()
	other_shots += 1
	_other_in = float(o.value(&"cooldown")) / (1.0 if evolved() else maxf(0.05, Tuning.card_autofire_other_rate))
	if evolved():
		evo_sign()


func widget_state() -> Dictionary:
	return {"off": aim == Vector2.ZERO, "fire": RunState.real_time() < _fired_until}
