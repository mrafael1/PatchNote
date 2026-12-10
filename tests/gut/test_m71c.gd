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
	CardGame.next_stage_no = maxi(1, CardGame.next_stage_no)   # M85: stage 1, the old first stage, unless a later one is asked (the run starts at the KEY STAGE, 0)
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
		assert_eq(boss.exit_side, "", "M89.2: no far door: a teleporter appears after the boss")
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
	assert_eq(int(game.tower.card(0)["pips"]), 0, "M74f (owner): no rank cells without Level-up at rank 1")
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
	assert_eq(_reward_drop(), -1)
	await wait_physics_frames(110)
	# M106.1 (owner): it pops out of the boss onto the floor (no mascot offer).
	assert_true(game.offer.is_empty(), "no mascot offer")
	assert_gte(_reward_drop(), 0, "then the reward lies on the arena's floor")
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
	await wait_physics_frames(3)
	var i := _reward_drop()
	assert_gte(i, 0, "the same reward waits on the floor")
	game.player.global_position = Vector2(game.dropped[i]["spot"])
	game.dropped[i]["lock"] = 0
	await wait_physics_frames(2)
	game.press(&"interact")
	assert_eq(game.panels.mode, &"swap", "a full card: the swap")
	game._on_swap_chosen(2)
	assert_true(game.card.has(kept))
	assert_false(game.card.has("gold"))
	assert_false(get_tree().paused)
	game.enter_room(back, Stage.OPPOSITE[side])
	await wait_physics_frames(3)
	game.enter_room(game.stage.boss, side)
	await wait_physics_frames(3)
	assert_eq(_reward_drop(), -1, "taken: it does not come back")
	assert_true(game.offer.is_empty())


# --- the terminal ------------------------------------------------------------------------------

## M89.2 (owner 2026-12-06): the way out is a teleporter that appears once the boss is gone.
func test_the_teleporter_after_the_boss_opens_the_terminal() -> void:
	await _boot(7, "boss")
	RunState.invincible = true
	await wait_physics_frames(2)
	assert_false(game.tele_ready(), "none while the boss lives")
	assert_false(is_instance_valid(game.tele_view))
	(Component.find(_boss(), Health) as Health).kill(DamageInfo.make(9999.0, &"projectile", &"player", Vector2.ZERO))
	for i in 600:
		if game._death_done:
			break
		await wait_physics_frames(1)
	await wait_physics_frames(2)
	assert_true(game.tele_ready())
	assert_true(is_instance_valid(game.tele_view), "it appears")
	assert_false(game.terminal.is_open)
	game.player.global_position = game.tele_spot
	await wait_physics_frames(2)
	assert_false(game.terminal.is_open, "M116: the player is scanned away first")
	await wait_physics_frames(CardGame.WARP_TICKS + 1)
	assert_true(game.terminal.is_open, "walking onto it opens the armory")
	assert_false(is_instance_valid(game.tele_view), "gone in the armory")
	assert_false(get_tree().paused, "M74b: the armory is a room the player walks in (was: the run waits)")
	assert_eq(game.ended, &"")


func test_terminal_heal_and_module() -> void:
	await _boot(7, "terminal")
	var t := game.terminal
	var heal := t.weapon_ids.size()   # M74: the rows are the weapons on sale, the heart, the two upgrades
	assert_eq(String(t.rows()[heal]["kind"]), "heal")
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
	assert_false(t.click(t.item_rect(t.module_index()).get_center()), "M74b: out of reach, the mouse buys nothing")
	game.player.global_position = Vector2(t.item_rect(t.module_index()).get_center().x, KitTerm.WALL_H + 10) * CardGame.WORLD_PX
	assert_true(t.click(t.item_rect(t.module_index()).get_center()), "the mouse buys too")
	assert_false(game.card.has(t.module_id), "M74b: it drops on the floor, it is not slotted")
	assert_eq(String(game.drops_in(CardGame.TERMINAL_ROOM)[0]["id"]), t.module_id)
	assert_eq(game.bits, 0)
	assert_true(t.module_sold)
	game.bits = 500
	assert_false(t.buy(t.module_index()), "one module a visit")
	assert_eq(game.bits, 500)


## M74b: the socket's module drops on the floor whatever the card holds; on a full card the swap
## comes when the chip is taken from the floor (was: the purchase opened the swap).
func test_terminal_module_on_a_full_card_goes_through_the_swap() -> void:
	await _boot(7, "terminal")
	var t := game.terminal
	var others: Array[String] = []
	for id in CardModules.ids():
		if id != t.module_id and id != "bank" and others.size() < 4:   # M75: Bank keeps a share of every gain
			others.append(id)
			game.card.slot_in(id)
	assert_true(game.card.full())
	game.bits = 80
	assert_true(t.buy(t.module_index()))
	assert_eq(game.panels.mode, &"", "no swap at the purchase")
	assert_eq(game.bits, 80 - Tuning.card_term_module_price)
	assert_true(t.module_sold)
	var d := game.drops_in(CardGame.TERMINAL_ROOM)
	assert_eq(d.size(), 1)
	game.player.global_position = Vector2(d[0]["spot"])
	for dd in game.dropped:
		dd["lock"] = 0   # the press that bought it is long gone
	game.press(&"interact")
	assert_eq(game.panels.mode, &"swap", "taken from the floor: which bay?")
	game._on_swap_chosen(1)
	assert_true(game.card.has(t.module_id))
	assert_false(game.card.has(others[1]))
	assert_eq(int(game.drops_in(CardGame.TERMINAL_ROOM)[0]["room"]), CardGame.TERMINAL_ROOM, "what it gave up is on the armory's floor")
	RunState.clear_pauses()


func test_deploy_ends_the_run_with_its_summary() -> void:
	await _boot(7, "terminal")
	game.stage_no = Tuning.card_stages   # M73: the last stage's terminal
	game.card.slot_in("gold")
	game.rooms_cleared = 6
	game.kills = 31
	game.bits_found = 77
	game.play_msec = 125000
	assert_true(game.terminal.buy(game.terminal.deploy_index()))   # M74b: E at the plate (keys 1-7 are gone)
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
	# M101.2: a shot fired by hand that never entered the tree is freed here (it leaked at exit).
	for shot: Node in _shots:
		if is_instance_valid(shot) and not shot.is_inside_tree():
			shot.free()
	_shots = []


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
	assert_almost_eq(float(lo.slots[0].value(&"damage")), base * 1.4, 0.001, "rank 3: damage x1.4 (M104)")
	lo.set_weapon(&"pistol", 5)
	assert_almost_eq(float(lo.slots[0].value(&"damage")), base * 1.75, 0.001, "rank 5: damage x1.75 (M104)")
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
	assert_eq(game.reel_pop(at, 1, "+77").to, coin.to, "M74: a seven pays bits: it flies to the count too")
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
	# M77c: the gun bought drops on the armory's floor; E there (take) puts it in the free slot.
	assert_eq(lo.slots.size(), 1)
	assert_eq(game.floor_guns.count_in(CardGame.TERMINAL_ROOM), 1, "it lies on the armory's floor")
	assert_true(game.floor_guns.take(0))
	assert_eq(lo.slots.size(), 2)
	assert_eq(String(lo.slots[1].def.id), gun)
	assert_eq(lo.slots[1].rank, 1)
	assert_eq(game.bits, 100 - Tuning.card_term_weapon_price)
	assert_true("weapon:%s" % gun in t.bought)
	rows = t.rows()
	# M74: no rank rows; the weapon rows stay (a sold one says so), then the heart and the upgrades.
	assert_eq([String(rows[0]["kind"]), String(rows[1]["kind"]), String(rows[2]["kind"])], ["weapon", "weapon", "heal"])
	assert_true(bool(rows[1]["sold"]))
	assert_eq(int(rows[1]["price"]), -1)
	assert_false(t.buy(1), "sold once")
	# M74b: the computer is a small machine on the armory's wall; the floor is the room's.
	var crt := KitTerm.crt_rect(t.size.x, t.size.y)
	assert_lt(float(crt.size.x) / t.size.x, 0.5)
	assert_lt(crt.end.y, KitTerm.WALL_H)
	assert_gt(t.size.y - KitTerm.WALL_H, 120, "a floor to walk on")
	assert_gt(KitTerm.wall(t.size.x, {"bits": 5, "weapons": [], "heal": {}, "module": t.module_state(), "stage_no": 1}).count(), 1000)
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
	assert_eq(int(game.card.module("booster").get(&"packs")), 2, "M97: its stacked packs came back with the chip")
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
	# M74b: the purchase drops on the floor; taking it swaps (was: the purchase swapped).
	game.player.global_position = Vector2(game.drops_in(CardGame.TERMINAL_ROOM)[0]["spot"])
	for dd in game.dropped:
		dd["lock"] = 0   # the press that bought it is long gone
	game.press(&"interact")
	assert_eq(game.panels.mode, &"swap")
	game._on_swap_chosen(0)
	assert_true(game.card.has(t.module_id))
	assert_eq(game.dropped.size(), 1)
	assert_eq(String(game.dropped[0]["id"]), out)
	assert_eq(int(game.dropped[0]["room"]), CardGame.TERMINAL_ROOM)
	assert_eq(game.drops_in(CardGame.TERMINAL_ROOM).size(), 1)
	assert_eq(game._drop_views.size(), 1, "it is on the armory's floor, shown there")
	RunState.clear_pauses()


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
	assert_lt(hi.y, one.h * 3 / 5, "beside the pack (M82: on its centre row)")
	# At 0 there is no number: the pack is only dimmed.
	var magenta := 0
	var magenta_none := 0
	for y in one.h:
		for x in 49:   # M82: the window only (the right column's mod-slot socket holds a magenta chip)
			magenta += int(one.at(x, y) == KitArt.c("magenta", 2))
			magenta_none += int(none.at(x, y) == KitArt.c("magenta", 2))
	assert_gt(magenta, 40, "the pack")
	assert_eq(magenta_none, 0, "dimmed at 0")


## M106.1: the boss's module on the floor (an index of game.dropped), -1 none.
func _reward_drop() -> int:
	for i in game.dropped.size():
		if String(game.dropped[i]["id"]) == game.reward:
			return i
	return -1
