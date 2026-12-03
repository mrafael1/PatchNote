extends SceneTree
## M75: windowed captures of the third batch: the six widgets on the tower, Quick-draw's ring on
## the holstered card and a draw shot, the grapple's chain and a stunned enemy, the flask drink
## and its shield, a room rule's banner, the ice floor, a bit burst, the piggy (investor,
## crypto rounds), the shop room with its kiosks and the SELL kiosk (a chip loaded), the shop on
## the minimap, the two card fixes (shells in a big magazine, the mod tiles off the barrel), and
## the owner's M74f notes: the par's clock readout over the player, Level-up's cells by state,
## every enemy a champion, the mascot's thrown chip in the air.
##
##   godot --path . -s tools/card_m75_shots.gd -- [out_dir] [--seed=N]
##
## No --fixed-fps: the effects' clocks are real time. Never opens the save (the run scene does
## not). A hard timer quits the tool whatever happens.

const HARD_QUIT := 300.0
var _dir := "res://.check/m75/shots"
var _seed := 7
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m75_shots] hard quit")
		quit(1))
	_run.call_deferred()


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
	print("[m75_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])
	return image


## A region of `image` (screen px), scaled up `zoom` times with whole pixels.
func _crop(image: Image, name: String, r: Rect2i, zoom := 1) -> void:
	var part := image.get_region(r.intersection(Rect2i(Vector2i.ZERO, image.get_size())))
	if zoom > 1:
		part.resize(part.get_width() * zoom, part.get_height() * zoom, Image.INTERPOLATE_NEAREST)
	part.save_png("%s/%s.png" % [_dir, name])


## The screen rect around a world point (world px), `half` screen px each way.
func _around(world: Vector2, half: Vector2i) -> Rect2i:
	var p: Vector2 = _game._ui.position + (Vector2(_game.room_at) + world / float(_game.WORLD_PX)) * float(_game.k)
	return Rect2i(Vector2i(p) - half, half * 2)


## The screen rect of an art-frame rect.
func _art_rect(r: Rect2, pad := 4.0) -> Rect2i:
	var p: Vector2 = _game._ui.position + (r.position - Vector2(pad, pad)) * float(_game.k)
	return Rect2i(Vector2i(p), Vector2i((r.size + Vector2(pad, pad) * 2.0) * float(_game.k)))


func _boot(modules: Array, room := "", settle := 60) -> void:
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


## Into the first fight room not cleared (`skip` more on), the player in the middle.
func _fight(skip := 0) -> void:
	for r in _game.stage.rooms:
		if r.kind == "normal" and not r.cleared:
			if skip <= 0:
				_game.enter_room(r.index, "")
				_game.player.global_position = r.middle()
				return
			skip -= 1


func _foes() -> Array:
	return get_nodes_in_group(&"enemy").filter(func(e: Node) -> bool: return not e.is_queued_for_deletion())


func _kill_all() -> void:
	for round_n in 3:
		for e in _foes():
			for c in e.get_children():
				if c.has_method(&"kill") and c.has_method(&"heal") and not bool(c.get(&"dead")):
					c.call(&"kill", load("res://core/damage_info.gd").call(&"make", 999.0, &"projectile", &"player", Vector2.ZERO))
		await _wait(4)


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
	var tower := Rect2i(0, 0, 300, 1080)

	# 1. All six slotted at 1.0 (the widgets on the tower), Quick-draw's ring on the shotgun card.
	await _boot(["quick_draw:1", "grapple:1", "flask:1", "mutation:1", "bank:1", "shop:1"], "", 40)
	_game.loadout().give(&"shotgun", 1)
	_game.loadout().select_slot(0)
	(_game.card.module("quick_draw").get(&"_charge") as Dictionary)[_game.loadout().slots[1]] = 1.0
	await _real(0.6)
	var img := await _shot("1a_six_widgets")
	_crop(img, "1b_tower_zoom", tower, 2)
	_crop(img, "1c_cards_ring_zoom", Rect2i(0, 0, 300, 175), 4)
	_crop(img, "1d_minimap_shop", Rect2i(1920 - 420, 0, 420, 300), 2)

	# 2. A fight room with a rule: the banner, the badges by the doors (1.0).
	_fight()
	await _real(0.3)
	img = await _shot("2a_rule_banner")
	_crop(img, "2a_banner_zoom", Rect2i(560, 30, 800, 220), 2)
	print("[m75_shots] rule %s" % String(_game.card.module("mutation").get(&"rule")))
	await _real(1.8)

	# 3. Quick-draw's draw shot (the switch).
	var foes := _foes()
	Input.action_press(&"weapon_prev")
	await _wait(2)
	Input.action_release(&"weapon_prev")
	await _wait(3)
	img = await _shot("3_draw_shot")
	_crop(img, "3_draw_shot_zoom", _around(_game.player.global_position, Vector2i(260, 160)), 2)

	# 4. The grapple: the chain out, then a stunned enemy beside the player.
	var gr: RefCounted = _game.card.module("grapple")
	foes = _foes()
	if not foes.is_empty():
		var f := foes[0] as Node2D
		f.global_position = _game.player.global_position + Vector2(230, 0)
		gr.set(&"cooldown", 0.0)
		gr.call(&"throw", Vector2.RIGHT)
		await _wait(5)
		img = await _shot("4a_hook_out")
		_crop(img, "4a_hook_zoom", _around(_game.player.global_position + Vector2(120, 0), Vector2i(220, 100)), 3)
		await _real(0.35)
		img = await _shot("4b_stunned")
		_crop(img, "4b_stunned_zoom", _around(_game.player.global_position + Vector2(60, 0), Vector2i(160, 120)), 3)

	# 5. The flask overclocked: a drink, the shield ring.
	await _boot(["flask:2", "bank:2"], "", 30)
	_fight()
	await _wait(5)
	for c in _game.player.get_children():
		if c.has_method(&"kill") and c.has_method(&"heal"):
			c.set(&"hp_ratio", 0.5)
	_game.card.module("flask").call(&"drink")
	await _real(0.25)
	img = await _shot("5a_flask_drink")
	_crop(img, "5a_flask_zoom", _around(_game.player.global_position, Vector2i(130, 140)), 3)
	# 6. The piggy, crypto (overclocked, 1000+ banked).
	_game.card.module("bank").set(&"balance", 1200)
	await _real(1.2)
	img = await _shot("6_piggy_crypto")
	_crop(img, "6_piggy_zoom", _around(_game.player.global_position, Vector2i(260, 160)), 2)
	_crop(img, "6_widgets_zoom", tower, 2)

	# 7. Ice rule floor, then a bit burst (1.0's bonus rule).
	await _boot(["mutation:1"], "", 20)
	var mu: RefCounted = _game.card.module("mutation")
	var fights: Array = []
	for r in _game.stage.rooms:
		if r.kind == "normal" and not r.cleared:
			fights.append(r)
	(mu.call(&"_memo") as Dictionary)[fights[0].index] = "ice"
	_game.enter_room(fights[0].index, "")
	_game.player.global_position = fights[0].middle()
	await _real(2.0)
	await _shot("7a_ice_room")
	await _kill_all()
	(mu.call(&"_memo") as Dictionary)[fights[1].index] = "burst"
	_game.enter_room(fights[1].index, "")
	_game.player.global_position = fights[1].middle()
	await _real(1.0)
	var f0 := _foes()[0] as Node2D
	f0.global_position = _game.player.global_position + Vector2(150, 0)
	await _wait(2)
	for c in f0.get_children():
		if c.has_method(&"kill") and c.has_method(&"heal"):
			c.call(&"kill", load("res://core/damage_info.gd").call(&"make", 999.0, &"projectile", &"player", Vector2.ZERO))
	await _real(0.25)
	img = await _shot("7b_bit_burst")
	_crop(img, "7b_burst_zoom", _around(_game.player.global_position + Vector2(150, 0), Vector2i(200, 140)), 2)

	# 8. The shop room: a prototype (heart, weapon, SELL), then 1.0 (five kiosks, 30% off) with a
	# chip loaded on the SELL kiosk, then overclocked (all free).
	await _boot(["shop:0", "gold:1", "timer:2"], "", 20)
	var sh: RefCounted = _game.card.module("shop")
	_game.bits = 60
	_game.enter_room(int(sh.call(&"room_index")), "s")
	await _wait(4)
	var stalls: GDScript = load("res://card/shop_stalls.gd")
	var k0: Rect2 = stalls.call(&"kiosk_rect", 0, 3)
	_game.player.global_position = Vector2(k0.get_center().x, k0.end.y + 14) * float(_game.WORLD_PX)
	await _real(0.6)
	img = await _shot("8a_shop_prototype")
	var row := Rect2(40, 40, 352, 80)
	_crop(img, "8a_kiosks_zoom", _art_rect(row, 4.0), 2)
	_game.card.upgrade(_game.card.find("shop"))
	var k4: Rect2 = stalls.call(&"kiosk_rect", 4, 5)
	_game.player.global_position = Vector2(k4.get_center().x, k4.end.y + 14) * float(_game.WORLD_PX)
	await _wait(3)
	sh.call(&"load_bay", _game.card.find("timer"))
	await _real(0.5)
	img = await _shot("8b_shop_1_0_selling")
	_crop(img, "8b_kiosks_zoom", _art_rect(row, 4.0), 2)
	_crop(img, "8b_tower", tower, 2)
	_game.card.upgrade(_game.card.find("shop"))
	await _real(0.4)
	img = await _shot("8c_shop_overclocked")
	_crop(img, "8c_kiosks_zoom", _art_rect(row, 4.0), 2)

	# 9. The two card fixes: a shotgun, then a launcher, with a big magazine; bullet-mod tiles.
	await _boot([], "", 20)
	var bullets: GDScript = load("res://card/card_bullets.gd")
	var lo: Object = _game.loadout()
	var w0: Object = (lo.get(&"slots") as Array)[0]
	bullets.call(&"give", w0, "pierce", false)
	bullets.call(&"give", w0, "ricochet", false)
	for gun: StringName in [&"shotgun", &"launcher"]:
		lo.call(&"clear")
		lo.call(&"set_weapon", &"pistol", 1)
		w0 = (lo.get(&"slots") as Array)[0]
		bullets.call(&"give", w0, "pierce", false)
		bullets.call(&"give", w0, "ricochet", true)
		lo.call(&"set_weapon", gun, 1)
		var w: Object = (lo.get(&"slots") as Array)[1]
		bullets.call(&"give", w, "big_mag", true)
		w.set(&"reload_left", 0.0)
		w.set(&"mag_left", int(w.call(&"magazine")))
		lo.call(&"select_slot", 0)
		await _real(0.8)
		img = await _shot("9_card_fixes_%s" % gun)
		_crop(img, "9_card_fixes_%s_zoom" % gun, Rect2i(0, 0, 300, 175), 4)
		print("[m75_shots] %s magazine %d" % [gun, int(w.call(&"magazine"))])

	# 10. The par beaten (Timer 1.0, a streak): the clock readout over the player, the sparks.
	await _boot(["timer:1"], "", 30)
	_game.card.module("timer").set(&"streak", 1)
	_fight()
	await _wait(10)
	await _kill_all()
	await _real(0.08)
	img = await _shot("10a_par_readout")
	_crop(img, "10a_par_zoom", _around(_game.player.global_position, Vector2i(160, 160)), 3)
	await _real(0.35)
	img = await _shot("10b_par_coins")
	_crop(img, "10b_par_zoom", _around(_game.player.global_position, Vector2i(160, 160)), 3)

	# 11. Level-up's cells by state: prototype 3, 1.0 5, overclocked 6.
	for st in 3:
		await _boot(["level_up:%d" % st], "", 20)
		_game.loadout().give(&"shotgun", 1)
		await _real(0.5)
		img = await _shot("11_cells_state_%d" % st)
		_crop(img, "11_cells_state_%d_zoom" % st, Rect2i(0, 0, 300, 175), 4)

	# 12. Champion overclocked: every enemy crowned.
	await _boot(["champion:2"], "", 20)
	_fight()
	await _real(1.2)
	await _shot("12_all_champions")

	# 13. The mascot throws an offered chip: mid-air, then landed.
	await _boot([], "", 20)
	_fight()
	await _wait(10)
	await _kill_all()
	await _real(0.3)
	_game._show_offer({"id": "flask", "flavour": "", "line": "Try this one."})
	await _real(0.22)
	await _shot("13a_chip_thrown")
	await _real(0.6)
	await _shot("13b_chip_landed")
	quit()
