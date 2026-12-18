extends KernelFoe
## M163 DRIZZLE (mockup v61): THE CLOUD's floater, a small cloud. It floats over blocks and banks
## (no collision with the world) to Tuning.cloud_drizzle_above over the player and rains one shot
## straight down every cloud_drizzle_every: a column you step out of. No contact damage.

var drops := 0               ## shots rained (tests)
var _next := 0.0


func _init() -> void:
	tune_root = "cloud"
	heap_kind = "drizzle"
	card_look = "drizzle"
	floats = true


func _ready() -> void:
	super()
	collision_mask = 0
	_next = Tuning.cloud_drizzle_every


func _shows_rim() -> bool:
	return false


func contact_reach() -> float:
	return -1000.0


func _attack_step(delta: float, to_player: Vector2, _distance: float) -> bool:
	visual.rim = 0.0
	var want := HeapFoe.inside(global_position + to_player + Vector2(0.0, -Tuning.cloud_drizzle_above), 30.0) - global_position
	mover.speed = _tuned("speed") * RunState.rules.enemy_speed_mult
	mover.wish = (want / 40.0).limit_length(1.0) + EnemyCommon.separation(self) * 0.6
	_next -= delta
	visual.telegraph = clampf(1.0 - _next / 0.4, 0.0, 1.0) if _next < 0.4 else 0.0
	if _next <= 0.0:
		_next = Tuning.cloud_drizzle_every * RunState.rules.enemy_cooldown_mult * CardFoes.ranged_cd()
		drops += 1
		CardFoes.shoot(global_position + Vector2(0, 14), Vector2.DOWN, Tuning.cloud_drizzle_shot, 10.0)
	return true
