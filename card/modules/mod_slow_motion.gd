extends CardModule
## SLOW MOTION (TIME): takes the dash's place. Hold the dash key to slow time; a meter drains
## while it runs and refills after. The time scale is RunState's (a time factor): nothing here
## writes the engine's.
## Ejected: time runs again and the dash is back.
## TIME x2 (with Anticipation slotted): a kill made in slow motion gives some meter back.
## M74 states: PROTOTYPE it slows time (Tuning.card_slow_factor); 1.0 time STOPS for everything
## but the player: enemies and their shots are frozen where they are (their nodes' processing is
## switched off here, in the card layer; no time factor, so the player moves and fires at full
## speed) and thaw when it ends; OVERCLOCKED a kill made while it runs gives
## Tuning.card_slow_kill_refund of the meter back.

const FACTOR := &"card_slow"

var meter := 1.0
var active := false
var held := false            ## a test or a tool holds it; play reads the dash action
var used := 0                ## times it was started
var _must_release := false
var _frozen: Array[Node] = []


func replaces_dash() -> bool:
	return true


func on_eject() -> void:
	_stop()


## True when it stops time instead of slowing it.
func stops() -> bool:
	return state >= ONE


func on_state_changed() -> void:
	if active:
		_stop()


func _start() -> void:
	active = true
	used += 1
	if stops():
		_freeze()
	else:
		RunState.set_time_factor(FACTOR, Tuning.card_slow_factor)


func _stop() -> void:
	active = false
	RunState.clear_time_factor(FACTOR)
	for n in _frozen:
		if is_instance_valid(n):
			n.process_mode = Node.PROCESS_MODE_INHERIT
	_frozen = []


## Every enemy and enemy shot in the room stops where it is (the ones that come in later too:
## called every tick while time is stopped).
func _freeze() -> void:
	for group: StringName in [&"enemy", &"enemy_projectile"]:
		for n in game.get_tree().get_nodes_in_group(group):
			if n.process_mode != Node.PROCESS_MODE_DISABLED and not n.is_queued_for_deletion():
				n.process_mode = Node.PROCESS_MODE_DISABLED
				_frozen.append(n)


## The enemies and shots it holds still now (tests).
func frozen() -> Array[Node]:
	return _frozen.filter(func(n: Node) -> bool: return is_instance_valid(n))


func tick(delta: float) -> void:
	var want := held or Input.is_action_pressed(&"dash")
	if game.card.dash_owner() != self:
		want = false   # M73: a newer dash-replacing module (Teleport) owns the key
	# A physics tick is 1/60 s of GAME time: while slowed it lasts longer on the clock.
	var real := delta / (Tuning.card_slow_factor if active and not stops() else 1.0)
	if active and stops():
		_freeze()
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
		meter = minf(1.0, meter + Tuning.card_slow_refill * real / game.dash_recovery())   # M77c: Evolve 1.0


func on_kill(_enemy: Node, _info: DamageInfo) -> void:
	if active and game.card.time_pair():
		meter = minf(1.0, meter + Tuning.card_pair_time_refund)
	if active and state >= OVERCLOCKED:
		meter = minf(1.0, meter + Tuning.card_slow_kill_refund)


func widget_state() -> Dictionary:
	return {"fill": meter, "active": active, "key": "S", "asleep": game.card.dash_owner() != self, "stop": stops()}
