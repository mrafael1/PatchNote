extends GutTest
## M119 (PLAN 0.19.1, Playtest 2.0): the run log measures the playtest's targets (0.19.3). A run line
## gains recompiles, a per-stage log (seconds and recompiles), snaps, the tutorial's rooms and whether
## WHAT'S NEW was shown; a tutorial writes its own "card_tutorial" line (done, skipped or quit, rooms
## reached); the feedback panel asks LINKS CLEAR?, USED REROLL? and RUN LENGTH. Every line goes to a
## scratch path (the log is off in tests unless forced; forcing it on the real path is refused).

const TEST_DIR := "user://m119_check"
const TEST_CARD_LOG := "user://m119_check/card_runs.jsonl"
const TEST_LOG := "user://m119_check/runs.jsonl"

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	Telemetry.card_log_path = TEST_CARD_LOG
	SaveGame.go_inert()
	RunState.difficulty = Difficulty.EASY
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	CardGame.next_difficulty = -1
	CardGame.next_tutorial = false
	CardGame.force_title = false
	CardGame.title_shown = false
	CardGame.force_controls = false
	_reset_log()
	DirAccess.make_dir_recursive_absolute(TEST_DIR)
	_wipe()


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	RunState.invincible = false
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_tutorial = false
	CardGame.force_title = false
	CardGame.title_shown = false
	CardGame.force_controls = false
	_reset_log()
	_wipe()
	SaveGame.go_inert()
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	Telemetry.card_log_path = Telemetry.CARD_PATH


func _reset_log() -> void:
	CardRunLog.force = false
	CardRunLog.tutorial_result = ""
	CardRunLog.tutorial_rooms = 0
	CardRunLog.whats_new = ""


func _wipe() -> void:
	if FileAccess.file_exists(TEST_CARD_LOG):
		DirAccess.remove_absolute(TEST_CARD_LOG)


func _boot(tut := false) -> void:
	CardGame.next_seed = 7
	CardGame.next_tutorial = tut
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func _lines() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not FileAccess.file_exists(TEST_CARD_LOG):
		return out
	for l in FileAccess.get_file_as_string(TEST_CARD_LOG).split("\n", false):
		var j := JSON.new()
		assert_eq(j.parse(l), OK, "each line is JSON")
		out.append(j.data)
	return out


# --- the run line ---------------------------------------------------------------------------------

func test_a_run_line_carries_the_playtest_measures() -> void:
	CardRunLog.force = true
	CardRunLog.tutorial_rooms = 6
	CardRunLog.whats_new = "auto"
	await _boot()
	# Stage 1: 40 s, one recompile.
	game.play_msec = 40000
	game._recompile_stage = game.stage_no
	game._recompile_n = 1
	game.recompiles = 1
	game.next_stage()
	# Stage 2: 25 s so far, none.
	game.play_msec = 65000
	game.snaps = 3
	game._on_player_died()
	var lines := _lines()
	assert_eq(lines.size(), 1)
	var l: Dictionary = lines[0]
	assert_eq(int(l.recompiles), 1)
	assert_eq(int(l.snaps), 3)
	assert_eq(int(l.tutorial_rooms), 6)
	assert_eq(l.whats_new, "auto")
	var st: Array = l.stages_log
	assert_eq(st.size(), 2, "one entry a stage, the one played last included")
	assert_eq([int(st[0].stage), int(st[0].seconds), int(st[0].recompiles)], [1, 40, 1])
	assert_eq([int(st[1].stage), int(st[1].seconds), int(st[1].recompiles)], [2, 25, 0])
	for k: String in ["kind", "outcome", "seconds", "swaps", "combos_formed", "feedback_state"]:
		assert_true(l.has(k), "the old field %s is still there" % k)


func test_whats_new_reads_none_when_not_shown() -> void:
	CardRunLog.force = true
	await _boot()
	game.play_msec = 5000
	game._on_player_died()
	assert_eq(_lines()[0].whats_new, "none")


func test_a_snap_on_the_card_counts() -> void:
	await _boot()
	var n := game.snaps
	game._on_snapped(0)
	assert_eq(game.snaps, n + 1)


# --- the tutorial line ----------------------------------------------------------------------------

func test_a_tutorial_left_mid_way_writes_its_line_once() -> void:
	CardRunLog.force = true
	await _boot(true)
	assert_not_null(game.tutorial)
	game.enter_room(1, "w")
	game.enter_room(2, "w")
	game.play_msec = 90000
	game._log_on_leave()   # the window closed
	game._log_on_leave()
	var lines := _lines()
	assert_eq(lines.size(), 1, "once, and no run line for the tutorial")
	assert_eq(lines[0].kind, "card_tutorial")
	assert_eq(lines[0].result, "quit")
	assert_eq(int(lines[0].rooms), 3, "rooms 1-3 reached")
	assert_eq(int(lines[0].rooms_total), CardTutorial.ROOMS)
	assert_eq(int(lines[0].seconds), 90)
	assert_eq(CardRunLog.tutorial_rooms, 3, "the run lines after it carry the rooms")


func test_a_finished_tutorial_logs_done_not_quit() -> void:
	CardRunLog.force = true
	await _boot(true)
	game.enter_room(3, "w")
	game._log_tutorial("done")
	game._log_on_leave()   # the window closed
	var lines := _lines()
	assert_eq(lines.size(), 1)
	assert_eq(lines[0].result, "done")
	assert_eq(int(lines[0].rooms), 4, "M146: the corridor's four rooms")


# --- the feedback panel ---------------------------------------------------------------------------

func test_the_panel_asks_the_three_new_questions() -> void:
	var p := FeedbackPanel.new()
	add_child_autofree(p)
	var got: Array = []
	p.done.connect(func(a: Dictionary, s: bool) -> void: got.append(a))
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	p.handle(click, FeedbackPanel.option_rect(FeedbackPanel.ROWS.find("links"), 1).get_center())
	p.handle(click, FeedbackPanel.option_rect(FeedbackPanel.ROWS.find("reroll"), 2).get_center())
	p.handle(click, FeedbackPanel.option_rect(FeedbackPanel.ROWS.find("length"), 0).get_center())
	p.handle(click, FeedbackPanel.option_rect(FeedbackPanel.ROWS.find("send"), 0).get_center())
	assert_eq(got.size(), 1)
	assert_eq(got[0].links, "sort_of")
	assert_eq(got[0].reroll, "unknown")
	assert_eq(got[0].length, "too_short")
	assert_null(got[0].fun, "unanswered stays null")


func test_every_row_fits_on_the_plate_and_the_plate_in_the_frame() -> void:
	var plate := Rect2(0, 0, FeedbackPanel.W, FeedbackPanel.H - 16)   # clear of the foot line
	for r in FeedbackPanel.ROWS.size():
		assert_lt(KitArt.text_width(FeedbackPanel.LABELS[r]) + FeedbackPanel.LABEL_X, FeedbackPanel.OPT_X - 2, "label %d fits" % r)
		var n := 1 if FeedbackPanel.ROWS[r] == "note" else (FeedbackPanel.OPTIONS[r] as Array).size()
		for i in n:
			assert_true(plate.encloses(FeedbackPanel.option_rect(r, i)), "row %d option %d on the plate" % [r, i])
	assert_lte(FeedbackPanel.H + 3, CardGame.ART_MIN.y, "the plate fits the smallest frame")
	assert_eq(FeedbackPanel.ROWS.size(), FeedbackPanel.OPTIONS.size())
	assert_eq(FeedbackPanel.ROWS.size(), FeedbackPanel.VALUES.size())
	var panel := FeedbackPanel.new()
	assert_eq(FeedbackPanel.ROWS.size(), panel.picks.size())
	panel.free()   # M145.2: a bare node outside the tree leaked at exit (check.ps1's "resources still in use")
