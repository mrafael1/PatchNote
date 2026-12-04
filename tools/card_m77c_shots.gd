extends SceneTree
## M77c: the owner's M77 feedback, for the builder to look at. A real window (no --fixed-fps) at
## 1920x1080: a gun on the floor, then E swapping it with the (evolved, ranked) gun in hand, which
## lies where the new one lay; a gun bought in the armory lying on its floor (and the canister off
## the mascot's ledge); the Mutation banner's red danger bars; a cleared room's doors under
## Anticipation's plates (no chevron tip); the route screen's footer; the tower with Gold's coin,
## Lucky 7's red 7 and the Evolve / Fusion prototypes.
##
##   godot --path . -s tools/card_m77c_shots.gd -- [out_dir] [--seed=N]
##
## Never opens the save (the run scene does not). A hard timer quits the tool whatever happens.

const HARD_QUIT := 200.0
const ACTION := {"n": &"move_up", "s": &"move_down", "w": &"move_left", "e": &"move_right"}
var _dir := "res://.check/m77c/shots"
var _seed := 7
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m77c_shots] hard quit")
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
	print("[m77c_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])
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


func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	await _real(0.05)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	await _real(0.1)


func _kill_all() -> void:
	for round_n in 3:
		for e in get_nodes_in_group(&"enemy"):
			for c in e.get_children():
				if c.has_method(&"kill") and c.has_method(&"heal") and not bool(c.get(&"dead")):
					c.call(&"kill", load("res://core/damage_info.gd").call(&"make", 999.0, &"projectile", &"player", Vector2.ZERO))
		await _wait(6)


func _route() -> bool:
	var path: RefCounted = _game.card.module("path")
	for side: String in ["n", "e", "s", "w"]:
		var r: Object = _game.room()
		if r.doors.has(side) and bool(path.call(&"deals", r.doors[side])):
			_game.player.global_position = load("res://card/stage_room.gd").call(&"entry_point", side)
			Input.action_press(ACTION[side])
			var until := Time.get_ticks_msec() + 2000
			while not is_instance_valid(_game.route) and Time.get_ticks_msec() < until:
				await process_frame
			Input.action_release(ACTION[side])
			return is_instance_valid(_game.route)
	return false


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	await _wait(6)

	# 1. A laser on the floor, the evolved rank-3 shotgun in hand: E swaps them.
	await _boot([])
	await _kill_all()
	_hand(["pistol", "shotgun"], [1, 3])
	_game.loadout().set(&"active", 1)
	load("res://card/card_guns.gd").call(&"evolve", _game.loadout().call(&"current"))
	var spot: Vector2 = _game.player.global_position + Vector2(90, 0)
	_game.floor_guns.place("laser", _game.current, spot)
	await _real(0.6)
	var img := await _shot("a_floor_gun")
	_crop(img, "a_floor_gun_zoom", _player_rect(70), 2)
	_game.player.global_position = spot
	await _real(0.3)
	await _key(KEY_E)
	_game.player.global_position = spot + Vector2(-90, 0)
	await _real(0.6)
	img = await _shot("b_swapped")
	_crop(img, "b_swapped_zoom", _player_rect(70), 2)
	_crop(img, "b_swapped_tower", _tower_rect(70), 2)
	print("[m77c_shots] floor: %s" % str(_game.floor_guns.guns.map(func(d: Dictionary) -> String: return String(d["gun"]))))

	# 2. The armory: a bought gun on its floor; the canister off the mascot's ledge.
	_game.dev_room("terminal")
	await _real(1.0)
	_game.bits = 999
	_game.terminal.call(&"buy", 0)
	await _real(1.2)
	img = await _shot("c_armory_bought_gun")
	_crop(img, "c_armory_ledge_zoom", Rect2i(Vector2i(_room_rect().position) + Vector2i(0, _room_rect().size.y - 300), Vector2i(600, 300)), 2)

	# 3. The Mutation banner's red danger bars.
	await _boot([])
	var b: Node2D = load("res://card/rule_banner.gd").new()
	b.set(&"rule", "giants")
	b.set(&"title", "GIANTS")
	b.set(&"danger", 2)
	b.set(&"age", 0.3)
	_game.ui_add(b, Vector2(216, 18))
	await _real(0.25)
	img = await _shot("d_rule_banner")
	_crop(img, "d_rule_banner_zoom", Rect2i(Vector2i(_room_rect().position) + Vector2i(_room_rect().size.x / 2 - 300, 0), Vector2i(600, 160)), 2)

	# 4. A cleared room with Anticipation's plates: no chevron tip over them.
	await _boot(["anticipation:1"], 90)
	await _kill_all()
	_game.player.global_position = load("res://card/stage_room.gd").call(&"middle")
	await _real(1.0)
	img = await _shot("e_cleared_plates")
	_crop(img, "e_cleared_plates_room", _room_rect())

	# 5. The route screen's footer.
	await _boot(["path:1"], 60)
	var ok := await _route()
	await _real(0.6)
	print("[m77c_shots] route %s" % ok)
	img = await _shot("f_route")
	_crop(img, "f_route_footer_zoom", Rect2i(Vector2i(_room_rect().position) + Vector2i(0, _room_rect().size.y - 90), Vector2i(_room_rect().size.x, 90)), 2)
	if is_instance_valid(_game.route):
		_key(KEY_E)
		await _real(0.5)

	# 6. The tower: Gold's coin, Lucky 7's red 7, the Evolve and Fusion prototypes.
	await _boot(["gold:0", "lucky_7:1", "evolve:0", "fusion:0"], 90)
	await _real(0.8)
	img = await _shot("g_tower")
	_crop(img, "g_tower_zoom", _tower_rect(), 2)
	quit(0)
