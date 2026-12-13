extends SceneTree
## M117.5: windowed captures of the title's screen showing the hub's desktop, and PLAY's push
## landing on the same picture.
##
##   godot --path . -s tools/card_title_os_shots.gd -- [out_dir]
##
## Real window. Never opens the save (a tool run: CardProfile is off). At 1602 x 900 (art 534 x 300):
## 1_title (at rest), 1z_screen (the screen x6), 2_push_20 / 2_push_50 / 2_push_90 (PLAY's push held
## there, the hub on the glass), 3_hub (landed), 4_back_50 (SHUT DOWN's pull out, held), 5_back_menu
## (the menu back), 5z_screen; then at 1920 x 1080 (art 640 x 360): 6_title_wide. A hard timer quits.

const HARD_QUIT := 60.0
var _dir := "res://.check/m117_5/title"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[title_os_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _shot(name: String) -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s.png" % [_dir, name]
	print("[title_os_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])
	return image


## The screen, x6 art px.
func _zoom(full: Image, name: String) -> void:
	var k: int = _game.k
	var o: Vector2 = _game._ui.position
	var desk: Script = load("res://systems/skins/art/kit_desk.gd")
	var s: Vector2i = desk.screen_at(_game.art)
	var z := full.get_region(Rect2i(Vector2i(o) + (s - Vector2i(8, 8)) * k, Vector2i(desk.SW + 16, desk.SH + 16) * k))
	z.resize(z.get_width() * 6 / k, z.get_height() * 6 / k, Image.INTERPOLATE_NEAREST)
	z.save_png("%s/%s.png" % [_dir, name])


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
	await _wait(30)
	_zoom(await _shot("1_title"), "1z_screen")
	# PLAY: the hub goes on the glass; the push held at three points (the tool's frames are not real time).
	var title: Node = _game.title
	title.take(0)
	title.set_process(false)
	for f: float in [0.2, 0.5, 0.9]:
		title.zoom = f * title.ZOOM_TIME
		title._feed(0.0)
		await _wait(3)
		await _shot("2_push_%d" % roundi(f * 100))
	title.set_process(true)
	title.zoom = title.ZOOM_TIME - 0.01
	await _wait(10)
	await _wait(60)
	await _shot("3_hub")
	# SHUT DOWN: the pull back out, held half way, then the menu back.
	var hub: Node = _game.hub
	hub.set_sel(5)
	await _wait(60)
	_game._on_hub("quit")
	title.set_process(false)
	title.back = 0.75
	title._feed(0.0)
	await _wait(3)
	await _shot("4_back_50")
	title.set_process(true)
	await _wait(10)
	title.back = title.ZOOM_TIME - 0.01
	await _wait(40)
	_zoom(await _shot("5_back_menu"), "5z_screen")
	_game.queue_free()
	await _wait(10)
	await _boot(Vector2i(1920, 1080), Vector2i(640, 360))
	await _shot("6_title_wide")
	var cg: Script = load("res://card/card_game.gd")
	cg.force_art = Vector2i.ZERO
	quit()
