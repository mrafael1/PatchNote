class_name VariantBosses
extends RefCounted
## M164 (mockup v61, owner 2026-12-18: "everything is perfect"): the M159 stages' own bosses.
## CardFoes.spawn makes one in place of the slot's boss when the stage plays the variant.
##   POWER SUPPLY  OVERVOLT       a square of pylons, arcs along its sides, one side resting
##   RECYCLE BIN   THE BIN        throws rubbish, swallows deleted files to heal, its lid shuts
##   SANDBOX       DEFAULT CUBE   drops copies of itself, shoves them, rows of heavy shots
##   THE CLOUD     NIMBUS         rain curtains with a gap, banks, lightning, an outage

const SCRIPTS := {
	"psu": "res://card/variants/boss_overvolt.gd",
	"bin": "res://card/variants/boss_bin.gd",
	"sandbox": "res://card/variants/boss_cube.gd",
	"cloud": "res://card/variants/boss_nimbus.gd",
}
const BOX := {"psu": Vector2(150, 132), "bin": Vector2(150, 168), "sandbox": Vector2(144, 144), "cloud": Vector2(210, 132)}
const NAMES := {"psu": "OVERVOLT", "bin": "THE BIN", "sandbox": "DEFAULT CUBE", "cloud": "NIMBUS"}

static var _scenes := {}


static func has(variant: String) -> bool:
	return SCRIPTS.has(variant)


## The boss's name under its bar ("": the slot's boss).
static func title(variant: String) -> String:
	return String(NAMES.get(variant, ""))


static func scene(variant: String) -> PackedScene:
	if _scenes.has(variant):
		return _scenes[variant]
	var body := CharacterBody2D.new()
	body.name = "Boss"
	body.collision_layer = 4
	body.collision_mask = 1
	body.set_script(load(String(SCRIPTS[variant])))
	var box: Vector2 = BOX[variant]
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
	_scenes[variant] = packed
	return packed


static func spawn(variant: String, at: Vector2) -> Node:
	if not SCRIPTS.has(variant):
		return null
	return RunState.spawn(scene(variant), at, {&"from_spawner": true})
