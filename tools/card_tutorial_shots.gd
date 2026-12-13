extends SceneTree
## M117: windowed captures of the tutorial's six rooms, for the builder to look at.
##
##   godot --path . -s tools/card_tutorial_shots.gd -- [out_dir] [--only=name,name]
##
## Never opens the save (the run scene does not; the tutorial's end is never reached). Room 1 dark,
## at the firewall, lit; room 2's gap with the Grapple offer, then its bridge; room 3's chips thrown, their edges told, the card, the passives bar; room
## 4's fight; room 5's core, then SYSOP's antenna; room 6's INSTALLER.EXE idle, filling, stuck at
## 99% in phase 2, and its way out. A hard timer quits the tool whatever happens.

const HARD_QUIT := 240.0
var _dir := "res://.check/m117"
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
	await _shot("02_power_firewall")
	var mover: Node = _game.player.get_node(^"Mover")
	mover.call(&"dash", Vector2(600, 0), 0.08)
	await _put(Vector2(bx + 40.0, y))
	await _wait(90)
	_flush()
	await _wait(10)
	await _shot("03_power_lit")
	# Room 2: the gap and the offer, then the bridge.
	_game.enter_room(1, "w")
	await _wait(60)
	await _shot("04_module_gap")
	_game.player.global_position = _game.offer_spot
	await _wait(2)
	_game.take_offer()
	await _wait(30)
	await _put(Vector2(ct.gap_span().x - 60.0, y))
	await _wait(130)   # idle: the hint shows
	await _shot("04b_module_hint")
	var hook: Node2D = load("res://card/grapple_hook.gd").new()
	hook.set(&"phase", "zip")
	_game.card.module("grapple").set(&"hook", hook)
	var gap: Vector2 = ct.gap_span()
	await _put(Vector2(gap.y + 40.0, y))
	_game.card.module("grapple").set(&"hook", null)
	hook.free()
	await _wait(90)
	await _shot("05_module_bridge")
	# Room 3: the three modules thrown together and locked while their edges are told (M117.3),
	# then taken, the snap, the passives bar.
	_game.enter_room(2, "w")
	await _wait(50)
	await _shot("05b_links_thrown")
	# M117.3: the beats wait for NEXT (tut.next()): the top bar, the bottom bar, the match.
	for shot: String in ["05c_links_top", "05d_links_bottom", "05e_links_match"]:
		tut.call(&"next")
		await _wait(12)
		await _shot(shot)
	tut.call(&"next")
	for i in 3:
		_flush()
	for id: String in ["infinite_ammo", "crates", "auto_fire"]:
		var at: int = tut.call(&"_drop_of", id)
		_game.player.global_position = Vector2(_game.dropped[at]["spot"])
		await _wait(2)
		_game.take_drop(at)
		await _wait(20)
	await _wait(130)
	await _shot("06_links_swap")
	_game.swap_units(3, 2)
	await _wait(20)
	await _shot("06b_links_combo")
	await _wait(40)
	tut.set(&"_slot_at", -100000)
	await _wait(60)
	await _shot("07_links_snap")   # M117.3/4: the link's first beat sends the player to the chart
	tut.call(&"chart_closed")
	await _wait(10)
	await _shot("07b_links_secret")
	# M117.3: the pointer on the secret combo's chip: its modules' icons by its name.
	var bar: Node2D = _game.get(&"buff_bar")
	for i in 30:
		_game.set(&"_mouse_ui", bar.position + Vector2(9, 6))
		await _wait(1)
	await _shot("07c_secret_hover")
	_game.set(&"_mouse_ui", Vector2(-100, -100))   # the pointer leaves the bar
	for i in 3:
		tut.call(&"next")
	# Room 4: the fight.
	_game.enter_room(3, "w")
	await _wait(70)
	await _shot("08_fight")
	for e in get_nodes_in_group(&"enemy"):
		var h: Node = e.get_node_or_null(^"Health")
		if h != null:
			h.call(&"kill", load("res://core/damage_info.gd").make(9999.0, &"projectile", &"player", (e as Node2D).global_position, &""))
	await _wait(60)
	await _shot("08b_fight_bits")   # M117.4: the bits pointed at
	tut.call(&"next")
	await _wait(10)
	await _shot("08c_fight_money")
	tut.call(&"next")
	await _wait(10)
	# Room 5: the core, then the antenna.
	_game.enter_room(4, "w")
	await _wait(60)
	await _shot("09_workshop_core")
	_game.core["lock"] = 0
	await _put(Vector2(_game.core["spot"]))
	await _wait(120)
	_flush()
	await _wait(10)
	await _wait(120)
	await _shot("10_workshop_antenna")
	# Room 6: INSTALLER.EXE.
	_game.enter_room(5, "w")
	root.get_node("RunState").invincible = true
	await _wait(50)
	await _shot("11_boss_idle")
	var boss: Node = _game.boss
	boss.set(&"_left", 0.0)
	await _wait(80)
	await _shot("12_boss_filling")
	await _wait(60)
	await _shot("13_boss_ring")
	var bh: Node = boss.get_node(^"Health")
	bh.call(&"take", load("res://core/damage_info.gd").make(float(bh.call(&"max_hp")) * 0.55, &"projectile", &"player", (boss as Node2D).global_position, &""))
	await _wait(70)
	boss.set(&"_left", 0.0)
	await _wait(int(60 * 1.7))
	await _shot("14_boss_stuck_99")
	bh.call(&"kill", load("res://core/damage_info.gd").make(9999.0, &"projectile", &"player", (boss as Node2D).global_position, &""))
	await _wait(150)
	_flush()
	await _wait(10)
	await _shot("15_way_out")
	quit(0)
