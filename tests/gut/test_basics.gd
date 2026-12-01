extends GutTest
## M60b (PLAN v10 0.10.2-0.10.6): the basics, B1-B6, right after the opening's window. S0-S3
## are flow chapters (SessionDef.flow): no hold, gate or debrief inside them (M61: S3's X1 and dash
## are cards in play, test_choice_cards), lines said while the sim runs, B2's slide on the first input after movement lands,
## B3's harmless crowd, B4's scripted death (no ask, respawn within 1.5 s), B6's three kills;
## Enter opens the chat (the square then gets no input), Enter or Esc closes it; campaign.beat
## per chapter; an old save starts over at O1 with its settings kept.

const Fx := preload("res://tests/gut/fixtures.gd")

const S0 := &"s1_00_nothing"
const S1 := &"s1_01_move"
const S2 := &"s1_02_enemies"
const S3 := &"s1_03_shooting"
const S4 := &"s1_04_level"
const TEST_LOG := "user://m60b_test/t.jsonl"
const TEST_SAVE := "user://m60b_test/save.json"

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
	for p in [TEST_LOG, TEST_SAVE, TEST_SAVE + ".tmp", "user://m60b_test/save.v9.json"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	StartScreen.save_live = true
	StartScreen.test_old_saves = false
	RunState.clear_pauses()
	CampaignDB.active = false
	CampaignDB.jumped = false
	GameHost.auto_beats = true
	GameHost.auto_play = false
	SaveGame.go_inert()
	RunState.invincible = false
	RunState.reset(0)
	RunState.world = null


## A live player's host (the current scene, auto_beats on) on chapter `id`, as a boot or a
## Continue lands on it (boot_start): the save says the opening is done.
func _live(id: StringName, boot := true, old_road := false) -> GameHost:
	Telemetry.log_path = TEST_LOG
	SaveGame.go_inert()
	if old_road:
		SaveGame.ship(&"road_gameplay", &"patch")   # M64.9: an older save's road (S3 ships the chat there)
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
	assert_true(h.is_live() and g.is_live_game())
	if boot:
		h.boot_start()
	await wait_physics_frames(2)
	return h


## The game scene on chapter `id`, unhosted, on the inert save.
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


func _scripted(g: Main, move := Vector2.ZERO) -> PlayerInput:
	var input := Fx.ScriptedInput.new()
	g.player.set_input(input)
	input.move = move
	return input


## The host's next instance (a swap comes a frame or GLITCH_S later); frames waited, or -1.
func _next_game(h: GameHost, old: Main, frames := 120) -> int:
	for f in frames:
		await wait_process_frames(1)
		if h.game != null and is_instance_valid(h.game) and h.game != old and h.game.is_inside_tree():
			return f + 1
	return -1


## M64.5 (T2): a live S3 upgrades the chat once the AI's lines are said, and speech runs on the
## wall clock: release it each frame so the headless run does not outrun it.
func _release(g: Main, h: GameHost) -> void:
	if g.upgrade_first(RunState.session) or h.terminal.is_busy():
		g.session_runner._free_at_msec = 0
		g.mascot.step(5.0)
		h.terminal.finish()


func _still(h: GameHost) -> bool:
	return h.held or h.gate or h.auto_wait or RunState.is_paused_for(GameHost.HANDOFF)


func _key(code: Key, pressed := true) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = pressed
	return e


# --- The chapters -----------------------------------------------------------------------------

func test_the_basics_are_four_flow_chapters_with_known_beats() -> void:
	var all: Array[String] = [Opening.DONE_BEAT]
	for id in [S0, S1, S2, S3]:
		var s := CampaignDB.get_session(id)
		assert_true(s.flow, "%s is a flow chapter" % id)
		assert_true(s.before_play.is_empty() and not s.auto_start, "%s never holds" % id)
		assert_true(s.face, "%s: the blob from the first frame" % id)
		assert_false(s.resume.is_empty(), "%s says something on a Continue" % id)
		all.append_array(s.beats)
	all.append_array(CampaignDB.get_session(&"s1_look").beats)   # M62a: then the look (A1-A3)
	all.append_array(CampaignDB.get_session(&"s1_genre").beats)   # M63a: then the genre (G1)
	all.append("g2_start")   # M64.2: G2 is asked nowhere; its beat stays known (an older save may hold it)
	for id in [&"s1_enemies", &"s1_map", &"s1_dash", &"s1_genre_show"]:   # M63c: and G6
		all.append_array(CampaignDB.get_session(id).beats)   # M63b: then the items (G3-G5)
	for id in [&"s1_explore", &"s1_tryout_1", &"s1_tryout_2", &"s1_tryout_3", &"s1_genre_hud", &"s1_doors", &"s1_boss"]:
		all.append_array(CampaignDB.get_session(id).beats)   # M64.9: then the newcomer's tryouts and P4; M68: the doors
	assert_eq(CampaignDB.get_session(&"s2_look").beats, CampaignDB.get_session(&"s1_look").beats, "one look, either road")
	assert_eq(all, CampaignDB.BEATS, "the beat order: the opening, then B1-B6, then A1-A6, then G1-G6")
	assert_false(CampaignDB.get_session(S4).flow, "S4 keeps its gate")
	assert_eq(CampaignDB.get_session(S3).done_beat(), "x1_road", "M61: B6's chapter ends on X1 (M64.8: the beat's name stays, X1 is not asked)")
	assert_eq(CampaignDB.problems(), [] as Array[String])


func test_no_hold_gate_or_debrief_from_the_window_to_the_third_kill() -> void:
	var h := await _live(S0)
	assert_false(_still(h), "B1 runs at once: no gate, no auto hold")
	h.terminal.finish()
	assert_true(h.terminal.rows().has("  " + CampaignDB.get_session(S0).resume_lines()[0].text),
			"a boot into B1 says its resume line, no gate")
	for id in [S0, S1, S2]:
		assert_eq(RunState.session.id, id)
		var g := h.game
		g._on_report_ready(&"lose" if id == S2 else &"stop")
		assert_false(g.debrief.is_open(), "%s: no debrief" % id)
		assert_true(g.flow_over)
		assert_gte(await _next_game(h, g), 0, "%s: the next chapter swapped in" % id)
		await wait_physics_frames(2)
		assert_false(_still(h), "%s -> the next: no hold" % id)
		assert_false(get_tree().paused, "the sim runs")
	assert_eq(RunState.session.id, S3)
	assert_eq(SaveGame.campaign_beat(), "b4_fix", "the last finished beat")
	# B6's three kills: M61, the arena empties and the cards come up (no debrief, the sim runs).
	var g3 := h.game
	RunState.invincible = true
	g3.run_loop.goal_clock = 7.2
	await wait_physics_frames(3)
	for e in get_tree().get_nodes_in_group(&"enemy"):
		(Component.find(e, Health) as Health).kill(DamageInfo.make(99.0, &"projectile", &"player"))
	# M64.8 (PLAN v10.4 0.15.3 item 1): no X1: S3 ends on its kills, the chat upgrades as it ships,
	# then the genre's chapter swaps in.
	for f in 600:
		if h.game != g3 and h.game != null and is_instance_valid(h.game) and h.game.is_inside_tree():
			break
		if is_instance_valid(g3):
			assert_false(g3.flow_asks.is_open(), "S3 asks nothing")
			assert_false(g3.debrief.is_open(), "no debrief")
			_release(g3, h)
		h.terminal.finish()
		await wait_physics_frames(1)
	assert_eq(RunState.session.id, &"s1_look", "M64.9: the look right after B6 (the newcomer's road)")
	assert_false(h.terminal.is_chat(), "M64.9: no chat upgrade in the introduction: the raw terminal stays")
	assert_false(get_tree().paused, "the sim runs")


func test_the_player_moves_while_the_ai_talks() -> void:
	var g := await _game(S2)
	var from := g.player.global_position
	_scripted(g, Vector2.RIGHT)
	await wait_physics_frames(20)
	assert_true(g.mascot.is_speaking() or not g.session_runner.queued_lines().is_empty(), "a line is up")
	assert_false(get_tree().paused)
	assert_gt(g.player.global_position.x, from.x + 20.0, "the square moved meanwhile")


func test_the_slide_fires_on_the_first_input_after_movement_and_ends_on_a_wall() -> void:
	var g := await _game(S1)
	var p := g.player
	var input := _scripted(g)
	await wait_physics_frames(3)
	assert_true(Unlocks.has_basic(&"movement"), "B2 ships movement at 0 s")
	assert_true(p.slide_armed(), "armed, waiting for the player")
	assert_false(p.is_sliding())
	var rest := p.global_position
	await wait_physics_frames(10)
	assert_eq(p.global_position, rest, "no input: nothing moves")
	input.move = Vector2.LEFT
	await wait_physics_frames(1)
	assert_true(p.is_sliding(), "the first input starts it, that way")
	assert_false(p.slide_armed())
	assert_eq(p.slide_dir(), Vector2.LEFT)
	input.move = Vector2.RIGHT   # deaf to the input while it slides
	var ticks := 0
	while p.is_sliding() and ticks < 300:
		await wait_physics_frames(1)
		ticks += 1
	assert_true(p.slid)
	assert_lt(float(ticks) / 60.0, Tuning.handover_slide_cap, "a wall ended it, not the cap")
	var inner := g.arena.bounds.grow(-Tuning.TILE)
	assert_lt(absf(p.global_position.x - inner.position.x), 20.0, "on the left wall")
	await wait_physics_frames(3)
	assert_true(g.session_runner.said.has("...too fast. fixing.")
			or g.session_runner.queued_lines().any(func(l: Line) -> bool: return l.text == "...too fast. fixing."))
	input.move = Vector2.ZERO
	await wait_physics_frames(5)
	input.move = Vector2.UP
	await wait_physics_frames(2)
	assert_false(p.is_sliding(), "once only")


func test_a_session_with_movement_from_the_start_never_slides() -> void:
	var g := await _game(S2)
	_scripted(g, Vector2.LEFT)
	await wait_physics_frames(3)
	assert_false(g.player.slide_armed())
	assert_false(g.player.is_sliding())


func test_b3_enemies_deal_no_damage() -> void:
	var g := await _game(S2)
	var hp := Component.find(g.player, Health) as Health
	assert_true(g.player.get(&"damage_locked"), "no health basic yet: the hurtbox is off")
	var touched := [false]
	EventBus.player_touched.connect(func() -> void: touched[0] = true)
	assert_false(hp.take(DamageInfo.make(1.0, &"contact", &"enemy", g.player.global_position)))
	assert_true(touched[0], "a touch, no hit")
	assert_eq(hp.hp(), hp.max_hp())
	assert_false(hp.dead)
	var spawns := CampaignDB.get_session(S2).cue_list().filter(func(c: Cue) -> bool:
		return c.action == &"spawn" and c.when == &"at" and c.value < 15.5)
	var total := 0
	for c: Cue in spawns:
		total += c.count
	assert_gte(total, 30, "the AI adds more until the arena is crowded")


func test_the_b4_fix_kills_with_no_ask_and_the_respawn_comes_within_1_5_s() -> void:
	var h := await _live(S2)
	RunState.invincible = true   # the bots' and tools' runs: the scripted death still lands
	var g := h.game
	g.run_loop.goal_clock = 15.4
	var died_at := -1
	for f in 30:
		await wait_physics_frames(1)
		if (Component.find(g.player, Health) as Health).dead:
			died_at = Engine.get_process_frames()
			break
	assert_gt(died_at, 0, "the fix (add health) kills at once")
	assert_true(Unlocks.has_basic(&"health"))
	var asked := false
	var swapped := false
	for f in 120:
		await wait_process_frames(1)
		if g != null and is_instance_valid(g) and g.debrief.is_open():
			asked = true
		if h.game != g and h.game != null and is_instance_valid(h.game):
			swapped = true
			break
	assert_false(asked, "no death ask")
	assert_true(swapped, "the next chapter came")
	var frames := Engine.get_process_frames() - died_at
	assert_lte(frames / 60.0, 1.5, "respawn within 1.5 s (%d frames)" % frames)
	assert_eq(RunState.session.id, S3, "B5: the death was B4's way on")
	assert_eq(h.game.run_loop.start_point, h.game.arena.player_start, "respawned at the start")
	await wait_physics_frames(2)
	assert_false(_still(h))
	assert_eq(get_tree().get_nodes_in_group(&"enemy").size(), 0, "B5: an empty arena")


func test_a_death_in_b6_retries_at_once_with_no_ask() -> void:
	var h := await _live(S3)
	var g := h.game
	g._on_report_ready(&"lose")
	assert_false(g.debrief.is_open(), "no again / move on")
	assert_gte(await _next_game(h, g), 0)
	assert_eq(RunState.session.id, S3, "the same chapter again")
	assert_eq(CampaignDB.attempt(S3), 2)
	await wait_physics_frames(2)
	assert_false(_still(h))


func test_b6_ends_after_three_kills() -> void:
	var g := await _game(S3)
	RunState.invincible = true
	var s := CampaignDB.get_session(S3)
	assert_eq(s.goal, SessionDef.CLEAR)
	assert_eq(int(s.goal_value), 3)
	assert_false(&"shooting" in s.basics, "the gun ships live in B6")
	assert_true(s.adds_basic(&"shooting"))
	g.run_loop.goal_clock = 7.2
	await wait_physics_frames(3)
	assert_true(Unlocks.has_basic(&"shooting"))
	var enemies := get_tree().get_nodes_in_group(&"enemy")
	assert_eq(enemies.size(), 3, "three of them")
	for i in 3:
		assert_false(g.run_loop.is_over(), "not before the third")
		var e: Node = get_tree().get_nodes_in_group(&"enemy")[0]
		(Component.find(e, Health) as Health).kill(DamageInfo.make(99.0, &"projectile", &"player"))
		await wait_physics_frames(2)
	# M64.8 (PLAN v10.4 0.15.3 item 1): no X1 to ask: the third kill ends it.
	for f in 120:
		if g.run_loop.is_over():
			break
		await wait_physics_frames(1)
	assert_true(g.run_loop.is_over())
	assert_eq(g.run_loop.outcome, &"win")


func test_fork_mascot_is_never_asked_and_the_blob_is_the_body() -> void:
	SaveGame.go_inert()
	for i in CampaignDB.size():
		var s := CampaignDB.session(i)
		assert_false(&"fork_mascot" in s.asked_forks(), "%s asks no body" % s.id)
	assert_eq(MascotBody.DEFAULT, &"blob")
	assert_eq(DebriefScreen.body_for(CampaignDB.get_session(S0)), &"blob", "B1 has the blob")
	CampaignDB.complete(CampaignDB.get_session(S0))
	CampaignDB.complete(CampaignDB.get_session(S1))
	CampaignDB.complete(CampaignDB.get_session(S2))
	assert_false(&"fork_mascot" in CampaignDB.late_forks(CampaignDB.get_session(S3)))


# --- Input ------------------------------------------------------------------------------------

func test_enter_opens_the_chat_and_the_square_gets_no_input_until_it_closes() -> void:
	var h := await _live(S2)
	var human := HumanInput.new()
	add_child_autofree(human)
	h._input(_key(KEY_ENTER))
	assert_true(h.talking(), "Enter opened the chat")
	assert_true(HumanInput.chat_open)
	assert_true(h.terminal.chat_input.editable)
	Input.action_press(&"move_right")
	await wait_physics_frames(2)
	assert_eq(human.move, Vector2.ZERO, "the square gets nothing while the chat is open")
	assert_false(h.view._propagate_input_event(_key(KEY_D)), "no key reaches the game")
	assert_false(h.view._propagate_input_event(_key(KEY_ESCAPE)), "Esc included: it closes the chat")
	# Enter with text says it, the AI answers, and the chat closes.
	h.terminal.chat_input.text = "hello"
	h.terminal.chat_input._gui_input(_key(KEY_ENTER))
	assert_false(h.talking(), "Enter closed it")
	assert_false(HumanInput.chat_open)
	h.terminal.finish()
	assert_true(h.terminal.rows().any(func(r: String) -> bool: return r.contains("hello")), "you said it")
	assert_eq(h.chat_typed, 1)
	await wait_physics_frames(2)
	assert_gt(human.move.x, 0.5, "the square moves again")
	Input.action_release(&"move_right")
	# Esc closes it without the pause menu; Esc with the chat closed is the pause menu.
	h._input(_key(KEY_ENTER))
	assert_true(h.talking())
	h.terminal.chat_input._gui_input(_key(KEY_ESCAPE))
	assert_false(h.talking(), "Esc closed it")
	assert_false(h.game.pause_menu.is_open(), "Esc in the chat is not the pause menu")
	assert_true(h.game.pause_menu.can_open(), "the pause menu still works with the chat closed")


func test_enter_does_not_open_the_chat_at_a_gate_or_a_debrief() -> void:
	var h := await _live(S3, true, true)   # M64.9: an older save's road: S3's chat upgrade holds its end
	h._input(_key(KEY_ENTER))
	assert_true(h.talking())
	h.game._on_report_ready(&"win")   # the dash ask: 1/2/3 and clicks answer it
	await wait_process_frames(2)
	assert_false(h.talking(), "the ask closed the chat: its keys go to the cards")
	assert_false(HumanInput.chat_open)
	assert_true(h.view._propagate_input_event(_key(KEY_1)), "1/2/3 reach the debrief")
	h._input(_key(KEY_ENTER))
	assert_false(h.talking(), "no chat over an ask")


func test_enter_never_opens_the_chat_in_a_tool_or_bot_host() -> void:
	GameHost.auto_beats = false
	var h := await _live(S2, false)
	h._input(_key(KEY_ENTER))
	assert_false(h.talking())


# --- Save -------------------------------------------------------------------------------------

func test_a_chapter_saves_its_last_beat_and_continue_resumes_after_it() -> void:
	var g := await _game(S2)
	g._on_report_ready(&"lose")
	assert_true(g.flow_over)
	assert_eq(g.session_outcome(), &"died")
	g.flow_next()
	assert_eq(SaveGame.campaign_beat(), "b4_fix", "B3-B4 done")
	assert_eq(CampaignDB.current().id, S3, "the save moved on: the overrun's death is its way on")
	g.queue_free()
	await wait_physics_frames(1)
	# A Continue: the host lands on S3 with its resume line and no gate.
	var h := await _live(S3)
	SaveGame.set_campaign_beat("b4_fix")
	assert_false(_still(h))
	h.terminal.finish()
	assert_true(h.terminal.rows().has("  " + CampaignDB.get_session(S3).resume_lines()[0].text))
	assert_false(CampaignDB.opening_due())


## M61: a B6 that ends with no asks run (its hidden cap) falls back to today's debrief for X1 and
## the dash: its way on saves the last beat too.
func test_the_dash_picks_way_on_saves_b6s_beat() -> void:
	var g := await _game(S3)
	g.debrief.input_delay = 0.0
	g._on_report_ready(&"win")
	# M64.8 (PLAN v10.4 0.15.3 item 1): nothing to ask (no X1): the way on saves the beat all the same.
	if g.debrief.is_open():
		g.debrief.finish_lines()
		assert_eq(g.debrief.picks.size(), 0, "no road card")
		g._end_session(&"next")
	else:
		g.flow_next()   # nothing to ask: the flow chapter's own way on
	assert_eq(SaveGame.campaign_beat(), "x1_road", "the basics are done")
	assert_eq(CampaignDB.current().id, &"s1_look", "M64.9: the newcomer's order: the look next")


func test_an_old_save_starts_at_o1_with_its_settings_kept() -> void:
	DirAccess.make_dir_recursive_absolute(TEST_SAVE.get_base_dir())
	var old := SaveGame.new_state()
	old.campaign.done = ["s1_00_nothing", "s1_01_move", "s1_02_enemies"]
	old.campaign.next = "s1_03_shooting"
	old.settings["reduce_flashing"] = true
	old.settings["asked"] = true
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(old))
	f.close()
	StartScreen.save_live = false
	StartScreen.test_old_saves = true
	SaveGame.go_live(TEST_SAVE)
	CampaignDB.active = true
	assert_true(CampaignDB.old_progress(), "progress from the session structure, no beat")
	assert_true(StartScreen.old_save_restart_due(PackedStringArray()))
	assert_false(StartScreen.old_save_restart_due(PackedStringArray(["--autostart"])))
	var screen := StartScreen.new()
	screen.restart_old_save()
	screen.free()
	assert_true(CampaignDB.opening_due(), "the boot opens on O1")
	assert_eq(CampaignDB.current_index(), 0)
	assert_true(bool(SaveGame.setting("reduce_flashing")), "settings kept")
	assert_true(FileAccess.file_exists(SaveGame.v9_path()), "nothing deleted: the old file kept aside")
	var kept: Variant = JSON.parse_string(FileAccess.get_file_as_string(SaveGame.v9_path()))
	assert_eq((kept as Dictionary).campaign.done.size(), 3)
	assert_false(CampaignDB.old_progress(), "once: the new campaign is not old")
	SaveGame.go_inert()


func test_a_new_flow_save_is_never_restarted() -> void:
	SaveGame.go_inert()
	CampaignDB.active = true
	SaveGame.set_campaign_beat("b2_movement")
	CampaignDB.complete(CampaignDB.get_session(S0))
	assert_false(CampaignDB.old_progress(), "a beat is saved: the new flow")


# --- Bots and tools ---------------------------------------------------------------------------

func test_a_bot_plays_the_basics_with_no_human_input() -> void:
	GameHost.auto_beats = false   # a bot chain's host: nothing holds, the bot takes each way on
	var h := await _live(S0, false)
	RunState.invincible = true
	var played: Array[String] = []
	var asked: Array = []
	for chapter in 4:
		var g := h.game
		g.player.set_bot(true)
		var over := false
		var div := [1]
		for f in 60 * 40:
			if g.session_over():
				over = true
				break
			(load("res://tools/bot_runs.gd") as GDScript).call(&"answer_ask", g, 11, div, {})   # M61: the bot's answers
			_release(g, h)
			await wait_physics_frames(1)
		assert_true(over, "%s ended on its own" % RunState.session.id)
		if not over:
			return
		played.append("%s:%s" % [RunState.session.id, g.session_outcome()])
		if RunState.session.id == S1:
			assert_true(g.player.slid, "the bot's first move slid the square")
		if g.debrief.is_open():
			break
		if g.flow_asks != null:
			asked.append_array(g.flow_asks.picks.map(func(c: Change) -> StringName: return c.fork))
		g.flow_next(11)
		assert_gte(await _next_game(h, g), 0)
		await wait_physics_frames(1)
	assert_eq(played, ["s1_00_nothing:stopped", "s1_01_move:stopped", "s1_02_enemies:died",
			"s1_03_shooting:won"] as Array[String])
	assert_eq(asked, [], "M64.8: no road question; no debrief")
	assert_eq(RunState.session.id, &"s1_look", "M64.9: the look right after B6")


func test_the_tools_wait_on_the_flow_end() -> void:
	var g := await _game(S0)
	assert_false(g.session_over())
	g._on_report_ready(&"stop")
	assert_true(g.session_over(), "run_hash and bot_runs wait on session_over")
	assert_false(g.debrief.is_open())
	for path in ["res://tools/run_hash.gd", "res://tools/bot_runs.gd"]:
		assert_false(FileAccess.get_file_as_string(path).contains("not game.debrief.is_open()"),
				"%s waits on session_over, not the debrief" % path)
