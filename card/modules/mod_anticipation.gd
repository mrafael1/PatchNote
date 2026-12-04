extends CardModule
## ANTICIPATION (TIME): enemies show their attack before it lands (a pin over the one winding
## up, the spy's line of fire, the bomb's blast circle), and doors show what waits behind them.
## It only shows what the enemies already decide: no enemy rule changes.
## Ejected: the marks and the door signs go.
## M74 states: PROTOTYPE the attack tells only; 1.0 the door signs too; OVERCLOCKED a short
## automatic slow (a RunState time factor, Tuning.card_antic_*) when an enemy attack is about to
## hit the player: an enemy shot flying at them from close, or a telling enemy right beside
## them. Real-time cooldown between two.
## M77d EVOLVED (Evolve overclocked): telegraphed attacks are slowed: every enemy shot flies at
## Tuning.card_evo_antic_shot of its speed (once, as it appears) and a wind-up (the spy's aim,
## the bomber's lit fuse, the lancer's wind-up) runs at Tuning.card_evo_antic_windup of its
## speed. Only enemy timing changes, never the player's; a small lime sign on a slowed shot.
## Ejected or no longer evolved: new shots fly at their speed (the ones slowed stay slow).

const SLOWED := &"card_antic_slowed"

const FACTOR := &"card_antic"

var slows := 0               ## automatic slows so far
var slowed_shots := 0        ## M77d: enemy shots it slowed (tests)
var slowed_windups := 0      ## M77d: wind-up ticks it stretched (tests)
var _marks: TellMarks
var _slow_until := -1.0
var _next_at := 0.0


func on_slot() -> void:
	_marks = TellMarks.new()
	_marks.name = "TellMarks"
	game.world.add_child(_marks)
	_signs(true)


## The door signs follow the state (1.0 and up). `fresh`: the module was just slotted.
func _signs(fresh: bool) -> void:
	if state >= ONE:
		game.room_view.signs = game.stage
		game.room_view.signs_at = Time.get_ticks_msec() + (int(Tower.FLY * 1000.0) if fresh and not SaveGame.reduce_flashing() else -100000)
	else:
		game.room_view.signs = null
	game.room_view.queue_redraw()


func on_state_changed() -> void:
	_signs(false)


func on_eject() -> void:
	if is_instance_valid(_marks):
		_marks.queue_free()
	_marks = null
	game.room_view.signs = null
	game.room_view.queue_redraw()
	RunState.clear_time_factor(FACTOR)
	_slow_until = -1.0


## True while the automatic slow runs.
func slowing() -> bool:
	return _slow_until >= 0.0


## An enemy attack is about to hit the player: a shot flying at them within
## Tuning.card_antic_range, or an enemy telling its attack that close.
func threat() -> bool:
	if not is_instance_valid(game.player):
		return false
	var me: Vector2 = game.player.global_position
	for p in game.get_tree().get_nodes_in_group(&"enemy_projectile"):
		var shot := p as Node2D
		if shot == null or shot.is_queued_for_deletion():
			continue
		var d := me - shot.global_position
		var vel: Variant = shot.get(&"velocity")
		if d.length() <= Tuning.card_antic_range and vel is Vector2 and (vel as Vector2).dot(d) > 0.0:
			return true
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		var n := e as Node2D
		if n != null and not n.is_queued_for_deletion() and n.global_position.distance_to(me) <= Tuning.card_antic_range and TellMarks.telling(n):
			return true
	return false


func tick(delta: float) -> void:
	if evolved():
		_slow_attacks(delta)
	var now := RunState.real_time()
	if _slow_until >= 0.0 and now >= _slow_until:
		RunState.clear_time_factor(FACTOR)
		_slow_until = -1.0
	if state < OVERCLOCKED or _slow_until >= 0.0 or now < _next_at:
		return
	if threat():
		slows += 1
		RunState.set_time_factor(FACTOR, Tuning.card_antic_slow_factor)
		_slow_until = now + Tuning.card_antic_slow_s
		_next_at = _slow_until + Tuning.card_antic_cooldown


## M77d evolved: new enemy shots slow down once; wind-ups run slower (each tick gives back part of
## the time the enemy took off its own wind-up).
func _slow_attacks(delta: float) -> void:
	for p in game.get_tree().get_nodes_in_group(&"enemy_projectile"):
		if p.has_meta(SLOWED) or p.is_queued_for_deletion() or p.process_mode == Node.PROCESS_MODE_DISABLED:
			continue
		p.set_meta(SLOWED, true)
		var vel: Variant = p.get(&"velocity")
		if vel is Vector2:
			p.set(&"velocity", (vel as Vector2) * Tuning.card_evo_antic_shot)
			slowed_shots += 1
			if p is Node2D:
				evo_sign((p as Node2D).global_position)
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		if e.process_mode == Node.PROCESS_MODE_DISABLED:
			continue
		# The spy's aim (_windup_left), the bomber's lit fuse (_fuse_left), the lancer's wind-up
		# (_lance_left while lance is WINDUP, 1).
		var key := &""
		if e.get(&"_windup_left") != null:
			key = &"_windup_left"
		elif e.get(&"_fuse_left") != null:
			key = &"_fuse_left"
		elif e.get(&"_lance_left") != null and int(e.get(&"lance")) == 1:
			key = &"_lance_left"
		var w: Variant = e.get(key) if key != &"" else null
		if w != null and float(w) > 0.0:
			e.set(key, float(w) + delta * (1.0 - clampf(Tuning.card_evo_antic_windup, 0.05, 1.0)))
			slowed_windups += 1


func marks() -> TellMarks:
	return _marks


func widget_state() -> Dictionary:
	var blips: Array = []
	var tells := 0
	if not is_instance_valid(game.player):
		return {"blips": blips, "tells": 0}
	var span := Vector2(StageRoom.art_size()) * 3.0 * 0.6
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		var n := e as Node2D
		if n == null or n.is_queued_for_deletion():
			continue
		var d := (n.global_position - game.player.global_position) / span
		blips.append([d.x, d.y])
		tells += int(TellMarks.telling(n))
	return {"blips": blips, "tells": mini(tells, 3)}
