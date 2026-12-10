class_name DdosBoss
extends CharacterBody2D
## M111b DDOS.EXE, the host (stage 5's boss; v21 stages_design.md 4): a server tower with a face,
## plugged into a socket in the middle of the room. Fixed cycles that aim at the player: no
## stream is drawn.
##   phase 1 NODES (100-60%): four wall nodes (DdosNode: PING, BOTS, WALL, LAG) stand at their
##     posts, each cabled to it, each sending its one attack. The core is SHIELDED while a node
##     lives: no hit lands and it is no target (EnemyCommon.targetable). Each dead node takes a
##     quarter of the way to Tuning.network_ddos_phase2 off its HP: the fourth one starts FLOOD.
##   shift (60%, 25%): network_ddos_shift without damage.
##   phase 2 FLOOD (60-25%): ring walls. Two walls a wave (one of north / south, one of west /
##     east, a fixed cycle of four waves that uses all four walls): a WALL BAR on each with two
##     dark gaps, and the gaps as pale lanes across the room, for network_ddos_flood_tell
##     (x kernel_tell); then a wall of hollow rings leaves each and crosses the room at
##     network_ddos_flood_speed. A wall hurts who it crosses outside its gaps (one hit a wall,
##     not while airborne). Stand where a gap of each crosses. The core is open all along.
##   phase 3 UNPLUGGED (25-0%): it tears out of its socket as a cable ball. A LANE from it
##     through the player to the wall for network_ddos_roll_tell (x kernel_tell), then it rolls
##     the lane at network_ddos_roll (one hit a roll) and is STUCK network_ddos_stuck on the wall
##     it hits, its face open: the punish window (its touch hurts nobody then). Again.
## What it shows goes through `heap_marks()` (the floor: the bars, the gaps, the ring walls, the
## LANE), `network_marks()` (the floor: the cables, the shield), `raster_marks()` (over the
## bodies: the plates, the dead nodes) and `card_tells()` (Anticipation). The run watches `phase`,
## `attacks_done` and `phase_mark`. `end_look()` is the frame a last boss ejects.

enum Act { ENTER, NODES, SHIFT, IDLE, FLOOD_TELL, FLOOD, ROLL_TELL, ROLL, STUCK, DEAD }

const FLOOD := &"flood"
const ROLL := &"roll"
const NODE := &"node"
const HALF := Vector2(78, 93)          ## half its body box as a tower
## The nodes' posts (a share of the floor): PING, BOTS, WALL, LAG. Clear of the minimap's corner.
## M112b: WALL stands at the bottom's middle (it was in the bottom-left corner, under the mascot's bubble).
const POSTS: Array[Vector2] = [Vector2(0.1, 0.3), Vector2(0.86, 0.34), Vector2(0.425, 0.9), Vector2(0.9, 0.84)]
## FLOOD's waves, a fixed cycle: the wall that runs down or up and its gap columns (their
## middles, a share of the floor's width), the wall that runs across and its gap rows. Every
## crossing is off the core's socket and under no HUD.
const WAVES: Array = [
	["n", [0.22, 0.7], "w", [0.3, 0.78]],
	["s", [0.3, 0.76], "e", [0.32, 0.74]],
	["n", [0.14, 0.64], "e", [0.34, 0.8]],
	["s", [0.36, 0.84], "w", [0.3, 0.72]],
]

var kind: StringName = &"enemy"
var generation := 0
var from_spawner := false
var card_look := "ddos"
var card_boss := true                  ## the run reads it
var card_plain := true
var kit_ground := 99.0
var kit_hit := Rect2(-78, -93, 156, 186)
var phase := 1
## The HUD's bar mark: the next phase's HP.
var phase_mark: float:
	get:
		return Tuning.network_ddos_phase2 if phase == 1 else (Tuning.network_ddos_phase3 if phase == 2 else 0.0)
var act: Act = Act.ENTER
var attacks_done: Array[StringName] = []
var tells_shown: Array[StringName] = []
var nodes: Array[Node] = []            ## phase 1: the nodes alive
var nodes_made := 0
var dead_posts: Array[int] = []        ## the posts whose node is down (they stay, dark)
var shield_hits := 0                   ## hits the shield stopped (tests)
var wave := 0                          ## phase 2: the WAVES index of the wave told or running
var bars: Array[Dictionary] = []       ## phase 2: [{side, gaps [(start, width)]}] of that wave
var walls: Array[Dictionary] = []      ## phase 2: [{side, at, gaps, hit}] on their way
var floods := 0
var wall_hits := 0
var lane_to := Vector2.ZERO            ## phase 3: where the roll ends
var rolls := 0
var roll_hits := 0
var touches := 0
var tick_n := 0
var _left := 0.0
var _tell_full := 1.0
var _roll_hit := false

@onready var health: Health = $Health
@onready var visual: RectVisual = $Visual


func _ready() -> void:
	health.base_max_hp = Tuning.network_ddos_hp
	health.guard = _guard
	health.died.connect(_on_died)
	RunState.register_entity(self, kind)
	collision_layer = 4
	collision_mask = 1
	_left = Tuning.network_ddos_entrance
	global_position = socket()
	var g := KernelFoe.game_of()
	if g != null and g.perch != null:
		g.perch.say("IT IS EVERYWHERE AT ONCE.\nCUT ITS NODES!", KitArt.BLOB_SURPRISED)


# --- damage ----------------------------------------------------------------------------------------

## True while a node lives (phase 1): nothing lands on the core.
func shielded() -> bool:
	return phase == 1 and act == Act.NODES and alive_nodes() > 0


func alive_nodes() -> int:
	nodes = nodes.filter(func(t: Variant) -> bool:
		if not is_instance_valid(t) or t.is_queued_for_deletion():
			return false
		var h := Component.find(t, Health) as Health
		return h != null and not h.dead)
	return nodes.size()


## Health.guard: nothing lands while it boots, shifts or is dead, nor through the shield.
func _guard(info: DamageInfo) -> bool:
	if info.faction != &"player":
		return false
	if shielded():
		shield_hits += 1
		return true
	return act == Act.ENTER or act == Act.SHIFT or act == Act.DEAD


## A node died (DdosNode): its post goes dark, and the core loses a quarter of the way to FLOOD.
func node_down(node: Node) -> void:
	nodes.erase(node)
	var post := int(node.get(&"slot"))
	if not post in dead_posts:
		dead_posts.append(post)
	if phase != 1 or act == Act.DEAD:
		return
	attacks_done.append(NODE)
	var p2 := Tuning.network_ddos_phase2
	var want := p2 + (1.0 - p2) * alive_nodes() / maxf(1.0, POSTS.size())
	if health.hp_ratio > want:
		health.hp_ratio = want


func _on_died(_info: DamageInfo) -> void:
	card_look = end_look()
	act = Act.DEAD
	visual.telegraph = 0.0
	bars.clear()
	walls.clear()
	queue_free()


## The frame the end ejects (a last boss, CardGame._boss_down): its face off.
func end_look() -> String:
	return "ddos_ball_off" if phase == 3 else "ddos_off"


## M79d (EnemyCommon.targetable): no target while it boots, behind its shield or once it is dead.
func targetable() -> bool:
	return act != Act.ENTER and act != Act.DEAD and not shielded()


# --- the room ---------------------------------------------------------------------------------------

## The socket it is plugged into: the middle of the floor.
static func socket() -> Vector2:
	return StageRoom.floor_rect().get_center()


## Node `i`'s post (world px).
static func post_at(i: int) -> Vector2:
	var f := StageRoom.floor_rect()
	return f.position + f.size * POSTS[i % POSTS.size()]


## Wave `n`'s bars: [{side, gaps [(start, width)]}], world px along each wall. No draw.
static func bars_of(n: int) -> Array[Dictionary]:
	var f := StageRoom.floor_rect()
	var w: Array = WAVES[n % WAVES.size()]
	var gw := Tuning.network_ddos_gap_w
	var out: Array[Dictionary] = []
	for i: int in [0, 2]:
		var side := String(w[i])
		var vert := side == "n" or side == "s"
		var lo := f.position.x if vert else f.position.y
		var span := f.size.x if vert else f.size.y
		var gaps: Array[Vector2] = []
		for share: float in w[i + 1]:
			gaps.append(Vector2(clampf(lo + span * share - gw / 2.0, lo, lo + span - gw), gw))
		out.append({"side": side, "gaps": gaps})
	return out


## Where wave `n`'s gaps cross: the safe spots (world px).
static func safe_spots(n: int) -> Array[Vector2]:
	var b := bars_of(n)
	var out: Array[Vector2] = []
	for qx: Vector2 in b[0]["gaps"]:
		for qy: Vector2 in b[1]["gaps"]:
			out.append(Vector2(qx.x + qx.y / 2.0, qy.x + qy.y / 2.0))
	return out


## True when the ring wall `w` ({side, at, gaps}) hurts a body standing at `p`.
static func wall_covers(w: Dictionary, p: Vector2) -> bool:
	var vert := String(w["side"]) == "n" or String(w["side"]) == "s"
	var across := p.y if vert else p.x
	var along := p.x if vert else p.y
	if absf(across - float(w["at"])) > Tuning.network_ddos_flood_th:
		return false
	for q: Vector2 in w["gaps"]:
		if along >= q.x and along <= q.x + q.y:
			return false
	return true


## The ball's radius.
static func ball_r() -> float:
	return Tuning.network_ddos_ball_r


## Where a roll from `from` at `target` ends: on the wall behind the target, a radius off it
## (M112b: short of a HUD corner, SourceFoe.hud_clear).
static func roll_end(from: Vector2, target: Vector2) -> Vector2:
	var dir := (target - from).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	var f := StageRoom.floor_rect().grow(-ball_r())
	var t := 4000.0
	if dir.x > 0.001:
		t = minf(t, (f.end.x - from.x) / dir.x)
	elif dir.x < -0.001:
		t = minf(t, (f.position.x - from.x) / dir.x)
	if dir.y > 0.001:
		t = minf(t, (f.end.y - from.y) / dir.y)
	elif dir.y < -0.001:
		t = minf(t, (f.position.y - from.y) / dir.y)
	# M112b: never stuck under the mascot's corner or the minimap: it stops short of them.
	return SourceFoe.hud_clear((from + dir * maxf(0.0, t)).clamp(f.position, f.end), from)


# --- the tick --------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if act == Act.DEAD:
		return
	tick_n += 1
	_left -= delta
	var p := EnemyCommon.find_player(self)
	_check_phase()
	_run_walls(delta, p)
	match act:
		Act.ENTER:
			if _left <= 0.0:
				act = Act.NODES
				_plug_nodes()
		Act.NODES:
			visual.telegraph = 0.0
		Act.SHIFT:
			visual.telegraph = 0.0
			if _left <= 0.0:
				_begin_phase()
		Act.IDLE:
			visual.telegraph = 0.0
			if _left <= 0.0:
				_next(p)
		Act.FLOOD_TELL:
			visual.telegraph = clampf(1.0 - _left / _tell_full, 0.05, 1.0)
			if _left <= 0.0:
				_launch()
		Act.FLOOD:
			visual.telegraph = 1.0
			if walls.is_empty():
				bars.clear()
				_idle()
		Act.ROLL_TELL:
			visual.telegraph = clampf(1.0 - _left / _tell_full, 0.05, 1.0)
			if _left <= 0.0:
				act = Act.ROLL
				_roll_hit = false
				rolls += 1
		Act.ROLL:
			visual.telegraph = 0.0
			_roll(delta, p)
		Act.STUCK:
			visual.telegraph = 1.0   # the open face
			if _left <= 0.0:
				_next(p)
	_touch(p)


func _idle() -> void:
	visual.telegraph = 0.0
	act = Act.IDLE
	_left = Tuning.network_ddos_idle * RunState.rules.enemy_cooldown_mult


## Phase 1 starts: the four nodes at their posts.
func _plug_nodes() -> void:
	for i in POSTS.size():
		var n := NetworkFoes.spawn("node", post_at(i), {&"boss": self, &"attack": DdosNode.IDS[i], &"slot": i})
		if n != null:
			nodes.append(n)
			nodes_made += 1


## The next attack of the phase's cycle.
func _next(p: Node2D) -> void:
	if phase == 2:
		tells_shown.append(FLOOD)
		bars = bars_of(wave)
		act = Act.FLOOD_TELL
		_tell_full = KernelFoe.ktell(Tuning.network_ddos_flood_tell)
		_left = _tell_full
		visual.telegraph = 0.05   # frame 2 from the tell's first tick
		return
	tells_shown.append(ROLL)
	lane_to = roll_end(global_position, p.global_position if p != null else socket())
	act = Act.ROLL_TELL
	_tell_full = KernelFoe.ktell(Tuning.network_ddos_roll_tell)
	_left = _tell_full
	visual.telegraph = 0.05


## The told wave leaves its walls.
func _launch() -> void:
	var f := StageRoom.floor_rect()
	for b in bars:
		var side := String(b["side"])
		var from := f.position.y if side == "n" else (f.end.y if side == "s" else (f.position.x if side == "w" else f.end.x))
		walls.append({"side": side, "at": from, "gaps": b["gaps"], "hit": false})
	floods += 1
	wave += 1
	attacks_done.append(FLOOD)
	act = Act.FLOOD


## The ring walls on their way across the room.
func _run_walls(delta: float, p: Node2D) -> void:
	if walls.is_empty():
		return
	var f := StageRoom.floor_rect()
	var step := Tuning.network_ddos_flood_speed * delta
	for w in walls.duplicate():
		var side := String(w["side"])
		w["at"] = float(w["at"]) + (step if side == "n" or side == "w" else -step)
		if p != null and not bool(w["hit"]) and wall_covers(w, p.global_position) and _hurt(p):
			w["hit"] = true
			wall_hits += 1
		var at := float(w["at"])
		if (side == "n" and at > f.end.y) or (side == "s" and at < f.position.y) or (side == "w" and at > f.end.x) or (side == "e" and at < f.position.x):
			walls.erase(w)


## The ball on its lane; at its end it is stuck on the wall.
func _roll(delta: float, p: Node2D) -> void:
	global_position = global_position.move_toward(lane_to, Tuning.network_ddos_roll * delta)
	if p != null and not _roll_hit and p.global_position.distance_to(global_position) <= ball_r() + 9.0 and _hurt(p):
		_roll_hit = true
		roll_hits += 1
		var pm := Component.find(p, Mover) as Mover
		if pm != null:
			pm.knockback((p.global_position - global_position).normalized() * Tuning.player_hit_knockback)
	if global_position.distance_to(lane_to) < 1.0:
		global_position = lane_to
		attacks_done.append(ROLL)
		act = Act.STUCK
		_left = Tuning.network_ddos_stuck
		var g := KernelFoe.game_of()
		if g != null:
			KitFx.play(g.world, "fx_poof", global_position, 14.0)


func _check_phase() -> void:
	if act == Act.ENTER or act == Act.SHIFT or act == Act.DEAD:
		return
	if (phase == 1 and health.hp_ratio <= Tuning.network_ddos_phase2 + 0.0001) or (phase == 2 and health.hp_ratio <= Tuning.network_ddos_phase3):
		phase += 1
		act = Act.SHIFT
		_left = Tuning.network_ddos_shift
		visual.telegraph = 0.0
		bars.clear()
		walls.clear()
		if phase == 2:
			# A node still up (its HP was cut another way) goes with the shield.
			for t in nodes.duplicate():
				var h: Health = (Component.find(t, Health) as Health) if is_instance_valid(t) else null
				if h != null and not h.dead:
					h.kill(DamageInfo.make(999.0, &"chain", &"enemy", (t as Node2D).global_position))
			nodes.clear()
		var g := KernelFoe.game_of()
		if g != null:
			KitFx.play(g.world, "fx_poof", global_position, 22.0)


## What the mascot says when this phase starts (CardGame reads it instead of its plain line).
func phase_line() -> String:
	return "IT FLOODS THE ROOM!\nSTAND WHERE THE GAPS CROSS." if phase == 2 else "IT PULLED ITS OWN PLUG!\nHIT IT WHEN IT IS STUCK."


## The shift is over: the phase's first beat.
func _begin_phase() -> void:
	if phase == 3:
		# It tears out of its socket: a cable ball.
		card_look = "ddos_ball"
		var r := ball_r()
		kit_ground = r + 12.0
		kit_hit = Rect2(-r, -r, r * 2.0, r * 2.0)
		var kit := get_node_or_null(^"Kit") as KitActor
		if kit != null:
			kit.look = card_look
			kit.ground = kit_ground
			kit.hit = kit_hit
	_idle()
	_left *= 0.5


## Its body hurts on touch (not while it boots or shifts; the ball: only its roll hurts).
func _touch(p: Node2D) -> void:
	if p == null or act == Act.ENTER or act == Act.SHIFT or phase == 3:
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
	return act == Act.FLOOD_TELL or act == Act.ROLL_TELL


## The VIRUS's sounds its attacks borrow (CardSound: boss_tell_<x>, boss_fire_<x>).
func sound_of(what: StringName) -> String:
	match what:
		FLOOD:
			return "ring"
		ROLL:
			return "charge"
	return "corrupt"


var attack: String:
	get:
		match act:
			Act.FLOOD_TELL:
				return "ring"
			Act.ROLL_TELL:
				return "charge"
		return ""


# --- marks ------------------------------------------------------------------------------------------

func tell_u() -> float:
	if act == Act.FLOOD_TELL or act == Act.ROLL_TELL:
		return clampf(1.0 - _left / maxf(_tell_full, 0.001), 0.0, 1.0)
	return 1.0


## For HeapMarks (the floor, everybody): the WALL BARs, their gaps and the ring walls; the LANE.
func heap_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not bars.is_empty() or not walls.is_empty():
		out.append({"kind": "flood", "bars": bars.duplicate(), "walls": walls.duplicate(), "u": tell_u()})
	if act == Act.ROLL_TELL or act == Act.ROLL:
		out.append({"kind": "lane", "from": global_position, "to": lane_to, "u": tell_u(), "w": ball_r() * 0.8})
	return out


## For NetworkMarks (the floor, everybody): the nodes' cables (dark once a node is down or the
## core is unplugged), the shield round the core.
func network_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if act == Act.DEAD or act == Act.ENTER:
		return out
	var s := socket()
	for i in POSTS.size():
		var post := post_at(i)
		var live := phase == 1 and not i in dead_posts
		out.append({"kind": "cable", "points": [post, Vector2(post.x, s.y), s + Vector2(-HALF.x if post.x < s.x else HALF.x, 0)],
			"col": String(DdosNode.LAMP[DdosNode.IDS[i]]) if live else ""})
	if shielded():
		out.append({"kind": "shield", "at": global_position, "r": 126.0})
	return out


## For RasterMarks (over the bodies, everybody): the dead nodes at their posts, the shield's and
## the phase's plates.
func raster_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if act == Act.DEAD:
		return out
	for i in dead_posts:
		out.append({"kind": "holo", "look": "node_" + DdosNode.IDS[i], "at": post_at(i), "ground": 36.0, "a": 0.5, "frame": 0})
	if shielded():
		var n := alive_nodes()
		out.append({"kind": "plate", "text": "SHIELDED: %d NODE%s" % [n, "" if n == 1 else "S"], "at": global_position + Vector2(0, kit_ground + 27.0), "dim": false})
	if act == Act.FLOOD_TELL or act == Act.FLOOD:
		var f := StageRoom.floor_rect()
		out.append({"kind": "plate", "text": "FLOOD", "at": Vector2(f.get_center().x, f.position.y + 48.0), "dim": false, "red": true})
	if act == Act.STUCK:
		out.append({"kind": "plate", "text": "STUCK", "at": global_position + Vector2(0, -kit_ground - 21.0), "dim": false})
	return out


## For Anticipation: where the gaps cross, the roll's lane.
func card_tells() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if act == Act.FLOOD_TELL or act == Act.FLOOD:
		for at in safe_spots(maxi(0, wave - (1 if act == Act.FLOOD else 0))):
			out.append({"kind": "spot", "at": at})
	if act == Act.ROLL_TELL or act == Act.ROLL:
		out.append({"kind": "lane", "from": global_position, "to": lane_to})
	return out
