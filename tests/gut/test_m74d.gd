extends GutTest
## M74c (owner 2026-12-03, the v14 round 3-4 mockups): a module's widget by its state. Every
## module's widget differs as a prototype (the breadboard), "1.0" (today's, byte for byte) and
## overclocked (liquid-cooled); the overclocked chip wears the module's colour, not gold; the
## tubes flow, and under reduce_flashing they and the scan line stand still.

## The 1.0 widgets of every module (two sweep states each), as drawn before M74c.
## M82 (v17 HUD polish): re-pinned: the dark plates' bevel, the margin fixes, Locked room and Lucky 7.
## M82 batch 2: re-pinned again: Booster, Level-up, Gold, Infinite ammo redrawn; the small alignment fixes; the reel coin.
## M82 review: re-pinned: Locked room's cache face stays ink1 (only the chest dims).
## M91: re-pinned: Teleport's blast, Champion's reward column and Locked room's tray (drawn by state).
## M91.1: re-pinned: bits for coins, the heart and the tray's cells redrawn.
## M91.2: re-pinned: the other twelve widgets drawn by state.
## M91.3: re-pinned: the owner's fixes (Swarm's bits, Path's cards, Time-reload's marks, Fusion back).
## M91.4: re-pinned: Time-reload's marks 1 px left (centred after the margin fix).
## M109.2: re-pinned: the Booster's key cap is the module key (SPACE off a run), not F.
## M117.6: re-pinned: Slow motion 1.0 shows the slow arrows (no state stops time; the pause bars
## only under STEP MODE; M128: while STRATEGY MODE holds a turn fight). With s.stop forced on the old digest comes back (d3559f6...).
const DIGEST_1_0 := "9baba2642289d85ca746c677cc2928c2ce3305049851cb607541e99b2b5aedd4"
## M75: the digest covers the fifteen modules it was taken of (the six new ones are M75's).
const M74_IDS: Array[String] = ["anticipation", "auto_fire", "booster", "champion", "crates", "gold", "infinite_ammo", "level_up",
	"locked_room", "lucky_7", "slow_motion", "swarm", "teleport", "time_reload", "timer"]


func after_each() -> void:
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false


func _data(id: String, state: int, t := 0.25, anim := true) -> PackedByteArray:
	return KitCard.widget(id, KitCard.sweep_state(id, {}, 0.5), t, state, anim).img.get_data()


func test_every_module_has_three_different_widgets() -> void:
	assert_eq(CardModules.ids().size(), 33, "M134: thirty-three")
	for id in CardModules.ids():
		var p := _data(id, 0)
		var one := _data(id, 1)
		var oc := _data(id, 2)
		assert_ne(p, one, "%s: the prototype is a breadboard" % id)
		assert_ne(oc, one, "%s: overclocked is exaggerated" % id)
		assert_ne(p, oc, id)
		assert_eq(KitCard.widget(id, {}, 0.0).img.get_data(), KitCard.widget(id, {}, 0.0, 1).img.get_data(), "%s: 1.0 by default" % id)
		# The breadboard is perfboard: its plate's brown shows.
		var b := KitCard.widget(id, {}, 0.0, 0)
		var brown := 0
		for y in KitCard.WH:
			for x in KitCard.WW:
				var c := b.at(x, y)
				var pf := KitStates.perf()
				if absf(c.r - pf.r) + absf(c.g - pf.g) + absf(c.b - pf.b) < 0.02:
					brown += 1
		assert_gt(brown, 60, "%s: perfboard" % id)


func test_the_1_0_widget_is_todays_byte_for_byte() -> void:
	var all := PackedByteArray()
	for id in M74_IDS:
		for u: float in [0.0, 0.5]:
			all.append_array(KitCard.widget(id, KitCard.sweep_state(id, {}, u), 0.25, 1).img.get_data())
	assert_eq(all.hex_encode().sha256_text(), DIGEST_1_0)


func test_the_overclocked_chip_wears_the_module_colour_not_gold() -> void:
	var gd := KitArt.ramp("gold")
	for id in CardModules.ids():
		var tag := CardModules.tag_of(id)
		var chip := KitCard.chip(id, tag, 2)
		# M82 (v17 batch 2, the one OC chip rule): the casing wears the tube colour (gold for Shop, Path,
		# Gold, Champion, Locked room, Timer; orange for Crates), so "gold" counts gold outside that ramp.
		var cs := KitStates.hue_ramp(id, tag)
		var gold := 0
		var own := 0
		for y in 22:
			for x in KitCard.CHIP.x:
				if x >= 3 and x < 19 and y >= 3 and y < 18:
					continue   # the die and its icon
				var c := chip.at(x, y)
				for g: Color in gd:
					if c.is_equal_approx(g) and not cs.has(g):
						gold += 1
				for m: Color in cs:
					if c.is_equal_approx(m):
						own += 1
		assert_eq(gold, 0, "%s: no gold casing" % id)
		assert_gt(own, 40, "%s: a casing in its own colour" % id)
		var pins := 0
		for x in range(1, 21):
			if gd.has(chip.at(x, 23)):
				pins += 1
		assert_gt(pins, 10, "%s: the contacts stay gold" % id)
	assert_ne(KitCard.chip("booster", "LOOT", 2).at(1, 12), KitArt.c("gold", 2), "booster: no longer the gold casing")
	assert_eq(KitStates.colour("booster"), "magenta", "the mockup's pink booster")


func test_the_tubes_flow_and_stand_still_under_reduce_flashing() -> void:
	assert_ne(KitStates.tubes("time_reload", 0).img.get_data(), KitStates.tubes("time_reload", 1).img.get_data(), "the coolant flows")
	assert_ne(KitStates.tubes("booster", 0).img.get_data(), KitStates.tubes("time_reload", 0).img.get_data(), "tubes in the module's colour")
	assert_ne(KitStates.jumpers(0).img.get_data(), KitStates.tubes("booster", 0).img.get_data())
	# The scan line passes; without animation it does not.
	var lit := func(t: float, anim: bool) -> PackedByteArray: return KitCard.widget("time_reload", {}, t, 2, anim).img.get_data()
	assert_true(lit.call(1.0, true) != lit.call(2.0, true), "a scan line passes")
	assert_true(lit.call(1.0, false) == lit.call(2.0, false), "still under reduce_flashing")
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	var a := Tower.wires_tex("auto_fire", CardModule.OVERCLOCKED, 1).get_image().get_data()
	await wait_seconds(0.3)
	var b := Tower.wires_tex("auto_fire", CardModule.OVERCLOCKED, 1).get_image().get_data()
	assert_true(a == b, "a still frame")
	assert_true(a == KitStates.tubes("auto_fire", 0).img.get_data())


func test_the_overclocked_unit_fits_its_place() -> void:
	# The tubes' buffer spans the board between the widget and the bay only: above the bay's top,
	# left of the pair rail; the case adds one px round the widget and its shadow stops short of
	# the bay and of the board under the unit.
	var at := KitStates.WIRES_AT
	var size := KitStates.WIRES_SIZE
	assert_lte(at.y + size.y, KitTower.bay_rect(0).position.y - KitTower.unit_y(0), "nothing over the bay")
	assert_lte(at.x + size.x, KitTower.bay_rect(0).end.x, "nothing past the bay's right edge (M82: the unit moved 1 px right)")
	var top := 0
	var tb := KitStates.tubes("timer", 0)
	for y in 2:
		for x in tb.w:
			if tb.filled(x, y):
				top += 1
	assert_eq(top, 0, "the two top rows stay free for the pair tab above")
	var mount := KitTower.mount_rect(0)
	assert_lte(mount.position.x - 1 + KitStates.CASE_SIZE.x, KitTower.bay_rect(0).position.x, "the shadow stops before the bay")
	assert_lte(mount.position.y - 1 + KitStates.CASE_SIZE.y, KitTower.unit_y(0) + 46, "and above the board's furniture")
