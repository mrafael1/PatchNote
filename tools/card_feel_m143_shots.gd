extends SceneTree
## M143: windowed captures of the boss's death weight and the rooms' floor marks and details.
##
##   godot --path . -s tools/card_feel_m143_shots.gd -- [out_dir] [--only=boss,calm,final,marks,rooms]
##
## boss: THE BOARD's boss killed: the flash frame, mid slow-motion, the crater it leaves.
## calm: the same under reduce_flashing (no flash; the slow-motion and a capped shake stay).
## final: the last stage's boss (the eject), mid slow-motion.
## marks: THE BOARD's elite room before its fight and after it (bits still down, then picked up).
## rooms: one emptied room's middle a stage, all seven (the floor details).
## Real window at 1602 x 900. Never opens the save (the run scene does not). The player is
## invincible. A hard timer quits the tool whatever happens.

const HARD_QUIT := 240.0
var _dir := "res://.check/shots_m143"
var _only: Array = []
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m143_shots] hard quit")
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
	print("[m143_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])


func _want(name: String) -> bool:
	return _only.is_empty() or name in _only


func _calm(on: bool) -> void:
	var settings: Dictionary = (load("res://core/save_game.gd") as GDScript).call(&"state").settings
	settings["reduce_flashing"] = on


func _boot(stage_no: int, room: String) -> void:
	if is_instance_valid(_game):
		root.get_node("RunState").clear_pauses()
		_game.queue_free()
		await _wait(3)
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = 7
	script.next_room = room
	script.next_stage_no = stage_no
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(10)
	root.get_node("RunState").invincible = true
	await _wait(30)


func _kill(e: Node) -> void:
	var h: Node = e.get(&"health")
	if h != null:
		h.call(&"kill", load("res://core/damage_info.gd").make(9999.0, &"projectile", &"player", (e as Node2D).global_position, &""))


func _boss() -> Node:
	for e in get_nodes_in_group(&"enemy"):
		if e.get(&"card_boss") == true:
			return e
	return null


func _boss_death(stage_no: int, tag: String) -> void:
	await _boot(stage_no, "boss")
	var room_script: GDScript = load("res://card/stage_room.gd")
	_game.player.global_position = room_script.middle() + Vector2(-330, 220)
	await _wait(150)   # past its entrance
	var b := _boss()
	if b == null:
		print("[m143_shots] no boss in stage %d" % stage_no)
		return
	(b as Node2D).global_position = room_script.middle() + Vector2(40, -20)
	await _wait(2)
	_kill(b)
	await process_frame
	await _shot("%s_1_flash" % tag)
	await _wait(14)
	await _shot("%s_2_slowmo" % tag)
	if tag == "final":
		return
	await _wait(150)
	for p in get_nodes_in_group(&"pickup"):
		p.queue_free()   # the bits, the core, the epic: the crater alone
	await _wait(4)
	await _shot("%s_3_crater" % tag)


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = Array(a.trim_prefix("--only=").split(","))
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(Vector2i(1602, 900))
	for i in 6:
		await process_frame
	var room_script: GDScript = load("res://card/stage_room.gd")

	if _want("boss"):
		_calm(false)
		await _boss_death(1, "boss")
	if _want("calm"):
		_calm(true)
		await _boss_death(1, "calm")
		_calm(false)
	if _want("final"):
		await _boss_death(6, "final")

	if _want("marks"):
		await _boot(1, "elite")
		_game.player.global_position = room_script.middle() + Vector2(-380, 240)
		await _wait(5)
		await _shot("marks_1_before")
		for n in 4:
			for e in get_nodes_in_group(&"enemy"):
				_kill(e)
			await _wait(8)
		await _wait(20)
		await _shot("marks_2_after_bits_down")
		for p in get_nodes_in_group(&"pickup"):
			if StringName(p.get(&"weapon_id")) != &"keycard":
				p.queue_free()
		await _wait(10)
		await _shot("marks_3_after")

	if _want("rooms"):
		for s in 7:
			for on in [false, true]:
				await _room(s, on)
		var marks: GDScript = load("res://card/floor_marks.gd")
		marks.details_on = true

	print("[m143_shots] done")
	quit(0)


## Stage `s`'s emptied room before the boss door, with or without the floor details.
func _room(s: int, on: bool) -> void:
	var room_script: GDScript = load("res://card/stage_room.gd")
	var marks: GDScript = load("res://card/floor_marks.gd")
	marks.details_on = on
	await _boot(s, "door")
	for e in get_nodes_in_group(&"enemy"):
		e.queue_free()   # no death: no marks, the floor alone
	for p in get_nodes_in_group(&"pickup"):
		p.queue_free()
	_game.player.global_position = room_script.middle() + Vector2(-420, 250)
	await _wait(30)
	await _shot("room_stage%d_%s" % [s, "details" if on else "plain"])
