extends SceneTree
## M73: windowed captures of the second batch of modules and of stage 2, for the builder to
## look at.
##
##   godot --path . -s tools/card_m73_shots.gd -- [out_dir] [--seed=N]
##
## Never opens the save (the run scene does not). One shot per module in its room moment, two
## tower crops showing the seven widgets, a mixed card mid-fight, stage 2's first room.
## A hard timer quits the tool whatever happens.

const HARD_QUIT := 170.0
var _dir := "res://.check/m73"
var _seed := 7
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m73_shots] hard quit")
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
	print("[m73_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])
	return image


func _boot(modules: Array, stage_no := 0) -> void:
	if is_instance_valid(_game):
		Input.action_release(&"shoot")
		_game.queue_free()
		await _wait(3)
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = _seed
	script.next_stage_no = stage_no
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(10)
	root.get_node("RunState").invincible = true
	for id: String in modules:
		_game.card.slot_in(id)
	await _wait(150)   # the installs play out


## Into the first fight room through its door.
func _fight(shoot := true) -> void:
	var side: String = _game.room().doors.keys()[0]
	var gap: Rect2 = load("res://card/stage_room.gd").door_gap(side)
	var dirs := {"n": Vector2.UP, "e": Vector2.RIGHT, "s": Vector2.DOWN, "w": Vector2.LEFT}
	_game.player.global_position = gap.get_center() + dirs[side] * 20.0
	await _wait(24)
	var foe := get_first_node_in_group(&"enemy") as Node2D
	if foe != null:
		Input.warp_mouse(root.get_canvas_transform() * foe.global_position)
	if shoot:
		Input.action_press(&"shoot")
	await _wait(40)


func _kill(e: Node) -> void:
	var h: Node = e.get(&"health")
	if h != null:
		h.call(&"kill", load("res://core/damage_info.gd").make(99.0, &"projectile", &"player", (e as Node2D).global_position, &""))


func _clear() -> void:
	Input.action_release(&"shoot")
	for n in 3:
		for e in get_nodes_in_group(&"enemy"):
			_kill(e)
		await _wait(8)


func _tower(image: Image, name: String) -> void:
	image.get_region(Rect2i(0, 0, mini(420, image.get_width()), image.get_height())).save_png("%s/%s.png" % [_dir, name])


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	for i in 6:
		await process_frame
	var room_script: GDScript = load("res://card/stage_room.gd")

	# Auto-fire: the gun turned to its target, firing by itself.
	await _boot(["auto_fire"])
	await _fight(false)
	await _wait(20)
	await _shot("1_auto_fire")

	# Teleport: the blast where the player left, the ring where they land.
	await _boot(["teleport"])
	await _fight(false)
	_game.player.global_position = room_script.middle()
	await _wait(4)
	_game.card.module("teleport").call(&"blink", Vector2.RIGHT)
	await _wait(5)
	await _shot("2_teleport")
	await _wait(120)
	await _shot("2b_teleport_ready")

	# Crates: standing, then one broken with a buff.
	await _boot(["crates"])
	await _fight(false)
	await _shot("3_crates")
	var crates: RefCounted = _game.card.module("crates")
	var standing: Array = crates.call(&"standing")
	if standing.size() > 0:
		(crates.call(&"crates_of", _game.room()) as Array)[standing[0].index][2] = "feet"
		crates.call(&"break_crate", standing[0])
	await _wait(10)
	await _shot("3b_crate_broken")

	# Swarm.
	await _boot(["swarm"])
	await _fight(false)
	await _shot("4_swarm")

	# Champion.
	await _boot(["champion"])
	await _fight(false)
	await _shot("5_champion")

	# Locked room: sealed, then the cache.
	await _boot(["locked_room"])
	await _fight(false)
	await _shot("6_locked_room")
	_game.player.global_position = room_script.floor_rect().position + Vector2(140, 140)
	await _clear()
	await _wait(40)
	await _shot("6b_cache")

	# Timer: running, then the last seconds, then beaten.
	await _boot(["timer"])
	await _fight(false)
	await _shot("7_timer")
	_game.card.module("timer").set(&"left", 3.4)
	await _wait(8)
	await _shot("7b_timer_low")
	await _clear()
	await _wait(20)
	await _shot("7c_timer_beaten")

	# The widgets on the tower, four and three.
	await _boot(["auto_fire", "teleport", "crates", "swarm"])
	await _fight(true)
	_tower(await _shot("8_card_a"), "8_tower_a")
	await _boot(["champion", "locked_room", "timer", "crates"])
	await _fight(true)
	_tower(await _shot("9_card_b"), "9_tower_b")

	# Stage 2's first room, the card carried.
	await _boot(["teleport", "crates", "champion", "timer"], 2)
	await _shot("10_stage_2_start")
	await _fight(true)
	await _shot("10b_stage_2_fight")
	Input.action_release(&"shoot")
	quit()
