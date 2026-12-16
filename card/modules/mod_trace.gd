extends CardModule
## TRACE (MOVE, M131; owner picks 2026-12-14, FUTURE_MODULES "New modules"). The verb: encircle.
## The card's dash, whatever it is, lays a copper trace on the floor along its path (the classic
## dash and the Katana's ride Mover.is_dashing; Grapple's zip to a wall rides the hook's "zip"
## phase; a Teleport blink lays its whole straight line at once: M132.2, the module's own behaviour,
## the pair JUMPER is gone). It does not take the dash's place. The trace is a set of chains (polylines sampled every
## Tuning.card_trace_step px); a new lay that starts within card_trace_join of a live chain's end
## carries that chain on (a straight piece from its end to the player), else it starts its own. A
## chain lives card_trace_life seconds after the last piece was laid on it (1.0: card_trace_life_one).
## A LOOP closes when a new piece crosses an older piece of its chain (not its neighbour), or ends
## within card_trace_meet of one; the polygon between is the loop (card_trace_min_area at least).
## Every enemy inside it is ZAPPED (card_trace_zap_damage, all of them at every state since M132.2;
## from 1.0 each is stunned card_trace_stun_s). M135.1 (owner 2026-12-15): the closed circuit leaves
## the chain and stays lit card_trace_circuit_s (no live wire, it never joins or closes anything);
## all the chain's other copper goes at once, so every copper line left on the floor can close a loop.
## M132.2 (owner 2026-12-14, after playing it): LIVE WIRE, every state: an enemy touching a live piece
## (its middle within card_trace_wire_touch of it, or its step this tick crossing it) takes
## card_trace_wire_damage, once every card_trace_wire_gap seconds an enemy; never an ally, never the
## player. Loops are easier: the meet distance is 2 tiles (the oldest piece the end comes that near
## wins: the biggest loop), the closing straight piece is part of the polygon, a chain lives 4 s (5).
## M132.5 (owner 2026-12-15): HOLD TO DRAW at every state: holding the dash key lays the trace while
## walking (the press still dashes: the dash then the walk lay one chain). No new key: SHIFT / right
## click / the left trigger. With Slow motion on the card (it owns the dash key) the same held key
## slows time AND lays the trace (M132.4 and before: below OVERCLOCKED only the Mover's dash laid it,
## and Slow motion takes the dash's place, so nothing was ever laid). OVERCLOCKED: it draws whenever
## the player moves, no key needed (standing still ends the lay; moving on carries the chain on).
## 1.0's stun and the evolved fence as before.
## EVOLVED (Evolve overclocked right above it): a closed loop stays card_trace_fence_s as a live
## fence; an enemy crossing it (in or out) is zapped (card_trace_fence_damage, stunned from 1.0),
## once every card_trace_fence_gap seconds per enemy and fence.
## STRATEGY MODE (turn fights): the turn's MOVE and DASH lay a straight trace on their line
## (CardStrategy.move_to calls turn_lay); a loop closes and zaps at once, on your turn.
## Ejected: every trace, loop and fence goes; the stunned wake.
## M132.5: its legendary SHORT CIRCUIT (Trace + Trainer + Grapple: a loop captured what was inside,
## the hook's line was trace) is parked (owner 2026-12-15: it could not really be procced;
## FUTURE_MODULES). No pair today.
## Draws no RNG; reads the tree's order only.

const SOURCE := &"card:trace"

## Chains: {pts: Array[Vector2], last: game seconds a piece was last laid, cut: the first point a
## loop may use, live: being laid now}.
var chains: Array = []
var loops: Array = []         ## recent loops for TraceFx: {poly, at (real s), n}
var fences: Array = []        ## evolved: {poly, until (game s), side {enemy: inside}, hit {enemy: game s}}
var closed := 0               ## loops closed
var zapped := 0               ## enemies zapped (fences too)
var stunned_n := 0            ## enemies stunned
var fence_zaps := 0           ## evolved: crossings zapped
var jumps := 0                ## blink lines laid (Teleport's blink; M131's JUMPER, the default since M132.2)
var wire_hits := 0            ## LIVE WIRE: hits a live trace dealt
var last_zap: Array = []      ## the enemies the last loop zapped (tests)
var held := false             ## a test or a tool holds the draw key; play reads the dash action
var fx: Node2D
var _cur := -1                ## the chain being laid (-1: none)
var _blinks := -1             ## Teleport's `used` seen last tick
var _was := Vector2.INF       ## M132.5: where the player stood last tick (OVERCLOCKED draws while it moves)
var _stunned := {}            ## enemy -> game seconds its stun ends
var _zap_until := -1.0        ## real seconds the widget shows the zap until
var _wire_until := -1.0       ## real seconds the widget shows a wire hit until
var _wire_next := {}          ## LIVE WIRE: enemy -> game seconds it can be hit again
var _wire_prev := {}          ## LIVE WIRE: enemy -> where it stood last tick


func on_slot() -> void:
	_blinks = _teleports()
	_show_fx()


func on_eject() -> void:
	clear()
	_unstun_all()
	if is_instance_valid(fx):
		fx.queue_free()
	fx = null


func on_room_entered(_room: StageRoom) -> void:
	clear()
	_unstun_all()
	_show_fx()


## Every trace, loop and fence goes.
func clear() -> void:
	chains = []
	loops = []
	fences = []
	_wire_next = {}
	_wire_prev = {}
	_cur = -1
	_was = Vector2.INF


func _show_fx() -> void:
	if is_instance_valid(fx) or not is_instance_valid(game.world):
		return
	fx = TraceFx.new()
	fx.name = "TraceFx"
	fx.set(&"trace", self)
	game.world.add_child(fx)


func life() -> float:
	return Tuning.card_trace_life_one if state >= ONE else Tuning.card_trace_life


## The number of points laid now, every chain (tests).
func points() -> int:
	var n := 0
	for c: Dictionary in chains:
		n += (c["pts"] as Array).size()
	return n


func stunned(foe: Node) -> bool:
	return _stunned.has(foe)


func tick(_delta: float) -> void:
	if not is_instance_valid(game.player) or game.terminal.is_open:
		return
	var now := RunState.game_time
	_tick_stuns()
	_expire(now)
	_blink(now)
	var me: Vector2 = game.player.global_position
	var moved := _was != Vector2.INF and me.distance_to(_was) > 0.5
	_was = me
	if _laying(moved):
		if _cur < 0:
			_start(me, now)
		else:
			var c: Dictionary = chains[_cur]
			var pts: Array = c["pts"]
			if me.distance_to(pts[-1]) >= Tuning.card_trace_step:
				_lay(c, me, now)
	elif _cur >= 0:
		var c: Dictionary = chains[_cur]
		if me.distance_to((c["pts"] as Array)[-1]) >= 1.0:
			_lay(c, me, now)
		c["live"] = false
		_cur = -1
	_wire(now)
	if evolved():
		_fences(now)
	if is_instance_valid(fx):
		fx.queue_redraw()


## M132.5: the draw key (the dash action) is held now: a test's or a tool's `held`, or play's input.
## Whatever owns the key (the dash, Slow motion, the blink, the hook) still gets it.
func key_held() -> bool:
	return (held or Input.is_action_pressed(&"dash")) and not dash_eaten()   # M145.2: the beast's leap took the press


## The trace is laid now: the card's dash moves the player (the classic dash, the Katana's, Grapple's
## zip), or (M132.5, every state) the dash key is held, or, OVERCLOCKED, the player moved this tick.
func _laying(moved: bool) -> bool:
	if game.turn_fight():
		return false   # STRATEGY MODE: the turn's moves lay it (turn_lay)
	var mover := Component.find(game.player, Mover) as Mover
	if mover != null and mover.is_dashing():
		return true
	var g := game.card.module("grapple")
	if g != null:
		var h: Variant = g.get(&"hook")
		if is_instance_valid(h) and String((h as Node).get(&"phase")) == "zip":
			return true
	if key_held():
		return true
	return state >= OVERCLOCKED and moved


func _teleports() -> int:
	var t := game.card.module("teleport") if game != null and game.card != null else null
	return int(t.get(&"used")) if t != null else 0


## A blink happened since the last tick: it lays its whole line, a live wire at once (M132.2: the
## module's own behaviour whenever a Teleport blinks; `blink` marks the chain for TraceFx's flash).
func _blink(_now: float) -> void:
	var t := game.card.module("teleport")
	var used := int(t.get(&"used")) if t != null else 0
	if used == _blinks:
		return
	var grew := used > _blinks and _blinks >= 0
	_blinks = used
	if not grew:
		return
	var from: Vector2 = t.get(&"last_from")
	var to: Vector2 = t.get(&"last_to")
	if from.distance_to(to) < 1.0:
		return
	jumps += 1
	var c := lay_line(from, to)
	c["blink"] = RunState.real_time()


func _end_lay() -> void:
	if _cur >= 0:
		(chains[_cur] as Dictionary)["live"] = false
	_cur = -1


## A straight trace from `from` to `to` (a blink, a STRATEGY MODE move): it carries a chain on when
## `from` is near its end. Loops close at once. Returns the chain.
func lay_line(from: Vector2, to: Vector2) -> Dictionary:
	var now := RunState.game_time
	_end_lay()
	var c := _join(from, now)
	if c.is_empty():
		c = _new_chain(from, now)
	elif from.distance_to((c["pts"] as Array)[-1]) >= 1.0:
		_lay(c, from, now)
	_lay(c, to, now)
	c["live"] = false
	return c


## STRATEGY MODE: the turn's MOVE or DASH went `from` -> `to`.
func turn_lay(from: Vector2, to: Vector2) -> void:
	if game == null or slot < 0:
		return
	lay_line(from, to)
	if is_instance_valid(fx):
		fx.queue_redraw()


## A lay begins at `me`: it carries on the live chain whose end is within card_trace_join, else a
## new chain.
func _start(me: Vector2, now: float) -> void:
	var c := _join(me, now)
	if c.is_empty():
		c = _new_chain(me, now)
	elif me.distance_to((c["pts"] as Array)[-1]) >= 1.0:
		_lay(c, me, now)
	c["live"] = true
	_cur = _index(c)


## Chain `c`'s index (the same Dictionary, not an equal one; -1: gone).
func _index(c: Dictionary) -> int:
	for i in chains.size():
		if is_same(chains[i], c):
			return i
	return -1


## The chain whose end is nearest `at`, within card_trace_join ({} for none).
func _join(at: Vector2, _now: float) -> Dictionary:
	var best: Dictionary = {}
	var best_d := Tuning.card_trace_join
	for c: Dictionary in chains:
		var d := at.distance_to((c["pts"] as Array)[-1])
		if d <= best_d:
			best_d = d
			best = c
	return best


func _new_chain(at: Vector2, now: float) -> Dictionary:
	var c := {"pts": [at], "last": now, "cut": 0, "live": false}
	chains.append(c)
	while chains.size() > Tuning.card_trace_chains:
		chains.remove_at(0)
	_cur = -1
	return c


## One point on chain `c`; a loop it closes zaps.
func _lay(c: Dictionary, at: Vector2, now: float) -> void:
	var pts: Array = c["pts"]
	pts.append(at)
	c["last"] = now
	if pts.size() > Tuning.card_trace_max_pts:
		var drop := pts.size() - Tuning.card_trace_max_pts
		pts = pts.slice(drop)
		c["pts"] = pts
		c["cut"] = maxi(0, int(c["cut"]) - drop)
	var poly := close_of(pts, int(c["cut"]))
	if poly.is_empty():
		return
	# M135.1 (owner 2026-12-15: the old trace could not close again and confused the next circuit):
	# the closed circuit leaves the chain (it stays lit as a loop, card_trace_circuit_s) and the rest
	# of the chain's copper goes at once; the chain carries on from its last point only.
	c["pts"] = [at]
	c["cut"] = 0
	zap(poly)


## The chains whose last piece is older than the trace's life go.
func _expire(now: float) -> void:
	var keep: Array = []
	var cur: Dictionary = chains[_cur] if _cur >= 0 and _cur < chains.size() else {}
	for c: Dictionary in chains:
		if is_same(c, cur) or now - float(c["last"]) <= life():
			keep.append(c)
	chains = keep
	_cur = _index(cur) if not cur.is_empty() else -1
	var t := RunState.real_time()
	loops = loops.filter(func(l: Dictionary) -> bool: return t < float(l["until"]))
	fences = fences.filter(func(f: Dictionary) -> bool: return now < float(f["until"]))


## The loop the last point of `pts` closes (from point `cut` on): the polygon, or [] for none.
## First the last piece crossing an older one (not its neighbour), the newest such. Else (M132.2) its
## end within card_trace_meet of an older piece, the path between them at least 3 x card_trace_meet
## long (a straight dash can never meet itself: its path to a piece is as long as the gap): the
## OLDEST such piece (the chain's start region: the biggest loop); the straight piece from the end to
## the met point closes the polygon. card_trace_min_area at least.
static func close_of(pts: Array, cut := 0) -> PackedVector2Array:
	var j := pts.size() - 1
	if j - cut < 2:
		return PackedVector2Array()
	var a: Vector2 = pts[j - 1]
	var b: Vector2 = pts[j]
	var meet := Tuning.card_trace_meet
	var along := a.distance_to(b)   # the path from pts[k] to the end
	var met := PackedVector2Array()
	var k := j - 2
	while k > cut:
		var p: Vector2 = pts[k - 1]
		var q: Vector2 = pts[k]
		along += q.distance_to(pts[k + 1])
		var x: Variant = Geometry2D.segment_intersects_segment(a, b, p, q)
		if x != null:
			var poly := PackedVector2Array([x as Vector2])
			for i in range(k, j):
				poly.append(pts[i])
			if poly.size() >= 3 and absf(_area(poly)) >= Tuning.card_trace_min_area:
				return poly
		elif along >= meet * 3.0:
			var near := Geometry2D.get_closest_point_to_segment(b, p, q)
			if near.distance_to(b) <= meet:
				var poly := PackedVector2Array([near])
				for i in range(k, j + 1):
					poly.append(pts[i])
				if absf(_area(poly)) >= Tuning.card_trace_min_area:
					met = poly   # an older one may still follow: the oldest wins
		k -= 1
	return met


static func _length(pts: Array, i0: int, i1: int) -> float:
	var s := 0.0
	for i in range(i0 + 1, i1 + 1):
		s += (pts[i] as Vector2).distance_to(pts[i - 1])
	return s


static func _area(poly: PackedVector2Array) -> float:
	var s := 0.0
	for i in poly.size():
		var p := poly[i]
		var q := poly[(i + 1) % poly.size()]
		s += p.x * q.y - q.x * p.y
	return s * 0.5


## The enemies inside `poly`, the tree's order (allies and the dying left out).
func inside(poly: PackedVector2Array) -> Array[Node2D]:
	var out: Array[Node2D] = []
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		var foe := e as Node2D
		if foe == null or foe.is_queued_for_deletion() or not EnemyCommon.targetable(foe) or foe.has_meta(&"card_ally"):
			continue
		if Geometry2D.is_point_in_polygon(foe.global_position, poly):
			out.append(foe)
	return out


## A loop closed on `poly`: every enemy inside is zapped (M132.2; from 1.0 stunned). Returns how
## many were zapped.
func zap(poly: PackedVector2Array) -> int:
	closed += 1
	var list := inside(poly)
	var cap := list.size()
	last_zap = []
	for i in cap:
		_hit(list[i], Tuning.card_trace_zap_damage)
		last_zap.append(list[i])
	zapped += cap
	# M135.1: the lit circuit shows card_trace_circuit_s (evolved: the current's run only, then the
	# fence shows it for card_trace_fence_s).
	var lit_s := TraceFx.LOOP_S if evolved() else Tuning.card_trace_circuit_s
	loops.append({"poly": poly, "at": RunState.real_time(), "until": RunState.real_time() + lit_s, "n": cap})
	if evolved():
		var side := {}
		for e in game.get_tree().get_nodes_in_group(&"enemy"):
			if e is Node2D:
				side[e] = Geometry2D.is_point_in_polygon((e as Node2D).global_position, poly)
		fences.append({"poly": poly, "until": RunState.game_time + Tuning.card_trace_fence_s, "side": side, "hit": {}})
		evo_sign(_middle(poly))
	_zap_until = RunState.real_time() + 0.4
	if game.sound != null:
		game.sound.play(&"parry_hit", 0.0)
	return cap


static func _middle(poly: PackedVector2Array) -> Vector2:
	var s := Vector2.ZERO
	for p in poly:
		s += p
	return s / maxf(1.0, poly.size())


## One zap on `foe`: damage, and from 1.0 a stun (never a boss's).
func _hit(foe: Node2D, dmg: float) -> void:
	var h := Component.find(foe, Health) as Health
	if h != null and not h.dead:
		h.take(DamageInfo.make(dmg, &"blast", &"player", foe.global_position, SOURCE))
	if state >= ONE and is_instance_valid(foe) and not foe.is_queued_for_deletion() and foe.get(&"card_boss") != true:
		_stun(foe)
	if is_instance_valid(game.world) and not SaveGame.reduce_flashing() and is_instance_valid(foe):
		KitFx.ring(game.world, foe.global_position, 8, "cyan")


# --- the stun (the Parry's way: the enemy stops, stars over it) --------------------------------

func _stun(foe: Node) -> void:
	if foe.process_mode == Node.PROCESS_MODE_DISABLED and not _stunned.has(foe):
		return   # stopped by something else already
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	_stunned[foe] = RunState.game_time + Tuning.card_trace_stun_s
	stunned_n += 1
	var kit := foe.get_node_or_null(^"Kit") as KitActor
	if kit != null:
		kit.set(&"stunned", true)
		kit.queue_redraw()


func _tick_stuns() -> void:
	for foe: Variant in _stunned.keys():   # untyped: an enemy can be freed (killed) meanwhile
		if not is_instance_valid(foe):
			_stunned.erase(foe)
		elif RunState.game_time >= float(_stunned[foe]):
			_unstun(foe)


func _unstun(foe: Variant) -> void:
	_stunned.erase(foe)
	if is_instance_valid(foe):
		var n := foe as Node
		if n.process_mode == Node.PROCESS_MODE_DISABLED and not n.has_meta(&"card_transforming"):
			n.process_mode = Node.PROCESS_MODE_INHERIT
		var kit := n.get_node_or_null(^"Kit") as KitActor
		if kit != null:
			kit.set(&"stunned", false)


func _unstun_all() -> void:
	for foe: Variant in _stunned.keys():
		_unstun(foe)
	_stunned = {}


# --- M132.2: the live wire ---------------------------------------------------------------------

## Every live trace piece hurts an enemy that touches it (its middle within card_trace_wire_touch)
## or whose step since the last tick crossed it: card_trace_wire_damage, once every
## card_trace_wire_gap seconds an enemy. The tree's order; allies and the player never. No stun.
func _wire(now: float) -> void:
	var t := RunState.real_time()
	var prev := _wire_prev
	_wire_prev = {}
	if chains.is_empty():
		_wire_next = {}
		return
	var touch := Tuning.card_trace_wire_touch
	var boxes: Array[Rect2] = []
	for c: Dictionary in chains:
		var pts: Array = c["pts"]
		var box := Rect2(pts[0], Vector2.ZERO)
		for p: Vector2 in pts:
			box = box.expand(p)
		boxes.append(box.grow(touch))
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		var foe := e as Node2D
		if foe == null or foe.is_queued_for_deletion() or not EnemyCommon.targetable(foe) or foe.has_meta(&"card_ally"):
			continue
		var at := foe.global_position
		var was: Vector2 = prev.get(foe, at)
		_wire_prev[foe] = at
		if _wire_next.has(foe) and now < float(_wire_next[foe]):
			continue
		if not _on_wire(at, was, boxes, touch):
			continue
		_wire_next[foe] = now + Tuning.card_trace_wire_gap
		wire_hits += 1
		_wire_until = t + 0.3
		var h := Component.find(foe, Health) as Health
		if h != null and not h.dead:
			h.take(DamageInfo.make(Tuning.card_trace_wire_damage, &"blast", &"player", at, SOURCE))
		if is_instance_valid(game.world) and not SaveGame.reduce_flashing():
			KitFx.ring(game.world, at, 5, "gold")
	for foe: Variant in _wire_next.keys():   # untyped: an enemy can be freed meanwhile
		if not is_instance_valid(foe) or now >= float(_wire_next[foe]):
			_wire_next.erase(foe)


## An enemy at `at` (it stood at `was` last tick) touches a piece of a chain.
func _on_wire(at: Vector2, was: Vector2, boxes: Array[Rect2], touch: float) -> bool:
	var moved := at.distance_squared_to(was) > 0.01
	var step := Rect2(was, Vector2.ZERO).expand(at).grow(1.0)
	for ci in chains.size():
		if not boxes[ci].intersects(step):
			continue
		var pts: Array = (chains[ci] as Dictionary)["pts"]
		for k in range(1, pts.size()):
			var p: Vector2 = pts[k - 1]
			var q: Vector2 = pts[k]
			if Geometry2D.get_closest_point_to_segment(at, p, q).distance_to(at) <= touch:
				return true
			if moved and Geometry2D.segment_intersects_segment(was, at, p, q) != null:
				return true
	return false


# --- evolved: the fences -----------------------------------------------------------------------

func _fences(now: float) -> void:
	for f: Dictionary in fences:
		var poly: PackedVector2Array = f["poly"]
		var side: Dictionary = f["side"]
		var hit: Dictionary = f["hit"]
		for e in game.get_tree().get_nodes_in_group(&"enemy"):
			var foe := e as Node2D
			if foe == null or foe.is_queued_for_deletion() or not EnemyCommon.targetable(foe) or foe.has_meta(&"card_ally"):
				continue
			var in_now := Geometry2D.is_point_in_polygon(foe.global_position, poly)
			var was: Variant = side.get(foe)
			side[foe] = in_now
			if was == null or bool(was) == in_now:
				continue
			if hit.has(foe) and now < float(hit[foe]):
				continue
			hit[foe] = now + Tuning.card_trace_fence_gap
			_hit(foe, Tuning.card_trace_fence_damage)
			fence_zaps += 1
			zapped += 1
			evo_sign(foe.global_position)


func widget_state() -> Dictionary:
	var now := RunState.real_time()
	# M132.5: `hold` the draw key held (the key cap below OVERCLOCKED); `auto` OVERCLOCKED draws with
	# no key (the trail lamp).
	return {"level": state, "n": closed, "zap": now < _zap_until, "lay": _cur >= 0,
		"hold": key_held(), "auto": state >= OVERCLOCKED, "wire": now < _wire_until}
