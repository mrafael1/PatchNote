extends GutTest
## M61 (PLAN v10 0.10.1 rule 5, 0.10.3 "Choice cards and tapes", X1): a flow chapter asks on its
## empty arena with a row of choice cards (ChoiceRow): static cards, one expanded at a time with
## its tape playing and the sim paused, a second action confirms; the answer lands on a sim tick
## (FlowAsks) and ships with the chapter. B6's chapter asks X1 (fork_road: ASSETS or GAMEPLAY,
## each with a tape) then the dash (fork_dash, fork_dash_aim), with no frozen debrief. Tapes
## (campaign/tapes/, tools/record_tape.gd) load and play in the flat and the Pixel look.

const S3 := &"s1_03_shooting"
const S4 := &"s1_04_level"
const TEST_LOG := "user://m61_test/t.jsonl"

var _host: GameHost
var _prev_scene: Node


func after_each() -> void:
	if _host != null and is_instance_valid(_host):
		get_tree().current_scene = _prev_scene
		_host.free()
	_host = null
	HumanInput.chat_open = false
	Main.carried_lines.clear()
	Main.clear_start()
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	if FileAccess.file_exists(TEST_LOG):
		DirAccess.remove_absolute(TEST_LOG)
	RunState.clear_pauses()
	CampaignDB.active = false
	CampaignDB.jumped = false
	GameHost.auto_beats = true
	GameHost.auto_play = false
	SaveGame.go_inert()
	SaveGame.set_setting("reduce_flashing", false)
	RunState.invincible = false
	RunState.reset(0)
	RunState.world = null


func _game(id: StringName) -> Main:
	Telemetry.log_path = TEST_LOG
	SaveGame.go_inert()
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(id))
	Main.next_seed = 7
	var game: Main = load("res://main.tscn").instantiate()
	add_child_autofree(game)
	await wait_physics_frames(1)
	return game


func _live(id: StringName) -> GameHost:
	Telemetry.log_path = TEST_LOG
	SaveGame.go_inert()
	SaveGame.set_campaign_beat(Opening.DONE_BEAT)
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(id))
	var g: Main = load("res://main.tscn").instantiate()
	var h := GameHost.host_for_tools(g)
	_host = h
	get_tree().root.add_child(h)
	_prev_scene = get_tree().current_scene
	get_tree().current_scene = h
	h.tools = false
	h.boot_start()
	await wait_physics_frames(2)
	return h


## B6's three: the gun lands, the three come, all three die. The arena is empty after.
func _kill_the_three(g: Main) -> void:
	RunState.invincible = true
	g.run_loop.goal_clock = 7.2
	await wait_physics_frames(3)
	for i in 3:
		var left := get_tree().get_nodes_in_group(&"enemy")
		if left.is_empty():
			break
		(Component.find(left[0], Health) as Health).kill(DamageInfo.make(99.0, &"projectile", &"player"))
		await wait_physics_frames(2)


## Waits (physics frames) until the asks have one open; frames waited, or -1.
func _until_open(g: Main, frames := 200) -> int:
	for f in frames:
		if g.flow_asks.is_open():
			return f
		await wait_physics_frames(1)
	return -1


# --- Tapes ------------------------------------------------------------------------------------

func test_every_tape_loads_and_plays_in_both_looks() -> void:
	var tapes := Tape.all()
	assert_gte(tapes.size(), 2, "the X1 cards' tapes are recorded")
	for t in tapes:
		assert_eq(t.problems(), [] as Array[String], "%s is whole" % t.id)
		assert_gt(t.frame_count(), 10, "%s has frames" % t.id)
		assert_gt(t.length(), 1.0)
		for look in [TapePlayer.FLAT, TapePlayer.PIXEL]:
			var p := TapePlayer.new()
			p.look = look
			p.size = Vector2(320, 180)
			p.tape = t
			add_child_autofree(p)
			await wait_process_frames(2)
			var first := p.last_frame
			assert_gte(first, 0, "%s drew in %s" % [t.id, look])
			p.t = t.length() * 0.5   # half way in: another frame
			p.queue_redraw()
			await wait_process_frames(2)
			assert_ne(p.last_frame, first, "%s plays (%s)" % [t.id, look])
			assert_gt(p.drawn_frames, 1)


func test_a_tape_loops_and_its_frames_hold_the_bodies() -> void:
	var t := Tape.named(&"fight")
	assert_not_null(t)
	assert_eq(t.frame_at(0.0), 0)
	assert_eq(t.frame_at(t.length() + 0.01), 0, "it loops")
	var kinds := {}
	for f in t.frame_count():
		for e in t.entities(f):
			kinds[e.kind] = true
	assert_true(kinds.has(&"player"), "the square is on it")
	assert_true(kinds.keys().any(func(k: StringName) -> bool: return String(k).begins_with("shot_")), "it shoots")


func test_a_tape_player_reads_no_sim_and_runs_while_the_tree_is_paused() -> void:
	var p := TapePlayer.new()
	p.tape = Tape.named(&"fight")
	p.size = Vector2(320, 180)
	add_child_autofree(p)
	assert_eq(p.process_mode, Node.PROCESS_MODE_ALWAYS)
	var src := FileAccess.get_file_as_string("res://ui/choice/tape_player.gd")
	for word in ["RunState", "_rng", "Tuning", "WorldRules"]:
		assert_false(src.contains(word), "TapePlayer never reads %s" % word)
	RunState.set_pause(ChoiceRow.PAUSE, true)
	await wait_process_frames(3)
	assert_gt(p.t, 0.0, "it plays under the preview's pause")
	RunState.set_pause(ChoiceRow.PAUSE, false)


# --- X1's data --------------------------------------------------------------------------------

func test_b6_asks_the_road_then_the_dash() -> void:
	var s := CampaignDB.get_session(S3)
	assert_eq(s.asked_forks(), [&"fork_road", &"fork_dash", &"fork_dash_aim"] as Array[StringName])
	assert_eq(s.done_beat(), "x1_road")
	assert_true("x1_road" in CampaignDB.BEATS)
	var road := ChangeDB.get_fork(&"fork_road")
	assert_eq(road.question.to_lower().contains("looks") and road.question.to_lower().contains("plays"), true)
	assert_false(road.late, "never asked again after B6")
	var looks: Array[StringName] = []
	for c in road.changes():
		assert_eq(c.kind, &"road")
		assert_eq(ChangeDB.problems(c), [] as Array[String])
		assert_not_null(ChoiceCard.tape_of(c), "%s has a tape" % c.id)
		looks.append(c.take.tape_look)
	assert_eq([ChoiceCard.title_of(road.changes()[0]), ChoiceCard.title_of(road.changes()[1])], ["ASSETS", "GAMEPLAY"])
	assert_eq(looks, [TapePlayer.PIXEL, TapePlayer.FLAT] as Array[StringName], "ASSETS in Pixel, GAMEPLAY flat")
	assert_eq(CampaignDB.problems(), [] as Array[String])


func test_the_road_is_saved_and_never_a_late_fork() -> void:
	SaveGame.go_inert()
	assert_eq(CampaignDB.road_first(), &"")
	for id in [&"s1_00_nothing", &"s1_01_move", &"s1_02_enemies", S3]:
		CampaignDB.complete(CampaignDB.get_session(id))
	assert_false(&"fork_road" in CampaignDB.late_forks(CampaignDB.get_session(S4)),
			"a save that passed B6 before M61 is never asked the road")
	SaveGame.ship(&"road_gameplay", &"patch")
	assert_eq(CampaignDB.road_first(), &"gameplay")


func test_a_flow_chapter_that_asks_needs_a_clear_goal() -> void:
	var s := CampaignDB.get_session(S3).duplicate() as SessionDef
	s.goal = SessionDef.SCRIPT
	assert_true(s._flow_problems("x").any(func(p: String) -> bool: return p.contains("needs a clear goal")))


# --- The asks in the sim ----------------------------------------------------------------------

func test_the_asks_open_on_the_empty_arena_and_nothing_spawns_meanwhile() -> void:
	var g := await _game(S3)
	assert_not_null(g.flow_asks)
	await _kill_the_three(g)
	assert_eq(RunLoop.enemies_left(), 0, "the arena is empty")
	assert_false(g.run_loop.is_over(), "the chapter waits for its asks")
	assert_false(g.flow_asks.is_open(), "not on the kill's own tick")
	assert_gte(await _until_open(g), 0, "the ask opens")
	assert_eq(g.flow_asks.fork.id, &"fork_road")
	assert_true(g.choice_row.is_open(), "the cards are up")
	assert_eq(g.choice_row.cards.size(), 2)
	assert_false(g.spawner.enabled, "nothing spawns while it is open")
	assert_false(get_tree().paused, "the player roams")
	g.run_loop.goal_clock = 500.0   # far past the hidden cap: an ask holds it
	await wait_physics_frames(5)
	assert_false(g.run_loop.is_over())
	assert_eq(RunLoop.enemies_left(), 0)


func test_an_answer_lands_on_the_next_tick_then_the_dash_then_the_chapter_ends_won() -> void:
	var g := await _game(S3)
	await _kill_the_three(g)
	assert_gte(await _until_open(g), 0)
	assert_true(g.flow_asks.answer(1))
	assert_true(g.flow_asks.is_open(), "an input on a tick: not applied yet")
	assert_false(g.flow_asks.answer(0), "one answer per ask")
	await wait_physics_frames(1)
	assert_false(g.flow_asks.is_open())
	assert_false(g.choice_row.is_open(), "the row folds with the ask")
	assert_eq(String(g.flow_asks.picks[0].id), "road_gameplay")
	assert_false(SaveGame.has_shipped(&"road_gameplay"), "shipped with the chapter, not before")
	for want in [&"fork_dash", &"fork_dash_aim"]:
		assert_gte(await _until_open(g), 0, "%s opens" % want)
		assert_eq(g.flow_asks.fork.id, want)
		assert_eq(g.choice_row.cards.size(), g.flow_asks.fork.changes().size())
		g.flow_asks.answer(0)
		await wait_physics_frames(1)
	for f in 600:   # END_TICKS, then the run's own report delay
		if g.flow_over:
			break
		await wait_physics_frames(1)
	assert_true(g.flow_over, "the chapter ended after its asks")
	assert_eq(g.session_outcome(), &"won")
	assert_false(g.debrief.is_open(), "no frozen debrief")
	assert_eq(g.run_loop.end_reason, &"cleared")
	assert_false(Main.flow_debrief_due(g.flow_asks.session, &"win", g.flow_asks.picks))
	assert_eq(g.flow_asks.asked.size(), 3)
	g.flow_next()
	assert_true(SaveGame.has_shipped(&"road_gameplay"))
	assert_true(SaveGame.has_shipped(&"dash_classic"))
	assert_true(SaveGame.has_shipped(&"dashdir_aim"))
	assert_eq(CampaignDB.road_first(), &"gameplay", "the branch is recorded")
	assert_eq(SaveGame.campaign_beat(), "x1_road")
	assert_eq(CampaignDB.current().id, &"s1_genre", "GAMEPLAY goes on into the genre (M63a), then S4 (ASSETS into s1_look first, M62a)")


func test_the_takes_line_acknowledges_the_pick() -> void:
	var g := await _game(S3)
	await _kill_the_three(g)
	await _until_open(g)
	var said: Array[String] = []
	g.session_runner.line_said.connect(func(l: Line) -> void: said.append(l.text))
	g.flow_asks.answer(0)
	await wait_physics_frames(1)
	var line := ChangeDB.get_change(&"road_assets").take.line
	assert_true(said.has(line) or g.session_runner.queued_lines().any(func(l: Line) -> bool: return l.text == line),
			"the AI says the take's line")


func test_a_report_with_no_asks_run_keeps_the_debrief_fallback() -> void:
	var g := await _game(S3)
	g.debrief.input_delay = 0.0
	g._on_report_ready(&"stop")   # the hidden cap before the third kill
	assert_true(g.debrief.is_open(), "the forks are still asked")
	g.debrief.finish_lines()
	assert_eq(g.debrief.fork().id, &"fork_road")


# --- The card row -----------------------------------------------------------------------------

func _row() -> ChoiceRow:
	var row := ChoiceRow.new()
	add_child_autofree(row)
	row.input_delay = 0.0
	row.open(ChangeDB.get_fork(&"fork_road").question, ChangeDB.get_fork(&"fork_road").changes())
	return row


func test_a_card_expands_on_its_number_and_confirms_on_a_second_press() -> void:
	var row := _row()
	var got: Array[int] = []
	row.confirmed.connect(func(i: int) -> void: got.append(i))
	assert_false(row.is_expanded(), "static first")
	assert_false(get_tree().paused)
	assert_true(row.press(0))
	assert_eq(row.expanded, 0)
	assert_true(RunState.is_paused_for(ChoiceRow.PAUSE), "the sim pauses under a preview")
	assert_not_null(row.big.tape_player, "its tape plays")
	assert_eq(row.big.tape_player.drawn_look(), TapePlayer.PIXEL if not Skins.disabled else TapePlayer.FLAT)
	row.press(1)
	await wait_process_frames(1)
	assert_eq(row.expanded, 1, "another number swaps the preview")
	assert_eq(row.find_children("Tape", "TapePlayer", true, false).size(), 1, "one preview at a time")
	assert_eq(row.big.tape_player.drawn_look(), TapePlayer.FLAT)
	assert_true(got.is_empty())
	assert_true(row.press(1), "the same number again")
	assert_eq(got, [1] as Array[int])
	assert_false(RunState.is_paused_for(ChoiceRow.PAUSE), "play goes on")
	assert_false(row.press(0), "once only")


func test_escape_folds_the_preview_and_play_goes_on() -> void:
	var row := _row()
	row.press(0)
	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	row._input(esc)
	assert_false(row.is_expanded())
	assert_true(row.is_open(), "the cards stay")
	assert_false(RunState.is_paused_for(ChoiceRow.PAUSE))


func test_keys_and_clicks_wait_for_the_input_delay() -> void:
	var row := ChoiceRow.new()
	add_child_autofree(row)
	row.open("?", ChangeDB.get_fork(&"fork_road").changes())
	assert_false(row.ready_for_input(), "a key held from play never picks")
	var key := InputEventAction.new()
	key.action = &"choose_1"
	key.pressed = true
	row._input(key)
	assert_false(row.is_expanded())


func test_the_expand_grows_only_without_reduce_flashing() -> void:
	SaveGame.set_setting("reduce_flashing", true)
	var row := _row()
	row.press(0)
	assert_eq(row.big.scale, Vector2.ONE, "reduce flashing: no grow")
	assert_eq(row.big.modulate.a, 1.0)
	row.collapse()
	SaveGame.set_setting("reduce_flashing", false)
	row.press(1)
	assert_lt(row.big.modulate.a, 1.0, "else a short grow")


func test_the_row_draws_in_palette_and_no_image_files() -> void:
	for path in ["res://ui/choice/choice_row.gd", "res://ui/choice/choice_card.gd", "res://ui/choice/tape_player.gd"]:
		var src := FileAccess.get_file_as_string(path)
		assert_false(src.contains(".png") or src.contains("load(\"res://"), "%s draws in code" % path)
		assert_false(src.contains("randf") or src.contains("randi"), "%s draws no RNG" % path)


# --- The host ---------------------------------------------------------------------------------

func test_enter_waits_while_the_cards_are_up_and_the_confirm_is_said_in_the_chat() -> void:
	var h := await _live(S3)
	var g := h.game
	await _kill_the_three(g)
	assert_gte(await _until_open(g), 0)
	assert_false(h.talk_allowed(), "the cards' keys and Enter are the answer")
	g.choice_row.input_delay = 0.0
	g.choice_row.press(1)
	g.choice_row.press(1)
	await wait_physics_frames(1)
	h.terminal.finish()
	assert_true(h.terminal.rows().any(func(r: String) -> bool: return r.contains("you> gameplay")), "you said it")
	assert_false(g.flow_asks.is_open())


func test_a_live_b6_ships_the_chat_after_its_asks_then_s4_swaps_in() -> void:
	var h := await _live(S3)
	var g := h.game
	await _kill_the_three(g)
	# M62a: GAMEPLAY first (ASSETS now leads to the look's chapter, s1_look), then grapple and aim.
	for i in 3:
		assert_gte(await _until_open(g), 0, "ask %d" % (i + 1))
		g.flow_asks.answer([1, 1, 0][i])
		await wait_physics_frames(1)
	for f in 600:
		if g.flow_over:
			break
		await wait_physics_frames(1)
	assert_true(g.flow_over)
	assert_false(g.debrief.is_open(), "no frozen beat")
	assert_eq(h.game, g, "the swap waits for the upgrade rows")
	var b6_lines: Array[String] = []
	for l in g.session_runner.queued_lines():
		b6_lines.append(l.text)
	assert_false(b6_lines.is_empty(), "B6's take and after-pick lines are still waiting (real time)")
	var swapped := false
	for f in 600:
		h.terminal.finish()
		await wait_process_frames(1)
		if h.game != g and h.game != null and is_instance_valid(h.game):
			swapped = true
			break
	assert_true(swapped, "then the next chapter swaps in")
	assert_true(h.terminal.is_chat(), "the chat shipped at B6's end")
	var rows := h.terminal.rows()
	assert_gt(rows.find("$ build dev_chat_ui ... ok (it has round corners now)"), -1)
	assert_true(rows.has("  + Added a chat window"), "the changelog")
	assert_eq(RunState.session.id, &"s1_genre", "M63a: the genre's chapter after X1=GAMEPLAY (S4 after it)")
	var s4_lines: Array[String] = h.game.session_runner.said.duplicate()
	for l in h.game.session_runner.queued_lines():
		s4_lines.append(l.text)
	assert_false(b6_lines.any(func(t: String) -> bool: return s4_lines.has(t)),
			"B6's stale lines stay in B6: S4 opens on its own intro (the bot's S4 reactions)")
	assert_eq(CampaignDB.road_first(), &"gameplay")
	assert_true(SaveGame.has_shipped(&"dash_grapple"), "the dash's second card")
	assert_true(SaveGame.has_shipped(&"dashdir_aim"))