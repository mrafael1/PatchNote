extends GutTest
## M86 (PLAN 0.18, the friends playtest): the tutorial (three fixed rooms: walk and dash, then
## Grapple; Auto-fire and the FISHING BOT snap; a short fight, then the door into the real run),
## the start screen (PLAY, TUTORIAL, DIFFICULTY, QUIT) and the two save keys the card run now writes
## (CardProfile: `tutorial_done`, `difficulty`). Every disk test uses a scratch path; CardProfile is
## off in tests unless forced, and forcing it on the real path is refused.

const TEST_DIR := "user://m86_check"
const TEST_SAVE := "user://m86_check/save.json"
const TEST_LOG := "user://m86_check/runs.jsonl"

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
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
	StartScreen.save_live = true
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


func _foes() -> Array[Node]:
	var out: Array[Node] = []
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not e.is_queued_for_deletion():
			out.append(e)
	return out


func _kill_all() -> void:
	for round_n in 3:
		for e in _foes():
			var h := Component.find(e, Health) as Health
			if h != null and not h.dead:
				h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))
		await wait_physics_frames(4)
	for p in get_tree().get_nodes_in_group(&"enemy_projectile"):
		p.queue_free()
	await wait_physics_frames(1)


## Every queued tutorial line said (the bubbles skipped).
func _flush_lines() -> void:
	for i in 8:
		game.perch.line = ""
		game.tutorial._pump()


func _take_offer() -> void:
	game.player.global_position = game.offer_spot
	await wait_physics_frames(1)
	assert_true(game.take_offer(), "the offer is taken")
	await wait_physics_frames(2)


## Walks room 1 and dashes: the Grapple offer.
func _room1() -> void:
	var at := game.player.global_position
	for i in 6:
		at += Vector2(Tuning.TILE, 0)
		game.player.global_position = at
		await wait_physics_frames(1)
	EventBus.player_dashed.emit()
	await wait_physics_frames(1)


# --- the map --------------------------------------------------------------------------------------

func test_the_tutorial_map_is_fixed_and_draws_nothing() -> void:
	var states := [RunState.director_rng.state, RunState.gameplay_rng.state, RunState.loot_rng.state, RunState.pick_rng.state]
	var a := CardTutorial.stage()
	var b := CardTutorial.stage()
	assert_eq(a.text(), b.text(), "hand-built: the same every time")
	assert_eq([RunState.director_rng.state, RunState.gameplay_rng.state, RunState.loot_rng.state, RunState.pick_rng.state], states,
		"no stream is drawn")
	assert_eq(a.rooms.size(), 3)
	assert_eq(a.grid, Vector2i(3, 1))
	assert_true(a.connected())
	assert_eq(a.rooms[0].spawns.size(), 0, "room 1: movement only")
	assert_eq(a.rooms[1].spawns.size(), 0, "room 2: no enemies")
	assert_eq(a.rooms[2].spawns.size(), CardTutorial.FOES.size(), "room 3: a short fight")
	for s: Array in a.rooms[2].spawns:
		assert_true(String(s[0]) in CardFoes.IDS, "stage-1 commons only: %s" % s[0])
	assert_eq(a.rooms[2].exit_side, "e", "room 3's east wall is the way out")
	assert_eq(a.keys_needed, 0)
	assert_eq(a.boss, -1)


# --- the flow -------------------------------------------------------------------------------------

func test_room_1_teaches_walk_and_dash_then_gives_grapple() -> void:
	await _boot(true)
	assert_not_null(game.tutorial, "the tutorial's run")
	assert_eq(game.current, 0)
	assert_eq(_foes().size(), 0, "no enemies")
	for i in game.card.size():
		assert_null(game.card.at(i), "the card starts empty")
	assert_true(game.room_view.door_shut("e"), "the way on is shut")
	_flush_lines()
	assert_true(CardTutorial.walk_line() in game.tutorial.said, "Blob: move")
	assert_eq(CardTutorial.walk_line(), "WASD TO MOVE. GO ON, STRETCH.", "headless: the physical keys (M87: the layout's on a real keyboard)")
	EventBus.player_dashed.emit()
	await wait_physics_frames(1)
	assert_true(game.offer.is_empty(), "a dash before walking gives nothing yet")
	await _room1()
	_flush_lines()
	assert_true(CardTutorial.L_DASH in game.tutorial.said, "Blob: dash")
	assert_eq(String(game.offer.get("id", "")), "grapple", "the dash done: Grapple through the offer")
	assert_true(game.room_view.door_shut("e"))
	await _take_offer()
	assert_true(game.card.has("grapple"), "slotted")
	assert_false(game.room_view.door_shut("e"), "the door opens")
	_flush_lines()
	assert_true(CardTutorial.L_GRAPPLE_IN in game.tutorial.said)


## M89.4: room 2's three modules taken, in order (each fills the next bay).
func _room2_modules() -> void:
	for id in CardTutorial.MODULES_2:
		assert_eq(String(game.offer.get("id", "")), id, "room 2 gives %s" % id)
		await _take_offer()
		assert_true(game.card.has(id))


## M89.4 (owner 2026-12-06): room 2 gives three modules; none of the touching pairs snaps, so Blob
## teaches the swap; the first snap made is told and opens the door.
func test_room_2_gives_three_modules_then_teaches_the_swap_and_the_snap() -> void:
	await _boot(true)
	await _room1()
	await _take_offer()
	game.enter_room(1, "w")
	await wait_physics_frames(2)
	await _room2_modules()
	assert_eq(game.card.ids(), ["grapple", "infinite_ammo", "crates", "auto_fire"], "the order given")
	assert_true(game.card.combos().is_empty(), "no touching pair snaps yet")
	assert_true(CardCombos.boost_of("auto_fire", "infinite_ammo") != "", "but Auto-fire and Infinite ammo can")
	assert_eq(game.tutorial.step, CardTutorial.SWAP)
	_flush_lines()
	assert_true(CardTutorial.L_SWAP_1 in game.tutorial.said and CardTutorial.L_SWAP_2 in game.tutorial.said, "Blob shows the swap")
	assert_true(game.room_view.door_shut("e"), "the door waits for a snap")
	await wait_physics_frames(3)
	assert_true(game.can_rearrange(), "no enemies in room 2: the chips can move")
	assert_true(game.swap_units(3, 2), "Auto-fire dragged next to Infinite ammo")
	assert_eq(game.card.combos(), [["AUTO FIRE ++", 1, 2]], "AUTO FIRE ++ snaps")
	game.tower.time_shift += 5000   # the snap plays out
	await wait_process_frames(3)
	await wait_physics_frames(2)
	game.tutorial._slot_at -= 5000
	await wait_physics_frames(2)
	_flush_lines()
	var said: Array[String] = game.tutorial.said
	assert_true(CardTutorial.L_SNAP_1 in said and CardTutorial.L_SNAP_2 in said, "the two lines")
	assert_false(game.room_view.door_shut("e"), "then the door opens")


func test_room_3_is_a_fight_then_the_door_into_the_real_run() -> void:
	_profile_on()
	CardProfile.load_profile()
	await _boot(true)
	await _room1()
	await _take_offer()
	game.enter_room(1, "w")
	await wait_physics_frames(2)
	await _room2_modules()
	await wait_physics_frames(3)
	assert_true(game.swap_units(3, 2))
	await wait_physics_frames(2)
	game.tutorial._slot_at -= 5000
	await wait_physics_frames(2)
	game.enter_room(2, "w")
	await wait_physics_frames(4)
	assert_eq(_foes().size(), CardTutorial.FOES.size(), "a few commons")
	assert_true(game.room_view.door_shut("e"), "the way out waits for the fight")
	await _kill_all()
	await wait_physics_frames(3)
	assert_true(game.offer.is_empty(), "no offer in the tutorial")
	assert_false(game.room_view.door_shut("e"), "clean: the way out opens")
	_flush_lines()
	assert_true(CardTutorial.L_EMPTY in game.tutorial.said, "the last line: the real build starts empty")
	# Walking out: the save marked, the next boot the real run.
	var gap := StageRoom.door_gap("e")
	game.player.global_position = Vector2(gap.position.x + Tuning.TILE * 0.8, gap.get_center().y)
	await wait_physics_frames(2)
	assert_true(game.tutorial.done, "the door ends the tutorial")
	assert_false(game.tutorial.skipped)
	assert_eq(game.restarts, 1, "the scene goes again")
	assert_false(CardGame.next_tutorial, "...as the real run")
	assert_true(bool(_read_raw().settings.get("tutorial_done", false)), "the save is marked")
	game.free()
	game = null
	await _boot(false)
	assert_null(game.tutorial)
	assert_eq(game.stage_no, 0)
	assert_eq(game.stage.keys_needed, Tuning.card_key_stage_keys, "the M85 KEY STAGE, STAGE 1")
	assert_false(game.card.has("grapple") or game.card.has("auto_fire"), "the tutorial's modules stay in it")
	for i in game.card.size():
		assert_null(game.card.at(i), "an empty card")


func test_normal_does_not_crowd_the_tutorial_fight() -> void:
	CardGame.next_difficulty = Difficulty.NORMAL
	await _boot(true)
	game.enter_room(2, "w")
	await wait_physics_frames(4)
	assert_eq(_foes().size(), CardTutorial.FOES.size())


func test_holding_enter_skips_and_a_death_replays_the_tutorial() -> void:
	_profile_on()
	CardProfile.load_profile()
	await _boot(true)
	game.restart()   # a death's restart
	assert_true(CardGame.next_tutorial, "a restart in the tutorial plays it again")
	CardGame.next_tutorial = false
	var enter := InputEventKey.new()
	enter.physical_keycode = KEY_ENTER
	enter.keycode = KEY_ENTER
	enter.pressed = true
	Input.parse_input_event(enter)
	await wait_seconds(CardTutorial.HOLD_SKIP + 0.3)
	var up := enter.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	assert_true(game.tutorial.done and game.tutorial.skipped, "held Enter skips")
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
	# PLAY: the tutorial on a new save, the run on an old one.
	await _boot(false)
	game.open_title()
	game._on_title(CardTitle.PLAY)
	assert_null(game.title, "an old save: PLAY closes the screen")
	assert_false(get_tree().paused, "the run goes")
	assert_false(CardGame.next_tutorial)
	_wipe()
	SaveGame.go_inert()
	CardProfile.load_profile()
	game.open_title()
	game._on_title(CardTitle.PLAY)
	assert_true(CardGame.next_tutorial, "a new save: PLAY plays the tutorial first")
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
	# Read back: by the old loader and by the profile.
	SaveGame.go_live(TEST_SAVE)
	assert_eq(SaveGame.last_load, SaveGame.LOADED, "the old loader still loads it")
	assert_eq(int(SaveGame.state().runs), 5)
	assert_eq(Difficulty.saved(), Difficulty.NORMAL)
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
	SaveGame.go_live(TEST_SAVE)
	assert_eq(SaveGame.last_load, SaveGame.LOADED, "the new file is a valid save")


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


func test_an_old_save_loads_and_the_new_key_round_trips() -> void:
	_write_raw(_old_save())
	SaveGame.go_live(TEST_SAVE)
	assert_eq(SaveGame.last_load, SaveGame.LOADED, "an M85 save loads")
	assert_true(bool(Settings.get_value("tutorial_done")), "absent: done")
	Settings.set_value("tutorial_done", false)
	Settings.commit()
	SaveGame.go_live(TEST_SAVE)
	assert_false(bool(Settings.get_value("tutorial_done")), "the old loader keeps the key")
	assert_true(bool(SaveGame.state().settings.reduce_flashing), "and the rest")


# --- the start screen -----------------------------------------------------------------------------

func test_the_start_screen_buttons() -> void:
	var t := CardTitle.new()
	add_child_autofree(t)
	var got: Array[String] = []
	t.chosen.connect(func(id: String) -> void: got.append(id))
	assert_eq(CardTitle.IDS, [CardTitle.PLAY, CardTitle.TUTORIAL, CardTitle.CONTROLS, CardTitle.DIFFICULTY, CardTitle.FEEDBACK, CardTitle.LOG,
			CardTitle.QUIT] as Array[String])   # M87: CONTROLS and OPEN LOG FOLDER; M88: FEEDBACK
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
	assert_eq(got, [CardTitle.TUTORIAL] as Array[String], "Enter takes the selected one")
	t.handle(key.call(KEY_DOWN))
	t.handle(key.call(KEY_DOWN))   # M87: CONTROLS sits between TUTORIAL and DIFFICULTY
	t.handle(key.call(KEY_RIGHT))
	assert_eq(got[-1], "flip", "left / right flips the difficulty")
	t.handle(key.call(KEY_UP))
	t.handle(key.call(KEY_RIGHT))
	assert_eq(got.size(), 2, "...only on its row")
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
