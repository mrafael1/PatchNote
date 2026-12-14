extends SceneTree
## M134: windowed captures of the Cursor module, to look at.
##
##   godot --path . -s tools/card_cursor_m134_shots.gd -- [out_dir]
##
## 00: a sheet of the module's art (x4 / x2): its icon, its three chips, its widget in each state
## (PROTOTYPE on the floor / poking / off the floor; 1.0 stunning / dragging; OVERCLOCKED lifting an
## enemy; evolved with its box, idle and drawing), its install plate. In play (seed 7, stage 1; the
## pointer placed by the tool: a capture holds no OS pointer, the ring shows where it is): a poke on
## a trojan (and under reduce_flashing), 1.0's stun, 1.0 dragging a crate then bits, OVERCLOCKED
## holding a trojan and dropping it onto another, the evolved box being drawn and let go. The profile
## is off under -s: the save is never opened. A hard timer quits the tool whatever happens.

const HARD_QUIT := 200.0
var _dir := "res://.check/m134"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)
var _follow: Node2D


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m134_shots] hard quit")
		quit(1))
	physics_frame.connect(_follow_tick)
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame
	await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s.png" % [_dir, name]
	print("[m134_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])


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
	_follow = null
	_rs().set(&"invincible", true)
	_game.queue_free()
	await _wait(4)
	_rs().call(&"clear_pauses")


## The art sheet: every piece at x4 (the widgets x2) on a dark ground.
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
	put.call(kc.call(&"icon", "cursor", "CONTROL"), 6, 6, 4)
	for st in 3:
		put.call(kc.call(&"chip", "cursor", "CONTROL", st, 2), 80 + st * 100, 6, 4)
	var states := [
		[{"on": true}, 0, 2, Vector2i(6, 116)], [{"on": true, "poke": true}, 0, 2, Vector2i(186, 116)],
		[{"on": false}, 0, 2, Vector2i(366, 116)],
		[{"on": true, "poke": true, "stun": true}, 1, 2, Vector2i(6, 220)], [{"on": true, "grab": "crate", "held": true}, 1, 2, Vector2i(186, 220)],
		[{"on": true}, 2, 2, Vector2i(366, 220)],
		[{"on": true, "grab": "foe", "held": true}, 2, 2, Vector2i(6, 324)],
		[{"on": true, "evo": true, "box_ready": 1.0}, 2, 2, Vector2i(186, 324)], [{"on": true, "evo": true, "box": true, "held": true}, 2, 2, Vector2i(366, 324)]]
	for row: Array in states:
		put.call(kc.call(&"widget", "cursor", row[0], 0.3, int(row[1])), (row[3] as Vector2i).x, (row[3] as Vector2i).y, int(row[2]))
	put.call(ifx.call(&"plate_buf", "cursor", 3, false, 1), 6, 440, 2)
	var path := "%s/00_art_sheet.png" % _dir
	print("[m134_shots] %s (%d)" % [path, big.save_png(path)])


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
	_game.room().cleared = false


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


func _cursor() -> Object:
	return _game.card.call(&"module", "cursor")


## A tough trojan at `off` from the player, standing still (its own stop, still a body).
func _foe(off: Vector2, still := true) -> Node2D:
	var foe := (load("res://card/card_foes.gd") as GDScript).call(&"spawn", "beetle", _me() + off) as Node2D
	await _wait(2)
	var h: Node = _comp(foe, "Health")
	h.set(&"base_max_hp", 500.0)
	h.set(&"hp_ratio", 1.0)
	if still:
		foe.set(&"disable_mode", 2)   # DISABLE_MODE_KEEP_ACTIVE: a body the pointer touches
		foe.process_mode = Node.PROCESS_MODE_DISABLED
	return foe


func _follow_tick() -> void:
	if is_instance_valid(_follow) and _game != null and is_instance_valid(_game) and _cursor() != null:
		_cursor().set(&"pointer", _follow.global_position)


func _poke_shots(calm: bool) -> void:
	var settings: Dictionary = (load("res://core/save_game.gd") as GDScript).call(&"state").settings
	settings["reduce_flashing"] = calm
	await _play(["cursor"])
	var foe := await _foe(Vector2(200, -20))
	_cursor().set(&"pointer", _me() + Vector2(120, 60))
	await _wait(10)
	_cursor().set(&"pointer", foe.global_position + Vector2(-4, -6))
	await _wait(2)
	await _shot("11_poke_reduce_flashing" if calm else "10_poke")
	settings["reduce_flashing"] = false
	await _end_game()


func _stun_shot() -> void:
	await _play(["cursor"], {"cursor": 1})
	var foe := await _foe(Vector2(200, -20), false)
	_follow = foe
	await _wait(8)
	_follow = null
	await _shot("12_one_point_oh_stun")
	await _end_game()


func _drag_shots() -> void:
	await _play(["cursor", "crates"], {"cursor": 1})
	var crates: Object = _game.card.call(&"module", "crates")
	for n: Node in crates.call(&"standing"):
		n.queue_free()
	(crates.get(&"_nodes") as Array).clear()
	var crate: Node2D = (load("res://card/card_crate.gd") as GDScript).new()
	crate.position = (_me() + Vector2(-200, -40)).round()
	_game.world.add_child(crate)
	(crates.get(&"_nodes") as Array).append(crate)
	await _wait(4)
	var c := _cursor()
	c.set(&"pointer", crate.position)
	await _wait(2)
	c.set(&"held", true)
	await _wait(2)
	for i in 20:
		c.set(&"pointer", crate.position + Vector2(0, 4))
		await _wait(1)
	await _shot("13_one_point_oh_dragging_a_crate")
	c.set(&"held", false)
	await _wait(2)
	for i in 4:
		_game.call(&"_drop", &"gem", _me() + Vector2(180 + i * 14, -80 + (i % 2) * 12))
	await _wait(4)
	var bits: Array = []
	for p in get_nodes_in_group(&"pickup"):
		bits.append(p)
	c.set(&"pointer", (bits[0] as Node2D).global_position)
	await _wait(2)
	c.set(&"held", true)
	await _wait(2)
	for i in 15:
		c.set(&"pointer", c.get(&"pointer") + Vector2(-2, 5))
		await _wait(1)
	await _shot("14_one_point_oh_dragging_a_bit")
	c.set(&"held", false)
	await _end_game()


func _lift_shots() -> void:
	await _play(["cursor"], {"cursor": 2})
	var a := await _foe(Vector2(200, -60), false)
	var b := await _foe(Vector2(220, 80))
	var c := _cursor()
	c.set(&"pointer", a.global_position)
	await _wait(1)
	c.set(&"held", true)
	await _wait(2)
	for i in 20:
		c.set(&"pointer", (c.get(&"pointer") as Vector2).move_toward(b.global_position + Vector2(-30, -40), 4.0))
		await _wait(1)
	await _shot("15_overclocked_holding_a_trojan")
	c.set(&"pointer", b.global_position + Vector2(0, -14))
	await _wait(2)
	c.set(&"held", false)
	await _wait(3)
	await _shot("16_overclocked_dropped_on_another")
	await _end_game()


func _box_shots() -> void:
	await _play(["cursor"], {"cursor": 2})
	_cursor().call(&"set_evolved", true)
	var foes: Array = []
	for off: Vector2 in [Vector2(220, -50), Vector2(270, 10), Vector2(230, 70), Vector2(-220, 0)]:
		foes.append(await _foe(off, false))   # awake: the box stuns them
	var c := _cursor()
	c.set(&"pointer", _me() + Vector2(110, -110))
	await _wait(2)
	c.set(&"held", true)
	await _wait(2)
	for i in 20:   # along the top edge, then down the right one (the pointer pokes what it passes)
		c.set(&"pointer", (c.get(&"pointer") as Vector2) + (Vector2(21, 0) if i < 10 else Vector2(0, 22)))
		await _wait(1)
	await _shot("17_evolved_drawing_the_box")
	c.set(&"held", false)
	await _wait(3)
	await _shot("18_evolved_box_let_go")
	await _end_game()


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	var settings: Dictionary = (load("res://core/save_game.gd") as GDScript).call(&"state").settings
	settings["reduce_flashing"] = false
	_sheet()
	await _poke_shots(false)
	await _poke_shots(true)
	await _stun_shot()
	await _drag_shots()
	await _lift_shots()
	await _box_shots()
	quit(0)
