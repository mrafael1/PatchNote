class_name KernelFoe
extends HeapFoe
## M81a (v15 stages_design.md 4.3): what stage 3's enemies share on top of HeapFoe. Their numbers
## are Tuning.kernel_<kind>_* (the rest falls back to the chaser's), their tells last
## Tuning.kernel_tell times their base (never under Tuning.kernel_tell_min), and their shots are
## diamond shards (the stage's shot shape: round, square, diamond). `floats`: the GRAVITY BUG does
## not pull it (the well, the jammer). Fixed cycles on spawn-time parameters: no stream draws beyond
## the walker's own spawn draw.

var floats := false


func _init() -> void:
	tune_root = "kernel"


## A tell's length: `base` seconds times Tuning.kernel_tell, never under Tuning.kernel_tell_min.
static func ktell(base: float) -> float:
	return maxf(Tuning.kernel_tell_min, base * Tuning.kernel_tell * RunState.rules.enemy_pause_mult)   # M102.1: Normal (1.0 on Easy)


## A diamond shard from `from` along `dir` (Tuning.kernel_shard_speed unless given).
static func shard_at(from: Vector2, dir: Vector2, speed := -1.0, out := 20.0) -> Node:
	var shot := CardFoes.shoot(from, dir, speed if speed > 0.0 else Tuning.kernel_shard_speed, out)
	if shot != null:
		shot.set_meta(&"card_shard", true)
	return shot


func shard(dir: Vector2, speed := -1.0, out := 20.0) -> Node:
	return shard_at(global_position, dir, speed, out)


## True when `p` is within `width` of the segment a-b.
static func near_line(p: Vector2, a: Vector2, b: Vector2, width: float) -> bool:
	return Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) <= width


## Hurts the player once if it stands within `width` of the segment a-b (not while airborne).
func hit_on_line(a: Vector2, b: Vector2, width: float) -> bool:
	var p := body()
	if p == null or not near_line(p.global_position, a, b, width):
		return false
	return hit_player(p.global_position, 1.0)


## The run this body fights in (null in a bare test world).
static func game_of() -> CardGame:
	return RunState.world.get_parent() as CardGame if RunState.world != null and is_instance_valid(RunState.world) else null


## Keeps about `want` px from the player: closes in, backs off or strafes (floaters).
func keep_off(to_player: Vector2, distance: float, want: float, speed: float) -> void:
	var dir := to_player / maxf(distance, 0.001)
	var steer := dir.orthogonal() * _strafe * Tuning.card_hold_strafe
	if get_slide_collision_count() > 0:
		_strafe = -_strafe
	# M107: it holds its ground while it sees the player in range (it came in to `want` before).
	match EnemyCommon.keep(self, to_player, want - 0.75 * Tuning.TILE, Tuning.shooter_range):
		EnemyCommon.Keep.APPROACH:
			steer = dir
		EnemyCommon.Keep.BACK:
			steer = -dir
	mover.speed = speed
	mover.wish = (steer + EnemyCommon.separation(self)).limit_length(1.0)


var _strafe := 1.0


## True when nothing of the room's walls stands between `a` and `b`.
func in_sight(a: Vector2, b: Vector2) -> bool:
	if not is_inside_tree():
		return false
	if CloudDrift.hides(self, a, b):
		return false   # M159b: THE CLOUD's banks break sight both ways
	var q := PhysicsRayQueryParameters2D.create(a, b, Tuning.LAYER_WORLD)
	q.exclude = [get_rid()]
	return get_world_2d().direct_space_state.intersect_ray(q).is_empty()
