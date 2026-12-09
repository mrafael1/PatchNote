extends GutTest
## M101 (owner 2026-12-09): the snap in its link's colour, stronger at x2 and x3. These fail on the
## M100 tree: no Tower.snap_colour / snap_level / SNAP_FX_TIME, and the snap's redraw stops at
## SNAP_TIME.

const TEST_LOG := "user://m101_check/runs.jsonl"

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


func _layout(ids: Array) -> void:
	for i in ids.size():
		assert_true(game.card.slot_in(String(ids[i]), i, 1), "slot %s" % ids[i])
	game.tower.time_shift += 5000
	await wait_process_frames(3)
	game.tower.time_shift += 2000
	await wait_process_frames(3)


func test_the_snap_takes_its_links_colour_and_counts_its_seams() -> void:
	await _boot()
	# Teleport (violet / orange) over Bank (orange / orange): an orange seam; Bank over Crates (mint
	# top) does not snap; Crates (red bottom) over Swarm (red top): a red seam.
	await _layout(["teleport", "bank", "crates", "swarm"])
	assert_eq(game.tower.snap_colour(0), "orange")
	assert_eq(game.tower.snap_colour(1), "", "no colour match: no snap")
	assert_eq(game.tower.snap_colour(2), "red")
	assert_eq(game.tower.snap_level(0), 1)
	assert_eq(game.tower.snap_level(1), 1, "no seam: level 1")


func test_three_cyan_seams_are_x3_and_two_are_x2() -> void:
	await _boot()
	await _layout(["infinite_ammo", "fusion", "champion", "auto_fire"])
	for g in 3:
		assert_eq(game.tower.snap_colour(g), "cyan")
		assert_eq(game.tower.snap_level(g), 3, "gap %d: x3" % g)
	game.free()
	await _boot()
	await _layout(["auto_fire", "infinite_ammo", "fusion", "champion"])
	assert_eq(game.tower.snap_colour(0), "red")
	assert_eq(game.tower.snap_level(0), 1)
	assert_eq(game.tower.snap_level(2), 2, "two cyan seams: x2")


func test_the_beat_redraws_past_the_slam_until_the_surge_ends() -> void:
	await _boot()
	await _layout(["infinite_ammo", "fusion", "champion", "auto_fire"])
	var tw := game.tower
	tw._gap_t0[2] = tw._now() - int((Tower.SNAP_TIME + 0.05) * 1000.0)
	assert_true(tw._gap_busy(), "the surge still runs after the snap's frames")
	# M101.1: the current crosses a whole 4-widget block (3 pitches from a bottom seam to the top).
	var pitch := KitTower.unit_y(1) - KitTower.unit_y(0)
	assert_gt(Tower.SNAP_FX_TIME, Tower.SLAM_AT + 3.0 * pitch / Tower.SURGE_SPEED + 2 * Tower.SURGE_GAP + 0.1,
			"long enough for x3's three waves to cross a 4-widget block")
	for q in tw._gap_t0.size():
		tw._gap_t0[q] = tw._now() - int(Tower.SNAP_FX_TIME * 1000.0) - 10
	assert_false(tw._gap_busy(), "then it rests")


# --- M101.2: a link's chip shows its new level when the banner's chip lands ---------------------

func test_a_raised_link_waits_for_its_chip_to_land_and_a_lost_seam_drops_at_once() -> void:
	var bar := BuffBar.new()
	autofree(bar)
	bar.add("snap", "RAPID LINK", "+15% FIRE RATE", "auto_fire")
	assert_eq(int(bar.chips[0]["n"]), 1)
	bar.sync_counts({"RAPID LINK": 2}, {"RAPID LINK": true})
	assert_eq(int(bar.chips[0]["n"]), 1, "x2 waits while the banner holds it")
	bar.sync_counts({"RAPID LINK": 2}, {})
	assert_eq(int(bar.chips[0]["n"]), 1, "and a moment after (the slam comes before the banner)")
	bar.add("snap", "RAPID LINK", "+30% FIRE RATE", "auto_fire", 0.0, 2)
	assert_eq(int(bar.chips[0]["n"]), 2, "the chip landed: x2")
	assert_eq(String(bar.chips[0]["readout"]), "+30% FIRE RATE")
	bar.sync_counts({"RAPID LINK": 1}, {})
	assert_eq(int(bar.chips[0]["n"]), 1, "a lost seam drops at once")
	# A raise nobody calls out still lands after RAISE_LATE s.
	bar.sync_counts({"RAPID LINK": 3}, {})
	bar.chips[0]["raise_at"] = Time.get_ticks_msec() - int(BuffBar.RAISE_LATE * 1000.0) - 10
	bar.sync_counts({"RAPID LINK": 3}, {})
	assert_eq(int(bar.chips[0]["n"]), 3)
