class_name VariantFoes
extends RefCounted
## M163 (mockup v61, owner 2026-12-18): the M159 stages' own monsters, two a stage, built the way
## NetworkFoes builds stage 5's (a script on a body made here once). A variant stage keeps its
## slot's layout and spawn list (no draw moves): at spawn time some of the slot's kinds become the
## variant's (SWAP, a fixed table), so each variant keeps two of its slot's own kinds and adds two.
##   POWER SUPPLY  FUSE (blows a spark ring when it dies), SURGE (plugs into a capacitor)
##   RECYCLE BIN   TEMP (a weak group, each leaves a file), CRUMPLE (rolls, bounces, shreds files)
##   SANDBOX       T-POSE (slides in right angles through boxes), GIZMO (drags a box onto a mark)
##   THE CLOUD     DRIZZLE (floats over you, rains down), UPLINK (its shot lands from the sky)

const IDS: Array[String] = ["fuse", "surge", "temp", "crumple", "tpose", "gizmo", "drizzle", "uplink"]
const SCRIPTS := {
	"fuse": "res://card/variants/foe_fuse.gd", "surge": "res://card/variants/foe_surge.gd",
	"temp": "res://card/variants/foe_temp.gd", "temp1": "res://card/variants/foe_temp.gd",
	"crumple": "res://card/variants/foe_crumple.gd",
	"tpose": "res://card/variants/foe_tpose.gd", "gizmo": "res://card/variants/foe_gizmo.gd",
	"drizzle": "res://card/variants/foe_drizzle.gd", "uplink": "res://card/variants/foe_uplink.gd",
}
## The body's box in world px (3 world px to the art px; the sprite is drawn by KitActor).
const BOX := {
	"fuse": Vector2(48, 30), "surge": Vector2(39, 48), "temp": Vector2(30, 39), "temp1": Vector2(30, 39),
	"crumple": Vector2(39, 39), "tpose": Vector2(54, 60), "gizmo": Vector2(42, 42),
	"drizzle": Vector2(51, 39), "uplink": Vector2(48, 48),
}
## variant -> {the slot's kind: the variant's kind that stands in for it}. POWER SUPPLY keeps the
## beetle and the spy (and the rare trojan); RECYCLE BIN the leak and the pointer; SANDBOX the tear
## and the dead pixel; THE CLOUD the firewall and the scanner. Kinds of older stages stay.
const SWAP := {
	"psu": {"worm": "fuse", "bomb": "fuse", "glitch": "surge"},
	"bin": {"collector": "temp", "racers": "crumple", "fork": "crumple"},
	"sandbox": {"overheat": "tpose", "zfighter": "tpose", "shader": "gizmo", "raytracer": "gizmo"},
	"cloud": {"ping": "drizzle", "lagspike": "drizzle", "reroute": "drizzle", "botnet": "uplink", "phisher": "uplink"},
}
const GROUP_GAP := 34.0        ## a TEMP group stands this far round its spot

static var _scenes := {}


static func has(id: String) -> bool:
	return id in IDS or id == "temp1"


## The kind that spawns for the slot's `id` on `variant` (`id` itself when nothing stands in).
static func swap(variant: String, id: String) -> String:
	return String((SWAP.get(variant, {}) as Dictionary).get(id, id))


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
	for c: Node in [cs, visual, mover, health]:
		body.add_child(c)
		c.owner = body
	var packed := PackedScene.new()
	packed.pack(body)
	body.free()
	_scenes[kind] = packed
	return packed


## Spawns one of the kinds at a world point, under RunState's caps ("temp": its group of
## Tuning.bin_temp_group; "temp1": one of them, what a TEMP's file restores). Returns the (first) body.
static func spawn(id: String, at: Vector2, params := {}) -> Node:
	if not SCRIPTS.has(id):
		return null
	var p := params.merged({&"from_spawner": true})
	if id != "temp":
		var one := RunState.spawn(scene(id), at, p)
		if one != null and id == "temp1":
			one.set_meta(BinRestore.ID_META, "temp1")
		return one
	var first: Node = null
	var n := maxi(1, Tuning.bin_temp_group)
	for i in n:
		var off := Vector2.ZERO if i == 0 else Vector2.RIGHT.rotated(TAU * i / float(n - 1)) * GROUP_GAP
		var t := RunState.spawn(scene("temp"), HeapFoe.inside(at + off), p)
		if t != null:
			t.set_meta(BinRestore.ID_META, "temp1")
			if first == null:
				first = t
	return first
