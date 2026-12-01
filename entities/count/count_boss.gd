class_name CountBoss
extends CharacterBody2D
## M65a (PLAN 0.13, the finale's boss): THE COUNT's body in the sim. One round body whose HP and
## attacks are data; CountFight owns the phases (the morphs, the checkpoints, the fake death) and
## CountVisual draws it. No RNG: every attack is a fixed pattern aimed where the player stands, so a
## seed replays, and older sessions' draws do not move.
##
## Attacks, in a fixed cycle (`attacks`): the bone volley (3 bursts of 3 aimed shots), the slam (a
## red ring where the player stands for SLAM_TELL x telegraph, a leap, a blast ring, then it is
## open: hits count OPEN_MULT for OPEN_S x telegraph), and in P2 the path attack made from the HUD
## piece it ate: Arcade's gold card fans (3 x 5), Auto's XP bar as a sweeping laser (thin, then
## wide), Survival's six rounds, then a reload it stays open through.
##
## Its HP is a Health component (so every weapon hurts it as it hurts an enemy), behind a guard:
## nothing lands while it is not `active`, hits are tripled while it is open, and it never dies: at
## its floor (70% in P1, 0 in P2) the HP stops there and `floored` fires.

signal floored
signal landed(at: Vector2)        ## a slam landed (the blast ring)
signal shot(kind: StringName)     ## a burst left (the jaw snaps)

const PROJECTILE := preload("res://entities/projectile.tscn")
const R_SMALL := 60.0
const R_BIG := 86.0
const DRIFT := 80.0               ## px/s toward its spot across the room from the player
const DRIFT_AWAY := 330.0         ## the spot: this far across from the player
const BONE_SPEED := 280.0
const BONE_SPREAD := 0.2          ## rad between a burst's three shots
const BURST_EVERY := 0.4
const VOLLEY_END := 1.4
const SLAM_TELL := 0.8
const SLAM_LEAP := 0.35
const SLAM_R := 120.0
const SLAM_END := 2.4             ## after the telegraph: the state's length
const OPEN_S := 2.2
const OPEN_MULT := 3.0
const FAN_SPEED := 290.0
const FAN_SPREAD := 0.16
const FAN_EVERY := 0.5
const ROUND_SPEED := 360.0
const ROUND_EVERY := 0.3
const RELOAD_OPEN := 1.8
const BEAM_TELL := 0.8
const BEAM_S := 3.2
const BEAM_TURN := 0.8            ## rad/s
const BEAM_BACK := 1.5            ## rad behind the player's bearing where the sweep starts
const BEAM_HALF := 16.0           ## px: the wide beam's half width
const BEAM_REACH := 1600.0
const CONTACT := 0.8              ## of its radius: touching it hurts
const PLAYER_R := 14.0
const P2_FASTER := 1.1

const IDLE := &"idle"
const VOLLEY := &"volley"
const SLAM := &"slam"
const PATH := &"path"

var kind: StringName = &"enemy"
var radius := R_SMALL
var path: StringName = &""        ## the player's path (what it ate): arsenal, auto, survival
var speed_mult := 1.0
var tele_mult := 1.0
var hp_max := 180.0
var floor_ratio := 0.7            ## its HP stops here (P1: 0.7; P2: 0)
var active := false               ## it attacks and takes hits
var down := false                 ## its HP reached 0 (the fake death)
var room := Rect2()               ## px: where it may stand
var inset := Vector2.ZERO         ## px: the frame closed this far in
var attacks: Array[StringName] = [VOLLEY, SLAM]
var state: StringName = IDLE
var st := 0.0
var cd := 1.2
var bursts := 0
var attack_index := 0
var open_left := 0.0
var target := Vector2.ZERO        ## the slam's spot
var beam_angle := 0.0
var beam_dir := 1.0
var slams := 0                    ## counted (tests, the bot numbers)
var volleys := 0
var path_attacks := 0
var chomp_at := -10.0             ## game time of the last jaw snap (the visual)
var hit_at := -10.0               ## game time of the last hit taken (the visual's flash)
var _from := Vector2.ZERO
var _landed := false

var health: Health


func _init() -> void:
	collision_layer = Tuning.LAYER_ENEMY_BODY
	collision_mask = 0
	var cs := CollisionShape2D.new()
	cs.name = "CollisionShape2D"
	var shape := CircleShape2D.new()
	shape.radius = R_SMALL
	cs.shape = shape
	add_child(cs)
	health = Health.new()
	health.name = "Health"
	health.scales_with_enemy_rule = false
	add_child(health)


func _ready() -> void:
	health.base_max_hp = hp_max
	health.guard = _guard
	z_index = 4


## It joins the fight: the enemy group (every weapon and bot finds it there) and the entity list.
func enter_fight() -> void:
	if not is_in_group(&"enemy"):
		RunState.register_entity(self, kind)


## It leaves the fight (the fake death): no weapon aims at it any more.
func leave_fight() -> void:
	active = false
	for g: StringName in [&"enemy", &"entities"]:
		if is_in_group(g):
			remove_from_group(g)


func set_radius(r: float) -> void:
	radius = r
	var cs := get_node_or_null(^"CollisionShape2D") as CollisionShape2D
	if cs != null:
		(cs.shape as CircleShape2D).radius = r * 0.95


func hp() -> float:
	return health.hp()


func hp_ratio() -> float:
	return health.hp_ratio


func set_hp_ratio(r: float) -> void:
	health.hp_ratio = clampf(r, 0.0, 1.0)


func is_open() -> bool:
	return open_left > 0.0


## The slam's telegraph is showing (the red ring).
func slam_telling() -> bool:
	return state == SLAM and st < SLAM_TELL * tele_mult


## 0 thin (the telegraph), 1 wide (it burns); -1 no beam.
func beam_state() -> int:
	if state != PATH or path != &"auto":
		return -1
	return 1 if st >= BEAM_TELL * tele_mult else 0


## P2: the path attack joins the cycle and everything is 10% faster.
func grow_up() -> void:
	set_radius(R_BIG)
	if not PATH in attacks:
		attacks.append(PATH)
		speed_mult *= P2_FASTER


func rest(seconds := 1.2) -> void:
	state = IDLE
	st = 0.0
	cd = seconds
	bursts = 0
	open_left = 0.0
	_landed = false


## Health.guard: nothing lands while it is not fighting; an open hit is tripled; a hit that would
## take it under its floor stops there instead (it never dies) and `floored` fires.
func _guard(info: DamageInfo) -> bool:
	if not active or down or info.faction != &"player":
		return true
	if open_left > 0.0:
		info.amount *= OPEN_MULT
	hit_at = RunState.game_time
	var floor_hp := floor_ratio * hp_max
	if health.hp() - info.amount > floor_hp + 0.001:
		return false
	health.hp_ratio = floor_ratio
	EventBus.entity_damaged.emit(self, info)
	if floor_ratio <= 0.0:
		down = true
	active = false
	floored.emit()
	return true


func _physics_process(delta: float) -> void:
	open_left = maxf(0.0, open_left - delta)
	if not active or down:
		return
	var player := EnemyCommon.find_player(self)
	if player == null:
		return
	var pp := player.global_position
	st += delta
	match state:
		IDLE:
			_drift(pp, delta)
			cd -= delta
			if cd <= 0.0:
				_begin(attacks[attack_index % attacks.size()], pp)
				attack_index += 1
		VOLLEY:
			if bursts < 3 and st >= bursts * BURST_EVERY / speed_mult:
				bursts += 1
				_fan(pp, 3, BONE_SPREAD, BONE_SPEED, global_position + Vector2(0, radius * 0.5))
			if bursts >= 3 and st > VOLLEY_END:
				rest(1.2)
		SLAM:
			var tell := SLAM_TELL * tele_mult
			if st > tell and st <= tell + SLAM_LEAP:
				global_position = _from.lerp(target, clampf((st - tell) / SLAM_LEAP, 0.0, 1.0))
			if st >= tell + SLAM_LEAP and not _landed:
				_landed = true
				global_position = target
				_land(player)
			if st > tell + SLAM_END:
				rest(1.0)
		PATH:
			_path_attack(player, pp, delta)
	_clamp()
	if global_position.distance_to(pp) < radius * CONTACT + PLAYER_R:
		_hurt(player, &"contact")


func _begin(attack: StringName, pp: Vector2) -> void:
	state = attack
	st = 0.0
	bursts = 0
	_landed = false
	match attack:
		VOLLEY:
			volleys += 1
		SLAM:
			slams += 1
			target = _inside(pp)
			_from = global_position
		PATH:
			path_attacks += 1
			beam_dir = 1.0 if path_attacks % 2 == 1 else -1.0
			beam_angle = (pp - global_position).angle() - beam_dir * BEAM_BACK


func _drift(pp: Vector2, delta: float) -> void:
	var c := room.get_center()
	var want := Vector2(pp.x + (DRIFT_AWAY if pp.x < c.x else -DRIFT_AWAY), 2.0 * c.y - pp.y)
	var to := _inside(want) - global_position
	if to.length() > 1.0:
		global_position += to.normalized() * minf(to.length(), DRIFT * speed_mult * delta)


func _land(player: Node2D) -> void:
	open_left = OPEN_S * tele_mult
	RunState.log_event(&"count_slam", {"x": snappedf(target.x, 0.1), "y": snappedf(target.y, 0.1)})
	if player.global_position.distance_to(target) <= SLAM_R:
		_hurt(player, &"slam")
	landed.emit(target)


func _path_attack(player: Node2D, pp: Vector2, delta: float) -> void:
	match path:
		&"auto":
			beam_angle += beam_dir * BEAM_TURN * speed_mult * delta
			if st >= BEAM_TELL * tele_mult:
				var rel := pp - global_position
				var along := rel.dot(Vector2.from_angle(beam_angle))
				var off := absf(rel.dot(Vector2.from_angle(beam_angle).orthogonal()))
				if along > 0.0 and off < BEAM_HALF + PLAYER_R * 0.5:
					_hurt(player, &"beam")
			if st > BEAM_S:
				rest(1.2)
		&"survival":
			if bursts < 6 and st >= bursts * ROUND_EVERY:
				bursts += 1
				_fan(pp, 1, 0.0, ROUND_SPEED, global_position)
			if bursts >= 6 and st > 2.0:
				rest(1.6)
				open_left = RELOAD_OPEN * tele_mult   # it reloads and stays open
		_:
			if bursts < 3 and st >= bursts * FAN_EVERY:
				bursts += 1
				_fan(pp, 5, FAN_SPREAD, FAN_SPEED, global_position)
			if st > 2.0:
				rest(1.2)


## `n` shots in an even fan aimed at `pp`, `spread` rad apart.
func _fan(pp: Vector2, n: int, spread: float, speed: float, from: Vector2) -> void:
	var aim := (pp - from).angle()
	for i in n:
		var a := aim + (i - (n - 1) * 0.5) * spread
		var p := RunState.spawn(PROJECTILE, from, {
			&"kind": &"enemy_projectile",
			&"faction": &"enemy",
			&"velocity": Vector2.from_angle(a) * speed * speed_mult,
			&"damage": 1.0,
			&"lifetime": 3.0,
			&"size": 1.4,
		})
		if p != null:
			EventBus.projectile_fired.emit(p)
	chomp_at = RunState.game_time
	shot.emit(state)


func _hurt(player: Node2D, how: StringName) -> void:
	var h := Component.find(player, Health) as Health
	if h != null:
		h.take(DamageInfo.make(1.0, how, &"enemy", global_position, &"count"))


## `p` kept where its body fits the room (the closed frame counted).
func _inside(p: Vector2) -> Vector2:
	var m := radius + 4.0
	var r := Rect2(room.position + inset, room.size - inset * 2.0).grow(-m)
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return room.get_center()
	return Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))


func _clamp() -> void:
	global_position = _inside(global_position)
