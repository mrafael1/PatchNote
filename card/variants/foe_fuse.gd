extends KernelFoe
## M163 FUSE (mockup v61): POWER SUPPLY's walker, a glass fuse on legs. It walks at you (the
## walker's contact). When it dies it blows: Tuning.psu_fuse_blast_tell later a ring of sparks
## hits the player within psu_fuse_blast_r of where it died. So you do not kill it at your feet.

func _init() -> void:
	tune_root = "psu"
	heap_kind = "fuse"
	card_look = "fuse"


func _lunges() -> bool:
	return false


func _on_died(info: DamageInfo) -> void:
	if get_parent() != null:
		SkyStrike.at(get_parent(), global_position, Tuning.psu_fuse_blast_r, Tuning.psu_fuse_blast_tell, "orange")
	super(info)
