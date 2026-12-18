extends VariantElite
## M162 UNDELETE (mockup v61): RECYCLE BIN's elite, a restore arrow round a file. RESTORE runs in its
## room too (its adds leave their deleted files). Every Tuning.bin_undelete_every, when a file
## waits, it tells for bin_undelete_tell (a line from it to every file), then every file restores at
## once (BinRestore.restore_all). Walk over the files first and it has nothing to restore.

func _init() -> void:
	card_look = "undelete"
	kit_ground = 60.0
	kit_hit = Rect2(-45, -45, 90, 90)


func _ready() -> void:
	special_every = Tuning.bin_undelete_every
	special_tell = Tuning.bin_undelete_tell
	super()


func _bin() -> BinRestore:
	return get_tree().get_first_node_in_group(&"bin_restore") as BinRestore


func _can_special() -> bool:
	var b := _bin()
	return b != null and b.active and b.pending() > 0


func _special_fire() -> void:
	var b := _bin()
	if b != null:
		b.restore_all()


## For HeapMarks (the floor, everybody): a line to every file it is about to restore.
func heap_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var b := _bin()
	if special and b != null:
		for f in b.files:
			out.append({"kind": "lane", "from": global_position, "to": f["at"], "u": special_u(), "w": 6.0})
	return out
