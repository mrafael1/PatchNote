extends GutTest
## M63a (PLAN v10 0.10.2 "Gameplay branch" G1-G2): the gameplay branch's chapter (s1_genre, road
## `both`): right after X1 on the gameplay road, right after the look's chapter on the assets road.
## G1 asks fork_path as three cards, ARCADE / AUTO / SURVIVAL, each expanding to its genre's tape (a
## bot at full power, the genre's own UI drawn over it); the pick is final. G2 ("where do we start?")
## puts ENEMIES / THE MAP / THE DASH / the genre in the player's order: 4 cards, then 3, then 2, the
## last implied; the order ships as data (CampaignDB.start_order). After it, today's sessions play
## on; S7's tastes are passed by once the chapter is done (S7 `replaced_by`), its door beat moving to
## S8's card. A save that never played the chapter (older, a jump) plays S7 as before.

const S3 := &"s1_03_shooting"
const S4 := &"s1_04_level"
const S6 := &"s1_06_playground"
const S7 := &"s2_01_tryout"
const S8 := &"s2_02_day_one"
const LOOK1 := &"s1_look"
const GENRE := &"s1_genre"
const TEST_LOG := "user://m63a_test/t.jsonl"


func after_each() -> void:
	Main.carried_lines.clear()
	Main.clear_start()
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	if FileAccess.file_exists(TEST_LOG):
		DirAccess.remove_absolute(TEST_LOG)
	RunState.clear_pauses()
	CampaignDB.active = false
	CampaignDB.jumped = false
	SaveGame.go_inert()
	SaveGame.set_setting("reduce_flashing", false)
	RunState.invincible = false
	RunState.reset(0)
	RunState.world = null
	Skins.use(null)


func _game(id: StringName) -> Main:
	Telemetry.log_path = TEST_LOG
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(id))
	Main.next_seed = 7
	var game: Main = load("res://main.tscn").instantiate()
	add_child_autofree(game)
	await wait_physics_frames(1)
	return game


func _until_open(g: Main, frames := 400) -> int:
	for f in frames:
		if g.flow_asks.is_open():
			return f
		await wait_physics_frames(1)
	return -1


func _answer(g: Main, id: StringName) -> void:
	assert_true(g.flow_asks.answer_id(id), "%s can be picked" % id)
	await wait_physics_frames(1)


## A line containing `needle` was said, or waits in the runner's queue.
func _heard(g: Main, said: Array[String], needle: String) -> bool:
	return said.any(func(s: String) -> bool: return s.contains(needle)) \
			or g.session_runner.queued_lines().any(func(l: Line) -> bool: return l.text.contains(needle))


func _ids(list: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for c: Change in list:
		out.append(c.id)
	return out


## The save as it stands after S3 with X1 answered `road`, S0-S3 done.
func _after_x1(road: StringName) -> void:
	SaveGame.go_inert()
	for id in [&"s1_00_nothing", &"s1_01_move", &"s1_02_enemies"]:
		CampaignDB.complete(CampaignDB.get_session(id))
	CampaignDB.complete(CampaignDB.get_session(S3), ChangeDB.get_change(road))


# --- Data -------------------------------------------------------------------------------------

func test_the_genre_chapter_and_its_forks_are_whole() -> void:
	var s := CampaignDB.get_session(GENRE)
	assert_not_null(s, "the chapter is in the campaign")
	assert_eq(s.problems(), [] as Array[String])
	assert_true(s.flow)
	assert_eq(s.road, &"both", "it plays on either road")
	assert_eq(s.asked_forks(), [&"fork_path", &"fork_start"] as Array[StringName], "G1, then G2")
	assert_eq(s.beats, PackedStringArray(["g1_genre", "g2_start"]))
	for b in s.beats:
		assert_true(b in CampaignDB.BEATS)
	assert_eq(s.bump, &"minor", "the genre stands in for S7's Stage 2 bump")
	assert_eq(CampaignDB.index_of(GENRE), CampaignDB.index_of(LOOK1) + 1, "after the look's chapter, before S4")
	assert_eq(CampaignDB.index_of(&"s1_enemies"), CampaignDB.index_of(GENRE) + 1, "M63b: then the items, then S4")
	assert_eq(CampaignDB.problems(), [] as Array[String], "fork_path asked by G1 and by S7, which it replaces")
	var path := ChangeDB.get_fork(&"fork_path")
	assert_eq(ChangeDB.fork_problems(path), [] as Array[String])
	for c in path.changes():
		assert_eq(ChangeDB.problems(c), [] as Array[String], "%s is whole" % c.id)
		var t := ChoiceCard.tape_of(c)
		assert_not_null(t, "%s plays its genre's tape" % c.id)
		assert_eq(t.genre, c.take.id, "%s's tape is its own genre" % c.id)
		assert_eq(c.take.tape_look, &"", "drawn in the current look")
	var start := ChangeDB.get_fork(&"fork_start")
	assert_not_null(start)
	assert_true(start.order)
	assert_eq(ChangeDB.fork_problems(start), [] as Array[String])
	assert_eq(_ids(start.changes()), [&"order_enemies", &"order_map", &"order_dash", &"order_genre"] as Array[StringName])
	for c in start.changes():
		assert_eq(c.kind, &"order")
		assert_eq(ChangeDB.problems(c), [] as Array[String])
	assert_eq(CampaignDB.get_session(S7).replaced_by, GENRE)


func test_an_order_fork_and_the_road_are_checked() -> void:
	var bad := Fork.new()
	bad.id = &"fork_bad_order"
	bad.order = true
	bad.options = [&"order_enemies", &"road_assets"] as Array[StringName]
	assert_string_contains("\n".join(ChangeDB.fork_problems(bad)), "is not an order change")
	var s: SessionDef = CampaignDB.get_session(GENRE).duplicate()
	s.questions = {"fork_hud": "?"}
	assert_string_contains("\n".join(s.problems()), "questions[fork_hud]")
	var s7: SessionDef = CampaignDB.get_session(S7).duplicate()
	s7.replaced_by = &"s9_nowhere"
	var c := CampaignDef.new()
	c.stage_titles = CampaignDB.campaign.stage_titles
	c.sessions = [CampaignDB.get_session(S6), s7] as Array[SessionDef]
	assert_string_contains("\n".join(CampaignDB.problems(c)), "replaced_by s9_nowhere")


# --- Where it sits ----------------------------------------------------------------------------

func test_gameplay_first_plays_the_genre_right_after_x1() -> void:
	_after_x1(&"road_gameplay")
	assert_eq(CampaignDB.current().id, GENRE, "G1 right after X1")
	CampaignDB.complete(CampaignDB.get_session(GENRE), ChangeDB.get_change(&"path_auto"))
	assert_eq(CampaignDB.current().id, &"s1_enemies", "then the items (M63b; no order shipped: list order)")
	assert_eq(SaveGame.campaign_beat(), "g2_start")
	assert_eq(CampaignDB.number_of(CampaignDB.get_session(S4)), 4, "S4 is still S4")


func test_assets_first_plays_the_genre_right_after_the_look() -> void:
	_after_x1(&"road_assets")
	assert_eq(CampaignDB.current().id, LOOK1, "the look first")
	CampaignDB.complete(CampaignDB.get_session(LOOK1), ChangeDB.get_change(&"look_pixel"))
	assert_eq(CampaignDB.current().id, GENRE, "then G1, right after A6")
	CampaignDB.complete(CampaignDB.get_session(GENRE), ChangeDB.get_change(&"path_survival"))
	assert_eq(CampaignDB.current().id, &"s1_enemies", "M63b: then the items")


func test_s7_is_passed_by_once_the_genre_is_picked_and_its_door_beat_moves_to_s8() -> void:
	_after_x1(&"road_gameplay")
	CampaignDB.complete(CampaignDB.get_session(GENRE), ChangeDB.get_change(&"path_arsenal"))
	for id in [S4, &"s1_05_wrong", S6]:
		CampaignDB.complete(CampaignDB.get_session(id))
	assert_eq(CampaignDB.current().id, S8, "S7's tastes are passed by: G1 asked the genre")
	assert_true(CampaignDB.replaced(CampaignDB.get_session(S7)))
	assert_eq(CampaignDB.get_session(S8).resolve(&"path"), &"arsenal", "S8 plays G1's genre")
	var s8 := CampaignDB.get_session(S8)
	assert_true(CampaignDB.stage_card_due(s8), "S8 opens Stage 2 with its card")
	assert_eq(CampaignDB.front_door_session(), s8)
	assert_eq(CampaignDB.door_lines(s8).size(), CampaignDB.get_session(S7).door_beat_lines().size(),
			"S8's card plays S7's door beat")
	assert_true(CampaignDB.door_beat_due(s8))
	assert_eq(TitleOdometer.start_version(S8).label(), "v0.8.0", "the versions after it are today's")


func test_a_save_without_the_genre_chapter_plays_s7_as_before() -> void:
	SaveGame.go_inert()   # an older save past Stage 1, or a jump: no G1
	var camp := SaveGame.campaign()
	camp.next = ""
	camp.done = [String(S6)]
	assert_eq(CampaignDB.current().id, S7, "S7 plays")
	assert_false(CampaignDB.replaced(CampaignDB.get_session(S7)))
	assert_eq(CampaignDB.front_door_session().id, S7)
	assert_true(CampaignDB.door_lines(CampaignDB.get_session(S8)).is_empty(), "only S7 has a door beat")
	SaveGame.go_inert()
	CampaignDB.answer_earlier_forks(S7)
	assert_null(ChangeDB.get_fork(&"fork_path").answer(), "a jump answers none of G1's forks")
	CampaignDB.answer_earlier_forks(S8)
	assert_not_null(ChangeDB.get_fork(&"fork_path").answer(), "S8 cold still gets S7's option 0")


# --- G1 and G2 live ---------------------------------------------------------------------------

func test_g1_shows_three_genre_cards_with_their_tapes() -> void:
	SaveGame.go_inert()
	var g := await _game(GENRE)
	assert_gte(await _until_open(g), 0, "G1 opens on the empty arena")
	assert_eq(g.flow_asks.fork.id, &"fork_path")
	assert_eq(g.flow_asks.question_of(g.flow_asks.fork), "what kind of game is it? pick carefully: this one stays.",
			"in the chapter's own voice")
	assert_eq(_ids(g.flow_asks.options), [&"path_arsenal", &"path_auto", &"path_survival"] as Array[StringName])
	var titles: Array[String] = []
	for c in g.choice_row.cards:
		titles.append(c.title_text())
	assert_eq(titles, ["ARCADE", "AUTO", "SURVIVAL"] as Array[String])
	var said: Array[String] = []
	g.session_runner.line_said.connect(func(l: Line) -> void: said.append(l.text))
	g.choice_row.input_delay = 0.0
	assert_true(g.choice_row.press(1), "AUTO expands")
	assert_true(RunState.is_paused_for(ChoiceRow.PAUSE), "the sim pauses under the preview")
	assert_not_null(g.choice_row.big.tape_player, "its tape plays")
	assert_eq(g.choice_row.big.tape_player.tape.id, &"genre_auto")
	assert_eq(g.choice_row.big.tape_player.drawn_look(), TapePlayer.FLAT, "no look picked: flat")
	assert_eq(g.choice_row.big.title_text(), "AUTO")
	assert_true(g.choice_row.press(1), "the same key confirms")
	await wait_physics_frames(2)
	assert_false(g.flow_asks.is_open())
	assert_eq(g.flow_asks.last_pick(&"fork_path").id, &"path_auto")
	assert_true(_heard(g, said, "auto!"), "the take line")


func test_g2_orders_the_four_items_and_the_last_is_implied() -> void:
	SaveGame.go_inert()
	var g := await _game(GENRE)
	await _until_open(g)
	await _answer(g, &"path_survival")
	assert_gte(await _until_open(g), 0, "G2 opens")
	assert_eq(g.flow_asks.fork.id, &"fork_start")
	assert_eq(g.flow_asks.options.size(), 4)
	assert_eq(g.choice_row.cards[3].title_text(), "SURVIVAL", "the genre card is named after the pick")
	await _answer(g, &"order_map")
	assert_gte(await _until_open(g), 0, "asked again")
	assert_eq(g.flow_asks.fork.id, &"fork_start")
	assert_eq(_ids(g.flow_asks.options), [&"order_enemies", &"order_dash", &"order_genre"] as Array[StringName],
			"three left, the map gone")
	assert_eq(g.flow_asks.question_of(g.flow_asks.fork), "and then?")
	await _answer(g, &"order_genre")
	assert_gte(await _until_open(g), 0)
	assert_eq(_ids(g.flow_asks.options), [&"order_enemies", &"order_dash"] as Array[StringName], "two left")
	await _answer(g, &"order_dash")
	for i in 30:
		await wait_physics_frames(1)
		assert_false(g.flow_asks.is_open(), "no fourth ask: the last one is implied")
	assert_eq(_ids(g.flow_asks.shipped_picks()), [&"path_survival", &"order_map", &"order_genre", &"order_dash",
			&"order_enemies"] as Array[StringName], "the genre, then every place in order")
	assert_eq(g.flow_asks.asked.size(), 4, "four asks answered")
	var log := DebriefScreen.changelog(RunState.session, g.flow_asks.first_pick(), g.flow_asks.more_picks())
	assert_false(str(log).contains("Plan:"), "the order is a plan, not a changelog line")
	CampaignDB.complete(RunState.session, g.flow_asks.first_pick(), g.flow_asks.more_picks())
	assert_eq(CampaignDB.start_order(), [&"map", &"genre", &"dash", &"enemies"] as Array[StringName])
	assert_eq(ChangeDB.get_fork(&"fork_path").answer().id, &"path_survival", "the genre is saved")
	assert_eq(SaveGame.campaign_beat(), "g2_start")


func test_the_chapter_ends_on_its_own_after_g2_with_its_closing_line() -> void:
	SaveGame.go_inert()
	var g := await _game(GENRE)
	var said: Array[String] = []
	g.session_runner.line_said.connect(func(l: Line) -> void: said.append(l.text))
	for id in [&"path_arsenal", &"order_enemies", &"order_map", &"order_dash"]:
		assert_gte(await _until_open(g), 0, "%s's ask opens" % id)
		await _answer(g, id)
	assert_true(_heard(g, said, "that's the plan"), "the closing line is said in the chapter")
	for i in 400:
		if g.session_over():
			break
		await wait_physics_frames(1)
	assert_true(g.session_over(), "the chapter ends after its last answer")
	assert_eq(g.session_outcome(), &"won")
	assert_eq(CampaignDB.start_order(), [] as Array[StringName], "nothing saved before the chapter ships")


func test_start_order_fills_in_what_is_not_placed() -> void:
	SaveGame.go_inert()
	assert_eq(CampaignDB.start_order(), [] as Array[StringName], "no G2 yet")
	SaveGame.ship(&"order_dash", &"patch")
	assert_eq(CampaignDB.start_order(), [&"dash", &"enemies", &"map", &"genre"] as Array[StringName])


# --- The tapes --------------------------------------------------------------------------------

func test_each_genre_tape_holds_its_own_ui_moments() -> void:
	var want := {&"genre_arcade": [&"arsenal", [&"pack", &"fuse"]], &"genre_auto": [&"auto", [&"level", &"evolve"]],
			&"genre_survival": [&"survival", [&"reload", &"pickup"]]}
	for id: StringName in want:
		var t := Tape.named(id)
		assert_not_null(t, "%s is recorded" % id)
		assert_eq(t.problems(), [] as Array[String])
		assert_eq(t.genre, want[id][0])
		assert_eq(t.meters.size(), t.frame_count() * Tape.METER_STRIDE, "a gauge every frame")
		for kind: StringName in want[id][1]:
			assert_gt(t.moment_count(kind), 0, "%s shows a %s" % [id, kind])
	var bad: Tape = Tape.named(&"genre_arcade").duplicate()
	bad.moment_kinds = PackedStringArray(["confetti"])
	bad.moment_frames = PackedInt32Array([0])
	bad.moment_texts = PackedStringArray([""])
	assert_string_contains("\n".join(bad.problems()), "unknown kind")
	var old := Tape.named(&"fight")
	assert_eq(old.genre, &"", "an older tape loads with no genre")
	assert_true(old.moments_at(0, 99).is_empty())


func test_a_genre_tape_draws_its_moments_in_both_looks() -> void:
	var t := Tape.named(&"genre_arcade")
	var f := t.moment_frames[0]
	assert_eq(t.moments_at(f, 16).size() >= 1, true, "a moment shows from its frame")
	assert_true(t.moments_at(f + 16, 16).filter(func(m: Dictionary) -> bool: return int(m.age) == 16).is_empty(),
			"and is gone after its span")
	for look in [TapePlayer.FLAT, TapePlayer.PIXEL]:
		var p := TapePlayer.new()
		p.look = look
		p.size = Vector2(640, 360)
		p.tape = t
		add_child_autofree(p)
		p.t = (f + 2) / t.rate
		p.queue_redraw()
		await wait_process_frames(2)
		assert_eq(p.last_frame, f + 2, "%s drew the pack's frame" % look)
	SaveGame.set_setting("reduce_flashing", true)
	var src := FileAccess.get_file_as_string("res://ui/choice/tape_player.gd")
	assert_string_contains(src, "not SaveGame.reduce_flashing()", "the flash respects reduce flashing")

func test_the_card_keeps_a_cornered_player_in_its_closer_view() -> void:
	var view := Vector2(1280, 720) / 1.5
	var ents: Array[Dictionary] = [{"kind": &"player", "pos": Vector2(3047, 940)}]
	var c := TapePlayer.follow(Vector2(2528, 696), ents, view)
	var rel := (Vector2(3047, 940) - c) / view + Vector2(0.5, 0.5)
	assert_between(rel.x, 0.18, 0.82, "across: inside the card")
	assert_between(rel.y, 0.25, 0.70, "down: above the gauges")
	assert_eq(TapePlayer.follow(Vector2(500, 400), [{"kind": &"player", "pos": Vector2(520, 410)}] as Array[Dictionary], view),
			Vector2(500, 400), "a player already in the middle leaves the recorded camera")
	var t := Tape.named(&"genre_survival")
	for f in t.frame_count():
		var ents_f := t.entities(f)
		for e in ents_f:
			if e.kind == &"player":
				var r := ((e.pos as Vector2) - TapePlayer.follow(t.cams[f], ents_f, view)) / view + Vector2(0.5, 0.5)
				assert_true(r.x >= 0.17 and r.x <= 0.83 and r.y >= 0.24 and r.y <= 0.71, "frame %d: the player in view" % f)
