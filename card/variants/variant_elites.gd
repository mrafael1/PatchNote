class_name VariantElites
extends RefCounted
## M162 (mockup v61, owner 2026-12-18: "everything is perfect"): the M159 stages' own elites. Each is
## the virus elite (CardElite: its walk, its ring of shots, the boss key card) with a look of its own
## and one more attack that plays with its stage's hazard:
##   POWER SUPPLY  THE BREAKER   its lever drops: every capacitor pair charges at once
##   RECYCLE BIN   UNDELETE      every deleted file restores at once
##   SANDBOX       NOCLIP        floats through boxes; a fan of shots that pass through cover
##   THE CLOUD     THUNDERHEAD   the bank near it turns dark and hurts; lightning on two marked spots
## CardFoes.spawn makes one in place of the slot's elite when the stage plays the variant.

const SCRIPTS := {
	"psu": "res://card/variants/elite_breaker.gd",
	"bin": "res://card/variants/elite_undelete.gd",
	"sandbox": "res://card/variants/elite_noclip.gd",
	"cloud": "res://card/variants/elite_thunderhead.gd",
}
const BOX := Vector2(54, 54)   ## the body, as the virus elite's

static var _scenes := {}


static func has(variant: String) -> bool:
	return SCRIPTS.has(variant)


## The elite's scene: the virus elite's parts (elite.tscn) under the variant's script.
static func scene(variant: String) -> PackedScene:
	if _scenes.has(variant):
		return _scenes[variant]
	var body := CharacterBody2D.new()
	body.name = "Elite"
	body.collision_layer = 4
	body.collision_mask = 1
	body.set_script(load(String(SCRIPTS[variant])))
	body.set(&"archetype", &"card_elite")
	body.set(&"half_width", BOX.x / 2.0)
	var cs := CollisionShape2D.new()
	cs.name = "CollisionShape2D"
	var shape := RectangleShape2D.new()
	shape.size = BOX
	cs.shape = shape
	var visual := RectVisual.new()
	visual.name = "Visual"
	visual.size = BOX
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


## The variant's elite at `at`. Its HP is its slot's elite's (Tuning.card_elite_hp x the script's
## `hp_mult`); THE BREAKER holds its spot as THE BOARD's epic does.
static func spawn(variant: String, at: Vector2) -> Node:
	var params := {&"from_spawner": true}
	match variant:
		"psu":
			params[&"anchor_at"] = at
		"sandbox":
			params[&"hp_mult"] = Tuning.sandbox_noclip_hp / maxf(Tuning.card_elite_hp, 0.001)
		"cloud":
			params[&"hp_mult"] = Tuning.cloud_thunder_hp / maxf(Tuning.card_elite_hp, 0.001)
	return RunState.spawn(scene(variant), at, params)
