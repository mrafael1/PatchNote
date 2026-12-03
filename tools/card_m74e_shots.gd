extends SceneTree
## M74e (owner playtest): windowed captures of the feedback patch: a room at the start without
## Level-up (the weapon card's rank cells), the LVL UP beat on the player, a bullet-mod card
## taken, the boss's upgrade core on the floor, in flight to the tower and landed (the bay's
## blink and the plate), and the armory's exit door (at rest, the player walking into it, the
## red blink with a chip on the floor).
##
##   godot --path . -s tools/card_m74e_shots.gd -- [out_dir] [--seed=N]
##
## No --fixed-fps: the effects' clocks are real time. Never opens the save (the run scene does
## not). A hard timer quits the tool whatever happens.

const HARD_QUIT := 150.0
var _dir := "res://.check/m74e/shots"
var _seed := 7
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m74e_shots] hard quit")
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
	print("[m74e_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])
	return image


## A region of `image` (screen px), scaled up `zoom` times with whole pixels.
func _crop(image: Image, name: String, r: Rect2i, zoom := 1) -> void:
	var part := image.get_region(r.intersection(Rect2i(Vector2i.ZERO, image.get_size())))
	if zoom > 1:
		part.resize(part.get_width() * zoom, part.get_height() * zoom, Image.INTERPOLATE_NEAREST)
	part.save_png("%s/%s.png" % [_dir, name])


## The screen rect of a world point's surroundings (world px), `half` screen px each way.
func _around(world: Vector2, half: Vector2i) -> Rect2i:
	var p: Vector2 = _game._ui.position + (Vector2(_game.room_at) + world / float(_game.WORLD_PX)) * float(_game.k)
	return Rect2i(Vector2i(p) - half, half * 2)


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


func _art() -> Vector2:
	return _game.player.global_position / float(_game.WORLD_PX)


## Holds `action` until the player's art coordinate `axis` passes `goal` (negative: under -goal)
## or `stop` says so.
func _walk(action: StringName, axis: int, goal: float, stop := Callable()) -> void:
	Input.action_press(action)
	for i in 600:
		await physics_frame
		if stop.is_valid() and bool(stop.call()):
			break
		var v: float = _art()[axis]
		if (goal >= 0.0 and v >= goal) or (goal < 0.0 and v <= -goal):
			break
	Input.action_release(action)
	await _wait(2)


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

	# 1. A room at the start, no Level-up: the weapon card's rank cells.
	await _boot([], "", 60)
	var img := await _shot("1_room_start")
	_crop(img, "1b_weapon_card_zoom", Rect2i(0, 0, 300, 180), 3)

	# 2. The LVL UP beat (Level-up 1.0): early (ring, sparkles) and late (the text floating up).
	await _boot(["level_up:1", "gold:1"], "", 60)
	_game.card.module("level_up").set(&"waiting", 1)
	await _real(0.12)
	img = await _shot("2a_lvl_up_early")
	_crop(img, "2a_lvl_up_early_zoom", _around(_game.player.global_position, Vector2i(110, 120)), 3)
	await _real(0.3)
	img = await _shot("2b_lvl_up_late")
	_crop(img, "2b_lvl_up_late_zoom", _around(_game.player.global_position, Vector2i(110, 120)), 3)

	# 3. A bullet-mod card: dealt, then walked onto.
	await _boot(["booster:0"], "", 60)
	var bo: RefCounted = _game.card.module("booster")
	bo.call(&"add_pack")
	Input.action_press(&"open_pack")
	await _wait(2)
	Input.action_release(&"open_pack")
	await _real(0.5)
	var cards: Array = bo.get(&"cards")
	if not cards.is_empty():
		var spot: Vector2 = (cards[0] as Node).get(&"spot")
		_game.player.global_position = spot + Vector2(-90, 0)
		await _wait(2)
		await _walk(&"move_right", 0, spot.x / 3.0 + 4.0, func() -> bool: return int(bo.get(&"taken")) > 0)
		await _real(0.05)
		await _shot("3_mod_card_taken")

	# 4. The boss's upgrade core: on the floor, in flight, landed.
	await _boot(["gold:0", "timer:1", "swarm:2"], "boss", 40)
	for e in get_nodes_in_group(&"enemy"):
		if e.get(&"card_boss") == true:
			for c in e.get_children():
				if c.has_method(&"kill") and c.has_method(&"heal"):
					c.call(&"kill", load("res://core/damage_info.gd").call(&"make", 9999.0, &"projectile", &"player", Vector2.ZERO))
	await _real(0.25)
	await _shot("4a_core_popping")
	await _real(1.4)
	var core_at: Vector2 = _game.call(&"core_spot")
	img = await _shot("4b_core_on_floor")
	_crop(img, "4b_core_zoom", _around(core_at, Vector2i(80, 90)), 4)
	var left := core_at + Vector2(-100, 0)
	_game.player.global_position = left
	await _wait(2)
	await _walk(&"move_right", 0, core_at.x / 3.0, func() -> bool: return int(_game.get(&"cores_taken")) > 0)
	await _real(0.15)
	await _shot("4c_core_flying")
	await _real(0.45)
	img = await _shot("4d_core_landed")
	_crop(img, "4d_core_landed_left", Rect2i(0, 0, 1100, img.get_height()))
	await _real(0.9)
	await _shot("4e_core_plate_held")

	# 5. The armory's door: at rest, walking in from the entry, the red blink with a chip down.
	await _boot(["gold:0", "booster:1", "timer:2"], "terminal", 30)
	var t: Node2D = _game.terminal
	var w: int = t.size.x
	img = await _shot("5a_armory_door")
	var gap: Rect2 = Rect2(kt.passage_rect(w))
	await _walk(&"move_right", 0, gap.get_center().x)
	await _walk(&"move_up", 1, -(kt.WALL_H + 6.0))
	await _real(0.1)
	img = await _shot("5b_near_the_door")
	_game.drop_chip("swarm", -1, -1, 1)
	await _wait(30)
	await _walk(&"move_up", 1, -(kt.WALL_H - kt.DOOR_GO - 3.0), func() -> bool: return not t.is_open)
	await _real(0.05)
	img = await _shot("5c_door_asks_a")
	_crop(img, "5c_door_zoom", _around(Vector2(kt.door_rect(w).get_center()) * 3.0, Vector2i(150, 170)), 2)
	await _real(0.27)
	await _shot("5d_door_asks_b")
	await _walk(&"move_down", 1, kt.WALL_H + 4.0)
	await _walk(&"move_up", 1, -(kt.WALL_H - kt.DOOR_GO - 3.0), func() -> bool: return not t.is_open)
	await _real(0.3)
	await _shot("5e_deployed_stage_2")
	print("[m74e_shots] deployed: %s, stage %d" % [str(not t.is_open), int(_game.stage_no)])
	quit()
