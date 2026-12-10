class_name RasterFoe
extends KernelFoe
## M110a (v21 stages_design.md 3): what stage 4's enemies share on top of KernelFoe. Their numbers
## are Tuning.raster_<kind>_* (the rest falls back to the chaser's), their tells keep THE KERNEL's
## length (KernelFoe.ktell: the tell time is frozen from stage 3 on), and their shots are triangle
## fragments (the stage's shot shape: round, square, diamond, triangle). Fixed cycles on spawn-time
## parameters: no stream draws beyond the walker's own spawn draw.
## What RasterMarks draws over the bodies: `raster_marks()` ([{kind: "holo" (look, at, frame),
## "paint" (from, to)}]); a painted enemy carries the BUBBLE meta (RasterShader.paint).

## An enemy the SHADER painted: the bubble eats one hit of the player's (meta: true).
const BUBBLE := &"raster_bubble"


func _init() -> void:
	tune_root = "raster"


## A triangle fragment from `from` along `dir` (Tuning.raster_frag_speed unless given).
static func frag_at(from: Vector2, dir: Vector2, speed := -1.0, out := 20.0) -> Node:
	var shot := CardFoes.shoot(from, dir, speed if speed > 0.0 else Tuning.raster_frag_speed, out)
	if shot != null:
		shot.set_meta(&"card_frag", true)
	return shot


func frag(dir: Vector2, speed := -1.0, out := 20.0) -> Node:
	return frag_at(global_position, dir, speed, out)


static func painted(n: Node) -> bool:
	return n != null and n.has_meta(BUBBLE)


## Paints `target`: a bubble that eats the next hit of the player's (any kind), then is gone. Its
## own guard (a shield, a deadlock's double hit) runs under it as before. False when it has one
## already or has no Health.
static func paint(target: Node) -> bool:
	var h := Component.find(target, Health) as Health
	if h == null or h.dead or painted(target):
		return false
	target.set_meta(BUBBLE, true)
	if not target.has_meta(&"raster_bubble_guard"):
		# One wrapper for the body's life: it only eats while the bubble is on.
		target.set_meta(&"raster_bubble_guard", true)
		var prev := h.guard
		h.guard = func(info: DamageInfo) -> bool:
			if target.has_meta(BUBBLE) and info.faction == &"player" and info.amount > 0.0:
				target.remove_meta(BUBBLE)
				RasterMarks.popped(target)
				return true
			return prev.is_valid() and bool(prev.call(info))
	return true


func raster_marks() -> Array[Dictionary]:
	return []


## True if this body would touch a wall, a block, a prop or a shut door standing at `at` (world px).
func blocked_at(at: Vector2) -> bool:
	if not is_inside_tree():
		return false
	var cs := get_node_or_null(^"CollisionShape2D") as CollisionShape2D
	if cs == null or cs.shape == null:
		return false
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = cs.shape
	q.transform = Transform2D(0.0, at)
	q.collision_mask = collision_mask
	q.exclude = [get_rid()]
	return not get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty()
