extends GutTest
## M141.1 (owner 2026-12-15: "polish controller integration"): the right stick's aim leans onto an
## enemy within a 4-degree cone (guns only, never the mouse; AIM ASSIST on the CONTROLLER page); on
## SYSOP's desktop the right stick moves a pointer and A clicks with it, the d-pad still steps the lit
## icon and the pointer snaps onto it; a toast says a pad was connected or disconnected.
## Every test fails on the M141 tree (no HumanInput.magnet / assisted, no pad_assist setting, no
## os_cursor, no PadToast).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m141_1_check/runs.jsonl"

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
	for key: String in ["pad_layout", "pad_dead", "pad_assist"]:
		Settings.set_value(key, (Settings.SPEC[key] as Array)[1])
	InputSetup.apply_pad()


func after_each() -> void:
	for a: StringName in [&"aim_left", &"aim_right", &"aim_up", &"aim_down"]:
		Input.action_release(a)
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
	pad.test_unfocused = true   # headless has no focused window
	get_tree().root.add_child(pad)
	await wait_physics_frames(1)


func _hub() -> CardHub:
	await _boot()
	game.open_title()
	await wait_process_frames(2)
	game.title.zoomed = true
	game.open_hub(false, true)
	await wait_process_frames(2)
	InputSetup.pad_used = true
	return game.hub


func _at(deg: float, dist: float) -> Vector2:
	return Vector2.RIGHT.rotated(deg_to_rad(deg)) * dist


# --- 1. the magnetism cone ---------------------------------------------------------------------

func test_the_magnet_pulls_only_inside_its_cone() -> void:
	var spots: Array[Vector2] = [_at(3.0, 200.0)]
	var d := HumanInput.magnet(Vector2.RIGHT, Vector2.ZERO, spots)
	assert_almost_eq(d.angle(), deg_to_rad(3.0), 0.001, "3 degrees off: onto the enemy")
	spots = [_at(6.0, 200.0)]
	assert_eq(HumanInput.magnet(Vector2.RIGHT, Vector2.ZERO, spots), Vector2.RIGHT, "6 degrees off: the stick's aim")
	spots = [_at(1.0, HumanInput.ASSIST_RANGE + 10.0)]
	assert_eq(HumanInput.magnet(Vector2.RIGHT, Vector2.ZERO, spots), Vector2.RIGHT, "out of range: the stick's aim")
	spots = [_at(-3.5, 120.0), _at(2.0, 300.0)]
	assert_almost_eq(HumanInput.magnet(Vector2.RIGHT, Vector2.ZERO, spots).angle(), deg_to_rad(2.0), 0.001,
			"the one nearest the stick's line wins")
	spots = [_at(2.0, 300.0), _at(-2.0, 100.0)]
	assert_almost_eq(HumanInput.magnet(Vector2.RIGHT, Vector2.ZERO, spots).angle(), deg_to_rad(-2.0), 0.001,
			"a tie: the nearer one")


func test_the_right_stick_aim_leans_onto_an_enemy_and_the_setting_turns_it_off() -> void:
	var body := Node2D.new()
	add_child_autofree(body)
	var input := HumanInput.new()
	body.add_child(input)
	var foe := Node2D.new()
	foe.position = _at(3.0, 160.0)
	foe.add_to_group(&"enemy")
	add_child_autofree(foe)
	Input.action_press(&"aim_right", 1.0)
	input._aim_at_pointer()
	assert_almost_eq(input.aim_dir.angle(), deg_to_rad(3.0), 0.01, "the stick's aim: onto the enemy")
	Settings.set_value("pad_assist", 0)
	InputSetup.apply_pad()
	assert_false(HumanInput.assist_on, "AIM ASSIST OFF reaches the input")
	input._aim_at_pointer()
	assert_almost_eq(input.aim_dir.angle(), 0.0, 0.001, "off: the stick's own aim")


func test_assist_is_on_by_default_and_on_the_controller_page() -> void:
	assert_eq(int((Settings.SPEC["pad_assist"] as Array)[1]), 1, "on by default")
	assert_true(HumanInput.assist_on)
	var keys: Array[String] = []
	for r: Array in ControlsCard.PAD_SETTINGS:
		keys.append(String(r[0]))
	assert_has(keys, "pad_assist", "AIM ASSIST is a CONTROLLER page row")
	assert_lt(ControlsCard.SET_Y + ControlsCard.PAD_SETTINGS.size() * ControlsCard.ROW_STEP + 6, ControlsCard.PAD_Y,
			"its SETTINGS group ends above the BUTTONS group")


func test_the_reticle_shows_the_assisted_aim() -> void:
	await _boot()
	var foe := Node2D.new()
	foe.position = game.player.global_position + _at(-3.0, 140.0)
	foe.add_to_group(&"enemy")
	game.world.add_child(foe)
	pad.test_right = Vector2(1, 0)
	await wait_frames(2)
	assert_eq(pad.aim, Vector2.RIGHT, "the stick's own aim")
	# _orbit puts the reticle on this aim's circle (headless clamps the warp to its tiny viewport).
	assert_almost_eq(HumanInput.assisted(pad.aim, game.player).angle(), deg_to_rad(-3.0), deg_to_rad(0.5),
			"the reticle's aim is the assisted one: on the enemy's line")
	foe.free()


# --- 2. SYSOP's desktop pointer ----------------------------------------------------------------

func test_the_right_stick_moves_a_pointer_on_the_desktop() -> void:
	var hub := await _hub()
	assert_true(game.hub_desk())
	assert_eq(pad.mode(), PadCursor.MENU)
	assert_true(pad.hides_pointer(), "before the stick: the lit icon, no pointer")
	var start := game.hub_to_screen(hub.icon_rect(hub.sel).get_center())
	pad.test_right = Vector2(1, 0)
	await wait_frames(6)
	pad.test_right = Vector2.ZERO
	assert_true(pad.os_cursor, "the stick took the pointer")
	assert_false(pad.hides_pointer(), "the pointer shows")
	assert_gt(pad.os_at.x, start.x, "it moved right from the lit icon")
	assert_almost_eq(pad.os_at.y, start.y, 0.5, "and only right")


func test_the_dpad_snaps_the_pointer_onto_the_lit_icon() -> void:
	var hub := await _hub()
	pad.test_right = Vector2(1, 0)
	await wait_frames(3)
	pad.test_right = Vector2.ZERO
	var before := hub.sel
	pad.test_dir = Vector2i.DOWN
	await wait_process_frames(3)
	pad.test_dir = Vector2i.ZERO
	await wait_process_frames(3)
	assert_ne(hub.sel, before, "down lit another icon")
	assert_eq(pad.os_at, game.hub_to_screen(hub.icon_rect(hub.sel).get_center()), "the pointer sits on it")


func test_a_clicks_with_the_desktop_pointer() -> void:
	await _hub()
	pad.test_right = Vector2(1, 0)
	await wait_frames(2)
	pad.test_right = Vector2.ZERO
	var e := InputEventJoypadButton.new()
	e.button_index = JOY_BUTTON_A
	e.pressed = true
	Input.parse_input_event(e)
	await wait_process_frames(2)
	assert_eq(pad.clicks, 2, "A clicks where the pointer is (down and up)")
	assert_false(KEY_ENTER in pad.keys_sent, "not Enter")


func test_a_mouse_move_takes_the_desktop_pointer_back() -> void:
	await _hub()
	pad.test_right = Vector2(1, 0)
	await wait_frames(2)
	pad.test_right = Vector2.ZERO
	var m := InputEventMouseMotion.new()
	m.position = Vector2(5, 5)
	m.relative = Vector2(4, 0)
	pad._input(m)
	assert_false(pad.os_cursor)


# --- 3. the toast ------------------------------------------------------------------------------

func test_a_toast_says_a_pad_came_or_went() -> void:
	assert_eq(PadCursor.toast_line("Nintendo Switch Pro Controller", true), "SWITCH CONTROLLER CONNECTED")
	assert_eq(PadCursor.toast_line("Xbox Series Controller", true), "XBOX CONTROLLER CONNECTED")
	assert_eq(PadCursor.toast_line("", false), "CONTROLLER DISCONNECTED")
	await _boot()
	assert_not_null(pad.toast)
	assert_false(pad.toast.on())
	pad._on_joy(0, true)
	assert_true(pad.toast.on(), "a pad came: the toast is up")
	assert_true(pad.toast.text.ends_with("CONTROLLER CONNECTED"))
	pad._on_joy(0, false)
	assert_eq(pad.toast.text, "CONTROLLER DISCONNECTED", "a pad went: it says so")
	assert_eq(pad.toast.shown, 2)
	var tex := PadToast.plate(pad.toast.text, false)
	assert_lt(tex.get_width(), CardGame.ART_MIN.x / 2, "a small plate")
