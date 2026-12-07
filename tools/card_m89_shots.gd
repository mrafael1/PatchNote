extends SceneTree
## M89.2: windowed captures of the boss room's teleporter. A real window.
##
##   godot --path . -s tools/card_m89_shots.gd
##
## Writes res://.check/m89_2/tele_before.png (the boss dying), tele_open.png (the teleporter with its
## NEXT STAGE arrow), tele_armory.png (walked onto: the armory). Never opens the save. A hard timer quits.

const HARD_QUIT := 120.0
var _dir := "res://.check/m89_2"
var _seed := 11
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m89_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _real(s: float) -> void:
	var until := Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame


func _x(img: Image, z: int) -> Image:
	var c := img.duplicate() as Image
	c.resize(c.get_width() * z, c.get_height() * z, Image.INTERPOLATE_NEAREST)
	return c


func _save(img: Image, name: String) -> void:
	var p := "%s/%s.png" % [_dir, name]
	print("[m89_shots] %s (%d) %dx%d" % [p, img.save_png(p), img.get_width(), img.get_height()])


## The art frame, sampled back to native art px.
func _native() -> Image:
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	var k := int(_game.k)
	var at := Vector2i(_game._ui.position)
	var art: Vector2i = _game.art
	var out := Image.create(art.x, art.y, false, Image.FORMAT_RGBA8)
	for y in art.y:
		for x in art.x:
			out.set_pixel(x, y, shot.get_pixel(mini(at.x + x * k + k / 2, shot.get_width() - 1), mini(at.y + y * k + k / 2, shot.get_height() - 1)))
	return out


func _shot(name: String) -> void:
	_save(_x(await _native(), 2), name)


func _rs() -> Node:
	return root.get_node("RunState")


func _boot(stage_n := 0, level := 0) -> void:
	if is_instance_valid(_game):
		_game.queue_free()
		await _wait(3)
	_rs().call(&"clear_pauses")
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = _seed
	script.next_room = ""
	script.next_stage_no = stage_n
	script.next_difficulty = level
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(10)
	_rs().invincible = true


func _kill_all() -> void:
	for round_n in 3:
		for e in get_nodes_in_group(&"enemy"):
			for c in e.get_children():
				if c.has_method(&"kill") and c.has_method(&"heal") and not bool(c.get(&"dead")):
					c.call(&"kill", load("res://core/damage_info.gd").call(&"make", 999.0, &"projectile", &"player", (e as Node2D).global_position))
		await _wait(6)
	for p in get_nodes_in_group(&"enemy_projectile"):
		p.queue_free()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = _seed
	script.next_room = "boss"
	script.next_stage_no = 1
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(10)
	_rs().invincible = true
	await _kill_all()
	await _real(0.5)
	await _shot("tele_before")
	for i in 600:
		if bool(_game.get(&"_death_done")):
			break
		await _wait(1)
	await _real(1.2)
	print("[m89_shots] tele_ready %s, view %s" % [str(_game.tele_ready()), str(is_instance_valid(_game.tele_view))])
	await _shot("tele_open")
	_game.player.global_position = _game.tele_spot
	await _real(0.6)
	print("[m89_shots] armory open %s" % str(_game.terminal.is_open))
	await _shot("tele_armory")
	quit(0)
