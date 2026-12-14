extends SceneTree
## M137.1: windowed captures of UNDO's ghost, the Port forwarding re-split and the squad without its
## legendary, to look at.
##
##   godot --path . -s tools/card_m137_1_shots.gd -- [out_dir]
##
## 00: the Port forwarding widget per state (x2): PROTOTYPE a pair and its timer; 1.0 the infinity
## only; OVERCLOCKED the enemy-shot lamp and the runner (idle, an enemy shot, a carry); evolved the
## overcharge lamp (idle, an overcharged shot). In play (seed 7, stage 1; the tool walks the player):
## 01 UNDO 1.0 ready while walking an L (the ghost behind on the path), 02 a second later, 03 cooling
## after a rewind (no ghost), 04 ready again (the ghost back), 05 / 06 the same walk under
## reduce_flashing; 07 STRATEGY MODE: the ghost on REWIND's turn-start mark; 10 OVERCLOCKED: the
## player carried to B; 11 / 12 evolved: an overcharged shot (lime) out of B, then through the first
## beetle into the second; 20 / 21 the CODEX boards (every combo found: no STRATEGY SQUAD cell); 30 /
## 31 STRATEGY MODE with the Trainer: your panel (SQUAD PLAYS), the SQUAD TURN. Default out:
## .check/m137_1. The profile is off under -s: the save is never opened. A hard timer quits the tool.

const HARD_QUIT := 300.0
const PORT := "port_forwarding"
var _dir := "res://.check/m137_1"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)
var _walk_fn := Callable()


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m137_1_shots] hard quit")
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
	print("[m137_1_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])


func _rs() -> Node:
	return root.get_node(^"RunState")


func _settings() -> Dictionary:
	return (load("res://core/save_game.gd") as GDScript).call(&"state").settings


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
	if _game.get(&"legend_show") != null:
		_game.legend_show.manual = true


func _end_game() -> void:
	_stop_walk()
	if _game.strategy != null:
		_game.strategy.leave()
	_game.queue_free()
	await _wait(4)
	_rs().call(&"clear_pauses")


func _comp(n: Node, cls: String) -> Node:
	for c in n.get_children():
		var s: Script = c.get_script()
		if s != null and s.get_global_name() == cls:
			return c
	return null


func _dmg(n: float, at: Vector2) -> Object:
	return (load("res://core/damage_info.gd") as GDScript).call(&"make", n, &"projectile", &"player", at, &"tool")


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


func _me() -> Vector2:
	return _game.player.global_position


func _floor() -> Rect2:
	return (load("res://card/stage_room.gd") as GDScript).call(&"floor_rect")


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
	_game.legend_show.call(&"clear")
	_game.buff_bar.call(&"clear")
	_game.room().cleared = false


## The player walks an L from `from`: right `a` px, then up (2 px a physics frame), set each frame.
func _start_walk(from: Vector2, a := 200.0) -> void:
	_stop_walk()
	var f0 := Engine.get_physics_frames()
	_walk_fn = func() -> void:
		if not is_instance_valid(_game) or not is_instance_valid(_game.player):
			return
		var d := 2.0 * float(Engine.get_physics_frames() - f0)
		var p := from + (Vector2(d, 0) if d <= a else Vector2(a, -(d - a)))
		_game.player.global_position = p
		_game.player.set(&"velocity", Vector2.ZERO)
	physics_frame.connect(_walk_fn)


func _stop_walk() -> void:
	if _walk_fn.is_valid() and physics_frame.is_connected(_walk_fn):
		physics_frame.disconnect(_walk_fn)
	_walk_fn = Callable()


# --- 00: the Port forwarding widget per state ----------------------------------------------------------

func _sheet() -> void:
	var kc: GDScript = load("res://systems/skins/art/kit_card.gd")
	var ka: GDScript = load("res://systems/skins/art/kit_art.gd")
	var big := Image.create(560, 340, false, Image.FORMAT_RGBA8)
	big.fill(ka.call(&"c", "ink", 1))
	var put := func(b: Object, x: int, y: int, k: int) -> void:
		var src: Image = (b.get(&"img") as Image).duplicate()
		src.resize(src.get_width() * k, src.get_height() * k, Image.INTERPOLATE_NEAREST)
		big.blend_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i(x, y))
	var s := {"a": true, "b": true, "life": 0.6}
	var rows := [
		[s, 0, Vector2i(6, 6)], [{"a": true, "b": true}, 1, Vector2i(186, 6)], [{"a": true, "b": true, "fwd": true}, 1, Vector2i(366, 6)],
		[{"a": true, "b": true}, 2, Vector2i(6, 112)], [{"a": true, "b": true, "foe": true}, 2, Vector2i(186, 112)],
		[{"a": true, "b": true, "carry": true}, 2, Vector2i(366, 112)],
		[{"a": true, "b": true, "evo": true}, 2, Vector2i(6, 218)], [{"a": true, "b": true, "evo": true, "hot": true, "fwd": true}, 2, Vector2i(186, 218)],
		[{"a": true, "b": false, "evo": true}, 2, Vector2i(366, 218)]]
	for row: Array in rows:
		put.call(kc.call(&"widget", PORT, row[0], 0.3, int(row[1])), (row[2] as Vector2i).x, (row[2] as Vector2i).y, 2)
	var path := "%s/00_port_widget_sheet.png" % _dir
	print("[m137_1_shots] %s (%d)" % [path, big.save_png(path)])


# --- 01-07: UNDO's ghost ------------------------------------------------------------------------------

func _undo_walk(calm: bool) -> void:
	_settings()["reduce_flashing"] = calm
	await _play(["undo"], {"undo": 1})
	var fl := _floor()
	_start_walk(Vector2(fl.position.x + 160, fl.end.y - 90), 300.0)
	await _wait(150)   # 2.5 s: the ghost is the 3 s window back, near the start
	await _shot("05_undo_ghost_reduce_flashing" if calm else "01_undo_ghost_walking")
	await _wait(60)
	await _shot("06_undo_ghost_reduce_flashing_later" if calm else "02_undo_ghost_a_second_later")
	if not calm:
		var o: Object = _game.card.call(&"module", "undo")
		o.call(&"rewind")
		_start_walk(_me(), 120.0)
		await _wait(60)
		await _shot("03_undo_cooling_no_ghost")
		o.set(&"cooldown", 0.0)
		await _wait(40)
		await _shot("04_undo_ready_again")
	_settings()["reduce_flashing"] = false
	await _end_game()


func _undo_strategy() -> void:
	await _boot()
	_game.legends_shown["STRATEGY MODE"] = true
	var ids := ["slow_motion", "undo", "anticipation", "path"]
	for i in 4:
		_game.card.call(&"slot_in", ids[i], i)
	await _wait(120)
	_game.legend_show.call(&"clear")
	_game.combo_banner.call(&"clear")
	_game.buff_bar.call(&"clear")
	await _kill_all()
	_game.room().cleared = false
	var foes := load("res://card/card_foes.gd")
	for f: Array in [["beetle", Vector2(-380, -260)], ["beetle", Vector2(360, -60)]]:
		var e: Node = foes.call(&"spawn", String(f[0]), _me() + Vector2(f[1]))
		await _wait(1)
		var h: Node = _comp(e, "Health")
		if h != null:
			h.set(&"base_max_hp", 40.0)
	for i in 300:
		if _game.strategy.your_turn():
			break
		await _wait(1)
	await _wait(20)
	var s: RefCounted = _game.strategy
	# A MOVE up the room: the ghost stays on this turn's start, where REWIND goes.
	s.set(&"mode", "MOVE")
	s.call(&"act", _me() + Vector2(150, -120))
	await _wait(10)
	s.set(&"mode", "SHOT")
	s.set(&"pointer", _me() + Vector2(200, 0))
	await _wait(6)
	await _shot("07_strategy_ghost_on_rewind_mark")
	await _end_game()


# --- 10-12: Port forwarding re-split ------------------------------------------------------------------

func _port() -> Object:
	return _game.card.call(&"module", PORT)


func _free(p: Vector2) -> Vector2:
	for r in range(0, 200, 6):
		for i in 16:
			var q := p + Vector2.RIGHT.rotated(TAU * i / 16.0) * r
			if bool(_port().call(&"free_at", q)):
				return q.round()
	return p


func _pair(gap := 300.0, dy := -60.0) -> Array:
	var mid := _floor().get_center()
	var a := _free(mid + Vector2(-gap / 2.0, dy))
	var b := _free(Vector2(a.x + gap, a.y))
	for p: Vector2 in [a, b]:
		_port().set(&"pointer", p)
		_port().set(&"pressed", true)
		await _wait(1)
	return [a, b]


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


func _carry() -> void:
	await _play([PORT], {PORT: 2})
	var pr := await _pair(320.0, 60.0)
	_game.player.global_position = pr[0] + Vector2(-90, 0)
	await _wait(4)
	_game.player.global_position = pr[0] + Vector2(-8, 0)
	await _wait(3)
	await _shot("10_overclocked_carried_to_b")
	await _end_game()


func _overcharge() -> void:
	await _play([PORT], {PORT: 2})
	_port().call(&"set_evolved", true)
	await _wait(2)
	var pr := await _pair(260.0, -60.0)
	await _foe(pr[1] + Vector2(120, 0))
	await _foe(pr[1] + Vector2(220, 0))
	var pj: PackedScene = load("res://entities/projectile.tscn")
	_rs().call(&"spawn", pj, pr[0] + Vector2(-90, 0), {&"kind": &"player_projectile", &"faction": &"player",
		&"velocity": Vector2(300, 0), &"damage": 4.0, &"lifetime": 3.0})
	for i in 30:
		await _wait(1)
		if int(_port().get(&"boosted")) > 0:
			break
	await _wait(6)
	await _shot("11_evolved_overcharged_shot")
	await _wait(28)
	await _shot("12_evolved_overcharged_pierced_into_the_second")
	await _end_game()


# --- 20-31: the CODEX, the squad ---------------------------------------------------------------------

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
	var board: Node = _game.patch_board
	board.set(&"calm", true)
	await _wait(20)
	await _shot("20_codex_board_1")
	board.call(&"flip", 1)
	await _wait(20)
	await _shot("21_codex_board_2")
	await _end_game()
	(load("res://card/card_game.gd") as GDScript).set(&"force_title", false)
	prof.call(&"clear_discovered")


func _squad() -> void:
	await _boot()
	_game.legends_shown["STRATEGY MODE"] = true
	var ids := ["slow_motion", "trainer", "anticipation", "path"]
	for i in 4:
		_game.card.call(&"slot_in", ids[i], i)
	await _wait(120)
	_game.legend_show.call(&"clear")
	_game.combo_banner.call(&"clear")
	await _kill_all()
	var tr: Object = _game.card.call(&"module", "trainer")
	var foes := load("res://card/card_foes.gd")
	var e: Node = foes.call(&"spawn", "beetle", _me() + Vector2(-110, 70))
	await _wait(2)
	tr.call(&"capture", e, true)
	await _wait(30)
	_game.room().cleared = false
	for f: Array in [["beetle", Vector2(-380, -260)], ["beetle", Vector2(360, -60)]]:
		var x: Node = foes.call(&"spawn", String(f[0]), _me() + Vector2(f[1]))
		await _wait(1)
		var h: Node = _comp(x, "Health")
		if h != null:
			h.set(&"base_max_hp", 40.0)
	for i in 300:
		if _game.strategy.your_turn():
			break
		await _wait(1)
	await _wait(20)
	var s: RefCounted = _game.strategy
	s.set(&"mode", "SHOT")
	s.set(&"pointer", _me() + Vector2(200, -40))
	await _wait(4)
	await _shot("30_squad_your_panel")
	s.call(&"end_turn")
	await _wait(20)
	var body: Node2D = s.call(&"unit_body", 0)
	if body != null:
		s.set(&"pointer", body.global_position + Vector2(-140, -100))
	await _wait(4)
	await _shot("31_squad_turn")
	await _end_game()


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_settings()["reduce_flashing"] = false
	_sheet()
	await _undo_walk(false)
	await _undo_walk(true)
	await _undo_strategy()
	await _carry()
	await _overcharge()
	await _board()
	await _squad()
	quit(0)
