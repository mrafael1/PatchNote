extends SceneTree
## M108: windowed captures of the Katana and the Parry modules and of ONE CUT, for the builder to
## look at (modelled on card_module_shots.gd).
##
##   godot --path . -s tools/card_blade_shots.gd -- [out_dir] [--seed=N] [--size=WxH]
##
## Never opens the save (the run scene does not). The tower with each module in each state (the
## whole frame, and the tower alone at twice the size), the blade at the hip (facing right, left),
## the slash and its lunge, a kill that refreshes the dash, the long dash, the sword wave, the Parry's arc, a shot sent back, the Overdrive's trail, ONE CUT.
## A hard timer quits the tool whatever happens.

const HARD_QUIT := 170.0
const STATES := ["proto", "10", "oc"]
var _dir := "res://.check/m108"
var _seed := 7
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[blade_shots] hard quit")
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
	print("[blade_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])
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

	# 1. The tower: Katana and Parry in each state, at rest; then the edge recovering and mid-stance.
	for s in 3:
		await _boot()
		_game.card.slot_in("katana", 0, s)
		_game.card.slot_in("parry", 1, s)
		await _wait(30)
		await _settle()
		await _shot("1_tower_%s_rest" % STATES[s], true)
		var k: RefCounted = _game.card.module("katana")
		var p: RefCounted = _game.card.module("parry")
		await _aim(Vector2(200, 0))
		k.call(&"swing", Vector2.RIGHT)
		await _wait(8)   # the edge a third recovered
		await _enemy_shot(Vector2(40, -10), Vector2(-20, 0), _me() + Vector2(600, 0))
		p.set(&"pressed", true)
		await _wait(4)
		await _shot("1_tower_%s_live" % STATES[s], true)

	# 2. The blade at the hip, behind the body (M108.5: facing right, left, aiming up and down), the
	# slash drawn from it with its lunge, the hit's frame, the way back, a kill.
	await _boot()
	_game.card.slot_in("katana", 0, 0)
	await _settle()
	var k2: RefCounted = _game.card.module("katana")
	await _aim(Vector2(200, 0))
	await _wait(20)
	await _shot("2_rest_right")
	await _aim(Vector2(-200, -40))
	await _wait(20)
	await _shot("2_rest_left")
	await _aim(Vector2(200, 0))
	await _wait(4)
	await _aim(Vector2(60, -200))
	await _wait(20)
	await _shot("2_rest_up")
	await _aim(Vector2(60, 200))
	await _wait(20)
	await _shot("2_rest_down")
	# M108.7: the ready shine: a slash in the air, then the edge back (the glint on the sheath, the star).
	await _aim(Vector2(200, 0))
	k2.call(&"swing", Vector2.RIGHT)
	await _wait(26)
	_game.loadout().current().ready_in = 0.0
	await _wait(3)
	await _shot("2_ready_a")
	await _wait(4)
	await _shot("2_ready_b")
	await _wait(6)
	await _shot("2_ready_c")
	await _wait(30)
	await _foe("beetle", Vector2(120, -30))
	await _foe("trojan", Vector2(110, 58))
	await _aim(Vector2(200, 0))
	k2.call(&"swing", Vector2.RIGHT)
	await _wait(1)   # the hit's frame: the freeze holds it
	await _shot("2_slash_hit")
	await _wait(3)   # mid-lunge, the blade across the front
	await _shot("2_slash_mid")
	await _wait(3)
	await _shot("2_slash_end")
	await _wait(10)   # the beetle died of it: the kill's ring and sparks
	await _shot("2_kill")
	await _wait(4)
	await _shot("2_slash_back")
	await _aim(Vector2(-200, 0))
	await _foe("trojan", Vector2(-110, 0))
	_game.loadout().current().ready_in = 0.0
	k2.call(&"swing", Vector2.LEFT)
	await _wait(4)
	await _shot("2_slash_left")

	# 2c. M108.5: the slash's stroke, every frame as a still (the growth, the whole stroke, the
	# fade): the prototype's above, the overclocked one's below, as the game draws them (x3).
	await _boot()
	_game.card.slot_in("katana", 0, 0)
	await _settle()
	var mods3: GDScript = load("res://systems/skins/art/kit_mods3.gd")
	var art: GDScript = load("res://systems/skins/art/kit_art.gd")
	var tun := root.get_node(^"Tuning")
	var r2c := roundi(float(tun.get(&"card_katana_reach")) / 3.0)
	var span2c := roundi(float(tun.get(&"card_katana_arc_deg")))
	var stills: Array[Node] = []
	for hot in 2:
		for f in int(mods3.get(&"SLASH_FRAMES")):
			var sp := Sprite2D.new()
			sp.texture = art.call(&"tex_of", "slash|%d|%d|%d|%d" % [r2c, span2c, f, hot], func() -> RefCounted: return mods3.call(&"slash", r2c, span2c, f, hot == 1))
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sp.scale = Vector2(3, 3)
			sp.z_index = 20
			sp.global_position = _me() + Vector2(-600 + f * 232, -150 if hot == 0 else 140)
			(_game.world as Node).add_child(sp)
			stills.append(sp)
	await _wait(4)
	await _shot("2c_slash_frames")
	for sp in stills:
		sp.queue_free()
	# The same in play, no enemy (no freeze): three moments of a prototype slash, then an overclocked one.
	await _aim(Vector2(200, 0))
	var k2c: RefCounted = _game.card.module("katana")
	k2c.call(&"swing", Vector2.RIGHT)
	await _wait(2)
	await _shot("2c_play_proto_a")
	await _wait(3)
	await _shot("2c_play_proto_b")
	await _wait(5)
	await _shot("2c_play_proto_c")
	await _wait(40)
	await _aim(Vector2(-200, 0))
	_game.loadout().current().ready_in = 0.0
	k2c.call(&"swing", Vector2.LEFT)
	await _wait(4)
	await _shot("2c_play_proto_left")
	await _boot()
	_game.card.slot_in("katana", 0, 2)
	await _settle()
	await _aim(Vector2(200, 0))
	var k2d: RefCounted = _game.card.module("katana")
	k2d.call(&"swing", Vector2.RIGHT)
	await _wait(2)
	await _shot("2c_play_oc_a")
	await _wait(3)
	await _shot("2c_play_oc_b")

	# 3. 1.0: a kill by the blade brings the dash back (the ring under the player, the widget's
	# lamp), then the long dash.
	await _boot()
	_game.card.slot_in("katana", 0, 1)
	await _settle()
	var k3: RefCounted = _game.card.module("katana")
	var dasher3: Node = load("res://core/component.gd").find(_game.player, load("res://components/dasher.gd"))
	await _foe("beetle", Vector2(90, 0))
	await _aim(Vector2(300, 0))
	dasher3.set(&"_cooldown_left", 1.0)
	await _wait(4)
	await _shot("3_dash_cooling", true)
	k3.call(&"swing", Vector2.RIGHT)
	await _wait(6)
	await _shot("3_kill_refresh", true)
	await _wait(30)
	for i in 3:
		await _foe("trojan", Vector2(60 + i * 44, 0))
	dasher3.call(&"try_dash", Vector2.RIGHT)
	await _wait(9)
	await _shot("3_long_dash")
	await _wait(20)
	await _shot("3_long_dash_after", true)

	# 3b. M108.4: slash, dash, slash: the dash gives the slash back (the card's edge bar full again).
	await _boot()
	_game.card.slot_in("katana", 0, 0)
	await _settle()
	var k3b: RefCounted = _game.card.module("katana")
	var dasher3b: Node = load("res://core/component.gd").find(_game.player, load("res://components/dasher.gd"))
	await _foe("trojan", Vector2(250, 0))
	await _aim(Vector2(300, 0))
	k3b.call(&"swing", Vector2.RIGHT)
	await _wait(8)
	await _shot("3b_slash_recovering", true)
	dasher3b.call(&"try_dash", Vector2.RIGHT)
	await _wait(4)
	await _shot("3b_dash_edge_ready", true)
	await _wait(8)
	k3b.call(&"swing", Vector2.RIGHT)
	await _wait(3)
	await _shot("3b_second_slash")

	# 4. The sword wave (overclocked; M108.5: the slash's whole stroke flying off), at two distances,
	# an enemy on its centre line and one at the stroke's tip.
	await _boot()
	_game.card.slot_in("katana", 0, 2)
	await _settle()
	var k4: RefCounted = _game.card.module("katana")
	await _aim(Vector2(-300, 0))
	_game.player.global_position += Vector2(330, 0)
	await _wait(3)
	await _foe("trojan", Vector2(-420, 0))
	await _foe("beetle", Vector2(-400, 92))
	k4.call(&"swing", Vector2.LEFT)
	await _wait(8)
	await _shot("4_wave_near")
	await _wait(9)
	await _shot("4_wave_far")
	await _wait(6)
	await _shot("4_wave_hit")

	# 5. Parry: the arc of the stance, then a shot sent back.
	await _boot()
	_game.card.slot_in("parry", 0, 0)
	await _settle()
	var p5: RefCounted = _game.card.module("parry")
	var spy := await _foe("spy", Vector2(260, -40))
	await _aim(Vector2(260, -40))
	await _enemy_shot(Vector2(150, -24), Vector2(-120, 20), spy.global_position)
	p5.set(&"pressed", true)
	await _wait(5)
	await _shot("5_parry_arc")
	await _boot()
	_game.card.slot_in("parry", 0, 0)
	await _settle()
	p5 = _game.card.module("parry")
	spy = await _foe("spy", Vector2(260, -40))
	await _aim(Vector2(260, -40))
	await _enemy_shot(Vector2(46, -8), Vector2(-120, 20), spy.global_position)
	p5.set(&"pressed", true)
	await _wait(7)
	await _shot("5_parry_returned")
	await _wait(60)
	p5.set(&"pressed", true)
	await _wait(30)
	await _shot("5_parry_miss_cooldown", true)

	# 6. Overdrive (Parry overclocked): the trail while the player runs, the meter on the widget.
	await _boot()
	_game.card.slot_in("parry", 0, 2)
	await _settle()
	var p6: RefCounted = _game.card.module("parry")
	await _enemy_shot(Vector2(40, 0), Vector2(-60, 0), _me() + Vector2(500, 0))
	p6.set(&"pressed", true)
	await _wait(20)
	Input.action_press(&"move_right")
	await _wait(18)
	await _shot("6_overdrive", true)
	Input.action_release(&"move_right")

	# 7. ONE CUT: the parry sends the player dashing through the attacker to its back, then the strike.
	await _boot()
	_game.card.slot_in("katana", 0, 2)
	_game.card.slot_in("parry", 1, 2)
	await _settle()
	var p7: RefCounted = _game.card.module("parry")
	var foe7 := await _foe("trojan", Vector2(190, -30))
	await _aim(Vector2(190, -30))
	await _shot("7_one_cut_before")
	await _enemy_shot(Vector2(40, -6), Vector2(-90, 14), foe7.global_position)
	p7.set(&"pressed", true)
	await _wait(4)
	await _shot("7_one_cut_dash")
	await _wait(5)
	await _shot("7_one_cut_strike")
	await _wait(10)
	await _shot("7_one_cut_after", true)

	# 8. The install plates (the hint over the room) of both.
	await _boot()
	_game.card.slot_in("katana", 0, 0)
	await _wait(100)
	await _shot("8_install_katana")
	_game.card.slot_in("parry", 1, 0)
	await _wait(100)
	await _shot("8_install_parry")
	quit()
