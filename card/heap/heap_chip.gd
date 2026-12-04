class_name HeapChip
extends ChipDrop
## M79a (v15 stages_design.md 3.2, the plain MIMIC): a dormant mimic on a stage 2 floor. It is a
## loose chip in every pixel (ChipDrop's own drawing of the module it copies) but for its
## giveaway: two red pixels on its label. With Anticipation a red danger tick shows over it.
## Presentation only: the game wakes it (the player close, or a shot) and spawns the mimic.

var spot := Vector2.ZERO             ## where it lies (world px)
var tick := false                    ## Anticipation is slotted: the red "!" tick over it
## M81a (stage 3): the hacked mimic. It wears a slotted module's chip and copies its tag; its tells:
## static in the label window, a 1 px stripe in the tag's colour, red pins that twitch every 2 s.
var hacked := false
var copy_tag := ""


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
	if hacked:
		var calm := SaveGame.reduce_flashing()
		var sk := 0 if calm else int(Time.get_ticks_msec() / 110.0) % 4
		var st := KitArt.tex_of("mimic_static|%d" % sk, func() -> KitBuf: return KitHeap.static_veil(12, 9, sk if not calm else -1))
		draw_texture(st, Vector2(x0 + 5, top + 5))
		if copy_tag != "":
			draw_rect(Rect2(x0 + 1, top + KitCard.CHIP.y - 3, KitCard.CHIP.x - 2, 1), KitCard.tag_ramp(copy_tag)[3])
		var twitch := 0 if calm or (Time.get_ticks_msec() % 2000) > 160 else 1
		for i in 5:
			draw_rect(Rect2(x0 + 3 + i * 4, top + KitCard.CHIP.y + twitch, 2, 2), red)
	if tick:
		var t := KitArt.tex_of("tell_pin|0", func() -> KitBuf: return KitCard.tell_pin(true))
		draw_texture(t, Vector2(-t.get_width() / 2.0, top - t.get_height() - 3))
