extends SceneTree
## M132.2: windowed captures of Overheat's cooling delay and Trace's live wire, to look at.
##
##   godot --path . -s tools/card_m132_2_shots.gd -- [out_dir]
##
## 00: Overheat's widget at PROTOTYPE / 1.0 / overclocked, cold (left) and overheated (right: the
## cooling delay running), x4. 01: Trace's widget (PROTOTYPE idle / a loop zapping all three bugs /
## the live wire biting; 1.0 zapping; overclocked). 02-03: the CODEX boards with every combo found
## (no JUMPER cell). In play (seed 7, stage 1): 10 the player red and smoking through the delay
## (1.0), 11 the same under reduce_flashing, 12 PROTOTYPE (a heart gone too), 13 the overclocked
## vent and the delay; 20 a dash through an enemy (the wire's hit), 21 three dashes closing a loop
## at PROTOTYPE (all inside zapped), 22 the same under reduce_flashing, 23 a blink's line lit with an
## enemy on it, 24 the same a moment later (the line copper). The profile is off under -s: the save
## is never opened. A hard timer quits the tool whatever happens.

const HARD_QUIT := 200.0
var _dir := "res://.check/m132_2"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m132_2_shots] hard quit")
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
	print("[m132_2_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])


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
	_rs().set(&"invincible", true)
	_game.queue_free()
	await _wait(4)
	_rs().call(&"clear_pauses")


## The art sheets: Overheat's three states cold / overheated, Trace's states.
func _sheets() -> void:
	var kc: GDScript = load("res://systems/skins/art/kit_card.gd")
	var ka: GDScript = load("res://systems/skins/art/kit_art.gd")
	for sheet: Array in [
		["00_overheat_sheet", "overheat", [
			[{"heat": 0.0}, 0], [{"heat": 0.7, "lock": 0.7, "vent": true}, 0],
			[{"heat": 0.0}, 1], [{"heat": 0.7, "lock": 0.7, "vent": true}, 1],
			[{"heat": 0.0}, 2], [{"heat": 0.7, "lock": 0.7, "vent": true}, 2]]],
		["01_trace_sheet", "trace", [
			[{"n": 0}, 0], [{"n": 3, "zap": true}, 0],
			[{"n": 3, "wire": true}, 0], [{"n": 7, "zap": true}, 1],
			[{"n": 15, "lay": true, "hold": true}, 2], [{"n": 15, "wire": true}, 2]]]]:
		var big := Image.create(560, 600, false, Image.FORMAT_RGBA8)
		big.fill(ka.call(&"c", "ink", 1))
		var rows: Array = sheet[2]
		for i in rows.size():
			var b: Object = kc.call(&"widget", String(sheet[1]), rows[i][0], 0.3, int(rows[i][1]))
			var img: Image = (b.get(&"img") as Image).duplicate()
			img.resize(img.get_width() * 4, img.get_height() * 4, Image.INTERPOLATE_NEAREST)
			big.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(8 + (i % 2) * 276, 8 + (i / 2) * 196))
		var path := "%s/%s.png" % [_dir, String(sheet[0])]
		print("[m132_2_shots] %s (%d)" % [path, big.save_png(path)])


## The CODEX with every combo found: both boards (no JUMPER).
func _board() -> void:
	var prof: GDScript = load("res://core/card_profile.gd")
	prof.call(&"clear_discovered")
	var all: Array[String] = []
	for row: Array in (load("res://card/card_combos.gd") as GDScript).get(&"TABLE"):
		if not String(row[0]) in all:
			all.append(String(row[0]))
	for n: String in all:
		prof.call(&"discover", "combos", n)
	all.sort()
	prof.set(&"combos_seen", all)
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
	await _shot("02_codex_board_1")
	var board: Node = _game.patch_board
	board.set(&"calm", true)
	board.call(&"flip", 1)
	await _wait(20)
	for i in (board.get(&"entries") as Array).size():
		if String(board.get(&"entries")[i]["name"]) == "SHORT CIRCUIT":
			board.set(&"sel", i)
	await _wait(3)
	await _shot("03_codex_board_2")
	var names: Array = []
	for e: Dictionary in board.get(&"entries"):
		names.append(String(e["name"]))
	print("[m132_2_shots] board cells: %d, JUMPER in them: %s" % [names.size(), "JUMPER" in names])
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


func _heat() -> Object:
	return _game.card.call(&"module", "overheat")


func _dash(d: Vector2) -> void:
	var dasher: Node = _comp(_game.player, "Dasher")
	dasher.call(&"try_dash", d)


func _trace() -> Object:
	return _game.card.call(&"module", "trace")


func _calm(on: bool) -> void:
	var settings: Dictionary = (load("res://core/save_game.gd") as GDScript).call(&"state").settings
	settings["reduce_flashing"] = on


## The cooling delay at `state`: the bar filled by a dash, the shot `frames` into the delay.
func _cooling(state: int, name: String, calm := false, frames := 30, foes := false) -> void:
	_calm(calm)
	await _play(["overheat"], {"overheat": state})
	if foes:
		for off: Vector2 in [Vector2(-70, -30), Vector2(150, 10), Vector2(60, 90)]:
			await _foe(off)
	var o := _heat()
	o.set(&"heat", 0.9)
	if state == 0:
		_rs().set(&"invincible", false)
	_dash(Vector2.RIGHT)
	for i in 80:
		await _wait(1)
		if bool(o.call(&"cooling")):
			break
	await _wait(frames)
	await _shot(name)
	print("[m132_2_shots] %s: cooling %s, hearts %d, vents %d" % [name, o.call(&"cooling"), int(o.get(&"hearts")), int(o.get(&"vents"))])
	_calm(false)
	await _end_game()


func _wire_hit() -> void:
	await _play(["trace"])
	var foe := await _foe(Vector2(90, 0))
	await _foe(Vector2(60, 110))
	_dash(Vector2.RIGHT)
	var t := _trace()
	for i in 40:
		await _wait(1)
		if int(t.get(&"wire_hits")) > 0:
			break
	await _wait(3)
	await _shot("20_wire_hit_on_a_dash")
	var h: Node = _comp(foe, "Health")
	print("[m132_2_shots] wire hits %d, the foe's hp %s" % [int(t.get(&"wire_hits")), h.call(&"hp")])
	await _end_game()


func _triangle(calm: bool) -> void:
	_calm(calm)
	await _play(["trace"])
	var t := _trace()
	var side: float = root.get_node(^"Tuning").get(&"dash_distance")
	var d0 := Vector2.RIGHT
	var mid := (d0 + d0.rotated(TAU / 6.0)) * side / 3.0
	for off: Vector2 in [Vector2(-16, -4), Vector2(16, -4), Vector2(0, 18)]:
		await _foe(mid + off)
	await _foe(Vector2(-70, 60))
	for i in 3:
		_dash(d0.rotated(TAU / 3.0 * i))
		for k in 62:
			await _wait(1)
			if int(t.get(&"closed")) > 0:
				break
		if i == 1:
			await _shot("21a_two_dashes_open" if not calm else "22a_two_dashes_open_reduce_flashing")
	await _wait(5)
	await _shot("22_loop_reduce_flashing" if calm else "21_three_dash_loop_prototype")
	print("[m132_2_shots] triangle: closed %d, zapped %d" % [int(t.get(&"closed")), int(t.get(&"zapped"))])
	_calm(false)
	await _end_game()


func _blink() -> void:
	await _play(["trace", "teleport"])
	var tp: Object = _game.card.call(&"module", "teleport")
	var foe := await _foe(Vector2(90, 0))
	tp.call(&"blink", Vector2.RIGHT)
	await _wait(4)
	await _shot("23_blink_line_lit")
	await _wait(40)
	await _shot("24_blink_line_after")
	var h: Node = _comp(foe, "Health")
	var t := _trace()
	print("[m132_2_shots] blink: jumps %d, wire hits %d, the foe's hp %s, combos %d" % [int(t.get(&"jumps")), int(t.get(&"wire_hits")), h.call(&"hp"), (_game.card.call(&"combos") as Array).size()])
	await _end_game()


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_calm(false)
	_sheets()
	await _board()
	await _cooling(1, "10_cooling_red_and_smoke")
	await _cooling(1, "11_cooling_reduce_flashing", true)
	await _cooling(0, "12_prototype_heart_and_cooling", false, 20)
	await _cooling(2, "13_overclocked_vent_and_cooling", false, 6, true)
	await _wire_hit()
	await _triangle(false)
	await _triangle(true)
	await _blink()
	quit(0)
