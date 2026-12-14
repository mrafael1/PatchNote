extends CharacterBody2D
## The player entity. Control comes only from its PlayerInput child.

var kind: StringName = &"player"
var input: PlayerInput

var _facing := Vector2.RIGHT
## The first build has no movement yet (PLAN v5 4.8): it can aim and shoot, nothing
## else. The genre sets this from Unlocks when it builds the run.
var movement_locked := false
## The campaign's first sessions have no gun and no dash yet either (owner, 2026-11-23):
## the genre sets these from the session's basics (Unlocks.has_basic).
var shooting_locked := false
var dash_locked := false
## M73 (the Game Card's Auto-fire module): the fire button does nothing (the module fires the
## weapon in hand); switching and reloading are untouched.
var fire_locked := false
## M73 (the Crates module's room buff): the move speed times this.
var speed_mult := 1.0
var boost_speed := 1.0   ## M89: the card's snapped SPEEDRUN boost (1.0: none); apart from speed_mult (Crates' buff)
## M79a (stage 2's leak puddles, HeapMarks): the move speed times this too (1.0 everywhere else).
var puddle_mult := 1.0
## M138.2 (MUTAGEN, Evolve + Mutation: RUSH HOUR for you): the move speed times this too (1.0 elsewhere).
var mutagen_mult := 1.0
## M75 (the Mutation module's "ice" room rule): acceleration and friction times this.
var traction_mult := 1.0
## Before the session has `health` (owner, M39.2) nothing hurts the player: enemies
## reach it and nothing happens.
var damage_locked := false
## M47.7b (PLAN 0.9.1): the handover slide. The controls land too fast: the body runs one way
## (the last direction tried while it could not move) at Tuning.handover_slide_mult times its
## speed and reads no move, jump or dash input, until something blocks it or
## Tuning.handover_slide_cap seconds of game time pass. Then `slid` is true (the cue "slid")
## and speed and input are the usual ones: a wall stops the body dead, the cap drops it to
## its normal speed. Never started: none of this is touched.
var slid := false
## M60b (PLAN v10 0.10.2, B2): movement landed live (a cue's `add movement`): the next input
## that points somewhere starts the slide that way (8 ways), instead of a carried direction.
var _slide_armed := false
var _sliding := false
var _slide_dir := Vector2.ZERO
var _slide_left := 0.0
var _slide_ticks := 0

@onready var mover: Mover = $Mover
@onready var health: Health = $Health
@onready var shooter: Shooter = $Shooter
@onready var dasher: Dasher = $Dasher
@onready var loadout: Loadout = $Loadout   ## M44: every shot goes through it (the pistol at rank 1 is today's)
@onready var _aim: Node2D = $Aim
@onready var _visual: RectVisual = $Visual

var _shadow: RectVisual


func _ready() -> void:
	health.base_max_hp = Tuning.player_max_hp
	health.invuln_time = Tuning.player_hit_invuln
	mover.use_rule_jumps = true
	mover.jumped.connect(func() -> void: EventBus.player_jumped.emit())
	mover.landed.connect(_on_landed)
	dasher.dashed.connect(func() -> void: EventBus.player_dashed.emit())
	dasher.hooked.connect(func(a: Vector2) -> void: EventBus.player_hooked.emit(a))
	dasher.hook_missed.connect(func(f: Vector2, t: Vector2) -> void: EventBus.player_hook_missed.emit(f, t))
	dasher.teleported.connect(func(f: Vector2, t: Vector2) -> void: EventBus.player_teleported.emit(f, t))
	dasher.fizzled.connect(func() -> void: EventBus.player_dash_fizzled.emit())
	shooter.faction = &"player"
	set_input(HumanInput.new())
	# Shadow left on the ground while the body is up on the height axis.
	_shadow = RectVisual.new()
	_shadow.size = _visual.size
	_shadow.color = Color(Palette.SHADOW, 0.4)
	_shadow.visible = false
	_shadow.show_behind_parent = true
	add_child(_shadow)
	move_child(_shadow, 0)
	RunState.register_entity(self, kind)


## Swap who is driving: HumanInput, BotInput, or a scripted provider in tests.
func set_input(provider: PlayerInput) -> void:
	if input:
		remove_child(input)
		input.queue_free()
	input = provider
	input.name = "Input"
	add_child(input)


## M47.7b: start the handover slide toward `dir` (the genre, when movement is granted to a
## player whose start carries a tried direction). A zero direction does nothing.
func start_slide(dir: Vector2) -> void:
	if dir == Vector2.ZERO:
		return
	_sliding = true
	_slide_dir = dir.normalized()
	_slide_left = Tuning.handover_slide_cap
	_slide_ticks = 0
	slid = false


## M60b: the slide waits for the next input (the genre, when `movement` lands live).
func arm_slide() -> void:
	_slide_armed = true
	slid = false


func slide_armed() -> bool:
	return _slide_armed


## An input direction rounded to 8 ways (SessionRunner's rounding for tries), or ZERO.
static func eight_way(m: Vector2) -> Vector2:
	var d := Vector2i(signi(roundi(m.x * 1.4)), signi(roundi(m.y * 1.4)))
	return Vector2(d).normalized() if d != Vector2i.ZERO else Vector2.ZERO


## The slide's direction while it is pending or running (ZERO otherwise).
func slide_dir() -> Vector2:
	return _slide_dir if _sliding else Vector2.ZERO


func is_sliding() -> bool:
	return _sliding


## One tick of the slide; false once it is over (this tick already reads the input again).
## A wall is a slide collision of the last tick's move that faces the slide.
func _slide_step(delta: float) -> bool:
	var blocked := false
	if _slide_ticks > 0:
		for i in get_slide_collision_count():
			if get_slide_collision(i).get_normal().dot(_slide_dir) < -0.1:
				blocked = true
	if blocked or _slide_left <= 0.0001:
		_sliding = false
		_slide_left = 0.0
		slid = true
		# The body keeps its speed against a wall (floating move_and_slide): drop it here.
		if blocked:
			mover.stop()
		else:
			velocity = velocity.limit_length(mover.speed)
		return false
	_slide_ticks += 1
	_slide_left -= delta
	mover.speed *= Tuning.handover_slide_mult
	mover.wish = _slide_dir
	mover.jump_held = false
	_facing = _slide_dir
	return true


func set_bot(on: bool) -> void:
	set_input(BotInput.new() if on else HumanInput.new())


func is_bot() -> bool:
	return input is BotInput


func _physics_process(delta: float) -> void:
	# M78c: classic bullet time: the player's own time (1.0 exactly unless slow motion runs).
	var rate := RunState.player_rate()
	mover.time_mult = rate
	loadout.time_mult = rate
	delta *= rate
	mover.speed = Tuning.player_speed * RunState.rules.player_speed_mult * speed_mult * boost_speed * puddle_mult * mutagen_mult
	mover.accel = Tuning.player_accel * traction_mult
	mover.friction = Tuning.player_friction * traction_mult
	shooter.cooldown = Tuning.shoot_cooldown
	shooter.projectile_speed = Tuning.projectile_speed
	if health.dead:
		mover.wish = Vector2.ZERO
		mover.jump_held = false
		return
	if RunState.rules.turn_based:
		# B2: the TurnClock turns input into actions; the body only plays them out.
		mover.wish = Vector2.ZERO
		mover.jump_held = true   # a turn's jump is always a full jump
		return   # auto-attack fires only on wait turns: the TurnClock calls auto_fire()
	if movement_locked:
		mover.wish = Vector2.ZERO
		mover.jump_held = false
	elif _sliding and _slide_step(delta):
		pass   # M47.7b: the handover slide drives the body; the input waits
	elif _slide_armed and eight_way(_turned(input.move)) != Vector2.ZERO:
		# M60b (B2): the first input after movement landed: the slide starts that way, now.
		_slide_armed = false
		start_slide(eight_way(_turned(input.move)))
		_slide_step(delta)
	else:
		var move := _turned(input.move)
		mover.wish = move
		if move.length() > 0.2:
			_facing = move.normalized()
		mover.jump_held = input.jump_held
		if input.jump_pressed:
			mover.request_jump()
		if input.dash_pressed and not dash_locked:
			# Both directions: the dasher picks (M42.2). The aim is not turned, like the gun.
			dasher.use(_facing, input.aim_dir)
	if shooting_locked:
		return
	if loadout.fire_mode == &"auto_all":
		# Auto (PLAN v9 1.5, M45a): every weapon fires on its own; the fire button does nothing.
		loadout.auto_tick()
		return
	if input.switch_step != 0:
		loadout.switch(input.switch_step)
	if input.select_slot >= 0:
		loadout.select_slot(input.select_slot)   # M46: keys 1-3 (a no-op with one slot)
	if input.reload_pressed:
		loadout.press_reload()   # M69a: Survival's hot reload (a no-op unless it is live and reloading)
	if input.fire and not fire_locked:
		loadout.try_fire(input.aim_dir)
	elif RunState.rules.auto_attack and loadout.can_fire():
		auto_fire()


## The move input as the body reads it: edit_inverted turns the controls (the aim does not).
static func _turned(move: Vector2) -> Vector2:
	var turn := fposmod(RunState.rules.input_rotation_deg, 360.0)
	return move.rotated(deg_to_rad(turn)) if turn != 0.0 else move


## auto_attack: one shot at the nearest visible enemy. Returns true if it fired.
func auto_fire() -> bool:
	var target := _auto_target()
	return target != null and loadout.try_fire(target.global_position - global_position, true)


## Nearest enemy in range with a clear line. Same Shooter, same cooldown as manual fire.
func _auto_target() -> Node2D:
	var best: Node2D = null
	var best_d := Tuning.auto_attack_range * Tuning.auto_attack_range
	for e in get_tree().get_nodes_in_group(&"enemy"):
		var n := e as Node2D
		if not EnemyCommon.targetable(n):
			continue
		var d := global_position.distance_squared_to(n.global_position)
		if d < best_d and not EnemyCommon.ray_hits_world(self, global_position, n.global_position):
			best_d = d
			best = n
	return best


func _process(_delta: float) -> void:
	_aim.rotation = input.aim_dir.angle()
	_aim.visible = not shooting_locked   # no gun yet: no barrel
	# Height axis: the body lifts and grows, the shadow stays on the ground.
	var lift := mover.height
	_visual.position = Vector2(0, -lift)
	_aim.position = Vector2(0, -lift)
	_visual.scale = Vector2.ONE * (1.0 + 0.35 * lift / Tuning.hop_height)
	_shadow.visible = lift > 0.0
	# Under reversed gravity the sprite is drawn upside down.
	var rules := RunState.rules
	_visual.scale.y *= -1.0 if rules.gravity_enabled and rules.gravity_dir.y < 0.0 else 1.0
	# Dim while invulnerable (after a hit).
	# M102.3: not during the dash itself: the dash is shown at full strength, with its afterimages (KitActor).
	modulate.a = 0.45 if health.is_invulnerable() and not health.dead and not mover.is_dashing() else 1.0


func _on_landed(impact_speed: float) -> void:
	if impact_speed >= Tuning.landing_min_speed:
		EventBus.player_landed.emit(global_position, impact_speed)
