extends GutTest
## Mobile Port Phase 1 (owner 2026-12-18): the phone layout behind Mobile.is_mobile() (a phone, or
## `-- --mobile` on a desktop; Mobile.force here). A desktop boot is unchanged (no layer, the tower at
## home, the mouse still shoots); a phone boot centres the room, hides the tower behind a pull-tab
## (red in a fight, mint outside one) that slides it out as a scaled drawer (collapsed again by a
## fight, at once under reduce_flashing), the thumbs press the run's own actions (move_*, aim_*,
## shoot, dash), the drawer holds the body still and its fire, and the floor's light is drawn once per
## art pixel. All fail before the port (no Mobile, MobileLayout, TouchControls, RoomView.lit_by_art).

const TEST_LOG := "user://mobile_p1_check/runs.jsonl"

var game: CardGame
var _flash_was: Variant
var _size_was := Vector2i.ZERO


func before_each() -> void:
	SaveGame.go_inert()
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	_flash_was = (SaveGame.state().settings as Dictionary).get("reduce_flashing")


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	Mobile.force = -1
	if _size_was != Vector2i.ZERO:
		get_tree().root.size = _size_was
		_size_was = Vector2i.ZERO
	RoomView.art_light = true
	if _flash_was == null:
		(SaveGame.state().settings as Dictionary).erase("reduce_flashing")
	else:
		(SaveGame.state().settings as Dictionary)["reduce_flashing"] = _flash_was
	for a: StringName in [&"move_left", &"move_right", &"move_up", &"move_down", &"aim_left", &"aim_right",
			&"aim_up", &"aim_down", &"shoot", &"dash"]:
		Input.action_release(a)
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	Telemetry.log_path = Telemetry.DEFAULT_PATH


func after_all() -> void:
	for id: String in CardModules.DEFS:
		var path := String(CardModules.DEFS[id]["script"])
		if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_get(path)


func _boot(phone: bool, stage_no := 1) -> void:
	Mobile.force = 1 if phone else 0
	if phone:
		_size_was = Vector2i(get_tree().root.size)
		get_tree().root.size = Mobile.PREVIEW   # headless runs a tiny window: the 20:9 preview's
	CardGame.next_seed = 7
	CardGame.next_stage_no = stage_no
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func _flash(on: bool) -> void:
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = on


func _has_mouse(action: StringName) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventMouseButton:
			return true
	return false


func _kill_all() -> void:
	for e in get_tree().get_nodes_in_group(&"enemy"):
		var h: Health = e.get(&"health")
		if h != null:
			h.kill(DamageInfo.make(99.0, &"projectile", &"player", (e as Node2D).global_position, &""))


func _input_of() -> HumanInput:
	return game.player.get(&"input") as HumanInput


func test_a_desktop_boot_is_unchanged() -> void:
	await _boot(false)
	assert_false(Mobile.is_mobile())
	assert_null(game.mobile, "no phone layout on a desktop")
	assert_null(game.touch, "no thumbs' layer")
	assert_null(game.get_node_or_null(^"Touch"))
	assert_eq(game.tower.base, Vector2.ZERO)
	assert_eq(game.tower.scale, Vector2.ONE)
	assert_true(game.tower.visible, "the tower at home")
	assert_false(HumanInput.touch)
	assert_true(_has_mouse(&"shoot"), "the left button still shoots")
	assert_eq(game.ui_point(game.frame_rect().position + Vector2(10, 40) * game.k), Vector2(10, 40), "the frame's px as ever")
	var origin := (Vector2i(get_tree().root.size) - game.art * game.k) / 2
	assert_eq(Vector2i(game.frame_rect().position), origin, "the frame centred, as before")


func test_a_phone_boot_centres_the_room_and_hides_the_tower() -> void:
	await _boot(true)
	assert_not_null(game.mobile)
	assert_not_null(game.touch)
	assert_true(HumanInput.touch)
	assert_false(_has_mouse(&"shoot"), "a finger's emulated click is no shot")
	assert_false(_has_mouse(&"dash"))
	assert_eq(StageRoom.cols, CardGame.room_tiles(game.art).x, "the room's tiles are the desktop's")
	assert_eq(StageRoom.rows, CardGame.room_tiles(game.art).y)
	var room_mid := game.frame_rect().position.x + (game.room_at.x + StageRoom.art_size().x / 2.0) * game.k
	assert_almost_eq(room_mid, get_tree().root.size.x / 2.0, float(game.k), "the room centred on the screen")
	assert_false(game.tower.visible, "the tower is off the left edge")
	assert_lt(game.tower.position.x * game.k + game.frame_rect().position.x, 0.0)
	assert_false(game.mobile.locked(), "the start room: no fight, the tab is mint")
	# The hidden tower's strip takes no click.
	assert_eq(game.ui_point(game.frame_rect().position + Vector2(10, 100) * game.k).x, MobileLayout.OFF)
	assert_true(SettingsBoard.live("fps_cap"))
	assert_false(SettingsBoard.live("vsync"), "VSYNC is the phone's")
	assert_false(SettingsBoard.live("window_mode"))


func test_the_tab_opens_the_scaled_drawer_and_a_fight_collapses_it() -> void:
	_flash(true)
	await _boot(true)
	var t := game.touch
	var tab := t.tab_rect().get_center()
	assert_true(t.touch(0, tab, true))
	assert_true(t.touch(0, tab, false))
	assert_true(game.mobile.open, "a tap on the tab opens the drawer")
	assert_eq(game.mobile.slide, 1.0, "reduce_flashing: out at once, no tween")
	assert_null(game.mobile.tween)
	await wait_process_frames(2)
	assert_true(game.tower.visible)
	var s := game.mobile.drawer_scale()
	assert_between(s, 1.6, 2.0, "the drawer is 1.6x to 2x")
	assert_eq(fmod(s * game.k, 1.0), 0.0, "a tower art px is whole screen px")
	assert_eq(game.tower.scale, Vector2(s, s))
	assert_true(HumanInput.drawer_open)
	# A point on the drawer is the tower's own art px (what the chip handlers read).
	var bay := Tower.chip_rect(0).get_center()
	var screen := game.frame_rect().position + (game.tower.base + bay * s) * game.k
	assert_almost_eq(game.ui_point(screen).x, bay.x, 0.01)
	assert_almost_eq(game.ui_point(screen).y, bay.y, 0.01)
	# The room locks: the drawer slides off, the tab goes red.
	game.dev_room(StageRoom.ELITE)
	await wait_physics_frames(6)
	await wait_process_frames(2)
	assert_gt(game.enemies_left(), 0, "a fight")
	assert_false(game.mobile.open, "the room locked: the drawer went in")
	assert_eq(game.mobile.collapses, 1)
	assert_eq(game.mobile.slide, 0.0)
	assert_true(game.mobile.locked(), "red LED")
	assert_false(HumanInput.drawer_open)
	assert_true(t.touch(0, tab, true))
	t.touch(0, tab, false)
	assert_false(game.mobile.open, "the tab does nothing in a fight")
	# Cleared: the tab unlocks.
	_kill_all()
	await wait_physics_frames(10)
	_kill_all()
	await wait_physics_frames(30)
	assert_eq(game.enemies_left(), 0)
	assert_false(game.mobile.locked(), "the room cleared: mint")


func test_the_drawer_slides_with_a_tween_unless_reduce_flashing() -> void:
	_flash(false)
	await _boot(true)
	game.mobile.set_open(true)
	assert_not_null(game.mobile.tween, "a slide")
	assert_lt(game.mobile.slide, 1.0)
	await wait_seconds(MobileLayout.SLIDE + 0.15)
	assert_eq(game.mobile.slide, 1.0)
	game.mobile.set_open(false)
	assert_gt(game.mobile.slide, 0.0, "it slides back")
	await wait_seconds(MobileLayout.SLIDE + 0.15)
	assert_eq(game.mobile.slide, 0.0)


func test_the_thumbs_press_move_aim_shoot_and_dash() -> void:
	await _boot(true)
	var t := game.touch
	var uu := t.u()
	assert_true(t.controls_shown())
	var m := t.move_rest()
	assert_eq(t.hit(m), "move")
	assert_true(t.touch(0, m, true))
	assert_true(t.drag(0, m + Vector2(TouchControls.STICK_R * uu, 0)))
	assert_almost_eq(Input.get_action_strength(&"move_right"), 1.0, 0.01)
	assert_eq(Input.get_action_strength(&"move_left"), 0.0)
	await wait_physics_frames(2)
	assert_gt(_input_of().move.x, 0.9, "the body walks right")
	t.touch(0, m, false)
	assert_eq(Input.get_action_strength(&"move_right"), 0.0, "let go: still")
	var a := t.aim_rest()
	assert_eq(t.hit(a), "aim")
	t.touch(1, a, true)
	t.drag(1, a + Vector2(-1, -1).normalized() * TouchControls.STICK_R * uu)
	assert_gt(Input.get_action_strength(&"aim_left"), 0.6)
	assert_gt(Input.get_action_strength(&"aim_up"), 0.6)
	assert_true(Input.is_action_pressed(&"shoot"), "past the dead zone it fires")
	await wait_physics_frames(2)
	assert_true(_input_of().fire)
	assert_gt(_input_of().aim_dir.dot(Vector2(-1, -1).normalized()), 0.99, "the stick aims")
	t.drag(1, a + Vector2(-2, 0) * uu)
	assert_false(Input.is_action_pressed(&"shoot"), "inside the dead zone: no fire")
	t.touch(1, a, false)
	assert_eq(Input.get_action_strength(&"aim_left"), 0.0)
	var dash: Dictionary = t.button("dash")
	assert_false(dash.is_empty())
	assert_true(t.touch(2, dash["at"], true))
	assert_true(Input.is_action_pressed(&"dash"))
	t.touch(2, dash["at"], false)
	assert_false(Input.is_action_pressed(&"dash"))


func test_the_drawer_holds_the_body_and_its_fire() -> void:
	_flash(true)
	await _boot(true)
	game.mobile.set_open(true)
	await wait_process_frames(2)
	assert_false(game.touch.controls_shown(), "the sticks go while the drawer is out")
	Input.action_press(&"shoot")
	Input.action_press(&"move_right")
	await wait_physics_frames(3)
	assert_false(_input_of().fire, "the drawer blocks fire")
	assert_eq(_input_of().move, Vector2.ZERO)
	game.mobile.set_open(false)
	await wait_process_frames(2)
	await wait_physics_frames(2)
	assert_ne(_input_of().move, Vector2.ZERO, "back in: the body moves again")


func test_module_buttons_follow_the_keyed_modules_in_bay_order() -> void:
	await _boot(true)
	assert_eq(game.touch.module_buttons().size(), 0)
	game.card.slot_in("parry", -1, 0)
	game.card.slot_in("flask", -1, 0)
	var keyed := game.touch.module_buttons()
	assert_eq(keyed.size(), 2)
	assert_eq(String(keyed[0]["id"]), "parry")
	assert_eq(StringName(keyed[0]["action"]), game.module_action("parry"))
	assert_eq(StringName(keyed[1]["action"]), game.module_action("flask"))
	assert_false(game.touch.button("mod1").is_empty())


func test_the_background_pauses_the_run() -> void:
	await _boot(true)
	var writes := CardProfile.writes
	game.backgrounded()
	assert_true(is_instance_valid(game.menu), "the pause menu")
	assert_true(get_tree().paused)
	assert_eq(CardProfile.writes, writes, "an inert save writes nothing")
	assert_false(game.touch.controls_shown())


func test_the_floor_light_is_drawn_per_art_pixel() -> void:
	await _boot(false, 0)
	assert_true(game.room_view.biome in RoomLight.BIOMES, "THE BOOT SECTOR is lit")
	assert_true(game.room_view.lit_by_art(), "the light runs once per art px")
	RoomView.art_light = false
	game.room_view.show_room(game.room())
	assert_false(game.room_view.lit_by_art(), "the old per-screen-px path")
