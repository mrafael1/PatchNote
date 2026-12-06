extends SceneTree
## M84 (PLAN 0.18, the friends playtest tweaks): windowed captures of the difficulty pick, the armory
## as a test range (the target dummy being shot, a weapon swap), one fight room on Easy, on Normal at
## x1.5 and at x2 (Tuning.card_normal_enemies set here only), and the Bank widget at each tier.
## A real window at 1920x1080.
##
##   godot --path . -s tools/card_m84_shots.gd -- [out_dir] [--seed=N]
##
## Writes into out_dir (default res://.check/m84), the art frame at 2x unless named:
##   pick_easy.png / pick_normal.png         the pick over the start room (Easy preselected / Normal)
##   armory_dummy_hit.png                    the dummy mid-hit (flash, wobble, the damage rising)
##   armory_dummy_x4.png                     ...its crop at 4x
##   armory_swap.png                         after the weapon swap (the other gun in hand, firing)
##   room_easy.png / room_normal_x1_5.png / room_normal_x2.png   the same room, the same seed
##   bank_<tier>.png                         the tower's top (the Bank in bay 1, overclocked) at 3x
## Never opens the save (the run scene does not; the pick's choice stays in memory). A hard timer
## quits the tool whatever happens.

const HARD_QUIT := 240.0
var _dir := "res://.check/m84"
var _seed := 11
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m84_shots] hard quit")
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
	print("[m84_shots] %s (%d) %dx%d" % [p, img.save_png(p), img.get_width(), img.get_height()])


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


func _rs() -> Node:
	return root.get_node("RunState")


func _boot(room := "", level := 0) -> void:
	if is_instance_valid(_game):
		_game.queue_free()
		await _wait(3)
	_rs().call(&"clear_pauses")
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = _seed
	script.next_room = room
	script.next_difficulty = level
	script.next_stage_no = 1   # M87: the old first stage (M85 put the KEY STAGE, no armory room, first)
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(10)
	_rs().invincible = true
	_game.perch.line = ""


func _kill_all() -> void:
	for round_n in 3:
		for e in get_nodes_in_group(&"enemy"):
			for c in e.get_children():
				if c.has_method(&"kill") and c.has_method(&"heal") and not bool(c.get(&"dead")):
					c.call(&"kill", load("res://core/damage_info.gd").call(&"make", 999.0, &"projectile", &"player", (e as Node2D).global_position))
		await _wait(6)


func _pick() -> void:
	await _boot()
	await _kill_all()
	_game.open_difficulty()
	await _wait(4)
	_save(_x(await _native(), 2), "pick_easy")
	_game.pick.move(1)
	await _wait(3)
	_save(_x(await _native(), 2), "pick_normal")
	_game.pick.take(0)
	await _wait(3)


func _armory() -> void:
	await _boot("terminal")
	var lo: Node = _game.loadout()
	lo.call(&"set_weapon", &"shotgun", 1)
	await _wait(3)
	var d: Node2D = _game.dummy
	var p: CharacterBody2D = _game.player
	p.global_position = d.global_position + Vector2(-200, -33)
	p.velocity = Vector2.ZERO
	var kit: Node = p.get_node_or_null(^"Kit")
	if kit != null:
		kit.set(&"aim", Vector2.RIGHT)
	for i in 3:
		lo.call(&"current").set(&"ready_in", 0.0)
		lo.call(&"try_fire", Vector2.RIGHT)
		await _wait(14)
	lo.call(&"current").set(&"ready_in", 0.0)
	lo.call(&"try_fire", Vector2.RIGHT)
	# Mid-hit: the flash lasts 90 ms, the wobble and the numbers longer.
	var hits := int(d.get(&"hits"))
	for i in 40:
		await process_frame
		if int(d.get(&"hits")) > hits:
			break
	var nat := await _native()
	print("[m84_shots] armory: dummy hits %d damage %.1f, gun %s rounds %d" % [int(d.get(&"hits")), float(d.get(&"damage")),
		String(lo.call(&"current").call(&"id")), int(lo.call(&"current").get(&"mag_left"))])
	_save(_x(nat, 2), "armory_dummy_hit")
	var at := Vector2i((d.global_position / 3.0).round()) + Vector2i(_game.room_at)
	_save(_x(nat.get_region(Rect2i(at.x - 80, at.y - 50, 120, 70)), 4), "armory_dummy_x4")
	# The weapon swap (the wheel's step, as the player's input reads it).
	p.get(&"input").set(&"_pending_step", 1)
	await _wait(4)
	await _real(0.5)
	lo.call(&"current").set(&"ready_in", 0.0)
	lo.call(&"try_fire", Vector2.RIGHT)
	await _wait(5)
	print("[m84_shots] armory: swapped to %s (slot %d), dummy hits %d" % [String(lo.call(&"current").call(&"id")), int(lo.get(&"active")), int(d.get(&"hits"))])
	_save(_x(await _native(), 2), "armory_swap")


func _room(name: String, level: int, mult: float) -> void:
	var tuning: Node = root.get_node("Tuning")
	var was := float(tuning.get(&"card_normal_enemies"))
	tuning.set(&"card_normal_enemies", mult)
	await _boot("", level)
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
	print("[m84_shots] %s: room %d, %d enemies (own spawns %d)" % [name, int(target.get(&"index")), get_nodes_in_group(&"enemy").size(),
		(target.get(&"spawns") as Array).size()])
	_save(_x(await _native(), 2), name)
	_game.world.process_mode = Node.PROCESS_MODE_PAUSABLE
	tuning.set(&"card_normal_enemies", was)


func _bank() -> void:
	await _boot()
	await _kill_all()
	_game.card.slot_in("bank", 0, 2)
	_game.tower.time_shift += 5000
	await _wait(8)
	_game.tower.time_shift += 2000
	await _wait(6)
	if is_instance_valid(_game.install_fx):
		_game.install_fx.queue_free()
	var bank: Object = _game.card.module("bank")
	for pair: Array in [["small_spender", 10], ["investor", 30], ["ranter", 80], ["crypto", 160]]:
		bank.set(&"balance", pair[1])
		await _wait(4)
		var nat := await _native()
		print("[m84_shots] bank %s: balance %d tier %d next %d" % [pair[0], int(bank.get(&"balance")), int(bank.call(&"tier")), int(bank.call(&"next_at"))])
		_save(_x(nat.get_region(Rect2i(0, 58, 102, 70)), 3), "bank_" + String(pair[0]))


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			_seed = int(a.substr(7))
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	await _wait(6)
	await _pick()
	await _armory()
	await _room("room_easy", 0, 1.5)
	await _room("room_normal_x1_5", 1, 1.5)
	await _room("room_normal_x2", 1, 2.0)
	await _bank()
	print("[m84_shots] done")
	quit(0)
