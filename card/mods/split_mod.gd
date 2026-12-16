extends ProjectileMod
## M74 (the split bullet mod): after Tuning.card_mod_split_after seconds of flight the shot
## becomes `parts` shots in an even fan (Tuning.card_mod_split_deg between two, no RNG), each
## with Tuning.card_mod_split_damage of its damage and its other fields (pierce, bounces, blast,
## the chain spark). The parts go through RunState.spawn as player shots, as Cluster's bomblets
## do; they never split again.

const PROJECTILE := preload("res://entities/projectile.tscn")

var parts := 2
var done := false
var children: Array[Node] = []   ## tests
var _age := 0.0


func steer(p: Node2D, delta: float) -> void:
	if done:
		return
	if p.has_method(&"is_held") and bool(p.call(&"is_held")):
		done = true   # M145.2: a shell that stuck keeps its own fuse and blast
		return
	_age += delta
	if _age < Tuning.card_mod_split_after:
		return
	done = true
	var v: Vector2 = p.velocity
	var step := deg_to_rad(Tuning.card_mod_split_deg)
	for k in parts:
		var c := RunState.spawn(PROJECTILE, p.global_position, {
			&"kind": p.kind,
			&"faction": p.faction,
			&"velocity": v.rotated((k - (parts - 1) / 2.0) * step),
			&"damage": float(p.damage) * Tuning.card_mod_split_damage,
			&"auto_fired": p.auto_fired,
			&"pierce_left": p.pierce_left,
			&"bounces_left": p.bounces_left,
			&"size": float(p.size) * 0.8,
			&"lifetime": p.lifetime,
			&"blast_radius": p.blast_radius,
			&"knockback": p.knockback,
			&"weapon_id": p.weapon_id,
			&"source_patch": p.source_patch,
			&"origin": p.origin,
			&"hot": p.hot,
		})
		if c == null:
			continue
		for m: ProjectileMod in p.mods():
			if m != self and m.has_method(&"copy"):
				c.add_mod(m.call(&"copy"))
		children.append(c)
	p.despawn()
