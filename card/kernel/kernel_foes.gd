class_name KernelFoes
extends RefCounted
## M81a (v15 stages_design.md 4.3): stage 3's enemies as CardFoes spawns them, the way HeapFoes
## builds stage 2's: each kind is a KernelFoe script on a body built here once (a CharacterBody2D
## with its box, the RectVisual the kit hides, a Mover and a Health), packed and kept.

const IDS: Array[String] = ["rootkit", "stack", "jammer", "gwell", "kmimic", "keylogger", "root", "ghost", "rip", "rcopy", "kpixel"]
const SCRIPTS := {
	"rootkit": "res://card/kernel/kernel_rootkit.gd",
	"stack": "res://card/kernel/kernel_stack.gd",
	"jammer": "res://card/kernel/kernel_jammer.gd",
	"gwell": "res://card/kernel/kernel_well.gd",
	"kmimic": "res://card/kernel/kernel_mimic.gd",
	"keylogger": "res://card/kernel/kernel_keylogger.gd",   # M81b: the elite
	"root": "res://card/kernel/kernel_root.gd",             # M81b: the final boss
	"ghost": "res://card/kernel/kernel_echo.gd",             # ...its echoes
	"rip": "res://card/kernel/kernel_rip.gd",               # ...the ripped minimap
	"rcopy": "res://card/kernel/kernel_copy.gd",            # M81c: its copies of the player's chips
	"kpixel": "res://card/kernel/kernel_pixel.gd",          # ...CORRUPT's pixel
}
## The body's box in world px (3 world px to the art px; the sprite is drawn by KitActor).
const BOX := {
	"rootkit": Vector2(54, 48), "stack": Vector2(48, 42), "jammer": Vector2(36, 48), "gwell": Vector2(54, 42),
	"kmimic": Vector2(42, 42), "keylogger": Vector2(96, 78),
	"root": Vector2(192, 156), "ghost": Vector2(36, 36), "rip": Vector2(60, 54),
	"rcopy": Vector2(54, 36), "kpixel": Vector2(30, 30),
}

static var _scenes := {}


static func has(id: String) -> bool:
	return id in IDS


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
	# M81b: ROOT moves itself (move_and_slide on its own velocity): no Mover.
	var parts: Array[Node] = [cs, visual, mover, health]
	if kind == "root":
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


## Spawns one stage 3 enemy at a world point, under RunState's caps. Returns the body.
static func spawn(id: String, at: Vector2, params := {}) -> Node:
	if not SCRIPTS.has(id):
		return null
	return RunState.spawn(scene(id), at, params.merged({&"from_spawner": true}))
