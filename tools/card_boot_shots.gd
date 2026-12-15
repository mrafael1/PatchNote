extends SceneTree
## M142: the boot screen (BootScreen) in a real window while the run loads: two shots half a bob
## apart (SYSOP's head up, then down; the bar filling), and boot/splash.png placed the way Godot's
## splash places it, to compare with the first shot.
##   godot --path . -s tools/card_boot_shots.gd -- [out dir, default res://.check/m142]

const HARD_QUIT := 60.0
var _dir := "res://.check/m142"


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[boot_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s.png" % [_dir, name]
	print("[boot_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])


func _run() -> void:
	var boot: Node2D = (load("res://card/boot_screen.tscn") as PackedScene).instantiate()
	root.add_child(boot)
	boot.set_process(false)   # no hand-over (after add_child: entering the tree turns _process on)
	for i in 3:
		await process_frame
	boot.set(&"_progress", 0.25)
	boot.set(&"_t", 0.0)
	boot.queue_redraw()
	await _shot("1_boot_bob_up")
	boot.set(&"_progress", 0.6)
	boot.set(&"_t", 0.45)
	boot.queue_redraw()
	await _shot("2_boot_bob_down")
	# The splash as Godot shows it (Keep: the biggest fit, centred), for the hand-over's match.
	var img := Image.load_from_file(ProjectSettings.globalize_path("res://boot/splash.png"))
	var view := root.get_visible_rect().size
	var r: Rect2 = (load("res://card/boot_screen.gd") as GDScript).call(&"placed", view)
	img.resize(int(r.size.x), int(r.size.y), Image.INTERPOLATE_NEAREST)
	var out := Image.create(int(view.x), int(view.y), false, img.get_format())
	out.fill(img.get_pixel(0, 0))
	out.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(r.position))
	var path := "%s/0_splash_as_shown.png" % _dir
	print("[boot_shots] %s (%d)" % [path, out.save_png(path)])
	boot.queue_free()
	await process_frame
	quit(0)
