class_name HeapChip
extends ChipDrop
## M79a (v15 stages_design.md 3.2, the plain MIMIC): a dormant mimic on a stage 2 floor. It is a
## loose chip in every pixel (ChipDrop's own drawing of the module it copies) but for its
## giveaway: two red pixels on its label. With Anticipation a red danger tick shows over it.
## Presentation only: the game wakes it (the player close, or a shot) and spawns the mimic.

var spot := Vector2.ZERO             ## where it lies (world px)
var tick := false                    ## Anticipation is slotted: the red "!" tick over it


func _draw() -> void:
	super()
	if id == "":
		return
	var k := int(Time.get_ticks_msec() / 125.0)
	var bob := [0, 1, 2, 2, 2, 1, 0, 0][k % 8] as int
	var top := -KitCard.CHIP.y - 6 - bob
	var x0 := -KitCard.CHIP.x / 2.0
	var red := KitArt.c("red", 3)
	# The label row under the die: two red pixels where a real chip has its pins' shadow.
	draw_rect(Rect2(x0 + 4, top + 20, 1, 1), red)
	draw_rect(Rect2(x0 + 17, top + 20, 1, 1), red)
	if tick:
		var t := KitArt.tex_of("tell_pin|0", func() -> KitBuf: return KitCard.tell_pin(true))
		draw_texture(t, Vector2(-t.get_width() / 2.0, top - t.get_height() - 3))
