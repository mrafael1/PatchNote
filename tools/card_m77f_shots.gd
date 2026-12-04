extends SceneTree
## M77f (owner playtest 2026-12-04): Level-up blocked (the bar full, steel, a lock; a tower crop)
## and a bonus-heart level (the heart with an up arrow over "LVL UP"). A real window at 1920x1080.
##
##   godot --path . -s tools/card_m77f_shots.gd -- [out_dir] [--seed=N]
##
## Never opens the save (the run scene does not). A hard timer quits the tool whatever happens.

const HARD_QUIT := 90.0
var _dir := "res://.check/m77f/shots"
var _seed := 7
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m77f_shots] hard quit")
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
	print("[m77f_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])
	return image


func _crop(image: Image, name: String, r: Rect2i, zoom := 1) -> void:
	var part := image.get_region(r.intersection(Rect2i(Vector2i.ZERO, image.get_size())))
	if zoom > 1:
		part.resize(part.get_width() * zoom, part.get_height() * zoom, Image.INTERPOLATE_NEAREST)
	part.save_png("%s/%s.png" % [_dir, name])


func _player_rect(r := 70) -> Rect2i:
	var p: Vector2 = _game.player.get_global_transform_with_canvas().origin
	return Rect2i(Vector2i(p) - Vector2i(r * 3, r * 3), Vector2i(r * 6, r * 6))


func _boot() -> void:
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
	await _wait(30)


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	await _wait(6)

	# 1. Level-up blocked: every gun at the cap, its hearts given, a level waiting.
	await _boot()
	_game.card.slot_in("level_up", -1, 0)
	await _wait(5)
	var m: Object = _game.card.module("level_up")
	var lo: Object = _game.loadout()
	for w: Object in (lo.get(&"slots") as Array):
		lo.call(&"set_weapon", (w.get(&"def") as Object).get(&"id"), int(lo.get(&"rank_cap")))
	_game.level_hearts = int(m.call(&"hearts_of", 0))
	m.call(&"_on_gem", 6)
	await _real(3.0)   # the install timeline plays first
	var img := await _shot("a_level_blocked")
	var at: Vector2 = _game._ui.position
	_crop(img, "a_level_blocked_tower", Rect2i(Vector2i(at), Vector2i(102 * int(_game.k), 300 * int(_game.k))), 2)

	# 2. A bonus-heart level: the heart with an up arrow over "LVL UP".
	await _boot()
	_game.card.slot_in("level_up", -1, 0)
	await _wait(5)
	m = _game.card.module("level_up")
	lo = _game.loadout()
	for w: Object in (lo.get(&"slots") as Array):
		lo.call(&"set_weapon", (w.get(&"def") as Object).get(&"id"), int(lo.get(&"rank_cap")))
	_game.level_hearts = 0
	m.call(&"level_now")
	await _real(0.25)
	img = await _shot("b_heart_level")
	_crop(img, "b_heart_level_zoom", _player_rect(), 2)
	quit(0)
