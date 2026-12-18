class_name RasterFoes
extends RefCounted
## M110a (v21 stages_design.md 3): stage 4's enemies as CardFoes spawns them, the way KernelFoes
## builds stage 3's: each kind is a RasterFoe script on a body built here once (a CharacterBody2D
## with its box, the RectVisual the kit hides, a Mover and a Health), packed and kept.
## "deadpx" spawns a whole cluster (Tuning.raster_deadpx_min to _max pixels by its spawn point, no
## draw) and returns its first pixel, as "racers" returns the pair's lead.
## M110b: the stage's elite ("throttler") and boss ("vsync", which moves itself: no Mover).

const IDS: Array[String] = ["overheat", "zfighter", "tear", "deadpx", "shader", "raytracer"]
const SCRIPTS := {
	"overheat": "res://card/raster/raster_overheat.gd",
	"zfighter": "res://card/raster/raster_zfighter.gd",
	"tear": "res://card/raster/raster_tear.gd",
	"deadpx": "res://card/raster/raster_deadpx.gd",
	"shader": "res://card/raster/raster_shader.gd",
	"raytracer": "res://card/raster/raster_raytracer.gd",   # M158a: the sniper turret
	"throttler": "res://card/raster/raster_throttler.gd",   # M110b: the elite
	"vsync": "res://card/raster/raster_vsync.gd",           # M110b: the boss
}
## The body's box in world px (3 world px to the art px; the sprite is drawn by KitActor).
const BOX := {
	"overheat": Vector2(54, 48), "zfighter": Vector2(45, 45), "tear": Vector2(72, 36), "deadpx": Vector2(30, 30),
	"shader": Vector2(42, 42), "raytracer": Vector2(42, 48), "throttler": Vector2(102, 96), "vsync": Vector2(204, 132),
}
## Where a cluster's pixels stand from its spawn point (world px), in order.
const CLUSTER: Array[Vector2] = [Vector2(0, 0), Vector2(36, 0), Vector2(0, 36), Vector2(36, 36), Vector2(-36, 0)]

static var _scenes := {}


## True for the stage's common kinds (IDS: not its elite, not its boss).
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
	var parts: Array[Node] = [cs, visual, mover, health]
	if kind == "vsync":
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


## How many pixels the cluster spawned at `at` holds (by its tile: the same room gives the same).
static func cluster_size(at: Vector2) -> int:
	var lo := Tuning.raster_deadpx_min
	var span := maxi(1, Tuning.raster_deadpx_max - lo + 1)
	var col := int(at.x / Tuning.TILE)
	var row := int(at.y / Tuning.TILE)
	return clampi(lo + posmod(col * 7 + row * 3, span), 1, CLUSTER.size())


## Spawns one stage 4 enemy (a cluster for "deadpx") at a world point, under RunState's caps.
## Returns the body (the cluster's first pixel).
static func spawn(id: String, at: Vector2, params := {}) -> Node:
	if not SCRIPTS.has(id):
		return null
	var all := params.merged({&"from_spawner": true})
	if id != "deadpx" or all.has(&"slot"):
		return RunState.spawn(scene(id), at, all)
	var n := cluster_size(at)
	var first: Node = null
	for i in n:
		var px := RunState.spawn(scene(id), HeapFoe.inside(at + CLUSTER[i], 30.0), all.merged({&"slot": i, &"cluster": n}))
		if first == null:
			first = px
	return first
