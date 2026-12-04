extends KernelFoe
## M81c ROOT's COPY (v15 stages_design.md 4.5, phase 2): a red-pinned copy of one of the player's
## chips in one of ROOT's 4 chest bays (ROOT places it each tick). It is a weak point with its own
## small red bar: Tuning.kernel_root_copy_hp of ROOT's HP. A hit on it also hurts ROOT (RootBoss.
## copy_hit); broken, that copied attack is gone (RootBoss.copy_down). It never moves by itself,
## never bites and drops nothing.

var root: Node = null                  ## the boss that copied it (a spawn param)
var tag := "GUN"                       ## the tag it copied ("GUN": an empty bay, the gun in hand)
var slot := 0                          ## its place on ROOT's chest (0..3, bay order)
var kit_bar := true


func _init() -> void:
	heap_kind = "rcopy"
	card_no_bits = true
	card_plain = true
	floats = true


func _ready() -> void:
	card_look = "rcopy_" + tag.to_lower()
	super()
	var full := 1.0
	if is_instance_valid(root):
		full = (Component.find(root, Health) as Health).max_hp()
	health.base_max_hp = maxf(1.0, full * Tuning.kernel_root_copy_hp)
	health.hp_ratio = 1.0
	health.guard = _copy_guard
	health.died.connect(func(_info: DamageInfo) -> void:
		if is_instance_valid(root) and root.has_method(&"copy_down"):
			root.call(&"copy_down", self))


## A hit on the copy lands on ROOT too (it is a weak point, never a shield), up to what the copy
## has left (a big hit's overkill stays on the copy).
func _copy_guard(info: DamageInfo) -> bool:
	if info.faction == &"player" and is_instance_valid(root) and root.has_method(&"copy_hit"):
		root.call(&"copy_hit", minf(info.amount, health.hp()))
	return false


func _attack_step(_delta: float, _to_player: Vector2, _distance: float) -> bool:
	mover.wish = Vector2.ZERO
	return true
