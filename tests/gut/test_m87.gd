extends GutTest
## M87 (PLAN 0.18, the friends build): the card run's log (one "card_run" line per run, its own file,
## Telemetry.CARD_SCHEMA), the end-of-run feedback panel saved into that line (or skipped, the line
## still written), the controls card (the start screen's CONTROLS, once before the first tutorial
## room), the start screen's OPEN LOG FOLDER, and the dev aids F1 / F2 off outside debug builds.
## Every line goes to a scratch path; the log is off in tests unless forced, and forcing it on the
## real path is refused.

const TEST_DIR := "user://m87_check"
const TEST_CARD_LOG := "user://m87_check/card_runs.jsonl"
const TEST_LOG := "user://m87_check/runs.jsonl"

var game: CardGame
var opened: Array[String] = []


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	Telemetry.card_log_path = TEST_CARD_LOG
	StartScreen.save_live = false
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
	CardGame.dev_keys_override = -1
	CardRunLog.force = false
	CardRunLog.tutorial_result = ""
	opened.clear()
	CardRunLog.opener = func(p: String) -> void: opened.append(p)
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
	CardGame.force_title = false
	CardGame.title_shown = false
	CardGame.force_controls = false
	CardGame.dev_keys_override = -1
	CardRunLog.force = false
	CardRunLog.opener = Callable()
	CardRunLog.tutorial_result = ""
	_wipe()
	SaveGame.go_inert()
	StartScreen.save_live = true
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	Telemetry.card_log_path = Telemetry.CARD_PATH


func _wipe() -> void:
	if FileAccess.file_exists(TEST_CARD_LOG):
		DirAccess.remove_absolute(TEST_CARD_LOG)


func _boot(tut := false, seed_n := 7) -> void:
	CardGame.next_seed = seed_n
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


func _key(code: Key, unicode := 0) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.unicode = unicode
	e.pressed = true
	return e


## A run with something in it: Grapple and Auto-fire side by side (FISHING BOT), Booster upgraded
## once, a projectile hit taken, a few seconds played.
func _a_run() -> void:
	assert_true(game.card.slot_in("grapple", 0, 0))
	assert_true(game.card.slot_in("auto_fire", 1, 0))
	assert_true(game.card.slot_in("booster", 2, 0))
	assert_eq(game.upgrade_bay(2), 2)
	EventBus.player_hit.emit(DamageInfo.make(1.0, &"projectile", &"enemy"))
	game.play_msec = 65000
	game.kills = 9
	game.bits = 12


# --- the log line ---------------------------------------------------------------------------------

func test_a_death_writes_one_line_with_every_field_after_a_skip() -> void:
	CardRunLog.force = true
	RunState.difficulty = Difficulty.NORMAL
	CardGame.next_difficulty = Difficulty.NORMAL
	CardRunLog.tutorial_result = "skipped"
	await _boot()
	_a_run()
	game._on_player_died()
	assert_true(is_instance_valid(game.feedback), "the feedback panel asks first")
	assert_false(game._end.visible, "the summary waits under it")
	assert_eq(_lines().size(), 0, "nothing written while it is up")
	game._unhandled_input(_key(KEY_ESCAPE))
	assert_null(game.feedback, "Esc skips")
	assert_true(game._end.visible, "then the summary")
	var lines := _lines()
	assert_eq(lines.size(), 1, "one line")
	var l := lines[0]
	for f: String in ["kind", "schema", "run_id", "build", "date", "unix", "seed", "difficulty", "tutorial", "outcome",
			"stage", "stage_name", "room", "killed_by", "boss_fight", "rooms_cleared", "rooms_entered", "kills", "seconds",
			"modules", "states", "combos_formed", "combos_end", "bits", "bits_found", "upgrades", "upgrade_log", "swaps",
			"feedback", "feedback_state"]:
		assert_true(l.has(f), "field " + f)
	assert_eq(l.kind, "card_run")
	assert_eq(int(l.schema), Telemetry.CARD_SCHEMA)
	assert_eq(l.build, Main.BUILD)
	assert_eq(l.difficulty, "normal")
	assert_eq(l.tutorial, "skipped")
	assert_eq(l.outcome, "death")
	assert_eq(l.killed_by, "projectile")
	assert_eq(int(l.stage), 1, "the KEY STAGE shows as STAGE 1")
	assert_eq(int(l.seed), 7)
	assert_eq(int(l.seconds), 65)
	assert_eq(int(l.kills), 9)
	assert_eq(int(l.bits), 12)
	assert_gte(int(l.rooms_entered), 1, "the start room counts")
	assert_eq((l.modules as Array).size(), 3)
	assert_eq(l.modules[0].id, "grapple")
	assert_eq(l.modules[2].state, "1.0", "the upgraded Booster")
	assert_eq(int(l.upgrades), 1)
	assert_eq(l.upgrade_log, ["booster:1.0"])
	assert_true(CardCombos.FISHING_BOT in (l.combos_end as Array), "the combo on the card at the end")
	assert_null(l.feedback, "skipped: no answers")
	assert_eq(l.feedback_state, "skipped")
	assert_ne(Telemetry.card_log_path, Telemetry.DEFAULT_PATH, "never runs.jsonl")


func test_the_feedback_is_saved_into_the_line() -> void:
	CardRunLog.force = true
	await _boot()
	game._on_player_died()
	var fb := game.feedback
	assert_not_null(fb)
	assert_gt(FeedbackPanel.art("CRASHED", 0, [-1, -1, -1, -1, 0], "").count(), 1000, "drawn")
	game._unhandled_input(_key(KEY_4))             # FUN 4
	game._unhandled_input(_key(KEY_DOWN))
	game._unhandled_input(_key(KEY_RIGHT))         # DIFFICULTY: TOO EASY ...
	game._unhandled_input(_key(KEY_RIGHT))         # ... RIGHT
	game._unhandled_input(_key(KEY_ENTER))         # on to PLAY AGAIN?
	game._unhandled_input(_key(KEY_RIGHT))         # YES
	game._unhandled_input(_key(KEY_DOWN))          # the note: keys type, M and - included
	var vol := AudioBuses.volume(&"Master")
	for ch: String in "more guns-m":
		game._unhandled_input(_key(KEY_A, ch.unicode_at(0)))
	game._unhandled_input(_key(KEY_BACKSPACE))
	game._unhandled_input(_key(KEY_BACKSPACE))
	assert_eq(fb.note, "MORE GUNS", "typed, upper-cased, Backspace deletes")
	assert_eq(AudioBuses.volume(&"Master"), vol, "M and - typed letters: the volume did not move")
	game._unhandled_input(_key(KEY_ENTER))         # to SEND / SKIP (SEND first)
	game._unhandled_input(_key(KEY_ENTER))
	var lines := _lines()
	assert_eq(lines.size(), 1)
	var f: Dictionary = lines[0].feedback
	assert_eq(int(f.fun), 4)
	assert_eq(f.difficulty, "right")
	assert_eq(f.again, "yes")
	assert_eq(f.note, "MORE GUNS")
	assert_eq(lines[0].feedback_state, "sent")
	# The mouse: a fresh panel, a click on each row, then SEND.
	var p := FeedbackPanel.new()
	add_child_autofree(p)
	var got: Array = []
	p.done.connect(func(a: Dictionary, s: bool) -> void: got.append([a, s]))
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	p.handle(click, FeedbackPanel.option_rect(0, 1).get_center())
	p.handle(click, FeedbackPanel.option_rect(1, 2).get_center())
	p.handle(click, FeedbackPanel.option_rect(2, 1).get_center())
	p.handle(click, FeedbackPanel.option_rect(4, 0).get_center())
	assert_eq(got.size(), 1)
	assert_eq(got[0][0], {"fun": 2, "difficulty": "too_hard", "again": "no", "note": ""})
	assert_false(got[0][1], "sent, not skipped")


func test_the_v1_win_and_a_window_closed_mid_run_are_logged() -> void:
	CardRunLog.force = true
	await _boot()
	game.shipped = true
	game._finish(&"clean")
	assert_eq(game.feedback.heading, "V1.0 SHIPPED")
	game._unhandled_input(_key(KEY_ESCAPE))
	assert_eq(_lines()[0].outcome, "win")
	game.free()
	game = null
	await _boot()
	game.play_msec = 4000
	game.free()   # the window closed mid-run
	game = null
	var lines := _lines()
	assert_eq(lines.size(), 2, "the quit line")
	assert_eq(lines[1].outcome, "quit")
	assert_eq(lines[1].feedback_state, "none")
	assert_ne(lines[0].run_id, lines[1].run_id, "one id per run")
	# A death whose panel is never answered: written as it stands when the scene goes.
	await _boot()
	game._on_player_died()
	game.free()
	game = null
	lines = _lines()
	assert_eq(lines.size(), 3)
	assert_eq(lines[2].outcome, "death")
	assert_eq(lines[2].feedback_state, "none")


func test_off_logs_nothing_and_the_real_path_is_refused() -> void:
	assert_false(CardRunLog.on(), "tests and tools: off")
	await _boot()
	game._on_player_died()
	assert_null(game.feedback, "off: no panel")
	assert_true(game._end.visible, "the end screen as before")
	assert_false(FileAccess.file_exists(TEST_CARD_LOG))
	CardRunLog.force = true
	Telemetry.card_log_path = Telemetry.CARD_PATH
	assert_false(CardRunLog.on(), "forcing it on the real path is refused")
	assert_eq(CardRunLog.write({"kind": "card_run"}), ERR_UNAVAILABLE)
	Telemetry.card_log_path = TEST_CARD_LOG
	# The tutorial logs nothing.
	game.free()
	game = null
	await _boot(true)
	game._on_player_died()
	assert_null(game.feedback, "no panel in the tutorial")
	assert_eq(_lines().size(), 0)


# --- the start screen, the controls card ----------------------------------------------------------

func test_the_controls_card_opens_from_the_start_screen_and_before_the_tutorial() -> void:
	assert_eq(CardTitle.IDS, [CardTitle.PLAY, CardTitle.TUTORIAL, CardTitle.CONTROLS, CardTitle.DIFFICULTY,
			CardTitle.LOG, CardTitle.QUIT] as Array[String])
	assert_eq(CardTitle.caption(CardTitle.LOG, 0), "OPEN LOG FOLDER")
	await _boot()
	game.open_title()
	game._on_title(CardTitle.CONTROLS)
	assert_true(is_instance_valid(game.controls), "CONTROLS opens the card")
	assert_true(get_tree().paused)
	var words := ControlsCard.text()
	for w: String in ["MOVE", "SHOOT", "DASH", "SHIFT", "RIGHT CLICK", "TAKE / USE", "SWAP GUN", "Q", "WHEEL",
			"MODULES", "SKIP TUTORIAL", "HOLD", "ENTER", "PAUSE", "ESCAPE"]:
		assert_true(words.contains(w), "the card says " + w)
	assert_eq(ControlsCard.key(&"interact", "?"), "E", "E takes (the card run's interact)")
	assert_eq(ControlsCard.key(&"move_up", "?"), "W", "from the input map")
	assert_gt(ControlsCard.art().count(), 1000, "drawn")
	game._unhandled_input(_key(KEY_ENTER))
	assert_null(game.controls, "Enter closes it")
	assert_true(is_instance_valid(game.title) and get_tree().paused, "back on the start screen")
	game.free()
	game = null
	# Before the first tutorial room (forced: a real boot does it once a process).
	CardGame.force_controls = true
	await _boot(true)
	assert_true(is_instance_valid(game.controls), "the card over room 1")
	assert_true(get_tree().paused, "the tutorial waits")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	game._unhandled_input(click)
	assert_null(game.controls, "a click closes it")
	assert_false(get_tree().paused)
	assert_false(game.tutorial.done, "closing it skipped nothing")


func test_open_log_folder_opens_the_playtest_folder() -> void:
	await _boot()
	game.open_title()
	game._on_title(CardTitle.LOG)
	assert_eq(opened.size(), 1, "opened once")
	assert_eq(opened[0], ProjectSettings.globalize_path(TEST_DIR), "the log's folder")
	assert_true(DirAccess.dir_exists_absolute(TEST_DIR))
	assert_true(game.perch.line.contains("LOG FOLDER"), "Blob says so")
	assert_eq(Telemetry.CARD_PATH.get_base_dir(), "user://playtest", "the friends' file sits in user://playtest")


# --- the dev aids -----------------------------------------------------------------------------------

func test_the_dev_aids_answer_in_debug_builds_only() -> void:
	await _boot()
	assert_true(game.card.slot_in("booster", 0, 0))
	CardGame.dev_keys_override = 0   # an exported release build
	assert_false(CardGame.dev_keys())
	game._unhandled_input(_key(KEY_F1))
	assert_true(game.offer.is_empty(), "F1 offers nothing")
	game._unhandled_input(_key(KEY_F2))
	assert_eq(game.upgrades, 0, "F2 upgrades nothing")
	CardGame.dev_keys_override = 1   # the editor
	game._unhandled_input(_key(KEY_F1))
	assert_false(game.offer.is_empty(), "F1 offers the next module")
	game._unhandled_input(_key(KEY_F2))
	assert_eq(game.upgrades, 1, "F2 upgrades")
	CardGame.dev_keys_override = -1
	assert_eq(CardGame.dev_keys(), OS.is_debug_build(), "by default the engine decides")
