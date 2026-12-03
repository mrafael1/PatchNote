extends SceneTree
## M74f (owner verdict on the module states): windowed captures of the new beats: Time-reload's
## big rounds, the weapon cards' locked rank cells (no Level-up / prototype / overclocked at rank
## 6 with its star) and the gold MAX beat, the Crates buffs under the hearts, Lucky 7's red "7",
## Gold's big "+154", the Swarm / Champion transform beat, the Locked room's weapon on the floor,
## the PAR stamp with its coins, and the Infinite ammo + Time-reload ring.
##
##   godot --path . -s tools/card_m74f_shots.gd -- [out_dir] [--seed=N]
##
## No --fixed-fps: the effects' clocks are real time. Never opens the save (the run scene does
## not). A hard timer quits the tool whatever happens.

const HARD_QUIT := 170.0
var _dir := "res://.check/m74f/shots"
var _seed := 7
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m74f_shots] hard quit")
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
	print("[m74f_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])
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
	var tower_cards := Rect2i(0, 0, 300, 1080)

	# 1. Weapon cards: no Level-up (one open cell, five locked), a prototype (three open).
	await _boot([], "", 40)
	var img := await _shot("1a_cards_no_level_up")
	_crop(img, "1a_cards_zoom", Rect2i(0, 0, 300, 175), 4)
	await _boot(["level_up:0"], "", 40)
	_game.loadout().give(&"shotgun", 1)
	_game.card.module("level_up").call(&"level_now")
	await _real(0.9)
	img = await _shot("1b_cards_prototype")
	_crop(img, "1b_cards_zoom", Rect2i(0, 0, 300, 175), 4)

	# 2. Level-up overclocked: the pistol to rank 6: the gold MAX beat, the star on the card.
	await _boot(["level_up:2"], "", 40)
	_game.loadout().set_weapon(&"pistol", 5)
	_game.card.module("level_up").call(&"level_now")
	await _real(0.15)
	img = await _shot("2a_max_beat")
	_crop(img, "2a_max_beat_zoom", _around(_game.player.global_position, Vector2i(120, 130)), 3)
	await _real(1.0)
	img = await _shot("2b_rank_six_card")
	_crop(img, "2b_rank_six_card_zoom", Rect2i(0, 0, 300, 175), 4)

	# 3. Time-reload overclocked: big rounds (a perfect reload, then a burst).
	await _boot(["time_reload:2"], "", 30)
	_fight()
	await _wait(6)
	var w: RefCounted = _game.loadout().current()
	w.call(&"spend_round")
	_game.reload_now()
	w.set(&"reload_ticks", load("res://paths/survival/hot_reload.gd").call(&"gold_from"))
	_game.loadout().press_reload()
	await _wait(2)
	for i in 3:
		w.set(&"ready_in", 0.0)
		_game.loadout().try_fire(Vector2(1, -0.25).normalized())
		await _wait(5)
	img = await _shot("3_big_rounds")
	_crop(img, "3_big_rounds_zoom", _around(_game.player.global_position + Vector2(150, -30), Vector2i(260, 150)), 2)

	# 4. Crates overclocked: two buffs under the hearts, then the Lucky 7 pop and the gold seven.
	await _boot(["crates:2", "lucky_7:2", "gold:2"], "", 30)
	var cr: RefCounted = _game.card.module("crates")
	cr.call(&"start_buff", "feet")
	cr.call(&"start_buff", "hands")
	cr.call(&"start_buff", "feet")
	cr.call(&"tick", 4.0)
	await _real(0.3)
	img = await _shot("4a_buffs_under_hearts")
	_crop(img, "4a_buffs_zoom", Rect2i(330, 30, 360, 110), 4)
	var at: Vector2 = _game.player.global_position + Vector2(160, -20)
	_game.lucky_pop(at)
	_game.reel_pop(at + Vector2(-330, 40), 1, "+154")
	_game.reel_pop(at + Vector2(-330, 220), 0, "+3")
	await _real(0.12)
	img = await _shot("4b_lucky_seven_pop")
	_crop(img, "4b_lucky_zoom", _around(at, Vector2i(80, 110)), 4)
	await _real(0.45)
	img = await _shot("4c_gold_seven_label")
	_crop(img, "4c_gold_label_zoom", _around(at + Vector2(-330, 40), Vector2i(200, 160)), 2)
	await _real(0.3)
	img = await _shot("4d_gold_seven_label_late")
	_crop(img, "4d_gold_label_late_zoom", _around(at + Vector2(-330, 40), Vector2i(200, 160)), 2)

	# 5. Swarm and Champion: the transform beat from the widgets (spark in flight, then the flash).
	await _boot(["swarm:1", "champion:1"], "", 30)
	_fight()
	await _real(0.12)
	await _shot("5a_transform_spark")
	await _real(0.22)
	await _shot("5b_transform_flash")
	await _real(0.5)
	await _shot("5c_transform_done")

	# 6. Locked room overclocked: the cache's weapon on the floor, the player beside it.
	await _boot(["locked_room:2"], "", 30)
	_fight()
	await _wait(6)
	await _kill_all()
	await _real(0.6)
	var lr: RefCounted = _game.card.module("locked_room")
	var cache: Node2D = lr.get(&"_cache")
	if cache != null:
		_game.player.global_position = cache.position + Vector2(-80, 0)
		await _wait(3)
		lr.call(&"open_cache")
		await _real(0.15)
		await _shot("6a_cache_gun_popping")
		await _real(0.6)
		var spot: Vector2 = lr.call(&"gun_spot")
		_game.player.global_position = spot + Vector2(0, 40)
		await _real(0.3)
		img = await _shot("6b_gun_on_floor")
		_crop(img, "6b_gun_zoom", _around(spot, Vector2i(220, 160)), 2)

	# 7. Timer 1.0, a second par in a row: the PAR x2 stamp, the coins, the widget's stamp.
	await _boot(["timer:1"], "", 30)
	_game.card.module("timer").set(&"streak", 1)
	_fight()
	await _wait(10)
	await _kill_all()
	await _real(0.02)
	img = await _shot("7a_par_stamp")
	_crop(img, "7a_par_zoom", _around(_game.player.global_position, Vector2i(160, 160)), 3)
	await _real(0.25)
	img = await _shot("7b_par_coins")
	_crop(img, "7b_widget", tower_cards)

	# 8. Infinite ammo + Time-reload: the ring turning over the player, a completed turn's tick.
	await _boot(["infinite_ammo:1", "time_reload:1"], "", 30)
	var tr: RefCounted = _game.card.module("time_reload")
	await _real(0.6)
	img = await _shot("8a_combo_ring")
	_crop(img, "8a_ring_zoom", _around(_game.player.global_position, Vector2i(110, 130)), 3)
	tr.set(&"ring_t", 2.95)   # just before the turn completes (Tuning.card_combo_cycle_s 3.0)
	await _real(0.12)
	img = await _shot("8b_combo_tick")
	_crop(img, "8b_tick_zoom", _around(_game.player.global_position, Vector2i(110, 130)), 3)
	print("[m74f_shots] combo hits %d" % int(tr.get(&"combo_hits")))

	# 9. Owner (M74e play): the ammo tray on every weapon: plain, big magazine +50% / +100%,
	# Infinite ammo, both. One sheet: a row per weapon, a column per case (the card crops).
	await _boot([], "", 20)
	var bullets: GDScript = load("res://card/card_bullets.gd")
	var cases := ["plain", "mag50", "mag100", "endless", "endless_mag100"]
	var guns := ["pistol", "shotgun", "laser", "launcher", "revolver"]
	var cw := 150
	var ch := 175
	var sheet := Image.create(cw * cases.size(), ch * guns.size(), false, Image.FORMAT_RGBA8)
	for gi in guns.size():
		var lo: Object = _game.loadout()
		lo.call(&"clear")
		var slot := 0
		if guns[gi] != "pistol":
			lo.call(&"set_weapon", StringName(guns[gi]), 1)
			slot = 1
		lo.call(&"select_slot", slot)
		var w2: Object = (lo.get(&"slots") as Array)[slot]
		for ci in cases.size():
			var c: String = cases[ci]
			(w2.get(&"card_mods") as Array).clear()
			w2.set(&"card_mag_scale", 0.0)
			w2.set(&"card_endless", c.begins_with("endless"))
			if c.ends_with("mag50"):
				bullets.call(&"give", w2, "big_mag", false)
			elif c.ends_with("mag100"):
				bullets.call(&"give", w2, "big_mag", true)
			w2.set(&"reload_left", 0.0)
			w2.set(&"mag_left", int(w2.call(&"magazine")))
			await _wait(3)
			await _real(0.6)   # the tower redraws its cards on its own beat
			img = await _shot("9_tray_tmp")
			sheet.blit_rect(img, Rect2i(slot * 141, 0, cw, ch), Vector2i(ci * cw, gi * ch))
			print("[m74f_shots] tray %s %s: %d rounds, endless %s" % [guns[gi], c, int(w2.call(&"magazine")), str(w2.get(&"card_endless"))])
	sheet.resize(sheet.get_width() * 2, sheet.get_height() * 2, Image.INTERPOLATE_NEAREST)
	sheet.save_png("%s/9_ammo_trays_sheet.png" % _dir)

	# 10. Owner (M74e play): the LVL UP beat with the ranked gun's icon (a plain level, 1.0).
	await _boot(["level_up:1"], "", 30)
	_game.loadout().give(&"shotgun", 1)
	_game.loadout().select_slot(1)
	_game.card.module("level_up").call(&"level_now")
	await _real(0.2)
	img = await _shot("10_lvl_up_with_gun")
	_crop(img, "10_lvl_up_with_gun_zoom", _around(_game.player.global_position, Vector2i(110, 130)), 3)

	# 11. Owner (M74e play): an offer after a clear: the mascot stays parked on its ledge.
	await _boot([], "", 30)
	_fight()
	await _wait(10)
	await _kill_all()
	await _real(0.5)
	await _shot("11_offer_mascot_parked")
	quit()
