extends SceneTree
## Mobile Port Phase 2: windowed captures of the finger paths (Mobile.force on) in a 20:9 window, for
## the builder to look at.
##
##   godot --path . -s tools/card_mobile_p2_shots.gd -- [out_dir] [--size=WxH] [--only=a,b]
##
## Default 1600 x 720 (k = 2, as a 2400 x 1080 phone at k = 3). Shots:
## 1_drawer_tap (the drawer out, bay 1's chip tapped: its lit corners, its info plate), 1b_drawer_drag
## (a chip held and dragged over bay 2: the drop target lit, the chip over the finger),
## 1c_drawer_swapped (after a tap-tap swap); 2_title, 2b_hub; 3_rewire (the armory's overlay, a chip
## sent to its socket by a tap), 3b_shop (the Shop's dialogue), 3c_links (the chart, its BACK plate),
## 3d_strategy (STRATEGY MODE, your turn); 4_settings (no window rows), 4b_controls (the TOUCH page),
## 5_feedback, 6_end (the run's end card); 7_reticle (CURSOR + PORT FORWARDING: the far reticle, a
## port placed at it). Never opens the save (a tool run: CardProfile is off). A hard timer quits.

const HARD_QUIT := 240.0
var _dir := "res://.check/mobile_p2"
var _only: Array = []
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)
var _size := Vector2i(1600, 720)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[mobile_p2] hard quit")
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
	print("[mobile_p2] %s (%d) %dx%d k %d" % [path, image.save_png(path), image.get_width(), image.get_height(), _game.k])


func _want(name: String) -> bool:
	return _only.is_empty() or name in _only


func _free_game() -> void:
	if is_instance_valid(_game):
		if _game.touch != null:
			_game.touch.release_all()
		root.get_node("RunState").clear_pauses()
		_game.queue_free()
		await _wait(3)
	paused = false


func _boot(room: String, modules: Array, title := false) -> void:
	await _free_game()
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = 7
	script.next_room = room
	script.next_stage_no = 1
	script.force_title = title
	script.title_shown = false
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(10)
	root.get_node("RunState").invincible = true
	if title:
		return
	for id: String in modules:
		_game.card.slot_in(id)
	for i in 400:
		if not _game.tower.busy():
			break
		await physics_frame
	await _wait(120)   # the install plates play out


func _mouse(at: Vector2, down: bool) -> InputEventMouseButton:
	var c := InputEventMouseButton.new()
	c.button_index = MOUSE_BUTTON_LEFT
	c.pressed = down
	c.position = at
	c.global_position = at
	return c


func _move(at: Vector2) -> InputEventMouseMotion:
	var m := InputEventMouseMotion.new()
	m.position = at
	m.global_position = at
	return m


func _press(at: Vector2, down: bool) -> void:
	_game.touch.call(&"touch", 0, at, down)
	_game._unhandled_input(_mouse(at, down))


func _tap(at: Vector2) -> void:
	_press(at, true)
	_press(at, false)


func _on_drawer(p: Vector2) -> Vector2:
	return _game.frame_rect().position + ((_game.tower as Node2D).position + p * float(_game.mobile.call(&"drawer_scale"))) * _game.k


func _on_frame(p: Vector2) -> Vector2:
	return _game.frame_rect().position + p * _game.k


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--size="):
			var parts := a.trim_prefix("--size=").split("x")
			_size = Vector2i(int(parts[0]), int(parts[1]))
		elif a.begins_with("--only="):
			_only = Array(a.trim_prefix("--only=").split(","))
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	load("res://core/mobile.gd").force = 1
	DisplayServer.window_set_size(_size)
	for i in 6:
		await process_frame
	var tower: GDScript = load("res://card/tower.gd")

	if _want("1_drawer_tap") or _want("1b_drawer_drag") or _want("1c_drawer_swapped"):
		await _boot("", ["parry", "flask", "crates", "booster"])
		_game.mobile.call(&"set_open", true)
		await _wait(25)
		_tap(_on_drawer((tower.chip_rect(1) as Rect2).get_center()))
		await _wait(30)
		print("[mobile_p2] tap: tap_sel %d touch_sel %d plate %s ids %s" % [_game.tap_sel, _game.tower.touch_sel, is_instance_valid(_game.hover_fx), _game.card.ids()])
		if _want("1_drawer_tap"):
			await _shot("1_drawer_tap")
		_tap(_on_drawer((tower.chip_rect(1) as Rect2).get_center()))   # put down
		var a := _on_drawer((tower.chip_rect(0) as Rect2).get_center())
		var b := _on_drawer((tower.chip_rect(1) as Rect2).get_center() + Vector2(4, 3))
		_press(a, true)
		_game.touch.call(&"drag", 0, b)
		_game._unhandled_input(_move(b))
		await _wait(6)
		print("[mobile_p2] drag: held %s touch_sel %d" % [_game.held, _game.tower.touch_sel])
		if _want("1b_drawer_drag"):
			await _shot("1b_drawer_drag")
		_game.cancel_held()
		_game.touch.call(&"touch", 0, b, false)
		await _wait(4)
		_tap(_on_drawer((tower.chip_rect(0) as Rect2).get_center()))
		_tap(_on_drawer((_game.tower.widget_rect(3) as Rect2).get_center()))
		await _wait(150)
		print("[mobile_p2] swapped: swaps %d ids %s" % [_game.swaps, _game.card.ids()])
		if _want("1c_drawer_swapped"):
			await _shot("1c_drawer_swapped")

	if _want("2_title") or _want("2b_hub"):
		await _boot("", [], true)
		await _wait(60)
		if _want("2_title"):
			await _shot("2_title")
		# A tap on PLAY (the title's first plate), then the hub lands.
		var play: Rect2 = Rect2(load("res://systems/skins/art/kit_desk.gd").plate_rect(0))
		var s: Vector2 = Vector2(load("res://systems/skins/art/kit_desk.gd").screen_at(_game.title.frame))
		_game._unhandled_input(_mouse(_on_frame((_game.title as Node2D).position + s + play.get_center()), true))
		for i in 400:
			if is_instance_valid(_game.hub) and _game.hub.live and not _game.hub.call(&"intro_on"):
				break
			if is_instance_valid(_game.hub) and _game.hub.live and _game.hub.call(&"intro_on"):
				_game._unhandled_input(_mouse(_on_frame(Vector2(300, 150)), true))   # a tap skips the intro
			await physics_frame
		await _wait(40)
		print("[mobile_p2] hub: %s live %s" % [is_instance_valid(_game.hub), _game.hub.live if is_instance_valid(_game.hub) else false])
		if _want("2b_hub"):
			await _shot("2b_hub")

	if _want("3_rewire"):
		await _boot("terminal", ["parry", "flask", "crates"])
		print("[mobile_p2] rewire: open %s" % [_game.terminal.call(&"open_rewire")])
		await _wait(20)
		_game.mobile.call(&"set_open", true)
		await _wait(20)
		_tap(_on_drawer((tower.chip_rect(1) as Rect2).get_center()))
		await _wait(30)
		print("[mobile_p2] rewire: loaded %s drawer %s" % [_game.terminal.loaded, _game.mobile.open])
		await _shot("3_rewire")
		_game.terminal.call(&"close_rewire")

	if _want("3b_shop"):
		await _boot("", [])
		_game.card.slot_in("shop", 0, 1)
		_game.card.slot_in("gold", 1, 1)
		var shop: Object = _game.card.module("shop")
		_game.enter_room(int(shop.call(&"room_index")), "s")
		_game.bits = 120
		await _wait(150)
		var foot: Vector2 = Vector2(shop.call(&"tail_foot"))
		_game.player.global_position = (foot + Vector2(0, 18)) * 3.0
		await _wait(30)
		print("[mobile_p2] shop: E word '%s'" % [_game.touch.call(&"interact_word")])
		await _shot("3b_shop_room")
		print("[mobile_p2] shop: stalls %s panel %s" % [is_instance_valid(shop.get(&"stalls")), shop.call(&"open_panel")])
		await _wait(20)
		await _shot("3b_shop")
		if is_instance_valid(shop.get(&"panel")):
			shop.get(&"panel").call(&"close")
		await _wait(4)

	if _want("3c_links"):
		await _boot("", ["parry", "flask"])
		_game.call(&"open_menu")   # no LINKS button: the pause menu's LINKS / CODEX entry
		await _wait(10)
		await _shot("3c_pause_menu")
		_game.call(&"_on_menu", "links")
		await _wait(20)
		print("[mobile_p2] links: %s" % [is_instance_valid(_game.links_chart)])
		if is_instance_valid(_game.links_chart):
			_game.links_chart.call(&"set_page", 1)
		await _wait(6)
		await _shot("3c_links")
		if is_instance_valid(_game.links_chart):
			_game.links_chart.call(&"set_section", 1)
		await _wait(10)
		await _shot("3c_codex")
		_game.call(&"close_links")

	if _want("3d_strategy"):
		await _boot("", [])
		_game.legends_shown["STRATEGY MODE"] = true
		var ids := ["slow_motion", "anticipation", "path"]
		for i in 3:
			_game.card.slot_in(ids[i], i)
		await _wait(170)
		if _game.legend_show != null:
			_game.legend_show.call(&"clear")
		_game.room().cleared = false
		var foes: GDScript = load("res://card/card_foes.gd")
		var me: Vector2 = _game.player.global_position
		for f: Array in [["beetle", Vector2(330, -80)], ["spy", Vector2(-60, -260)]]:
			var e: Node = foes.call(&"spawn", String(f[0]), me + Vector2(f[1]))
		for i in 300:
			if _game.strategy != null and _game.strategy.call(&"your_turn"):
				break
			await physics_frame
		await _wait(10)
		print("[mobile_p2] strategy: your turn %s hit(aim) '%s'" % [_game.strategy != null and _game.strategy.call(&"your_turn"), _game.touch.call(&"hit", _game.touch.call(&"aim_rest"))])
		await _shot("3d_strategy")

	if _want("8_swap"):
		var full: Array = ["parry", "flask", "crates", "booster", "timer", "gold", "magnet"]
		await _boot("", full.slice(0, int(load("res://systems/skins/art/kit_tower.gd").units)))
		print("[mobile_p2] swap: full %s size %d" % [_game.card.full(), _game.card.size()])
		_game.call(&"_show_offer", _game.offers.call(&"debug_next", _game.card))
		await _wait(6)
		_game.player.global_position = _game.offer_spot + Vector2(-40, 20)
		await _wait(20)
		print("[mobile_p2] swap: take %s mode %s" % [_game.take_offer(), _game.panels.mode])
		await _wait(10)
		_game._unhandled_input(_mouse(_on_drawer((tower.chip_rect(1) as Rect2).get_center()), true))
		await _wait(10)
		print("[mobile_p2] swap: sel %d slide %.1f" % [_game.panels.sel, _game.mobile.slide])
		await _shot("8_swap")
		_game._unhandled_input(_mouse(_on_frame(Vector2(_game.room_at) + Vector2(300, 150)), true))   # a tap on the room: off
		await _wait(10)
		print("[mobile_p2] swap: after a room tap mode '%s' slide %.1f" % [_game.panels.mode, _game.mobile.slide])

	if _want("10_pickup"):
		await _boot("", ["parry"])
		_game.drop_at("flask", _game.here(), 0, _game.player.global_position + Vector2(30, 0))
		(_game.dropped.back() as Dictionary)["lock"] = 0
		await _wait(6)
		print("[mobile_p2] pickup: took %s drawer %s" % [_game.take_drop(_game.drop_near()), _game.mobile.open])
		await _wait(24)
		await _shot("10_pickup")
		await _wait(90)
		await _shot("10b_pickup_done")

	if _want("9_tutorial"):
		var cg: GDScript = load("res://card/card_game.gd")
		cg.next_tutorial = true
		await _boot("", [])
		cg.next_tutorial = false
		await _wait(90)
		_game.tutorial.call(&"_say_now", _game.tutorial.call(&"walk_line"))
		await _wait(40)
		print("[mobile_p2] tutorial: skip %s line '%s' controls %s" % [_game.tutorial.can_skip, _game.tutorial.banner_line, is_instance_valid(_game.controls)])
		await _shot("9_tutorial")

	if _want("4_settings") or _want("4b_controls") or _want("5_feedback"):
		await _boot("", ["parry"])
		_game.open_menu()
		await _wait(6)
		_game.open_settings()
		await _wait(10)
		if _want("4_settings"):
			await _shot("4_settings")
		_game.settings.call(&"close")
		await _wait(6)
		_game.open_controls()
		await _wait(10)
		if _want("4b_controls"):
			await _shot("4b_controls")
		_game.controls.call(&"close")
		await _wait(6)
		_game.open_feedback()
		await _wait(6)
		var fb: Node2D = _game.feedback
		var note: Rect2 = fb.get_script().call(&"option_rect", 6, 0)
		_game._unhandled_input(_mouse(_on_frame(fb.position + note.get_center()), true))
		for ch: int in [78, 73, 67, 69]:
			var key := InputEventKey.new()
			key.pressed = true
			key.unicode = ch
			_game._unhandled_input(key)
		await _wait(6)
		print("[mobile_p2] feedback: row %d kb_on %s note '%s'" % [fb.row, fb.kb_on, fb.note])
		if _want("5_feedback"):
			await _shot("5_feedback")

	if _want("6_end"):
		await _boot("", ["parry", "flask"])
		_game.rooms_cleared = 7
		_game.kills = 41
		_game._finish(&"crashed")
		await _wait(400)
		print("[mobile_p2] end: card %s finished %s" % [is_instance_valid(_game.end_card), _game.end_card.call(&"finished") if is_instance_valid(_game.end_card) else false])
		await _shot("6_end")

	if _want("7_reticle"):
		await _boot("", ["cursor", "port_forwarding"])
		_game.player.global_position = load("res://card/stage_room.gd").middle() + Vector2(-150, 60)
		var t: Node = _game.touch
		var a: Vector2 = t.call(&"aim_rest")
		t.call(&"touch", 1, a, true)
		t.call(&"drag", 1, a + Vector2(0.9, -0.42).normalized() * 0.34 * float(t.get(&"STICK_R")) * int(t.call(&"u")))
		await _wait(6)
		var port: Object = _game.card.module("port_forwarding")
		port.set(&"pressed", true)
		await _wait(4)
		t.call(&"drag", 1, a + Vector2(0.9, -0.42).normalized() * 0.95 * float(t.get(&"STICK_R")) * int(t.call(&"u")))
		await _wait(20)
		print("[mobile_p2] reticle: %s player %s ports %s cursor at %s" % [t.call(&"reticle_world"), _game.player.global_position, port.get(&"ports"), _game.card.module("cursor").get(&"at")])
		await _shot("7_reticle")

	await _free_game()
	load("res://core/mobile.gd").force = -1
	quit()
