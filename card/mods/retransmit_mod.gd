extends ProjectileMod
## M77 (the Packet SMG's rank-6 mechanic, RETRANSMIT): a packet that hits a wall instead of an
## enemy is sent again once: it turns at the wall toward the nearest live enemy (within
## Tuning.card_mod_spark_range x 2) with Tuning.card_packet_retransmit of its damage. No enemy in
## reach: it dies on the wall as before. No spawn, no RNG.

const SparkMod := preload("res://card/mods/spark_mod.gd")

var used := false


func hit_wall(p: Node2D, pos: Vector2, normal: Vector2) -> bool:
	if used:
		return false
	var best: Node2D = null
	var best_d := INF
	for e in p.get_tree().get_nodes_in_group(&"enemy"):
		var n := e as Node2D
		if n == null or n.is_queued_for_deletion():
			continue
		var h := Component.find(n, Health) as Health
		if h != null and h.dead:
			continue
		var d := pos.distance_squared_to(n.global_position)
		if d < best_d and d <= pow(Tuning.card_mod_spark_range * 2.0, 2.0):
			best_d = d
			best = n
	if best == null:
		return false
	used = true
	var speed := (p.get(&"velocity") as Vector2).length()
	var at := pos + normal * 2.0
	p.global_position = at
	p.set(&"velocity", (best.global_position - at).normalized() * speed)
	p.set(&"damage", float(p.get(&"damage")) * Tuning.card_packet_retransmit)
	p.set_meta(&"card_retransmit", true)
	return true
