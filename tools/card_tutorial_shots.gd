extends SceneTree
## M117: windowed captures of the tutorial, for the builder to look at. M146: the four-room corridor
## and its handoff into BOOT SECTOR.
##
##   godot --path . -s tools/card_tutorial_shots.gd -- [out_dir] [--only=name,name]
##
## Never opens the save (the run scene does not; a tool's profile is off, so the corridor's BYTES are
## not paid). Room 1 dark, at the firewall, lit; room 2's sleeping bugs, the aim hint; room 3's
## carrier, its Parry chip on the floor, a slow shot and the parry; room 4's INSTALLER.EXE idle,
## filling, its ring, stuck at 99% in phase 2, its way out; then BOOT SECTOR's start room after the
## handoff. M147: that start room a moment later (KEYS 1/2, the lit west trace, the shut west door,
## the minimap), the west door bumped, and a plain run's start room. A hard timer quits the tool
## whatever happens.

const HARD_QUIT := 240.0
var _dir := "res://.check/m146"
var _only: Array = []
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[tutorial_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame
	await process_frame


func _shot(name: String) -> void:
	if not (_only.is_empty() or name in _only):
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s.png" % [_dir, name]
	print("[tutorial_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])


func _put(at: Vector2) -> void:
	_game.player.global_position = at
	_game.player.velocity = Vector2.ZERO
	await _wait(1)


func _flush() -> void:
	_game.perch.line = ""
	_game.tutorial.call(&"_pump")


func _kill(e: Node) -> void:
	var h: Node = e.get_node_or_null(^"Health")
	if h != null:
		h.call(&"kill", load("res://core/damage_info.gd").make(9999.0, &"projectile", &"player", (e as Node2D).global_position, &""))


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = Array(a.trim_prefix("--only=").split(",", false))
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = 7
	script.next_tutorial = true
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(40)
	var tut: Node = _game.tutorial
	var ct: GDScript = load("res://card/card_tutorial.gd")
	var tile := 48.0
	var y: float = _game.player.global_position.y
	# Room 1: dark, then walked up to the firewall, then through it.
	await _shot("01_power_dark")
	var bx: float = ct.beam_x()
	for i in 6:
		await _put(Vector2(bx - (7 - i) * tile, y))
	await _wait(50)
	await _shot("01b_power_firewall")
	var mover: Node = _game.player.get_node(^"Mover")
	mover.call(&"dash", Vector2(600, 0), 0.08)
	await _put(Vector2(bx + 40.0, y))
	await _wait(90)
	_flush()
	await _wait(10)
	await _shot("01c_power_lit")
	# Room 2: three sleeping bugs, then the aim hint while the player idles.
	_game.enter_room(1, "w")
	await _wait(60)
	await _shot("02_blood_sleeping")
	await _wait(110)
	await _shot("02b_blood_hint")
	var foes: Array = get_nodes_in_group(&"enemy")
	for i in mini(2, foes.size()):
		_kill(foes[i])
	await _wait(40)
	_flush()
	await _wait(10)
	await _shot("02c_blood_woke")
	for e in get_nodes_in_group(&"enemy"):
		_kill(e)
	await _wait(40)
	# Room 3: the carrier, its chip on the floor, Parry taken, a slow shot, the parry.
	root.get_node("RunState").invincible = true
	_game.enter_room(2, "w")
	await _wait(40)
	await _shot("03a_carrier")
	for e in get_nodes_in_group(&"enemy"):
		if e.has_meta(&"card_carrier"):
			_kill(e)
	await _wait(40)
	_flush()
	await _wait(10)
	await _shot("03b_chip_on_floor")
	for i in _game.dropped.size():
		if String(_game.dropped[i]["id"]) == "parry":
			_game.player.global_position = Vector2(_game.dropped[i]["spot"])
			await _wait(2)
			_game.take_drop(i)
			break
	await _wait(150)   # the shooter's first shot after the line, flying slow
	await _shot("03c_slow_shot")
	var m: Object = _game.card.module("parry")
	if m != null:
		m.set(&"returned", int(m.get(&"returned")) + 1)
	await _wait(30)
	_flush()
	await _wait(10)
	await _shot("03d_parry_open")
	# Room 4: INSTALLER.EXE.
	_game.enter_room(3, "w")
	await _wait(50)
	await _shot("04a_boss_idle")
	var boss: Node = _game.boss
	boss.set(&"_left", 0.0)
	await _wait(80)
	await _shot("04b_boss_filling")
	await _wait(60)
	await _shot("04c_boss_ring")
	var bh: Node = boss.get_node(^"Health")
	bh.call(&"take", load("res://core/damage_info.gd").make(float(bh.call(&"max_hp")) * 0.55, &"projectile", &"player", (boss as Node2D).global_position, &""))
	await _wait(70)
	boss.set(&"_left", 0.0)
	await _wait(int(60 * 1.7))
	await _shot("04d_boss_stuck_99")
	bh.call(&"kill", load("res://core/damage_info.gd").make(9999.0, &"projectile", &"player", (boss as Node2D).global_position, &""))
	await _wait(150)
	_flush()
	await _wait(10)
	await _shot("04e_way_out")
	# The handoff: the way out, BOOT SECTOR's start room (no reload).
	tut.call(&"finish")
	await _wait(60)
	await _shot("05_boot_after_handoff")
	# M147: the corridor was the west wing: KEYS 1/2, the mint trace lit, the west door shut.
	await _wait(120)
	await _shot("05b_boot_west_done")
	_game.call(&"try_door", "w")
	await _wait(8)
	await _shot("05c_boot_west_door_bumped")
	# M147: a plain run's start room of the same seed, for comparison (two keys, every door open).
	root.get_node("RunState").invincible = false
	_game.free()
	script.next_tutorial = false
	script.next_seed = 7
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(180)
	await _shot("06_plain_start")
	quit(0)
