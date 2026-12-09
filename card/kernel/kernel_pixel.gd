extends KernelFoe
## M81c ROOT's CORRUPTED PIXEL (v15 stages_design.md 4.5, phase 3, CORRUPT): a magenta 8 x 8 that
## flies out of the tower side into the arena when a bay is corrupted. Shoot it or touch it and the
## bay comes back at once (RootBoss.pixel_back); left alone, the bay comes back by itself and the
## pixel goes. It glides to `target` and hovers there; it never bites and drops nothing.

var root: Node = null                  ## the boss that corrupted the bay (a spawn param)
var target := Vector2.ZERO             ## where it glides to (a spawn param)
var touched := false


func _init() -> void:
	heap_kind = "kpixel"
	card_look = "kpixel"
	card_no_bits = true
	card_plain = true
	floats = true


func _ready() -> void:
	super()
	health.base_max_hp = Tuning.kernel_kpixel_hp * hp_mult   # M103: the stage ramp
	health.hp_ratio = 1.0
	health.died.connect(func(_info: DamageInfo) -> void: _back())


func _back() -> void:
	if is_instance_valid(root) and root.has_method(&"pixel_back"):
		root.call(&"pixel_back", self)


func _attack_step(_delta: float, _to_player: Vector2, _distance: float) -> bool:
	var to := target - global_position
	mover.wish = to.normalized() * clampf(to.length() / 40.0, 0.0, 1.0) if to.length() > 2.0 else Vector2.ZERO
	var p := EnemyCommon.find_player(self)
	if p != null and not touched and p.global_position.distance_to(global_position) < 34.0:
		touched = true   # touched: the bay comes back, the pixel goes
		_back()
		queue_free()
	return true
