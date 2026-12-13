extends SceneTree
## M115: windowed captures of stage 1, the BOOT SECTOR (the KEY STAGE), for the builder to look at.
##
##   godot --path . -s tools/card_boot_sector_shots.gd -- [out_dir]
##
## Real window at 1602 x 900. Never opens the save (the run scene does not). One shot of each of
## the stage's rooms (room_<index>; the weapons wing and the pit stop again cleared: _clear), then
## the start room as each key is taken (keys_<n>_lighting mid light-up, keys_<n> lit), then (M117.5)
## the wing rooms with their traces lit (wing_<index>_lit). A hard timer quits the tool whatever happens.

const HARD_QUIT := 90.0
var _dir := "res://.check/m115"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[boot_sector_shots] hard quit")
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
	print("[boot_sector_shots] %s (%d)" % [path, image.save_png(path)])
	return image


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
	cg.next_stage_no = 0
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(30)
	root.get_node("RunState").invincible = true
	for r: Object in _game.stage.rooms:
		_game.enter_room(int(r.get("index")), "")
		await _wait(40)
		await _shot("room_%d" % int(r.get("index")))
		if String(r.get("wing")) in ["e", "s"]:
			# The weapons wing's gun, the pit stop's restore point: the room cleared.
			for e in get_nodes_in_group(&"enemy"):
				e.queue_free()
			await _wait(30)
			var img := await _shot("room_%d_clear" % int(r.get("index")))
			var map := img.get_region(Rect2i(1240, 20, 310, 135))   # the minimap (M115: the pit stop's fountain)
			map.resize(map.get_width() * 3, map.get_height() * 3, Image.INTERPOLATE_NEAREST)
			map.save_png("%s/room_%d_map.png" % [_dir, int(r.get("index"))])
	# The keys as if picked up in their epic rooms: the traces light up on the next view.
	for k in [1, 2]:
		_game.keys = k
		(_game.keys_from as Array).append(["w", "e"][k - 1])
		_game.enter_room(_game.stage.start, "")
		await _wait(8)
		await _shot("keys_%d_lighting" % k)
		await _wait(60)
		await _shot("keys_%d" % k)
	# M117.5: the wing rooms' traces, lit (rooms 1-4: classic west, epic west, classic east, epic east).
	for i in [1, 2, 3, 4]:
		_game.enter_room(i, "")
		for e in get_nodes_in_group(&"enemy"):
			e.queue_free()
		await _wait(70)
		await _shot("wing_%d_lit" % i)
	quit()
