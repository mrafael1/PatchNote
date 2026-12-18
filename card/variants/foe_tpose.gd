extends KernelFoe
## M163 T-POSE (mockup v61): SANDBOX's walker, an untextured dummy with its arms out. It never
## animates: it slides along one axis at a time (towards the player on the axis where it is
## furthest), may turn a right angle every Tuning.sandbox_tpose_turn, and passes through blocks
## and boxes (no collision with the world; kept on the floor). Its wide arms hurt on contact
## (sandbox_tpose_reach).

var axis := Vector2.ZERO     ## the way it slides now (a unit axis)
var turns := 0               ## turns taken (tests)
var _turn := 0.0
var _hurt := 0.0


func _init() -> void:
	tune_root = "sandbox"
	heap_kind = "tpose"
	card_look = "tpose"


func _ready() -> void:
	super()
	collision_mask = 0


func _shows_rim() -> bool:
	return false


func contact_reach() -> float:
	return -1000.0   # its own reach, below


func _attack_step(delta: float, to_player: Vector2, _distance: float) -> bool:
	_turn -= delta
	if _turn <= 0.0 or axis == Vector2.ZERO:
		var want := Vector2(signf(to_player.x), 0.0) if absf(to_player.x) >= absf(to_player.y) else Vector2(0.0, signf(to_player.y))
		if want != axis and want != Vector2.ZERO:
			axis = want
			turns += 1
		_turn = Tuning.sandbox_tpose_turn
	mover.speed = _tuned("speed") * RunState.rules.enemy_speed_mult
	mover.wish = (axis + EnemyCommon.separation(self) * 0.6).limit_length(1.0)   # two never stack
	global_position = HeapFoe.inside(global_position, 24.0)
	_hurt = maxf(0.0, _hurt - delta)
	visual.rim = 0.0
	visual.telegraph = EnemyCommon.contact_warning(to_player.length() - Tuning.sandbox_tpose_reach)
	if _hurt <= 0.0 and hit_player(global_position, Tuning.sandbox_tpose_reach):
		_hurt = 0.6
	return true
