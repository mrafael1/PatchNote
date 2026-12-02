extends GutTest
## M63b (PLAN v10 0.10.2 "Gameplay branch" G3-G5): the gameplay items, one flow chapter each
## (s1_enemies, s1_map, s1_dash; road `both`, SessionDef.item), played in the order the player gave at
## G2 (CampaignDB.start_order). G3 builds each new enemy alone, one after the other's death, then asks
## fork_enemy as cards; G4 grows the walls in, asks fork_layout as three cards with tapes, and the
## pick builds in live (its first part's walls, the shifting room moving on the walk); G5 hands over
## each dash in turn (`dash` cues), then asks fork_dash and fork_dash_aim, each pick live at once.
## The dash cards left the basics (S3 asks X1 only). S4 is passed by once the map's chapter is done
## (replaced_by); S9 asks fork_layout only on a save that never played G4.

const S3 := &"s1_03_shooting"
const S4 := &"s1_04_level"
const S5 := &"s1_05_wrong"
const S9 := &"s2_03_paint"
const GENRE := &"s1_genre"
const ENEMIES := &"s1_enemies"
const MAP := &"s1_map"
const DASH := &"s1_dash"
const LOOK_LATE := &"s1_look_late"   # M64.2: the gameplay road's look, before the show
const SHOW := &"s1_genre_show"   # M63c: YOUR GENRE's chapter (test_genre_show)
const TEST_LOG := "user://m63b_test/t.jsonl"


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


func _game(id: StringName) -> Main:
	Telemetry.log_path = TEST_LOG
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(id))
	Main.next_seed = 7
	var game: Main = load("res://main.tscn").instantiate()
	add_child_autofree(game)
	await wait_physics_frames(1)
	return game


func _until_open(g: Main, frames := 600) -> int:
	for f in frames:
		if g.flow_asks.is_open():
			return f
		await wait_physics_frames(1)
	return -1


func _answer(g: Main, id: StringName) -> void:
	assert_true(g.flow_asks.answer_id(id), "%s can be picked" % id)
	await wait_physics_frames(1)


func _ids(list: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for c: Change in list:
		out.append(c.id)
	return out


## The live enemies' drawing ids (chaser, shooter, tank...), sorted.
func _alive() -> Array[String]:
	var out: Array[String] = []
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if is_instance_valid(e) and not e.is_queued_for_deletion() and not (Component.find(e, Health) as Health).dead:
			out.append(String(Skins.id_for(e.get_node(^"Visual"))))
	out.sort()
	return out


func _kill_all() -> void:
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if is_instance_valid(e) and not e.is_queued_for_deletion():
			var h := Component.find(e, Health) as Health
			if h != null and not h.dead:
				h.kill(DamageInfo.make(999.0, &"projectile", &"player"))


## Plays the chapter's script out: the clock past its last `at` cue, every enemy killed, until the
## next ask is open (or `frames` pass).
func _play_out(g: Main, frames := 600) -> int:
	g.run_loop.goal_clock = maxf(g.run_loop.goal_clock, 60.0)
	for f in frames:
		await wait_physics_frames(1)
		_kill_all()
		if g.flow_asks.is_open() or g.session_over():
			return f
	return -1


## The save after G2 placed the items in `order` (take ids), the genre picked: S0-S3, X1=GAMEPLAY.
func _after_g2(order: Array[StringName]) -> void:
	SaveGame.go_inert()
	for id in [&"s1_00_nothing", &"s1_01_move", &"s1_02_enemies"]:
		CampaignDB.complete(CampaignDB.get_session(id))
	CampaignDB.complete(CampaignDB.get_session(S3), ChangeDB.get_change(&"road_gameplay"))
	var more: Array[Change] = []
	for item in order:
		more.append(ChangeDB.get_change(StringName("order_%s" % item)))
	CampaignDB.complete(CampaignDB.get_session(GENRE), ChangeDB.get_change(&"path_arsenal"), more)


# --- Data -------------------------------------------------------------------------------------

func test_the_item_chapters_are_whole_and_sit_together() -> void:
	var want := {ENEMIES: [&"enemies", [&"fork_enemy"], "g3_enemies"], MAP: [&"map", [&"fork_layout"], "g4_map"],
			DASH: [&"dash", [&"fork_dash", &"fork_dash_aim"], "g5_dash"]}
	for id: StringName in want:
		var s := CampaignDB.get_session(id)
		assert_not_null(s, "%s is in the campaign" % id)
		assert_eq(s.problems(), [] as Array[String], "%s is whole" % id)
		assert_true(s.flow)
		assert_eq(s.road, &"both")
		assert_eq(s.item, want[id][0])
		assert_eq(s.asked_forks(), want[id][1] as Array[StringName])
		assert_eq(s.beats, PackedStringArray([want[id][2]]))
		assert_true(want[id][2] in CampaignDB.BEATS)
		assert_eq(s.goal, SessionDef.CLEAR)
		assert_eq(CampaignDB.item_chapter(want[id][0]), s)
	assert_eq(CampaignDB.index_of(DASH), CampaignDB.index_of(GENRE) + 1, "right after G1 (M64.2: the dash first)")
	assert_eq(CampaignDB.index_of(ENEMIES), CampaignDB.index_of(DASH) + 1)
	assert_eq(CampaignDB.index_of(MAP), CampaignDB.index_of(ENEMIES) + 1)
	assert_eq(CampaignDB.index_of(LOOK_LATE), CampaignDB.index_of(MAP) + 1, "M64.2: the gameplay road's look, then the show")
	assert_eq(CampaignDB.index_of(SHOW), CampaignDB.index_of(LOOK_LATE) + 1, "M63c: YOUR GENRE's chapter after them")
	assert_eq(CampaignDB.index_of(S4), CampaignDB.index_of(SHOW) + 8, "M65a: and the boss; M64.9: the newcomer's five between; M68: and the doors")
	assert_eq(CampaignDB.item_chapter(&"genre").id, SHOW)
	assert_eq(CampaignDB.problems(), [] as Array[String], "fork_enemy / fork_layout asked again by S4 / S9")
	assert_eq(CampaignDB.get_session(S3).asked_forks(), [] as Array[StringName], "the dash left the basics (M64.8: X1 too)")
	assert_eq(CampaignDB.get_session(S4).replaced_by, MAP, "S4's walls, dash and enemy are the items now")
	var bumps := [CampaignDB.get_session(ENEMIES).bump, CampaignDB.get_session(MAP).bump, CampaignDB.get_session(DASH).bump]
	assert_eq(bumps.count(&"minor"), 1, "the items share S4's one minor")
	for c in ChangeDB.get_fork(&"fork_layout").changes():
		var t := ChoiceCard.tape_of(c)
		assert_not_null(t, "%s's card plays a tape" % c.id)
		assert_eq(t.problems(), [] as Array[String])
		assert_eq(c.take.tape_look, &"", "drawn in the current look")
	assert_eq(CampaignDB.number_of(CampaignDB.get_session(S5)), 5, "S5 is still S5")


func test_the_item_rules_are_checked() -> void:
	var s: SessionDef = CampaignDB.get_session(MAP).duplicate()
	s.item = &"juice"
	assert_string_contains("\n".join(s.problems()), "unknown item juice")
	s = CampaignDB.get_session(MAP).duplicate()
	s.answer_cues = {"dash_classic": PackedStringArray(["at 1: say happy: hi."])}
	assert_string_contains("\n".join(s.problems()), "not an option of a fork this session asks")
	s.answer_cues = {"layout_rooms": PackedStringArray(["at 1: add level"])}
	assert_string_contains("\n".join(s.problems()), "an answer cues")
	s = CampaignDB.get_session(MAP).duplicate()
	s.cues = PackedStringArray(["at 1: layout 2"])
	assert_string_contains("\n".join(s.problems()), "answer_cues only")
	s = CampaignDB.get_session(ENEMIES).duplicate()
	s.cues = PackedStringArray(["at 1: dash grapple"])
	assert_string_contains("\n".join(s.problems()), "a flow chapter that asks fork_dash")
	assert_string_contains(Cue.parse("at 1: dash jetpack").problem, "dash takes one of")
	assert_string_contains(Cue.parse("at 1: layout 0").problem, "part number")
	assert_true(Cue.parse("kills 1: spawn tank 1 near").near, "G3's enemies are built in front of the player")
	assert_string_contains(Cue.parse("kills 1: spawn tank 1 far").problem, "'specimen', 'near'")
	var c := CampaignDef.new()
	c.stage_titles = CampaignDB.campaign.stage_titles
	var twin: SessionDef = CampaignDB.get_session(DASH).duplicate()
	twin.id = &"s1_dash_twin"
	c.sessions = [CampaignDB.get_session(ENEMIES), CampaignDB.get_session(S4), CampaignDB.get_session(DASH), twin] as Array[SessionDef]
	var text := "\n".join(CampaignDB.problems(c))
	assert_string_contains(text, "item dash is built twice")
	assert_string_contains(text, "s1_04_level sits among the item chapters")


# --- The order --------------------------------------------------------------------------------

func test_the_items_play_in_list_order_whatever_an_older_save_answered_g2() -> void:
	# M64.2: no G2. The road is the dash, the enemies, the look, the show; a saved G2 order (an
	# older save's) no longer routes; the map and S4 are off the road.
	_after_g2([&"map", &"genre", &"dash", &"enemies"] as Array[StringName])
	# M64.6: the dash's chapter is off the road too: the enemies first, the dash taught in the look's P3.
	assert_eq(CampaignDB.current().id, ENEMIES, "the enemies first, not G2's first item")
	CampaignDB.complete(CampaignDB.get_session(ENEMIES), ChangeDB.get_change(&"enemy_lancer"))
	assert_eq(CampaignDB.current().id, LOOK_LATE, "then the look and the HUD, before the genre is shown")
	CampaignDB.answer_fork(&"fork_dash", DashLesson.BASIC)   # its P3 ships the dash (a patch)
	CampaignDB.complete(CampaignDB.get_session(LOOK_LATE), ChangeDB.get_change(&"look_pixel"))
	assert_eq(CampaignDB.current().id, SHOW, "then YOUR GENRE's chapter")
	CampaignDB.complete(CampaignDB.get_session(SHOW))
	assert_eq(CampaignDB.current().id, &"s2_06_finale", "M64.4: the road ends on the finale (the map, S4-S6 are off the road)")
	assert_false(CampaignDB.plays(CampaignDB.get_session(MAP)) or CampaignDB.plays(CampaignDB.get_session(S4)))
	assert_eq(SaveGame.version().label(), "v0.5.4", "the genre's v0.5.0, then four patches: the enemies, the dash in P3, the look, the show (no map: no minor)")
	assert_eq(TitleOdometer.start_version(&"s2_06_finale").label(), "v0.5.4", "the odometer folds the dash's patch")
	assert_eq(CampaignDB.get_session(S5).enemy_types(), [&"chaser", &"shooter", &"lancer"] as Array[StringName],
			"S5 brings the enemy G3 picked (a jump still plays it)")


func test_a_played_map_still_passes_s4_by_and_counts_its_minor() -> void:
	# An older save that played the map's chapter: S4 stays passed by, its minor stays shipped.
	_after_g2([&"enemies", &"dash", &"map", &"genre"] as Array[StringName])
	CampaignDB.complete(CampaignDB.get_session(ENEMIES), ChangeDB.get_change(&"enemy_tank"))
	CampaignDB.complete(CampaignDB.get_session(DASH), ChangeDB.get_change(&"dash_classic"),
			[ChangeDB.get_change(&"dashdir_aim")] as Array[Change])
	CampaignDB.complete(CampaignDB.get_session(MAP), ChangeDB.get_change(&"layout_rooms"))
	assert_true(CampaignDB.plays(CampaignDB.get_session(MAP)), "it played: it counts")
	assert_true(CampaignDB.replaced(CampaignDB.get_session(S4)))
	assert_eq(CampaignDB.current().id, LOOK_LATE)
	CampaignDB.complete(CampaignDB.get_session(LOOK_LATE), ChangeDB.get_change(&"look_pixel"))
	CampaignDB.complete(CampaignDB.get_session(SHOW))
	assert_eq(CampaignDB.current().id, &"s2_06_finale", "M64.4: then the road's end")
	assert_eq(SaveGame.version().label(), "v0.6.2", "two patches, the map's minor, the look's and the show's patches")
	assert_eq(TitleOdometer.start_version(&"s2_06_finale").label(), "v0.6.2", "the odometer folds the same order")


func test_the_next_item_is_the_lists_next() -> void:
	SaveGame.go_inert()
	var places: Array[StringName] = [&"order_map", &"order_enemies", &"order_dash", &"order_genre"]
	assert_eq(CampaignDB.next_item_index(places), CampaignDB.index_of(ENEMIES), "M64.2: places about to ship route nothing (M64.6: no dash chapter)")
	assert_eq(CampaignDB.next_item_index(), CampaignDB.index_of(ENEMIES), "list order")
	assert_eq(CampaignDB.next_after(CampaignDB.get_session(GENRE), places).id, ENEMIES)
	assert_eq(CampaignDB.next_after(CampaignDB.get_session(DASH), [&"dash_classic", &"dashdir_aim"] as Array[StringName]).id, ENEMIES,
			"the chapter being completed is not next")


func test_an_item_already_in_the_save_is_passed_by() -> void:
	SaveGame.go_inert()
	SaveGame.ship(&"dash_classic", &"patch")   # an older save: the dash picked at B6 (M61-M63a)
	SaveGame.ship(&"dashdir_aim", &"patch")
	assert_false(CampaignDB.item_ready(CampaignDB.get_session(DASH)), "its forks are answered")
	assert_true(CampaignDB.item_ready(CampaignDB.get_session(ENEMIES)))
	_after_g2([&"dash", &"enemies", &"map", &"genre"] as Array[StringName])
	SaveGame.ship(&"dash_classic", &"patch")
	SaveGame.ship(&"dashdir_aim", &"patch")
	CampaignDB.complete(CampaignDB.get_session(GENRE))
	assert_eq(CampaignDB.next_after(CampaignDB.get_session(GENRE)).id, ENEMIES, "the dash is passed by")
	assert_false(CampaignDB.item_ready(CampaignDB.get_session(MAP)), "M64.2: the map's chapter is never ready")


func test_a_jump_answers_the_items_forks_where_it_did_before() -> void:
	SaveGame.go_inert()
	CampaignDB.answer_earlier_forks(S4)
	assert_not_null(ChangeDB.get_fork(&"fork_dash").answer(), "the dash, at G5's place")
	assert_not_null(ChangeDB.get_fork(&"fork_dash_aim").answer())
	assert_null(ChangeDB.get_fork(&"fork_enemy").answer(), "S4 still asks its enemy")
	assert_null(ChangeDB.get_fork(&"fork_layout").answer(), "S9 still asks the layout")
	SaveGame.go_inert()
	CampaignDB.answer_earlier_forks(S5)
	assert_not_null(ChangeDB.get_fork(&"fork_enemy").answer(), "S5 gets S4's option 0")
	assert_null(ChangeDB.get_fork(&"fork_layout").answer())
	assert_null(ChangeDB.get_fork(&"fork_path").answer(), "and no road chapter's genre")


func test_an_item_chapter_starts_with_what_the_items_before_built() -> void:
	SaveGame.go_inert()
	assert_eq(CampaignDB.carried_basics(CampaignDB.get_session(ENEMIES)), [] as Array[StringName])
	SaveGame.ship(&"layout_rooms", &"patch")
	SaveGame.ship(&"dash_grapple", &"patch")
	assert_eq(CampaignDB.carried_basics(CampaignDB.get_session(ENEMIES)), [&"level", &"dash"] as Array[StringName])
	assert_eq(CampaignDB.carried_basics(CampaignDB.get_session(S5)), [] as Array[StringName], "a numbered session lists its own")
	var g := await _game(ENEMIES)
	assert_true(Unlocks.has_basic(&"dash"), "the dash G5 gave")
	assert_false(bool(g.player.get(&"dash_locked")))
	assert_eq((Component.find(g.player, Dasher) as Dasher).style, &"grapple")
	assert_false(g.genre.arena.stripped(), "the walls G4 grew")


# --- G3 live ----------------------------------------------------------------------------------

func test_g3_builds_each_enemy_alone_then_asks_which_one_stays() -> void:
	SaveGame.go_inert()
	var g := await _game(ENEMIES)
	g.session_runner.muted = true   # M63c: the tries on the goal clock (the pacing: test_genre_show)
	RunState.invincible = true
	assert_eq(_alive(), [] as Array[String], "the arena starts empty")
	g.run_loop.goal_clock = 3.1
	await wait_physics_frames(3)
	var seen: Array[String] = []
	for want in ["shooter", "tank", "lancer", "bomber"]:
		for f in 30:
			if not _alive().is_empty():
				break
			await wait_physics_frames(1)
		assert_eq(_alive(), [want] as Array[String], "the %s, alone" % want)
		for e in get_tree().get_nodes_in_group(&"enemy"):
			assert_lt((e as Node2D).global_position.distance_to(g.player.global_position), (TopdownGenre.NEAR_TILES + 1.0) * Tuning.TILE,
					"the %s is built in front of the player (in view)" % want)
		seen.append(want)
		_kill_all()
		for f in 30:   # the kill counts; the next one is built at once
			await wait_physics_frames(1)
			if RunState.kills >= seen.size() and not want in _alive():
				break
	assert_eq(RunState.kills, 4)
	assert_gte(await _until_open(g), 0, "the pick opens on the empty arena")
	assert_eq(g.flow_asks.fork.id, &"fork_enemy")
	assert_eq(g.flow_asks.question_of(g.flow_asks.fork), "the last three: drag the ones you want into the cartridge. one, two, or all three.")   # M64.9: 1 to 3 picks
	assert_eq(_ids(g.flow_asks.options), [&"enemy_tank", &"enemy_bomber", &"enemy_lancer"] as Array[StringName])
	await _answer(g, &"enemy_bomber")
	for f in 400:
		if g.session_over():
			break
		await wait_physics_frames(1)
	assert_true(g.session_over(), "the chapter ends after its pick")
	assert_eq(_ids(g.flow_asks.shipped_picks()), [&"enemy_bomber"] as Array[StringName])


# --- G4 live ----------------------------------------------------------------------------------

func test_g4_grows_the_walls_then_the_picked_layout_builds_in_live() -> void:
	SaveGame.go_inert()
	var g := await _game(MAP)
	g.session_runner.muted = true   # M63c: the tries on the goal clock (the pacing: test_genre_show)
	RunState.invincible = true
	assert_true(g.genre.arena.stripped(), "a box first")
	g.run_loop.goal_clock = 1.6
	await wait_physics_frames(2)
	assert_false(g.genre.arena.stripped(), "the walls grow in (S4's add level)")
	assert_gte(await _play_out(g), 0)
	assert_true(g.flow_asks.is_open())
	assert_eq(g.flow_asks.fork.id, &"fork_layout")
	assert_eq(_ids(g.flow_asks.options), [&"layout_rooms", &"layout_gauntlet", &"layout_shifting"] as Array[StringName])
	g.choice_row.input_delay = 0.0
	assert_true(g.choice_row.press(2), "SHIFTING expands")
	assert_not_null(g.choice_row.big.tape_player, "its tape plays")
	assert_eq(g.choice_row.big.tape_player.tape.id, &"layout_shifting")
	g.choice_row.press(2)   # confirm
	await wait_physics_frames(2)
	var set := ChangeDB.get_change(&"layout_shifting").take.preset as StageSet
	assert_eq(g.genre.layout_try, set)
	assert_eq(g.genre.arena.def, set.stage(0).arena, "its first part builds in")
	assert_true(g.genre.arena.growing(), "growing from the middle out")
	assert_true(g.item_beats.busy(), "the walk's cues hold the chapter")
	var t0: float = g.run_loop.goal_clock
	g.run_loop.goal_clock = t0 + 7.1
	await wait_physics_frames(2)
	assert_eq(g.genre.arena.def, set.stage(1).arena, "the shifting room moves on the walk")
	g.run_loop.goal_clock = t0 + 20.0
	for f in 600:
		_kill_all()
		if g.session_over():
			break
		await wait_physics_frames(1)
	assert_true(g.session_over(), "the walk ends the chapter")
	assert_eq(_ids(g.flow_asks.shipped_picks()), [&"layout_shifting"] as Array[StringName])


# --- G5 live ----------------------------------------------------------------------------------

## M64.5 (the flow review's A4): the generic reactions stay out of the bubble while a chapter's own
## script runs, and the clean-up line never shows where the chapter has no set of its own.
func test_stray_reactions_are_muted_while_the_script_runs() -> void:
	SaveGame.go_inert()
	var g := await _game(DASH)
	assert_true(g.reaction_muted(&"streak_3"), "the tries are still to come")
	assert_true(g.reaction_muted(&"wave_done"), "no set of its own: nothing to clean up")
	g.session_runner.muted = true   # the tries on the goal clock
	g.run_loop.goal_clock = 200.0
	for f in 120:
		await wait_physics_frames(1)
		if g.session_runner.at_cues_done():
			break
	assert_true(g.session_runner.at_cues_done())
	assert_false(g.reaction_muted(&"streak_3"), "the script is over: the pool may speak")
	assert_true(g.reaction_muted(&"wave_done"), "still no set")


func test_g5_hands_over_each_dash_then_the_picks_land_at_once() -> void:
	SaveGame.go_inert()
	var g := await _game(DASH)
	g.session_runner.muted = true   # M63c: the tries on the goal clock (the pacing: test_genre_show)
	RunState.invincible = true
	var dasher := Component.find(g.player, Dasher) as Dasher
	assert_true(bool(g.player.get(&"dash_locked")), "no dash yet")
	for pair: Array in [[1.6, &"classic"], [9.1, &"grapple"], [16.6, &"teleport"]]:
		g.run_loop.goal_clock = pair[0]
		await wait_physics_frames(2)
		assert_false(bool(g.player.get(&"dash_locked")), "a dash to try at %s s" % pair[0])
		assert_eq(dasher.style, pair[1], "the %s, in turn" % pair[1])
		assert_false(g.flow_asks.is_open(), "no ask while a try runs")
	assert_gte(await _play_out(g), 0)
	assert_eq(g.flow_asks.fork.id, &"fork_dash")
	assert_eq(g.flow_asks.question_of(g.flow_asks.fork), "so. which dash stays?")
	await _answer(g, &"dash_grapple")
	assert_eq(dasher.style, &"grapple", "the pick is the dash from its tick")
	assert_false(dasher.aims)
	assert_gte(await _until_open(g), 0, "then where it goes")
	assert_eq(g.flow_asks.fork.id, &"fork_dash_aim")
	await _answer(g, &"dashdir_aim")
	assert_true(dasher.aims, "it goes where you aim now")
	for f in 400:
		if g.session_over():
			break
		await wait_physics_frames(1)
	assert_true(g.session_over())
	assert_eq(_ids(g.flow_asks.shipped_picks()), [&"dash_grapple", &"dashdir_aim"] as Array[StringName])
	CampaignDB.complete(RunState.session, g.flow_asks.first_pick(), g.flow_asks.more_picks())
	assert_eq(Unlocks.dash_answer(), &"grapple", "saved")
	assert_eq(SaveGame.campaign_beat(), "g5_dash")
