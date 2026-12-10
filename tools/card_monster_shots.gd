extends SceneTree
## M109: windowed captures of the Transform and the Trainer modules and of ALPHA, for the builder
## to look at (modelled on card_blade_shots.gd).
##
##   godot --path . -s tools/card_monster_shots.gd -- [out_dir] [--seed=N] [--size=WxH]
##
## Never opens the save (the run scene does not). The tower with each module in each state (the
## whole frame, and the tower alone at twice the size), the gauge filling, the beast idle, its
## swipe, its leap and landing, its roar, the locked weapon cards, a capturable enemy's ring, a
## capture, a team of three fighting, a sleeping monster, a LV 5 evolved one, ALPHA. Each room shot
## also saves the middle of the room at twice the size (`_zoom`).
## A hard timer quits the tool whatever happens.

const HARD_QUIT := 170.0
const STATES := ["proto", "10", "oc"]
var _dir := "res://.check/m109"
var _seed := 7
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[monster_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame
	await process_frame


func _shot(name: String, tower := false) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s.png" % [_dir, name]
	print("[monster_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])
	if tower:
		# The tower alone, twice the size (it is the frame's left 102 art px).
		var k: float = _game.k
		var at: Vector2 = _game._ui.position
		var crop := image.get_region(Rect2i(int(at.x), int(at.y), int(104 * k), int(mini(image.get_height() - int(at.y), int(240 * k)))))
		crop.resize(crop.get_width() * 2, crop.get_height() * 2, Image.INTERPOLATE_NEAREST)
		crop.save_png("%s/%s_tower.png" % [_dir, name])


func _boot() -> void:
	if is_instance_valid(_game):
		_game.queue_free()
		await _wait(3)
	load("res://card/card_game.gd").next_seed = _seed
	load("res://card/card_game.gd").next_stage_no = 1
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(10)
	root.get_node("RunState").invincible = true
	for e in get_nodes_in_group(&"enemy"):
		_kill(e)
	await _wait(8)


func _kill(e: Node) -> void:
	var h: Node = e.get(&"health")
	if h != null:
		h.call(&"kill", load("res://core/damage_info.gd").make(99.0, &"projectile", &"player", (e as Node2D).global_position, &""))


func _settle() -> void:
	_game.tower.time_shift += 6000
	await _wait(6)


func _me() -> Vector2:
	return _game.player.global_position


func _foe(id: String, off: Vector2, freeze := true) -> Node2D:
	var foe := load("res://card/card_foes.gd").spawn(id, _me() + off) as Node2D
	await _wait(3)
	if freeze:
		foe.process_mode = Node.PROCESS_MODE_DISABLED
	foe.global_position = _me() + off
	return foe


func _enemy_shot(off: Vector2, vel: Vector2, origin: Vector2) -> void:
	root.get_node("RunState").spawn(load("res://components/shooter.gd").PROJECTILE, _me() + off, {&"kind": &"enemy_projectile",
		&"faction": &"enemy", &"velocity": vel, &"damage": 1.0, &"origin": origin})
	await _wait(2)


func _aim(off: Vector2) -> void:
	Input.warp_mouse(root.get_canvas_transform() * (_game.world as Node2D).get_global_transform() * (_game.player.position + off))
	await _wait(2)


## The room around the player (or `at`, world px), twice the size.
func _zoom(name: String, at := Vector2.INF, half := Vector2(260, 190)) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var c: Vector2 = root.get_canvas_transform() * (_game.world as Node2D).get_global_transform() * (at if at != Vector2.INF else _me())
	var r := Rect2i(Vector2i(c - half), Vector2i(half * 2.0)).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	var crop := image.get_region(r)
	crop.resize(crop.get_width() * 2, crop.get_height() * 2, Image.INTERPOLATE_NEAREST)
	crop.save_png("%s/%s_zoom.png" % [_dir, name])


func _weak(foe: Node) -> void:
	var kit := foe.get_node_or_null(^"Kit")
	if kit != null:
		kit.process_mode = Node.PROCESS_MODE_PAUSABLE   # a frozen body's white hit frame clears
	var h: Node = foe.get(&"health")
	h.call(&"take", load("res://core/damage_info.gd").make(float(h.call(&"hp")) - 1.0, &"projectile", &"player", _me(), &"test"))


func _tough(foe: Node, hp := 60.0) -> void:
	var kit := foe.get_node_or_null(^"Kit")
	if kit != null:
		kit.process_mode = Node.PROCESS_MODE_PAUSABLE
	var h: Node = foe.get(&"health")
	h.set(&"min_max_hp", hp)
	h.set(&"hp_ratio", 1.0)


func _fill(t: RefCounted, n := -1) -> void:
	var kills: int = root.get_node("Tuning").card_beast_kills if n < 0 else n
	for i in kills:
		t.call(&"on_kill", null, load("res://core/damage_info.gd").make(1.0, &"projectile", &"player"))


func _beast(t: RefCounted) -> void:
	_fill(t)
	t.set(&"pressed", true)
	await _wait(3)


func _catch(tr: RefCounted, id: String, off: Vector2, levels := 0) -> void:
	var foe := await _foe(id, off)
	_weak(foe)
	tr.call(&"capture", foe)
	var i: int = (tr.get(&"team") as Array).size() - 1
	for n in levels:
		tr.call(&"credit", i)
	await _wait(3)


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	var size := Vector2i(1920, 1080)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--size="):
			var parts := a.trim_prefix("--size=").split("x")
			size = Vector2i(int(parts[0]), int(parts[1]))
	DisplayServer.window_set_size(size)
	for i in 6:
		await process_frame
	var tuning: Node = root.get_node("Tuning")

	# 1. The tower: Transform and Trainer in each state: at rest (an empty gauge, empty cages), the
	# gauge half full, full (the key lit), in form (cyan, draining), the cages filled.
	for s in 3:
		await _boot()
		_game.card.slot_in("transform", 0, s)
		_game.card.slot_in("trainer", 1, s)
		await _wait(30)
		await _settle()
		await _shot("1_tower_%s_rest" % STATES[s], true)
		var t: RefCounted = _game.card.module("transform")
		var tr: RefCounted = _game.card.module("trainer")
		_fill(t, 6)
		await _catch(tr, "beetle", Vector2(60, 0), 1)
		if s >= 1:
			await _catch(tr, "spy", Vector2(-60, 0), 3 if s == 1 else 0)
		if s >= 2:
			await _catch(tr, "worm", Vector2(0, 70), 14)
		await _wait(6)
		await _shot("1_tower_%s_half" % STATES[s], true)
		_fill(t)
		var near := await _foe("trojan", Vector2(60, -30))
		_weak(near)
		await _wait(6)
		await _shot("1_tower_%s_full" % STATES[s], true)
		_kill(near)
		t.set(&"pressed", true)
		await _wait(50)
		await _shot("1_tower_%s_form" % STATES[s], true)

	# 2. The beast: idle (right, left), the swipe on two enemies, a hit that costs a second, the
	# locked weapon cards (the frame's top left).
	await _boot()
	_game.card.slot_in("transform", 0, 1)
	await _settle()
	var t2: RefCounted = _game.card.module("transform")
	var a2 := await _foe("beetle", Vector2(80, -20))
	var b2 := await _foe("spy", Vector2(90, 40))
	var c2 := await _foe("trojan", Vector2(-230, 30))
	for f: Node in [a2, b2, c2]:
		_tough(f)
	await _aim(Vector2(200, 0))
	await _shot("2_before")
	await _zoom("2_before")
	await _beast(t2)
	await _wait(14)
	await _shot("2_beast_idle_right", true)
	await _zoom("2_beast_idle_right")
	await _aim(Vector2(-200, 0))
	await _wait(10)
	await _zoom("2_beast_idle_left")
	await _aim(Vector2(200, 0))
	await _wait(4)
	t2.call(&"swipe", Vector2.RIGHT)
	await _wait(1)
	await _shot("2_beast_swipe")
	await _zoom("2_beast_swipe")
	await _wait(3)
	await _zoom("2_beast_swipe_late")
	await _wait(30)
	(_game.player.get(&"health") as Node).call(&"take", load("res://core/damage_info.gd").make(1.0, &"contact", &"enemy", _me() + Vector2(30, 0)))
	root.get_node("RunState").invincible = false
	(_game.player.get(&"health") as Node).call(&"take", load("res://core/damage_info.gd").make(1.0, &"contact", &"enemy", _me() + Vector2(30, 0)))
	root.get_node("RunState").invincible = true
	await _wait(6)
	await _shot("2_beast_hit")
	await _zoom("2_beast_hit")

	# 3. The leap slam (1.0): in the air, the landing (rings, stunned enemies).
	await _aim(Vector2(-200, 10))
	await _wait(40)
	t2.call(&"leap", Vector2.LEFT)
	await _wait(7)
	await _zoom("3_leap_air", _me() + Vector2(60, 0), Vector2(330, 190))
	await _wait(11)
	await _shot("3_leap_land")
	await _zoom("3_leap_land")
	await _wait(8)
	await _zoom("3_leap_stunned")

	# 4. The roar (overclocked): a kill adds time, the form ends, the room is stunned.
	await _boot()
	_game.card.slot_in("transform", 0, 2)
	await _settle()
	var t4: RefCounted = _game.card.module("transform")
	var foes4: Array[Node2D] = []
	for off: Vector2 in [Vector2(150, -60), Vector2(-170, 40), Vector2(40, 150), Vector2(-60, -150)]:
		var f4 := await _foe(["beetle", "spy", "trojan", "worm"][foes4.size()], off, false)
		_tough(f4)
		foes4.append(f4)
	await _beast(t4)
	_fill(t4, 1)
	await _wait(4)
	await _zoom("4_kill_extends")
	t4.set(&"form_left", 0.05)
	await _wait(5)
	await _shot("4_roar")
	await _zoom("4_roar", Vector2.INF, Vector2(330, 240))
	await _wait(14)
	await _zoom("4_roar_stunned", Vector2.INF, Vector2(330, 240))

	# 5. Trainer: a capturable enemy's ring and key, a healthy one beside it, the capture, the
	# full team's grey ring.
	await _boot()
	_game.card.slot_in("trainer", 0, 0)
	await _settle()
	var tr5: RefCounted = _game.card.module("trainer")
	var weak5 := await _foe("beetle", Vector2(60, 0))
	var far5 := await _foe("spy", Vector2(200, -60))
	var ok5 := await _foe("trojan", Vector2(-150, 30))
	_weak(weak5)
	_weak(far5)
	await _aim(Vector2(200, 0))
	await _wait(10)
	await _shot("5_capturable", true)
	await _zoom("5_capturable", _me() + Vector2(60, 0))
	tr5.call(&"capture", weak5)
	await _wait(3)
	await _zoom("5_capture", _me() + Vector2(60, 0))
	await _wait(20)
	far5.global_position = _me() + Vector2(-70, -40)
	await _wait(4)
	await _shot("5_captured_team_full", true)
	await _zoom("5_captured_team_full")
	tr5.call(&"capture", far5)
	await _wait(8)
	await _zoom("5_team_full_sign")
	_kill(ok5)

	# 6. A team of three fighting (overclocked): a beetle, a spy, a worm; then one asleep; then a
	# LV 5 monster, grown, and its shockwave.
	await _boot()
	_game.card.slot_in("trainer", 0, 2)
	await _settle()
	var tr6: RefCounted = _game.card.module("trainer")
	await _catch(tr6, "beetle", Vector2(60, 0), 2)
	await _catch(tr6, "spy", Vector2(-60, 0), 5)
	await _catch(tr6, "worm", Vector2(0, 70))
	await _wait(30)
	await _shot("6_team_follow", true)
	await _zoom("6_team_follow")
	var prey6: Array[Node2D] = []
	for off: Vector2 in [Vector2(260, -40), Vector2(240, 90), Vector2(-250, 60)]:
		var p6 := await _foe(["trojan", "beetle", "spy"][prey6.size()], off)
		_tough(p6, 200.0)
		prey6.append(p6)
	await _wait(50)
	await _shot("6_team_fight")
	await _zoom("6_team_fight", _me() + Vector2(100, 20), Vector2(400, 220))
	await _wait(25)
	await _zoom("6_team_fight_b", _me() + Vector2(100, 20), Vector2(400, 220))
	tr6.call(&"hurt", 1, 99.0)
	await _wait(20)
	await _shot("6_asleep", true)
	await _zoom("6_asleep", _me() + Vector2(100, 20), Vector2(400, 220))
	for n in tuning.card_trainer_levels[3]:
		tr6.call(&"credit", 0)
	(tr6.get(&"team") as Array)[0]["wave"] = 0.2
	await _wait(16)
	await _shot("6_lv5", true)
	await _zoom("6_lv5", _me() + Vector2(100, 20), Vector2(400, 220))
	await _wait(10)
	await _zoom("6_lv5_wave", _me() + Vector2(100, 20), Vector2(400, 220))

	# 7. ALPHA: Trainer over Transform, the beast in the shape of the LV 5 beetle, the team in a frenzy.
	await _boot()
	_game.card.slot_in("trainer", 0, 2)
	_game.card.slot_in("transform", 1, 2)
	await _settle()
	var tr7: RefCounted = _game.card.module("trainer")
	var t7: RefCounted = _game.card.module("transform")
	await _catch(tr7, "beetle", Vector2(60, 0), 14)
	await _catch(tr7, "spy", Vector2(-60, 0), 5)
	await _catch(tr7, "worm", Vector2(0, 70), 2)
	for off: Vector2 in [Vector2(230, -30), Vector2(-240, 70)]:
		var p7 := await _foe("trojan", off)
		_tough(p7, 300.0)
	await _aim(Vector2(200, 0))
	await _beast(t7)
	await _wait(30)
	await _shot("7_alpha", true)
	await _zoom("7_alpha", Vector2.INF, Vector2(400, 240))
	t7.call(&"swipe", Vector2.RIGHT)
	await _wait(1)
	await _zoom("7_alpha_swipe", Vector2.INF, Vector2(400, 240))

	print("[monster_shots] done")
	quit(0)
