extends SceneTree
## M116: windowed captures of the polish pass, for the builder to look at.
##
##   godot --path . -s tools/card_polish_shots.gd -- [out_dir] [--size=WxH]
##
## Never opens the save (the run scene does not). The boss room's pad (unpowered, powered), the
## scan away on it, the armory's wipe and scan in, the exit booth, the KEY STAGE's airlock open /
## shutting / shut, the scan away in the booth, the next stage's wipe, a room door's wipe.

const HARD_QUIT := 200.0
var _dir := "res://.check/m116"
var _game: Node


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[polish_shots] hard quit")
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
	print("[polish_shots] %s (%d)" % [path, image.save_png(path)])


func _boot(room: String, stage_no := 0) -> void:
	if is_instance_valid(_game):
		root.get_node("RunState").clear_pauses()
		_game.queue_free()
		await _wait(3)
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = 7
	script.next_room = room
	script.next_stage_no = stage_no
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(10)
	root.get_node("RunState").invincible = true
	await _wait(20)


func _run() -> void:
	var size := Vector2i(1920, 1080)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--size="):
			var parts := a.trim_prefix("--size=").split("x")
			size = Vector2i(int(parts[0]), int(parts[1]))
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(size)
	for i in 6:
		await process_frame

	# The boss room: the boss dies, the pad warps in and powers up; the player is scanned away.
	await _boot("boss", 1)
	for e in get_nodes_in_group(&"enemy"):
		var h: Node = e.get(&"health")
		if h != null:
			h.call(&"kill", load("res://core/damage_info.gd").make(9999.0, &"projectile", &"player", (e as Node2D).global_position, &""))
	for i in 900:
		if _game.tele_ready() and is_instance_valid(_game.tele_view):
			break
		await physics_frame
	await _wait(8)
	await _shot("01_pad_warping_in")
	await _wait(50)
	await _shot("02_pad_powered")
	_game.player.global_position = _game.tele_spot
	await _wait(8)
	await _shot("03_scan_out_early")
	await _wait(8)
	await _shot("04_scan_out_late")
	await _wait(7)
	await _shot("05_armory_wipe_start")
	await _wait(8)
	await _shot("06_armory_wipe_mid")
	await _wait(14)
	await _shot("07_armory_scan_in")
	await _wait(60)
	await _shot("08_armory_teleported_rest")

	# The KEY STAGE's armory: walked in, the airlock shuts behind the player.
	await _boot("", 0)
	_game.open_terminal()
	await _wait(6)
	await _shot("10_door_wipe_start")
	await _wait(12)
	await _shot("11_door_wipe_mid")
	await _wait(18)
	await _shot("12_airlock_shutting")
	await _wait(40)
	await _shot("13_airlock_shut_pad_on")
	# Into the booth: the scan away, then the next stage's wipe and scan in.
	var t: Node2D = _game.terminal
	var pad: Vector2i = load("res://systems/skins/art/kit_term.gd").pad_at(t.size.x)
	_game.player.global_position = Vector2(pad.x, pad.y - 6) * 3.0
	await _wait(3)
	await _shot("14_in_booth")
	await _wait(10)
	await _shot("15_booth_scan_out")
	await _wait(11)
	await _shot("16_stage_wipe_start")
	await _wait(10)
	await _shot("17_stage_wipe_mid")
	await _wait(14)
	await _shot("18_stage_scan_in")
	await _wait(40)
	await _shot("19_stage_rest")

	# A room door's wipe (0.32 s): three steps of it.
	_game.call(&"_wipe", 0.32)
	await _wait(3)
	await _shot("20_room_wipe_a")
	await _wait(5)
	await _shot("21_room_wipe_b")
	await _wait(5)
	await _shot("22_room_wipe_c")
	quit()
