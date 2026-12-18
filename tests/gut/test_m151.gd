extends GutTest
## M151 (mockup v53 section 3, owner 2026-12-17): the end-of-run CODEX reveal. HUB on the report of a
## run that found new combos lands on a hub whose cursor goes to CODEX by itself; the board grows out
## of the folder and links each new combo one by one (RV_EVERY apart), any key skips to all shown and
## then the board closes, past 3 the rest come in at once, RUN AGAIN (and a run with no new combo)
## reveals nothing, reduce_flashing has no white spark, a shown reveal does not play again (its NEW
## flags are spent), and a save from before M151 (no new key: there is none) loads and reveals.
## Every test fails on M150 (no PatchBoard.start_reveal, CardGame.reveal_next, CardHub.auto_codex).
## Disk tests use a scratch save path.

const TEST_DIR := "user://m151_check"
const TEST_SAVE := "user://m151_check/save.json"
const TEST_LOG := "user://m151_check/runs.jsonl"
const TEST_CARD_LOG := "user://m151_check/card_runs.jsonl"
const DT := 1.0 / 60.0

var game: CardGame


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(TEST_DIR)
	Telemetry.log_path = TEST_LOG
	Telemetry.card_log_path = TEST_CARD_LOG
	SaveGame.go_inert()
	RunState.difficulty = Difficulty.EASY
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	CardGame.next_title = false
	CardGame.next_hub = false
	CardGame.force_title = false
	CardGame.title_shown = false
	CardGame.reveal_next = false
	CardHub.reset_statics()
	CardProfile.clear_discovered()
	CardProfile.clear_upgrades()
	CardProfile.clear_records()


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	CardGame.next_hub = false
	CardGame.next_title = false
	CardGame.force_title = false
	CardGame.title_shown = false
	CardGame.reveal_next = false
	CardHub.reset_statics()
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardProfile.force = false
	CardProfile.path = SaveGame.DEFAULT_PATH
	CardProfile.loaded = false
	CardProfile.writable = false
	CardProfile.existed = false
	CardProfile.clear_discovered()
	CardProfile.clear_upgrades()
	CardProfile.clear_records()
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	for f: String in [TEST_SAVE, TEST_SAVE + ".tmp"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	SaveGame.go_inert()
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	Telemetry.card_log_path = Telemetry.CARD_PATH


func _boot(title := false) -> void:
	CardGame.next_seed = 7
	CardGame.force_title = title
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	return e


## A run that ends on the report with `names` found for the first time, HUB (1) or RUN AGAIN (0) taken.
func _run_and_take(names: Array, button: int) -> void:
	await _boot()
	for n: String in names:
		if CardProfile.discover("combos", n):
			game.codex_new.append(n)
	game._finish(&"clean")
	game.end_card.manual = true
	game.end_card.take(button)
	game.free()
	game = null


## The next boot: the title zoomed in, the hub on it (as to_hub's reload does).
func _boot_hub() -> void:
	CardGame.next_hub = true
	await _boot(true)
	assert_true(is_instance_valid(game.hub), "on the hub")


## Steps the hub until the board is up (or `secs` pass).
func _until_board(secs := 6.0) -> void:
	for i in roundi(secs * 60.0):
		game.hub.step(DT)
		if is_instance_valid(game.patch_board):
			return


func _board(found: Array, fresh: Array, calm := false) -> PatchBoard:
	var b := PatchBoard.new()
	b.calm = calm
	b.quiet = true
	b.setup("M151", CardCombos.TABLE, found, fresh)
	add_child_autofree(b)
	b.set_process(false)
	return b


func _tick(b: PatchBoard, secs: float) -> void:
	for i in roundi(secs * 60.0):
		if b.done:
			return
		b._process(DT)


func _order(names: Array) -> Array[String]:
	var out: Array[String] = []
	for e: Dictionary in PatchBoard.entries_of(CardCombos.TABLE):
		if String(e["name"]) in names:
			out.append(String(e["name"]))
	return out


# --- the flow ---------------------------------------------------------------------------------------

func test_hub_after_a_run_with_new_combos_opens_codex_and_reveals_them_in_board_order() -> void:
	var names := [CardCombos.YEET, CardCombos.BULLET_TIME]
	await _run_and_take(names, 1)
	assert_true(CardGame.reveal_next, "HUB on a report with NEW IN CODEX")
	await _boot_hub()
	assert_true(game.hub.auto_codex, "the cursor will go to CODEX by itself")
	var codex := -1
	for i in CardHub.ICONS.size():
		if CardHub.ICONS[i].id == CardHub.PATCH_NOTES:
			codex = i
	game.hub.handle(_key(KEY_LEFT))
	assert_ne(game.hub.sel, codex, "a key waits (the cursor is not the player's yet)")
	await _until_board()
	assert_eq(game.hub.sel, codex, "the cursor went to CODEX")
	assert_true(is_instance_valid(game.patch_board), "the robot went in, the board is up")
	var b := game.patch_board
	assert_true(b.revealing())
	assert_ne(b.zoom_from, Rect2(), "it grows out of the folder")
	var got: Array[String] = []
	for i: int in b.reveal:
		got.append(String(b.entries[i]["name"]))
	assert_eq(got, _order(names), "board order, both of them")
	assert_almost_eq(b.rv_at(1) - b.rv_at(0), PatchBoard.RV_EVERY, 0.001, "one every 0.6 s")
	assert_almost_eq(PatchBoard.RV_EVERY, 0.6, 0.001)
	b.set_process(false)
	_tick(b, b.rv_at(0) + 0.1)
	assert_eq(b.rv_shown_count(), 0, "the first one is linking")
	_tick(b, PatchBoard.RV_LINK)
	assert_eq(b.rv_shown_count(), 1, "the first one is named and counted")
	_tick(b, b.rv_at(1) + PatchBoard.RV_LINK + 0.05 - b.rv_t)
	assert_eq(b.rv_shown_count(), 2)
	_tick(b, 4.0)
	assert_null(game.patch_board, "after the hold the board closes by itself")
	assert_eq(CardProfile.fresh_combos().size(), 0, "the NEW flags are spent")
	assert_eq(game.hub.mode, "desk", "the robot is back out")
	assert_eq(game.hub.sel, codex, "the cursor rests on CODEX")
	assert_eq(game.hub.combos.z, 0)


func test_any_key_skips_to_everything_shown_then_the_board_closes() -> void:
	var names := [CardCombos.YEET, CardCombos.BULLET_TIME, CardCombos.HOT_LOOP]
	var b := _board(names, names)
	var closed := [false]
	b.closed.connect(func() -> void: closed[0] = true)
	assert_true(b.start_reveal(names))
	_tick(b, 1.0)
	assert_eq(b.rv_shown_count(), 0)
	b.handle(InputEventMouseMotion.new(), Vector2(10, 10))
	assert_eq(b.rv_shown_count(), 0, "the pointer skips nothing")
	assert_true(b.handle(_key(KEY_X)))
	assert_eq(b.rv_shown_count(), 3, "any key: all of them at once")
	assert_false(b.skip_shown(), "no SKIP prompt once all are shown")
	_tick(b, PatchBoard.RV_HOLD + PatchBoard.RV_CLOSE + 0.1)
	assert_true(closed[0], "then it closes")
	# A second press closes at once.
	var b2 := _board(names, names)
	b2.start_reveal(names)
	_tick(b2, 1.0)
	b2.handle(_key(KEY_X))
	_tick(b2, 0.2)
	b2.handle(_key(KEY_X))
	assert_almost_eq(b2.rv_end(), b2.rv_t, 0.001, "a second press: the close starts now")
	# All shown on their own: a press closes now.
	var c := _board(names, names)
	c.start_reveal(names)
	_tick(c, c.rv_done_t() + 0.1)
	var shown := c.rv_t
	c.handle(_key(KEY_SPACE))
	assert_almost_eq(c.rv_end(), shown, 0.001, "the close starts at the press")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	var d := _board(names, names)
	d.start_reveal(names)
	_tick(d, 0.5)
	d.handle(click, Vector2.ZERO)
	assert_eq(d.rv_shown_count(), 3, "a click skips too")
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	pad.pressed = true
	var e := _board(names, names)
	e.start_reveal(names)
	_tick(e, 0.5)
	e.handle(pad)
	assert_eq(e.rv_shown_count(), 3, "a pad button skips too")


func test_past_three_the_rest_come_in_at_once() -> void:
	var names := [CardCombos.YEET, CardCombos.BULLET_TIME, CardCombos.HOT_LOOP, CardCombos.FISHING_BOT, CardCombos.DEAD_EYE]
	var b := _board(names, names)
	b.start_reveal(names)
	assert_eq(b.rv_cap(), 3)
	assert_false(b.rv_instant(2))
	assert_true(b.rv_instant(3))
	assert_eq(b.rv_at(3), b.rv_at(4), "the last two together")
	assert_almost_eq(b.rv_at(3) - b.rv_at(2), PatchBoard.RV_EVERY, 0.001)
	_tick(b, b.rv_at(2) + 0.1)
	assert_eq(b.rv_shown_count(), 2, "the third still linking")
	_tick(b, b.rv_at(3) - 0.05 - b.rv_t)
	assert_eq(b.rv_shown_count(), 3, "the third named, the rest still waiting")
	_tick(b, 0.1)
	assert_eq(b.rv_shown_count(), 5, "the rest in at once")
	b.queue_redraw()
	await wait_process_frames(2)
	assert_true(KitArt.has_tex("pboard_newp|NEW: 3+2"), "NEW: 3+2 by the title")


func test_run_again_reveals_nothing_and_keeps_the_new_flags() -> void:
	await _run_and_take([CardCombos.YEET], 0)
	assert_false(CardGame.reveal_next, "RUN AGAIN is instant")
	assert_eq(CardProfile.fresh_combos(), [CardCombos.YEET] as Array[String], "the NEW flag waits")
	await _boot_hub()   # a later visit (the pause menu's QUIT, a boot): no reveal either
	assert_false(game.hub.auto_codex)
	await _until_board(2.0)
	assert_null(game.patch_board, "the hub waits for the player")
	game._on_hub(CardHub.PATCH_NOTES)
	assert_false(game.patch_board.revealing(), "CODEX opened by hand: today's board")
	assert_true(game.patch_board.fresh.has(CardCombos.YEET), "flagged NEW as today")


func test_a_run_with_no_new_combo_goes_straight_to_the_hub() -> void:
	CardProfile.discover("combos", CardCombos.YEET)   # found before, still NEW: not found this run
	await _run_and_take([], 1)
	assert_false(CardGame.reveal_next)
	await _boot_hub()
	assert_false(game.hub.auto_codex)
	await _until_board(2.0)
	assert_null(game.patch_board)
	assert_eq(game.hub.mode, "desk")


func test_reduce_flashing_has_no_white_spark_and_a_steady_prompt() -> void:
	var names := [CardCombos.YEET]
	var b := _board(names, names)
	b.start_reveal(names)
	var at := PatchBoard.LK_SNAP + 0.01
	assert_true(b.snap_white(at), "the SNAP's white node")
	assert_true(b.spark_on(at), "and its spark")
	var c := _board(names, names, true)
	c.start_reveal(names)
	assert_false(c.snap_white(at), "reduce_flashing: a steady node")
	assert_false(c.spark_on(at), "no spark")
	for i in 40:
		c._process(DT)
		assert_true(c.skip_shown(), "the SKIP prompt does not blink")
	_tick(c, c.rv_done_t())
	assert_eq(c.rv_shown_count(), 1, "the traces still grow, the link still forms")


func test_a_shown_reveal_does_not_play_again() -> void:
	await _run_and_take([CardCombos.YEET], 1)
	await _boot_hub()
	await _until_board()
	game.patch_board.handle(_key(KEY_ENTER))
	game.patch_board.set_process(false)
	_tick(game.patch_board, 3.0)
	assert_null(game.patch_board)
	assert_false(game.reveal_due)
	game._on_hub(CardHub.PATCH_NOTES)
	assert_false(game.patch_board.revealing(), "the same hub: no reveal")
	assert_true(game.patch_board.fresh.is_empty())
	game.free()
	game = null
	await _boot_hub()
	assert_false(game.hub.auto_codex, "the next hub: none either")


func test_a_save_from_before_m151_loads_and_its_new_combos_reveal() -> void:
	var raw := SaveGame.new_state()
	raw[CardProfile.DISCOVERED] = {"modules": [], "guns": [], "combos": [CardCombos.YEET, CardCombos.HOT_LOOP]}
	raw[CardProfile.COMBOS_SEEN] = [CardCombos.HOT_LOOP]
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(raw))
	f.close()
	CardProfile.path = TEST_SAVE
	CardProfile.force = true
	CardProfile.load_profile()
	assert_true(CardProfile.writable, "an M150 save loads")
	assert_eq(CardProfile.fresh_combos(), [CardCombos.YEET] as Array[String])
	var b := _board(CardProfile.found("combos"), CardProfile.fresh_combos())
	assert_true(b.start_reveal(CardProfile.fresh_combos()))
	assert_eq(b.reveal.size(), 1, "only the one the board never showed")
	CardProfile.mark_combos_seen()
	var back: Variant = JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE))
	assert_eq((back as Dictionary).get(CardProfile.COMBOS_SEEN), [CardCombos.HOT_LOOP, CardCombos.YEET], "the M118 key, no new one")
	for key: String in (back as Dictionary):
		assert_true(raw.has(key), "%s: no key added by M151" % key)
