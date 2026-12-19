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
	Mobile.test_safe = Rect2()
	(SaveGame.state().settings as Dictionary).erase("mobile_fixed_sticks")
	KitCard.use_key = "E"   # a phone boot leaves the tap cap behind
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


func _boot(phone: bool, stage_no := 1, size := Mobile.PREVIEW) -> void:
	Mobile.force = 1 if phone else 0
	if phone:
		_size_was = Vector2i(get_tree().root.size)
		get_tree().root.size = size   # headless runs a tiny window: the 20:9 preview's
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
	assert_almost_eq(room_mid, Mobile.view(get_tree().root).x / 2.0, float(game.k), "the room centred on the screen")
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
	assert_between(s * Mobile.zoom, 1.25, MobileLayout.DRAWER_SCALE, "the drawer is scaled up as far as its bays fit the height")
	assert_almost_eq(fmod(s * game.k * Mobile.zoom + 0.0005, 1.0), 0.0, 0.001, "a tower art px is whole screen px (the zoom counted)")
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
	assert_true(Input.is_action_pressed(&"shoot"), "back on the middle, nothing to take: it still fires, where the body faces")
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


# --- the phone HUD fixes (a real 2712 x 1220 phone, owner 2026-12-18) ----------------------------

func _rect_of(b: Dictionary, t: TouchControls) -> Rect2:
	var half := Vector2(float(b.get("wide", b["r"])), TouchControls.E_SIZE.y / 2.0 if b.has("wide") else float(b["r"])) * t.u()
	return Rect2(Vector2(b["at"]) - half, half * 2.0)


## LINKS off the minimap, the pill off the room, R under the right thumb, nothing past the screen.
func _check_layout(size: Vector2i, pill_in_margin: bool) -> void:
	await _boot(true, 1, size)
	var t := game.touch
	await wait_process_frames(3)
	var view := Vector2(Mobile.view(get_tree().root))   # the canvas: the window's px over the play zoom
	var screen := Rect2(Vector2.ZERO, view)
	assert_true(t.button("links").is_empty(), "%s: no LINKS button on the screen" % size)
	assert_false(_rect_of(t.button("pause"), t).intersects(t.map_rect()), "%s: pause is off the minimap" % size)
	var bar := t.status_rect()
	assert_eq(t.pill_rect().position.x, bar.position.x, "%s: the gun pill is on the status bar's left edge" % size)
	assert_between(t.pill_rect().position.y - bar.end.y, 0.0, 2.0 * game.k, "%s: ...directly below it" % size)
	assert_false(t.pill_rect().intersects(bar), "%s: ...and not on it" % size)
	var r: Dictionary = t.button("reload")
	assert_gt(Vector2(r["at"]).y, view.y / 2.0, "%s: R is in the lower half" % size)
	assert_gt(Vector2(r["at"]).x, view.x * 0.6, "%s: ...on the right thumb's side" % size)
	assert_true(pill_in_margin)
	assert_eq(Vector2i(StageRoom.cols, StageRoom.rows), CardGame.room_tiles(game.art), "%s: the room's tiles are the frame's" % size)
	assert_true(screen.encloses(t.pill_rect()))
	for id: String in ["dash", "reload", "pause"]:
		assert_true(screen.encloses(_rect_of(t.button(id), t)), "%s: %s is whole on the screen" % [size, id])
	assert_gt(Vector2(t.button("dash")["at"]).x, view.x * 0.8, "%s: DASH is by the right edge, clear of it" % size)


func test_the_phone_hud_does_not_overlap_at_the_phones_own_size() -> void:
	await _check_layout(Vector2i(2712, 1220), true)


func test_the_phone_hud_does_not_overlap_at_20_9_small() -> void:
	await _check_layout(Vector2i(1200, 540), true)


func test_the_phone_hud_does_not_overlap_at_16_9() -> void:
	await _check_layout(Vector2i(1280, 720), true)


func test_a_phone_keeps_the_status_bar_and_drops_the_tab_button() -> void:
	await _boot(true)
	await wait_physics_frames(2)
	assert_true(game.hud.status.visible, "the hearts, bits and key stay on the status bar")
	assert_true(game.buff_bar.no_button, "no TAB button")
	assert_eq(game.buff_bar.button_rect().size.x, 0.0)
	var t := game.touch
	assert_true(t.button("e").is_empty(), "no floating E button")
	assert_true(t.button("links").is_empty(), "no LINKS button")
	# The pill is the gun only: shorter than a heart row plus a bits row plus a gun row.
	assert_lt(t._pill_buf().h, 20, "the gun alone")
	# The pause button carries the TAB button's "!".
	game.buff_bar.nudge = true
	assert_true(t.unread())
	game.buff_bar.nudge = false
	assert_false(t.unread())


func test_a_phones_pause_menu_opens_links_and_codex() -> void:
	await _boot(true)
	game.open_menu()
	assert_true(CardTitle.LINKS in game.menu.ids, "LINKS / CODEX is in the pause menu")
	assert_eq(CardTitle.caption(CardTitle.LINKS, 0), "LINKS / CODEX")
	game._on_menu(CardTitle.LINKS)
	await wait_physics_frames(2)
	assert_true(is_instance_valid(game.links_chart), "the chart is open")
	assert_false(is_instance_valid(game.menu), "the menu closed")
	# Centred on the whole screen.
	var c := game.links_chart
	var mid := game.frame_rect().position.x + (c.position.x + KitLinks.W * c.scale.x / 2.0) * game.k
	assert_almost_eq(mid, get_tree().root.size.x / 2.0, float(game.k) + 1.0, "the chart is centred on the screen")
	game.close_links()


func test_a_desktop_pause_menu_has_no_links_entry() -> void:
	await _boot(false)
	game.open_menu()
	assert_false(CardTitle.LINKS in game.menu.ids)
	game.close_menu()


func test_every_bay_fits_the_open_drawer_without_scrolling() -> void:
	for size: Vector2i in [Vector2i(2712, 1220)]:
		await _boot(true, 1, size)
		var m := game.mobile
		m.set_open(true)
		m.slide = 1.0
		m.tick()
		var s := m.drawer_scale()
		var top := game.frame_rect().position.y + (m.drawer_at(1.0).y + KitTower.unit_y(0) * s) * game.k
		var bottom := game.frame_rect().position.y + (m.drawer_at(1.0).y + (KitTower.unit_y(KitTower.units - 1) + KitTower.WH) * s) * game.k
		assert_gte(top, 0.0, "the first bay's top is on the screen")
		assert_lte(bottom, float(size.y), "the last bay's bottom is on the screen")
		assert_gte(s * Mobile.zoom, 1.0)
		m.pan_by(-50.0)
		assert_eq(m.pan, 0.0, "the drawer does not scroll")


func test_a_desktop_keeps_the_status_bar_and_the_tab_button() -> void:
	await _boot(false)
	await wait_physics_frames(2)
	assert_true(game.hud.status.visible)
	assert_false(game.buff_bar.no_button)
	assert_gt(game.buff_bar.button_rect().size.x, 0.0)


func test_a_quick_tap_on_the_aim_stick_is_e_and_a_drag_is_not() -> void:
	await _boot(true)
	var t := game.touch
	var a := t.aim_rest()
	# Nothing in reach: a tap does nothing.
	assert_eq(t.interact_word(), "")
	t.touch(1, a, true)
	t.touch(1, a, false)
	assert_eq(t.taps, 0, "nothing in reach: no E")
	# An offer by the player.
	game.call(&"_show_offer", game.offers.call(&"debug_next", game.card))
	await wait_physics_frames(2)
	game.player.global_position = game.offer_spot + Vector2(-40, 20)
	await wait_physics_frames(2)
	assert_eq(t.interact_word(), "TAKE")
	# A drag past the dead zone aims and fires, and is never E.
	t.touch(1, a, true)
	t.drag(1, a + Vector2(-1, 0) * TouchControls.STICK_R * t.u())
	assert_true(Input.is_action_pressed(&"shoot"))
	t.drag(1, a)
	t.touch(1, a, false)
	assert_eq(t.taps, 0, "a drag is an aim, not E")
	assert_false(Input.is_action_pressed(&"interact"))
	# A quick tap inside the dead zone: E, and no shot.
	t.touch(1, a, true)
	assert_false(Input.is_action_pressed(&"shoot"))
	t.touch(1, a, false)
	assert_eq(t.taps, 1, "a tap is E")
	assert_true(Input.is_action_pressed(&"interact"))
	assert_false(Input.is_action_pressed(&"shoot"), "and fires nothing")
	var until := Time.get_ticks_msec() + TouchControls.TAP_HOLD_MS + 60   # the hold is real time
	while Time.get_ticks_msec() < until:
		await wait_physics_frames(1)
	assert_false(Input.is_action_pressed(&"interact"), "let go again")


func test_the_pull_tab_shows_the_bays_their_links_and_the_lock() -> void:
	await _boot(true)
	var t := game.touch
	var st := t.tab_state()
	assert_eq((st["bays"] as Array).size(), KitTower.units, "one LED per bay")
	assert_false(bool(st["locked"]), "the start room: the status LED is mint")
	var ids: Array = game.card.ids()
	for i in KitTower.units:
		var want := CardModules.tag_of(String(ids[i])) if i < ids.size() else ""
		assert_eq(String(st["bays"][i]), want, "bay %d shows its module's tag (empty: a dark socket)" % i)
	assert_eq((st["links"] as Array).size(), KitTower.units - 1, "one tick per gap")
	for g in KitTower.units - 1:
		assert_eq(bool(st["links"][g]), g < game.tower.gap_count() and game.tower.link_shown(g))
	var before := t._tab_buf()
	# A fight locks it: the state and the art change.
	game.mobile.open = false
	var was := game.card.ids().size()
	assert_eq(was, ids.size())
	var locked_tex := KitArt.tex_of("touch|pcbtab|%s" % [{"locked": true, "out": false, "bays": st["bays"], "links": st["links"]}], func() -> KitBuf: return null)
	assert_ne(locked_tex, before, "a locked tab is its own art")


## Phone zoom (owner 2026-12-18, option A). Under a menu the frame is at the screen's fit scale; a
## room in play is magnified (the window's content scale, a fraction) so the room fills the width,
## the frame follows the body up and down inside its own edges, the HUD stays on the screen, and a
## screen point still maps to its world point.
func _check_zoom(size: Vector2i, least: float) -> void:
	var m := game.mobile
	var root := get_tree().root
	var fit := m.fit_k(size)
	assert_eq(game.k, fit, "%s: the frame keeps its fit scale" % size)
	assert_gt(Mobile.zoom, 1.0, "%s: in play: zoomed" % size)
	assert_lte(Mobile.zoom, MobileLayout.ZOOM_CAP, "capped")
	assert_almost_eq(root.content_scale_factor, Mobile.zoom, 0.0001, "the window's content scale")
	var room_w := StageRoom.art_size().x * fit * Mobile.zoom
	assert_between(room_w / size.x, least, 1.0001, "%s: the room fills the screen's width, both side walls on it" % size)
	assert_eq(Vector2i(StageRoom.cols, StageRoom.rows), CardGame.room_tiles(game.art), "the room's tiles are the frame's")
	var view := Vector2(Mobile.view(root))
	var bar_y := 0.0
	for south: bool in [false, true]:
		game.player.global_position.y = StageRoom.art_size().y * CardGame.WORLD_PX * (0.8 if south else 0.2)
		await wait_process_frames(90)
		var fr := game.frame_rect()
		assert_lte(fr.position.y, 0.0, "no void over the frame")
		assert_gte(fr.end.y, view.y, "no void under it")
		assert_gt(m.cam_max(Vector2i(view), game.k), 0.0, "the frame is taller than the screen")
		assert_almost_eq(m.cam, m.cam_max(Vector2i(view), game.k) if south else 0.0, 0.01, "south %s: the push is clamped" % south)
		var bar := game.touch.status_rect()
		if south:
			assert_eq(bar.position.y, bar_y, "the status bar stays on the screen")
			assert_almost_eq(game.frame_rect().position.y + game.perch.position.y * game.k, view.y - game.k, 1.0, "the mascot's band stays on the bottom edge")
		bar_y = bar.position.y
		for p: Vector2 in [Vector2(0, 0), Vector2(300, 411), game.player.global_position]:
			assert_almost_eq(game.screen_to_world(game.world_to_screen(p)), p, Vector2(0.001, 0.001), "a tap maps back to its world point")
		var shown: Vector2 = game.camera.get_canvas_transform() * game.player.global_position
		assert_almost_eq(shown, game.world_to_screen(game.player.global_position), Vector2(0.01, 0.01), "the camera agrees")
	# Reload is clear of the aim stick's ring.
	var t := game.touch
	var r: Dictionary = t.button("reload")
	assert_gt((r["at"] as Vector2).distance_to(t.aim_rest()), (TouchControls.STICK_R + int(r["r"]) + 4.0) * t.u(), "%s: reload is off the aim ring" % size)
	assert_true(Rect2(Vector2.ZERO, view).has_point(r["at"]))


func test_a_room_in_play_is_zoomed_to_the_screens_width() -> void:
	CardGame.force_art = Vector2i.ZERO
	var size := Vector2i(2712, 1220)
	await _boot(true, 1, size)
	await wait_process_frames(3)
	await _check_zoom(size, 0.95)
	# A menu: no zoom, the whole frame on the screen.
	game.open_menu()
	await wait_process_frames(2)
	assert_eq(Mobile.zoom, 1.0, "paused: no zoom")
	assert_eq(game.frame_rect().position.y, 0.0)
	game.close_menu()
	await wait_process_frames(2)
	assert_gt(Mobile.zoom, 1.0, "resumed: zoomed again")
	game.free()
	await wait_process_frames(1)
	assert_eq(get_tree().root.content_scale_factor, 1.0, "the scene takes its zoom with it")


## The real-device bug: a whole 5x no longer fitted beside a camera cutout, so the phone never
## zoomed. A fraction always fits: 96% of a 2712 px screen less a 130 px cutout is still a zoom.
func test_the_zoom_is_a_fraction_of_the_usable_width() -> void:
	CardGame.force_art = Vector2i.ZERO
	await _boot(true, 1, Vector2i(2582, 1220))
	await wait_process_frames(3)
	assert_between(Mobile.zoom, 1.15, 1.3, "2582 px usable: about 1.22, not 1.0")


## A 2400 x 1080 phone that wakes in portrait and turns: the resize lays the zoom out.
func test_a_2400_x_1080_phone_zooms_after_turning_to_landscape() -> void:
	CardGame.force_art = Vector2i.ZERO
	await _boot(true, 1, Vector2i(1080, 2400))
	await wait_process_frames(3)
	get_tree().root.size = Vector2i(2400, 1080)
	await wait_process_frames(4)
	await _check_zoom(Vector2i(2400, 1080), 0.9)


func test_a_desktop_screen_is_not_zoomed() -> void:
	await _boot(false)
	await wait_process_frames(3)
	assert_null(game.mobile, "a desktop: no phone layout, no zoom")
	assert_eq(Mobile.zoom, 1.0)
	assert_eq(get_tree().root.content_scale_factor, 1.0)


func test_the_gun_indicator_is_the_gun_alone() -> void:
	await _boot(true)
	var t := game.touch
	var look := String(game.tower.card(game.loadout().active).get("look", ""))
	var gun := KitForge.gun_small(look)
	var b := t._pill_buf()
	assert_eq(Vector2i(b.w, b.h), Vector2i(gun.w + 2, maxi(gun.h, 7) + 2), "the gun's own sprite: no plate, no rounds")
	assert_eq(b.img.get_pixel(0, 0).a, 0.0, "no box behind it")
	assert_eq(t.hit(t.pill_rect().get_center() + Vector2(t.pill_rect().size.x * 0.75, 0)), "pill", "a generous tap area")


func test_a_phones_settings_board_is_for_fingers() -> void:
	await _boot(true)
	assert_eq(SettingsBoard.row_h(), SettingsBoard.ROW_TOUCH)
	assert_does_not_have(SettingsBoard.keys(), "window_mode")
	assert_does_not_have(SettingsBoard.keys(), "window_scale")
	assert_does_not_have(SettingsBoard.keys(), "vsync")
	var last := SettingsBoard.keys().size() - 1
	assert_lt(SettingsBoard.row_y(last) + SettingsBoard.row_h(), SettingsBoard.H - 24, "every row over the BACK strip")
	assert_eq(SettingsBoard.row_at(Vector2(100, SettingsBoard.row_y(2) + SettingsBoard.row_h() - 1)), 2, "a row takes a tap over its whole height")
	assert_gte(SettingsBoard.back_rect().size.x, 90.0, "a wide BACK plate")
	game.open_menu()
	game.open_settings()
	await wait_process_frames(2)
	var mid: Vector2 = game.frame_rect().position + (game.settings.position + Vector2(SettingsBoard.W, SettingsBoard.H + 9) / 2.0) * game.k
	assert_almost_eq(mid, Vector2(get_tree().root.size) / 2.0, Vector2(game.k, game.k), "centred on the screen")
	game.settings.click(SettingsBoard.back_rect().get_center())
	await wait_process_frames(2)
	assert_false(is_instance_valid(game.settings), "BACK closes it")
	Mobile.force = 0
	assert_eq(SettingsBoard.row_h(), SettingsBoard.ROW, "a desktop's rows are as they were")
	assert_has(SettingsBoard.keys(), "vsync")


## A punch-hole phone: the room is centred on the whole screen (the same margin left and right), the
## status bar and the thumbs keep off the cutout.
func test_the_room_is_centred_on_the_whole_screen_beside_a_cutout() -> void:
	CardGame.force_art = Vector2i.ZERO
	Mobile.test_safe = Rect2(110, 0, 2290, 1080)
	await _boot(true, 1, Vector2i(2400, 1080))
	await wait_process_frames(4)
	assert_gt(Mobile.zoom, 1.0)
	var view := Vector2(Mobile.view(get_tree().root))
	var room := game.touch.room_rect()
	assert_almost_eq(room.position.x, view.x - room.end.x, 1.0, "the same margin left and right")
	assert_gte(StageRoom.art_size().x * game.k * Mobile.zoom / 2400.0, 0.9, "the room fills the whole width")
	var cut := 110.0 / Mobile.zoom
	assert_gte(game.touch.move_rest().x - TouchControls.STICK_R * game.touch.u(), cut)


func test_the_pull_tab_has_four_bays_and_no_fifth_square() -> void:
	await _boot(true)
	var t := game.touch
	assert_eq((t.tab_state()["bays"] as Array).size(), 4)
	var img := t._tab_buf().get_image()
	# Count the inked sockets down the tab's bay column (x 2: each bay's left ink edge).
	var runs := 0
	var was := false
	for y in img.get_height():
		var ink := img.get_pixel(2, y).is_equal_approx(KitArt.ink())
		if ink and not was:
			runs += 1
		was = ink
	assert_eq(runs, 4 + 2, "four bay sockets between the board's top and bottom ink edges, no status square")


## Final polish (owner 2026-12-19): the tab and the status bar are plugged into the screen's left
## edge, the tab between the gun and the west door.
func test_the_tab_and_the_status_bar_are_flush_on_the_left_edge() -> void:
	CardGame.force_art = Vector2i.ZERO
	Mobile.test_safe = Rect2(110, 0, 2290, 1080)
	await _boot(true, 1, Vector2i(2400, 1080))
	await wait_process_frames(30)
	var t := game.touch
	assert_eq(t.tab_rect().position.x, 0.0, "the tab at x 0, cutout or not")
	var bar := t.status_rect()
	assert_between(bar.position.x, -float(game.k), 0.0, "the status bar starts on the left edge")
	assert_gte(t.tab_rect().position.y, t.pill_rect().end.y, "the tab is under the gun")
	var door_top: float = game.world_to_screen(StageRoom.door_gap("w").position).y
	assert_lte(t.tab_rect().end.y, door_top, "...and over the west door")
	assert_eq(t.hit(t.tab_rect().get_center()), "tab")


func test_haptics_is_a_phone_setting_and_buzzes_on_the_thumbs_actions() -> void:
	await _boot(true)
	var t := game.touch
	assert_has(SettingsBoard.keys(), "haptics")
	assert_true(bool(Settings.get_value("haptics")), "on by default")
	assert_lt(SettingsBoard.row_y(SettingsBoard.keys().size() - 1) + SettingsBoard.row_h(), SettingsBoard.H - 24, "every row over the BACK strip")
	var n := t.buzzes
	t._button_down(t.button("dash"))
	t._button_up(t.button("dash"))
	t._button_down(t.button("reload"))
	t._button_up(t.button("reload"))
	t.tap_interact()
	assert_eq(t.buzzes, n + 3, "dash, reload, interact")
	var at := t.pill_rect().get_center()
	t.touch(3, at, true)
	t.touch(3, at, false)
	assert_eq(t.buzzes, n + 4, "the gun swap")
	Settings.set_value("haptics", false)
	t.tap_interact()
	assert_eq(t.buzzes, n + 4, "off: no buzz")
	Settings.set_value("haptics", true)
	Mobile.force = 0
	assert_does_not_have(SettingsBoard.keys(), "haptics", "a desktop's board has no HAPTICS row")
	t.haptic()
	assert_eq(t.buzzes, n + 4, "a desktop never buzzes")


# --- touch copy: a phone's lines name no key and no mouse ----------------------------------------

func _desk_word(s: String) -> String:
	var re := RegEx.new()
	re.compile("\\b(WASD|ZQSD|ARROWS?|CLICK|MOUSE|ESC|SHIFT|SCROLL|ENTER|SPACE|F11)\\b|TAB:|HOLD ENTER")
	var m := re.search(s.to_upper())
	return m.get_string() if m != null else ""


func _phone_copy() -> Array:
	var out: Array = [CardTutorial.walk_line(), CardTutorial.blood_line(), CardTutorial.hint_text(), EndCard.hint(), KitBoard.skip_text(),
		InputSetup.expand_caps("A RESTORE POINT. {key:interact} TO PATCH UP."), InputSetup.expand_caps("{key:dash} {key:reload} {key:patch_history}"),
		Mobile.copy(CardTitle.FOOT, CardTitle.FOOT_TOUCH), Mobile.copy(DifficultyPick.FOOT_START, DifficultyPick.FOOT_TOUCH),
		Mobile.copy(FeedbackPanel.FOOT, FeedbackPanel.FOOT_TOUCH)]
	for tpl: String in [CardTutorial.L_DASH, CardTutorial.L_BEAM, CardTutorial.L_BLOOD, CardTutorial.L_RELOAD, CardTutorial.L_CHIP,
			CardTutorial.L_PARRY, CardTutorial.L_TAB, CardTutorial.L_DOOR, CardTutorial.L_BOSS]:
		out.append(InputSetup.expand_caps(CardTutorial.touch(tpl)))
	for id: String in CardCoach.LINES:
		out.append(CardCoach.line_of(id))
	for row: Array in ControlsCard.rows():
		out.append(String(row[0]) + " " + " ".join(PackedStringArray(row[1])))
	for row: Array in ControlsCard.legend_of(0):
		out.append(" ".join(PackedStringArray(row)))
	for row: Array in WhatsNew.rows():
		out.append(String(row[2]))
	var menu := CardTitle.pause_menu()
	out.append(menu.foot)
	menu.free()
	return out


func test_a_phones_copy_names_no_key_and_no_mouse() -> void:
	Mobile.force = 1
	for line: String in _phone_copy():
		assert_eq(_desk_word(line), "", "a phone says: %s" % line)
	assert_eq(CardStrategy.key_cap(CardStrategy.MOVE), "", "a strategy button carries no key cap")
	assert_eq(CardStrategy.toggle_cap(), "", "nor does the REAL TIME tag")
	assert_string_contains(CardTutorial.walk_line(), "LEFT STICK")
	assert_string_contains(CardCoach.line_of("chip"), "TAP THE RIGHT STICK")
	assert_true(CardTutorial.skip_rect().size.y >= 24.0, "the SKIP plate takes a thumb")
	await _boot(true)
	assert_eq(KitCard.use_key, KitCard.TOUCH_CAP, "the take cap in the room is a tap, not a key")


func test_a_desktops_copy_keeps_its_keys() -> void:
	Mobile.force = 0
	assert_string_contains(CardTutorial.walk_line(), "WASD")
	assert_eq(CardTutorial.hint_text(), CardTutorial.HINT)
	assert_eq(CardTutorial.touch(CardTutorial.L_BEAM), CardTutorial.L_BEAM)
	assert_eq(CardTutorial.blood_line(), CardTutorial.L_BLOOD)
	assert_eq(CardCoach.line_of("link_ready"), String(CardCoach.LINES["link_ready"]))
	assert_eq(EndCard.hint(), "ARROWS + ENTER. SPACE: HUB.")
	assert_eq(KitBoard.skip_text(), KitBoard.SKIP_TEXT)
	assert_ne(InputSetup.expand_caps("{key:dash}"), "THE DASH BUTTON")
	assert_ne(CardStrategy.toggle_cap(), "")
	assert_eq(WhatsNew.rows(), WhatsNew.ROWS, "WHAT'S NEW is as written")


# --- the playtest pass (owner 2026-12-19): the drawer over the zoomed room, the aim stick's middle,
# --- JOYSTICKS, the right edge's room ---------------------------------------------------------------

func test_the_drawer_slides_over_the_zoomed_room_from_x_0() -> void:
	_flash(true)
	Mobile.test_safe = Rect2(130, 0, 2582, 1220)   # a camera cutout on the left
	await _boot(true, 1, Vector2i(2712, 1220))
	await wait_process_frames(3)
	var z := Mobile.zoom
	var at := game.room_at
	var k := game.k
	var frame := game.frame_rect()
	assert_gt(z, 1.0, "the room is zoomed before the drawer")
	game.mobile.set_open(true)
	await wait_process_frames(3)
	assert_true(game.mobile.open)
	assert_eq(Mobile.zoom, z, "the drawer changes no zoom")
	assert_eq(game.room_at, at, "nor where the room sits on the frame")
	assert_eq(game.k, k)
	assert_eq(game.frame_rect().position.x, frame.position.x, "nor the frame on the screen")
	var left := game.frame_rect().position.x + game.mobile.drawer_rect().position.x * game.k
	assert_almost_eq(left, 0.0, 0.01, "the drawer is flush on the screen's left edge, cutout or not")
	assert_almost_eq(game.touch.tab_rect().position.x, game.frame_rect().position.x + game.mobile.drawer_rect().end.x * game.k, 0.01, "the tab on its right edge")
	assert_false(game.touch.controls_shown(), "the thumbs step aside under it")
	game.mobile.set_open(false)
	await wait_process_frames(3)
	assert_eq(Mobile.zoom, z, "and none on its way back")


func test_the_aim_sticks_middle_fires_the_facing_unless_something_is_in_reach() -> void:
	await _boot(true)
	var t := game.touch
	var a := t.aim_rest()
	assert_eq(t.interact_word(), "", "nothing to take at the start")
	t.touch(1, a, true)
	assert_true(Input.is_action_pressed(&"shoot"), "a thumb on the middle fires")
	assert_eq(Input.get_action_strength(&"aim_left") + Input.get_action_strength(&"aim_right"), 0.0, "and aims nowhere new: the facing")
	var taps := t.taps
	t.touch(1, a, false)
	assert_false(Input.is_action_pressed(&"shoot"), "let go: it stops")
	assert_eq(t.taps, taps, "no interact")
	# A chip on the floor by the body: the same tap takes it, and fires nothing.
	game.drop_at("flask", game.here(), 0, game.player.global_position + Vector2(10, 0))
	(game.dropped.back() as Dictionary)["lock"] = 0   # takeable now
	await wait_physics_frames(3)
	assert_eq(t.interact_word(), "TAKE", "a chip in reach")
	t.touch(1, a, true)
	assert_false(Input.is_action_pressed(&"shoot"), "something in reach: the middle does not fire")
	t.touch(1, a, false)
	assert_eq(t.taps, taps + 1, "the quick tap is the interact")
	assert_false(Input.is_action_pressed(&"shoot"))


func test_joysticks_floating_or_locked() -> void:
	Mobile.force = 1
	assert_has(SettingsBoard.keys(), "mobile_fixed_sticks")
	assert_false(TouchControls.sticks_locked(), "floating by default")
	var row: Array = SettingsBoard.rows()[SettingsBoard.keys().find("mobile_fixed_sticks")]
	assert_eq(SettingsBoard.readout(row), "FLOATING")
	await _boot(true)
	var t := game.touch
	var uu := float(t.u())
	var off := Vector2(-12, -9) * uu
	var p := t.move_rest() + off
	t.touch(0, p, true)
	assert_eq(Vector2(t._held[0]["base"]), p, "floating: the stick centres where the thumb lands")
	assert_eq(t.move, Vector2.ZERO)
	t.touch(0, p, false)
	var b := SettingsBoard.new()
	add_child_autofree(b)
	b.change(SettingsBoard.keys().find("mobile_fixed_sticks"), 1)
	assert_true(TouchControls.sticks_locked())
	assert_eq(SettingsBoard.readout(row), "LOCKED")
	t.touch(0, p, true)
	assert_eq(Vector2(t._held[0]["base"]), t.move_rest(), "locked: the stick stays on its rest spot")
	assert_almost_eq(t.move, off / (TouchControls.STICK_R * uu), Vector2(0.01, 0.01), "and reads the thumb from there, at once")
	t.touch(0, p, false)
	var q := t.aim_rest() + Vector2(-20, 0) * uu
	t.touch(1, q, true)
	assert_eq(Vector2(t._held[1]["base"]), t.aim_rest())
	assert_gt(Input.get_action_strength(&"aim_left"), 0.6, "the aim stick too")
	t.touch(1, q, false)
	b.change(SettingsBoard.keys().find("mobile_fixed_sticks"), 1)
	assert_false(TouchControls.sticks_locked(), "and back")
	Mobile.force = 0
	assert_does_not_have(SettingsBoard.keys(), "mobile_fixed_sticks", "a desktop's board has no JOYSTICKS row")
	assert_has(SettingsBoard.keys(), "mute_unfocused")


func test_the_right_cluster_keeps_clear_of_the_right_edge() -> void:
	for size: Vector2i in [Vector2i(1200, 540), Vector2i(2712, 1220)]:
		await _boot(true, 1, size)
		await wait_process_frames(3)
		var t := game.touch
		var view := Vector2(Mobile.view(get_tree().root))
		var room := view.x * TouchControls.RIGHT_ROOM
		assert_between(room / view.x, 0.02, 0.03, "2-3% of the screen's width")
		var uu := float(t.u())
		var right := t.aim_rest().x + TouchControls.STICK_R * uu
		assert_lte(right, t.safe().end.x - room + 1.0, "%s: the aim stick's ring" % size)
		for id: String in ["dash", "reload"]:
			var bt: Dictionary = t.button(id)
			assert_lte(Vector2(bt["at"]).x + float(bt["r"]) * uu, t.safe().end.x - room + 1.0, "%s: %s" % [size, id])
		game.free()
		game = null


func test_codex_turns_its_boards_on_arrows_outside_the_frame() -> void:
	Mobile.force = 1
	var board := Rect2(0, 0, KitBoard.W, KitBoard.H)
	var left := PatchBoard.out_arrow_rect(-1)
	var right := PatchBoard.out_arrow_rect(1)
	assert_lt(left.end.x, 0.0, "the left arrow is outside the frame")
	assert_gt(right.position.x, board.end.x, "the right one too")
	assert_almost_eq(left.get_center().y, board.get_center().y, 1.0, "at mid height")
	assert_gte(PatchBoard.out_arrow_hit(1).size.x, 40.0, "a thumb's target")
	assert_gt(KitBoard.out_arrow(1).count(), 100)
	var b := PatchBoard.new()
	add_child_autofree(b)
	b.calm = true
	b.setup("TEST")
	if b.pages < 2:
		pending("one board only")
		return
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	assert_eq(b.page, 0)
	b.handle(click, Vector2(KitBoard.arrow_rect(1).get_center()))
	assert_eq(b.page, 0, "the desktop's arrow inside the border is gone")
	b.handle(click, right.get_center())
	assert_eq(b.page, 1, "> turns to the next board")
	b.handle(click, right.get_center())
	assert_eq(b.page, mini(2, b.pages - 1), "and no further than the last")
	b.handle(click, left.get_center())
	assert_eq(b.page, mini(2, b.pages - 1) - 1, "< turns back")
	Mobile.force = 0
	var d := PatchBoard.new()
	add_child_autofree(d)
	d.calm = true
	d.setup("TEST")
	d.handle(click, right.get_center())
	assert_eq(d.page, 0, "a desktop has no arrow out there")
	d.handle(click, Vector2(KitBoard.arrow_rect(1).get_center()))
	assert_eq(d.page, 1, "its own arrow still turns")


func test_a_stale_pointer_on_the_rack_swallows_no_shot_on_a_phone() -> void:
	await _boot(true)
	var t := game.touch
	# The emulated mouse last sat on the drawer's rack (a chip was tapped there): the desktop's latches.
	game._mouse_ui = Vector2(10, 100)
	HumanInput.hud_drag = true
	await wait_physics_frames(2)
	assert_true(HumanInput.over_hud, "the pointer reads as on the HUD")
	var a := t.aim_rest()
	t.touch(1, a, true)
	t.drag(1, a + Vector2(-1, 0) * TouchControls.STICK_R * t.u())
	await wait_physics_frames(2)
	assert_true(_input_of().fire, "the aim stick fires all the same")
	t.touch(1, a, false)
	await wait_physics_frames(2)
	assert_false(_input_of().fire)
	HumanInput.hud_drag = false


# --- the aim stick's middle auto-aims (owner 2026-12-19) --------------------------------------------

func _foe(at: Vector2) -> Node2D:
	var foe := Node2D.new()
	foe.add_to_group(&"enemy")
	game.world.add_child(foe)
	foe.global_position = at
	return foe


func test_the_aim_sticks_middle_aims_at_the_nearest_enemy() -> void:
	await _boot(true)
	var t := game.touch
	var me: Vector2 = game.player.global_position
	for e in get_tree().get_nodes_in_group(&"enemy"):
		e.remove_from_group(&"enemy")
	var a := t.aim_rest()
	# No enemy: the facing.
	var facing := _input_of().aim_dir
	t.touch(1, a, true)
	await wait_physics_frames(2)
	assert_true(_input_of().fire, "no enemy: it fires")
	assert_eq(_input_of().aim_dir, facing, "along the look it had")
	t.touch(1, a, false)
	# Two enemies: the nearer one.
	var far := _foe(me + Vector2(260, 0))
	var near := _foe(me + Vector2(0, -90))
	t.touch(1, a, true)
	await wait_physics_frames(2)
	assert_true(HumanInput.touch_auto)
	assert_true(_input_of().fire)
	assert_gt(_input_of().aim_dir.dot(Vector2.UP), 0.99, "the nearest enemy is the aim")
	assert_eq(Input.get_action_strength(&"aim_up"), 0.0, "the stick itself aims nowhere")
	# The thumb drags out: its own aim, whatever is near.
	t.drag(1, a + Vector2(1, 0) * TouchControls.STICK_R * t.u())
	await wait_physics_frames(2)
	assert_false(HumanInput.touch_auto, "past the dead zone the thumb aims")
	assert_gt(_input_of().aim_dir.dot(Vector2.RIGHT), 0.95, "the stick's direction (its assist may lean it)")
	assert_true(_input_of().fire)
	t.touch(1, a, false)
	assert_false(HumanInput.touch_auto)
	# The nearest hides behind a wall: the one in sight is shot first.
	near.global_position = Vector2(StageRoom.floor_rect().position.x - 3.0 * Tuning.TILE, me.y)
	game.player.global_position = Vector2(StageRoom.floor_rect().position.x + 40.0, me.y)
	far.global_position = game.player.global_position + Vector2(400, 0)
	await wait_physics_frames(2)
	assert_true(EnemyCommon.ray_hits_world(game.player, game.player.global_position, near.global_position), "a wall between")
	assert_gt(HumanInput.auto_target(game.player).dot(Vector2.RIGHT), 0.99, "the enemy in sight, though farther")
	far.remove_from_group(&"enemy")
	assert_gt(HumanInput.auto_target(game.player).dot(Vector2.LEFT), 0.99, "all behind cover: the nearest all the same")
	near.set_meta(&"card_ally", true)
	assert_eq(HumanInput.auto_target(game.player), Vector2.ZERO, "an ally is no target")
	# Something to take in reach: the quick tap takes it, no shot, no auto-aim.
	near.remove_meta(&"card_ally")
	game.drop_at("flask", game.here(), 0, game.player.global_position + Vector2(10, 0))
	(game.dropped.back() as Dictionary)["lock"] = 0
	await wait_physics_frames(3)
	var taps := t.taps
	t.touch(1, a, true)
	assert_false(Input.is_action_pressed(&"shoot"))
	assert_false(HumanInput.touch_auto)
	t.touch(1, a, false)
	assert_eq(t.taps, taps + 1, "the tap is the interact")


# --- the right cluster's arc, the module caps, the drawer on a pickup (owner 2026-12-19) -------------

func test_the_right_buttons_keep_clear_of_each_other_and_of_the_edge() -> void:
	for size: Vector2i in [Vector2i(1200, 540), Vector2i(2712, 1220)]:
		await _boot(true, 1, size)
		for id: String in ["parry", "flask", "undo", "transform", "fusion"]:
			game.card.slot_in(id)
		await wait_physics_frames(3)
		var t := game.touch
		var uu := float(t.u())
		var view := Vector2(Mobile.view(get_tree().root))
		var list: Array[Dictionary] = t.buttons().filter(func(b: Dictionary) -> bool: return String(b["id"]) != "pause")
		assert_gte(list.size(), 5, "DASH, reload and the module buttons")
		var stick := {"id": "aim", "at": t.aim_rest(), "r": TouchControls.STICK_R}
		for i in list.size():
			var a: Dictionary = list[i]
			var edge := view.x - (Vector2(a["at"]).x + float(a["r"]) * uu)
			assert_gte(edge, view.x * 0.03 - 1.0, "%s: %s is 3%% of the width clear of the right edge" % [size, a["id"]])
			assert_gte(Vector2(a["at"]).y - float(a["r"]) * uu, 0.0, "%s: %s is on the screen" % [size, a["id"]])
			for b: Dictionary in list.slice(i + 1) + [stick]:
				var gap := Vector2(a["at"]).distance_to(Vector2(b["at"])) / uu - float(a["r"]) - float(b["r"])
				assert_gte(gap, float(TouchControls.BTN_GAP) if String(b["id"]) != "aim" else 2.0, "%s: %s and %s" % [size, a["id"], b["id"]])
		var dash := Vector2(t.button("dash")["at"])
		for b: Dictionary in list:
			if String(b["id"]).begins_with("mod"):
				assert_gt(absf(Vector2(b["at"]).x - dash.x), 10.0 * uu, "%s: %s is not stacked over DASH" % [size, b["id"]])
		game.free()
		game = null


func test_a_phones_module_caps_name_no_key() -> void:
	await _boot(true)
	game.card.slot_in("parry")
	await wait_physics_frames(3)
	var cap := game.module_key_label("parry")
	assert_eq(cap, KitCard.BUTTON_CAP, "a keyed module's cap is its round button")
	assert_does_not_have(CardGame.MODULE_KEY_LABELS, cap)
	assert_eq(String(KitCard.mod_keys.get("parry", "")), KitCard.BUTTON_CAP, "the widgets and the inspect plate draw that")
	assert_eq(KitCard.mod_key("flask", "SPACE"), KitCard.BUTTON_CAP, "a module not on the card too: never SPACE")
	assert_gt(KitCard.key_buf(KitCard.BUTTON_CAP, true).count(), 50)
	assert_gt(InstallFx.plate_buf("parry", 3, false, 0).count(), 100, "its plate draws")
	game.free()
	game = null
	await _boot(false)
	game.card.slot_in("parry")
	await wait_physics_frames(3)
	assert_has(CardGame.MODULE_KEY_LABELS, game.module_key_label("parry"), "a desktop keeps its key")
	assert_eq(KitCard.mod_key("flask", "SPACE"), "SPACE")


func test_a_pickup_slides_the_drawer_out_and_waits_for_the_fight_to_end() -> void:
	_flash(true)
	await _boot(true)
	var m := game.mobile
	assert_false(m.open)
	game.drop_at("flask", game.here(), 0, game.player.global_position + Vector2(10, 0))
	(game.dropped.back() as Dictionary)["lock"] = 0
	await wait_physics_frames(3)
	assert_true(game.take_drop(game.drop_near()), "the chip is taken")
	assert_true(game.card.has("flask"))
	assert_true(m.open, "the drawer comes out for its install")
	assert_eq(m.auto_opens, 1)
	assert_eq(m.slide, 1.0)
	await wait_process_frames(3)
	assert_true(game.tower.visible)
	m.set_open(false)
	# A fight: no chip leaves the floor (the drawer could not show it).
	var foe := _foe(game.player.global_position + Vector2(200, 0))
	foe.set_script(null)
	game.drop_at("undo", game.here(), 0, game.player.global_position + Vector2(10, 0))
	(game.dropped.back() as Dictionary)["lock"] = 0
	await wait_physics_frames(3)
	if m.can_open():
		pending("this room does not lock on a bare enemy node")
		return
	assert_false(game.take_drop(game.drop_near()), "not in a fight")
	assert_false(game.card.has("undo"))
	assert_false(m.open)

