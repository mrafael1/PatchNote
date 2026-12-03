extends SceneTree
## M74: windowed captures of the module states, the bullet-mod cards, the level pop, the two
## new modules, the solid cache and the terminal's new rows, for the builder to look at.
##
##   godot --path . -s tools/card_m74_shots.gd -- [out_dir] [--seed=N]
##
## Never opens the save (the run scene does not). Modules are given as "id" or "id:state"
## (0 prototype, 1 "1.0", 2 overclocked). A hard timer quits the tool whatever happens.

const HARD_QUIT := 170.0
var _dir := "res://.check/m74"
var _seed := 7
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m74_shots] hard quit")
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
	print("[m74_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])
	return image


func _boot(modules: Array, room := "", settle := 150) -> void:
	if is_instance_valid(_game):
		Input.action_release(&"shoot")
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
	await _wait(settle)   # the installs play out


## Into the first fight room through its door.
func _fight(shoot := false) -> void:
	var side: String = _game.room().doors.keys()[0]
	var gap: Rect2 = load("res://card/stage_room.gd").door_gap(side)
	var dirs := {"n": Vector2.UP, "e": Vector2.RIGHT, "s": Vector2.DOWN, "w": Vector2.LEFT}
	_game.player.global_position = gap.get_center() + dirs[side] * 20.0
	await _wait(24)
	var foe := get_first_node_in_group(&"enemy") as Node2D
	if foe != null:
		Input.warp_mouse(root.get_canvas_transform() * foe.global_position)
	if shoot:
		Input.action_press(&"shoot")
	await _wait(40)


func _clear() -> void:
	Input.action_release(&"shoot")
	for n in 3:
		for e in get_nodes_in_group(&"enemy"):
			var h: Node = e.get(&"health")
			if h != null:
				h.call(&"kill", load("res://core/damage_info.gd").make(99.0, &"projectile", &"player", (e as Node2D).global_position, &""))
		await _wait(8)


func _crop(image: Image, name: String, r: Rect2i) -> void:
	image.get_region(r.intersection(Rect2i(Vector2i.ZERO, image.get_size()))).save_png("%s/%s.png" % [_dir, name])


func _tower(image: Image, name: String) -> void:
	_crop(image, name, Rect2i(0, 0, 420, image.get_height()))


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
	var room_script: GDScript = load("res://card/stage_room.gd")
	var bullets: GDScript = load("res://card/card_bullets.gd")

	# 1. The three states on the tower (chips and pips), and chips of each state on the floor.
	await _boot(["gold:0", "booster:1", "timer:2", "level_up:0"])
	for st in 3:
		_game.drop_chip(["crates", "swarm", "champion"][st], st, _game.current, st)
	for v in _game._drop_views:
		v.time_shift = 2000
	await _wait(6)
	var img := await _shot("1_states")
	_tower(img, "1_states_tower")
	# An upgrade: the bay and its pips blink.
	_game.upgrade_bay(0)
	await _wait(3)
	_tower(await _shot("1b_upgrade_flash"), "1b_upgrade_flash_tower")

	# 2. The Booster's cards: two on the floor (1.0), then one taken: its icon on the weapon card.
	await _boot(["booster:2", "lucky_7:0"])
	_game.loadout().give(&"shotgun", 1)
	_game.player.global_position = room_script.middle()
	await _wait(4)
	var booster: RefCounted = _game.card.module("booster")
	booster.set(&"packs", 3)
	booster.call(&"open")
	await _wait(3)
	img = await _shot("2_pack_tear")
	var mid := Vector2i(img.get_size().x / 2 + 210, img.get_size().y / 2)
	_crop(img, "2_pack_tear_zoom", Rect2i(mid - Vector2i(360, 260), Vector2i(720, 520)))
	await _wait(30)
	img = await _shot("2b_mod_cards")
	_crop(img, "2b_mod_cards_zoom", Rect2i(mid - Vector2i(360, 260), Vector2i(720, 520)))
	bullets.give(_game.loadout().slots[0], "pierce", false, 2)
	bullets.give(_game.loadout().slots[0], "explosive", true, 2)
	bullets.give(_game.loadout().slots[1], "split", true, 2)
	var cards: Array = booster.get(&"cards")
	if cards.size() > 0:
		booster.call(&"take", cards[0])
	await _wait(4)
	_tower(await _shot("2c_mod_taken"), "2c_mod_taken_tower")

	# 3. Level-up: the pop in flight from the widget to the weapon card, then the cell flash.
	await _boot(["level_up:1", "gold:1"])
	_game.card.module("level_up").call(&"level_now")
	await _wait(5)
	_tower(await _shot("3_level_pop"), "3_level_pop_tower")
	await _wait(9)
	_tower(await _shot("3b_rank_flash"), "3b_rank_flash_tower")

	# 4. Infinite ammo and Lucky 7 (and Time-reload's ring with them), firing.
	await _boot(["infinite_ammo:2", "lucky_7:1", "time_reload:1", "gold:0"])
	await _fight(true)
	_game.card.module("lucky_7").call(&"on_improved")
	await _wait(4)
	img = await _shot("4_endless")
	_tower(img, "4_endless_tower")
	var hero: Vector2 = Vector2(_game._ui.position) + (Vector2(_game.room_at) + _game.player.global_position / float(_game.WORLD_PX)) * float(_game.k)
	_crop(img, "4_endless_player", Rect2i(Vector2i(hero) - Vector2i(200, 200), Vector2i(400, 400)))
	Input.action_release(&"shoot")

	# 5. The solid cache with its E key, the player beside it.
	await _boot(["locked_room:1", "crates:1"], "", 60)
	await _fight(false)
	_game.player.global_position = room_script.floor_rect().position + Vector2(140, 140)
	await _clear()
	await _wait(40)
	var cache: Node2D = _game.card.module("locked_room").get(&"_cache")
	if is_instance_valid(cache):
		_game.player.global_position = cache.position + Vector2(-58, 6)
	await _wait(12)
	img = await _shot("5_cache_e")
	if is_instance_valid(cache):
		var at := Vector2i((cache as Node2D).get_global_transform_with_canvas().origin)
		_crop(img, "5_cache_e_zoom", Rect2i(at - Vector2i(260, 220), Vector2i(520, 400)))

	# 6. Time stopped (Slow motion 1.0): the enemies frozen, the player free.
	await _boot(["slow_motion:1"], "", 60)
	await _fight(false)
	_game.card.module("slow_motion").set(&"held", true)
	await _wait(20)
	await _shot("6_time_stop")
	_game.card.module("slow_motion").set(&"held", false)

	# 7. The terminal: its rows, then "upgrade a module you choose" waiting for its bay.
	await _boot(["gold:0", "booster:1", "timer:2"], "terminal", 60)
	_game.bits = 400
	await _wait(10)
	await _shot("7_terminal")
	_game.terminal.buy(4)
	await _wait(6)
	await _shot("7b_terminal_choose")
	_game.terminal.choose_bay(0)
	await _wait(4)
	await _shot("7c_terminal_upgraded")
	quit()
