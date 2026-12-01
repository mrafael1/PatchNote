extends GutTest
## M64.15 (owner feedback 2026-12-01, eight points): no hot-reload row between S2 and S3; the true
## mascot rides the dragged camera and reacts; P3's pieces come loose from where the game shows them
## (no pile); a column's camera is level with its bubble and its genre piece is stacked; the panel's
## style is a switch on it (no two-card question); the genre's slot is placed before the tryouts and
## previews a genre; the Auto tryout has 40 enemies and a quicker spawner.

const S1 := &"s1_01_move"
const S2 := &"s1_02_enemies"
const S3 := &"s1_03_shooting"
const S8 := &"s2_02_day_one"
const GENRE_HUD := &"s1_genre_hud"
const TEST_LOG := "user://m64_15_test/t.jsonl"
const HUD_KEYS: Array[String] = ["hud_layout", "hud_at_hp", "hud_at_count", "hud_at_dash", "hud_at_ammo", "hud_genre_ui", "hud_panel_look"]

var _was: ArtSkin


func before_each() -> void:
	_was = Skins.current
	Telemetry.log_path = TEST_LOG
	SaveGame.go_inert()
	_reset()


func after_each() -> void:
	await wait_physics_frames(2)
	Main.carried_lines.clear()
	Main.clear_start()
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	if FileAccess.file_exists(TEST_LOG):
		DirAccess.remove_absolute(TEST_LOG)
	RunState.clear_pauses()
	CampaignDB.active = false
	CampaignDB.jumped = false
	SaveGame.set_setting("reduce_flashing", false)
	SaveGame.go_inert()
	_reset()
	RunState.invincible = false
	RunState.reset(0)
	RunState.world = null
	Skins.use(_was)
	HudStyle.apply_session(&"")


func _reset() -> void:
	for key in HUD_KEYS:
		Settings.set_value(key, 0)


func _hosted(id: StringName, path := &"") -> GameHost:
	SaveGame.go_inert()
	if path != &"":
		assert_true(CampaignDB.answer_fork(&"fork_path", path))
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(id))
	Main.next_seed = 7
	var g: Main = load("res://main.tscn").instantiate()
	var h := GameHost.host_for_tools(g)
	add_child_autofree(h)
	if g.stage_card != null:
		g.stage_card.skip()
	await wait_physics_frames(2)
	RunState.invincible = true
	h.skip_handoff()
	await wait_physics_frames(2)
	return h


func _pixel(h: GameHost, style: StringName) -> CabinetFrame:
	Skins.use(Skins.pixel())
	for e in get_errors():
		if e.contains_text("Camera2D overridden to physics process mode"):
			e.handled = true
	HudStyle.apply_session(style)
	h.relayout(Vector2(1600, 900))
	var cab := h.rail as CabinetFrame
	cab.refresh()
	await wait_process_frames(2)
	return cab


# --- 1. No hot-reload row between S2 and S3 ---------------------------------------------------------

func test_only_s3_starts_without_the_hot_reload_row() -> void:
	for s in CampaignDB.campaign.sessions:
		assert_eq(s.quiet_start, s.id == S3, "%s" % s.id)
	SaveGame.set_campaign_position(CampaignDB.index_of(S3), S3)
	assert_true(GameHost.quiet_next(), "the swap into S3 prints no row")
	SaveGame.set_campaign_position(CampaignDB.index_of(S2), S2)
	assert_false(GameHost.quiet_next(), "the swap into S2 still prints it")


# --- 8. The Auto tryout ----------------------------------------------------------------------------

func test_the_auto_tryout_has_40_enemies_and_spawns_quicker() -> void:
	for id: StringName in [&"s1_tryout_1", &"s1_tryout_2", &"s1_tryout_3"]:
		var t := CampaignDB.get_session(id)
		assert_eq(t.enemy_total_for(&"auto"), 40, "%s: auto" % id)
		assert_eq(t.spawn_rate_for(&"auto"), 0.9)
		assert_eq(t.enemy_total_for(&"arsenal"), 15, "arcade as it was")
		assert_eq(t.enemy_total_for(&"survival"), 13, "survival as it was")
		assert_eq(t.spawn_rate_for(&"arsenal"), 0.45)
		assert_eq(t.spawn_rate_for(&"survival"), 0.45)
	assert_eq(CampaignDB.get_session(S8).spawn_rate_for(&"auto"), CampaignDB.get_session(S8).spawn_rate, "no table: the session's own rate")


# --- 2. The mascot in the dragged camera -----------------------------------------------------------

func _seat(setup: HudSetup) -> void:
	setup.step = HudSetup.LAYOUT
	setup.cam_at = setup.cam_home()
	setup._cam_reset()
	setup.cam_held = true
	setup._cam_picked()


func test_the_carried_ai_reacts_to_the_hand() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	var h := await _hosted(S8)
	var cab := await _pixel(h, HudStyle.PLAYER)
	var setup: HudSetup = cab.setup
	_seat(setup)
	setup.seat_step(1.0 / 60.0)
	assert_eq(setup.cam_face, &"surprised", "picked up: a surprised wobble")
	for i in 40:
		setup.seat_step(1.0 / 60.0)
	assert_eq(setup.cam_face, &"idle", "held still: calm")
	# Too fast: dizzy.
	setup.cam_at += Vector2(120, 0) * cab.s()
	setup.seat_step(1.0 / 60.0)
	assert_eq(setup.cam_face, &"panic", "moved too fast: alarmed")
	assert_ne(setup.cam_tilt, 0.0, "and it sways")
	assert_false(setup.said.has(HudSetup.A_CAM_SHAKE), "one fast move is not a shake")
	# Shaken: left, right, left, right.
	for i in 6:
		setup.cam_at += Vector2(-120 if i % 2 == 0 else 120, 0) * cab.s()
		setup.seat_step(1.0 / 60.0)
	assert_true(setup.said.has(HudSetup.A_CAM_SHAKE), "shaken: it says so")
	# Left hanging.
	for i in 8:
		setup.seat_step(1.0)
	assert_true(setup.said.has(HudSetup.A_CAM_HANG), "left hanging: it asks to be put down")
	assert_eq(setup.cam_face, &"worried")
	# The real body rides the camera, wearing the face.
	setup.body_carried = setup._carry_body()
	assert_true(setup.body_carried, "the frame's own body is in the hand, not a stand-in")
	assert_eq(cab.blob.get(&"mood_override"), &"worried")
	assert_true(setup.cam_rect().grow(4.0).encloses(Rect2(cab.blob.position, cab.blob.size)), "inside the dragged camera")
	# Dropped on a seat: happy while it settles.
	assert_true(setup.drop_cam(HudStyle.BOTTOM))
	assert_eq(setup.cam_face, &"happy", "seated: happy")
	setup.seat_step(HudSetup.CAM_SETTLE_S + 0.1)
	assert_eq(setup.cam_face, &"", "then its own face again")


func test_the_carried_ai_never_sways_under_reduce_flashing() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	var h := await _hosted(S8)
	var cab := await _pixel(h, HudStyle.PLAYER)
	var setup: HudSetup = cab.setup
	SaveGame.set_setting("reduce_flashing", true)
	_seat(setup)
	for i in 6:
		setup.cam_at += Vector2(-120 if i % 2 == 0 else 120, 0) * cab.s()
		setup.seat_step(1.0 / 60.0)
		assert_eq(setup.cam_tilt, 0.0, "no motion")
	assert_eq(setup.cam_face, &"panic", "the face still shows it")
	setup.cam_held = false
	setup.step = HudSetup.IDLE


# --- 3. No pile: the pieces come loose where the game shows them -----------------------------------

func test_p3_pieces_show_in_place_then_come_loose() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	var h := await _hosted(S8)
	var cab := await _pixel(h, HudStyle.PLAYER)
	var setup: HudSetup = cab.setup
	HudStyle.hide(HudStyle.HP)
	HudStyle.hide(HudStyle.COUNT)
	setup.begin_arrange(HudBeats.PLAYER, [HudStyle.HP, HudStyle.COUNT] as Array[StringName])
	assert_true(HudStyle.shown(HudStyle.HP) and HudStyle.shown(HudStyle.COUNT), "first they show where the game shows them")
	assert_eq(setup.tray.size(), 0, "no pile")
	cab.refresh()
	await wait_process_frames(2)
	var was := setup.piece_box(HudStyle.HP).get_center()
	setup._arrange_step(HudSetup.DETACH_S + 0.05)
	assert_eq(setup.tray, [HudStyle.HP] as Array[StringName], "the life comes loose")
	assert_false(HudStyle.shown(HudStyle.HP), "it left its place")
	assert_almost_eq(setup.tray_slots()[HudStyle.HP], was, Vector2(2, 2), "it starts from where it was shown")
	setup._arrange_step(HudSetup.FALL_S + 0.1)
	var lies: Vector2 = setup.tray_slots()[HudStyle.HP]
	assert_gt(lies.y, was.y + 40.0 * cab.s(), "and falls a little")
	assert_true(setup.view_rect().has_point(lies), "it lies in the view")
	assert_eq(setup.piece_at(lies), HudStyle.HP, "picked up from there")
	for i in 20:
		setup._arrange_step(0.5)
	assert_eq(setup.tray.size(), 2)
	assert_gt((setup.tray_slots()[HudStyle.COUNT] as Vector2).distance_to(lies), 100.0 * cab.s(), "never one on another")
	SaveGame.set_setting("reduce_flashing", true)   # the drop lands at once
	setup.pick_up(HudStyle.HP, lies)
	assert_true(setup.drop_at(HudStyle.PLATE_TR))
	assert_eq(HudStyle.place(HudStyle.HP), HudStyle.PLATE_TR)
	setup.end_arrange()


# --- 5. The panel's style is a switch ---------------------------------------------------------------

func test_the_panel_style_is_a_switch_while_the_hud_is_customized() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	var h := await _hosted(S8)
	var cab := await _pixel(h, HudStyle.PANEL)
	var setup: HudSetup = cab.setup
	assert_false(setup.style_switch_on(), "nothing is being customized: no switch")
	setup.begin_arrange(HudBeats.PLAYER, [HudStyle.HP, HudStyle.COUNT] as Array[StringName])
	await wait_process_frames(2)
	assert_eq(setup.step, HudSetup.ARRANGE)
	assert_true(setup.style_switch_on(), "pieces in the panel, a pass open: the switch is on it")
	var cs := setup.style_chips()
	assert_eq(cs.size(), 2)
	assert_false(cs[0].intersects(cs[1]))
	assert_false(cs[0].intersects(cab.layout.vitals as Rect2), "beside the panel's box, not over it")
	assert_true(setup.switch_press(cs[1].get_center()))
	assert_eq(HudStyle.panel_look(), HudStyle.CAMCORDER)
	assert_eq(setup.step, HudSetup.ARRANGE, "no interruption: the pass is still open")
	assert_false(get_tree().paused)
	assert_true(setup.switch_press(setup.style_chips()[0].get_center()), "and back, as often as wanted")
	assert_eq(HudStyle.panel_look(), HudStyle.HEARTS)
	setup.end_arrange()
	assert_false(setup.style_switch_on(), "the pass closed: the switch is gone")


# --- 6. The genre's slot ----------------------------------------------------------------------------

func test_the_slot_previews_survival_and_switches() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	var h := await _hosted(GENRE_HUD)
	assert_eq(RunState.live_path(), &"", "no genre runs")
	var cab := await _pixel(h, HudStyle.PLAYER)
	var setup: HudSetup = cab.setup
	assert_eq(cab.path_kind(), &"")
	setup.slot_mode = true
	setup.begin_arrange(HudSetup.GENRE_FORK, [HudSetup.GENRE_PIECE] as Array[StringName])
	assert_false(setup.preview_on(), "not placed yet: nothing previewed")
	setup._arrange_step(HudSetup.DETACH_S + 0.05)
	assert_eq(setup.tray, [HudSetup.GENRE_PIECE] as Array[StringName])
	assert_eq(setup._genre_label(), HudSetup.SLOT_LABEL)
	SaveGame.set_setting("reduce_flashing", true)   # the drop lands at once
	setup.pick_up(HudSetup.GENRE_PIECE, setup.tray_slots()[HudSetup.GENRE_PIECE])
	assert_true(setup.drop_at(HudStyle.IN_PANEL))
	assert_true(setup.preview_on(), "placed: the slot previews a genre")
	assert_true(setup.said.has(HudSetup.SLOT_PLACED))
	await wait_process_frames(2)
	cab.refresh()
	assert_eq(cab.path_kind(), &"ammo", "survival's piece by default")
	assert_eq(cab.live_kind, &"", "the game itself has no genre")
	assert_true(setup.slot_switch_on())
	var ks := setup.slot_chips()
	assert_eq(ks.size(), 3)
	assert_true(setup.switch_press(ks[1].get_center()))
	await wait_process_frames(2)
	cab.refresh()
	assert_eq(cab.path_kind(), &"hand", "the switch shows arcade's")
	setup.set_preview(&"items")
	await wait_process_frames(2)
	cab.refresh()
	assert_eq(cab.path_kind(), &"items", "and auto's")
	setup.end_arrange()
	assert_false(setup.slot_switch_on(), "the pass closed: no switch")
	setup.slot_mode = false
	await wait_process_frames(2)
	cab.refresh()
	assert_eq(cab.path_kind(), &"", "no slot: no preview")


# --- 4. Columns -------------------------------------------------------------------------------------

func test_a_columns_camera_is_level_with_its_bubble() -> void:
	for id: StringName in [HudStyle.SIDE, HudStyle.LEFT]:
		var c := CabinetLayout.layout_for(Vector2(1600, 900), false, id)
		assert_almost_eq((c.host as Rect2).get_center().y, (c.cap as Rect2).get_center().y, 12.0, "%s" % id)
		assert_eq((c.column as Rect2).end.y, 888.0, "%s: still down to the cabinet's bottom" % id)


func test_a_genre_piece_in_a_column_is_stacked_for_each_genre() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	var w := float(CabinetLayout.COL_DOCK_ART) * CabinetLayout.ART
	for path: StringName in [&"path_arsenal", &"path_auto", &"path_survival"]:
		SaveGame.go_inert()
		_reset()
		var h := await _hosted(S8, path)
		HudStyle.set_layout(HudStyle.SIDE)
		var cab := await _pixel(h, HudStyle.PLAYER)
		HudStyle.set_layout(HudStyle.SIDE)
		HudStyle.set_genre_ui(HudStyle.IN_PANEL)
		cab.refresh()
		await wait_process_frames(3)
		var kind := cab.path_kind()
		var room := cab.column_dock()
		assert_eq(room.x, w, "%s: the column's narrow dock" % path)
		assert_lt(room.x, 300.0, "%s: far narrower than the band's row (414)" % path)
		var col := cab.layout.column as Rect2
		var a := cab.art()
		match kind:
			&"hand":
				var r0 := cab.dock.slot_rect(0)
				var r1 := cab.dock.slot_rect(1)
				assert_eq(r0.position.x, r1.position.x, "arcade: the slots one over the other")
				assert_gte(r1.position.y, r0.end.y - a, "arcade: stacked")
				assert_true(col.encloses(r0) and col.encloses(r1), "arcade: inside the column")
				assert_true(col.grow(1.0).encloses(cab.dock.pack_rect()), "arcade: the boosters inside the column")
			&"items":
				for r: Rect2 in cab.auto_dock.tile_rects().values():
					assert_true(col.grow(1.0).encloses(r), "auto: every cartridge inside the column")
				assert_eq(cab.xp_place().mode, &"fold", "auto: the bar folds")
				assert_lte(float(cab.xp_place().w) * a, col.size.x, "auto: the bar fits the column")
			&"ammo":
				var rs := cab.survival_dock.tile_rects()
				assert_gte((rs[&"rounds"] as Rect2).position.y, (rs[&"gun"] as Rect2).end.y, "survival: the rounds under the gun")
				for r: Rect2 in rs.values():
					assert_true(col.grow(1.0).encloses(r), "survival: every tile inside the column")
			_:
				fail_test("%s has no dock" % path)
		h.queue_free()
		await wait_physics_frames(3)


## The real flow: the newcomer's chapter with no genre opens the genre pass as the slot's pass, the
## slot is placed and confirmed, and the preview stays through the last ask.
func test_the_slots_pass_runs_in_the_chapter_before_the_tryouts() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	SaveGame.set_setting("reduce_flashing", true)
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(GENRE_HUD))
	SaveGame.ship(&"look_pixel", &"patch")
	Main.next_seed = 7
	var g: Main = load("res://main.tscn").instantiate()
	var h := GameHost.host_for_tools(g)
	add_child_autofree(h)
	await wait_physics_frames(2)
	h.skip_handoff()
	h.relayout(Vector2(1600, 900))
	await wait_process_frames(3)
	for e in get_errors():
		if e.contains_text("Camera2D overridden to physics process mode"):
			e.handled = true
	var cab := h.rail as CabinetFrame
	assert_true(cab.on)
	var setup: HudSetup = cab.setup
	setup.force = true
	for f in 1500:
		if g.flow_asks.is_open():
			break
		await wait_physics_frames(1)
	assert_true(g.flow_asks.is_open(), "the pass opens")
	assert_eq(g.flow_asks.fork.id, HudBeats.GENRE)
	assert_string_contains(g.flow_asks.question_of(g.flow_asks.fork), "new gameplay")
	await wait_process_frames(2)
	assert_eq(setup.step, HudSetup.ARRANGE)
	assert_true(setup.slot_mode, "no genre is live: it places the slot")
	for f in 400:
		if setup.tray.size() == 1:
			break
		await wait_process_frames(1)
	assert_eq(setup.tray, [HudSetup.GENRE_PIECE] as Array[StringName], "one piece: the slot")
	assert_false(g.chat_ask.is_open(), "no CONFIRM while the slot waits")
	setup.pick_up(HudSetup.GENRE_PIECE, setup.tray_slots()[HudSetup.GENRE_PIECE])
	assert_true(setup.drop_at(HudStyle.STRIP))
	await wait_process_frames(3)
	assert_eq(HudStyle.genre_ui(), HudStyle.STRIP)
	assert_eq(cab.path_kind(), &"ammo", "survival's piece previewed in the slot")
	assert_eq(RunState.live_path(), &"", "and still no genre in the game")
	assert_true(g.chat_ask.is_open(), "placed: the CONFIRM")
	g.chat_ask.press(0)
	for f in 900:
		if g.flow_asks.is_open() and g.flow_asks.fork.id == HudBeats.CHECK:
			break
		await wait_physics_frames(1)
	assert_eq(g.flow_asks.fork.id, HudBeats.CHECK, "then the last ask")
	await wait_process_frames(3)
	assert_eq(cab.path_kind(), &"ammo", "the preview stays while the HUD is checked")
