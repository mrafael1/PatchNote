extends SceneTree
## M106: windowed captures of the carrier: an enemy per boost kind holding a chip (tag outline,
## the chip over its head), the minimap's offer pip and Anticipation's door sign chip, then a
## carried chip on the floor after 0, 2 and 3 of its 4 reject hits.
##
##   godot --path . -s tools/card_carrier_shots.gd -- [out_dir]
##
## Real window at 1602 x 900. Never opens the save (the run scene does not). The player is
## invincible and stands still. A hard timer quits the tool whatever happens.

const HARD_QUIT := 60.0
var _dir := "res://.check/m106"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[card_carrier_shots] hard quit")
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
	print("[card_carrier_shots] %s (%d)" % [path, image.save_png(path)])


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
	_game.card.slot_in("anticipation", 0, 1)
	await _wait(90)
	# 1: the start room with Anticipation: door signs (a carrier's chip beside its plate) and the
	# minimap's pips. Every neighbour is made an offer room so a sign shows one.
	for side: String in _game.room().doors:
		var r = _game.stage.rooms[int(_game.room().doors[side])]
		r.offer = true   # whatever its kind: the capture needs a sign
		r.carry = {"id": "upgrade", "flavour": "upgrade", "line": ""}   # M106.1: the sign shows the core
	_game._offers_ahead(_game.room())
	_game.hud.queue_redraw()
	await _wait(60)
	await _shot("1_signs_map")
	# 2: four enemies, each carrying a chip of a boost kind (speed, fire, hp, big).
	for e in get_nodes_in_group(&"enemy"):
		e.queue_free()
	await _wait(4)
	var room: GDScript = load("res://card/stage_room.gd")
	var mid: Vector2 = room.floor_rect().get_center()
	var tile: float = 48.0
	_game.player.global_position = mid + Vector2(0, 4.0 * tile)
	var foes: GDScript = load("res://card/card_foes.gd")
	var ids := ["grapple", "quick_draw", "lucky_7", "gold", "upgrade"]
	var kinds := ["beetle", "spy", "worm", "glitch", "beetle"]
	for i in 5:
		var f: Node = foes.spawn(kinds[i], mid + Vector2((i - 2.0) * 4.0 * tile, -1.0 * tile), 1)
		await _wait(2)
		f.set_meta(&"card_sleep_until", 1e9)
		f.set_process(false)
		f.set_physics_process(false)
		_game.make_carrier(f, {"id": ids[i], "flavour": "plain"})
	await _wait(20)
	await _shot("2_carriers")
	for e in get_nodes_in_group(&"enemy"):
		e.queue_free()
	await _wait(4)
	# 3-5: a carried chip on the floor, then 2, then 3 hits.
	var spot := mid + Vector2(0, 0)
	_game.drop_at("lucky_7", _game.current, 0, spot)
	_game.dropped.back()["carrier"] = true
	_game.dropped.back()["hits"] = 0
	await _wait(40)
	await _shot("3_chip")
	for n in 3:
		var s := Node2D.new()
		s.add_to_group(&"player_projectile")
		_game.world.add_child(s)
		s.global_position = spot - Vector2(0, 51)
		await _wait(8)
		if n == 1:
			await _shot("4_two_hits")
	await _wait(10)
	await _shot("5_three_hits")
	quit(0)
