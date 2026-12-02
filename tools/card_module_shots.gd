extends SceneTree
## M71b: windowed captures of the Game Card's modules (PLAN 0.16), for the builder to look at.
##
##   godot --path . -s tools/card_module_shots.gd -- [out_dir] [--seed=N] [--size=WxH | --fullscreen] [--b1]
##
## Never opens the save (the run scene does not). One shot per module slotted and in use, the
## pick of a pack, a full card mid-fight, the offer in a cleared room, the swap, the tower.
## A hard timer quits the tool whatever happens.

const HARD_QUIT := 150.0
var _dir := "res://.check/m71b"
var _seed := 7
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[module_shots] hard quit")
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
	print("[module_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])
	return image


func _boot(modules: Array) -> void:
	if is_instance_valid(_game):
		Input.action_release(&"shoot")
		_game.queue_free()
		await _wait(3)
	load("res://card/card_game.gd").next_seed = _seed
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(10)
	root.get_node("RunState").invincible = true
	for id: String in modules:
		_game.card.slot_in(id)
	await _wait(40)


## Into the first fight room, shooting.
func _fight() -> void:
	var side: String = _game.room().doors.keys()[0]
	var gap: Rect2 = load("res://card/stage_room.gd").door_gap(side)
	var dirs := {"n": Vector2.UP, "e": Vector2.RIGHT, "s": Vector2.DOWN, "w": Vector2.LEFT}
	_game.player.global_position = gap.get_center() + dirs[side] * 20.0
	await _wait(24)
	var foe := get_first_node_in_group(&"enemy") as Node2D
	if foe != null:
		Input.warp_mouse(root.get_canvas_transform() * foe.global_position)
	Input.action_press(&"shoot")
	await _wait(50)


func _kill(e: Node) -> void:
	var h: Node = e.get(&"health")
	if h != null:
		h.call(&"kill", load("res://core/damage_info.gd").make(99.0, &"projectile", &"player", (e as Node2D).global_position, &""))


## A spy winding up and a bomb about to blow, for the tells.
func _tells() -> void:
	var foes: GDScript = load("res://card/card_foes.gd")
	var at: Vector2 = _game.player.global_position
	foes.spawn("spy", at + Vector2(420, -330))
	foes.spawn("bomb", at + Vector2(-70, -60))
	await _wait(16)
	for e in get_nodes_in_group(&"enemy"):
		if e.get(&"_windup_left") != null:
			e.set(&"_windup_left", 0.5)
	await _wait(3)


func _clear() -> void:
	Input.action_release(&"shoot")
	for n in 3:
		for e in get_nodes_in_group(&"enemy"):
			_kill(e)
		await _wait(8)


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	var size := Vector2i(1920, 1080)
	var fullscreen := false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--size="):
			var parts := a.trim_prefix("--size=").split("x")
			size = Vector2i(int(parts[0]), int(parts[1]))
		elif a == "--fullscreen":
			fullscreen = true
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_size(size)
	for i in 6:
		await process_frame

	if "--b2" in OS.get_cmdline_user_args():
		await _b2()
		quit()
		return
	if "--b1" in OS.get_cmdline_user_args():
		await _b1()
		quit()
		return

	# Booster: packs waiting, then the pack open.
	await _boot(["booster"])
	await _fight()
	var m: RefCounted = _game.card.module("booster")
	for i in 14:
		m.call(&"on_kill", null, null)
	await _wait(6)
	await _shot("1_booster")
	Input.action_release(&"shoot")
	m.call(&"open")
	await _wait(6)
	await _shot("1b_pack_open")
	_game._on_picked(0)

	# Level-up: gems on the floor, the bar part full, then a level's pick.
	await _boot(["level_up"])
	await _fight()
	var foes := get_nodes_in_group(&"enemy")
	for i in mini(2, foes.size()):
		_kill(foes[i])
	m = _game.card.module("level_up")
	m.call(&"_on_gem", 2)
	await _wait(12)
	await _shot("2_level_up")
	Input.action_release(&"shoot")
	m.call(&"_on_gem", 1)
	await _wait(8)
	await _shot("2b_level_pick")
	_game._on_picked(0)

	# Time-reload: mid reload, the marker on its way to the gold zone.
	await _boot(["time_reload"])
	await _fight()
	Input.action_release(&"shoot")
	_game.loadout().current().mag_left = 2
	_game.card.module("time_reload").call(&"reload_now")
	await _wait(22)
	await _shot("3_time_reload")

	# Slow motion: held.
	await _boot(["slow_motion"])
	await _fight()
	_game.card.module("slow_motion").set(&"held", true)
	await _wait(40)
	await _shot("4_slow_motion")
	_game.card.module("slow_motion").set(&"held", false)

	# Gold: gold enemies, the reel turning.
	await _boot(["gold"])
	await _fight()
	foes = get_nodes_in_group(&"enemy")
	if foes.size() > 0:
		_kill(foes[0])
	await _wait(14)
	await _shot("5_gold")

	# Anticipation: tells and door signs.
	await _boot(["anticipation"])
	await _fight()
	Input.action_release(&"shoot")
	await _tells()
	await _shot("6_anticipation")
	await _clear()
	await _wait(30)
	await _shot("6b_door_signs")

	# A full card mid-fight (a TIME pair), then the offer and the swap.
	await _boot(["booster", "slow_motion", "gold", "anticipation"])
	await _fight()
	await _tells()
	_game.card.module("slow_motion").set(&"held", true)
	for i in 8:
		_game.card.module("booster").call(&"on_kill", null, null)
	await _wait(30)
	var image := await _shot("7_full_card")
	image.get_region(Rect2i(0, 0, mini(130 * 3, image.get_width()), image.get_height())).save_png("%s/10_tower.png" % _dir)
	_game.card.module("slow_motion").set(&"held", false)
	await _clear()
	await _wait(20)
	_game._show_offer({"id": "level_up", "flavour": "plain", "line": "Clean room. Want\nto level up?"})
	_game.player.global_position = _game.offer_spot + Vector2(110, 30)
	await _wait(20)
	await _shot("8_offer")
	_game.player.global_position = _game.offer_spot + Vector2(50, 20)
	await _wait(4)
	_game.take_offer()
	await _wait(10)
	await _shot("9_swap")
	_game._on_swap_chosen(0)
	await _wait(12)
	await _shot("9b_swapping")
	await _wait(50)
	await _shot("9c_swapped")
	quit()


## M71b.1: the floating chip (far, near with its key), the rounds over the player.
func _b1() -> void:
	await _boot([])
	_game._show_offer({"id": "gold", "flavour": "plain", "line": "Try this?"})
	_game.player.global_position = _game.offer_spot + Vector2(330, 60)
	await _wait(20)
	await _shot("1_chip_far")
	await _wait(170)
	await _shot("1b_chip_far_quiet")
	_game.player.global_position = _game.offer_spot + Vector2(70, 30)
	await _wait(30)
	await _shot("2_chip_near")
	_game._show_offer({})
	await _wait(10)
	await _shot("3_ammo_full")
	var w: RefCounted = _game.loadout().current()
	w.set(&"mag_left", 2)
	await _wait(6)
	await _shot("4_ammo_spent")
	_game.reload_now()
	await _wait(40)
	await _shot("5_ammo_reloading")
	await _fight()
	await _wait(30)
	await _shot("6_fight")


var _slot_at := 0

## Puts the install's clock `since` seconds after the slot, then one frame.
func _at(since: float) -> void:
	for i in 3:
		_game.tower.time_shift = int(since * 1000.0) - (_game.tower.clock() - _slot_at)
		await process_frame


func _crop(image: Image, name: String) -> void:
	var c := image.get_region(Rect2i(0, 150, 330, 420))
	c.resize(660, 840, Image.INTERPOLATE_NEAREST)
	c.save_png("%s/%s_tower.png" % [_dir, name])


## M71b.2: the 1x chip, the install frame by frame, the bullets and the reload ring.
func _b2() -> void:
	await _boot(["slow_motion"])
	_game.tower.time_shift = 5000
	await _wait(4)
	_game._show_offer({"id": "anticipation", "flavour": "plain", "line": "Try this?"})
	_game.player.global_position = _game.offer_spot + Vector2(60, 40)
	await _wait(170)
	await _shot("1_chip_near")
	_game.tower.time_shift = 0
	_slot_at = _game.tower.clock()
	_game.take_offer()
	var n := 2
	for step: Array in [[0.14, "fly"], [0.33, "seat"], [0.42, "traces"], [0.56, "frame"], [0.72, "panels"], [0.98, "sweep"], [1.08, "pair"], [1.4, "done"]]:
		await _at(step[0])
		var image := await _shot("%d_install_%s" % [n, step[1]])
		_crop(image, "%d_install_%s" % [n, step[1]])
		n += 1
	_slot_at = _game.tower.clock()
	_game.tower.time_shift = 0
	_game.card.eject(1)
	await _at(0.2)
	_crop(await _shot("10_eject"), "10_eject")
	await _wait(40)
	_game.player.global_position += Vector2(200, -100)
	await _wait(6)
	await _shot("11_pistol_full")
	var w: RefCounted = _game.loadout().current()
	w.set(&"mag_left", 2)
	await _wait(6)
	await _shot("12_pistol_spent")
	_game.reload_now()
	await _wait(36)
	await _shot("13_ring_plain")
	_game.loadout().select_slot(1)
	_game.loadout().current().set(&"mag_left", 3)
	await _wait(6)
	await _shot("14_shotgun_spent")
	_game.card.slot_in("time_reload")
	_game.tower.time_shift = 5000
	_game.reload_now()
	await _wait(22)
	await _shot("15_ring_window")
