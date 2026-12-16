extends GutTest
## M144 (mockup v49e, owner 2026-12-16): the run-end card as a SYSOP OS report window (EndCard, art in
## KitEnd). Each ending's window (bar, path, title, stage line, strip), the card's sockets (4, 5 with
## EXPANSION BAY), the passives' tags, NEW IN CODEX (combos found for the first time only), BEST (only
## a beaten existing record), the records in the save (add-only `card_records`; an old save loads),
## the skip (a press before the end does nothing else), reduce_flashing, and no RNG stream drawn.
## Every test here fails without M144 (no EndCard, KitEnd, CardProfile.record_run, codex_new).
## Disk tests use a scratch save path.

const TEST_DIR := "user://m144_check"
const TEST_SAVE := "user://m144_check/save.json"
const TEST_LOG := "user://m144_check/runs.jsonl"
const TEST_CARD_LOG := "user://m144_check/card_runs.jsonl"

var game: CardGame


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(TEST_DIR)
	Telemetry.log_path = TEST_LOG
	Telemetry.card_log_path = TEST_CARD_LOG
	SaveGame.go_inert()
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	CardProfile.clear_discovered()
	CardProfile.clear_upgrades()
	CardProfile.clear_records()


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardProfile.force = false
	CardProfile.path = SaveGame.DEFAULT_PATH
	CardProfile.loaded = false
	CardProfile.writable = false
	CardProfile.clear_discovered()
	CardProfile.clear_upgrades()
	CardProfile.clear_records()
	InputSetup.pad_used = false
	for f: String in [TEST_SAVE, TEST_SAVE + ".tmp"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	SaveGame.go_inert()
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	Telemetry.card_log_path = Telemetry.CARD_PATH


func _boot(seed_n := 7) -> void:
	CardGame.next_seed = seed_n
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)


func _end(how: StringName) -> EndCard:
	game._finish(how)
	assert_true(is_instance_valid(game.end_card), "the report window is up")
	game.end_card.manual = true
	return game.end_card


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	return e


func _diff() -> String:
	return Difficulty.name_of(RunState.difficulty).to_upper()


# --- the three endings ---------------------------------------------------------------------------

func test_stage_clean_is_a_blue_report_log_with_the_stage_and_its_boss() -> void:
	await _boot()
	game.stage_no = 2
	var d := _end(&"clean").data
	assert_eq(d["title"], "STAGE CLEAN")
	assert_eq(d["bar"], "bar", "the desktop's blue bar")
	assert_eq(d["path"], "C:/RUN 1-7/REPORT.LOG")
	assert_eq(d["sub"], "STAGE 3 . %s PATCHED . %s" % [KitStage.BOSS_NAME_2, _diff()])
	assert_eq([d["stages"], d["done"], d["at"]], [7, 3, 3], "three stages cleared, the third framed")
	assert_eq(d["pane"], "THE RUN")
	assert_eq(d["status"], "LOG SAVED.")
	assert_eq(d["face"], "happy")
	var b := KitEnd.board(game.end_card.board_data(), -1)
	assert_eq(Vector2i(b.w, b.h), Vector2i(KitEnd.W + 3, KitEnd.H + 3), "the window and its shadow")
	assert_eq(b.at(KitEnd.W - 30, 12), KitHub.col("bar"), "the bar in the desktop's blue")


func test_crashed_is_a_red_fatal_error_with_the_room() -> void:
	await _boot()
	game.stage_no = 3
	var d := _end(&"crashed").data
	assert_eq(d["title"], "CRASHED")
	assert_eq(d["bar"], "run_bar")
	assert_eq(d["path"], "FATAL ERROR - REPORT.LOG")
	assert_eq(d["sub"], "STAGE 4 . ROOM %d . %s" % [game.current + 1, _diff()])
	assert_eq([d["done"], d["at"]], [3, 4], "the stage it died on is red, not cleared")
	assert_eq(d["pane"], "CRASH LOG")
	assert_eq(d["status"], "CORE DUMPED.")
	assert_eq(d["face"], "worried")
	var b := KitEnd.board(game.end_card.board_data(), -1)
	assert_eq(b.at(KitEnd.W - 30, 12), KitHub.col("run_bar"), "the red bar")


func test_shipped_is_a_gold_release_log_and_a_quick_run_says_run_1_4() -> void:
	await _boot()
	game.stage_no = 6
	game.shipped = true
	var d := _end(&"clean").data
	assert_eq(d["title"], "V1.0 SHIPPED")
	assert_eq(d["bar"], "gold")
	assert_eq(d["path"], "C:/RUN 1-7/RELEASE.LOG")
	assert_eq(d["sub"], "RUN 1-7 . THE COMPILER PATCHED . %s" % _diff())
	assert_eq([d["done"], d["at"]], [7, 7])
	assert_eq(d["status"], "BUILD OK.")
	assert_eq(KitEnd.board(game.end_card.board_data(), -1).at(KitEnd.W - 30, 12), KitArt.c("gold", 1))
	game.quick = true
	var q := EndCard.data_of(game)
	assert_eq(q["path"], "C:/RUN 1-4/RELEASE.LOG", "the run's real mode")
	assert_eq(q["stages"], 4)


func test_the_old_end_rows_still_answer() -> void:
	await _boot()
	game.shipped = true
	game.stage_no = 6
	_end(&"clean")
	assert_eq(String(game.end_rows()[0]), "THE COMPILER PATCHED", "the run log and old tests read them")


# --- the card, its tags, NEW IN CODEX ------------------------------------------------------------

func test_four_sockets_and_the_chips_in_order() -> void:
	await _boot()
	game.card.slot_in("grapple", 1)
	game.card.slot_in("gold", 3, CardModule.ONE)
	var d := _end(&"crashed").data
	assert_eq(d["sockets"], 4)
	assert_eq(d["chips"], [["grapple", 0], ["gold", CardModule.ONE]], "slot order, their states, packed left")
	assert_eq(KitEnd.sock_at(0, 4).x - KitEnd.RX, KitEnd.RX + KitEnd.RW - (KitEnd.sock_at(3, 4).x + KitCard.CHIP.x + 2), "centred")


func test_five_sockets_with_the_expansion_bay() -> void:
	CardProfile.upgrades = {CardUpgrades.BAY: 0}
	await _boot()
	assert_eq(game.card.size(), 5)
	var d := _end(&"clean").data
	assert_eq(d["sockets"], 5)
	assert_gte(KitEnd.sock_at(0, 5).x, KitEnd.RX + 2, "five fit the pane")
	assert_lte(KitEnd.sock_at(4, 5).x + KitCard.CHIP.x + 2, KitEnd.RX + KitEnd.RW - 2)


func test_the_tags_wear_their_colours() -> void:
	await _boot()
	game.buff_bar.add("snap", "RAPID LINK", "+15% FIRE RATE", "auto_fire")
	game.buff_bar.add("secret", CardCombos.YEET, "", "grapple")
	game.buff_bar.add("secret", CardCombos.CHEATER, "", "shop")
	game.buff_bar.add("timed", "CRATE BUFF", "+1", "crates", 5.0)
	var d := _end(&"clean").data
	assert_eq(d["tags"], [["RAPID LINK", "cyan"], [CardCombos.YEET, "lime"], [CardCombos.CHEATER, "gold"]],
			"a snap in its link's colour, a combo lime, a legendary gold, no timed buff")
	var at := KitEnd.tag_layout([60, 60, 60])
	assert_eq(at.size(), 3)
	assert_gt(at[2].y, at[0].y, "a row that does not fit wraps")


func test_new_in_codex_shows_combos_found_for_the_first_time_only() -> void:
	await _boot()
	game.card.slot_in("grapple")
	game.card.slot_in("crates")
	game._forget_lost_combos()
	assert_eq(game.codex_new, [CardCombos.YEET] as Array[String])
	var d := _end(&"clean").data
	assert_eq(d["codex"], [CardCombos.YEET])
	assert_eq(int(d["vals"][3]), 1, "SECRET COMBOS")
	game.free()
	game = null
	await _boot()
	game.card.slot_in("grapple")
	game.card.slot_in("crates")
	game._forget_lost_combos()
	var again := _end(&"clean").data
	assert_eq(again["codex"], [], "found before: the corner stays empty")
	assert_eq(int(again["vals"][3]), 1, "still counted as formed")


func test_more_than_four_codex_icons_show_four_and_a_plus() -> void:
	await _boot()
	var c := _end(&"clean")
	c.data["codex"] = [CardCombos.YEET, CardCombos.HOT_LOOP, CardCombos.BULLET_TIME, CardCombos.FISHING_BOT, CardCombos.DEAD_EYE, CardCombos.CHEATER]
	c.skip()
	c.queue_redraw()
	await wait_process_frames(2)
	assert_eq(KitEnd.codex_icon_at(3, 4).x + KitTerm.PASSIVE_SLOT, KitEnd.codex_at().x, "right-aligned")
	assert_gt(KitEnd.codex_icon_at(0, 4).x, KitEnd.line_at(0).x + 150, "clear of SYSOP's line")
	assert_true(KitArt.has_tex("end|more|2"), "+2 for the two past four")


# --- records and BEST ----------------------------------------------------------------------------

func test_best_only_when_an_existing_record_falls() -> void:
	await _boot()
	game.kills = 5
	game.bits_found = 50
	var first := _end(&"crashed").data
	assert_eq(first["best"], [], "the very first record is set, not beaten")
	assert_eq(CardProfile.records["run"], {"bugs": 5, "bits": 50})
	game.free()
	game = null
	await _boot()
	game.kills = 9
	game.bits_found = 20
	var second := _end(&"crashed").data
	assert_eq(second["best"], [1], "BUGS REMOVED beat it; BITS did not")
	assert_eq(CardProfile.records["run"], {"bugs": 9, "bits": 50})


func test_fastest_ship_is_a_record_per_mode() -> void:
	assert_eq(CardProfile.record_run("run", 1, 1, 900), [] as Array[String])
	assert_eq(CardProfile.record_run("run", 1, 1, 1000), [] as Array[String], "slower")
	assert_eq(CardProfile.record_run("run", 1, 1, 800), ["ship_s"] as Array[String])
	assert_eq(CardProfile.record_run("quick", 0, 0, 2000), [] as Array[String], "RUN 1-4 keeps its own")
	assert_eq(CardProfile.record_run("run", 1, 1, -1), [] as Array[String], "a run that did not ship")
	assert_eq(int(CardProfile.records["run"]["ship_s"]), 800)


func test_records_are_written_add_only_and_an_old_save_still_loads() -> void:
	var old := SaveGame.new_state()
	old[CardProfile.BYTES] = 40
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(old))
	f.close()
	CardProfile.path = TEST_SAVE
	CardProfile.force = true
	CardProfile.load_profile()
	assert_eq(CardProfile.records, {}, "a save without card_records loads with none")
	assert_eq(CardProfile.bytes, 40, "and the rest of it as before")
	CardProfile.record_run("run", 12, 300, 1500)
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE))
	assert_eq(int(raw["schema"]), SaveGame.SCHEMA, "the schema stays")
	assert_eq(int(raw[CardProfile.BYTES]), 40, "every other key kept")
	assert_true(raw.has("settings"))
	assert_eq(int(raw[CardProfile.RECORDS]["run"]["bugs"]), 12)
	CardProfile.clear_records()
	CardProfile.load_profile()
	assert_eq(CardProfile.records, {"run": {"bugs": 12, "bits": 300, "ship_s": 1500}}, "read back")


# --- the beats and the input ---------------------------------------------------------------------

func test_a_press_before_the_end_skips_and_takes_nothing() -> void:
	await _boot()
	var c := _end(&"crashed")
	var got: Array = []
	c.chosen.connect(func(w: StringName) -> void: got.append(w))
	assert_false(c.finished())
	assert_true(c.handle(_key(KEY_ENTER)))
	assert_true(c.finished(), "Enter skipped to the finished card")
	assert_eq(got, [], "...and did not run again")
	assert_true(c.handle(_key(KEY_RIGHT)))
	assert_eq(c.sel, 1, "right: HUB")
	c.handle(_key(KEY_LEFT))
	assert_eq(c.sel, 0)
	c.handle(_key(KEY_RIGHT))
	c.handle(_key(KEY_ENTER))
	assert_eq(got, [&"hub"], "Enter takes the lit button")


func test_space_skips_first_then_goes_to_the_hub_and_a_click_takes_a_button() -> void:
	await _boot()
	var c := _end(&"clean")
	var got: Array = []
	c.chosen.connect(func(w: StringName) -> void: got.append(w))
	var space := InputEventAction.new()
	space.action = &"jump"
	space.pressed = true
	c.handle(_key(KEY_SPACE))
	assert_eq(got, [], "the skip")
	assert_eq(c.button_at(Vector2(KitEnd.button_rect(0).get_center())), 0)
	assert_eq(c.button_at(Vector2(KitEnd.button_rect(1).get_center())), 1)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	c.handle(click, Vector2(KitEnd.button_rect(0).get_center()))
	assert_eq(got, [&"again"], "a click on RUN AGAIN")


func test_a_click_before_the_end_skips_without_taking() -> void:
	await _boot()
	var c := _end(&"clean")
	var got: Array = []
	c.chosen.connect(func(w: StringName) -> void: got.append(w))
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	c.handle(click, Vector2(KitEnd.button_rect(1).get_center()))
	assert_true(c.finished())
	assert_eq(got, [], "the click under HUB only skipped")


func test_the_count_lights_rows_and_reduce_flashing_lights_none() -> void:
	await _boot()
	game.kills = 100
	var c := _end(&"clean")
	assert_eq(c.row_text(1, 0.0), "-", "nothing counted yet")
	assert_eq(c.lit_at(EndCard.ROW0 + 0.1), 0, "ROOMS lit as it counts")
	var mid := c.row_text(1, EndCard.ROW0 + EndCard.STEP + EndCard.COUNT * 0.5)
	assert_true(int(mid) > 0 and int(mid) < 100, "BUGS mid-count: %s" % mid)
	assert_eq(c.row_text(1, 99.0), "100")
	assert_eq(c.lit_at(float(EndCard.beats(c.data)["bytes"]) + 0.1), KitEnd.ROWS.size(), "the BYTES box lit")
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	assert_eq(c.lit_at(EndCard.ROW0 + 0.1), -1, "reduce_flashing: no lit row")
	assert_eq(c.lit_at(float(EndCard.beats(c.data)["bytes"]) + 0.1), -1, "...nor the gold box")
	assert_eq(c.row_text(1, 99.0), "100", "the count stays")
	c.advance(1.0)
	await wait_process_frames(2)   # it draws under reduce_flashing
	assert_true(c.age > 0.9)


func test_the_beats_take_about_four_seconds_in_real_time() -> void:
	await _boot()
	var c := _end(&"clean")
	var end := float(EndCard.beats(c.data)["end"])
	assert_between(end, 3.5, 5.0)
	RunState.set_time_factor(&"m144_test", 0.2)   # the boss's slow-motion does not slow it
	c.manual = false
	for i in 10:
		OS.delay_msec(30)
		await wait_process_frames(1)
	RunState.set_time_factor(&"m144_test", 1.0)
	assert_gt(c.age, 0.2, "real seconds, not game seconds")


func test_the_status_hint_follows_the_pad() -> void:
	assert_eq(EndCard.hint(), "ARROWS + ENTER. SPACE: HUB.")
	InputSetup.pad_used = true
	assert_true(EndCard.hint().begins_with("D-PAD + "))


func test_the_pad_steps_the_buttons_through_the_menu_keys() -> void:
	await _boot()
	assert_false(game.pad_native(), "no end: play")
	_end(&"clean")
	assert_false(game.pad_native(), "the report window is a menu, not native")
	assert_true(game.pointer.menu_up())


func test_sysops_line_is_picked_by_a_hash_not_a_stream() -> void:
	await _boot()
	var before := [RunState.director_rng.state, RunState.gameplay_rng.state, RunState.loot_rng.state, RunState.pick_rng.state, RunState.pack_rng.state]
	var c := _end(&"crashed")
	c.advance(1.0)
	c.skip()
	await wait_process_frames(2)
	var after := [RunState.director_rng.state, RunState.gameplay_rng.state, RunState.loot_rng.state, RunState.pick_rng.state, RunState.pack_rng.state]
	assert_eq(after, before, "no RunState stream drawn")
	var l1 := EndCard.line_of("crash", 5, 7, 10, 20)
	assert_eq(EndCard.line_of("crash", 5, 7, 10, 20), l1, "the same run, the same line")
	assert_true(l1 in EndCard.LINES["crash"] or String(l1[0]).contains("THE RASTER"), "one of the crash lines")
	for how: String in EndCard.LINES:
		for l: Array in EndCard.LINES[how]:
			for row: String in l:
				for name: String in (["7"] if how == "clean" else EndCard.STAGE_NAMES):
					assert_lte(KitArt.text_width(row.replace("%s", name)), 150, "%s fits beside the codex" % row)
