extends KernelFoe
## M81b ROOT's ECHO (v15 stages_design.md 4.5, phase 1): a grey ghost of one of the player's 3
## most-killed kinds (it wears that kind's sprite, tinted grey), Tuning.kernel_ghost_hp HP. It
## walks at the player and bites on contact (the walker's own step); it drops nothing. Killed, it
## chips ROOT's front plate (RootBoss.echo_down).
## M81c (RISK's copy, CALL): a `champion` echo wears a crown, has Tuning.kernel_root_call_hp times
## the HP and bursts into a fixed ring of Tuning.kernel_root_call_bits bits.

var echo_look := "beetle"              ## the sprite it wears (a spawn param)
var root: Node = null                  ## the boss that called it (a spawn param)
var kit_ghost := true                  ## KitActor draws it in the grey ramp
var champion := false                  ## M81c: CALL's crowned champion (a spawn param)


func _init() -> void:
	heap_kind = "ghost"
	card_no_bits = true
	card_plain = true


func _ready() -> void:
	card_look = echo_look
	super()
	modulate = Color(1, 1, 1, 0.85)   # a ghost: a little see-through
	if champion:
		health.base_max_hp = Tuning.kernel_ghost_hp * Tuning.kernel_root_call_hp
		health.hp_ratio = 1.0
		kit_badge = "crown"
		card_no_bits = false
		heap_bits = Tuning.kernel_root_call_bits
	health.died.connect(func(_info: DamageInfo) -> void:
		if is_instance_valid(root) and root.has_method(&"echo_down"):
			root.call(&"echo_down", self))


func _attack_step(_delta: float, _to_player: Vector2, _distance: float) -> bool:
	return false   # the walker's own walk and contact
