extends CardModule
## ANTICIPATION (TIME): enemies show their attack before it lands (a pin over the one winding
## up, the spy's line of fire, the bomb's blast circle), and doors show what waits behind them.
## It only shows what the enemies already decide: no enemy rule changes.
## Ejected: the marks and the door signs go.
## M74 states: PROTOTYPE the attack tells only; 1.0 the door signs too; OVERCLOCKED a short
## automatic slow (a RunState time factor, Tuning.card_antic_*) when an enemy attack is about to
## hit the player: an enemy shot flying at them from close, or a telling enemy right beside
## them. Real-time cooldown between two.

const FACTOR := &"card_antic"

var slows := 0               ## automatic slows so far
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


func tick(_delta: float) -> void:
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
