extends GutTest
## M77c: the prototype chip (KitCard.chip state 0) after the v14 mockup (modules4.html,
## mod2_base.js protoCanvas), and the "V0.1" tape without its two stray ink pixels.


func _chip() -> KitBuf:
	return KitCard.chip("time_reload", "CONTROL", 0)


func test_size_unchanged() -> void:
	var b := _chip()
	assert_eq(Vector2i(b.w, b.h), KitCard.CHIP)


func test_tape_has_no_stray_pixels_by_the_one() -> void:
	# The old tape had ink at (14, 19) (top right) and (14, 23) (stuck to the "1"'s foot).
	var b := _chip()
	var tape := KitArt.c("bone", 3)
	for p: Vector2i in [Vector2i(14, 19), Vector2i(14, 23)]:
		assert_true(b.at(p.x, p.y).is_equal_approx(tape), "tape, not ink, at %s" % p)
	# The dot stays apart from the "1" (one bone column between them).
	assert_true(b.at(9, 23).is_equal_approx(KitArt.ink()), "the dot")
	assert_true(b.at(10, 23).is_equal_approx(tape), "a gap after the dot")


func test_die_is_a_dip_package() -> void:
	# The mockup's die: 18 wide (cols 2..19), four grey pins down each side.
	var b := _chip()
	for j in 4:
		assert_true(b.at(2, 3 + j * 4).is_equal_approx(KitArt.c("grey", 4)), "left pin %d" % j)
		assert_true(b.at(19, 4 + j * 4).is_equal_approx(KitArt.c("grey", 3)), "right pin %d" % j)


func test_jumper_is_a_thin_wire_and_the_board_runs_to_the_bottom() -> void:
	var b := _chip()
	var red := KitArt.ramp("red")
	assert_true(b.at(21, 3).is_equal_approx(red[2]), "the wire down the right edge")
	assert_false(b.at(20, 3).is_equal_approx(red[2]), "one px wide (was a 2 px block)")
	# No dark contact strip with an ink line: the mint board under the pads.
	assert_true(b.at(20, 23).is_equal_approx(KitArt.c("mint", 1)), "board beside the pads")
	assert_false(b.at(18, 22).is_equal_approx(KitArt.ink()), "no ink line over the contacts")
