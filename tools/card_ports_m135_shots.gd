extends SceneTree
## M135: windowed captures of the Port forwarding module, to look at.
##
##   godot --path . -s tools/card_ports_m135_shots.gd -- [out_dir]
##
## 00: a sheet of the module's art (x4 / x2): its icon, its three chips, its widget in each state
## (PROTOTYPE with one port / a pair and its timer / a shot going through; 1.0 linked / forwarding;
## OVERCLOCKED an enemy shot forwarded; evolved carrying), its install plate. In play (seed 7, stage 1;
## the pointer placed by the tool): two ports placed with their link; a shot entering A, then leaving
## B (and the same under reduce_flashing); 1.0's boosted shot hitting a beetle; OVERCLOCKED an enemy
## shot forwarded; the evolution carrying the player; STRATEGY MODE's panel with PORT, aimed and
## placed. Default out: .check/m135. The profile is off under -s: the save is never opened. A hard
## timer quits the tool whatever happens.

const HARD_QUIT := 240.0
const ID := "port_forwarding"
var _dir := "res://.check/m135"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m135_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame
	await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s.png" % [_dir, name]
	print("[m135_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])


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
	if _game.strategy != null:
		_game.strategy.leave()
	_game.queue_free()
	await _wait(4)
	_rs().call(&"clear_pauses")


## The art sheet: every piece at x4 (the widgets x2) on a dark ground.
func _sheet() -> void:
	var kc: GDScript = load("res://systems/skins/art/kit_card.gd")
	var ifx: GDScript = load("res://card/install_fx.gd")
	var ka: GDScript = load("res://systems/skins/art/kit_art.gd")
	var big := Image.create(560, 560, false, Image.FORMAT_RGBA8)
	big.fill(ka.call(&"c", "ink", 1))
	var put := func(b: Object, x: int, y: int, k: int) -> void:
		var src: Image = (b.get(&"img") as Image).duplicate()
		src.resize(src.get_width() * k, src.get_height() * k, Image.INTERPOLATE_NEAREST)
		big.blend_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i(x, y))
	put.call(kc.call(&"icon", ID, "CONTROL"), 6, 6, 4)
	for st in 3:
		put.call(kc.call(&"chip", ID, "CONTROL", st, 2), 80 + st * 100, 6, 4)
	var states := [
		[{"a": true, "b": false}, 0, Vector2i(6, 116)], [{"a": true, "b": true, "life": 0.6}, 0, Vector2i(186, 116)],
		[{"a": true, "b": true, "life": 0.3, "fwd": true}, 0, Vector2i(366, 116)],
		[{"a": true, "b": true}, 1, Vector2i(6, 220)], [{"a": true, "b": true, "fwd": true}, 1, Vector2i(186, 220)],
		[{"a": true, "b": true, "foe": true}, 2, Vector2i(366, 220)],
		[{"a": true, "b": true, "evo": true}, 2, Vector2i(6, 324)], [{"a": true, "b": true, "evo": true, "carry": true}, 2, Vector2i(186, 324)],
		[{"a": false, "b": false, "no": true}, 2, Vector2i(366, 324)]]
	for row: Array in states:
		put.call(kc.call(&"widget", ID, row[0], 0.3, int(row[1])), (row[2] as Vector2i).x, (row[2] as Vector2i).y, 2)
	put.call(ifx.call(&"plate_buf", ID, 3, false, 1), 6, 440, 2)
	var path := "%s/00_art_sheet.png" % _dir
	print("[m135_shots] %s (%d)" % [path, big.save_png(path)])


## A run with `ids` slotted in bays 0.. at `states`, its room emptied.
func _play(ids: Array, states: Dictionary = {}) -> void:
	await _boot()
	for i in ids.size():
		_game.card.call(&"slot_in", String(ids[i]), i, int(states.get(ids[i], 0)))
	await _wait(150)
	await _kill_all()
	for p in get_nodes_in_group(&"pickup"):
		p.get_parent().remove_child(p)
		p.queue_free()
	_game.combo_banner.call(&"clear")
	_game.room().cleared = false


func _kill_all() -> void:
	for round_n in 3:
		for e in get_nodes_in_group(&"enemy"):
			var h: Node = _comp(e, "Health")
			if h != null and not h.get(&"dead"):
				h.call(&"kill", _dmg(999.0, (e as Node2D).global_position))
		await _wait(4)
	for p in get_nodes_in_group(&"enemy_projectile"):
		p.queue_free()
	await _wait(2)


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


func _port() -> Object:
	return _game.card.call(&"module", ID)


## The free spot nearest `p`.
func _free(p: Vector2) -> Vector2:
	for r in range(0, 200, 6):
		for i in 16:
			var q := p + Vector2.RIGHT.rotated(TAU * i / 16.0) * r
			if bool(_port().call(&"free_at", q)):
				return q.round()
	return p


## A pair: A left of the room's middle, B right of it, `gap` apart, both by the key (pointer + press).
func _pair(gap := 300.0, dy := -60.0) -> Array:
	var mid: Vector2 = (load("res://card/stage_room.gd") as GDScript).call(&"floor_rect").get_center()
	var a := _free(mid + Vector2(-gap / 2.0, dy))
	var b := _free(Vector2(a.x + gap, a.y))
	for p: Vector2 in [a, b]:
		_port().set(&"pointer", p)
		_port().set(&"pressed", true)
		await _wait(1)
	return [a, b]


func _spawn_shot(at: Vector2, vel: Vector2, enemy := false) -> Node2D:
	var pj: PackedScene = load("res://entities/projectile.tscn")
	return _rs().call(&"spawn", pj, at, {&"kind": &"enemy_projectile" if enemy else &"player_projectile",
		&"faction": &"enemy" if enemy else &"player", &"velocity": vel, &"damage": 4.0, &"lifetime": 3.0}) as Node2D


## A tough beetle at `at`, standing still (still a body shots hit).
func _foe(at: Vector2) -> Node2D:
	var foe := (load("res://card/card_foes.gd") as GDScript).call(&"spawn", "beetle", at) as Node2D
	await _wait(2)
	var h: Node = _comp(foe, "Health")
	h.set(&"base_max_hp", 500.0)
	h.set(&"hp_ratio", 1.0)
	foe.set(&"disable_mode", 2)   # DISABLE_MODE_KEEP_ACTIVE
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	foe.global_position = at
	return foe


## A shot fired into A: one frame before it enters, then two frames after it left B.
func _through(calm: bool) -> void:
	var settings: Dictionary = (load("res://core/save_game.gd") as GDScript).call(&"state").settings
	settings["reduce_flashing"] = calm
	await _play([ID])
	var pr := await _pair()
	if not calm:
		await _wait(10)
		await _shot("10_two_ports_linked")
	var n0 := int(_port().get(&"forwarded"))
	_spawn_shot(pr[0] + Vector2(-110, 0), Vector2(300, 0))
	for i in 20:
		await _wait(1)
		var shots := get_nodes_in_group(&"player_projectile")
		if not shots.is_empty() and (shots[0] as Node2D).global_position.x > (pr[0] as Vector2).x - 21.0 - 12.0:
			break
	await _shot("13_entering_a_reduce_flashing" if calm else "11_entering_a")
	for i in 30:
		await _wait(1)
		if int(_port().get(&"forwarded")) > n0:
			break
	await _wait(1)
	await _shot("14_leaving_b_reduce_flashing" if calm else "12_leaving_b")
	settings["reduce_flashing"] = false
	await _end_game()


func _boost() -> void:
	await _play([ID], {ID: 1})
	var pr := await _pair()
	await _foe(pr[1] + Vector2(190, 0))
	_spawn_shot(pr[0] + Vector2(-90, 0), Vector2(300, 0))
	for i in 30:
		await _wait(1)
		if int(_port().get(&"boosted")) > 0:
			break
	await _wait(8)
	await _shot("15_one_point_oh_boosted_shot")
	await _wait(20)
	await _shot("16_one_point_oh_boosted_shot_hit")
	await _end_game()


func _enemy() -> void:
	await _play([ID], {ID: 2})
	var pr := await _pair()
	_spawn_shot(pr[0] + Vector2(-90, 0), Vector2(240, 0), true)
	for i in 30:
		await _wait(1)
		if int(_port().get(&"foe_forwarded")) > 0:
			break
	await _wait(2)
	await _shot("17_overclocked_enemy_shot_forwarded")
	await _end_game()


func _carry() -> void:
	await _play([ID], {ID: 2})
	_port().call(&"set_evolved", true)
	await _wait(2)
	var pr := await _pair(320.0, 60.0)
	_game.player.global_position = pr[0] + Vector2(-90, 0)
	await _wait(4)
	_game.player.global_position = pr[0] + Vector2(-8, 0)
	await _wait(3)
	await _shot("18_evolved_carried_to_b")
	await _end_game()


func _strategy() -> void:
	await _boot()
	_game.legends_shown["STRATEGY MODE"] = true
	for i in 3:
		_game.card.call(&"slot_in", ["slow_motion", "anticipation", "path"][i], [0, 2, 3][i])
	_game.card.call(&"slot_in", ID, 1)
	await _wait(120)
	_game.legend_show.call(&"clear")
	_game.combo_banner.call(&"clear")
	_game.buff_bar.call(&"clear")
	await _kill_all()
	_game.room().cleared = false
	var foes := load("res://card/card_foes.gd")
	for f: Array in [["beetle", Vector2(-380, -260)], ["beetle", Vector2(300, -40)]]:
		var e: Node = foes.call(&"spawn", String(f[0]), _me() + Vector2(f[1]))
		await _wait(1)
		var h: Node = _comp(e, "Health")
		if h != null:
			h.set(&"base_max_hp", 40.0)
	for i in 300:
		if _game.strategy.your_turn():
			break
		await _wait(1)
	await _wait(30)
	var s: RefCounted = _game.strategy
	s.call(&"mod_pick", ID)
	var mid: Vector2 = (load("res://card/stage_room.gd") as GDScript).call(&"floor_rect").get_center()
	var a := _free(mid + Vector2(-170, -40))
	s.set(&"pointer", a)
	await _wait(4)
	await _shot("20_strategy_port_aimed")
	s.call(&"act", a)
	s.call(&"mod_pick", ID)
	var b := _free(Vector2(a.x + 300, a.y))
	s.set(&"pointer", b)
	s.call(&"act", b)
	s.set(&"mode", "SHOT")
	s.set(&"pointer", b + Vector2(80, 0))
	await _wait(6)
	await _shot("21_strategy_both_placed")
	await _end_game()


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	var settings: Dictionary = (load("res://core/save_game.gd") as GDScript).call(&"state").settings
	settings["reduce_flashing"] = false
	_sheet()
	await _through(false)
	await _through(true)
	await _boost()
	await _enemy()
	await _carry()
	await _strategy()
	quit(0)
