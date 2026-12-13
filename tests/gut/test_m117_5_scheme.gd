extends GutTest
## M117.5 (owner): the module's hover plate (the "scheme", InstallFx.plate_buf): every icon row
## leaves 1 px above the plate's bottom ink, starts at the old left anchor with the same margin top
## and bottom in its band, and the six modules that
## fell back to the plain cross (Anticipation, Champion, Crates, Locked room, Swarm, Timer) have
## their own sign.

const OWN_SIGN := ["anticipation", "champion", "crates", "locked_room", "swarm", "timer"]


func before_each() -> void:
	SaveGame.go_inert()


## True when the plate draws something at (i, j) other than its plain dark ground (the ground of
## that row read at the plate's right edge, past every row's content).
func _drawn(g: KitBuf, i: int, j: int) -> bool:
	return not g.at(i, j).is_equal_approx(g.at(g.w - 3, j))


func test_every_plate_leaves_a_row_above_its_bottom_ink() -> void:
	for id in CardModules.ids():
		for st in [-1, 0, 1, 2]:
			var g := InstallFx.plate_buf(id, 2, false, st)
			var j := g.h - 2
			var hit := -1
			for i in range(4, g.w - 2):
				if _drawn(g, i, j):
					hit = i
					break
			assert_eq(hit, -1, "%s (state %d): nothing on the row above the bottom ink (x %d)" % [id, st, hit])


func test_every_icon_row_starts_at_the_left_anchor_and_is_centred_in_its_band() -> void:
	for id in CardModules.ids():
		var g := InstallFx.plate_buf(id, 2, false)
		var x0 := g.w
		var x1 := -1
		var y0 := g.h
		var y1 := -1
		for j in range(15, g.h - 1):
			for i in range(4, g.w - 1):
				if _drawn(g, i, j):
					x0 = mini(x0, i)
					x1 = maxi(x1, i)
					y0 = mini(y0, j)
					y1 = maxi(y1, j)
		assert_gt(x1, x0, "%s draws a row" % id)
		assert_eq(x0, InstallFx.ROW_X, "%s: the row starts at the old left anchor" % id)
		assert_gt((g.w - 2) - x1, 2, "%s: the row stays inside the plate" % id)
		# The band: rows 16..29 (row 15 under the separator and row 30 over the bottom ink stay clear).
		var top := y0 - InstallFx.ROW_Y
		var bottom := (InstallFx.ROW_Y + InstallFx.ROW_H - 1) - y1
		assert_gte(top, 0, "%s: under the separator's gap" % id)
		assert_gte(bottom, 0, "%s: over the bottom margin" % id)
		assert_lte(absi(top - bottom), 1, "%s: the same margin top and bottom (top %d, bottom %d)" % [id, top, bottom])


func test_the_six_have_their_own_sign_not_the_cross() -> void:
	var ramp := KitCard.tag_ramp("RISK")
	var cross := KitBuf.new(40, 14)
	InstallFx._sign(cross, "no_such", 0, 1, ramp)
	var seen := {}
	for id: String in OWN_SIGN:
		var g := KitBuf.new(40, 14)
		InstallFx._sign(g, id, 0, 1, ramp)
		assert_gt(g.count(), 20, "%s draws a sign" % id)
		assert_ne(g.img.get_data(), cross.img.get_data(), "%s: its own sign, not the cross" % id)
		var data := g.img.get_data()
		assert_false(seen.has(data), "%s: a sign of its own" % id)
		seen[data] = true


func test_infinite_ammo_shows_the_huds_infinity_not_glasses() -> void:
	# Owner: the old icon and sign read as spectacles (two rings and a bridge bar). Now the middle
	# column of the icon's rings crosses (no bar on the middle rows) and the plate's mark is the HUD's.
	var ic := KitCard.icon("infinite_ammo", "CONTROL")
	assert_true(ic.filled(7, 5) and ic.filled(8, 5), "the loops cross at the middle")
	assert_false(ic.filled(6, 5) or ic.filled(9, 5) or ic.filled(7, 4) or ic.filled(8, 6), "no bridge bar through the crossing")
	assert_true(ic.filled(6, 4) and ic.filled(9, 4) and ic.filled(6, 6) and ic.filled(9, 6), "an X: the strokes run in diagonally")
	assert_true(ic.filled(5, 3) and ic.filled(10, 3) and ic.filled(5, 7) and ic.filled(10, 7), "the X spans three rows each side")
	var lo := 16
	var hi := -1
	for y in 16:
		for x in 16:
			if ic.filled(x, y):
				lo = mini(lo, x)
				hi = maxi(hi, x)
	assert_eq(lo, 15 - hi, "the same margin left and right")
	var g := KitBuf.new(80, 16)
	InstallFx.hints(g, "infinite_ammo", 0, 1)
	var mark := KitBuf.new(19, 9).grid(InstallFx.INF_MARK, {"X": Color.WHITE}, 0, 0)
	assert_true(mark.filled(9, 4) and not mark.filled(9, 2) and not mark.filled(9, 6), "the mark's loops cross at one point")
	var found := false
	for oy in range(0, 8):
		for ox in range(0, 60):
			if not found and _has_at(g, mark, ox, oy):
				found = true
	assert_true(found, "the plate shows the HUD's infinity mark")


func _has_at(g: KitBuf, mark: KitBuf, ox: int, oy: int) -> bool:
	for j in mark.h:
		for i in mark.w:
			if mark.filled(i, j) and not g.at(ox + i, oy + j).is_equal_approx(Color.WHITE):
				return false
	return true


func test_every_module_icon_is_centred_in_its_chip_window() -> void:
	# Owner (M117.5): "some icons aren't centred inside the module". The chip's window shows the
	# icon's cols 0..15 and rows 0..14 (row 15 is the window's shade on 1.0, cut on V0.1 and OC).
	# Margins match each side, or differ by 1 only when the content's size makes exact impossible
	# (an odd width in 16 columns, an even height in 15 rows). Fails before M117.5 on Champion,
	# Crates, Evolve, Fusion, Shop, Slow motion, Swarm and Time-reload (one row low).
	for id in CardModules.ids():
		var r := KitCard.icon(id, CardModules.tag_of(id)).img.get_used_rect()
		var left := r.position.x
		var right := 15 - (r.end.x - 1)
		var top := r.position.y
		var bottom := 14 - (r.end.y - 1)
		assert_gte(bottom, 0, "%s: inside the window (rows 0..14)" % id)
		assert_lte(absi(left - right), r.size.x % 2, "%s: centred across (left %d, right %d)" % [id, left, right])
		assert_lte(absi(top - bottom), 1 - r.size.y % 2, "%s: centred down (top %d, bottom %d)" % [id, top, bottom])
