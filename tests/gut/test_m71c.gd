extends GutTest
## M71c (PLAN 0.16): the stage's ends. One elite, one fountain and one boss room in every
## stage, always solvable, never beside the start; the elite's key card and its slot; the boss
## door shut without the card and open with it; the station heals once; the boss has two
## phases, a tell for every attack (and Anticipation can read it) and dies into a reward that
## is never a slotted module and swaps on a full card; the terminal's prices, the rank cap and
## no overspending; the run ends from the terminal with its summary; the dev room flags.

var game: CardGame


func before_each() -> void:
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""


func after_each() -> void:
	if is_instance_valid(game):
		game.free()
	game = null
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	await wait_physics_frames(2)


func _rng(seed_n: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_n
	return r


func _boot(seed_n := 7, room := "") -> void:
	CardGame.next_seed = seed_n
	CardGame.next_room = room
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)


func _kill_all() -> void:
	for round_n in 3:
		for e in get_tree().get_nodes_in_group(&"enemy"):
			var h := Component.find(e, Health) as Health
			if h != null and not h.dead:
				h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))
		await wait_physics_frames(4)


func _go(side: String) -> void:
	game.player.global_position = StageRoom.door_gap(side).get_center() + Vector2(Stage.DIRS[side]) * 20.0
	await wait_physics_frames(3)


func _hurt(hearts_left: int) -> void:
	var h := Component.find(game.player, Health) as Health
	h.hp_ratio = float(hearts_left) / h.max_hp()


func _hearts() -> int:
	var h := Component.find(game.player, Health) as Health
	return ceili(h.hp() - 0.001)


func _key(code: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	return ev


func _boss() -> CardBoss:
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if e is CardBoss:
			return e
	return null


# --- the stage ---------------------------------------------------------------------------------

func test_200_stages_have_one_elite_one_fountain_one_boss_and_can_be_finished() -> void:
	for seed_n in range(1, 201):
		var big := seed_n % 2 == 0
		StageRoom.set_size(33 if big else 27, 21 if big else 18)
		var s := StageGen.generate(_rng(seed_n))
		var kinds := {}
		for r in s.rooms:
			kinds[r.kind] = int(kinds.get(r.kind, 0)) + 1
		assert_eq(kinds.get(StageRoom.ELITE, 0), 1, "seed %d: one elite room" % seed_n)
		assert_eq(kinds.get(StageRoom.FOUNTAIN, 0), 1, "seed %d: one fountain" % seed_n)
		assert_eq(kinds.get(StageRoom.BOSS, 0), 1, "seed %d: one boss room" % seed_n)
		assert_eq(s.rooms[s.elite].kind, StageRoom.ELITE)
		assert_eq(s.rooms[s.fountain].kind, StageRoom.FOUNTAIN)
		assert_eq(s.rooms[s.boss].kind, StageRoom.BOSS)
		assert_true(s.solvable(), "seed %d: the key is reached without the boss door, then the boss" % seed_n)
		assert_false(s.linked(s.start, s.elite), "seed %d: the elite is not beside the start" % seed_n)
		assert_false(s.linked(s.start, s.boss), "seed %d: the boss is not beside the start" % seed_n)
		var boss := s.rooms[s.boss]
		assert_eq(boss.doors.size(), 1, "seed %d: one door into the boss room: the boss door" % seed_n)
		assert_ne(boss.exit_side, "", "and a way out to the terminal")
		assert_false(boss.doors.has(boss.exit_side))
		var gate := s.gate()
		assert_eq(gate.size(), 2)
		assert_eq(int(s.rooms[int(gate[0])].doors[gate[1]]), s.boss, "the gate is the door that leads to the boss")
		assert_gt(s.path(s.start, s.elite, s.boss).size(), 0, "the elite is reached with the boss room closed")
		assert_gt(s.path(s.start, s.fountain, s.boss).size(), 0, "the fountain too")
		assert_eq(String(boss.spawns[0][0]), "boss")
		assert_eq(String(s.rooms[s.elite].spawns[0][0]), "elite")
		assert_eq(s.rooms[s.elite].spawns.size(), 1 + Tuning.card_elite_adds, "the elite and its adds")
		assert_eq(s.rooms[s.fountain].spawns.size(), 0, "nothing fights in the fountain")
		assert_eq(StageGen.generate(_rng(seed_n)).text(), s.text(), "seed %d: the same stage again" % seed_n)


func test_minimap_shows_a_special_room_only_once_it_is_seen_and_the_lock() -> void:
	var s := StageGen.generate(_rng(7))
	var cells: Array = []
	var kinds: Array = []
	for r in s.rooms:
		cells.append(r.cell)
		kinds.append(r.kind)
	var gate := [int(s.gate()[0]), s.boss]
	var all: Array = range(s.rooms.size())
	var blind := KitProps.minimap(4, 3, cells, kinds, s.links, 0, [0], 1, [], gate, false, false).img.get_data()
	var seen := KitProps.minimap(4, 3, cells, kinds, s.links, 0, [0], 1, all, gate, false, false).img.get_data()
	var open := KitProps.minimap(4, 3, cells, kinds, s.links, 0, [0], 1, all, gate, true, false).img.get_data()
	var held := KitProps.minimap(4, 3, cells, kinds, s.links, 0, [0], 1, all, gate, false, true).img.get_data()
	assert_ne(blind, seen, "seen rooms wear their icons")
	assert_ne(seen, open, "the lock is drawn while the boss door is shut")
	assert_ne(seen, held, "the map's key slot fills")
	s.rooms[s.start].visited = true
	assert_true(s.seen(s.start))
	assert_false(s.seen(s.boss), "the boss room is not beside the start: unseen at first")


func test_weapon_cards_and_pick_cards_draw_the_rank_cap() -> void:
	assert_eq(KitCard.RANK_PIPS, Tuning.card_rank_cap, "a pip per rank of the card run's cap")
	await _boot()
	assert_eq(int(game.tower.card(0)["pips"]), Tuning.card_rank_cap)
	assert_ne(KitTower.weapon_card("pistol", true, 1, 1, 6, 6, false, 3).img.get_data(),
			KitTower.weapon_card("pistol", true, 1, 1, 6, 6, false, 4).img.get_data())


# --- the elite and the key ---------------------------------------------------------------------

func test_the_elite_drops_the_key_card_and_the_slot_fills() -> void:
	await _boot(7, "elite")
	RunState.invincible = true
	game.card.slot_in("gold")
	assert_eq(game.room().kind, StageRoom.ELITE)
	var elite: Node = null
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if e.get(&"card_elite") == true:
			elite = e
	assert_not_null(elite, "the elite is in its room")
	assert_eq(game.enemies_left(), 1 + Tuning.card_elite_adds)
	assert_eq((elite.get_node(^"Kit") as KitActor).look, "elite", "it wears the kit's elite sprite")
	game.card.each(&"on_enemy_spawned", [elite])
	assert_false(elite.has_meta(&"card_gold"), "Gold never gilds the elite")
	assert_gt((Component.find(elite, Health) as Health).max_hp(), Tuning.chaser_hp * 3.0, "tougher")
	assert_eq(game.key, &"none")
	assert_false(game.hud.key)
	(Component.find(elite, Health) as Health).kill(DamageInfo.make(999.0, &"projectile", &"player", Vector2.ZERO))
	assert_eq(game.key, &"floor", "it drops the key card")
	await wait_physics_frames(3)
	var cards := 0
	for p in get_tree().get_nodes_in_group(&"pickup"):
		if StringName(p.get(&"weapon_id")) == CardGame.KEY:
			cards += 1
			assert_eq((p.get_node(^"Kit") as KitActor).look, "keycard")
	assert_eq(cards, 1, "one key card on the floor")
	var bits := game.bits
	EventBus.pickup_taken.emit(&"gem", CardGame.KEY)
	await wait_physics_frames(2)
	assert_eq(game.key, &"held")
	assert_true(game.hud.key, "the HUD's slot holds it")
	assert_eq(game.bits, bits, "the card is not a bit")


func test_a_key_card_left_on_the_floor_waits_in_the_elite_room() -> void:
	await _boot(7, "elite")
	RunState.invincible = true
	await _kill_all()
	assert_eq(game.key, &"floor")
	var side: String = game.room().doors.keys()[0]
	game.player.global_position = Vector2(-4000, -4000)   # nothing is picked up on the way
	await wait_physics_frames(2)
	if game.key == &"held":
		pass_test("the card flew to the player first")
		return
	game.enter_room(int(game.room().doors[side]), Stage.OPPOSITE[side])
	await wait_physics_frames(3)
	game.enter_room(game.stage.elite, side)
	await wait_physics_frames(3)
	var cards := 0
	for p in get_tree().get_nodes_in_group(&"pickup"):
		cards += int(StringName(p.get(&"weapon_id")) == CardGame.KEY)
	assert_eq(cards, 1, "it is still there")


# --- the boss door -----------------------------------------------------------------------------

func test_the_boss_door_is_shut_without_the_key_and_opens_with_it() -> void:
	await _boot()
	var gate := game.stage.gate()
	var before := game.stage.rooms[int(gate[0])]
	var side := String(gate[1])
	before.cleared = true
	game.enter_room(before.index, "")
	await wait_physics_frames(2)
	assert_true(game.room_view.door_shut(side), "the boss door is a wall")
	assert_eq(game.room_view.door_kind(side), "boss")
	assert_false(game.try_door(side), "no key: it stays shut")
	assert_eq(game.locked_bumps, 1)
	assert_true(game.room_view.shaking(side), "the door shakes")
	assert_true(game.hud.key_wanted(), "and the key slot asks for the card")
	await _go(side)
	assert_eq(game.current, before.index, "nobody walks through a shut door")
	assert_false(game.stage.boss_open)
	game.key = &"held"
	assert_true(game.try_door(side), "with the card it opens")
	assert_eq(game.key, &"used", "and takes the card")
	assert_true(game.stage.boss_open)
	assert_false(game.room_view.door_shut(side))
	game._door_hold = 0
	await _go(side)
	assert_eq(game.current, game.stage.boss, "the way to the boss")
	assert_not_null(_boss())
	await wait_physics_frames(2)
	assert_true(game.hud.boss_bar_shown(), "its bar is up")
	for s: String in game.room().sides():
		assert_true(game.room_view.door_shut(s), "the arena is sealed while it lives")


func test_reduce_flashing_stops_the_shake_and_the_glitch() -> void:
	await _boot(7, "boss")
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	game.room_view.glitch()
	assert_false(game.room_view.glitching())
	game.room_view.shake_door("n")
	assert_false(game.room_view.shaking("n"))
	var b := _boss()
	b.glitch = 1.0
	await wait_physics_frames(2)
	assert_eq((b.get_node(^"Kit") as KitActor).glitch, 0.0, "the boss is drawn whole")
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	game.room_view.glitch()
	assert_true(game.room_view.glitching())


# --- the fountain ------------------------------------------------------------------------------

func test_the_fountain_heals_once_a_stage() -> void:
	await _boot(7, "fountain")
	assert_eq(game.room().kind, StageRoom.FOUNTAIN)
	assert_eq(game.enemies_left(), 0, "no enemy in the fountain")
	assert_not_null(game.station)
	game.player.global_position = game.station.position + Vector2(0, 60)
	await wait_physics_frames(2)
	assert_true(game.station_near())
	assert_true(game.station.cap_shown(), "the E cap shows")
	var full := _hearts()
	game.press(&"interact")
	assert_false(game.stage.fountain_used, "full hearts: it keeps its charge")
	_hurt(1)
	assert_eq(_hearts(), 1)
	game.press(&"interact")
	assert_eq(_hearts(), full, "a full heal")
	assert_true(game.stage.fountain_used)
	assert_true(game.station.used)
	assert_false(game.station_near(), "it has gone dark")
	_hurt(1)
	game.press(&"interact")
	assert_false(game.use_station())
	assert_eq(_hearts(), 1, "once a stage")
	var side: String = game.room().doors.keys()[0]
	game.enter_room(int(game.room().doors[side]), Stage.OPPOSITE[side])
	await wait_physics_frames(3)
	game.enter_room(game.stage.fountain, side)
	assert_true(game.station.used, "still dark after coming back")
	assert_eq(game.station.frame(), 2)


# --- the boss ----------------------------------------------------------------------------------

func test_the_boss_has_two_phases_and_a_tell_for_every_attack() -> void:
	await _boot(7, "boss")
	RunState.invincible = true
	game.card.slot_in("anticipation")
	var b := _boss()
	assert_not_null(b)
	assert_false(b.has_meta(&"card_gold"))
	assert_true(b.card_plain, "Gold never gilds the boss")
	assert_eq((b.get_node(^"Kit") as KitActor).look, "boss")
	var marks := game.world.find_child("TellMarks", true, false) as TellMarks
	if marks == null:
		for n in game.find_children("*", "Node2D", true, false):
			if n is TellMarks:
				marks = n
	var told := {}       # attack -> a tell was exposed while it was telegraphed
	var stated := {}     # attack -> Anticipation's marks read it
	var h := Component.find(b, Health) as Health
	for i in 2400:
		await wait_physics_frames(1)
		if not is_instance_valid(b):
			break
		if b.act == CardBoss.Act.TELL:
			for t in b.card_tells():
				if StringName(t["attack"]) == b.attack:
					told[b.attack] = true
			if marks != null:
				for t in marks.stated():
					stated[StringName(t["attack"])] = true
		if b.phase == 1 and b.attacks_done.has(CardBoss.RING) and b.attacks_done.has(CardBoss.CHARGE) and b.attacks_done.has(CardBoss.BUGS) \
				and h.hp_ratio > Tuning.card_boss_phase2:
			h.hp_ratio = Tuning.card_boss_phase2 - 0.05
		if b.phase == 2 and b.attacks_done.has(CardBoss.CORRUPT):
			break
	assert_eq(b.phase, 2, "under %d%% it shifts to phase 2" % int(Tuning.card_boss_phase2 * 100.0))
	assert_eq((b.get_node(^"Kit") as KitActor).look, "boss2", "and wears its cracked sprite")
	for a in CardBoss.ATTACKS:
		assert_true(b.attacks_done.has(a), "it used %s" % a)
		assert_true(told.has(a), "%s had a tell" % a)
		assert_true(stated.has(a), "Anticipation's marks read %s" % a)
	for i in b.attacks_done.size():
		assert_true(b.tells_shown.has(b.attacks_done[i]), "no attack without its tell")
	assert_gte(b.tells_shown.size(), b.attacks_done.size())
	assert_not_null(marks, "the Anticipation module's marks are up")
	# It dies: glitch-out, bits, then the reward.
	var bits_before := RunState.count(&"pickup") + RunState.pending_count(&"pickup")
	h.kill(DamageInfo.make(9999.0, &"projectile", &"player", Vector2.ZERO))
	assert_true(game.boss_dead)
	await wait_physics_frames(4)
	assert_eq(game.enemies_left(), 0, "what it called goes with it")
	assert_true(game.room().cleared)
	assert_gte(RunState.count(&"pickup") + RunState.pending_count(&"pickup"), bits_before + 1, "it bursts into bits")
	assert_false(game.hud.boss_bar_shown())
	for s: String in game.room().sides():
		assert_false(game.room_view.door_shut(s), "the arena unseals")
	assert_true(game.offer.is_empty(), "the reward waits for the glitch-out")
	await wait_physics_frames(110)
	assert_eq(String(game.offer.get("flavour", "")), "boss", "then the reward floats in the arena")
	assert_eq(String(game.offer["id"]), game.reward)
	assert_false(game.card.has(game.reward), "never a module already slotted")
	assert_true(CardModules.has(game.reward))


func test_the_boss_shrugs_hits_off_while_it_shifts() -> void:
	await _boot(7, "boss")
	RunState.invincible = true
	var b := _boss()
	var h := Component.find(b, Health) as Health
	h.hp_ratio = Tuning.card_boss_phase2 - 0.01
	await wait_physics_frames(2)
	assert_eq(b.act, CardBoss.Act.SHIFT)
	var was := h.hp_ratio
	h.take(DamageInfo.make(5.0, &"projectile", &"player", Vector2.ZERO))
	assert_eq(h.hp_ratio, was)
	assert_eq(b.glitch, 1.0, "it tears itself open")


func test_the_reward_is_an_unslotted_module_and_swaps_on_a_full_card() -> void:
	await _boot(11, "boss")
	RunState.invincible = true
	for id: String in ["booster", "slow_motion", "gold", "level_up"]:
		game.card.slot_in(id)
	var again := _rng(1)
	again.state = RunState.pick_rng.state
	var h := Component.find(_boss(), Health) as Health
	h.kill(DamageInfo.make(9999.0, &"projectile", &"player", Vector2.ZERO))
	await wait_physics_frames(120)
	assert_ne(RunState.pick_rng.state, again.state, "the reward is drawn from pick_rng")
	assert_true(CardModules.has(game.reward) and not game.card.has(game.reward), "one the card does not hold: %s" % game.reward)
	# Walking out leaves it there.
	var side: String = game.room().doors.keys()[0]
	var back := int(game.room().doors[side])
	game.enter_room(back, Stage.OPPOSITE[side])
	await wait_physics_frames(3)
	assert_true(game.offer.is_empty())
	var kept := game.reward
	game.enter_room(game.stage.boss, side)
	assert_eq(String(game.offer.get("id", "")), kept, "the same reward waits")
	game.player.global_position = game.offer_spot
	game.press(&"interact")
	assert_eq(game.panels.mode, &"swap", "a full card: the swap")
	assert_false(game.reward_taken)
	game._on_swap_chosen(2)
	assert_true(game.card.has(kept))
	assert_false(game.card.has("gold"))
	assert_true(game.reward_taken)
	assert_false(get_tree().paused)
	game.enter_room(back, Stage.OPPOSITE[side])
	await wait_physics_frames(3)
	game.enter_room(game.stage.boss, side)
	assert_true(game.offer.is_empty(), "taken: it does not come back")


# --- the terminal ------------------------------------------------------------------------------

func test_the_way_out_of_the_boss_room_opens_the_terminal() -> void:
	await _boot(7, "boss")
	RunState.invincible = true
	var out := game.room().exit_side
	await _go(out)
	assert_false(game.terminal.is_open, "sealed while the boss lives")
	(Component.find(_boss(), Health) as Health).kill(DamageInfo.make(9999.0, &"projectile", &"player", Vector2.ZERO))
	await wait_physics_frames(4)
	game._door_hold = 0
	await _go(out)
	assert_true(game.terminal.is_open)
	assert_true(get_tree().paused, "the run waits behind it")
	assert_eq(game.ended, &"")


func test_terminal_ranks_cost_more_each_rank_and_stop_at_the_cap() -> void:
	await _boot(7, "terminal")
	var t := game.terminal
	assert_true(t.is_open)
	var lo := game.loadout()
	assert_eq(t.rows().size(), 3, "the pistol, the weapon for the empty slot, the heart")
	var w := lo.slots[0]
	assert_eq(w.rank, 1)
	game.bits = Tuning.card_term_rank_price - 1
	assert_false(t.buy(0), "one bit short")
	assert_eq(w.rank, 1)
	assert_eq(game.bits, Tuning.card_term_rank_price - 1, "nothing is spent")
	game.bits = 1000
	assert_true(t.buy(0))
	assert_eq(w.rank, 2)
	assert_eq(game.bits, 1000 - Tuning.card_term_rank_price)
	assert_eq(int(t.rows()[0]["price"]), Tuning.card_term_rank_price * 2, "the next rank costs more")
	assert_true(t.buy(0))
	assert_true(t.buy(0))
	assert_true(t.buy(0))
	assert_eq(w.rank, Tuning.card_rank_cap, "M71c.1: the card run's cap is 5")
	assert_eq(game.bits, 1000 - Tuning.card_term_rank_price * (1 + 2 + 3 + 4))
	assert_eq(int(t.rows()[0]["price"]), -1, "at the cap: nothing to buy")
	assert_false(t.buy(0))
	assert_eq(w.rank, Tuning.card_rank_cap, "never past the cap")
	assert_eq(game.bits, 1000 - Tuning.card_term_rank_price * 10)
	assert_true(game.tower.gold_card(0), "the maxed weapon's card is gold")


func test_terminal_heal_and_module() -> void:
	await _boot(7, "terminal")
	var t := game.terminal
	var heal := t.rows().size() - 1
	game.bits = 500
	assert_false(t.buy(heal), "no heart missing")
	assert_eq(game.bits, 500)
	_hurt(1)
	assert_true(t.buy(heal))
	assert_eq(_hearts(), 2)
	assert_eq(game.bits, 500 - Tuning.card_term_heal_price)
	assert_ne(t.module_id, "")
	assert_false(game.card.has(t.module_id), "the socket's module is not a slotted one")
	game.bits = Tuning.card_term_module_price - 1
	assert_false(t.buy(t.module_index()))
	assert_false(game.card.has(t.module_id))
	game.bits = Tuning.card_term_module_price
	assert_true(t.click(t.item_rect(t.module_index()).get_center()), "the mouse buys too")
	assert_true(game.card.has(t.module_id))
	assert_eq(game.bits, 0)
	assert_true(t.module_sold)
	game.bits = 500
	assert_false(t.buy(t.module_index()), "one module a visit")
	assert_eq(game.bits, 500)


func test_terminal_module_on_a_full_card_goes_through_the_swap() -> void:
	await _boot(7, "terminal")
	var t := game.terminal
	var others: Array[String] = []
	for id in CardModules.ids():
		if id != t.module_id and others.size() < 4:
			others.append(id)
			game.card.slot_in(id)
	assert_true(game.card.full())
	game.bits = 80
	assert_true(t.buy(t.module_index()))
	assert_eq(game.panels.mode, &"swap")
	assert_eq(game.bits, 80, "nothing is spent before a bay is chosen")
	game.close_swap()
	assert_eq(game.bits, 80, "cancel: no charge")
	assert_false(game.card.has(t.module_id))
	assert_true(t.is_open)
	assert_true(get_tree().paused, "the terminal still holds the run")
	t.buy(t.module_index())
	game._on_swap_chosen(1)
	assert_true(game.card.has(t.module_id))
	assert_false(game.card.has(others[1]))
	assert_eq(game.bits, 80 - Tuning.card_term_module_price)
	assert_true(t.module_sold)


func test_deploy_ends_the_run_with_its_summary() -> void:
	await _boot(7, "terminal")
	game.stage_no = Tuning.card_stages   # M73: the last stage's terminal
	game.card.slot_in("gold")
	game.rooms_cleared = 6
	game.kills = 31
	game.bits_found = 77
	game.play_msec = 125000
	assert_true(game.terminal.key(_key(KEY_1 + game.terminal.deploy_index())))
	assert_eq(game.ended, &"clean")
	assert_false(game.terminal.is_open)
	assert_true(get_tree().paused)
	var sum := game.summary()
	assert_eq(int(sum["rooms"]), 6)
	assert_eq(int(sum["kills"]), 31)
	assert_eq(int(sum["bits"]), 77)
	assert_eq(sum["modules"], ["gold"])
	assert_eq(int(sum["seconds"]), 125)
	var rows := game.end_rows()
	assert_true("ROOMS CLEANED 6" in rows)
	assert_true("BUGS REMOVED 31" in rows)
	assert_true("BITS FOUND 77" in rows)
	assert_true("TIME 2:05" in rows)
	assert_true("MODULES 1" in rows)


# --- the dev aids ------------------------------------------------------------------------------

func test_the_dev_room_flags() -> void:
	assert_eq(CardGame.DEV_ROOMS, ["elite", "fountain", "door", "boss", "terminal"] as Array[String])
	await _boot(5, "elite")
	assert_eq(game.current, game.stage.elite)
	game.free()
	await _boot(5, "fountain")
	assert_eq(game.current, game.stage.fountain)
	game.free()
	await _boot(5, "door")
	assert_eq(game.current, int(game.stage.gate()[0]), "the room before the boss door")
	assert_eq(game.key, &"held", "with the key card")
	assert_eq(game.enemies_left(), 0)
	game.free()
	await _boot(5, "boss")
	assert_eq(game.current, game.stage.boss)
	assert_not_null(_boss())
	game.free()
	await _boot(5, "terminal")
	assert_true(game.terminal.is_open)
	assert_gt(game.bits, 0, "with bits to spend")
	RunState.clear_pauses()
	game.free()
	await _boot(5)
	assert_eq(game.current, game.stage.start, "no flag: the start room")
	assert_false(game.dev_room("nowhere"))


# --- M71c.1: the held gun, the pistol alone, the pack, the level, the reel ------------------------

var _shots: Array[Node] = []


func _on_fired(p: Node) -> void:
	_shots.append(p)


func test_the_gun_art_snaps_to_16_directions_and_the_shot_keeps_the_exact_aim() -> void:
	await _boot()
	var kit := game.player.get_node(^"Kit") as KitActor
	await wait_process_frames(2)
	_shots = []
	EventBus.projectile_fired.connect(_on_fired)
	for angle: float in [0.37, 2.9, -1.33]:
		var aim := Vector2.from_angle(angle)
		assert_eq(kit.gun, "pistol", "the weapon in hand is drawn apart from the body")
		kit.aim = aim   # what the game copies from the input every frame
		var idx := kit.gun_index()
		assert_eq(idx, KitGuns.dir_index(aim))
		assert_gt(absf(angle_difference(KitGuns.dir_of(idx).angle(), angle)), 0.01, "the art is snapped: not the aim's angle")
		assert_lt(absf(angle_difference(KitGuns.dir_of(idx).angle(), angle)), TAU / 32.0 + 0.001, "to the nearest of 16")
		assert_lt((kit.gun_tip() - aim * kit.gun_out()).length(), kit.px, "the barrel's tip sits on the aim line, to the art pixel")
		assert_gt(kit.gun_out(), 30.0, "held out of the body's silhouette")
		var w := game.loadout().current()
		w.ready_in = 0.0
		var n := _shots.size()
		assert_true(game.loadout().try_fire(aim))
		assert_eq(_shots.size(), n + 1)
		var shot := _shots[n] as Node2D
		var vel: Vector2 = shot.get(&"velocity")
		assert_almost_eq(vel.angle(), angle, 0.0001, "the shot flies along the exact aim")
		var off := shot.global_position - game.player.global_position
		assert_almost_eq(off.normalized().cross(aim), 0.0, 0.001, "and is born on the aim line")
		assert_almost_eq(off.length(), 26.0, 1.5, "near the muzzle (Shooter's offset, unchanged)")
		assert_lt(off.length(), kit.gun_out() + 0.1, "never ahead of the barrel")
		# The muzzle flash sits at the barrel's tip on the aim side (it once always sat to the right:
		# the shot's rotation is not set yet when the flash is placed).
		var flash: KitFx = null
		for c in game.world.get_children():
			if c is KitFx:
				flash = c
		assert_not_null(flash, "a muzzle flash")
		if flash != null:
			var f := flash.global_position - game.player.global_position
			assert_gt(f.normalized().dot(aim), 0.98, "the flash is where the gun points")
			assert_almost_eq(angle_difference(flash.rotation, angle), 0.0, 0.001, "and turned along the aim")
			flash.free()
	EventBus.projectile_fired.disconnect(_on_fired)


func test_held_guns_are_drawn_for_every_weapon_and_never_upside_down() -> void:
	for id: StringName in [&"pistol", &"shotgun", &"revolver", &"launcher", &"laser"] as Array[StringName]:
		var kind := KitGuns.kind_of(String(id))
		assert_eq(kind, String(id), "%s has its own drawing" % id)
		assert_gt(KitGuns.big(kind).count(), 60, "%s: a card drawing" % id)
		var seen := {}
		for i in KitGuns.DIRS:
			var h := KitGuns.held(kind, i)
			seen[(h["buf"] as KitBuf).img.get_data()] = true
			assert_gt((h["buf"] as KitBuf).count(), 20)
		assert_gt(seen.size(), 12, "%s: the directions differ" % id)
		# The left half is the right half mirrored.
		for i: int in [0, 1, 2, 3, 13, 14, 15]:
			var right := KitGuns.held(kind, i)
			var left := KitGuns.held(kind, posmod(8 - i, 16))
			assert_eq((left["buf"] as KitBuf).img.get_data(), (right["buf"] as KitBuf).flip_x().img.get_data(), "%s %d" % [id, i])
	assert_true(KitGuns.behind(12), "aiming up: the gun is behind the body")
	assert_false(KitGuns.behind(4))
	assert_false(KitGuns.behind(0))
	assert_eq(KitGuns.dir_index(Vector2.RIGHT), 0)
	assert_eq(KitGuns.dir_index(Vector2.DOWN), 4)
	assert_eq(KitGuns.dir_index(Vector2.UP), 12)


func test_key_cap_letters_are_centred_with_a_pixel_of_cap_above_and_below() -> void:
	for ch: String in ["F", "R", "S", "E", "Q", "W", "1", "2", "3", "4", "5", "6", "7", "8", "9", "0"]:
		var g := KitCard.key_buf(ch, false)
		assert_eq(Vector2i(g.w, g.h), KitCard.KEY)
		var lo := Vector2i(99, 99)
		var hi := Vector2i(-1, -1)
		for y in range(1, 10):
			for x in range(1, 8):
				if g.at(x, y) == KitArt.ink():
					lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
					hi = Vector2i(maxi(hi.x, x), maxi(hi.y, y))
		assert_gt(hi.x, 0, "%s is drawn" % ch)
		assert_gte(lo.y, 2, "%s: a pixel of cap above" % ch)
		assert_lte(hi.y, 8, "%s: a pixel of cap below" % ch)
		assert_gte(lo.x, 2, "%s: a pixel of cap left" % ch)
		assert_lte(hi.x, 6, "%s: a pixel of cap right" % ch)
		assert_lte(absi((lo.x - 1) - (7 - hi.x)), 1, "%s is centred" % ch)


func test_the_boss_door_threshold_sits_on_the_floor_line() -> void:
	for th: int in [16, 32]:
		var b := KitArt._gate(th, "boss")
		var jamb := b.at(1, th - 1)
		for x in range(4, 28):
			assert_eq(b.at(x, th - 1), KitArt.c("gold", 0), "th %d x %d: the threshold reaches the bottom row" % [th, x])
			assert_eq(b.at(x, th - 4), KitArt.c("gold", 4), "its lit edge")
		assert_true(jamb.a > 0.0)
	for side: String in KitArt.SIDES:
		assert_gt(KitArt.door(side, "boss").count(), 200)


func test_a_pack_is_new_weapons_only() -> void:
	await _boot()
	game.card.slot_in("booster")
	var m := game.card.module("booster")
	var lo := game.loadout()
	for round_n in 12:
		if round_n == 4:
			lo.give(&"laser")
		if round_n == 8:
			lo.upgrade(&"pistol")
		var cards: Array[Dictionary] = m.call(&"deal")
		assert_eq(cards.size(), 3)
		var ids := {}
		for c in cards:
			assert_eq(String(c["kind"]), "new", "never a rank-up")
			assert_null(lo.held(c["id"]), "never a held weapon")
			ids[c["id"]] = true
		assert_eq(ids.size(), 3, "three different weapons")


func test_a_pack_into_a_full_hand_asks_for_the_slot_and_carries_its_rank() -> void:
	await _boot()
	game.card.slot_in("booster")
	var m := game.card.module("booster")
	var lo := game.loadout()
	lo.give(&"shotgun")
	lo.set_weapon(&"shotgun", 3)
	m.set(&"packs", 3)
	# The opening: a key during it only ends it.
	assert_true(m.call(&"open"))
	assert_true(game.panels.opening())
	assert_eq(game.panels.phase(), "rise")
	game.panels.time_shift = 300
	assert_eq(game.panels.phase(), "shake")
	game.panels.time_shift = 450
	assert_eq(game.panels.phase(), "tear")
	game.panels.time_shift = 600
	assert_eq(game.panels.phase(), "fan")
	game.panels.time_shift = 0
	assert_true(game.panels.key(_key(KEY_1)), "a key skips the opening")
	assert_false(game.panels.opening())
	assert_eq(game.panels.mode, &"pick", "and takes nothing")
	assert_lt(CardPanels.OPEN, 0.85, "the opening is short")
	# Esc: the pack is spent, the hand is as it was.
	game.panels.key(_key(KEY_ESCAPE))
	assert_eq(game.panels.mode, &"")
	assert_false(get_tree().paused)
	assert_eq(int(m.get(&"packs")), 2)
	assert_eq([String(lo.slots[0].def.id), String(lo.slots[1].def.id)], ["pistol", "shotgun"])
	# Both slots full: the card asks which weapon it replaces.
	assert_true(m.call(&"open"))
	game.panels.skip_open()
	var gun := String(game.panels.cards[1]["gun"])
	game.panels.key(_key(KEY_2))
	assert_eq(game.panels.mode, &"replace")
	assert_true(game.tower.replace_on, "the tower's weapon cards ask")
	assert_true(get_tree().paused)
	assert_eq(String(lo.slots[1].def.id), "shotgun", "nothing yet")
	game.panels.key(_key(KEY_2))
	assert_eq(game.panels.mode, &"")
	assert_false(game.tower.replace_on)
	assert_false(get_tree().paused)
	assert_eq(String(lo.slots[1].def.id), gun, "slot 2 holds the new weapon")
	assert_eq(lo.slots[1].rank, 1, "M71c.2: at the stage's rank (stage 1), not the replaced weapon's")
	assert_eq(String(lo.slots[0].def.id), "pistol")
	assert_eq(lo.slots[0].rank, 1)
	# Esc at the slot question: skipped too.
	assert_true(m.call(&"open"))
	game.panels.skip_open()
	game.panels.key(_key(KEY_1))
	assert_eq(game.panels.mode, &"replace")
	game.panels.key(_key(KEY_ESCAPE))
	assert_eq(game.panels.mode, &"")
	assert_eq([String(lo.slots[0].def.id), String(lo.slots[1].def.id)], ["pistol", gun])
	assert_eq(int(m.get(&"packs")), 0)
	# reduce_flashing: no opening, the cards fade in.
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	m.set(&"packs", 1)
	assert_true(m.call(&"open"))
	assert_eq(game.panels.phase(), "fade")
	game.panels.time_shift = 200
	assert_eq(game.panels.phase(), "")
	game.panels.time_shift = 0
	game.panels.skip_open()
	game.panels.key(_key(KEY_ESCAPE))


func test_a_level_ranks_only_the_chosen_weapon_and_never_offers_a_maxed_one() -> void:
	await _boot()
	game.card.slot_in("level_up")
	var m := game.card.module("level_up")
	var lo := game.loadout()
	lo.give(&"shotgun")
	lo.set_weapon(&"pistol", Tuning.card_rank_cap)
	assert_true(game.tower.gold_card(0), "a maxed weapon's card is gold")
	assert_false(game.tower.gold_card(1))
	assert_ne(KitTower.weapon_card("pistol", true, 1, 5, 6, 6, false, 5, true).img.get_data(),
			KitTower.weapon_card("pistol", true, 1, 5, 6, 6, false, 5, false).img.get_data(), "gold is drawn")
	var opts: Array[Dictionary] = m.call(&"deal")
	assert_eq(opts.size(), 2, "the shotgun's rank and the tile")
	assert_eq(String(opts[0]["id"]), "shotgun")
	assert_eq(String(opts[1]["kind"]), "hp")
	m.set(&"waiting", 3)
	await wait_physics_frames(2)
	assert_eq(game.panels.mode, &"level")
	assert_true(get_tree().paused)
	assert_eq(game.tower.level_opts["slots"], [false, true] as Array[bool])
	assert_false(game.panels.key(_key(KEY_1)), "the maxed pistol is not an answer")
	assert_eq(game.panels.mode, &"level")
	assert_true(game.panels.key(_key(KEY_2)))
	assert_eq(lo.slots[1].rank, 2, "the chosen weapon ranks up")
	assert_eq(lo.slots[0].rank, Tuning.card_rank_cap, "the other does not move")
	assert_true(game.tower.sweeping(1), "the band across its card")
	assert_true(game.tower.level_opts.is_empty())
	assert_false(get_tree().paused)
	# The tile: +1 heart; a click on a card works too.
	await wait_physics_frames(2)
	assert_eq(game.panels.mode, &"level", "the next level asks in turn")
	var h := Component.find(game.player, Health) as Health
	var max_hp := h.max_hp()
	# M71c.2: the tile is in the game view, right under the hearts row.
	assert_eq(game.panels.tile, "hp")
	var tile := game.panels.tile_rect()
	var hearts := game.hud.position + Vector2(ViewHud.HEARTS_AT)
	assert_between(tile.position.y - hearts.y, 10.0, 16.0, "directly under the hearts")
	assert_almost_eq(tile.position.x, hearts.x, 3.0)
	assert_gt(tile.position.x, float(KitTower.W), "in the game view, not on the tower")
	assert_eq(game.tower.opt_at(tile.get_center()), -1)
	assert_ne(KitCard.level_tile("hp", false).img.get_data(), KitCard.level_tile("boost", false).img.get_data())
	assert_eq(game.tower.opt_at(game.tower.card_rect(0).get_center()), -1, "the gold card is not clickable")
	assert_eq(game.tower.opt_at(game.tower.card_rect(1).get_center()), 1)
	game.panels.key(_key(KEY_3))
	assert_eq(h.max_hp(), max_hp + 1.0)
	assert_eq(lo.slots[1].rank, 2)
	# A click on the tile answers too.
	m.set(&"waiting", int(m.get(&"waiting")) + 1)
	await wait_physics_frames(2)
	assert_eq(game.panels.mode, &"level")
	game.panels.hover(game.panels.tile_rect().get_center())
	assert_true(game.panels.tile_hot)
	assert_true(game.panels.click(game.panels.tile_rect().get_center()))
	assert_eq(h.max_hp(), max_hp + 2.0)
	assert_eq(game.panels.mode, &"")
	# Everything maxed and the hearts at their cap: it still asks, with the damage tile.
	lo.set_weapon(&"shotgun", Tuning.card_rank_cap)
	h.base_max_hp = float(Tuning.card_hearts_cap)
	opts = m.call(&"deal")
	assert_eq(opts.size(), 1)
	assert_eq(String(opts[0]["kind"]), "boost")
	await wait_physics_frames(2)
	assert_eq(game.panels.mode, &"level")
	assert_eq(game.panels.tile, "boost", "the damage tile stays under the hearts")
	game.panels.key(_key(KEY_3))
	assert_eq(lo.boost, 1)
	assert_eq(lo.slots[1].rank, Tuning.card_rank_cap, "never past the cap")
	# Gold's seven on a maxed weapon is a no-op, not a crash.
	assert_false(lo.upgrade(&"pistol"))


func test_rank_five_is_the_deep_curve_in_the_card_run_only() -> void:
	await _boot()
	var lo := game.loadout()
	assert_eq(lo.rank_cap, 5)
	assert_eq(lo.curve, WeaponCurve.DEEP)
	assert_eq(Loadout.MAX_RANK, 3, "the old game's cap is untouched")
	var w := lo.slots[0]
	var base := float(w.value(&"damage"))
	lo.set_weapon(&"pistol", 2)
	assert_almost_eq(float(lo.slots[0].value(&"damage")), base, 0.001, "rank 2: a mechanic, no damage")
	lo.set_weapon(&"pistol", 3)
	assert_almost_eq(float(lo.slots[0].value(&"damage")), base * 1.5, 0.001, "rank 3: damage x1.5")
	lo.set_weapon(&"pistol", 5)
	assert_almost_eq(float(lo.slots[0].value(&"damage")), base * 2.0, 0.001, "rank 5: damage x2")
	lo.set_weapon(&"pistol", 9)
	assert_eq(lo.slots[0].rank, 5)


func test_the_reel_pops_over_the_kill_and_its_result_goes_where_it_applies() -> void:
	await _boot()
	game.card.slot_in("gold")
	var at := StageRoom.floor_rect().get_center()
	var coin := game.reel_pop(at, 0, "+3")
	assert_eq(coin.to, game.hud.position + Vector2(game.hud.bits_at()) + Vector2(8, 5), "bits fly to the count")
	assert_eq(game.reel_pop(at, 2, "+6").to, coin.to)
	var heart := game.reel_pop(at, 3, "+1")
	assert_lt(heart.to.x, coin.to.x, "a heart flies to the hearts")
	assert_eq(game.reel_pop(at, 1, "+1").to, game.tower.card_rect(game.loadout().active).get_center(), "a seven to the weapon card")
	assert_eq(coin.phase(), "spin")
	assert_eq(coin.sym_at(), coin.at + Vector2(0, -14), "over the corpse")
	coin.time_shift = 450
	assert_eq(coin.phase(), "hold", "stopped on the result after 0.4 s")
	coin.time_shift = 650
	assert_eq(coin.phase(), "fly")
	coin.time_shift = 2000
	assert_eq(coin.phase(), "")
	assert_eq(coin.sym_at(), coin.to)
	var seven := game.reel_pop(at, 1, "+1")
	assert_gt(seven.total(), coin.total(), "a rare result holds a moment longer")
	assert_lt(seven.total(), 1.1, "and is still fast")
	var skull := game.reel_pop(at, 4, "")
	skull.time_shift = 2000
	assert_gt(skull.sym_at().y, skull.at.y - 14.0, "a skull falls where it is")
	assert_eq(skull.sym_at().x, skull.at.x)
	var m := game.card.module("gold")
	assert_eq(m.call(&"label_of", 0), "+%d" % Tuning.card_gold_bits)
	assert_eq(m.call(&"label_of", 4), "")
	# A gold kill makes one.
	var foe := CardFoes.spawn("beetle", at) as Node2D
	await wait_physics_frames(2)
	var before := 0
	for c in game._ui.get_children():
		before += int(c is ReelPop)
	var spins := int(m.get(&"spins"))
	(Component.find(foe, Health) as Health).kill(DamageInfo.make(999.0, &"projectile", &"player", at))
	await wait_physics_frames(2)
	var after := 0
	for c in game._ui.get_children():
		after += int(c is ReelPop and not c.is_queued_for_deletion())
	assert_eq(int(m.get(&"spins")), spins + 1)
	assert_gte(after, 1)
	assert_true(m.widget_state().has("hit"))
	assert_almost_eq(Tuning.card_gold_spin_s, ReelPop.SPIN, 0.001, "the widget's reel stops when the room's does")


func test_the_terminal_sells_a_second_weapon_and_shows_a_price_too_high() -> void:
	await _boot(7, "terminal")
	var t := game.terminal
	var lo := game.loadout()
	assert_eq(lo.slots.size(), 1)
	var rows := t.rows()
	assert_eq(String(rows[1]["kind"]), "weapon", "slot 2 is empty: a weapon is on sale")
	var gun := String(rows[1]["gun"])
	assert_ne(gun, "pistol")
	assert_eq(int(rows[1]["price"]), Tuning.card_term_weapon_price)
	game.bits = Tuning.card_term_weapon_price - 1
	assert_false(t.buy(1))
	assert_true(t.denied(), "the count flashes")
	assert_eq(lo.slots.size(), 1)
	assert_eq(game.bits, Tuning.card_term_weapon_price - 1)
	game.bits = 100
	assert_true(t.buy(1))
	assert_true(t.spending(), "the bits fly to the row")
	assert_eq(lo.slots.size(), 2)
	assert_eq(String(lo.slots[1].def.id), gun)
	assert_eq(lo.slots[1].rank, 1)
	assert_eq(game.bits, 100 - Tuning.card_term_weapon_price)
	assert_true("weapon:%s" % gun in t.bought)
	rows = t.rows()
	assert_eq([String(rows[0]["kind"]), String(rows[1]["kind"]), String(rows[2]["kind"])], ["rank", "rank", "heal"], "no weapon row with a full hand")
	# The computer is smaller: the room shows round it.
	var crt := KitTerm.crt_rect(t.size.x, t.size.y)
	assert_between(float(crt.size.x) / t.size.x, 0.6, 0.65)
	assert_lt(float(crt.size.y) / t.size.y, 0.65)
	assert_gt(KitTerm.FLOOR_H, 60)
	assert_gt(KitTerm.screen(t.size.x, t.size.y, {"bits": 5, "rows": rows, "module": t.module_state(), "sel": 0, "stage_no": 1}).count(), 1000)
	for i in t.count():
		assert_true(Rect2(Vector2.ZERO, Vector2(t.size)).encloses(t.item_rect(i)), "item %d is on the screen" % i)
	RunState.clear_pauses()


# --- M71c.2: the slow screen, the chip on the floor, the pack's rank, the Booster widget ----------

func test_the_slow_screen_shows_only_while_slow_motion_runs() -> void:
	await _boot()
	var veil := game.slow_veil
	await wait_process_frames(3)
	assert_false(veil.on, "no module: nothing")
	assert_false(veil.shown())
	assert_false(veil.tint.visible)
	assert_eq(game.player.z_index, 0)
	game.card.slot_in("slow_motion")
	var m := game.card.module("slow_motion")
	await wait_process_frames(3)
	assert_false(veil.on, "slotted but not held: nothing")
	assert_false(veil.shown())
	m.set(&"held", true)
	await wait_physics_frames(3)
	await wait_process_frames(2)
	assert_true(bool(m.get(&"active")))
	assert_true(veil.on)
	veil.advance(SlowVeil.IN)
	assert_eq(veil.level, 1.0, "fully in after 0.1 s")
	assert_true(veil.shown())
	assert_true(veil.tint.visible)
	assert_not_null(veil.tint.material, "the room is desaturated by the shader")
	assert_eq(veil.tint.get_parent(), game.world, "the wash is in the room, not over the tower")
	assert_eq(veil.view, Rect2(Vector2(game.room_at), Vector2(StageRoom.art_size())), "the frame is the room's, not the tower's")
	assert_gt(game.hud.z_index, veil.z_index, "the hearts stay above it")
	await wait_process_frames(2)
	assert_gt(game.player.z_index, veil.tint.z_index, "the player draws above the wash")
	assert_eq(veil.step_px(0), SlowVeil.STEP)
	veil.meter = 0.1
	assert_eq(veil.step_px(0), SlowVeil.STEP + 1, "nearly empty: the frame pulses")
	assert_eq(veil.step_px(150), SlowVeil.STEP)
	m.set(&"held", false)
	await wait_physics_frames(3)
	await wait_process_frames(2)
	assert_false(veil.on)
	veil.advance(SlowVeil.OUT)
	assert_eq(veil.level, 0.0, "out after 0.15 s")
	assert_false(veil.tint.visible)
	await wait_process_frames(2)
	assert_eq(game.player.z_index, 0)
	# reduce_flashing: a flat mild tint, no shader.
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	veil.on = true
	veil.advance(1.0)
	assert_null(veil.tint.material)
	assert_between(veil.tint.color.a, 0.05, 0.25)
	veil.on = false
	veil.advance(1.0)


func test_an_ejected_module_lands_in_the_room_and_can_be_taken_back() -> void:
	await _boot()
	await _kill_all()
	for id: String in ["booster", "level_up", "time_reload", "anticipation"]:
		game.card.slot_in(id)
	assert_true(game.card.full())
	game.card.module("booster").set(&"packs", 2)
	game._show_offer({"id": "gold", "flavour": "", "line": ""})
	assert_true(game.take_offer())
	assert_eq(game.panels.mode, &"swap")
	game._on_swap_chosen(0)
	assert_eq(game.panels.mode, &"")
	assert_true(game.card.has("gold"))
	assert_false(game.card.has("booster"))
	assert_eq(game.dropped.size(), 1, "the ejected module is not lost")
	var d: Dictionary = game.dropped[0]
	assert_eq(String(d["id"]), "booster")
	assert_eq(int(d["room"]), game.current)
	var spot: Vector2 = d["spot"]
	assert_true(StageRoom.floor_rect().grow(-71.0).has_point(spot), "on the floor, clear of the walls and doors")
	for side: String in ["n", "e", "s", "w"]:
		assert_gt(StageRoom.door_gap(side).get_center().distance_to(spot), 90.0, "never in a doorway (%s)" % side)
	assert_eq(game._drop_views.size(), 1)
	assert_false(game._drop_views[0].landed(), "it arcs in from its bay")
	game._drop_views[0].time_shift = 1000
	assert_true(game._drop_views[0].landed())
	# The same press cannot take it back.
	game.player.global_position = spot
	assert_eq(game.drop_near(), -1, "locked for a moment")
	game.press(&"interact")
	assert_false(game.card.has("booster"))
	game.dropped[0]["lock"] = 0
	assert_eq(game.drop_near(), 0)
	game.player.global_position = spot + Vector2(Tuning.card_offer_reach + 30.0, 0)
	assert_eq(game.drop_near(), -1, "only from close")
	# It stays in its room: gone from view next door, back on return.
	var home := game.current
	game.enter_room(game.stage.fountain, "")
	await wait_physics_frames(3)
	assert_eq(game.dropped.size(), 1)
	assert_eq(game.drop_near(), -1)
	assert_eq(game._drop_views.size(), 0, "not carried to other rooms")
	game.enter_room(home, "")
	await wait_physics_frames(3)
	assert_eq(game._drop_views.size(), 1)
	assert_eq(game._drop_views[0].from, Vector2.ZERO, "lying there, no arc")
	# Taken back on a full card: the swap again; what it pushes out lands in turn.
	game.player.global_position = spot
	game.press(&"interact")
	assert_eq(game.panels.mode, &"swap")
	game._on_swap_chosen(1)
	assert_eq(game.panels.mode, &"")
	assert_true(game.card.has("booster"))
	assert_eq(game.card.find("booster"), 1)
	assert_eq(int(game.card.module("booster").get(&"packs")), 0, "a fresh install: its counters start again")
	assert_eq(game.dropped.size(), 1)
	assert_eq(String(game.dropped[0]["id"]), "level_up")
	# Into a free bay: straight in.
	game.card.eject(3)
	game.dropped[0]["lock"] = 0
	game.player.global_position = Vector2(game.dropped[0]["spot"])
	game.press(&"interact")
	assert_true(game.card.has("level_up"))
	assert_eq(game.dropped.size(), 0)
	assert_eq(game._drop_views.size(), 0)
	assert_eq(game.panels.mode, &"")


func test_a_terminal_purchase_that_ejects_drops_the_chip_on_its_floor() -> void:
	await _boot(7, "terminal")
	var t := game.terminal
	var ids: Array[String] = []
	for id in CardModules.ids():
		if id != t.module_id and ids.size() < Tuning.card_slots:
			ids.append(id)
	for id in ids:
		game.card.slot_in(id)
	assert_true(game.card.full())
	game.bits = 500
	var out := game.card.at(0).id
	assert_true(t.buy(t.module_index()))
	assert_eq(game.panels.mode, &"swap")
	game._on_swap_chosen(0)
	assert_true(game.card.has(t.module_id))
	assert_eq(game.dropped.size(), 1)
	assert_eq(String(game.dropped[0]["id"]), out)
	assert_eq(int(game.dropped[0]["room"]), CardGame.TERMINAL_ROOM)
	assert_eq(game.drops_in(CardGame.TERMINAL_ROOM).size(), 1)
	assert_eq(game._drop_views.size(), 0, "it is on the terminal's floor, not in the boss room")
	RunState.clear_pauses()


func test_a_pack_weapon_arrives_at_the_stages_rank() -> void:
	await _boot()
	game.card.slot_in("booster")
	var m := game.card.module("booster")
	var lo := game.loadout()
	assert_eq(game.stage_no, 1)
	for c: Dictionary in m.call(&"deal"):
		assert_eq(int(c["rank"]), 1, "stage 1: rank 1")
	game.stage_no = 2
	for c: Dictionary in m.call(&"deal"):
		assert_eq(int(c["rank"]), 2, "stage 2: rank 2")
	m.set(&"packs", 2)
	assert_true(m.call(&"open"))
	game.panels.skip_open()
	assert_eq(int(game.panels.cards[0]["rank"]), 2, "the card shows it")
	assert_ne(KitCard.pick_card(game.panels.cards[0], 1, false).img.get_data(),
			KitCard.pick_card(game.panels.cards[0].merged({"rank": 1}, true), 1, false).img.get_data(), "as pips")
	game.panels.key(_key(KEY_1))
	assert_eq(lo.slots[1].rank, 2, "into the empty slot at the stage's rank")
	# Replacing a rank 4 weapon: still the stage's rank.
	lo.set_weapon(lo.slots[1].def.id, 4)
	assert_true(m.call(&"open"))
	game.panels.skip_open()
	game.panels.key(_key(KEY_1))
	game.panels.key(_key(KEY_2))
	assert_eq(lo.slots[1].rank, 2, "not the replaced weapon's rank")
	game.stage_no = 9
	for c: Dictionary in m.call(&"deal"):
		assert_eq(int(c["rank"]), Tuning.card_rank_cap, "never past the cap")


func test_the_booster_widget_is_one_pack_with_its_count() -> void:
	var none := KitCard.widget("booster", {"packs": 0, "fill": 0.5}, 0.0)
	var one := KitCard.widget("booster", {"packs": 1, "fill": 0.5}, 0.0)
	var three := KitCard.widget("booster", {"packs": 3, "fill": 0.5}, 0.0)
	assert_ne(none.img.get_data(), one.img.get_data())
	assert_ne(one.img.get_data(), three.img.get_data())
	# One pack whatever the count: 1 and 3 differ only in the number's box (top-right of the pack).
	var lo := Vector2i(999, 999)
	var hi := Vector2i(-1, -1)
	for y in one.h:
		for x in one.w:
			if one.at(x, y) != three.at(x, y):
				lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
				hi = Vector2i(maxi(hi.x, x), maxi(hi.y, y))
	assert_lt(hi.x - lo.x, 14, "only the digit changes")
	assert_lt(hi.y - lo.y, 14)
	assert_gt(lo.x, one.w / 3, "the count sits to the pack's right")
	assert_lt(hi.y, one.h / 2, "at its top")
	# At 0 there is no number: the pack is only dimmed.
	var magenta := 0
	var magenta_none := 0
	for y in one.h:
		for x in one.w:
			magenta += int(one.at(x, y) == KitArt.c("magenta", 2))
			magenta_none += int(none.at(x, y) == KitArt.c("magenta", 2))
	assert_gt(magenta, 40, "the pack")
	assert_eq(magenta_none, 0, "dimmed at 0")

