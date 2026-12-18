class_name VariantBoss
extends CharacterBody2D
## M164 (mockup v61): what the four M159 bosses share. A cycle of attacks, each telegraphed first
## (`telling`, `tell_u`), a second phase from `phase_mark` of its HP down (a short change during
## which nothing lands), contact damage, and a marks node under the bodies that calls
## `_draw_marks`. Fixed cycles: no dice. A boss says its cycle (`_cycle`), what a tell prepares
## (`_begin`), what it does (`_fire`) and what runs every tick (`_tick`).

const PX := 3.0

var kind: StringName = &"enemy"
var generation := 0
var from_spawner := false
var card_look := "boss"
var card_boss := true                  ## the run reads it
var card_plain := true                 ## the Gold module leaves it as it is
var kit_ground := 96.0
var kit_hit := Rect2(-72, -66, 144, 126)
var phase := 1
var phase_mark := 0.5                  ## the HUD's bar mark, and where phase 2 starts
var doing: StringName = &""           ## the attack telegraphed or under way
var tell_on := false
var attacks_done: Array[StringName] = []   ## every attack that happened, in order (tests)
var tells_shown: Array[StringName] = []    ## every attack that was telegraphed first (tests)
var shifting := false                  ## the change to phase 2 (nothing lands)
var shut := false                      ## a boss may close itself (nothing lands): THE BIN's lid
var touch := Vector2(70, 60)           ## half of what hurts on contact
var drift := 0.0                       ## px/s it walks at the player between attacks (0: it stays)
var dead := false
var _left := 1.4
var _tell_time := 1.0
var _cycle_at := 0
var _marks: VariantBossMarks

@onready var mover: Mover = $Mover
@onready var health: Health = $Health
@onready var visual: RectVisual = $Visual


func _ready() -> void:
	health.base_max_hp = _hp()
	health.guard = func(_info: DamageInfo) -> bool: return shifting or shut
	health.died.connect(_on_died)
	mover.accel = Tuning.enemy_accel
	mover.knockback_scale = 0.0
	RunState.register_entity(self, kind)
	_marks = VariantBossMarks.new()
	_marks.name = "VariantBossMarks"
	_marks.boss = self
	get_parent().add_child.call_deferred(_marks)


func _exit_tree() -> void:
	if is_instance_valid(_marks):
		_marks.queue_free()


func _hp() -> float:
	return Tuning.card_boss_hp


func _cycle() -> Array[StringName]:
	return []


func _tell_s(_what: StringName) -> float:
	return Tuning.variant_boss_tell if phase == 1 else Tuning.variant_boss_tell2


func _idle_s() -> float:
	return Tuning.variant_boss_idle if phase == 1 else Tuning.variant_boss_idle2


## False skips the attack this turn of the cycle (nothing to do it on).
func _can(_what: StringName) -> bool:
	return true


func _begin(_what: StringName, _to_player: Vector2) -> void:
	pass


func _fire(_what: StringName) -> void:
	pass


func _tick(_delta: float, _player: Node2D, _to_player: Vector2) -> void:
	pass


func _phase2() -> void:
	pass


func _draw_marks(_on: CanvasItem) -> void:
	pass


## CardSound's boss interface (as DEFRAG's): is an attack telegraphed now, and which of the VIRUS's
## sounds each attack borrows (boss_tell_<x>, boss_fire_<x>: ring, charge, bugs, corrupt).
func telling() -> bool:
	return tell_on


func sound_of(_what: StringName) -> String:
	return "ring"


var attack: String:
	get:
		return sound_of(doing) if doing != &"" else ""


## 0..1 through the tell under way.
func tell_u() -> float:
	return clampf(1.0 - _left / maxf(_tell_time, 0.001), 0.0, 1.0) if tell_on else 0.0


func look(name: String) -> void:
	card_look = name
	var kit := get_node_or_null(^"Kit")
	if kit != null:
		kit.set(&"look", card_look)


func player_body() -> Node2D:
	return EnemyCommon.find_player(self)


## One heart off the player (not while airborne); true when it landed.
func hurt_player(from: Vector2, hit_kind: StringName = &"slam") -> bool:
	var p := player_body()
	if p == null:
		return false
	var pm := Component.find(p, Mover) as Mover
	if pm != null and pm.is_airborne():
		return false
	var hp := Component.find(p, Health) as Health
	return hp != null and hp.take(DamageInfo.make(1.0, hit_kind, &"enemy", from))


func _physics_process(delta: float) -> void:
	if dead:
		return
	var player := EnemyCommon.find_target(self)
	if player == null:
		mover.wish = Vector2.ZERO
		return
	var to_player := player.global_position - global_position
	_tick(delta, player, to_player)
	if shifting:
		mover.wish = Vector2.ZERO
		_left -= delta
		if _left <= 0.0:
			shifting = false
			phase = 2
			_cycle_at = 0
			_left = _idle_s()
			_phase2()
		return
	if phase == 1 and health.hp_ratio <= phase_mark and not tell_on:
		shifting = true
		doing = &""
		visual.telegraph = 0.0
		_left = Tuning.card_boss_shift
		return
	if tell_on:
		mover.wish = Vector2.ZERO
		_left -= delta
		visual.telegraph = maxf(0.05, tell_u())
		if _left <= 0.0:
			tell_on = false
			visual.telegraph = 0.0
			attacks_done.append(doing)
			_fire(doing)
			_left = _idle_s() * RunState.rules.enemy_cooldown_mult
	else:
		mover.speed = drift
		mover.wish = to_player.normalized() if drift > 0.0 and to_player.length() > touch.x + 60.0 else Vector2.ZERO
		_left -= delta
		if _left <= 0.0:
			var cyc := _cycle()
			for tries in cyc.size():
				var what: StringName = cyc[_cycle_at % cyc.size()]
				_cycle_at += 1
				if _can(what):
					doing = what
					tell_on = true
					_tell_time = _tell_s(what) * RunState.rules.enemy_pause_mult
					_left = _tell_time
					tells_shown.append(what)
					_begin(what, to_player)
					break
	var body := player_body()
	if body != null and not shut:
		var d := body.global_position - global_position
		if absf(d.x) <= touch.x and absf(d.y) <= touch.y:
			hurt_player(global_position, &"contact")


func _on_died(_info: DamageInfo) -> void:
	dead = true
	queue_free()


## A ring of `n` shots, `gaps` of `gap` slots left empty, turned by `turn` slots.
func ring_shots(n: int, gaps: int, gap: int, turn: float, speed: float, heavy := false) -> void:
	for i in n:
		var skip := false
		for g in gaps:
			var start := int(float(n) * g / maxi(gaps, 1))
			if posmod(i - start, n) < gap:
				skip = true
		if not skip:
			CardFoes.shoot(global_position, Vector2.RIGHT.rotated(TAU * (i + turn) / n), speed, 60.0, heavy)
