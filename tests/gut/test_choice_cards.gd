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
	assert_eq(s.asked_forks(), [&"fork_road"] as Array[StringName], "M63b: the dash moved to G5 (s1_dash)")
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
	# M63b: X1 alone (the dash forks moved to G5)
	for f in 600:   # END_TICKS, then the run's own report delay
		if g.flow_over:
			break
		await wait_physics_frames(1)
	assert_true(g.flow_over, "the chapter ended after its asks")
	assert_eq(g.session_outcome(), &"won")
	assert_false(g.debrief.is_open(), "no frozen debrief")
	assert_eq(g.run_loop.end_reason, &"cleared")
	assert_false(Main.flow_debrief_due(g.flow_asks.session, &"win", g.flow_asks.picks))
	assert_eq(g.flow_asks.asked.size(), 1)
	g.flow_next()
	assert_true(SaveGame.has_shipped(&"road_gameplay"))
	assert_false(SaveGame.has_shipped(&"dash_classic"), "M63b: no dash at B6")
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
	# M64.4 (the flow review's T1): the cards open once the AI has started the question.
	assert_false(g.choice_row.is_open(), "the cards wait for the question")
	var t0 := Time.get_ticks_msec()
	while not g.choice_row.is_open() and Time.get_ticks_msec() - t0 < 15000:   # the queue reads the wall clock
		await wait_physics_frames(1)
	assert_true(g.choice_row.is_open())
	assert_false(g._question_unsaid(g.flow_asks.fork), "the question is said (or being said) first")
	g.choice_row.input_delay = 0.0
	g.choice_row.press(1)
	g.choice_row.press(1)
	await wait_physics_frames(1)
	h.terminal.finish()
	assert_true(h.terminal.rows().any(func(r: String) -> bool: return r.contains("you> gameplay")), "you said it")
	assert_false(g.flow_asks.is_open())


## M64.4 (coordinator): after the genre's show the road ends; the AI says the finale is next in
## the chat (the cooking stub's intro), then the cooking card. Not before: B6's next is no stub.
func test_the_show_ends_the_road_with_the_finale_line() -> void:
	var h := await _live(S3)
	assert_false(h.game._say_road_end(), "S3's next is a chapter, not the finale")
	get_tree().current_scene = _prev_scene
	h.free()
	_host = null
	h = await _live(&"s1_genre_show")
	for id in [&"road_gameplay", &"look_pixel", &"path_arsenal", &"dash_classic", &"dashdir_move", &"enemy_tank"]:
		SaveGame.ship(id, &"patch")
	for id: StringName in [&"s1_genre", &"s1_dash", &"s1_enemies", &"s1_look_late"]:   # the road behind it
		SaveGame.campaign_done(id, &"patch", [] as Array[StringName], CampaignDB.index_of(&"s1_genre_show"), &"s1_genre_show")
	assert_eq(CampaignDB.next_after(RunState.session).id, &"s2_06_finale")
	assert_true(h.game._say_road_end(), "the show's next is the finale's stub")
	assert_false(h.game._say_road_end(), "said once")
	h.terminal.finish()
	var rows := "
".join(h.terminal.rows())
	assert_string_contains(rows, "next: one full build, start to end. i'm still building that part.")


func test_a_live_b6_ships_the_chat_after_its_asks_then_s4_swaps_in() -> void:
	var h := await _live(S3)
	var g := h.game
	await _kill_the_three(g)
	# M62a: GAMEPLAY (ASSETS now leads to the look's chapter, s1_look). M63b: X1 alone.
	assert_gte(await _until_open(g), 0, "ask 1")
	g.flow_asks.answer(1)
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
	assert_false(ChangeDB.get_fork(&"fork_dash").is_answered(), "M63b: the dash is G5's")


# --- M64.1: the cards follow the look ---------------------------------------------------------------

## Owner: "mockups preview & buttons should be polished to match asset change". No look: the dev
## desktop's card at M61's sizes. The look's UI on: the cabinet's kit on its pixel grid, the
## preview in the screen's bezel, the two keys inside the card, the card inside its room.
func test_the_cards_follow_the_look() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	var was := Skins.current
	Skins.use(null)
	# The row in a game view as the host stretches it: 1280x720 units on 1152x648 px.
	var view := SubViewport.new()
	view.size = Vector2i(1152, 648)
	view.size_2d_override = Vector2i(1280, 720)
	view.size_2d_override_stretch = true
	add_child_autofree(view)
	var row := ChoiceRow.new()
	view.add_child(row)
	row.input_delay = 0.0
	row.open(ChangeDB.get_fork(&"fork_road").question, ChangeDB.get_fork(&"fork_road").changes())
	await wait_process_frames(2)
	assert_almost_eq(ChoiceCard.scale_of(row.cards[0]), 0.9, 0.001, "the view's stretch")
	assert_false(ChoiceCard.pixel_look())
	var card := row.cards[0]
	assert_eq(card.custom_minimum_size.x, ChoiceCard.SMALL.x, "flat: M61's width")
	assert_gte(card.custom_minimum_size.y, ChoiceCard.SMALL.y)
	assert_true(card.rect_of("chip").has_area(), "a key chip")
	row.press(0)
	await wait_process_frames(2)
	var big := row.big
	assert_eq(big.custom_minimum_size, ChoiceCard.BIG, "flat: M61's big card")
	assert_eq(big.rect_of("tape").size, ChoiceCard.TAPE, "and its preview's size")
	var face := Rect2(Vector2.ZERO, big.size)
	for key in ["bar", "tape", "pick", "back"]:
		assert_true(face.encloses(big.rect_of(key)), "flat: %s inside the card" % key)
	for key in ["pick", "back"]:
		assert_false(big.rect_of(key).intersects(big.rect_of("tape")), "flat: %s under the preview" % key)
	assert_false(big.rect_of("pick").intersects(big.rect_of("back")))
	assert_false(big.rect_of("bezel").has_area(), "flat: no cabinet bezel")
	# The look lands while the row is up: every card re-dresses.
	Skins.use(Skins.pixel())
	await wait_process_frames(2)
	assert_true(ChoiceCard.pixel_look())
	var a := ChoiceCard.art_unit(card)
	assert_almost_eq(card.custom_minimum_size.x, ChoiceCard.PX_SMALL_W * a, 0.01, "pixel: whole art px wide")
	assert_almost_eq(fposmod(card.custom_minimum_size.y / a + 0.5, 1.0), 0.5, 0.01, "pixel: whole art px tall")
	big = row.big
	assert_almost_eq(big.custom_minimum_size.x, ChoiceCard.PX_BIG_W * a, 0.01)
	assert_lte(big.custom_minimum_size.y, row.big_room() + 0.5, "pixel: the big card fits over the row")
	var tape := big.rect_of("tape")
	assert_almost_eq(tape.size.x * 9.0, tape.size.y * 16.0, a * 9.0, "pixel: the preview stays 16:9")
	assert_true(big.rect_of("bezel").encloses(tape), "pixel: the preview in the screen's bezel")
	face = Rect2(Vector2.ZERO, big.custom_minimum_size)
	for key in ["bar", "bezel", "pick", "back"]:
		assert_true(face.encloses(big.rect_of(key)), "pixel: %s inside the card" % key)
	for key in ["pick", "back"]:
		assert_false(big.rect_of(key).intersects(big.rect_of("bezel")), "pixel: %s under the preview" % key)
	assert_false(big.rect_of("pick").intersects(big.rect_of("back")))
	assert_eq(row._head.self_modulate.a, 0.0, "pixel: the question is drawn in the pixel font, not by its Label")
	Skins.use(null)
	await wait_process_frames(2)
	assert_eq(row._head.self_modulate.a, 1.0, "flat again")
	assert_eq(row.cards[0].custom_minimum_size.x, ChoiceCard.SMALL.x)
	row.close()
	Skins.use(was)


## M64.1: the big card's BACK key folds the preview (as Esc does); a click anywhere else on it
## still picks.
func test_the_big_cards_back_key_folds_it_and_the_rest_picks() -> void:
	var row := _row()
	var got: Array[int] = []
	row.confirmed.connect(func(i: int) -> void: got.append(i))
	row.press(0)
	await wait_process_frames(2)
	var big := row.big
	assert_eq(big.key_at(big.rect_of("back").get_center()), ChoiceCard.BACK)
	assert_eq(big.key_at(big.rect_of("pick").get_center()), ChoiceCard.PICK)
	assert_eq(big.key_at(big.rect_of("tape").get_center()), ChoiceCard.PICK, "a click on the card picks, as before")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = big.rect_of("back").get_center()
	big._gui_input(click)
	assert_false(row.is_expanded(), "BACK folds it")
	assert_true(row.is_open(), "the cards stay")
	assert_true(got.is_empty(), "and nothing is picked")
	assert_false(RunState.is_paused_for(ChoiceRow.PAUSE))
	row.press(1)
	await wait_process_frames(2)
	click.position = row.big.rect_of("pick").get_center()
	row.big._gui_input(click)
	assert_eq(got, [1] as Array[int], "PICK IT confirms")


## M64.1: a stamp is the card's mark in either look, and a not-built card stays dim.
func test_a_stamp_reads_in_both_looks() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	var was := Skins.current
	for skin: ArtSkin in [null, Skins.pixel()]:
		Skins.use(skin)
		var card := ChoiceCard.new()
		add_child_autofree(card)
		card.setup(ChangeDB.get_fork(&"fork_road").changes()[0], 0)
		card.set_mark(&"current")
		assert_eq(card.stamp_text(), "CURRENT")
		assert_true(card.rect_of("stamp").has_area(), "a plate for it")
		assert_false(card.rect_of("stamp").intersects(card.rect_of("chip")), "off the key")
		card.set_mark(&"unbuilt")
		assert_eq(card.stamp_text(), "NOT BUILT YET")
		assert_eq(card.modulate.a, 0.5)
		card.set_mark(&"")
		assert_false(card.rect_of("stamp").has_area())
		assert_eq(card.modulate.a, 1.0)
	Skins.use(was)
