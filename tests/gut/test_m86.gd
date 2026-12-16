extends GutTest
## M86 (PLAN 0.18, the friends playtest): the tutorial's skip and save (its rooms: test_m117),
## the start screen (PLAY, TUTORIAL, DIFFICULTY, QUIT) and the two save keys the card run now writes
## (CardProfile: `tutorial_done`, `difficulty`). Every disk test uses a scratch path; CardProfile is
## off in tests unless forced, and forcing it on the real path is refused.

const TEST_DIR := "user://m86_check"
const TEST_SAVE := "user://m86_check/save.json"
const TEST_LOG := "user://m86_check/runs.jsonl"

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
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
	CardProfile.force = false
	CardProfile.path = SaveGame.DEFAULT_PATH
	CardProfile.loaded = false
	CardProfile.writable = false
	_wipe()
	SaveGame.go_inert()
	Telemetry.log_path = Telemetry.DEFAULT_PATH


func _wipe() -> void:
	for f: String in [TEST_SAVE, TEST_SAVE + ".tmp"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)


func _profile_on() -> void:
	CardProfile.path = TEST_SAVE
	CardProfile.force = true


func _write_raw(d: Variant) -> void:
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(d if d is String else JSON.stringify(d))
	f.close()


func _read_raw() -> Dictionary:
	var j := JSON.new()
	assert_eq(j.parse(FileAccess.get_file_as_string(TEST_SAVE)), OK, "the file is JSON")
	return j.data if j.data is Dictionary else {}


## An M85-era save: a played campaign, settings without the M86 keys.
func _old_save() -> Dictionary:
	var d := SaveGame.new_state()
	d.version = [0, 3, 1]
	d.runs = 5
	d.wins = 2
	d.settings = {"reduce_flashing": true, "asked": true, "vol_master": 0.5}
	return d


func _boot(tut := false, seed_n := 7) -> void:
	CardGame.next_seed = seed_n
	CardGame.next_tutorial = tut
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


# M117: the tutorial's rooms are test_m117's and test_m146's (M146: four rooms now).


func test_holding_enter_skips_and_a_death_replays_the_tutorial() -> void:
	_profile_on()
	CardProfile.load_profile()
	await _boot(true)
	game.restart()   # a death's restart
	assert_true(CardGame.next_tutorial, "a restart in the tutorial plays it again")
	CardGame.next_tutorial = false
	assert_false(game.tutorial.can_skip, "M126.2: a new player's first tutorial is played through")
	game.tutorial.can_skip = true   # a replay (tutorial done) may skip: the hold below
	var enter := InputEventKey.new()
	enter.physical_keycode = KEY_ENTER
	enter.keycode = KEY_ENTER
	enter.pressed = true
	Input.parse_input_event(enter)
	var ends: Array = []   # M146: the skip hands over in place (the tutorial node is freed)
	game.tutorial.finished.connect(func(skipped: bool) -> void: ends.append(skipped))
	await wait_seconds(CardTutorial.HOLD_SKIP + 0.3)
	var up := enter.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	assert_eq(ends, [true], "held Enter skips")
	assert_null(game.tutorial, "M146: handed over to BOOT SECTOR")
	assert_eq(game.bytes_run, 0, "a skip pays no BYTES")
	assert_false(CardGame.next_tutorial, "into the real run")
	assert_true(bool(_read_raw().settings.get("tutorial_done", false)), "a skip marks the save too")
	assert_gt(CardTutorial.hint_art(5).count(), 100, "the hint is drawn")


# --- the save -------------------------------------------------------------------------------------

func test_the_tutorial_is_due_on_a_new_save_only() -> void:
	_profile_on()
	CardProfile.load_profile()
	assert_false(CardProfile.existed)
	assert_true(CardProfile.tutorial_due(), "no file: a new save plays it")
	_write_raw(_old_save())
	SaveGame.go_inert()
	CardProfile.load_profile()
	assert_true(CardProfile.existed)
	assert_false(CardProfile.tutorial_due(), "an existing save without the key: done")
	# PLAY, then the hub's RUN (M123): the tutorial on a new save, the run on an old one.
	await _boot(false)
	game.open_title()
	assert_true(is_instance_valid(game.whats_new), "M118: an old save (no last_build) reads WHAT'S NEW once")
	game.close_whats_new()   # M118: an old save is a returning player: WHAT'S NEW first
	game._on_title(CardTitle.PLAY)
	assert_not_null(game.hub, "M123: PLAY opens the hub")
	game._on_hub(CardHub.RUN)
	assert_null(game.title, "an old save: RUN closes the screen")
	assert_false(get_tree().paused, "the run goes")
	assert_false(CardGame.next_tutorial)
	_wipe()
	SaveGame.go_inert()
	CardProfile.load_profile()
	game.open_title()
	game.close_whats_new()   # M118: an old save is a returning player: WHAT'S NEW first
	game._on_title(CardTitle.PLAY)
	game._on_hub(CardHub.RUN)
	assert_true(CardGame.next_tutorial, "a new save: RUN plays the tutorial first")
	assert_eq(game.restarts, 1)


func test_off_profiles_touch_nothing_and_the_real_path_is_refused() -> void:
	assert_false(CardProfile.on(), "tests and tools: off")
	CardProfile.force = true
	assert_false(CardProfile.on(), "forced on the real path: refused")
	var before := CardProfile.writes
	CardProfile.load_profile()
	assert_false(CardProfile.store("difficulty", 1))
	assert_false(CardProfile.mark_tutorial_done())
	assert_eq(CardProfile.writes, before, "nothing written")
	CardProfile.force = false
	SaveGame.go_inert()
	assert_false(CardProfile.tutorial_due(), "inert: counts as an existing save")


func test_difficulty_is_patched_into_the_save_and_read_back() -> void:
	_profile_on()
	var old := _old_save()
	_write_raw(old)
	CardProfile.load_profile()
	assert_eq(Difficulty.saved(), Difficulty.EASY)
	var before := CardProfile.writes
	Difficulty.remember(Difficulty.NORMAL)
	assert_eq(CardProfile.writes, before + 1, "written")
	var raw := _read_raw()
	assert_eq(int(raw.settings.difficulty), Difficulty.NORMAL)
	assert_false(raw.settings.has("tutorial_done"), "only the changed key is added")
	# Nothing else moved.
	var want := JSON.parse_string(JSON.stringify(old)) as Dictionary
	(want.settings as Dictionary)["difficulty"] = 1.0
	assert_eq(JSON.stringify(raw), JSON.stringify(want), "every other key as it was")
	# Read back by the profile (M100: the old game's loader is gone).
	SaveGame.go_inert()
	assert_eq(Difficulty.saved(), Difficulty.EASY, "inert again: forgotten")
	CardProfile.load_profile()
	assert_eq(Difficulty.saved(), Difficulty.NORMAL, "the profile reads it back")
	assert_false(CardProfile.tutorial_due())
	# A brand-new save written by a difficulty change keeps the tutorial due.
	_wipe()
	SaveGame.go_inert()
	CardProfile.load_profile()
	Difficulty.remember(Difficulty.NORMAL)
	assert_true(FileAccess.file_exists(TEST_SAVE))
	assert_false(bool(_read_raw().settings.tutorial_done), "false written into the new file")
	SaveGame.go_inert()
	CardProfile.load_profile()
	assert_true(CardProfile.tutorial_due(), "still due at the next boot")
	assert_eq(int(_read_raw().schema), SaveGame.SCHEMA, "the new file is a schema-2 save")


func test_files_that_are_not_ours_are_never_written() -> void:
	_profile_on()
	for text: String in ["{not json", JSON.stringify({"schema": 1, "runs": 3}), JSON.stringify({"schema": 9, "runs": 3})]:
		_write_raw(text)
		SaveGame.go_inert()
		CardProfile.load_profile()
		assert_false(CardProfile.tutorial_due(), "a file exists: not a new player (%s)" % text)
		assert_false(CardProfile.store("difficulty", 1), "never written")
		assert_false(CardProfile.mark_tutorial_done())
		assert_eq(FileAccess.get_file_as_string(TEST_SAVE), text, "untouched")


# --- the start screen -----------------------------------------------------------------------------

func test_the_start_screen_buttons() -> void:
	var t := CardTitle.new()
	add_child_autofree(t)
	var got: Array[String] = []
	t.chosen.connect(func(id: String) -> void: got.append(id))
	assert_eq(CardTitle.IDS, [CardTitle.PLAY, CardTitle.SETTINGS, CardTitle.FEEDBACK, CardTitle.QUIT] as Array[String])   # M122 (v31): four rows
	assert_eq(t.sel, 0, "PLAY first")
	assert_eq(CardTitle.caption(CardTitle.DIFFICULTY, Difficulty.NORMAL), "DIFFICULTY: NORMAL")
	var key := func(code: Key) -> InputEventKey:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.pressed = true
		return e
	assert_true(t.handle(key.call(KEY_DOWN)))
	assert_eq(t.sel, 1)
	t.handle(key.call(KEY_ENTER))
	assert_eq(got, [CardTitle.SETTINGS] as Array[String], "Enter takes the selected one")
	for i in CardTitle.IDS.size():
		t.handle(key.call(KEY_DOWN))
		t.handle(key.call(KEY_RIGHT))
	assert_eq(got.size(), 1, "M114: no DIFFICULTY row: left / right flips nothing")
	var move := InputEventMouseMotion.new()
	t.handle(move, CardTitle.button_rect(3).get_center())
	assert_eq(t.sel, 3, "the mouse hovers")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	t.handle(click, CardTitle.button_rect(0).get_center())
	assert_eq(got[-1], CardTitle.PLAY, "a click takes")
	assert_gt(CardTitle.art(0, 1).count(), 1000, "drawn")
	# In the run: the screen pauses it; DIFFICULTY opens M84's pick and comes back.
	await _boot(false)
	assert_null(game.title, "a test boot: no start screen")
	game.open_title()
	game.close_whats_new()   # M118: an old save is a returning player: WHAT'S NEW first
	assert_true(get_tree().paused, "the run waits under it")
	game._on_title(CardTitle.DIFFICULTY)
	assert_true(is_instance_valid(game.pick), "the pick opens")
	assert_eq(game.pick.foot, DifficultyPick.FOOT_KEEP)
	game._unhandled_input(key.call(KEY_2))
	assert_eq(RunState.difficulty, Difficulty.NORMAL)
	assert_eq(game.title.level, Difficulty.NORMAL, "the button shows it")
	assert_true(is_instance_valid(game.title) and get_tree().paused, "back on the start screen")
	game._on_title("flip")
	assert_eq(RunState.difficulty, Difficulty.EASY, "flipped")
	game._on_title(CardTitle.TUTORIAL)
	assert_null(game.title)
	assert_true(CardGame.next_tutorial, "TUTORIAL plays it")


func test_tools_and_boot_flags_skip_the_start_screen() -> void:
	assert_true(CardGame.wants_title(PackedStringArray(), true), "a plain real boot")
	assert_true(CardGame.wants_title(PackedStringArray(["--inert-save"]), true), "check.ps1's boot (prints the banner)")
	assert_false(CardGame.wants_title(PackedStringArray(), false), "a tool or a test")
	for flag: String in ["--autostart", "--tutorial", "--room=boss", "--stage=1", "--difficulty=normal"]:
		assert_false(CardGame.wants_title(PackedStringArray([flag]), true), flag)
	CardGame.title_shown = true
	assert_false(CardGame.wants_title(PackedStringArray(), true), "once a process (a restart goes straight in)")
	CardGame.title_shown = false
	CardGame.next_room = "boss"
	assert_false(CardGame.wants_title(PackedStringArray(), true))
	CardGame.next_room = ""
	CardGame.next_tutorial = true
	assert_false(CardGame.wants_title(PackedStringArray(), true))
	CardGame.next_tutorial = false
	await _boot(false)
	assert_null(game.title)
	assert_null(game.pick, "no difficulty pick before a run any more")
	assert_false(get_tree().paused)
