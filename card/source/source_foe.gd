class_name SourceFoe
extends KernelFoe
## M112a (v21 stages_design.md 5): what stage 6's enemies share on top of KernelFoe. Their numbers
## are Tuning.source_<kind>_* (the rest falls back to the chaser's), their tells keep THE KERNEL's
## length (KernelFoe.ktell: the tell time is frozen from stage 3 on), and their shots are glyph
## key-caps (the stage's shot shape: round, square, diamond, triangle, ring, key-cap). Fixed cycles
## on spawn-time parameters: no stream draws beyond the walker's own spawn draw.
## What SourceMarks draws on the floor under the bodies: `source_marks()` ([{kind: "ring" (at, r),
## "bar" (at, u), "half" (at, flip, u), "pop" (at, u)}]).


func _init() -> void:
	tune_root = "source"


## A glyph key-cap from `from` along `dir`, `ch` on it (";", "{" or "}"; Tuning.source_glyph_speed
## unless given).
static func glyph_at(from: Vector2, dir: Vector2, ch := ";", speed := -1.0, out := 20.0) -> Node:
	var shot := CardFoes.shoot(from, dir, speed if speed > 0.0 else Tuning.source_glyph_speed, out)
	if shot != null:
		shot.set_meta(&"card_glyph", ch)
	return shot


func glyph(dir: Vector2, ch := ";", speed := -1.0, out := 20.0) -> Node:
	return glyph_at(global_position, dir, ch, speed, out)


func source_marks() -> Array[Dictionary]:
	return []


## True if `body` standing at `at` (world px) would touch no wall, block, prop or shut door (its
## own collision shape against its own mask). A body with no shape, or out of the tree: true.
static func free_at(body: Node2D, at: Vector2) -> bool:
	var co := body as CollisionObject2D
	if co == null or not co.is_inside_tree():
		return true
	var cs := co.get_node_or_null(^"CollisionShape2D") as CollisionShape2D
	if cs == null or cs.shape == null:
		return true
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = cs.shape
	q.transform = Transform2D(0.0, at)
	q.collision_mask = co.collision_mask
	q.exclude = [co.get_rid()]
	return co.get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty()


## True if no player stands within `reach` of `at`.
static func clear_of_player(tree: SceneTree, at: Vector2, reach: float) -> bool:
	for p in tree.get_nodes_in_group(&"player"):
		var n := p as Node2D
		if n != null and n.global_position.distance_to(at) < reach:
			return false
	return true


## The first of `spots` where `body` can stand: free of the walls (free_at) and at least `reach`
## from the player. Vector2.INF when none is.
static func safe_spot(body: Node2D, spots: Array, reach: float) -> Vector2:
	for s: Vector2 in spots:
		if clear_of_player(body.get_tree(), s, reach) and free_at(body, s):
			return s
	return Vector2.INF


## M112b: the corners of the room the HUD covers, as shares of the floor: the mascot and its
## bubble (bottom-left), the minimap (top-right). Nothing that must be read stops there.
const HUD_CORNERS: Array[Rect2] = [Rect2(0.0, 0.74, 0.42, 0.26), Rect2(0.74, 0.0, 0.26, 0.26)]


## True when `p` (world px) is under the mascot's corner or the minimap.
static func under_hud(p: Vector2) -> bool:
	var f := StageRoom.floor_rect()
	var s := (p - f.position) / f.size
	for r in HUD_CORNERS:
		if r.has_point(s):
			return true
	return false


## `end` pulled back toward `from` until it is under no HUD corner (a move's last point).
static func hud_clear(end: Vector2, from: Vector2) -> Vector2:
	var back := (from - end).normalized() * 12.0
	var out := end
	var n := 0
	while under_hud(out) and n < 80 and out.distance_to(from) > 12.0:
		out += back
		n += 1
	return out
