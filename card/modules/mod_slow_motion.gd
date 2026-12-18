extends CardModule
## SLOW MOTION (TIME): takes the dash's place. Hold the dash key to slow time; a meter drains
## while it runs and refills after. The time scale is RunState's (a time factor): nothing here
## writes the engine's.
## Ejected: time runs again and the dash is back.
## M78a BULLET TIME (Anticipation in a touching bay; it replaces M71b's TIME x2): a kill made in
## slow motion gives Tuning.card_combo_bullet_refund of the meter back (the spark runs from this
## module to Anticipation through their jumper).
## M74 states: PROTOTYPE it slows time (Tuning.card_slow_factor); 1.0 time STOPS for everything
## but the player: enemies and their shots are frozen where they are (their nodes' processing is
## switched off here, in the card layer; no time factor, so the player moves and fires at full
## speed) and thaw when it ends; OVERCLOCKED a kill made while it runs gives
## Tuning.card_slow_kill_refund of the meter back.
## M77d EVOLVED (Evolve overclocked; the owner's change): the player's shots fired while time is
## stopped hang in the air where they are (their processing off, as the frozen enemies') and all
## go on at once when time runs again (a small lime sign over the player). The meter drains as
## usual. Ejected or a state change: time runs, the shots go.
## M78c (owner, M78b play: "slow motion is maybe too strong alone"): classic bullet time. While the
## slow runs (PROTOTYPE) the world goes at Tuning.card_slow_factor and the player at
## Tuning.card_slow_player: a RunState player factor, so his Mover, Loadout (fire rate, reload),
## shots, Quick-draw rings and rail charge run on his own time. The 1.0 stop keeps him at 1.0.
## M128 (owner 2026-12-14): STEP MODE (M78b-c: standing still froze the world while held) and
## HOUSE EDGE are gone. STRATEGY MODE (this module, Anticipation and Path) makes fights turns
## (CardStrategy): in a turn fight this module sleeps (no slow, the meter rests; the widget shows
## the pause bars) and the dash key does nothing.
## M117.6 (owner: "too strong: V0.1 is good, V1 & V2 shouldn't stop enemies"): no state stops
## time any more. 1.0 and OVERCLOCKED slow the world to Tuning.card_slow_factor_1 and the player
## to card_slow_player_1 (owner: OC "just keep the refill on kills": no further slow). EVOLVED: the shots fired while it runs hang still and all go when it ends, as before.
## Nothing here draws RNG.

const FACTOR := &"card_slow"

var meter := 1.0
var active := false
var held := false            ## a test or a tool holds it; play reads the dash action
var used := 0                ## times it was started
var _must_release := false
var _frozen: Array[Node] = []
var _hung: Array[Node] = []  ## M77d: shots hanging in stopped time
var released := 0            ## M77d: hung shots that went on (tests)


func replaces_dash() -> bool:
	return true


func on_eject() -> void:
	_stop()


## M117.6: the world's time factor while it runs, by state (no state stops time; overclocked as 1.0).
func world_factor() -> float:
	if state >= ONE:
		return Tuning.card_slow_factor_1
	return Tuning.card_slow_factor


## M117.6: the player's own factor while it runs, by state.
func player_factor() -> float:
	if state >= ONE:
		return Tuning.card_slow_player_1
	return Tuning.card_slow_player


func on_state_changed() -> void:
	if active:
		_stop()


## M145.2: knocked offline mid-slow, time runs again (no tick would end it until the bay is back).
func on_offline(on: bool) -> void:
	if on and active:
		_stop()


func _start() -> void:
	active = true
	used += 1
	RunState.set_player_factor(FACTOR, player_factor())   # M78c / M117.6: bullet time at every state
	RunState.set_time_factor(FACTOR, world_factor())


func _stop() -> void:
	active = false
	RunState.clear_time_factor(FACTOR)
	RunState.clear_player_factor(FACTOR)
	for n in _frozen:
		if is_instance_valid(n):
			n.process_mode = Node.PROCESS_MODE_INHERIT
	_frozen = []
	# M77d: the hung shots all go at once.
	var went := 0
	for n in _hung:
		if is_instance_valid(n) and not n.is_queued_for_deletion():
			n.process_mode = Node.PROCESS_MODE_INHERIT
			went += 1
	_hung = []
	if went > 0:
		released += went
		evo_sign()


const HUNG_STEP := 16.0      ## M77d review: world px between hung shots along their way...
const HUNG_ROW := 6          ## ...for this many in a row (the rest hang at the row's end)


## M77d evolved: a shot fired while it runs (M117.6: slowed, no longer stopped) hangs until it
## ends. M77d review: the k-th
## one still near its muzzle hangs HUNG_STEP * k further along its way (never past a wall), so
## three hung shots read as three, not one. The shot is not in the tree yet: its `position` is
## in the world layer's frame, as the hung ones' are.
func on_shot(shot: Node2D) -> void:
	if evolved() and active and shot != null:
		shot.process_mode = Node.PROCESS_MODE_DISABLED
		var v: Variant = shot.get(&"velocity")
		var dir := (v as Vector2).normalized() if v is Vector2 else Vector2.ZERO
		var k := 0
		for n in _hung:
			if is_instance_valid(n) and (n as Node2D).position.distance_to(shot.position) < HUNG_STEP * (HUNG_ROW + 1):
				k += 1
		k = mini(k, HUNG_ROW)
		if dir != Vector2.ZERO and k > 0 and is_instance_valid(game.player) and is_instance_valid(game.world):
			var to := shot.position + dir * HUNG_STEP * k
			if not EnemyCommon.ray_hits_world(game.player, game.world.to_global(shot.position), game.world.to_global(to)):
				shot.position = to
		_hung.append(shot)


## The shots hanging now (tests).
func hung() -> Array[Node]:
	var out: Array[Node] = []
	out.assign(_hung.filter(func(n: Variant) -> bool: return is_instance_valid(n)))   # M153.1: freed ones are not Nodes
	return out


## The enemies and shots it holds still now (tests).
func frozen() -> Array[Node]:
	var out: Array[Node] = []
	out.assign(_frozen.filter(func(n: Variant) -> bool: return is_instance_valid(n)))
	return out


func tick(delta: float) -> void:
	var want := held or Input.is_action_pressed(&"dash")
	if game.card.dash_owner() != self:
		want = false   # M73 / M78a: a dash module higher on the tower owns the key
	if dash_eaten():
		want = false   # M145.2: the beast's leap took the press (a slow running stops)
	if game.turn_fight():
		# M128 STRATEGY MODE: a turn fight; the slow sleeps (its meter rests) and the key does nothing.
		if active:
			_stop()
		_must_release = false
		return
	# A physics tick is 1/60 s of GAME time: while slowed it lasts longer on the clock.
	var real := delta / (world_factor() if active else 1.0)
	if not want:
		_must_release = false
	if active:
		meter = maxf(0.0, meter - Tuning.card_slow_drain * real / (1.0 + game.card.boost("slow_meter")))   # M89 DEEP FOCUS
		if meter <= 0.0:
			_must_release = true
		if not want or meter <= 0.0:
			_stop()
	elif want and not _must_release and meter >= Tuning.card_slow_min and not game.heat_locked():   # M132.2: Overheat's cooling delay
		_start()
	else:
		meter = minf(1.0, meter + Tuning.card_slow_refill * real / game.dash_recovery())   # M77c: Evolve 1.0


func on_kill(_enemy: Node, _info: DamageInfo) -> void:
	if active and game.card.has_combo(CardCombos.BULLET_TIME):
		meter = minf(1.0, meter + Tuning.card_combo_bullet_refund)
		game.combo_fired(CardCombos.BULLET_TIME, id)
	if active and state >= OVERCLOCKED:
		meter = minf(1.0, meter + Tuning.card_slow_kill_refund)


func widget_state() -> Dictionary:
	return {"fill": meter, "active": active, "key": "S", "asleep": game.card.dash_owner() != self,
		"stop": game.turn_fight()}   # M128: the pause bars while STRATEGY MODE holds the fight
