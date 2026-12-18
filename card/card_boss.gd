class_name CardBoss
extends CharacterBody2D
## M71c (PLAN 0.16.9 / 0.16.12): the first stage's boss, a big VIRUS. Two phases, four attacks,
## each telegraphed for Tuning.card_boss_tell (shorter in phase 2) before it happens:
##   ring    a ring of the shooter's bullets with two gaps, opposite each other (phase 2: a
##           second ring right behind it, turned, its gaps a quarter turn away)
##   charge  it locks a line at the player and rushes along it, the lancer's way (phase 2: twice)
##   bugs    it calls small bugs (beetles) onto marked spots beside it
##   corrupt (phase 2 only) patches of the floor are marked, then burn for a moment
## The attacks go round in a fixed order per phase and aim at where the player is: no stream is
## drawn, so a fight replays with the player's moves. Between attacks it drifts at the player;
## touching it hurts. At Tuning.card_boss_phase2 of its HP it tears itself open (it takes no
## damage for Tuning.card_boss_shift), then phase 2 begins.
## What is about to happen is exposed for the Anticipation module (card_tells) and drawn for
## everybody by BossMarks (the lane, the zones, the spots). Presentation reads `glitch`.

enum Act { IDLE, TELL, CHARGE, RECOVER, SHIFT, DEAD }

const RING := &"ring"
const CHARGE := &"charge"
const BUGS := &"bugs"
const CORRUPT := &"corrupt"
const ATTACKS: Array[StringName] = [RING, CHARGE, BUGS, CORRUPT]
const CYCLE_1: Array[StringName] = [RING, CHARGE, RING, BUGS]
const CYCLE_2: Array[StringName] = [CORRUPT, RING, CHARGE, BUGS, CORRUPT, RING]
const HALF := Vector2(54, 42)          ## half its body (the scene's shape)
const TOUCH := Vector2(92, 62)         ## M102.2: half of what hurts on contact: the body, the legs and the claws as drawn (was the body + 14)
const SECOND_RING := 0.4               ## seconds behind the first (phase 2)
const RECHARGE := 0.45                 ## the tell of phase 2's second rush
const RECOVER_TIME := 0.5
const SPOTS := [Vector2(-3.2, 0.6), Vector2(3.2, 0.6), Vector2(0, 2.6)]   ## bug spots, tiles from it
const ZONES := [Vector2.ZERO, Vector2(2.7, 0.0), Vector2(-1.4, 2.3), Vector2(-1.4, -2.3), Vector2(2.7, 2.3)]

var kind: StringName = &"enemy"
var generation := 0
var from_spawner := false
var card_look := "boss"                ## the kit sprite it wears ("boss2" from phase 2)
var card_boss := true                  ## the run reads it
var card_plain := true                 ## the Gold module leaves it as it is
var kit_ground := 96.0
var kit_hit := Rect2(-72, -66, 144, 126)   ## what a shot hits: the body and the claws, not the spikes
var phase := 1
var act: Act = Act.IDLE
var attack: StringName = &""           ## the attack telegraphed or under way (&"" between two)
var attacks_done: Array[StringName] = []   ## every attack that happened, in order (tests)
var tells_shown: Array[StringName] = []    ## every attack that was telegraphed first (tests)
var glitch := 0.0                      ## 0..1, how torn it is drawn now (presentation)
var zones: Array[Dictionary] = []      ## corrupt zones: {at, age, hit}
var lane := []                         ## the charge's line while it is telegraphed: [from, to]
var spots: Array[Vector2] = []         ## where the called bugs will land
var _left := 0.0
var _tell_time := 1.0
var _cycle_at := 0
var _charge_dir := Vector2.RIGHT
var _charges_left := 0
var _charge_hit := false
var _ring: Array[float] = []
var _ring_gap := 0.0
var _later: Array = []                 ## [[seconds left, angles]] rings still to come
var _marks: Node2D
var _shifted := false

@onready var mover: Mover = $Mover
@onready var health: Health = $Health
@onready var visual: RectVisual = $Visual


func _ready() -> void:
	health.base_max_hp = Tuning.card_boss_hp
	health.guard = _guard
	health.died.connect(_on_died)
	mover.accel = Tuning.enemy_accel
	mover.knockback_scale = 0.0
	_left = Tuning.card_boss_idle + 0.6
	RunState.register_entity(self, kind)
	_marks = BossMarks.new()
	_marks.name = "BossMarks"
	(_marks as BossMarks).boss = self
	get_parent().add_child.call_deferred(_marks)


func _exit_tree() -> void:
	if is_instance_valid(_marks):
		_marks.queue_free()


## Nothing lands while it tears itself open.
func _guard(_info: DamageInfo) -> bool:
	return act == Act.SHIFT


func tell_time() -> float:
	return Tuning.card_boss_tell if phase == 1 else Tuning.card_boss_tell2


func idle_time() -> float:
	return Tuning.card_boss_idle if phase == 1 else Tuning.card_boss_idle2


## 0..1 through the tell under way (0 when nothing is telegraphed).
func tell_progress() -> float:
	if act != Act.TELL:
		return 0.0
	return clampf(1.0 - _left / maxf(_tell_time, 0.001), 0.0, 1.0)


func _physics_process(delta: float) -> void:
	if act == Act.DEAD:
		return
	_tick_zones(delta)
	_tick_later(delta)
	var player := EnemyCommon.find_target(self)   # M77d: it aims and walks at Teleport's decoy too
	if player == null:
		mover.wish = Vector2.ZERO
		return
	var to_player := player.global_position - global_position
	if phase == 1 and not _shifted and health.hp_ratio <= Tuning.card_boss_phase2 and act != Act.CHARGE:
		_begin_shift()
	match act:
		Act.IDLE:
			mover.speed = Tuning.card_boss_speed
			mover.wish = to_player.normalized() if to_player.length() > TOUCH.x + 40.0 else Vector2.ZERO
			_left -= delta
			if _left <= 0.0:
				_begin_tell(_next_attack(), to_player)
		Act.TELL:
			mover.wish = Vector2.ZERO
			_left -= delta
			visual.telegraph = maxf(0.05, tell_progress())
			if attack == CHARGE and tell_progress() < 0.6:
				_aim_charge(to_player)   # it tracks, then locks for the last part of the tell
			if _left <= 0.0:
				_fire()
		Act.CHARGE:
			_charge_contact(EnemyCommon.find_player(self))   # M77d review: hits are the real player's
			if not mover.is_dashing() or is_on_wall():
				mover.stop()
				attacks_done.append(CHARGE)
				# M102.2: where the rush ends it throws a small ring: dodging the lane is not the whole answer.
				for i in Tuning.card_boss_charge_burst:
					CardFoes.shoot(global_position, _charge_dir.rotated(TAU * (i + 0.5) / Tuning.card_boss_charge_burst), Tuning.card_boss_bullet_speed, 56.0, true)
				_charges_left -= 1
				if _charges_left > 0:
					_begin_tell(CHARGE, player.global_position - global_position, RECHARGE)
				else:
					_recover()
		Act.RECOVER:
			mover.wish = Vector2.ZERO
			_left -= delta
			if _left <= 0.0:
				act = Act.IDLE
				attack = &""
				_left = idle_time()
		Act.SHIFT:
			mover.wish = Vector2.ZERO
			_left -= delta
			glitch = 1.0
			if _left <= 0.0:
				phase = 2
				card_look = "boss2"
				var kit := get_node_or_null(^"Kit")
				if kit != null:
					kit.set(&"look", card_look)
				_cycle_at = 0
				glitch = 0.0
				act = Act.IDLE
				_left = idle_time()
	if act != Act.SHIFT:
		# A twitch now and then, more of them in phase 2; a strong tear at the end of a tell.
		var beat := int(RunState.game_time * 8.0)
		var twitch := 0.35 if beat % (11 if phase == 1 else 5) == 0 else 0.0
		glitch = maxf(twitch, 0.9 if act == Act.TELL and tell_progress() > 0.8 else 0.0)
		if phase == 2:
			glitch = maxf(glitch, 0.12)
	if act != Act.CHARGE:
		var body := EnemyCommon.find_player(self)   # M77d review: the decoy draws its aim, never a hit
		if body != null:
			_touch(body, body.global_position - global_position)


## The next attack of the phase's cycle (a bugs call is skipped while enough stand beside it).
func _next_attack() -> StringName:
	var cycle := CYCLE_1 if phase == 1 else CYCLE_2
	for i in cycle.size():
		var a := cycle[_cycle_at % cycle.size()]
		_cycle_at += 1
		if a == BUGS and RunState.count(&"enemy") + RunState.pending_count(&"enemy") - 1 >= Tuning.card_boss_bugs_max:
			continue
		return a
	return RING


func _begin_tell(what: StringName, to_player: Vector2, seconds := -1.0) -> void:
	act = Act.TELL
	attack = what
	_tell_time = seconds if seconds > 0.0 else tell_time()
	_left = _tell_time
	tells_shown.append(what)
	lane = []
	spots = []
	match what:
		RING:
			_ring_gap = to_player.angle() + PI / 2.0
			_ring = ring_angles(_ring_gap, 0.0)
		CHARGE:
			if seconds < 0.0:
				_charges_left = 1 if phase == 1 else 2
			_aim_charge(to_player)
		BUGS:
			var n := Tuning.card_boss_bugs + (1 if phase == 2 else 0)
			var inside := StageRoom.floor_rect().grow(-Tuning.TILE)
			for i in mini(n, SPOTS.size()):
				var p: Vector2 = global_position + (SPOTS[i] as Vector2) * Tuning.TILE
				spots.append(Vector2(clampf(p.x, inside.position.x, inside.end.x), clampf(p.y, inside.position.y, inside.end.y)))
		CORRUPT:
			# The floor is marked now and burns by itself: the body's own tell is short.
			_tell_time = minf(_tell_time, 0.45)
			_left = _tell_time
			var inside2 := StageRoom.floor_rect().grow(-Tuning.TILE * 0.5)
			var turn := attacks_done.count(CORRUPT) * 1.3
			for i in mini(Tuning.card_boss_zones, ZONES.size()):
				var p2: Vector2 = global_position + to_player + (ZONES[i] as Vector2).rotated(turn) * Tuning.TILE
				zones.append({"at": Vector2(clampf(p2.x, inside2.position.x, inside2.end.x), clampf(p2.y, inside2.position.y, inside2.end.y)),
					"age": 0.0, "hit": false, "tell": tell_time()})


## The ring's directions: Tuning.card_boss_ring slots around it, less two gaps of
## Tuning.card_boss_ring_gap slots centred on `gap` and opposite it; `turn` shifts every slot.
static func ring_angles(gap: float, turn: float) -> Array[float]:
	var n := maxi(4, Tuning.card_boss_ring)
	var half_gap := Tuning.card_boss_ring_gap * TAU / n / 2.0
	var out: Array[float] = []
	for i in n:
		var a := TAU * i / n + turn
		var off := absf(angle_difference(a, gap))
		if off < half_gap or absf(off - PI) < half_gap:
			continue
		out.append(a)
	return out


func _aim_charge(to_player: Vector2) -> void:
	if to_player != Vector2.ZERO:
		_charge_dir = to_player.normalized()
	var to := global_position + _charge_dir * Tuning.card_boss_charge_distance
	var query := PhysicsRayQueryParameters2D.create(global_position, to, Tuning.LAYER_WORLD)
	var hit := get_world_2d().direct_space_state.intersect_ray(query) if is_inside_tree() else {}
	if not hit.is_empty():
		to = hit.position
	lane = [global_position, to]


func _fire() -> void:
	visual.telegraph = 0.0
	match attack:
		RING:
			_throw(_ring)
			if phase == 2:
				_later.append([SECOND_RING, ring_angles(_ring_gap + PI / 2.0, PI / maxi(4, Tuning.card_boss_ring))])
			attacks_done.append(RING)
			_recover()
		CHARGE:
			act = Act.CHARGE
			_charge_hit = false
			lane = []
			var speed := Tuning.card_boss_charge_speed
			mover.dash(_charge_dir * speed, Tuning.card_boss_charge_distance / speed)
		BUGS:
			for p in spots:
				CardFoes.spawn("beetle", p)
			spots = []
			attacks_done.append(BUGS)
			_recover()
		CORRUPT:
			attacks_done.append(CORRUPT)
			_recover()
		_:
			_recover()


func _recover() -> void:
	act = Act.RECOVER
	_left = RECOVER_TIME
	lane = []


func _throw(angles: Array[float]) -> void:
	for a in angles:
		CardFoes.shoot(global_position, Vector2.from_angle(a), Tuning.card_boss_bullet_speed, 56.0, true)   # M149: heavy (its look)


func _tick_later(delta: float) -> void:
	for q: Array in _later.duplicate():
		q[0] = float(q[0]) - delta
		if float(q[0]) <= 0.0:
			var angles: Array[float] = []
			angles.assign(q[1])
			_throw(angles)
			_later.erase(q)


## A zone is telegraphed for its `tell`, burns for Tuning.card_boss_zone_time (one hit at most
## to a player standing in it), then is gone.
func _tick_zones(delta: float) -> void:
	var player := EnemyCommon.find_player(self)   # M77d: the real one (not Teleport's decoy)
	for z in zones.duplicate():
		z["age"] = float(z["age"]) + delta
		var age: float = z["age"]
		var tell: float = z["tell"]
		if age >= tell + Tuning.card_boss_zone_time:
			zones.erase(z)
		elif age >= tell and not bool(z["hit"]) and player != null \
				and player.global_position.distance_to(z["at"]) <= Tuning.card_boss_zone_radius:
			var hp := Component.find(player, Health) as Health
			if hp != null and hp.take(DamageInfo.make(1.0, &"explosion", &"enemy", z["at"])):
				z["hit"] = true


## True while a zone burns.
static func zone_burning(z: Dictionary) -> bool:
	return float(z["age"]) >= float(z["tell"])


func _inside(p: Vector2, grow: float) -> bool:
	return absf(p.x - global_position.x) <= TOUCH.x + grow and absf(p.y - global_position.y) <= TOUCH.y + grow


## Its body hurts on contact, as a walker's.
func _touch(player: Node2D, to_player: Vector2) -> void:
	if not _inside(player.global_position, 0.0):
		return
	var player_mover := Component.find(player, Mover) as Mover
	if player_mover != null and player_mover.is_airborne():
		return
	var hp := Component.find(player, Health) as Health
	if hp != null and hp.take(DamageInfo.make(1.0, &"contact", &"enemy", global_position)) and player_mover != null:
		player_mover.knockback(to_player.normalized() * Tuning.player_hit_knockback)


## The rush hits whoever it meets, once.
func _charge_contact(player: Node2D) -> void:
	if player == null or _charge_hit or not _inside(player.global_position, 6.0):
		return
	var hp := Component.find(player, Health) as Health
	if hp != null and hp.take(DamageInfo.make(1.0, &"charge", &"enemy", global_position)):
		_charge_hit = true
		var player_mover := Component.find(player, Mover) as Mover
		if player_mover != null:
			var side := _charge_dir.orthogonal()
			player_mover.knockback(side * signf(side.dot(player.global_position - global_position) + 0.001) * Tuning.player_hit_knockback * 1.4)


func _begin_shift() -> void:
	_shifted = true
	act = Act.SHIFT
	attack = &""
	_left = Tuning.card_boss_shift
	lane = []
	spots = []
	visual.telegraph = 0.0
	mover.stop()


func _on_died(_info: DamageInfo) -> void:
	act = Act.DEAD
	zones.clear()
	_later.clear()
	queue_free()


## What Anticipation marks (TellMarks): the attack telegraphed now, and every zone not burning yet.
func card_tells() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if act == Act.TELL:
		match attack:
			RING:
				out.append({"kind": "ring", "attack": RING, "at": global_position, "angles": _ring, "reach": 6.0 * Tuning.TILE})
			CHARGE:
				if lane.size() == 2:
					out.append({"kind": "lane", "attack": CHARGE, "from": lane[0], "to": lane[1]})
			BUGS:
				for p in spots:
					out.append({"kind": "spot", "attack": BUGS, "at": p})
			CORRUPT:
				pass   # its zones are below
	for z in zones:
		if not zone_burning(z):
			out.append({"kind": "zone", "attack": CORRUPT, "at": z["at"], "r": Tuning.card_boss_zone_radius})
	return out
