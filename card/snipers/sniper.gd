class_name Sniper
extends RefCounted
## M158 (mockup v58, owner 2026-12-18): what the three snipers share (RAYTRACER, PORT SCANNER,
## REROUTE). Their shots carry SNIPE: a sniper shot that stops on a floor prop breaks it outright
## (CardGame._cover_hit), so cover is real cover once. Their sight lines, cones, reticles and
## charge bars are `sniper_marks()` (SniperMarks draws them).

const SNIPE := &"card_snipe"
const OWN_TRIES := 40
const BAR := Vector2(0, -60)          ## a charge bar, from the body (world px): over the sprite


## Where a ray from `from` along `dir` stops: the first wall, block or prop, else `reach` px out.
static func ray_end(by: CollisionObject2D, from: Vector2, dir: Vector2, reach: float) -> Vector2:
	var to := from + dir.normalized() * reach
	if by == null or not by.is_inside_tree():
		return to
	var q := PhysicsRayQueryParameters2D.create(from, to, Tuning.LAYER_WORLD)
	q.exclude = [by.get_rid()]
	var hit := by.get_world_2d().direct_space_state.intersect_ray(q)
	var end: Vector2 = hit["position"] if not hit.is_empty() else to
	var drift := CloudDrift.of(by.get_tree())
	return drift.clip(from, end) if drift != null else end   # M159b: a cloud bank stops it as a wall does


static func is_snipe(shot: Node) -> bool:
	return shot != null and is_instance_valid(shot) and shot.has_meta(SNIPE)


## True for a kind that picks its own spawn spots (pick).
static func places(id: String) -> bool:
	return id in ["raytracer", "scanner", "reroute"]


## A candidate spawn tile for sniper `id` (the plan checks it is free, as any spot): RAYTRACER by a
## wall (one tile in from any side's spawn band), PORT SCANNER on the north row under the rack
## face, REROUTE on a relay crossing (NetworkPlan.relay_rows / relay_cols: the cable trays).
## From try OWN_TRIES on (a room whose own spots are all taken: blocks, doors), any spot.
static func pick(id: String, rng: RandomNumberGenerator, attempt := 0) -> Vector2i:
	var cols := StageRoom.cols
	var rows := StageRoom.rows
	if attempt >= OWN_TRIES:
		return Vector2i(rng.randi_range(3, cols - 4), rng.randi_range(4, rows - 4))
	match id:
		"raytracer":
			match rng.randi_range(0, 3):
				0:
					return Vector2i(rng.randi_range(3, cols - 4), 4)
				1:
					return Vector2i(rng.randi_range(3, cols - 4), rows - 4)
				2:
					return Vector2i(3, rng.randi_range(4, rows - 4))
				_:
					return Vector2i(cols - 4, rng.randi_range(4, rows - 4))
		"scanner":
			return Vector2i(rng.randi_range(3, cols - 4), 3)
		"reroute":
			var rr: Array = NetworkPlan.relay_rows(rows)
			var rc: Array = NetworkPlan.relay_cols(cols)
			return Vector2i(int(rc[rng.randi_range(0, rc.size() - 1)]), int(rr[rng.randi_range(0, rr.size() - 1)]))
	return Vector2i(rng.randi_range(3, cols - 4), rng.randi_range(4, rows - 4))
