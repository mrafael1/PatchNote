class_name HeapFoes
extends RefCounted
## M79a (v15 stages_design.md 3.2): stage 2's enemies as CardFoes spawns them. Each kind is a
## HeapFoe script on a body built here once (a CharacterBody2D with its box, the RectVisual the
## kit hides, a Mover and a Health: the same parts as entities/enemy_chaser.tscn), packed and
## kept. `racers` spawns the pair (two bodies, each knowing the other).

const IDS: Array[String] = ["leak", "racers", "collector", "fork", "pointer", "thread", "mimic", "warden", "defrag", "defrag_block"]
const SCRIPTS := {
	"leak": "res://card/heap/heap_leak.gd",
	"racer": "res://card/heap/heap_racer.gd",
	"collector": "res://card/heap/heap_collector.gd",
	"fork": "res://card/heap/heap_fork.gd",
	"pointer": "res://card/heap/heap_pointer.gd",
	"thread": "res://card/heap/heap_foe.gd",
	"mimic": "res://card/heap/heap_mimic.gd",
	"warden": "res://card/heap/heap_warden.gd",       # M79b: the elite
	"defrag": "res://card/heap/heap_defrag.gd",       # M79b: the boss's head...
	"defrag_block": "res://card/heap/defrag_block.gd", # ...and its blocks
}
## The body's box in world px (3 world px to the art px; the sprite is drawn by KitActor).
const BOX := {
	"leak": Vector2(36, 36), "racer": Vector2(39, 30), "collector": Vector2(48, 54), "fork": Vector2(54, 45),
	"pointer": Vector2(33, 42), "thread": Vector2(24, 24), "mimic": Vector2(42, 42),
	"warden": Vector2(78, 78), "defrag": Vector2(96, 96), "defrag_block": Vector2(60, 60),
}
const PAIR_GAP := 30.0                 ## the two racers spawn this far either side of their spot

static var _scenes := {}


static func has(id: String) -> bool:
	return id in IDS


## The packed body of one kind ("racer" for each of the pair).
static func scene(kind: String) -> PackedScene:
	if _scenes.has(kind):
		return _scenes[kind]
	var body := CharacterBody2D.new()
	body.name = kind.capitalize()
	body.collision_layer = 4
	body.collision_mask = 1
	body.set_script(load(String(SCRIPTS[kind])))
	var box: Vector2 = BOX[kind]
	body.set(&"half_width", box.x / 2.0)
	var cs := CollisionShape2D.new()
	cs.name = "CollisionShape2D"
	var shape := RectangleShape2D.new()
	shape.size = box
	cs.shape = shape
	var visual := RectVisual.new()
	visual.name = "Visual"
	visual.size = box
	visual.color = Color.WHITE
	var mover := Mover.new()
	mover.name = "Mover"
	var health := Health.new()
	health.name = "Health"
	# M79b: DEFRAG's head and blocks are placed by the boss, never moved: no Mover (its
	# move_and_slide would push them out of the room's cover blocks).
	var parts: Array[Node] = [cs, visual, mover, health]
	if kind.begins_with("defrag"):
		parts.erase(mover)
		mover.free()
	for c: Node in parts:
		body.add_child(c)
		c.owner = body
	var packed := PackedScene.new()
	packed.pack(body)
	body.free()
	_scenes[kind] = packed
	return packed


## Spawns one stage 2 enemy (a pair for "racers") at a world point, under RunState's caps.
## Returns the body (the first of a pair).
static func spawn(id: String, at: Vector2, params := {}) -> Node:
	match id:
		"racers":
			var one := RunState.spawn(scene("racer"), at + Vector2(-PAIR_GAP, 0), params.merged({&"from_spawner": true, &"number": 1}))
			if one == null:
				return null
			var two := RunState.spawn(scene("racer"), at + Vector2(PAIR_GAP, 0), params.merged({&"from_spawner": true, &"number": 2, &"partner": one}))
			if two != null:
				one.set(&"partner", two)
			return one
		"thread":
			return RunState.spawn(scene("thread"), at, params.merged({&"from_spawner": true, &"heap_kind": "thread",
				&"card_look": "thread", &"card_no_bits": true, &"card_plain": true}))
	if not SCRIPTS.has(id):
		return null
	return RunState.spawn(scene(id), at, params.merged({&"from_spawner": true}))
