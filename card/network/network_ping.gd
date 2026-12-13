class_name NetworkPing
extends NetworkFoe
## M111a PING (`ping`; v21 stages_design.md 4): a shot with HP. It is the shot: a cyan ball that
## rests, aims at the player (Tuning.network_ping_tell x kernel_tell: a dashed red echo line shows
## the whole path, network_ping_bounces wall bounces long), flies it at network_ping_fly, then
## flies the same path back to where it started and rests network_ping_rest. It hurts what it
## touches on the way (the player, once a leg). Tuning.network_ping_hp HP exactly (CardFoes gives
## it no stage ramp). The path is planned once, at the aim, by rays against the room: no draws.

enum Fly { REST, TELL, OUT, BACK }

var fly: Fly = Fly.REST
var path: Array[Vector2] = []        ## the planned path: where it stands, then each wall hit
var flights := 0                     ## paths flown out (tests)
var returns := 0                     ## paths flown back to the start (tests)
var _left := 0.0
var _leg := 0                        ## the path point it flies to
var _hit := false


func _init() -> void:
	super()
	heap_kind = "ping"
	card_look = "ping"


func _ready() -> void:
	super()
	_left = Tuning.network_ping_first


## The path from `from` along `dir`: `bounces` wall hits, each a mirror bounce (the body's half
## width off the wall; never past the floor).
func plan(from: Vector2, dir: Vector2, bounces: int) -> Array[Vector2]:
	if not is_inside_tree():
		return [from]
	return plan_path(get_world_2d().direct_space_state, [get_rid()], from, dir, bounces, half_width)


## M111b: the same path for any body of half width `half` (DDOS.EXE's PING node sends a packet
## along it): rays in `space`, never against the bodies in `skip`.
static func plan_path(space: PhysicsDirectSpaceState2D, skip: Array[RID], from: Vector2, dir: Vector2, bounces: int, half: float) -> Array[Vector2]:
	var out: Array[Vector2] = [from]
	var at := from
	var d := dir.normalized()
	if d == Vector2.ZERO or space == null:
		return out
	var pad := half + 3.0
	for i in bounces:
		var q := PhysicsRayQueryParameters2D.create(at, at + d * 4000.0, Tuning.LAYER_WORLD)
		q.exclude = skip
		var hit := space.intersect_ray(q)
		var p := floor_exit(at, d)
		var n := Vector2.ZERO
		if not hit.is_empty() and at.distance_to(hit["position"]) < at.distance_to(p) + pad:
			p = (hit["position"] as Vector2) - d * pad
			n = hit["normal"]
		else:
			p -= d * pad
			var fr := StageRoom.floor_rect()
			var e := p + d * (pad + 8.0)
			n = Vector2(1 if e.x <= fr.position.x + 8.0 else (-1 if e.x >= fr.end.x - 8.0 else 0),
				1 if e.y <= fr.position.y + 8.0 else (-1 if e.y >= fr.end.y - 8.0 else 0))
		if at.distance_to(p) < 4.0 and i > 0:
			break
		p = inside(p, half)
		out.append(p)
		at = p
		if n == Vector2.ZERO:
			d = -d
		elif n.x != 0.0 and n.y != 0.0 and absf(n.x) == absf(n.y):
			d = -d   # a corner: straight back
		else:
			d = d.bounce(n.normalized())
	return out


## Where the ray from `from` along `d` leaves the floor.
static func floor_exit(from: Vector2, d: Vector2) -> Vector2:
	var r := StageRoom.floor_rect()
	var t := 4000.0
	if d.x > 0.001:
		t = minf(t, (r.end.x - from.x) / d.x)
	elif d.x < -0.001:
		t = minf(t, (r.position.x - from.x) / d.x)
	if d.y > 0.001:
		t = minf(t, (r.end.y - from.y) / d.y)
	elif d.y < -0.001:
		t = minf(t, (r.position.y - from.y) / d.y)
	return from + d * maxf(0.0, t)


## The points it still has to fly through, from where it is (the echo line).
func ahead() -> Array[Vector2]:
	var out: Array[Vector2] = [global_position]
	match fly:
		Fly.TELL:
			out.append_array(path.slice(1))
		Fly.OUT:
			out.append_array(path.slice(_leg))
		Fly.BACK:
			for i in range(_leg, -1, -1):
				out.append(path[i])
		_:
			return []
	return out


func _attack_step(delta: float, to_player: Vector2, distance: float) -> bool:
	mover.wish = Vector2.ZERO
	velocity = Vector2.ZERO
	visual.rim = 0.0
	_left -= delta
	match fly:
		Fly.REST:
			if _left <= 0.0 and distance > 1.0:
				path = plan(global_position, to_player, Tuning.network_ping_bounces)
				if path.size() < 2:
					_left = 0.3
				else:
					fly = Fly.TELL
					_left = ktell(Tuning.network_ping_tell)
		Fly.TELL:
			visual.telegraph = clampf(1.0 - _left / maxf(ktell(Tuning.network_ping_tell), 0.001), 0.05, 1.0)
			if _left <= 0.0:
				visual.telegraph = 0.0
				fly = Fly.OUT
				flights += 1
				_leg = 1
				_hit = false
		Fly.OUT:
			if _advance(delta, 1):
				fly = Fly.BACK
				_leg = path.size() - 2
				_hit = false
		Fly.BACK:
			if _advance(delta, -1):
				fly = Fly.REST
				returns += 1
				path.clear()
				_left = Tuning.network_ping_rest * RunState.rules.enemy_cooldown_mult * CardFoes.ranged_cd()   # M120
	return true


## Flies along the path toward point `_leg`, then the next (`step` +1 out, -1 back). True at the
## path's end.
func _advance(delta: float, step: int) -> bool:
	var move := Tuning.network_ping_fly * delta
	while move > 0.0:
		if _leg < 0 or _leg >= path.size():
			return true
		var to := path[_leg]
		var d := global_position.distance_to(to)
		if d > move:
			global_position = global_position.move_toward(to, move)
			move = 0.0
		else:
			global_position = to
			move -= d
			_leg += step
			_hit = false   # a new leg may hit again
	if not _hit and hit_player(global_position, contact_reach(), &"charge"):
		_hit = true
	return _leg < 0 or _leg >= path.size()


func network_marks() -> Array[Dictionary]:
	var pts := ahead()
	if pts.size() < 2:
		return []
	return [{"kind": "echo", "points": pts, "u": visual.telegraph if fly == Fly.TELL else 1.0}]


func card_tells() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var pts := ahead()
	for i in range(1, pts.size()):
		out.append({"kind": "lane", "from": pts[i - 1], "to": pts[i]})
	return out


## LagEvent: in flight it hits the player's ghost as a shot does.
func lag_hits() -> bool:
	return fly == Fly.OUT or fly == Fly.BACK
