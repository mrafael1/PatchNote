extends SceneTree
## M113: windowed captures of the QOL pass, for the builder to look at.
##
##   godot --path . -s tools/card_recompile_shots.gd -- [out_dir]
##
## Real window at 1602 x 900. Never opens the save (the run scene does not). Shots: 1_held (a
## module chip held over the mascot: its gold frame), 2_recompiled (the three chips on the
## floor), 0_plate_ready / 2_plate_spent_zoom (the mascot's recompile plate, 0/1 then 1/1), 3_end (the end screen: modules and passives with their LV), 4_socket (the status bar's
## fingers in their socket, zoomed x6). A hard timer quits the tool whatever happens.

const HARD_QUIT := 60.0
var _dir := "res://.check/m113"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[recompile_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame
	await process_frame


func _shot(name: String) -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s.png" % [_dir, name]
	print("[recompile_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])
	return image


func _zoom(image: Image, r: Rect2i, name: String) -> void:
	var z := image.get_region(r)
	z.resize(z.get_width() * 4, z.get_height() * 4, Image.INTERPOLATE_NEAREST)
	z.save_png("%s/%s.png" % [_dir, name])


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
	cg.next_stage_no = 1
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(30)
	root.get_node("RunState").invincible = true
	_game.card.slot_in("gold", 0, 1)
	_game.card.slot_in("crates", 1, 0)
	_game.tower.time_shift += 5000
	await _wait(10)
	var before := await _shot("0_plate_ready")
	_zoom(before, Rect2i(290, 760, 140, 130), "0_plate_ready_zoom")
	var tower_script: Script = load("res://card/tower.gd")
	var at: Vector2 = (tower_script.chip_rect(0) as Rect2).get_center()
	print("[recompile_shots] grab %s" % _game.grab(0, at))
	_game.drag_to(_game.perch_rect().get_center())
	await _wait(4)
	await _shot("1_held")
	_game.recompile(int(_game.held["bay"]))
	_game._clear_held()
	await _wait(50)
	var after := await _shot("2_recompiled")
	_zoom(after, Rect2i(290, 760, 140, 130), "2_plate_spent_zoom")
	_game.buff_bar.add("snap", "RAPID LINK", "+15% FIRE RATE", "gold", 0.0, 2)
	_game.buff_bar.add("secret", "HAIR TRIGGER", "", "")
	_game.buff_bar.extras["RAPID LINK"] = root.get_node("Tuning").card_term_link_step * 3.0
	await _wait(4)
	var image := await _shot("0_status")
	var z := image.get_region(Rect2i(270, 0, 90, 70))
	z.resize(z.get_width() * 6, z.get_height() * 6, Image.INTERPOLATE_NEAREST)
	z.save_png("%s/4_socket.png" % _dir)
	_game._finish(&"clean")
	await _wait(4)
	await _shot("3_end")
	quit()
