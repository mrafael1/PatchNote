extends GutTest
## M64.9 (PLAN v10.5 0.15.4, "the newcomer's road"): a save that did not start an older order plays S3,
## the breathing lines and the look (P2, P3 with the dash lesson), the enemies (1 to 3 picks), then the
## genre played, not previewed: "which one do we explore first?", three shortened shows in the chosen
## order (each fresh, about 15 enemies, the picked enemies the new ones), "so. which one is your
## game?", P4 with the genre's pieces in the panel, then the road's end. No chat upgrade at S3: the
## chat changes once, at the look. Older saves keep the order they started.

const S3 := &"s1_03_shooting"
const LOOK := &"s1_look"
const ENEMIES := &"s1_enemies"
const EXPLORE := &"s1_explore"
const TRY: Array[StringName] = [&"s1_tryout_1", &"s1_tryout_2", &"s1_tryout_3"]
const GENRE_HUD := &"s1_genre_hud"
const DOORS := &"s1_doors"   # M68: the map, after the genre's pieces
const BOSS := &"s1_boss"   # M65a: the boss, at the road's end
const GENRE := &"s1_genre"
const LOOK_LATE := &"s1_look_late"
const SHOW := &"s1_genre_show"
const FINALE := &"s2_06_finale"
const BASICS: Array[StringName] = [&"s1_00_nothing", &"s1_01_move", &"s1_02_enemies", S3]
const TEST_LOG := "user://m64_9_test/t.jsonl"
const HUD_KEYS := ["hud_layout", "hud_at_hp", "hud_at_count", "hud_at_dash", "hud_at_ammo", "hud_genre_ui", "hud_panel_look"]

var _was: ArtSkin


func before_each() -> void:
	_was = Skins.current
	Telemetry.log_path = TEST_LOG
	SaveGame.go_inert()
	for key in HUD_KEYS:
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
	for key in HUD_KEYS:
		Settings.set_value(key, 0)
	RunState.invincible = false
	RunState.reset(0)
	RunState.world = null
	Skins.use(_was)
	HudStyle.apply_session(&"")


func _done(id: StringName, picks: Array = []) -> void:
	var list: Array[Change] = []
	for c: StringName in picks:
		list.append(ChangeDB.get_change(c))
	if DashLesson.teaches(CampaignDB.get_session(id)) and not ChangeDB.get_fork(&"fork_dash").is_answered():
		CampaignDB.answer_fork(&"fork_dash", DashLesson.BASIC)   # M64.6: its P3 ships the dash
	CampaignDB.complete(CampaignDB.get_session(id), list[0] if not list.is_empty() else null, list.slice(1))


func _basics() -> void:
	for id in BASICS:
		_done(id)


func _game(id: StringName) -> Main:
	Telemetry.log_path = TEST_LOG
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(id))
	Main.next_seed = 7
	var game: Main = load("res://main.tscn").instantiate()
	add_child_autofree(game)
	await wait_physics_frames(1)
	return game


func _kill_all() -> void:
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if is_instance_valid(e) and not e.is_queued_for_deletion():
			var h := Component.find(e, Health) as Health
			if h != null and not h.dead:
				h.kill(DamageInfo.make(999.0, &"projectile", &"player"))


func _until_open(g: Main, frames := 900) -> int:
	for f in frames:
		if g.flow_asks.is_open():
			return f
		await wait_physics_frames(1)
	return -1


func _ids(list: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for c: Change in list:
		out.append(c.id)
	return out


# --- Data and order ---------------------------------------------------------------------------

func test_the_new_chapters_are_whole() -> void:
	assert_eq(CampaignDB.problems(), [] as Array[String], "the campaign is whole with the newcomer's road")
	for id in [EXPLORE, GENRE_HUD] + TRY:
		var s := CampaignDB.get_session(id)
		assert_not_null(s, "%s is in the campaign" % id)
		assert_eq(s.problems(), [] as Array[String], "%s is whole" % id)
		assert_eq(s.road, SessionDef.NEWCOMER)
		assert_true(s.flow)
	for i in TRY.size():
		var t := CampaignDB.get_session(TRY[i])
		assert_eq(t.tryout_slot, i + 1)
		assert_eq(t.path, StringName("fork:fork_tryout@%d" % (i + 1)))
		assert_true(t.is_show(), "a tryout plays as the show does")
		for p in [&"arsenal", &"auto", &"survival"]:
			if p == &"auto":   # M64.15 (owner): twice the crowd, a quicker spawner
				assert_between(t.enemy_total_for(p), 36, 44, "about 40 enemies on auto")
				assert_gt(t.spawn_rate_for(p), t.spawn_rate_for(&"arsenal") * 1.5, "auto spawns quicker")
			else:
				assert_between(t.enemy_total_for(p), 12, 20, "about 15 enemies on %s" % p)
				assert_eq(t.spawn_rate_for(p), 0.45, "%s as it was" % p)
	assert_true(ChangeDB.get_fork(&"fork_enemy").many, "the enemies take 1 to 3 picks")
	assert_true(ChangeDB.get_fork(&"fork_tryout").series, "the tryouts are placed in turn")
	assert_eq(CampaignDB.get_session(TRY[2]).asked_forks(), [&"fork_path"] as Array[StringName], "the genre at the last tryout's end")


func test_s3_then_the_breathing_lines_then_the_look() -> void:
	_basics()
	assert_eq(CampaignDB.road_first(), SessionDef.NEWCOMER, "a fresh save is a newcomer's")
	assert_eq(CampaignDB.current().id, LOOK, "after S3: the look (M64.8: the genre's G1)")
	var says: Array[String] = []
	for c in CampaignDB.get_session(LOOK).cue_list():
		if c.action == &"say":
			says.append(c.line.text)
	assert_eq(says.slice(0, 3), ["i've got some ideas for you!", "hmmm. but i need assets first...",
			"ok. first, a proper scene."] as Array[String], "the breathing lines open the look")


func test_the_whole_road_in_order() -> void:
	_basics()
	var order: Array[StringName] = []
	var picks := {LOOK: [&"look_pixel"], ENEMIES: [&"enemy_tank", &"enemy_lancer"], EXPLORE: [&"try_survival"],
			TRY[0]: [&"try_arsenal", &"try_auto"], TRY[2]: [&"path_auto"]}
	for i in 12:
		var s := CampaignDB.current()
		if s == null or s.is_cooking():
			break
		order.append(s.id)
		_done(s.id, picks.get(s.id, []))
	assert_eq(order, [LOOK, ENEMIES, GENRE_HUD, EXPLORE, TRY[0], TRY[1], TRY[2], DOORS, BOSS] as Array[StringName],
			"M64.15: the genre's spot on the HUD before the tryouts; M68: the doors after the genre; M65a: then the boss")
	assert_eq(CampaignDB.current().id, FINALE, "then the road's end")
	assert_false(String(GENRE) in (SaveGame.campaign().done as Array), "no G1 on the newcomer's road")


func test_no_genre_or_enemy_ask_before_the_look() -> void:
	_basics()
	var look := CampaignDB.current()
	for f in [&"fork_path", &"fork_enemy", &"fork_tryout"]:
		assert_false(f in look.asked_forks(), "the look asks no %s" % f)
	for id in BASICS:
		for f in [&"fork_path", &"fork_enemy", &"fork_tryout"]:
			assert_false(f in CampaignDB.get_session(id).asked_forks(), "%s asks no %s" % [id, f])
	var g := await _game(LOOK)
	assert_true(g.look_beats.busy(), "the look's first card waits for the breathing lines")
	var f := await _until_open(g, 1500)
	assert_gt(f, 0, "the look's ask opens")
	assert_true(g.session_runner.at_cues_done(), "only once the breathing lines are said")
	assert_eq(g.flow_asks.fork.id, &"fork_look", "the look is the first thing asked")


# --- The enemies: 1 to 3 picks ----------------------------------------------------------------

func test_the_enemy_row_toggles_and_confirm_needs_one() -> void:
	var row := ChoiceRow.new()
	add_child_autofree(row)
	await wait_physics_frames(1)
	var f := ChangeDB.get_fork(&"fork_enemy")
	row.open("which ones?", f.changes(), {}, {}, true)
	assert_true(row.multi)
	assert_true(row.confirm_button.visible, "a many ask shows CONFIRM")
	assert_true(row.confirm_button.disabled, "disabled with no card on")
	assert_false(row.confirm_many(), "no answer with nothing picked")
	var got: Array = []
	row.confirmed_many.connect(func(list: Array[int]) -> void: got.append(list))
	row.confirmed.connect(func(_i: int) -> void: got.append(-1))
	assert_true(row.press(0), "the first press opens the preview")
	assert_eq(row.expanded, 0)
	assert_true(row.press(0), "the second press adds it")
	assert_eq(row.expanded, -1, "the preview folds back, the row stays open")
	assert_false(row.confirm_button.disabled, "one card on: CONFIRM")
	row.press(2)
	row.press(2)
	row.press(1)
	row.press(1)
	row.press(1)
	row.press(1)   # in, then out again
	assert_eq(row.picked_indices(), [0, 2] as Array[int])
	assert_true(row.confirm_many())
	assert_eq(got, [[0, 2] as Array[int]], "one answer, both cards, never a single confirm")


func test_two_picked_enemies_ship_and_both_spawn_later() -> void:
	_basics()
	_done(LOOK, [&"look_pixel"])
	var g := await _game(ENEMIES)
	g.run_loop.goal_clock = 60.0
	for i in 900:
		await wait_physics_frames(1)
		_kill_all()
		if g.flow_asks.is_open():
			break
	assert_true(g.flow_asks.is_open(), "the enemies' ask opens")
	assert_true(g.flow_asks.fork.many)
	assert_false(g.flow_asks.answer_many([] as Array[int]), "an empty answer is refused")
	assert_true(g.flow_asks.answer_ids([&"enemy_bomber", &"enemy_tank"]))
	await wait_physics_frames(2)
	assert_eq(_ids(g.flow_asks.shipped_picks()), [&"enemy_tank", &"enemy_bomber"] as Array[StringName], "both ship, in option order")
	var picks := g.flow_asks.shipped_picks()
	CampaignDB.complete(CampaignDB.get_session(ENEMIES), picks[0], picks.slice(1))
	assert_eq(_ids(ChangeDB.get_fork(&"fork_enemy").answers()), [&"enemy_tank", &"enemy_bomber"] as Array[StringName])
	var t := CampaignDB.get_session(TRY[0])
	assert_eq(t.enemy_types(), [&"chaser", &"shooter", &"tank", &"bomber"] as Array[StringName], "every pick spawns in the tryouts")
	var w := TopdownGenre.spawn_weights_for(t)
	assert_almost_eq(float(w.get(&"tank", 0.0)), 0.15, 0.0001, "the fork's weight shared")
	assert_almost_eq(float(w.get(&"bomber", 0.0)), 0.15, 0.0001)
	assert_false(w.has(&"lancer"), "the one left out never spawns")
	var roam := CampaignDB.roam_session(CampaignDB.get_session(FINALE))
	assert_true(&"fork:fork_enemy" in roam.enemies, "and at the road's end")


func test_one_pick_reads_as_before() -> void:
	SaveGame.ship(&"enemy_lancer", &"patch")
	var t := CampaignDB.get_session(TRY[0])
	assert_eq(t.enemy_types(), [&"chaser", &"shooter", &"lancer"] as Array[StringName])
	assert_almost_eq(float(TopdownGenre.spawn_weights_for(t).get(&"lancer", 0.0)), 0.3, 0.0001)


func test_enemy_previews_show_the_enemy_asset() -> void:
	for id in [&"enemy_tank", &"enemy_bomber", &"enemy_lancer"]:
		var c := ChangeDB.get_change(id)
		var tape := ChoiceCard.tape_of(c)
		assert_not_null(tape, "%s's card has a preview" % id)
		if tape == null:
			continue
		var enemy := String(c.unlocks[0])
		assert_true(tape.kinds.has(enemy), "%s's preview shows the %s (%s)" % [id, enemy, tape.kinds])
		for other in ["tank", "bomber", "lancer", "chaser", "shooter"]:
			if other != enemy:
				assert_false(tape.kinds.has(other), "%s's preview shows no %s" % [id, other])


# --- The tryouts ------------------------------------------------------------------------------

func _to_explore(slot_first := true) -> void:
	_basics()
	_done(LOOK, [&"look_pixel"])
	_done(ENEMIES, [&"enemy_tank"])
	if slot_first:   # M64.15: the genre's slot is placed before the tryouts
		assert_eq(CampaignDB.current().id, GENRE_HUD, "M64.15: the HUD is finished before the genres")
		_done(GENRE_HUD)
	else:   # a save from M64.9 to M68: it went from the enemies straight to the tryouts
		SaveGame.set_campaign_position(CampaignDB.index_of(EXPLORE), EXPLORE)


func test_explore_first_then_the_two_left_then_the_last() -> void:
	_to_explore()
	assert_eq(CampaignDB.current().id, EXPLORE)
	var g := await _game(EXPLORE)
	assert_gt(await _until_open(g), -1, "which one do we explore first?")
	assert_eq(g.flow_asks.fork.id, &"fork_tryout")
	assert_true(g.session_runner.at_cues_done(), "only once its lines are said")
	assert_string_contains(g.flow_asks.question_of(g.flow_asks.fork), "explore first")
	assert_eq(_ids(g.flow_asks.options), [&"try_arsenal", &"try_auto", &"try_survival"] as Array[StringName])
	assert_true(g.flow_asks.answer_id(&"try_survival"))
	await wait_physics_frames(2)
	var picks := g.flow_asks.shipped_picks()
	assert_eq(_ids(picks), [&"try_survival"] as Array[StringName])
	CampaignDB.complete(CampaignDB.get_session(EXPLORE), picks[0])
	assert_eq(CampaignDB.current().id, TRY[0])
	assert_eq(CampaignDB.get_session(TRY[0]).resolve(&"path"), &"survival", "the first tryout is the one picked")
	g.queue_free()
	await wait_physics_frames(2)
	var t := await _game(TRY[0])
	assert_eq(RunState.live_path(), &"survival")
	assert_eq(HudStyle.genre_ui(), HudStyle.IN_PANEL, "the genre's UI in the panel, not asked")
	assert_false(ChangeDB.get_fork(&"fork_path").is_answered(), "a tryout picks no genre")
	t.run_loop.goal_clock = 30.0   # past the show's fallback `free` (25 s), under the time limit
	await wait_physics_frames(5)
	t.spawner.budget = t.spawner.spawned   # its set spent: the rest of the 15 played out
	for i in 2400:
		await wait_physics_frames(1)
		_kill_all()
		if t.flow_asks.is_open():
			break
	assert_true(t.flow_asks.is_open(), "the first tryout ends on an ask")
	assert_string_contains(t.flow_asks.question_of(t.flow_asks.fork), "which one next")
	assert_eq(_ids(t.flow_asks.options), [&"try_arsenal", &"try_auto"] as Array[StringName], "the remaining two")
	assert_true(t.flow_asks.answer_id(&"try_auto"))
	await wait_physics_frames(2)
	assert_eq(_ids(t.flow_asks.shipped_picks()), [&"try_auto", &"try_arsenal"] as Array[StringName], "then the last one")


func test_each_tryout_starts_fresh_with_about_15_enemies() -> void:
	_to_explore()
	for id in [&"try_arsenal", &"try_auto", &"try_survival"]:
		SaveGame.ship(id, &"patch")
	var want := [&"arsenal", &"auto", &"survival"]
	for i in TRY.size():
		SaveGame.set_campaign_position(CampaignDB.index_of(TRY[i]), TRY[i])
		var g := await _game(TRY[i])
		assert_eq(RunState.live_path(), want[i], "tryout %d tries %s" % [i + 1, want[i]])
		var sp := g.spawner as Spawner
		assert_between(sp.budget, 12 if want[i] != &"auto" else 36, 20 if want[i] != &"auto" else 44, "about 15 enemies (auto: 40)")
		assert_false(g.session_runner.free_play, "its show starts from the gift, not carried")
		g.queue_free()
		await wait_physics_frames(2)


# --- The genre and P4 -------------------------------------------------------------------------

func test_the_slot_is_placed_before_the_tryouts_and_the_kept_genre_is_just_there() -> void:
	_basics()
	_done(LOOK, [&"look_pixel"])
	_done(ENEMIES, [&"enemy_tank"])
	assert_eq(CampaignDB.current().id, GENRE_HUD)
	var slot := CampaignDB.get_session(GENRE_HUD)
	assert_eq(slot.resolve(&"path"), &"", "no genre yet: the pass places a slot")
	assert_eq(slot.asked_forks()[0], &"fork_hud_genre")
	var g := await _game(GENRE_HUD)
	assert_eq(RunState.live_path(), &"", "no genre runs while the slot is placed")
	assert_eq(HudStyle.genre_ui(), &"", "nothing placed for the player: the slot waits")
	g.queue_free()
	await wait_physics_frames(2)
	_done(GENRE_HUD)
	_done(EXPLORE, [&"try_arsenal"])
	_done(TRY[0], [&"try_auto", &"try_survival"])
	_done(TRY[1])
	assert_null(CampaignDB.hud_pass_owed(CampaignDB.get_session(TRY[2])), "the pass was played: not owed")
	_done(TRY[2], [&"path_auto"])
	assert_eq(CampaignDB.current().id, DOORS, "no second placing pass: the map comes next")
	assert_eq(CampaignDB.current().resolve(&"path"), &"auto")


func test_a_save_that_tried_the_genres_first_still_gets_p4_then_the_end() -> void:
	_to_explore(false)
	_done(EXPLORE, [&"try_arsenal"])
	_done(TRY[0], [&"try_auto", &"try_survival"])
	_done(TRY[1])
	var last := CampaignDB.current()
	assert_eq(last.id, TRY[2])
	assert_eq(last.resolve(&"path"), &"survival")
	assert_string_contains(String(last.questions.get("fork_path", "")), "which one is your game")
	_done(TRY[2], [&"path_auto"])
	assert_eq(CampaignDB.current().id, GENRE_HUD)
	var g := await _game(GENRE_HUD)
	assert_eq(RunState.live_path(), &"auto", "the genre picked")
	assert_eq(HudStyle.genre_ui(), HudStyle.IN_PANEL, "its pieces in their default place: the panel")
	assert_eq(CampaignDB.get_session(GENRE_HUD).asked_forks()[0], &"fork_hud_genre", "P4 first")
	g.queue_free()
	await wait_physics_frames(2)
	_done(GENRE_HUD)
	assert_eq(CampaignDB.current().id, DOORS, "M68: then the map, on the genre the player kept")
	assert_eq(CampaignDB.current().resolve(&"path"), &"auto")
	_done(DOORS)
	_done(BOSS)
	assert_eq(CampaignDB.current().id, FINALE)
	assert_eq(CampaignDB.genre_chapter().id, GENRE_HUD, "the road's end plays the genre the player kept")


# --- The chat ---------------------------------------------------------------------------------

func test_no_chat_upgrade_in_the_introduction() -> void:
	assert_false(CampaignDB.ships_chat(CampaignDB.get_session(S3)), "S3 ships no chat on the newcomer's road")
	_basics()
	assert_eq(CampaignDB.chat_style(), &"raw", "after S3 the terminal is still raw")
	assert_true(CampaignDB.ships_chat(CampaignDB.get_session(LOOK)), "the look's chapter ships it")
	var notes := DebriefScreen.session_notes(CampaignDB.get_session(S3))
	assert_false(DebriefScreen.CHAT_NOTE in notes, "S3's changelog lists no chat window")
	assert_true(DebriefScreen.CHAT_NOTE in DebriefScreen.session_notes(CampaignDB.get_session(LOOK)))
	_done(LOOK, [&"look_pixel"])
	assert_eq(CampaignDB.chat_style(), &"chat", "the chat once the look is in")


func test_an_older_road_keeps_s3s_chat() -> void:
	SaveGame.set_campaign_position(CampaignDB.index_of(GENRE), GENRE)   # an M64.8 save standing at G1
	for id in BASICS:
		(SaveGame.campaign().done as Array).append(String(id))
	assert_eq(CampaignDB.road_first(), &"", "the gameplay road, as it started")
	assert_true(CampaignDB.ships_chat(CampaignDB.get_session(S3)))
	assert_eq(CampaignDB.chat_style(), &"chat")


# --- Older saves ------------------------------------------------------------------------------

func test_an_m64_8_save_mid_flow_continues_in_its_order() -> void:
	_basics()
	SaveGame.set_campaign_position(CampaignDB.index_of(GENRE), GENRE)   # where M64.8 put S3's next
	assert_eq(CampaignDB.current().id, GENRE, "it stands where it stood")
	_done(GENRE, [&"path_arsenal"])
	assert_eq(CampaignDB.current().id, ENEMIES)
	_done(ENEMIES, [&"enemy_tank"])
	assert_eq(_ids(ChangeDB.get_fork(&"fork_enemy").answers()), [&"enemy_tank"] as Array[StringName], "one pick still loads")
	assert_eq(CampaignDB.current().id, LOOK_LATE, "the gameplay road's look")
	_done(LOOK_LATE, [&"look_pixel"])
	assert_eq(CampaignDB.current().id, SHOW, "then its show, not the tryouts")
	_done(SHOW)
	assert_eq(CampaignDB.current().id, FINALE)


func test_a_newcomer_save_mid_tryouts_loads_and_continues() -> void:
	var path := "user://m64_9_test/save.json"
	SaveGame.go_live(path)
	_to_explore()
	_done(EXPLORE, [&"try_auto"])
	_done(TRY[0], [&"try_arsenal", &"try_survival"])
	SaveGame.write()
	SaveGame.go_inert()
	assert_eq(CampaignDB.current().id, &"s1_00_nothing", "an empty save in between")
	SaveGame.go_live(path)
	assert_eq(CampaignDB.current().id, TRY[1], "back at the second tryout")
	assert_eq(CampaignDB.get_session(TRY[1]).resolve(&"path"), &"arsenal")
	assert_eq(CampaignDB.get_session(TRY[2]).resolve(&"path"), &"survival")
	SaveGame.go_inert()
	DirAccess.remove_absolute(path)


# --- M64.11 (owner 2026-12-01): the road's end keeps the chosen genre's mechanics --------------

func _to_the_end(path: StringName) -> void:
	_to_explore()
	_done(EXPLORE, [&"try_arsenal"])
	_done(TRY[0], [&"try_auto", &"try_survival"])
	_done(TRY[1])
	_done(TRY[2], [StringName("path_%s" % path)])
	_done(DOORS)
	_done(BOSS)
	assert_eq(CampaignDB.current().id, FINALE, "at the road's end")


func _roam_has(path: StringName) -> void:
	_to_the_end(path)
	var roam := CampaignDB.roam_session(CampaignDB.get_session(FINALE))
	assert_eq(CampaignDB.genre_played().resolve(&"path"), path, "the tryout that played %s" % path)
	assert_eq(roam.resolve(&"path"), path)
	RunState.session = roam
	for p in PathDB.ids():
		for b in PathDB.get_def(p).basics:
			if p == path:
				assert_true(Unlocks.has_basic(b), "%s's roam has %s" % [path, b])
			else:
				assert_false(Unlocks.has_basic(b), "no %s piece (%s) on %s" % [p, b, path])
	assert_true(&"fork:fork_enemy" in roam.enemies, "the picked enemies")
	assert_true(roam.spawn_weights.has("fork:fork_enemy"), "at the tryout's weight")
	assert_false(&"cards" in CampaignDB.get_session(FINALE).basics, "the finale's data is untouched")
	RunState.session = null


func test_the_road_end_roam_keeps_arcade_packs_and_the_draw_shot() -> void:
	_roam_has(&"arsenal")


func test_the_road_end_roam_keeps_auto_gems_and_levels() -> void:
	_roam_has(&"auto")


func test_the_road_end_roam_keeps_survival_crates_and_the_hot_reload() -> void:
	_roam_has(&"survival")
