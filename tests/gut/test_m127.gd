extends GutTest
## M127 (owner 2026-12-14, mockup v44): a LEGENDARY combo (a CardCombos.TABLE row of 3+ chips) gets
## its own 3.3 s showcase (LegendShow) instead of the SECRET COMBO plate, the first time it forms in
## a run: the game stops under it, Enter / a click skips to its dock, its gold chip lands in the
## buff bar as play resumes. These fail on the M126 tree (f56a74e): no LegendShow, no
## CardCombos.legendary / LEGEND, no CardGame.legend_show; CHEATER showed the plate.

const TEST_LOG := "user://m127_check/runs.jsonl"

var game: CardGame


func before_each() -> void:
	SaveGame.go_inert()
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
	game.legend_show.manual = true   # the test drives its clock


func _cheater() -> void:
	assert_true(game.card.slot_in("shop", 0))
	assert_true(game.card.slot_in("gold", 1))
	assert_true(game.card.slot_in("lucky_7", 3))


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	return e


# --- 1. what a legendary is -------------------------------------------------------------------

func test_a_legendary_is_a_row_of_three_chips_or_more_never_a_pair() -> void:
	assert_true(CardCombos.legendary(CardCombos.STEP_MODE))
	assert_true(CardCombos.legendary(CardCombos.HOUSE_EDGE))
	assert_true(CardCombos.legendary(CardCombos.CHEATER))
	var n := 0
	for row: Array in CardCombos.TABLE:
		var big := (row[1] as Array).size() >= 3
		assert_eq(CardCombos.legendary(String(row[0])), big, String(row[0]))
		if big:
			n += 1
	assert_eq(n, 3, "three legendaries today")
	for name: String in ["RAPID LINK", "OVERVOLT", "NOT A COMBO", ""]:
		assert_false(CardCombos.legendary(name), "a link, a boost, nothing: %s" % name)


func test_every_legendary_has_its_rule_and_it_fits_the_band() -> void:
	var band := 534 - CardGame.TOWER_W - 16   # the smallest frame's room, less the band's margins
	for row: Array in CardCombos.TABLE:
		var name := String(row[0])
		if not CardCombos.legendary(name):
			continue
		var l := CardCombos.legend_lines(name)
		assert_true(CardCombos.LEGEND.has(name), name)
		assert_ne(l[0], "")
		assert_ne(l[1], "")
		assert_lt(KitArt.text_width(l[0]) * 2, band, "%s: its line fits at x2" % name)
		assert_lt(KitArt.text_width(l[1]), band, "%s: its sub line fits" % name)
		assert_lt(KitArt.text_width(name) * 3, band, "%s: its name fits at x3" % name)
	assert_eq(CardCombos.legend_lines(CardCombos.CHEATER), ["THE SLOTS ALWAYS WIN", "THE SHOP'S MACHINE IS RIGGED FOR YOU"] as Array[String])


# --- 2. the showcase in the run ---------------------------------------------------------------

func test_cheater_stops_the_world_for_its_showcase_then_its_gold_chip_docks() -> void:
	await _boot()
	_cheater()
	assert_true(CardCombos.CHEATER in game.call_out_secrets())
	for e: Dictionary in game.combo_banner.queue:
		assert_ne(String(e["secret"]), CardCombos.CHEATER, "no SECRET COMBO plate for a legendary")
	var ls := game.legend_show
	assert_true(ls.busy())
	assert_true(game.combo_banner.hold, "the banner holds while it waits and plays")
	ls.advance(0.0)
	assert_true(ls.on, "it starts at once")
	assert_eq(ls.showing()["mods"], ["shop", "gold", "lucky_7"], "its chips in bay order")
	assert_eq(ls.showing()["bays"], [0, 1, 3])
	assert_true(get_tree().paused, "the game stops (not a slow-down)")
	assert_true(RunState.is_paused_for(LegendShow.PAUSE))
	assert_false(game.world.can_process(), "the world is frozen")
	ls.advance(3.0)
	assert_true(ls.on)
	assert_true(get_tree().paused)
	assert_false(game.buff_bar.has(CardCombos.CHEATER), "the chip is still on its way")
	ls.advance(LegendShow.T_END - 3.0 + 0.01)
	assert_false(ls.on, "over at 3.3 s")
	assert_false(get_tree().paused, "play resumes")
	assert_false(game.combo_banner.hold)
	assert_true(game.buff_bar.has(CardCombos.CHEATER), "its gold chip landed in the buff bar")
	assert_eq(BuffBar.rim_of("secret", "shop", CardCombos.CHEATER), KitArt.ramp("gold"), "gold")
	assert_eq(BuffBar.rim_of("secret", "quick_draw", CardCombos.DEAD_EYE), KitArt.ramp("lime"), "a secret combo stays green")
	assert_ne(BuffBar.chip_tex("secret", CardCombos.CHEATER, "shop").get_image().get_data(),
			BuffBar.chip_tex("secret", CardCombos.CHEATER, "shop", -1.0, false, 3).get_image().get_data(), "its pulse's lit beat")


func test_it_plays_the_first_time_only_then_only_the_chip_lands() -> void:
	await _boot()
	_cheater()
	game.call_out_secrets()
	game.legend_show.advance(0.0)
	game.legend_show.advance(LegendShow.T_END + 0.01)
	assert_true(game.buff_bar.has(CardCombos.CHEATER))
	assert_eq(game.card.eject(3), "lucky_7")
	game.call_out_secrets()
	assert_false(game.buff_bar.has(CardCombos.CHEATER), "lost: its chip leaves")
	assert_true(game.card.slot_in("lucky_7", 3))
	assert_eq(game.call_out_secrets(), [CardCombos.CHEATER] as Array[String], "called out again")
	assert_false(game.legend_show.busy(), "no second showcase in the run")
	assert_false(get_tree().paused)
	assert_true(game.buff_bar.has(CardCombos.CHEATER), "only its gold chip, at once")


func test_enter_or_a_click_skips_to_the_dock() -> void:
	await _boot()
	_cheater()
	game.call_out_secrets()
	var ls := game.legend_show
	ls.advance(0.0)
	ls.advance(0.5)
	assert_true(ls.handle(_key(KEY_ENTER)))
	assert_almost_eq(ls.age, LegendShow.T_DOCK, 0.0001, "Enter: straight to the dock")
	assert_true(ls.on, "the dock still plays")
	assert_true(ls.handle(_key(KEY_A)), "other keys are swallowed")
	assert_almost_eq(ls.age, LegendShow.T_DOCK, 0.0001)
	ls.advance(LegendShow.T_END - LegendShow.T_DOCK + 0.01)
	assert_false(ls.on)
	assert_true(game.buff_bar.has(CardCombos.CHEATER))
	assert_false(ls.handle(_key(KEY_ENTER)), "nothing plays: the game's again")


func test_a_click_skips_too_and_the_run_routes_input_to_it() -> void:
	await _boot()
	_cheater()
	game.call_out_secrets()
	var ls := game.legend_show
	ls.advance(0.0)
	ls.advance(1.0)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	game._unhandled_input(click)
	assert_almost_eq(ls.age, LegendShow.T_DOCK, 0.0001)
	# Esc skips too: it does not open the pause menu under the showcase.
	ls.age = 0.5
	game._unhandled_input(_key(KEY_ESCAPE))
	assert_almost_eq(ls.age, LegendShow.T_DOCK, 0.0001)
	assert_false(is_instance_valid(game.menu), "no pause menu")


func test_it_waits_for_a_panel_and_its_clock_waits_under_the_pause_menu() -> void:
	await _boot()
	RunState.set_pause(&"card_pick", true)
	_cheater()
	game.call_out_secrets()
	var ls := game.legend_show
	ls.advance(0.5)
	assert_false(ls.on, "a panel is up: it waits")
	RunState.set_pause(&"card_pick", false)
	ls.advance(0.0)
	assert_true(ls.on)
	ls.manual = false
	ls.age = 1.0
	RunState.set_pause(CardGame.MENU_PAUSE, true)
	await wait_process_frames(6)
	assert_almost_eq(ls.age, 1.0, 0.0001, "the menu is over it: its clock waits")
	RunState.set_pause(CardGame.MENU_PAUSE, false)
	assert_true(get_tree().paused, "its own pause holds")


func test_a_pair_still_gets_the_plate_and_play_goes_on() -> void:
	await _boot()
	assert_true(game.card.slot_in("slow_motion", 0))
	assert_true(game.card.slot_in("quick_draw", 1))
	assert_eq(game.call_out_secrets(), [CardCombos.DEAD_EYE] as Array[String])
	assert_true(game.combo_banner.is_secret(), "the SECRET COMBO plate")
	assert_false(game.legend_show.busy())
	game.legend_show.advance(0.0)
	assert_false(get_tree().paused, "a secret combo never stops play")


func test_house_edge_shows_four_sockets_and_its_snaps_wait_for_it() -> void:
	await _boot()
	for id: String in ["level_up", "slow_motion", "anticipation", "gold"]:
		assert_true(game.card.slot_in(id, -1))
	# The run forms as its teeth bite (Tower.snapped).
	for i in 60:
		game.tower.time_shift += 400
		await wait_process_frames(2)
		if game.legends_shown.has(CardCombos.HOUSE_EDGE):
			break
	var ls := game.legend_show
	assert_true(game.legends_shown.has(CardCombos.HOUSE_EDGE), "HOUSE EDGE's showcase")
	assert_true(game.legends_shown.has(CardCombos.STEP_MODE), "and STEP MODE's, its three inside")
	assert_eq(ls.queue.size(), 2, "one after the other")
	ls.advance(0.0)
	var names: Array = []
	for e: Dictionary in ls.queue:
		names.append(String(e["name"]))
		assert_false(game.combo_banner.queue.any(func(b: Dictionary) -> bool: return String(b["secret"]) == String(e["name"])), "no plate")
	assert_true(CardCombos.HOUSE_EDGE in names)
	var he: Dictionary = ls.queue[names.find(CardCombos.HOUSE_EDGE)]
	assert_eq((he["mods"] as Array).size(), 4)
	assert_eq(he["bays"], [0, 1, 2, 3])
	assert_true(game.combo_banner.hold)
	ls.advance(LegendShow.T_END + 0.01)
	assert_true(game.combo_banner.hold, "the second one still to play")
	ls.advance(0.0)
	ls.advance(LegendShow.T_END + 0.01)
	assert_false(ls.busy())
	assert_false(game.combo_banner.hold, "the snaps that came with it show now, alone")
	assert_false(get_tree().paused)
	assert_true(game.buff_bar.has(CardCombos.HOUSE_EDGE))
	assert_true(game.buff_bar.has(CardCombos.STEP_MODE))


# --- 3. the beats -----------------------------------------------------------------------------

func test_the_beats_flash_and_fly_and_reduce_flashing_has_neither() -> void:
	var whites := 0
	var flights := 0
	for i in 340:
		var t := i / 100.0
		whites += int(LegendShow.white_at(t, 3))
		flights += int(LegendShow.flying_at(t, 3))
	assert_gt(whites, 0, "white frames: the stop, the clicks, the lock")
	assert_gt(flights, 0, "the chips fly")
	assert_eq(LegendShow.dark_at(0.0), 0)
	assert_eq(LegendShow.dark_at(0.5), 2, "the dark dither")
	assert_eq(LegendShow.dark_at(LegendShow.T_END - 0.01), 0, "lifted before play resumes")
	assert_almost_eq(LegendShow.open_at(1.5), 1.0, 0.0001)
	assert_lt(LegendShow.open_at(LegendShow.T_DOCK + 0.2), 0.5, "folding")
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	for i in 340:
		var t := i / 100.0
		assert_false(LegendShow.white_at(t, 4), "no white frame at %.2f" % t)
		assert_false(LegendShow.flying_at(t, 4), "no flight at %.2f" % t)
		if t < LegendShow.T_DOCK:
			assert_almost_eq(LegendShow.open_at(t), 1.0, 0.0001, "the band shows complete")
	assert_false(BuffBar.pulse_lit(0), "the chip's pulse holds still")
