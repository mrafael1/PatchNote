class_name DefragBoss
extends CharacterBody2D
## M79b DEFRAG, the heap worm (stage 2's boss; v15 stages_design.md 3.4): a head of about 40 art
## px and Tuning.heap_defrag_blocks DefragBlocks behind it. The VIRUS is one blob; DEFRAG is a
## segmented body. Fixed cycles that aim at the player: no stream is drawn.
##
## The weak point is the LIT block: it takes full damage, the others (and the shut head)
## Tuning.heap_defrag_armour. Every Tuning.heap_defrag_lit_hits hits on it the light moves one
## block toward the tail; when it reaches the tail the head opens for Tuning.heap_defrag_open_s
## and takes Tuning.heap_defrag_open_mult damage (the payoff beat).
##   phase 1 CRAWL (100-60%): it crawls round the room's edge; SIDE VOLLEY (a short red tick on
##     each flank, then each block fires a packet sideways, a wave from head to tail) and BITE
##     (the head locks a LANE and rushes; the body follows and the lane stays live a moment).
##   shift (60%): it breaks into its blocks (no damage for Tuning.heap_defrag_shift).
##   phase 2 DEFRAGMENT (60-25%): COMPACTION SWEEP. A WALL BAR fills along one wall
##     (Tuning.heap_defrag_bar_s), its gaps dark holes; then the blocks slide in a row from that
##     wall to the opposite one, the gaps where they are not. The west and east walls take turns
##     (a row along a long wall would be mostly gaps). The head hides in the pile and
##     peeks out every Tuning.heap_defrag_peek_every (it can be hit only then). Every second
##     sweep two Fork threads pop out of the gaps.
##   phase 3 FRAGMENTED (25-0%): four short worms of two blocks, each with its own lit block and
##     its share of the HP, side volleys only, faster. Each dies alone; the last one ends it.
## What it shows goes through `heap_marks()` (HeapMarks draws it for everybody) and
## `card_tells()` (Anticipation). The run watches `phase`, `attacks_done` and `phase_mark`.
## M79c (owner playtest): every part moves a little every frame, never by jumps. The head steers
## (Tuning.heap_defrag_accel: round corners, no stop-start); the blocks sit at an even arc length
## along its trail, interpolated between the trail's points; the bite eases out from a slowed
## wind-up and ends on its lane's end; every target is clamped to the floor.

enum Act { CRAWL, VOLLEY, BITE_TELL, BITE, SHIFT, GATHER, BAR, SWEEP, PILE, WORMS, DEAD }

const VOLLEY := &"volley"
const BITE := &"bite"
const SWEEP := &"sweep"
const SIDES: Array[String] = ["w", "e"]   ## the sweeps run across the room's long axis
const STEP := 3.0                      ## world px between two points of its trail
const HEAD_IN := 54.0                  ## the head's centre stays this far inside the floor (kit_hit)
const BLOCK_IN := 36.0                 ## a block's (half its 60 px box and a little)
const TURN := 36.0                     ## a crawl corner counts as reached this close (the turn is rounded)
const TELL_CREEP := 0.3                ## the bite's wind-up: the crawl slows to this much while the lane fills
const SWEEP_RAMP := 0.2                ## the sweep's row reaches its speed in this long
const SETTLE := 14.0                   ## a shift's blocks ease to their spots at this rate (1/s)

var kind: StringName = &"enemy"
var generation := 0
var from_spawner := false
var card_look := "defrag_head"
var card_boss := true                  ## the run reads it
var card_plain := true
var kit_ground := 60.0
var kit_hit := Rect2(-54, -54, 108, 108)
var phase := 1
var phase_mark := 0.6                  ## the HUD's bar mark (phase 2 from here)
var act: Act = Act.CRAWL
var attacks_done: Array[StringName] = []
var tells_shown: Array[StringName] = []
var blocks: Array[Node] = []           ## its body, head to tail
var lit := 0                           ## the lit block's index
var lit_hits := 0
var open_left := 0.0                   ## > 0: the head is open
var opens := 0                         ## times the head opened (tests)
var in_pile := false                    ## phase 2: in the pile (no hit lands but while peeking)
var peeking := false
var sweeps := 0
var sweep_side := ""                   ## the wall the sweep starts from
var slots: Array[Vector2] = []         ## the sweep's slots along that wall
var gap_slots: Array[int] = []         ## ...the ones left empty (the dark holes in the bar)
var worms: Array[Dictionary] = []      ## phase 3: {blocks: [a, b], hp, at (waypoint), lit}
var lane: Array = []                   ## the bite's lane [from, to] while it is told or live
var trail: Array[Vector2] = []
var _routed := false
var _left := 0.0
var _cycle := 0
var _corner := 0
var _bite_dir := Vector2.RIGHT
var _bite_live := 0.0
var _bite_hit := false
var _wave: Array = []                  ## [[seconds, block]] volley shots still to come
var _peek_t := 0.0
var _volley_t := 0.0
var _vel := Vector2.ZERO               ## M79c: the head's velocity (phase 1)
var _bite_from := Vector2.ZERO
var _bite_t := 0.0
var _bite_dur := 0.0
var _sweep_t := 0.0
var _scatter := {}                     ## a shift: block -> the spot it eases to

@onready var health: Health = $Health
@onready var visual: RectVisual = $Visual


func _ready() -> void:
	health.base_max_hp = Tuning.heap_defrag_hp
	health.guard = _guard
	health.died.connect(_on_died)
	RunState.register_entity(self, kind)
	_left = Tuning.heap_defrag_idle
	var r := _loop()
	global_position = HeapFoe.inside(global_position, HEAD_IN)
	_corner = _nearest_corner()
	# Its body lies behind it, away from where it heads first; it bends off a wall rather than
	# go through it (M79c: a straight tail could start outside the room).
	var room := StageRoom.floor_rect().grow(-HEAD_IN)
	var back := (global_position - r[_corner]).normalized() if global_position != r[_corner] else Vector2.RIGHT
	var p := global_position
	for i in (Tuning.heap_defrag_blocks + 1) * int(Tuning.heap_defrag_gap / STEP) + 2:
		if not room.has_point(p + back * STEP):
			var side := back.orthogonal()
			back = side if room.has_point(p + side * STEP) else -side
		p = HeapFoe.inside(p + back * STEP, HEAD_IN)
		trail.push_front(p)
	trail.append(global_position)
	_spawn_blocks.call_deferred()


func _spawn_blocks() -> void:
	for i in Tuning.heap_defrag_blocks:
		var b := HeapFoes.spawn("defrag_block", _trail_at(i), {&"boss": self, &"index": i})
		if b != null:
			blocks.append(b)
	set_lit(0)


# --- damage ----------------------------------------------------------------------------------------

## Health.guard: how much of a hit on the head lands (none while it hides or shifts; the armour
## while shut; x open_mult while open). The hit's amount is scaled by moving the HP first.
func _guard(info: DamageInfo) -> bool:
	if _routed or info.faction != &"player":
		return false
	if act == Act.SHIFT or phase == 3 or (in_pile and not peeking):
		return true
	var mult := Tuning.heap_defrag_open_mult if open_left > 0.0 else (1.0 if peeking else Tuning.heap_defrag_armour)
	_scale(info.amount, mult)
	return false


func _scale(amount: float, mult: float) -> void:
	if health.max_hp() <= 0.0:
		return
	health.hp_ratio = clampf((health.hp() - amount * (mult - 1.0)) / health.max_hp(), 0.0001, 1.5)


## A block was hit: the lit one full, the others the armour. Phase 3: its worm's share too.
func hit_block(block: Node, info: DamageInfo) -> void:
	if act == Act.SHIFT or act == Act.DEAD:
		return
	var is_lit := bool(block.get(&"lit"))
	var amount := info.amount * (1.0 if is_lit else Tuning.heap_defrag_armour)
	if phase == 3:
		var w := int(block.get(&"worm"))
		if w < 0 or w >= worms.size() or bool(worms[w].get("dead", false)):
			return
		worms[w]["hp"] = float(worms[w]["hp"]) - amount
		_hurt(amount, info)
		if float(worms[w]["hp"]) <= 0.0:
			_pop_worm(w, info)
		return
	_hurt(amount, info)
	if is_lit:
		lit_hits += 1
		if lit_hits >= Tuning.heap_defrag_lit_hits:
			lit_hits = 0
			var next := lit + 1
			if next >= blocks.size():
				next = 0
			set_lit(next)
			if next == blocks.size() - 1:
				open_left = Tuning.heap_defrag_open_s   # the light reached the tail: the head opens
				opens += 1


func _hurt(amount: float, info: DamageInfo) -> void:
	_routed = true
	health.take(DamageInfo.make(amount, info.kind, &"player", global_position))
	_routed = false


## Block `i` is the lit one (-1: none).
func set_lit(i: int) -> void:
	lit = i
	for b in blocks:
		if is_instance_valid(b):
			b.set(&"lit", int(b.get(&"index")) == i)
			b.call(&"set_look", "defrag_lit" if int(b.get(&"index")) == i else "defrag_block")


# --- the tick --------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if act == Act.DEAD:
		return
	open_left = maxf(0.0, open_left - delta)
	_tick_wave(delta)
	_bite_live = maxf(0.0, _bite_live - delta)
	if _bite_live <= 0.0 and act != Act.BITE_TELL and act != Act.BITE:
		lane = []
	var player := EnemyCommon.find_target(self)
	var to_player := (player.global_position - global_position) if player != null else Vector2.RIGHT
	if phase == 1 and health.hp_ratio <= phase_mark and act != Act.BITE:
		_shift(2)
	elif phase == 2 and health.hp_ratio <= Tuning.heap_defrag_phase3 and act != Act.SWEEP:
		_shift(3)
	match act:
		Act.CRAWL:
			_crawl(delta, Tuning.heap_defrag_speed)
			_left -= delta
			if _left <= 0.0:
				_begin(VOLLEY if _cycle % 2 == 0 else BITE, to_player)
				_cycle += 1
		Act.VOLLEY:
			_crawl(delta, Tuning.heap_defrag_speed * 0.4)
			_left -= delta
			if _left <= 0.0:
				_fire_volley(Tuning.heap_defrag_wave_dt)
				attacks_done.append(VOLLEY)
				act = Act.CRAWL
				_left = Tuning.heap_defrag_idle
		Act.BITE_TELL:
			# The wind-up: it slows right down while its lane fills, the lane riding on its head.
			_crawl(delta, Tuning.heap_defrag_speed * TELL_CREEP)
			lane = [global_position, _lane_end()]
			_left -= delta
			visual.telegraph = clampf(1.0 - _left / maxf(HeapFoe.tell_s(Tuning.heap_defrag_bite_tell), 0.001), 0.05, 1.0)
			if _left <= 0.0:
				visual.telegraph = 0.0
				act = Act.BITE
				_bite_hit = false
				_bite_live = Tuning.heap_defrag_bite_live
				_bite_from = global_position
				_bite_t = 0.0
				# M79c: it heads for the lane's end itself (the end is clamped to the floor; M79b
				# went on along the unclamped direction, missed it and left the room for good).
				_bite_dur = maxf(0.1, 1.5 * _bite_from.distance_to(lane[1]) / maxf(Tuning.heap_defrag_bite_speed, 1.0))
		Act.BITE:
			# The strike: fastest as it leaves, easing into the lane's end (ease-out).
			_bite_t += delta
			var u := clampf(_bite_t / _bite_dur, 0.0, 1.0)
			_move_head(_bite_from.lerp(lane[1], 1.0 - (1.0 - u) * (1.0 - u)))
			if u >= 1.0:
				attacks_done.append(BITE)
				act = Act.CRAWL
				_vel = Vector2.ZERO
				_corner = _nearest_corner()
				_left = Tuning.heap_defrag_idle
		Act.SHIFT:
			_left -= delta
			_settle(delta)
			if _left <= 0.0:
				_begin_phase()
		Act.GATHER:
			_left -= delta
			_slide_to_slots(delta, Tuning.heap_defrag_gather_speed)
			if _left <= 0.0:
				act = Act.BAR
				_left = Tuning.heap_defrag_bar_s
				tells_shown.append(SWEEP)
		Act.BAR:
			_left -= delta
			_slide_to_slots(delta, Tuning.heap_defrag_gather_speed)   # the laggards still come in
			if _left <= 0.0:
				_snap_to_slots()
				act = Act.SWEEP
				_sweep_t = 0.0
		Act.SWEEP:
			if _sweep_step(delta):
				sweeps += 1
				attacks_done.append(SWEEP)
				if sweeps % 2 == 0:
					for g in gap_slots:
						HeapFoes.spawn("thread", _gap_point(g))
				act = Act.PILE
				_left = Tuning.heap_defrag_pile_s
				_peek_t = 0.0
		Act.PILE:
			_left -= delta
			_peek_t += delta
			var cyc := fmod(_peek_t, Tuning.heap_defrag_peek_every)
			peeking = cyc >= Tuning.heap_defrag_peek_every - Tuning.heap_defrag_peek_s
			if _left <= 0.0:
				peeking = false
				_begin_sweep()
		Act.WORMS:
			_tick_worms(delta)
	_contact()
	_look()


## M79d (owner playtest): the head can be aimed at only while it shows. In the pile (not
## peeking) and in phase 3 it is hidden: auto-aim, homing, hooks and shots pass it by
## (EnemyCommon.targetable).
func targetable() -> bool:
	return act != Act.DEAD and phase != 3 and not (in_pile and not peeking)


func _look() -> void:
	var want := "defrag_head"
	if open_left > 0.0 or peeking:
		want = "defrag_open"
	if want != card_look:
		card_look = want
		var kit := get_node_or_null(^"Kit")
		if kit != null:
			kit.set(&"look", want)
	var kit2 := get_node_or_null(^"Kit") as CanvasItem
	if kit2 != null:
		kit2.visible = not (in_pile and not peeking) and phase != 3


func _begin(what: StringName, to_player: Vector2) -> void:
	tells_shown.append(what)
	match what:
		VOLLEY:
			act = Act.VOLLEY
			_left = Tuning.heap_defrag_volley_tell
			for b in blocks:
				if is_instance_valid(b):
					(b.get(&"visual") as RectVisual).telegraph = 0.6
		BITE:
			act = Act.BITE_TELL
			_left = HeapFoe.tell_s(Tuning.heap_defrag_bite_tell)
			_bite_dir = to_player.normalized() if to_player != Vector2.ZERO else Vector2.RIGHT
			lane = [global_position, _lane_end()]


## The bite's lane end: its reach along the locked direction, clamped to the floor.
func _lane_end() -> Vector2:
	return HeapFoe.inside(global_position + _bite_dir * Tuning.heap_defrag_bite_reach, 60.0)


## Each block fires a packet out of each flank, a wave from the head to the tail.
func _fire_volley(dt: float, only: Array = []) -> void:
	var list := only if not only.is_empty() else blocks
	for i in list.size():
		_wave.append([dt * i, list[i]])


func _tick_wave(delta: float) -> void:
	for q: Array in _wave.duplicate():
		q[0] = float(q[0]) - delta
		if float(q[0]) > 0.0:
			continue
		_wave.erase(q)
		var b: Node2D = q[1]
		if not is_instance_valid(b) or b.is_queued_for_deletion():
			continue
		(b.get(&"visual") as RectVisual).telegraph = 0.0
		var side := _side_of(b)
		for s: float in [-1.0, 1.0]:
			var shot := CardFoes.shoot(b.global_position, side * s, Tuning.heap_packet_speed, 30.0)
			if shot != null:
				shot.set_meta(&"card_packet", true)


## A block's flank direction (across the body).
func _side_of(b: Node2D) -> Vector2:
	var i := int(b.get(&"index"))
	var ahead := global_position if i == 0 else (blocks[i - 1] as Node2D).global_position if i - 1 < blocks.size() and is_instance_valid(blocks[i - 1]) else global_position
	if phase == 3:
		var w := int(b.get(&"worm"))
		var mates: Array = worms[w]["blocks"]
		var other: Node2D = mates[0] if mates[1] == b else mates[1]
		ahead = other.global_position if is_instance_valid(other) else b.global_position + Vector2.RIGHT
	var along := (ahead - b.global_position)
	if along.length() < 1.0:
		along = Vector2.RIGHT
	return along.normalized().orthogonal()


# --- phase 1: the crawl ---------------------------------------------------------------------------

func _loop() -> Array[Vector2]:
	var r := StageRoom.floor_rect().grow(-1.7 * Tuning.TILE)
	return [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]


func _nearest_corner() -> int:
	var r := _loop()
	var best := 0
	for i in r.size():
		if r[i].distance_to(global_position) < r[best].distance_to(global_position):
			best = i
	return (best + 1) % r.size()


## M79c: it steers for the next corner (speed and heading change at Tuning.heap_defrag_accel, so
## the corners are round and a change of speed is a slope, never a step).
func _crawl(delta: float, speed: float) -> void:
	var r := _loop()
	if global_position.distance_to(r[_corner]) <= TURN:
		_corner = (_corner + 1) % r.size()
	_vel = _steer(global_position, _vel, r[_corner], speed, delta)
	_move_head(global_position + _vel * delta)


## A velocity turned toward `to` at `speed`, by at most Tuning.heap_defrag_accel * delta.
static func _steer(at: Vector2, vel: Vector2, to: Vector2, speed: float, delta: float) -> Vector2:
	var want := (to - at).normalized() * speed if at != to else Vector2.ZERO
	return vel.move_toward(want, Tuning.heap_defrag_accel * delta)


func _move_head(p: Vector2) -> void:
	global_position = HeapFoe.inside(p, HEAD_IN)
	if trail.is_empty() or trail.back().distance_to(global_position) >= STEP:
		trail.append(global_position)
		var keep := (Tuning.heap_defrag_blocks + 2) * int(Tuning.heap_defrag_gap / STEP) + 4
		while trail.size() > keep:
			trail.pop_front()
	if phase == 1:
		for b in blocks:
			if is_instance_valid(b):
				(b as Node2D).global_position = _trail_at(int(b.get(&"index")))


## Where block `i` sits behind the head: (i + 1) gaps of arc length back along the trail, from
## the head itself, between two trail points (M79b took the nearest point: 6 px jumps).
func _trail_at(i: int) -> Vector2:
	var left := (i + 1) * Tuning.heap_defrag_gap
	var at := global_position
	for k in range(trail.size() - 1, -1, -1):
		var seg := at.distance_to(trail[k])
		if seg >= left and seg > 0.0:
			return at.lerp(trail[k], left / seg)
		left -= seg
		at = trail[k]
	return at


## Head and blocks hurt on contact; the bite hits whoever it meets, once.
func _contact() -> void:
	var p := EnemyCommon.find_player(self)
	if p == null:
		return
	var pm := Component.find(p, Mover) as Mover
	if pm != null and pm.is_airborne():
		return
	var parts: Array[Node2D] = []
	if not (in_pile and not peeking) and phase != 3:
		parts.append(self)
	for b in blocks:
		if is_instance_valid(b) and not b.is_queued_for_deletion():
			parts.append(b)
	for n in parts:
		var reach := 54.0 if n == self else 42.0
		if p.global_position.distance_to(n.global_position) <= reach:
			var hp := Component.find(p, Health) as Health
			var kind2 := &"charge" if act == Act.BITE and n == self else &"contact"
			if hp != null and hp.take(DamageInfo.make(1.0, kind2, &"enemy", n.global_position)):
				if pm != null:
					pm.knockback((p.global_position - n.global_position).normalized() * Tuning.player_hit_knockback)
			return


# --- the shifts -------------------------------------------------------------------------------------

func _shift(to_phase: int) -> void:
	phase = to_phase
	act = Act.SHIFT
	_left = Tuning.heap_defrag_shift
	lane = []
	_wave.clear()
	open_left = 0.0
	peeking = false
	visual.telegraph = 0.0
	_vel = Vector2.ZERO
	# It breaks apart: each block springs a little off its place (a fixed pattern; M79c: it eases
	# there over the shift instead of jumping).
	_scatter.clear()
	for b in blocks:
		if is_instance_valid(b):
			var i := int(b.get(&"index"))
			var off := Vector2.from_angle(i * 2.4) * 40.0
			_scatter[b] = HeapFoe.inside((b as Node2D).global_position + off, 50.0)


func _settle(delta: float) -> void:
	var k := 1.0 - exp(-SETTLE * delta)
	for b in blocks:
		if is_instance_valid(b) and _scatter.has(b):
			(b as Node2D).global_position = (b as Node2D).global_position.lerp(_scatter[b], k)


func _begin_phase() -> void:
	if phase == 2:
		in_pile = true
		lit_hits = 0
		_begin_sweep()
	else:
		_begin_worms()


# --- phase 2: the compaction sweep --------------------------------------------------------------

func _begin_sweep() -> void:
	sweep_side = SIDES[sweeps % SIDES.size()]
	var fr := StageRoom.floor_rect().grow(-36.0)
	var vertical := sweep_side == "w" or sweep_side == "e"
	var length := fr.size.y if vertical else fr.size.x
	# A solid row: a slot a block's width, every slot a block but two (the gaps). A tall room
	# needs more blocks than the body has: the pile brings them (they go again in phase 3).
	var n := maxi(Tuning.heap_defrag_blocks + 2, int(length / 66.0))
	while blocks.size() < n - 2:
		var extra := HeapFoes.spawn("defrag_block", _pile_point(), {&"boss": self, &"index": blocks.size()})
		if extra == null:
			break
		blocks.append(extra)
	slots.clear()
	for i in n:
		var t := (i + 0.5) / n
		match sweep_side:
			"w":
				slots.append(Vector2(fr.position.x, fr.position.y + t * fr.size.y))
			"e":
				slots.append(Vector2(fr.end.x, fr.position.y + t * fr.size.y))
			"n":
				slots.append(Vector2(fr.position.x + t * fr.size.x, fr.position.y))
			_:
				slots.append(Vector2(fr.position.x + t * fr.size.x, fr.end.y))
	# The gaps: fixed by the sweep count (no draw), never next to each other.
	gap_slots.clear()
	var free := maxi(2, n - blocks.size())
	var g0 := (sweeps * 3 + 1) % n
	gap_slots.append(g0)
	var g := g0
	while gap_slots.size() < free:
		g = (g + maxi(2, n / maxi(1, free))) % n
		if g in gap_slots:
			g = (g + 1) % n
		gap_slots.append(g)
	gap_slots.sort()
	act = Act.GATHER
	_left = Tuning.heap_defrag_gather_s


## The slots the blocks take (every slot that is not a gap), in order.
func filled_slots() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i in slots.size():
		if not (i in gap_slots):
			out.append(slots[i])
	return out


func _gap_point(i: int) -> Vector2:
	var fr := StageRoom.floor_rect()
	var p := slots[i]
	return HeapFoe.inside(p.lerp(fr.get_center(), 0.15), 50.0)


func _slide_to_slots(delta: float, speed: float) -> void:
	var dest := filled_slots()
	for b in blocks:
		if not is_instance_valid(b):
			continue
		var i := int(b.get(&"index"))
		if i >= dest.size():
			continue
		var p := (b as Node2D).global_position
		# M79c: full speed, then it eases into its slot.
		var step := minf(speed * delta, maxf(p.distance_to(dest[i]) * SETTLE * delta, 1.0))
		(b as Node2D).global_position = p.move_toward(dest[i], step)
	# The head waits behind the far wall's pile (hidden; it glides there).
	global_position = global_position.move_toward(_pile_point(), speed * delta)


## The row starts whole: every block on its slot.
func _snap_to_slots() -> void:
	var dest := filled_slots()
	for b in blocks:
		if is_instance_valid(b) and int(b.get(&"index")) < dest.size():
			(b as Node2D).global_position = dest[int(b.get(&"index"))]


func _sweep_dir() -> Vector2:
	match sweep_side:
		"w":
			return Vector2.RIGHT
		"e":
			return Vector2.LEFT
		"n":
			return Vector2.DOWN
	return Vector2.UP


func _pile_point() -> Vector2:
	var fr := StageRoom.floor_rect().grow(-60.0)
	var c := fr.get_center()
	match sweep_side:
		"w":
			return Vector2(fr.end.x, c.y)
		"e":
			return Vector2(fr.position.x, c.y)
		"n":
			return Vector2(c.x, fr.end.y)
	return Vector2(c.x, fr.position.y)


## The row slides across; true when it has reached the other wall.
func _sweep_step(delta: float) -> bool:
	var fr := StageRoom.floor_rect().grow(-36.0)
	var dir := _sweep_dir()
	_sweep_t += delta
	var step := Tuning.heap_defrag_sweep_speed * delta * clampf(_sweep_t / SWEEP_RAMP, 0.25, 1.0)
	var done := true
	for b in blocks:
		if not is_instance_valid(b):
			continue
		var p := (b as Node2D).global_position + dir * step
		p = Vector2(clampf(p.x, fr.position.x, fr.end.x), clampf(p.y, fr.position.y, fr.end.y))
		(b as Node2D).global_position = p
		if fr.grow(-2.0).has_point(p):
			done = false
	return done


# --- phase 3: the fragments ------------------------------------------------------------------------

func _begin_worms() -> void:
	in_pile = true
	peeking = false
	while blocks.size() > 8:
		var b0: Node2D = blocks.pop_back()
		if is_instance_valid(b0):
			KitFx.play(get_parent(), "fx_poof", b0.global_position, 10.0)
			b0.queue_free()
	while blocks.size() < 8:
		var b := HeapFoes.spawn("defrag_block", global_position, {&"boss": self, &"index": blocks.size()})
		if b == null:
			break
		blocks.append(b)
	var share := health.hp() / 4.0
	worms.clear()
	for w in 4:
		var pair: Array = [blocks[w * 2], blocks[mini(w * 2 + 1, blocks.size() - 1)]]
		for b in pair:
			b.set(&"worm", w)
			b.set(&"lit", b == pair[1])
			b.call(&"set_look", "defrag_lit" if b == pair[1] else "defrag_block")
		# M79c: each worm sets off from where its blocks lie (M79b put them on the corners at once,
		# jumps of up to a room) and heads for its own corner first, so the four spread out.
		worms.append({"blocks": pair, "hp": share, "at": w, "dead": false, "vel": Vector2.ZERO})
	lit = -1
	collision_layer = 0   # the head is gone: shots pass where it stood
	global_position = StageRoom.floor_rect().get_center()
	act = Act.WORMS
	_volley_t = Tuning.heap_defrag_worm_volley * 0.5


func _tick_worms(delta: float) -> void:
	var r := _loop()
	_volley_t -= delta
	var fire := _volley_t <= 0.0
	if fire:
		_volley_t = Tuning.heap_defrag_worm_volley
		attacks_done.append(VOLLEY)
	for w in worms.size():
		var wm: Dictionary = worms[w]
		if bool(wm["dead"]):
			continue
		var head: Node2D = wm["blocks"][0]
		var tail: Node2D = wm["blocks"][1]
		if not is_instance_valid(head) or not is_instance_valid(tail):
			continue
		if head.global_position.distance_to(r[int(wm["at"])]) <= TURN:
			wm["at"] = (int(wm["at"]) + 1) % r.size()
		var vel := _steer(head.global_position, wm["vel"], r[int(wm["at"])], Tuning.heap_defrag_worm_speed, delta)
		wm["vel"] = vel
		head.global_position = HeapFoe.inside(head.global_position + vel * delta, BLOCK_IN)
		# The tail on a stiff link: it keeps the gap as the head moves, and a link of another
		# length (the worms form where the blocks lay) eases to the gap.
		var back := tail.global_position - head.global_position
		if back.length() < 0.5:
			back = (-vel if vel != Vector2.ZERO else Vector2.LEFT).normalized() * 0.5
		var over := back.length() - Tuning.heap_defrag_gap
		var ease := minf(absf(over) * SETTLE, Tuning.heap_defrag_gather_speed * 0.5) * delta
		var pull := minf(absf(over), maxf(Tuning.heap_defrag_worm_speed * 1.5 * delta, ease))
		tail.global_position = HeapFoe.inside(tail.global_position - back.normalized() * pull * signf(over), BLOCK_IN)
		if fire:
			_fire_volley(Tuning.heap_defrag_wave_dt * 0.5, [head, tail])


func worms_alive() -> int:
	var n := 0
	for wm in worms:
		if not bool(wm["dead"]):
			n += 1
	return n


func _pop_worm(w: int, info: DamageInfo) -> void:
	worms[w]["dead"] = true
	var at: Array[Vector2] = []
	for b in worms[w]["blocks"]:
		if is_instance_valid(b):
			at.append((b as Node2D).global_position)
			blocks.erase(b)
			KitFx.play(get_parent(), "fx_poof", (b as Node2D).global_position, 10.0)
			b.queue_free()
	if worms_alive() == 0 and not health.dead:
		_routed = true
		health.kill(DamageInfo.make(999.0, info.kind, &"player", global_position))
		_routed = false


func _on_died(_info: DamageInfo) -> void:
	act = Act.DEAD
	_wave.clear()
	queue_free()


# --- what it shows ----------------------------------------------------------------------------------

## For CardSound: a tell is under way (the volley's ticks, the bite's lane, the wall bar).
func telling() -> bool:
	return act == Act.VOLLEY or act == Act.BITE_TELL or act == Act.BAR


## The VIRUS's sounds its attacks borrow (CardSound: boss_tell_<x>, boss_fire_<x>).
func sound_of(what: StringName) -> String:
	match what:
		VOLLEY:
			return "ring"
		BITE:
			return "charge"
	return "corrupt"


## The attack told now, by its borrowed sound's name ("" none).
var attack: String:
	get:
		match act:
			Act.VOLLEY:
				return "ring"
			Act.BITE_TELL:
				return "charge"
			Act.BAR:
				return "corrupt"
		return ""


## For HeapMarks (everybody): the bite's lane, the volley's flank ticks, the WALL BAR and its rows.
func heap_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if lane.size() == 2:
		out.append({"kind": "lane", "from": lane[0], "to": lane[1], "u": 1.0 if act == Act.BITE or _bite_live > 0.0 else visual.telegraph})
	if act == Act.VOLLEY:
		for b in blocks:
			if is_instance_valid(b):
				var s := _side_of(b) * 36.0
				for k: float in [-1.0, 1.0]:
					var p: Vector2 = (b as Node2D).global_position
					out.append({"kind": "lane", "from": p + s * k * 0.6, "to": p + s * k * 1.4, "u": 0.8})
	if act == Act.GATHER or act == Act.BAR or act == Act.SWEEP:
		var u := 0.0
		if act == Act.BAR:
			u = clampf(1.0 - _left / maxf(Tuning.heap_defrag_bar_s, 0.001), 0.0, 1.0)
		elif act == Act.SWEEP:
			u = 1.0
		out.append({"kind": "bar", "side": sweep_side, "slots": slots.duplicate(), "gaps": gap_slots.duplicate(), "u": u,
			"dir": _sweep_dir()})
	return out


## For Anticipation: the bite's lane, the sweep's rows, the volley's flanks.
func card_tells() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m in heap_marks():
		match String(m["kind"]):
			"lane":
				out.append({"kind": "lane", "from": m["from"], "to": m["to"]})
			"bar":
				var dir: Vector2 = m["dir"]
				var fr := StageRoom.floor_rect()
				var across := absf(dir.x) * fr.size.x + absf(dir.y) * fr.size.y
				for i in slots.size():
					if not (i in gap_slots):
						out.append({"kind": "lane", "from": slots[i], "to": slots[i] + dir * across})
	return out
