extends HeapFoe
## M79a GARBAGE COLLECTOR (`collector`; v15 3.2.3): a trash-can robot on treads (a tank's body).
## It ignores the player and walks to the nearest bit on the floor and eats it (the LCD over its
## lid counts them). With no bits left it walks at the player and slams its lid in a short cone
## after a tell. Killed, it drops what it ate times Tuning.heap_collector_bonus (heap_bits): bits
## are never lost for good. Fixed cycles: no draws.

enum Bin { SEEK, TELL, REST }

var bin: Bin = Bin.SEEK
var eaten := 0                       ## bits it holds
var slams := 0                       ## slams made (tests)
var slam_dir := Vector2.RIGHT
var _left := 0.0
var _born: Array = []                ## M145.2: [stage_no, room] it was spawned in


func _init() -> void:
	heap_kind = "collector"
	card_look = "collector"


func _ready() -> void:
	super()
	var g := KernelFoe.game_of()
	if g != null and g.stage != null:
		_born = [g.stage_no, g.current]


## M145.2: walked out on alive (CardGame.enter_room takes it out of the tree before it frees it; a
## kill queues it first): what it ate goes back on that room's floor memory as plain bits, a ring
## round where it stood. The kill's x1.25 is a kill's; no draw.
func _exit_tree() -> void:
	if eaten <= 0 or is_queued_for_deletion() or health == null or health.dead or _born.is_empty():
		return
	var g := KernelFoe.game_of()
	if g == null or g.is_queued_for_deletion() or g.training != null or (g.terminal != null and g.terminal.is_open):
		return
	if g.stage_no != int(_born[0]) or g.current != int(_born[1]):
		return
	var inside := StageRoom.floor_rect().grow(-12.0)
	var kept: Array = g.floor_items.get(g.current, [])
	for i in eaten:
		var a := TAU * i / maxf(1.0, eaten)
		var at := position + Vector2(cos(a), sin(a) * 0.7) * (34.0 + 10.0 * (i % 3))
		g._serial += 1
		kept.append({"kind": &"gem", "id": CardGame.BIT, "value": 1, "serial": g._serial, "age": 0.0,
			"at": Vector2(clampf(at.x, inside.position.x, inside.end.x), clampf(at.y, inside.position.y, inside.end.y))})
	g.floor_items[g.current] = kept
	eaten = 0
	heap_bits = 0


## The nearest bit lying on the floor (null: none), in tree order on a tie.
func nearest_bit() -> Node2D:
	var best: Node2D = null
	var best_d := INF
	for p in get_tree().get_nodes_in_group(&"pickup"):
		var n := p as Node2D
		if n == null or n.is_queued_for_deletion() or StringName(n.get(&"weapon_id")) != CardGame.BIT:
			continue
		var d := n.global_position.distance_squared_to(global_position)
		if d < best_d:
			best_d = d
			best = n
	return best


func _attack_step(delta: float, to_player: Vector2, distance: float) -> bool:
	match bin:
		Bin.TELL:
			_left -= delta
			mover.wish = Vector2.ZERO
			visual.telegraph = clampf(1.0 - _left / maxf(tell_s(Tuning.heap_collector_tell), 0.001), 0.05, 1.0)
			if _left <= 0.0:
				visual.telegraph = 0.0
				slams += 1
				_slam()
				bin = Bin.REST
				_left = Tuning.heap_collector_rest
			visual.rim = 0.0
			return true
		Bin.REST:
			_left -= delta
			mover.wish = Vector2.ZERO
			if _left <= 0.0:
				bin = Bin.SEEK
			visual.rim = 0.0
			return true
	var bit := nearest_bit()
	if bit != null:
		var to_bit := bit.global_position - global_position
		if to_bit.length() <= Tuning.heap_collector_eat:
			_eat(bit)
		else:
			mover.speed = Tuning.heap_collector_speed
			mover.wish = (_steer_around_walls(to_bit.normalized(), to_bit.length()) + EnemyCommon.separation(self)).limit_length(1.0)
		visual.rim = 0.0
		return true
	if distance <= Tuning.heap_collector_reach * 0.85:
		bin = Bin.TELL
		_left = tell_s(Tuning.heap_collector_tell)
		slam_dir = to_player.normalized() if to_player != Vector2.ZERO else Vector2.RIGHT
		return true
	return false


func _eat(bit: Node2D) -> void:
	if bit.get_parent() != null:
		bit.get_parent().remove_child(bit)
	bit.queue_free()
	eaten += 1
	heap_bits = roundi(eaten * Tuning.heap_collector_bonus)
	kit_badge = "n:%d" % eaten


## The lid comes down: the player in the cone takes one hit.
func _slam() -> void:
	var p := body()
	if p == null:
		return
	var d := p.global_position - global_position
	if d.length() <= Tuning.heap_collector_reach and absf(rad_to_deg(slam_dir.angle_to(d))) <= Tuning.heap_collector_arc * 0.5 + 10.0:
		hit_player(p.global_position, 1.0, &"slam")


func heap_marks() -> Array[Dictionary]:
	if bin == Bin.TELL:
		return [{"kind": "cone", "at": global_position, "dir": slam_dir, "reach": Tuning.heap_collector_reach,
			"arc": Tuning.heap_collector_arc, "u": visual.telegraph}]
	return []
