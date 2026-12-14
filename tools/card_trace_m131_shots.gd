extends SceneTree
## M131: windowed captures of the Trace module, its pair JUMPER and its legendary SHORT CIRCUIT, to
## look at.
##
##   godot --path . -s tools/card_trace_m131_shots.gd -- [out_dir]
##
## 00: a sheet of the module's art (x4): its icon, its three chips, its widget in each state
## (PROTOTYPE resting / laying / zapping; 1.0 zapping; overclocked with the walk key held), its install
## plate. The CODEX board (hub, PATCH NOTES) with every combo found and the two new ones NEW (board 2,
## SHORT CIRCUIT read). In play (seed 7, stage 1, the player invincible): the trace after two dashes,
## a closed loop zapping (and the same under reduce_flashing), the overclocked walk trace, the evolved
## fence, JUMPER's blink lines, SHORT CIRCUIT's showcase at 2.4 s and its hook closing a loop. The
## profile is off under -s: the save is never opened. A hard timer quits the tool whatever happens.

const HARD_QUIT := 200.0
const NEW: Array[String] = ["JUMPER", "SHORT CIRCUIT"]
var _dir := "res://.check/m131"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m131_shots] hard quit")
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
	print("[m131_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])


func _rs() -> Node:
	return root.get_node(^"RunState")


func _boot(title := false) -> void:
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = 7
	script.next_stage_no = 1
	script.force_title = title
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(40)
	_rs().set(&"invincible", true)
	if not title:
		_game.legend_show.manual = true


func _end_game() -> void:
	_game.queue_free()
	await _wait(4)
	_rs().call(&"clear_pauses")


## The art sheet: every piece at x4 (the 1.0 / overclocked widgets x2) on a dark ground.
func _sheet() -> void:
	var kc: GDScript = load("res://systems/skins/art/kit_card.gd")
	var ifx: GDScript = load("res://card/install_fx.gd")
	var ka: GDScript = load("res://systems/skins/art/kit_art.gd")
	var big := Image.create(560, 680, false, Image.FORMAT_RGBA8)
	big.fill(ka.call(&"c", "ink", 1))
	var put := func(b: Object, x: int, y: int, k: int) -> void:
		var src: Image = (b.get(&"img") as Image).duplicate()
		src.resize(src.get_width() * k, src.get_height() * k, Image.INTERPOLATE_NEAREST)
		big.blend_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i(x, y))
	put.call(kc.call(&"icon", "trace", "MOVE"), 6, 6, 4)
	for st in 3:
		put.call(kc.call(&"chip", "trace", "MOVE", st, 2), 80 + st * 100, 6, 4)
	var states := [
		[{"n": 0}, 0, 4, Vector2i(6, 116)], [{"n": 2, "lay": true}, 0, 4, Vector2i(280, 116)],
		[{"n": 3, "zap": true}, 0, 2, Vector2i(6, 300)], [{"n": 7, "zap": true}, 1, 2, Vector2i(186, 300)],
		[{"n": 7}, 1, 2, Vector2i(366, 300)],
		[{"n": 15, "lay": true, "hold": true}, 2, 4, Vector2i(6, 484)], [{"n": 15}, 2, 4, Vector2i(280, 484)]]
	for row: Array in states:
		put.call(kc.call(&"widget", "trace", row[0], 0.3, int(row[1])), (row[3] as Vector2i).x, (row[3] as Vector2i).y, int(row[2]))
	put.call(ifx.call(&"plate_buf", "trace", 3, false, 1), 6, 400, 2)
	var path := "%s/00_art_sheet.png" % _dir
	print("[m131_shots] %s (%d)" % [path, big.save_png(path)])


func _board() -> void:
	var prof: GDScript = load("res://core/card_profile.gd")
	prof.call(&"clear_discovered")
	var all: Array[String] = []
	for row: Array in (load("res://card/card_combos.gd") as GDScript).get(&"TABLE"):
		if not String(row[0]) in all:
			all.append(String(row[0]))
	for n: String in all:
		prof.call(&"discover", "combos", n)
	var seen: Array[String] = []
	for n: String in all:
		if not n in NEW:
			seen.append(n)
	seen.sort()
	prof.set(&"combos_seen", seen)
	await _boot(true)
	_game.title.zoomed = true
	_game.call(&"_on_title", "play")
	await _wait(40)
	var hub: Node = _game.hub
	var icons: Array = (load("res://card/card_hub.gd") as GDScript).get_script_constant_map()["ICONS"]
	for i in icons.size():
		if String(icons[i].id) == "patch_notes":
			hub.call(&"set_sel", i)
	await _wait(50)
	hub.call(&"confirm")
	await _wait(60)
	await _shot("01_codex_board_1")
	var board: Node = _game.patch_board
	board.set(&"calm", true)
	board.call(&"flip", 1)
	await _wait(20)
	for i in (board.get(&"entries") as Array).size():
		if String(board.get(&"entries")[i]["name"]) == "SHORT CIRCUIT":
			board.set(&"sel", i)
	await _wait(2)
	await _shot("02_codex_board_2_short_circuit")
	for i in (board.get(&"entries") as Array).size():
		if String(board.get(&"entries")[i]["name"]) == "JUMPER":
			board.set(&"sel", i)
			board.call(&"flip", int(board.get(&"entries")[i]["page"]))
	await _wait(20)
	await _shot("03_codex_jumper")
	await _end_game()
	(load("res://card/card_game.gd") as GDScript).set(&"force_title", false)


## Legendary `name`'s showcase from a clean slate, held at `t` s.
func _legend(name: String, ids: Array, bays: Array, t: float, tag: String) -> void:
	await _boot()
	for i in ids.size():
		_game.card.call(&"slot_in", String(ids[i]), int(bays[i]))
	await _wait(150)
	_game.legend_show.call(&"clear")
	_game.combo_banner.call(&"clear")
	_game.buff_bar.call(&"clear")
	_game.legends_shown.clear()
	_game.call(&"call_out_legend", name)
	_game.legend_show.call(&"advance", 0.0)
	var ls: Node = _game.legend_show
	ls.set(&"age", t)
	ls.call(&"advance", 0.0)
	await _wait(3)
	await _shot(tag)
	await _end_game()


## A run with `ids` slotted in bays 0.. at `states`, its room emptied.
func _play(ids: Array, states: Dictionary = {}) -> void:
	await _boot()
	_game.legends_shown["SHORT CIRCUIT"] = true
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


func _foe(off: Vector2, id := "trojan", hp := 60.0) -> Node2D:
	var foe: Node2D = (load("res://card/card_foes.gd") as GDScript).call(&"spawn", id, _me() + off)
	await _wait(2)
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	foe.global_position = _me() + off
	var h: Node = _comp(foe, "Health")
	if h != null:
		h.set(&"min_max_hp", hp)
		h.set(&"hp_ratio", 1.0)
	return foe


func _trace() -> Object:
	return _game.card.call(&"module", "trace")


## The player's dash (the Dasher component), toward `d`.
func _dash(d: Vector2) -> void:
	var dasher: Node = _comp(_game.player, "Dasher")
	dasher.call(&"try_dash", d)


func _square(t: Object, c: Vector2, s: float) -> void:
	var h := s / 2.0
	var corners: Array[Vector2] = [c + Vector2(-h, -h), c + Vector2(h, -h), c + Vector2(h, h), c + Vector2(-h, h), c + Vector2(-h, -h - 10.0)]
	for i in 4:
		t.call(&"lay_line", corners[i], corners[i + 1])


func _two_dashes() -> void:
	await _play(["trace"])
	_dash(Vector2.RIGHT)
	await _wait(52)
	_dash(Vector2(0.3, 1).normalized())
	await _wait(14)
	await _shot("10_trace_after_two_dashes")
	await _end_game()


func _loop(calm: bool) -> void:
	var settings: Dictionary = (load("res://core/save_game.gd") as GDScript).call(&"state").settings
	settings["reduce_flashing"] = calm
	await _play(["trace"], {"trace": 1})
	for off: Vector2 in [Vector2(-40, -30), Vector2(45, -20), Vector2(0, 45)]:
		var f := await _foe(off)
		f.process_mode = Node.PROCESS_MODE_INHERIT
	await _foe(Vector2(0, 180))
	_square(_trace(), _me(), 200.0)
	await _wait(8)
	await _shot("12_loop_zap_reduce_flashing" if calm else "11_loop_zapping")
	settings["reduce_flashing"] = false
	await _end_game()


func _walk() -> void:
	await _play(["trace"], {"trace": 2})
	var t := _trace()
	t.set(&"held", true)
	var c := _me()
	for i in 50:
		var a := TAU * i / 60.0
		_game.player.global_position = c + Vector2(sin(a) * 120.0, (1.0 - cos(a)) * 60.0)
		await _wait(1)
	await _shot("13_overclocked_walk_trace")
	t.set(&"held", false)
	await _end_game()


func _fence() -> void:
	await _play(["evolve", "trace"], {"evolve": 2, "trace": 2})
	var foe := await _foe(Vector2(0, 150))
	_square(_trace(), _me() + Vector2(0, 10), 180.0)
	await _wait(30)
	foe.global_position = _me() + Vector2(0, 80)
	await _wait(3)
	await _shot("14_evolved_fence")
	await _end_game()


func _jumper() -> void:
	await _play(["trace", "teleport"], {"teleport": 2})
	var tp: Object = _game.card.call(&"module", "teleport")
	tp.call(&"blink", Vector2.RIGHT)
	await _wait(4)
	tp.call(&"blink", Vector2(-0.5, 1).normalized())
	await _wait(6)
	await _shot("15_jumper_blink_lines")
	await _end_game()


func _short() -> void:
	await _play(["trace", "trainer", "grapple"], {"trainer": 2})
	var t := _trace()
	var c := _me()
	var d := Vector2.RIGHT
	var n := Vector2.DOWN
	t.call(&"lay_line", c + d * 70.0 + n * 80.0, c + d * 70.0 - n * 80.0)
	t.call(&"lay_line", c + d * 70.0 - n * 80.0, c + d * 190.0 - n * 80.0)
	t.call(&"lay_line", c + d * 190.0 - n * 80.0, c + d * 190.0 + n * 80.0)
	await _foe(d * 130.0 - n * 45.0)
	await _foe(d * 110.0 + n * 40.0)
	await _wait(2)
	var g: Object = _game.card.call(&"module", "grapple")
	g.call(&"throw", d)
	for i in 40:
		await _wait(1)
		if int(t.get(&"hook_loops")) > 0:
			break
	await _wait(2)
	await _shot("17_short_circuit_hook_closes")
	await _wait(30)
	await _shot("18_short_circuit_team")
	await _end_game()


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	var settings: Dictionary = (load("res://core/save_game.gd") as GDScript).call(&"state").settings
	settings["reduce_flashing"] = false
	_sheet()
	await _board()
	await _two_dashes()
	await _loop(false)
	await _loop(true)
	await _walk()
	await _fence()
	await _jumper()
	await _legend("SHORT CIRCUIT", ["trace", "trainer", "grapple"], [0, 1, 3], 2.4, "16_short_circuit_showcase_240")
	await _short()
	quit(0)
