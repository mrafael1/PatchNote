class_name SourceFoes
extends RefCounted
## M112a (v21 stages_design.md 5): stage 6's enemies as CardFoes spawns them, the way NetworkFoes
## builds stage 5's: each kind is a SourceFoe script on a body built here once (a CharacterBody2D
## with its box, the RectVisual the kit hides, a Mover and a Health), packed and kept.
## "loop" spawns the core; it makes its own bugs ("bug": not a room's spawn id). "merge" spawns
## the pair of halves ("half": each knows the other). "deprecated" is not a body of its own: a
## stage 1 beetle, spy or bomb (which one from its tile: no draw) with the stage's HP, the grey
## struck-through look and a burst of warning triangles when it dies.

const IDS: Array[String] = ["null", "loop", "merge", "todo", "deprecated"]
const DEPRECATED := "deprecated"
const DEP_KINDS: Array[String] = ["beetle", "spy", "bomb"]
const DEP_META := &"card_deprecated"
const SCRIPTS := {
	"null": "res://card/source/source_null.gd",
	"loop": "res://card/source/source_loop.gd",
	"bug": "res://card/source/source_bug.gd",
	"half": "res://card/source/source_merge.gd",
	"todo": "res://card/source/source_todo.gd",
	"linter": "res://card/source/source_linter.gd",      # M112b: the elite
	"compiler": "res://card/source/source_compiler.gd",  # M112b: the boss (it moves itself: no Mover)
	"gear": "res://card/source/source_gear.gd",          # M112b: the boss's belt gear
}
## The body's box in world px (3 world px to the art px; the sprite is drawn by KitActor).
const BOX := {
	"null": Vector2(42, 30), "loop": Vector2(48, 48), "bug": Vector2(24, 21), "half": Vector2(33, 57), "todo": Vector2(54, 51),
	"linter": Vector2(90, 96), "compiler": Vector2(240, 156), "gear": Vector2(51, 51),
}

static var _scenes := {}


## True for the stage's common kinds (IDS: not a bug, not a single half).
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
	if kind == "compiler":
		parts.erase(mover)   # M112b: the boss moves itself
		mover.free()
	for c: Node in parts:
		body.add_child(c)
		c.owner = body
	var packed := PackedScene.new()
	packed.pack(body)
	body.free()
	_scenes[kind] = packed
	return packed


## Spawns one stage 6 enemy at a world point, under RunState's caps (a pair for "merge": the left
## half is returned). "deprecated" goes through CardFoes.spawn (deprecated()).
static func spawn(id: String, at: Vector2, params := {}) -> Node:
	if id == "merge":
		var gap := Tuning.source_merge_gap
		var one := RunState.spawn(scene("half"), at + Vector2(-gap, 0), params.merged({&"from_spawner": true, &"side": -1}))
		if one == null:
			return null
		var two := RunState.spawn(scene("half"), at + Vector2(gap, 0), params.merged({&"from_spawner": true, &"side": 1, &"partner": one}))
		if two != null:
			one.set(&"partner", two)
		return one
	if not SCRIPTS.has(id):
		return null
	return RunState.spawn(scene(id), at, params.merged({&"from_spawner": true}))


## Which stage 1 kind the DEPRECATED spawned at `at` is (by its tile: the same room gives the same).
static func dep_kind(at: Vector2) -> String:
	return DEP_KINDS[posmod(int(at.x / Tuning.TILE) + int(at.y / Tuning.TILE), DEP_KINDS.size())]


## A DEPRECATED: the stage 1 kind `base` ("": dep_kind(at)) spawned as stage `stage_no` spawns it,
## wearing "dep_<kind>" (CardFoes.look_of reads the meta), bursting when it dies.
static func deprecated(at: Vector2, stage_no: int, base := "") -> Node:
	var kind := base if base in DEP_KINDS else dep_kind(at)
	var foe := CardFoes.spawn(kind, at, stage_no)
	if foe == null:
		return null
	foe.set_meta(DEP_META, true)
	foe.set_meta(&"card_look", "dep_" + kind)
	var h := Component.find(foe, Health) as Health
	if h != null:
		h.died.connect(func(_info: DamageInfo) -> void: burst(foe))
	return foe


## A dead DEPRECATED's warnings: Tuning.source_dep_triangles triangles, evenly round it (fixed
## angles: no draw). Returns the shots.
static func burst(foe: Node) -> Array[Node]:
	var out: Array[Node] = []
	var n2 := foe as Node2D
	if n2 == null or not n2.is_inside_tree():
		return out
	var n := Tuning.source_dep_triangles
	for i in n:
		var shot := CardFoes.shoot(n2.global_position, Vector2.from_angle(TAU * i / maxi(1, n) + PI / 6.0), Tuning.source_dep_speed, 14.0)
		if shot != null:
			shot.set_meta(&"card_warn", true)
			out.append(shot)
	return out
