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


func test_m91_2_every_other_module_draws_one_look_a_state() -> void:
	# Fails before M91.2: these twelve ignored the state (or only showed it once something happened).
	for id: String in ["auto_fire", "time_reload", "grapple", "slow_motion", "anticipation", "flask", "crates", "swarm", "timer",
			"path", "mutation"]:
		assert_true(id in KitStates.BY_LEVEL, "%s draws by level" % id)
		var seen := {}
		for lv in 3:
			seen[KitCard.widget(id, {"still": true}, 0.0, lv, false).img.get_data()] = true
		assert_eq(seen.size(), 3, "%s: three different widgets, idle" % id)
	# Every module but Shop (its own per-state widget) and Fusion (M91.3: its effect is reworked first).
	assert_eq(CardModules.ids().size(), KitStates.BY_LEVEL.size() + 2)
	assert_false("fusion" in KitStates.BY_LEVEL)


func test_m91_2_the_modules_tell_their_widgets_what_the_new_parts_need() -> void:
	var gd := KitArt.ramp("gold")
	# Timer's streak ladder (four dashes under the seconds) lights with `streak`.
	var mint := KitArt.c("mint", 3)
	assert_eq(_count(_px("timer", {"streak": 0}, 1), Rect2i(40, 30, 20, 2), mint), 0)
	assert_eq(_count(_px("timer", {"streak": 2}, 1), Rect2i(40, 30, 20, 2), mint), 16, "two dashes of 4 x 2")
	assert_eq(_count(_px("timer", {"streak": 2}, 0), Rect2i(40, 30, 20, 2), mint), 0, "no ladder on the prototype")
	# M91.3: Mutation overclocked: the helix turns gold; the glass keeps nothing new.
	var helix := Rect2i(4, 4, 12, 36)
	assert_eq(_count(_px("mutation", {}, 1), helix, gd[4]), 0)
	assert_gt(_count(_px("mutation", {}, 2), helix, gd[4]), 5, "overclocked: gold strands")
	assert_eq(_px("mutation", {}, 1).img.get_region(Rect2i(20, 3, 41, 27)).get_data(), _px("mutation", {}, 2).img.get_region(Rect2i(20, 3, 41, 27)).get_data())
	# M91.3: Path's three cards do not touch: a clear row between them.
	var p := _px("path", {}, 1)
	for y: int in [11, 12, 20, 21]:
		assert_true(p.at(45, y).is_equal_approx(p.at(28, y)), "row %d between two cards is the screen" % y)
	assert_false(p.at(45, 16).is_equal_approx(p.at(28, 11)), "a card's row is not")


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
	var heart := KitArt.c("red", 3)   # the heart's body: on no other part of the columns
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
	var gun := Rect2i(54, 25, 5, 5)
	var grey := KitArt.c("grey", 4)
	assert_eq(_count(_px("locked_room", {}, 1), gun, grey), 0)
	assert_gt(_count(_px("locked_room", {}, 2), gun, grey), 8, "locked room overclocked: the gun")
	# M91.1: the gun keeps 1 px off the tray's edge (x 59), and the overclock leaves the tray dark.
	assert_true(_px("locked_room", {}, 2).at(59, 26).is_equal_approx(KitArt.c("ink", 1)), "a clear column right of the gun")
	assert_true(KitCard.widget("locked_room", {}, 0.0, 2).at(59, 26).is_equal_approx(KitArt.c("ink", 1)), "overclocked: the tray's face stays ink1")
	# The crowns are centred in their slot (inside x 42..56): the same margin on both sides.
	var oc := _px("champion", {}, 2)
	var lo := 99
	var hi := -1
	for x in range(42, 57):
		if _count(oc, Rect2i(x, 30, 1, 9), gold) > 0:
			lo = mini(lo, x)
			hi = maxi(hi, x)
	assert_eq(lo - 42, 56 - hi, "the crowns' margins")
