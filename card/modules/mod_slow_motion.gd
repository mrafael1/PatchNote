extends CardModule
## SLOW MOTION (TIME): takes the dash's place. Hold the dash key to slow time; a meter drains
## while it runs and refills after. The time scale is RunState's (a time factor): nothing here
## writes the engine's.
## Ejected: time runs again and the dash is back.
## TIME x2 (with Anticipation slotted): a kill made in slow motion gives some meter back.

const FACTOR := &"card_slow"

var meter := 1.0
var active := false
var held := false            ## a test or a tool holds it; play reads the dash action
var used := 0                ## times it was started
var _must_release := false


func replaces_dash() -> bool:
	return true


func on_eject() -> void:
	_stop()


func _start() -> void:
	active = true
	used += 1
	RunState.set_time_factor(FACTOR, Tuning.card_slow_factor)


func _stop() -> void:
	active = false
	RunState.clear_time_factor(FACTOR)


func tick(delta: float) -> void:
	var want := held or Input.is_action_pressed(&"dash")
	if game.card.dash_owner() != self:
		want = false   # M73: a newer dash-replacing module (Teleport) owns the key
	# A physics tick is 1/60 s of GAME time: while slowed it lasts longer on the clock.
	var real := delta / (Tuning.card_slow_factor if active else 1.0)
	if not want:
		_must_release = false
	if active:
		meter = maxf(0.0, meter - Tuning.card_slow_drain * real)
		if meter <= 0.0:
			_must_release = true
		if not want or meter <= 0.0:
			_stop()
	elif want and not _must_release and meter >= Tuning.card_slow_min:
		_start()
	else:
		meter = minf(1.0, meter + Tuning.card_slow_refill * real)


func on_kill(_enemy: Node, _info: DamageInfo) -> void:
	if active and game.card.time_pair():
		meter = minf(1.0, meter + Tuning.card_pair_time_refund)


func widget_state() -> Dictionary:
	return {"fill": meter, "active": active, "key": "S", "asleep": game.card.dash_owner() != self}
