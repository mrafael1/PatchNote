extends SceneTree
## M78a (PLAN 0.17, v16 "position is the combo"): the couplers and the drag-swap on the tower. A
## real window at 1920x1080; each shot also saves the tower cropped at 2x.
##
##   godot --path . -s tools/card_m78a_shots.gd -- [out_dir] [--seed=N]
##
##   a_rest         Slow motion over Anticipation (BULLET TIME's jumper), Evolve over Auto-fire
##                  (the orange conduit, the lime fold), the middle gap's bare headers
##   b_lift         M78a.1: Anticipation's chip lifted (1 px on its shadow), its bay the empty
##                  socket tray, its widget in place, unplugged (dimmed)
##   c_hover        its chip held over bay 4: a lime dashed jumper (would link), a red X (would
##                  break), the amber borders (would lose a link), all in the gaps / on the widgets
##   d_install_fly  the drop: both chips fly into their new bays (the real install's flight)
##   d_install_seat ...they seat (the shake, the pin sparks, the traces)
##   d_install_build ...the widgets power up (the frame, the panels)
##   d_settled      both installs over: the new jumper seated (CARD COUNTING)
##   e_fire_spark   BULLET TIME fires: the spark at the LED (it flares white)
##   f_fire_border  ...then Anticipation's border lights
##   g_name_tag     the mouse resting on a jumper: its combo's name
##   h_reduce       reduce_flashing: the fire keeps the LED lit, the chevrons steady
##
## Never opens the save (the run scene does not). A hard timer quits the tool whatever happens.

const HARD_QUIT := 120.0
var _dir := "res://.check/m78a/shots"
var _seed := 7
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m78a_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _real(s: float) -> void:
	var until := Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame


func _shot(name: String) -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s.png" % [_dir, name]
	print("[m78a_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])
	var at: Vector2 = _game._ui.position
	var k := int(_game.k)
	var part := image.get_region(Rect2i(Vector2i(at), Vector2i(112 * k, 300 * k)).intersection(Rect2i(Vector2i.ZERO, image.get_size())))
	part.resize(part.get_width() * 2, part.get_height() * 2, Image.INTERPOLATE_NEAREST)
	part.save_png("%s/%s_tower.png" % [_dir, name])
	return image


func _boot(layout: Array) -> void:
	if is_instance_valid(_game):
		_game.queue_free()
		await _wait(3)
	root.get_node("RunState").call(&"clear_pauses")
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = _seed
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(10)
	root.get_node("RunState").invincible = true
	# A cleared room: units may move.
	for round_n in 3:
		for e in get_nodes_in_group(&"enemy"):
			for c in e.get_children():
				if c.has_method(&"kill") and c.has_method(&"heal") and not bool(c.get(&"dead")):
					c.call(&"kill", load("res://core/damage_info.gd").call(&"make", 999.0, &"projectile", &"player", (e as Node2D).global_position))
		await _wait(6)
	for i in layout.size():
		var part := String(layout[i]).split(":")
		if part[0] != "":
			_game.card.slot_in(part[0], i, int(part[1]) if part.size() > 1 else 0)
	_game.tower.time_shift += 5000   # the installs are over
	await _wait(8)
	_game.tower.time_shift += 1000   # the jumpers' blinks too
	await _wait(4)


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	await _wait(6)
	var t: Object = null

	# a. Rest (the mockup's scene 1): BULLET TIME, a bare gap, Evolve's conduit over Auto-fire.
	await _boot(["slow_motion", "anticipation", "evolve:2", "auto_fire:2"])
	await _real(0.3)
	await _shot("a_rest")
	t = _game.tower

	# b. The lift: Anticipation in the mouse's hand.
	await _boot(["slow_motion", "anticipation", "booster", "path"])
	t = _game.tower
	var at1: Vector2 = t.call(&"bay_chip_at", 1)
	print("[m78a_shots] grab ", _game.call(&"grab", 1, at1))
	await _wait(3)
	await _shot("b_lift")

	# c. Hover over bay 4: CARD COUNTING would form in gap 2-3, BULLET TIME and the old CARD
	# COUNTING break, Slow motion and Anticipation would lose a link.
	var at3: Vector2 = t.call(&"bay_chip_at", 3)
	_game.call(&"drag_to", at3 + Vector2(-6, -4))
	await _wait(3)
	print("[m78a_shots] hint ", t.get(&"hint"))
	await _shot("c_hover")

	# d. The drop: the real install on both bays (M78a.1), at its flight, seat and build, then settled.
	_game.call(&"drop", at3 + Vector2(-6, -4))
	var anims: Dictionary = t.get(&"_anims")
	for d: int in anims.keys():
		anims[d]["t0"] = int(t.call(&"_now")) - 140
	await _wait(1)
	await _shot("d_install_fly")
	for d: int in anims.keys():
		anims[d]["t0"] = int(t.call(&"_now")) - 340
	await _wait(1)
	await _shot("d_install_seat")
	for d: int in anims.keys():
		anims[d]["t0"] = int(t.call(&"_now")) - 700
	await _wait(1)
	await _shot("d_install_build")
	t.set(&"time_shift", int(t.get(&"time_shift")) + 3000)
	await _wait(4)
	t.set(&"time_shift", int(t.get(&"time_shift")) + 1000)
	await _wait(3)
	await _shot("d_settled")

	# e/f. BULLET TIME fires: the spark at the LED, then the target's border.
	await _boot(["slow_motion", "anticipation", "booster", "gold"])
	t = _game.tower
	_game.call(&"combo_fired", "BULLET TIME", "slow_motion")
	var fires: Dictionary = t.get(&"_fires")
	fires[0]["t0"] = int(t.call(&"_now")) - 60
	await _wait(1)
	await _shot("e_fire_spark")
	_game.call(&"combo_fired", "BULLET TIME", "slow_motion")
	fires = t.get(&"_fires")
	fires[0]["t0"] = int(t.call(&"_now")) - 136   # the border shows 133..199 ms
	await _shot("f_fire_border")

	# g. The mouse resting on BULLET TIME's jumper.
	t.set(&"hover_gap", 0)
	await _wait(3)
	await _shot("g_name_tag")
	t.set(&"hover_gap", -1)

	# h. reduce_flashing: the fire keeps the LED lit; the conduit's chevrons are steady.
	var save: GDScript = load("res://core/save_game.gd")
	(save.call(&"state").settings as Dictionary)["reduce_flashing"] = true
	await _boot(["slow_motion", "anticipation", "evolve:2", "auto_fire:2"])
	_game.call(&"combo_fired", "BULLET TIME", "slow_motion")
	await _wait(2)
	await _shot("h_reduce")
	(save.call(&"state").settings as Dictionary)["reduce_flashing"] = false
	quit(0)
