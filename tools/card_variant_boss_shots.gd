extends SceneTree
## M164: windowed captures of the M159 stages' own bosses (mockup v61): each in phase 1 (a tell,
## an attack) and in phase 2.
##
##   godot --path . -s tools/card_variant_boss_shots.gd -- [out_dir]
##
## Never opens the save (the run scene does not). A hard timer quits the tool whatever happens.

const SHOTS := [[1, "psu"], [2, "bin"], [4, "sandbox"], [5, "cloud"]]
var _dir := "res://.check/m164"
var _game: Node


func _initialize() -> void:
	create_timer(420.0, true, false, true).timeout.connect(func() -> void: quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame
	await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	print("[boss_shots] %s %d" % [name, img.save_png("%s/%s.png" % [_dir, name])])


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
		_game.call(&"dev_room", "boss")
		await _wait(30)
		var boss: Node = null
		for e in get_nodes_in_group(&"enemy"):
			if e.get(&"card_boss") == true:
				boss = e
		if boss == null:
			print("[boss_shots] %s: no boss" % s[1])
			continue
		_game.player.global_position = (boss as Node2D).global_position + Vector2(-220, 300)
		# Phase 1: each new attack once, mid-tell and just after.
		var seen := {}
		for i in 1500:
			await _wait(1)
			var what := String(boss.get(&"doing"))
			if bool(boss.get(&"tell_on")) and not seen.has(what) and float(boss.call(&"tell_u")) > 0.7:
				seen[what] = true
				await _shot("%s_1_%s_tell" % [s[1], what])
				await _wait(40)
				await _shot("%s_1_%s_after" % [s[1], what])
			if seen.size() >= 3 or (seen.size() >= 2 and s[1] == "cloud"):
				break
		boss.get_node("Health").set(&"hp_ratio", 0.4)
		for i in 400:
			await _wait(1)
			if int(boss.get(&"phase")) == 2:
				break
		await _wait(200)
		await _shot("%s_2_a" % s[1])
		await _wait(150)
		await _shot("%s_2_b" % s[1])
	quit(0)
