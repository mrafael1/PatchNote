extends GutTest
## M68 (PLAN 0.12, Doors with rewards): the map as a road of rooms. A doors session (SessionDef.doors)
## turns the box into a room whose right wall opens on doors; walking into a doorway is the pick, on a
## tick; that room's fight, its prize in the middle, the next doors; the road's end releases the
## session's clear ending. The rules: distinct kinds, the forced kind, the pity heal; the rewards per
## genre, for the run only; the bot walks to the safest door; the chapter sits after the genre's HUD
## pass on the newcomer's road.

const DOORS := &"s1_doors"
const TEST_LOG := "user://m68_test/t.jsonl"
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


func _game(path: StringName, seed_n := 7) -> Main:
	SaveGame.go_inert()
	assert_true(CampaignDB.answer_fork(&"fork_path", StringName("path_%s" % path)))
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(DOORS))
	Main.next_seed = seed_n
	var g: Main = load("res://main.tscn").instantiate()
	add_child_autofree(g)
	await wait_physics_frames(2)
	RunState.invincible = true
	return g


func _road(g: Main) -> DoorRoad:
	return (g.genre as TopdownGenre).door_road


func _until(g: Main, state: StringName, frames := 1200) -> bool:
	var road := _road(g)
	for f in frames:
		if road.state == state:
			return true
		await wait_physics_frames(1)
	return false


func _gates() -> Array[DoorGate]:
	var out: Array[DoorGate] = []
	for n in get_tree().get_nodes_in_group(ExitGate.GROUP):
		if n is DoorGate and not n.is_queued_for_deletion():
			out.append(n)
	return out


## An open pick panel (a pack, a level-up) chosen as run_hash does, so the bot's run goes on.
func _choose_panel(g: Main) -> void:
	var bot: GDScript = load("res://tools/bot_runs.gd")
	var panel: Node = g.get(&"pick_panel")
	if panel == null or not panel.call(&"can_choose"):
		return
	if bool(panel.get(&"offer").get(&"pack")):
		bot.call(&"choose_pack", panel, g, "")
	else:
		var n: int = (panel.get(&"offer").get(&"cards") as Array).size()
		var drawn: int = bot.call(&"pick_card", RunState.pick_rng, n, "")
		panel.call(&"choose", bot.call(&"auto_choice", panel, g.player.get_node_or_null(^"Loadout"), "", drawn))


## Waits until the chapter's `add` cues switched the genre's own mechanics on (Arcade's cards, Auto's
## level-ups; Survival's are on from the start).
func _mechanics_on(g: Main) -> void:
	var need := {&"arsenal": &"cards", &"auto": &"levelups"}
	var basic: StringName = need.get(RunState.live_path(), &"")
	for f in 900:
		if g.path_runner != null and (basic == &"" or Unlocks.has_basic(basic)):
			break
		await wait_physics_frames(1)
	await wait_physics_frames(10)


func _kill_all() -> void:
	for e in get_tree().get_nodes_in_group(&"enemy"):
		var h := Component.find(e, Health) as Health
		if h != null:
			h.kill(DamageInfo.make(999.0, &"projectile", &"player"))


# --- Data ---------------------------------------------------------------------------------------------

func test_the_doors_chapter_is_valid_data_after_the_genres_hud() -> void:
	var s := CampaignDB.get_session(DOORS)
	assert_not_null(s)
	assert_eq(s.problems(), [] as Array[String])
	assert_eq(s.doors.size(), 3, "three picks in the campaign's map beat")
	assert_eq(s.door_count, 2, "2 doors a pick in the map beat (decision 3)")
	assert_true(s.flow and s.road == SessionDef.NEWCOMER)
	assert_eq(s.path, &"fork:fork_path", "played on the genre the player kept")
	assert_eq(CampaignDB.index_of(DOORS), CampaignDB.index_of(&"s1_tryout_3") + 1, "M64.15: right after the genre is kept")
	var parsed := DoorRoad.parse(s.doors)
	assert_eq(parsed.problems, [] as Array[String])
	assert_eq((parsed.offers[0].kinds as Array), [DoorRoad.HEAL, DoorRoad.GENRE] as Array[StringName], "first: HEAL or GENRE")
	assert_eq((parsed.offers[1].forced as Array), [DoorRoad.HARD] as Array[StringName], "then the AI adds the hard door")
	assert_eq((parsed.offers[2].forced as Array), [DoorRoad.GUARDED] as Array[StringName], "then the guarded one")
	assert_false(DoorRoad.parse(PackedStringArray(["heal,nope"])).problems.is_empty(), "an unknown kind is a problem")
	assert_false(DoorRoad.parse(PackedStringArray(["heal"])).problems.is_empty(), "a pick needs two kinds")
	# No mutation id is a door kind (the mutation lint), and the room arena passes its checks.
	var room := load(DoorRoad.ROOM) as ArenaDef
	assert_eq(room.problems(), [] as Array[String])
	assert_gt(room.room.size.x, 0.0, "the room arena names its room")
	assert_lte(room.room.size.y * Tuning.TILE, 720.0, "a room is one screen tall")


# --- The pick rules -------------------------------------------------------------------------------------

func test_an_offer_is_distinct_holds_the_forced_kind_and_the_pity_heal() -> void:
	var g := await _game(&"arsenal")
	var road := _road(g)
	assert_not_null(road, "a doors session builds its road")
	var health := Component.find(g.player, Health) as Health
	for pick in road.picks_total():
		for n in 12:
			var o := road.roll(pick)
			assert_eq(o.size(), 2, "2 doors")
			assert_ne(o[0], o[1], "never two doors with the same reward")
			for k: StringName in (road.offers[pick].forced as Array):
				assert_true(k in o, "pick %d: the door the AI just added (%s) is offered" % [pick, k])
			assert_lte(o.count(DoorRoad.HARD), 1, "at most one risky door")
	# The pity heal: with 2 hearts or less one door is always HEAL, even where the forced kind is another.
	health.hp_ratio = 2.0 / health.max_hp()
	for pick in road.picks_total():
		for n in 8:
			assert_true(DoorRoad.HEAL in road.roll(pick), "pick %d: the pity heal" % pick)
	# Drawn from pick_rng: the same state draws the same doors.
	health.hp_ratio = 1.0
	var st := RunState.pick_rng.state
	var a := road.roll(1)
	RunState.pick_rng.state = st
	assert_eq(road.roll(1), a, "a seeded draw")
	assert_eq(road.safest(), &"", "no door open yet")


# --- Walking through a door ------------------------------------------------------------------------------

func test_walking_into_a_doorway_is_the_pick_and_hugging_the_wall_is_not() -> void:
	var g := await _game(&"arsenal")
	var road := _road(g)
	assert_true((g.genre as TopdownGenre).run_loop.goal_held(), "the road holds the session's end")
	assert_true(await _until(g, DoorRoad.DOORS), "the walls grow in, then the doors open")
	assert_eq((g.genre as TopdownGenre).arena.def.id, &"arena_room", "the box became a room")
	var gates := _gates()
	assert_eq(gates.size(), 2, "two doors")
	assert_eq(road.offer.size(), 2)
	var r := road.room_px()
	for gate in gates:
		assert_false(gate.prize)
		assert_gt(gate.global_position.x, r.end.x, "a door sits in its notch in the right wall")
		assert_true((g.genre as TopdownGenre).arena.is_reachable(gate.global_position), "and can be walked into")
		assert_ne(gate.title, "", "its sign names the reward")
		assert_gt(gate.risk, 0, "and its risk")
	assert_eq(gates.filter(func(x: DoorGate) -> bool: return x.bot_pick).size(), 1, "one door is the bot's: the safest")
	assert_eq(gates.filter(func(x: DoorGate) -> bool: return x.bot_pick)[0].kind, road.safest())
	assert_eq(ExitGate.for_bot(get_tree()), gates.filter(func(x: DoorGate) -> bool: return x.bot_pick)[0])
	# Along the wall, right past a doorway: no pick.
	var target := gates[1]
	g.player.global_position = Vector2(r.end.x - 0.5 * Tuning.TILE, target.global_position.y)
	await wait_physics_frames(3)
	assert_eq(road.state, DoorRoad.DOORS, "hugging the wall in front of a door picks nothing")
	assert_true(target.peeking(), "this close the door shows the room behind it")
	# Into the notch: the pick, on that tick; the next room's fight.
	var picked := target.kind
	g.player.global_position = target.global_position
	await wait_physics_frames(2)
	assert_eq(road.state, DoorRoad.FIGHT, "walking through is the pick")
	assert_eq(road.route, [picked] as Array[StringName])
	assert_eq(road.room, 2)
	assert_lt(g.player.global_position.x, r.get_center().x, "the player enters the next room on its left")
	var doors := RunState.run_log.filter(func(e: Dictionary) -> bool: return e.event == &"door")
	assert_eq(doors.size(), 1, "the pick is one logged event")
	assert_eq(String(doors[0].pick), String(picked))
	await wait_physics_frames(4)
	var want := 0
	for group: Array in DoorRoad.FIGHTS[picked]:
		want += int(group[1])
	assert_eq(RunLoop.enemies_left(), want, "that door's room: its fight")
	assert_eq(_gates().size(), 0, "the doors are gone")
	# Clear the room: the prize in the middle; it is not taken from afar.
	_kill_all()
	assert_true(await _until(g, DoorRoad.PRIZE, 120))
	var prizes := _gates()
	assert_gt(prizes.size(), 0)
	assert_true(prizes[0].prize)
	assert_almost_eq(prizes[0].global_position.x, r.get_center().x, 1.0, "in the room's middle")
	g.player.global_position = r.position + Vector2(3, 3) * Tuning.TILE
	await wait_physics_frames(40)
	assert_eq(road.state, DoorRoad.PRIZE, "the prize waits for you")
	g.player.global_position = prizes[0].global_position
	await wait_physics_frames(3)
	assert_eq(RunState.run_log.filter(func(e: Dictionary) -> bool: return e.event == &"door_prize").size(), 1, "walked on: taken")
	assert_true(await _until(g, DoorRoad.DOORS, 120), "then the next doors")
	assert_true(DoorRoad.HARD in road.offer, "the second pick: the door the AI added")
	assert_false((g.genre as TopdownGenre).run_loop.is_over(), "the road is not done")


func test_a_gate_under_your_feet_waits_until_you_step_out() -> void:
	var g := await _game(&"arsenal")
	var gate := ExitGate.new()
	g.world.add_child(gate)
	gate.reach_tiles = 0.7
	watch_signals(gate)
	gate.setup_at((g.genre as TopdownGenre).arena, g.player, g.player.global_position, true)
	assert_false(gate.armed, "opened under the player: not armed")
	await wait_physics_frames(5)
	assert_signal_not_emitted(gate, "reached")
	g.player.global_position += Vector2(3, 0) * Tuning.TILE
	await wait_physics_frames(2)
	assert_true(gate.armed, "stepped out: armed")
	g.player.global_position = gate.global_position
	await wait_physics_frames(2)
	assert_signal_emitted(gate, "reached")
	var far := ExitGate.new()
	g.world.add_child(far)
	far.setup_at((g.genre as TopdownGenre).arena, g.player, g.player.global_position + Vector2(4, 0) * Tuning.TILE, true)
	assert_true(far.armed, "a gate that opens away from the player is armed at once")


# --- The rewards ------------------------------------------------------------------------------------------

func test_gun_parts_change_one_gun_for_the_run() -> void:
	var w := Weapon.new(WeaponDB.get_weapon(&"revolver"))
	var mag := w.def.magazine
	assert_eq(w.magazine(), mag)
	var dmg := float(w.value(&"damage"))
	var reload := float(w.value(&"reload_s"))
	w.mag_bonus = 2
	w.parts[&"damage"] = 1.3
	w.parts[&"reload_s"] = 0.7
	assert_eq(w.magazine(), mag + 2, "+2 rounds")
	assert_almost_eq(float(w.value(&"damage")), dmg * 1.3, 0.001)
	assert_almost_eq(float(w.value(&"reload_s")), reload * 0.7, 0.001)
	w.mag_left = 1
	w.spend_round()
	w.tick_reload(99.0)
	assert_eq(w.mag_left, mag + 2, "a reload fills the bigger load")
	var other := Weapon.new(WeaponDB.get_weapon(&"revolver"))
	assert_eq(other.magazine(), mag, "another gun (another run) is untouched: nothing shared, nothing saved")
	assert_eq(Weapon.new(WeaponDB.get_weapon(&"pistol")).magazine(), 0, "no magazine, no bonus")


func test_arcade_pays_a_pack_a_rank_and_a_gold_pack() -> void:
	var g := await _game(&"arsenal")
	await _mechanics_on(g)
	var runner := g.path_runner
	assert_eq(runner.door_reward_name(DoorRoad.GENRE), "PACK")
	assert_eq(runner.door_reward_name(DoorRoad.HARD), "RARE PACK")
	var lo := runner.loadout()
	var stack := runner.pack_stack()
	assert_true(runner.door_reward(PathRunner.DOOR_GENRE))
	assert_eq(runner.pack_stack(), stack + 1, "GENRE: a pack on the stack")
	var opts := runner.door_options(DoorRoad.GUARDED)
	assert_eq(opts.size(), 1, "RANK UP: the card in hand")
	var id: StringName = opts[0].id
	var rank := lo.rank_of(id)
	assert_true(runner.door_reward(id))
	assert_eq(lo.rank_of(id), rank + 1, "+1 rank")
	var gold := runner.stack_of(BoosterPack.GOLD)
	assert_true(runner.door_reward(runner.door_options(DoorRoad.HARD)[0].id))
	assert_eq(runner.stack_of(BoosterPack.GOLD), gold + 1, "the hard door: a gold pack")


func test_auto_pays_a_level_a_passive_and_an_evolution() -> void:
	var g := await _game(&"auto")
	await _mechanics_on(g)
	var runner := g.path_runner
	var lo := runner.loadout()
	assert_eq(runner.door_reward_name(DoorRoad.GUARDED), "PASSIVE")
	var level := runner.level()
	assert_true(runner.door_reward(PathRunner.DOOR_GENRE))
	assert_eq(runner.level(), level + 1, "GEM PILE: one level")
	var opts := runner.door_options(DoorRoad.GUARDED)
	assert_between(opts.size(), 1, 3, "PASSIVE: pick 1 of up to 3, in the room")
	for o in opts:
		assert_true(WeaponDB.has_item(o.id), "%s is a passive item" % o.id)
	var item: StringName = opts[0].id
	assert_eq(lo.item_level(item), 0)
	assert_true(runner.door_reward(item))
	assert_eq(lo.item_level(item), 1, "the passive is held")
	assert_true(runner.door_reward(runner.door_options(DoorRoad.HARD)[0].id), "the hard door pays (an evolution, else a level)")


func test_survival_pays_rounds_parts_and_the_speed_loader() -> void:
	var g := await _game(&"survival")
	await _mechanics_on(g)
	var runner := g.path_runner
	var lo := runner.loadout()
	var gun := lo.sidearm if lo.sidearm != null else lo.current()
	var mag := gun.magazine()
	assert_eq(runner.door_reward_name(DoorRoad.GENRE), "AMMO CRATE")
	gun.mag_left = 1
	assert_true(runner.door_reward(PathRunner.DOOR_GENRE))
	assert_eq(gun.magazine(), mag + 2, "+2 rounds for the run")
	assert_eq(gun.mag_left, mag + 2, "and a full cylinder")
	var opts := runner.door_options(DoorRoad.GUARDED)
	assert_eq(opts.size(), 3, "three gun parts: pick one")
	var dmg := float(gun.value(&"damage"))
	assert_true(runner.door_reward(&"part_damage"))
	assert_almost_eq(float(gun.value(&"damage")), dmg * 1.3, 0.001)
	assert_false(runner.door_reward(&"part_damage"), "a part is taken once")
	assert_eq(runner.door_options(DoorRoad.GUARDED).size(), 2, "the part taken is not offered again")
	var reload := float(gun.value(&"reload_s"))
	assert_eq(runner.door_options(DoorRoad.HARD)[0].id, PathRunner.DOOR_RARE_PART)
	assert_true(runner.door_reward(PathRunner.DOOR_RARE_PART))
	assert_almost_eq(float(gun.value(&"reload_s")), reload * 0.4, 0.001, "the speed loader")
	assert_eq(runner.door_options(DoorRoad.HARD)[0].id, PathRunner.DOOR_GENRE, "nothing rare left: the genre's prize")
	assert_eq(runner.door_reward_name(DoorRoad.HARD), "AMMO CRATE", "the sign names what the room pays")


func test_auto_evolve_with_full_slots_ranks_nothing_up() -> void:
	var g := await _game(&"auto")
	await _mechanics_on(g)
	var runner := g.path_runner
	var lo := runner.loadout()
	assert_true(runner.evolve_live(), "the evolve basic is on")
	var catalysts := []
	for w in lo.weapons():
		var into: StringName = runner._evolve_target(lo, w)
		if into != &"":
			catalysts.append(WeaponDB.get_weapon(into).catalyst)
	assert_gt(catalysts.size(), 0, "a held weapon has a built evolution")
	for it in WeaponDB.items():
		if lo.items.size() < lo.max_items and it.built() and not it.id in catalysts:
			lo.add_item(it.id)
	assert_eq(lo.items.size(), lo.max_items, "the item slots are full, no catalyst among them")
	var ranks := {}
	for w in lo.weapons():
		ranks[w.def.id] = w.rank
	assert_true(runner.door_reward(&"evolve"), "the hard door still pays (a level)")
	for w in lo.weapons():
		if ranks.has(w.def.id):
			assert_eq(w.rank, ranks[w.def.id], "%s keeps its rank: no room for its catalyst" % w.def.id)
	assert_eq(runner.evolutions.size(), 0, "nothing evolved")


func test_heal_gives_two_hearts() -> void:
	var g := await _game(&"arsenal")
	var road := _road(g)
	assert_true(await _until(g, DoorRoad.DOORS))
	var health := Component.find(g.player, Health) as Health
	health.hp_ratio = 2.0 / health.max_hp()
	for gate in _gates():
		if gate.kind == DoorRoad.HEAL:
			g.player.global_position = gate.global_position
	await wait_physics_frames(6)
	assert_eq(road.kind, DoorRoad.HEAL)
	_kill_all()
	assert_true(await _until(g, DoorRoad.PRIZE, 120))
	g.player.global_position = _gates()[0].global_position
	await wait_physics_frames(40)
	assert_almost_eq(health.hp(), 4.0, 0.01, "two hearts back")


# --- The whole road ------------------------------------------------------------------------------------------

func test_the_bot_walks_the_road_to_its_end_on_each_genre() -> void:
	for path in PATHS:
		var g := await _game(path, 3)
		g.player.set_bot(true)
		var road := _road(g)
		for f in 60 * 90:
			if g.session_over():
				break
			_choose_panel(g)
			await wait_physics_frames(1)
		assert_true(g.session_over(), "%s: the chapter ends" % path)
		assert_eq(road.state, DoorRoad.DONE, path)
		assert_eq(road.route.size(), 3, "%s: three doors taken" % path)
		assert_eq((g.genre as TopdownGenre).run_loop.end_reason, &"cleared", "%s: won, cleared" % path)
		var log := RunState.run_log
		assert_eq(log.filter(func(e: Dictionary) -> bool: return e.event == &"door").size(), 3)
		assert_eq(log.filter(func(e: Dictionary) -> bool: return e.event == &"door_prize").size(), 3, "%s: three prizes" % path)
		for e: Dictionary in log:
			if e.event == &"door":
				var offer: Array = e.offer
				assert_eq(String(e.pick), String(offer[0]) if DoorRoad.SAFETY.find(StringName(offer[0])) < DoorRoad.SAFETY.find(StringName(offer[1])) else String(offer[1]),
						"%s: the bot takes the safest door" % path)
		assert_true(CampaignDB.path_record(RunState.session, g.path_runner).has("doors"), "the doors are in the telemetry line")
		g.queue_free()
		await wait_physics_frames(3)
		RunState.reset(0)


func test_skip_takes_the_safest_door() -> void:
	var g := await _game(&"auto")
	var road := _road(g)
	assert_false(road.skip(), "nothing to skip before the doors")
	assert_true(await _until(g, DoorRoad.DOORS))
	var safe := road.safest()
	assert_true(road.skip())
	assert_eq(road.route, [safe] as Array[StringName])
	assert_eq(road.state, DoorRoad.FIGHT)


func test_no_doors_outside_a_doors_session() -> void:
	SaveGame.go_inert()
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(&"s1_04_level"))
	var g: Main = load("res://main.tscn").instantiate()
	add_child_autofree(g)
	await wait_physics_frames(2)
	assert_null((g.genre as TopdownGenre).door_road, "nothing exists by default")
	assert_false((g.genre as TopdownGenre).run_loop.goal_held())
	assert_eq((g.genre as TopdownGenre).arena.camera_bounds(), (g.genre as TopdownGenre).arena.bounds, "the camera keeps the whole arena")
