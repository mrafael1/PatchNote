extends GutTest
## M129 (owner picks 2026-12-14, FUTURE_MODULES "Ideas the owner liked, 2026-12-13"): nine secret
## pairs (SPIN CYCLE, LAST CALL, HIVE MIND, PATIENT ZERO, RICOCHET, PIGGYBACK, TIME BOMB, DOUBLE OR
## NOTHING, SPEED LOADER) and two legendaries (STAMPEDE, BLADE DANCE), all on modules that exist.
## Each test forms its combo with its chips and checks what it does at unit level. Every test here
## fails on the M128.3 tree (no such CardCombos names; the modules have none of the hooks).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m129_check/runs.jsonl"
const DT := 1.0 / 60.0
const TOUGH := 40.0

var game: CardGame
var _double_elite := 0.0


func before_each() -> void:
	SaveGame.go_inert()
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	_double_elite = Tuning.card_double_elite


func after_each() -> void:
	Tuning.card_double_elite = _double_elite
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	Telemetry.log_path = Telemetry.DEFAULT_PATH


## A run (stage 1, seed 7), its room emptied. `shows`: let the legendaries' showcase play (else they
## count as shown: their effects are tested here, M127's showcase is tested once below).
func _boot(shows := false) -> void:
	CardGame.next_stage_no = 1
	CardGame.next_seed = 7
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true
	game.legend_show.manual = true
	if not shows:
		game.legends_shown[CardCombos.STAMPEDE] = true
		game.legends_shown[CardCombos.BLADE_DANCE] = true
	await _kill_all()


func _foes() -> Array[Node]:
	var out: Array[Node] = []
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not e.is_queued_for_deletion():
			out.append(e)
	return out


func _kill(e: Node, source: StringName = &"") -> void:
	var h := Component.find(e, Health) as Health
	if h != null and not h.dead:
		h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position, source))


func _kill_all() -> void:
	for round_n in 3:
		for e in _foes():
			_kill(e)
		await wait_physics_frames(4)
	for p in get_tree().get_nodes_in_group(&"enemy_projectile"):
		p.queue_free()
	await wait_physics_frames(1)


func _slot(id: String, bay: int, state := 0) -> CardModule:
	assert_true(game.card.slot_in(id, bay, state), "slot %s in bay %d" % [id, bay])
	return game.card.module(id)


func _me() -> Vector2:
	return game.player.global_position


## An enemy `off` from the player (frozen: it stays put, unless `live`).
func _foe(off: Vector2, id := "trojan", live := false) -> Node2D:
	var foe := CardFoes.spawn(id, _me() + off) as Node2D
	await wait_physics_frames(2)
	if not live:
		foe.process_mode = Node.PROCESS_MODE_DISABLED
	foe.global_position = _me() + off
	return foe


func _tough(foe: Node) -> void:
	var h := Component.find(foe, Health) as Health
	h.min_max_hp = TOUGH
	h.hp_ratio = 1.0


func _hp(foe: Node) -> float:
	return (Component.find(foe, Health) as Health).hp()


func _weaken(foe: Node) -> void:
	var h := Component.find(foe, Health) as Health
	h.take(DamageInfo.make(h.hp() - 1.0, &"projectile", &"player", _me(), &"test"))


## An enemy shot `off` from the player flying along `vel`, fired from `origin`.
func _shot(off: Vector2, vel: Vector2, origin := Vector2.ZERO) -> Node2D:
	var p := RunState.spawn(Shooter.PROJECTILE, _me() + off, {&"kind": &"enemy_projectile", &"faction": &"enemy",
		&"velocity": vel, &"damage": 1.0, &"origin": origin if origin != Vector2.ZERO else _me() + off * 6.0}) as Node2D
	await wait_physics_frames(2)
	return p


func _player_shots(source: StringName) -> int:
	var n := 0
	for p in get_tree().get_nodes_in_group(&"player_projectile"):
		if not p.is_queued_for_deletion() and StringName(p.get(&"source_patch")) == source:
			n += 1
	return n


# --- 1. the table -------------------------------------------------------------------------------------

func test_the_nine_pairs_and_two_legendaries_are_in_the_table() -> void:
	var pairs := {CardCombos.SPIN_CYCLE: ["grapple", "katana"], CardCombos.LAST_CALL: ["flask", "champion"],
		CardCombos.HIVE_MIND: ["swarm", "trainer"], CardCombos.PATIENT_ZERO: ["mutation", "swarm"],
		CardCombos.RICOCHET: ["parry", "infinite_ammo"], CardCombos.PIGGYBACK: ["bank", "trainer"],
		CardCombos.TIME_BOMB: ["timer", "teleport"], CardCombos.DOUBLE_OR_NOTHING: ["lucky_7", "locked_room"],
		CardCombos.SPEED_LOADER: ["time_reload", "quick_draw"]}
	var legends := {CardCombos.STAMPEDE: ["trainer", "swarm", "grapple"], CardCombos.BLADE_DANCE: ["katana", "parry", "slow_motion"]}
	var all := pairs.duplicate()
	all.merge(legends)
	for name: String in all:
		assert_eq(CardCombos.members(name), all[name], name)
		assert_true(CardCombos.DESC.has(name) and String(CardCombos.DESC[name]).length() <= 22, "%s: its tag line, 22 at most" % name)
		assert_true(CardCombos.SOURCE.has(name) and String(CardCombos.SOURCE[name]) in all[name], "%s: its source is a member" % name)
		assert_true(KitRoute.GLYPHS.has(name), "%s: its glyph" % name)
		assert_eq(CardCombos.legendary(name), legends.has(name), "%s: legendary only with 3 chips" % name)
		assert_false(CardCombos.snaps(name), "%s: card-wide, no snap" % name)
		# Card-wide: the members anywhere, Gold between them.
		var ids: Array = (all[name] as Array).duplicate()
		ids.insert(1, "gold")
		assert_true(name in CardCombos.formed(ids), "%s forms with its chips anywhere" % name)
		var short: Array = (all[name] as Array).slice(1)
		assert_false(name in CardCombos.formed(short), "%s needs every chip" % name)
	assert_true(CardCombos.STAMPEDE in CardCombos.ANYWHERE and CardCombos.BLADE_DANCE in CardCombos.ANYWHERE)
	for name: String in legends:
		assert_true(CardCombos.LEGEND.has(name), "%s: its showcase lines" % name)
	# BLADE DANCE comes with ONE CUT and FOCUS; STAMPEDE with HIVE MIND.
	var bd := CardCombos.formed(["katana", "parry", "slow_motion"])
	assert_true(CardCombos.ONE_CUT in bd and CardCombos.FOCUS in bd and CardCombos.BLADE_DANCE in bd)
	assert_true(CardCombos.HIVE_MIND in CardCombos.formed(["trainer", "swarm", "grapple"]))


# --- 2. the pairs ---------------------------------------------------------------------------------------

func test_spin_cycle_swings_the_player_round_the_hooked_enemy_then_cuts_all_round() -> void:
	await _boot()
	var hook := _slot("grapple", 0)
	var k := _slot("katana", 1)
	assert_true(k.call(&"in_hand"), "the blade in hand")
	var foe := await _foe(Vector2(150, 0))
	_tough(foe)
	var near := await _foe(Vector2(150, 60))
	_tough(near)
	var far := await _foe(Vector2(150, 260))
	_tough(far)
	var foe_at := foe.global_position
	assert_true(hook.call(&"throw", Vector2.RIGHT))
	for i in 40:
		await wait_physics_frames(1)
		if int(k.get(&"spins")) > 0:
			break
	assert_eq(int(hook.get(&"spins")), 1, "the hook swung the player")
	assert_eq(int(hook.get(&"pulls")), 0, "no pull")
	assert_eq(foe.global_position, foe_at, "the enemy stays where it was (the player moves)")
	await wait_physics_frames(roundi(Tuning.card_spin_s * 60.0) + 4)
	assert_gte(foe.global_position.x, foe_at.x - 1.0, "never pulled toward the player (the cut shoves it away)")
	assert_almost_eq(_me().distance_to(foe_at), Tuning.card_spin_radius, 10.0, "the player ends close round it")
	var cut := float(k.call(&"cut_damage")) * Tuning.card_spin_mult
	assert_almost_eq(_hp(foe), TOUGH - Tuning.card_hook_damage - cut, 0.01, "the hook, then the 360 cut")
	assert_almost_eq(_hp(near), TOUGH - cut, 0.01, "the cut hits all round it")
	assert_almost_eq(_hp(far), TOUGH, 0.01, "not past its reach")
	assert_eq(int(k.get(&"spin_cuts")), 2)


func test_spin_cycle_needs_the_blade_in_hand() -> void:
	await _boot()
	var hook := _slot("grapple", 0)
	var k := _slot("katana", 1)
	game.loadout().active = 1 - game.loadout().active if game.loadout().slots.size() > 1 else game.loadout().active
	if k.call(&"in_hand"):
		pass_test("one gun only: the blade is always in hand")
		return
	var foe := await _foe(Vector2(150, 0))
	assert_true(hook.call(&"throw", Vector2.RIGHT))
	await wait_physics_frames(30)
	assert_eq(int(hook.get(&"spins")), 0)
	assert_eq(int(hook.get(&"pulls")), 1, "a plain pull")
	assert_true(is_instance_valid(foe))


func test_last_call_a_champion_kill_refills_a_flask_and_a_drink_lengthens_crown_rush() -> void:
	await _boot()
	var flask := _slot("flask", 0)
	var champ := _slot("champion", 1)
	flask.set(&"charges", 0)
	champ.set(&"_want", 1)
	var foe := CardFoes.spawn("beetle", _me() + Vector2(200, 0)) as Node2D
	await wait_physics_frames(2)
	assert_true(foe.has_meta(&"card_champion"), "a champion")
	_kill(foe)
	await wait_physics_frames(2)
	assert_eq(int(flask.get(&"charges")), 1, "a champion's kill refills a charge")
	assert_eq(int(champ.get(&"last_calls")), 1)
	var left := game.crown_left()
	assert_gt(left, 0.0, "CROWN RUSH runs")
	var h := Component.find(game.player, Health) as Health
	h.hp_ratio = (h.max_hp() - 1.0) / h.max_hp()
	assert_true(flask.call(&"drink"))
	assert_almost_eq(game.crown_left(), left + Tuning.card_lastcall_extend_s, 0.05, "the drink lengthens the rush")
	assert_eq(int(flask.get(&"rush_drinks")), 1)


func test_hive_mind_a_horde_capture_takes_the_horde_near_it_as_one_pack_monster() -> void:
	await _boot()
	var swarm := _slot("swarm", 0)
	var tr := _slot("trainer", 1)
	var a := await _foe(Vector2(100, 0), "beetle")
	var b := await _foe(Vector2(100, 40), "beetle")
	var c := await _foe(Vector2(140, 0), "beetle")
	var far := await _foe(Vector2(100, 250), "beetle")
	for e: Node in [a, b, c, far]:
		assert_true(e.has_meta(&"card_swarm"), "the horde")
	_weaken(a)
	assert_true(tr.call(&"capture", a))
	await wait_physics_frames(2)
	var team: Array = tr.get(&"team")
	assert_eq(team.size(), 1, "one team slot")
	assert_eq(int(team[0]["pack"]), 3, "three bodies in the pack")
	assert_eq(int(team[0]["lv"]), 3, "its level is its bodies")
	assert_false(is_instance_valid(b) and b.is_in_group(&"enemy"))
	assert_false(is_instance_valid(c) and c.is_in_group(&"enemy"))
	assert_true(is_instance_valid(far) and far.is_in_group(&"enemy"), "past the reach: left")
	assert_eq(int(tr.get(&"packs")), 1)
	var n: TeamMonster = (tr.call(&"nodes") as Array)[0]
	assert_eq(n.pack, 3, "drawn as a pack")
	assert_eq(swarm.id, "swarm")


func test_patient_zero_a_horde_death_stuns_the_nearest_horde_enemy() -> void:
	await _boot()
	var mut := _slot("mutation", 0)
	var swarm := _slot("swarm", 1)
	mut.set(&"rule", "ice")
	var a := await _foe(Vector2(160, 0), "trojan", true)
	var b := await _foe(Vector2(200, 30), "trojan", true)
	var c := await _foe(Vector2(160, 260), "trojan", true)
	_kill(a)
	await wait_physics_frames(1)
	assert_eq(int(swarm.get(&"infected")), 1)
	assert_true(b in swarm.call(&"sick"), "the nearest horde enemy is stunned")
	assert_eq(b.process_mode, Node.PROCESS_MODE_DISABLED)
	assert_false(c in swarm.call(&"sick"))
	await wait_physics_frames(roundi(Tuning.card_zero_stun_s * 60.0) + 4)
	assert_ne(b.process_mode, Node.PROCESS_MODE_DISABLED, "it wakes")
	# No room rule: nothing spreads.
	mut.set(&"rule", "")
	_kill(c)
	await wait_physics_frames(1)
	assert_eq(int(swarm.get(&"infected")), 1)


func test_ricochet_a_parried_shot_comes_back_as_a_burst_and_keeps_the_ramp() -> void:
	await _boot()
	var p := _slot("parry", 0)
	var ia := _slot("infinite_ammo", 1, CardModule.OVERCLOCKED)
	var foe := await _foe(Vector2(160, 0))
	await _shot(Vector2(30, 0), Vector2(-30, 0), foe.global_position)
	p.set(&"pressed", true)
	p.tick(DT)
	assert_eq(int(p.get(&"ricochets")), 1)
	await wait_physics_frames(1)
	assert_eq(_player_shots(&"card:ricochet"), Tuning.card_ricochet_shots, "a burst of the gun")
	assert_eq(_player_shots(&"card:parry"), 0, "not the plain return")
	ia.set(&"held", false)
	ia.tick(DT)
	assert_gt(float(ia.get(&"ramp")), 0.0, "the parry counts as fire held: the ramp climbs")


func test_piggyback_the_piggy_levels_and_its_kills_bank_double() -> void:
	await _boot()
	var bank := _slot("bank", 0)
	var tr := _slot("trainer", 1)
	assert_eq(int(bank.call(&"tier")), 0, "a small spender")
	var dmg0 := float(bank.call(&"shot_damage"))
	var foe := await _foe(Vector2(200, 0))
	var info := DamageInfo.make(1.0, &"projectile", &"player", foe.global_position, &"card_piggy")
	var was := int(bank.get(&"balance"))
	bank.call(&"on_kill", foe, info)
	assert_eq(int(bank.get(&"balance")) - was, Tuning.card_piggy_pay * Tuning.card_piggyback_pay, "double, at any tier")
	bank.call(&"on_kill", foe, info)
	assert_eq(int(bank.get(&"pig_lv")), 2, "two kills: LV 2 (Trainer's steps)")
	assert_almost_eq(float(bank.call(&"shot_damage")), dmg0 * (1.0 + Tuning.card_trainer_damage_lv), 0.001)
	tr.set(&"focus", foe)
	assert_eq(bank.call(&"team_focus"), foe, "it shoots the team's target")


func test_time_bomb_the_blast_grows_with_the_par_left_and_a_par_refills_the_blinks() -> void:
	await _boot()
	var timer := _slot("timer", 0)
	var tele := _slot("teleport", 1)
	game.room().cleared = false
	timer.set(&"running", true)
	timer.set(&"par", 10.0)
	timer.set(&"left", 10.0)
	assert_true(tele.call(&"blink", Vector2.LEFT))
	assert_eq(int(tele.get(&"bombs")), 1, "a prototype blasts while the par runs")
	assert_almost_eq(float(tele.get(&"last_blast")), Tuning.card_teleport_blast_radius * (1.0 + Tuning.card_timebomb_grow), 0.01, "full par left")
	assert_eq(int(tele.get(&"charges")), 0)
	timer.set(&"left", 5.0)
	tele.set(&"charges", 1)
	assert_true(tele.call(&"blink", Vector2.RIGHT))
	assert_almost_eq(float(tele.get(&"last_blast")), Tuning.card_teleport_blast_radius * (1.0 + Tuning.card_timebomb_grow * 0.5), 0.01, "half")
	timer.call(&"on_room_cleared", game.room())
	assert_eq(int(tele.get(&"charges")), int(tele.call(&"max_charges")), "a par beaten gives the blink back")
	assert_eq(int(timer.get(&"recharges")), 1)
	# No clock: a prototype blink blasts nothing.
	var b := int(tele.get(&"blasts"))
	assert_true(tele.call(&"blink", Vector2.LEFT))
	assert_eq(int(tele.get(&"blasts")), b)


func test_double_or_nothing_the_cache_opens_twice_the_second_time_bits_or_an_elite() -> void:
	await _boot()
	var lr := _slot("locked_room", 0)
	_slot("lucky_7", 1)
	var at := _me() + Vector2(0, 90)
	lr.call(&"_place", at, false)
	Tuning.card_double_elite = 0.0
	assert_true(lr.call(&"open_cache"))
	assert_false(lr.call(&"cache_waits"), "open")
	await wait_physics_frames(45)
	assert_true(lr.call(&"cache_waits"), "it shut again for its second opening")
	assert_true(lr.call(&"open_cache"))
	assert_eq(int(lr.get(&"doubles")), 1, "the second opening paid")
	await wait_physics_frames(45)
	assert_false(lr.call(&"cache_waits"), "twice only")
	assert_false(lr.call(&"open_cache"))
	assert_eq(_foes().size(), 0, "no elite")


func test_double_or_nothing_the_second_opening_can_be_an_elite_without_a_key() -> void:
	await _boot()
	var lr := _slot("locked_room", 0)
	_slot("lucky_7", 1)
	lr.call(&"_place", _me() + Vector2(0, 90), false)
	Tuning.card_double_elite = 1.0
	assert_true(lr.call(&"open_cache"))
	await wait_physics_frames(45)
	var loot := RunState.loot_rng.state
	assert_true(lr.call(&"open_cache"))
	assert_ne(RunState.loot_rng.state, loot, "the gamble is a loot_rng draw")
	await wait_physics_frames(3)
	assert_eq(int(lr.get(&"nothings")), 1)
	var elites := _foes().filter(func(e: Node) -> bool: return e.get(&"card_elite") == true)
	assert_eq(elites.size(), 1, "an elite climbs out")
	assert_true(elites[0].has_meta(CardFoes.NO_KEY), "it carries no key")
	assert_true(game.room().cleared, "the room stays cleared (its doors open)")


func test_speed_loader_a_perfect_reload_starts_the_draw_boost() -> void:
	await _boot()
	var trl := _slot("time_reload", 0)
	var qd := _slot("quick_draw", 1)
	assert_false(qd.call(&"boosting"))
	game.loadout().perfect_reloads += 1
	trl.tick(DT)
	assert_true(qd.call(&"boosting"), "the boost runs")
	assert_eq(int(qd.get(&"speed_loads")), 1)
	# As a switch: a perfect reload during the boost does not refresh it.
	var left := float(qd.get(&"boost_left"))
	game.loadout().perfect_reloads += 1
	trl.tick(DT)
	assert_eq(int(qd.get(&"speed_loads")), 1)
	assert_lte(float(qd.get(&"boost_left")), left)


# --- 3. the legendaries -----------------------------------------------------------------------------------

func test_stampede_the_hook_sends_the_team_charging_down_its_line() -> void:
	await _boot()
	var tr := _slot("trainer", 0)
	_slot("swarm", 1)
	var hook := _slot("grapple", 2)
	var pet := await _foe(Vector2(-60, 0), "beetle")
	_weaken(pet)
	assert_true(tr.call(&"capture", pet))
	await wait_physics_frames(2)
	var foe := await _foe(Vector2(200, 0))
	_tough(foe)
	assert_true(hook.call(&"throw", Vector2.RIGHT))
	assert_eq(int(hook.get(&"stampedes")), 1)
	assert_false(is_instance_valid(hook.get(&"hook")), "no hook flies: the team goes")
	assert_eq(int(tr.call(&"charging")), 1)
	await wait_physics_frames(roundi(Tuning.card_stampede_s * 60.0) + 4)
	assert_eq(int(tr.call(&"charging")), 0, "the charge ends")
	assert_gt(int(tr.get(&"trampled")), 0)
	var dmg := float(tr.call(&"damage_at", 1)) * Tuning.card_stampede_mult
	assert_almost_eq(_hp(foe), TOUGH - dmg, 0.01, "trampled once")
	var n: TeamMonster = (tr.call(&"nodes") as Array)[0]
	assert_gt(n.global_position.x, _me().x + 150.0, "the monster ran down the line")


func test_stampede_with_nobody_awake_the_hook_throws_as_usual() -> void:
	await _boot()
	_slot("trainer", 0)
	_slot("swarm", 1)
	var hook := _slot("grapple", 2)
	assert_true(hook.call(&"throw", Vector2.RIGHT))
	assert_eq(int(hook.get(&"stampedes")), 0)
	assert_true(is_instance_valid(hook.get(&"hook")))


func test_blade_dance_parries_in_the_slow_queue_strikes_that_chain_when_it_ends() -> void:
	await _boot()
	var k := _slot("katana", 0)
	var p := _slot("parry", 1)
	var slow := _slot("slow_motion", 2)
	var foe := await _foe(Vector2(140, 0))
	_tough(foe)
	slow.set(&"held", true)
	await wait_physics_frames(2)
	assert_true(slow.get(&"active"), "the slow runs")
	assert_true(k.call(&"dance_slowing"))
	await _shot(Vector2(30, 0), Vector2(-30, 0), foe.global_position)
	p.set(&"pressed", true)
	p.tick(DT)
	assert_eq(int(p.get(&"parries")), 1)
	assert_eq(int(p.get(&"dances")), 1, "the parry queues a strike")
	assert_eq(int(p.get(&"one_cuts")), 0, "BLADE DANCE wins over ONE CUT while slowed")
	assert_eq(int(k.get(&"strike_dashes")), 0)
	assert_eq((k.call(&"dance_queued") as Array).size(), 1)
	assert_almost_eq(_hp(foe), TOUGH, 0.01, "nothing lands in the slow")
	slow.set(&"held", false)
	await wait_physics_frames(6)
	assert_false(slow.get(&"active"))
	assert_eq(int(k.get(&"dance_hits")), 1, "the strike lands as the slow ends")
	var base := float(game.loadout().current().value(&"damage"))
	assert_almost_eq(_hp(foe), TOUGH - base * Tuning.card_dance_mult, 0.01)
	# Not slowed: ONE CUT as before.
	p.set(&"stance_left", 0.0)
	p.set(&"cool_left", 0.0)
	await _shot(Vector2(30, 0), Vector2(-30, 0), foe.global_position)
	p.set(&"pressed", true)
	p.tick(DT)
	assert_eq(int(p.get(&"one_cuts")), 1, "ONE CUT outside the slow")


func test_the_legendaries_play_the_showcase() -> void:
	await _boot(true)
	_slot("trainer", 0)
	_slot("swarm", 1)
	_slot("grapple", 3)
	assert_true(CardCombos.STAMPEDE in game.call_out_secrets())
	var ls := game.legend_show
	assert_true(ls.busy())
	ls.advance(0.0)
	assert_true(ls.on)
	assert_eq(ls.showing()["name"], CardCombos.STAMPEDE)
	ls.advance(LegendShow.T_END + 0.01)
	assert_false(ls.on)
	assert_true(game.buff_bar.has(CardCombos.STAMPEDE), "its gold chip docked")
	assert_true(game.card.has_combo(CardCombos.HIVE_MIND), "the pair inside it forms too")
