class_name PsuArcs
extends Node2D
## M159c ARC (mockup v60, owner 2026-12-18): POWER SUPPLY's hazard. Each normal room of a POWER
## SUPPLY stage stands Tuning.psu_arc_pairs pairs of capacitors on its floor (where follows from the
## room's salt: no draws). While the room's fight lasts each pair cycles: calm for
## Tuning.psu_arc_every, then it charges for psu_arc_tell (both tops lit, a dashed cyan line between
## them), then an arc snaps along that line for psu_arc_snap: the player on it takes
## psu_arc_damage, an enemy on it psu_arc_foe (once each an arc). The pairs run half a cycle apart.
## A capacitor is a small wall (bodies and shots stop on it); one shot (or a blast) bursts it, and a
## pair with a burst capacitor never arcs again. Burst capacitors stay burst for the stage.
## The game makes one for a POWER SUPPLY stage (CardGame._swap_in), shows it each room (enter),
## stops it with the fight (stop) and passes it the walls a shot stopped on (on_wall_hit).

enum Arc { CALM, CHARGE, SNAP }
const PX := 3.0
const BODY := Vector2(10.0, 12.0) * PX     ## a capacitor's body, world px (its top is the arc's end)
const REACH := 8.0                         ## world px round a body a shot's stop still counts

var game: CardGame
var room_index := -1
var caps: Array[Vector2] = []              ## the shown room's capacitors (their foot, world px), in pairs
var burst := {}                            ## room index -> {capacitor index: true}
var active := false
var state: Array[Arc] = []                 ## per pair
var left: Array[float] = []                ## per pair: seconds left in its state
var _hit: Array[Dictionary] = []           ## per pair: who this arc hurt (instance key -> true)
var arcs := 0                              ## arcs snapped (tests)
var hurt := 0                              ## bodies an arc hurt (tests)
var _bodies: Array[StaticBody2D] = []
## M163: pair -> RunState.game_time until which a SURGE is plugged into it (its calm time runs
## Tuning.psu_surge_mult times as fast). The SURGE renews it each tick.
var plugged := {}


func _ready() -> void:
	z_index = -3
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group(&"psu_arcs")


## The capacitors of a room (feet, world px), in pairs: [a0, b0, a1, b1, ...]. A pair spans 5-8
## tiles across or 4-6 down, its two ends on free floor off the lanes, its line clear of blocks.
static func place(r: StageRoom) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if r.kind != StageRoom.NORMAL and r.kind != StageRoom.ELITE:   # M162: THE BREAKER's room has them too
		return out
	var walls: Array[Rect2] = []
	for q: Array in r.blocks:
		walls.append(Rect2(int(q[0]) - 1, int(q[1]) - 1, int(q[2]) + 2, int(q[3]) + 2))
	for i in r.props.size():
		var pr := r.prop_rect(i)
		walls.append(Rect2((pr.position / Tuning.TILE).floor() - Vector2.ONE, (pr.size / Tuning.TILE).ceil() + Vector2(2, 2)))
	var lc := StageGen.lane_cols()
	var lr := StageGen.lane_rows()
	var cands: Array = []
	for y in range(4, StageRoom.rows - 3):
		for x in range(3, StageRoom.cols - 3):
			if (x >= lc.x and x < lc.y) or (y >= lr.x and y < lr.y):
				continue
			if x >= StageRoom.cols - 9 and y < 6:
				continue   # under the minimap
			var free := true
			for w in walls:
				if w.has_point(Vector2(x, y) + Vector2(0.5, 0.5)):
					free = false
					break
			if free:
				cands.append(Vector2i(x, y))
	var used: Array[Vector2i] = []
	for k in 40:
		if out.size() >= 2 * Tuning.psu_arc_pairs or cands.is_empty():
			break
		var h := KitArt.hash3(r.salt, k, 547)
		var a: Vector2i = cands[h % cands.size()]
		var across := (h >> 9) % 2 == 0
		var span := 5 + (h >> 11) % 4 if across else 4 + (h >> 11) % 3
		var b := a + (Vector2i(span, 0) if across else Vector2i(0, span))
		if not b in cands:
			continue
		var clear := true
		for u in used:
			if Vector2(u - a).length() < 3.0 or Vector2(u - b).length() < 3.0:
				clear = false
		for q: Array in r.blocks:
			var br := Rect2(int(q[0]), int(q[1]), int(q[2]), int(q[3]))
			if _crosses(br, Vector2(a) + Vector2(0.5, 0.5), Vector2(b) + Vector2(0.5, 0.5)):
				clear = false
		if not clear:
			continue
		used.append(a)
		used.append(b)
		out.append((Vector2(a) + Vector2(0.5, 0.8)) * Tuning.TILE)
		out.append((Vector2(b) + Vector2(0.5, 0.8)) * Tuning.TILE)
	return out


static func _crosses(r: Rect2, a: Vector2, b: Vector2) -> bool:
	for i in 21:
		if r.has_point(a.lerp(b, i / 20.0)):
			return true
	return false


## The arc's ends for capacitor `i` (its top, world px).
func top(i: int) -> Vector2:
	return caps[i] - Vector2(0, BODY.y - 2.0 * PX)


func pairs() -> int:
	return caps.size() / 2


func is_burst(i: int) -> bool:
	return (burst.get(room_index, {}) as Dictionary).has(i)


func pair_live(p: int) -> bool:
	return not is_burst(2 * p) and not is_burst(2 * p + 1)


## Room `r` is shown: its capacitors stand; its fight (a normal room not cleared) runs the arcs.
func enter(r: StageRoom) -> void:
	for b in _bodies:
		if is_instance_valid(b):
			b.queue_free()
	_bodies.clear()
	room_index = r.index
	caps = place(r)
	state.clear()
	left.clear()
	_hit.clear()
	for p in pairs():
		state.append(Arc.CALM)
		left.append(Tuning.psu_arc_lead + p * (Tuning.psu_arc_every + Tuning.psu_arc_tell) * 0.5)
		_hit.append({})
	for i in caps.size():
		if not is_burst(i):
			_add_body(i)
	active = not r.cleared and (r.kind == StageRoom.NORMAL or r.kind == StageRoom.ELITE)
	queue_redraw()


## M162: THE BREAKER's lever: every live pair that is calm starts charging now. The pairs charged.
func charge_all() -> int:
	var n := 0
	if not active:
		return n
	for p in state.size():
		if pair_live(p) and state[p] == Arc.CALM:
			state[p] = Arc.CHARGE
			left[p] = Tuning.psu_arc_tell
			n += 1
	return n


## M162: live pairs that are calm (what the lever would charge).
func calm_pairs() -> int:
	var n := 0
	for p in state.size():
		if active and pair_live(p) and state[p] == Arc.CALM:
			n += 1
	return n


func stop() -> void:
	active = false
	for p in state.size():
		state[p] = Arc.CALM
	queue_redraw()


func _add_body(i: int) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = Tuning.LAYER_WORLD
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = BODY
	shape.shape = rect
	body.position = caps[i] - Vector2(0, BODY.y / 2.0)
	body.add_child(shape)
	body.set_meta(&"psu_cap", i)
	add_child(body)
	_bodies.append(body)


## A shot stopped on a wall at `pos`: a player's shot (or `any`) bursts the capacitor there.
func on_wall_hit(pos: Vector2, player_shot: bool) -> bool:
	if not player_shot:
		return false
	for i in caps.size():
		if not is_burst(i) and Rect2(caps[i] - Vector2(BODY.x / 2.0, BODY.y), BODY).grow(REACH).has_point(pos):
			burst_cap(i)
			return true
	return false


## A blast at `pos` of `radius` bursts every capacitor in it.
func on_blast(pos: Vector2, radius: float) -> void:
	for i in caps.size():
		if not is_burst(i) and caps[i].distance_to(pos) <= radius + REACH:
			burst_cap(i)


func burst_cap(i: int) -> void:
	var d: Dictionary = burst.get(room_index, {})
	d[i] = true
	burst[room_index] = d
	for b in _bodies:
		if is_instance_valid(b) and int(b.get_meta(&"psu_cap", -1)) == i:
			b.queue_free()
	var p := i / 2
	if p < state.size():
		state[p] = Arc.CALM
	if game != null and game.sound != null:
		game.sound.play(&"prop_break")
	if game != null:
		KitFx.play(game.world, "fx_spark", caps[i] - Vector2(0, BODY.y * 0.6), 20.0)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if not active or game == null or _held():
		return
	for p in state.size():
		if not pair_live(p):
			continue
		left[p] -= delta * (Tuning.psu_surge_mult if state[p] == Arc.CALM and is_plugged(p) else 1.0)
		if left[p] > 0.0:
			if state[p] == Arc.SNAP:
				_zap(p)
			continue
		match state[p]:
			Arc.CALM:
				state[p] = Arc.CHARGE
				left[p] = Tuning.psu_arc_tell
			Arc.CHARGE:
				state[p] = Arc.SNAP
				left[p] = Tuning.psu_arc_snap
				_hit[p] = {}
				arcs += 1
				if game.sound != null:
					game.sound.play(&"gun_laser", 0.04, 0.55)
				_zap(p)
			Arc.SNAP:
				state[p] = Arc.CALM
				left[p] = Tuning.psu_arc_every


## M163: true while a SURGE is plugged into pair `p`.
func is_plugged(p: int) -> bool:
	return float(plugged.get(p, 0.0)) > RunState.game_time


## M163: the live capacitor nearest `at` (-1: none).
func nearest_cap(at: Vector2) -> int:
	var best := -1
	for i in caps.size():
		if not is_burst(i) and pair_live(i / 2) and (best < 0 or caps[i].distance_squared_to(at) < caps[best].distance_squared_to(at)):
			best = i
	return best


func _held() -> bool:
	if game.card == null:
		return false
	var slow := game.card.module("slow_motion")
	return slow != null and not (slow.call(&"frozen") as Array).is_empty()


## What stands on pair `p`'s arc takes its hit (once an arc).
func _zap(p: int) -> void:
	var a := top(2 * p)
	var b := top(2 * p + 1)
	var bodies: Array[Node] = get_tree().get_nodes_in_group(&"enemy")
	if is_instance_valid(game.player):
		bodies.append(game.player)
	for n in bodies:
		var body := n as Node2D
		if body == null or body.is_queued_for_deletion() or body.get(&"psu_immune") == true:   # M162: THE BREAKER
			continue
		var key := str(body.get_path())
		if _hit[p].has(key):
			continue
		var feet := body.global_position
		var near := Geometry2D.get_closest_point_to_segment(feet, a, b)
		if near.distance_to(feet) > Tuning.psu_arc_width:
			continue
		_hit[p][key] = true
		var hp := Component.find(body, Health) as Health
		if hp == null:
			continue
		var is_player := body == game.player
		var info := DamageInfo.make(Tuning.psu_arc_damage if is_player else Tuning.psu_arc_foe, &"slam", &"enemy" if is_player else &"player", near)
		if hp.take(info):
			hurt += 1


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var calm := SaveGame.reduce_flashing()
	var now := Time.get_ticks_msec()
	for p in pairs():
		var s: Arc = state[p] if p < state.size() else Arc.CALM
		var live := pair_live(p) and active
		if live and s == Arc.CHARGE:
			var a := top(2 * p)
			var b := top(2 * p + 1)
			# The tell: a dashed cyan line, its dashes creeping from both ends (steady under reduce_flashing).
			var n := int(a.distance_to(b) / (2.0 * PX))
			var walk := 0 if calm else int(now / 120.0) % 3
			for k in n:
				if (k + walk) % 3 != 2:
					var u := float(k) / float(n)
					var at := (a.lerp(b, u) / PX).floor() * PX
					draw_rect(Rect2(at - Vector2(0, PX), Vector2(PX, 3.0 * PX)), KitArt.alpha(KitArt.c("cyan", 1), 0.5))
					draw_rect(Rect2(at, Vector2(PX, PX)), KitArt.c("cyan", 3))
		elif live and s == Arc.SNAP:
			var a := top(2 * p)
			var b := top(2 * p + 1)
			var pts := KitPsu.arc_points(a, b, 0 if calm else int(now / 50.0), 3.0 * PX)
			draw_polyline(pts, KitArt.alpha(KitArt.c("cyan", 2), 0.6), 3.0 * PX)
			draw_polyline(pts, KitArt.WHITE, PX)
	for i in caps.size():
		var p := i / 2
		var lit := active and pair_live(p) and p < state.size() and state[p] != Arc.CALM
		var bst := is_burst(i)
		var tex := KitArt.tex_of("psu_cap|%d|%d" % [int(lit), int(bst)], func() -> KitBuf: return KitPsu.capacitor(lit, bst))
		draw_texture_rect(tex, Rect2(caps[i] - Vector2(6.0, 15.0) * PX, tex.get_size() * PX), false)
