extends SceneTree
## M102.1: windowed captures of the enemies' attacks (the beetle's lunge, the spy's fan, the hurt
## elite's two rings), for the builder to look at.
##
##   godot --path . -s tools/card_foe_shots.gd -- [out_dir]
##
## Real window at 1602 x 900. Never opens the save (the run scene does not). The player is
## invincible and stands still in the start room. A hard timer quits the tool whatever happens.

const HARD_QUIT := 90.0
var _dir := "res://.check/m102"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[card_foe_shots] hard quit")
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
	print("[card_foe_shots] %s (%d)" % [path, image.save_png(path)])


func _clear() -> void:
	for group: StringName in [&"enemy", &"enemy_projectile"]:
		for e in get_nodes_in_group(group):
			e.queue_free()
	await _wait(4)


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
	card_game.next_stage_no = 1
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(30)
	root.get_node("RunState").invincible = true
	var foes: GDScript = load("res://card/card_foes.gd")
	var at: Vector2 = _game.player.global_position

	# M102.3: the dash, mid-way (its afterimages), then back to where it stood.
	Input.action_press(&"move_right")
	await _wait(6)
	Input.action_press(&"dash")
	await _wait(9)
	await _shot("0_dash")
	Input.action_release(&"dash")
	Input.action_release(&"move_right")
	await _wait(30)
	_game.player.global_position = at
	await _wait(2)

	# The beetle: its tell, then mid-lunge.
	var beetle: Node = foes.spawn("beetle", at + Vector2(420, 0))
	for i in 300:
		await physics_frame
		if int(beetle.get(&"jump")) == 1:
			break
	await _wait(14)
	await _shot("1_beetle_tell")
	for i in 120:
		await physics_frame
		if int(beetle.get(&"jump")) == 2:
			break
	await _wait(3)
	await _shot("2_beetle_lunge")
	await _clear()

	# The spy: its tell, then the fan in the air.
	var spy: Node = foes.spawn("spy", at + Vector2(300, 0))
	for i in 240:
		await physics_frame
		if float(spy.get(&"_windup_left")) >= 0.0:
			break
	await _wait(12)
	await _shot("3_spy_tell")
	for i in 120:
		await physics_frame
		if get_nodes_in_group(&"enemy_projectile").size() > 0:
			break
	await _wait(14)
	await _shot("4_spy_fan")
	await _clear()

	# The elite at 40% health: two rings from one tell.
	var elite: Node = root.get_node("RunState").spawn(load("res://card/elite.tscn"), at + Vector2(260, 0), {&"from_spawner": true})
	await _wait(2)
	elite.get(&"health").hp_ratio = 0.4
	for i in 400:
		await physics_frame
		if int(elite.get(&"rings")) >= 2:
			break
	await _wait(16)
	await _shot("5_elite_rings")
	await _clear()

	# The stage 1 boss: its body beside the player (to judge its hitbox), then a rush's end.
	var boss: Node = foes.spawn("boss", at + Vector2(300, 0), 1)
	await _wait(20)
	await _shot("6_boss_body")
	for i in 900:
		await physics_frame
		if boss.get(&"attacks_done").has(&"charge"):
			break
	await _wait(10)
	await _shot("7_boss_rush_end")
	print("[card_foe_shots] done")
	quit(0)
