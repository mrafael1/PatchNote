extends GutTest
## M47.7b (PLAN 0.9.1): the handover slide. SessionRunner remembers the last direction tried
## while the build could not move (8 ways); the session start point carries it into the next
## session (GameHost.capture_tried -> Main.next_tried -> Genre.carried_tried) when the carry
## applies; when `movement` lands on that player it runs that way at 3x its speed, deaf to the
## input, until a wall (the 2.0 s cap is a safety only); then the AI says its line once and all
## is as usual.
## A zero direction touches nothing; a death, a retry, a restart or a boot carry none.
## M60b (PLAN v10 0.10.4, B2): the carried direction no longer starts the slide. S1 adds movement
## live (a cue at 0 s) and the slide starts on the player's next input, that way; the start
## point still carries the tried direction (the tools print it), it just moves nothing.

const Fx := preload("res://tests/gut/fixtures.gd")
const BotRuns := preload("res://tools/bot_runs.gd")

const S0 := &"s1_00_nothing"
const S1 := &"s1_01_move"
const S4 := &"s1_04_level"
const LINE := "...too fast. fixing."
const TEST_LOG := "user://m47_7b_test/t.jsonl"

var _live_host: GameHost
var _prev_scene: Node


func after_each() -> void:
	Main.leave_hook = Callable()
	Main.clear_start()
	if _live_host != null and is_instance_valid(_live_host):
		get_tree().current_scene = _prev_scene
		_live_host.free()
	_live_host = null
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	if FileAccess.file_exists(TEST_LOG):
		DirAccess.remove_absolute(TEST_LOG)
	RunState.clear_pauses()
	CampaignDB.active = false
	CampaignDB.jumped = false
	GameHost.auto_beats = true
	GameHost.auto_play = false
	SaveGame.go_inert()
	RunState.invincible = false
	RunState.reset(0)
	RunState.world = null


## A live host (the current scene) on session `id`, as a bot chain's: nothing holds.
func _live(id: StringName) -> GameHost:
	GameHost.auto_beats = false
	Telemetry.log_path = TEST_LOG
	SaveGame.go_inert()
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(id))
	var g: Main = load("res://main.tscn").instantiate()
	var h := GameHost.host_for_tools(g)
	_live_host = h
	get_tree().root.add_child(h)
	_prev_scene = get_tree().current_scene
	get_tree().current_scene = h
	h.tools = false
	assert_true(h.is_live() and g.is_live_game())
	await wait_physics_frames(2)
	return h


## The game scene on session `id`, unhosted, its start carrying `tried` (and `start`).
func _game(id: StringName, tried := Vector2.ZERO, start := Main.NO_START) -> Main:
	Telemetry.log_path = TEST_LOG
	SaveGame.go_inert()
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(id))
	Main.next_seed = 7
	Main.next_start = start
	Main.next_tried = tried
	var game: Main = load("res://main.tscn").instantiate()
	add_child_autofree(game)
	await wait_physics_frames(1)
	return game


func _scripted(g: Main, move := Vector2.ZERO) -> PlayerInput:
	var input := Fx.ScriptedInput.new()
	g.player.set_input(input)
	input.move = move
	return input


## S1 armed: its 0 s cue added movement, the next input slides.
func _armed(g: Main) -> void:
	for f in 10:
		if g.player.slide_armed():
			return
		await wait_physics_frames(1)
	assert_true(g.player.slide_armed(), "S1's cue armed the slide")


## How many times the session said (or queued) the slide's line.
func _line_count(g: Main) -> int:
	var n := g.session_runner.said.count(LINE)
	for l in g.session_runner.queued_lines():
		if l.text == LINE:
			n += 1
	return n


# --- The tried direction -----------------------------------------------------------------------

func test_the_runner_remembers_the_last_tried_direction_snapped_to_8_ways() -> void:
	var g := await _game(S0)
	var runner := g.session_runner
	assert_true(g.player.movement_locked, "S0 cannot move")
	var input := _scripted(g)
	await wait_physics_frames(2)
	assert_eq(runner.last_tried, Vector2.ZERO, "nothing tried yet")
	input.move = Vector2.LEFT
	await wait_physics_frames(2)
	assert_eq(runner.last_tried, Vector2.LEFT)
	input.move = Vector2.ZERO
	await wait_physics_frames(2)
	assert_eq(runner.last_tried, Vector2.LEFT, "a release keeps the last one")
	input.move = Vector2(0.6, -0.75)
	await wait_physics_frames(2)
	assert_eq(runner.last_tried, Vector2(1, -1).normalized(), "a diagonal snaps to 8 ways")
	assert_almost_eq(runner.last_tried.length(), 1.0, 0.0001, "a unit vector")
	input.move = Vector2(0.97, -0.2)
	await wait_physics_frames(2)
	assert_eq(runner.last_tried, Vector2.RIGHT, "a stick near an axis snaps to it")
	input.move = Vector2(0.1, 0.1)
	await wait_physics_frames(2)
	assert_eq(runner.last_tried, Vector2.RIGHT, "a dead-zone nudge is no try")
	assert_eq(g.player.global_position, g.arena.player_start, "the body never moved")


func test_a_session_that_can_move_remembers_no_try() -> void:
	var g := await _game(S1)
	_scripted(g, Vector2.LEFT)
	await wait_physics_frames(5)
	assert_eq(g.session_runner.last_tried, Vector2.ZERO)
	assert_eq(g.session_runner.tried, 0)


# --- The carry ---------------------------------------------------------------------------------

func test_the_capture_carries_the_direction_only_with_the_start() -> void:
	var g := await _game(S0)
	g.session_runner.last_tried = Vector2.LEFT
	var s1 := CampaignDB.get_session(S1)
	g.debrief.open(RunState.session, &"stop", 0)
	assert_true(GameHost.capture_start(g, s1).is_finite(), "S0 -> S1 carries")
	assert_eq(GameHost.capture_tried(g, s1), Vector2.LEFT)
	assert_eq(GameHost.capture_tried(g, CampaignDB.get_session(&"s2_01_tryout")), Vector2.ZERO, "another stage")
	g.debrief.close()
	g.debrief.open(RunState.session, &"lose", 0)
	assert_eq(GameHost.capture_tried(g, s1), Vector2.ZERO, "a death carries nothing")
	assert_eq(GameHost.capture_tried(null, s1), Vector2.ZERO)


func test_restart_retry_the_title_and_a_boot_carry_no_direction() -> void:
	var g := await _game(S0, Vector2.LEFT)
	assert_eq(Main.next_tried, Vector2.ZERO, "consumed in _ready, as next_start")
	assert_eq(g.run_loop.start_tried, Vector2.LEFT, "the start has it")
	assert_false(g.player.is_sliding(), "no movement granted: no slide")
	Main.next_tried = Vector2.LEFT
	g.menu_restart()
	assert_eq(Main.next_tried, Vector2.ZERO, "the pause menu's Restart")
	Main.next_tried = Vector2.LEFT
	g.start_new_build(5)
	assert_eq(Main.next_tried, Vector2.ZERO, "Restart / F5")
	Main.next_tried = Vector2.LEFT
	Main.leave_hook = func(_p: String) -> void: pass
	g._leave_to(StartScreen.TITLE_SCENE)
	assert_eq(Main.next_tried, Vector2.ZERO, "the title")
	g.free()
	# A boot or a resume into S1: nothing was captured, so nothing slides.
	var boot := await _game(S1)
	assert_eq(boot.run_loop.start_tried, Vector2.ZERO)
	assert_false(boot.player.is_sliding())


func test_a_retry_from_the_debrief_carries_no_direction() -> void:
	var h := await _live(S0)
	var g := h.game
	_scripted(g, Vector2.LEFT)
	await wait_physics_frames(3)
	assert_eq(g.session_runner.last_tried, Vector2.LEFT)
	g.debrief.input_delay = 0.0
	g._on_report_ready(&"lose")
	g.debrief.finish_lines()
	g._end_session(&"retry")
	assert_eq(Main.next_tried, Vector2.ZERO)
	await wait_process_frames(3)
	assert_eq(RunState.session.id, S0)
	assert_eq(h.game.run_loop.start_tried, Vector2.ZERO)


# --- The slide ---------------------------------------------------------------------------------

## The whole way: S0 ends (no beat, M60b), S1 starts where S0 left the square; a "left" input
## slides it left at 3x, deaf to the input, to the left wall; then the line once, and speed and
## input are the usual ones.
func test_a_left_try_in_s0_slides_s1_to_the_left_wall() -> void:
	var h := await _live(S0)
	var g := h.game
	_scripted(g, Vector2.UP)
	await wait_physics_frames(3)
	assert_eq(g.session_runner.last_tried, Vector2.UP)
	var wall_x: float = Tuning.TILE
	g.player.global_position = Vector2(wall_x + 400.0, g.arena.player_start.y)
	g.run_loop.end(&"stop")
	for f in 300:
		if g.flow_over:
			break
		await wait_physics_frames(1)
	assert_true(g.flow_over)
	assert_false(g.debrief.is_open(), "M60b: no beat")
	g.flow_next()
	assert_eq(Main.next_tried, Vector2.UP, "the start point still carries the direction")
	await wait_process_frames(3)
	assert_false(is_instance_valid(g), "a fresh instance")
	g = h.game
	assert_eq(RunState.session.id, S1)
	assert_eq(g.run_loop.start_tried, Vector2.UP)
	var p := g.player
	var input := _scripted(g)
	await _armed(g)
	assert_false(p.is_sliding(), "M60b: the carried try moves nothing; it waits for an input")
	assert_almost_eq(p.global_position.x, wall_x + 400.0, 0.01, "where S0 left it")
	input.move = Vector2.LEFT
	await wait_physics_frames(1)
	assert_true(p.is_sliding(), "the first input slides")
	assert_false(p.slid)
	input.move = Vector2.RIGHT   # the player pushes the other way: ignored
	var normal: float = Tuning.player_speed * RunState.rules.player_speed_mult
	var peak := 0.0
	var ticks := 0
	var last_x := p.global_position.x
	var start_y := p.global_position.y
	while p.is_sliding() and ticks < 200:
		await wait_physics_frames(1)
		if p.is_sliding():
			# 0.1: the wall's own push-out on the contact tick.
			assert_lte(p.global_position.x, last_x + 0.1, "never to the right while it slides")
			peak = maxf(peak, -p.velocity.x)
		last_x = p.global_position.x
		ticks += 1
	assert_almost_eq(peak, normal * Tuning.handover_slide_mult, 1.0, "3x the normal speed")
	assert_true(p.slid, "over")
	assert_lt(float(ticks) / 60.0, Tuning.handover_slide_cap, "the wall ended it, not the cap")
	assert_lt(p.global_position.x, wall_x + 40.0, "at the left wall")
	assert_gt(p.global_position.x, wall_x)
	assert_almost_eq(p.global_position.y, start_y, 0.01, "straight left")
	assert_lte(p.velocity.length(), normal + 0.01, "the wall stopped it: no speed left over")
	await wait_physics_frames(3)
	assert_eq(_line_count(g), 1, "the AI says it")
	# Speed and input are the usual ones again.
	var from_x := p.global_position.x
	var fastest := 0.0
	for f in 40:
		await wait_physics_frames(1)
		fastest = maxf(fastest, p.velocity.length())
	assert_gt(p.global_position.x, from_x + 100.0, "the input moves it again")
	assert_almost_eq(fastest, normal, 1.0, "at the normal speed")
	input.move = Vector2.ZERO
	await wait_physics_frames(30)
	assert_eq(_line_count(g), 1, "once")
	assert_false(p.is_sliding())


## From S1's real start (where S0 left the square) every one of the 8 ways ends on a wall,
## well before the cap (owner: "until it hits a wall").
func test_from_s1s_start_every_direction_ends_on_a_wall() -> void:
	var longest := 0.0
	for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1),
			Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
		var dir := Vector2(d).normalized()
		var g := await _game(S1)
		var p := g.player
		var input := _scripted(g)
		assert_eq(g.run_loop.start_point, g.arena.player_start, "S1's own start")
		await _armed(g)
		input.move = dir
		await wait_physics_frames(1)
		input.move = Vector2.ZERO
		var t0 := RunState.game_time
		var ticks := 0
		while p.is_sliding() and ticks < 300:
			await wait_physics_frames(1)
			ticks += 1
		var took := RunState.game_time - t0
		longest = maxf(longest, took)
		assert_true(p.slid, "%s: over" % d)
		assert_lt(took, Tuning.handover_slide_cap - 0.2, "%s: a wall ended it, not the cap" % d)
		assert_eq(p.velocity, Vector2.ZERO, "%s: stopped dead" % d)
		# Against a wall it was heading for: within the body's half size (17 px) of the inner edge.
		var inner := g.arena.bounds.grow(-Tuning.TILE)
		var gap := INF
		if d.x != 0:
			gap = minf(gap, absf((inner.position.x if d.x < 0 else inner.end.x) - p.global_position.x))
		if d.y != 0:
			gap = minf(gap, absf((inner.position.y if d.y < 0 else inner.end.y) - p.global_position.y))
		assert_lt(gap, 20.0, "%s: on its wall" % d)
		gut.p("slide %s: %.2f s to the wall" % [d, took])
		g.free()
		await wait_physics_frames(1)
	gut.p("longest slide from S1's start: %.2f s (cap %.1f s)" % [longest, Tuning.handover_slide_cap])


## The cap is a safety: with more room than any slide from S1's start has (the far side of the
## room, 61 tiles from the left wall), it ends the slide after Tuning.handover_slide_cap.
func test_with_no_wall_in_reach_the_cap_ends_the_slide() -> void:
	var far := Vector2(Tuning.TILE * 62.5, Tuning.TILE * 14.0)
	var g := await _game(S1, Vector2.ZERO, far)
	assert_eq(g.run_loop.start_point, far, "the carried start")
	var p := g.player
	var input := _scripted(g)
	await _armed(g)
	var from := p.global_position
	var t0 := RunState.game_time
	input.move = Vector2.LEFT
	await wait_physics_frames(1)
	assert_true(p.is_sliding())
	input.move = Vector2.DOWN
	var ticks := 0
	while p.is_sliding() and ticks < 300:
		await wait_physics_frames(1)
		ticks += 1
	assert_true(p.slid)
	assert_almost_eq(RunState.game_time - t0, Tuning.handover_slide_cap, 0.05, "the cap, in game time")
	assert_gt(p.global_position.x, Tuning.TILE * 3.0, "no wall reached")
	assert_lt(p.global_position.x, from.x - 800.0, "a long way left")
	# M60b: 1 px plus the cap tick, which reads the input again (one tick of DOWN at the normal speed).
	assert_almost_eq(p.global_position.y, from.y, 1.0 + Tuning.player_speed / 60.0, "the held key did nothing meanwhile")
	assert_lte(p.velocity.length(), Tuning.player_speed + 0.01, "the normal speed at once")
	input.move = Vector2.ZERO
	await wait_physics_frames(40)
	assert_eq(p.velocity, Vector2.ZERO, "it comes to rest")
	assert_eq(_line_count(g), 1)


func test_a_diagonal_slide_ends_at_the_first_wall() -> void:
	var g := await _game(S1)
	var p := g.player
	var input := _scripted(g)
	await _armed(g)
	var from := p.global_position
	input.move = Vector2(1, 1).normalized()
	await wait_physics_frames(1)
	input.move = Vector2.ZERO
	var ticks := 0
	while p.is_sliding() and ticks < 200:
		await wait_physics_frames(1)
		ticks += 1
	assert_true(p.slid)
	assert_lt(float(ticks) / 60.0, Tuning.handover_slide_cap, "the bottom wall, before the cap")
	assert_gt(p.global_position.x, from.x + 100.0)
	assert_gt(p.global_position.y, from.y + 100.0)
	assert_almost_eq(p.global_position.x - from.x, p.global_position.y - from.y, 20.0, "along the diagonal")
	var rest := p.global_position
	await wait_physics_frames(10)
	assert_almost_eq(p.global_position.x, rest.x, 1.0, "stopped at the first wall: no run along it")


func test_movement_added_later_starts_the_slide_then() -> void:
	var g := await _game(S0, Vector2.UP)
	var p := g.player
	var input := _scripted(g)
	await wait_physics_frames(5)
	assert_false(p.is_sliding(), "S0 cannot move yet")
	assert_eq(p.global_position, g.arena.player_start)
	RunState.add_basic(&"movement")
	assert_false(p.is_sliding(), "M60b: movement granted, no input yet: armed, not moving")
	assert_true(p.slide_armed())
	await wait_physics_frames(3)
	assert_eq(p.global_position, g.arena.player_start, "the carried UP moves nothing")
	input.move = Vector2.UP
	await wait_physics_frames(1)
	assert_true(p.is_sliding(), "the first input: it goes")
	input.move = Vector2.ZERO
	await wait_physics_frames(10)
	assert_lt(p.global_position.y, g.arena.player_start.y - 10.0)
	RunState.add_basic(&"movement")
	var ticks := 0
	while p.is_sliding() and ticks < 200:
		await wait_physics_frames(1)
		ticks += 1
	assert_true(p.slid)
	assert_false(p.is_sliding(), "one slide per start")


# --- Zero is a no-op ---------------------------------------------------------------------------

## M60b: the carried direction changes nothing now. The same scripted input on three S1 games
## (carried zero, zero, left) gives the same body tick by tick: each slides on its first input
## (RIGHT), so the comparison would catch the old carried slide leaking back.
func test_a_zero_direction_changes_nothing() -> void:
	var runs: Array = []
	for tried: Vector2 in [Vector2.ZERO, Vector2.ZERO, Vector2.LEFT]:
		var g := await _game(S1, tried)
		var p := g.player
		var input := _scripted(g)
		var trace: Array[Vector2] = []
		for f in 90:
			input.move = Vector2.ZERO if f < 5 else (Vector2.RIGHT if f < 30 else (Vector2.UP if f < 60 else Vector2.ZERO))
			await wait_physics_frames(1)
			trace.append(p.global_position)
			if f < 5:
				assert_false(p.is_sliding(), "%s: nothing before the input" % tried)
		assert_true(p.slid, "%s: the input slid it" % tried)
		assert_gt(trace[29].x, g.arena.player_start.x + 50.0, "right, the input's way")
		p.start_slide(Vector2.ZERO)
		assert_false(p.is_sliding(), "a zero slide is nothing")
		runs.append(trace)
		g.free()
		await wait_physics_frames(1)
	assert_eq(runs[0], runs[1], "zero: the same body tick by tick")
	assert_eq(runs[0], runs[2], "a carried direction: the same body too")


# --- The line, the lean, the tools -------------------------------------------------------------

func test_the_slid_cue_is_s1s_and_parses_bare() -> void:
	var c := Cue.parse("slid: say guilty: %s" % LINE)
	assert_eq(c.problem, "")
	assert_eq(c.when, &"slid")
	assert_false(c.due({}))
	assert_false(c.due({"slid": false}))
	assert_true(c.due({"slid": true}))
	assert_ne(Cue.parse("slid 2: say guilty: x.").problem, "", "it takes no number")
	var s1 := CampaignDB.get_session(S1)
	var mine := s1.cue_list().filter(func(x: Cue) -> bool: return x.when == &"slid")
	assert_eq(mine.size(), 1)
	assert_eq(mine[0].line.text, LINE)
	# M60b: S1's cue list was rewritten for B2, so "appended last" no longer holds.
	assert_eq(s1.problems(), [] as Array[String])


func test_the_square_leans_the_way_it_slides() -> void:
	var g := await _game(S1)
	var strain := g.player.get_node(^"StrainFX") as StrainFX
	var input := _scripted(g)
	await _armed(g)
	input.move = Vector2.LEFT
	await wait_physics_frames(1)
	input.move = Vector2.ZERO
	assert_eq(strain.wanted(), Vector2.LEFT, "running: the lean is the slide's way")
	var ticks := 0
	while g.player.is_sliding() and ticks < 200:
		await wait_physics_frames(1)
		ticks += 1
	assert_eq(strain.wanted(), Vector2.ZERO, "over: no lean")
	var plain := await _game(S1)
	assert_eq((plain.player.get_node(^"StrainFX") as StrainFX).wanted(), Vector2.ZERO)


func test_the_bot_line_prints_the_direction_only_when_there_is_one() -> void:
	var g := await _game(S1, Vector2(-1, 1).normalized(), Vector2(1500.5, 600.25))
	assert_true(BotRuns.end_text(g).ends_with(" start=1500.50,600.25,-1,1"), BotRuns.end_text(g))
	g.free()
	var cold := await _game(S1)
	assert_true(BotRuns.end_text(cold).ends_with(" start=1584.00,672.00"), BotRuns.end_text(cold))
