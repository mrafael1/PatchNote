extends NetworkFoe
## M158c REROUTE (`reroute`; mockup v58, owner 2026-12-18): a relay that lives on the cable trays'
## crossings (NetworkPlan.relay_rows / relay_cols). With the player in sight and range its lime
## sight line charges for _charge (x kernel_tell); full, one fast ring (Sniper.SNIPE), then it hops
## along the trays (its row, then the far crossing's column) to the crossing furthest from the
## player. The player within _near: it hops early, no shot. After a hop, REROUTING: _rest with no
## shot: catch it there. Fixed cycles on the player's place: no draws.

enum Hop { AIM, HOP, REST }
const EYE := Vector2(0, -9)           ## its eye, from the body (world px)

var hop: Hop = Hop.REST
var charge := 0.0                     ## s of sight gathered
var shots := 0                        ## rings fired (tests)
var hops := 0                         ## hops made (tests)
var _path: Array[Vector2] = []
var _left := 0.0


func _init() -> void:
	super()
	heap_kind = "reroute"
	card_look = "reroute"


func _ready() -> void:
	super()
	_left = Tuning.network_reroute_rest
	var near := crossings()
	if not near.is_empty():
		var best: Vector2 = near[0]
		for c: Vector2 in near:
			if c.distance_to(global_position) < best.distance_to(global_position):
				best = c
		global_position = best


func eye() -> Vector2:
	return global_position + EYE


func need() -> float:
	return ktell(Tuning.network_reroute_charge)


## The crossings it can stand on (world px), in order: rows, then columns.
func crossings() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for r: int in NetworkPlan.relay_rows(StageRoom.rows):
		for c: int in NetworkPlan.relay_cols(StageRoom.cols):
			var at := StageRoom.tile_center(c, r)
			if not _taken_at(at):
				out.append(at)
	return out


func _taken_at(at: Vector2) -> bool:
	if not is_inside_tree():
		return false
	var cs := get_node_or_null(^"CollisionShape2D") as CollisionShape2D
	if cs == null or cs.shape == null:
		return false
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = cs.shape
	q.transform = Transform2D(0.0, at)
	q.collision_mask = Tuning.LAYER_WORLD
	q.exclude = [get_rid()]
	return not get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty()


## Hops to the crossing furthest from the player (the first of equals): its row, then that column.
func start_hop() -> void:
	var p := body()
	var from := p.global_position if p != null else global_position
	var best := global_position
	for c: Vector2 in crossings():
		if c.distance_to(from) > best.distance_to(from) + 0.5:
			best = c
	_path = [Vector2(best.x, global_position.y), best]
	hop = Hop.HOP
	hops += 1
	charge = 0.0


func _attack_step(delta: float, _to_player: Vector2, distance: float) -> bool:
	mover.wish = Vector2.ZERO
	var p := body()
	match hop:
		Hop.AIM:
			if p != null and distance < Tuning.network_reroute_near:
				start_hop()
			else:
				var seen := p != null and distance <= Tuning.network_reroute_range and in_sight(eye(), p.global_position)
				charge = minf(need(), charge + delta) if seen else maxf(0.0, charge - 2.0 * delta)
				if seen and charge >= need():
					var shot := ring_at(eye(), p.global_position - eye(), Tuning.network_reroute_shot, 12.0)
					if shot != null:
						shot.set_meta(Sniper.SNIPE, true)
					shots += 1
					start_hop()
		Hop.HOP:
			var step := Tuning.network_reroute_hop * delta
			while step > 0.0 and not _path.is_empty():
				var d := global_position.distance_to(_path[0])
				if d <= step:
					global_position = _path.pop_front()
					step -= d
				else:
					global_position = global_position.move_toward(_path[0], step)
					step = 0.0
			if _path.is_empty():
				hop = Hop.REST
				_left = Tuning.network_reroute_rest
		Hop.REST:
			_left -= delta
			if _left <= 0.0:
				hop = Hop.AIM
	visual.telegraph = 1.0 if hop == Hop.AIM and charge >= need() * 0.66 else 0.0
	visual.rim = 0.0
	return true


## What SniperMarks draws: its lime sight line and charge bar while it aims (solid near the shot).
func sniper_marks() -> Array[Dictionary]:
	var p := body()
	if hop != Hop.AIM or p == null or charge <= 0.0:
		return []
	var u := charge / maxf(need(), 0.001)
	var to := Sniper.ray_end(self, eye(), p.global_position - eye(), Tuning.network_reroute_range)
	return [{"kind": "ray", "from": eye(), "to": to, "ramp": "lime", "u": u, "solid": u >= 0.66},
		{"kind": "bar", "at": global_position + Vector2(0, -42), "u": u, "ramp": "lime"}]


func card_tells() -> Array[Dictionary]:
	var p := body()
	if hop != Hop.AIM or p == null or charge < need() * 0.5:
		return []
	return [{"kind": "lane", "from": eye(), "to": p.global_position}]
