extends EnemyWalker
## M71c (PLAN 0.16.6 / 0.16.8): the virus elite, the keeper of the boss key card. A slow, tough
## walker (EnemyWalker's own walk, contact and rim; its numbers are Tuning.card_elite_*) with one
## more attack built from what enemies already do: every few seconds it stops, swells for
## Tuning.card_elite_windup (the shooter's telegraph), then throws a ring of the shooter's
## bullets. Every second ring is turned half a step, so standing still is never safe twice.
## No dice: nothing here draws from a stream beyond the walker's own.

enum Burst { WALK, WINDUP, RECOVER }
const RECOVER_TIME := 0.35
const TELL_REACH := 5.0 * 48.0     ## how far Anticipation draws the ring's spokes

var card_look := KitStage.ELITE        ## the kit sprite it wears (CardFoes.look_of)
var card_elite := true             ## the run reads it: this one drops the key card
var card_plain := true             ## the Gold module leaves it as it is
var kit_ground := 54.0             ## the sprite is centred on the body (a floating ball)
var kit_hit := Rect2(-39, -39, 78, 78)   ## what a shot hits: the ball, not the spike tips
var kit_bar := true                ## a small health bar under it
var burst: Burst = Burst.WALK
var rings := 0                     ## rings thrown (tests)
var _burst_left := 0.0
var _next := 0.0
var _echo_left := -1.0             ## M102.1: >= 0: a second ring is due
## M120 (owner 2026-12-13: "epic from stage 1 & 2 should stay in the center of their room"): where
## it holds (a spawn param: CardFoes gives its room's centre in shown STAGE 1-2); INF: it walks.
var anchor_at := Vector2.INF


func _ready() -> void:
	super()
	_next = Tuning.card_elite_burst_every * 0.6 * RunState.rules.enemy_cooldown_mult   # M84: 1.0 on Easy


## M120: anchored, it never walks at the player: it stands, tells and throws its rings where it
## spawned, and walks back once something pushed it further than Tuning.card_epic_leash (knockback,
## the hook). It never wanders either (no stuck detector: no gameplay_rng draw).
func _physics_process(delta: float) -> void:
	super(delta)
	if anchor_at == Vector2.INF or specimen:
		return
	_wander_left = 0.0
	_stuck_time = 0.0
	var off := anchor_at - global_position
	mover.wish = off.normalized() if off.length() > Tuning.card_epic_leash else Vector2.ZERO


func _attack_step(delta: float, _to_player: Vector2, _distance: float) -> bool:
	if _echo_left >= 0.0:
		_echo_left -= delta
		if _echo_left < 0.0:
			_throw()
	match burst:
		Burst.WALK:
			_next -= delta
			if _next > 0.0:
				return false
			burst = Burst.WINDUP
			_burst_left = Tuning.card_elite_windup * RunState.rules.enemy_pause_mult
		Burst.WINDUP:
			_burst_left -= delta
			visual.telegraph = clampf(1.0 - _burst_left / maxf(Tuning.card_elite_windup * RunState.rules.enemy_pause_mult, 0.001), 0.05, 1.0)
			if _burst_left <= 0.0:
				_throw()
				if health.hp_ratio <= 0.5:
					_echo_left = Tuning.card_elite_echo_s   # M102.1: hurt, it throws twice
				visual.telegraph = 0.0
				burst = Burst.RECOVER
				_burst_left = RECOVER_TIME
		Burst.RECOVER:
			_burst_left -= delta
			if _burst_left <= 0.0:
				burst = Burst.WALK
				_next = Tuning.card_elite_burst_every * RunState.rules.enemy_cooldown_mult
	mover.wish = Vector2.ZERO
	visual.rim = 0.0
	return true


func _throw() -> void:
	for a in ring_angles():
		CardFoes.shoot(global_position, Vector2.from_angle(a), Tuning.card_elite_bullet_speed, 30.0)
	rings += 1


## The directions of the ring it is about to throw (radians).
func ring_angles() -> Array[float]:
	var n := maxi(1, Tuning.card_elite_ring)
	var out: Array[float] = []
	for i in n:
		out.append(TAU * (i + 0.5 * (rings % 2)) / n)
	return out


## What Anticipation marks (TellMarks): the ring's spokes while it swells.
func card_tells() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if burst == Burst.WINDUP:
		out.append({"kind": "ring", "at": global_position, "angles": ring_angles(), "reach": TELL_REACH})
	return out
