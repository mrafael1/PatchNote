extends GutTest
## M114 (mockup v29): the SETTINGS board (from the start screen and the new pause menu), its keys
## kept by CardProfile in one write, and the key labels read from the player's layout (an AZERTY
## board played through InputSetup.test_layout). Every disk test uses a scratch path.

const TEST_DIR := "user://m114_check"
const TEST_SAVE := "user://m114_check/save.json"
const TEST_LOG := "user://m114_check/runs.jsonl"

var game: CardGame


## AZERTY: the letters that move against QWERTY's physical spots (A <-> Q, W <-> Z, M on ;).
static func azerty(physical: Key) -> Key:
	match physical:
		KEY_Q:
			return KEY_A
		KEY_A:
			return KEY_Q
		KEY_W:
			return KEY_Z
		KEY_Z:
			return KEY_W
		KEY_1:
			return KEY_AMPERSAND
	return physical


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	SaveGame.go_inert()
	Settings.apply()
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
	DirAccess.make_dir_recursive_absolute(TEST_DIR)
	_wipe()


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	InputSetup.test_layout = Callable()
	KitCard.use_key = "E"
	RunState.invincible = false
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_title = false
	CardGame.next_hub = false
	CardGame.force_title = false
	CardGame.title_shown = false
	CardProfile.force = false
	CardProfile.path = SaveGame.DEFAULT_PATH
	CardProfile.loaded = false
	CardProfile.writable = false
	_wipe()
	SaveGame.go_inert()
	Settings.apply()
	Telemetry.log_path = Telemetry.DEFAULT_PATH


func _wipe() -> void:
	for f: String in [TEST_SAVE, TEST_SAVE + ".tmp"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)


func _boot(title := false) -> void:
	CardGame.next_seed = 7
	CardGame.force_title = title
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	return e


func _read_save() -> Dictionary:
	var j := JSON.new()
	assert_eq(j.parse(FileAccess.get_file_as_string(TEST_SAVE)), OK)
	return j.data


# --- the board -----------------------------------------------------------------------------------

func test_the_board_has_three_groups_and_twelve_rows() -> void:
	assert_eq(SettingsBoard.GROUPS.size(), 3)
	assert_eq(SettingsBoard.keys(), ["vol_master", "vol_sfx", "vol_ui", "vol_music", "vol_ambience", "mute_unfocused",
			"window_mode", "window_scale", "vsync", "fps_cap", "shake", "reduce_flashing", "sysop_tips"] as Array[String],
			"M140: MUSIC and AMBIENCE; M146.1: SYSOP TIPS last")
	for key in SettingsBoard.keys():
		assert_true(key in CardProfile.KEYS, "%s is kept in the save" % key)
	assert_false("text_speed" in SettingsBoard.keys(), "the old game's keys stay hidden")
	var b := SettingsBoard.art(0)
	assert_eq(b.img.get_size(), Vector2i(SettingsBoard.W + 3, SettingsBoard.H + 12))
	assert_lte(SettingsBoard.H + 12, StageRoom.art_size().y, "the board fits in the room")
	assert_lt(SettingsBoard.row_y(12) + 13, SettingsBoard.H - 24, "the last row clears the legend")


func test_the_readouts_and_the_defaults() -> void:
	var r: Array = SettingsBoard.rows()
	assert_eq(SettingsBoard.readout(r[0]), "100", "master at 100")
	assert_eq(SettingsBoard.readout(r[3]), "100", "M140: music at 100")
	assert_eq(SettingsBoard.readout(r[5]), "OFF")
	assert_eq(SettingsBoard.readout(r[6]), "BORDERLESS", "M114: absent reads as borderless, the run's boot")
	assert_eq(SettingsBoard.readout(r[7]), "FIT")
	assert_eq(SettingsBoard.readout(r[9]), "NONE")
	assert_false(SettingsBoard.live("window_scale"), "WINDOW SCALE is off outside WINDOWED")
	Settings.set_value("window_scale", 1.5)
	assert_eq(SettingsBoard.readout(r[7]), "X1", "the old game's 1.5 reads as x1")


func test_keys_move_and_change_and_skip_a_dead_row() -> void:
	var b := SettingsBoard.new()
	add_child_autofree(b)
	var seen: Array[String] = []
	b.changed.connect(func(k: String) -> void: seen.append(k))
	b.handle(_key(KEY_LEFT))
	assert_almost_eq(float(Settings.get_value("vol_master")), 0.9, 0.001, "left: a tenth down")
	b.handle(_key(KEY_LEFT))
	b.handle(_key(KEY_D))
	assert_almost_eq(float(Settings.get_value("vol_master")), 0.9, 0.001, "D: a tenth up")
	assert_almost_eq(AudioBuses.volume(&"Master"), 0.9, 0.01, "live on the bus")
	for i in 5:
		b.handle(_key(KEY_DOWN))
	assert_eq(b.sel, 5, "MUTE WHEN UNFOCUSED (M140: under MUSIC and AMBIENCE)")
	b.handle(_key(KEY_ENTER))
	assert_true(bool(Settings.get_value("mute_unfocused")), "Enter flips a switch")
	b.handle(_key(KEY_DOWN))
	assert_eq(b.sel, 6, "WINDOW")
	b.handle(_key(KEY_DOWN))
	assert_eq(b.sel, 8, "WINDOW SCALE is skipped while borderless")
	b.handle(_key(KEY_UP))
	b.handle(_key(KEY_RIGHT))
	assert_eq(int(Settings.get_value("window_mode")), 0, "a choice wraps: BORDERLESS -> WINDOWED")
	b.handle(_key(KEY_DOWN))
	assert_eq(b.sel, 7, "...and WINDOW SCALE is live now")
	b.handle(_key(KEY_RIGHT))
	assert_eq(float(Settings.get_value("window_scale")), 1.0, "FIT -> X1")
	for i in 8:
		b.handle(_key(KEY_UP))
	assert_eq(b.sel, 12, "up wraps to SYSOP TIPS (M146.1)")
	b.handle(_key(KEY_UP))
	assert_eq(b.sel, 11, "REDUCE FLASHING")
	b.handle(_key(KEY_SPACE))
	assert_true(SaveGame.reduce_flashing(), "SaveGame's own key flips too")
	assert_eq(seen, ["vol_master", "vol_master", "vol_master", "mute_unfocused", "window_mode", "window_scale",
			"reduce_flashing"] as Array[String])
	var shut: Array = []
	b.closed.connect(func(k: Array) -> void: shut.append(k))
	b.handle(_key(KEY_ESCAPE))
	assert_eq(shut.size(), 1)
	assert_eq(shut[0], ["vol_master", "mute_unfocused", "window_mode", "window_scale", "reduce_flashing"], "each key once")


func test_the_mouse_sets_a_meter_and_steps_a_choice() -> void:
	var b := SettingsBoard.new()
	add_child_autofree(b)
	var xr := SettingsBoard.GX + SettingsBoard.GW - 9
	var x0 := xr - 24 - 4 - 53
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	b.handle(click, Vector2(x0 + 2 + 3 * 5 + 1, SettingsBoard.row_y(1) + 5))   # SFX's fourth LED
	assert_almost_eq(float(Settings.get_value("vol_sfx")), 0.4, 0.001, "a click on an LED sets the meter")
	assert_eq(b.sel, 1)
	b.handle(click, Vector2(x0 - 2, SettingsBoard.row_y(1) + 5))
	assert_almost_eq(float(Settings.get_value("vol_sfx")), 0.0, 0.001, "left of the first: off")
	b.handle(click, Vector2(xr - 3, SettingsBoard.row_y(9) + 5))   # FPS CAP (M140: row 9)
	assert_eq(int(Settings.get_value("fps_cap")), 30, "the right button: on")
	b.handle(click, Vector2(xr - 11 - 66 - 5, SettingsBoard.row_y(9) + 5))
	assert_eq(int(Settings.get_value("fps_cap")), 0, "the left button: back")
	var hover := InputEventMouseMotion.new()
	b.handle(hover, Vector2(40, SettingsBoard.row_y(10) + 5))
	assert_eq(b.sel, 10, "the mouse hovers a row")
	var shut := []
	b.closed.connect(func(k: Array) -> void: shut.append(k))
	b.handle(click, SettingsBoard.back_rect().get_center())
	assert_eq(shut.size(), 1, "a click on the ESC cap closes")


# --- the save ------------------------------------------------------------------------------------

func test_the_profile_keeps_the_settings_in_one_write() -> void:
	CardProfile.force = true
	CardProfile.path = TEST_SAVE
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify({"schema": SaveGame.SCHEMA, "unlocks": ["kept"],
			"settings": {"reduce_flashing": false, "asked": true, "difficulty": 1}}))
	f.close()
	CardProfile.load_profile()
	var before := CardProfile.writes
	assert_true(CardProfile.store_many({"vol_master": 0.7, "window_mode": 0, "window_scale": 2.0, "reduce_flashing": true,
			"fps_cap": 60}))
	assert_eq(CardProfile.writes, before + 1, "one write")
	var d := _read_save()
	assert_eq(d.unlocks, ["kept"], "the rest of the save as it was")
	assert_almost_eq(float(d.settings.vol_master), 0.7, 0.0001)
	assert_eq(int(d.settings.window_mode), 0)
	assert_eq(float(d.settings.window_scale), 2.0)
	assert_eq(d.settings.reduce_flashing, true)
	assert_eq(int(d.settings.fps_cap), 60)
	assert_eq(d.settings.asked, true, "a key the run does not own stays")
	assert_false(CardProfile.store_many({"vol_master": 3.0}), "out of range: nothing")
	assert_false(CardProfile.store_many({"text_speed": 30}), "not the run's key: nothing")
	assert_eq(CardProfile.writes, before + 1)
	# M145.2: the rest of a batch is kept when one key is not the run's.
	assert_true(CardProfile.store_many({"text_speed": 30, "vsync": false}), "the run's key still written")
	assert_eq(_read_save().settings.vsync, false)
	assert_false(_read_save().settings.has("text_speed"), "the other one dropped")
	assert_eq(CardProfile.writes, before + 2, "one more write")
	# A fresh process reads them back.
	SaveGame.go_inert()
	CardProfile.load_profile()
	assert_almost_eq(float(Settings.get_value("vol_master")), 0.7, 0.0001)
	assert_eq(int(Settings.get_value("window_mode")), 0)
	assert_eq(float(Settings.get_value("window_scale")), 2.0)
	assert_true(SaveGame.reduce_flashing(), "reduce flashing back from the file")


func test_the_profile_writes_nothing_in_tests_unless_forced() -> void:
	assert_false(CardProfile.on())
	assert_false(CardProfile.store_many({"vol_master": 0.5}))
	assert_almost_eq(float(Settings.get_value("vol_master")), 0.5, 0.0001, "kept in memory")


# --- the start screen and the pause menu -----------------------------------------------------------

func test_settings_opens_from_the_start_screen() -> void:
	await _boot(true)
	assert_eq(CardTitle.IDS[1], CardTitle.SETTINGS, "SETTINGS second (M122: TUTORIAL left the title)")
	assert_false(CardTitle.DIFFICULTY in CardTitle.IDS, "the pick shows Easy only")
	game.title.take(CardTitle.IDS.find(CardTitle.SETTINGS))
	assert_not_null(game.setmenu, "M141: the settings menu opens (VIDEO & SOUND, CONTROLS, BACK)")
	game._unhandled_input(_key(KEY_ENTER))   # VIDEO & SOUND, lit first
	assert_not_null(game.settings, "the board opens")
	assert_true(is_instance_valid(game.title), "the start screen waits under it")
	game._unhandled_input(_key(KEY_LEFT))
	assert_almost_eq(float(Settings.get_value("vol_master")), 0.9, 0.001, "the board has the keys")
	assert_eq(game.title.sel, CardTitle.IDS.find(CardTitle.SETTINGS), "the title did not move")
	game._unhandled_input(_key(KEY_ESCAPE))
	assert_null(game.settings, "Esc closes it")
	assert_not_null(game.setmenu, "back on the settings menu")
	game._unhandled_input(_key(KEY_ESCAPE))
	await wait_physics_frames(1)
	assert_false(is_instance_valid(game.setmenu), "Esc: BACK")
	assert_true(is_instance_valid(game.title) and get_tree().paused, "back on the start screen")


func test_esc_opens_the_pause_menu() -> void:
	await _boot()
	var esc := InputEventAction.new()
	esc.action = &"pause"
	esc.pressed = true
	game._unhandled_input(esc)
	assert_not_null(game.menu, "Esc: the pause menu")
	assert_eq(game.menu.ids, CardTitle.PAUSE_IDS)
	assert_eq(CardTitle.caption(CardTitle.TO_TITLE, 0), "QUIT TO HUB")
	assert_true(get_tree().paused)
	assert_false(game._end.visible, "the old PAUSED plate is gone")
	assert_lte(game.menu.plate_h(), StageRoom.art_size().y)
	game.menu.take(CardTitle.PAUSE_IDS.find(CardTitle.SETTINGS))
	assert_not_null(game.settings, "SETTINGS from the pause")
	game._unhandled_input(_key(KEY_ESCAPE))
	assert_null(game.settings)
	assert_not_null(game.menu, "Esc on the board: back to the pause menu")
	game._unhandled_input(_key(KEY_ESCAPE))
	assert_null(game.menu, "Esc on the menu: the run goes on")
	assert_false(get_tree().paused)
	game.open_menu()
	game.menu.take(CardTitle.PAUSE_IDS.find(CardTitle.CONTROLS))
	assert_not_null(game.controls, "CONTROLS from the pause")
	game.close_controls()
	var restarts := game.restarts
	game.menu.take(CardTitle.PAUSE_IDS.find(CardTitle.TO_TITLE))
	assert_null(game.menu)
	assert_true(CardGame.next_title, "QUIT TO HUB: the start screen next")
	assert_true(CardGame.next_hub, "M123: zoomed in, on the hub")
	assert_eq(game.restarts, restarts + 1)


func test_the_volume_keys_are_the_master_setting() -> void:
	await _boot()
	var minus := _key(KEY_MINUS)
	minus.unicode = 45
	game._unhandled_input(minus)
	assert_almost_eq(float(Settings.get_value("vol_master")), 0.9, 0.001, "- turns MASTER VOLUME")


# --- the key labels --------------------------------------------------------------------------------

func test_module_keys_read_the_layout() -> void:
	assert_eq(InputSetup.physical_cap(KEY_SPACE), "SPACE")
	assert_eq(InputSetup.physical_cap(KEY_Q), "Q", "headless: the spot's own name")
	InputSetup.test_layout = azerty
	assert_eq(InputSetup.physical_cap(KEY_Q), "A", "AZERTY: the A key sits on Q's spot")
	assert_eq(InputSetup.physical_cap(KEY_1), "1", "the number row keeps its digit")
	assert_eq(InputSetup.cap(&"weapon_prev", "Q"), "A")
	await _boot()
	game.card.slot_in("transform", 0, 1)
	game.card.slot_in("booster", 1, 1)
	assert_eq(game.module_key_label("transform"), "SPACE")
	assert_eq(game.module_key_label("booster"), "A", "the second keyed module: A on AZERTY")
	assert_eq(KitCard.use_key, "E", "the interact cap: E on both")


func test_blobs_lines_name_the_players_keys() -> void:
	await _boot()   # the run makes `interact`
	assert_eq(InputSetup.expand_caps(CardTutorial.L_CHIP), "A MODULE! WALK TO IT, PRESS E.")   # M146: L_GRAPPLE's text
	assert_eq(InputSetup.expand_caps(CardTutorial.L_DASH), "A FIREWALL. DASH THROUGH IT: SHIFT. MID-DASH, NOTHING HITS YOU.")
	for line: String in [CardTutorial.L_DASH, CardTutorial.L_CHIP, CardTutorial.L_RELOAD, CardTutorial.L_TAB]:
		assert_false(InputSetup.expand_caps(line).contains("{"), "no token left")
	InputSetup.test_layout = func(p: Key) -> Key: return KEY_R if p == KEY_E else p
	assert_eq(InputSetup.expand_caps(CardTutorial.L_CHIP), "A MODULE! WALK TO IT, PRESS R.", "a layout with another letter there")


# --- M114.1: the veil and the boards ---------------------------------------------------------------

func test_a_veil_dims_under_the_menu_on_top() -> void:
	await _boot()
	game._process(0.016)
	assert_false(game._dim.visible, "no menu: no veil")
	game.open_menu()
	game._process(0.016)
	assert_true(game._dim.visible, "the pause menu: the veil")
	assert_eq(game._dim.z_index, game.menu.z_index - 1, "just under it")
	game.open_settings()
	game._process(0.016)
	assert_eq(game._dim.z_index, game.settings.z_index - 1, "the board on top: the veil under it, over the menu")
	game.close_settings()
	game.close_menu()
	game._process(0.016)
	assert_false(game._dim.visible, "all closed: gone")


func test_the_pause_menu_and_the_controls_are_boards() -> void:
	var t := CardTitle.pause_menu()
	add_child_autofree(t)
	assert_true(t.board)
	assert_eq(t.plate_w(), CardTitle.BOARD_W)
	assert_lte(t.plate_h() + 3, StageRoom.art_size().y, "the board fits in the room")
	assert_eq(CardTitle.art_board(0, CardTitle.PAUSE_IDS, "PAUSED").img.get_size(),
			Vector2i(CardTitle.BOARD_W + 3, CardTitle.board_h(4) + 12))
	var got: Array[String] = []
	t.chosen.connect(func(id: String) -> void: got.append(id))
	var move := InputEventMouseMotion.new()
	t.handle(move, CardTitle.board_rect(3).get_center())
	assert_eq(t.sel, 3, "the board's buttons hover")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	t.handle(click, CardTitle.board_rect(1).get_center())
	assert_eq(got, [CardTitle.SETTINGS] as Array[String], "and take")
	var plain := CardTitle.new()
	assert_false(plain.board, "the start screen stays a plum plate")
	plain.free()
	assert_eq(ControlsCard.art().img.get_size(), Vector2i(ControlsCard.W + 3, ControlsCard.H + 12))
	assert_lt(ControlsCard.keys_right(), ControlsCard.W - ControlsCard.GX - 4, "every row's keys fit in the INPUT box")
	assert_lte(ControlsCard.H + 12, StageRoom.art_size().y)
	assert_lt(ControlsCard.ROW_Y + ControlsCard.rows().size() * ControlsCard.ROW_STEP, ControlsCard.H - 24, "the rows clear the legend")
