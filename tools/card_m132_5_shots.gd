extends SceneTree
## M132.5: windowed captures of Trace held from V0.1, Trace + Slow motion, the OVERCLOCKED trace
## with no key, BLADE DANCE's teleporting chain and the CODEX without SHORT CIRCUIT, to look at.
##
##   godot --path . -s tools/card_m132_5_shots.gd -- [out_dir]
##
## 00: Trace's widget (x4): PROTOTYPE idle / the key held; 1.0 idle / held; OVERCLOCKED (the trail
## lamp, its head at two moments). 01-02: the CODEX boards with every combo found (no SHORT CIRCUIT
## cell). In play (seed 7, stage 1, the player invincible): 10 PROTOTYPE, the draw key held while
## walking an L; 11 the same with Slow motion on the card (one held key: the violet slow and the
## copper trace); 12 OVERCLOCKED walking with no key. 20-23 BLADE DANCE: four attackers queued in the
## slow, the chain after the 1st, 2nd and 4th (last) blink, 24 a moment after its end (the path
## fading); 30-33 the same under reduce_flashing. The profile is off under -s: the save is never
## opened. A hard timer quits the tool whatever happens.

const HARD_QUIT := 240.0
var _dir := "res://.check/m132_5"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m132_5_shots] hard quit")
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
	print("[m132_5_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])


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
		_game.legends_shown["BLADE DANCE"] = true


func _end_game() -> void:
	for a: StringName in [&"dash", &"move_right", &"move_down", &"move_left", &"move_up"]:
		Input.action_release(a)
	_rs().set(&"invincible", true)
	_game.queue_free()
	await _wait(4)
	_rs().call(&"clear_pauses")


func _sheet() -> void:
	var kc: GDScript = load("res://systems/skins/art/kit_card.gd")
	var ka: GDScript = load("res://systems/skins/art/kit_art.gd")
	var rows: Array = [
		[{"n": 0}, 0, 0.3], [{"n": 2, "hold": true, "lay": true}, 0, 0.3],
		[{"n": 4}, 1, 0.3], [{"n": 4, "hold": true, "lay": true}, 1, 0.3],
		[{"n": 9, "auto": true}, 2, 0.1], [{"n": 9, "auto": true, "lay": true}, 2, 0.45]]
	var big := Image.create(560, 600, false, Image.FORMAT_RGBA8)
	big.fill(ka.call(&"c", "ink", 1))
	for i in rows.size():
		var b: Object = kc.call(&"widget", "trace", rows[i][0], float(rows[i][2]), int(rows[i][1]))
		var img: Image = (b.get(&"img") as Image).duplicate()
		img.resize(img.get_width() * 4, img.get_height() * 4, Image.INTERPOLATE_NEAREST)
		big.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(8 + (i % 2) * 276, 8 + (i / 2) * 196))
	var path := "%s/00_trace_sheet.png" % _dir
	print("[m132_5_shots] %s (%d)" % [path, big.save_png(path)])


## The CODEX with every combo found: both boards (no SHORT CIRCUIT).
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
	await _shot("01_codex_board_1")
	var board: Node = _game.patch_board
	board.set(&"calm", true)
	board.call(&"flip", 1)
	await _wait(20)
	for i in (board.get(&"entries") as Array).size():
		if String(board.get(&"entries")[i]["name"]) == "BLADE DANCE":
			board.set(&"sel", i)
	await _wait(3)
	await _shot("02_codex_board_2")
	var names: Array = []
	for e: Dictionary in board.get(&"entries"):
		names.append(String(e["name"]))
	print("[m132_5_shots] board cells: %d, SHORT CIRCUIT in them: %s" % [names.size(), "SHORT CIRCUIT" in names])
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


func _foe(off: Vector2, id := "trojan", hp := 200.0) -> Node2D:
	var foe: Node2D = (load("res://card/card_foes.gd") as GDScript).call(&"spawn", id, _me() + off)
	await _wait(2)
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	foe.global_position = _me() + off
	var h: Node = _comp(foe, "Health")
	if h != null:
		h.set(&"min_max_hp", hp)
		h.set(&"hp_ratio", 1.0)
	return foe


func _calm(on: bool) -> void:
	var settings: Dictionary = (load("res://core/save_game.gd") as GDScript).call(&"state").settings
	settings["reduce_flashing"] = on


## The player walks an L: right for `a` frames, then down for `b` (the move keys held).
func _walk_l(a: int, b: int) -> void:
	Input.action_press(&"move_right")
	await _wait(a)
	Input.action_release(&"move_right")
	Input.action_press(&"move_down")
	await _wait(b)
	Input.action_release(&"move_down")


func _hold_walk() -> void:
	await _play(["trace"])
	var t: Object = _game.card.call(&"module", "trace")
	_game.player.global_position += Vector2(-80, -50)
	await _wait(2)
	t.set(&"held", true)
	await _walk_l(40, 30)
	await _wait(2)
	await _shot("10_prototype_held_key_walk")
	print("[m132_5_shots] held walk: points %d, lay %s" % [int(t.call(&"points")), t.call(&"widget_state")["lay"]])
	await _end_game()


func _slow_walk() -> void:
	await _play(["trace", "slow_motion"])
	var t: Object = _game.card.call(&"module", "trace")
	var slow: Object = _game.card.call(&"module", "slow_motion")
	_game.player.global_position += Vector2(-80, -50)
	await _wait(2)
	Input.action_press(&"dash")
	await _wait(4)
	await _walk_l(40, 30)
	await _wait(2)
	await _shot("11_slow_motion_held_key_walk")
	print("[m132_5_shots] slow walk: slow active %s, points %d" % [slow.get(&"active"), int(t.call(&"points"))])
	Input.action_release(&"dash")
	await _end_game()


func _oc_walk() -> void:
	await _play(["trace"], {"trace": 2})
	var t: Object = _game.card.call(&"module", "trace")
	_game.player.global_position += Vector2(-80, -50)
	await _wait(2)
	await _walk_l(40, 30)
	await _wait(2)
	await _shot("12_overclocked_walk_no_key")
	print("[m132_5_shots] oc walk: points %d, held %s" % [int(t.call(&"points")), t.call(&"key_held")])
	await _end_game()


func _dance(calm: bool) -> void:
	_calm(calm)
	await _play(["katana", "parry", "slow_motion"])
	var k: Object = _game.card.call(&"module", "katana")
	var slow: Object = _game.card.call(&"module", "slow_motion")
	var foes: Array = []
	for off: Vector2 in [Vector2(120, -40), Vector2(60, 90), Vector2(-90, 70), Vector2(-120, -50)]:
		foes.append(await _foe(off))
	slow.set(&"held", true)
	await _wait(4)
	for f: Node2D in foes:
		k.call(&"dance_queue", f)
	await _wait(3)
	slow.set(&"held", false)
	var p := "30" if calm else "20"
	var tags := {1: "a_first_blink", 2: "b_second_blink", 4: "c_last_blink_flourish"}
	var seen := 0
	for i in 120:
		await _wait(1)
		var hits := int(k.get(&"dance_hits"))
		if hits > seen:
			seen = hits
			if tags.has(hits):
				await _wait(2)
				await _shot("%s%s%s" % [p, "_dance_", tags[hits]] + ("_reduce_flashing" if calm else ""))
		if seen >= 4 and not bool(k.call(&"dancing")):
			break
	await _wait(20)
	await _shot("%s_dance_d_after_end%s" % [p, "_reduce_flashing" if calm else ""])
	print("[m132_5_shots] dance (calm %s): hits %d, blinks %d, skips %d" % [calm, int(k.get(&"dance_hits")), int(k.get(&"dance_blinks")), int(k.get(&"dance_skips"))])
	_calm(false)
	await _end_game()


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_calm(false)
	_sheet()
	await _board()
	await _hold_walk()
	await _slow_walk()
	await _oc_walk()
	await _dance(false)
	await _dance(true)
	quit(0)
