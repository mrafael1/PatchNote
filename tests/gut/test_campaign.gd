extends GutTest
## M37: the campaign spine (PLAN v8 1.1, 1.2, 1.8, 1.9, section 2). Sessions as data,
## their goals, the death flow (Retry / Move on), the save's schema 2, the start screen
## and the reduce-flashing setting. Every test that makes the save live points it at
## TEST_PATH; after_each puts everything back to the v6 defaults.

const TEST_PATH := "user://save_campaign_test/save.json"
const Fx := preload("res://tests/gut/fixtures.gd")


func before_each() -> void:
	_delete_files()


func after_each() -> void:
	assert_ne(SaveGame.save_path if SaveGame.persist else "", SaveGame.DEFAULT_PATH,
			"no test may leave the real save live")
	CampaignDB.active = false
	SaveGame.go_inert()
	_delete_files()
	StartScreen.save_live = true
	StartScreen.legacy_loop = "--legacy-loop" in OS.get_cmdline_user_args()
	Look.use(Unlocks.FULL_LOOK)
	RunState.reset(0)
	RunState.world = null


func _delete_files() -> void:
	for path in [TEST_PATH, TEST_PATH + ".tmp", "user://save_campaign_test/save.bad.json",
			"user://save_campaign_test/save.v1.json"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _write(text: String) -> void:
	DirAccess.make_dir_recursive_absolute(TEST_PATH.get_base_dir())
	var f := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	f.store_string(text)
	f.close()


## The game scene playing session `id` on the in-memory (inert) save.
func _game(id: StringName) -> Main:
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(id))
	var game: Main = load("res://main.tscn").instantiate()
	add_child_autofree(game)
	await wait_physics_frames(2)
	return game


func _session(id: StringName, goal := SessionDef.SURVIVE, value := 10.0) -> SessionDef:
	var s := SessionDef.new()
	s.id = id
	s.title = String(id)
	s.goal = goal
	s.goal_value = value
	return s


# --- The data -----------------------------------------------------------------------

func test_the_campaign_has_no_problems() -> void:
	assert_eq(CampaignDB.problems(), [] as Array[String])
	# M62a: 12 sessions plus the look's two road chapters (s1_look after S3 on the assets road,
	# s2_look before S9 on the other); the player's numbers skip them (number_of).
	# M63a: plus the gameplay branch's chapter (s1_genre, G1-G2, road `both`) before S4.
	# M63b: plus the three item chapters (G3-G5, road `both`) after it. M63c: plus YOUR GENRE's (G6).
	# M64.2: plus the gameplay road's look before G6 (s1_look_late); the dash before the enemies.
	# M64.4: plus the finale's cooking stub (s2_06_finale) at the end: the road ends there until M65.
	assert_eq(CampaignDB.size(), 28)   # M65a: + the boss; M64.9: + the newcomer's five (s1_explore, three tryouts, s1_genre_hud)
	assert_eq(CampaignDB.session(0).id, &"s1_00_nothing", "S0: nothing")
	assert_eq(CampaignDB.index_of(&"s1_03_shooting"), 3)
	assert_eq(CampaignDB.session(4).id, &"s1_look", "the look, X1=ASSETS (M62a)")
	assert_eq(CampaignDB.session(5).id, &"s1_genre", "the genre, either road (M63a)")
	assert_eq(CampaignDB.session(6).id, &"s1_dash", "G5 (M63b; first since M64.2)")
	assert_eq(CampaignDB.session(7).id, &"s1_enemies", "G3 (M63b)")
	assert_eq(CampaignDB.session(8).id, &"s1_map", "G4 (M63b; off the road since M64.2)")
	assert_eq(CampaignDB.session(9).id, &"s1_look_late", "the look, X1=GAMEPLAY (M64.2)")
	assert_eq(CampaignDB.session(10).id, &"s1_genre_show", "G6 (M63c)")
	for i in 5:
		assert_eq(CampaignDB.session(11 + i).id, [&"s1_genre_hud", &"s1_explore", &"s1_tryout_1", &"s1_tryout_2", &"s1_tryout_3"][i], "M64.9: the newcomer's road (M64.15: the genre's slot first)")
	assert_eq(CampaignDB.session(16).id, &"s1_doors", "M68: the map, doors with rewards")
	assert_eq(CampaignDB.session(17).id, &"s1_boss", "M65a: the boss, after the doors")
	assert_eq(CampaignDB.session(18).id, &"s1_04_level", "off the road (M64.2)")
	assert_eq(CampaignDB.session(19).id, &"s1_05_wrong")
	assert_eq(CampaignDB.session(20).id, &"s1_06_playground", "S6 ends Stage 1 (M42)")
	assert_eq(CampaignDB.session(21).id, &"s2_01_tryout", "S7 opens Stage 2 (M43; passed by after G1, M63a)")
	assert_eq(CampaignDB.session(22).id, &"s2_02_day_one", "S8 (M47; passed by after G6, M63c)")
	assert_eq(CampaignDB.session(23).id, &"s2_look", "the look for a save that missed it in Stage 1 (M62a)")
	assert_eq(CampaignDB.session(24).id, &"s2_03_paint", "S9 (M48b)")
	assert_eq(CampaignDB.session(25).id, &"s2_04_levels", "S10 (M50.3c)")
	assert_eq(CampaignDB.session(26).id, &"s2_05_depth", "S11 (M51)")
	assert_eq(CampaignDB.session(27).id, &"s2_06_finale", "the finale, cooking (M64.4)")
	assert_null(CampaignDB.session(28))
	for id: StringName in [&"s1_05_wrong", &"s1_06_playground", &"s2_03_paint", &"s2_04_levels", &"s2_05_depth"]:
		assert_true(CampaignDB.get_session(id).off_road, "%s is off the road (M64.4)" % id)
	for n in 12:
		var ids := []
		for i in CampaignDB.size():
			if CampaignDB.session(i).road == &"" and CampaignDB.number_of(CampaignDB.session(i)) == n:
				ids.append(CampaignDB.session(i).id)
		assert_eq(ids.size(), 1, "one S%d" % n)
	assert_eq(CampaignDB.cooking().id, &"s2_06_finale", "M64.4: the finale cooks (M65 builds it)")


func test_lines_parse_a_condition_an_expression_and_the_text() -> void:
	var l := Line.parse("died guilty: Too many at once. My bad.")
	assert_eq([l.when, l.expression, l.text, l.problem], [&"died", &"guilty", "Too many at once. My bad.", ""])
	l = Line.parse("happy: Oh. That works.")
	assert_eq([l.when, l.expression, l.text], [&"", &"happy", "Oh. That works."])
	l = Line.parse("mascot:blob proud: I'm squishy.")
	assert_eq([l.when, l.expression, l.text], [&"mascot:blob", &"proud", "I'm squishy."])
	l = Line.parse("Note: this is all text.")
	assert_eq([l.when, l.expression, l.text], [&"", &"idle", "Note: this is all text."], "an unknown word is text")
	l = Line.parse("_ x")
	assert_eq([l.expression, l.text], [&"idle", "_ x"])
	assert_ne(Line.parse("happy:").problem, "", "an empty line is a problem")
	assert_eq(Line.parse("mascot: hi").text, "mascot: hi", "a bare prefix is no condition: text")
	assert_eq(Line.parse("mascot:blob died: hi").text, "mascot:blob died: hi", "two conditions: text")


func test_line_conditions_read_the_context() -> void:
	var ctx := {"outcome": &"died", "hits": 0, "attempt": 2, "mascot": &"blob", "shipped": [&"enemy_tank"]}
	for c: Array in [["died", true], ["won", false], ["hit_none", true], ["hit_lots", false],
			["retry", true], ["first_try", false], ["mascot:blob", true], ["mascot:cursor", false],
			["answer:enemy_tank", true], ["answer:enemy_bomber", false]]:
		assert_eq(Line.make("x", &"idle", StringName(c[0])).passes(ctx), c[1], c[0])
	assert_false(Line.make("x", &"idle", &"died").passes({}), "a missing key fails the line")
	assert_true(Line.make("x").passes({}), "no condition, always said")


func test_cues_parse_and_come_due() -> void:
	var c := Cue.parse("at 15: spawn chaser 2")
	assert_eq([c.when, c.value, c.action, c.archetype, c.count, c.problem], [&"at", 15.0, &"spawn", &"chaser", 2, ""])
	c = Cue.parse("kills 10: say proud: Ten!")
	assert_eq([c.when, c.action, c.line.expression, c.line.text], [&"kills", &"say", &"proud", "Ten!"])
	assert_false(c.due({"kills": 9}))
	assert_true(c.due({"kills": 10}))
	c = Cue.parse("hit: say Ouch.")
	assert_true(c.due({"hit": true}))
	assert_eq(Cue.parse("at 40: event wrong_variable").target, &"wrong_variable")
	for bad in ["at x: say hi", "soon: say hi", "at 5: dance", "at 5: spawn dragon", "at 5 say hi",
			"hit 3: say hi", "at 5: spawn chaser 0", "at 5: edit"]:
		assert_ne(Cue.parse(bad).problem, "", bad)


# --- M42: the hp cue time and the `ended` line condition -----------------------------

func test_hp_cue_parses_and_fires_once_at_or_below() -> void:
	var c := Cue.parse("hp 2: edit edit_slowmo")
	assert_eq([c.problem, c.when, c.value, c.action, c.target], ["", &"hp", 2.0, &"edit", &"edit_slowmo"])
	assert_false(c.due({"hp": 3.0}), "above the threshold")
	assert_true(c.due({"hp": 2.0}), "at it")
	assert_true(c.due({"hp": 1.0}), "below it")
	assert_false(c.due({"hp": 0.0}), "a death never fires it")
	assert_false(c.due({"hp": -1.0}), "-1: no health (or no player)")
	assert_false(c.due({}), "no hp in the context")
	assert_ne(Cue.parse("hp: edit edit_slowmo").problem, "", "hp needs a number")


func test_hp_cue_needs_health() -> void:
	var s := _session(&"hp_fixture", SessionDef.KILLS, 10.0)
	s.basics = [&"movement", &"shooting"]
	s.cues = PackedStringArray(["hp 2: edit edit_slowmo"])
	assert_string_contains("
".join(s.problems()), "hp needs the health basic")
	s = _session(&"hp_fixture", SessionDef.KILLS, 10.0)
	s.basics = [&"movement", &"shooting", &"health"]
	s.cues = PackedStringArray(["hp 2: edit edit_slowmo"])
	assert_eq(s.problems(), [] as Array[String], "with health: fine")
	s = _session(&"hp_fixture", SessionDef.KILLS, 10.0)
	s.basics = [&"movement"]
	s.cues = PackedStringArray(["at 5: add health", "hp 2: say worried: Careful."])
	assert_eq(s.problems(), [] as Array[String], "a cue that adds health is enough")


func test_the_session_runner_reads_hp_only_with_health() -> void:
	var game := await _game(&"s1_01_move")
	assert_false(Unlocks.has_basic(&"health"))
	assert_eq(game.session_runner._player_hp(), -1.0, "no health yet: hp cues never fire")
	RunState.add_basic(&"health")
	var h := Component.find(game.player, Health) as Health
	assert_eq(game.session_runner._player_hp(), h.hp(), "with health: the player's HP")


func test_ended_condition() -> void:
	var l := Line.parse("ended happy: x")
	assert_eq([l.problem, l.when, l.expression], ["", &"ended", &"happy"])
	assert_true(l.passes({"outcome": &"won"}), "won")
	assert_true(l.passes({"outcome": &"stopped"}), "stopped")
	assert_false(l.passes({"outcome": &"died"}), "died: a Retry may follow")
	assert_false(l.passes({"outcome": &"died", "moved_on": false}))
	assert_true(l.passes({"outcome": &"died", "moved_on": true}), "died, then Move on")
	assert_false(l.passes({}), "no outcome (intro, cues): never")
	var s := _session(&"ended_fixture")
	s.intro = PackedStringArray(["ended happy: too early"])
	assert_string_contains("
".join(s.problems()), "intro line cannot depend on the outcome")
	s = _session(&"ended_fixture")
	s.cues = PackedStringArray(["at 5: say ended happy: x"])
	assert_string_contains("
".join(s.problems()), "cannot depend on the outcome")
	s = _session(&"ended_fixture")
	s.debrief = PackedStringArray(["ended happy: x"])
	assert_eq(s.problems(), [] as Array[String], "a debrief line may wait for the end")
	var ctx := CampaignDB.line_context(s, &"died", 0, [], true)
	assert_true(ctx.moved_on)
	assert_false(CampaignDB.line_context(s, &"died").moved_on)
	assert_false(CampaignDB.line_context(s).has("moved_on"), "no outcome, no moved_on")


## A fixture session with `ended` lines (S6 is content; this pins the code path).
func _ended_session() -> SessionDef:
	var s := _session(&"ended_fixture", SessionDef.KILLS, 10.0)
	s.debrief = PackedStringArray(["died guilty: That one's on me.", "stopped thinking: Time's up.",
			"ended happy: It's over.", "ended thinking: What next?"])
	s.notes = PackedStringArray(["A fixture note"])
	return s


func _debrief() -> DebriefScreen:
	var d := DebriefScreen.new()
	add_child_autofree(d)
	d.input_delay = 0.0
	return d


func test_ended_lines_play_on_a_won_or_stopped_debrief() -> void:
	var d := _debrief()
	d.open(_ended_session(), &"win", 0)
	d.finish_lines()
	assert_eq(d.said, ["It's over.", "What next?"] as Array[String])
	assert_eq(d.choices(), [DebriefScreen.NEXT])
	d.close()


func test_a_death_then_move_on_plays_the_ended_lines_then_the_notes() -> void:
	var d := _debrief()
	d.open(_ended_session(), &"lose", 2)
	assert_false(d.lines.any(func(l: Line) -> bool: return l.when == &"ended"), "Retry may follow: no ending yet")
	d.finish_lines()
	assert_eq(d.said, ["That one's on me."] as Array[String])
	assert_eq(d.choices(), [DebriefScreen.RETRY, DebriefScreen.MOVE_ON])
	assert_eq(d._notes.text, "", "no notes before Move on")
	var moved := []
	d.move_on_requested.connect(func() -> void: moved.append(true))
	assert_true(d.choose(DebriefScreen.MOVE_ON))
	assert_eq(moved.size(), 0, "the ending plays first")
	assert_eq(d.phase, DebriefScreen.LINES)
	d.finish_lines()
	assert_eq(d.said, ["That one's on me.", "It's over.", "What next?"] as Array[String])
	assert_eq(d.choices(), [DebriefScreen.NEXT])
	assert_string_contains(d._notes.text, "A fixture note")
	assert_true(d.choose(DebriefScreen.NEXT))
	assert_eq(moved.size(), 1, "then the way on moves on")
	d.close()


func test_move_on_without_ended_lines_or_a_fork_moves_on_at_once() -> void:
	var d := _debrief()
	var s := _session(&"plain_fixture", SessionDef.KILLS, 10.0)
	s.debrief = PackedStringArray(["died guilty: Oops."])
	d.open(s, &"lose", 0)
	d.finish_lines()
	var moved := []
	d.move_on_requested.connect(func() -> void: moved.append(true))
	assert_true(d.choose(DebriefScreen.MOVE_ON))
	assert_eq(moved.size(), 1, "S0-S5 as before")
	d.close()


# --- M42: S6, the end of Stage 1 ------------------------------------------------------

func test_s6_is_the_playground() -> void:
	var s := CampaignDB.get_session(&"s1_06_playground")
	assert_eq(s.problems(), [] as Array[String])
	# M47.6c1 (PLAN v9.4 0.8): a fixed set of 28 (owner: 25-30), a hidden 180 s cap.
	assert_eq([s.goal, s.enemy_total, s.time_limit, s.spawn_rate, s.spawn_cap, s.bump, s.fork],
			[SessionDef.CLEAR, 28, 180.0, 1.3, 1.3, &"minor", &""])
	assert_true(&"version" in s.basics, "the stamp from frame one")
	var edits: Array = s.cue_list().map(func(c: Cue) -> Array: return [c.when, c.value, c.target, c.seconds, c.quiet])
	assert_eq(edits, [[&"at", 8.0, &"edit_gift_explode", -1.0, false], [&"kills", 10.0, &"edit_big_enemies", -1.0, false],
			[&"kills", 18.0, &"edit_inverted", -1.0, false], [&"kills", 18.0, &"edit_slowmo", 10.0, true]],
			"M47.6c1: the story re-keyed to 28: the gift, big enemies, then the flip with slow-mo (10 kills inverted)")
	assert_false(s.intro[1].contains("Forty"), "no count in the lines")


## M47.6c1 (owner: S3 ends at 3 kills): a clear set of three. M60b (B6): the three come at once,
## right after the gun ships live.
func test_s3_is_three_kills() -> void:
	var s := CampaignDB.get_session(&"s1_03_shooting")
	assert_eq([s.goal, s.enemy_total, s.time_limit], [SessionDef.CLEAR, 0, 120.0])
	assert_eq(s.cue_spawn_total(), 3)
	var spawns := s.cue_list().filter(func(c: Cue) -> bool: return c.action == &"spawn")
	assert_eq(spawns.map(func(c: Cue) -> Array: return [c.when, c.value, c.count]), [[&"at", 7.0, 3]])
	var says := s.cue_list().filter(func(c: Cue) -> bool: return c.when == &"kills" and c.action == &"say")
	assert_eq(says.map(func(c: Cue) -> float: return c.value), [1.0, 2.0])
	assert_eq(s.problems(), [] as Array[String])


## M43.2 (G13b): nothing S5 says counts seconds. M47.6c1: S5 clears or ends 4.5 s after its
## script (the gravity); the owner's answer (design 10 Q1): only the new enemy comes more often.
func test_s5_lines_fit_a_kill_goal() -> void:
	var s := CampaignDB.get_session(&"s1_05_wrong")
	assert_eq([s.goal, s.end_kinds(), s.end_after, s.time_limit], [SessionDef.CLEAR,
			[SessionDef.CLEAR, SessionDef.SCRIPT] as Array[StringName], 4.5, 120.0])
	assert_eq(s.spawn_rate, 0.8, "the crowd's base rate is not raised (owner)")
	assert_true(s.spawn_weights.has(SessionDef.FORK_ENEMY), "the new enemy's share of the crowd")
	assert_gt(s.cue_list().filter(func(c: Cue) -> bool: return c.action == &"spawn" and c.archetype == SessionDef.FORK_ENEMY).size(), 1)
	assert_ne(s.end_line, "", "the AI calls the script's end")
	assert_eq(s.problems(), [] as Array[String])
	var texts: Array[String] = []
	for l in s.intro_lines() + s.debrief_lines():
		texts.append(l.text)
	for c in s.cue_list():
		if c.line != null:
			texts.append(c.line.text)
	for t in texts:
		for word in ["Ninety", "Sixty", "seconds"]:
			assert_false(t.contains(word), "'%s' says %s" % [t, word])
	# M64: S5's stopped line has two wordings (with its gravity, or after the flow's glitch).
	assert_true(s.debrief_lines().any(func(l: Line) -> bool: return Line.condition_parts(String(l.when)).has("stopped")),
			"a time limit needs its line")


func test_the_quiet_edit_word() -> void:
	var c := Cue.parse("kills 27: edit edit_slowmo 10 quiet")
	assert_eq([c.problem, c.when, c.value, c.target, c.seconds, c.quiet], ["", &"kills", 27.0, &"edit_slowmo", 10.0, true])
	c = Cue.parse("at 5: edit edit_slowmo quiet")
	assert_eq([c.problem, c.target, c.seconds, c.quiet], ["", &"edit_slowmo", -1.0, true])
	assert_false(Cue.parse("at 5: edit edit_slowmo 10").quiet)
	assert_ne(Cue.parse("at 5: edit edit_slowmo loud").problem, "", "an unknown word")
	assert_false(Cue.parse("at 5: edit quiet").quiet, "a lone quiet is an id (problems() refuses it)")


func test_a_quiet_edit_needs_a_warned_edit_at_its_time() -> void:
	var s := _session(&"q")
	s.basics = [&"movement"]
	s.cues = PackedStringArray(["kills 5: edit edit_slowmo quiet"])
	assert_string_contains("\n".join(s.problems()), "a quiet edit needs an earlier warned edit cue")
	s = _session(&"q2")
	s.basics = [&"movement"]
	s.cues = PackedStringArray(["kills 4: edit edit_inverted", "kills 5: edit edit_slowmo quiet"])
	assert_string_contains("\n".join(s.problems()), "a quiet edit needs", "not the same time")
	s = _session(&"q3")
	s.basics = [&"movement"]
	s.cues = PackedStringArray(["kills 5: edit edit_slowmo quiet", "kills 5: edit edit_inverted"])
	assert_string_contains("\n".join(s.problems()), "a quiet edit needs", "the warned one must come first")
	s = _session(&"q4")
	s.basics = [&"movement"]
	s.cues = PackedStringArray(["kills 5: edit edit_inverted", "kills 5: edit edit_slowmo quiet"])
	assert_false("\n".join(s.problems()).contains("quiet"))


## M43: the last session is the data's (S7 today); S6 offers Next.
func test_the_last_session_offers_to_be_continued() -> void:
	var last := CampaignDB.session(CampaignDB.size() - 1)
	var d := _debrief()
	d.open(last, &"win", 0)
	d.finish_lines()
	if d.fork() != null:   # M51: S11 asks fork_hud first
		assert_true(d.pick(0))
		d.finish_lines()
	assert_eq(d.choices(), [DebriefScreen.LAST])
	d.close()
	d = _debrief()
	d.open(CampaignDB.get_session(&"s1_06_playground"), &"win", 0)
	d.finish_lines()
	assert_true(d.said.has("Okay. It's a game. A small one."))
	assert_eq(d.choices(), [DebriefScreen.NEXT], "S6 is no longer the last (M43)")
	assert_string_contains(d._notes.text, "A small game")
	d.close()
	d = _debrief()
	d.open(CampaignDB.get_session(&"s1_05_wrong"), &"win", 0)
	d.finish_lines()
	assert_eq(d.choices(), [DebriefScreen.NEXT], "S5 is no longer the last")
	d.close()
	assert_string_contains(DebriefScreen.notes_text(CampaignDB.get_session(&"s1_06_playground")), "A small game")


func test_s6_died_then_move_on_still_ends_the_stage() -> void:
	var d := _debrief()
	d.open(CampaignDB.get_session(&"s1_06_playground"), &"lose", 3)
	d.finish_lines()
	assert_true(d.said.has("That one's on me. Want another go, or should I just patch it?"))
	assert_false(d.said.has("Okay. It's a game. A small one."))
	assert_eq(d.choices(), [DebriefScreen.RETRY, DebriefScreen.MOVE_ON])
	var moved := []
	d.move_on_requested.connect(func() -> void: moved.append(true))
	assert_true(d.choose(DebriefScreen.MOVE_ON))
	assert_eq(moved.size(), 0)
	d.finish_lines()
	assert_true(d.said.has("Okay. It's a game. A small one."))
	assert_true(d.said.has("Next: what kind of shooter is it?"))
	assert_eq(d.choices(), [DebriefScreen.NEXT], "M43: Stage 2 comes next")
	assert_string_contains(d._notes.text, "A small game")
	assert_true(d.choose(DebriefScreen.NEXT))
	assert_eq(moved.size(), 1)
	d.close()


func test_s6_retry_does_not_play_the_ending() -> void:
	var d := _debrief()
	d.open(CampaignDB.get_session(&"s1_06_playground"), &"lose", 3)
	assert_false(d.lines.any(func(l: Line) -> bool: return l.when == &"ended"))
	d.finish_lines()
	var retried := []
	d.retry_requested.connect(func() -> void: retried.append(true))
	assert_true(d.choose(DebriefScreen.RETRY))
	assert_eq(retried.size(), 1)
	assert_false(d.said.has("Okay. It's a game. A small one."))
	d.close()


## M47: the campaign is done after its last playable session; the title says "to be continued".
## M64.4: the finale cooks (s2_06_finale, M65), so Continue shows its card.
func test_done_campaign_shows_to_be_continued() -> void:
	SaveGame.go_live(TEST_PATH, true)
	assert_eq(CampaignDB.cooking_index(), CampaignDB.size() - 1, "M64.4: the finale cooks, last")
	# M62a: the save's own way through (no road picked: the gameplay road, s2_look before S9).
	var played: Array[StringName] = []
	for i in CampaignDB.size():
		if CampaignDB.is_done():
			break
		var s := CampaignDB.current()
		played.append(s.id)
		if DashLesson.teaches(s) and not ChangeDB.get_fork(&"fork_dash").is_answered():
			CampaignDB.answer_fork(&"fork_dash", DashLesson.BASIC)   # M64.6: its P3 ships the dash (a patch)
		CampaignDB.complete(s)
	assert_true(CampaignDB.is_done())
	assert_false(&"s1_dash" in played, "M64.6: the dash's chapter is off the road")
	# M64.9 (PLAN v10.5 0.15.4): a fresh save is the newcomer's: S3, the look, the enemies, the three
	# tryouts and the genre's HUD; the gameplay road's G1, look and show, S7 and S8 are passed by.
	assert_true(&"s1_look" in played, "M64.9: the look right after S3")
	assert_false(&"s1_look_late" in played or &"s2_look" in played, "the look once")
	assert_false(&"s1_genre" in played, "M64.9: no G1: the genre is played, not picked out of nowhere")
	for id: StringName in [&"s1_enemies", &"s1_explore", &"s1_tryout_1", &"s1_tryout_2", &"s1_tryout_3", &"s1_genre_hud"]:
		assert_true(id in played, "M64.9: %s plays" % id)
	assert_false(&"s2_01_tryout" in played, "M63a: and S7's tastes are passed by")
	assert_false(&"s1_map" in played or &"s1_04_level" in played, "M64.2: no map chapter, no S4")
	assert_false(&"s1_genre_show" in played, "M64.9: the tryouts stand for the show")
	for late: StringName in [&"s1_05_wrong", &"s1_06_playground", &"s2_03_paint", &"s2_04_levels", &"s2_05_depth"]:
		assert_false(late in played, "%s is off the road (M64.4)" % late)
	assert_false(&"s2_02_day_one" in played, "M64.9: S8 is passed by on the newcomer's road")
	assert_eq(played.size(), 13)   # M65a: + the boss; M68: + the doors
	# M64.9: the look's two patches (its own, the dash's in P3), the enemies', the explore's and two
	# tryouts', the genre's minor at the third tryout, P4's patch.
	assert_eq(SaveGame.version().label(), "v1.0.0", "M65b: the boss ships v1.0; before it: the genre's minor, P4's patch, the map's (M68), the boss's (M65a)")
	assert_true(StartScreen.campaign_line().ends_with("v1.0.0 · to be continued"), StartScreen.campaign_line())
	assert_eq(StartScreen.continue_target(), StartScreen.GAME_SCENE, "M64.5: Continue roams the game while the finale cooks")
	assert_eq(CookingScreen.after_campaign_scene(), CookingScreen.SCENE)
	var screen := await _screen()
	assert_true(screen.continue_button.visible, "the cooking card is left to continue to")


func test_a_broken_campaign_reports_each_problem() -> void:
	var c := CampaignDef.new()
	var a := _session(&"a")
	a.stage = 2
	a.basics = [&"teleport"]
	a.enemies = [&"chaser"]
	a.intro = PackedStringArray(["won happy: too early"])
	a.cues = PackedStringArray(["at 5: event no_such_event", "at 6: edit edit_nope", "soon: say hi", "at 3: say died: no",
			"at 7: say event:wrong_variable happy: x"])
	a.ships = [&"no_such_change"]
	a.fork = &"fork_enemy"
	var b := _session(&"a", &"dance")
	b.stage = 1
	b.fork = &"fork_enemy"
	b.more_forks = [&"fork_mascot", &"fork_mascot", &"no_such_fork"] as Array[StringName]
	var d := _session(&"d")
	d.stage = 1
	d.more_forks = [&"fork_mascot"] as Array[StringName]
	b.time_limit = 30.0
	b.look = "neon"
	b.bump = &"major"
	c.sessions = [a, b, d]
	var text := "\n".join(CampaignDB.problems(c))
	for expected in ["unknown basic teleport", "enemies listed without the enemies basic",
			"intro line cannot depend on the outcome", "unknown event no_such_event", "a cue line cannot depend on an event", "unknown edit edit_nope", "unknown cue time",
			"cannot depend on the outcome", "ships unknown change no_such_change", "unknown goal dance",
			"time_limit is for kills and clear goals only", "no look neon", "bump must be patch or minor",
			"listed twice", "goes back to stage 1", "fork fork_enemy is asked twice",
			"fork fork_mascot is asked twice", "no fork no_such_fork", "fork fork_mascot is asked twice (a, d)"]:
		assert_string_contains(text, expected)


# --- Goals -------------------------------------------------------------------------

func _loop(kind: StringName, value: float, limit := 0.0) -> RunLoop:
	RunState.reset(7)
	var loop := RunLoop.new()
	loop.set_goal(kind, value, limit)
	add_child_autofree(loop)
	loop.begin()
	return loop


func test_a_survive_goal_wins_when_its_clock_runs_out() -> void:
	var loop := _loop(SessionDef.SURVIVE, 30.0)
	await wait_physics_frames(3)
	assert_false(loop.is_over())
	assert_eq(loop.goal_text().left(7), "Survive")
	loop.goal_clock = 29.99
	await wait_physics_frames(3)
	assert_true(loop.is_over())
	assert_eq(loop.outcome, &"win")
	assert_eq(loop.record.session, "")
	assert_eq(loop.record.goal.kind, "survive")


func test_a_held_clock_does_not_count() -> void:
	var loop := _loop(SessionDef.SURVIVE, 30.0)
	await wait_physics_frames(2)
	loop.hold_clock(&"event", true)
	var held := loop.goal_clock
	await wait_physics_frames(30)
	assert_eq(loop.goal_clock, held)
	assert_true(loop.clock_held())
	loop.hold_clock(&"event", false)
	await wait_physics_frames(30)
	assert_gt(loop.goal_clock, held + 0.3)


func test_a_kills_goal_wins_at_its_count_and_stops_at_its_limit() -> void:
	var loop := _loop(SessionDef.KILLS, 5.0, 60.0)
	await wait_physics_frames(2)
	assert_eq(loop.goal_text(), "Kills 0/5")
	RunState.kills = 5
	await wait_physics_frames(2)
	assert_eq(loop.outcome, &"win")
	loop = _loop(SessionDef.KILLS, 5.0, 60.0)
	loop.goal_clock = 60.0
	await wait_physics_frames(2)
	assert_eq(loop.outcome, RunLoop.STOPPED)


func test_a_stop_goal_ends_stopped_after_the_read_beat() -> void:
	var loop := _loop(SessionDef.STOP, 5.0)
	loop.goal_clock = 5.0
	await wait_physics_frames(2)
	assert_true(loop.stop_said)
	assert_false(loop.is_over(), "the AI's line gets its read time")
	loop.goal_clock = 5.0 + Tuning.smoke_stop_read
	await wait_physics_frames(2)
	assert_eq(loop.outcome, RunLoop.STOPPED)


# --- A session in the game scene ----------------------------------------------------

func test_the_first_session_cannot_move_and_has_nothing() -> void:
	var game := await _game(&"s1_00_nothing")
	assert_eq(RunState.session.id, &"s1_00_nothing")
	assert_true(game.player.movement_locked)
	assert_true(game.player.shooting_locked, "no gun at first (owner, 2026-11-23)")
	assert_true(game.player.dash_locked, "no dash at first")
	assert_false(game.spawner.enabled)
	assert_eq(game.arena.blocks.size(), 4, "no level: an empty box")
	assert_false(game.director.enabled, "no prompts in the campaign")
	assert_eq(Unlocks.pool(), [] as Array[Mutation])
	assert_eq(Unlocks.look(), {"tier": 0, "take": ""})
	assert_eq(game.run_loop.goal, SessionDef.SCRIPT, "M47.6c1: it ends after its script")
	assert_eq(game.session_runner.said, ["there. that square is you."], "the first intro line is said at once")
	assert_string_contains(Main.boot_line(), "session s1_00_nothing")


## M60b (B2): movement ships live at 0 s (a cue), then a few seconds of moving alone.
func test_movement_comes_alone_for_five_seconds() -> void:
	var game := await _game(&"s1_01_move")
	assert_false(game.player.movement_locked, "B2 adds movement on its first tick")
	assert_true(&"movement" in RunState.session_added)
	assert_true(game.player.shooting_locked)
	assert_false(game.spawner.enabled, "no enemies basic: nothing spawns")
	# M47.6c1: a script ending: the last `at` cue (10 s) closes the script, end_after (2 s) of
	# game time later it stops (about 12 s in all).
	assert_eq(game.run_loop.goal, SessionDef.SCRIPT)
	assert_eq(game.hud.goal_shown(), "", "no goal text (owner, 2026-11-23)")
	assert_eq(game.run_loop.end_after, 2.0)
	game.run_loop.goal_clock = 7.0
	await wait_physics_frames(3)
	assert_eq(game.session_runner.fired_count(), 2, "the add at 0 s and the AI's line at 7 s")
	assert_lt(game.run_loop.script_done_at, 0.0, "the 10 s line is still to come")
	game.run_loop.goal_clock = 10.0
	await wait_physics_frames(3)
	assert_gte(game.run_loop.script_done_at, 0.0, "the script is done")
	var done_at: float = game.run_loop.script_done_at
	RunState.game_time = done_at + 1.9
	await wait_physics_frames(1)
	assert_false(game.run_loop.is_over(), "the quiet tail is 2 s of game time")
	RunState.game_time = done_at + 2.0
	await wait_physics_frames(2)
	assert_eq(game.run_loop.outcome, RunLoop.STOPPED)
	assert_eq(game.run_loop.end_reason, &"script")


func test_enemies_overrun_you_and_dying_is_the_way_on() -> void:
	var game := await _game(&"s1_02_enemies")
	assert_true(game.spawner.enabled)
	assert_true(game.player.shooting_locked, "dodge only: the gun ships after this session")
	assert_eq(game.run_loop.goal, SessionDef.OVERRUN)
	assert_eq(game.hud.goal_shown(), "", "no goal text: more just keep coming")
	assert_eq(game.spawner.current_cap(), int(RunState.rules.max_enemies * 0.12))
	game.run_loop.goal_clock = 1.0
	await wait_physics_frames(3)
	assert_gte(RunState.count(&"enemy"), 1, "the AI drops the first chaser by hand")
	game.run_loop.goal_clock = 13.0
	await wait_physics_frames(3)
	assert_gt(RunState.count(&"enemy"), game.spawner.current_cap(),
			"the cues pile on past the spawner's cap")
	# M60b (B4): the fix kills; the death is the way on, with no debrief and no ask.
	game.run_loop.goal_clock = 15.5
	await wait_physics_frames(int(Tuning.report_delay * 60) + 5)
	assert_eq(game.run_loop.outcome, &"lose", "the scripted death")
	assert_false(game.debrief.is_open(), "no debrief")
	assert_true(game.flow_over)
	assert_eq(game.session_outcome(), &"died")
	game.flow_next()
	assert_eq(CampaignDB.current().id, &"s1_03_shooting")
	assert_eq(SaveGame.version().label(), "v0.1.0", "the session counts as done")


func test_an_overrun_survived_to_the_end_is_stopped() -> void:
	var loop := _loop(SessionDef.OVERRUN, 45.0, 0.0)
	loop.goal_clock = 45.0
	loop._update_goal()
	assert_eq(loop.outcome, RunLoop.STOPPED)


func test_shooting_comes_with_a_fixed_set_of_three() -> void:
	var game := await _game(&"s1_03_shooting")
	assert_true(game.player.shooting_locked, "M60b (B5): an empty arena first, no gun yet")
	assert_true(game.player.dash_locked, "the dash ships after this session")
	assert_eq(game.run_loop.goal, SessionDef.CLEAR)
	assert_eq(game.hud.goal_shown(), "", "M47.6c1: no goal text in a campaign session")
	game.run_loop.goal_clock = 6.6
	await wait_physics_frames(3)
	assert_false(game.player.shooting_locked, "B6: the gun ships live")
	RunState.kills = 1
	await wait_physics_frames(3)
	assert_eq(game.session_runner.said.has("oh. that works.") or game.session_runner.queued_lines().any(
			func(l: Line) -> bool: return l.text == "oh. that works."), true, "the first kill: 'oh. that works.'")
	RunState.kills = 15
	await wait_physics_frames(3)
	assert_false(game.run_loop.is_over(), "kills alone never end a clear session: its set is still to come")
	assert_eq(game.session_runner.pending_spawns(), 3, "the three at 7 s")


## M60b: S3 is a flow chapter (a death restarts it with no ask), so the death flow is S4's.
func test_a_death_offers_retry_and_move_on() -> void:
	var game := await _game(&"s1_04_level")
	game.run_loop.end(&"lose")
	await wait_physics_frames(int(Tuning.report_delay * 60) + 5)
	assert_true(game.debrief.is_open())
	assert_eq(game.debrief.outcome, &"died")
	assert_eq(game.debrief.choices(), [] as Array[String], "no buttons while the lines play")
	_through_lines(game)
	assert_null(game.debrief.fork(), "a death does not ask the fork before Move on")
	assert_eq(game.debrief.choices(), [DebriefScreen.RETRY, DebriefScreen.MOVE_ON])
	assert_eq(game.debrief.lines.map(func(l: Line) -> String: return l.text)[0],
			"Too many at once. My bad.", "the died line comes first")
	game._end_session(&"retry")
	assert_eq(SaveGame.attempts(&"s1_04_level"), 1)
	assert_eq(CampaignDB.current().id, &"s1_04_level", "Retry plays the same session")
	assert_eq(CampaignDB.attempt(&"s1_04_level"), 2)
	game._end_session(&"move_on")
	assert_eq(CampaignDB.current().id, &"s1_05_wrong", "Move on counts the session as done")
	assert_eq(SaveGame.version().label(), "v0.1.0")


## A Space tap meant for the line before the cards cannot press the focused card: the
## cards wait input_delay like the buttons (M42.1 review).
func test_the_cards_ignore_a_press_right_after_they_show() -> void:
	# M64.8: S3 asks nothing now; G5's chapter (s1_dash, off the road) still has a fallback debrief that asks.
	var game := await _game(&"s1_dash")
	game.run_loop.goal_clock = 150.0
	await wait_physics_frames(int(Tuning.report_delay * 60) + 5)
	var d := game.debrief
	d.input_delay = 0.0
	d.finish_lines()
	assert_eq(d.phase, DebriefScreen.FORK)
	d.input_delay = 0.4   # the cards' clock started as they showed
	await wait_physics_frames(1)
	assert_false(d.cards_ready())
	(d._cards.get_child(0) as Button).pressed.emit()
	assert_eq(d.phase, DebriefScreen.FORK, "the stray press picked nothing")
	assert_true(d.picks.is_empty())
	d._cards_msec -= 1000   # a second later (the debrief pauses the tree: no wait_seconds)
	assert_true(d.cards_ready())
	(d._cards.get_child(0) as Button).pressed.emit()
	assert_eq(d.picks.size(), 1, "a press after the delay picks")


func test_a_won_session_asks_its_fork_then_shows_its_notes() -> void:
	# M63b: the dash forks left S3 for G5 (s1_dash): its hidden cap's fallback debrief asks them.
	var game := await _game(&"s1_dash")
	game.run_loop.goal_clock = 150.0
	await wait_physics_frames(int(Tuning.report_delay * 60) + 5)
	assert_true(game.debrief.is_open())
	assert_eq(game.debrief.outcome, &"stopped", "the hidden cap ran out before the tries were cleared")
	# M47.6b: the body is S2's pick now; the chapter has its face (no pick in this save: the default body).
	assert_eq(game.debrief.big_body.id, DebriefScreen.body_for(RunState.session), "it has its face")
	assert_ne(game.debrief.big_body.id, MascotBody.CARET)
	game.debrief.input_delay = 0.0
	# M42.1: the dash, in the owner's words, three cards.
	assert_eq(RunState.session.asked_forks(), [&"fork_dash", &"fork_dash_aim"] as Array[StringName])
	game.debrief.finish_lines()
	assert_eq(game.debrief.phase, DebriefScreen.FORK)
	assert_eq(game.debrief.said[-1], "i think a dash would feel good. what do you want?", "the question is its last line")
	assert_eq(game.debrief.fork_options().map(func(c: Change) -> StringName: return c.id),
			[&"dash_classic", &"dash_grapple", &"dash_teleport"])
	assert_eq(game.debrief.choices(), [] as Array[String], "no way on before the second pick")
	assert_true(game.debrief.pick(1))
	game.debrief.finish_lines()
	assert_true(game.debrief.said.has("a hook! i've always wanted to throw something."))
	# M42.2: then where it goes, two cards, aim first.
	assert_eq(game.debrief.phase, DebriefScreen.FORK)
	assert_eq(game.debrief.choices(), [] as Array[String], "no way on before the third pick")
	assert_eq(game.debrief.said[-1], "and should it go where you aim, or where you're moving?")
	assert_eq(game.debrief.fork_options().map(func(c: Change) -> StringName: return c.id),
			[&"dashdir_aim", &"dashdir_move"])
	assert_true(game.debrief.pick(0))
	game.debrief.finish_lines()
	assert_true(game.debrief.said.has("point and go. i like that."))
	assert_eq(game.debrief.said[-1], "dash in. that one felt good.", "M63b: then the chapter's after-pick line")
	assert_eq(game.debrief.choices(), [DebriefScreen.NEXT])
	assert_eq(game.debrief.picked.id, &"dash_grapple", "picked: the first pick")
	assert_eq(game.debrief.more_picks().map(func(c: Change) -> StringName: return c.id),
			[&"dashdir_aim"])
	var notes := DebriefScreen.notes_text(RunState.session, game.debrief.picked, game.debrief.more_picks())
	assert_string_contains(notes, "A grappling hook (Shift or right click)")
	assert_string_contains(notes, "The dash goes where you aim")
	assert_eq(game.debrief._notes.text, DebriefScreen.notes_text(RunState.session, game.debrief.picked,
			game.debrief.more_picks()))
	var rec := CampaignDB.telemetry_record(RunState.session, {}, &"stopped", 0, &"next", "", game.debrief.picked,
			[] as Array[String], [], [], game.debrief.more_picks())
	assert_eq(rec.fork.id, "fork_dash", "fork: the first pick, as before")
	assert_eq((rec.forks as Array).size(), 2)
	assert_eq(rec.forks[0], {"id": "fork_dash", "pick": "dash_grapple", "shelved": ["dash_classic", "dash_teleport"]})
	assert_eq(rec.forks[1], {"id": "fork_dash_aim", "pick": "dashdir_aim", "shelved": ["dashdir_move"]})
	assert_eq(rec.dash, "grapple")
	assert_eq(rec.dash_aim, "aim")
	var ended := []
	game.debrief.next_requested.connect(func() -> void: ended.append(true))
	assert_true(game.debrief.choose(DebriefScreen.NEXT))
	assert_eq(ended.size(), 1)
	assert_eq(CampaignDB.current().id, &"s1_enemies", "M64.2: the enemies after the dash")
	assert_eq(SaveGame.campaign().done, ["s1_dash"])
	assert_false(ChangeDB.get_fork(&"fork_mascot").is_answered(), "nothing asks the body now")
	assert_true(SaveGame.has_shipped(&"dash_grapple"))
	assert_eq(Unlocks.dash_answer(), &"grapple")
	assert_true(SaveGame.has_shipped(&"dashdir_aim"))
	assert_eq(Unlocks.dash_aim_answer(), &"aim")
	assert_eq(SaveGame.version().label(), "v0.0.1", "one bump for the chapter (a patch), none per pick")


## M60b: S3 is a flow chapter (its death restarts it), so Move on is S4's, with fork_enemy.
func test_move_on_asks_the_fork_then_moves_on() -> void:
	var game := await _game(&"s1_04_level")
	game.run_loop.end(&"lose")
	await wait_physics_frames(int(Tuning.report_delay * 60) + 5)
	_through_lines(game)
	var moved := []
	game.debrief.move_on_requested.connect(func() -> void: moved.append(true))
	assert_true(game.debrief.choose(DebriefScreen.MOVE_ON))
	assert_eq(moved.size(), 0, "the fork comes first")
	game.debrief.finish_lines()
	assert_eq(game.debrief.phase, DebriefScreen.FORK, "S4's enemy pick")
	assert_eq(game.debrief.fork().id, &"fork_enemy")
	assert_eq(moved.size(), 0)
	var pick: Change = game.debrief.fork_options()[1]
	assert_true(game.debrief.pick(1))
	game.debrief.finish_lines()
	assert_eq(game.debrief.choices(), [DebriefScreen.NEXT])
	assert_true(game.debrief.choose(DebriefScreen.NEXT))
	assert_eq(moved.size(), 1, "its Next moves on")
	assert_true(SaveGame.has_shipped(pick.id))


## M42.1: Retry asks no fork; a save already past S3 (an old save) is never asked the
## dash and plays classic.
func test_retry_asks_no_fork_and_an_old_save_stays_classic() -> void:
	var game := await _game(&"s1_03_shooting")
	game.run_loop.end(&"lose")
	await wait_physics_frames(int(Tuning.report_delay * 60) + 5)
	# M60b: a flow chapter's death asks nothing and restarts it (no debrief at all).
	assert_false(game.debrief.is_open())
	assert_true(game.flow_over)
	game.flow_next()
	assert_eq(CampaignDB.attempt(&"s1_03_shooting"), 2)
	assert_false(ChangeDB.get_fork(&"fork_dash").is_answered())
	game.queue_free()
	await wait_physics_frames(2)
	SaveGame.go_inert()
	SaveGame.ship(&"mascot_blob", GameVersion.PATCH)
	SaveGame.set_mascot(&"blob")
	for id: StringName in [&"s1_04_level", &"s1_05_wrong", &"s1_06_playground"]:
		var d := _debrief()
		d.open(CampaignDB.get_session(id), &"win", 0)
		d.finish_lines()
		assert_true(d.fork() == null or d.fork().id != &"fork_dash", "%s never asks the dash" % id)
		d.close()
	var s4 := await _game(&"s1_04_level")
	assert_eq(Unlocks.dash_style(), &"classic")
	assert_eq((Component.find(s4.player, Dasher) as Dasher).style, &"classic")
	await wait_physics_frames(1)
	assert_string_contains(s4.hud._label.text, "dash ready")


func test_a_dash_line_condition_reads_the_saves_answer() -> void:
	SaveGame.go_inert()
	var ctx := CampaignDB.line_context(CampaignDB.get_session(&"s1_04_level"))
	assert_true(Line.parse("dash:classic happy: x").passes(ctx), "unanswered: classic")
	assert_false(Line.parse("dash:teleport happy: x").passes(ctx))
	SaveGame.ship(&"dash_teleport", GameVersion.PATCH)
	ctx = CampaignDB.line_context(CampaignDB.get_session(&"s1_04_level"))
	assert_true(Line.parse("dash:teleport happy: x").passes(ctx))
	assert_false(Line.parse("dash:classic happy: x").passes(ctx))
	assert_eq(Line.parse("dash:teleport happy: x").problem, "")
	assert_string_contains(Line.parse("dash:jetpack happy: x").problem, "unknown dash")


func test_debrief_lines_type_and_can_not_be_skipped_at_once() -> void:
	var game := await _game(&"s1_04_level")   # M47.6a: S3 lost its second line
	game.run_loop.end(&"lose")   # "Too many at once. My bad." first: a long line
	await wait_physics_frames(int(Tuning.report_delay * 60) + 5)
	var d: DebriefScreen = game.debrief
	assert_eq(d.said.size(), 1, "one line at a time")
	d._line_t = 0.0
	d.advance()
	assert_eq(d.said.size(), 1, "not in its first 0.3 s")
	d._process(DebriefScreen.MIN_LINE)
	d.advance()
	assert_true(d._typed(), "the first press finishes the typing")
	d._line_t = DebriefScreen.MIN_LINE
	d.advance()
	assert_eq(d.said.size(), 2, "the next press moves on")
	assert_true(d.big_body.talking, "it talks while it types")


## Plays the debrief's lines out at once and lets its buttons work.
func _through_lines(game: Main) -> void:
	game.debrief.input_delay = 0.0
	game.debrief.finish_lines()


func test_a_locked_gun_and_dash_do_nothing() -> void:
	var game := await _game(&"s1_01_move")
	var input := Fx.ScriptedInput.new()
	game.player.set_input(input)
	input.fire = true
	input.aim_dir = Vector2.RIGHT
	input.tap_dash()
	await wait_physics_frames(10)
	assert_eq(RunState.count(&"player_projectile"), 0, "no shot")
	assert_true(game.player.dasher.is_ready(), "no dash: the cooldown never started")
	assert_false(game.player.get_node("Aim").visible, "no barrel drawn")
	assert_eq(game.hud._label.text.contains("dash"), false, "the HUD does not offer a dash")


func test_outside_a_session_the_gun_and_dash_are_always_on() -> void:
	assert_true(Unlocks.has_basic(&"shooting"))
	assert_true(Unlocks.has_basic(&"dash"))
	SaveGame.go_live(TEST_PATH, true)
	assert_true(Unlocks.has_basic(&"shooting"), "the v6 loop never ships them")
	assert_false(Unlocks.has_basic(&"movement"))


func test_a_session_record_is_schema_4() -> void:
	var s := CampaignDB.get_session(&"s1_01_move")
	var rec := CampaignDB.telemetry_record(s, {"duration": 30.0, "goal": {"kind": "survive"}},
			&"won", 2, &"next", "M37")
	assert_eq(rec.schema, 4)
	assert_eq([rec.type, rec.session, rec.stage, rec.attempt, rec.outcome, rec.choice, rec.moved_on],
			["campaign", "s1_01_move", 1, 1, "won", "next", false])
	assert_eq([rec.hits_taken, rec.deaths, rec.duration], [2, 0, 30.0])
	for key in ["reactions", "edits", "events", "fork", "mascot", "reduce_flashing", "game_version"]:
		assert_true(rec.has(key), key)


# --- The save ------------------------------------------------------------------------

func test_a_new_save_is_schema_2_with_a_campaign_and_settings() -> void:
	var s := SaveGame.new_state()
	assert_eq(s.schema, 2)
	assert_eq(s.campaign, {"index": 0, "done": [], "attempts": {}, "events_seen": [], "mascot": "", "next": ""})
	assert_eq(s.settings, {"reduce_flashing": false, "asked": false})


func test_a_schema_1_save_is_kept_aside_and_a_campaign_starts() -> void:
	var text := "{\"schema\": 1, \"runs\": 7, \"shipped\": [\"enemy_tank\"]}"
	_write(text)
	SaveGame.go_live(TEST_PATH)
	assert_eq(SaveGame.last_load, SaveGame.OLD)
	assert_false(FileAccess.file_exists(TEST_PATH))
	assert_eq(FileAccess.get_file_as_string(SaveGame.old_path()), text)
	assert_eq(SaveGame.state().runs, 0)
	assert_eq(CampaignDB.current_index(), 0)
	assert_string_contains(StartScreen.campaign_line(), StartScreen.OLD_SAVE_LINE)


func test_the_campaign_round_trips_and_bad_types_are_corrupt() -> void:
	SaveGame.go_live(TEST_PATH, true)
	SaveGame.count_attempt(&"s1_01_move")
	SaveGame.campaign_done(&"s1_00_nothing", GameVersion.MINOR, [&"enemy_tank"] as Array[StringName], 1, &"s1_01_move")
	SaveGame.campaign_done(&"s1_00_nothing", GameVersion.MINOR, [] as Array[StringName], 1, &"s1_01_move")
	SaveGame.set_mascot(&"blob")
	SaveGame.mark_event_seen(&"wrong_variable")
	SaveGame.set_setting("reduce_flashing", true)
	assert_eq(SaveGame.version().label(), "v0.1.0", "a session done twice bumps once")
	var written: Dictionary = SaveGame.state().duplicate(true)
	SaveGame.go_inert()
	SaveGame.go_live(TEST_PATH)
	assert_eq(SaveGame.last_load, SaveGame.LOADED)
	assert_eq(SaveGame.state().campaign, written.campaign)
	assert_eq(SaveGame.state().settings, written.settings)
	assert_eq(SaveGame.shipped(), [&"enemy_tank"] as Array[StringName])
	SaveGame.go_inert()
	for bad in ["{\"campaign\": {\"index\": \"x\"}}", "{\"campaign\": {\"index\": -1}}",
			"{\"campaign\": {\"done\": [3]}}", "{\"campaign\": {\"attempts\": {\"a\": \"b\"}}}",
			"{\"campaign\": {\"mascot\": 3}}", "{\"settings\": {\"reduce_flashing\": \"yes\"}}",
			"{\"campaign\": []}"]:
		_delete_files()
		_write(bad)
		SaveGame.go_live(TEST_PATH)
		assert_eq(SaveGame.last_load, SaveGame.CORRUPT, bad)
		SaveGame.go_inert()


func test_a_session_reads_the_enemy_fork_answer() -> void:
	SaveGame.go_live(TEST_PATH, true)
	var s := _session(&"x")
	s.basics = [&"movement", &"enemies"]
	s.enemies = [&"chaser", SessionDef.FORK_ENEMY]
	assert_eq(s.enemy_types(), [&"chaser"] as Array[StringName], "unanswered: nothing more")
	SaveGame.ship(&"enemy_lancer", GameVersion.PATCH)
	assert_eq(s.enemy_types(), [&"chaser", &"lancer"] as Array[StringName])
	RunState.session = s
	assert_eq(Unlocks.enemies(), [&"chaser", &"lancer"] as Array[StringName])
	assert_true(Unlocks.has_basic(&"enemies"))
	assert_false(Unlocks.has_basic(&"level"))
	RunState.session = null


# --- The start screen and the settings -----------------------------------------------

func _screen() -> StartScreen:
	StartScreen.save_live = false   # the real save must not go live in a test
	StartScreen.legacy_loop = false
	var screen: StartScreen = load("res://ui/start_screen.tscn").instantiate()
	add_child_autofree(screen)
	await wait_process_frames(2)
	return screen


func test_the_start_screen_offers_continue_once_a_campaign_exists() -> void:
	SaveGame.go_live(TEST_PATH, true)
	var screen := await _screen()
	assert_eq(screen.save_label.text, "New campaign")
	assert_false(screen.continue_button.visible)
	assert_null(screen.start_button, "no v6 Start button")
	SaveGame.campaign_done(&"s1_00_nothing", GameVersion.MINOR, [] as Array[StringName], 1, &"s1_01_move")
	screen.refresh_campaign()
	assert_true(screen.continue_button.visible)
	assert_eq(screen.save_label.text, "Stage 1 · Session 1 · v0.1.0", "S0 was the first")
	screen.press_new_game()
	assert_eq(screen.new_button.text, StartScreen.NEW_ARMED, "the first click arms")


func test_reduce_flashing_is_asked_once_before_the_first_session() -> void:
	SaveGame.go_live(TEST_PATH, true)
	var screen := await _screen()
	var ran := [0]
	screen._ask_then(func() -> void: ran[0] += 1)
	assert_true(screen.flash_panel.visible)
	assert_eq(ran[0], 0)
	screen.answer_flashing(true)
	assert_eq(ran[0], 1)
	assert_true(SaveGame.reduce_flashing())
	assert_true(bool(SaveGame.setting("asked")))
	assert_true(screen.flashing.button_pressed)
	screen._ask_then(func() -> void: ran[0] += 1)
	assert_eq(ran[0], 2, "asked once")
	assert_false(screen.flash_panel.visible)


func test_reduce_flashing_halves_shake_and_drops_the_white_flash() -> void:
	var fx := ScreenFx.new()
	add_child_autofree(fx)
	var rig := CameraRig.new()
	add_child_autofree(rig)
	rig.shake(10.0)
	var full := rig.shake_left()
	SaveGame.state().settings.reduce_flashing = true
	var rig2 := CameraRig.new()
	add_child_autofree(rig2)
	rig2.shake(10.0)
	assert_almost_eq(rig2.shake_left(), full * 0.5, 0.001)
	assert_false(fx.flash(0.3))
	SaveGame.state().settings.reduce_flashing = false
	assert_true(fx.flash(0.3))


## Owner feedback (M39.1): S4 is 30 s, and the AI says what is new in it (the walls
## and the dash) before the player meets them, whatever its body. M42.2: and where the
## dash goes (in the dash's line; move while unanswered).
## M47.6c1 (owner: walls spawn in visibly): S4 clears 14, its walls grow from 0.8 s, and the
## dash line comes at 5 s (a cue), after the walls; the body lines are in the chat before play.
func test_s4_is_short_and_its_intro_names_the_walls_and_the_dash() -> void:
	var s := CampaignDB.get_session(&"s1_04_level")
	assert_eq([s.goal, s.enemy_total, s.time_limit, s.spawn_after], [SessionDef.CLEAR, 14, 90.0, 3.5])
	assert_true(not &"level" in s.basics and &"dash" in s.basics, "the level is a cue: the walls grow in")
	assert_true(s.cue_list().any(func(c: Cue) -> bool: return c.action == &"add" and c.target == &"level" and c.value == 0.8))
	assert_eq(s.intro, PackedStringArray(), "the opening bubble is the walls' cue line")
	assert_eq(s.problems(), [] as Array[String])
	var words := {&"classic": "dash", &"grapple": "hook", &"teleport": "teleport"}
	for style: StringName in Change.DASHES:
		SaveGame.go_inert()
		SaveGame.ship(StringName("dash_%s" % style), GameVersion.PATCH)
		for mascot: StringName in Change.MASCOTS:
			SaveGame.set_mascot(mascot)
			var ctx := CampaignDB.line_context(s)
			var lines: Array = s.cue_list().filter(func(c: Cue) -> bool:
				return c.action == &"say" and Line.condition_holds(c.cond, ctx)).map(func(c: Cue) -> Line: return c.line)
			assert_eq(lines.size(), 2, "2 spoken cue lines (walls at 0.3 s, the dash at 5 s): %s %s" % [mascot, style])
			var chat := Line.passing(s.before_play_lines(), ctx)
			assert_eq(chat.size(), 2, "the body's line and the level's in the chat: %s" % mascot)
			var said := " ".join(lines.map(func(l: Line) -> String: return l.text)).to_lower()
			assert_string_contains(said, "walls", "%s talks about the walls" % mascot)
			assert_string_contains(said, String(words[style]), "%s talks about the %s" % [mascot, style])
			assert_string_contains(said, "shift", "%s says how to use the %s" % [mascot, style])
			assert_string_contains(said, "where you move", "unanswered direction: move")
