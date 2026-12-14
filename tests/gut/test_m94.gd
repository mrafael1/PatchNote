extends GutTest
## M94 (owner 2026-12-07): the HUD's hardware in the live run: the buff bar and the banner's dock,
## the USB lead and the jumper cables (HudLinks), one pin colour an edge on the rack's chips.
## These fail on the M93 tree (727f234): no CardGame.buff_bar, no HudLinks, no
## CardCombos.edge_partners, no Tower.pin_lit.

const TEST_LOG := "user://m94_check/runs.jsonl"

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	RunState.clear_time_factor(CardGame.HURT_STOP)
	HumanInput.release_hud()
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	Telemetry.log_path = Telemetry.DEFAULT_PATH


func _boot() -> void:
	CardGame.next_stage_no = 1
	CardGame.next_seed = 7
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


# --- the pins ---------------------------------------------------------------------------------

func test_one_colour_an_edge_one_partner_bottom_only() -> void:
	# M95: the colour is the boost. Every module has a colour on each edge, never the same twice;
	# every colour is a link with a boost; each colour sits on 4 or 5 top and 4 or 5 bottom edges.
	assert_eq(CardCombos.edge_colours("auto_fire"), ["cyan", "red"] as Array[String])
	assert_eq(CardCombos.edge_colours("nothing"), ["", ""] as Array[String])
	var tops := {}
	var bottoms := {}
	# M95.2: no flat edge: all 24 have teeth on both edges; nine wear one colour on both.
	var one_colour: Array[String] = []
	for id: String in CardModules.DEFS:
		var e := CardCombos.edge_colours(id)
		for k in 2:
			assert_ne(CardCombos.link_name(e[k]), "", "%s: edge %d has teeth of a link's colour" % [id, k])
		tops[e[0]] = int(tops.get(e[0], 0)) + 1
		bottoms[e[1]] = int(bottoms.get(e[1], 0)) + 1
		if e[0] == e[1]:
			one_colour.append(id)
	one_colour.sort()
	# M136: Clock orange on both (the only colour under 7 on either edge): a tenth.
	assert_eq(one_colour, ["bank", "champion", "clock", "flask", "fusion", "locked_room", "lucky_7", "mutation", "shop", "timer"] as Array[String])
	assert_eq(CardCombos.edge_colours("flask"), ["mint", "mint"] as Array[String])
	assert_eq(CardCombos.EDGES.size(), CardModules.DEFS.size())
	assert_eq(CardCombos.LINKS.size(), 5)
	for row: Array in CardCombos.LINKS:
		var col := String(row[5])
		assert_between(int(tops.get(col, 0)), 3, 7, "%s on top edges" % col)   # M108: Katana red / violet, Parry violet / cyan (owner 2026-12-09)
		assert_between(int(bottoms.get(col, 0)), 3, 7, "%s on bottom edges" % col)
		assert_eq(KitStates.colour(String((row[1] as Array)[0]), ""), col, "%s: its strip's module is that colour" % String(row[0]))
		assert_eq(CardCombos.boost_row(String(row[0])), row)
	# M94.1 / M94.4: the rack's big teeth: the palette's own steps, one down at rest, the whole ramp
	# when matched. Never a grey.
	var r := KitArt.ramp("cyan")
	var rest := KitSlots.pin_ramp(r, true)
	assert_eq(KitSlots.pin_ramp(r, false), r)
	assert_eq(rest[1], r[2], "at rest: the body one step down, as saturated")
	assert_eq(rest[0], r[2], "M99.1: no step-1 shade at rest (red / orange and the blues read alike there)")
	var cells := func(g: KitBuf, col: Color) -> int:
		var n := 0
		for y in g.h:
			for x in g.w:
				var c := g.at(x, y)
				if c.a > 0.5 and absf(c.r - col.r) + absf(c.g - col.g) + absf(c.b - col.b) < 0.02:
					n += 1
		return n
	var open := KitSlots.joint(KitSlots.OPEN_D, {"tone": "open", "pin": "cyan"}, {})
	var full: Array = KitArt.ramp("cyan")
	assert_gt(cells.call(open, KitSlots.pin_ramp(full, true)[1]), 20, "five teeth in the partner's colour, dimmed")
	assert_eq(cells.call(open, KitArt.ramp("orange")[1]), 0, "no copper left")
	assert_gt(cells.call(open, KitArt.ink()), 20, "the dark outline")
	var hi := KitSlots.joint(KitSlots.OPEN_D, {"tone": "hi", "pin": "cyan"}, {})
	assert_gt(cells.call(hi, full[3]), 20, "matched: full bright")
	assert_gt(cells.call(hi, full[4]), 4, "matched: the highlight pixels")


func test_an_edge_is_live_when_its_own_partner_sits_against_it() -> void:
	await _boot()
	assert_true(game.card.slot_in("anticipation", 0))
	assert_true(game.card.slot_in("auto_fire", 1))
	assert_true(game.card.slot_in("swarm", 2))
	assert_true(game.card.slot_in("teleport", 3))
	# Anticipation's bottom and Auto-fire's top are cyan; Auto-fire's bottom and Swarm's top are red;
	# Swarm's bottom is mint, Teleport's top violet.
	assert_true(game.tower.pin_lit(1, 0) and game.tower.pin_lit(1, 1), "the sandwich: both of Auto-fire's edges")
	assert_true(game.tower.pin_lit(0, 1), "the facing row is live too")
	assert_false(game.tower.pin_lit(0, 0), "nothing above bay 1")
	assert_true(game.tower.pin_lit(2, 0))
	assert_false(game.tower.pin_lit(2, 1), "mint on violet: no snap")
	assert_false(game.tower.pin_lit(3, 0))
	assert_eq(game.tower.tooth_pin(1, false), "cyan")
	assert_eq(game.tower.tooth_pin(1, true), "red")
	assert_eq(game.tower.tooth_pin(0, true), "cyan", "the two facing rows are one colour")
	assert_eq(game.tower.tooth_pin(3, false), "violet")
	assert_eq(game.card.boost("fire_rate"), 0.15, "the cyan link: RAPID LINK")
	assert_eq(game.card.boost("damage"), 0.1, "the red link: POWER LINK")
	assert_true(game.card.has_combo("RAPID LINK"))
	# Moved away: no two facing edges match any more. No snap, no light, no boost.
	assert_true(game.card.move(1, 3))
	assert_eq(game.card.ids(), ["anticipation", "teleport", "swarm", "auto_fire"] as Array[String])
	for i in 4:
		assert_false(game.tower.pin_lit(i, 0) or game.tower.pin_lit(i, 1), "bay %d" % i)
	assert_eq(game.card.boost("fire_rate"), 0.0)
	assert_eq(game.card.boost("damage"), 0.0)
	assert_false(game.card.has_combo("RAPID LINK"))


func test_same_colour_always_snaps_and_different_colours_never_do() -> void:
	# Every ordered pair of modules: a snap exactly when the upper one's bottom colour is the lower
	# one's top colour, and its tag is that colour's link.
	var snaps := 0
	for a: String in CardModules.DEFS:
		for b: String in CardModules.DEFS:
			if a == b:
				continue
			var same := CardCombos.edge_colours(a)[1] != "" and CardCombos.edge_colours(a)[1] == CardCombos.edge_colours(b)[0]
			assert_eq(CardCombos.snaps_down(a, b), same, "%s over %s" % [a, b])
			var found := CardCombos.find([a, b])
			assert_eq(found.size(), 1 if same else 0, "%s over %s" % [a, b])
			if same:
				snaps += 1
				assert_eq(String(found[0][0]), CardCombos.link_name(CardCombos.edge_colours(a)[1]))
	assert_eq(snaps, 235, "M136: 235 of the 1190 orders (M135: 223 of 1122; M134: 210 of 1056; M133: 196 of 992; M132: 183 of 930; M131: 172 of 870; M130: 161 of 812; M109: 149 of 756; M108: 125 of 650; M99: 105 of 552; M95.2: 103; 76 with M95.1's flat edges)")
	assert_eq(CardCombos.edge_colours("infinite_ammo"), ["red", "cyan"] as Array[String], "M99: no reload link on endless ammo")
	assert_eq(CardCombos.link_name(CardCombos.link_colour("time_reload", "infinite_ammo")), "", "LOADER LINK no longer reaches it")
	# M95.2: a one-colour module snaps on both edges, in that colour.
	assert_true(CardCombos.snaps_down("flask", "lucky_7"), "mint under Flask")
	assert_true(CardCombos.snaps_down("lucky_7", "flask"), "mint over Flask")
	assert_true(CardCombos.snaps_down("evolve", "timer"), "violet over Timer")
	assert_false(CardCombos.snaps_down("flask", "timer"), "mint on violet")
	assert_true(CardCombos.snaps_down("anticipation", "auto_fire"), "cyan on cyan")
	assert_false(CardCombos.snaps_down("auto_fire", "anticipation"), "red on violet")
	assert_true(CardCombos.snaps_down("path", "auto_fire"), "any two modules: Path was never Auto-fire's partner")
	assert_eq(CardCombos.find(["grapple", "crates"]), [], "an old pair (SLINGSHOT) with unlike colours")
	assert_eq(CardCombos.find(["crates", "grapple"]), [])
	# Two seams of one colour: the tag twice, the boosts add up.
	assert_eq(CardCombos.find(["anticipation", "auto_fire", "quick_draw", "champion"]),
			[["RAPID LINK", 0, 1], ["POWER LINK", 1, 2], ["RAPID LINK", 2, 3]])
	assert_eq(CardCombos.stacked_readout("RAPID LINK", 1), "+15% FIRE RATE")
	assert_eq(CardCombos.stacked_readout("RAPID LINK", 2), "+30% FIRE RATE")
	assert_eq(CardCombos.stacked_readout("LOADER LINK", 3), "-45% RELOAD TIME")
	assert_eq(CardCombos.stacked_readout("NOTHING", 2), "")
	assert_eq(CardCombos.links(["auto_fire", "anticipation", "auto_fire"]), [false, true] as Array[bool])
	# The secret combos are card-wide, as before: no colour needed.
	assert_true(CardCombos.BULLET_TIME in CardCombos.formed(["slow_motion", "flask", "anticipation"]))
	# M128: the runs are gone (STEP MODE); STRATEGY MODE forms anywhere, any order.
	assert_true(CardCombos.STRATEGY_MODE in CardCombos.formed(["path", "flask", "slow_motion", "anticipation"]))


func test_two_seams_of_a_colour_show_x2_and_the_total() -> void:
	await _boot()
	for i in 4:
		assert_true(game.card.slot_in(["anticipation", "auto_fire", "quick_draw", "champion"][i], i))
	assert_eq(game.link_counts(), {"RAPID LINK": 2, "POWER LINK": 1})
	assert_almost_eq(game.card.boost("fire_rate"), 0.3, 0.0001, "two cyan seams add up")
	# M95.2: Champion's one colour on both edges: teeth under it too.
	assert_eq(game.tower.tooth_pin(3, true), "cyan")
	assert_eq(game.tower.tooth_pin(3, false), "cyan")
	game.buff_bar.add("snap", "RAPID LINK", "+15% FIRE RATE", "auto_fire")
	game.buff_bar.add("snap", "POWER LINK", "+10% DAMAGE", "swarm")
	game.buff_bar.sync_counts(game.link_counts())
	assert_eq(int(game.buff_bar.chips[0]["n"]), 1, "M101.2: x2 waits for its chip to land")
	game.buff_bar.add("snap", "RAPID LINK", "+30% FIRE RATE", "auto_fire", 0.0, 2)   # the banner's x2 chip lands
	assert_eq(int(game.buff_bar.chips[0]["n"]), 2)
	assert_eq(String(game.buff_bar.chips[0]["readout"]), "+30% FIRE RATE", "the tooltip reads the total")
	assert_eq(int(game.buff_bar.chips[1].get("n", 1)), 1)
	assert_eq(String(game.buff_bar.chips[1]["readout"]), "+10% DAMAGE")
	# One seam lost: back to one, no badge.
	game.buff_bar.sync_counts({"RAPID LINK": 1, "POWER LINK": 1})
	assert_eq(int(game.buff_bar.chips[0]["n"]), 1)
	assert_eq(String(game.buff_bar.chips[0]["readout"]), "+15% FIRE RATE")
	# M98: the count is the chip's foot pips (the x2 / x3 badge is gone): one, two, three lit.
	var cy := KitArt.ramp("cyan")
	var rows: Array = BuffBar.glyph_of("snap", "RAPID LINK")
	for n in [1, 2, 3]:
		var chip := KitRoute.buff_chip(rows, cy, cy, -1.0, false, "snap", n)
		for i in 3:
			assert_eq(chip.at(2 + i * 4, 11), cy[4] if i < n else cy[0], "x%d: pip %d" % [n, i])
		assert_eq(chip.at(4, 11), KitArt.ink(), "a gap between the pips")
		assert_eq(chip.at(1, 5), cy[3] if n == 3 else cy[2], "the rim brightens at three")


# --- the buff bar, live -----------------------------------------------------------------------

func test_a_link_growing_to_x2_and_x3_is_called_out() -> void:
	# M98.2 (owner 2026-12-09): the banner alone. A count rides on the strip; a higher one takes it over.
	var b := ComboBanner.new()
	add_child_autofree(b)
	assert_eq(ComboBanner.label("RAPID LINK", 1), "RAPID LINK")
	assert_eq(ComboBanner.label("RAPID LINK", 3), "RAPID LINK x3")
	b.snap("RAPID LINK", 2, "+30% FIRE RATE")
	assert_eq(ComboBanner.strips(b.showing()), [["RAPID LINK", "+30% FIRE RATE", "auto_fire", 0.0, 2]])
	b.snap("RAPID LINK", 3, "+45% FIRE RATE")
	assert_eq(b.queue.size(), 1, "the same strip")
	assert_eq(int(ComboBanner.strips(b.showing())[0][4]), 3)
	assert_eq(String(ComboBanner.strips(b.showing())[0][1]), "+45% FIRE RATE")
	b.snap("POWER LINK")
	assert_eq(int(ComboBanner.strips(b.showing())[1][4]), 1, "a plain snap: no count")
	# In the run: RAPID LINK already shown at one seam; a second cyan seam snaps.
	await _boot()
	for i in 4:
		assert_true(game.card.slot_in(["anticipation", "auto_fire", "quick_draw", "champion"][i], i))
	game.combo_banner.clear()
	game.buff_bar.add("snap", "RAPID LINK", "+15% FIRE RATE", "auto_fire")
	for n: String in ["RAPID LINK", "POWER LINK"]:
		game.combos_shown[n] = true
		game.combos_said[n] = true
		game.links_shown[n] = 1
	game._on_snapped(0)
	var st: Array = ComboBanner.strips(game.combo_banner.showing())
	assert_eq(st.size(), 1, "only the link that grew")
	assert_eq(String(st[0][0]), "RAPID LINK")
	assert_eq(int(st[0][4]), 2)
	assert_eq(String(st[0][1]), "+30% FIRE RATE", "the total")
	assert_eq(int(game.links_shown["RAPID LINK"]), 2)
	# Its chip flies to the chip that is already on the bar, and no second chip docks.
	assert_eq(game.buff_dock_of("RAPID LINK"), game.buff_bar.at_of("RAPID LINK"))
	assert_eq(game.buff_dock_of("NOT THERE"), Vector2.INF)
	game._on_banner_docked(game.combo_banner.showing())
	assert_eq(game.buff_bar.chips.size(), 1)
	# The same seam again: nothing new. The link shrinks, then grows: said again.
	game.combo_banner.clear()
	game._on_snapped(0)
	assert_true(game.combo_banner.queue.is_empty(), "x2 was said")
	game.links_shown["RAPID LINK"] = 1
	game._on_snapped(0)
	assert_eq(game.combo_banner.queue.size(), 1)


func test_the_banner_docks_into_the_runs_buff_bar_and_a_lost_combo_leaves() -> void:
	await _boot()
	assert_not_null(game.buff_bar)
	assert_true(game.buff_bar.chips.is_empty(), "nothing by default")
	await wait_process_frames(2)
	var st := game.hud_links.status
	assert_eq(game.buff_bar.position.x, st.end.x + HudLinks.GAP, "11 px right of the status bar")
	assert_eq(game.buff_bar.position.y, st.position.y, "same top")
	assert_true(game.card.slot_in("locked_room", 0))   # M99: PANIC ROOM's pair, orange on orange: LOADER LINK (was HOT LOOP)
	assert_true(game.card.slot_in("booster", 1))
	game.call_out_secrets()
	game.combo_banner.snap("LOADER LINK")
	var data := game.hud_links.datas
	game.combo_banner.advance(game.combo_banner.life() + 0.01)
	assert_eq(game.buff_bar.chips.size(), 2, "the secret combo and its snap")
	assert_eq(String(game.buff_bar.chips[0]["kind"]), "secret")
	assert_eq(String(game.buff_bar.chips[1]["name"]), "LOADER LINK")
	assert_eq(String(game.buff_bar.chips[1]["readout"]), "-15% RELOAD TIME")
	assert_eq(BuffBar.glyph_key("snap", "LOADER LINK"), "stat:reload")
	assert_eq(BuffBar.rim_of("snap", "level_up"), KitArt.ramp("orange"), "M95: the chip's rim is the link's colour")
	assert_ne(BuffBar.glyph_key("snap", "LOADER LINK"), BuffBar.glyph_key("secret", CardCombos.PANIC_ROOM), "M94.2: each its own glyph")
	assert_eq(game.hud_links.datas, data + 2, "a pulse crosses the jumpers for each chip")
	# Pulled apart: the snap's chip leaves, the card-wide secret combo stays.
	assert_true(game.card.move(1, 3))
	await wait_process_frames(2)
	assert_true(game.buff_bar.has(CardCombos.PANIC_ROOM))
	assert_false(game.buff_bar.has("LOADER LINK"))
	assert_eq(game.card.eject(3), "booster")
	await wait_process_frames(2)
	assert_true(game.buff_bar.chips.is_empty())
	# A banner whose combo is already gone docks nothing.
	game.combo_banner.secret(CardCombos.PANIC_ROOM)
	game.combo_banner.advance(game.combo_banner.life() + 0.01)
	assert_true(game.buff_bar.chips.is_empty())


func test_timed_buffs_show_while_they_run() -> void:
	await _boot()
	assert_true(game.card.slot_in("quick_draw", 0))
	await wait_process_frames(2)
	assert_true(game.timed_buffs().is_empty())
	var qd := game.card.module("quick_draw")
	qd.set(&"boost_left", 2.0)
	var list := game.timed_buffs()
	assert_eq(list.size(), 1)
	assert_eq(String(list[0][0]), "QUICK-DRAW")
	assert_eq(String(list[0][2]), "quick_draw")
	game.buff_bar.sync_timed(list)
	assert_true(game.buff_bar.has("QUICK-DRAW"))
	assert_eq(String(game.buff_bar.chips[0]["kind"]), "timed")
	assert_almost_eq(float(game.buff_bar.chips[0]["left"]), 2.0, 0.0001)
	game.buff_bar.sync_timed([])
	assert_false(game.buff_bar.has("QUICK-DRAW"), "over: it leaves")
	# The Crates buffs are the bar's now, not the wall rail's.
	assert_true(game.hud.buffs_in_bar)
	game.hud.buffs = [["feet", 4.0, 0.5]]
	list = game.timed_buffs()
	assert_eq(String(list[list.size() - 1][0]), "CRATE BOOTS")
	assert_almost_eq(float(list[list.size() - 1][4]), 8.0, 0.001, "its whole length, from the fraction left")


# --- the connectors ---------------------------------------------------------------------------

func test_the_usb_lead_answers_a_lost_heart_and_a_pickup() -> void:
	await _boot()
	RunState.invincible = false
	await wait_process_frames(2)
	assert_eq(game.hud_links.sparks, 0)
	assert_eq(game.hud_links.surges, 0)
	assert_true(game.hud.health.take(DamageInfo.make(1.0, &"contact", &"enemy", game.player.global_position + Vector2(50, 0))))
	await wait_process_frames(3)
	assert_eq(game.hud_links.sparks, 1, "a heart lost: the plug sparks")
	game.bits += 3
	await wait_process_frames(3)
	assert_eq(game.hud_links.surges, 1, "bits picked up: a surge down the lead")
	assert_lt(game.hud_links.plug_x(), int(game.hud_links.status.position.x), "the plug enters the bar's left edge")
	assert_gte(game.hud_links.plug_x() + HudLinks.PLUG.x, int(game.hud_links.status.position.x))
	# M94.4: an M.2 slot and five gold fingers; the pickup's pulse runs down them, then all flash.
	var gd := KitArt.ramp("gold")
	var fingers := KitRoute.m2_fingers()
	assert_eq(Vector2i(fingers.w, fingers.h), HudLinks.PLUG)
	for j in 5:
		assert_eq(fingers.at(2, j * 3), gd[4], "finger %d: gold" % j)
	assert_eq(KitRoute.m2_fingers(2).at(2, 6), Color.WHITE, "the pulse on the third finger")
	assert_eq(KitRoute.m2_fingers(2).at(2, 0), gd[4])
	assert_eq(KitRoute.m2_fingers(5).at(2, 12), Color.WHITE, "then all five")
	assert_eq(HudLinks.surge_step(0, false), 0)
	assert_eq(HudLinks.surge_step(HudLinks.SURGE_MS - 1, false), 4)
	assert_eq(HudLinks.surge_step(HudLinks.SURGE_MS, false), 5)
	assert_eq(HudLinks.surge_step(HudLinks.SURGE_MS + 80, false), -1)
	assert_eq(HudLinks.surge_step(10, true), -1, "reduce_flashing: no pulse")
	var slot := KitRoute.m2_slot(2)
	assert_eq(Vector2i(slot.w, slot.h), HudLinks.PORT)
	assert_eq(slot.at(5, 1), KitArt.c("mint", 3), "its LED")
	assert_eq(KitRoute.m2_slot(1).at(5, 1), KitArt.c("red", 3), "red after a hit")


func test_the_jumpers_hang_between_the_bars_and_bob_one_pixel() -> void:
	var pts := HudLinks.cable(100, 111, 20, 3)
	assert_eq(pts.size(), 12)
	assert_eq(pts[0], Vector2i(100, 20), "hung from the terminal's row")
	assert_eq(pts[11], Vector2i(111, 20))
	assert_eq(pts[5].y, 23, "sagging in the middle")
	assert_eq(HudLinks.sag(3, 0, 1000, 0, false), 3)
	assert_eq(HudLinks.sag(3, 1000, 1000, 0, false), 4, "the micro-bob: one pixel")
	assert_eq(HudLinks.sag(3, 1000, 1000, 0, true), 3, "still under reduce_flashing")
	assert_eq(HudLinks.GAP, 11)


# --- M94.2: the bars' place, the buff glyphs --------------------------------------------------

func test_every_buff_has_its_own_glyph_on_the_chip() -> void:
	var seen := {}
	var names: Array = [["timed", "QUICK-DRAW"], ["timed", "CRATE BOOTS"], ["timed", "CRATE MAG"], ["timed", "OVERDRIVE"]]
	for row: Array in CardCombos.BOOSTS:
		names.append(["snap", String(row[0])])
	for row: Array in CardCombos.LINKS:
		names.append(["snap", String(row[0])])
	for row: Array in CardCombos.TABLE:
		names.append(["secret", String(row[0])])
	for n: Array in names:
		assert_ne(BuffBar.glyph_key(String(n[0]), String(n[1])), "", "%s has a glyph" % String(n[1]))
		var art := "/".join(PackedStringArray(BuffBar.glyph_of(String(n[0]), String(n[1]))))
		var key := BuffBar.glyph_key(String(n[0]), String(n[1]))
		assert_true(not seen.has(art) or String(seen[art]) == key, "%s looks like %s" % [String(n[1]), String(seen.get(art, ""))])
		seen[art] = key
	assert_eq(BuffBar.glyph_key("timed", "SOMETHING NEW"), "", "an unknown buff: the plain glyph")
	# M98: a 13 x 14 chip; a timed buff's time left is its 2 px foot strip, under the seat.
	var cy := KitArt.ramp("cyan")
	var chip := KitRoute.buff_chip(BuffBar.glyph_of("timed", "QUICK-DRAW"), cy, cy, 0.5)
	assert_eq(Vector2i(chip.w, chip.h), Vector2i(KitRoute.CHIP, KitRoute.CHIP_H))
	assert_eq(Vector2i(chip.w, chip.h), Vector2i(13, 14))
	assert_eq(chip.at(1, 11), cy[4], "the 2 px bar of its time left")
	assert_eq(chip.at(1, 12), cy[3])
	assert_eq(chip.at(11, 11), KitArt.ink(), "half gone")
	assert_lt(KitRoute.bar_size(4).y, KitReadout.BAR_H, "a lower bar than the status bar")
	assert_eq(KitRoute.slot_at(0).y + KitRoute.CHIP_H, KitRoute.BUFF_H - 2, "the chip stands on the brass rail")


func test_every_glyph_sits_dead_centre_and_off_the_rim() -> void:
	# M98 (owner 2026-12-09): every glyph is its tight box, odd wide and odd high and 7 at most, so
	# it has the same margin on both sides of the 9 x 9 seat and never touches the rim.
	var cy := KitArt.ramp("cyan")
	var bone := KitArt.ramp("bone")
	for key: String in KitRoute.GLYPHS:
		var rows: Array = KitRoute.GLYPHS[key]
		var box := KitRoute.glyph_box(rows)
		assert_eq(box.position, Vector2i.ZERO, "%s: no padding" % key)
		assert_eq(box.size, Vector2i(String(rows[0]).length(), rows.size()), "%s: its tight box" % key)
		for line: String in rows:
			assert_eq(line.length(), box.size.x, "%s: square rows" % key)
		assert_eq(box.size.x % 2, 1, "%s: odd wide" % key)
		assert_eq(box.size.y % 2, 1, "%s: odd high" % key)
		assert_lte(maxi(box.size.x, box.size.y), KitRoute.GLYPH, "%s: 7 x 7 at most" % key)
		# On the chip (bone glyph, cyan rim): bone only inside (3, 3)-(9, 9), mirrored margins.
		var chip := KitRoute.buff_chip(rows, bone, cy)
		var x0 := 99
		var x1 := -1
		var y0 := 99
		var y1 := -1
		for y in chip.h:
			for x in chip.w:
				if chip.at(x, y) in [bone[2], bone[3], bone[4]]:
					x0 = mini(x0, x)
					x1 = maxi(x1, x)
					y0 = mini(y0, y)
					y1 = maxi(y1, y)
		assert_gte(x0, 3, "%s: a gutter left" % key)
		assert_lte(x1, 9, "%s: a gutter right" % key)
		assert_eq(x0 - 2, 10 - x1, "%s: centred left and right" % key)
		assert_eq(y0 - 2, 10 - y1, "%s: centred top and bottom" % key)
	# The frames: a secret combo's corners are cut; a boosted link wears a gold corner.
	var plain := KitRoute.buff_chip(KitRoute.GLYPHS[""], cy, cy)
	var secret := KitRoute.buff_chip(KitRoute.GLYPHS[""], cy, cy, -1.0, false, "secret")
	assert_eq(plain.at(1, 0), KitArt.ink())
	assert_eq(secret.at(1, 0), KitBuf.CLEAR, "cut")
	assert_eq(secret.at(1, 1), KitArt.ink())
	var up := KitRoute.buff_chip(KitRoute.GLYPHS[""], cy, cy, -1.0, false, "snap", 1, true)
	assert_eq(up.at(11, 1), KitArt.c("gold", 4), "the gold corner")
	assert_ne(KitRoute.buff_chip(KitRoute.GLYPHS[""], cy, cy, -1.0, false, "snap").at(11, 1), KitArt.c("gold", 4))


func test_the_tags_under_a_chip() -> void:
	# M98: a secret combo says what it does; a boosted link says its level and what it bought.
	for row: Array in CardCombos.TABLE:
		var text := String(CardCombos.DESC.get(String(row[0]), ""))
		assert_ne(text, "", "%s has its line" % String(row[0]))
		assert_lte(text.length(), 22, "%s: one tag line" % String(row[0]))
	var sec := {"kind": "secret", "name": CardCombos.DEAD_EYE, "readout": "", "src": "quick_draw", "life": 0.0, "left": 0.0}
	var lines := BuffBar.tip_lines(sec, {})
	assert_eq(lines.size(), 2)
	assert_eq(String(lines[1][0]), "SLOW-MO SPLITS SHOTS")
	var link := {"kind": "snap", "name": "SWIFT LINK", "readout": "+24% MOVE SPEED", "src": "slow_motion", "life": 0.0, "left": 0.0, "n": 2}
	lines = BuffBar.tip_lines(link, {})
	assert_eq(lines.size(), 2, "not boosted: no level line")
	assert_eq(String(lines[0][0]), "SWIFT LINK x2")
	lines = BuffBar.tip_lines(link, {"SWIFT LINK": Tuning.card_term_link_step * 2.0})
	# M98.1: the level on the name's tag, in the upgrade's gold; the bought amount on its own line.
	assert_eq(String(lines[0][0]) + String(lines[0][2]), "SWIFT LINK x2 (LV 2)")
	assert_eq(lines[0][3], KitArt.c("gold", 3))
	assert_eq(String(lines[2][0]), "+2% PER LINK")
	assert_eq(lines[2][1], KitArt.c("gold", 3))
	assert_eq(BuffBar.level_of(link, {"SWIFT LINK": Tuning.card_term_link_step * 4.0}), 4)
	assert_eq(BuffBar.level_of(sec, {}), 0)
	var loader := {"kind": "snap", "name": "LOADER LINK", "readout": "-16% RELOAD TIME", "src": "level_up", "life": 0.0, "left": 0.0}
	assert_eq(String(BuffBar.tip_lines(loader, {"LOADER LINK": Tuning.card_term_link_step})[2][0]), "-1% PER LINK")


func test_a_chip_on_the_floor_shows_its_teeth_colours() -> void:
	# M95.2: a 6 x 2 pip centred on the chip's top border and one on its bottom border.
	var r := Rect2(-9, -30, 18, 20)
	assert_eq(ChipDrop.pip_rect(r, false), Rect2(-3, -30, 6, 2))
	assert_eq(ChipDrop.pip_rect(r, true), Rect2(-3, -12, 6, 2))
	var odd := ChipDrop.pip_rect(Rect2(-8.5, -30, 17, 20), false)
	assert_eq(odd.position.x, roundf(odd.position.x), "whole pixels on an odd chip")


func test_the_bars_sit_at_the_top_edge_and_the_plug_on_the_rack() -> void:
	await _boot()
	var st: Rect2 = game.hud_links.status
	assert_eq(int(st.position.y), 1, "1 px under the frame's top edge")
	assert_eq(int(game.buff_bar.position.y), 1)
	assert_eq(game.hud_links.plug_x(), CardGame.TOWER_W, "the plug's back on the rack's wall: no lead")
	assert_eq(int(game.buff_bar.position.x), int(st.end.x) + HudLinks.GAP)
	await wait_physics_frames(40)
