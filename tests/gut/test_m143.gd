extends GutTest
## M143 (owner 2026-12-15): the boss's death has weight (a flash, a slow-motion that eases back, a
## big shake; the flash gone and the shake capped under reduce_flashing) and the rooms keep their
## fights (FloorMarks: a mark where each foe fell, kept per room for the stage, CAP a room, the
## boss's crater kept) plus a few floor details per biome baked in the middle. No RunState stream is
## drawn by any of it. All fail on M142 (no BossFlash, FloorMarks, boss_fall, BOSS_SLOW).

const TEST_LOG := "user://m143_check/runs.jsonl"

var game: CardGame


func before_each() -> void:
	SaveGame.go_inert()
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	RunState.clear_time_factor(CardGame.BOSS_SLOW)
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	Telemetry.log_path = Telemetry.DEFAULT_PATH


func _boot(stage_no := 1, room := "boss") -> void:
	CardGame.next_seed = 7
	CardGame.next_stage_no = stage_no
	CardGame.next_room = room
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func _kill(e: Node) -> void:
	(Component.find(e, Health) as Health).kill(DamageInfo.make(9999.0, &"projectile", &"player", (e as Node2D).global_position))


func _streams() -> Array:
	return [RunState.director_rng.state, RunState.gameplay_rng.state, RunState.loot_rng.state, RunState.pick_rng.state]


func test_the_boss_death_flashes_slows_and_shakes_then_time_comes_back() -> void:
	await _boot()
	var b := game.boss
	assert_not_null(b, "a boss in its room")
	_kill(b)
	assert_eq(game.boss_falls, 1, "its death got its weight")
	assert_true(RunState.has_time_factor(CardGame.BOSS_SLOW), "the world slows")
	# M145: the boss's kill hit-stop (Tuning.card_boss_kill_stop frames) runs on top of the slow first.
	assert_true(RunState.has_time_factor(CardGame.KILL_STOP), "M145: the kill's hit-stop first")
	assert_almost_eq(RunState.motion_factor(), CardGame.BOSS_SLOW_F * Tuning.card_hurt_stop, 0.005, "the stop on top of the slow")
	await wait_physics_frames(Tuning.card_boss_kill_stop + 2)
	assert_false(RunState.has_time_factor(CardGame.KILL_STOP), "the stop is over")
	assert_true(RunState.has_time_factor(CardGame.BOSS_SLOW), "the slow goes on")
	assert_between(RunState.motion_factor(), CardGame.BOSS_SLOW_F - 0.01, 0.99, "the boss's slow (maybe easing back already)")
	assert_eq(game.boss_flash.flashes, 1, "a flash")
	assert_gt(game.boss_flash.level(Time.get_ticks_msec()), 0.0, "on screen now")
	assert_ne(game.boss_shake(Time.get_ticks_msec()), Vector2.ZERO, "a shake")
	assert_eq(game.boss_shake(Time.get_ticks_msec() + CardGame.BOSS_SHAKE_MS + 1), Vector2.ZERO, "that ends")
	var frames := int((CardGame.BOSS_SLOW_HOLD + CardGame.BOSS_SLOW_EASE) * 60.0) + 20
	for i in frames:
		await wait_frames(1)
		if not RunState.has_time_factor(CardGame.BOSS_SLOW):
			break
	assert_false(RunState.has_time_factor(CardGame.BOSS_SLOW), "the slow eases back and clears (never sticks)")


func test_reduce_flashing_drops_the_flash_but_keeps_the_slow_and_caps_the_shake() -> void:
	await _boot()
	var calm_mult := Settings.shake_mult()
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	_kill(game.boss)
	assert_eq(game.boss_falls, 1)
	assert_eq(game.boss_flash.flashes, 0, "no flash under reduce_flashing")
	assert_eq(game.boss_flash.level(Time.get_ticks_msec()), 0.0)
	assert_true(RunState.has_time_factor(CardGame.BOSS_SLOW), "the slow is not a flash: it stays")
	var s := game.boss_shake(Time.get_ticks_msec())
	assert_lte(s.length(), ceilf(CardGame.BOSS_SHAKE_PX * 1.2 * minf(calm_mult, Settings.REDUCED_SHAKE)) + 1.0, "the shake through the capped setting")


func test_leaving_the_run_clears_the_slow() -> void:
	await _boot()
	_kill(game.boss)
	assert_true(RunState.has_time_factor(CardGame.BOSS_SLOW))
	await wait_physics_frames(2)
	assert_true(RunState.has_time_factor(CardGame.BOSS_SLOW), "still slow two frames on")
	game.free()
	game = null
	assert_false(RunState.has_time_factor(CardGame.BOSS_SLOW), "the run's exit clears it")


func test_a_kill_leaves_a_mark_in_its_room_and_the_boss_a_crater() -> void:
	await _boot()
	var idx := game.room().index
	_kill(game.boss)
	var marks := game.room_view.marks.marks_of(idx)
	assert_eq(marks.size(), 1, "the boss left its mark")
	assert_eq(String(marks[0][2]), FloorMarks.BOSS, "a crater")
	# The death's own drops draw (the core, the epic); the weight and the marks never do.
	var before := _streams()
	game.boss_fall()
	game.room_view.mark_kill(Vector2(400, 400), FloorMarks.REMAINS, "beetle")
	assert_eq(_streams(), before, "the boss's weight and a mark draw no stream")


func test_marks_stay_per_room_and_the_cap_keeps_the_crater() -> void:
	var view := RoomView.new()
	add_child_autofree(view)
	var m := view.marks
	m.show_room(3)
	var before := _streams()
	m.add(3, Vector2(300, 300), FloorMarks.BOSS, "boss")
	for i in FloorMarks.CAP + 15:
		m.add(3, Vector2(100 + i * 9, 200), FloorMarks.kind_for("beetle", false, false), "beetle")
	m.add(5, Vector2(90, 90), FloorMarks.SCORCH, "bomb")
	assert_eq(m.marks_of(3).size(), FloorMarks.CAP, "capped")
	assert_eq(String(m.marks_of(3)[0][2]), FloorMarks.BOSS, "the crater outlives the cap")
	assert_eq(int(m.marks_of(3)[1][0]), int(roundf((100 + 16 * 9) / 3.0)), "the oldest small ones went first")
	assert_eq(m.marks_of(5).size(), 1, "another room keeps its own")
	m.show_room(5)
	assert_eq(m.marks_of(3).size(), FloorMarks.CAP, "walking away keeps them")
	view.forget()
	assert_eq(m.marks_of(3).size(), 0, "a new stage starts clean")
	assert_eq(_streams(), before, "no stream drawn")


func test_kinds_by_foe() -> void:
	assert_eq(FloorMarks.kind_for("bomb", false, false), FloorMarks.SCORCH)
	assert_eq(FloorMarks.kind_for("beetle", false, false), FloorMarks.REMAINS)
	assert_eq(FloorMarks.kind_for("elite", false, true), FloorMarks.ELITE)
	assert_eq(FloorMarks.kind_for("boss", true, false), FloorMarks.BOSS)
	assert_ne(FloorMarks.foe_ramp("beetle"), "", "a foe's remains take its colours")
	assert_eq(FloorMarks.foe_ramp("no_such_look"), "grey", "an unknown one is grey")


func test_floor_details_are_baked_in_the_middle_from_the_rooms_salt() -> void:
	var r := StageRoom.new()
	r.salt = 4021
	r.kind = StageRoom.NORMAL
	var before := _streams()
	for biome: String in FloorMarks.MOTIFS:
		var a := KitBuf.new(StageRoom.cols * 16, StageRoom.rows * 16)
		var n := FloorMarks.details(a, r, biome)
		assert_between(n, 3, 6, "%s: a few details" % biome)
		var painted := a.count()
		assert_gt(painted, 0, "%s: something drawn" % biome)
		# Nothing near the walls: the first three tile columns and four rows stay bare.
		for j in a.h:
			for i in a.w:
				if a.filled(i, j):
					assert_true(i >= 3 * 16 - 2 and j >= 4 * 16 - 2 and i < (StageRoom.cols - 2) * 16 and j < (StageRoom.rows - 2) * 16,
							"%s: (%d, %d) in the middle" % [biome, i, j])
					break
		var b := KitBuf.new(StageRoom.cols * 16, StageRoom.rows * 16)
		FloorMarks.details(b, r, biome)
		assert_eq(b.img.get_data(), a.img.get_data(), "%s: the same room bakes the same" % biome)
	assert_eq(_streams(), before, "no stream drawn")


func test_details_keep_off_blocks() -> void:
	var r := StageRoom.new()
	r.salt = 77
	r.blocks = [[3, 4, StageRoom.cols - 6, StageRoom.rows - 7]]   # the whole middle walled
	var a := KitBuf.new(StageRoom.cols * 16, StageRoom.rows * 16)
	assert_eq(FloorMarks.details(a, r, ""), 0, "no detail where a block stands")
