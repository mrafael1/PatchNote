extends GutTest
## M141 (owner 2026-12-15: "add controller support"; then "a clean button selector (ex: title menu)"):
## the gamepad is a selector (PadCursor): over a menu the d-pad / left stick are the arrow keys, A is
## Enter and B is Esc, the pointer hides; R3 in a cleared room opens the module rack's selector; the
## right stick aims and the pointer circles the player in play; the title's SETTINGS opens a menu of
## VIDEO & SOUND, CONTROLS and BACK; the Shop's and the training ground's dialogues and the end screen read
## the pad themselves; the pad's A takes (interact), the d-pad and L3 are the module keys; the controls
## card and the tutorial's hints show the pad's buttons once the pad was used, in an Xbox pad's names or a
## Switch pad's (owner: "xbox controller & switch one").
## Every test fails on the M140 tree (no PadCursor, no pad events on `interact` or the module keys, no
## HumanInput.pad_warps, no world_to_screen, no pad rows, no PAD hints).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m141_check/runs.jsonl"

var game: CardGame
var pad: PadCursor


func before_each() -> void:
	SaveGame.go_inert()
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	_reset_pad()


func _reset_pad() -> void:
	InputSetup.pad_used = false
	InputSetup.pad_kind = InputSetup.PAD_XBOX
	ControlsCard.test_pad = []
	for key: String in ["pad_layout", "pad_dead"]:
		Settings.set_value(key, (Settings.SPEC[key] as Array)[1])
	InputSetup.apply_pad()


func after_each() -> void:
	if is_instance_valid(pad):
		pad.free()
	pad = null
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	_reset_pad()
	HumanInput.pad_warps = false
	HumanInput.pad_pointer = false
	HumanInput.pad_hold = false
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	Telemetry.log_path = Telemetry.DEFAULT_PATH


func _boot() -> void:
	CardGame.next_stage_no = 1
	CardGame.next_seed = 7
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true
	game.legend_show.manual = true
	pad = PadCursor.new()
	pad.game = game
	get_tree().root.add_child(pad)   # last under the root, as CardGame puts it in a real run
	await wait_physics_frames(1)


func _has_pad(action: StringName, button: JoyButton) -> bool:
	for e in InputMap.action_get_events(action):
		var b := e as InputEventJoypadButton
		if b != null and b.button_index == button:
			return true
	return false


func _button(button: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = down
	Input.parse_input_event(e)


func test_the_pad_takes_and_presses_the_module_keys() -> void:
	await _boot()
	assert_true(_has_pad(&"interact", JOY_BUTTON_A), "A takes and uses")
	for i in CardGame.MODULE_KEYS.size():
		assert_true(_has_pad(StringName(CardGame.MODULE_ACTION % i), CardGame.MODULE_PADS[i]), "module key %d on the pad" % i)


func test_a_stick_steps_the_selector_the_way_it_leans_most() -> void:
	assert_eq(PadCursor.stick(0.1, -0.1), Vector2.ZERO, "rest")
	assert_almost_eq(PadCursor.stick(1.0, 0.0).x, 1.0, 0.001, "full tilt")
	assert_eq(PadCursor.lean(Vector2(0.3, 0.2)), Vector2i.ZERO, "a light tilt steps nothing")
	assert_eq(PadCursor.lean(Vector2(0.9, -0.4)), Vector2i.RIGHT)
	assert_eq(PadCursor.lean(Vector2(-0.3, 0.8)), Vector2i.DOWN)


func test_world_to_screen_undoes_screen_to_world() -> void:
	await _boot()
	var w := Vector2(123.0, 456.0)
	assert_almost_eq(game.screen_to_world(game.world_to_screen(w)).distance_to(w), 0.0, 0.01)


func test_the_mode_follows_what_is_up() -> void:
	await _boot()
	assert_eq(pad.mode(), PadCursor.PLAY, "a room")
	game.open_menu()
	await wait_physics_frames(1)
	assert_eq(pad.mode(), PadCursor.MENU, "the pause menu")
	game.close_menu()
	await wait_physics_frames(1)
	game.ended = &"crashed"
	assert_eq(pad.mode(), PadCursor.NATIVE, "the end screen reads A and B itself")
	game.ended = &""


func test_quantizes_hold_is_play_not_a_menu() -> void:
	await _boot()
	RunState.set_pause(CardQuantize.PAUSE, true)
	assert_false(game.pointer.menu_up(), "QUANTIZE's hold between beats is no menu")
	assert_eq(pad.mode(), PadCursor.PLAY, "the right stick still aims")
	pad.test_right = Vector2(1, 0)
	await wait_process_frames(2)
	InputSetup.pad_used = true
	assert_true(pad.aiming and not pad.hides_pointer(), "the aim reticle shows")
	game.open_menu()
	assert_true(game.pointer.menu_up(), "a real menu over it still is one")
	game.close_menu()
	RunState.set_pause(CardQuantize.PAUSE, false)


func test_over_a_menu_the_pad_is_the_arrows_enter_and_esc() -> void:
	await _boot()
	game.open_menu()
	await wait_physics_frames(1)
	assert_eq(game.menu.sel, 0, "RESUME lit")
	pad.test_dir = Vector2i.DOWN
	await wait_process_frames(2)
	pad.test_dir = Vector2i.ZERO
	await wait_process_frames(2)
	assert_eq(game.menu.sel, 1, "down: the next button (SETTINGS)")
	assert_eq(pad.keys_sent, [KEY_DOWN] as Array[Key], "one step, no repeat yet")
	InputSetup.pad_used = true
	assert_true(pad.hides_pointer(), "the lit button shows the choice: no pointer")
	_button(JOY_BUTTON_A, true)
	await wait_physics_frames(2)
	_button(JOY_BUTTON_A, false)
	await wait_physics_frames(2)
	assert_eq(pad.clicks, 0, "no click")
	assert_false(Input.is_action_pressed(&"interact"), "and not the interact key")
	assert_true(is_instance_valid(game.settings), "A is Enter: SETTINGS opens")
	_button(JOY_BUTTON_B, true)
	await wait_physics_frames(2)
	_button(JOY_BUTTON_B, false)
	await wait_physics_frames(2)
	assert_false(is_instance_valid(game.settings), "B is Esc: it closes")


func test_a_held_direction_repeats() -> void:
	await _boot()
	game.open_menu()
	await wait_physics_frames(1)
	pad.test_dir = Vector2i.DOWN
	# The menu pauses the tree, so GUT's timers stand still: wait on the real clock, frame by frame.
	var until := Time.get_ticks_msec() + int((PadCursor.REPEAT_FIRST + PadCursor.REPEAT_EVERY * 2.5) * 1000.0)
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
	pad.test_dir = Vector2i.ZERO
	assert_gte(pad.keys_sent.size(), 3, "held: it walks on (%d steps)" % pad.keys_sent.size())


func test_the_titles_settings_opens_video_and_controls() -> void:
	await _boot()
	game.open_setmenu()
	await wait_physics_frames(1)
	assert_eq(game.setmenu.ids, CardTitle.SETTINGS_IDS)
	assert_eq(CardTitle.caption(CardTitle.VIDEO, 0), "VIDEO & SOUND")
	game._on_setmenu(CardTitle.VIDEO)
	assert_true(is_instance_valid(game.settings), "VIDEO & SOUND: the SETTINGS board")
	game.close_settings()
	game._on_setmenu(CardTitle.CONTROLS)
	assert_true(is_instance_valid(game.controls), "CONTROLS: the controls card")
	game.close_controls()
	assert_true(is_instance_valid(game.setmenu), "back on the settings menu")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	game.setmenu.handle(esc)
	await wait_physics_frames(1)
	assert_false(is_instance_valid(game.setmenu), "Esc: BACK")


func test_a_in_a_room_is_the_interact_key() -> void:
	await _boot()
	_button(JOY_BUTTON_A, true)
	await wait_physics_frames(2)
	assert_eq(pad.clicks, 0, "no click")
	assert_true(Input.is_action_pressed(&"interact"), "interact")
	_button(JOY_BUTTON_A, false)
	await wait_physics_frames(1)


func _kill_all() -> void:
	for round_n in 3:
		for e in get_tree().get_nodes_in_group(&"enemy"):
			var h := Component.find(e, Health) as Health
			if h != null and not h.dead and not e.is_queued_for_deletion():
				h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))
		await wait_physics_frames(4)
	game.tower.time_shift += 5000
	await wait_process_frames(3)
	await wait_physics_frames(2)


func test_r3_opens_the_rack_selector_and_it_swaps_two_modules() -> void:
	await _boot()
	assert_true(game.card.slot_in("bank", 0, 0) and game.card.slot_in("magnet", 1, 0))
	await _kill_all()
	assert_true(game.can_swap_units(), "a cleared room")
	_button(JOY_BUTTON_RIGHT_STICK, true)
	await wait_physics_frames(2)
	_button(JOY_BUTTON_RIGHT_STICK, false)
	assert_eq(pad.mode(), PadCursor.RACK, "R3: the rack's selector")
	assert_eq(game.tower.pad_sel, 0, "on the first module")
	assert_true(HumanInput.pad_hold, "the body stands still")
	pad.rack_confirm()
	assert_false(game.held.is_empty(), "A lifts the chip")
	pad.rack_move(1)
	assert_eq(game.tower.pad_sel, 1)
	pad.rack_confirm()
	assert_true(game.held.is_empty(), "A drops it")
	assert_eq(game.card.at(0).id, "magnet", "the two traded places")
	assert_eq(game.card.at(1).id, "bank")
	pad.rack_back()
	assert_eq(pad.mode(), PadCursor.PLAY, "B: the rack closes")
	assert_eq(game.tower.pad_sel, -1)
	assert_false(HumanInput.pad_hold)


func test_r3_in_a_fight_opens_nothing() -> void:
	await _boot()
	if game.can_swap_units():
		pass_test("this room has no enemy")
		return
	assert_false(pad.rack_enter(), "a fight: the modules stay put")


func test_the_right_stick_aims_and_our_warps_keep_it() -> void:
	await _boot()
	pad.test_right = Vector2(0, -1)
	await wait_frames(2)
	assert_true(pad.aiming)
	assert_eq(pad.aim, Vector2.UP)
	assert_true(HumanInput.pad_warps, "the pointer circles the player: its moves are ours")
	var input := HumanInput.new()
	add_child_autofree(input)
	input.set(&"_stick_aim_active", true)
	var m := InputEventMouseMotion.new()
	m.relative = Vector2(3, 0)
	input._input(m)
	assert_true(bool(input.get(&"_stick_aim_active")), "a warp does not hand the aim to the mouse")
	HumanInput.pad_warps = false
	input._input(m)
	assert_false(bool(input.get(&"_stick_aim_active")), "the mouse does")


func test_the_controls_card_and_the_tutorial_show_the_pad() -> void:
	assert_true(ControlsCard.text().contains("KEYBOARD"), "keys and mouse: the KEYBOARD page")
	InputSetup.pad_used = true
	assert_true(ControlsCard.text().contains("CONTROLLER"), "the pad played: it opens on CONTROLLER")
	assert_true(CardTutorial.hint_art(5, true).w > 0)
	assert_ne(CardTutorial.hint_art(5, true).w, CardTutorial.hint_art(5, false).w, "HOLD Y, not HOLD ENTER")
	assert_false(CardTutorial.blood_line().contains("CLICK"), "M146: the pad shoots with its trigger")
	assert_true(CardTutorial.blood_line().contains("RT"))


func test_a_switch_pad_shows_its_own_names() -> void:
	assert_eq(InputSetup.kind_of("Xbox Series Controller"), InputSetup.PAD_XBOX)
	assert_eq(InputSetup.kind_of("Nintendo Switch Pro Controller"), InputSetup.PAD_SWITCH)
	assert_eq(InputSetup.kind_of("Joy-Con (L/R)"), InputSetup.PAD_SWITCH)
	assert_eq(InputSetup.kind_of(""), InputSetup.PAD_XBOX, "an unknown pad reads as Xbox")
	InputSetup.pad_kind = InputSetup.PAD_SWITCH
	assert_eq(InputSetup.button_name(JOY_BUTTON_A), "B", "the bottom button is B on a Switch pad")
	assert_eq(InputSetup.axis_name(JOY_AXIS_TRIGGER_RIGHT), "ZR")
	assert_eq(InputSetup.pad_name("MENU"), "+")
	assert_eq(InputSetup.pad_name("D-PAD"), "D-PAD", "no name of its own: as is")
	assert_eq(CardTutorial.PAD_HINT % InputSetup.pad_name("Y"), "HOLD X: SKIP TUTORIAL")


func test_the_prompts_show_the_pad_while_it_is_played() -> void:
	await _boot()
	assert_eq(InputSetup.cap(&"interact", "?"), "E", "keys and mouse: E")
	assert_eq(InputSetup.expand_caps("{key:interact} TO TAKE"), "E TO TAKE")
	InputSetup.pad_used = true
	assert_eq(InputSetup.cap(&"interact", "?"), "A", "the pad: A")
	assert_eq(InputSetup.expand_caps("{key:interact} TO TAKE"), "A TO TAKE")
	assert_eq(InputSetup.cap(&"reload", "?"), "B")
	assert_eq(InputSetup.cap(&"shoot", "?"), "RT")
	InputSetup.pad_kind = InputSetup.PAD_SWITCH
	InputSetup.apply_pad()   # AUTO: a Switch pad takes with its right button, labelled A
	assert_eq(InputSetup.cap(&"interact", "?"), "A", "a Switch pad: its A")
	assert_eq(InputSetup.cap(&"shoot", "?"), "ZR")
	await wait_physics_frames(2)
	assert_eq(KitCard.use_key, "A", "the offers' cap follows")
	InputSetup.pad_used = false
	await wait_physics_frames(2)
	assert_eq(KitCard.use_key, "E", "the mouse again: E")


func test_the_button_layout_swaps_a_and_b() -> void:
	await _boot()
	assert_false(InputSetup.pad_swapped)
	assert_true(_has_pad(&"interact", JOY_BUTTON_A))
	Settings.set_value("pad_layout", 2)   # NINTENDO
	InputSetup.apply_pad()
	assert_true(InputSetup.pad_swapped)
	assert_true(_has_pad(&"interact", JOY_BUTTON_B), "the right button takes")
	assert_true(_has_pad(&"reload", JOY_BUTTON_A), "the bottom one reloads")
	assert_true(_has_pad(&"ui_accept", JOY_BUTTON_B) and _has_pad(&"ui_cancel", JOY_BUTTON_A), "the menus' too")
	assert_eq(InputSetup.confirm_button(), JOY_BUTTON_B)
	game.open_menu()
	await wait_physics_frames(1)
	pad.keys_sent.clear()
	_button(JOY_BUTTON_B, true)
	await wait_physics_frames(2)
	assert_eq(pad.keys_sent, [KEY_ENTER] as Array[Key], "the right button confirms")
	_button(JOY_BUTTON_B, false)
	await wait_physics_frames(2)
	Settings.set_value("pad_layout", 1)   # XBOX
	InputSetup.apply_pad()
	InputSetup.apply_pad()
	assert_true(_has_pad(&"interact", JOY_BUTTON_A), "back, and only once")
	InputSetup.pad_kind = InputSetup.PAD_SWITCH
	InputSetup.apply_pad()
	assert_false(InputSetup.pad_swapped, "XBOX keeps a Switch pad by place")
	Settings.set_value("pad_layout", 0)
	InputSetup.apply_pad()
	assert_true(InputSetup.pad_swapped, "AUTO swaps for a Switch pad")


func test_the_dead_zone_setting_reaches_the_sticks() -> void:
	Settings.set_value("pad_dead", 2)
	InputSetup.apply_pad()
	assert_eq(PadCursor.stick(0.25, 0.0), Vector2.ZERO, "HIGH: a light tilt is at rest")
	assert_almost_eq(InputMap.action_get_deadzone(&"move_left"), 0.3, 0.001, "the move actions too")


func test_the_controller_page_connects_and_sets() -> void:
	var none := ControlsCard.text(ControlsCard.CONTROLLER)
	assert_true(none.contains("CONNECT A CONTROLLER"), "no pad: the connect screen")
	assert_eq(ControlsCard.art(ControlsCard.CONTROLLER).img.get_size(), Vector2i(ControlsCard.W + 3, ControlsCard.H + 12))
	ControlsCard.test_pad = ["Nintendo Switch Pro Controller", "switch"]
	var sw := ControlsCard.text(ControlsCard.CONTROLLER)
	assert_true(sw.contains("SWITCH CONTROLLER CONNECTED"), sw)
	assert_true(sw.contains("BUTTON LAYOUT AUTO") and sw.contains("STICK DEAD ZONE NORMAL"), sw)
	assert_gt(ControlsCard.art(ControlsCard.CONTROLLER).count(), 1000)
	assert_lt(ControlsCard.pad_right(), ControlsCard.W - ControlsCard.GX - 4, "both columns fit")
	assert_lte(ControlsCard.H + 12, StageRoom.art_size().y, "the card fits in the room")
	var card := ControlsCard.new()
	add_child_autofree(card)
	card.page = ControlsCard.CONTROLLER
	var tab := InputEventKey.new()
	tab.physical_keycode = KEY_TAB
	tab.pressed = true
	card.handle(tab)
	assert_eq(card.page, ControlsCard.KEYBOARD, "TAB turns the page")
	card.handle(tab)
	var right := InputEventJoypadButton.new()
	right.button_index = JOY_BUTTON_DPAD_RIGHT
	right.pressed = true
	card.handle(right)
	assert_eq(int(Settings.get_value("pad_layout")), 1, "the d-pad steps BUTTON LAYOUT: XBOX")
	assert_eq(card.touched, ["pad_layout"] as Array[String], "kept for the save")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	card.handle(click, Vector2(ControlsCard.GX + 200, ControlsCard.set_row_y(1) + 4))
	assert_eq(int(Settings.get_value("pad_dead")), 2, "a click on STICK DEAD ZONE steps it on")
	assert_false(card.done, "and keeps the card")
	card.handle(click, ControlsCard.tab_rect(0).get_center())
	assert_eq(card.page, ControlsCard.KEYBOARD, "a click on a tab")
	card.handle(click, Vector2(-5, -5))
	assert_true(card.done, "a click elsewhere closes it")
