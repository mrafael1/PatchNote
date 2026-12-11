extends SceneTree
## M122: windowed captures of the start screen, the computer on a desk (mockup v31).
##
##   godot --path . -s tools/card_title_shots.gd -- [out_dir]
##
## Real window. Never opens the save (a tool run: CardProfile is off). Shots at 1602 x 900 (art
## 534 x 300): 1_title (PLAY lit), 2_quit_row (QUIT lit, a second later: the bugs walked, the steam
## rose), 3_power_off (QUIT's power-off half way), 4_feedback (the feedback panel over the desk, LOG
## FOLDER lit), 5_screen_zoom (the screen, x6 art px), 7_play_push_35 / _70 (PLAY's push), 8_desk_alive (parallax, clicks, keys; M122.1); then at 1920 x 1080 (art 640 x 360):
## 6_title_wide. A hard timer quits the tool whatever happens.

const HARD_QUIT := 60.0
var _dir := "res://.check/m122"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[title_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _shot(name: String) -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s.png" % [_dir, name]
	print("[title_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])
	return image


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	return e


func _boot(win: Vector2i, art: Vector2i) -> void:
	DisplayServer.window_set_size(win)
	await _wait(6)
	var cg: Script = load("res://card/card_game.gd")
	cg.next_seed = 7
	cg.force_title = true
	cg.title_shown = false
	cg.force_art = art
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(30)


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	await _boot(Vector2i(1602, 900), Vector2i(534, 300))
	var full := await _shot("1_title")
	var k: int = _game.k
	var o: Vector2 = _game._ui.position
	var desk: Script = load("res://systems/skins/art/kit_desk.gd")
	var s: Vector2i = desk.screen_at(_game.art)
	var z := full.get_region(Rect2i(Vector2i(o) + (s - Vector2i(8, 8)) * k, Vector2i(desk.SW + 16, desk.SH + 16) * k))
	z.resize(z.get_width() * 6 / k, z.get_height() * 6 / k, Image.INTERPOLATE_NEAREST)
	z.save_png("%s/5_screen_zoom.png" % _dir)
	for i in 3:
		_game._unhandled_input(_key(KEY_DOWN))
	await _wait(60)
	await _shot("2_quit_row")
	# M122.1: the desk answers: the mouse far right (parallax), a click on the mug and the poster,
	# keys down on the desk keyboard.
	_game.title.scene.set_mouse(Vector2(_game.art.x, _game.art.y * 0.3))
	var o2: Vector2 = Vector2(desk.offset(_game.art))
	_game.title.scene.click(o2 + Vector2(desk.MUG) + Vector2(10, 10))
	_game.title.scene.click(o2 + Vector2(desk.POSTER) + Vector2(10, 50))
	_game.title.scene.click(o2 + Vector2(desk.BEETLE) + Vector2(6, 6))
	await _wait(8)
	for code: Key in [KEY_Q, KEY_SPACE, KEY_LEFT]:
		_game.title.scene.press(code)
	_game.title.scene.pressed["space"] = _game.title.scene.t + 5.0
	await _wait(2)
	await _shot("8_desk_alive")
	_game.title.scene.set_mouse(Vector2(_game.art) / 2.0)
	_game.title.take()
	_game.title.set_process(false)
	_game.title.off = 0.2   # held (the tool's frames are not real time)
	_game.title._feed(0.0)
	await _wait(2)
	await _shot("3_power_off")
	_game.title.off = 0.45
	_game.title._feed(0.0)
	await _wait(2)
	await _shot("3_power_off_dark")
	_game.title.off = -1.0
	_game.title.set_process(true)
	_game.title.sel = 2
	_game.title.take()   # FEEDBACK
	await _wait(3)
	var row: int = _game.feedback.ROWS.find("send")
	_game.feedback.row = row
	_game.feedback.picks[row] = 2
	_game.feedback.queue_redraw()
	await _wait(3)
	await _shot("4_feedback")
	_game.feedback.skip()
	await _wait(3)
	# PLAY's push into the screen, at two points (held: the tool's frames are not real time).
	_game.title.sel = 0
	_game.title.set_process(false)
	for f: float in [0.35, 0.7]:
		_game.title.zoom = f * _game.title.ZOOM_TIME
		_game.title._feed(0.0)
		await _wait(2)
		await _shot("7_play_push_%d" % roundi(f * 100))
	_game.title.zoom = -1.0
	_game.queue_free()
	await _wait(10)
	await _boot(Vector2i(1920, 1080), Vector2i(640, 360))
	await _shot("6_title_wide")
	var cg: Script = load("res://card/card_game.gd")
	cg.force_art = Vector2i.ZERO
	quit()
