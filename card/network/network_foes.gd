class_name NetworkFoes
extends RefCounted
## M111a (v21 stages_design.md 4): stage 5's enemies as CardFoes spawns them, the way RasterFoes
## builds stage 4's: each kind is a NetworkFoe script on a body built here once (a CharacterBody2D
## with its box, the RectVisual the kit hides, a Mover and a Health), packed and kept.
## "botnet" spawns the master; it makes its own bots ("bot": not a room's spawn id).
## M111b: the stage's elite ("mitm"), its boss ("ddos", which moves itself: no Mover) and the
## boss's wall nodes ("node").

const IDS: Array[String] = ["ping", "botnet", "firewall", "phisher", "lagspike", "scanner", "reroute"]
const SCRIPTS := {
	"ping": "res://card/network/network_ping.gd",
	"botnet": "res://card/network/network_botnet.gd",
	"bot": "res://card/network/network_bot.gd",
	"firewall": "res://card/network/network_firewall.gd",
	"phisher": "res://card/network/network_phisher.gd",
	"lagspike": "res://card/network/network_lagspike.gd",
	"scanner": "res://card/network/network_scanner.gd",   # M158b: the sniper dish
	"reroute": "res://card/network/network_reroute.gd",   # M158c: the hopping relay
	"mitm": "res://card/network/network_mitm.gd",    # M111b: the elite
	"ddos": "res://card/network/network_ddos.gd",    # M111b: the boss
	"node": "res://card/network/network_node.gd",    # M111b: one of the boss's four wall nodes
}
## The body's box in world px (3 world px to the art px; the sprite is drawn by KitActor).
const BOX := {
	"ping": Vector2(33, 33), "botnet": Vector2(54, 48), "bot": Vector2(27, 27), "firewall": Vector2(84, 54),
	"phisher": Vector2(42, 42), "lagspike": Vector2(36, 54), "scanner": Vector2(48, 42), "reroute": Vector2(33, 30),
	"mitm": Vector2(84, 78), "ddos": Vector2(156, 186), "node": Vector2(54, 48),
}

static var _scenes := {}


## True for the stage's common kinds (IDS: not a bot, not its elite, not its boss).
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
	if kind == "ddos":
		parts.erase(mover)   # M111b: the boss moves itself
		mover.free()
	for c: Node in parts:
		body.add_child(c)
		c.owner = body
	var packed := PackedScene.new()
	packed.pack(body)
	body.free()
	_scenes[kind] = packed
	return packed


## Spawns one stage 5 enemy at a world point, under RunState's caps. Returns the body.
static func spawn(id: String, at: Vector2, params := {}) -> Node:
	if not SCRIPTS.has(id):
		return null
	return RunState.spawn(scene(id), at, params.merged({&"from_spawner": true}))
