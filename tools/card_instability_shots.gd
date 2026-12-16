extends SceneTree
## M145: windowed captures of SYSTEM INSTABILITY and BACKUP SAVE's reboot (mockup v50): a safe
## room with the floppy pip, the hit into danger (the spike), the steady split, the reboot's ink
## moment, its scan, the floppy breaking, the room after, the split with no backup left, and the
## split under reduce_flashing. Each shot also saves a 2x crop round the player ("_zoom") and one
## of the status bar ("_hud").
##
##   godot --path . -s tools/card_instability_shots.gd -- [out_dir]
##
## Real window at 1602 x 900. The save is inert (settings change in memory only). A hard timer
## quits the tool whatever happens.

const HARD_QUIT := 90.0
var _dir := "res://.check/m145/shots"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[card_instability_shots] hard quit")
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
	print("[card_instability_shots] %s (%d)" % [path, image.save_png(path)])
	if is_instance_valid(_game) and is_instance_valid(_game.player):
		var at: Vector2 = (_game.player as Node2D).get_global_transform_with_canvas().origin
		var box := Rect2i(Vector2i(at) - Vector2i(200, 170), Vector2i(400, 260)).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
		if box.has_area():
			var crop := image.get_region(box)
			crop.resize(crop.get_width() * 2, crop.get_height() * 2, Image.INTERPOLATE_NEAREST)
			crop.save_png("%s/%s_zoom.png" % [_dir, name])
		var hud := image.get_region(Rect2i(Vector2i.ZERO, Vector2i(image.get_width() / 2, 90)))
		hud.resize(hud.get_width() * 2, hud.get_height() * 2, Image.INTERPOLATE_NEAREST)
		hud.save_png("%s/%s_hud.png" % [_dir, name])


func _clear_foes() -> void:
	for e in get_nodes_in_group(&"enemy"):
		e.queue_free()
	for p in get_nodes_in_group(&"enemy_projectile"):
		p.queue_free()
	await _wait(4)


func _hearts(n: float) -> void:
	var h = _game.player.get_node("Health") if _game.player.has_node("Health") else null
	if h == null:
		for c in _game.player.get_children():
			if c.get_script() != null and c.get_script().get_global_name() == &"Health":
				h = c
	h.hp_ratio = n / h.max_hp()


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	var save_game: GDScript = load("res://core/save_game.gd")
	save_game.call(&"go_inert")
	var settings: Dictionary = save_game.call(&"state").settings
	settings["reduce_flashing"] = false
	DisplayServer.window_set_size(Vector2i(1602, 900))
	for i in 6:
		await process_frame
	(load("res://core/card_profile.gd") as GDScript).set(&"upgrades", {"backup": 0})
	var card_game: GDScript = load("res://card/card_game.gd")
	card_game.next_seed = 7
	card_game.next_stage_no = 1
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(30)
	root.get_node("RunState").invincible = true
	await _clear_foes()
	var room: GDScript = load("res://card/stage_room.gd")
	var foes: GDScript = load("res://card/card_foes.gd")
	var mid: Vector2 = room.floor_rect().get_center()
	_game.player.global_position = mid + Vector2(-200, 40)
	for i in 3:
		foes.spawn("beetle", mid + Vector2(220.0 + i * 90.0, -160.0 + i * 120.0), 1)
	await _wait(20)
	_hearts(2.0)
	await _wait(4)
	await _shot("1_safe_pip")
	# 2: the hit into danger: the spike (and the hurt vignette, the beep).
	_hearts(1.0)
	_game.hurt_fx.hit(Vector2(1, 0))
	await _wait(3)
	await _shot("2_into_danger")
	# 3: the steady split (past the spike, real time).
	await _wait(50)
	await _shot("3_danger_steady")
	# 4-7: the lethal hit, BACKUP SAVE's reboot.
	root.get_node("RunState").invincible = false
	var hit = (load("res://core/damage_info.gd") as GDScript).new()
	hit.amount = 99.0
	hit.faction = &"player"
	hit.pos = _game.player.global_position + Vector2(120, 0)
	var hp = null
	for c in _game.player.get_children():
		if c.get_script() != null and c.get_script().get_global_name() == &"Health":
			hp = c
	hp.take(hit)
	root.get_node("RunState").invincible = true
	await _wait(2)
	await _shot("4_reboot_ink")
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 140:
		await process_frame
	await _shot("5_reboot_scan")
	while Time.get_ticks_msec() - t0 < 360:
		await process_frame
	await _shot("6_floppy_breaks")
	await _wait(90)
	await _shot("7_after")
	# 8: no backup left, back to 1 heart: the split one step stronger.
	_hearts(1.0)
	await _wait(50)
	await _shot("8_no_net")
	# 9: reduce_flashing: a steady 1 px split.
	settings["reduce_flashing"] = true
	await _wait(10)
	await _shot("9_calm")
	settings["reduce_flashing"] = false
	save_game.call(&"go_inert")
	quit(0)
