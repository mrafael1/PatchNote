class_name DefragBlock
extends CharacterBody2D
## M79b: one block of DEFRAG's body (v15 stages_design.md 3.4): 22 art px of grey with a cyan
## cell LED, moved by the boss (no walk of its own). A hit on it is the boss's: the block keeps
## its own HP full and hands the hit to DefragBoss.hit_block, which weighs it (the LIT block full,
## the others Tuning.heap_defrag_armour). It never dies by itself: the boss pops it (a fragment
## worm's end, the boss's death). No bits of its own (card_no_bits); the Gold module leaves it.

var kind: StringName = &"enemy"
var generation := 0
var from_spawner := true
var card_look := "defrag_block"
var card_plain := true
var card_no_bits := true
var kit_ground := 33.0
var boss: Node                         ## the DefragBoss
var index := 0                         ## its place in the body (0 next to the head)
var worm := -1                         ## phase 3: the short worm it belongs to
var lit := false                       ## the weak point (DefragBoss.set_lit)
var hits := 0                          ## hits handed to the boss (tests)

@onready var health: Health = $Health
@onready var visual: RectVisual = $Visual


func _ready() -> void:
	health.base_max_hp = 100000.0
	health.guard = _guard
	RunState.register_entity(self, kind)


## The hit goes to the boss; the block itself loses nothing (its HP is set full first).
func _guard(info: DamageInfo) -> bool:
	health.hp_ratio = 1.0
	if info.faction != &"player" or not is_instance_valid(boss):
		return false
	hits += 1
	boss.call(&"hit_block", self, info)
	return false


## Its look: lit or not, the tell frame through the visual.
func set_look(look: String) -> void:
	card_look = look
	var kit := get_node_or_null(^"Kit")
	if kit != null:
		kit.set(&"look", look)
