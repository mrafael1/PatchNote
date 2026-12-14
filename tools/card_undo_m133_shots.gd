extends SceneTree
## M133: windowed captures of the Undo module, to look at.
##
##   godot --path . -s tools/card_undo_m133_shots.gd -- [out_dir]
##
## 00: a sheet of the module's art (x4 / x2): its icon, its three chips, its widget in each state
## (PROTOTYPE ready / cooling / refused; 1.0 ready / just rewound; OVERCLOCKED ready with the heart
## lamp lit / cooling with it spent; evolved with the echo walking), its install plate. In play (seed
## 7, stage 1; the player walked by hand along an L): a rewind mid-trail and after (1.0), the same
## under reduce_flashing, OVERCLOCKED's heart coming back, the evolved echo walking and firing. The
## profile is off under -s: the save is never opened. A hard timer quits the tool whatever happens.

const HARD_QUIT := 200.0
var _dir := "res://.check/m133"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)
var _walk_on := false
var _walk_base := Vector2.ZERO
var _walk_f0 := 0


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m133_shots] hard quit")
		quit(1))
	physics_frame.connect(_walk_tick)
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame
	await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s.png" % [_dir, name]
	print("[m133_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])


func _rs() -> Node:
	return root.get_node(^"RunState")


func _boot() -> void:
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = 7
	script.next_stage_no = 1
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(40)
	_rs().set(&"invincible", true)
	_game.legend_show.manual = true


func _end_game() -> void:
	_walk_on = false
	_rs().set(&"invincible", true)
	_game.queue_free()
	await _wait(4)
	_rs().call(&"clear_pauses")


## The art sheet: every piece at x4 (the later widgets x2) on a dark ground.
func _sheet() -> void:
	var kc: GDScript = load("res://systems/skins/art/kit_card.gd")
	var ifx: GDScript = load("res://card/install_fx.gd")
	var ka: GDScript = load("res://systems/skins/art/kit_art.gd")
	var big := Image.create(560, 700, false, Image.FORMAT_RGBA8)
	big.fill(ka.call(&"c", "ink", 1))
	var put := func(b: Object, x: int, y: int, k: int) -> void:
		var src: Image = (b.get(&"img") as Image).duplicate()
		src.resize(src.get_width() * k, src.get_height() * k, Image.INTERPOLATE_NEAREST)
		big.blend_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i(x, y))
	put.call(kc.call(&"icon", "undo", "TIME"), 6, 6, 4)
	for st in 3:
		put.call(kc.call(&"chip", "undo", "TIME", st, 2), 80 + st * 100, 6, 4)
	var states := [
		[{"ready": 1.0, "secs": 2}, 0, 4, Vector2i(6, 116)], [{"ready": 0.4, "secs": 2}, 0, 4, Vector2i(280, 116)],
		[{"ready": 1.0, "secs": 3}, 1, 2, Vector2i(6, 300)], [{"ready": 0.0, "secs": 3, "flash": true}, 1, 2, Vector2i(186, 300)],
		[{"ready": 0.3, "secs": 2, "no": true}, 0, 2, Vector2i(366, 300)],
		[{"ready": 1.0, "secs": 3, "heart": true}, 2, 2, Vector2i(6, 490)], [{"ready": 0.6, "secs": 3, "heart": false}, 2, 2, Vector2i(186, 490)],
		[{"ready": 0.1, "secs": 3, "heart": true, "evo": true, "echo": true}, 2, 2, Vector2i(366, 490)]]
	for row: Array in states:
		put.call(kc.call(&"widget", "undo", row[0], 0.3, int(row[1])), (row[3] as Vector2i).x, (row[3] as Vector2i).y, int(row[2]))
	put.call(ifx.call(&"plate_buf", "undo", 3, false, 1), 6, 410, 2)
	var path := "%s/00_art_sheet.png" % _dir
	print("[m133_shots] %s (%d)" % [path, big.save_png(path)])


## A run with `ids` slotted in bays 0.. at `states`, its room emptied.
func _play(ids: Array, states: Dictionary = {}) -> void:
	await _boot()
	for i in ids.size():
		_game.card.call(&"slot_in", String(ids[i]), i, int(states.get(ids[i], 0)))
	await _wait(150)
	for e in get_nodes_in_group(&"enemy"):
		var h: Node = _comp(e, "Health")
		if h != null:
			h.call(&"kill", _dmg(999.0, (e as Node2D).global_position))
	await _wait(20)
	for p in get_nodes_in_group(&"pickup"):
		p.get_parent().remove_child(p)
		p.queue_free()
	_game.combo_banner.call(&"clear")


func _comp(n: Node, cls: String) -> Node:
	for c in n.get_children():
		var s: Script = c.get_script()
		if s != null and s.get_global_name() == cls:
			return c
	return null


func _dmg(n: float, at: Vector2) -> Object:
	return (load("res://core/damage_info.gd") as GDScript).call(&"make", n, &"projectile", &"player", at, &"tool")


func _me() -> Vector2:
	return _game.player.global_position


## The player walked by hand along an L: right 2 px a frame for 90 frames, then up.
func _walk_tick() -> void:
	if not _walk_on or _game == null or not is_instance_valid(_game) or not is_instance_valid(_game.player):
		return
	var f := Engine.get_physics_frames() - _walk_f0
	var at := _walk_base + Vector2(2.0 * mini(f, 90), -2.0 * maxi(0, f - 90))
	_game.player.global_position = at
	_game.player.velocity = Vector2.ZERO


func _walk(frames: int) -> void:
	_walk_base = _me() + Vector2(-150, 90)
	_walk_f0 = Engine.get_physics_frames()
	_walk_on = true
	await _wait(frames)
	_walk_on = false


func _undo() -> Object:
	return _game.card.call(&"module", "undo")


func _rewind_shots(calm: bool) -> void:
	var settings: Dictionary = (load("res://core/save_game.gd") as GDScript).call(&"state").settings
	settings["reduce_flashing"] = calm
	await _play(["undo"], {"undo": 1})
	await _walk(185)
	_undo().call(&"rewind")
	await _wait(6)
	await _shot("12_rewind_mid_trail_reduce_flashing" if calm else "10_rewind_mid_trail")
	await _wait(14)
	await _shot("13_rewind_after_reduce_flashing" if calm else "11_rewind_after")
	settings["reduce_flashing"] = false
	await _end_game()


func _hearts() -> void:
	await _play(["undo"], {"undo": 2})
	var h: Node = _comp(_game.player, "Health")
	_rs().set(&"invincible", false)
	h.set(&"_invuln_until", -1.0)
	h.set(&"hp_ratio", 1.0)
	await _walk(120)
	var hp: float = h.call(&"hp")
	h.set(&"hp_ratio", (hp - 2.0) / float(h.call(&"max_hp")))
	await _walk(40)
	await _shot("14_overclocked_before_two_hearts_lost")
	_undo().call(&"rewind")
	await _wait(8)
	await _shot("15_overclocked_hearts_back")
	await _end_game()


func _echo() -> void:
	await _play(["undo"], {"undo": 2})
	_undo().call(&"set_evolved", true)
	await _walk(60)
	var input: Object = _game.player.get(&"input")
	Input.action_press(&"shoot")
	await _walk(120)
	Input.action_release(&"shoot")
	await _wait(4)
	_undo().call(&"rewind")
	await _wait(50)
	if input != null:
		input.set(&"aim_dir", Vector2.UP)
	await _shot("16_evolved_echo_walking_and_firing")
	await _wait(60)
	await _shot("17_evolved_echo_later")
	await _end_game()


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	var settings: Dictionary = (load("res://core/save_game.gd") as GDScript).call(&"state").settings
	settings["reduce_flashing"] = false
	_sheet()
	await _rewind_shots(false)
	await _rewind_shots(true)
	await _hearts()
	await _echo()
	quit(0)
