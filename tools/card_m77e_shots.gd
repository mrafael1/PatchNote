extends SceneTree
## M77e (owner playtest 2026-12-04): guns on the floor (the small side view, the rarity outline;
## a common, a rare, an epic and a legendary beside the player) and Quick-draw's "x2" over the
## player (just fired, then half drained). A real window at 1920x1080.
##
##   godot --path . -s tools/card_m77e_shots.gd -- [out_dir] [--seed=N]
##
## Never opens the save (the run scene does not). A hard timer quits the tool whatever happens.

const HARD_QUIT := 90.0
var _dir := "res://.check/m77e/shots"
var _seed := 7
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m77e_shots] hard quit")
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
	print("[m77e_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])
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

	# 1. Four guns on the floor beside the player: common, rare, epic, legendary.
	await _boot()
	var p: Vector2 = _game.player.global_position
	var ids := ["pistol", "laser", "packet_smg", "bit_gun"]
	for i in ids.size():
		_game.floor_guns.place(ids[i], _game.here(), p + Vector2(-150 + i * 100, 90))
	await _real(0.6)
	var img := await _shot("a_floor_guns")
	_crop(img, "a_floor_guns_zoom", _player_rect(), 2)

	# 2. Quick-draw: the switch onto a full ring; the "x2" just fired, then half drained.
	await _boot()
	_game.loadout().call(&"give", &"shotgun", 1)
	_game.loadout().call(&"select_slot", 0)
	_game.card.slot_in("quick_draw", -1, 0)
	await _wait(5)
	var m: Object = _game.card.module("quick_draw")
	(m.get(&"_charge") as Dictionary)[(_game.loadout().get(&"slots") as Array)[1]] = 1.0
	_game.loadout().call(&"select_slot", 1)
	await _real(0.08)
	img = await _shot("b_draw_mark_fired")
	_crop(img, "b_draw_mark_fired_zoom", _player_rect(), 2)
	await _real(0.45)
	img = await _shot("c_draw_mark_half")
	_crop(img, "c_draw_mark_half_zoom", _player_rect(), 2)
	quit(0)
