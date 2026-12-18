extends KernelFoe
## M163 TEMP (mockup v61): RECYCLE BIN's fodder, a temp file. Weak and slow, Tuning.bin_temp_group
## a spawn (VariantFoes.spawn). Each one leaves a file of its own (RESTORE brings back one TEMP
## each), so a group killed from far away comes back as a group: shred as you go.

func _init() -> void:
	tune_root = "bin"
	heap_kind = "temp"
	card_look = "temp"
