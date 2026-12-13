extends SceneTree
## M117.6: windowed captures of the three feel items: the reload bar mid-reload, the PERFECT pop,
## a jam, the HOT LOOP bar, Slow motion 1.0 with the enemies still moving (two shots, 40 frames
## apart), and the PARRY BLINK parry look. Each shot also saves a 2x crop round the player ("_zoom").
##
##   godot --path . -s tools/card_feel_shots.gd -- [out_dir]
##
## Real window at 1602 x 900. Never opens the save (the run scene does not). The player is
## invincible. A hard timer quits the tool whatever happens.

const HARD_QUIT := 90.0
var _dir := "res://.check/m117_6/feel"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[card_feel_shots] hard quit")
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
	print("[card_feel_shots] %s (%d)" % [path, image.save_png(path)])
	if is_instance_valid(_game) and is_instance_valid(_game.player):
		var at: Vector2 = (_game.player as Node2D).get_global_transform_with_canvas().origin
		var box := Rect2i(Vector2i(at) - Vector2i(200, 170), Vector2i(400, 260)).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
		if box.has_area():
			var crop := image.get_region(box)
			crop.resize(crop.get_width() * 2, crop.get_height() * 2, Image.INTERPOLATE_NEAREST)
			crop.save_png("%s/%s_zoom.png" % [_dir, name])


func _clear_foes() -> void:
	for e in get_nodes_in_group(&"enemy"):
		e.queue_free()
	for p in get_nodes_in_group(&"enemy_projectile"):
		p.queue_free()
	await _wait(4)


func _empty_card() -> void:
	for i in 4:
		if _game.card.at(i) != null:
			_game.card.eject(i)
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
	await _clear_foes()
	var room: GDScript = load("res://card/stage_room.gd")
	var hot: GDScript = load("res://paths/survival/hot_reload.gd")
	var mid: Vector2 = room.floor_rect().get_center()
	_game.player.global_position = mid
	_game.card.slot_in("time_reload", 0, 0)
	await _wait(90)
	var lo = _game.loadout()
	var w = lo.current()
	# 1: the bar mid-reload: the marker just short of the gold zone.
	w.spend_round()
	_game.reload_now()
	await _wait(2)
	w.reload_ticks = int(hot.gold_from()) - 6
	await _wait(1)
	await _shot("1_bar_mid")
	# 2: pressed in the zone: PERFECT, the bar's white flash.
	w.reload_ticks = int(hot.gold_from()) + 1
	lo.press_reload()
	await _wait(2)
	await _shot("2_perfect_pop")
	await _wait(14)
	await _shot("2b_perfect_late")
	await _wait(60)
	# 3: a jam.
	w.spend_round()
	_game.reload_now()
	await _wait(2)
	w.reload_ticks = 2
	lo.press_reload()
	await _wait(3)
	await _shot("3_jam")
	await _wait(150)
	# 4: HOT LOOP: Infinite ammo with Time-reload, the bar runs by itself.
	_game.card.slot_in("infinite_ammo", 1, 0)
	await _wait(120)
	var tr = _game.card.module("time_reload")
	tr.set(&"ring_t", 0.55 * float(root.get_node("Tuning").card_combo_cycle_s))
	await _wait(1)
	await _shot("4_hot_loop")
	await _empty_card()
	# 5: Slow motion 1.0 held, three enemies still walking (two shots 40 frames apart).
	var foes: GDScript = load("res://card/card_foes.gd")
	_game.card.slot_in("slow_motion", 0, 1)
	await _wait(10)
	for i in 3:
		foes.spawn("beetle", mid + Vector2((i - 1.0) * 220.0, -260.0), 1)
	await _wait(60)
	var slow = _game.card.module("slow_motion")
	slow.set(&"held", true)
	await _wait(20)
	await _shot("5a_slow_1_0")
	await _wait(40)
	await _shot("5b_slow_1_0_later")
	slow.set(&"held", false)
	await _wait(10)
	await _clear_foes()
	await _empty_card()
	# 6: PARRY BLINK: Teleport with Parry, two enemy shots on the blink's line.
	_game.card.slot_in("teleport", 0, 0)
	_game.card.slot_in("parry", 2, 0)
	await _wait(60)
	_game.player.global_position = mid + Vector2(-200, 60)
	await _wait(4)
	var back: Vector2 = _game.player.global_position
	foes.shoot(back + Vector2(70, 0), Vector2(-1, 0), 20.0)
	foes.shoot(back + Vector2(150, -10), Vector2(-1, 0), 20.0)
	await _wait(2)
	var tp = _game.card.module("teleport")
	tp.set(&"charges", 3)
	tp.set(&"cooldown", 0.0)
	tp.call(&"blink", Vector2(1, 0))
	await _wait(1)
	await _shot("6_parry_blink")
	await _wait(3)
	await _shot("6b_parry_blink_later")
	quit(0)
