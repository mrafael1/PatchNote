extends SceneTree
## M113.6: windowed captures of the capped core, for the builder to look at.
##
##   godot --path . -s tools/card_core_shots.gd -- [out_dir]
##
## Real window at 1602 x 900. Never opens the save (the run scene does not). Shots: 1_core (a
## core on the floor with its "V1.0" plate, a prototype slotted; the 1.0+ chips with their lock),
## 2_grey (every module 1.0 or more: the grey core and its "+75" plate), 3_taken (taken: Blob's
## line, the locks gone); each with _core_zoom (x4 round the core) and _tower_zoom (x4 the bays).
## A hard timer quits the tool whatever happens.

const HARD_QUIT := 60.0
var _dir := "res://.check/m113_6"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[core_shots] hard quit")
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
	print("[core_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])
	return image


func _zoom(image: Image, r: Rect2i, name: String) -> void:
	var z := image.get_region(r.intersection(Rect2i(Vector2i.ZERO, image.get_size())))
	z.resize(z.get_width() * 4, z.get_height() * 4, Image.INTERPOLATE_NEAREST)
	z.save_png("%s/%s.png" % [_dir, name])


## The core's spot and the tower's bays, in window px.
func _zooms(image: Image, name: String) -> void:
	var view: Node2D = _game.core_view
	if is_instance_valid(view):
		var c := view.get_global_transform_with_canvas().origin
		_zoom(image, Rect2i(Vector2i(c) - Vector2i(70, 90), Vector2i(140, 120)), name + "_core_zoom")
	var tower: Node2D = _game.tower
	var kt: Script = load("res://systems/skins/art/kit_tower.gd")
	var r: Rect2 = kt.bay_rect(0)
	for i in 4:
		r = r.merge(kt.bay_rect(i))
	var xf := tower.get_global_transform_with_canvas()
	var a := xf * (r.position - Vector2(20, 6))
	var b := xf * (r.end + Vector2(20, 12))
	_zoom(image, Rect2i(Vector2i(a), Vector2i(b - a)), name + "_tower_zoom")


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(Vector2i(1602, 900))
	for i in 6:
		await process_frame
	var cg: Script = load("res://card/card_game.gd")
	cg.next_seed = 7
	cg.next_stage_no = 1
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(30)
	root.get_node("RunState").invincible = true
	_game.card.slot_in("gold", 0, 1)
	_game.card.slot_in("crates", 1, 0)
	_game.card.slot_in("timer", 2, 2)
	_game.tower.time_shift += 5000
	_game.offer_upgrade()
	_game.core["lock"] = Time.get_ticks_msec() + 600000   # it stays on the floor for the shots
	await _wait(60)
	_zooms(await _shot("1_core"), "1")
	_game.card.upgrade(1)
	await _wait(10)
	_zooms(await _shot("2_grey"), "2")
	_game.take_core()
	await _wait(30)
	_zooms(await _shot("3_taken"), "3")
	quit()
