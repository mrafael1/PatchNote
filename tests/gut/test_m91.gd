extends GutTest
## M91 (first batch): Teleport, Champion and Locked room draw one widget a state, and the part each
## state adds is the state's effect. Fails before M91: the three widgets ignored `level`.


func _px(id: String, s: Dictionary, lv: int) -> KitBuf:
	var d := s.duplicate()
	d["level"] = lv
	d["still"] = true
	return KitCard._widget_1(id, d, 0.0)


func _count(b: KitBuf, r: Rect2i, c: Color) -> int:
	var n := 0
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if b.at(x, y).is_equal_approx(c):
				n += 1
	return n


func test_the_three_widgets_draw_one_look_a_state() -> void:
	for id: String in ["teleport", "champion", "locked_room"]:
		assert_true(id in KitStates.BY_LEVEL, "%s draws by level" % id)
		var seen := {}
		for lv in 3:
			seen[_px(id, {}, lv).img.get_data()] = true
		assert_eq(seen.size(), 3, "%s: three different widgets" % id)


func test_teleport_shows_the_blast_from_1_0_and_two_charges_overclocked() -> void:
	var o := KitArt.ramp("orange")
	var pad := Rect2i(38, 6, 20, 18)   # the pad the figure left (side 0: the right one)
	assert_eq(_count(_px("teleport", {"side": 0}, 0), pad, o[3]), 0, "prototype: no blast")
	assert_gt(_count(_px("teleport", {"side": 0}, 1), pad, o[3]), 5, "1.0: the burst on the pad it left")
	# Overclocked: two batteries; one charge held and the cooldown at 1/3 fills the second in part.
	var lime := KitArt.ramp("lime")
	var full := _count(_px("teleport", {"held": 2, "charges": 3}, 2), Rect2i(4, 33, 40, 8), lime[3])
	var one := _count(_px("teleport", {"held": 1, "charges": 1}, 2), Rect2i(4, 33, 40, 8), lime[3])
	var none := _count(_px("teleport", {"held": 0, "charges": 0}, 2), Rect2i(4, 33, 40, 8), lime[3])
	assert_gt(full, one)
	assert_gt(one, none)
	assert_eq(none, 0, "no charge, cooldown just started: both batteries empty")


func test_champion_and_locked_room_show_one_more_reward_a_state() -> void:
	var heart := KitArt.c("red", 4)   # the heart's highlight: on no other part of the columns
	var col := Rect2i(42, 18, 15, 9)
	assert_eq(_count(_px("champion", {}, 0), col, heart), 0, "champion prototype: bits only")
	assert_gt(_count(_px("champion", {}, 1), col, heart), 0, "champion 1.0: the heart")
	var crowns := Rect2i(42, 30, 15, 9)
	var gold := KitArt.c("gold", 3)
	assert_eq(_count(_px("champion", {}, 1), crowns, gold), 0)
	assert_gt(_count(_px("champion", {}, 2), crowns, gold), 20, "champion overclocked: the three crowns")
	var tray := Rect2i(47, 24, 6, 7)
	assert_eq(_count(_px("locked_room", {}, 0), tray, heart), 0, "locked room prototype: bits only")
	assert_gt(_count(_px("locked_room", {}, 1), tray, heart), 0, "locked room 1.0: the heart")
	var gun := Rect2i(54, 25, 6, 4)
	var grey := KitArt.c("grey", 3)
	assert_eq(_count(_px("locked_room", {}, 1), gun, grey), 0)
	assert_gt(_count(_px("locked_room", {}, 2), gun, grey), 10, "locked room overclocked: the gun")
