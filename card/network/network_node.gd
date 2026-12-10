class_name DdosNode
extends NetworkFoe
## M111b one of DDOS.EXE's four wall NODES (`node`; v21 stages_design.md 4, phase 1): a switch box
## at its post with one lamp in its attack's colour, Tuning.network_node_hp HP and a small bar.
## The core is shielded while one lives (DdosBoss); dead, it takes a quarter of the core's way to
## FLOOD with it (DdosBoss.node_down). It never moves and never bites. Every
## Tuning.network_node_every seconds (staggered by its slot) it tells for network_node_tell
## (x kernel_tell, frame 2), then sends its one attack, each a thing the stage's commons do:
##   "ping": a packet runs a PING's path (NetworkPing.plan_path, network_node_bounces bounces)
##     out and back; the dashed echo line shows it from the tell on. One hit a leg.
##   "bots": it holds network_node_bots of a BOTNET's bots (NetworkBot: the hunters); a dead one
##     is back on its next beat (a SPOT shows where while it tells).
##   "wall": it holds one FIREWALL (its front stops shots), back on the next beat when it died.
##   "lag": it marks the player's ghost (where the player stood network_lagspike_lag ago) when
##     the tell starts; then network_lagspike_rings hollow rings fly there.
## What it holds dies with it, drops nothing and counts in no tally. Fixed cycles on the player's
## own position: no draws beyond the walker's own spawn draw.

const IDS: Array[String] = ["ping", "bots", "wall", "lag"]
const LAMP := {"ping": "cyan", "bots": "orange", "wall": "brick", "lag": "bone"}
const NAME := {"ping": "PING", "bots": "BOTS", "wall": "WALL", "lag": "LAG"}

var boss: Node = null                  ## the core it shields (a spawn param)
var attack := "ping"                   ## which attack it sends (a spawn param)
var slot := 0                          ## its post (0..3)
var kit_ground := 36.0
var kit_bar := true
var telling := false
var attacks := 0                       ## attacks sent (tests)
var held: Array[Node] = []             ## "bots", "wall": what it holds, alive
var made := 0                          ## things it made (tests)
var path: Array[Vector2] = []          ## "ping": the pulse's path (from the tell on)
var pulse := Vector2.INF              ## ...where the pulse is (INF: none)
var pulse_hits := 0
var mark := Vector2.INF                ## "lag": the marked ghost (INF: none)
var rings := 0                         ## "lag": rings fired (tests)
var _next := 0.0
var _left := 0.0
var _leg := 0
var _back := false
var _hit := false
var _rings_left := 0
var _ring_gap := 0.0
var _flip := false
var _trail: Array[Vector2] = []


func _init() -> void:
	super()
	heap_kind = "node"
	card_no_bits = true
	card_plain = true
	floats = true


func _ready() -> void:
	card_look = "node_" + attack
	super()
	_next = Tuning.network_node_every * (0.25 + 0.2 * slot)
	health.died.connect(func(_info: DamageInfo) -> void:
		if is_instance_valid(boss) and boss.has_method(&"node_down"):
			boss.call(&"node_down", self))


func tell_len() -> float:
	return ktell(Tuning.network_node_tell)


func alive_held() -> int:
	held = held.filter(func(t: Variant) -> bool: return is_instance_valid(t) and not t.is_queued_for_deletion())
	return held.size()


## How many things it holds when all are alive.
func want() -> int:
	return Tuning.network_node_bots if attack == "bots" else (1 if attack == "wall" else 0)


## Where the `i`th thing it holds comes in: a step into the room from its post.
func spot(i: int) -> Vector2:
	var into := (StageRoom.floor_rect().get_center() - global_position).normalized()
	return inside(global_position + into.rotated((i - (want() - 1) / 2.0) * 0.7) * 2.2 * Tuning.TILE, 40.0)


func _attack_step(delta: float, to_player: Vector2, _distance: float) -> bool:
	mover.wish = Vector2.ZERO
	velocity = Vector2.ZERO
	visual.rim = 0.0
	var p := body()
	if attack == "lag" and p != null:
		_trail.append(p.global_position)
		var keep := maxi(1, ceili(Tuning.network_lagspike_lag * Engine.physics_ticks_per_second))
		while _trail.size() > keep:
			_trail.pop_front()
	_fly(delta)
	_stream(delta)
	if telling:
		_left -= delta
		visual.telegraph = clampf(1.0 - _left / maxf(tell_len(), 0.001), 0.05, 1.0)
		if _left <= 0.0:
			telling = false
			visual.telegraph = 0.0
			attacks += 1
			_send()
		return true
	_next -= delta
	if _next <= 0.0 and to_player != Vector2.ZERO and _ready_to_tell():
		_next = Tuning.network_node_every * RunState.rules.enemy_cooldown_mult
		telling = true
		_left = tell_len()
		visual.telegraph = 0.05   # frame 2 from the tell's first tick
		match attack:
			"ping":
				path = NetworkPing.plan_path(get_world_2d().direct_space_state, [get_rid()], global_position, to_player,
					Tuning.network_node_bounces, 12.0)
			"lag":
				mark = _trail[0] if not _trail.is_empty() else global_position + to_player
				_flip = p != null and p.global_position.x < mark.x
	return true


## Nothing new while the last one still runs (the pulse flies, the rings leave, all it holds lives).
func _ready_to_tell() -> bool:
	match attack:
		"ping":
			return pulse == Vector2.INF
		"lag":
			return _rings_left <= 0
	return alive_held() < want()


func _send() -> void:
	match attack:
		"ping":
			if path.size() < 2:
				path.clear()
				return
			pulse = path[0]
			_leg = 1
			_back = false
			_hit = false
		"bots":
			for i in want() - alive_held():
				_make("bot", spot(made), {&"master": self, &"leash": Tuning.network_node_leash})
		"wall":
			if alive_held() < 1:
				_make("firewall", spot(0), {&"hp_mult": Tuning.network_node_wall_hp, &"card_no_bits": true, &"card_plain": true})
		"lag":
			_rings_left = Tuning.network_lagspike_rings
			_ring_gap = 0.0


func _make(id: String, at: Vector2, params: Dictionary) -> void:
	var t := NetworkFoes.spawn(id, at, params)
	if t != null:
		held.append(t)
		made += 1


## "ping": the pulse on its path, out then back.
func _fly(delta: float) -> void:
	if pulse == Vector2.INF:
		return
	var move := Tuning.network_ping_fly * delta
	while move > 0.0 and pulse != Vector2.INF:
		var to := path[_leg]
		var d := pulse.distance_to(to)
		if d > move:
			pulse = pulse.move_toward(to, move)
			move = 0.0
			break
		pulse = to
		move -= d
		_hit = false   # a new leg may hit again
		if not _back and _leg >= path.size() - 1:
			_back = true
		_leg += -1 if _back else 1
		if _leg < 0:
			pulse = Vector2.INF
			path.clear()
	if pulse != Vector2.INF and not _hit and hit_player(pulse, 24.0, &"charge"):
		_hit = true
		pulse_hits += 1


## "lag": the rings leave one by one for the mark.
func _stream(delta: float) -> void:
	if _rings_left <= 0:
		return
	_ring_gap -= delta
	while _ring_gap <= 0.0 and _rings_left > 0:
		_ring_gap += maxf(Tuning.network_lagspike_gap, 0.01)
		_rings_left -= 1
		rings += 1
		ring(mark - global_position, Tuning.network_lagspike_shot, half_width * 0.5)
	if _rings_left <= 0:
		mark = Vector2.INF


## What it holds dies with it (no bits, no kill credit).
func _on_died(info: DamageInfo) -> void:
	for t in held.duplicate():
		if not is_instance_valid(t) or t.is_queued_for_deletion():
			continue
		var h := Component.find(t, Health) as Health
		if h != null and not h.dead:
			h.kill(DamageInfo.make(999.0, &"chain", &"enemy", (t as Node2D).global_position))
	held.clear()
	pulse = Vector2.INF
	mark = Vector2.INF
	super(info)


## The points the pulse still has to fly through (the echo line).
func ahead() -> Array[Vector2]:
	if path.size() < 2:
		return []
	if pulse == Vector2.INF:
		return path.duplicate() if telling else ([] as Array[Vector2])
	var out: Array[Vector2] = [pulse]
	if _back:
		for i in range(_leg, -1, -1):
			out.append(path[i])
	else:
		out.append_array(path.slice(_leg))
	return out


func heap_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if mark != Vector2.INF:
		out.append({"kind": "cross", "at": mark, "u": 1.0})
	if telling and want() > 0:
		for i in want() - alive_held():
			out.append({"kind": "spot", "at": spot(made + i) if attack == "bots" else spot(0)})
	return out


func network_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var pts := ahead()
	if pts.size() >= 2:
		out.append({"kind": "echo", "points": pts, "u": visual.telegraph if telling else 1.0})
	if pulse != Vector2.INF:
		out.append({"kind": "packet", "at": pulse})
	if mark != Vector2.INF:
		out.append({"kind": "ghost", "at": mark, "flip": _flip})
	return out


func card_tells() -> Array[Dictionary]:
	var out := super()
	var pts := ahead()
	for i in range(1, pts.size()):
		out.append({"kind": "lane", "from": pts[i - 1], "to": pts[i]})
	return out


## For RasterMarks (over the bodies): its attack's name under it.
func raster_marks() -> Array[Dictionary]:
	return [{"kind": "plate", "text": String(NAME.get(attack, "")), "at": global_position + Vector2(0, kit_ground + 21.0), "dim": false, "red": telling}]
