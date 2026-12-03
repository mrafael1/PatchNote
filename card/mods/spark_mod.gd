extends ProjectileMod
## M74 (the chain spark bullet mod): when the shot's damage lands, the hit jumps to the nearest
## other live enemy within Tuning.card_mod_spark_range for Tuning.card_mod_spark_damage of the
## shot's damage (`jumps` times, each from the last one struck, never the same enemy twice).
## The 2-frame arc is the pistol's chain's (ChainArc). No spawn, no RNG.

const ChainArc := preload("res://weapons/traits/chain_arc.gd")

var jumps := 1
var sparks := 0   ## tests


func copy() -> ProjectileMod:
	var m: ProjectileMod = (get_script() as GDScript).new()
	m.jumps = jumps
	return m


func after_hit(p: Node2D, target: Node, _killed: bool) -> bool:
	var struck: Array[Node] = [target]
	var at: Vector2 = (target as Node2D).global_position if target is Node2D else p.global_position
	for j in jumps:
		var next := _nearest(at, struck)
		if next == null:
			break
		struck.append(next)
		sparks += 1
		var h := Component.find(next, Health) as Health
		if h != null:
			h.take(DamageInfo.make(float(p.damage) * Tuning.card_mod_spark_damage, &"projectile", p.faction, next.global_position, p.source_patch))
		if is_instance_valid(RunState.world):
			var arc := ChainArc.new()
			arc.from = at
			arc.to = next.global_position
			RunState.world.add_child.call_deferred(arc)
		at = next.global_position
	return false


## The nearest live enemy within range of `from` that was not struck yet (ties: group order).
static func _nearest(from: Vector2, struck: Array[Node]) -> Node2D:
	var best: Node2D = null
	var best_d := Tuning.card_mod_spark_range * Tuning.card_mod_spark_range
	for e in RunState.get_tree().get_nodes_in_group(&"enemy"):
		var n := e as Node2D
		if n == null or n in struck or n.is_queued_for_deletion():
			continue
		var h := Component.find(n, Health) as Health
		if h != null and h.dead:
			continue
		var d := from.distance_squared_to(n.global_position)
		if d < best_d or (best == null and d <= best_d):
			best_d = d
			best = n
	return best
