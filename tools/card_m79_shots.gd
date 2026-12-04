extends SceneTree
## M79 (v15 stages_design.md 3, PLAN 0.16.2): stage 2, THE HEAP. A real window at 1920x1080;
## each shot also saves the room cropped (and the tower or the minimap when they matter).
##
##   godot --path . -s tools/card_m79_shots.gd -- [out_dir] [--seed=N]
##
##   a_heap_room    stage 2's start room: the heap floor, the RAM-stick walls, the 5 x 3 minimap
##   b_fight_*      a fight with each enemy: a grown leak and its puddles, the racers' LANEs, the
##                  collector with its LCD count, the fork's SPOTs and threads, the pointer's
##                  crosshair, an awake mimic, a dormant mimic chip beside a real loose chip
##   c_deadlock     one racer killed: the other's hourglass
##   c_pointer      the pointer's magenta crosshair where the player stood
##   d_kernel       stage 3's monolith walls (the kernel look, baked on the same room)
##   e_offline      a module knocked offline: the static on its widget, the red countdown
##   f_reduce       reduce_flashing: the same fight, steady marks
## M79b:
##   g_warden       the Warden in the elite room: the ring of cyan plates turning, a stopped shot
##   g_warden_plant ...planted: the red spokes out of the gaps, then its streams
##   g_warden_crack ...a plate cracked off (wider gaps)
##   h_defrag       DEFRAG in the boss room, crawling (the lit block, the bar, its name)
##   h_volley       ...the side volley's flank ticks
##   h_bite         ...the bite's LANE
##   h_open         ...the head open (the light at the tail)
##   i_bar          phase 2: the WALL BAR filling, its gaps dark holes
##   i_sweep        ...the row sliding across
##   j_worms        phase 3: four short worms
## M79c (`--defrag`: only these, then quit):
##   k_crawl_0..5   DEFRAG crawling, six frames in a row (every part a few px on, none jumping)
##   k_bite_tell    a bite aimed slant-wise at a corner: the wind-up, its lane clamped to the floor
##   k_bite_0..3    ...the strike, frame by frame, easing into the lane's end by the wall
##   k_bite_end     ...after it: the body caught up, still in the room
##
## Never opens the save (the run scene does not). A hard timer quits the tool whatever happens.

const HARD_QUIT := 150.0
var _dir := "res://.check/m79/shots"
var _seed := 7
var _defrag_only := false
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m79_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _phys(frames: int) -> void:
	for i in frames:
		await physics_frame


func _shot(name: String, tower := false, minimap := false) -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s.png" % [_dir, name]
	print("[m79_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])
	var at: Vector2 = _game._ui.position
	var k := int(_game.k)
	var room_at: Vector2i = _game.room_at
	var stage_room: GDScript = load("res://card/stage_room.gd")
	var size := Vector2i(int(stage_room.get(&"cols")) * 16, int(stage_room.get(&"rows")) * 16)
	var crop := Rect2i(Vector2i(at) + room_at * k, size * k).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	image.get_region(crop).save_png("%s/%s_room.png" % [_dir, name])
	if tower:
		var part := image.get_region(Rect2i(Vector2i(at), Vector2i(112 * k, 300 * k)).intersection(Rect2i(Vector2i.ZERO, image.get_size())))
		part.resize(part.get_width() * 2, part.get_height() * 2, Image.INTERPOLATE_NEAREST)
		part.save_png("%s/%s_tower.png" % [_dir, name])
	if minimap:
		var o: Vector2i = _game.hud.call(&"map_origin")
		var kp: GDScript = load("res://systems/skins/art/kit_props.gd")
		var g: Vector2i = _game.stage.grid
		var ms: Vector2i = kp.call(&"minimap_size", g.x, g.y)
		var mr := Rect2i(Vector2i(at) + o * k - Vector2i(8, 8) * k, (ms + Vector2i(16, 16)) * k).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
		var part2 := image.get_region(mr)
		part2.resize(part2.get_width() * 2, part2.get_height() * 2, Image.INTERPOLATE_NEAREST)
		part2.save_png("%s/%s_map.png" % [_dir, name])
	return image


func _clear() -> void:
	for round_n in 3:
		for e in get_nodes_in_group(&"enemy"):
			_kill(e)
		await _wait(6)


func _kill(e: Node) -> void:
	for c in e.get_children():
		if c.has_method(&"kill") and c.has_method(&"heal") and not bool(c.get(&"dead")):
			c.call(&"kill", load("res://core/damage_info.gd").call(&"make", 999.0, &"projectile", &"player", (e as Node2D).global_position))


func _boot(modules: Array = [], room := "") -> void:
	if is_instance_valid(_game):
		_game.queue_free()
		await _wait(3)
	root.get_node("RunState").call(&"clear_pauses")
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = _seed
	script.next_stage_no = 2
	script.next_room = room
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(10)
	root.get_node("RunState").invincible = true
	if room == "":
		await _clear()
	for i in modules.size():
		var part := String(modules[i]).split(":")
		_game.card.slot_in(part[0], i, int(part[1]) if part.size() > 1 else 0)
	_game.tower.time_shift += 5000
	await _wait(8)


func _floor_mid() -> Vector2:
	var sr: GDScript = load("res://card/stage_room.gd")
	return (sr.call(&"floor_rect") as Rect2).get_center()


func _spawn(id: String, at: Vector2) -> Node:
	var foes: GDScript = load("res://card/heap/heap_foes.gd")
	return foes.call(&"spawn", id, at)


## The fight: one of each, placed so their tells show at once.
func _fight() -> Dictionary:
	var mid := _floor_mid()
	var p: Node2D = _game.player
	p.global_position = mid + Vector2(-40, 40)
	var out := {}
	out["leak"] = _spawn("leak", mid + Vector2(-330, -150))
	out["racers"] = _spawn("racers", mid + Vector2(60, -230))
	out["collector"] = _spawn("collector", mid + Vector2(330, 150))
	out["fork"] = _spawn("fork", mid + Vector2(-380, 170))
	out["pointer"] = _spawn("pointer", mid + Vector2(380, -130))
	out["mimic"] = _spawn("mimic", mid + Vector2(160, 200))
	await _phys(2)
	var leak: Node = out["leak"]
	leak.call(&"grow")
	leak.call(&"grow")
	for d: Vector2 in [Vector2(-280, -90), Vector2(-220, -40), Vector2(-160, 10)]:
		(leak.get(&"puddles") as Array).append(mid + d)
	# Bits near the collector (it eats some), a dormant mimic chip and a real loose chip.
	for i in 6:
		_game.call(&"_drop", &"gem", mid + Vector2(260 + i * 14, 60))
	var r: Object = _game.call(&"room")
	r.set(&"loose", {"mimic": false, "pick": 2, "col": 4, "row": 9})
	_game.call(&"_loose_chip", r)
	r.set(&"loose", {"mimic": true, "pick": 5, "col": 16, "row": 9})
	_game.call(&"_loose_chip", r)
	return out


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
		elif a == "--defrag":
			_defrag_only = true
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	await _wait(6)

	if _defrag_only:
		await _defrag_motion()
		quit(0)
		return

	# a. Stage 2's start room and its map.
	await _boot(["anticipation", "auto_fire"])
	await _wait(20)
	print("[m79_shots] stage ", _game.stage_no, " rooms ", _game.stage.rooms.size(), " grid ", _game.stage.grid)
	await _shot("a_heap_room", false, true)

	# b. The fight, at three moments.
	var f := await _fight()
	await _phys(40)
	await _shot("b_fight_1")
	await _phys(50)
	await _shot("b_fight_2")
	await _phys(50)
	await _shot("b_fight_3")
	await _phys(50)
	await _shot("b_fight_4")

	# c. One racer killed: the other deadlocks under its hourglass.
	var one: Node = f["racers"]
	if is_instance_valid(one):
		var two: Node = one.get(&"partner")
		_kill(one)
		await _phys(10)
		print("[m79_shots] deadlocked ", two.call(&"deadlocked") if is_instance_valid(two) else "gone")
	await _shot("c_deadlock")

	# c2. The pointer alone: the player walks, the crosshair lands where it stood.
	await _clear()
	var mid := _floor_mid()
	var ptr := _spawn("pointer", mid + Vector2(420, -160))
	_game.player.global_position = mid + Vector2(-200, 80)
	for i in 400:
		await _phys(1)
		if i % 20 == 0:
			_game.player.global_position = mid + Vector2(-200 + (i % 80) * 3, 80)
		if is_instance_valid(ptr) and not (ptr.get(&"marks") as Array).is_empty():
			break
	_game.player.global_position = mid + Vector2(60, 200)
	await _phys(6)
	await _shot("c_pointer")

	# d. Stage 3's monolith walls on this room.
	await _clear()
	_game.room_view.call(&"forget")
	_game.room_view.set(&"biome", "kernel")
	_game.call(&"enter_room", _game.current, "")
	await _wait(30)
	await _shot("d_kernel")

	# e. A module knocked offline.
	await _boot(["anticipation", "auto_fire", "booster", "slow_motion"])
	_game.card.call(&"knock_offline", 1)
	await _wait(4)
	await _shot("e_offline", true)
	_game.card.call(&"tick_offline", 3.0)
	await _wait(2)
	await _shot("e_offline_late", true)

	# g. The Warden.
	await _boot(["anticipation"], "elite")
	await _wait(10)
	var w: Node = null
	for e in get_nodes_in_group(&"enemy"):
		if e.get(&"heap_kind") == "warden":
			w = e
	print("[m79_shots] warden ", w != null)
	if w != null:
		_game.player.global_position = (w as Node2D).global_position + Vector2(0, 260)
		await _phys(30)
		var hp: Node = w.get_node(^"Health")
		var g: float = (w.call(&"gaps") as Array)[0]
		var plate := g + PI / int(w.get(&"plates"))
		hp.call(&"take", load("res://core/damage_info.gd").call(&"make", 1.0, &"projectile", &"player", (w as Node2D).global_position + Vector2.from_angle(plate) * 60.0))
		await _wait(1)
		await _shot("g_warden")
		for i in 600:
			await _phys(1)
			if int(w.get(&"ward")) == 1 and float(w.get_node(^"Visual").get(&"telegraph")) > 0.6:
				break
		await _shot("g_warden_plant")
		for i in 60:
			await _phys(1)
			if int(w.get(&"ward")) == 2 and int(w.get(&"packets")) >= 6:
				break
		await _phys(4)
		await _shot("g_warden_stream")
		hp.set(&"hp_ratio", 0.45)
		await _phys(4)
		await _shot("g_warden_crack")

	# h-j. DEFRAG in the boss room.
	await _boot(["anticipation"], "boss")
	await _wait(10)
	var d: Node = _game.boss
	print("[m79_shots] defrag ", d)
	if d != null:
		_game.player.global_position = _floor_mid() + Vector2(0, 60)
		await _phys(40)
		await _shot("h_defrag")
		for i in 600:
			await _phys(1)
			if int(d.get(&"act")) == 1:
				break
		await _phys(10)
		await _shot("h_volley")
		for i in 600:
			await _phys(1)
			if int(d.get(&"act")) == 2:
				break
		await _phys(25)
		await _shot("h_bite")
		d.set(&"open_left", 2.0)
		await _phys(2)
		await _shot("h_open")
		d.get_node(^"Health").set(&"hp_ratio", 0.59)
		for i in 600:
			await _phys(1)
			if int(d.get(&"act")) == 6 and float(d.get(&"_left")) < 0.4:
				break
		await _shot("i_bar")
		for i in 200:
			await _phys(1)
			if int(d.get(&"act")) == 7:
				break
		await _phys(40)
		await _shot("i_sweep")
		d.get_node(^"Health").set(&"hp_ratio", 0.24)
		for i in 600:
			await _phys(1)
			if int(d.get(&"act")) == 9:
				break
		await _phys(60)
		await _shot("j_worms")

	# f. reduce_flashing: the fight's marks steady.
	var save: GDScript = load("res://core/save_game.gd")
	(save.call(&"state").settings as Dictionary)["reduce_flashing"] = true
	await _boot(["anticipation"])
	await _fight()
	await _phys(60)
	await _shot("f_reduce")
	(save.call(&"state").settings as Dictionary)["reduce_flashing"] = false
	quit(0)


## M79c: DEFRAG's motion, frame by frame (the crawl; a bite clamped by a corner).
func _defrag_motion() -> void:
	await _boot(["anticipation"], "boss")
	await _wait(10)
	var d: Node2D = _game.boss
	print("[m79_shots] defrag ", d)
	if d == null:
		return
	var mid := _floor_mid()
	_game.player.global_position = mid + Vector2(0, 60)
	for i in 600:
		await _phys(1)
		if int(d.get(&"act")) == 0 and float(d.get(&"_left")) < 1.0:
			break
	for i in 6:
		print("[m79_shots] crawl %d head %s" % [i, d.global_position])
		await _shot("k_crawl_%d" % i)
	# The bite: the player stands off the head toward its nearest corner (the reach is clamped).
	for i in 1200:
		var toward := Vector2(signf(d.global_position.x - mid.x), signf(d.global_position.y - mid.y))
		_game.player.global_position = d.global_position + toward * Vector2(150, 110)
		await _phys(1)
		if int(d.get(&"act")) == 2 and float(d.get(&"_left")) < 0.15:
			break
	await _shot("k_bite_tell")
	for i in 200:
		await _phys(1)
		if int(d.get(&"act")) == 3:
			break
	for i in 4:
		await _phys(3)
		print("[m79_shots] bite %d head %s lane %s" % [i, d.global_position, d.get(&"lane")])
		await _shot("k_bite_%d" % i)
	for i in 120:
		await _phys(1)
		if int(d.get(&"act")) != 3:
			break
	await _phys(30)
	print("[m79_shots] bite end head %s" % d.global_position)
	await _shot("k_bite_end")
