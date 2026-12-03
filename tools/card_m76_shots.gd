extends SceneTree
## M76: the Path module's route screen and Anticipation's door plates, for the builder to set
## beside the v13 map mockup's scenes 8 and 7. A real window (no --fixed-fps) at 1920x1080:
## the plates of a room (Anticipation 1.0), the same doors with Path slotted (a question mark
## for a room not dealt yet), the route screen as a prototype (two cards), 1.0 (three) and
## overclocked (the numbers, R REROLL), the 534 x 300 frame's narrow route, the tower with the
## Path chip and widget, a CACHE room's cache and a RESTORE room's station.
##
##   godot --path . -s tools/card_m76_shots.gd -- [out_dir] [--seed=N]
##
## Never opens the save (the run scene does not). A hard timer quits the tool whatever happens.

const HARD_QUIT := 240.0
const ACTION := {"n": &"move_up", "s": &"move_down", "w": &"move_left", "e": &"move_right"}
var _dir := "res://.check/m76"
var _seed := 7
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m76_shots] hard quit")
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
	print("[m76_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])
	return image


func _crop(image: Image, name: String, r: Rect2i, zoom := 1) -> void:
	var part := image.get_region(r.intersection(Rect2i(Vector2i.ZERO, image.get_size())))
	if zoom > 1:
		part.resize(part.get_width() * zoom, part.get_height() * zoom, Image.INTERPOLATE_NEAREST)
	part.save_png("%s/%s.png" % [_dir, name])


## The room's rectangle on the screen.
func _room_rect() -> Rect2i:
	var at: Vector2 = _game._ui.position + Vector2(_game.room_at) * float(_game.k)
	var sz: Vector2 = Vector2(load("res://card/stage_room.gd").call(&"art_size")) * float(_game.k)
	return Rect2i(Vector2i(at), Vector2i(sz))


func _boot(modules: Array, art := Vector2i.ZERO, settle := 60) -> void:
	if is_instance_valid(_game):
		_game.queue_free()
		await _wait(3)
	root.get_node("RunState").call(&"clear_pauses")
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = _seed
	script.set(&"force_art", art)
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(10)
	root.get_node("RunState").invincible = true
	for spec: String in modules:
		var part := spec.split(":")
		_game.card.slot_in(part[0], -1, int(part[1]) if part.size() > 1 else 0)
	await _wait(settle)


## Walks out into a room Path deals: the route screen opens.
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


func _kill_all() -> void:
	for round_n in 3:
		for e in get_nodes_in_group(&"enemy"):
			for c in e.get_children():
				if c.has_method(&"kill") and c.has_method(&"heal") and not bool(c.get(&"dead")):
					c.call(&"kill", load("res://core/damage_info.gd").call(&"make", 999.0, &"projectile", &"player", Vector2.ZERO))
		await _wait(6)


func _play() -> void:
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	await _wait(6)
	# 1. Anticipation's plates (scene 7), then with Path slotted (a fresh room: a question mark).
	await _boot(["anticipation:1"], Vector2i.ZERO, 90)
	_game.player.global_position = load("res://card/stage_room.gd").call(&"middle")
	await _real(0.6)
	var img := await _shot("s7_plates")
	_crop(img, "s7_room", _room_rect())
	_game.card.slot_in("path", -1, 1)
	await _real(0.5)
	img = await _shot("s7_plates_path")
	_crop(img, "s7_room_path", _room_rect())
	# 2. The route screen (scene 8): 1.0, a prototype, overclocked.
	for spec: String in ["path:1", "path:0", "path:2"]:
		await _boot([spec])
		var ok := await _route()
		print("[m76_shots] %s route %s hand %s" % [spec, ok, str(_game.card.module("path").get(&"hand"))])
		await _real(0.4)
		img = await _shot("s8_route_%s" % spec.replace(":", "_"))
		_crop(img, "s8_room_%s" % spec.replace(":", "_"), _room_rect())
	# The choice moved to the second card (the gold frame and wire follow it).
	var ev := InputEventKey.new()
	ev.keycode = KEY_DOWN
	ev.pressed = true
	Input.parse_input_event(ev)
	await _real(0.3)
	img = await _shot("s8_route_moved")
	_crop(img, "s8_room_moved", _room_rect())
	# The tower: the Path chip and widget.
	var hand: Array = _game.card.module("path").get(&"hand")
	ev = InputEventKey.new()
	ev.keycode = KEY_E
	ev.pressed = true
	Input.parse_input_event(ev)
	await _real(0.8)
	print("[m76_shots] took %s" % String(hand[1]))
	img = await _shot("p1_after_go")
	_crop(img, "p1_tower_zoom", Rect2i(0, 0, 330, 1080), 2)
	# 3. The narrow frame (534 x 300 art: a 27 x 18 room).
	await _boot(["path:1"], Vector2i(534, 300))
	await _route()
	await _real(0.4)
	img = await _shot("s8_route_narrow")
	_crop(img, "s8_room_narrow", _room_rect())
	# 4. What the cards make: a CACHE room's cache once clean, a RESTORE room's station.
	await _boot(["path:1", "anticipation:1"])
	var path: RefCounted = _game.card.module("path")
	for c: String in ["cache", "restore"]:
		for side: String in ["n", "e", "s", "w"]:
			var r: Object = _game.room()
			if r.doors.has(side) and bool(path.call(&"deals", r.doors[side])):
				var to: int = r.doors[side]
				path.call(&"draw_hand", to)
				path.call(&"deal", to, c)
				_game.enter_room(to, {"n": "s", "s": "n", "e": "w", "w": "e"}[side])
				break
		await _real(0.6)
		await _kill_all()
		await _real(0.8)
		img = await _shot("c_%s_room" % c)
		_crop(img, "c_%s_zoom" % c, _room_rect())
		# the next card is dealt from here (the start may have no fresh door left)


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	await _play()
	quit()
