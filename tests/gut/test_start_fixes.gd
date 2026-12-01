extends GutTest
## M64.8 (PLAN v10.4 0.15.3, owner decisions 2026-11-30): the start's last fixes.
## 1. No road question: S3 asks nothing; every new save takes the gameplay order (genre, enemies,
##    the look chapter, the show); an older save that answered fork_road keeps its road.
## 2. Packs merge only to GOLD in the campaign; platinum only under WorldRules.pack_platinum (a
##    future roguelike augment), off by default.
## 3. The look's bug is seen: its enemies come in near the player as specimens before "that's you"
##    and stay, unhurt, until the flip's line is said; then they are released.
## 4. No dead air before the show's gift: the start's HUD asks no longer wind the script clock back.
## 5. Auto's gift level-up is a full 3-card offer.
## 6. Arcade's "packs, still closed" nudge needs a pack held unopened Tuning.pack_nudge_held_s.
## 7. The dash lesson waits for P3's life and kills to be placed (PIECES_MAX at most).

const S3 := &"s1_03_shooting"
const LOOK1 := &"s1_look"
const LOOK_LATE := &"s1_look_late"
const GENRE := &"s1_genre"
const ENEMIES := &"s1_enemies"
const SHOW := &"s1_genre_show"
const TEST_LOG := "user://m64_8_test/t.jsonl"
const KEYS := ["hud_layout", "hud_at_hp", "hud_at_count", "hud_at_dash", "hud_at_ammo", "hud_genre_ui", "hud_panel_look"]
const T := 48.0
const OPEN := Vector2(34, 20)

var _was: ArtSkin
var game: Main


func before_each() -> void:
	_was = Skins.current
	Telemetry.log_path = TEST_LOG
	SaveGame.go_inert()
	for key in KEYS:
		Settings.set_value(key, 0)


func after_each() -> void:
	await wait_physics_frames(2)
	Main.carried_lines.clear()
	Main.clear_start()
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	if FileAccess.file_exists(TEST_LOG):
		DirAccess.remove_absolute(TEST_LOG)
	RunState.clear_pauses()
	RunState.session = null
	CampaignDB.active = false
	CampaignDB.jumped = false
	SaveGame.go_inert()
	for key in KEYS:
		Settings.set_value(key, 0)
	RunState.invincible = false
	Main.next_seed = -1
	RunState.reset(0)
	RunState.world = null
	HumanInput.hud_drag = false
	Skins.use(_was)
	HudStyle.apply_session(&"")


func _quiet() -> void:
	for e in get_errors():
		if e.contains_text("Camera2D overridden to physics process mode"):
			e.handled = true


func _game(id: StringName, run_seed := 7) -> Main:
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(id))
	Main.next_seed = run_seed
	game = load("res://main.tscn").instantiate()
	add_child_autofree(game)
	if game.stage_card != null:
		game.stage_card.skip()
	await wait_physics_frames(2)
	return game


# --- 1. No road question ---------------------------------------------------------------------

func test_the_road_question_is_asked_nowhere_and_the_gameplay_order_plays() -> void:
	for s in CampaignDB.campaign.sessions:
		if s != null:
			assert_false(&"fork_road" in s.asked_forks(), "%s asks no road" % s.id)
	assert_eq(CampaignDB.get_session(S3).fork, &"", "S3 ends on its kills, no X1")
	# M64.9 (PLAN v10.5 0.15.4, wins over 0.15.3 item 1): a new save takes the newcomer's road: the
	# look right after B6; G1 and the gameplay road's look are passed by.
	assert_eq(CampaignDB.road_first(), SessionDef.NEWCOMER, "a new save is the newcomer's")
	assert_eq(CampaignDB.next_after(CampaignDB.get_session(S3)).id, LOOK1, "the look right after B6")
	assert_false(CampaignDB.on_road(CampaignDB.get_session(LOOK_LATE)), "the gameplay road's look is passed by")
	assert_false(CampaignDB.on_road(CampaignDB.get_session(GENRE)), "and G1")
	assert_true(CampaignDB.on_road(CampaignDB.get_session(LOOK1)), "the look on the newcomer's road")


func test_an_older_save_that_picked_assets_keeps_its_road() -> void:
	assert_true(CampaignDB.answer_fork(&"fork_road", &"road_assets"))
	assert_eq(CampaignDB.road_first(), &"assets")
	assert_eq(CampaignDB.next_after(CampaignDB.get_session(S3)).id, LOOK1, "its look first, as it chose")
	assert_false(CampaignDB.on_road(CampaignDB.get_session(LOOK_LATE)))


func test_no_line_reacts_to_a_road_choice_on_the_new_road() -> void:
	var lines: Array[String] = []
	for id in [S3, GENRE, ENEMIES, LOOK_LATE, SHOW]:
		var s := CampaignDB.get_session(id)
		lines.append_array(Array(s.intro))
		lines.append_array(Array(s.cues))
		lines.append_array(Array(s.debrief))
		lines.append_array(Array(s.after_pick))
	for l in lines:
		for stale in ["how it plays", "plays first", "looks first", "squares can wait"]:
			assert_false(l.contains(stale), "'%s' refers to the road question" % l)


# --- 2. Gold is the top tier --------------------------------------------------------------------

func _arena(run_seed := -1) -> PathRunner:
	if run_seed >= 0:
		Main.next_seed = run_seed
	game = load("res://main.tscn").instantiate()
	add_child_autofree(game)
	game.spawner.enabled = false
	game.director.enabled = false
	await wait_physics_frames(2)
	for e in get_tree().get_nodes_in_group(&"enemy"):
		e.queue_free()
	await wait_physics_frames(1)
	game.player.set_input(preload("res://tests/gut/fixtures.gd").ScriptedInput.new())
	await wait_physics_frames(1)
	game.player.global_position = OPEN * T
	RunState.invincible = true
	assert_true(game.debug.switch_path(&"arsenal"))
	await wait_physics_frames(1)
	return game.path_runner


func _packs(r: PathRunner, n: int) -> void:
	for i in PathDB.get_def(&"arsenal").pack_every * n:
		r._on_enemy_killed(null, DamageInfo.make(1.0, &"projectile", &"player"))


func test_gold_is_the_top_tier_unless_the_rule_turns_platinum_on() -> void:
	var r := await _arena()
	assert_false(RunState.rules.pack_platinum, "off by default: no augment")
	_packs(r, 9)
	assert_eq(Array(r.tiers), [0, 3, 0], "three gold stay three gold")
	assert_eq(r.plats_made, 0)
	var chips := BoosterPack.stack_chips(r.tiers)
	assert_eq(chips.size(), 1)
	assert_eq(int(chips[0].tier), BoosterPack.GOLD)
	assert_eq(int(chips[0].dots), -1, "no dots toward platinum: gold is the top")
	assert_false(r.said.any(func(l: String) -> bool: return l.contains("platinum")), "no platinum line")
	# The roguelike augment's rule: the next gold melts the three into platinum, as M64.7 built it.
	RunState.rules.pack_platinum = true
	assert_eq(int(BoosterPack.stack_chips(r.tiers)[0].dots), 3, "with the rule, gold shows its dots")
	_packs(r, 3)
	assert_eq(Array(r.tiers), [0, 1, 1], "with the rule: three gold melt into one platinum")
	assert_eq(r.plats_made, 1)


# --- 3. The look's bug, seen -------------------------------------------------------------------

func _cue_at(s: SessionDef, needle: String) -> float:
	for src in s.land:
		if src.contains(needle):
			return Cue.parse(src).value
	return -1.0


func test_the_look_bug_enemies_come_before_its_lines_and_stay_until_the_flip_is_said() -> void:
	for id in [LOOK1, LOOK_LATE]:
		var s := CampaignDB.get_session(id)
		assert_eq(s.problems(), [] as Array[String], id)
		var spawn := _cue_at(s, "spawn chaser 3 near specimen")
		var swap := _cue_at(s, "skin bug swap")
		var you := _cue_at(s, "that's you")
		var flip_line := _cue_at(s, "upside down")
		var release := -1.0
		for src in s.land:
			var c := Cue.parse(src)
			if c.action == &"release" and c.value > 6.0:
				release = c.value
		assert_gt(spawn, 0.0, "%s: the bug's enemies are specimens, near the player" % id)
		assert_lt(spawn, swap, "%s: they are on screen before the swap" % id)
		assert_lt(swap, you, "%s: the swap shows before 'that's you'" % id)
		assert_gt(release, flip_line, "%s: released only after the flip's line" % id)


func test_near_specimens_stand_in_view_and_take_no_damage() -> void:
	var c := Cue.parse("at 11.5: spawn chaser 3 near specimen")
	assert_eq(c.problem, "")
	assert_true(c.near and c.specimen)
	assert_ne(Cue.parse("at 1: spawn chaser 3 specimen near").problem, "", "one order only")
	await _arena()
	var before := get_tree().get_nodes_in_group(&"specimen").size()
	assert_true(game.genre.spawn_near(&"chaser", 3, true))
	await wait_physics_frames(2)
	var specs := get_tree().get_nodes_in_group(&"specimen")
	assert_eq(specs.size() - before, 3, "three specimens")
	for e in specs:
		assert_lt((e as Node2D).global_position.distance_to(game.player.global_position), 9.0 * T, "near the player")
		var hl := Component.find(e, Health) as Health
		var hp := hl.hp()
		hl.take(DamageInfo.make(5.0, &"projectile", &"player"))
		assert_eq(hl.hp(), hp, "a specimen takes nothing")
	game.genre.release_specimens()
	assert_eq(get_tree().get_nodes_in_group(&"specimen").size(), 0, "released: they fight")


# --- 4 + 5. The show's gift: on time, and Auto's offer is three cards ---------------------------

func test_the_gift_comes_right_after_the_hud_check_and_auto_offers_three_cards() -> void:
	assert_true(CampaignDB.answer_fork(&"fork_path", &"path_auto"))
	assert_true(CampaignDB.answer_fork(&"fork_look", &"look_pixel"))
	var g := await _game(SHOW, 11)
	RunState.invincible = true
	var sr := g.session_runner
	var gift := "kills drop gems. a full bar is a level. here, one on me."
	var answered_at := -1
	var said_at := -1
	for f in 2400:
		if g.flow_asks.is_open() and g.flow_asks.open_ticks > 30:
			if g.flow_asks.fork.id == HudBeats.CHECK:
				answered_at = f
			g.flow_asks.answer(0)
		if said_at < 0 and sr.said.has(gift):
			said_at = f
		if g.pick_panel.is_open():
			break
		await wait_physics_frames(1)
	assert_gt(answered_at, 0, "the last ask was answered")
	assert_gt(said_at, answered_at)
	assert_lt(said_at - answered_at, 60 * 3, "the gift within 3 s of IT'S PERFECT (was 14 s)")
	assert_true(g.pick_panel.is_open(), "the gift's level-up opens")
	assert_eq(g.pick_panel.offer.cards.size(), 3, "a full offer: three cards")
	var ids: Array = g.pick_panel.offer.cards.map(func(c: Dictionary) -> StringName: return c.id)
	assert_true(ids.any(func(i: StringName) -> bool: return i != &"pistol"), "new weapons or passives too")


func test_a_tool_host_ticks_and_the_start_asks_leave_the_script_clock_alone() -> void:
	assert_true(CampaignDB.answer_fork(&"fork_path", &"path_arsenal"))
	assert_true(CampaignDB.answer_fork(&"fork_look", &"look_pixel"))
	var g := await _game(SHOW, 3)
	var sr := g.session_runner
	for f in 900:
		if not g.flow_asks.pre and g.flow_asks.state != FlowAsks.WAIT:
			break
		if g.flow_asks.is_open() and g.flow_asks.open_ticks > 30:
			g.flow_asks.answer(0)
		await wait_physics_frames(1)
	assert_false(g.flow_asks.pre, "the start's asks are over")
	assert_almost_eq(sr.script_clock(), g.genre.session_clock(), 0.05,
			"their speech held no script time: the clock never ran under them")


# --- 6. The nudge for packs never opened ---------------------------------------------------------

func test_the_unopened_nudge_needs_a_pack_held_a_real_while() -> void:
	var c := Cue.parse("unopened 6: say a.")
	assert_eq(Tuning.pack_nudge_held_s, 10.0)
	assert_false(c.due({"stack": 1, "left": 5, "stack_held": 2.6}), "a pack just earned: no nudge")
	assert_false(c.due({"stack": 1, "left": 9, "stack_held": 30.0}), "not near the end yet")
	assert_true(c.due({"stack": 1, "left": 5, "stack_held": 10.0}), "held 10 s near the end")
	var r := await _arena()
	_packs(r, 1)
	await wait_physics_frames(60)
	assert_almost_eq(r.stack_held_s, 1.0, 0.05, "the stack's wait counts in game seconds")
	r.tiers = PackedInt32Array([0, 0, 0])
	r._want = 0
	await wait_physics_frames(2)
	assert_eq(r.stack_held_s, 0.0, "an empty stack starts it over")


# --- 7. The dash lesson waits for the pieces ------------------------------------------------------

func _hosted(id: StringName) -> Array:
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(id))
	Main.next_seed = 7
	var g: Main = load("res://main.tscn").instantiate()
	var h := GameHost.host_for_tools(g)
	add_child_autofree(h)
	await wait_physics_frames(2)
	RunState.invincible = true
	h.skip_handoff()
	h.relayout(Vector2(1600, 900))
	return [g, h]


func _until_open(g: Main, frames := 900) -> bool:
	for f in frames:
		if g.flow_asks.is_open():
			return true
		await wait_physics_frames(1)
	return false


func _land_out(g: Main) -> void:
	await wait_physics_frames(2)
	g.run_loop.goal_clock += 60.0
	for i in 40:
		await wait_physics_frames(2)
		g.genre.release_specimens()
		for e in get_tree().get_nodes_in_group(&"enemy"):
			if is_instance_valid(e) and not e.is_queued_for_deletion():
				var hl := Component.find(e, Health) as Health
				if hl != null:
					hl.kill(DamageInfo.make(999.0, &"projectile", &"player"))
		if not g.look_beats.busy() and RunLoop.enemies_left() == 0:
			break
	await wait_physics_frames(2)


func _said(g: Main) -> Array:
	var out: Array = g.session_runner.said.duplicate()
	for l in g.session_runner.queued_lines():
		out.append(l.text)
	return out


func test_the_dash_lesson_waits_for_the_life_and_the_kills_to_be_placed() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	SaveGame.set_setting("reduce_flashing", true)
	var gh := await _hosted(LOOK_LATE)
	var g: Main = gh[0]
	var h: GameHost = gh[1]
	assert_true(await _until_open(g))
	assert_true(g.flow_asks.answer_id(&"look_pixel"))
	await wait_physics_frames(1)
	_quiet()
	var setup: HudSetup = (h.rail as CabinetFrame).setup
	setup.force = true
	await _land_out(g)
	_quiet()
	assert_true(await _until_open(g))
	assert_true(g.flow_asks.answer_id(&"like_yes"))
	assert_true(await _until_open(g))
	for f in 600:
		if setup.step == HudSetup.LAYOUT:
			break
		await wait_process_frames(1)
	setup.pick_layout(0)
	for f in 900:
		if g.flow_asks.is_open() and g.flow_asks.fork.id == HudBeats.PLAYER:
			break
		await wait_physics_frames(1)
	assert_true(g.flow_asks.is_open() and g.flow_asks.fork.id == HudBeats.PLAYER, "P3 is open")
	for f in 120:
		if setup.tray.size() == 2:
			break
		await wait_process_frames(1)
	assert_eq(setup.tray, [&"hp", &"count"] as Array[StringName], "the life and the kills in the tray")
	assert_true(g.dash_lesson.pieces_ready.is_valid(), "the cabinet tells the lesson about its pieces")
	await wait_physics_frames(DashLesson.LINE_AT + 60)
	assert_false(_said(g).has(DashLesson.L_FORGOT), "nothing placed yet: no dash talk over the dragging")
	assert_false(setup.player_pieces_placed())
	setup.pick_up(&"hp", setup.tray_slots()[&"hp"])
	assert_true(setup.drop_at(HudStyle.PLATE_TR))
	await wait_physics_frames(DashLesson.PIECES_GAP + 10)
	assert_false(_said(g).has(DashLesson.L_FORGOT), "the kills still wait")
	setup.pick_up(&"count", setup.tray_slots()[&"count"])
	assert_true(setup.drop_at(HudStyle.ON_PLAYER))
	await wait_process_frames(2)
	assert_true(setup.player_pieces_placed())
	await wait_physics_frames(DashLesson.PIECES_GAP + 10)
	assert_true(_said(g).has(DashLesson.L_FORGOT), "both placed: the dash lesson starts")
	SaveGame.set_setting("reduce_flashing", false)


func test_the_dash_lesson_does_not_stall_when_nothing_is_placed() -> void:
	var lesson := DashLesson.new()
	add_child_autofree(lesson)
	lesson.pieces_ready = func() -> bool: return false
	lesson.set_physics_process(false)
	lesson._start(false)
	var said_at := -1
	for t in DashLesson.PIECES_MAX + DashLesson.PIECES_GAP + 5:
		lesson._physics_process(0.0)
		if said_at < 0 and lesson._said_at >= 0:
			said_at = lesson._t
	assert_eq(said_at, DashLesson.PIECES_MAX + DashLesson.PIECES_GAP, "the timeout starts it anyway")
	var plain := DashLesson.new()
	add_child_autofree(plain)
	plain.set_physics_process(false)
	plain._start(false)
	for t in DashLesson.LINE_AT:
		plain._physics_process(0.0)
	assert_eq(plain._said_at, DashLesson.LINE_AT, "no cabinet (tools): the line at LINE_AT, as before")
