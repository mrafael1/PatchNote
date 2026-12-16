extends SceneTree
## M141: the gamepad in a real window (PadCursor; no pad needed: its test sticks stand in).
## Checks that the aim's own warps stay the pad's (the reticle keeps circling the player), that the
## selector steps the pause menu's lit button and A takes RESUME, that B leaves the title's SETTINGS
## menu, and the module rack's selector (R3) in a cleared room; saves the shots (the aim's with the
## game pointer pasted where the mouse is: the hardware cursor is not in a screenshot), plus the
## pad's controls card and tutorial hints. Prints PASS / FAIL per check.
##   godot --path . -s tools/card_pad_shots.gd -- [out dir, default res://.check/m141]

const HARD_QUIT := 120.0
var _dir := "res://.check/m141"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)
var _pad: Node
var _fails := 0


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[pad_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame
	await process_frame


func _check(ok: bool, what: String) -> void:
	print("[pad_shots] %s: %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _shot(name: String, with_pointer := true) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if not with_pointer:
		var bare := "%s/%s.png" % [_dir, name]
		print("[pad_shots] %s (%d) no pointer" % [bare, image.save_png(bare)])
		return
	var p: Node = _game.get(&"pointer")
	var k := int(_game.get(&"k"))
	var gp: GDScript = load("res://card/game_pointer.gd")
	var img: Image = gp.call(&"image_of", p.get(&"state"), int(p.get(&"arg")), k)
	img.convert(image.get_format())
	var at := Vector2i(root.get_mouse_position().round())
	image.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), at - (p.get(&"hotspot") as Vector2i))
	var path := "%s/%s.png" % [_dir, name]
	print("[pad_shots] %s (%d) pointer %s" % [path, image.save_png(path), p.get(&"state")])


func _art(name: String, buf: Object, scale := 3) -> void:
	var img: Image = (buf.get(&"img") as Image).duplicate()
	img.resize(img.get_width() * scale, img.get_height() * scale, Image.INTERPOLATE_NEAREST)
	var path := "%s/%s.png" % [_dir, name]
	print("[pad_shots] %s (%d)" % [path, img.save_png(path)])


## InputSetup's script (its statics; no autoload names here: they compile before the autoloads).
func _isu() -> GDScript:
	return load("res://core/input_setup.gd")


func _button(button: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = down
	Input.parse_input_event(e)


func _run() -> void:
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = 7
	script.next_stage_no = 1
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(40)
	root.get_node(^"RunState").set(&"invincible", true)
	_game.legend_show.manual = true
	root.grab_focus()
	await _wait(5)
	_pad = (load("res://card/pad_cursor.gd") as GDScript).new()
	_pad.set(&"game", _game)
	_pad.set(&"test_unfocused", true)   # the desktop's other windows may take the focus mid-run
	root.add_child(_pad)
	var pc: GDScript = load("res://card/pad_cursor.gd")
	print("[pad_shots] window focus %s" % root.has_focus())

	# 1. The right stick aims up-right: the pointer circles the player, its warps stay ours.
	_isu().pad_used = true   # a real pad's events set it; the test sticks send none
	_pad.set(&"test_right", Vector2(0.75, -0.75))
	await _wait(20)
	_pad.set(&"test_right", Vector2.ZERO)
	await _wait(20)
	var want: Vector2 = _game.call(&"world_to_screen", (_game.get(&"player") as Node2D).global_position) \
			+ Vector2(0.75, -0.75).normalized() * pc.AIM_R * int(_game.get(&"k"))
	var got := root.get_mouse_position()
	_check(bool(_pad.get(&"aiming")), "the stick still aims after its own warps (aiming)")
	_check(bool(_isu().pad_used), "our warps never handed the pointer to the mouse (pad_used kept)")
	_check(got.distance_to(want) < 4.0, "the pointer sits on the aim's circle (%s, want %s)" % [got, want])
	await _shot("1_aim_up_right")

	# 2. The pause menu: the selector. Down lights SETTINGS, up RESUME again, A takes it; no pointer.
	_game.call(&"open_menu")
	await _wait(5)
	var menu: Node2D = _game.get(&"menu")
	_pad.set(&"test_dir", Vector2i.DOWN)
	await _wait(2)
	_pad.set(&"test_dir", Vector2i.ZERO)
	await _wait(3)
	_check(String(_pad.call(&"mode")) == "menu", "the pause menu is the pad's MENU")
	_check(int(menu.get(&"sel")) == 1, "down lit SETTINGS (sel %d)" % int(menu.get(&"sel")))
	_check(bool(_pad.call(&"hides_pointer")), "the pointer hides over a menu")
	await _shot("2_menu_selector", false)
	_pad.set(&"test_dir", Vector2i.UP)
	await _wait(2)
	_pad.set(&"test_dir", Vector2i.ZERO)
	await _wait(3)
	_button(JOY_BUTTON_A, true)
	await _wait(3)
	_button(JOY_BUTTON_A, false)
	await _wait(5)
	_check(not is_instance_valid(_game.get(&"menu")), "A took RESUME: the menu closed")

	# 2b. The title's SETTINGS menu (VIDEO & SOUND, CONTROLS, BACK).
	_game.call(&"open_setmenu")
	await _wait(5)
	await _shot("3_settings_menu", false)
	_button(JOY_BUTTON_B, true)
	await _wait(3)
	_button(JOY_BUTTON_B, false)
	await _wait(5)
	_check(not is_instance_valid(_game.get(&"setmenu")), "B went back from the settings menu")

	# 2c. The rack's selector in a cleared room: R3, then A lifts the lit chip and down carries it.
	for e in root.get_tree().get_nodes_in_group(&"enemy"):
		e.queue_free()
	await _wait(10)
	(_game.get(&"tower") as Node).set(&"time_shift", int((_game.get(&"tower") as Node).get(&"time_shift")) + 5000)
	await _wait(4)
	if bool(_game.call(&"can_swap_units")):
		_button(JOY_BUTTON_RIGHT_STICK, true)
		await _wait(2)
		_button(JOY_BUTTON_RIGHT_STICK, false)
		await _wait(4)
		_check(String(_pad.call(&"mode")) == "rack", "R3: the rack's selector")
		await _shot("3b_rack_lit", false)
		_pad.call(&"rack_confirm")
		_pad.call(&"rack_move", 1)
		await _wait(6)
		await _shot("3c_rack_carry", false)
		_pad.call(&"rack_back")
		_pad.call(&"rack_back")
		await _wait(3)
	else:
		print("[pad_shots] the room did not clear: no rack shots")

	# 2d. M141.1: a pad plugged in: the toast drops in at the top of the frame.
	_pad.call(&"_on_joy", 0, true)
	await _wait(20)
	_check(bool((_pad.get(&"toast") as Node).call(&"on")), "the connect toast is up")
	await _shot("3d_toast_connected", false)
	_pad.call(&"_on_joy", 0, false)
	await _wait(20)
	await _shot("3e_toast_disconnected", false)

	# 2e. M141.1: SYSOP's desktop: the right stick moves a pointer, the d-pad snaps it onto an icon.
	# (with no real pad plugged in Godot drops the parsed A / B: close what 2 and 2b left open)
	if is_instance_valid(_game.get(&"menu")):
		_game.call(&"close_menu")
	if is_instance_valid(_game.get(&"setmenu")):
		_game.call(&"close_setmenu")
	await _wait(3)
	_game.call(&"open_title")
	await _wait(5)
	(_game.get(&"title") as Node).set(&"zoomed", true)
	_game.call(&"open_hub", false, true)
	await _wait(10)
	var hub: Node = _game.get(&"hub")
	if bool(hub.call(&"intro_on")):
		hub.call(&"finish_intro")
		await _wait(5)
	_isu().pad_used = true
	_check(bool(_game.call(&"hub_desk")), "the desktop takes a pointer")
	_pad.set(&"test_right", Vector2(0.6, 0.35))
	await _wait(25)
	_pad.set(&"test_right", Vector2.ZERO)
	await _wait(5)
	_check(bool(_pad.get(&"os_cursor")) and not bool(_pad.call(&"hides_pointer")), "the stick's pointer shows")
	await _shot("3f_desk_pointer")
	_pad.set(&"test_dir", Vector2i.RIGHT)
	await _wait(2)
	_pad.set(&"test_dir", Vector2i.ZERO)
	await _wait(6)
	var on_icon: Vector2 = _game.call(&"hub_to_screen", (hub.call(&"icon_rect", int(hub.get(&"sel"))) as Rect2).get_center())
	_check(root.get_mouse_position().distance_to(on_icon) < 3.0, "the d-pad snapped the pointer onto the lit icon")
	await _shot("3g_desk_snap")
	_game.call(&"close_hub")
	await _wait(5)

	# 3. The pad's labels and the CONTROLLER page (no pad, an Xbox pad, a Switch pad on AUTO).
	var cc: GDScript = load("res://card/controls_card.gd")
	var tut: GDScript = load("res://card/card_tutorial.gd")
	var isu := _isu()
	isu.pad_used = true
	print("[pad_shots] pads really connected: %s" % [Input.get_connected_joypads().map(func(d: int) -> String: return Input.get_joy_name(d))])
	cc.set(&"test_pad", ["", ""])   # none, whatever is plugged in
	_art("4_controller_connect", cc.call(&"art", 1, 0))
	cc.set(&"test_pad", ["Xbox Wireless Controller", "xbox"])
	isu.pad_kind = &"xbox"
	isu.call(&"apply_pad")
	_art("5_controller_xbox", cc.call(&"art", 1, 1))
	isu.pad_kind = &"switch"
	isu.call(&"apply_pad")
	cc.set(&"test_pad", ["Nintendo Switch Pro Controller", "switch"])
	_art("6_controller_switch", cc.call(&"art", 1, 0))
	_art("7_tut_skip_switch", tut.call(&"hint_art", 6, true), 4)
	isu.pad_kind = &"xbox"
	isu.call(&"apply_pad")
	# M146: 8_tut_next_xbox went with the tutorial's NEXT stops.
	_art("9_keyboard_page", cc.call(&"art", 0, 0))
	cc.set(&"test_pad", [])
	isu.pad_used = false

	print("[pad_shots] %s (%d failed)" % ["ALL PASS" if _fails == 0 else "FAILED", _fails])
	_pad.queue_free()
	_game.queue_free()
	await _wait(4)
	quit(0 if _fails == 0 else 1)
