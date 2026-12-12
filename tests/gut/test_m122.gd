extends GutTest
## M122 (mockup v31): the start screen is a computer on a desk (KitDesk) filling the frame, its menu
## on the screen: PLAY, SETTINGS, FEEDBACK, QUIT. The rows are hit on the screen at any art frame;
## QUIT powers the screen off first (skippable; instant under reduce_flashing); the room's bugs stay
## on the glass; OPEN LOG FOLDER moved into the feedback panel. Every disk test uses a scratch path.

const TEST_DIR := "user://m122_check"
const TEST_CARD_LOG := "user://m122_check/card_runs.jsonl"
const TEST_LOG := "user://m122_check/runs.jsonl"

var game: CardGame
var opened: Array[String] = []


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
	opened.clear()
	CardRunLog.opener = func(p: String) -> void: opened.append(p)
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
	CardRunLog.opener = Callable()
	SaveGame.go_inert()
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	Telemetry.card_log_path = Telemetry.CARD_PATH


## CardModules.warm() loads the module scripts on threads at a boot; a process that quits while they
## load logs preload errors (this file's boots come last and are short). Wait for them.
func after_all() -> void:
	for id: String in CardModules.DEFS:
		var path := String(CardModules.DEFS[id]["script"])
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			ResourceLoader.load_threaded_get(path)


func _row_at(frame: Vector2i, i: int) -> Vector2:
	return Vector2(KitDesk.screen_at(frame)) + Rect2(KitDesk.plate_rect(i)).get_center()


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


func test_four_rows_on_the_screen_at_any_frame() -> void:
	assert_eq(CardTitle.IDS, [CardTitle.PLAY, CardTitle.SETTINGS, CardTitle.FEEDBACK, CardTitle.QUIT] as Array[String])
	for fr: Vector2i in [Vector2i(534, 300), Vector2i(640, 360), Vector2i(600, 338)]:
		var t := CardTitle.desk_screen(fr, "BUILD X")
		for i in t.ids.size():
			assert_eq(t.button_under(_row_at(fr, i)), i, "row %d at %s" % [i, fr])
		assert_eq(t.button_under(Vector2(4, 4)), -1, "the wall is no button")
		t.free()
	assert_eq(KitDesk.offset(Vector2i(640, 360)), Vector2i(53, 60), "centred on the desk, on the frame's foot")
	var s := KitDesk.screen_at(Vector2i(534, 300))
	var last := Rect2i(s + KitDesk.plate_rect(3).position, KitDesk.PLATE)
	assert_true(Rect2i(s, Vector2i(KitDesk.SW, KitDesk.SH)).encloses(last), "QUIT sits on the glass")


func test_the_desk_draws_opaque_at_every_frame() -> void:
	for fr: Vector2i in [Vector2i(534, 300), Vector2i(640, 360)]:
		var o := KitDesk.offset(fr)
		var wall := KitDesk.wall_bg(fr)
		assert_eq(wall.w, fr.x + KitDesk.WM * 2, "the wall's parallax spare at %s" % fr)
		assert_eq(wall.count(), wall.w * wall.h, "the wall has no hole at %s" % fr)
		assert_gte(wall.h - KitDesk.WT, o.y + KitDesk.DESK, "it reaches the desk")
		var mid := KitDesk.mid(fr)
		assert_eq(Vector2i(mid.w, mid.h), fr)
		for y in range(o.y + KitDesk.DESK, fr.y):
			for x in [0, fr.x / 2, fr.x - 1]:
				assert_eq(mid.at(x, y).a, 1.0, "the desk is solid to the frame's edges at %s" % fr)
	assert_eq(KitDesk.room().count(), KitDesk.SW * KitDesk.SH, "the screen's room fills it")
	assert_gt(KitDesk.menu(0, ["PLAY", "SETTINGS", "FEEDBACK", "QUIT"], "BUILD X", CardTitle.FOOT).count(), 4000)
	for b: KitBuf in [KitDesk.wall_objs(), KitDesk.poster(), KitDesk.props(), KitDesk.mug(), KitDesk.glass(), KitDesk.desk_bug("spy", 0, true)]:
		assert_gt(b.count(), 50)


func test_the_night_light_falls_off_from_the_screen() -> void:
	assert_eq(KitDesk.band(267, 120), 0, "under the screen: lit")
	assert_eq(KitDesk.band(267 - 190, 120), 1, "the side: half")
	assert_eq(KitDesk.band(0, 299), 2, "the far corner: dark")
	var c := KitArt.c("bone", 3)
	assert_gt(KitDesk.shade(c, 1).get_luminance(), KitDesk.shade(c, 2).get_luminance())


func test_the_bugs_wander_round_the_blocks_on_the_glass() -> void:
	var d := TitleDesk.new()
	add_child_autofree(d)
	var start: Array = []
	for a: Dictionary in d.actors:
		start.append(Vector2(a.x, a.y))
	for k in 1200:
		d.step(1.0 / 30.0)
		for a: Dictionary in d.actors:
			var p := Vector2(a.x, a.y)
			assert_true(Rect2(20, 30, KitDesk.SW - 40, KitDesk.SH - 20).has_point(p), "%s on the glass" % a.name)
			for b: Rect2 in KitDesk.BLOCKS:
				assert_false(b.grow(-1).has_point(p), "%s keeps off the blocks" % a.name)
	for i in d.actors.size():
		var a: Dictionary = d.actors[i]
		assert_gt(Vector2(a.x, a.y).distance_to(start[i]), 4.0, "%s walked" % a.name)


func test_the_desk_answers_the_mouse_and_the_keys() -> void:
	var d := TitleDesk.new()
	add_child_autofree(d)
	d.set_mouse(Vector2(534, 150))
	for k in 60:
		d.step(1.0 / 30.0)
	assert_eq(d._wall_shift(), Vector2(3, 0), "the wall slides 3 px with the mouse")
	assert_eq(d._desk_shift(), Vector2(-2, 0), "the desk things 2 px the other way")
	d.mode = "play"
	for k in 60:
		d.step(1.0 / 30.0)
	assert_eq(d._wall_shift(), Vector2.ZERO, "no parallax off the menu")
	d.mode = "menu"
	d.press(KEY_Q)
	assert_true(d.pressed.has("1_1"), "Q pushes its own desk key")
	d.press(KEY_SPACE)
	assert_true(d.pressed.has("space"))
	d.press(KEY_UP)
	assert_true(d.pressed.has("p_3_1"), "the arrows on the pad")
	d.press(KEY_F7)
	assert_eq(d.pressed.size(), 4, "a key the desk lacks pushes some key")
	for k in 10:
		d.step(1.0 / 30.0)
	assert_eq(d.pressed.size(), 0, "they come back up")
	var o := Vector2(KitDesk.offset(d.frame))
	assert_true(d.click(o + Vector2(KitDesk.MUG) + Vector2(10, 10)))
	assert_gt(d.mug_shake, 0.0, "the mug rattles")
	assert_true(d.click(o + Vector2(KitDesk.POSTER) + Vector2(10, 50)))
	assert_ne(d.poster_va, 0.0, "the poster swings")
	assert_true(d.click(o + Vector2(KitDesk.BEETLE) + Vector2(6, 6)))
	assert_gt(float(d.hop["beetle"]), 0.0, "the beetle hops")
	assert_false(d.click(o + Vector2(300, 100)), "the screen is no prop")


func test_play_moves_the_camera_into_the_screen() -> void:
	var d := TitleDesk.new()
	add_child_autofree(d)
	d.step(0.0)
	assert_eq(d.scale, Vector2.ONE)
	d.mode = "play"
	d.mode_t = d.play_time
	d.step(0.0)
	var f := Vector2(d.frame)
	assert_almost_eq(d.scale.x, f.x / 252.0, 0.001, "252 px fill the frame")
	var c := Vector2(KitDesk.screen_at(d.frame)) + Vector2(KitDesk.SW, KitDesk.SH) / 2.0
	assert_almost_eq((d.position + c * d.scale.x).distance_to(f / 2.0), 0.0, 0.01, "the screen's centre in the middle")


func test_quit_powers_the_screen_off_then_quits() -> void:
	var t := CardTitle.desk_screen(Vector2i(534, 300))
	add_child_autofree(t)
	var got: Array[String] = []
	t.chosen.connect(func(id: String) -> void: got.append(id))
	t.take(t.ids.find(CardTitle.QUIT))
	assert_eq(got.size(), 0, "not yet: the screen powers off")
	assert_gte(t.off, 0.0)
	t.take(0)
	assert_eq(got.size(), 0, "nothing else is taken meanwhile")
	t._process(CardTitle.OFF_TIME * 0.5)
	assert_eq(got.size(), 0)
	t._process(CardTitle.OFF_TIME)
	assert_eq(got, [CardTitle.QUIT] as Array[String], "dark: QUIT goes to the host")
	# A key skips it.
	t.take(t.ids.find(CardTitle.QUIT))
	assert_true(t.handle(_key(KEY_SPACE)))
	assert_eq(got.size(), 2, "skipped")
	assert_lt(t.off, 0.0)
	# Under reduce_flashing: at once.
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	t.take(t.ids.find(CardTitle.QUIT))
	assert_eq(got.size(), 3, "instant")
	# The pause menu's plate never powers anything off.
	var m := CardTitle.pause_menu()
	add_child_autofree(m)
	assert_false(m.desk)


func test_the_title_fills_the_frame_in_the_run() -> void:
	await get_tree().process_frame
	CardGame.force_title = true
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	assert_not_null(game.title)
	assert_true(game.title.desk, "the computer on a desk")
	assert_eq(game.title.frame, game.art)
	assert_eq(game.title.position, Vector2.ZERO)
	assert_eq(game.title.version, "BUILD " + CardGame.BUILD)
	# A click on SETTINGS (the title's own px) opens the board.
	game.title.handle(_click(), _row_at(game.art, 1))
	assert_true(is_instance_valid(game.settings), "SETTINGS from the screen")


func test_open_log_folder_is_in_the_feedback_panel() -> void:
	var p := FeedbackPanel.new()
	add_child_autofree(p)
	var logs := [0]
	var done := [0]
	p.log_folder.connect(func() -> void: logs[0] += 1)
	p.done.connect(func(_a: Dictionary, _s: bool) -> void: done[0] += 1)
	var row := FeedbackPanel.ROWS.find("send")
	for i in 3:
		var r := FeedbackPanel.option_rect(row, i)
		assert_true(Rect2(0, 0, FeedbackPanel.W, FeedbackPanel.H).encloses(r), "button %d on the plate" % i)
		assert_gte(r.size.x, KitArt.text_width(String(FeedbackPanel.OPTIONS[row][i]), true) + 4, "its caption fits")
	p.handle(_click(), FeedbackPanel.option_rect(row, 2).get_center())
	assert_eq(logs[0], 1, "LOG FOLDER")
	assert_eq(done[0], 0, "the panel stays")
	assert_false(p.finished)
	# In the run: the folder opens.
	CardGame.force_title = true
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	game.title.take(game.title.ids.find(CardTitle.FEEDBACK))
	assert_not_null(game.feedback)
	game.feedback.log_folder.emit()
	assert_eq(opened.size(), 1, "opened once")
	assert_true(is_instance_valid(game.feedback), "still up")


func test_play_pushes_into_the_screen_then_the_hub_opens() -> void:
	var t := CardTitle.desk_screen(Vector2i(534, 300))
	add_child_autofree(t)
	var got: Array[String] = []
	t.chosen.connect(func(id: String) -> void: got.append(id))
	t.take(0)
	assert_eq(got.size(), 0, "PLAY: the push first")
	assert_gte(t.zoom, 0.0)
	assert_true(t.handle(_key(KEY_DOWN)), "the menu is locked")
	assert_eq(t.sel, 0, "nothing moved")
	t.take(t.ids.find(CardTitle.QUIT))
	assert_lt(t.off, 0.0, "QUIT is locked out too")
	t._process(CardTitle.ZOOM_TIME * 0.5)
	assert_eq(got.size(), 0)
	t._process(CardTitle.ZOOM_TIME)
	assert_eq(got, [CardTitle.PLAY] as Array[String], "in: PLAY goes to the host")
	assert_true(t.zoomed, "the picture stays in")
	t.take(0)
	assert_eq(got.size(), 1, "once")
	# In the run (M123): the push lands on the hub, over the zoomed title.
	CardGame.force_title = true
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	var shown := game.title
	shown.take(0)
	assert_true(get_tree().paused, "the run waits during the push")
	assert_not_null(game.hub, "M123: the hub goes on the screen as the push starts")
	assert_false(game.hub.live)
	await wait_frames(int(CardTitle.ZOOM_TIME * 30))
	var mid := game.hub
	var shot := Rect2(mid.transform * Vector2.ZERO, mid.transform.get_scale() * Vector2(mid.frame))
	assert_lt(mid.transform.get_scale().x, 1.0, "half way: smaller than the frame")
	var glass := Rect2(shown.scene.transform * Vector2(KitDesk.screen_at(mid.frame)), shown.scene.scale * Vector2(KitDesk.SW, KitDesk.SH))
	assert_true(glass.grow(0.5).encloses(shot), "inside the monitor's glass")
	await wait_frames(int(CardTitle.ZOOM_TIME * 30) + 4)   # --fixed-fps 60: a frame is 1/60 s
	assert_not_null(game.hub, "the hub is up")
	assert_true(game.hub.live, "landed")
	assert_eq(game.hub.transform, Transform2D.IDENTITY, "the screen zoomed in is the hub")
	assert_true(is_instance_valid(game.title), "the title stays under it, zoomed in")
	assert_true(get_tree().paused, "the run still waits")
