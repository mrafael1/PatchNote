extends SceneTree
## M135.1: windowed captures of the game pointer (mockup v45 set A) and of Trace's closed circuit.
##
##   godot --path . -s tools/card_m135_1_shots.gd -- [out_dir]
##
## The pointer is the hardware cursor, which a viewport capture never holds: 00 is a sheet of every
## glyph (x8 on the floor blue and on light bone, and at x2, the run's size at 1280x720), laid out as
## the mockup's sheet; glyph_<state>.png are the glyphs at 1 art px a pixel (for a pixel compare with
## the mockup's own code). In play the tool pastes the pointer's image where the mouse is (its
## hotspot on the point): 01 the fight's aim (with the CURSOR module's ring round it), 02 on target,
## 03 the reload ring, 04 the rack (TAKE over a chip, a clear room), 05 the pause menu (TAKE over a
## button), 06 the title (TAKE over a row), 07 the hub (TAKE over an icon). Trace: 10 a loop just
## closed (the lit circuit, no old copper left), 11 the circuit still lit while a second loop is drawn
## beside it, 12 the second one closed; 13-15 the same under reduce_flashing. The profile is off under
## -s: the save is never opened. A hard timer quits the tool whatever happens.

const HARD_QUIT := 240.0
var _dir := "res://.check/m135_1"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)
var _gp: GDScript


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m135_1_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame
	await process_frame


## A capture; `paste` pastes the game pointer's image at the mouse (the hardware cursor is not in it).
func _shot(name: String, paste := false) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if paste and _game != null and is_instance_valid(_game):
		var p: Node = _game.get(&"pointer")
		var k := int(_game.get(&"k"))
		var ui: Vector2 = _game.call(&"mouse_ui")
		var at := Vector2i(((_game.get(&"_ui") as Node2D).position + ui * k).round())
		var img: Image = _gp.call(&"image_of", p.get(&"state"), int(p.get(&"arg")), k)
		img.convert(image.get_format())
		image.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), at - (p.get(&"hotspot") as Vector2i))
		print("[m135_1_shots] %s: pointer %s" % [name, p.get(&"state")])
	var path := "%s/%s.png" % [_dir, name]
	print("[m135_1_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])


func _rs() -> Node:
	return root.get_node(^"RunState")


func _boot(title := false, hub := false) -> void:
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = 7
	script.next_stage_no = 1
	script.set(&"force_title", title)
	script.set(&"next_hub", hub)
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(40)
	_rs().set(&"invincible", true)
	_game.legend_show.manual = true


func _end_game() -> void:
	_rs().set(&"invincible", true)
	_game.queue_free()
	_game = null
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


func _clear_room() -> void:
	for e in get_nodes_in_group(&"enemy"):
		var h: Node = _comp(e, "Health")
		if h != null:
			h.call(&"kill", _dmg(999.0, (e as Node2D).global_position))
	await _wait(20)
	for p in get_nodes_in_group(&"pickup"):
		p.get_parent().remove_child(p)
		p.queue_free()
	for p in get_nodes_in_group(&"enemy_projectile"):
		p.queue_free()
	_game.combo_banner.call(&"clear")


func _play(ids: Array, states: Dictionary = {}) -> void:
	await _boot()
	for i in ids.size():
		_game.card.call(&"slot_in", String(ids[i]), i, int(states.get(ids[i], 0)))
	await _wait(150)
	await _clear_room()


func _me() -> Vector2:
	return _game.player.global_position


## The art px of the frame at world px `w`.
func _ui_of(w: Vector2) -> Vector2:
	return w / 3.0 + Vector2(_game.get(&"room_at"))


func _mouse(ui: Vector2) -> void:
	_game.set(&"_mouse_ui", ui)
	await _wait(3)


func _foe(off: Vector2) -> Node2D:
	var foe := (load("res://card/card_foes.gd") as GDScript).call(&"spawn", "beetle", _me() + off) as Node2D
	await _wait(2)
	var h: Node = _comp(foe, "Health")
	h.set(&"base_max_hp", 500.0)
	h.set(&"hp_ratio", 1.0)
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	foe.global_position = _me() + off
	return foe


# --- the sheet ---------------------------------------------------------------------------------

func _sheet() -> void:
	var ka: GDScript = load("res://systems/skins/art/kit_art.gd")
	var cols: Array = [["POINT", &"point", 0], ["TAKE", &"take", 0], ["GRAB", &"grab", 0], ["AIM", &"aim", 0],
		["AIM KICK 2", &"aim", 2], ["ON TARGET", &"on_target", 0], ["RELOAD 0.6", &"reload", 10], ["NO", &"no", 0]]
	var cw := 150
	var big := Image.create_empty(cols.size() * cw + 10, 260, false, Image.FORMAT_RGBA8)
	big.fill(ka.call(&"c", "ink", 0))
	for i in cols.size():
		var st: StringName = cols[i][1]
		var a: int = cols[i][2]
		var x0 := 10 + i * cw
		big.fill_rect(Rect2i(x0, 20, 110, 160), ka.call(&"c", "floor", 1))
		big.fill_rect(Rect2i(x0 + 110, 20, 30, 160), ka.call(&"c", "bone", 3))
		var g8: Image = _gp.call(&"image_of", st, a, 8)
		big.blend_rect(g8, Rect2i(Vector2i.ZERO, g8.get_size()), Vector2i(x0 + 4, 28))
		var g2: Image = _gp.call(&"image_of", st, a, 2)
		big.blend_rect(g2, Rect2i(Vector2i.ZERO, g2.get_size()), Vector2i(x0 + 112, 40))
		big.blend_rect(g2, Rect2i(Vector2i.ZERO, g2.get_size()), Vector2i(x0 + 112, 120))
		var g1: Image = _gp.call(&"image_of", st, a, 1)
		g1.save_png("%s/glyph_%s_%d.png" % [_dir, st, a])
		# A hotspot mark (a lime pixel x8 under the sheet's glyph) on a strip below.
		var hot: Vector2i = _gp.call(&"hot_of", _gp.call(&"glyph_of", st, a), st, 8)
		big.fill_rect(Rect2i(x0 + 4 + hot.x - 1, 200, 3, 6), ka.call(&"c", "lime", 3))
		big.fill_rect(Rect2i(x0 + 4, 210, g8.get_width(), 1), ka.call(&"c", "grey", 2))
	var path := "%s/00_pointer_sheet.png" % _dir
	print("[m135_1_shots] %s (%d)" % [path, big.save_png(path)])


# --- the pointer in play -----------------------------------------------------------------------

func _pointer_play() -> void:
	await _play(["cursor"])
	var cur: Object = _game.card.call(&"module", "cursor")
	var spot: Vector2 = _me() + Vector2(150, -60)
	cur.set(&"pointer", spot)
	await _mouse(_ui_of(spot))
	await _shot("01_fight_aim_with_cursor_ring", true)
	var foe := await _foe(Vector2(200, 60))
	cur.set(&"pointer", Vector2.INF)
	await _mouse(_ui_of(foe.global_position + Vector2(2, -2)))
	await _shot("02_on_target", true)
	var w: Object = _game.call(&"loadout").call(&"current")
	if bool(w.call(&"has_magazine")):
		w.set(&"reload_total", 1.0)
		w.set(&"reload_left", 0.4)
		await _mouse(_ui_of(_me() + Vector2(120, -120)))
		await _shot("03_reload_ring", true)
		w.set(&"reload_left", 0.0)
	foe.queue_free()
	await _clear_room()
	var kt: GDScript = load("res://systems/skins/art/kit_tower.gd")
	await _mouse(Vector2(2 + 6, int(kt.call(&"unit_y", 0)) + 8))
	await _shot("04_rack_take", true)
	_game.call(&"open_menu")
	await _wait(4)
	var menu: Node2D = _game.get(&"menu")
	var tt: GDScript = load("res://card/card_title.gd")
	var r: Rect2 = tt.call(&"board_rect", 0) if bool(menu.get(&"board")) else tt.call(&"button_rect", 0)
	await _mouse(menu.position + r.get_center() + Vector2(10, 0))
	await _shot("05_pause_menu_take", true)
	_game.call(&"close_menu")
	await _end_game()


func _title_hub() -> void:
	await _boot(true)
	await _wait(30)
	var title: Node2D = _game.get(&"title")
	var kd: GDScript = load("res://systems/skins/art/kit_desk.gd")
	var at := Vector2(kd.call(&"screen_at", title.get(&"frame"))) + Rect2(kd.call(&"plate_rect", 0)).get_center() + title.position
	await _mouse(at)
	await _shot("06_title_take", true)
	await _end_game()
	await _boot(true, true)
	await _wait(40)
	var hub: Node2D = _game.get(&"hub")
	await _mouse(hub.position + (hub.call(&"icon_rect", 1) as Rect2).get_center())
	await _shot("07_hub_take", true)
	await _mouse(hub.position + Vector2(300, 150))
	await _shot("08_hub_point", true)
	await _end_game()


# --- Trace ---------------------------------------------------------------------------------------

func _square(t: Object, c: Vector2, s: float, sides := 4, tail := false) -> void:
	var h := s / 2.0
	var corners: Array[Vector2] = [c + Vector2(-h, -h), c + Vector2(h, -h), c + Vector2(h, h), c + Vector2(-h, h), c + Vector2(-h, -h - 10.0)]
	if tail:
		t.call(&"lay_line", corners[0] + Vector2(-60, 40), corners[0] + Vector2(-20, -30))
		t.call(&"lay_line", corners[0] + Vector2(-20, -30), corners[0])
	for i in sides:
		t.call(&"lay_line", corners[i], corners[i + 1])


func _trace_shots(calm: bool) -> void:
	var settings: Dictionary = (load("res://core/save_game.gd") as GDScript).call(&"state").settings
	settings["reduce_flashing"] = calm
	await _play(["trace"])
	var t: Object = _game.card.call(&"module", "trace")
	var c0 := _me() + Vector2(-140, -20)
	await _foe(c0 - _me() + Vector2(10, 10))
	_square(t, c0, 150.0, 4, true)
	await _wait(55)   # past the current's run: the circuit steady
	var n := 13 if calm else 10
	await _shot("%d_loop_closed_lit_no_old_copper%s" % [n, "_reduce_flashing" if calm else ""])
	var c1 := c0 + Vector2(220, 0)
	_square(t, c1, 150.0, 3)
	await _wait(4)
	await _shot("%d_second_loop_drawn_beside%s" % [n + 1, "_reduce_flashing" if calm else ""])
	t.call(&"lay_line", c1 + Vector2(-75, 75), c1 + Vector2(-75, -85))   # the fourth side closes it
	await _wait(55)
	await _shot("%d_second_loop_closed%s" % [n + 2, "_reduce_flashing" if calm else ""])
	settings["reduce_flashing"] = false
	await _end_game()


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_gp = load("res://card/game_pointer.gd")
	var settings: Dictionary = (load("res://core/save_game.gd") as GDScript).call(&"state").settings
	settings["reduce_flashing"] = false
	_sheet()
	await _pointer_play()
	await _title_hub()
	await _trace_shots(false)
	await _trace_shots(true)
	quit(0)
