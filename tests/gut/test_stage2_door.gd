extends GutTest
## M43 (PLAN v9 1.2, 1.13, 1.14, 2): the door to Stage 2. The save points at the next
## session by id (an M42.2 file maps its index), the end-of-Stage-1 save continues at S7
## with the stage card, the HP floor, the S7 stub, and the reactions by session id.

const TEST_PATH := "user://save_stage2_door_test/save.json"
## The telemetry log while these tests run: a scratch file, never the owner's
## user://playtest/runs.jsonl (G13b review).
const TEST_LOG := "user://save_stage2_door_test/runs.jsonl"
const FIXTURE := "res://tests/gut/save_m42_2_stage1_end.json"
## M43.2: a save shaped like the owner's after the M43 build's S7 stub (written by hand
## from its description: s2_01_tryout done, index 8, next "", v0.8.0).
const OWNER_FIXTURE := "res://tests/gut/save_m43_owner_shape.json"
const REACTIONS_FIXTURE := "res://tests/gut/stage2_reactions.json"
const STAGE1: Array[StringName] = [&"s1_00_nothing", &"s1_01_move", &"s1_02_enemies", &"s1_03_shooting",
		&"s1_04_level", &"s1_05_wrong", &"s1_06_playground"]
## The 30 reactions' old min_session / max_session (M42.2), frozen: the 1:1 conversion to
## after / until must fit exactly the same Stage 1 sessions.
const OLD_SESSIONS := {
	&"bomber_seen": [5, 5], &"camping": [3, -1], &"crowd_12": [3, -1], &"crowd_5": [4, -1],
	&"crowd_8": [3, -1], &"first_dash": [4, 4], &"first_hit": [4, -1], &"first_kill": [3, -1],
	&"here_they_come": [3, -1], &"hp_last": [3, -1], &"hp_two": [4, -1], &"kills_10": [3, -1],
	&"kills_25": [4, -1], &"kills_50": [6, -1], &"lancer_seen": [5, 5], &"last_seconds": [3, -1],
	&"near_miss": [4, -1], &"no_hit_15": [3, -1], &"no_hit_30": [3, -1], &"no_hit_60": [4, -1],
	&"not_shooting": [3, -1], &"quiet_25": [4, -1], &"session_half": [4, -1], &"shooter_seen": [4, 4],
	&"streak_3": [3, -1], &"streak_4": [4, -1], &"streak_6": [3, -1], &"streak_broken": [3, -1],
	&"tank_seen": [5, 5], &"wave_cleared": [3, -1],
	# M47.6c1: the fixed sets from S3 on (M47.6d2: S8 / S9 clear too, so no end).
	&"wave_done": [3, -1], &"last_two": [3, -1], &"last_one": [3, -1],
	# M51 review: S11 only (PLAN 3.3), never in Stage 1.
	&"sniper_seen": [99, 99],
}
## PLAN 1.13's audit: gated off on Auto (camping stays on every path, D8).
const AUTO_GATED: Array[StringName] = [&"not_shooting", &"crowd_12", &"kills_50", &"streak_3", &"streak_4",
		&"streak_6", &"streak_broken"]


func before_each() -> void:
	_delete_files()
	Telemetry.log_path = TEST_LOG


func after_each() -> void:
	while CampaignDB.get_session(STUB) != null:
		CampaignDB.campaign.sessions.erase(CampaignDB.get_session(STUB))
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	CampaignDB.active = false
	SaveGame.go_inert()
	_delete_files()
	RunState.reset(0)
	RunState.world = null


func _delete_files() -> void:
	for path in [TEST_LOG, TEST_PATH, TEST_PATH + ".tmp", "user://save_stage2_door_test/save.bad.json"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


## Loads `campaign` (with the rest of a new M42.2-shaped save) through a file, as a real
## old save would load: SaveGame.parse(), never a dict built from today's defaults.
func _load(campaign: Dictionary, shipped: Array = []) -> void:
	DirAccess.make_dir_recursive_absolute(TEST_PATH.get_base_dir())
	var f := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"schema": 2, "version": [0, 7, 0], "shipped": shipped, "campaign": campaign}))
	f.close()
	SaveGame.use_snapshot(TEST_PATH)
	assert_eq(SaveGame.last_load, SaveGame.LOADED)


func _done(n: int) -> Array:
	return STAGE1.slice(0, n).map(func(id: StringName) -> String: return String(id))


func _game(id: StringName) -> Main:
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(id))
	var game: Main = load("res://main.tscn").instantiate()
	add_child_autofree(game)
	if game.stage_card != null:
		game.stage_card.skip()   # it pauses the tree
	await wait_physics_frames(2)
	return game


# --- Save by id --------------------------------------------------------------------------

func test_an_m42_2_save_maps_its_index_through_the_old_order() -> void:
	_load({"index": 7, "done": _done(7), "attempts": {}, "events_seen": ["wrong_variable"], "mascot": "blob"})
	assert_false(SaveGame.campaign().has("next"), "a parsed M42.2 file has no next")
	assert_eq(CampaignDB.current().id, &"s2_01_tryout", "index 7 is the session after s1_06")
	_load({"index": 3, "done": _done(3), "attempts": {}, "mascot": ""})
	assert_eq(CampaignDB.current().id, &"s1_03_shooting")
	_load({"index": 3, "done": _done(1), "attempts": {}, "mascot": ""})
	assert_eq(CampaignDB.current().id, &"s1_03_shooting", "an F9 / --session jump: the index, not the done list")
	_load({"index": 0, "done": [], "attempts": {}, "mascot": ""})
	assert_eq(CampaignDB.current_index(), 0)
	assert_false(CampaignDB.started())


func test_a_save_with_next_reads_the_id() -> void:
	_load({"index": 1, "done": _done(1), "next": "s1_04_level"})
	assert_eq(CampaignDB.current().id, &"s1_04_level", "next wins over the index mirror")
	_load({"index": 9, "done": _done(7) + ["s2_01_tryout"], "next": ""})
	assert_eq(CampaignDB.current().id, &"s2_01_tryout", "M47 (D3): a stub-era save plays the real S7")
	_load({"index": 9, "done": _done(7) + ["s2_01_tryout", "s2_02_day_one"], "next": ""})
	assert_eq(CampaignDB.current().id, &"s2_look", "M62a: after S8 (no road picked) the look lands")
	_load({"index": 9, "done": _done(7) + ["s2_01_tryout", "s2_02_day_one", "s2_look"], "next": ""})
	assert_eq(CampaignDB.current().id, &"s2_06_finale", "M64.4: then the road ends (S9-S11 off the road)")
	_load({"index": 10, "done": _done(7) + ["s2_01_tryout", "s2_02_day_one", "s2_03_paint"], "next": ""})
	assert_eq(CampaignDB.current().id, &"s2_06_finale", "M64.4: a save past S9 lands on the road's end")
	_load({"index": 11, "done": _done(7) + ["s2_01_tryout", "s2_02_day_one", "s2_03_paint", "s2_04_levels"], "next": ""})
	assert_eq(CampaignDB.current().id, &"s2_06_finale", "M64.4: a save past S10 too")
	_load({"index": 12, "done": _done(7) + ["s2_01_tryout", "s2_02_day_one", "s2_03_paint", "s2_04_levels",
			"s2_05_depth"], "next": ""})
	assert_true(CampaignDB.is_done(), "next \"\": after the furthest done")
	_load({"done": _done(2), "next": "s9_gone"})
	assert_eq(CampaignDB.current().id, &"s1_02_enemies", "an unknown id: after the furthest done")
	for bad in [{"next": 3}, {"next": ["s1_00_nothing"]}]:
		DirAccess.make_dir_recursive_absolute(TEST_PATH.get_base_dir())
		var f := FileAccess.open(TEST_PATH, FileAccess.WRITE)
		f.store_string(JSON.stringify({"schema": 2, "campaign": bad}))
		f.close()
		SaveGame.go_live(TEST_PATH)
		assert_eq(SaveGame.last_load, SaveGame.CORRUPT, str(bad))
		SaveGame.go_inert()
		_delete_files()


func test_inserting_a_session_moves_no_save() -> void:
	var copy := CampaignDef.new()
	copy.stage_titles = CampaignDB.campaign.stage_titles.duplicate()
	copy.sessions.assign(CampaignDB.campaign.sessions)
	var extra := SessionDef.new()
	extra.id = &"s1_01b_extra"
	extra.title = "Extra"
	copy.sessions.insert(2, extra)
	var real := CampaignDB.campaign
	_load({"index": 3, "done": _done(3), "next": "s1_03_shooting"})
	CampaignDB.campaign = copy
	var by_id := CampaignDB.current().id
	var at := CampaignDB.current_index()
	CampaignDB.campaign = real
	assert_eq(by_id, &"s1_03_shooting")
	assert_eq(at, 4, "the same id, one index later")
	_load({"index": 3, "done": _done(3)})   # an M42.2 file: the frozen order still names s1_03
	CampaignDB.campaign = copy
	by_id = CampaignDB.current().id
	CampaignDB.campaign = real
	assert_eq(by_id, &"s1_03_shooting")


func test_complete_and_jump_write_next() -> void:
	SaveGame.go_live(TEST_PATH, true)
	assert_true(CampaignDB.jump_to(&"s1_05_wrong"))
	assert_eq(SaveGame.campaign().next, "s1_05_wrong")
	assert_eq(SaveGame.campaign().index, 19, "M65a: + the boss; M68: + the doors; M64.9: + the newcomer's five; M64.2: s1_look_late; the index mirror (M62a: s1_look before S4; M63a: s1_genre too; M63b: the three items; M63c: the genre show)")
	CampaignDB.complete(CampaignDB.get_session(&"s1_05_wrong"))
	assert_eq(SaveGame.campaign().next, "s1_06_playground")
	assert_eq(SaveGame.campaign().index, 20)
	var last := CampaignDB.session(CampaignDB.size() - 1)
	CampaignDB.jump_to(last.id)
	CampaignDB.complete(last)
	assert_eq(SaveGame.campaign().next, "")
	assert_eq(SaveGame.campaign().index, CampaignDB.size())
	assert_true(CampaignDB.is_done())
	SaveGame.go_inert()
	SaveGame.go_live(TEST_PATH)
	assert_eq(SaveGame.campaign().next, "", "written and read back")
	assert_true(CampaignDB.is_done())


## M47: S7 is real, so the end-of-Stage-1 save plays it, with the Stage 2 card.
func test_the_end_of_stage_1_save_continues_at_s7_with_the_card() -> void:
	var before := FileAccess.get_file_as_string(FIXTURE)
	SaveGame.use_snapshot(FIXTURE)
	assert_eq(SaveGame.last_load, SaveGame.LOADED)
	assert_eq(SaveGame.version().label(), "v0.7.0")
	assert_true(CampaignDB.started() and not CampaignDB.is_done(), "S7 is playable (M47)")
	assert_eq(CampaignDB.cooking().id, &"s2_06_finale", "M64.4: the finale cooks")
	assert_eq(StartScreen.continue_target(), StartScreen.GAME_SCENE, "Continue plays S7")
	assert_eq(CampaignDB.version_after(CampaignDB.current()).label(), "v0.8.0", "S7 ships v0.8.0")
	var s7 := CampaignDB.current()
	assert_eq(s7.id, &"s2_01_tryout")
	assert_true(CampaignDB.stage_card_due(s7))
	assert_false(CampaignDB.stage_card_due(CampaignDB.get_session(&"s1_06_playground")), "no card for Stage 1")
	SaveGame.count_attempt(s7.id)
	assert_false(CampaignDB.stage_card_due(s7), "Retry does not show it again")
	assert_eq(FileAccess.get_file_as_string(FIXTURE), before, "a snapshot never writes")


# --- The stage card ---------------------------------------------------------------------

func _card() -> StageCard:
	var card := StageCard.new()
	card.setup(2, "The shooter")
	add_child_autofree(card)
	return card


func _key() -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = KEY_SPACE
	e.pressed = true
	return e


func test_the_stage_card_waits_half_a_second_for_a_key() -> void:
	var card := _card()
	assert_true(card.is_open())
	assert_true(RunState.is_paused_for(&"stage_card"))
	assert_true(get_tree().paused)
	card._input(_key())
	assert_true(card.is_open(), "a key before 0.5 s is ignored")
	card.elapsed = 0.6
	card._input(_key())
	assert_false(card.is_open())
	assert_false(get_tree().paused)


func test_skip_closes_at_any_time_and_the_card_closes_itself_at_3_s() -> void:
	var card := _card()
	card.skip()
	assert_false(card.is_open(), "skip() is never refused (the bot)")
	assert_false(RunState.is_paused_for(&"stage_card"))
	var timed := _card()
	timed._process(1.0)
	timed._process(1.0)
	assert_true(timed.is_open())
	assert_gt(timed._title_label.visible_characters, 0, "the title types")
	timed._process(1.0)
	assert_false(timed.is_open(), "3 s")


func test_closing_the_card_keeps_other_pause_reasons() -> void:
	RunState.set_pause(&"history", true)
	var card := _card()
	card.skip()
	assert_true(get_tree().paused, "Tab's history still pauses")
	RunState.set_pause(&"history", false)
	assert_false(get_tree().paused)


func test_the_card_shows_the_mascot_and_writes_no_telemetry() -> void:
	SaveGame.set_mascot(&"window")
	assert_eq(Telemetry.log_path, TEST_LOG, "the scratch log")
	var card := _card()
	assert_not_null(card.mascot)
	assert_true(card.mascot.face)
	assert_eq(card.mascot.body_id, &"window", "the save's body")
	assert_eq(card.mascot.current_text(), StageCard.LINE)
	card.skip()
	assert_false(FileAccess.file_exists(TEST_LOG), "the card is not a session")


func test_every_stage_needs_a_title() -> void:
	assert_eq(CampaignDB.campaign.stage_titles, {1: "The prototype", 2: "The shooter"})
	assert_false(CampaignDB.get_session(&"s2_01_tryout").cook_beat.is_empty(), "S7's card has its cook beat (M47 D2)")
	assert_true(CampaignDB.get_session(&"s2_02_day_one").cook_beat.is_empty())
	var copy := CampaignDef.new()
	copy.sessions.assign(CampaignDB.campaign.sessions)
	copy.stage_titles = {1: "The prototype"}
	assert_string_contains(str(CampaignDB.problems(copy)), "stage 2 (s2_01_tryout) has no title")


func test_the_real_boot_opens_the_card_once() -> void:
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(&"s2_01_tryout"))
	var game: Main = load("res://main.tscn").instantiate()
	add_child_autofree(game)
	assert_not_null(game.stage_card)
	assert_true(game.stage_card.is_open())
	assert_eq(game.stage_card.title, "The shooter")
	game.stage_card.skip()
	await wait_physics_frames(2)
	assert_false(get_tree().paused)
	game.free()
	var s3 := await _game(&"s1_03_shooting")
	assert_null(s3.stage_card, "no card in Stage 1")


# --- The HP floor ---------------------------------------------------------------------

func _hits_on(floor: int, hits: int) -> Health:
	RunState.reset(0)
	RunState.rules.hp_floor = floor
	var body := Node2D.new()
	body.add_to_group(&"player")
	add_child_autofree(body)
	var h := Health.new()
	h.base_max_hp = 3.0
	h.scales_with_enemy_rule = false
	body.add_child(h)
	for i in hits:
		h.take(DamageInfo.make(1.0, &"contact", &"enemy"))
	return h


func test_the_hp_floor() -> void:
	var none := _hits_on(0, 3)
	assert_true(none.dead, "floor 0: three hits kill")
	var floored := _hits_on(1, 2)
	assert_almost_eq(floored.hp(), 1.0, 0.001)
	var seen := []
	var on_hit := func(_i: DamageInfo) -> void: seen.append(true)
	EventBus.player_hit.connect(on_hit)
	floored.take(DamageInfo.make(1.0, &"contact", &"enemy"))
	floored.take(DamageInfo.make(5.0, &"contact", &"enemy"))
	EventBus.player_hit.disconnect(on_hit)
	assert_almost_eq(floored.hp(), 1.0, 0.001, "hits at the floor leave 1 HP")
	assert_false(floored.dead)
	assert_eq(seen.size(), 2, "the hits still count")
	RunState.reset(0)
	assert_eq(RunState.rules.hp_floor, 0, "no session: no floor")
	assert_eq(WorldRules.new().to_dict().hp_floor, 0)


func test_the_floor_is_live_in_the_real_boot() -> void:
	var s7 := await _game(&"s2_01_tryout")
	assert_eq(RunState.rules.hp_floor, 1, "main.gd recomputes after the session is set")
	s7.free()
	await _game(&"s1_03_shooting")
	assert_eq(RunState.rules.hp_floor, 0)


# --- S7's old stub, a draft now (M47 D5) ----------------------------------------------

const STUB := &"s7_auto_stub"
const STUB_DRAFT := "res://campaign/drafts/s7_auto_stub.tres"


## M47: the M43-M46 Auto-taste stub is a draft (a dev jump plays it once inserted); S7 is real.
func test_a_dev_jump_still_plays_the_s7_auto_stub_draft() -> void:
	var real := CampaignDB.get_session(&"s2_01_tryout")
	assert_false(real.is_cooking(), "M47: S7 is real")
	assert_false(FileAccess.get_file_as_string("res://campaign/sessions/s2_01_tryout.tres").contains("cooking = "),
			"the cooking line is deleted, not emptied")
	var s := load(STUB_DRAFT) as SessionDef
	assert_eq(s.id, STUB)
	assert_eq(s.problems(), [] as Array[String])
	assert_false(s.is_cooking())
	assert_eq([s.stage, s.goal, s.goal_value, s.hp_floor, s.tryout, s.face, s.bump, s.fork],
			[2, SessionDef.SURVIVE, 60.0, 1, true, true, &"minor", &""])
	assert_eq(s.basics, CampaignDB.get_session(&"s1_06_playground").basics, "Stage 1's build")
	assert_true(s.cue_list().any(func(c: Cue) -> bool: return c.action == &"path" and c.target == &"auto"),
			"M45a: the stub is an Auto taste")
	CampaignDB.campaign.sessions.insert(CampaignDB.cooking_index(), s)
	assert_eq(CampaignDB.index_of(s.id), CampaignDB.size() - 2, "inserted after S11, before the finale's stub (M64.4)")
	for pair: Array in [[STUB, DebriefScreen.NEXT], [&"s1_06_playground", DebriefScreen.NEXT]]:   # M64.4: the finale cooks after it
		var d := DebriefScreen.new()
		add_child_autofree(d)
		d.input_delay = 0.0
		d.open(CampaignDB.get_session(pair[0]), &"won", 0)
		d.finish_lines()
		assert_eq(d.choices(), [pair[1]], String(pair[0]))
		d.close()
	var game := await _game(STUB)
	assert_eq(game.run_loop.goal, SessionDef.SURVIVE)
	assert_eq(game.run_loop.goal_value, 60.0)


# --- Reactions by session id ---------------------------------------------------------------

func test_after_and_until_fit_the_old_sessions() -> void:
	assert_eq(CampaignDB.reactions.size(), OLD_SESSIONS.size())
	for d in CampaignDB.reactions:
		assert_true(OLD_SESSIONS.has(d.id), String(d.id))
		var old: Array = OLD_SESSIONS[d.id]
		for i in STAGE1.size():
			var was: bool = int(old[0]) <= i and (int(old[1]) < 0 or i <= int(old[1]))
			assert_eq(d.fits(STAGE1[i]), was, "%s in %s" % [d.id, STAGE1[i]])
		assert_eq(d.when != "", d.id in AUTO_GATED, "%s: the audit's gates only" % d.id)


func test_the_stage_2_reaction_lists_match_their_fixture() -> void:
	var fixture: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(REACTIONS_FIXTURE))
	assert_eq(fixture.size(), 7, "M47: s2_01_tryout (one row: live-path reactions), s2_02_day_one x 3 paths; M48b: s2_03_paint x 3")
	for key: String in fixture:
		var session := CampaignDB.get_session(StringName(key.get_slice("|", 0)))
		assert_not_null(session, key)
		SaveGame.go_inert()
		var path := key.get_slice("|", 1)
		if path != "-":
			SaveGame.ship(StringName(path), GameVersion.PATCH)   # any id ships in memory
		var ctx := CampaignDB.line_context(session)
		var ids: Array = []
		for d in CampaignDB.reactions:
			if d.fits(session.id) and Line.condition_holds(d.when, ctx):
				ids.append(String(d.id))
		ids.sort()
		assert_eq(ids, fixture[key], key)


func test_a_gated_reaction_is_not_loaded() -> void:
	SaveGame.ship(&"path_arsenal", GameVersion.PATCH)
	var plain := await _game(&"s2_02_day_one")
	assert_true(&"not_shooting" in plain.reactions.active_ids())
	assert_true(&"camping" in plain.reactions.active_ids())
	plain.free()
	SaveGame.go_inert()
	SaveGame.ship(&"path_auto", GameVersion.PATCH)
	var auto := await _game(&"s2_02_day_one")
	for id in AUTO_GATED:
		assert_false(id in auto.reactions.active_ids(), "%s never on Auto" % id)
	assert_true(&"camping" in auto.reactions.active_ids(), "camping stays (D8)")


# --- M47 (D3): the saves that passed the old stub play the real S7 -----------------------

func test_the_owner_shaped_save_plays_the_real_s7_with_its_card() -> void:
	var before := FileAccess.get_file_as_string(OWNER_FIXTURE)
	SaveGame.use_snapshot(OWNER_FIXTURE)
	assert_eq(SaveGame.last_load, SaveGame.LOADED)
	assert_eq(SaveGame.version().label(), "v0.8.0", "from the old stub")
	assert_true("s2_01_tryout" in (SaveGame.campaign().done as Array))
	assert_true(CampaignDB.stub_era(), "stub-era")
	assert_eq(CampaignDB.current().id, &"s2_01_tryout", "the real S7 plays")
	assert_false(CampaignDB.is_done())
	assert_true(CampaignDB.started())
	assert_true(CampaignDB.stage_card_due(CampaignDB.current()), "with the Stage 2 card")
	assert_eq(CampaignDB.version_after(CampaignDB.current()).label(), "v0.8.0", "never bumped twice")
	assert_eq(StartScreen.continue_target(), StartScreen.GAME_SCENE)
	assert_true(StartScreen.campaign_line().begins_with("Stage 2 · Session 7 · v0.8.0"), StartScreen.campaign_line())
	assert_eq(FileAccess.get_file_as_string(OWNER_FIXTURE), before, "a snapshot never writes")


func test_the_clamp_holds_for_every_save_past_stage_1() -> void:
	_load({"index": 9, "done": _done(7) + ["s2_01_tryout"]})   # no next: an M42.2-style index past the end
	assert_eq(CampaignDB.current().id, &"s2_01_tryout", "stub-era: the real S7")
	_load({"index": 7, "done": _done(7), "next": "s2_01_tryout"})   # a Stage 1 chain end (M43.2)
	assert_eq(CampaignDB.current().id, &"s2_01_tryout")
	assert_false(CampaignDB.is_done())
	assert_eq(CampaignDB.version_after(CampaignDB.current()).label(), "v0.8.0")
	_load({"index": 8, "done": _done(7) + ["s2_01_tryout"], "next": "s2_02_day_one"})
	assert_false(CampaignDB.stub_era(), "past the real S7: the rule is off")
	assert_eq(CampaignDB.current().id, &"s2_02_day_one")
	_load({"index": 9, "done": _done(7) + ["s2_01_tryout", "s2_02_day_one"], "next": ""})
	assert_false(CampaignDB.is_done(), "M48b: after S8, S9 plays (M62a: the look first)")
	assert_eq(CampaignDB.current().id, &"s2_look")
	_load({"index": 10, "done": _done(7) + ["s2_01_tryout", "s2_02_day_one", "s2_03_paint"], "next": ""})
	assert_true(CampaignDB.is_done(), "M64.4: after S9 the road ends on the finale")
	_load({"index": 11, "done": _done(7) + ["s2_01_tryout", "s2_02_day_one", "s2_03_paint", "s2_04_levels"], "next": ""})
	assert_true(CampaignDB.is_done(), "M64.4: after S10 too")
	_load({"index": 12, "done": _done(7) + ["s2_01_tryout", "s2_02_day_one", "s2_03_paint", "s2_04_levels",
			"s2_05_depth"], "next": ""})
	assert_true(CampaignDB.is_done(), "after S11: to be continued")
	_load({"index": 5, "done": _done(5), "next": "s1_05_wrong"})
	assert_false(CampaignDB.is_done(), "mid Stage 1: playable")
	assert_eq(StartScreen.continue_target(), StartScreen.GAME_SCENE)


func test_nothing_playable_comes_after_a_cooking_session() -> void:
	var copy := CampaignDef.new()
	copy.stage_titles = CampaignDB.campaign.stage_titles.duplicate()
	copy.sessions.assign(CampaignDB.campaign.sessions)
	assert_eq(CampaignDB.problems(copy), [] as Array[String], "M47: nothing cooks")
	var cook := SessionDef.new()
	cook.id = &"s2_98_cook"
	cook.stage = 2
	cook.title = "Cooking"
	cook.cooking = PackedStringArray(["one..."])
	copy.sessions.append(cook)
	var extra := SessionDef.new()
	extra.id = &"s2_99_after"
	extra.stage = 2
	extra.title = "After"
	copy.sessions.append(extra)
	assert_string_contains(str(CampaignDB.problems(copy)), "s2_99_after is playable after s2_06_finale")   # M64.4: the first cooking one
	var blank := CampaignDB.get_session(&"s2_01_tryout").duplicate() as SessionDef
	blank.cooking = PackedStringArray(["ok", " "])
	blank.cook_beat = PackedStringArray(["ok", ""])
	assert_string_contains(str(blank.problems()), "an empty cooking line")
	assert_string_contains(str(blank.problems()), "an empty cook_beat line")


func test_the_end_of_stage_1_goes_to_s7() -> void:
	SaveGame.go_live(TEST_PATH, true)
	assert_true(CampaignDB.jump_to(&"s1_06_playground"))
	CampaignDB.complete(CampaignDB.get_session(&"s1_06_playground"))
	assert_eq(SaveGame.campaign().next, "s2_01_tryout", "the save points at S7")
	assert_false(CampaignDB.is_done(), "M47: S7 is playable")
	assert_true(CampaignDB.stage_card_due(CampaignDB.current()))
	assert_eq(CookingScreen.after_campaign_scene(), CookingScreen.SCENE, "M64.4: the finale cooks")
