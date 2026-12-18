extends GutTest
## M85 (PLAN 0.18, the friends playtest): the stage restructure. The run starts at the KEY STAGE
## (stage 0, shown as STAGE 1): three rooms, two epics, each dropping a stage key, the armory door
## shut until both are held, no boss. The old stages keep their numbers 1-3 and show one more. From
## stage 1 (shown as STAGE 2) on, the mascot's offer can be an UPGRADE chip dropped on a module.
## Normal's extra enemies are spread over the room (x2, owner 2026-12-06), Easy unchanged.
## The card run opens neither the save nor the log; the log is redirected anyway.

const TEST_LOG := "user://m85_check/runs.jsonl"

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.difficulty = Difficulty.EASY
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	CardGame.next_difficulty = -1


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	RunState.invincible = false
	RunState.clear_pauses()
	RunState.difficulty = Difficulty.EASY
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	CardGame.next_difficulty = -1
	Telemetry.log_path = Telemetry.DEFAULT_PATH


func _boot(seed_n := 7, stage_n := 0) -> void:
	CardGame.next_seed = seed_n
	CardGame.next_stage_no = stage_n
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func _settle() -> void:
	game.tower.time_shift += 5000
	await wait_process_frames(3)
	await wait_physics_frames(2)


func _foes() -> Array[Node]:
	var out: Array[Node] = []
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not e.is_queued_for_deletion():
			out.append(e)
	return out


func _kill_all() -> void:
	for round_n in 3:
		for e in _foes():
			var h := Component.find(e, Health) as Health
			if h != null and not h.dead:
				h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))
		await wait_physics_frames(4)
	for p in get_tree().get_nodes_in_group(&"enemy_projectile"):
		p.queue_free()
	await wait_physics_frames(1)


func _stage_keys() -> Array[Node]:
	var out: Array[Node] = []
	for p in get_tree().get_nodes_in_group(&"pickup"):
		if not p.is_queued_for_deletion() and StringName(p.get(&"weapon_id")) == CardGame.STAGE_KEY:
			out.append(p)
	return out


# --- the KEY STAGE -------------------------------------------------------------------------------

func test_the_key_stage_is_six_rooms_two_epics_and_no_boss() -> void:
	for seed_n in [1, 7, 42, 999]:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_n
		var s := StageGen.generate(rng, -1, 0)
		assert_eq(s.stage_no, 0)
		assert_eq(s.keys_needed, Tuning.card_key_stage_keys)
		assert_eq(Tuning.card_key_stage_keys, 2, "the armory door wants two keys")
		assert_eq(s.rooms.size(), 6, "M88: start + three classic rooms + two epic rooms")
		assert_true(s.connected())
		assert_eq(s.boss, -1, "no boss")
		assert_eq(s.fountain, -1)
		assert_eq(s.rooms[s.start].kind, StageRoom.START)
		assert_eq(s.rooms[s.start].exit_side, StageGen.KEY_EXIT, "the armory door is in the start room")
		var epics := 0
		for r in s.rooms:
			if r.kind == StageRoom.ELITE:
				epics += 1
				assert_eq(String(r.spawns[0][0]), StageRoom.ELITE, "an epic stands in its room")
				var elites := 0
				for sp: Array in r.spawns:
					if String(sp[0]) == StageRoom.ELITE:
						elites += 1
				assert_eq(elites, 1)
		assert_eq(epics, 2, "two epic rooms")


func test_the_key_stage_leaves_the_stages_after_it_as_they_were() -> void:
	for seed_n in [3, 7, 11]:
		var a := RandomNumberGenerator.new()
		a.seed = seed_n
		var b := RandomNumberGenerator.new()
		b.seed = seed_n
		StageGen.generate(b, -1, 0)
		assert_eq(StageGen.generate(b, -1, 1).text(), StageGen.generate(a, -1, 1).text(), "the stream is wound back")
		var x := RandomNumberGenerator.new()
		x.seed = seed_n
		var y := RandomNumberGenerator.new()
		y.seed = seed_n
		assert_eq(StageGen.generate(x, -1, 0).text(), StageGen.generate(y, -1, 0).text(), "one seed, one key stage")


func test_a_run_starts_at_the_key_stage_with_the_armory_door_shut() -> void:
	await _boot()
	assert_eq(game.stage_no, 0, "the run starts at stage 0")
	assert_eq(CardGame.shown_stage(game.stage_no), 1, "shown as STAGE 1")
	assert_eq(game.current, game.stage.start)
	assert_true(game.room_view.door_shut(StageGen.KEY_EXIT), "the armory door is shut")
	assert_eq(game.room_view.key_sign, {StageGen.KEY_EXIT: [0, 2]}, "its plate reads 0/2")
	assert_eq(game.hud.keys_needed, 2, "the HUD counts keys")
	assert_false(game.try_door(StageGen.KEY_EXIT), "no key: it stays shut")
	assert_eq(game.locked_bumps, 1)
	assert_true(game.room_view.door_shut(StageGen.KEY_EXIT))


func test_each_epic_drops_a_key_and_both_open_the_armory_door() -> void:
	await _boot()
	var epics: Array[int] = []
	for r in game.stage.rooms:
		if r.kind == StageRoom.ELITE:
			epics.append(r.index)
	for n in 2:
		game.enter_room(epics[n], "e" if game.stage.rooms[epics[n]].cell.x == 0 else "w")
		await wait_physics_frames(4)
		var elites := 0
		for e in _foes():
			if e.get(&"card_elite") == true:
				elites += 1
		assert_eq(elites, 1, "an epic in each epic room")
		await _kill_all()
		await wait_physics_frames(3)
		assert_eq(game.keys_dropped, n + 1)
		assert_eq(_stage_keys().size(), 1, "it dropped a key")
		assert_eq((_stage_keys()[0].get_node(^"Kit") as KitActor).look, KitStage.STAGE_KEY, "drawn as the stage key")
		assert_eq(game.key, &"none", "never the boss's key card")
		EventBus.pickup_taken.emit(&"gem", CardGame.STAGE_KEY)
		for p in _stage_keys():
			p.queue_free()
		assert_eq(game.keys, n + 1)
		await wait_process_frames(2)
		assert_eq(game.hud.keys, n + 1)
		game.enter_room(game.stage.start, "w" if game.stage.rooms[epics[n]].cell.x == 0 else "e")
		await wait_physics_frames(2)
		assert_eq(game.room_view.key_sign[StageGen.KEY_EXIT], [n + 1, 2], "the plate counts %d/2" % (n + 1))
		if n == 0:
			game._bump_at = -100000
			assert_false(game.try_door(StageGen.KEY_EXIT), "one key is not enough")
			assert_true(game.room_view.door_shut(StageGen.KEY_EXIT))
	assert_true(game.try_door(StageGen.KEY_EXIT), "both keys open it")
	assert_true(game.stage.keys_open)
	assert_false(game.room_view.door_shut(StageGen.KEY_EXIT))
	# Through it: the armory, then the old first stage, shown as STAGE 2.
	game.open_terminal()
	await wait_physics_frames(2)
	assert_true(game.terminal.is_open, "the stage ends at the armory")
	assert_eq(game.terminal.stage_no, 0)
	game._on_deployed()
	await wait_physics_frames(2)
	assert_eq(game.stage_no, 1, "the next stage is the old first one")
	assert_true(game.stage.boss >= 0 and game.stage.elite >= 0, "with its elite and its boss")
	assert_eq(game.stage.keys_needed, 0)
	assert_eq(game.keys, 0, "the keys stay behind")
	# M159: the seed may play the slot's variant (its name in the line).
	var vn := StageVariants.title(game.stage.variant)
	assert_eq(game.perch.line, "STAGE 2. STAY SHARP." if vn == "" else "STAGE 2: %s. STAY SHARP." % vn, "shown as STAGE 2")


func test_a_key_left_on_the_floor_waits_in_its_room() -> void:
	await _boot()
	var epic := -1
	for r in game.stage.rooms:
		if r.kind == StageRoom.ELITE:
			epic = r.index
			break
	game.enter_room(epic, "e")
	await wait_physics_frames(4)
	await _kill_all()
	await wait_physics_frames(3)
	assert_eq(_stage_keys().size(), 1)
	game.enter_room(game.stage.start, "w")
	await wait_physics_frames(3)
	assert_eq(_stage_keys().size(), 0, "not in the start room")
	game.enter_room(epic, "e")
	await wait_physics_frames(3)
	assert_eq(_stage_keys().size(), 1, "still where it fell")


# --- the renumbering -----------------------------------------------------------------------------

func test_the_stages_keep_their_content_and_show_one_more() -> void:
	assert_eq([CardGame.shown_stage(0), CardGame.shown_stage(1), CardGame.shown_stage(2), CardGame.shown_stage(3)], [1, 2, 3, 4])
	assert_eq(CardGame.shown_stage(4), 5, "M110b: THE RASTER is shown as STAGE 5")
	assert_eq(CardGame.shown_stage(5), 6, "M111b: THE NETWORK is shown as STAGE 6")
	assert_eq(CardGame.shown_stage(6), 7, "M112b: THE SOURCE is shown as STAGE 7")
	assert_eq(Tuning.card_stages, 6, "M112b: the last stage is number 6 (THE SOURCE); THE KERNEL is still number 3")
	var kinds := []
	for n in 4:
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var s := StageGen.generate(rng, -1, n)
		kinds.append([s.stage_no, s.biome, s.boss >= 0, s.keys_needed])
	assert_eq(kinds, [[0, "boot", false, 2], [1, "", true, 0], [2, "heap", true, 0], [3, "kernel", true, 0]])   # M115: stage 1 is THE BOOT SECTOR
	assert_eq(KitStage.boss_title(1), KitStage.BOSS_NAME, "VIRUS.EXE is still stage 1's (shown STAGE 2)")
	assert_eq(KitStage.boss_title(2), KitStage.BOSS_NAME_2)
	assert_eq(KitStage.boss_title(3), KitStage.BOSS_NAME_3)


func test_booting_a_stage_still_builds_the_ones_before_it() -> void:
	await _boot(7, 2)
	assert_eq(game.stage_no, 2)
	assert_eq(game.stage.biome, "heap")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	game.free()
	game = null
	await wait_physics_frames(2)
	await _boot(7, 1)
	assert_eq(game.stage_no, 1)
	assert_eq(game.stage.biome, "")
	assert_true(game.stage.boss >= 0)


func test_the_last_stage_still_ends_the_run() -> void:
	# M112b: the run is seven stages; THE KERNEL's, THE RASTER's and THE NETWORK's armories lead on, THE SOURCE's is the exit.
	await _boot(7, 3)
	assert_eq(game.stage_no, 3)
	game.open_terminal()
	await wait_physics_frames(2)
	game._on_deployed()
	await wait_physics_frames(2)
	assert_eq(game.ended, &"", "STAGE 4's armory is no longer the run's exit")
	assert_eq(game.stage_no, 4)
	game.open_terminal()
	await wait_physics_frames(2)
	game._on_deployed()
	await wait_physics_frames(2)
	assert_eq(game.ended, &"", "STAGE 5's armory is no longer the run's exit")
	assert_eq(game.stage_no, 5)
	game.open_terminal()
	await wait_physics_frames(2)
	game._on_deployed()
	await wait_physics_frames(2)
	assert_eq(game.ended, &"", "STAGE 6's armory is no longer the run's exit")
	assert_eq(game.stage_no, 6)
	game.open_terminal()
	await wait_physics_frames(2)
	game._on_deployed()
	await wait_physics_frames(2)
	assert_eq(game.ended, &"clean", "STAGE 7's armory is the run's exit")


# --- the UPGRADE chip ----------------------------------------------------------------------------

func test_no_upgrade_offer_in_the_key_stage() -> void:
	await _boot()
	game.card.slot_in("booster", 0, 0)
	var offers := CardOffers.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 40:
		var o := offers.make(game.card, 0, 1.0, rng, 0)
		assert_false(CardOffers.is_upgrade(o), "stage 0 offers modules only")
	assert_eq(offers.upgrades_offered, 0)


## M106.1 (owner 2026-12-09: "stage 2 had 1 module & 2 upgrades"): before shown STAGE 4 the stage
## owes its upgrade after two modules, and its modules always outnumber its upgrades; STAGE 4 leads
## with it as before.
func test_the_stage_owes_an_upgrade_and_modules_lead_until_stage_4() -> void:
	await _boot(7, 1)
	game.card.slot_in("booster", 0, 0)
	var offers := CardOffers.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for stage_n in [1, 2, 3]:
		var lead: bool = stage_n < Tuning.card_mods_lead_until
		var o := offers.make(game.card, 0, 1.0, rng, stage_n)
		assert_eq(CardOffers.is_upgrade(o), not lead, "stage %d's first offer" % stage_n)
		if lead:
			assert_false(CardOffers.is_upgrade(offers.make(game.card, 0, 1.0, rng, stage_n)), "and its second: a module")
			assert_true(CardOffers.is_upgrade(offers.make(game.card, 0, 1.0, rng, stage_n)), "the third: the owed upgrade")
		var later := 0
		for i in 60:
			if CardOffers.is_upgrade(offers.make(game.card, 0, 1.0, rng, stage_n)):
				later += 1
			if lead:
				assert_gt(int(offers.mods_on.get(stage_n, 0)), int(offers.ups_on.get(stage_n, 0)), "modules always lead")
		assert_between(later, 3, 30, "then now and then (%d of 60 at %.2f)" % [later, Tuning.card_upgrade_offer_chance])


func test_with_nothing_to_upgrade_the_offer_is_a_module_and_the_stage_still_owes_one() -> void:
	await _boot(7, 1)
	var offers := CardOffers.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var o := offers.make(game.card, 0, 1.0, rng, 1)
	assert_false(CardOffers.is_upgrade(o), "an empty card: a module")
	assert_true(CardModules.ids().has(String(o["id"])))
	game.card.slot_in("gold", 0, CardModule.OVERCLOCKED)
	o = offers.make(game.card, 0, 1.0, rng, 1)
	assert_false(CardOffers.is_upgrade(o), "only an overclocked module: a module")
	game.card.slot_in("booster", 1, 0)
	o = offers.make(game.card, 0, 1.0, rng, 1)
	assert_true(CardOffers.is_upgrade(o), "the stage's owed upgrade, once one can go up")


func test_the_run_offers_an_upgrade_after_a_cleared_room_from_stage_2() -> void:
	await _boot(7, 1)
	game.card.slot_in("booster", 0, 0)
	await _settle()
	var fight := -1
	for r in game.stage.rooms:
		if r.offer:   # M106: the first offer room (its carrier holds the upgrade)
			fight = r.index
			r.carry = {}   # made ahead before the booster was slotted: made again on entry
			game.offers.mods_on[game.stage_no] = 2   # M106.1: two modules came first (modules lead)
			break
	game.enter_room(fight, String(game.stage.rooms[fight].doors.keys()[0]))
	await wait_physics_frames(3)
	assert_true(CardOffers.is_upgrade(game.room().carry), "M106: the room's carrier holds the upgrade")
	await _kill_all()
	await wait_physics_frames(3)
	# M89.1: the upgrade is the boss's core now; M106: it lies where its carrier fell.
	assert_true(game.offer.is_empty(), "no chip offer")
	assert_false(game.core.is_empty(), "the stage's first offer is an upgrade core")
	assert_true(bool(game.core.get("mascot", false)))
	assert_eq(game.offers.upgrades_offered, 1)


## M89.1 (owner 2026-12-06, "same item, same effect"): the mascot's upgrade is the boss's core: it
## lies in the room and, walked onto, upgrades a random module below overclocked (one pick_rng draw).
func test_the_mascots_upgrade_is_the_bosss_core_and_upgrades_a_random_module() -> void:
	await _boot(7, 1)
	game.card.slot_in("booster", 0, 0)
	game.card.slot_in("gold", 1, CardModule.OVERCLOCKED)
	await _settle()
	game.offer_upgrade()
	assert_true(game.offer.is_empty(), "no chip to drag")
	assert_false(game.core.is_empty(), "a core lies in the room")
	assert_true(is_instance_valid(game.core_view), "drawn as the boss's core")
	assert_string_contains(game.perch.line, "GRAB IT")
	assert_false(game.take_offer(), "nothing for E to take")
	var pick0 := RunState.pick_rng.state
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true   # no flight: at once (as test_m74)
	assert_eq(game.take_core(), 0, "the only module that can go up: the booster")
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	assert_ne(RunState.pick_rng.state, pick0, "one draw, as the boss's core")
	assert_eq(game.card.at(0).state, 1, "one state up")
	assert_eq(game.card.at(1).state, CardModule.OVERCLOCKED)
	assert_eq(game.upgrade_drops, 1)
	assert_true(game.core.is_empty())


func test_a_second_upgrade_while_a_core_lies_upgrades_at_once() -> void:
	await _boot(7, 1)
	game.card.slot_in("booster", 0, 0)
	await _settle()
	game.offer_upgrade()
	var lying := game.core.duplicate()
	game.offer_upgrade()
	assert_eq(game.core, lying, "the lying core stays")
	assert_eq(game.card.at(0).state, 1, "the second one upgrades a random module at once")
	assert_eq(game.upgrade_drops, 1)


func test_the_upgrade_chip_art_is_a_chip() -> void:
	var g := KitCard.upgrade_chip()
	assert_eq(Vector2i(g.w, g.h), KitCard.CHIP)
	assert_eq(g.at(10, 4), Color.WHITE, "the arrow's tip")


# --- Normal's crowd, spread -----------------------------------------------------------------------

func test_normal_extras_are_spread_with_no_two_enemies_touching() -> void:
	var rooms := 0
	for seed_n in range(1, 31):
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_n
		for stage_n in [1, 0]:
			var s := StageGen.generate(rng, -1, stage_n)
			for r in s.rooms:
				var commons := CardFoes.commons_in(r)
				if commons == 0 or r.kind == StageRoom.BOSS:
					continue
				var extra := CardFoes.crowd(r, Tuning.card_normal_enemies)
				assert_eq(extra.size(), CardFoes.extra_for(commons, Tuning.card_normal_enemies), "every extra finds a tile")
				var all: Array = r.spawns + extra
				for i in all.size():
					var a := Vector2i(int(all[i][1]), int(all[i][2]))
					for j in range(i + 1, all.size()):
						var b := Vector2i(int(all[j][1]), int(all[j][2]))
						if absi(a.x - b.x) <= 1 and absi(a.y - b.y) <= 1:
							fail_test("seed %d room %d: enemies touch at %s / %s" % [seed_n, r.index, a, b])
							return
				for e: Array in extra:
					var c := Vector2i(int(e[1]), int(e[2]))
					for f in CardFoes.door_fronts(r):
						assert_true(Vector2(c - f).length() >= CardFoes.DOOR_CLEAR, "away from the doors")
				rooms += 1
	assert_gt(rooms, 100)
	assert_eq(Tuning.card_normal_enemies, 2.0, "x2 (owner 2026-12-06)")


func test_easy_adds_nobody() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var s := StageGen.generate(rng, -1, 1)
	for r in s.rooms:
		assert_eq(CardFoes.crowd(r, 1.0), [], "Easy: the room as it was")
