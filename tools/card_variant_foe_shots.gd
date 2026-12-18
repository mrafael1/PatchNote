extends SceneTree
## M163: windowed captures of the M159 stages' own monsters (mockup v61), two moments a stage.
##
##   godot --path . -s tools/card_variant_foe_shots.gd -- [out_dir]
##
## Never opens the save (the run scene does not). A hard timer quits the tool whatever happens.

const SHOTS := [[1, "psu", ["fuse", "fuse", "surge"]], [2, "bin", ["temp", "crumple", "crumple"]], [4, "sandbox", ["tpose", "tpose", "gizmo"]], [5, "cloud", ["drizzle", "drizzle", "uplink"]]]
var _dir := "res://.check/m163"
var _game: Node


func _initialize() -> void:
	create_timer(240.0, true, false, true).timeout.connect(func() -> void: quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame
	await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	print("[foe_shots] %s %d" % [name, img.save_png("%s/%s.png" % [_dir, name])])


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and not args[0].begins_with("--"):
		_dir = args[0]
	(load("res://core/save_game.gd") as GDScript).call(&"go_inert")
	DisplayServer.window_set_size(Vector2i(1602, 900))
	await _wait(6)
	var script: GDScript = load("res://card/card_game.gd")
	var foes: GDScript = load("res://card/card_foes.gd")
	var room_s: GDScript = load("res://card/stage_room.gd")
	for s: Array in SHOTS:
		if is_instance_valid(_game):
			root.get_node("RunState").clear_pauses()
			_game.queue_free()
			await _wait(3)
		script.next_seed = 7
		script.next_stage_no = int(s[0])
		script.next_variant = String(s[1])
		_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
		root.add_child(_game)
		current_scene = _game
		await _wait(10)
		root.get_node("RunState").invincible = true
		for r in _game.stage.rooms:
			if r.kind == "normal" and not r.cleared:
				_game.enter_room(r.index, String(r.doors.keys()[0]))
				break
		await _wait(6)
		var kept := false
		for e in get_nodes_in_group(&"enemy"):
			if not kept:
				kept = true
				e.set_meta(&"card_sleep_until", 1e9)
				(e as Node2D).global_position = (room_s.call(&"floor_rect") as Rect2).position + Vector2(40, 40)
			else:
				e.queue_free()
		var mid: Vector2 = room_s.call(&"middle")
		_game.player.global_position = mid + Vector2(-260, 90)
		var ids: Array = s[2]
		for i in ids.size():
			var f: Node = foes.call(&"spawn", String(ids[i]), mid + Vector2(120 + i * 110, -120 + i * 110), int(s[0]), String(s[1]))
			if f != null:
				f.set_meta(&"card_sleep_until", 0.0)
		await _wait(110)
		await _shot("%s_a" % s[1])
		await _wait(75)
		await _shot("%s_b" % s[1])
		if s[1] == "psu":   # a FUSE's ring
			for e in get_nodes_in_group(&"enemy"):
				if e.get(&"card_look") is String and e.get(&"card_look") == "fuse":
					e.get_node("Health").call(&"take", load("res://core/damage_info.gd").call(&"make", 999.0, &"projectile", &"player", (e as Node2D).global_position))
			await _wait(14)
			await _shot("psu_c_fuse_ring")
	quit(0)
