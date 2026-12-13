extends KernelFoe
## M81a WELL (`well`; v15 4.3.4): a small black sphere with a tilted pale ring that floats (the
## gravity bug does not pull it) and keeps its distance. Every Tuning.kernel_gwell_every seconds four
## short red bars point inward around it (Tuning.kernel_gwell_tell x kernel_tell: a WALL BAR in
## miniature), then for Tuning.kernel_gwell_pull_s it pulls the player (Mover.drift) and bends every
## bullet, enemy and player, toward itself within Tuning.kernel_gwell_reach. Fixed cycles: no draws.
## M120 (owner balance pass: gravity moves the player only): Tuning.kernel_gwell_bend is 0, so it
## bends no bullet now; it still pulls the player.

enum Pull { DRIFT, TELL, PULL }

var pull: Pull = Pull.DRIFT
var pulls := 0                       ## pulls made (tests)
var bent := 0                        ## bullet ticks it bent (tests)
var _left := 0.0


func _init() -> void:
	heap_kind = "gwell"
	card_look = "gwell"
	floats = true


func _ready() -> void:
	super()
	_left = Tuning.kernel_gwell_every * 0.6


func pulling() -> bool:
	return pull == Pull.PULL


func _attack_step(delta: float, to_player: Vector2, distance: float) -> bool:
	_left -= delta
	match pull:
		Pull.DRIFT:
			keep_off(to_player, distance, 4.0 * Tuning.TILE, Tuning.kernel_gwell_speed)
			if _left <= 0.0:
				pull = Pull.TELL
				_left = ktell(Tuning.kernel_gwell_tell)
		Pull.TELL:
			mover.wish = Vector2.ZERO
			visual.telegraph = clampf(1.0 - _left / maxf(ktell(Tuning.kernel_gwell_tell), 0.001), 0.05, 1.0)
			if _left <= 0.0:
				visual.telegraph = 0.0
				pull = Pull.PULL
				pulls += 1
				_left = Tuning.kernel_gwell_pull_s
		Pull.PULL:
			mover.wish = Vector2.ZERO
			_pull(delta)
			if _left <= 0.0:
				pull = Pull.DRIFT
				_left = Tuning.kernel_gwell_every
	visual.rim = 0.0
	return true


func _pull(delta: float) -> void:
	var p := body()
	var reach := Tuning.kernel_gwell_reach
	if p != null and p.global_position.distance_to(global_position) <= reach:
		var pm := Component.find(p, Mover) as Mover
		if pm != null:
			pm.drift += (global_position - p.global_position).normalized() * Tuning.kernel_gwell_pull
	if Tuning.kernel_gwell_bend == 0.0:
		return   # M120: off (no shot's path changes, not even by a rounding)
	for group: StringName in [&"enemy_projectile", &"player_projectile"]:
		for s in get_tree().get_nodes_in_group(group):
			var n := s as Node2D
			if n == null or n.is_queued_for_deletion() or n.get(&"velocity") == null:
				continue
			var to := global_position - n.global_position
			if to.length() > reach or to.length() < 8.0:
				continue
			var v: Vector2 = n.get(&"velocity")
			if v == Vector2.ZERO:
				continue
			var sp := v.length()
			n.set(&"velocity", (v + to.normalized() * Tuning.kernel_gwell_bend * delta).normalized() * sp)
			bent += 1


func heap_marks() -> Array[Dictionary]:
	if pull == Pull.TELL or pull == Pull.PULL:
		return [{"kind": "inbars", "at": global_position, "r": 70.0, "u": 1.0 if pull == Pull.PULL else visual.telegraph}]
	return []


func card_tells() -> Array[Dictionary]:
	if pull == Pull.TELL:
		return [{"kind": "zone", "at": global_position, "r": Tuning.kernel_gwell_reach * 0.5}]
	return []
