extends GutTest
## M65a (PLAN 0.13, the finale's boss): THE COUNT's shooter half. The chapter sits after the doors on
## the newcomer's road; the room's one door is the boss door; the kill plate becomes the boss (its
## number counts up from the player's kills to its HP); P1 ends at 70% (it never dies), the second
## morph eats the genre's piece and closes the frame; P2 ends in the defeat that isn't, and the
## session ends won. Checkpoints per phase (SaveGame.boss, an additive key) and help from the second
## death. Each path changes its HP and its P2 attack. Every look has the skull's colours.

const BOSS := &"s1_boss"
const TEST_LOG := "user://m65_test/t.jsonl"
const PATHS: Array[StringName] = [&"arsenal", &"auto", &"survival"]


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	SaveGame.go_inert()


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
	RunState.invincible = false
	RunState.reset(0)
	RunState.world = null


func _game(path: StringName, phase := "", deaths := 0, help := 0) -> Main:
	SaveGame.go_inert()
	assert_true(CampaignDB.answer_fork(&"fork_path", StringName("path_%s" % path)))
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(BOSS))
	if phase != "":
		SaveGame.set_boss(phase, deaths, help)
	Main.next_seed = 7
	var g: Main = load("res://main.tscn").instantiate()
	add_child_autofree(g)
	await wait_physics_frames(2)
	RunState.invincible = true
	return g


func _fight(g: Main) -> CountFight:
	return (g.genre as TopdownGenre).count_fight


func _until(g: Main, phase: StringName, frames := 1500) -> bool:
	var fight := _fight(g)
	for f in frames:
		if fight.phase == phase:
			return true
		await wait_physics_frames(1)
	return false


func _hit(boss: CountBoss, amount: float) -> void:
	boss.health.take(DamageInfo.make(amount, &"test", &"player", boss.global_position, &"test"))


func test_the_boss_chapter_follows_the_doors_on_the_road() -> void:
	assert_eq(CampaignDB.index_of(BOSS), CampaignDB.index_of(&"s1_doors") + 1, "the boss door is at the road's end")
	var s := CampaignDB.session(CampaignDB.index_of(BOSS))
	assert_eq(s.boss, CountFight.ID)
	assert_eq(s.goal, SessionDef.BOSS, "never ends on the clock")
	assert_eq(s.road, &"newcomer")


func test_no_boss_without_its_session() -> void:
	SaveGame.go_inert()
	assert_true(CampaignDB.answer_fork(&"fork_path", &"path_arsenal"))
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(&"s1_doors"))
	var g: Main = load("res://main.tscn").instantiate()
	add_child_autofree(g)
	await wait_physics_frames(2)
	assert_null((g.genre as TopdownGenre).count_fight, "nothing exists by default")
	assert_false(CountShow.live)


func test_the_door_then_the_plate_becomes_the_boss() -> void:
	var g := await _game(&"arsenal")
	var fight := _fight(g)
	assert_eq(fight.phase, CountFight.DOOR)
	assert_null(fight.boss, "an empty room")
	assert_true(fight.plate_shown(), "the kill plate still has its count")
	assert_eq(fight.kills_from, CountFight.KILLS_DEFAULT, "a save that counted no kills")
	await wait_physics_frames(90)
	var doors := get_tree().get_nodes_in_group(ExitGate.GROUP)
	assert_eq(doors.size(), 1, "one door: the boss door")
	assert_true(fight.skip(), "the door is taken")
	assert_eq(fight.phase, CountFight.INTRO)
	assert_true(await _until(g, CountFight.MORPH1))
	assert_not_null(fight.boss)
	assert_false(fight.boss.is_in_group(&"enemy"), "nothing aims at it while it forms")
	var before := fight.boss.hp()
	_hit(fight.boss, 50.0)
	assert_eq(fight.boss.hp(), before, "no hit lands during the morph")
	assert_true(fight.plate_rattles())
	await wait_physics_frames(130)
	assert_false(fight.plate_shown(), "the count left its corner")
	assert_between(fight.number(), fight.kills_from, int(fight.hp_max), "the number counts up to its HP")
	assert_true(await _until(g, CountFight.P1))
	await wait_physics_frames(3)
	assert_true(fight.boss.active)
	assert_true(fight.boss.is_in_group(&"enemy"), "every weapon and the bot find it")
	assert_eq(fight.number(), int(fight.hp_max))
	assert_eq(String(SaveGame.boss().phase), "p1", "P1 is a checkpoint")


func test_p1_stops_at_70_and_the_second_morph_eats_and_squeezes() -> void:
	var g := await _game(&"auto", "p1")
	var fight := _fight(g)
	assert_true(fight.resumed, "a checkpoint start: no door, no morph")
	await wait_physics_frames(110)
	var boss := fight.boss
	assert_true(boss.active)
	_hit(boss, 10.0)
	assert_almost_eq(boss.hp(), fight.hp_max - 10.0, 0.01)
	boss.open_left = 1.0
	_hit(boss, 10.0)
	assert_almost_eq(boss.hp(), fight.hp_max - 40.0, 0.01, "open: a hit counts three times")
	boss.open_left = 0.0
	_hit(boss, 100000.0)
	assert_almost_eq(boss.hp_ratio(), CountFight.P2_AT, 0.001, "it never dies in P1: it stops at 70%")
	assert_eq(fight.phase, CountFight.MORPH2)
	assert_true(fight.squeezed, "the frame closes in")
	assert_false(fight.eaten)
	_hit(boss, 50.0)
	assert_almost_eq(boss.hp_ratio(), CountFight.P2_AT, 0.001, "no hit lands during the second morph")
	assert_true(await _until(g, CountFight.P2))
	assert_true(fight.eaten, "the genre's piece is in its mouth")
	assert_eq(String(SaveGame.boss().phase), "p2")
	await wait_physics_frames(3)
	assert_true(CountBoss.PATH in boss.attacks, "P2 adds the path attack")
	assert_eq(boss.radius, CountBoss.R_BIG)


func test_p2_ends_in_the_defeat_that_is_not_and_the_session_is_won() -> void:
	var g := await _game(&"survival", "p2")
	var fight := _fight(g)
	assert_true(fight.squeezed and fight.eaten, "P2 resumes with the frame where it was")
	assert_almost_eq(fight.boss.hp_ratio(), CountFight.P2_AT, 0.001)
	await wait_physics_frames(110)
	_hit(fight.boss, 100000.0)
	assert_eq(fight.phase, CountFight.DEFEAT)
	assert_false(fight.boss.is_in_group(&"enemy"), "nothing aims at it any more")
	assert_eq(String(SaveGame.boss().phase), "turns", "the fake death is a checkpoint")
	assert_true(fight.skippable)
	assert_eq(fight.defeat_step(), 1)
	assert_true(fight.skip())
	await wait_physics_frames(3)
	assert_true(fight.walls_gone, "the walls are the first thing taken")
	assert_eq(fight.defeat_step(), 12, "one word is left")
	assert_true(await _until(g, CountFight.TURNS, 200), "M65b: the turns start, the session goes on")
	assert_false(g.run_loop.is_over())


func test_the_turns_are_won_and_v1_ships() -> void:
	var g := await _game(&"arsenal", "turns")
	var fight := _fight(g)
	assert_true(await _until(g, CountFight.TURNS, 300), "the shooter half is never fought again")
	var b := fight.battle
	assert_eq(b.pieces(), 1, "turn 1: one word")
	assert_eq(fight.forehead(), "??", "no numbers yet")
	assert_eq(g.player.process_mode, Node.PROCESS_MODE_DISABLED, "real time is gone")
	assert_true(fight.pick_turn(0))
	await wait_physics_frames(240)
	assert_true(b.has.has(&"bars"), "the AI adds the numbers")
	assert_eq(fight.forehead(), str(b.b_hp))
	assert_eq(int(SaveGame.boss().pieces), 2, "the pieces are on the save")
	assert_eq(fight.rc_version(), "v1.0.0-rc.t2")
	for i in 40:   # play it out with the turn bot's picks
		for f in 600:
			if b.over() or (b.state == TurnBattle.PICK and (b.all_in() or b.turn < b.pieces())):
				break
			await wait_physics_frames(1)
		if b.over():
			break
		fight.pick_turn(b.bot_pick())
		await wait_physics_frames(2)
	assert_eq(b.state, TurnBattle.WIN)
	assert_true(fight.won)
	assert_eq(fight.rc_version(), "v1.0.0")
	assert_true(await _until(g, CountFight.DONE, 400))
	assert_true(g.run_loop.is_over())
	assert_eq(g.run_loop.end_reason, &"boss")
	assert_eq(CampaignDB.version_after(CampaignDB.session(CampaignDB.index_of(BOSS))).label(), "v1.0.0", "v1.0 ships")


func test_a_turn_death_keeps_every_piece_and_help_is_15_hp() -> void:
	var g := await _game(&"auto", "turns")
	SaveGame.set_boss_turns(5, true, 0)
	SaveGame.set_boss("turns", 2, 0)
	g.queue_free()
	await wait_physics_frames(3)
	Main.clear_start()
	CampaignDB.active = true
	Main.next_seed = 7
	g = load("res://main.tscn").instantiate()
	add_child_autofree(g)
	await wait_physics_frames(2)
	var fight := _fight(g)
	assert_true(await _until(g, CountFight.TURNS, 300))
	var b := fight.battle
	assert_true(b.all_in() and b.last, "every piece kept, from its last form")
	assert_true(fight.asking, "two deaths: the offer")
	fight.answer_help(1)
	await wait_physics_frames(3)
	assert_eq(b.p_max, 40 + TurnBattle.HELP_HP, "+15 max HP")
	assert_eq(int(SaveGame.boss().thp), 1)
	b.p_hp = 1
	b.li = 0
	assert_true(fight.pick_turn(0))
	await wait_physics_frames(150)
	assert_eq(b.state, TurnBattle.LOSE)
	assert_eq(int(SaveGame.boss().deaths), 1, "the death is on the save")


func test_a_death_counts_and_help_is_offered_from_the_second() -> void:
	var g := await _game(&"arsenal", "p1", 1)
	var fight := _fight(g)
	assert_false(fight.asking, "one death: no offer yet")
	await wait_physics_frames(110)
	EventBus.player_died.emit()
	assert_eq(int(SaveGame.boss().deaths), 2, "the death is on the save")
	g.queue_free()
	await wait_physics_frames(3)
	g = await _game(&"arsenal", "p1", 2)
	fight = _fight(g)
	assert_true(fight.asking, "two deaths in the phase: go again, or with help")
	var hp := Component.find(g.player, Health) as Health
	var hearts := hp.base_max_hp
	await wait_physics_frames(120)
	assert_false(fight.boss.active, "nothing attacks while the offer is open")
	fight.answer_help(1)
	await wait_physics_frames(3)
	assert_false(fight.asking)
	assert_eq(fight.help, 1)
	assert_eq(hp.base_max_hp, hearts + CountFight.HELP_HEARTS, "+2 hearts")
	assert_eq(int(SaveGame.boss().help), 1)
	assert_eq(int(SaveGame.boss().deaths), 0)


func test_help_two_trims_its_number_and_three_holds_the_frame() -> void:
	var g := await _game(&"arsenal", "p1", 0, 3)
	var fight := _fight(g)
	assert_eq(fight.hp_max, roundf(Tuning.count_hp * RunState.path_def().boss_hp_mult * CountFight.HELP_HP))
	await wait_physics_frames(110)
	_hit(fight.boss, 100000.0)
	assert_eq(fight.phase, CountFight.MORPH2)
	assert_false(fight.squeezed, "the frame is held open")


func test_each_path_has_its_own_number_and_speed() -> void:
	var seen := {}
	for p in PATHS:
		var g := await _game(p, "p1")
		var fight := _fight(g)
		assert_eq(fight.hp_max, roundf(Tuning.count_hp * RunState.path_def().boss_hp_mult), "%s: HP" % p)
		assert_eq(fight.boss.path, p)
		assert_eq(fight.boss.speed_mult, float(CountFight.PATH_MULT[p][0]))
		assert_eq(fight.boss.tele_mult, float(CountFight.PATH_MULT[p][1]))
		seen[fight.hp_max] = true
		g.queue_free()
		await wait_physics_frames(3)
		Main.clear_start()
	assert_eq(seen.size(), 3, "three different numbers")


func test_the_checkpoint_is_an_additive_save_key() -> void:
	SaveGame.go_inert()
	assert_eq(SaveGame.boss(), {"phase": "", "deaths": 0, "help": 0, "pieces": 0, "last": false, "thp": 0}, "an old save has none")
	SaveGame.set_boss("p2", 3, 2)
	assert_eq(SaveGame.boss(), {"phase": "p2", "deaths": 3, "help": 2, "pieces": 0, "last": false, "thp": 0})
	SaveGame.set_boss_turns(4, true, 9)
	SaveGame.set_boss("nonsense", -4, 99)
	assert_eq(SaveGame.boss(), {"phase": "", "deaths": 0, "help": 3, "pieces": 4, "last": true, "thp": 3}, "sanitized; the turns' keys kept")
	SaveGame.add_campaign_kills(12)
	SaveGame.add_campaign_kills(5)
	assert_eq(SaveGame.campaign_kills(), 17)


func test_every_look_has_the_skull() -> void:
	var roles: Array = (CountArt.COLORS[CountArt.OFF] as Dictionary).keys()
	for lk: StringName in [CountArt.PIXEL, CountArt.MINIMAL, CountArt.SPLAT]:
		assert_eq((CountArt.COLORS[lk] as Dictionary).keys(), roles, "%s has every role" % lk)
	assert_eq(CountArt.look_of(&"nonsense"), CountArt.OFF)
