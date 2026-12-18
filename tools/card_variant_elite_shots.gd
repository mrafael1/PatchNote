extends SceneTree
## M162: windowed captures of the M159 stages' own elites (mockup v61), each idle and mid-tell.
##
##   godot --path . -s tools/card_variant_elite_shots.gd -- [out_dir]
##
## Never opens the save (the run scene does not). A hard timer quits the tool whatever happens.

const SHOTS := [[1, "psu"], [2, "bin"], [4, "sandbox"], [5, "cloud"]]
var _dir := "res://.check/m162"
var _game: Node


func _initialize() -> void:
	create_timer(240.0, true, false, true).timeout.connect(func() -> void: quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame
	await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	print("[elite_shots] %s %d" % [name, img.save_png("%s/%s.png" % [_dir, name])])


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and not args[0].begins_with("--"):
		_dir = args[0]
	(load("res://core/save_game.gd") as GDScript).call(&"go_inert")
	DisplayServer.window_set_size(Vector2i(1602, 900))
	await _wait(6)
	var script: GDScript = load("res://card/card_game.gd")
	for s: Array in SHOTS:
		if is_instance_valid(_game):
			root.get_node("RunState").clear_pauses()
			_game.queue_free()
			await _wait(3)
		script.next_seed = 7
		script.next_stage_no = int(s[0])
		script.next_variant = String(s[1])
		_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
		root.add_child(_game)
		current_scene = _game
		await _wait(10)
		root.get_node("RunState").invincible = true
		_game.call(&"dev_room", "elite")
		await _wait(50)
		var elite: Node = null
		for e in get_nodes_in_group(&"enemy"):
			if e.get(&"card_elite") == true:
				elite = e
		if elite == null:
			print("[elite_shots] %s: no elite" % s[1])
			continue
		await _shot("%s_0_idle" % s[1])
		if s[1] == "bin":   # a kill's file for UNDELETE to restore
			for e in get_nodes_in_group(&"enemy"):
				if e != elite:
					_game.call(&"kill", e) if _game.has_method(&"kill") else e.get_node("Health").call(&"take", load("res://core/damage_info.gd").call(&"make", 999.0, &"projectile", &"player", (e as Node2D).global_position))
			await _wait(20)
		elite.set(&"_next", 99.0)
		elite.set(&"_sp_next", 0.0)
		for i in 200:
			await _wait(1)
			if elite.get(&"special") == true:
				break
		await _wait(int(float(elite.get(&"special_tell")) * 60.0 * 0.7))
		await _shot("%s_1_tell" % s[1])
		for i in 200:
			await _wait(1)
			if int(elite.get(&"specials")) > 0:
				break
		await _wait(40 if s[1] != "sandbox" else 12)
		await _shot("%s_2_after" % s[1])
	quit(0)
