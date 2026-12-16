extends SceneTree
## M114: windowed captures of the SETTINGS board, the start screen and the pause menu.
##
##   godot --path . -s tools/card_settings_shots.gd -- [out_dir]
##
## Real window at 1602 x 900. Never opens the save (a tool run: CardProfile is off). Shots: 1_title
## (SETTINGS lit), 2_board (MASTER VOLUME lit), 3_board_window (WINDOWED picked, WINDOW SCALE live),
## 4_pause (the pause menu, SETTINGS lit), 5_board_zoom (the rows, x5), 6_controls (the
## controls card over the pause). M114.1: every menu over the dim. A hard timer quits the tool
## whatever happens.

const HARD_QUIT := 60.0
var _dir := "res://.check/m114"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[settings_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _shot(name: String) -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s.png" % [_dir, name]
	print("[settings_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])
	return image


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	return e


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(Vector2i(1602, 900))
	for i in 6:
		await process_frame
	var cg: Script = load("res://card/card_game.gd")
	cg.next_seed = 7
	cg.force_title = true
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(30)
	var title_script: Script = load("res://card/card_title.gd")
	_game.title.sel = (title_script.IDS as Array).find("settings")
	_game.title.queue_redraw()
	await _wait(3)
	await _shot("1_title")
	_game.title.take()
	await _wait(3)
	_game._unhandled_input(_key(KEY_ENTER))   # M141: the settings menu, VIDEO & SOUND lit first
	await _wait(3)
	_game._unhandled_input(_key(KEY_LEFT))
	_game._unhandled_input(_key(KEY_LEFT))
	await _wait(3)
	var board := await _shot("2_board")
	var at: Vector2 = _game.settings.position
	var k: int = _game.k
	var o: Vector2 = _game._ui.position
	var z := board.get_region(Rect2i(Vector2i(o + at * k), Vector2i(303 * k, 150 * k)))
	z.resize(z.get_width() * 5 / k, z.get_height() * 5 / k, Image.INTERPOLATE_NEAREST)
	z.save_png("%s/5_board_zoom.png" % _dir)
	for i in 6:   # M140: MUSIC and AMBIENCE sit above WINDOW
		_game._unhandled_input(_key(KEY_DOWN))
	_game._unhandled_input(_key(KEY_RIGHT))   # BORDERLESS -> WINDOWED (a tool: the window stays)
	_game._unhandled_input(_key(KEY_DOWN))
	await _wait(3)
	await _shot("3_board_window")
	_game._unhandled_input(_key(KEY_ESCAPE))
	_game._unhandled_input(_key(KEY_ESCAPE))   # M141: the settings menu's BACK
	await _wait(3)
	_game.close_title()
	await _wait(10)
	_game.open_menu()
	_game.menu.sel = 1
	_game.menu.queue_redraw()
	await _wait(3)
	await _shot("4_pause")
	_game.menu.take(2)   # CONTROLS
	await _wait(3)
	await _shot("6_controls")
	quit()
