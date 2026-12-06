extends SceneTree
## M85 (PLAN 0.18, the stage restructure): windowed captures of the KEY STAGE (its start, an epic
## fight, a key on the floor, the armory door at 1/2 and open at 2/2), the armory and the arrival in
## STAGE 2 (the old first stage), the mascot's UPGRADE chip (offered, dragged onto a module, taken,
## refused on an overclocked one) and one fight room on Easy and on Normal (x2, the extras spread).
## A real window at 1920x1080.
##
##   godot --path . -s tools/card_m85_shots.gd -- [out_dir] [--seed=N]
##
## Writes into out_dir (default res://.check/m85), the art frame at 2x:
##   key_start.png            the run's start: the KEY STAGE's start room, the door's 0/2 plate
##   key_epic_fight.png       an epic room's fight (the virus elite and its adds)
##   key_drop.png             the epic down: the stage key on the floor
##   key_door_1of2.png        back in the start room with one key: the plate and the HUD at 1/2
##   key_door_2of2_open.png   both keys: the door slid open, 2/2
##   armory_stage2.png        the KEY STAGE's armory, its door's sign STAGE 2
##   stage2_start.png         the old first stage, the mascot's "STAGE 2. STAY SHARP."
##   upgrade_offered.png      the UPGRADE chip thrown into the room
##   upgrade_drag.png         ...held over the prototype in bay 1
##   upgrade_taken.png        ...dropped: that module one state up
##   upgrade_refused.png      ...dropped on the overclocked one: refused, the chip back in the room
##   room_easy.png / room_normal_x2.png   the same room, the same seed
## Never opens the save (the run scene does not). A hard timer quits the tool whatever happens.

const HARD_QUIT := 240.0
var _dir := "res://.check/m85"
var _seed := 11
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m85_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _real(s: float) -> void:
	var until := Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame


func _x(img: Image, z: int) -> Image:
	var c := img.duplicate() as Image
	c.resize(c.get_width() * z, c.get_height() * z, Image.INTERPOLATE_NEAREST)
	return c


func _save(img: Image, name: String) -> void:
	var p := "%s/%s.png" % [_dir, name]
	print("[m85_shots] %s (%d) %dx%d" % [p, img.save_png(p), img.get_width(), img.get_height()])


## The art frame, sampled back to native art px.
func _native() -> Image:
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	var k := int(_game.k)
	var at := Vector2i(_game._ui.position)
	var art: Vector2i = _game.art
	var out := Image.create(art.x, art.y, false, Image.FORMAT_RGBA8)
	for y in art.y:
		for x in art.x:
			out.set_pixel(x, y, shot.get_pixel(mini(at.x + x * k + k / 2, shot.get_width() - 1), mini(at.y + y * k + k / 2, shot.get_height() - 1)))
	return out


func _shot(name: String) -> void:
	_save(_x(await _native(), 2), name)


func _rs() -> Node:
	return root.get_node("RunState")


func _boot(stage_n := 0, level := 0) -> void:
	if is_instance_valid(_game):
		_game.queue_free()
		await _wait(3)
	_rs().call(&"clear_pauses")
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = _seed
	script.next_room = ""
	script.next_stage_no = stage_n
	script.next_difficulty = level
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(10)
	_rs().invincible = true


func _kill_all() -> void:
	for round_n in 3:
		for e in get_nodes_in_group(&"enemy"):
			for c in e.get_children():
				if c.has_method(&"kill") and c.has_method(&"heal") and not bool(c.get(&"dead")):
					c.call(&"kill", load("res://core/damage_info.gd").call(&"make", 999.0, &"projectile", &"player", (e as Node2D).global_position))
		await _wait(6)
	for p in get_nodes_in_group(&"enemy_projectile"):
		p.queue_free()


func _settle() -> void:
	_game.tower.time_shift += 5000
	await _wait(8)
	_game.tower.time_shift += 2000
	await _wait(6)
	if is_instance_valid(_game.install_fx):
		_game.install_fx.queue_free()


func _key_stage() -> void:
	await _boot(0)
	await _real(0.6)
	print("[m85_shots] key stage: stage_no %d, rooms %d, keys %d/%d" % [int(_game.stage_no), _game.stage.rooms.size(), int(_game.keys),
		int(_game.stage.keys_needed)])
	await _shot("key_start")
	var epics: Array[int] = []
	for r: Object in _game.stage.rooms:
		if String(r.get(&"kind")) == "elite":
			epics.append(int(r.get(&"index")))
	for n in 2:
		var west := int((_game.stage.rooms[epics[n]].get(&"cell") as Vector2i).x) == 0
		_game.enter_room(epics[n], "e" if west else "w")
		if n == 0:
			await _real(1.6)   # the epic walks in, winds up its ring
			_game.world.process_mode = Node.PROCESS_MODE_DISABLED
			await _wait(2)
			print("[m85_shots] epic fight: %d enemies" % get_nodes_in_group(&"enemy").size())
			await _shot("key_epic_fight")
			_game.world.process_mode = Node.PROCESS_MODE_PAUSABLE
		else:
			await _wait(4)
		await _kill_all()
		await _real(0.5)
		if n == 0:
			_game.perch.line = ""
			await _shot("key_drop")
		root.get_node("EventBus").pickup_taken.emit(&"gem", &"stagekey")
		for p in get_nodes_in_group(&"pickup"):
			if StringName(p.get(&"weapon_id")) == &"stagekey":
				p.queue_free()
		_game.offer = {}
		_game.offer_view.show_offer({})
		_game.enter_room(_game.stage.start, "w" if west else "e")
		await _real(0.5)
		if n == 0:
			_game._bump_at = -100000
			_game.try_door("n")
			await _real(0.15)
			print("[m85_shots] 1/2: keys %d, door shut %s" % [int(_game.keys), str(_game.room_view.door_shut("n"))])
			await _shot("key_door_1of2")
	_game.try_door("n")
	await _real(0.7)
	print("[m85_shots] 2/2: keys %d, door shut %s" % [int(_game.keys), str(_game.room_view.door_shut("n"))])
	await _shot("key_door_2of2_open")
	_game.open_terminal()
	await _real(0.6)
	_game.perch.line = ""
	await _shot("armory_stage2")
	_game._on_deployed()
	await _real(0.5)
	print("[m85_shots] next: stage_no %d, line '%s'" % [int(_game.stage_no), String(_game.perch.line)])
	await _shot("stage2_start")


func _upgrade() -> void:
	await _boot(1)
	await _kill_all()
	_game.card.slot_in("booster", 0, 0)
	_game.card.slot_in("gold", 1, 2)
	_game.card.slot_in("lucky_7", 2, 1)
	await _settle()
	_game.perch.line = ""
	_game.offer_upgrade()
	await _real(1.0)
	await _shot("upgrade_offered")
	var chip0: Vector2 = _game.offer_chip_rect().get_center()
	_game.grab_offer(chip0)
	_game.drag_offer(_game.tower.bay_chip_at(0))
	await _wait(4)
	await _shot("upgrade_drag")
	_game.drop_offer(_game.tower.bay_chip_at(0))
	await _real(0.25)
	print("[m85_shots] taken: booster state %d, line '%s'" % [int(_game.card.at(0).state), String(_game.perch.line)])
	await _shot("upgrade_taken")
	await _real(1.5)
	_game.offer_upgrade()
	await _real(1.0)
	chip0 = _game.offer_chip_rect().get_center()
	_game.grab_offer(chip0)
	_game.drag_offer(_game.tower.bay_chip_at(1))
	await _wait(3)
	_game.drop_offer(_game.tower.bay_chip_at(1))
	await _real(0.2)
	print("[m85_shots] refused: gold state %d, offer up %s, line '%s'" % [int(_game.card.at(1).state), str(not _game.offer.is_empty()), String(_game.perch.line)])
	await _shot("upgrade_refused")


func _room(name: String, level: int) -> void:
	await _boot(1, level)
	var target: Object = null
	for r: Object in _game.stage.rooms:
		if String(r.get(&"kind")) == "normal" and int(r.get(&"depth")) >= 2:
			target = r
			break
	if target == null:
		target = _game.stage.rooms[1]
	_game.enter_room(int(target.get(&"index")), String((target.get(&"doors") as Dictionary).keys()[0]))
	await _real(0.35)
	_game.world.process_mode = Node.PROCESS_MODE_DISABLED   # the room holds still for the shot
	await _wait(2)
	print("[m85_shots] %s: room %d, %d enemies (own spawns %d)" % [name, int(target.get(&"index")), get_nodes_in_group(&"enemy").size(),
		(target.get(&"spawns") as Array).size()])
	await _shot(name)
	_game.world.process_mode = Node.PROCESS_MODE_PAUSABLE


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			_seed = int(a.substr(7))
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	await _wait(6)
	await _key_stage()
	await _upgrade()
	await _room("room_easy", 0)
	await _room("room_normal_x2", 1)
	print("[m85_shots] done")
	quit(0)
