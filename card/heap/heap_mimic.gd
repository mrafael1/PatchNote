extends HeapFoe
## M79a the plain MIMIC, awake (`mimic`; v15 3.2): a loose chip that was a mimic (HeapChip woke
## it: touched or shot). It hops and bites: a chaser whose bite is a short lunge after a
## Tuning.heap_mimic_tell tell. Killed, it bursts into Tuning.heap_mimic_bits bits (its data
## cache). Fixed cycles: no draws.

enum Bite { WALK, TELL, LUNGE, REST }

var bite: Bite = Bite.WALK
var lunges := 0
var _left := 0.0
var _dir := Vector2.RIGHT


func _init() -> void:
	heap_kind = "mimic"
	card_look = "mimic"


func _ready() -> void:
	super()
	heap_bits = Tuning.heap_mimic_bits


func _attack_step(delta: float, to_player: Vector2, distance: float) -> bool:
	match bite:
		Bite.WALK:
			if distance > 3.0 * Tuning.TILE:
				return false
			bite = Bite.TELL
			_left = tell_s(Tuning.heap_mimic_tell)
			_dir = to_player.normalized() if to_player != Vector2.ZERO else Vector2.RIGHT
		Bite.TELL:
			_left -= delta
			visual.telegraph = clampf(1.0 - _left / maxf(tell_s(Tuning.heap_mimic_tell), 0.001), 0.05, 1.0)
			if _left <= 0.0:
				visual.telegraph = 0.0
				bite = Bite.LUNGE
				lunges += 1
				mover.dash(_dir * Tuning.heap_mimic_lunge, 3.6 * Tuning.TILE / Tuning.heap_mimic_lunge)
		Bite.LUNGE:
			hit_player(global_position, contact_reach() + 6.0)
			if not mover.is_dashing() or is_on_wall():
				mover.stop()
				bite = Bite.REST
				_left = 0.6
		Bite.REST:
			_left -= delta
			if _left <= 0.0:
				bite = Bite.WALK
	if bite != Bite.LUNGE:
		mover.wish = Vector2.ZERO
	visual.rim = 0.0
	return true


func heap_marks() -> Array[Dictionary]:
	if bite == Bite.TELL:
		return [{"kind": "lane", "from": global_position, "to": global_position + _dir * 3.6 * Tuning.TILE, "u": visual.telegraph}]
	return []
