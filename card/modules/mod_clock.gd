extends CardModule
## CLOCK (TIME, M136; owner go 2026-12-15, FUTURE_MODULES "Second brainstorm, 2026-12-13"). Act on the
## beat: the CPU clock ticks every Tuning.card_clock_period game seconds from game time 0 (100 BPM;
## no RNG: the same tick lands at the same game time in every run), and the room's light pulses with
## it in a fight (ClockFx gives RoomLight the pulse; under reduce_flashing a slow, shallow breath).
## A shot or a dash within Tuning.card_clock_window of a tick (either side) is ON THE BEAT.
## States: PROTOTYPE an on-beat shot of the gun hits x Tuning.card_clock_mult (every pellet of that
## trigger; ClockFx tints it and marks its hit). 1.0: x Tuning.card_clock_mult_1, and an on-beat dash
## has no cooldown (the Dasher's own cooldown; a blink's or a hook's module cooldown is untouched).
## OVERCLOCKED: Tuning.card_clock_streak on-beat shots in a row, each on its own beat, fire a BURST:
## Tuning.card_clock_burst extra shots in a Tuning.card_clock_spread degree fan along the shot. An
## off-beat shot breaks the streak; a second shot on the same beat neither counts nor breaks it.
## EVOLVED (Evolve overclocked right above it): the burst is a ring of Tuning.card_clock_ring shots
## round the player.
## STRATEGY MODE (a turn fight: no real-time beat): your turn is the beat: its first SHOT is on the
## beat (boosted, counts for the streak); more shots that turn are plain and neither count nor break
## it. The dash rule does nothing there (DASH is a turn action). The armory hears no shot (CardGame).
## Overheat: no key, nothing to heat or clear. Draws no RNG; only reads game time.
## M138 QUANTIZE (with Timer and Infinite ammo): while a room is snapped the combo replaces the x1.25
## (on_shot leaves the beat's shots alone) and the widget shows QUANTIZE's window, combo and MISS.

const SOURCE := &"card:clock"
const BEAT := &"card_clock_beat"     ## a shot's meta: it was on the beat (ClockFx tints it)
const BURST := &"card_clock_burst"   ## ...a burst's shot

var test_t := -1.0        ## tests and tools: the game time the next shot / dash reads (-1: now)
var on_shots := 0            ## triggers on the beat (a shotgun's pellets count once)
var off_shots := 0           ## triggers off it
var boosted := 0             ## shots (pellets) the beat made harder
var streak := 0              ## OVERCLOCKED: on-beat triggers in a row (one a beat)
var bursts := 0              ## bursts fired
var burst_shots := 0         ## ...shots in them
var free_dashes := 0         ## 1.0: on-beat dashes whose cooldown was dropped
var ticks := 0               ## ticks passed in a fight (CardSound's tick; the widget's lamp)
var hits: Array = []         ## [world px, real seconds] of recent on-beat hits (ClockFx)
var last_burst := []         ## [world px, real seconds, ring?] (ClockFx)
var last_dash := []          ## [world px, real seconds] of the last free dash (ClockFx)
var fx: Node2D
var _frame := -1             ## the last trigger (_trigger: its pellets share its beat)
var _frame_on := false
var _streak_beat := -1       ## the beat the streak counted last
var _turn_key := -1          ## STRATEGY MODE: the turn whose first shot was taken
var _last_tick := -1
var _burst_at := -100000     ## msec (the widget's flashes)
var _dash_at := -100000
var _beat_at := -100000
var _off_at := -100000


func on_slot() -> void:
	streak = 0
	_streak_beat = -1
	_last_tick = beat_index(RunState.game_time)
	if not EventBus.player_dashed.is_connected(_on_dashed):
		EventBus.player_dashed.connect(_on_dashed)
	_show_fx()


func on_eject() -> void:
	if EventBus.player_dashed.is_connected(_on_dashed):
		EventBus.player_dashed.disconnect(_on_dashed)
	streak = 0
	if is_instance_valid(fx):
		fx.queue_free()
	fx = null


func on_room_entered(_room: StageRoom) -> void:
	hits.clear()
	_show_fx()


func _show_fx() -> void:
	if is_instance_valid(fx) or game == null or not is_instance_valid(game.world):
		return
	fx = ClockFx.new()
	fx.name = "ClockFx"
	fx.set(&"clock", self)
	game.world.add_child(fx)


# --- the beat (static: pure functions of game time) --------------------------------------------

## The tick nearest game time `t` (its index from game time 0).
static func beat_index(t: float) -> int:
	return roundi(t / maxf(Tuning.card_clock_period, 0.01))


## Seconds from game time `t` to the nearest tick (0 on it, period / 2 between two).
static func beat_off(t: float) -> float:
	var p := maxf(Tuning.card_clock_period, 0.01)
	return absf(t - float(roundi(t / p)) * p)


## Game time `t` is on the beat (within the window of a tick).
static func on_beat_at(t: float) -> bool:
	return beat_off(t) <= Tuning.card_clock_window + 0.00001


## 0..1 through the period since the last tick at game time `t` (the widget's needle, the pulse).
static func phase_at(t: float) -> float:
	var p := maxf(Tuning.card_clock_period, 0.01)
	return fposmod(t, p) / p


## The game time the module reads now (a test or a tool may set it).
func now() -> float:
	return test_t if test_t >= 0.0 else RunState.game_time


## On the beat now (real time; a turn fight has its own rule).
func on_beat() -> bool:
	return on_beat_at(now())


## What an on-beat shot is multiplied by at this state.
func mult() -> float:
	return Tuning.card_clock_mult_1 if state >= ONE else Tuning.card_clock_mult


## A fight is on in the room (the pulse and the tick sound wait outside one).
func fighting() -> bool:
	return game != null and not game.terminal.is_open and game.ended == &"" and game.enemies_left() > 0 and not game.turn_fight()


# --- the tick ---------------------------------------------------------------------------------

func tick(_delta: float) -> void:
	var b := beat_index(RunState.game_time)
	if b != _last_tick and phase_at(RunState.game_time) < 0.5:
		_last_tick = b
		if fighting():
			ticks += 1
	while hits.size() > 8:
		hits.pop_front()


# --- shots -------------------------------------------------------------------------------------

## A gun's shot left (CardGame._on_shot; never the armory's). Each pellet of one trigger shares its beat.
func on_shot(shot: Node2D) -> void:
	if shot.get(&"weapon_id") == null or shot.has_meta(BURST) or _quantized():
		return
	var frame := _trigger()
	if frame == _frame:
		if _frame_on:
			_boost(shot)
		return
	_frame = frame
	var beat := _beat_of_shot()
	_frame_on = beat >= 0
	if beat == -2:
		return   # STRATEGY MODE: a later shot of the turn: plain, the streak kept
	if beat < 0:
		off_shots += 1
		streak = 0
		_streak_beat = -1
		_off_at = Time.get_ticks_msec()
		return
	on_shots += 1
	_beat_at = Time.get_ticks_msec()
	_boost(shot)
	if beat == _streak_beat:
		return   # a second shot on the same beat: neither counts nor breaks
	_streak_beat = beat
	streak += 1
	if state >= OVERCLOCKED and streak >= Tuning.card_clock_streak:
		streak = 0
		fire_burst(shot)


## Which trigger a shot belongs to: the physics frame (a shotgun's pellets share it); in a turn fight
## also the actions left (two SHOTs of one turn land in the same frame).
func _trigger() -> int:
	var f := Engine.get_physics_frames() * 16
	if game != null and game.turn_fight() and game.strategy != null:
		f += int(game.strategy.actions)
	return f


## The beat this trigger is on: its index (>= 0), -1 off the beat, -2 a turn's later shot (plain).
func _beat_of_shot() -> int:
	if game != null and game.turn_fight() and game.strategy != null:
		var key := int(game.strategy.fights) * 100000 + int(game.strategy.turn)
		if key == _turn_key:
			return -2
		_turn_key = key
		return key
	var t := now()
	return beat_index(t) if on_beat_at(t) else -1


func _boost(shot: Node2D) -> void:
	shot.set(&"damage", float(shot.get(&"damage")) * mult())
	shot.set_meta(BEAT, true)
	boosted += 1


## A shot of this module's: its hit on the beat shows (ClockFx).
func on_shot_hit(shot: Node, _target: Node, pos: Vector2) -> void:
	if shot != null and shot.has_meta(BEAT):
		hits.append([pos, RunState.real_time()])


## OVERCLOCKED: the burst from `shot` (not in the tree yet: its position is the world layer's): a fan
## along its line, evolved a ring round the player. Each shot the gun shot's own damage (the beat's
## boost taken off) x Tuning.card_clock_burst_mult. Returns the shots made.
func fire_burst(shot: Node2D) -> int:
	var v: Variant = shot.get(&"velocity")
	var vel := v as Vector2 if v is Vector2 else Vector2.RIGHT * 900.0
	if vel == Vector2.ZERO:
		vel = Vector2.RIGHT * 900.0
	var dmg := float(shot.get(&"damage")) / maxf(mult(), 0.01) * Tuning.card_clock_burst_mult
	var ring := evolved()
	var at := shot.position
	var dirs: Array[Vector2] = []
	if ring:
		if is_instance_valid(game.player):
			at = game.world.to_local(game.player.global_position) if is_instance_valid(game.world) else game.player.global_position
		var n := maxi(1, Tuning.card_clock_ring)
		for i in n:
			dirs.append(vel.rotated(TAU * float(i) / float(n)))
	else:
		var n := maxi(1, Tuning.card_clock_burst)
		var half := deg_to_rad(Tuning.card_clock_spread) / 2.0
		# Either side of the shot's own line, evenly (the line itself is the shot's).
		for i in n:
			var k := float(i / 2 + 1) / float((n + 1) / 2)
			dirs.append(vel.rotated(half * k * (1.0 if i % 2 == 0 else -1.0)))
	var made := 0
	for d in dirs:
		var s := RunState.spawn(Shooter.PROJECTILE, at, {&"kind": &"player_projectile", &"faction": &"player",
			&"velocity": d, &"damage": dmg, &"size": shot.get(&"size"), &"source_patch": SOURCE})
		if s != null:
			s.set_meta(BEAT, true)
			s.set_meta(BURST, true)
			made += 1
	bursts += 1
	burst_shots += made
	_burst_at = Time.get_ticks_msec()
	var world_at := game.world.to_global(at) if is_instance_valid(game.world) else at
	last_burst = [world_at, RunState.real_time(), ring]
	if ring:
		evo_sign()
	return made


# --- the dash ----------------------------------------------------------------------------------

## A dash began (EventBus.player_dashed; the Dasher has set its cooldown already): 1.0 up, on the beat,
## the cooldown goes.
func _on_dashed() -> void:
	if game == null or state < ONE or game.turn_fight() or game.terminal.is_open or not is_instance_valid(game.player):
		return
	if not on_beat():
		return
	var dasher := Component.find(game.player, Dasher) as Dasher
	if dasher == null:
		return
	dasher.set(&"_cooldown_left", 0.0)
	free_dashes += 1
	_dash_at = Time.get_ticks_msec()
	last_dash = [game.player.global_position, RunState.real_time()]


## M138: a QUANTIZE room is snapped now (its beat, window and combo are the widget's).
func _quantized() -> bool:
	return game != null and game.quantize != null and game.quantize.snapped


func widget_state() -> Dictionary:
	var ms := Time.get_ticks_msec()
	var t := now()
	if _quantized():
		var q: CardQuantize = game.quantize
		var st := {"level": state, "phase": phase_at(t), "swing": cos(PI * t / maxf(Tuning.card_clock_period, 0.01)),
			"zone": cos(PI * CardQuantize.window() / maxf(Tuning.card_clock_period, 0.01)), "on": q.in_window(), "mult": float(q.mult()),
			"streak": 0, "need": Tuning.card_clock_streak, "evo": evolved(), "burst": false, "dash": false,
			"hit": ms - q.beat_ms < 250 and q.combo > 0, "miss": ms - q.miss_ms < 250}
		return st
	return {"level": state, "phase": phase_at(t), "swing": cos(PI * t / maxf(Tuning.card_clock_period, 0.01)),
		"zone": cos(PI * Tuning.card_clock_window / maxf(Tuning.card_clock_period, 0.01)), "on": on_beat_at(t), "mult": mult(),
		"streak": streak, "need": Tuning.card_clock_streak, "evo": evolved(),
		"burst": ms - _burst_at < 400, "dash": ms - _dash_at < 400, "hit": ms - _beat_at < 250,
		"miss": ms - _off_at < 250}
