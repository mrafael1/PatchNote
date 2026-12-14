extends SceneTree
## M137.2: windowed captures of the three new pairs, the showcase's cables on the gold pins and the
## Trainer's longer reach, to look at.
##
##   godot --path . -s tools/card_m137_2_shots.gd -- [out_dir]
##
## 00-03: CHEATER's showcase at 0.6 s (the cables coming in on the sockets' left pins), 1.1 s, 1.4 s
## (the gold traces pin to pin, the name coming in) and 2.4 s, each with a x3 crop of the sockets
## (`_zoom`). In play (seed 7, stage 1; the tool places the pointer, a capture holds no OS pointer):
## 10 / 11 CLICK TO HOOK: the hook flying over a near beetle to the pointer on a far one, then the far
## one pulled in; 20 / 21 COPY PASTE: a crate dragged away (the gold reticle), then let go: its copy on
## the tile it left; 30 IN TIME: an on-beat R press far before the gold window: PERFECT; 40 STRATEGY
## MODE's CAPTURE ring at the new reach (2.1 tiles) with a weak beetle inside it; 50-52 the CODEX's
## board 2 with the three new cells NEW, and two reads. Default out: .check/m137_2. The profile is off
## under -s: the save is never opened. A hard timer quits the tool.

const HARD_QUIT := 300.0
var _dir := "res://.check/m137_2"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m137_2_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame
	await process_frame


func _shot(name: String) -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s.png" % [_dir, name]
	print("[m137_2_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])
	return image


## A x3 crop of `image` round art rect `art` (the legend show's art px).
func _zoom(image: Image, art: Rect2, name: String) -> void:
	var xf: Transform2D = (_game.legend_show as CanvasItem).get_global_transform_with_canvas()
	var a := xf * art.position
	var b := xf * art.end
	var r := Rect2i(Vector2i(a.floor()), Vector2i((b - a).ceil())).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	var crop := image.get_region(r)
	crop.resize(crop.get_width() * 3, crop.get_height() * 3, Image.INTERPOLATE_NEAREST)
	var path := "%s/%s.png" % [_dir, name]
	print("[m137_2_shots] %s (%d) %dx%d" % [path, crop.save_png(path), crop.get_width(), crop.get_height()])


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


## A run with `ids` slotted in bays 0.. at `states`, its room emptied.
func _play(ids: Array, states: Dictionary = {}) -> void:
	await _boot()
	for i in ids.size():
		if String(ids[i]) != "":
			_game.card.call(&"slot_in", String(ids[i]), i, int(states.get(ids[i], 0)))
	await _wait(150)
	await _kill_all()
	for p in get_nodes_in_group(&"pickup"):
		p.get_parent().remove_child(p)
		p.queue_free()
	_game.combo_banner.call(&"clear")
	_game.legend_show.call(&"clear")
	_game.room().cleared = false


## A tough beetle at `at`, standing still.
func _foe(at: Vector2, hp := 500.0) -> Node2D:
	var foe := (load("res://card/card_foes.gd") as GDScript).call(&"spawn", "beetle", at) as Node2D
	await _wait(2)
	var h: Node = _comp(foe, "Health")
	h.set(&"base_max_hp", hp)
	h.set(&"hp_ratio", 1.0)
	foe.set(&"disable_mode", 2)   # DISABLE_MODE_KEEP_ACTIVE
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	foe.global_position = at
	return foe


# --- 00-03: the showcase's pins --------------------------------------------------------------------

func _showcase() -> void:
	await _boot()
	for pair: Array in [["shop", 0], ["gold", 1], ["lucky_7", 3]]:
		_game.card.call(&"slot_in", String(pair[0]), int(pair[1]))
	await _wait(150)
	_game.legend_show.call(&"clear")
	_game.combo_banner.call(&"clear")
	_game.buff_bar.call(&"clear")
	_game.legends_shown.clear()
	_game.call(&"call_out_legend", "CHEATER")
	var ls: Node = _game.legend_show
	ls.call(&"advance", 0.0)
	var a: Vector2 = ls.call(&"socket_at", 0, 3)
	var b: Vector2 = ls.call(&"socket_at", 2, 3)
	var art := Rect2(a + Vector2(-40, -14), b - a + Vector2(44 + 80, 52 + 28))
	for step: Array in [[0.6, "00_showcase_0_60"], [1.1, "01_showcase_1_10"], [1.4, "02_showcase_1_40"], [2.4, "03_showcase_2_40"]]:
		ls.set(&"age", float(step[0]))
		ls.call(&"advance", 0.0)
		await _wait(3)
		var img := await _shot(String(step[1]))
		_zoom(img, art, String(step[1]) + "_zoom")
	await _end_game()


# --- 10-11: CLICK TO HOOK ----------------------------------------------------------------------------

func _click_to_hook() -> void:
	await _play(["cursor", "", "", "grapple"], {"cursor": 1})
	var me := _me()
	var near := await _foe(me + Vector2(150, -10))
	var far := await _foe(me + Vector2(330, 30))
	var cur: Object = _game.card.call(&"module", "cursor")
	var gr: Object = _game.card.call(&"module", "grapple")
	cur.set(&"pointer", far.global_position + Vector2(8, -6))
	await _wait(4)
	gr.call(&"throw")
	await _wait(8)
	await _shot("10_click_to_hook_flying_over_the_near_one")
	await _wait(12)
	await _shot("11_click_to_hook_far_one_pulled")
	await _end_game()


# --- 20-21: COPY PASTE -------------------------------------------------------------------------------

func _copy_paste() -> void:
	await _play(["cursor", "", "", "crates"], {"cursor": 1, "crates": 1})
	var crates: Object = _game.card.call(&"module", "crates")
	var cur: Object = _game.card.call(&"module", "cursor")
	var list: Array = crates.call(&"crates_of", _game.room())
	list.clear()
	var t := Vector2i((_me() / 48.0).floor()) + Vector2i(3, -2)
	list.append([t.x, t.y, "", false])
	crates.call(&"_show", _game.room())
	await _wait(2)
	var crate: Node2D = (crates.call(&"standing") as Array)[0]
	var from := crate.global_position
	cur.set(&"pointer", from)
	await _wait(2)
	cur.set(&"held", true)
	await _wait(2)
	for i in 20:
		cur.set(&"pointer", from + Vector2(5.0 * i, 6.0 * i))
		await _wait(1)
	await _shot("20_copy_paste_dragging")
	cur.set(&"held", false)
	await _wait(4)
	cur.set(&"pointer", from + Vector2(100, 120) + Vector2(60, 0))
	await _wait(4)
	await _shot("21_copy_paste_the_copy_left_behind")
	await _end_game()


# --- 30: IN TIME -------------------------------------------------------------------------------------

func _in_time() -> void:
	await _play(["clock", "", "", "time_reload"])
	var clock: Object = _game.card.call(&"module", "clock")
	_game.room().cleared = false
	await _foe(_me() + Vector2(300, -80))
	var w: Object = _game.call(&"loadout").call(&"current")
	w.call(&"spend_round")
	_game.call(&"reload_now")
	await _wait(3)
	var tick := ceilf(float(_rs().get(&"game_time")) / 0.6 + 1.0) * 0.6
	clock.set(&"test_t", tick)
	var got: StringName = _game.call(&"loadout").call(&"press_reload")
	print("[m137_2_shots] IN TIME press: %s" % got)
	clock.set(&"test_t", -1.0)
	await _wait(4)
	await _shot("30_in_time_on_beat_reload_perfect")
	await _end_game()


# --- 40: the Trainer's reach ---------------------------------------------------------------------------

func _reach() -> void:
	await _boot()
	_game.legends_shown["STRATEGY MODE"] = true
	var ids := ["slow_motion", "trainer", "anticipation", "path"]
	for i in 4:
		_game.card.call(&"slot_in", ids[i], i)
	await _wait(120)
	_game.legend_show.call(&"clear")
	_game.combo_banner.call(&"clear")
	await _kill_all()
	_game.room().cleared = false
	var weak := await _foe(_me() + Vector2(1.9 * 48.0, 20), 40.0)
	_comp(weak, "Health").set(&"hp_ratio", 0.05)
	weak.process_mode = Node.PROCESS_MODE_INHERIT
	var far := await _foe(_me() + Vector2(-320, -120), 40.0)
	far.process_mode = Node.PROCESS_MODE_INHERIT
	for i in 300:
		if _game.strategy.your_turn():
			break
		await _wait(1)
	await _wait(20)
	var s: RefCounted = _game.strategy
	s.call(&"mod_pick", "trainer")
	s.set(&"pointer", weak.global_position)
	await _wait(6)
	await _shot("40_strategy_capture_ring_2_1_tiles")
	await _end_game()


# --- 50-52: the CODEX ---------------------------------------------------------------------------------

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
		if not n in ["CLICK TO HOOK", "COPY PASTE", "IN TIME"]:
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
	var board: Node = _game.patch_board
	board.set(&"calm", true)
	board.call(&"flip", 1)
	await _wait(20)
	await _shot("50_codex_board_2")
	for pick: Array in [["CLICK TO HOOK", "51_codex_click_to_hook_read"], ["IN TIME", "52_codex_in_time_read"]]:
		for i in (board.get(&"entries") as Array).size():
			if String(board.get(&"entries")[i]["name"]) == String(pick[0]):
				board.set(&"sel", i)
		await _wait(2)
		await _shot(String(pick[1]))
	await _end_game()
	(load("res://card/card_game.gd") as GDScript).set(&"force_title", false)
	prof.call(&"clear_discovered")


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_settings()["reduce_flashing"] = false
	await _showcase()
	await _click_to_hook()
	await _copy_paste()
	await _in_time()
	await _reach()
	await _board()
	quit(0)
