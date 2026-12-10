class_name VsyncBoss
extends CharacterBody2D
## M110b VSYNC.SYS, the display driver (stage 4's boss; v21 stages_design.md 3): a display head
## with a beam gun under it, hovering along the top of the room. It draws its attacks line by
## line. Fixed cycles that aim at the player: no stream is drawn.
##   phase 1 SCAN (100-65%): SCAN, then Tuning.raster_vsync_fans fragment fans, again. SCAN: two
##     gaps are shown as pale columns for raster_vsync_gap_tell (x kernel_tell) while the beam
##     waits on the north wall, then the beam runs down the room in raster_vsync_sweep_s and
##     hurts whoever it crosses outside a gap (one hit a sweep, not while airborne). A fan: the
##     gun lights (frame 2), then raster_vsync_fan_n triangle fragments spread round the player.
##   shift (65%, 30%): raster_vsync_shift without damage.
##   phase 2 DOUBLE BUFFER (65-30%): two copies on two posts. This body is the FRONT one, the
##     only real one: it takes the damage and its fragments hit. The BACK one is a see-through
##     picture (RasterMarks): no body, no target, and its fragments are outlines that cannot hit
##     (`outlines`, never projectiles). The SWAP beat: a tick every raster_vsync_tick; both fire
##     a fan on ticks 1 to 3 (a wider one each tick), on the 4th they trade places (this body
##     goes to the other post; its touch hurts nobody for raster_vsync_swap_safe).
##   phase 3 FRAME DROP (30-0%): one copy, at "12 FPS". The beam is raster_vsync_beam3 times
##     thicker, has one gap and moves a band every raster_vsync_step; the next two bands show
##     faintly. The boss jumps to its next spot every raster_vsync_hop steps; afterimages stand
##     on its next two spots. SCAN, one triple fan, again.
## What it shows goes through `heap_marks()` (the floor: the beam, the gaps), `raster_marks()`
## (over the bodies: the BACK copy, the SWAP meter, the outlines, the afterimages) and
## `card_tells()` (Anticipation). The run watches `phase`, `attacks_done` and `phase_mark`.
## `end_look()` is the frame a last boss ejects (the screen off).

enum Act { ENTER, IDLE, GAP_TELL, SWEEP, FAN_TELL, SHIFT, BEAT, DEAD }

const SCAN := &"scan"
const FAN := &"fan"
const SWAP := &"swap"
const HALF := Vector2(102, 66)         ## half its body box (RasterFoes.BOX "vsync")
const GUN := Vector2(0, 84)            ## the gun's mouth from its centre
## SCAN's two gaps (their middles, a share of the floor's width), a fixed cycle.
const GAPS: Array = [[0.22, 0.7], [0.4, 0.86], [0.12, 0.56], [0.3, 0.78]]
## FRAME DROP's one gap, a fixed cycle.
const GAPS3: Array[float] = [0.5, 0.2, 0.74, 0.36, 0.62]
## The two posts of DOUBLE BUFFER and the spots of FRAME DROP (a share of the floor's width).
## M111a: both posts stand left of the minimap's corner (0.74 put the right copy under it).
const POSTS: Array[float] = [0.2, 0.6]
## M111b: the last spot was 0.8, under the minimap: the five now run 0.14 to 0.6 (DOUBLE BUFFER's right post).
const SPOTS: Array[float] = [0.14, 0.25, 0.36, 0.48, 0.6, 0.48, 0.36, 0.25]
const HOVER := 0.24                    ## its height: this share of the floor from the top

var kind: StringName = &"enemy"
var generation := 0
var from_spawner := false
var card_look := "vsync"
var card_boss := true                  ## the run reads it
var card_plain := true
var kit_ground := 93.0
var kit_hit := Rect2(-111, -75, 222, 144)
var phase := 1
## The HUD's bar mark: the next phase's HP.
var phase_mark: float:
	get:
		return Tuning.raster_vsync_phase2 if phase == 1 else (Tuning.raster_vsync_phase3 if phase == 2 else 0.0)
var act: Act = Act.ENTER
var attacks_done: Array[StringName] = []
var tells_shown: Array[StringName] = []
var beam_y := INF                      ## the beam's top edge (world px; INF: no beam)
var gaps: Array[Vector2] = []          ## the sweep's gaps: (left edge, width), world px
var sweeps := 0
var beam_hits := 0
var fans := 0                          ## fans the real body fired
var back := false                      ## phase 2: a BACK copy stands on the other post
var post := 0                          ## phase 2: the post this body (the FRONT) stands on
var beat := 0                          ## phase 2: ticks since the last swap (0-3)
var swaps := 0
var outlines: Array[Dictionary] = []   ## the BACK copy's fragments: {at, vel} (pictures: they hit nothing)
var outline_fans := 0
var spot := 2                          ## phase 3: the SPOTS index it stands on
var hops := 0
var steps := 0                         ## phase 3: beam steps this sweep
var touches := 0                       ## hits its body landed
var tick_n := 0
var _left := 0.0
var _cycle := 0
var _tell_full := 1.0
var _beam_hit := false
var _step_left := 0.0
var _safe := 0.0
var _fans_left := 0

@onready var health: Health = $Health
@onready var visual: RectVisual = $Visual


func _ready() -> void:
	health.base_max_hp = Tuning.raster_vsync_hp
	health.guard = _guard
	health.died.connect(_on_died)
	RunState.register_entity(self, kind)
	collision_layer = 4
	collision_mask = 1
	_left = Tuning.raster_vsync_entrance
	var f := StageRoom.floor_rect()
	global_position = Vector2(global_position.x, hover_y()).clamp(f.position + HALF, f.end - HALF)
	var g := KernelFoe.game_of()
	if g != null and g.perch != null:
		g.perch.say("IT DRAWS THE ROOM. LINE BY LINE.", KitArt.BLOB_SURPRISED)


# --- damage ----------------------------------------------------------------------------------------

## Health.guard: nothing lands while it boots, shifts or is dead.
func _guard(info: DamageInfo) -> bool:
	if info.faction != &"player":
		return false
	return act == Act.ENTER or act == Act.SHIFT or act == Act.DEAD


func _on_died(_info: DamageInfo) -> void:
	act = Act.DEAD
	card_look = end_look()
	visual.telegraph = 0.0
	beam_y = INF
	gaps.clear()
	outlines.clear()
	back = false
	queue_free()


## The frame the end ejects (a last boss, CardGame._boss_down): the screen off.
func end_look() -> String:
	return "vsync_off"


## M79d (EnemyCommon.targetable): no target while it boots or once it is dead. The BACK copy is a
## picture: it never is one.
func targetable() -> bool:
	return act != Act.ENTER and act != Act.DEAD


# --- the room ---------------------------------------------------------------------------------------

static func hover_y() -> float:
	var f := StageRoom.floor_rect()
	return f.position.y + f.size.y * HOVER


## A post's or a spot's point: `share` of the floor's width, at its height.
static func point_at(share: float) -> Vector2:
	var f := StageRoom.floor_rect()
	return Vector2(f.position.x + f.size.x * share, hover_y())


## Where the BACK copy stands (phase 2).
func back_at() -> Vector2:
	return point_at(POSTS[1 - post])


## Phase 3: the next two spots it will jump to.
func next_spots() -> Array[Vector2]:
	return [point_at(SPOTS[(spot + 1) % SPOTS.size()]), point_at(SPOTS[(spot + 2) % SPOTS.size()])]


## The beam's thickness now (world px).
func beam_th() -> float:
	return Tuning.raster_vsync_beam * (Tuning.raster_vsync_beam3 if phase == 3 else 1.0)


## True when a beam at `y` (its top edge) hurts a body standing at `at`: in the band, in no gap.
func beam_covers(at: Vector2, y: float) -> bool:
	if at.y < y or at.y > y + beam_th():
		return false
	for q in gaps:
		if at.x >= q.x and at.x <= q.x + q.y:
			return false
	return true


## The gaps of sweep number `n` in `in_phase` (world px: left edge, width). No draw.
static func gaps_of(n: int, in_phase: int) -> Array[Vector2]:
	var f := StageRoom.floor_rect()
	var out: Array[Vector2] = []
	if in_phase == 3:
		var w3 := Tuning.raster_vsync_gap3_w
		out.append(Vector2(clampf(f.position.x + f.size.x * GAPS3[n % GAPS3.size()] - w3 / 2.0, f.position.x, f.end.x - w3), w3))
		return out
	var w := Tuning.raster_vsync_gap_w
	for share: float in GAPS[n % GAPS.size()]:
		out.append(Vector2(clampf(f.position.x + f.size.x * share - w / 2.0, f.position.x, f.end.x - w), w))
	return out


# --- the tick --------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if act == Act.DEAD:
		return
	tick_n += 1
	_left -= delta
	_safe = maxf(0.0, _safe - delta)
	var p := EnemyCommon.find_player(self)
	_tick_outlines(delta)
	_check_phase()
	_move(delta, p)
	match act:
		Act.ENTER:
			if _left <= 0.0:
				act = Act.IDLE
				_left = Tuning.raster_vsync_idle * 0.5
		Act.IDLE:
			visual.telegraph = 0.0
			if _left <= 0.0:
				_next()
		Act.GAP_TELL:
			visual.telegraph = clampf(1.0 - _left / _tell_full, 0.05, 1.0)
			if _left <= 0.0:
				act = Act.SWEEP
				beam_y = StageRoom.floor_rect().position.y
				_beam_hit = false
				_step_left = Tuning.raster_vsync_step
				steps = 0
				sweeps += 1
		Act.SWEEP:
			visual.telegraph = 1.0
			_sweep(delta, p)
		Act.FAN_TELL:
			visual.telegraph = clampf(1.0 - _left / _tell_full, 0.05, 1.0)
			if _left <= 0.0:
				_fire(p, global_position, true, 3 if phase == 3 else 1, 0)
				_done(FAN)
		Act.SHIFT:
			visual.telegraph = 0.0
			if _left <= 0.0:
				_begin_phase()
		Act.BEAT:
			# The last third of a tick is the tell (frame 2): a fan, or the swap, comes on the tick.
			visual.telegraph = clampf(1.0 - _left / (Tuning.raster_vsync_tick * 0.34), 0.0, 1.0)
			if _left <= 0.0:
				_tick_beat(p)
	_touch(p)


func _done(what: StringName) -> void:
	attacks_done.append(what)
	visual.telegraph = 0.0
	act = Act.IDLE
	_left = Tuning.raster_vsync_idle * RunState.rules.enemy_cooldown_mult


## The next attack of the cycle: a SCAN, then the fans.
func _next() -> void:
	if _fans_left > 0:
		_fans_left -= 1
		tells_shown.append(FAN)
		act = Act.FAN_TELL
		_tell_full = KernelFoe.ktell(Tuning.raster_vsync_fan_tell)
		_left = _tell_full
		visual.telegraph = 0.05   # frame 2 from the tell's first tick
		return
	_fans_left = 1 if phase == 3 else Tuning.raster_vsync_fans
	tells_shown.append(SCAN)
	gaps = gaps_of(_cycle, phase)
	_cycle += 1
	act = Act.GAP_TELL
	_tell_full = KernelFoe.ktell(Tuning.raster_vsync_gap_tell)
	_left = _tell_full
	visual.telegraph = 0.05
	beam_y = StageRoom.floor_rect().position.y - beam_th()   # it waits on the north wall


## The beam on its way down: a glide (phases 1 and 2), a band a step (phase 3).
func _sweep(delta: float, p: Node2D) -> void:
	var f := StageRoom.floor_rect()
	if phase == 3:
		_step_left -= delta
		if _step_left <= 0.0:
			_step_left += Tuning.raster_vsync_step
			beam_y += beam_th()
			steps += 1
			if steps % maxi(1, Tuning.raster_vsync_hop) == 0:
				_hop()
	else:
		beam_y += f.size.y / maxf(Tuning.raster_vsync_sweep_s, 0.1) * delta
	if p != null and not _beam_hit and beam_covers(p.global_position, beam_y) and _hurt(p):
		_beam_hit = true
		beam_hits += 1
	if beam_y >= f.end.y:
		beam_y = INF
		gaps.clear()
		_done(SCAN)


## Phase 3: it jumps to its next spot (a dropped frame: no glide).
func _hop() -> void:
	spot = (spot + 1) % SPOTS.size()
	global_position = point_at(SPOTS[spot])
	velocity = Vector2.ZERO
	_safe = maxf(_safe, 0.2)
	hops += 1


## A fan of `rows` rows of fragments from `from` round the player. `real`: this body's (they
## hit); else the BACK copy's outlines (pictures). `wide`: more fragments (the beat's later ticks).
func _fire(p: Node2D, from: Vector2, real: bool, rows: int, wide: int) -> void:
	var mouth := from + GUN
	var aim := ((p.global_position - mouth) if p != null else Vector2.DOWN).normalized()
	if aim == Vector2.ZERO:
		aim = Vector2.DOWN
	var n := Tuning.raster_vsync_fan_n + wide * 2
	var g := KernelFoe.game_of()
	for r in rows:
		var speed := Tuning.raster_frag_speed * (1.0 - 0.14 * r)
		for i in n:
			var dir := aim.rotated((i - (n - 1) / 2.0) * Tuning.raster_vsync_fan_spread)
			if real:
				RasterFoe.frag_at(mouth, dir, speed, 0.0)
			else:
				outlines.append({"at": mouth, "vel": dir * speed * CardFoes.shot_speed(g.stage_no if g != null else 4)})
	if real:
		fans += 1
	else:
		outline_fans += 1


## The BACK copy's fragments fly on and are gone at the walls: they touch nothing.
func _tick_outlines(delta: float) -> void:
	var f := StageRoom.floor_rect()
	for o in outlines.duplicate():
		o["at"] = (o["at"] as Vector2) + (o["vel"] as Vector2) * delta
		if not f.has_point(o["at"]):
			outlines.erase(o)


## Phase 2: a tick of the SWAP beat.
func _tick_beat(p: Node2D) -> void:
	_left = Tuning.raster_vsync_tick * RunState.rules.enemy_cooldown_mult
	beat += 1
	if beat < 4:
		_fire(p, global_position, true, 1, beat - 1)
		_fire(p, back_at(), false, 1, beat - 1)
		attacks_done.append(FAN)
		return
	# The 4th tick: they trade places. The real body is always the FRONT one.
	beat = 0
	swaps += 1
	var g := KernelFoe.game_of()
	if g != null:
		KitFx.play(g.world, "fx_poof", global_position, 16.0)
	post = 1 - post
	global_position = point_at(POSTS[post])
	velocity = Vector2.ZERO
	_safe = Tuning.raster_vsync_swap_safe
	attacks_done.append(SWAP)


func _check_phase() -> void:
	if act == Act.ENTER or act == Act.SHIFT or act == Act.DEAD:
		return
	if (phase == 1 and health.hp_ratio <= Tuning.raster_vsync_phase2) or (phase == 2 and health.hp_ratio <= Tuning.raster_vsync_phase3):
		phase += 1
		act = Act.SHIFT
		_left = Tuning.raster_vsync_shift
		visual.telegraph = 0.0
		beam_y = INF
		gaps.clear()
		back = false
		outlines.clear()
		var g := KernelFoe.game_of()
		if g != null:
			KitFx.play(g.world, "fx_poof", global_position, 22.0)


## What the mascot says when this phase starts (CardGame reads it instead of its plain line).
func phase_line() -> String:
	return "TWO OF THEM! ONE IS A PICTURE." if phase == 2 else "IT IS DROPPING FRAMES!"


## The shift is over: the phase's first beat.
func _begin_phase() -> void:
	_cycle = 0
	_fans_left = 0
	if phase == 2:
		# The FRONT takes the post nearer to where it is; the BACK appears on the other.
		post = 0 if global_position.x <= StageRoom.floor_rect().get_center().x else 1
		back = true
		beat = 0
		tells_shown.append(SWAP)
		act = Act.BEAT
		_left = Tuning.raster_vsync_tick
		return
	# Phase 3: the nearest spot, then the cycle (a SCAN first).
	var best := 0
	for i in SPOTS.size():
		# M111b: `<=`: of a spot's two places in the cycle the later one, so its first hops go west.
		if absf(point_at(SPOTS[i]).x - global_position.x) <= absf(point_at(SPOTS[best]).x - global_position.x):
			best = i
	spot = best
	global_position = point_at(SPOTS[spot])
	velocity = Vector2.ZERO
	act = Act.IDLE
	_left = Tuning.raster_vsync_idle * 0.5


## It glides along the top of the room: toward the player's column (phase 1), to its post
## (phase 2). Phase 3 never glides (it hops). Held on the floor.
func _move(delta: float, p: Node2D) -> void:
	if phase == 3 and act != Act.SHIFT:
		return
	var f := StageRoom.floor_rect()
	var lo := f.position + HALF + Vector2(8, 8)
	var hi := f.end - HALF - Vector2(8, 8)
	var want := Vector2(global_position.x, hover_y())
	if phase == 2 and act == Act.BEAT:
		want = point_at(POSTS[post])
	elif phase == 1 and p != null and act != Act.ENTER:
		want.x = p.global_position.x
	var to := want.clamp(lo, hi) - global_position
	var v := to.limit_length(Tuning.raster_vsync_speed) if to.length() > 4.0 else Vector2.ZERO
	if act == Act.SHIFT or act == Act.FAN_TELL:
		v = Vector2.ZERO
	velocity = velocity.move_toward(v, Tuning.raster_vsync_accel * delta)
	move_and_slide()
	global_position = global_position.clamp(f.position + HALF, f.end - HALF)


## Its body hurts on touch (not while it boots, shifts, or just after a swap or a hop).
func _touch(p: Node2D) -> void:
	if p == null or _safe > 0.0 or act == Act.ENTER or act == Act.SHIFT:
		return
	if Rect2(global_position - HALF, HALF * 2.0).grow(6.0).has_point(p.global_position) and _hurt(p):
		touches += 1
		var pm := Component.find(p, Mover) as Mover
		if pm != null:
			pm.knockback((p.global_position - global_position).normalized() * Tuning.player_hit_knockback)


func _hurt(p: Node2D) -> bool:
	var pm := Component.find(p, Mover) as Mover
	if pm != null and pm.is_airborne():
		return false
	var hp := Component.find(p, Health) as Health
	return hp != null and hp.take(DamageInfo.make(1.0, &"contact", &"enemy", global_position))


# --- sound ----------------------------------------------------------------------------------------

## CardSound: it tells now (the VIRUS's tell sounds its attacks borrow).
func telling() -> bool:
	return act == Act.GAP_TELL or act == Act.FAN_TELL


## The VIRUS's sounds its attacks borrow (CardSound: boss_tell_<x>, boss_fire_<x>).
func sound_of(what: StringName) -> String:
	match what:
		FAN:
			return "ring"
		SWAP:
			return "charge"
	return "corrupt"


var attack: String:
	get:
		match act:
			Act.GAP_TELL:
				return "corrupt"
			Act.FAN_TELL:
				return "ring"
		return ""


# --- marks ------------------------------------------------------------------------------------------

## The beam's tell (0..1 while the gaps show, 1 once it runs).
func scan_u() -> float:
	if act == Act.GAP_TELL:
		return clampf(1.0 - _left / maxf(_tell_full, 0.001), 0.0, 1.0)
	return 1.0


## For HeapMarks (the floor, everybody): the beam, its gaps, phase 3's next two bands.
func heap_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if act == Act.GAP_TELL or act == Act.SWEEP:
		var nxt: Array[float] = []
		if phase == 3:
			for n in [1, 2]:
				nxt.append(maxf(beam_y, StageRoom.floor_rect().position.y - beam_th()) + n * beam_th())
		out.append({"kind": "scan", "y": beam_y, "th": beam_th(), "gaps": gaps.duplicate(), "u": scan_u(),
			"live": act == Act.SWEEP, "next": nxt})
	return out


## For RasterMarks (over the bodies, everybody): the BACK copy, the SWAP meter and the plates, the
## outlines; phase 3's afterimages and its frame counter.
func raster_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if act == Act.DEAD:
		return out
	if back:
		var b := back_at()
		out.append({"kind": "holo", "look": card_look, "at": b, "ground": kit_ground, "a": 0.6, "frame": 2 if visual.telegraph > 0.02 else -1})
		out.append({"kind": "swap", "from": global_position, "to": b, "beat": beat,
			"u": clampf(1.0 - _left / maxf(Tuning.raster_vsync_tick, 0.001), 0.0, 1.0)})
		out.append({"kind": "plate", "text": "FRONT", "at": global_position + Vector2(0, kit_ground + 24.0), "dim": false})
		out.append({"kind": "plate", "text": "BACK", "at": b + Vector2(0, kit_ground + 24.0), "dim": true})
	if not outlines.is_empty():
		out.append({"kind": "outlines", "shots": outlines})
	if phase == 3 and act != Act.SHIFT:
		var nx := next_spots()
		for i in nx.size():
			out.append({"kind": "holo", "look": card_look, "at": nx[i], "ground": kit_ground, "a": 0.45 / (i + 1), "frame": 0})
		var f := StageRoom.floor_rect()
		out.append({"kind": "plate", "text": "12 FPS", "at": Vector2(f.position.x + 96.0, f.position.y + 30.0), "dim": false, "red": true})
	return out


## For Anticipation: the beam's rows outside the gaps (as lanes down the room), the fan's lines.
func card_tells() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var f := StageRoom.floor_rect()
	if act == Act.GAP_TELL or act == Act.SWEEP:
		for q in gaps:
			out.append({"kind": "spot", "at": Vector2(q.x + q.y / 2.0, f.get_center().y)})
	if act == Act.FAN_TELL:
		var p := EnemyCommon.find_player(self)
		if p != null:
			out.append({"kind": "lane", "from": global_position + GUN, "to": p.global_position})
	return out
