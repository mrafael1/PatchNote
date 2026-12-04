extends SceneTree
## M77d: the per-module evolutions, for the builder to look at. A real window (no --fixed-fps) at
## 1920x1080: the tower with Evolve overclocked (its own EVOLVED tab and the evolved module's, both
## guns evolved); Teleport's decoy with the enemies turning to it; Swarm's allies with their lime
## rings; the Mutation banner with the second rule and "E: SWAP"; the Bank's twin piggies; Slow
## motion's shots hanging in stopped time; a crate's two buffs on the hearts row (right of the
## north door since the M77d review); a champion's mod card; Grapple's blast on arrival; Gold's
## topped-up skull ("+7"). M77d review: an enemy standing on the decoy (b2), the evolution sign's
## module badge (f_slow_released).
##
##   godot --path . -s tools/card_m77d_shots.gd -- [out_dir] [--seed=N]
##
## Never opens the save (the run scene does not). A hard timer quits the tool whatever happens.

const HARD_QUIT := 240.0
var _dir := "res://.check/m77d/shots"
var _seed := 7
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m77d_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _real(s: float) -> void:
	var until := Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame


func _shot(name: String) -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s.png" % [_dir, name]
	print("[m77d_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])
	return image


func _crop(image: Image, name: String, r: Rect2i, zoom := 1) -> void:
	var part := image.get_region(r.intersection(Rect2i(Vector2i.ZERO, image.get_size())))
	if zoom > 1:
		part.resize(part.get_width() * zoom, part.get_height() * zoom, Image.INTERPOLATE_NEAREST)
	part.save_png("%s/%s.png" % [_dir, name])


func _tower_rect(h := 300) -> Rect2i:
	var at: Vector2 = _game._ui.position
	return Rect2i(Vector2i(at), Vector2i(102 * int(_game.k), h * int(_game.k)))


func _player_rect(r := 70) -> Rect2i:
	var p: Vector2 = _game.player.get_global_transform_with_canvas().origin
	return Rect2i(Vector2i(p) - Vector2i(r * 3, r * 3), Vector2i(r * 6, r * 6))


func _room_rect() -> Rect2i:
	var at: Vector2 = _game._ui.position + Vector2(_game.room_at) * float(_game.k)
	var sz: Vector2 = Vector2(load("res://card/stage_room.gd").call(&"art_size")) * float(_game.k)
	return Rect2i(Vector2i(at), Vector2i(sz))


func _boot(modules: Array, settle := 40) -> void:
	if is_instance_valid(_game):
		_game.queue_free()
		await _wait(3)
	root.get_node("RunState").call(&"clear_pauses")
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


func _hand(ids: Array, ranks: Array = []) -> void:
	var lo: Object = _game.loadout()
	lo.call(&"clear")
	for i in ids.size():
		var r := int(ranks[i]) if i < ranks.size() else 1
		if i == 0:
			lo.call(&"replace_slot", 0, StringName(ids[i]), r)
		else:
			lo.call(&"set_weapon", StringName(ids[i]), r)
	lo.set(&"active", 0)
	_game.lend_magazines()


func _fight(skip := 0) -> void:
	for r in _game.stage.rooms:
		if String(r.kind) == "normal" and not r.cleared:
			if skip <= 0:
				_game.enter_room(r.index, "")
				_game.player.global_position = load("res://card/stage_room.gd").call(&"middle")
				await _real(0.9)
				return
			skip -= 1


func _foes() -> Array:
	return get_nodes_in_group(&"enemy").filter(func(e: Node) -> bool: return not e.is_queued_for_deletion())


func _kill(e: Node) -> void:
	for c in e.get_children():
		if c.has_method(&"kill") and c.has_method(&"heal") and not bool(c.get(&"dead")):
			c.call(&"kill", load("res://core/damage_info.gd").call(&"make", 999.0, &"projectile", &"player", (e as Node2D).global_position))


func _evolve(id: String) -> Object:
	var m: Object = _game.card.module(id)
	m.call(&"set_evolved", true)
	return m


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	await _wait(6)

	# 1. The tower: Evolve overclocked evolves itself (both guns) and Auto-fire (its tab).
	await _boot([])
	_hand(["pistol", "shotgun"], [2, 2])
	_game.card.slot_in("auto_fire", -1, 2)
	_game.card.slot_in("evolve", -1, 2)
	await _real(1.5)
	print("[m77d_shots] tower looks %s" % str((_game.loadout().get(&"slots") as Array).map(
		func(w: Object) -> String: return String(load("res://card/card_guns.gd").call(&"look_of", w)))))
	var img := await _shot("a_tower_evolved")
	_crop(img, "a_tower_evolved_zoom", _tower_rect(), 2)

	# 2. Teleport's decoy: the enemies turn to it.
	await _boot(["teleport:2"])
	_evolve("teleport")
	await _fight()
	var from: Vector2 = _game.player.global_position
	_game.card.module("teleport").call(&"blink", Vector2.LEFT)
	await _real(0.7)
	img = await _shot("b_teleport_decoy")
	_crop(img, "b_teleport_decoy_room", _room_rect())
	var on_decoy := _foes()
	if not on_decoy.is_empty():
		(on_decoy[0] as Node2D).global_position = from + Vector2(6, 4)
	await _real(0.1)
	img = await _shot("b2_enemy_on_decoy")
	var dp := Vector2i((_game.world as Node2D).get_global_transform_with_canvas() * from)
	_crop(img, "b2_enemy_on_decoy_zoom", Rect2i(dp + Vector2i(-190, -130), Vector2i(380, 220)), 2)

	# 3. Swarm's allies: lime rings, shooting the others.
	await _boot(["swarm:2"])
	_evolve("swarm")
	await _fight()
	await _real(0.5)
	img = await _shot("c_swarm_allies")
	_crop(img, "c_swarm_allies_room", _room_rect())

	# 4. The Mutation banner with the second rule and E: SWAP.
	await _boot(["mutation:2"])
	_evolve("mutation")
	await _fight()
	await _real(0.1)
	img = await _shot("d_mutation_two_rules")
	_crop(img, "d_mutation_two_rules_zoom", Rect2i(Vector2i(_room_rect().position) + Vector2i(_room_rect().size.x / 2 - 400, 0), Vector2i(800, 320)), 2)

	# 5. The Bank's twin piggies.
	await _boot(["bank:2"])
	_evolve("bank")
	await _real(1.2)
	img = await _shot("e_bank_twin")
	_crop(img, "e_bank_twin_zoom", _player_rect(70), 2)

	# 6. Slow motion: shots hanging in stopped time.
	await _boot(["slow_motion:2"])
	var slow := _evolve("slow_motion")
	await _fight()
	slow.set(&"held", true)
	await _real(0.2)
	var p: Vector2 = _game.player.get_global_transform_with_canvas().origin
	Input.warp_mouse(p + Vector2(300, -40))
	Input.action_press(&"shoot")
	await _real(0.5)
	Input.action_release(&"shoot")
	await _real(0.1)
	img = await _shot("f_slow_hung_shots")
	_crop(img, "f_slow_hung_shots_zoom", _player_rect(110))
	print("[m77d_shots] hung %d" % (slow.call(&"hung") as Array).size())
	slow.set(&"held", false)
	await _real(0.15)
	img = await _shot("f_slow_released")
	_crop(img, "f_slow_released_zoom", _player_rect(110))

	# 7. A crate's two buffs under the hearts; 8. a champion's mod card.
	await _boot(["crates:2", "champion:1"])
	_evolve("crates")
	_evolve("champion")
	await _fight()
	var crates: Object = _game.card.module("crates")
	var standing: Array = crates.call(&"standing")
	if not standing.is_empty():
		crates.call(&"break_crate", standing[0])
	await _real(1.0)
	var champ: Object = _game.card.module("champion")
	var c: Variant = champ.call(&"champion")
	if c != null:
		_kill(c)
	await _real(0.8)
	img = await _shot("g_crate_buffs_champion_card")
	_crop(img, "g_crate_buffs_zoom", Rect2i(Vector2i(_room_rect().position), Vector2i(_room_rect().size.x, 140)))
	_crop(img, "g_champion_card_room", _room_rect())

	# 9. Grapple: the pulled enemy explodes on arrival.
	await _boot(["grapple:1"])
	var hook := _evolve("grapple")
	await _fight()
	var foes := _foes()
	if not foes.is_empty():
		(foes[0] as Node2D).global_position = _game.player.global_position + Vector2(260, 0)
	hook.call(&"throw", Vector2.RIGHT)
	var until := Time.get_ticks_msec() + 1500
	while int(hook.get(&"blasts")) == 0 and Time.get_ticks_msec() < until:
		await process_frame
	await _wait(2)
	img = await _shot("h_grapple_blast")
	_crop(img, "h_grapple_blast_zoom", _player_rect(110))

	# 10. Gold: a topped-up spin's pop.
	await _boot(["gold:2"])
	_evolve("gold")
	await _fight()
	foes = _foes()
	if not foes.is_empty():
		(foes[0] as Node2D).global_position = _game.player.global_position + Vector2(140, 0)
		_kill(foes[0])
	await _real(0.55)
	img = await _shot("i_gold_topped")
	_crop(img, "i_gold_topped_zoom", _player_rect(90), 2)
	quit(0)
