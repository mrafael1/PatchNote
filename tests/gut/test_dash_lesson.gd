extends GutTest
## M64.6 (PLAN v10.3 0.15.1 items 4-5): no dash choice in the flow. The dash's chapter (s1_dash, G5)
## is off the road on both roads (kept as data for jumps and older saves); fork_dash and
## fork_dash_aim are asked nowhere on the road. The basic dash (classic, where you move) is taught
## in P3, the player HUD pass, on both roads: "oh. i forgot to tell you about the dash.", the ship
## (fork_dash answered, one patch), "shift or right click. go on, try it.", a dash or a few seconds,
## then "where do you want it?" and its piece joins P3's tray; CONFIRM only after that. FLAT plays
## the same lesson at the look chapter's end. An older save that picked its dash keeps it.

const S3 := &"s1_03_shooting"
const LOOK1 := &"s1_look"
const LOOK_LATE := &"s1_look_late"
const LOOK2 := &"s2_look"
const GENRE := &"s1_genre"
const DASH := &"s1_dash"
const ENEMIES := &"s1_enemies"
const SHOW := &"s1_genre_show"
const FINALE := &"s2_06_finale"
const BASICS: Array[StringName] = [&"s1_00_nothing", &"s1_01_move", &"s1_02_enemies", S3]
const TEST_LOG := "user://m64_6_test/t.jsonl"
const KEYS := ["hud_layout", "hud_at_hp", "hud_at_count", "hud_at_dash", "hud_at_ammo", "hud_genre_ui", "hud_panel_look"]
## What each chapter ships when it is done (its asks' picks; a P3 chapter's lesson ships the dash).
const PICKS := {
	&"s1_genre": [&"path_arsenal"], &"s1_enemies": [&"enemy_tank"], &"s1_look": [&"look_pixel"],
	&"s1_look_late": [&"look_pixel"], &"s2_look": [&"look_pixel"],
}

var _was: ArtSkin


func before_each() -> void:
	_was = Skins.current
	Telemetry.log_path = TEST_LOG
	SaveGame.go_inert()
	for key in KEYS:
		Settings.set_value(key, 0)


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
	SaveGame.go_inert()
	for key in KEYS:
		Settings.set_value(key, 0)
	RunState.invincible = false
	RunState.reset(0)
	RunState.world = null
	HumanInput.hud_drag = false
	Skins.use(_was)
	HudStyle.apply_session(&"")


func _quiet() -> void:
	for e in get_errors():
		if e.contains_text("Camera2D overridden to physics process mode"):
			e.handled = true


## Completes session `id` as the game would: its picks, and a P3 chapter's lesson ships the dash.
func _done(id: StringName, road := &"") -> void:
	var list: Array[Change] = []
	var ids: Array = PICKS.get(id, [])
	if id == S3 and road != &"":
		ids = [road]
	for c: StringName in ids:
		list.append(ChangeDB.get_change(c))
	var s := CampaignDB.get_session(id)
	if DashLesson.teaches(s) and not Unlocks.answer(&"fork_dash"):
		CampaignDB.answer_fork(&"fork_dash", DashLesson.BASIC)
	CampaignDB.complete(s, list[0] if not list.is_empty() else null, list.slice(1))


func _walk(road: StringName, stop: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for i in 30:
		var s := CampaignDB.current()
		if s == null or s.id == stop:
			break
		out.append(s.id)
		_done(s.id, road)
	return out


func _game(id: StringName) -> Main:
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(id))
	Main.next_seed = 7
	var game: Main = load("res://main.tscn").instantiate()
	add_child_autofree(game)
	await wait_physics_frames(1)
	return game


func _hosted(id: StringName) -> Array:
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(id))
	Main.next_seed = 7
	var g: Main = load("res://main.tscn").instantiate()
	var h := GameHost.host_for_tools(g)
	add_child_autofree(h)
	await wait_physics_frames(2)
	RunState.invincible = true
	h.skip_handoff()
	h.relayout(Vector2(1600, 900))
	return [g, h]


func _until_open(g: Main, frames := 600) -> int:
	for f in frames:
		if g.flow_asks.is_open():
			return f
		await wait_physics_frames(1)
	return -1


func _until_fork(g: Main, id: StringName, frames := 900) -> bool:
	for f in frames:
		if g.flow_asks.is_open() and g.flow_asks.fork != null and g.flow_asks.fork.id == id:
			return true
		await wait_physics_frames(1)
	return false


func _answer(g: Main, id: StringName) -> void:
	assert_true(g.flow_asks.answer_id(id), "%s can be picked" % id)
	await wait_physics_frames(1)


func _land_out(g: Main) -> void:
	RunState.invincible = true
	await wait_physics_frames(2)
	g.run_loop.goal_clock += 60.0
	for i in 40:
		await wait_physics_frames(2)
		for e in get_tree().get_nodes_in_group(&"enemy"):
			if is_instance_valid(e) and not e.is_queued_for_deletion():
				var hl := Component.find(e, Health) as Health
				if hl != null:
					hl.kill(DamageInfo.make(999.0, &"projectile", &"player"))
		if not g.look_beats.busy() and RunLoop.enemies_left() == 0:
			break
	await wait_physics_frames(2)


## A tool's look chapter walked to its P3 (Pixel, liked, P2 confirmed): P3 is the open ask.
func _to_p3(g: Main) -> void:
	assert_gte(await _until_open(g), 0)
	await _answer(g, &"look_pixel")
	_quiet()
	await _land_out(g)
	_quiet()
	assert_gte(await _until_open(g), 0)
	await _answer(g, &"like_yes")
	assert_true(await _until_fork(g, HudBeats.BASE))
	await _answer(g, &"hud_base_done")
	assert_true(await _until_fork(g, HudBeats.PLAYER))


func _said(g: Main) -> Array:
	var out: Array = g.session_runner.said.duplicate()
	for l in g.session_runner.queued_lines():
		out.append(l.text)
	return out


# --- The data and the road ---------------------------------------------------------------------

func test_no_dash_ask_on_either_road_and_the_dash_chapter_is_off_it() -> void:
	assert_eq(CampaignDB.problems(), [] as Array[String])
	var dash := CampaignDB.get_session(DASH)
	assert_true(dash.off_road, "G5 left the road")
	assert_eq(dash.problems(), [] as Array[String], "kept whole for jumps and older saves")
	assert_not_null(ChangeDB.get_fork(&"fork_dash"), "fork_dash stays as data")
	assert_not_null(ChangeDB.get_fork(&"fork_dash_aim"), "fork_dash_aim stays as data")
	assert_false(&"dash" in CampaignDB.get_session(LOOK_LATE).basics, "the gameplay road's look has no dash before its P3")
	assert_true(DashLesson.teaches(CampaignDB.get_session(LOOK1)) and DashLesson.teaches(CampaignDB.get_session(LOOK_LATE)))
	assert_false(DashLesson.teaches(CampaignDB.get_session(LOOK2)), "an older save's look chapter has its dash")
	assert_false(CampaignDB.get_session(GENRE).after_pick[0].contains("dash"), "G1 no longer promises a dash chapter")
	assert_false(ChangeDB.get_change(&"road_gameplay").pitch.contains("dash"))
	for road: StringName in [&"road_gameplay", &"road_assets"]:
		SaveGame.go_inert()
		CampaignDB.active = true
		var played := _walk(road, FINALE)
		var want: Array[StringName] = BASICS + ([GENRE, ENEMIES, LOOK_LATE, SHOW] as Array[StringName])
		if road == &"road_assets":
			want = BASICS + ([LOOK1, GENRE, ENEMIES, SHOW] as Array[StringName])
		assert_eq(played, want, "%s: no dash chapter" % road)
		for id in played:
			var asked := CampaignDB.get_session(id).asked_forks()
			assert_false(&"fork_dash" in asked or &"fork_dash_aim" in asked, "%s asks no dash" % id)
		assert_eq(Unlocks.take(&"fork_dash"), &"classic", "%s: the basic dash, taught in P3" % road)
		assert_false(ChangeDB.get_fork(&"fork_dash_aim").is_answered(), "no aim question: it goes where you move")
		assert_eq(Unlocks.dash_aim_answer(), &"move")


func test_the_dash_is_carried_only_after_its_p3() -> void:
	CampaignDB.active = true
	for id in BASICS:
		_done(id, &"road_gameplay")
	_done(GENRE)
	assert_eq(CampaignDB.current().id, ENEMIES, "the gameplay road: the genre, then the enemies")
	assert_false(&"dash" in CampaignDB.carried_basics(CampaignDB.get_session(ENEMIES)), "no dash before P3")
	_done(ENEMIES)
	assert_eq(CampaignDB.current().id, LOOK_LATE)
	assert_eq(CampaignDB.carried_basics(CampaignDB.get_session(LOOK_LATE)), [] as Array[StringName], "the look teaches it")
	var before := SaveGame.version()
	_done(LOOK_LATE)
	assert_eq(CampaignDB.carried_basics(CampaignDB.get_session(SHOW)), [&"dash"] as Array[StringName], "the show has it")
	assert_true(CampaignDB.taught_dash(CampaignDB.get_session(LOOK_LATE)))
	before.bump(&"patch")
	before.bump(&"patch")
	assert_eq(SaveGame.version().label(), before.label(), "the look's patch and the dash's own")
	assert_eq(TitleOdometer.start_version(SHOW).label(), SaveGame.version().label(), "the odometer folds the dash's patch")
	# The assets road: the look's P3 teaches it, so the genre and the enemies after it have it.
	SaveGame.go_inert()
	for id in BASICS:
		_done(id, &"road_assets")
	assert_eq(CampaignDB.current().id, LOOK1)
	assert_eq(CampaignDB.carried_basics(CampaignDB.get_session(LOOK1)), [] as Array[StringName])
	_done(LOOK1)
	assert_eq(CampaignDB.carried_basics(CampaignDB.get_session(GENRE)), [&"dash"] as Array[StringName])
	assert_eq(CampaignDB.carried_basics(CampaignDB.get_session(ENEMIES)), [&"dash"] as Array[StringName])


func test_an_old_save_with_a_picked_grapple_keeps_it() -> void:
	# An M64.5 gameplay-road save: the dash's chapter played (grapple, aim), standing at the enemies.
	CampaignDB.active = true
	for id in BASICS:
		_done(id, &"road_gameplay")
	_done(GENRE)
	CampaignDB.complete(CampaignDB.get_session(DASH), ChangeDB.get_change(&"dash_grapple"),
			[ChangeDB.get_change(&"dashdir_aim")] as Array[Change])
	assert_eq(CampaignDB.current().id, ENEMIES)
	assert_eq(CampaignDB.carried_basics(CampaignDB.get_session(ENEMIES)), [&"dash"] as Array[StringName])
	_done(ENEMIES)
	assert_eq(CampaignDB.carried_basics(CampaignDB.get_session(LOOK_LATE)), [&"dash"] as Array[StringName],
			"its look carries the grapple: no lesson")
	assert_false(CampaignDB.taught_dash(CampaignDB.get_session(LOOK_LATE)), "no extra patch in the fold")
	var g := await _game(LOOK_LATE)
	assert_not_null(g.dash_lesson)
	assert_false(DashLesson.needed(), "the dash is already here")
	assert_eq(Unlocks.dash_style(), &"grapple", "the pick is kept")
	assert_true(Unlocks.dash_aims())
	assert_eq(HudSetup.player_pieces(), [&"hp", &"count", &"dash"] as Array[StringName], "P3 offers its dash at once")
	if Skins.disabled:
		return
	await _to_p3(g)
	await wait_physics_frames(DashLesson.LINE_AT + DashLesson.SHIP_AFTER + 10)
	assert_eq(g.dash_lesson.state, DashLesson.IDLE, "no lesson")
	assert_gt(g.flow_asks.open_ticks, DashLesson.LINE_AT, "P3's clock runs")
	assert_eq(Unlocks.take(&"fork_dash"), &"grapple")


# --- The lesson in P3 (the sim) ----------------------------------------------------------------

func test_the_dash_ships_inside_p3_then_its_piece_is_offered() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	SaveGame.ship(&"road_gameplay", &"patch")
	var g := await _game(LOOK_LATE)
	assert_not_null(g.dash_lesson)
	assert_false(Unlocks.has_basic(&"dash"), "no dash when the look chapter starts")
	await _to_p3(g)
	assert_eq(g.dash_lesson.state, DashLesson.INTRO, "P3 opened: the lesson starts")
	assert_true(g.dash_lesson.holds_confirm())
	assert_false(g.chat_ask.is_open(), "no CONFIRM while the dash is taught")
	assert_false(g.flow_asks.answer(0), "P3 cannot be answered yet")
	var v0 := SaveGame.version()
	await wait_physics_frames(DashLesson.LINE_AT + 5)
	assert_true(_said(g).has(DashLesson.L_FORGOT), "oh. i forgot...")
	assert_false(Unlocks.has_basic(&"dash"), "said first, shipped after")
	assert_eq(g.flow_asks.open_ticks, 0, "P3's clock waits for the lesson")
	await wait_physics_frames(DashLesson.SHIP_AFTER)
	assert_true(Unlocks.has_basic(&"dash"), "the dash shipped live")
	assert_eq(Unlocks.take(&"fork_dash"), &"classic", "the basic dash, as fork_dash's answer")
	assert_eq(Unlocks.dash_style(), &"classic")
	assert_false(Unlocks.dash_aims(), "where you move")
	v0.bump(&"patch")
	assert_eq(SaveGame.version().label(), v0.label(), "its own patch")
	assert_true(_said(g).has(DashLesson.L_TRY))
	assert_eq(g.dash_lesson.state, DashLesson.TRY)
	assert_true(RunState.run_log.any(func(e: Dictionary) -> bool: return e.get("event") == &"dash_shipped"))
	# The player tries it: the AI goes on after the dash lands (not at the try's full wait).
	await wait_physics_frames(30)
	EventBus.player_dashed.emit()
	assert_eq(g.dash_lesson.dashes, 1)
	await wait_physics_frames(DashLesson.TRY_MIN + DashLesson.AFTER_DASH)
	assert_eq(g.dash_lesson.state, DashLesson.DONE, "a dash tried: the AI goes on")
	assert_true(_said(g).has(DashLesson.L_WHERE), "where do you want it?")
	assert_true(_said(g).find(DashLesson.L_FORGOT) < _said(g).find(DashLesson.L_TRY))
	assert_true(_said(g).find(DashLesson.L_TRY) < _said(g).find(DashLesson.L_WHERE))
	assert_false(g.dash_lesson.holds_confirm())
	await wait_physics_frames(2)
	assert_true(g.chat_ask.is_open(), "then P3's CONFIRM")
	g.chat_ask.press(0)
	await wait_physics_frames(2)
	assert_true(g.flow_asks.picks.any(func(c: Change) -> bool: return c.id == &"hud_player_done"))
	assert_eq(g.flow_asks.shipped_picks().map(func(c: Change) -> StringName: return c.id), [&"look_pixel"],
			"the dash shipped itself, not with the chapter's picks")


func test_with_no_dash_tried_the_ai_goes_on_after_a_few_seconds() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	SaveGame.ship(&"road_assets", &"patch")
	var g := await _game(LOOK1)
	await _to_p3(g)
	await wait_physics_frames(DashLesson.LINE_AT + DashLesson.SHIP_AFTER + 2)
	assert_eq(g.dash_lesson.state, DashLesson.TRY, "the assets road's P3 teaches it too")
	await wait_physics_frames(DashLesson.TRY_MAX - 20)
	assert_eq(g.dash_lesson.state, DashLesson.TRY, "it waits for a try")
	await wait_physics_frames(30)
	assert_eq(g.dash_lesson.state, DashLesson.DONE)
	# A tool answers TOOL_TICKS after the offer, not after P3 opened.
	assert_lt(g.flow_asks.open_ticks, 30, "its clock counts from the offer (TOOL_TICKS is 120)")


func test_the_dash_piece_joins_the_tray_after_it_ships() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	SaveGame.ship(&"road_gameplay", &"patch")
	SaveGame.set_setting("reduce_flashing", true)
	var gh := await _hosted(LOOK_LATE)
	var g: Main = gh[0]
	var h: GameHost = gh[1]
	assert_gte(await _until_open(g), 0)
	await _answer(g, &"look_pixel")
	_quiet()
	var cab := h.rail as CabinetFrame
	var setup: HudSetup = cab.setup
	setup.force = true
	await _land_out(g)
	_quiet()
	assert_gte(await _until_open(g), 0)
	await _answer(g, &"like_yes")
	assert_gte(await _until_open(g), 0)
	await wait_process_frames(2)
	setup.pick_layout(0)
	assert_true(await _until_fork(g, HudBeats.PLAYER))
	for f in 120:
		if setup.tray.size() == 2:
			break
		await wait_process_frames(1)
	assert_eq(setup.tray, [&"hp", &"count"] as Array[StringName], "life and kills first: no dash yet")
	setup.pick_up(&"hp", setup.tray_slots()[&"hp"])
	assert_true(setup.drop_at(HudStyle.PLATE_TR))
	setup.pick_up(&"count", setup.tray_slots()[&"count"])
	assert_true(setup.drop_at(HudStyle.ON_PLAYER))
	await wait_process_frames(3)
	assert_false(g.chat_ask.is_open(), "both placed, but the dash is still to come: no CONFIRM")
	assert_false(&"dash" in setup.arranging)
	for f in DashLesson.LINE_AT + DashLesson.SHIP_AFTER + DashLesson.TRY_MAX + 30:
		if g.dash_lesson.state == DashLesson.DONE:
			break
		await wait_physics_frames(1)
	assert_eq(g.dash_lesson.state, DashLesson.DONE)
	await wait_process_frames(2)
	setup._arrange_step(HudSetup.DETACH_S + 0.1)   # M64.15: it shows around the player, then comes loose
	assert_eq(setup.tray, [&"dash"] as Array[StringName], "the dash piece, loose once it shipped")
	assert_false(g.chat_ask.is_open(), "a piece waits: no CONFIRM")
	setup.pick_up(&"dash", setup.tray_slots()[&"dash"])
	assert_true(setup.drop_at(HudStyle.IN_PANEL))
	await wait_process_frames(3)
	assert_eq(HudStyle.place(&"dash"), HudStyle.IN_PANEL)
	assert_true(g.chat_ask.is_open(), "every piece placed: the CONFIRM")
	g.chat_ask.press(0)
	await wait_physics_frames(2)
	assert_true(g.flow_asks.picks.any(func(c: Change) -> bool: return c.id == &"hud_player_done"))
	assert_true(HudStyle.built())
	SaveGame.set_setting("reduce_flashing", false)


func test_flat_gets_the_dash_at_the_look_chapters_end() -> void:
	SaveGame.ship(&"road_assets", &"patch")
	var g := await _game(LOOK1)
	assert_gte(await _until_open(g), 0)
	await _answer(g, &"look_pixel")
	_quiet()
	await _land_out(g)
	assert_gte(await _until_open(g), 0)
	await _answer(g, &"like_no")
	assert_gte(await _until_open(g), 0)
	await _answer(g, &"look_flat")
	assert_true(HudBeats.PLAYER in g.flow_asks.skipped(), "FLAT: no P3")
	for f in LookBeats.CLOSE_TICKS + 120:
		if g.dash_lesson.state != DashLesson.IDLE:
			break
		await wait_physics_frames(1)
	assert_true(g.dash_lesson.flat, "the lesson plays where P3 would have been")
	assert_true(g.flow_asks.holding(), "the chapter waits for it")
	assert_false(Unlocks.has_basic(&"dash"))
	await wait_physics_frames(DashLesson.LINE_AT_FLAT + DashLesson.SHIP_AFTER + 2)
	assert_true(Unlocks.has_basic(&"dash"), "shipped")
	assert_eq(Unlocks.take(&"fork_dash"), &"classic")
	await wait_physics_frames(DashLesson.TRY_MAX + 2)
	assert_true(_said(g).has(DashLesson.L_FLAT))
	assert_false(_said(g).has(DashLesson.L_WHERE), "no HUD to place it in")
	assert_true(g.flow_asks.holding(), "a moment to try it")
	await wait_physics_frames(DashLesson.FLAT_TAIL + 5)
	assert_false(g.flow_asks.holding(), "then the chapter may end")
	assert_eq(g.flow_asks.state, FlowAsks.DONE)
