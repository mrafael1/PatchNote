extends SceneTree
## M136: windowed captures of the CLOCK module, to look at.
##
##   godot --path . -s tools/card_clock_m136_shots.gd -- [out_dir]
##
## 00: a sheet of the module's art (x4 / x2): its icon, its three chips, its widget in each state
## (PROTOTYPE on the beat / between / an off-beat shot; 1.0 on the beat / a free dash; OVERCLOCKED a
## streak of two / the burst; evolved / its ring burst), its install plate, and the AIM pointer plain and
## on the beat (x8). In play (seed 7, stage 1, a fight room with still beetles): the room on a tick and
## between ticks (and the same under reduce_flashing); an on-beat shot flying (tinted) and its hit (the
## ring, ON BEAT); 1.0's on-beat dash (its ring, the widget's dash lamp); OVERCLOCKED's burst (the fan);
## the evolution's ring burst. Default out: .check/m136. The profile is off under -s: the save is never
## opened. A hard timer quits the tool whatever happens.

const HARD_QUIT := 240.0
const ID := "clock"
var _dir := "res://.check/m136"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m136_shots] hard quit")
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
	print("[m136_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])


func _rs() -> Node:
	return root.get_node(^"RunState")


func _tuning() -> Node:
	return root.get_node(^"Tuning")


func _period() -> float:
	return float(_tuning().get(&"card_clock_period"))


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
	var gp: GDScript = load("res://card/game_pointer.gd")
	var big := Image.create(560, 620, false, Image.FORMAT_RGBA8)
	big.fill(ka.call(&"c", "ink", 1))
	var put_img := func(src0: Image, x: int, y: int, k: int) -> void:
		var src: Image = src0.duplicate()
		src.resize(src.get_width() * k, src.get_height() * k, Image.INTERPOLATE_NEAREST)
		big.blend_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i(x, y))
	var put := func(b: Object, x: int, y: int, k: int) -> void:
		put_img.call(b.get(&"img") as Image, x, y, k)
	put.call(kc.call(&"icon", ID, "TIME"), 6, 6, 4)
	for st in 3:
		put.call(kc.call(&"chip", ID, "TIME", st, 2), 80 + st * 100, 6, 4)
	var z := 0.87
	var states := [
		[{"swing": 1.0, "zone": z, "on": true, "mult": 1.25, "hit": true}, 0, Vector2i(6, 116)],
		[{"swing": 0.2, "zone": z, "on": false, "mult": 1.25}, 0, Vector2i(186, 116)],
		[{"swing": -0.5, "zone": z, "on": false, "mult": 1.25, "miss": true}, 0, Vector2i(366, 116)],
		[{"swing": -0.95, "zone": z, "on": true, "mult": 1.5}, 1, Vector2i(6, 220)],
		[{"swing": 0.97, "zone": z, "on": true, "mult": 1.5, "dash": true}, 1, Vector2i(186, 220)],
		[{"swing": 0.95, "zone": z, "on": true, "mult": 1.5, "streak": 2}, 2, Vector2i(366, 220)],
		[{"swing": -1.0, "zone": z, "on": true, "mult": 1.5, "streak": 0, "burst": true}, 2, Vector2i(6, 324)],
		[{"swing": 0.4, "zone": z, "on": false, "mult": 1.5, "streak": 1, "evo": true}, 2, Vector2i(186, 324)],
		[{"swing": 1.0, "zone": z, "on": true, "mult": 1.5, "streak": 0, "evo": true, "burst": true}, 2, Vector2i(366, 324)]]
	for row: Array in states:
		put.call(kc.call(&"widget", ID, row[0], 0.3, int(row[1])), (row[2] as Vector2i).x, (row[2] as Vector2i).y, 2)
	put.call(ifx.call(&"plate_buf", ID, 3, false, 1), 6, 440, 2)
	# The AIM pointer: plain, then on the beat (x8).
	put_img.call(gp.call(&"glyph_of", &"aim", 0)["img"] as Image, 300, 440, 8)
	put_img.call(gp.call(&"glyph_of", &"aim", int(gp.get(&"BEAT")))["img"] as Image, 420, 440, 8)
	var path := "%s/00_art_sheet.png" % _dir
	print("[m136_shots] %s (%d)" % [path, big.save_png(path)])


## A run with `ids` slotted in bays 0.. at `states`, its room emptied, then still beetles to fight.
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


func _clock() -> Object:
	return _game.card.call(&"module", ID)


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


## The next tick's game time at least `ahead` seconds from now.
func _next_tick(ahead := 0.0) -> float:
	var p := _period()
	var t := float(_rs().get(&"game_time")) + ahead
	return ceilf(t / p) * p


## The gun fires toward `dir` with the module reading game time `t`.
func _fire(t: float, dir: Vector2) -> void:
	var lo: Object = _game.call(&"loadout")
	var w: Object = lo.call(&"current")
	w.set(&"ready_in", 0.0)
	w.set(&"mag_left", int(w.call(&"magazine")))
	_clock().set(&"test_t", t)
	lo.call(&"try_fire", dir)
	_clock().set(&"test_t", -1.0)


## The room on a tick and between two (the light), in a fight.
func _light(calm: bool) -> void:
	var settings: Dictionary = (load("res://core/save_game.gd") as GDScript).call(&"state").settings
	settings["reduce_flashing"] = calm
	await _play([ID])
	await _foe(_me() + Vector2(260, -120))
	await _foe(_me() + Vector2(300, 80))
	await _wait(60)
	# Wait for a tick to come round (the frame drawn just after it), then half a period on.
	var tick := _next_tick(0.1)
	while float(_rs().get(&"game_time")) < tick:
		await physics_frame
	await _shot("12_tick_reduce_flashing" if calm else "10_room_on_a_tick")
	var mid := tick + _period() * 0.55
	while float(_rs().get(&"game_time")) < mid:
		await physics_frame
	await _shot("13_between_reduce_flashing" if calm else "11_room_between_ticks")
	settings["reduce_flashing"] = false
	await _end_game()


func _on_beat_shot() -> void:
	await _play([ID])
	var foe := await _foe(_me() + Vector2(330, 0))
	await _wait(10)
	_fire(_next_tick(), Vector2.RIGHT)
	await _wait(6)
	await _shot("14_on_beat_shot_flying")
	for i in 40:
		await _wait(1)
		if not _clock().get(&"hits").is_empty():
			break
	await _wait(3)
	await _shot("15_on_beat_shot_hit")
	foe.queue_free()
	await _end_game()


func _dash() -> void:
	await _play([ID], {ID: 1})
	await _foe(_me() + Vector2(330, -150))
	await _wait(10)
	var dasher: Node = _comp(_game.player, "Dasher")
	_clock().set(&"test_t", _next_tick())
	dasher.call(&"try_dash", Vector2.RIGHT)
	_clock().set(&"test_t", -1.0)
	await _wait(5)
	print("[m136_shots] free dashes %d, cooldown %.2f" % [int(_clock().get(&"free_dashes")), float(dasher.get(&"_cooldown_left"))])
	await _shot("16_one_point_oh_on_beat_dash")
	await _end_game()


func _burst(evolved: bool) -> void:
	await _play([ID], {ID: 2})
	await _foe(_me() + Vector2(380, -60))
	if evolved:
		_clock().call(&"set_evolved", true)
		await _wait(2)
	await _wait(10)
	var t := _next_tick()
	for k in 3:
		_fire(t + float(k) * _period(), Vector2(1, -0.15).normalized())
		await _wait(3)
	await _wait(9)
	await _shot("18_evolved_ring_burst" if evolved else "17_overclocked_burst")
	await _end_game()


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	var settings: Dictionary = (load("res://core/save_game.gd") as GDScript).call(&"state").settings
	settings["reduce_flashing"] = false
	_sheet()
	await _light(false)
	await _light(true)
	await _on_beat_shot()
	await _dash()
	await _burst(false)
	await _burst(true)
	quit(0)
