extends ProjectileMod
## M77 (the Firewall's flame): where a flame ends (its short life runs out, a wall, its last
## pierce) the floor catches: one burning tile there (GunFx.add_fire; a new tile at most every
## Tuning.card_fire_every_s, so a stream lays a line, not a carpet). A flame that leaves the room
## with it (an enter_room) lays nothing. No spawn, no RNG.


func despawned(p: Node2D) -> void:
	var fx := p.get_tree().get_first_node_in_group(&"card_gun_fx") if p.is_inside_tree() else null
	if fx != null:
		fx.call(&"add_fire", p.global_position)
