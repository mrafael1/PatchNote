extends SceneTree
## M75b: the module icons, for the builder to look at (works headless). Every module's row: its
## 16 x 16 icon at 6x on the chip's dark window, the chip as a prototype / 1.0 / overclocked at
## 4x (the tower's bay and the floor draw the same chip), and the install plate's icon row at 3x.
## The four M75b icons (Grapple, Bank, Quick-draw, Shop) sit among the older ones.
## `--play` (a real window, no --fixed-fps): the run's M75b moments at 1920x1080: a tower of four
## general prototypes and the four new chips, the rule banner's stars, a bounty bursting, the
## grapple pulling the player to a wall, the shop's kiosks (SELL empty, a gun loaded), F2.
##
##   godot --headless --path . -s tools/card_m75b_shots.gd -- [out_dir]
##   godot --path . -s tools/card_m75b_shots.gd -- [out_dir] --play [--seed=N]
##
## Never opens the save (the run scene does not). A hard timer quits the tool whatever happens.

const HARD_QUIT := 240.0
var _dir := "res://.check/m75b"
var _seed := 7
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m75b_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _put(img: Image, src: Image, at: Vector2i, zoom: int) -> void:
	var c := src.duplicate() as Image
	c.resize(c.get_width() * zoom, c.get_height() * zoom, Image.INTERPOLATE_NEAREST)
	img.blend_rect(c, Rect2i(Vector2i.ZERO, c.get_size()), at)


func _icons() -> void:
	var kc: GDScript = load("res://systems/skins/art/kit_card.gd")
	var ka: GDScript = load("res://systems/skins/art/kit_art.gd")
	var cm: GDScript = load("res://card/card_modules.gd")
	var fx: GDScript = load("res://card/install_fx.gd")
	var ids: Array = cm.ids()
	var rh := 112
	var img := Image.create_empty(900, rh * ids.size() + 8, false, Image.FORMAT_RGBA8)
	img.fill(ka.c("mint", 0))
	for r in ids.size():
		var id: String = ids[r]
		var tag: String = cm.tag_of(id)
		var y := 4 + r * rh
		var win := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
		win.fill(ka.c("ink", 1))
		# The centre guides: a dark tick at the window's middle columns / rows' ends.
		img.fill_rect(Rect2i(4, y, 16 * 6, 16 * 6), ka.c("ink", 1))
		img.fill_rect(Rect2i(4 + 8 * 6 - 1, y + 16 * 6, 2, 4), ka.c("bone", 3))
		_put(img, (kc.icon(id, tag) as Object).get(&"img"), Vector2i(4, y), 6)
		for st in 3:
			_put(img, (kc.chip(id, tag, st) as Object).get(&"img"), Vector2i(112 + st * 96, y), 4)
		var plate: Object = fx.plate_buf(id, 3, false, 1)
		_put(img, plate.get(&"img"), Vector2i(404, y), 3)
	var path := "%s/icons.png" % _dir
	print("[m75b_shots] %s (%d)" % [path, img.save_png(path)])


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame
	await process_frame


func _real(s: float) -> void:
	var until := Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame


func _shot(name: String) -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s.png" % [_dir, name]
	print("[m75b_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])
	return image


func _crop(image: Image, name: String, r: Rect2i, zoom := 1) -> void:
	var part := image.get_region(r.intersection(Rect2i(Vector2i.ZERO, image.get_size())))
	if zoom > 1:
		part.resize(part.get_width() * zoom, part.get_height() * zoom, Image.INTERPOLATE_NEAREST)
	part.save_png("%s/%s.png" % [_dir, name])


func _around(world: Vector2, half: Vector2i) -> Rect2i:
	var p: Vector2 = _game._ui.position + (Vector2(_game.room_at) + world / float(_game.WORLD_PX)) * float(_game.k)
	return Rect2i(Vector2i(p) - half, half * 2)


func _art_rect(r: Rect2, pad := 4.0) -> Rect2i:
	var p: Vector2 = _game._ui.position + (r.position - Vector2(pad, pad)) * float(_game.k)
	return Rect2i(Vector2i(p), Vector2i((r.size + Vector2(pad, pad) * 2.0) * float(_game.k)))


func _boot(modules: Array, settle := 40) -> void:
	if is_instance_valid(_game):
		_game.queue_free()
		await _wait(3)
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = _seed
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(10)
	root.get_node("RunState").invincible = true
	for spec: String in modules:
		var part := spec.split(":")
		_game.card.slot_in(part[0], -1, int(part[1]) if part.size() > 1 else 0)
	await _wait(settle)


func _foes() -> Array:
	return get_nodes_in_group(&"enemy").filter(func(e: Node) -> bool: return not e.is_queued_for_deletion())


func _kill_all() -> void:
	for round_n in 3:
		for e in _foes():
			for c in e.get_children():
				if c.has_method(&"kill") and c.has_method(&"heal") and not bool(c.get(&"dead")):
					c.call(&"kill", load("res://core/damage_info.gd").call(&"make", 999.0, &"projectile", &"player", Vector2.ZERO))
		await _wait(4)


func _fresh_fight() -> Object:
	for r in _game.stage.rooms:
		if r.kind == "normal" and not r.cleared and not r.visited and not r.spawns.is_empty():
			return r
	return null


func _play() -> void:
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	for i in 6:
		await process_frame
	var tower := Rect2i(0, 0, 300, 1080)
	# 1. Four general prototypes on the tower, then the four new chips' modules as prototypes.
	await _boot(["anticipation:0", "crates:0", "level_up:0", "locked_room:0"], 240)
	var img := await _shot("p1_general_prototypes")
	_crop(img, "p1_tower_zoom", tower, 2)
	await _boot(["grapple:0", "bank:1", "quick_draw:0", "shop:2"], 240)
	img = await _shot("p2_new_icons")
	_crop(img, "p2_tower_zoom", tower, 2)
	# 2. A mitosis room: the banner with three stars; cleared: the bounty bursts.
	await _boot(["mutation:0"], 20)
	var mu: Object = _game.card.module("mutation")
	var r: Object = _fresh_fight()
	(mu.call(&"_memo") as Dictionary)[r.index] = "mitosis"
	_game.enter_room(r.index, "")
	_game.player.global_position = r.middle() + Vector2(0, 160)
	await _real(0.35)
	img = await _shot("p3_banner_stars")
	_crop(img, "p3_banner_zoom", Rect2i(560, 30, 800, 220), 2)
	await _kill_all()
	await _real(0.2)
	img = await _shot("p4_bounty")
	_crop(img, "p4_bounty_zoom", _around(_game.player.global_position + Vector2(0, -160), Vector2i(300, 200)), 2)
	print("[m75b_shots] bounty %d" % int(mu.get(&"last_bounty")))
	# 3. The grapple at a wall: the player pulled along the chain.
	await _boot(["grapple:0"], 20)
	await _kill_all()
	var fr: Rect2 = load("res://card/stage_room.gd").call(&"floor_rect")
	_game.player.global_position = Vector2(fr.end.x - 6.0 * 48.0, fr.get_center().y)
	await _wait(3)
	_game.card.module("grapple").call(&"throw", Vector2.RIGHT)
	await _wait(7)
	img = await _shot("p5_hook_zip")
	_crop(img, "p5_hook_zip_zoom", _around(_game.player.global_position + Vector2(140, 0), Vector2i(320, 120)), 2)
	await _real(0.5)
	img = await _shot("p6_hook_arrived")
	_crop(img, "p6_arrived_zoom", _around(_game.player.global_position, Vector2i(200, 120)), 2)
	# 4. The shop: SELL empty, then the gun in hand loaded on it.
	await _boot(["shop:0"], 20)
	var sh: Object = _game.card.module("shop")
	_game.loadout().give(&"laser", 2)
	_game.loadout().select(&"laser")
	_game.enter_room(int(sh.call(&"room_index")), "s")
	await _wait(4)
	var stalls: GDScript = load("res://card/shop_stalls.gd")
	var k2: Rect2 = stalls.call(&"kiosk_rect", 2, 3)
	_game.player.global_position = Vector2(k2.get_center().x, k2.end.y + 14) * float(_game.WORLD_PX)
	await _real(0.5)
	var row := Rect2(Vector2(_game.room_at) + stalls.call(&"kiosk_rect", 0, 3).position, Vector2(k2.end.x - stalls.call(&"kiosk_rect", 0, 3).position.x, k2.size.y))
	img = await _shot("p7_shop_sell_empty")
	_crop(img, "p7_kiosks_zoom", _art_rect(row, 4.0), 3)
	sh.call(&"load_next")
	await _real(0.4)
	img = await _shot("p8_shop_sell_gun")
	_crop(img, "p8_kiosks_zoom", _art_rect(row, 4.0), 3)
	_crop(img, "p8_minimap", Rect2i(1920 - 420, 0, 420, 300), 2)
	# 5. F2: the first bay one state up (its blink, the mascot's line).
	await _boot(["timer:0", "swarm:0"], 20)
	var ev := InputEventKey.new()
	ev.keycode = KEY_F2
	ev.pressed = true
	Input.parse_input_event(ev)
	await _real(0.15)
	img = await _shot("p9_f2_upgrade")
	_crop(img, "p9_tower_zoom", tower, 2)


func _run() -> void:
	var play := false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
		elif a == "--play":
			play = true
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	if play:
		await _play()
	else:
		_icons()
	quit()
