extends SceneTree
## M130: windowed captures of the Magnet module and its four secret pairs, to look at.
##
##   godot --path . -s tools/card_magnet_m130_shots.gd -- [out_dir]
##
## 00: a sheet of the module's art (x4): its icon, its three chips, its widget in each state (idle and
## pulling; 1.0's bend lamp off / on / LIGHTNING ROD; overclocked's orbit lamp), its install plate.
## The CODEX board (hub, PATCH NOTES) with every combo found and the four new ones NEW (board 2, a new
## pair read). In play (seed 7, stage 1, the player invincible): bits flying in, shots bending away
## at 1.0, the overclocked orbit, the evolved magnet dragging a floor gun, then POLARITY, COLD STORAGE,
## LIGHTNING ROD and SCRAPYARD at work. The profile is off under -s: the save is never opened. A hard
## timer quits the tool whatever happens.

const HARD_QUIT := 180.0
const NEW: Array[String] = ["POLARITY", "COLD STORAGE", "LIGHTNING ROD", "SCRAPYARD"]
var _dir := "res://.check/m130"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m130_shots] hard quit")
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
	print("[m130_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])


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


## The art sheet: every piece at x4 on a dark ground.
func _sheet() -> void:
	var kc: GDScript = load("res://systems/skins/art/kit_card.gd")
	var ifx: GDScript = load("res://card/install_fx.gd")
	var ka: GDScript = load("res://systems/skins/art/kit_art.gd")
	var img := Image.create(560, 330, false, Image.FORMAT_RGBA8)
	img.fill(ka.call(&"c", "ink", 1))
	var put := func(b: Object, x: int, y: int) -> void:
		var src: Image = (b.get(&"img") as Image).duplicate()
		src.resize(src.get_width() * 4, src.get_height() * 4, Image.INTERPOLATE_NEAREST)
		img.blend_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i(x, y))
	put.call(kc.call(&"icon", "magnet", "LOOT"), 6, 6)
	for st in 3:
		put.call(kc.call(&"chip", "magnet", "LOOT", st, 2), 80 + st * 100, 6)
	var states := [
		[{"n": 0}, 0], [{"n": 3, "pull": true}, 0],
		[{"n": 12, "pull": true}, 1], [{"n": 12, "bend": true}, 1], [{"n": 12, "bend": true, "rod": true}, 1],
		[{"n": 47, "pull": true}, 2], [{"n": 47, "orbit": 3}, 2]]
	# Widgets in rows: PROTOTYPE idle / pulling (x4), 1.0 pulling / bend / LIGHTNING ROD (x2), overclocked (x4).
	var at: Array[Vector2i] = [Vector2i(6, 116), Vector2i(280, 116), Vector2i(6, 300), Vector2i(186, 300), Vector2i(366, 300),
		Vector2i(6, 484), Vector2i(280, 484)]
	var big := Image.create(560, 680, false, Image.FORMAT_RGBA8)
	big.fill(ka.call(&"c", "ink", 1))
	big.blit_rect(img, Rect2i(0, 0, 560, 112), Vector2i.ZERO)
	for i in states.size():
		var s: Dictionary = states[i][0]
		var b: Object = kc.call(&"widget", "magnet", s, 0.3, int(states[i][1]))
		var src: Image = (b.get(&"img") as Image).duplicate()
		var k := 4 if i < 2 or i >= 5 else 2
		src.resize(src.get_width() * k, src.get_height() * k, Image.INTERPOLATE_NEAREST)
		big.blend_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), at[i])
	var plate: Object = ifx.call(&"plate_buf", "magnet", 3, false, 1)
	var ps: Image = (plate.get(&"img") as Image).duplicate()
	ps.resize(ps.get_width() * 2, ps.get_height() * 2, Image.INTERPOLATE_NEAREST)
	big.blend_rect(ps, Rect2i(Vector2i.ZERO, ps.get_size()), Vector2i(6, 400))
	var path := "%s/00_art_sheet.png" % _dir
	print("[m130_shots] %s (%d)" % [path, big.save_png(path)])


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
		if String(board.get(&"entries")[i]["name"]) == "LIGHTNING ROD":
			board.set(&"sel", i)
	await _wait(2)
	await _shot("02_codex_board_2_lightning_rod")
	await _end_game()
	(load("res://card/card_game.gd") as GDScript).set(&"force_title", false)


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


func _enemy_shot(at: Vector2, vel: Vector2) -> void:
	_rs().call(&"spawn", load("res://entities/projectile.tscn"), at, {&"kind": &"enemy_projectile",
		&"faction": &"enemy", &"velocity": vel, &"damage": 1.0, &"origin": at - vel})


func _pull() -> void:
	await _play(["magnet"], {"magnet": 1})
	_game.call(&"drop_bits", _me() + Vector2(300, -40), 6, 30.0)
	_game.call(&"drop_bits", _me() + Vector2(-280, 60), 4, 24.0)
	await _wait(10)
	await _shot("10_pull_bits_flying")
	await _wait(60)
	await _shot("11_pull_taken_counter")
	await _end_game()


func _bend() -> void:
	await _play(["magnet"], {"magnet": 1})
	for i in 6:
		var a := TAU * i / 6.0
		var from: Vector2 = _me() + Vector2(cos(a), sin(a)) * 115.0
		var to: Vector2 = (_me() + Vector2(cos(a + 1.6), sin(a + 1.6)) * 26.0 - from).normalized()
		_enemy_shot(from, to * 160.0)
	await _wait(14)
	await _shot("12_bend_shots_turn_away")
	await _end_game()


func _orbit() -> void:
	await _play(["magnet"], {"magnet": 2})
	await _foe(Vector2(0, 52))
	await _foe(Vector2(-60, -10))
	_game.call(&"drop_bits", _me() + Vector2(320, 0), 8, 30.0)
	var m: Object = _game.card.call(&"module", "magnet")
	for i in 60:
		await _wait(1)
		if int(m.call(&"orbiting")) >= 5:
			break
	await _wait(6)
	await _shot("13_overclocked_orbit")
	await _end_game()


func _evolved() -> void:
	await _play(["evolve", "magnet"], {"evolve": 2, "magnet": 2})
	_game.floor_guns.call(&"place", "shotgun", _game.call(&"here"), _me() + Vector2(300, 60))
	await _wait(14)
	await _shot("14_evolved_gun_sliding")
	await _wait(40)
	await _shot("15_evolved_gun_at_feet")
	await _end_game()


func _polarity() -> void:
	await _play(["magnet", "grapple"])
	for i in 4:
		_game.call(&"drop_heart", _me() + Vector2(110 + i * 60, -34 if i % 2 == 0 else 34))
	for i in 3:
		_enemy_shot(_me() + Vector2(140 + i * 70, 30 if i % 2 == 0 else -30), Vector2(0, 4))
	await _wait(3)
	var hook: Object = _game.card.call(&"module", "grapple")
	hook.call(&"throw", Vector2.RIGHT)
	await _wait(14)
	await _shot("20_polarity_hook_drags")
	await _end_game()


func _cold() -> void:
	await _play(["magnet", "bank"])
	_game.call(&"drop_bits", _me() + Vector2(300, 0), 8, 30.0)
	await _wait(12)
	await _shot("21_cold_storage_flying")
	await _wait(50)
	await _shot("22_cold_storage_banked")
	await _end_game()


func _rod() -> void:
	await _play(["magnet", "parry"], {"magnet": 1})
	for i in 5:
		var a := TAU * i / 5.0 + 0.3
		var from: Vector2 = _me() + Vector2(cos(a), sin(a)) * 160.0
		var to: Vector2 = (_me() + Vector2(cos(a + 1.6), sin(a + 1.6)) * 60.0 - from).normalized()
		_enemy_shot(from, to * 160.0)
	await _wait(22)
	await _shot("23_lightning_rod_bent_in")
	var p: Object = _game.card.call(&"module", "parry")
	p.call(&"_success", null, _me())
	await _wait(10)
	await _shot("24_lightning_rod_returned")
	await _end_game()


func _scrap() -> void:
	await _play(["magnet", "crates"])
	await _foe(Vector2(120, 10))
	await _foe(Vector2(190, -20))
	var m: Object = _game.card.call(&"module", "magnet")
	var at: Vector2 = _me() + Vector2(300, 0)
	_game.call(&"drop_bits", at, 5, 26.0)
	m.call(&"scrap", at)
	await _wait(12)
	await _shot("25_scrapyard_pieces_fly")
	await _wait(30)
	await _shot("26_scrapyard_after")
	await _end_game()


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	var settings: Dictionary = (load("res://core/save_game.gd") as GDScript).call(&"state").settings
	settings["reduce_flashing"] = false
	var only := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
	if only == "bend":
		await _bend()
		quit(0)
		return
	_sheet()
	await _board()
	await _pull()
	await _bend()
	await _orbit()
	await _evolved()
	await _polarity()
	await _cold()
	await _rod()
	await _scrap()
	quit(0)
