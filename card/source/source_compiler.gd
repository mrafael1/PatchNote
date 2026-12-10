class_name CompilerBoss
extends CharacterBody2D
## M112b THE COMPILER (stage 6's boss, the run's last; v21 stages_design.md 5): a press with a
## hopper, a face screen and an output chute. Fixed cycles that aim at the player: no stream is
## drawn.
##   ENTRANCE: it reads the run as a build log, a line every Tuning.source_compiler_line_s: a
##     header, one line a slotted module in bay order (that bay is framed on the card while its
##     line prints; "OK", or "WARN: OC +1" for an overclocked one), then the kill count. Each
##     overclocked module adds an armour plate (source_compiler_plate_hp each, at most
##     source_compiler_plates_max): the HP behind takes nothing while a plate stands. Nothing
##     lands on it and it is no target until the log is read.
##   phase 1 LEX (100-65%): glyph volleys from its chute, one fan shape a glyph, in order:
##     ";" three quick aimed fans of 3; "{" one wide slow fan; "}" a full ring. Each is told
##     source_compiler_tell (x kernel_tell, frame 2).
##   shift (65%, 30%): source_compiler_shift without damage either way.
##   phase 2 LINK (65-30%): a conveyor runs from its chute round a drive gear (CompilerGear). A
##     BUILD bar on the north wall fills a quarter every source_compiler_build_s; at each quarter
##     a wave of source_compiler_wave enemies comes off the belt's end (SPOTs first), built from
##     the tag of the player's most-used module (`most_used`: the first slotted module in bay
##     order: the card keeps no usage tally; BY_TAG; an empty card: FALLBACK). Its enemies drop
##     no bits and are plain. With source_compiler_adds_max of them standing the bar waits at the
##     mark. A hit on the lit gear stalls the bar source_compiler_stall; then the gear is dark
##     source_compiler_gear_cool. It still throws ";" and "{" volleys, further apart.
##   phase 3 RELEASE (30-0%): the clean 1.0 build (a white case, mint trim). The belt, the gear
##     and every enemy it built are gone; it stands in the room's middle. Two rings of glyphs turn
##     round the middle, one each way, with gaps (they come in as outlines, then hurt on touch).
##     In turn: a 3-LANE fan from its chute (the middle one through the player), then a dash down
##     a LANE through the player; it rests where it stopped, then walks back.
## What it shows goes through `heap_marks()` (the floor: LANEs, SPOTs), `source_marks()` (the
## floor: the belt, the rings' paths), `raster_marks()` (over the bodies: the log, the BUILD bar,
## the plates, the tags, the ring glyphs) and `card_tells()` (Anticipation). The run watches
## `phase`, `attacks_done` and `phase_mark`. `end_look()` is the frame the end ejects.

enum Act { ENTER, SHIFT, IDLE, LEX_TELL, LEX, LANE_TELL, LANES, DASH_TELL, DASH, REST, BACK, DEAD }

const SEMI := &"semi"
const OPEN := &"open"
const CLOSE := &"close"
const WAVE := &"wave"
const LANE3 := &"lanes"
const DASH_A := &"dash"
const LEX_ORDER: Array[StringName] = [SEMI, OPEN, CLOSE]
const LINK_ORDER: Array[StringName] = [SEMI, OPEN]
const REL_ORDER: Array[StringName] = [LANE3, DASH_A]
const GLYPH := {SEMI: ";", OPEN: "{", CLOSE: "}"}
const HALF := Vector2(120, 78)         ## half its body box
## What a wave is built of, by the tag of the player's most-used module (the kinds in turn).
const BY_TAG := {"LOOT": ["phisher"], "FORGE": ["todo"], "CONTROL": ["firewall"], "TIME": ["lagspike"],
	"MOVE": ["zfighter"], "RISK": ["overheat"], "MAP": ["tear"], "CHAOS": ["zfighter", "overheat", "phisher"]}
const FALLBACK: Array = ["todo"]       ## an empty card, an unknown tag
## The conveyor, world px from its post: out of the chute, round the gear (point 2), to its end.
const BELT: Array[Vector2] = [Vector2(0, 96), Vector2(0, 200), Vector2(459, 200), Vector2(459, 370), Vector2(120, 370)]
const GEAR_AT := 2
## Where a wave's enemies come in, from the belt's end.
const WAVE_SPOTS: Array[Vector2] = [Vector2(-80, -20), Vector2(0, -90), Vector2(-175, -75)]
## RELEASE's rings: half width, half height, slots, turn (x source_compiler_ring_turn), glyph.
## Of every 7 slots the last 2 are a gap.
const RINGS: Array = [[360.0, 270.0, 28, 1.0, ";"], [210.0, 156.0, 18, -1.4, "{"]]

var kind: StringName = &"enemy"
var generation := 0
var from_spawner := false
var card_look := "compiler"
var card_boss := true                  ## the run reads it
var card_plain := true
var kit_ground := 99.0
var kit_hit := Rect2(-126, -99, 252, 198)
var phase := 1
## The HUD's bar mark: the next phase's HP.
var phase_mark: float:
	get:
		return Tuning.source_compiler_phase2 if phase == 1 else (Tuning.source_compiler_phase3 if phase == 2 else 0.0)
var act: Act = Act.ENTER
var attacks_done: Array[StringName] = []
var tells_shown: Array[StringName] = []
var tick_n := 0
var post := Vector2.ZERO               ## where it stands in phases 1 and 2
# The entrance.
var header := ""
var log_rows: Array = []               ## [left, right, the right word's ramp, bay (-1: none)]
var log_shown := 0
var count := 0                         ## the run's kill count as it came in
var plates := 0
var plate_left := 0.0
var plates_broken := 0
# LEX.
var told: StringName = &""             ## the volley told or running
var volleys := 0
var glyphs_fired := {";": 0, "{": 0, "}": 0}
# LINK.
var build := 0.0                       ## the BUILD bar (0..1; it starts again after a full one)
var waves := 0
var adds: Array[Node] = []
var adds_made := 0
var gear: Node = null
var stalled_left := 0.0
var gear_cool := 0.0
var stalls := 0
var waiting := false                   ## the bar waits at its mark (too many of its enemies stand)
# RELEASE.
var ring_angle: Array[float] = [0.0, 0.0]
var rings_u := 0.0                     ## 0..1: the rings come in; they hurt at 1
var ring_hits := 0
var lanes: Array = []                  ## the 3-LANE fan: [[from, to]]
var lane_hits := 0
var lane_to := Vector2.ZERO            ## the dash's end
var dashes := 0
var touches := 0
var _left := 0.0
var _tell_full := 1.0
var _cycle := 0
var _bursts := 0
var _gap := 0.0
var _enter_t := 0.0
var _lanes_hit := false
var _flip := false

@onready var health: Health = $Health
@onready var visual: RectVisual = $Visual


func _ready() -> void:
	health.base_max_hp = Tuning.source_compiler_hp
	health.guard = _guard
	health.died.connect(_on_died)
	RunState.register_entity(self, kind)
	collision_layer = 4
	collision_mask = 1
	post = global_position
	_read_card()
	plate_left = Tuning.source_compiler_plate_hp
	var g := KernelFoe.game_of()
	if g != null and g.perch != null:
		g.perch.say("IT IS READING YOUR BUILD.\nEVERY MODULE. EVERY KILL.", KitArt.BLOB_SURPRISED)


## The build log: the header, a row a slotted module in bay order, the kill count; a plate an
## overclocked module.
func _read_card() -> void:
	var g := KernelFoe.game_of()
	count = g.kills if g != null else 0
	header = "> build run_%04d" % posmod(RunState.run_seed, 10000)
	log_rows.clear()
	var oc := 0
	var card: GameCard = g.card if g != null else null
	if card != null:
		for i in card.size():
			var m := card.at(i)
			if m == null:
				continue
			var hot := m.state >= CardModule.OVERCLOCKED
			if hot:
				oc += 1
			log_rows.append([m.id + ".gd", "WARN: OC +1" if hot else "OK", "orange" if hot else "mint", i])
	log_rows.append(["kills: %d" % count, "", "bone", -1])
	plates = mini(oc, Tuning.source_compiler_plates_max)


## How long the entrance lasts: every line, then the full log held.
func entrance_s() -> float:
	return (log_rows.size() + 1) * Tuning.source_compiler_line_s + Tuning.source_compiler_log_hold


## The module the player used most: the card keeps no usage tally, so the first slotted module
## in bay order ({id, tag}; an empty card: {"", "GUN"}).
func most_used() -> Dictionary:
	var g := KernelFoe.game_of()
	var card: GameCard = g.card if g != null else null
	if card != null:
		for i in card.size():
			var m := card.at(i)
			if m != null:
				return {"id": m.id, "tag": CardModules.tag_of(m.id)}
	return {"id": "", "tag": "GUN"}


## The enemy kinds a wave is built of now.
func wave_kinds() -> Array:
	return BY_TAG.get(String(most_used()["tag"]), FALLBACK)


# --- damage ----------------------------------------------------------------------------------------

## Health.guard: nothing lands while it reads, shifts or is dead; a standing plate soaks the hit.
func _guard(info: DamageInfo) -> bool:
	if info.faction != &"player":
		return false
	if act == Act.ENTER or act == Act.SHIFT or act == Act.DEAD:
		return true
	if plates > 0:
		plate_left -= info.amount
		if plate_left <= 0.0:
			plates -= 1
			plates_broken += 1
			plate_left = Tuning.source_compiler_plate_hp
			var g := KernelFoe.game_of()
			if g != null:
				KitFx.play(g.world, "fx_poof", global_position, 16.0)
		return true
	return false


func _on_died(_info: DamageInfo) -> void:
	card_look = end_look()
	act = Act.DEAD
	visual.telegraph = 0.0
	lanes.clear()
	_set_bay(-1)
	queue_free()


## The frame the end ejects (CardGame._boss_down): its screen dark.
func end_look() -> String:
	return "compiler_release_off" if phase == 3 else "compiler_off"


## M79d (EnemyCommon.targetable): no target while it reads the card or once it is dead.
func targetable() -> bool:
	return act != Act.ENTER and act != Act.DEAD


# --- the room ---------------------------------------------------------------------------------------

## The chute's mouth.
func mouth() -> Vector2:
	return global_position + Vector2(0, 54)


## The room's middle: where it stands in phase 3, what the rings turn round.
static func middle() -> Vector2:
	return StageRoom.floor_rect().get_center()


## The conveyor's points (world px).
func belt() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for o in BELT:
		out.append(post + o)
	return out


func gear_at() -> Vector2:
	return post + BELT[GEAR_AT]


## Where the `i`th enemy of a wave comes in.
func wave_spot(i: int) -> Vector2:
	return HeapFoe.inside(post + BELT[BELT.size() - 1] + WAVE_SPOTS[i % WAVE_SPOTS.size()], 40.0)


## True while a hit on the gear stalls the belt.
func gear_lit() -> bool:
	return phase == 2 and act != Act.SHIFT and act != Act.DEAD and stalled_left <= 0.0 and gear_cool <= 0.0


## The gear was hit: the BUILD bar stalls. False when it cannot be stalled now.
func stall() -> bool:
	if not gear_lit():
		return false
	stalled_left = Tuning.source_compiler_stall
	stalls += 1
	var g := KernelFoe.game_of()
	if g != null:
		KitFx.play(g.world, "fx_spark", gear_at(), 20.0)
	return true


func alive_adds() -> int:
	adds = adds.filter(func(t: Variant) -> bool:
		if not is_instance_valid(t) or t.is_queued_for_deletion():
			return false
		var h := Component.find(t, Health) as Health
		return h != null and not h.dead)
	return adds.size()


## Ring `r`'s glyphs now: [world px].
func ring_points(r: int) -> Array[Vector2]:
	var ring: Array = RINGS[r]
	var n := int(ring[2])
	var c := middle()
	var out: Array[Vector2] = []
	for i in n:
		if i % 7 > 4:
			continue
		var a := TAU * i / n + ring_angle[r]
		out.append(c + Vector2(cos(a) * float(ring[0]), sin(a) * float(ring[1])))
	return out


## Where a dash from `from` at `target` ends: by the wall behind the target, its half box off
## it, under no HUD corner.
static func dash_end(from: Vector2, target: Vector2) -> Vector2:
	var dir := (target - from).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.DOWN
	var f := StageRoom.floor_rect().grow_individual(-HALF.x, -HALF.y, -HALF.x, -HALF.y)
	var start := from.clamp(f.position, f.end)
	var t := 4000.0
	if dir.x > 0.001:
		t = minf(t, (f.end.x - start.x) / dir.x)
	elif dir.x < -0.001:
		t = minf(t, (f.position.x - start.x) / dir.x)
	if dir.y > 0.001:
		t = minf(t, (f.end.y - start.y) / dir.y)
	elif dir.y < -0.001:
		t = minf(t, (f.position.y - start.y) / dir.y)
	return SourceFoe.hud_clear((start + dir * maxf(0.0, t)).clamp(f.position, f.end), from)


# --- the tick --------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if act == Act.DEAD:
		return
	tick_n += 1
	_left -= delta
	var p := EnemyCommon.find_player(self)
	_check_phase()
	if phase == 2 and act != Act.SHIFT:
		_link(delta)
	if phase == 3 and act != Act.SHIFT:
		_turn_rings(delta, p)
	match act:
		Act.ENTER:
			_enter(delta)
		Act.SHIFT:
			visual.telegraph = 0.0
			if phase == 3:
				global_position = global_position.move_toward(middle(), Tuning.source_compiler_back * 1.5 * delta)
			if _left <= 0.0:
				_begin_phase()
		Act.IDLE:
			visual.telegraph = 0.0
			if _left <= 0.0:
				_next(p)
		Act.LEX_TELL, Act.LANE_TELL, Act.DASH_TELL:
			visual.telegraph = clampf(1.0 - _left / _tell_full, 0.05, 1.0)
			if _left <= 0.0:
				_go(p)
		Act.LEX:
			visual.telegraph = 1.0
			_gap -= delta
			while _gap <= 0.0 and _bursts > 0:
				_gap += maxf(Tuning.source_compiler_semi_gap, 0.02)
				_bursts -= 1
				_fire(told, p)
			if _bursts <= 0:
				attacks_done.append(told)
				volleys += 1
				_idle()
		Act.LANES:
			visual.telegraph = 1.0
			if p != null and not _lanes_hit:
				for l: Array in lanes:
					if KernelFoe.near_line(p.global_position, l[0], l[1], Tuning.source_compiler_lane_w) and _hurt(p):
						_lanes_hit = true
						lane_hits += 1
						break
			if _left <= 0.0:
				lanes.clear()
				attacks_done.append(LANE3)
				_idle()
		Act.DASH:
			visual.telegraph = 0.0
			global_position = global_position.move_toward(lane_to, Tuning.source_compiler_dash * delta)
			if global_position.distance_to(lane_to) < 1.0:
				global_position = lane_to
				attacks_done.append(DASH_A)
				act = Act.REST
				_left = Tuning.source_compiler_rest
				var g := KernelFoe.game_of()
				if g != null:
					KitFx.play(g.world, "fx_poof", global_position, 14.0)
		Act.REST:
			visual.telegraph = 0.0
			if _left <= 0.0:
				act = Act.BACK
		Act.BACK:
			visual.telegraph = 0.0
			global_position = global_position.move_toward(middle(), Tuning.source_compiler_back * delta)
			if global_position.distance_to(middle()) < 1.0:
				global_position = middle()
				_idle()
	_touch(p)


## The entrance: the log prints a line at a time; the bay of the line just printed is framed.
func _enter(delta: float) -> void:
	_enter_t += delta
	var n := clampi(int(_enter_t / maxf(Tuning.source_compiler_line_s, 0.01)), 0, log_rows.size())
	if n != log_shown:
		log_shown = n
		_set_bay(int((log_rows[n - 1] as Array)[3]) if n > 0 else -1)
	if _enter_t >= entrance_s():
		_set_bay(-1)
		_idle()
		_left *= 0.5


func _set_bay(bay: int) -> void:
	var g := KernelFoe.game_of()
	if g != null and g.offline_veil != null:
		g.offline_veil.build_bay = bay


func _idle() -> void:
	visual.telegraph = 0.0
	act = Act.IDLE
	var base := Tuning.source_compiler_link_idle if phase == 2 else Tuning.source_compiler_idle
	_left = base * RunState.rules.enemy_cooldown_mult


func _tell(a: Act, what: StringName) -> void:
	told = what
	tells_shown.append(what)
	act = a
	_tell_full = KernelFoe.ktell(Tuning.source_compiler_tell)
	_left = _tell_full
	visual.telegraph = 0.05   # frame 2 from the tell's first tick


## The next attack of the phase's cycle.
func _next(p: Node2D) -> void:
	var order: Array[StringName] = LEX_ORDER if phase == 1 else (LINK_ORDER if phase == 2 else REL_ORDER)
	var what := order[_cycle % order.size()]
	_cycle += 1
	var aim := p.global_position if p != null else middle() + Vector2(0, 200)
	match what:
		LANE3:
			lanes.clear()
			var from := mouth()
			var dir := (aim - from).normalized()
			if dir == Vector2.ZERO:
				dir = Vector2.DOWN
			for k: float in [-1.0, 0.0, 1.0]:
				lanes.append([from, NetworkPing.floor_exit(from, dir.rotated(k * Tuning.source_compiler_lane_arc))])
			_tell(Act.LANE_TELL, what)
		DASH_A:
			lane_to = dash_end(global_position, aim)
			_tell(Act.DASH_TELL, what)
		_:
			_tell(Act.LEX_TELL, what)


## The told attack goes off.
func _go(_p: Node2D) -> void:
	match act:
		Act.LEX_TELL:
			act = Act.LEX
			_bursts = Tuning.source_compiler_semi_bursts if told == SEMI else 1
			_gap = 0.0
		Act.LANE_TELL:
			act = Act.LANES
			_left = Tuning.source_compiler_lane_s
			_lanes_hit = false
		Act.DASH_TELL:
			act = Act.DASH
			dashes += 1


## One burst of the glyph volley `what`: each glyph its own fan shape.
func _fire(what: StringName, p: Node2D) -> void:
	var from := mouth()
	var aim := ((p.global_position if p != null else from + Vector2.DOWN) - from).normalized()
	if aim == Vector2.ZERO:
		aim = Vector2.DOWN
	var ch := String(GLYPH[what])
	var dirs: Array[Vector2] = []
	var speed := -1.0
	match what:
		SEMI:
			for k: float in [-1.0, 0.0, 1.0]:
				dirs.append(aim.rotated(k * 0.13))
		OPEN:
			var n := maxi(2, Tuning.source_compiler_open_n)
			var arc := deg_to_rad(Tuning.source_compiler_open_arc)
			for i in n:
				dirs.append(aim.rotated(-arc / 2.0 + arc * i / (n - 1)))
			speed = Tuning.source_compiler_open_speed
		CLOSE:
			var m := maxi(3, Tuning.source_compiler_close_n)
			_flip = not _flip
			for i in m:
				dirs.append(Vector2.from_angle(TAU * (i + (0.5 if _flip else 0.0)) / m))
			speed = Tuning.source_compiler_close_speed
	for d in dirs:
		if SourceFoe.glyph_at(from, d, ch, speed, 24.0) != null:
			glyphs_fired[ch] = int(glyphs_fired[ch]) + 1


## LINK: the BUILD bar, its waves, the gear's stall.
func _link(delta: float) -> void:
	if stalled_left > 0.0:
		stalled_left -= delta
		if stalled_left <= 0.0:
			stalled_left = 0.0
			gear_cool = Tuning.source_compiler_gear_cool
		return
	gear_cool = maxf(0.0, gear_cool - delta)
	var mark := next_mark()
	var rate := delta / maxf(Tuning.source_compiler_build_s * 4.0 * RunState.rules.enemy_cooldown_mult, 0.01)
	var due := build + rate >= mark - 0.00001
	waiting = due and alive_adds() >= Tuning.source_compiler_adds_max
	if waiting:
		build = mark
		return
	build += rate
	if due:
		_ship()
		build = 0.0 if mark >= 1.0 else mark


## The mark the bar fills to next (0.25, 0.5, 0.75, 1.0).
func next_mark() -> float:
	return (waves % 4 + 1) * 0.25


## Seconds until the next wave ships (INF while stalled or waiting).
func wave_in() -> float:
	if phase != 2 or act == Act.SHIFT or stalled_left > 0.0 or waiting:
		return INF
	return (next_mark() - build) * Tuning.source_compiler_build_s * 4.0 * RunState.rules.enemy_cooldown_mult


## A wave comes off the belt: source_compiler_wave enemies of the tag's kinds, at the belt's end.
func _ship() -> void:
	var g := KernelFoe.game_of()
	var kinds := wave_kinds()
	var stage_no := g.stage.stage_no if g != null and g.stage != null else 6
	for i in Tuning.source_compiler_wave:
		var at := wave_spot(i)
		var foe := CardFoes.spawn(String(kinds[i % kinds.size()]), at, stage_no)
		if foe == null:
			continue
		foe.set(&"card_no_bits", true)
		foe.set(&"card_plain", true)
		foe.set_meta(&"card_built", String(most_used()["tag"]))
		adds.append(foe)
		adds_made += 1
		if g != null:
			KitFx.play(g.world, "fx_poof", at, 14.0)
	waves += 1
	attacks_done.append(WAVE)


## RELEASE: the rings come in, turn, and hurt on touch.
func _turn_rings(delta: float, p: Node2D) -> void:
	rings_u = minf(1.0, rings_u + delta / maxf(Tuning.source_compiler_ring_in, 0.01))
	for r in RINGS.size():
		ring_angle[r] = wrapf(ring_angle[r] + Tuning.source_compiler_ring_turn * float((RINGS[r] as Array)[3]) * delta, 0.0, TAU)
	if p == null or rings_u < 1.0:
		return
	for r in RINGS.size():
		for at in ring_points(r):
			if at.distance_to(p.global_position) <= Tuning.source_compiler_ring_r + 9.0:
				if _hurt(p):
					ring_hits += 1
				return


func _check_phase() -> void:
	if act == Act.ENTER or act == Act.SHIFT or act == Act.DEAD:
		return
	if (phase == 1 and health.hp_ratio <= Tuning.source_compiler_phase2) or (phase == 2 and health.hp_ratio <= Tuning.source_compiler_phase3):
		phase += 1
		act = Act.SHIFT
		_left = Tuning.source_compiler_shift
		_cycle = 0
		visual.telegraph = 0.0
		lanes.clear()
		var g := KernelFoe.game_of()
		if g != null:
			KitFx.play(g.world, "fx_poof", global_position, 22.0)
		if phase == 3:
			_unlink()


## Phase 2 ends: the gear and every enemy it built go (no kill, no bits).
func _unlink() -> void:
	var g := KernelFoe.game_of()
	var gone: Array = adds.duplicate()
	gone.append(gear)
	for t: Variant in gone:
		if not is_instance_valid(t) or (t as Node).is_queued_for_deletion():
			continue
		var n := t as Node
		if g != null and n is Node2D:
			KitFx.play(g.world, "fx_poof", (n as Node2D).global_position, 10.0)
		if n.get_parent() != null:
			n.get_parent().remove_child(n)
		n.queue_free()
	adds.clear()
	gear = null
	stalled_left = 0.0
	if g != null:
		g._end_gravity()   # no room bugs in the clean build


## What the mascot says when this phase starts (CardGame reads it instead of its plain line).
func phase_line() -> String:
	return "IT BUILDS ENEMIES FROM YOUR CARD!\nSHOOT THE GEAR TO STALL IT." if phase == 2 else "THE CLEAN BUILD. V1.0.\nNO BUGS LEFT. JUST IT."


## The shift is over: the phase's first beat.
func _begin_phase() -> void:
	if phase == 2:
		build = 0.0
		gear = SourceFoes.spawn("gear", gear_at(), {&"boss": self})
	elif phase == 3:
		card_look = "compiler_release"
		global_position = middle()
		var kit := get_node_or_null(^"Kit") as KitActor
		if kit != null:
			kit.look = card_look
	_idle()
	_left *= 0.5


## Its body hurts on touch (not while it reads or shifts).
func _touch(p: Node2D) -> void:
	if p == null or act == Act.ENTER or act == Act.SHIFT:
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
	return act == Act.LEX_TELL or act == Act.LANE_TELL or act == Act.DASH_TELL


## The VIRUS's sounds its attacks borrow (CardSound: boss_tell_<x>, boss_fire_<x>).
func sound_of(what: StringName) -> String:
	match what:
		DASH_A:
			return "charge"
		LANE3, WAVE:
			return "corrupt"
	return "ring"


var attack: String:
	get:
		match act:
			Act.LEX_TELL:
				return "ring"
			Act.LANE_TELL:
				return "corrupt"
			Act.DASH_TELL:
				return "charge"
		return ""


# --- marks ------------------------------------------------------------------------------------------

func tell_u() -> float:
	if telling():
		return clampf(1.0 - _left / maxf(_tell_full, 0.001), 0.0, 1.0)
	return 1.0


## True while the next wave's SPOTs show.
func wave_told() -> bool:
	return wave_in() <= KernelFoe.ktell(Tuning.source_compiler_wave_tell)


## For HeapMarks (the floor, everybody): the fan's LANEs, the dash's LANE, a wave's SPOTs.
func heap_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if act == Act.LANE_TELL or act == Act.LANES:
		for l: Array in lanes:
			out.append({"kind": "lane", "from": l[0], "to": l[1], "u": tell_u()})
	if act == Act.DASH_TELL or act == Act.DASH:
		out.append({"kind": "lane", "from": global_position, "to": lane_to, "u": tell_u(), "w": HALF.y * 0.8})
	if wave_told():
		for i in Tuning.source_compiler_wave:
			out.append({"kind": "spot", "at": wave_spot(i)})
	return out


## For SourceMarks (the floor, everybody): the conveyor, the rings' paths.
func source_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if act == Act.DEAD:
		return out
	if phase == 2 and act != Act.SHIFT:
		out.append({"kind": "belt", "points": belt(), "run": stalled_left <= 0.0 and not waiting})
	if phase == 3 and act != Act.SHIFT:
		for ring: Array in RINGS:
			out.append({"kind": "oval", "at": middle(), "rx": float(ring[0]), "ry": float(ring[1])})
	return out


## A point `d` px along the belt from its start (clamped to its end).
func belt_point(d: float) -> Vector2:
	var pts := belt()
	var left := maxf(0.0, d)
	for i in pts.size() - 1:
		var seg := pts[i].distance_to(pts[i + 1])
		if left <= seg:
			return pts[i].lerp(pts[i + 1], left / maxf(seg, 0.001))
		left -= seg
	return pts[pts.size() - 1]


func belt_len() -> float:
	var pts := belt()
	var n := 0.0
	for i in pts.size() - 1:
		n += pts[i].distance_to(pts[i + 1])
	return n


## For RasterMarks (over the bodies, everybody): the build log, the plates, the BUILD bar, the
## wave riding the belt, the tags on what it built, the STALLED plate, the ring glyphs, "V1.0".
func raster_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if act == Act.DEAD:
		return out
	var f := StageRoom.floor_rect()
	if act == Act.ENTER:
		var rows := log_rows
		var shown := log_shown
		var head := header
		out.append({"kind": "buf", "key": "compiler_log|%s|%d|%d" % [head, rows.size(), shown],
			"make": func() -> KitBuf: return KitSource.build_log(head, rows, shown),
			"at": Vector2(f.position.x + 300.0, post.y + 90.0)})
	if plates > 0:
		var n := plates
		var frac := clampf(plate_left / maxf(Tuning.source_compiler_plate_hp, 0.01), 0.0, 1.0)
		out.append({"kind": "buf", "key": "compiler_plates|%d|%d" % [n, roundi(frac * 8.0)],
			"make": func() -> KitBuf: return KitRoot.plates(n, roundi(frac * 8.0) / 8.0), "at": global_position + Vector2(0, -kit_ground - 15.0)})
	if phase == 2 and act != Act.SHIFT:
		var u := roundi(build * 100.0)
		var held := stalled_left > 0.0
		out.append({"kind": "buf", "key": "compiler_build|%d|%d" % [u, int(held)],
			"make": func() -> KitBuf: return KitSource.build_bar(u / 100.0, held), "at": Vector2(f.get_center().x - 130.0, f.position.y + 45.0)})   # clear of the minimap
		# The wave on its way: three wireframes ride the belt toward its end as the quarter fills.
		var q := clampf((build - (next_mark() - 0.25)) / 0.25, 0.0, 1.0)
		var step := 0 if q < 0.4 else (1 if q < 0.75 else 2)
		var total := belt_len()
		for i in Tuning.source_compiler_wave:
			var d := q * total - i * 75.0
			if d <= 0.0:
				continue
			out.append({"kind": "buf", "key": "compiler_wire|%d" % step,
				"make": func() -> KitBuf: return KitArt.sprite("todo_wire%d" % step, 0), "at": belt_point(d) + Vector2(0, -24), "a": 0.9})
		if held:
			out.append({"kind": "plate", "text": "STALLED %d S" % ceili(stalled_left), "at": gear_at() + Vector2(0, -66), "dim": false})
		var tag := String(most_used()["tag"])
		for t in adds:
			if is_instance_valid(t) and not (t as Node).is_queued_for_deletion() and t is Node2D:
				out.append({"kind": "buf", "key": "compiler_tag|" + tag,
					"make": func() -> KitBuf: return KitKernel.tag_badge(tag if tag != "GUN" else "NONE"),
					"at": (t as Node2D).global_position + Vector2(0, -66)})
	if phase == 3 and act != Act.SHIFT:
		var fr := 0 if SaveGame.reduce_flashing() else int(RunState.real_time() * 4.0) % 2
		for r in RINGS.size():
			var gname: String = KitSource.GLYPHS[String((RINGS[r] as Array)[4])]
			for at in ring_points(r):
				out.append({"kind": "buf", "key": "compiler_ring|%s|%d" % [gname, fr],
					"make": func() -> KitBuf: return KitArt.sprite(gname, fr), "at": at, "a": 1.0 if rings_u >= 1.0 else 0.4})
		out.append({"kind": "plate", "text": "V1.0", "at": global_position + Vector2(0, -kit_ground - (36.0 if plates > 0 else 15.0)), "dim": false})
	return out


## For Anticipation: the fan's lanes, the dash's lane, a wave's spots, the rings' zones.
func card_tells() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m in heap_marks():
		match String(m["kind"]):
			"lane":
				out.append({"kind": "lane", "from": m["from"], "to": m["to"]})
			"spot":
				out.append({"kind": "spot", "at": m["at"]})
	return out
