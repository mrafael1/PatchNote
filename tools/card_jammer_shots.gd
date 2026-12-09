extends SceneTree
## M103: windowed captures of the jammer booting as its room starts (radio rings, lamp), then its
## beam reaching for a module from across the room, then the module offline.
##
##   godot --path . -s tools/card_jammer_shots.gd -- [out_dir]
##
## Real window at 1602 x 900. Never opens the save (the run scene does not). The player is
## invincible and stands still. A hard timer quits the tool whatever happens.

const HARD_QUIT := 60.0
var _dir := "res://.check/m103"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[card_jammer_shots] hard quit")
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
	print("[card_jammer_shots] %s (%d)" % [path, image.save_png(path)])


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(Vector2i(1602, 900))
	for i in 6:
		await process_frame
	var card_game: GDScript = load("res://card/card_game.gd")
	card_game.next_seed = 7
	card_game.next_stage_no = 3
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(30)
	root.get_node("RunState").invincible = true
	for e in get_nodes_in_group(&"enemy"):
		e.queue_free()
	await _wait(4)
	_game.card.slot_in("gold", 1)
	await _wait(90)   # past the install beat
	var room: GDScript = load("res://card/stage_room.gd")
	var mid: Vector2 = room.floor_rect().get_center()
	var tile: float = 48.0
	_game.player.global_position = mid + Vector2(-7.0 * tile, 2.0 * tile)
	var kf: GDScript = load("res://card/kernel/kernel_foes.gd")
	var jam: Node = kf.spawn("jammer", mid + Vector2(6.0 * tile, -2.0 * tile))
	await _wait(18)
	await _shot("1_jammer_boot_early")
	await _wait(30)
	await _shot("2_jammer_boot_late")
	for i in 120:
		await physics_frame
		if int(jam.get(&"jam")) == 1:
			break
	await _wait(25)
	await _shot("3_jammer_beam_from_afar")
	for i in 120:
		await physics_frame
		if int(jam.get(&"jam")) == 2:
			break
	await _wait(10)
	await _shot("4_jammer_module_offline")
	print("[card_jammer_shots] done")
	quit(0)
