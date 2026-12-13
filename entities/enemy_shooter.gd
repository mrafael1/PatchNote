extends CharacterBody2D
## Shooter: keeps its distance, strafes, and fires slow projectiles when it has a
## clear line to the player. It has a Floating component, so gravity never applies.
## Each shot is telegraphed (PLAN v5 2.2): it flashes and grows for
## Tuning.shooter_windup, then fires, aimed where the player is then. The windup is
## inside the fire interval (the cooldown is the interval minus the windup), so the
## time between shots is unchanged. On B2's grid (TurnClock.on_grid) it does none of
## this.

const STRAFE_FLIP_TIME := 2.5

var kind: StringName = &"enemy"
var generation := 0
var from_spawner := false
var size_mult := 1.0   ## smaller or bigger copy (set through spawn params)
var hp_mult := 1.0
## M50.3c (PLAN v9 1.9): the EnemyVariant this shooter plays (&"" = the plain base) and a
## floor on its max HP. A variant with a telegraph is the sniper: it keeps keep_range tiles
## away, locks its aim when the windup begins (the red SniperLine), stands still, then fires
## one fast shot along that line.
var variant: StringName = &""
var min_hp := 0.0
var _sniper: EnemyVariant
var _lock_dir := Vector2.ZERO
var _line: SniperLine

var _strafe_sign := 1.0
var _strafe_left := STRAFE_FLIP_TIME
var _windup_left := -1.0   ## < 0: not winding up
var windups := 0           ## telegraphs started (tests)
var runs := 0              ## M107: runs from the player started (tests)
var _run_left := 0.0       ## M107: seconds of the run left
var _run_cd := 0.0
var _run_dir := Vector2.ZERO
## M120 (owner balance pass): false in shown STAGE 1-2 (CardFoes.ranged_runs, a spawn param): it
## never runs from the player there, so its shots come from where it stood.
var can_run := true

@onready var mover: Mover = $Mover
@onready var health: Health = $Health
@onready var shooter: Shooter = $Shooter
var card_speed_mult := 1.0   ## M106: a carrier's speed boost (CardGame._boost_carrier)
@onready var visual: RectVisual = $Visual


var _rule_scale := 1.0   ## the live size a rule edit gave it (EnemyCommon.follow_scale)

func _ready() -> void:
	health.base_max_hp = Tuning.shooter_hp * hp_mult
	if min_hp > 0.0:
		health.min_max_hp = min_hp
	EnemyCommon.apply_size(self, size_mult)
	health.died.connect(func(_info: DamageInfo) -> void: queue_free())
	mover.accel = Tuning.enemy_accel
	shooter.faction = &"enemy"
	# M84: Normal's shorter cooldown (RunState.rules.enemy_cooldown_mult; 1.0 on Easy, an exact no-op).
	# M120: every ranged common's cooldown times Tuning.card_ranged_cd_mult (CardFoes.ranged_cd); the tell keeps its length.
	shooter.cooldown = maxf(0.0, Tuning.shooter_fire_interval - Tuning.shooter_windup) * RunState.rules.enemy_cooldown_mult * CardFoes.ranged_cd()
	shooter.projectile_speed = Tuning.shooter_projectile_speed
	var v := EnemyDB.variant(variant) if variant != &"" else null
	if v != null and v.telegraph > 0.0:
		_sniper = v
		shooter.cooldown = maxf(0.0, Tuning.sniper_fire_interval - v.telegraph) * RunState.rules.enemy_cooldown_mult
		shooter.projectile_speed = Tuning.sniper_shot_speed
		_line = SniperLine.new()
		_line.name = "SniperLine"
		add_child(_line)
	_strafe_sign = 1.0 if RunState.gameplay_rng.randi() % 2 == 0 else -1.0   # seeded: same seed, same run
	if _sniper == null:
		# M102.1: never a bullet in the air as the room's grace ends, and two spies never fire as one.
		shooter.hold(Tuning.shooter_first_shot + RunState.gameplay_rng.randf() * Tuning.shooter_stagger)
	RunState.register_entity(self, kind)


func _physics_process(delta: float) -> void:
	EnemyCommon.follow_scale(self)
	if TurnClock.on_grid(self):
		mover.wish = Vector2.ZERO   # B2: the turn logic moves it and fires its shots
		_end_windup()
		return
	mover.speed = Tuning.shooter_speed * RunState.rules.enemy_speed_mult * card_speed_mult
	var player := EnemyCommon.find_target(self)
	if player == null:
		mover.wish = EnemyCommon.idle_wish(self)   # M105: asleep it sways; else it stands
		_end_windup()
		return
	var to_player := player.global_position - global_position
	var distance := to_player.length()
	var dir := to_player / maxf(distance, 0.001)

	_strafe_left -= delta
	if _strafe_left <= 0.0 or get_slide_collision_count() > 0:
		_strafe_sign = -_strafe_sign
		_strafe_left = STRAFE_FLIP_TIME

	var near := Tuning.shooter_near
	var windup := Tuning.shooter_windup
	var reach := Tuning.shooter_range
	if _sniper != null:
		near = _sniper.keep_range * Tuning.TILE
		windup = _sniper.telegraph
		reach = Tuning.sniper_range_tiles * Tuning.TILE
	windup *= RunState.rules.enemy_pause_mult   # M84: Normal aims a little quicker (1.0 on Easy)

	var steer := dir.orthogonal() * _strafe_sign * Tuning.card_hold_strafe
	_run_cd -= delta
	if _run_left > 0.0:
		_run_left -= delta
		steer = _run_dir
		mover.speed *= Tuning.card_run_mult
	elif RunState.survivors_chase:
		# M47.6c1 (design 2.6): one of the last few of a clear session's set: it stops
		# kiting and walks at the player (strafing along a wall it hits).
		steer = dir if get_slide_collision_count() == 0 else (dir + dir.orthogonal() * _strafe_sign).normalized()
	else:
		# M107: it holds its ground while it sees the player in range (it came in only to `far` before).
		match EnemyCommon.keep(self, to_player, near, reach):
			EnemyCommon.Keep.APPROACH:
				steer = dir
			EnemyCommon.Keep.BACK:
				steer = -dir
				if can_run and _run_cd <= 0.0 and _windup_left < 0.0:
					# M107: it runs: a burst away, toward open floor.
					_run_dir = EnemyCommon.run_dir(self, -dir)
					_run_left = Tuning.card_run_time
					_run_cd = Tuning.card_run_time + Tuning.card_run_cd
					runs += 1
					steer = _run_dir
					mover.speed *= Tuning.card_run_mult
	mover.wish = (steer + EnemyCommon.separation(self)).limit_length(1.0)
	if _sniper != null and _windup_left >= 0.0:
		mover.wish = Vector2.ZERO   # it stands still while it aims

	if _windup_left >= 0.0:
		_windup_left -= delta
		visual.telegraph = clampf(1.0 - _windup_left / maxf(windup, 0.001), 0.0, 1.0)
		if _sniper != null:
			_aim_line(visual.telegraph)
		if _windup_left <= 0.0:
			var fire_dir := _lock_dir if _sniper != null else dir
			_end_windup()
			if shooter.try_fire(fire_dir) != null and _sniper == null:   # committed: a telegraph is always followed by its shot
				_fan(fire_dir)
	elif distance <= reach and _run_left <= 0.0 and shooter.can_fire() \
			and not EnemyCommon.ray_hits_world(self, global_position, player.global_position):
		if windup > 0.0:
			_windup_left = windup
			_lock_dir = dir
			windups += 1
			visual.telegraph = 0.0
		else:
			shooter.try_fire(dir)


## M102.1: the rest of the fan around the aimed bullet (Tuning.shooter_fan bullets over
## shooter_fan_deg, even, no dice): a side step alone no longer clears the shot.
func _fan(dir: Vector2) -> void:
	for a in fan_angles():
		if a == 0.0:
			continue
		var aim := dir.normalized().rotated(a)
		var shot := RunState.spawn(Shooter.PROJECTILE, global_position + aim * shooter.muzzle_offset, {
			&"kind": &"enemy_projectile", &"faction": &"enemy",
			&"velocity": aim * shooter.projectile_speed, &"damage": shooter.damage})
		if shot != null:
			EventBus.projectile_fired.emit(shot)


## The fan's turns off the aim, radians (the aimed bullet is 0.0).
static func fan_angles() -> Array[float]:
	var n := maxi(1, Tuning.shooter_fan)
	var out: Array[float] = []
	for i in n:
		out.append(0.0 if n == 1 else deg_to_rad(-Tuning.shooter_fan_deg / 2.0 + Tuning.shooter_fan_deg * i / (n - 1)))
	return out


func is_winding_up() -> bool:
	return _windup_left >= 0.0


func _end_windup() -> void:
	_windup_left = -1.0
	if visual:
		visual.telegraph = 0.0
	if _line != null:
		_line.hide_line()


## M50.3c: the sniper's red line, from where it stands along the locked aim to the first wall.
const LINE_REACH := 2600.0


func _aim_line(strength: float) -> void:
	var from := global_position
	var to := from + _lock_dir * LINE_REACH
	var query := PhysicsRayQueryParameters2D.create(from, to, Tuning.LAYER_WORLD)
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		to = hit.position
	_line.strength = strength
	_line.show_line(from, to)
