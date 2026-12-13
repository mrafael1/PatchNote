extends HeapFoe
## M79a DANGLING POINTER (`pointer`; v15 3.2.5): a white mouse-cursor arrow with a broken tail.
## It hovers at a shooter's distance and remembers where the player stood: every
## Tuning.heap_pointer_every it places a crosshair SPOT where the player stood
## Tuning.heap_pointer_lag ago, then fires a fast square packet at it. When the packet reaches
## the mark it also hits the OTHER enemies standing there (the one friendly-fire enemy: bait it).
## Fixed cycles on the player's own path: no draws.

var marks: Array[Dictionary] = []    ## [{at, left (tell s; < 0 fired), land (s to the mark)}]
var shots := 0                       ## packets fired (tests)
var friendly := 0                    ## enemies its packets hit at a mark (tests)
var _trail: Array[Vector2] = []      ## the player's spots, one a physics frame, newest last
var runs := 0                        ## M107: runs from the player started (tests)
var _run_left := 0.0
var _run_cd := 0.0
var _run_dir := Vector2.ZERO
var _next := 0.0
var _strafe := 1.0


func _init() -> void:
	heap_kind = "pointer"
	card_look = "pointer"


func _ready() -> void:
	super()
	_next = Tuning.heap_pointer_every * 0.6


## Where the player stood Tuning.heap_pointer_lag ago (the oldest spot kept).
func old_spot() -> Vector2:
	return _trail[0] if not _trail.is_empty() else global_position


func _attack_step(delta: float, to_player: Vector2, distance: float) -> bool:
	var p := body()
	if p != null:
		_trail.append(p.global_position)
		var keep := maxi(1, ceili(Tuning.heap_pointer_lag * Engine.physics_ticks_per_second))
		while _trail.size() > keep:
			_trail.pop_front()
	var dir := to_player / maxf(distance, 0.001)
	var steer := dir.orthogonal() * _strafe * Tuning.card_hold_strafe
	if get_slide_collision_count() > 0:
		_strafe = -_strafe
	mover.speed = Tuning.heap_pointer_speed
	_run_cd -= delta
	if _run_left > 0.0:
		_run_left -= delta
		steer = _run_dir
		mover.speed *= Tuning.card_run_mult
	else:
		# M107: it holds its ground while it sees the player in range, and runs when closed in on.
		match EnemyCommon.keep(self, to_player, Tuning.shooter_near, Tuning.shooter_range):
			EnemyCommon.Keep.APPROACH:
				steer = dir
			EnemyCommon.Keep.BACK:
				steer = -dir
				if _run_cd <= 0.0:
					_run_dir = EnemyCommon.run_dir(self, -dir)
					_run_left = Tuning.card_run_time
					_run_cd = Tuning.card_run_time + Tuning.card_run_cd
					runs += 1
					steer = _run_dir
					mover.speed *= Tuning.card_run_mult
	mover.wish = (steer + EnemyCommon.separation(self)).limit_length(1.0)
	_next -= delta
	if _next <= 0.0:
		_next = Tuning.heap_pointer_every * RunState.rules.enemy_cooldown_mult * CardFoes.ranged_cd()   # M102.1: Normal (1.0 on Easy); M120: x card_ranged_cd_mult
		marks.append({"at": old_spot(), "left": tell_s(Tuning.heap_pointer_tell), "land": -1.0})
	var telling := false
	for m in marks.duplicate():
		if float(m["left"]) >= 0.0:
			telling = true
			m["left"] = float(m["left"]) - delta
			if float(m["left"]) < 0.0:
				var to: Vector2 = (m["at"] as Vector2) - global_position
				packet(to, Tuning.heap_pointer_shot)
				shots += 1
				m["land"] = to.length() / Tuning.heap_pointer_shot
		else:
			m["land"] = float(m["land"]) - delta
			if float(m["land"]) <= 0.0:
				_splash(m["at"])
				marks.erase(m)
	visual.telegraph = 0.6 if telling else 0.0
	visual.rim = 0.0
	return true


## The packet reached the mark: the other enemies standing on it are hit.
func _splash(at: Vector2) -> void:
	for e in get_tree().get_nodes_in_group(&"enemy"):
		var n := e as Node2D
		if n == null or n == self or n.is_queued_for_deletion() or n.global_position.distance_to(at) > Tuning.heap_pointer_splash:
			continue
		var h := Component.find(n, Health) as Health
		if h != null and h.take(DamageInfo.make(Tuning.heap_pointer_ff, &"projectile", &"enemy", at)):
			friendly += 1


func heap_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m in marks:
		out.append({"kind": "cross", "at": m["at"], "u": 1.0 if float(m["left"]) < 0.0 else 0.5})
	return out
