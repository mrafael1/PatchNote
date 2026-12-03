extends SceneTree
## M74b: windowed captures of the walkable armory (at rest, a module bought onto the floor, a chip
## dragged to the upgrade machine, waiting in its socket with CONFIRM, the flash, the chip popped
## out), the overclocked chip (design A) on the tower and on the floor, and the acquiring plate
## of Time-reload, Auto-fire and Infinite ammo, for the builder to look at.
##
##   godot --path . -s tools/card_m74c_shots.gd -- [out_dir] [--seed=N]
##
## Never opens the save (the run scene does not). A hard timer quits the tool whatever happens.

const HARD_QUIT := 150.0
var _dir := "res://.check/m74c"
var _seed := 7
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m74c_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame
	await process_frame


func _shot(name: String) -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s.png" % [_dir, name]
	print("[m74c_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])
	return image


func _boot(modules: Array, room := "", settle := 120) -> void:
	if is_instance_valid(_game):
		_game.queue_free()
		await _wait(3)
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = _seed
	script.next_room = room
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	script.next_room = ""
	await _wait(10)
	root.get_node("RunState").invincible = true
	for spec: String in modules:
		var part := spec.split(":")
		_game.card.slot_in(part[0], -1, int(part[1]) if part.size() > 1 else 0)
	await _wait(settle)


func _crop(image: Image, name: String, r: Rect2i) -> void:
	image.get_region(r.intersection(Rect2i(Vector2i.ZERO, image.get_size()))).save_png("%s/%s.png" % [_dir, name])


func _tower(image: Image, name: String) -> void:
	_crop(image, name, Rect2i(0, 0, 420, image.get_height()))


## Stands the player at art px `p` of the room.
func _stand(p: Vector2) -> void:
	_game.player.global_position = p * float(_game.WORLD_PX)
	_game.player.velocity = Vector2.ZERO


## Holds the install plate at `age` seconds after the chip seated, for the next frame.
func _hold_fx(age: float) -> void:
	var fx: Node2D = _game.install_fx
	if is_instance_valid(fx):
		var since: float = (Time.get_ticks_msec() - int(fx.get(&"_t0"))) / 1000.0
		fx.set(&"time_shift", int((age + float(fx.get(&"delay")) - since) * 1000.0))


func _acquire(id: String, name: String) -> void:
	await _boot(["booster:1", "slow_motion:1"], "", 60)
	var side: String = _game.room().doors.keys()[0]
	var gap: Rect2 = load("res://card/stage_room.gd").door_gap(side)
	var dirs := {"n": Vector2.UP, "e": Vector2.RIGHT, "s": Vector2.DOWN, "w": Vector2.LEFT}
	_game.player.global_position = gap.get_center() + dirs[side] * 20.0
	await _wait(24)
	_game.card.slot_in(id, 2, 0)
	await _wait(2)
	for f: int in [0, 1, 2, 3]:
		_hold_fx([0.05, 0.3, 0.6, 0.8][f])
		await _wait(1)
		_hold_fx([0.05, 0.3, 0.6, 0.8][f])
		var img := await _shot("%s_f%d" % [name, f])
		if f == 2:
			_crop(img, name + "_f2_left", Rect2i(0, 0, 1100, img.get_height()))


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	for i in 6:
		await process_frame
	var kt: GDScript = load("res://systems/skins/art/kit_term.gd")

	# 1. The armory at rest: the player by the first weapon offer.
	await _boot(["gold:0", "booster:1", "timer:2", "level_up:0"], "terminal", 60)
	_game.bits = 420
	var t: Node2D = _game.terminal
	var w: int = t.size.x
	await _wait(10)
	await _shot("1_armory_rest")
	_stand(Vector2(kt.weapon_rect(0).get_center().x, kt.WALL_H + 10))
	await _wait(8)
	await _shot("1b_armory_by_weapon")
	# Too dear: the count flashes red.
	_game.bits = 10
	t.interact()
	await _wait(2)
	await _shot("1c_too_dear")
	_game.bits = 420

	# 2. The module bought: it drops out of the hatch onto the floor.
	_stand(Vector2(kt.module_rect(w).get_center().x, kt.WALL_H + 10))
	await _wait(6)
	await _shot("2a_by_module")
	t.interact()
	await _wait(40)
	await _shot("2b_module_on_floor")

	# 3. CHOOSE: the booster's chip dragged from its bay toward the socket.
	_stand(Vector2(kt.machine_at(w)) + Vector2(-20, 60))
	await _wait(6)
	var k: float = float(_game.k)
	var ui: Vector2 = _game._ui.position
	var bay_ui: Vector2 = _game.tower.bay_chip_at(1)
	var sock: Vector2 = Vector2(kt.socket_rect(w).get_center())
	t.drag_start(1, bay_ui - Vector2(_game.room_at))
	var mid: Vector2 = (bay_ui - Vector2(_game.room_at)).lerp(sock, 0.6)
	Input.warp_mouse(ui + (mid + Vector2(_game.room_at)) * k)
	t.pointer(mid)
	await _wait(4)
	t.pointer(mid)
	await _shot("3_mid_drag")
	t.drag_drop(sock)
	await _wait(8)
	await _shot("4_socket_confirm")

	# 5. CONFIRM: the flash, then the chip pops out beside the machine.
	t.interact()
	await _wait(20)
	await _shot("5_flash")
	await _wait(12)
	await _shot("5b_flash_late")
	await _wait(50)
	await _shot("6_popped_out")
	_stand(Vector2(kt.pop_at(w)) + Vector2(-26, 0))
	await _wait(30)
	await _shot("6b_by_upgraded_chip")

	# 7. RANDOM: the dice; a chip flies from its bay into the socket.
	_stand(Vector2(kt.dice_rect(w).get_center().x, kt.machine_rect(w).end.y + 12))
	await _wait(6)
	t.interact()
	await _wait(10)
	await _shot("7_random_pull")
	await _wait(80)

	# 8. Overclocked (design A) on the tower and on the floor; DEPLOY plate.
	_stand(Vector2(kt.deploy_rect(w).get_center().x, kt.WALL_H + 10))
	_game.drop_chip("swarm", -1, -1, 2)
	_game.drop_chip("crates", -1, -1, 1)
	_game.drop_chip("champion", -1, -1, 0)
	await _wait(40)
	var img := await _shot("8_overclocked_deploy")
	_tower(img, "8_overclocked_tower")

	# 9. The acquiring plate: Time-reload, Auto-fire, Infinite ammo.
	await _acquire("time_reload", "9a_time_reload")
	await _acquire("auto_fire", "9b_auto_fire")
	await _acquire("infinite_ammo", "9c_infinite_ammo")
	await _acquire("gold", "9d_gold")
	quit()
