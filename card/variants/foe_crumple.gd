extends KernelFoe
## M163 CRUMPLE (mockup v61): RECYCLE BIN's roller, a paper ball. A cycle: it aims at the player
## (Tuning.bin_crumple_tell: its lane shows), rolls in that straight line at bin_crumple_speed,
## bounces off walls bin_crumple_bounces times, then rests bin_crumple_rest: that is when to shoot
## it. Its roll hurts on contact. A deleted file it rolls over is shredded (BinRestore.shred_near):
## it does that work for you. No dice.

enum Roll { REST, TELL, ROLL }

var roll := Roll.REST
var dir := Vector2.RIGHT
var bounces := 0
var rolls := 0               ## rolls started (tests)
var shredded := 0            ## files its rolls shredded (tests)
var _left := 0.6
var _hit := false


func _init() -> void:
	tune_root = "bin"
	heap_kind = "crumple"
	card_look = "crumple"


func _shows_rim() -> bool:
	return false


func contact_reach() -> float:
	return -1000.0   # only its roll hurts


func _attack_step(delta: float, to_player: Vector2, _distance: float) -> bool:
	visual.rim = 0.0
	match roll:
		Roll.REST:
			mover.wish = Vector2.ZERO
			visual.telegraph = 0.0
			_left -= delta
			if _left <= 0.0 and to_player != Vector2.ZERO:
				roll = Roll.TELL
				dir = to_player.normalized()
				_left = KernelFoe.ktell(Tuning.bin_crumple_tell)
		Roll.TELL:
			mover.wish = Vector2.ZERO
			_left -= delta
			visual.telegraph = clampf(1.0 - _left / maxf(KernelFoe.ktell(Tuning.bin_crumple_tell), 0.001), 0.05, 1.0)
			if _left <= 0.0:
				roll = Roll.ROLL
				bounces = 0
				rolls += 1
				_hit = false
		Roll.ROLL:
			visual.telegraph = 0.0
			if get_slide_collision_count() > 0:
				dir = dir.bounce(get_slide_collision(0).get_normal()).normalized()
				bounces += 1
				if bounces > Tuning.bin_crumple_bounces:
					roll = Roll.REST
					_left = Tuning.bin_crumple_rest * RunState.rules.enemy_cooldown_mult
					mover.wish = Vector2.ZERO
					return true
			mover.speed = Tuning.bin_crumple_speed * RunState.rules.enemy_speed_mult
			mover.wish = dir
			if not _hit and hit_player(global_position, half_width + 16.0):
				_hit = true
			var b := get_tree().get_first_node_in_group(&"bin_restore") as BinRestore
			if b != null:
				shredded += b.shred_near(global_position, Tuning.bin_crumple_shred)
	return true


func heap_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if roll == Roll.TELL:
		out.append({"kind": "lane", "from": global_position, "to": global_position + dir * 420.0, "w": half_width * 1.6,
			"u": clampf(1.0 - _left / maxf(KernelFoe.ktell(Tuning.bin_crumple_tell), 0.001), 0.0, 1.0)})
	return out
