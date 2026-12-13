extends GutTest
## M117.5 (owner: "title screen computer bg should show the current OS (hub), it'll help for the
## transition"): the title's screen shows the hub's desktop (a still CardHub, TitleDesk.desktop),
## laid where PLAY's hub goes on the glass, so the push only takes the menu away; the hub picks the
## desktop up (the clock, the chosen icon, the robot) and SHUT DOWN hands it back.
## Every disk test uses a scratch path.

const TEST_DIR := "user://m117_5_check"
const TEST_LOG := "user://m117_5_check/runs.jsonl"
const TEST_CARD_LOG := "user://m117_5_check/card_runs.jsonl"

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
	DirAccess.make_dir_recursive_absolute(TEST_DIR)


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
	CardGame.force_title = false
	CardGame.title_shown = false
	SaveGame.go_inert()
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	Telemetry.card_log_path = Telemetry.CARD_PATH


func after_all() -> void:
	for id: String in CardModules.DEFS:
		var path := String(CardModules.DEFS[id]["script"])
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			ResourceLoader.load_threaded_get(path)


func test_the_screen_shows_the_hubs_desktop_at_any_frame() -> void:
	for fr: Vector2i in [Vector2i(534, 300), Vector2i(640, 360)]:
		var d := TitleDesk.new()
		d.frame = fr
		add_child_autofree(d)
		var h := d.desktop
		assert_not_null(h, "a desktop on the screen at %s" % fr)
		assert_true(h is CardHub and h.get_parent() == d, "the hub's own desktop, a child of the desk")
		assert_false(h.live, "still: no input, no line")
		assert_eq(h.line, "")
		assert_true(h.show_behind_parent, "under the veil and the menu")
		assert_eq(h.frame, fr)
		# Its frame sits inside the glass, centred, CAM_W scene px across.
		var screen := Rect2(Vector2(KitDesk.screen_at(fr)), Vector2(KitDesk.SW, KitDesk.SH))
		var on := h.transform * Rect2(Vector2.ZERO, Vector2(fr))
		assert_almost_eq(on.size.x, TitleDesk.CAM_W, 0.01)
		assert_almost_eq(on.get_center().distance_to(screen.get_center()), 0.0, 0.01, "centred on the glass")
		# Its wall colour reaches the glass's edges exactly.
		var g := h.transform * h.glass
		assert_almost_eq(g.position.distance_to(screen.position), 0.0, 0.01)
		assert_almost_eq(g.size.distance_to(screen.size), 0.0, 0.01)
		# The robot already stands by RUN.
		assert_almost_eq(Vector2(h.bot.x, h.bot.y).distance_to(h.stand(CardHub.HOME)), 0.0, 0.01)


func test_quit_turns_the_desktop_off_and_calm_reaches_it() -> void:
	var d := TitleDesk.new()
	add_child_autofree(d)
	d.calm = true
	d.version = "BUILD X"
	d.step(0.0)
	assert_true(d.desktop.visible)
	assert_true(d.desktop.calm, "reduce_flashing: the rot and the pip stop blinking")
	assert_eq(d.desktop.version, "BUILD X", "the build on its menu bar, as the hub's")
	d.mode = "off"
	d.step(0.0)
	assert_false(d.desktop.visible, "QUIT: the picture squashes, no desktop under it")


func test_play_lands_the_hub_on_the_titles_desktop() -> void:
	await get_tree().process_frame
	CardGame.force_title = true
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	var title := game.title
	var desk := title.scene.desktop
	assert_not_null(desk)
	await wait_frames(10)
	title.take(0)
	var h := game.hub
	assert_not_null(h)
	# The hub picks the desktop up where it is: one picture.
	assert_eq(h.t, desk.t, "the bugs circle on the same clock")
	assert_eq(h.sel, desk.sel)
	assert_eq(Vector2(h.bot.x, h.bot.y), Vector2(desk.bot.x, desk.bot.y), "the robot where it stood")
	# Every folder, the menu bar and the taskbar land on the title's: the same screen px, all the way in.
	for z: float in [0.0, 0.5, 0.9, 1.0]:
		title.scene.mode = "play"
		title.scene.mode_t = z * CardTitle.ZOOM_TIME
		title.scene._camera()
		h._follow()
		var a := h.get_global_transform()
		var b := desk.get_global_transform()
		for i in CardHub.ICONS.size():
			var p := h.icon_rect(i).position
			assert_almost_eq((a * p).distance_to(b * p), 0.0, 0.01, "icon %d at push %.1f" % [i, z])
		var corner := Vector2(h.frame)
		assert_almost_eq((a * corner).distance_to(b * corner), 0.0, 0.01, "the frame's corner at push %.1f" % z)


func test_shut_down_hands_the_hub_back_to_the_desktop() -> void:
	await get_tree().process_frame
	CardGame.force_title = true
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	var title := game.title
	title.zoomed = true   # as after PLAY's push
	game._on_title(CardTitle.PLAY)
	var h := game.hub
	h.set_sel(5)   # SHUT DOWN on the tray
	h.bot.x = 470.0
	h.bot.y = 276.0
	h.t = 12.5
	game._on_hub(CardHub.QUIT)
	var desk := title.scene.desktop
	assert_eq(desk.sel, 5, "the tray still lit under the hub going out")
	assert_eq(Vector2(desk.bot.x, desk.bot.y), Vector2(470, 276), "the robot where the hub left it")
	assert_eq(desk.t, 12.5)
	title._process(CardTitle.ZOOM_TIME + 0.1)
	assert_eq(title.scene.mode, "menu")
	assert_eq(desk.sel, CardHub.HOME, "back on the menu: RUN is chosen again, the robot walks home")
