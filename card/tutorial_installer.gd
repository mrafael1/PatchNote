class_name InstallerBoss
extends CharacterBody2D
## M117 (mockup v35, the owner's pick A): the tutorial's mini-boss, INSTALLER.EXE, a setup wizard
## on four stubby legs. Slow and loudly telegraphed: it tests what the five rooms taught (read a
## tell, dash through it, let the modules work). Its tell is its own progress bar (KitTutorial):
##   phase 1  the bar fills (Tuning.tut_boss_fill), at 100% it fires a ring with two gaps, opposite
##            each other, one aimed across the player (step into a gap, or dash through the ring).
##   phase 2  (half its HP) the bar runs to 99% (tut_boss_fill2), sticks there (tut_boss_stall,
##            the bar blinking), then fires two rings, the second turned half a slot.
## Between installs it walks the room's top half toward the player's column. Touching it hurts.
## Fixed cycles that aim at the player: no stream is drawn. The tutorial's run keeps the player at
## one heart (WorldRules.hp_floor), so it cannot end a first run. Exposes what the run and the light
## read: card_boss, phase, phase_mark, attacks_done, tell_progress(), card_tells(), phase_line().

enum Act { IDLE, FILL, STALL, SHIFT, DEAD }

const RING := &"ring"
const BOX := Vector2(170, 130)
const TOUCH := Vector2(85, 70)          ## half of what hurts on contact (the window and its legs)
const SECOND := 0.35                    ## phase 2's second ring, this long after the first
const SHIFT_S := 0.9                    ## it takes no damage while its install fails over
const TOP := 0.38                       ## it walks no lower than this share of the floor

var kind: StringName = &"enemy"
var generation := 0
var from_spawner := false
var card_look := "installer_0"
var card_boss := true
var card_plain := true
var kit_ground := 81.0
var kit_hit := Rect2(-90, -78, 180, 162)
var phase := 1
var phase_mark := 0.5
var act: Act = Act.IDLE
var attacks_done: Array[StringName] = []
var tells_shown: Array[StringName] = []
var attack: StringName = &""            ## RING while the bar fills (CardSound reads it)
var glitch := 0.0
var bar := 0.0                          ## 0..1, the progress bar now
var _left := 0.0
var _fill := 1.0
var _gap := 0.0
var _later := -1.0                      ## s to phase 2's second ring (-1: none)
var _shifted := false

@onready var mover: Mover = $Mover
@onready var health: Health = $Health
@onready var visual: RectVisual = $Visual

static var _scene: PackedScene


## Its body, built once (the parts entities/enemy_chaser.tscn has: a box, the RectVisual the kit
## hides, a Mover, a Health).
static func scene() -> PackedScene:
	if _scene != null:
		return _scene
	var body := CharacterBody2D.new()
	body.name = "Installer"
	body.collision_layer = 4
	body.collision_mask = 1
	body.set_script(load("res://card/tutorial_installer.gd"))
	var cs := CollisionShape2D.new()
	cs.name = "CollisionShape2D"
	var shape := RectangleShape2D.new()
	shape.size = BOX
	cs.shape = shape
	var visual_n := RectVisual.new()
	visual_n.name = "Visual"
	visual_n.size = BOX
	visual_n.color = Color.WHITE
	var mover_n := Mover.new()
	mover_n.name = "Mover"
	var health_n := Health.new()
	health_n.name = "Health"
	for c: Node in [cs, visual_n, mover_n, health_n]:
		body.add_child(c)
		c.owner = body
	_scene = PackedScene.new()
	_scene.pack(body)
	body.free()
	return _scene


static func spawn(at: Vector2) -> Node:
	return RunState.spawn(scene(), at, {&"from_spawner": true})


func _ready() -> void:
	health.base_max_hp = Tuning.tut_boss_hp
	health.guard = _guard
	health.died.connect(_on_died)
	mover.accel = Tuning.enemy_accel
	mover.knockback_scale = 0.0
	_left = Tuning.tut_boss_idle + 0.8
	RunState.register_entity(self, kind)


func _guard(_info: DamageInfo) -> bool:
	return act == Act.SHIFT


## 0..1 through the install under way (0 between two): the brownout reads it.
func tell_progress() -> float:
	return bar if act == Act.FILL or act == Act.STALL else 0.0


## CardSound: the tell's sound starts with the install.
func telling() -> bool:
	return act == Act.FILL or act == Act.STALL


func phase_line() -> String:
	return "STUCK AT 99%. CAREFUL..."


func _physics_process(delta: float) -> void:
	if act == Act.DEAD:
		return
	if _later >= 0.0:
		_later -= delta
		if _later < 0.0:
			_throw(_gap + PI / 2.0, PI / maxi(4, Tuning.tut_boss_ring))
	var player := EnemyCommon.find_target(self)
	if player == null:
		mover.wish = Vector2.ZERO
		return
	var to_player := player.global_position - global_position
	if phase == 1 and not _shifted and health.hp_ratio <= phase_mark and act != Act.STALL:
		_shift()
	match act:
		Act.IDLE:
			_walk(player.global_position)
			_left -= delta
			if _left <= 0.0:
				act = Act.FILL
				_fill = Tuning.tut_boss_fill if phase == 1 else Tuning.tut_boss_fill2
				_left = _fill
				bar = 0.0
				tells_shown.append(RING)
				attack = RING
		Act.FILL:
			mover.wish = Vector2.ZERO
			_left -= delta
			var top := 1.0 if phase == 1 else 0.99
			bar = top * clampf(1.0 - _left / maxf(_fill, 0.001), 0.0, 1.0)
			_gap = to_player.angle() + PI / 2.0   # it tracks until it fires
			if _left <= 0.0:
				if phase == 1:
					_fire()
				else:
					act = Act.STALL
					_left = Tuning.tut_boss_stall
		Act.STALL:
			mover.wish = Vector2.ZERO
			_left -= delta
			bar = 0.99
			if _left <= 0.0:
				_fire()
				_later = SECOND
		Act.SHIFT:
			mover.wish = Vector2.ZERO
			_left -= delta
			glitch = 1.0
			if _left <= 0.0:
				phase = 2
				glitch = 0.0
				act = Act.IDLE
				_left = Tuning.tut_boss_idle * 0.6
	visual.telegraph = maxf(0.05, bar) if (act == Act.FILL and bar > 0.6) or act == Act.STALL else 0.0
	if act != Act.SHIFT:
		glitch = 0.6 if act == Act.STALL and int(RunState.game_time * 8.0) % 2 == 0 else 0.0
	card_look = _look()
	var body := EnemyCommon.find_player(self)
	if body != null:
		_touch(body, body.global_position - global_position)


## The bar as drawn: while it is stuck at 99% it blinks one step down (steady under reduce_flashing).
func _look() -> String:
	var u := bar
	if act == Act.STALL and not SaveGame.reduce_flashing() and int(RunState.game_time * 6.0) % 2 == 0:
		u = float(KitTutorial.STEPS - 1) / KitTutorial.STEPS
	return KitTutorial.look(u)


## Toward the player's column along the floor's top part (it never walks down at them).
func _walk(target: Vector2) -> void:
	var f := StageRoom.floor_rect()
	var top := f.position.y + BOX.y * 0.5 + 8.0
	var low := f.position.y + f.size.y * TOP
	var want := Vector2(clampf(target.x, f.position.x + BOX.x * 0.6, f.end.x - BOX.x * 0.6), clampf(global_position.y, top, low))
	var to := want - global_position
	mover.speed = Tuning.tut_boss_speed
	mover.wish = to.normalized() if to.length() > 12.0 else Vector2.ZERO


func _fire() -> void:
	_throw(_gap, 0.0)
	attacks_done.append(RING)
	attack = &""
	bar = 0.0
	act = Act.IDLE
	_left = Tuning.tut_boss_idle * (1.0 if phase == 1 else 0.8)


## A ring of Tuning.tut_boss_ring slots, less two gaps (CardBoss's), centred on `gap` and opposite.
func _throw(gap: float, turn: float) -> void:
	for a in ring_angles(gap, turn):
		CardFoes.shoot(global_position + Vector2(0, 6), Vector2.from_angle(a), Tuning.tut_boss_bullet_speed, 56.0, true)   # M149: heavy (its look)


static func ring_angles(gap: float, turn: float) -> Array[float]:
	var n := maxi(4, Tuning.tut_boss_ring)
	var half_gap := Tuning.card_boss_ring_gap * TAU / n / 2.0
	var out: Array[float] = []
	for i in n:
		var a := TAU * i / n + turn
		var off := absf(angle_difference(a, gap))
		if off < half_gap or absf(off - PI) < half_gap:
			continue
		out.append(a)
	return out


func _shift() -> void:
	_shifted = true
	act = Act.SHIFT
	_left = SHIFT_S
	bar = 0.0
	mover.stop()


func _touch(player: Node2D, to_player: Vector2) -> void:
	if absf(to_player.x) > TOUCH.x or absf(to_player.y) > TOUCH.y:
		return
	var player_mover := Component.find(player, Mover) as Mover
	if player_mover != null and player_mover.is_airborne():
		return
	var hp := Component.find(player, Health) as Health
	if hp != null and hp.take(DamageInfo.make(1.0, &"contact", &"enemy", global_position)) and player_mover != null:
		player_mover.knockback(to_player.normalized() * Tuning.player_hit_knockback)


func _on_died(_info: DamageInfo) -> void:
	act = Act.DEAD
	_later = -1.0
	queue_free()


## What Anticipation marks: the ring while the bar fills.
func card_tells() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if act == Act.FILL or act == Act.STALL:
		out.append({"kind": "ring", "attack": RING, "at": global_position, "angles": ring_angles(_gap, 0.0), "reach": 6.0 * Tuning.TILE})
	return out
