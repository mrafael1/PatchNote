extends KernelFoe
## M81a STACK OVERFLOW (`stack`; v15 4.3.2): a tower of orange data blocks on a tank's walk. Every
## player bullet that hits it pushes one block on (Tuning.kernel_stack_pushes at most; its HP is
## apart). At the last push it topples toward the player: a lean (a red LANE along the fall line,
## Tuning.kernel_stack_tell x kernel_tell), then the line hurts the player and the other enemies on
## it, and the tower resets. Big hits beat many small ones. Fixed cycles: no draws.

enum Fall { WALK, LEAN, FALL, REST }
const FALL_S := 0.25

var fall: Fall = Fall.WALK
var pushes := 0
var topples := 0                     ## falls made (tests)
var crushed := 0                     ## other enemies its falls hurt (tests)
var _left := 0.0
var _dir := Vector2.RIGHT
var _hit_done := false


func _init() -> void:
	heap_kind = "stack"
	card_look = "stack1"


func _ready() -> void:
	super()
	health.guard = _stack_guard


## Health.guard: a player's bullet pushes a block (nothing is stopped).
func _stack_guard(info: DamageInfo) -> bool:
	if info.faction == &"player" and info.kind == &"projectile" and fall == Fall.WALK:
		pushes = mini(pushes + 1, Tuning.kernel_stack_pushes)
	return _heap_guard(info)


## The blocks it shows (1..4), from the pushes.
func blocks() -> int:
	return clampi(1 + pushes / 2, 1, 4)


func fall_line() -> Array:
	var reach := Tuning.kernel_stack_reach
	var to := global_position + _dir * reach
	var r := StageRoom.floor_rect().grow(-6.0)
	to = Vector2(clampf(to.x, r.position.x, r.end.x), clampf(to.y, r.position.y, r.end.y))
	return [global_position, to]


func _attack_step(delta: float, to_player: Vector2, distance: float) -> bool:
	match fall:
		Fall.WALK:
			card_look = "stack%d" % blocks()
			if pushes < Tuning.kernel_stack_pushes:
				return false   # the tank's walk and contact
			fall = Fall.LEAN
			_left = ktell(Tuning.kernel_stack_tell)
			_dir = to_player / maxf(distance, 0.001) if distance > 0.0 else Vector2.RIGHT
			card_look = "stack_lean"
		Fall.LEAN:
			_left -= delta
			visual.telegraph = clampf(1.0 - _left / maxf(ktell(Tuning.kernel_stack_tell), 0.001), 0.05, 1.0)
			if _left <= 0.0:
				visual.telegraph = 0.0
				fall = Fall.FALL
				_left = FALL_S
				_hit_done = false
				topples += 1
				_crush()
		Fall.FALL:
			_left -= delta
			if not _hit_done:
				var l := fall_line()
				_hit_done = hit_on_line(l[0], l[1], Tuning.kernel_stack_width)
			if _left <= 0.0:
				fall = Fall.REST
				_left = Tuning.kernel_stack_rest
				pushes = 0
				card_look = "stack1"
		Fall.REST:
			_left -= delta
			if _left <= 0.0:
				fall = Fall.WALK
	mover.wish = Vector2.ZERO
	visual.rim = 0.0
	return true


## The fallen blocks hurt the other enemies on the line.
func _crush() -> void:
	var l := fall_line()
	for e in get_tree().get_nodes_in_group(&"enemy"):
		var n := e as Node2D
		if n == null or n == self or n.is_queued_for_deletion():
			continue
		if not near_line(n.global_position, l[0], l[1], Tuning.kernel_stack_width + 12.0):
			continue
		var h := Component.find(n, Health) as Health
		if h != null and h.take(DamageInfo.make(Tuning.kernel_stack_ff, &"contact", &"enemy", global_position)):
			crushed += 1


func heap_marks() -> Array[Dictionary]:
	if fall == Fall.LEAN or fall == Fall.FALL:
		var l := fall_line()
		return [{"kind": "lane", "from": l[0], "to": l[1], "u": 1.0 if fall == Fall.FALL else visual.telegraph}]
	return []
