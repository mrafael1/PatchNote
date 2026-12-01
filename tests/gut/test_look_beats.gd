extends GutTest
## M62a (PLAN v10 0.10.2 "Assets branch" A1-A3): the look's chapter. A1 is a row of style cards
## (PIXEL, MINIMAL and SPLAT, the last two "not built yet"); a Pixel pick lands the look piece by
## piece, live, with a few enemies (A2, LookBeats over the SessionRunner); A3 asks "do you like
## it?": yes keeps it, no brings the row back with FLAT (the dev desktop) and Pixel marked
## current; Pixel again lands it again, faster; FLAT takes the look off. Routing: X1=ASSETS plays
## s1_look right after S3; X1=GAMEPLAY (or no road) plays s2_look after S8, where S9 installed the
## look before; a save that picked its look skips S9's install. The answers are inputs: nothing
## here reads Skins to decide. M66: MINIMAL is built: it can be picked, lands the same way and
## swaps with Pixel on a re-pick; only SPLAT is "not built yet". Tools never pick it on their own.

const S3 := &"s1_03_shooting"
const S4 := &"s1_04_level"
const S8 := &"s2_02_day_one"
const S9 := &"s2_03_paint"
const LOOK1 := &"s1_look"
const LOOK2 := &"s2_look"
const TEST_LOG := "user://m62a_test/t.jsonl"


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
	RunState.invincible = false
	RunState.reset(0)
	RunState.world = null
	Skins.use(null)
	HudStyle.apply_session(&"")   # M62b: a look chapter holds the HUD unbuilt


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


## Answers the open ask with change `id` and lets it land.
func _answer(g: Main, id: StringName) -> void:
	assert_true(g.flow_asks.answer_id(id), "%s can be picked" % id)
	await wait_physics_frames(1)


## The landing plays out: its clock jumps past the last cue, then every enemy it brought dies.
func _land_out(g: Main) -> void:
	RunState.invincible = true
	await wait_physics_frames(2)
	g.run_loop.goal_clock += 60.0
	for i in 40:
		await wait_physics_frames(2)
		for e in get_tree().get_nodes_in_group(&"enemy"):
			if is_instance_valid(e) and not e.is_queued_for_deletion():
				var h := Component.find(e, Health) as Health
				if h != null:
					h.kill(DamageInfo.make(999.0, &"projectile", &"player"))
		if not g.look_beats.busy() and RunLoop.enemies_left() == 0:
			break
	await wait_physics_frames(2)


func _ids(list: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for c: Change in list:
		out.append(c.id)
	return out


func _ship_road(road: StringName) -> void:
	SaveGame.ship(road, &"patch")


# --- Data -------------------------------------------------------------------------------------

func test_the_look_chapters_and_forks_are_whole() -> void:
	for id in [LOOK1, LOOK2]:
		var s := CampaignDB.get_session(id)
		assert_not_null(s, "%s is in the campaign" % id)
		assert_eq(s.problems(), [] as Array[String], "%s is whole" % id)
		assert_true(s.flow, "a flow chapter")
		assert_eq(s.asked_forks(), [&"fork_look", &"fork_like", &"fork_hud_base", &"fork_hud_player"] as Array[StringName],
				"M64.3: then the HUD passes P2 and P3")
		assert_false(s.land.is_empty(), "it lands a look")
		assert_false(s.reland.is_empty(), "and again, faster")
		assert_lt(s.land_cues(true).size(), s.land_cues(false).size(), "the second landing is shorter")
		assert_eq(s.skin, &"", "the pick puts the look on, not the chapter")
	assert_eq(CampaignDB.get_session(LOOK1).road, &"assets")
	assert_eq(CampaignDB.get_session(LOOK2).road, &"gameplay")
	assert_eq(CampaignDB.problems(), [] as Array[String], "two chapters ask one fork: one per road")
	var look := ChangeDB.get_fork(&"fork_look")
	assert_eq(ChangeDB.fork_problems(look), [] as Array[String])
	assert_eq(_ids(look.changes()), [&"look_pixel", &"look_minimal", &"look_splat", &"look_flat"] as Array[StringName])
	assert_eq(look.again_options, [&"look_flat"] as Array[StringName], "FLAT only after a no")
	assert_false(ChangeDB.get_change(&"look_minimal").unbuilt, "M66: Minimal is built")
	assert_true(ChangeDB.get_change(&"look_minimal").tools_skip, "M66: tools keep their refs' answer")
	assert_eq(ChangeDB.get_change(&"look_minimal").take.tape, &"fight", "M66: Minimal plays the fight tape too")
	assert_eq(ChangeDB.get_change(&"look_minimal").take.tape_look, &"minimal")
	assert_false(ChangeDB.get_change(&"look_splat").unbuilt, "M67: Splat is built")
	assert_true(ChangeDB.get_change(&"look_splat").tools_skip, "M67: tools keep their refs' answer")
	assert_eq(ChangeDB.get_change(&"look_splat").take.tape, &"fight", "M67: Splat plays the fight tape too")
	assert_eq(ChangeDB.get_change(&"look_splat").take.tape_look, &"splat")
	assert_false(look.question.contains("still drying"), "M67: the A1 line counts three looks")
	assert_false(ChangeDB.get_change(&"look_pixel").unbuilt)
	assert_eq(ChangeDB.get_change(&"look_pixel").take.tape, &"fight", "Pixel expands to the shared fight tape")
	assert_eq(ChangeDB.get_change(&"look_pixel").take.tape_look, &"pixel")
	for id in [&"look_pixel", &"look_minimal", &"look_splat", &"look_flat", &"like_yes", &"like_no"]:
		assert_eq(ChangeDB.problems(ChangeDB.get_change(id)), [] as Array[String], "%s is whole" % id)


func test_a_landing_cue_outside_its_grammar_is_a_problem() -> void:
	var s: SessionDef = CampaignDB.get_session(LOOK1).duplicate()
	s.land = PackedStringArray(["at 1: give laser", "kills 2: skin ui", "at 1: spawn chaser 1 specimen"])
	var p := "\n".join(s.problems())
	assert_string_contains(p, "a landing cues")
	assert_string_contains(p, "an 'at' cue")
	assert_string_contains(p, "never released")
	s = CampaignDB.get_session(LOOK1).duplicate()
	s.road = &"sideways"
	assert_string_contains("\n".join(s.problems()), "unknown road")


# --- The road ---------------------------------------------------------------------------------

func test_x1_assets_plays_the_look_right_after_s3() -> void:
	SaveGame.go_inert()
	var s3 := CampaignDB.get_session(S3)
	CampaignDB.complete(s3, ChangeDB.get_change(&"road_assets"))
	assert_eq(CampaignDB.current().id, LOOK1, "the look first")
	assert_eq(String(SaveGame.campaign().next), String(LOOK1))
	CampaignDB.complete(CampaignDB.get_session(LOOK1), ChangeDB.get_change(&"look_pixel"))
	assert_eq(CampaignDB.current().id, &"s1_genre", "then the genre (M63a), S4 onward, the look on")
	assert_eq(CampaignDB.look_pick(), &"pixel")
	assert_eq(CampaignDB.next_after(CampaignDB.get_session(S8)).id, &"s2_06_finale", "no second look chapter (M64.4: S9 is off the road)")


func test_x1_gameplay_and_a_save_with_no_road_land_the_look_before_s9() -> void:
	SaveGame.go_inert()
	CampaignDB.complete(CampaignDB.get_session(S3), ChangeDB.get_change(&"road_gameplay"))
	assert_eq(CampaignDB.current().id, &"s1_genre", "today's flow (M63a: the genre first, then S4)")
	assert_eq(CampaignDB.next_after(CampaignDB.get_session(S8)).id, LOOK2, "the look lands at S9's door")
	SaveGame.go_inert()   # no road at all: M64.9: a fresh save is the newcomer's, the look after S3
	assert_eq(CampaignDB.next_after(CampaignDB.get_session(S3)).id, LOOK1, "M64.9: the newcomer's look")
	# a save that passed X1 before it existed, standing at S8 (a jump): it keeps the order it started
	SaveGame.set_campaign_position(CampaignDB.index_of(S8), S8)
	assert_eq(CampaignDB.next_after(CampaignDB.get_session(S8)).id, LOOK2)
	CampaignDB.complete(CampaignDB.get_session(LOOK2), ChangeDB.get_change(&"look_flat"))
	assert_eq(CampaignDB.current().id, &"s2_06_finale", "M64.4: S9 is off the road; the road ends")
	assert_eq(CampaignDB.look_pick(), &"flat")


func test_a_save_index_passes_road_chapters_by() -> void:
	SaveGame.go_inert()
	_ship_road(&"road_gameplay")
	var camp := SaveGame.campaign()
	camp.next = ""
	camp.done = [String(S3)]
	assert_eq(CampaignDB.current().id, &"s1_genre", "furthest done + 1, off-road chapter passed by (M63a: the genre plays on both)")
	camp.done = [String(S3), String(LOOK1)]
	assert_eq(CampaignDB.current().id, &"s1_genre", "a road chapter done never moves the main line back")
	camp.done = [String(S3), "s1_genre"]
	assert_eq(CampaignDB.current().id, &"s1_enemies", "M63b: then the items (M64.6: the enemies; the dash's chapter is off the road)")
	camp.done = [String(S3), "s1_genre", "s1_enemies", "s1_dash"]
	assert_eq(CampaignDB.current().id, &"s1_look_late", "M64.2: no map chapter: the gameplay road's look next")
	camp.done = [String(S3), "s1_genre", "s1_enemies", "s1_map", "s1_dash", "s1_look_late"]
	assert_eq(CampaignDB.current().id, &"s2_02_day_one", "S4 to S6 are off the road (M64.4); no genre picked here: no show, so S8")


func test_the_session_numbers_skip_the_look_chapters() -> void:
	assert_eq(CampaignDB.number_of(CampaignDB.get_session(S3)), 3)
	assert_eq(CampaignDB.number_of(CampaignDB.get_session(S4)), 4, "S4 is still S4")
	assert_eq(CampaignDB.number_of(CampaignDB.get_session(S9)), 9, "S9 is still S9")
	assert_eq(CampaignDB.number_of(CampaignDB.get_session(&"s2_05_depth")), 11)
	assert_eq(GameHost.stage_text(CampaignDB.get_session(S9)).left(3), "S9 ")


func test_a_jump_picks_no_look() -> void:
	SaveGame.go_inert()
	CampaignDB.answer_earlier_forks(S9)
	assert_eq(CampaignDB.look_pick(), &"", "S9 cold installs its own look, as before v10")


# --- A1-A3 live -------------------------------------------------------------------------------

func test_a1_shows_three_styles_all_built() -> void:
	SaveGame.go_inert()
	var g := await _game(LOOK1)
	assert_not_null(g.look_beats, "a landing chapter plays the look's beats")
	assert_gte(await _until_open(g), 0, "A1 opens on the empty arena")
	assert_eq(g.flow_asks.fork.id, &"fork_look")
	assert_eq(_ids(g.flow_asks.options), [&"look_pixel", &"look_minimal", &"look_splat"] as Array[StringName], "no FLAT yet")
	assert_eq(_ids(g.flow_asks.pickable()), [&"look_pixel", &"look_minimal", &"look_splat"] as Array[StringName],
			"M66: Minimal can be picked; M67: Splat too")
	assert_eq_deep(g.flow_asks.marks(), {})   # M67: nothing is marked not built
	assert_eq(g.choice_row.cards.size(), 3)
	assert_eq(g.choice_row.cards[1].stamp_text(), "", "M66: no stamp on MINIMAL")
	assert_eq(g.choice_row.cards[2].stamp_text(), "", "M67: no stamp on SPLAT")
	g.choice_row.input_delay = 0.0
	assert_true(g.choice_row.press(0), "PIXEL expands")
	assert_not_null(g.choice_row.big.tape_player, "with its tape")
	assert_eq(g.choice_row.big.tape_player.drawn_look(), &"pixel")
	g.choice_row.collapse()
	assert_true(g.choice_row.press(1), "M66: MINIMAL expands")
	assert_not_null(g.choice_row.big.tape_player, "with its tape")
	if not Skins.disabled:
		assert_eq(g.choice_row.big.tape_player.drawn_look(), &"minimal", "drawn in Minimal")
		assert_true(g.choice_row.big.tape_player._skin() is MinimalSkin)
	g.choice_row.collapse()
	assert_true(g.choice_row.press(2), "M67: SPLAT expands")
	assert_not_null(g.choice_row.big.tape_player, "with its tape")
	if not Skins.disabled:
		assert_eq(g.choice_row.big.tape_player.drawn_look(), &"splat", "drawn in Splat")
		assert_true(g.choice_row.big.tape_player._skin() is SplatSkin)
	g.choice_row.collapse()


## M66: MINIMAL lands as Pixel does (nothing drawn by it at first, piece by piece, then the whole
## look), says its own lines, and A3's no brings the row back with MINIMAL current; PIXEL then swaps
## the look, and FLAT takes it off.
func test_minimal_lands_piece_by_piece_and_a_repick_swaps_it() -> void:
	SaveGame.go_inert()
	var g := await _game(LOOK1)
	await _until_open(g)
	await _answer(g, &"look_minimal")
	if not Skins.disabled:
		assert_true(Skins.current is MinimalSkin, "Minimal is on")
		assert_eq(Skins.current, Skins.minimal())
		assert_false(Skins.is_on(&"player"), "but nothing is drawn by it yet")
		assert_true(Skins.ui_held, "the frame waits for the landing's ui cue")
	assert_true(g.look_beats.busy(), "the landing runs")
	assert_eq(g.look_beats.lands, 1)
	await _land_out(g)
	if not Skins.disabled:
		assert_true(Skins.is_on(&"player") and Skins.is_on(&"ui"), "the whole look is on")
		assert_eq(Skins.ui_kit(), &"", "the frame waits for the layout answer (M64.2)")
		Skins.land_ui()
		assert_eq(Skins.ui_kit(), &"minimal", "then the UI wears Minimal's paper")
	var said: Array[String] = []
	for l in g.session_runner.queued_lines():
		said.append(l.text)
	assert_false("too much brick. one second." in said, "Pixel's brick line is Pixel's only")
	assert_gte(await _until_open(g), 0, "A3")
	assert_eq(g.flow_asks.fork.id, &"fork_like")
	await _answer(g, &"like_no")
	assert_gte(await _until_open(g), 0, "A1 again")
	assert_eq(g.flow_asks.marks()[&"look_minimal"], &"current")
	await _answer(g, &"look_pixel")
	if not Skins.disabled:
		assert_eq(Skins.current, Skins.pixel(), "a re-pick swaps the look")
		assert_true(Skins.ui_held, "the frame waits for Pixel's ui cue")
	await _land_out(g)
	assert_gte(await _until_open(g), 0, "A3 again")
	await _answer(g, &"like_no")
	assert_gte(await _until_open(g), 0, "A1 a third time")
	await _answer(g, &"look_minimal")
	if not Skins.disabled:
		assert_true(Skins.current is MinimalSkin, "and back to Minimal")
	await _land_out(g)
	await _until_open(g)
	await _answer(g, &"like_no")
	await _until_open(g)
	await _answer(g, &"look_flat")
	if not Skins.disabled:
		assert_null(Skins.current, "FLAT: the look comes off")


## M67: SPLAT lands as Minimal does (nothing drawn by it at first, piece by piece with its scan line
## on each new piece, then the frame on the layout answer in Splat's glass), says its own lines, and
## a re-pick of MINIMAL swaps the look and puts the kit back on paper.
func test_splat_lands_piece_by_piece_with_its_scan_line_and_a_repick_swaps_it() -> void:
	SaveGame.go_inert()
	var g := await _game(LOOK1)
	await _until_open(g)
	await _answer(g, &"look_splat")
	if not Skins.disabled:
		assert_true(Skins.current is SplatSkin, "Splat is on")
		assert_eq(Skins.current, Skins.splat())
		assert_false(Skins.is_on(&"player"), "but nothing is drawn by it yet")
		assert_true(Skins.ui_held, "the frame waits for the landing's ui cue")
		assert_eq((Skins.current as SplatSkin).sweeps().size(), 0, "no scan line before a piece lands")
	assert_true(g.look_beats.busy(), "the landing runs")
	await _land_out(g)
	if not Skins.disabled:
		assert_true(Skins.is_on(&"player") and Skins.is_on(&"ui"), "the whole look is on")
		assert_gt((Skins.current as SplatSkin).sweeps().size(), 0, "each new piece ran the scan line")
		Skins.land_ui()
		assert_eq(Skins.ui_kit(), &"splat", "then the UI wears Splat's glass")
		assert_true(CabinetArt.minimal(), "drawn by the vector kit")
		assert_true(MinimalArt.dark(), "on its dark palette")
	var said: Array[String] = []
	for l in g.session_runner.queued_lines():
		said.append(l.text)
	assert_false("too much brick. one second." in said, "Pixel's brick line is Pixel's only")
	assert_false("too much paper. the floor is a wall now. one second." in said, "Minimal's line is Minimal's only")
	assert_gte(await _until_open(g), 0, "A3")
	await _answer(g, &"like_no")
	assert_gte(await _until_open(g), 0, "A1 again")
	assert_eq(g.flow_asks.marks()[&"look_splat"], &"current")
	await _answer(g, &"look_minimal")
	if not Skins.disabled:
		assert_eq(Skins.current, Skins.minimal(), "a re-pick swaps the look")
		assert_false(MinimalArt.dark(), "the kit is paper again")


func test_pixel_lands_piece_by_piece_then_a3_yes_keeps_it() -> void:
	SaveGame.go_inert()
	var g := await _game(LOOK1)
	await _until_open(g)
	var before := g.session_runner.fired_count()
	await _answer(g, &"look_pixel")
	if not Skins.disabled:
		assert_eq(Skins.current, Skins.pixel(), "Pixel is on")
		assert_false(Skins.is_on(&"player"), "but nothing is drawn by it yet")
	assert_true(g.look_beats.busy(), "the landing runs")
	assert_eq(g.look_beats.lands, 1)
	await wait_physics_frames(80)
	assert_false(g.flow_asks.is_open(), "no ask while the look lands")
	await _land_out(g)
	assert_gt(g.session_runner.fired_count() - before, 10, "the landing's cues fired")
	if not Skins.disabled:
		assert_true(Skins.is_on(&"player") and Skins.is_on(&"ui"), "the whole look is on")
	assert_gte(await _until_open(g), 0, "A3 opens once the arena is empty again")
	assert_eq(g.flow_asks.fork.id, &"fork_like")
	assert_eq(g.flow_asks.question_of(g.flow_asks.fork), "so. do you like it?")
	await _answer(g, &"like_yes")
	# M62b: A3's yes goes on to the HUD (A4) in the same chapter; test_hud_styles plays it out.
	assert_gte(await _until_open(g), 0, "P2 opens after the yes")
	assert_eq(g.flow_asks.fork.id, &"fork_hud_base")
	assert_false(g.flow_over, "the chapter goes on after A3")
	assert_eq(_ids(g.flow_asks.shipped_picks()), [&"look_pixel"] as Array[StringName], "the like ships nothing")


func test_a3_no_brings_the_row_back_with_flat_and_pixel_current() -> void:
	SaveGame.go_inert()
	var g := await _game(LOOK1)
	await _until_open(g)
	await _answer(g, &"look_pixel")
	await _land_out(g)
	await _until_open(g)
	await _answer(g, &"like_no")
	assert_gte(await _until_open(g), 0, "A1 again")
	assert_eq(g.flow_asks.fork.id, &"fork_look")
	assert_eq(g.flow_asks.question_of(g.flow_asks.fork), "which one, then? or no look at all.")
	assert_eq(_ids(g.flow_asks.options), [&"look_pixel", &"look_minimal", &"look_splat", &"look_flat"] as Array[StringName], "FLAT is the 4th card")
	assert_eq(g.flow_asks.marks()[&"look_pixel"], &"current")
	assert_eq(g.choice_row.cards.size(), 4)
	assert_eq(g.choice_row.cards[0].stamp_text(), "CURRENT")
	# Pixel again: lands again, faster, then A3 again.
	await _answer(g, &"look_pixel")
	assert_eq(g.look_beats.lands, 2)
	assert_lt(g.look_beats._cues.size(), CampaignDB.get_session(LOOK1).land_cues(false).size(), "the short landing")
	await _land_out(g)
	assert_gte(await _until_open(g), 0, "A3 again")
	assert_eq(g.flow_asks.fork.id, &"fork_like")
	await _answer(g, &"like_no")
	assert_gte(await _until_open(g), 0, "A1 a third time")
	assert_gt(g.session_runner.queued_lines().size(), 0, "the fast-forwarded landings left a backlog")
	await _answer(g, &"look_flat")
	# M62b: the chapter's last answer drops that backlog, so its closing line is said next.
	var said: Array[String] = []
	for l in g.session_runner.queued_lines():
		said.append(l.text)
	assert_eq(said, ["flat it is. the boxes stay.", "ok. boxes it is. there is still no game in here."] as Array[String],
			"FLAT's take line, then its after_pick line, and nothing stale around them")
	if not Skins.disabled:
		assert_null(Skins.current, "FLAT: the look comes off")
	for f in 600:
		if g.flow_over:
			break
		await wait_physics_frames(1)
	assert_true(g.flow_over, "FLAT ends A3: nothing more is asked")
	assert_eq(g.flow_asks.asked.size(), 5)
	assert_eq(_ids(g.flow_asks.shipped_picks()), [&"look_flat"] as Array[StringName], "the last look picked ships")
	assert_eq(g.flow_asks.skipped(), [&"fork_hud", &"fork_hud_base", &"fork_hud_check", &"fork_hud_genre", &"fork_hud_keep", &"fork_hud_player", &"fork_hud_rework"] as Array[StringName], "M64.3: FLAT skips every HUD pass and the last ask")
	g.flow_next()
	assert_eq(CampaignDB.look_pick(), &"flat")
	assert_false(SaveGame.has_shipped(&"look_pixel"))


func test_shipped_picks_keep_each_forks_last_pick_and_drop_likes() -> void:
	var a := FlowAsks.new()
	var px := ChangeDB.get_change(&"look_pixel")
	var fl := ChangeDB.get_change(&"look_flat")
	a.picks.assign([px, ChangeDB.get_change(&"like_no"), fl])
	assert_eq(_ids(a.shipped_picks()), [&"look_flat"] as Array[StringName])
	a.picks.assign([ChangeDB.get_change(&"road_assets"), ChangeDB.get_change(&"dash_classic")])
	assert_eq(_ids(a.shipped_picks()), [&"road_assets", &"dash_classic"] as Array[StringName], "B6: every pick")
	a.free()


# --- After the pick ---------------------------------------------------------------------------

func test_a_picked_look_is_whole_from_the_first_frame_and_flat_stays_flat() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	Skins.use(null)
	Skins.apply_session(CampaignDB.get_session(S4), &"pixel")
	assert_eq(Skins.current, Skins.pixel())
	assert_true(Skins.is_on(&"player") and Skins.is_on(&"arena"), "fully revealed")
	Skins.apply_session(CampaignDB.get_session(S9), &"pixel")
	assert_true(Skins.is_on(&"player"), "S9 does not install it again")
	Skins.apply_session(CampaignDB.get_session(S9), &"flat")
	assert_null(Skins.current, "flat: S9 keeps the dev desktop")
	Skins.apply_session(CampaignDB.get_session(S9))
	assert_eq(Skins.current, Skins.pixel(), "no pick: S9's own install, as before")
	assert_false(Skins.is_on(&"player"), "manual: nothing revealed yet")
	# M66: a save that picked Minimal boots in Minimal, whole, and S9 keeps it.
	Skins.use(null)
	Skins.apply_session(CampaignDB.get_session(S4), &"minimal")
	assert_true(Skins.current is MinimalSkin, "Minimal from the first frame")
	assert_true(Skins.is_on(&"player") and Skins.is_on(&"arena"), "fully revealed")
	Skins.apply_session(CampaignDB.get_session(S9), &"minimal")
	assert_true(Skins.current is MinimalSkin and Skins.is_on(&"player"), "S9 does not install Pixel over it")


func test_s9_drops_its_install_once_the_look_was_picked() -> void:
	var s9 := CampaignDB.get_session(S9)
	var ctx := CampaignDB.line_context(s9)
	assert_false(bool(ctx.looked))
	var install: Array[Cue] = []
	for c in s9.cue_list():
		if c.action in [&"skin", &"release"] or (c.action == &"spawn" and c.specimen):
			install.append(c)
	assert_gt(install.size(), 10)
	for c: Cue in install:
		assert_true(Line.condition_holds(c.cond, ctx), "%s plays cold" % c.source)
		ctx.looked = true
		assert_false(Line.condition_holds(c.cond, ctx), "%s is skipped once the look was picked" % c.source)
		ctx.looked = false
	var laser := s9.cue_list().filter(func(c: Cue) -> bool: return c.action == &"give" and c.target == &"laser")
	assert_false(laser.is_empty())
	ctx.looked = true
	for c: Cue in laser:
		if c.cond == "!answer:path_arsenal":
			assert_true(Line.condition_holds(c.cond, ctx), "the laser still comes")
	var intro := Line.passing(s9.intro_lines(), ctx)
	assert_eq(intro.size(), 1)
	assert_false(intro[0].text.contains("learned to draw"))


func test_s8_says_it_will_learn_to_draw_only_before_a_look() -> void:
	var s8 := CampaignDB.get_session(S8)
	var ctx := CampaignDB.line_context(s8)
	ctx.looked = true
	for l in Line.passing(s8.debrief_lines(), ctx):
		assert_false(l.text.contains("A drawing"), l.text)
	for c in s8.cue_list():
		if c.line != null and c.line.text.contains("learn to draw"):
			assert_false(Line.condition_holds(c.cond, ctx), c.source)
