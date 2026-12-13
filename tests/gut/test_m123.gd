extends GutTest
## M123 (mockup v34b): the hub, SYSOP's desktop, between the title's PLAY and the run. Folders and
## tray buttons hit at any frame; arrows move by direction; the robot goes into RUN and TUTORIAL
## (bars, then `chosen`), into the DEBUG ROOM (move, shoot the dummy, Esc out); UPGRADES is not
## installed; SETTINGS opens the board over it; SHUT DOWN pulls the title's camera back out.
## Every disk test uses a scratch path.

const TEST_DIR := "user://m123_check"
const TEST_LOG := "user://m123_check/runs.jsonl"
const TEST_CARD_LOG := "user://m123_check/card_runs.jsonl"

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
	CardGame.next_tutorial = false
	SaveGame.go_inert()
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	Telemetry.card_log_path = Telemetry.CARD_PATH


## CardModules.warm() loads on threads at a boot; let it finish before the process quits.
func after_all() -> void:
	for id: String in CardModules.DEFS:
		var path := String(CardModules.DEFS[id]["script"])
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			ResourceLoader.load_threaded_get(path)


func _hub(frame := Vector2i(534, 300)) -> CardHub:
	var h := CardHub.new()
	h.frame = frame
	add_child_autofree(h)
	return h


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	return e


func _click() -> InputEventMouseButton:
	var c := InputEventMouseButton.new()
	c.button_index = MOUSE_BUTTON_LEFT
	c.pressed = true
	return c


func _idx(id: String) -> int:
	for i in CardHub.ICONS.size():
		if CardHub.ICONS[i].id == id:
			return i
	return -1


func test_every_icon_is_on_screen_and_answers_the_mouse() -> void:
	for fr: Vector2i in [Vector2i(534, 300), Vector2i(640, 360)]:
		var h := _hub(fr)
		for i in CardHub.ICONS.size():
			var r := h.icon_rect(i)
			assert_true(Rect2(Vector2.ZERO, Vector2(fr)).encloses(r), "%s on screen at %s" % [CardHub.ICONS[i].id, fr])
			assert_eq(h.icon_at(r.get_center()), i)
		var quit := h.icon_rect(_idx(CardHub.QUIT))
		assert_gt(quit.position.y, fr.y - 23, "the tray sits in the taskbar at %s" % fr)
		assert_eq(h.icon_at(Vector2(fr.x / 2.0, 6)), -1, "the menu bar is no folder")
	assert_gt(KitHub.folder("red", false, "run").count(), 800)
	assert_gt(KitHub.folder("cyan", true, "debug").count(), 800)
	assert_gt(KitHub.tool(true, true).count(), 200)
	var wp := KitHub.wallpaper(Vector2i(640, 360), Vector2i(53, 30))
	assert_eq(wp.count(), 640 * 360, "the wallpaper fills the frame")


func test_arrows_move_by_direction_and_sysop_says_what_it_is() -> void:
	var h := _hub()
	assert_eq(String(CardHub.ICONS[h.sel].id), CardHub.RUN, "RUN first")
	assert_true(h.line.begins_with("RUN 1-7:"))
	h.handle(_key(KEY_LEFT))
	assert_eq(String(CardHub.ICONS[h.sel].id), CardHub.RUN_QUICK, "M120.1: RUN 1-4 left of RUN 1-7")
	h.handle(_key(KEY_LEFT))
	assert_eq(String(CardHub.ICONS[h.sel].id), CardHub.UPGRADES, "left of the drives")
	h.handle(_key(KEY_UP))
	assert_eq(String(CardHub.ICONS[h.sel].id), CardHub.TUTORIAL)
	assert_true(h.line.begins_with("TUTORIAL:"), "SYSOP says what it is")
	assert_eq(h.talk, CardHub.TALK_TIME, "and talks")
	var motion := InputEventMouseMotion.new()
	h.handle(motion, h.icon_rect(_idx(CardHub.DEBUG)).get_center())
	assert_eq(String(CardHub.ICONS[h.sel].id), CardHub.DEBUG, "the mouse hovers")
	h.tutorial_due = true
	assert_true(h._line_of(CardHub.RUN).contains("TUTORIAL GOES FIRST"), "a new save is told")


func test_run_sends_the_unit_in_then_chosen() -> void:
	var h := _hub()
	var got: Array[String] = []
	h.chosen.connect(func(id: String) -> void: got.append(id))
	h.handle(_key(KEY_ENTER))
	assert_eq(h.mode, "enter", "the robot walks in")
	for k in 600:
		h.step(1.0 / 60.0)
		if not got.is_empty():
			break
	assert_eq(got, [CardHub.RUN] as Array[String], "deployed once")
	assert_true(h.bot.hidden, "the robot is inside")
	for k in 60:
		h.step(1.0 / 60.0)
	assert_eq(got.size(), 1, "only once")
	h.handle(_key(KEY_ENTER))
	assert_eq(h.mode, "deploy", "keys do nothing while deploying")


func test_upgrades_is_not_installed_settings_and_shut_down_go_to_the_host() -> void:
	var h := _hub()
	var got: Array[String] = []
	h.chosen.connect(func(id: String) -> void: got.append(id))
	h.set_sel(_idx(CardHub.UPGRADES))
	h.confirm()
	assert_eq(h.mode, "desk")
	assert_true(h.line.contains("NOT INSTALLED"))
	h.handle(_click(), h.icon_rect(_idx(CardHub.SETTINGS)).get_center())
	h.handle(_click(), h.icon_rect(_idx(CardHub.QUIT)).get_center())
	assert_eq(got, [CardHub.SETTINGS, CardHub.QUIT] as Array[String])


func test_the_debug_room_moves_shoots_and_lets_you_out() -> void:
	var h := _hub()
	var got: Array[String] = []
	h.chosen.connect(func(id: String) -> void: got.append(id))
	h.set_sel(_idx(CardHub.DEBUG))
	h.confirm()
	for k in 600:
		h.step(1.0 / 60.0)
		if h.mode == "debug":
			break
	assert_eq(h.mode, "debug", "the window opens")
	assert_true(h.line.contains("ESC LEAVE"))
	var x0 := float(h.dbg.x)
	for k in 30:
		h.debug_move(Vector2.RIGHT, 1.0 / 60.0)
	assert_gt(float(h.dbg.x), x0 + 10.0, "it walks")
	for k in 600:
		h.debug_move(Vector2.UP, 1.0 / 60.0)
	assert_true(CardHub.walkable(h.dbg.x, h.dbg.y), "the walls hold")
	h.dbg.x = 60.0
	h.dbg.y = 120.0
	assert_true(CardHub.walkable(h.dbg.x, h.dbg.y))
	h.shoot(h.debug_room_at() + KitHub.DUMMY)
	assert_eq(Vector2(h.shots[0].x, h.shots[0].y), h.gun_tip(), "born at the gun's tip")
	assert_gt(h.debug_win().size.x * h.debug_win().size.y, 534 * 300 * 0.4, "about half the screen")
	for q: Array in KitHub.DEBUG_BLOCKS:
		assert_false(CardHub.walkable(q[0] * 16 + 8, q[1] * 16 + 8), "off the blocks")
	for k in 120:
		h.step(1.0 / 60.0)
		if float(h.dbg.hit) > 0.0:
			break
	assert_gt(float(h.dbg.hit), 0.0, "the dummy is hit")
	h.handle(_key(KEY_ESCAPE))
	assert_eq(h.mode, "desk", "Esc leaves")
	assert_false(h.bot.hidden)
	assert_eq(got.size(), 0, "the debug room starts nothing")


func test_no_rng_the_desktop_is_the_same_every_time() -> void:
	var a := _hub()
	var b := _hub()
	assert_eq(str(a.bugs), str(b.bugs))
	assert_eq(a.rot, b.rot)


func test_the_hub_in_the_run() -> void:
	await get_tree().process_frame
	CardGame.force_title = true
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	game.title.zoomed = true   # as after PLAY's push
	game._on_title(CardTitle.PLAY)
	assert_not_null(game.hub)
	assert_eq(game.hub.frame, game.art)
	assert_eq(game.top_menu(), game.hub, "the hub is the menu on top")
	# SETTINGS opens the board over it.
	game._on_hub(CardHub.SETTINGS)
	assert_true(is_instance_valid(game.settings))
	assert_true(is_instance_valid(game.hub), "the hub waits under it")
	game.close_settings()
	# SHUT DOWN: back out of the screen to the title's menu.
	game._on_hub(CardHub.QUIT)
	assert_null(game.hub)
	assert_gte(game.title.back, 0.0, "the camera pulls back")
	assert_true(game.title.handle(_key(KEY_DOWN)))
	assert_eq(game.title.sel, 0, "locked while it pulls back")
	game.title._process(CardTitle.ZOOM_TIME + 0.1)
	game.title.handle(_key(KEY_DOWN))
	assert_eq(game.title.sel, 1, "the menu is live again")
	# PLAY again, then RUN on an old save: the run goes, the hub fades off it.
	game.title.zoomed = true
	game._on_title(CardTitle.PLAY)
	var h := game.hub
	game._on_hub(CardHub.RUN)
	assert_null(game.hub)
	assert_null(game.title, "the title goes at once")
	assert_false(get_tree().paused, "the run goes")
	assert_true(is_instance_valid(h), "the hub fades off it")
	await wait_frames(40)
	assert_false(is_instance_valid(h), "gone")


func test_the_push_ends_exactly_on_the_hub_and_shut_down_rides_it_out() -> void:
	await get_tree().process_frame
	CardGame.force_title = true
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	var title := game.title
	title.take(0)
	var h := game.hub
	assert_not_null(h)
	assert_true(h.handle(_key(KEY_ENTER)), "on the glass: keys swallowed")
	assert_eq(h.mode, "desk", "and nothing taken")
	# The camera all the way in: the hub's frame is the frame (before it lands, by the math alone).
	title.scene.mode = "play"
	title.scene.mode_t = CardTitle.ZOOM_TIME
	title.scene._camera()
	h._follow()
	assert_almost_eq(h.transform.get_scale().x, 1.0, 0.001)
	assert_almost_eq(h.transform.origin.length(), 0.0, 0.01, "the push ends exactly on the hub")
	assert_eq(h.modulate.a, 1.0)
	title._process(CardTitle.ZOOM_TIME + 0.1)
	assert_true(h.live)
	# SHUT DOWN: the hub rides the glass back out and goes once the menu is back.
	game._on_hub(CardHub.QUIT)
	assert_null(game.hub)
	assert_true(is_instance_valid(h) and h.leaving)
	assert_false(h.live)
	for i in 4:
		title._process(CardTitle.ZOOM_TIME / 4.0 + 0.01)
		h._follow()
	assert_false(is_instance_valid(h) and not h.is_queued_for_deletion(), "gone")


func test_quit_from_the_run_boots_onto_the_hub() -> void:
	await get_tree().process_frame
	CardGame.force_title = true
	CardGame.next_hub = true
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	assert_false(CardGame.next_hub, "spent by the boot")
	assert_not_null(game.hub, "straight onto the hub")
	assert_true(game.hub.live)
	assert_eq(game.hub.modulate.a, 1.0, "no fade: it is the screen")
	assert_true(game.title.zoomed, "the title zoomed in under it")
	assert_true(get_tree().paused, "the run waits")
