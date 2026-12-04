extends KernelFoe
## M81b ROOT's MINIMAP RIP (v15 stages_design.md 4.5, phase 1): the HUD minimap ripped into the
## arena on a cable. It floats by the boss (ROOT places it each tick) with its own small red bar
## (Tuning.kernel_rip_hp); shot down, it snaps home (RootBoss.rip_down). It never moves by
## itself, never bites and drops nothing.

var root: Node = null                  ## the boss that ripped it (a spawn param)
var kit_bar := true


func _init() -> void:
	heap_kind = "rip"
	card_look = "rip"
	card_no_bits = true
	card_plain = true
	floats = true


func _ready() -> void:
	super()
	health.base_max_hp = Tuning.kernel_rip_hp
	health.hp_ratio = 1.0
	health.died.connect(func(_info: DamageInfo) -> void:
		if is_instance_valid(root) and root.has_method(&"rip_down"):
			root.call(&"rip_down"))


func _attack_step(_delta: float, _to_player: Vector2, _distance: float) -> bool:
	mover.wish = Vector2.ZERO
	return true
