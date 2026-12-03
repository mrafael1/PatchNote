extends ProjectileMod
## M77 (the RAM launcher, a legendary fused gun): a memory block. It flies Tuning-free FLY seconds
## at most, then sticks where it is; it sticks at once where it lands (an enemy's spot or a wall).
## A stuck block blows (the shot's own blast) after Tuning.card_ram_fuse_s, or at once with every
## block it touches when Tuning.card_ram_stack of them touch (within Tuning.card_ram_touch). No
## spawn, no RNG.

const FLY := 0.6
const GROUP := &"card_ram"

var stuck := false
var age := 0.0
var _fly := 0.0


func hit_entity(p: Node2D, _target: Node, pos: Vector2) -> bool:
	_stick(p, pos)
	return true


func hit_wall(p: Node2D, pos: Vector2, normal: Vector2) -> bool:
	_stick(p, pos + normal * 6.0)
	return true


func steer(p: Node2D, delta: float) -> void:
	if not stuck:
		_fly += delta
		if _fly >= FLY:
			_stick(p, p.global_position)
		return
	age += delta
	if age >= Tuning.card_ram_fuse_s:
		blow(p)
		return
	var near: Array[Node2D] = []
	for q in p.get_tree().get_nodes_in_group(GROUP):
		var n := q as Node2D
		if n != null and not bool(n.get(&"_dead")) and n.global_position.distance_to(p.global_position) <= Tuning.card_ram_touch:
			near.append(n)
	if near.size() >= Tuning.card_ram_stack:
		for n in near:
			blow(n)


func _stick(p: Node2D, pos: Vector2) -> void:
	if stuck:
		return
	stuck = true
	p.call(&"hold")
	p.global_position = pos
	p.add_to_group(GROUP)


## Block `p` blows now (its blast), once.
static func blow(p: Node2D) -> void:
	if not is_instance_valid(p) or bool(p.get(&"_dead")):
		return
	p.remove_from_group(GROUP)
	p.call(&"explode", p.global_position)
