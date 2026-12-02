extends SceneTree
## M71a: windowed captures of the Game Card run (PLAN 0.16), for the builder to look at.
##
##   godot --path . -s tools/card_shots.gd -- [out_dir] [--seed=N] [--size=WxH | --fullscreen]
##
## Real window at 1602 x 900 (3 screen px per art px). Never opens the save (the run scene
## does not). Shots: 1_start, 2_fight, 3_cleared, 4_next_room, 5_tower (a crop), 6_end.
## A hard timer quits the tool whatever happens.

const HARD_QUIT := 60.0
var _dir := "res://.check/m71a"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[card_shots] hard quit")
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
	print("[card_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])
	return image


func _through(side: String) -> void:
	var gap: Rect2 = load("res://card/stage_room.gd").door_gap(side)
	var dirs := {"n": Vector2.UP, "e": Vector2.RIGHT, "s": Vector2.DOWN, "w": Vector2.LEFT}
	_game.player.global_position = gap.get_center() + dirs[side] * 20.0
	await _wait(3)


func _run() -> void:
	var seed_n := 7
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			seed_n = int(a.trim_prefix("--seed="))
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	var size := Vector2i(1602, 900)
	var fullscreen := false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--size="):
			var parts := a.trim_prefix("--size=").split("x")
			size = Vector2i(int(parts[0]), int(parts[1]))
		elif a == "--fullscreen":
			fullscreen = true
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_size(size)
	for i in 6:
		await process_frame
	print("[card_shots] window %s mode %d screen %s" % [root.size, DisplayServer.window_get_mode(), DisplayServer.screen_get_size()])
	load("res://card/card_game.gd").next_seed = seed_n
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(30)
	print("[card_shots] seed %d\n%s" % [seed_n, _game.stage.text()])
	await _shot("1_start")
	# The aim: put the cursor on a known world point and read what the player would aim at.
	var want := Vector2(900, 300)
	var screen: Vector2 = root.get_canvas_transform() * want
	Input.warp_mouse(screen)
	await _wait(6)
	var got: Vector2 = _game.player.get_global_mouse_position()
	print("[card_shots] aim: cursor at screen %s for world %s, the player reads %s (off by %.2f); art %s k %d room %dx%d" % [screen, want, got,
			got.distance_to(want), _game.art, _game.k, _game.room_view.room.cols, _game.room_view.room.rows])
	root.get_node("RunState").invincible = true
	var side: String = _game.room().doors.keys()[0]
	await _through(side)
	await _wait(20)
	Input.action_press(&"shoot")
	Input.action_press(&"move_right")
	await _wait(55)
	Input.action_release(&"move_right")
	await _wait(25)
	await _shot("2_fight")
	Input.action_release(&"shoot")
	for e in get_nodes_in_group(&"enemy"):
		_kill(e)
	await _wait(8)
	for e in get_nodes_in_group(&"enemy"):   # what a death left behind (a glitch's halves)
		_kill(e)
	await _wait(40)
	var image := await _shot("3_cleared")
	var tower := image.get_region(Rect2i(0, 0, mini(130 * 3, image.get_width()), image.get_height()))
	tower.save_png("%s/5_tower.png" % _dir)
	# On to a room not seen yet when there is one, else back.
	var next := ""
	for s: String in _game.room().doors:
		if not _game.stage.rooms[_game.room().doors[s]].visited:
			next = s
	if next == "":
		next = _game.room().doors.keys()[0]
	await _through(next)
	await _wait(45)
	await _shot("4_next_room")
	_game._finish(&"clean")
	await _wait(4)
	await _shot("6_end")
	quit()


func _kill(e: Node) -> void:
	var h: Node = e.get(&"health")
	if h != null:
		h.call(&"kill", load("res://core/damage_info.gd").make(99.0, &"projectile", &"player", (e as Node2D).global_position, &""))
