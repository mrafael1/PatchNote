extends SceneTree
## M160: windowed captures of FULL STAGE CLEAR, for the builder to look at: the beat mid-way (the
## map's pips lighting, the floor pulse, the banner, the coins), its steady state (the map's gold
## frame and "100%" tag), and the same with reduce_flashing on.
##
##   godot --path . -s tools/card_full_clear_shots.gd -- [out_dir]
##
## Real window at 1602 x 900. Never opens the save (the run scene does not). The player is
## invincible. A hard timer quits the tool whatever happens.

const HARD_QUIT := 240.0
var _dir := "res://.check/m160"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[card_full_clear_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame
	await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s.png" % [_dir, name]
	print("[card_full_clear_shots] %s (%d)" % [path, image.save_png(path)])


func _settings() -> Dictionary:
	return (load("res://core/save_game.gd") as GDScript).call(&"state").settings


func _boot() -> void:
	if is_instance_valid(_game):
		_game.queue_free()
		await _wait(4)
	var card_game: GDScript = load("res://card/card_game.gd")
	card_game.next_seed = 7
	card_game.next_stage_no = 1
	card_game.next_variant = ""
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(40)
	root.get_node("RunState").invincible = true
	# Every room seen, so the map shows them all; every fight room but the last cleared.
	var rooms: Array = _game.call(&"fight_rooms")
	for i in rooms.size() - 1:
		rooms[i].cleared = true
	for r in rooms:
		r.visited = true   # a full clear has been in every fight room
	var last: Object = rooms[rooms.size() - 1]
	_game.enter_room(last.index, String(last.doors.keys()[0]))
	await _wait(40)
	_game.player.global_position = (load("res://card/stage_room.gd") as GDScript).call(&"middle")
	for e in get_nodes_in_group(&"enemy"):
		e.free()


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(Vector2i(1602, 900))
	for i in 6:
		await process_frame
	await _boot()
	await _wait(14)   # ~0.25 s in: pips lighting, the pulse out on the floor, the banner landed
	await _shot("full_clear_01_mid")
	await _wait(6)   # ~0.35 s: the floor pulse halfway out
	await _shot("full_clear_01b_pulse")
	await _wait(144)
	await _shot("full_clear_02_steady")
	_settings()["reduce_flashing"] = true
	await _boot()
	await _wait(14)
	await _shot("full_clear_03_reduce_flashing")
	_settings()["reduce_flashing"] = false
	print("[card_full_clear_shots] done")
	quit(0)
