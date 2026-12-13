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
## slow runs (PROTOTYPE, and STEP MODE) the world goes at Tuning.card_slow_factor and the player at
## Tuning.card_slow_player: a RunState player factor, so his Mover, Loadout (fire rate, reload),
## shots, Quick-draw rings and rail charge run on his own time. The 1.0 stop keeps him at 1.0.
## M78b STEP MODE (Level-up, this module and Anticipation in an unbroken run, any order), M78c
## (owner: it must be an upgrade): while it is held, standing still (not CardGame.acting(): moving,
## firing, reloading, switching guns, a dash press) FREEZES the world (enemies and their shots held
## as the 1.0 stop does, no time factor) and the meter rests; acting runs the world at
## card_slow_factor (never faster) and drains the meter (card_step_drain times its real-time
## rate). The player is at card_slow_player throughout. Each level gives card_step_turns free turns
## (up to card_step_turns_cap): an action taken with a free turn keeps the world frozen, with no
## drain, for card_step_turn_s real seconds. HOUSE EDGE (the full card: the three and Gold): each
## action (acting after not acting) stops one of Gold's three reel windows (Gold.house_stop).
## M117.6 (owner: "too strong: V0.1 is good, V1 & V2 shouldn't stop enemies"): no state stops
## time any more. 1.0 and OVERCLOCKED slow the world to Tuning.card_slow_factor_1 and the player
## to card_slow_player_1 (owner: OC "just keep the refill on kills": no further slow). Only STEP MODE still freezes the world (standing still, or a free turn: the combo's own
## rule). EVOLVED: the shots fired while it runs hang still and all go when it ends, as before.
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
var stepping := false        ## M78b STEP MODE runs now
var turns := 0               ## M78b: free turns left
var turns_used := 0
var step_factor := 1.0       ## M78b: the world's time factor STEP MODE asks for now (1.0 while frozen)
var draining := false        ## M78c: STEP MODE runs the world now (acting, no free turn): the meter drains
var _turn_until := -1.0      ## M78b: real seconds a free turn runs until (-1 none)
var _was_acting := false


func replaces_dash() -> bool:
	return true


func on_eject() -> void:
	_stop()


## M117.6: the world's time factor while it runs, by state (no state stops time; overclocked as 1.0).
func world_factor() -> float:
	if state >= ONE:
		return Tuning.card_slow_factor_1
	return Tuning.card_slow_factor


## M117.6: the player's own factor while it runs, by state (STEP MODE keeps card_slow_player).
func player_factor() -> float:
	if state >= ONE:
		return Tuning.card_slow_player_1
	return Tuning.card_slow_player


func on_state_changed() -> void:
	if active:
		_stop()


func _start() -> void:
	active = true
	used += 1
	if game.card.has_combo(CardCombos.STEP_MODE):
		RunState.set_player_factor(FACTOR, Tuning.card_slow_player)   # M78c: bullet time
		stepping = true
		_was_acting = false
		_step()
		game.combo_fired(CardCombos.STEP_MODE, id)
		return
	RunState.set_player_factor(FACTOR, player_factor())   # M78c / M117.6: bullet time at every state
	RunState.set_time_factor(FACTOR, world_factor())


func _stop() -> void:
	active = false
	stepping = false
	step_factor = 1.0
	draining = false
	_turn_until = -1.0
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
	return _hung.filter(func(n: Node) -> bool: return is_instance_valid(n))


## Every enemy and enemy shot in the room stops where it is (the ones that come in later too:
## called every tick while time is stopped). M117.6: STEP MODE's only.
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
		want = false   # M73 / M78a: a dash module higher on the tower owns the key
	# A physics tick is 1/60 s of GAME time: while slowed it lasts longer on the clock.
	var real := delta / (world_factor() if active else 1.0)
	if active and stepping != game.card.has_combo(CardCombos.STEP_MODE):
		_stop()   # M78b: the run formed or broke while held: it starts again the other way
		_must_release = false
	if stepping:
		# M78c: the tick that just ran: frozen (or a free turn) costs nothing; acting drains in
		# real time (this tick lasted delta / step_factor real seconds).
		real = delta / maxf(step_factor, 0.001) * Tuning.card_step_drain if draining else 0.0
		_step()
	if not want:
		_must_release = false
	if active:
		meter = maxf(0.0, meter - Tuning.card_slow_drain * real / (1.0 + game.card.boost("slow_meter")))   # M89 DEEP FOCUS
		if meter <= 0.0:
			_must_release = true
		if not want or meter <= 0.0:
			_stop()
	elif want and not _must_release and meter >= Tuning.card_slow_min:
		_start()
	else:
		meter = minf(1.0, meter + Tuning.card_slow_refill * real / game.dash_recovery())   # M77c: Evolve 1.0


## M78b STEP MODE: free turns from a level (kept up to card_step_turns_cap).
func add_turns(n: int) -> void:
	turns = mini(turns + n, maxi(0, Tuning.card_step_turns_cap))


## M78b: a free turn runs now (the world stopped while the player acts).
func in_turn() -> bool:
	return _turn_until >= 0.0 and RunState.real_time() < _turn_until


## M78b STEP MODE, each tick while held: the world runs as the player acts (M78c: frozen while
## still or in a free turn, at card_slow_factor while acting).
func _step() -> void:
	var acting := game.acting()
	var fresh := acting and not _was_acting
	_was_acting = acting
	if fresh and game.card.has_combo(CardCombos.HOUSE_EDGE):
		var gold := game.card.module("gold")
		if gold != null:
			gold.call(&"house_stop")
	if _turn_until >= 0.0 and not in_turn():
		_turn_until = -1.0
	if fresh and turns > 0 and _turn_until < 0.0:
		turns -= 1
		turns_used += 1
		_turn_until = RunState.real_time() + Tuning.card_step_turn_s
		game.combo_fired(CardCombos.STEP_MODE, id)
	draining = false
	if in_turn() or (not acting and Tuning.card_step_still <= 0.0):
		_freeze()
		step_factor = 1.0
		RunState.clear_time_factor(FACTOR)
		return
	for n in _frozen:
		if is_instance_valid(n):
			n.process_mode = Node.PROCESS_MODE_INHERIT
	_frozen = []
	draining = acting
	step_factor = Tuning.card_slow_factor if acting else Tuning.card_step_still
	RunState.set_time_factor(FACTOR, step_factor)


func on_kill(_enemy: Node, _info: DamageInfo) -> void:
	if active and game.card.has_combo(CardCombos.BULLET_TIME):
		meter = minf(1.0, meter + Tuning.card_combo_bullet_refund)
		game.combo_fired(CardCombos.BULLET_TIME, id)
	if active and state >= OVERCLOCKED:
		meter = minf(1.0, meter + Tuning.card_slow_kill_refund)


func widget_state() -> Dictionary:
	return {"fill": meter, "active": active, "key": "S", "asleep": game.card.dash_owner() != self, "stop": stepping}
