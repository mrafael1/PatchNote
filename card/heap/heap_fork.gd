extends HeapFoe
## M79a FORK (`fork`; v15 3.2.4): a server box on four feet that keeps Tuning.heap_fork_keep from
## the player. Every Tuning.heap_fork_every it shows a tell (the port fills, red SPOTs mark where
## the children will land), then forks Tuning.heap_fork_threads THREADS (1 HP, one eye, they run
## at you), at most Tuning.heap_fork_max alive. When the Fork dies its whole tree dies with it.
## Fixed cycles: no draws.

var threads: Array[Node] = []        ## its children alive
var forks := 0                       ## forks made (tests)
var spots: Array[Vector2] = []       ## where the next children land, while it tells
var _next := 0.0
var _left := -1.0                    ## < 0: not telling


func _init() -> void:
	heap_kind = "fork"
	card_look = "fork"


func _ready() -> void:
	super()
	_next = Tuning.heap_fork_every * 0.5


func alive_threads() -> int:
	# M153.1: a freed child cannot be passed as a Node (the filter failed every frame): Variant, then assign.
	threads.assign(threads.filter(func(t: Variant) -> bool: return is_instance_valid(t) and not (t as Node).is_queued_for_deletion()))
	return threads.size()


func _attack_step(delta: float, to_player: Vector2, distance: float) -> bool:
	var dir := to_player / maxf(distance, 0.001)
	var steer := dir.orthogonal() * 0.35
	# M107: it holds its ground while it sees the player in range (it came in to its keep before).
	match EnemyCommon.keep(self, to_player, Tuning.heap_fork_keep - Tuning.TILE * 0.5, Tuning.shooter_range):
		EnemyCommon.Keep.APPROACH:
			steer = dir
		EnemyCommon.Keep.BACK:
			steer = -dir
	mover.speed = Tuning.heap_fork_speed
	mover.wish = (_steer_around_walls(steer.normalized(), Tuning.avoid_probe) + EnemyCommon.separation(self)).limit_length(1.0)
	if _left >= 0.0:
		mover.wish = Vector2.ZERO
		_left -= delta
		visual.telegraph = clampf(1.0 - _left / maxf(tell_s(Tuning.heap_fork_tell), 0.001), 0.05, 1.0)
		if _left < 0.0:
			_fork()
	else:
		_next -= delta
		if _next <= 0.0:
			_next = Tuning.heap_fork_every
			if alive_threads() < Tuning.heap_fork_max:
				_left = tell_s(Tuning.heap_fork_tell)
				spots.clear()
				for i in Tuning.heap_fork_threads:
					var a := (i - (Tuning.heap_fork_threads - 1) * 0.5) * 1.1
					spots.append(inside(global_position + dir.rotated(a) * 1.7 * Tuning.TILE, 50.0))
	visual.rim = 0.0
	return true


func _fork() -> void:
	visual.telegraph = 0.0
	forks += 1
	for p in spots:
		if alive_threads() >= Tuning.heap_fork_max:
			break
		var t := HeapFoes.spawn("thread", p)
		if t != null:
			threads.append(t)
	spots.clear()


## The tree dies with its root: every thread it forked is killed (no bits, no kill credit).
func _on_died(info: DamageInfo) -> void:
	for t in threads.duplicate():
		if not is_instance_valid(t) or t.is_queued_for_deletion():
			continue
		var h := Component.find(t, Health) as Health
		if h != null and not h.dead:
			h.kill(DamageInfo.make(999.0, &"chain", &"enemy", (t as Node2D).global_position))
	threads.clear()
	super(info)


func heap_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in spots:
		out.append({"kind": "spot", "at": p})
	return out
