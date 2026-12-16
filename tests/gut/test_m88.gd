extends GutTest
## M88 (owner 2026-12-06, feedback on the friends exe): the KEY STAGE has classic fight rooms beside
## its two epic rooms; the feedback panel moved from the end of each run to a FEEDBACK button on the
## start screen (its answers in their own "card_feedback" line); SPACE on the end screen goes back to
## the start screen (Enter or R still runs again). Every line goes to a scratch path.

const TEST_DIR := "user://m88_check"
const TEST_CARD_LOG := "user://m88_check/card_runs.jsonl"
const TEST_LOG := "user://m88_check/runs.jsonl"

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
	CardGame.next_title = false
	CardGame.next_hub = false
	CardGame.force_title = false
	CardGame.title_shown = false
	CardGame.force_controls = false
	CardRunLog.force = false
	CardRunLog.tutorial_result = ""
	DirAccess.make_dir_recursive_absolute(TEST_DIR)
	_wipe()


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	RunState.invincible = false
	RunState.clear_pauses()
	RunState.difficulty = Difficulty.EASY
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	CardGame.next_difficulty = -1
	CardGame.next_tutorial = false
	CardGame.next_title = false
	CardGame.next_hub = false
	CardGame.force_title = false
	CardGame.title_shown = false
	CardGame.force_controls = false
	CardRunLog.force = false
	CardRunLog.tutorial_result = ""
	_wipe()
	SaveGame.go_inert()
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	Telemetry.card_log_path = Telemetry.CARD_PATH


func _wipe() -> void:
	if FileAccess.file_exists(TEST_CARD_LOG):
		DirAccess.remove_absolute(TEST_CARD_LOG)


func _boot(title := false, seed_n := 7) -> void:
	CardGame.next_seed = seed_n
	CardGame.force_title = title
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


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	return e


func _action(action: StringName) -> InputEventAction:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	return e


# --- the KEY STAGE's classic rooms ---------------------------------------------------------------

func test_the_key_stage_has_classic_rooms_before_each_epic() -> void:
	for seed_n in [1, 7, 42, 999]:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_n
		var s := StageGen.generate(rng, -1, 0)
		var normal := 0
		for r in s.rooms:
			if r.kind == StageRoom.NORMAL:
				normal += 1
				assert_gt(r.spawns.size(), 0, "a classic room is a fight")
				for sp: Array in r.spawns:
					assert_ne(String(sp[0]), StageRoom.ELITE, "no epic in a classic room")
			if r.kind == StageRoom.ELITE:
				assert_eq(r.depth, 2, "an epic is behind a classic room")
		assert_eq(normal, 3, "three classic rooms")
		assert_true(s.connected())
		for r in s.rooms:
			assert_true(r.cell.x < s.grid.x and r.cell.y < s.grid.y, "on the minimap's grid")


# --- FEEDBACK on the start screen ------------------------------------------------------------------

func test_the_start_screen_has_a_feedback_button() -> void:
	assert_true(CardTitle.FEEDBACK in CardTitle.IDS)
	assert_eq(CardTitle.caption(CardTitle.FEEDBACK, 0), "FEEDBACK")
	var last := CardTitle.button_rect(CardTitle.IDS.size() - 1)
	assert_lt(last.end.y, CardTitle.H - 14, "the last button clears the foot line")
	assert_lte(CardTitle.H, StageRoom.art_size().y, "the plate fits in the room")


func test_feedback_from_the_start_screen_writes_its_own_line() -> void:
	CardRunLog.force = true
	await _boot(true)
	assert_not_null(game.title)
	game.title.take(CardTitle.IDS.find(CardTitle.FEEDBACK))
	assert_not_null(game.feedback, "the panel opens over the start screen")
	assert_true(is_instance_valid(game.title), "the start screen stays under it")
	game._unhandled_input(_key(KEY_3))     # FUN 3, then down to SEND and take it
	for i in FeedbackPanel.ROWS.find("send"):   # M119: three more rows
		game._unhandled_input(_key(KEY_DOWN))
	game._unhandled_input(_key(KEY_ENTER))
	assert_null(game.feedback, "sent: the panel goes")
	assert_true(is_instance_valid(game.title), "back on the start screen")
	assert_false(game._end.visible, "no end screen")
	var lines := _lines()
	assert_eq(lines.size(), 1)
	assert_eq(lines[0].kind, "card_feedback")
	assert_eq(int(lines[0].schema), Telemetry.CARD_SCHEMA)
	assert_eq(int(lines[0].feedback.fun), 3)
	# Skipped: nothing written.
	game.title.take(CardTitle.IDS.find(CardTitle.FEEDBACK))
	game._unhandled_input(_key(KEY_ESCAPE))
	assert_null(game.feedback)
	assert_eq(_lines().size(), 1, "a skip writes nothing")


func test_no_feedback_panel_after_a_death() -> void:
	CardRunLog.force = true
	await _boot()
	game._on_player_died()
	assert_null(game.feedback)
	assert_true(game._end.visible)
	assert_eq(_lines().size(), 1, "the run line at once")
	assert_eq(_lines()[0].feedback_state, "none")


# --- SPACE on the end screen ------------------------------------------------------------------------

func test_space_on_the_end_screen_goes_back_to_the_start_screen() -> void:
	await _boot()
	game._on_player_died()
	assert_true("SPACE: HUB" in game.end_rows())
	game._unhandled_input(_action(&"jump"))   # M144: the first press skips the end card's count
	assert_eq(game.restarts, 0, "M144: a skip, not the hub")
	game._unhandled_input(_action(&"jump"))
	assert_eq(game.restarts, 1, "the scene goes again")
	assert_true(CardGame.next_title, "...on the start screen")
	assert_true(CardGame.next_hub, "M123: zoomed in, on the hub")
	assert_false(CardGame.next_tutorial)


func test_enter_on_the_end_screen_still_runs_again() -> void:
	await _boot()
	game._on_player_died()
	game._unhandled_input(_key(KEY_ENTER))   # M144: the first press skips the end card's count
	assert_eq(game.restarts, 0, "M144: a skip, not a run")
	game._unhandled_input(_key(KEY_ENTER))
	assert_eq(game.restarts, 1)
	assert_false(CardGame.next_title, "straight into a run")


func test_a_boot_after_space_opens_the_start_screen_once() -> void:
	# A tool run is not a real boot, so the start screen is forced here as a real boot would show it;
	# the static is spent by the boot either way.
	CardGame.next_title = true
	await _boot()
	assert_false(CardGame.next_title, "spent by the boot")
