extends GutTest
## M74 (owner 2026-12-03): module states (prototype / 1.0 / overclocked: a chip keeps its state
## through an eject, every module is found as a prototype, each state changes what the module
## does), the one luck helper and the two new modules (Infinite ammo, Lucky 7), weapon ranks
## from Level-up only (no panel), the terminal's minimum (two weapons, a heart, the socket, the
## two upgrades) and the boss's free upgrade. The Booster's bullet-mod cards and the solid
## cache are in test_m74b.gd.
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m74_check/runs.jsonl"

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)   # shots and blasts spawned this tick enter the tree first
		game.free()
	game = null
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	Telemetry.log_path = Telemetry.DEFAULT_PATH


func _rng(seed_n: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_n
	return r


func _boot(seed_n := 7, room := "") -> void:
	CardGame.next_stage_no = maxi(1, CardGame.next_stage_no)   # M85: stage 1, the old first stage, unless a later one is asked (the run starts at the KEY STAGE, 0)
	CardGame.next_seed = seed_n
	CardGame.next_room = room
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


## Slots `id` at `state` and returns the module.
func _slot(id: String, state := 0) -> CardModule:
	assert_true(game.card.slot_in(id, -1, state), "slot %s" % id)
	return game.card.module(id)


func _foes() -> Array[Node]:
	var out: Array[Node] = []
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not e.is_queued_for_deletion():
			out.append(e)
	return out


func _kill(e: Node) -> void:
	var h := Component.find(e, Health) as Health
	if h != null and not h.dead:
		h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))


func _kill_all() -> void:
	for round_n in 3:
		for e in _foes():
			_kill(e)
		await wait_physics_frames(4)


func _fight(skip := 0) -> StageRoom:
	var found: StageRoom = null
	for r in game.stage.rooms:
		if r.kind == StageRoom.NORMAL and not r.cleared:
			if skip <= 0:
				found = r
				break
			skip -= 1
	game.enter_room(found.index, "")
	game.player.global_position = StageRoom.middle()
	await wait_physics_frames(4)
	return found


func _bits_on_floor() -> int:
	var n := game.bits
	for p in get_tree().get_nodes_in_group(&"pickup"):
		if not p.is_queued_for_deletion() and StringName(p.get(&"weapon_id")) == CardGame.BIT:
			n += 1
	return n


func _hearts_on_floor() -> int:
	var n := 0
	for p in get_tree().get_nodes_in_group(&"pickup"):
		if not p.is_queued_for_deletion() and StringName(p.get(&"pickup_kind")) == &"heal":
			n += 1
	return n


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	return e


func _ranks() -> int:
	var n := 0
	for w in game.loadout().slots:
		n += w.rank
	return n


# --- the states --------------------------------------------------------------------------------

func test_a_module_has_three_states_and_is_made_a_prototype() -> void:
	assert_eq([CardModule.PROTOTYPE, CardModule.ONE, CardModule.OVERCLOCKED], [0, 1, 2])
	for id in CardModules.ids():
		var m := CardModules.make(id)
		assert_eq(m.state, CardModule.PROTOTYPE, "%s is made a prototype" % id)
	var m := CardModules.make("gold")
	assert_true(m.upgrade())
	assert_eq(m.state, CardModule.ONE)
	assert_true(m.upgrade())
	assert_eq(m.state, CardModule.OVERCLOCKED)
	assert_false(m.upgrade(), "nothing above overclocked")
	assert_eq(m.state, CardModule.OVERCLOCKED)
	var card := GameCard.new(null, 4)
	card.slot_in("gold")
	card.slot_in("timer", -1, 2)
	assert_eq(card.states(), [0, 2, -1, -1] as Array[int])
	assert_eq(card.upgradable(), [0] as Array[int], "an overclocked module cannot go up")
	assert_true(card.upgrade(0))
	assert_false(card.upgrade(1))
	assert_false(card.upgrade(2), "an empty bay")
	assert_eq(card.states(), [1, 2, -1, -1] as Array[int])


func test_the_chip_and_the_pips_show_the_state() -> void:
	for id in CardModules.ids():
		var tag := CardModules.tag_of(id)
		var a := KitCard.chip(id, tag, 0).img.get_data()
		var b := KitCard.chip(id, tag, 1).img.get_data()
		var c := KitCard.chip(id, tag, 2).img.get_data()
		assert_true(a != b and b != c and a != c, "%s: three chips" % id)
		assert_eq(KitCard.chip(id, tag).img.get_data(), a, "a chip is a prototype unless told")
	# The prototype is the green board whatever the tag; the cased chip wears the tag's colour.
	var board := KitArt.c("mint", 1)
	assert_eq(KitCard.chip("gold", "RISK", 0).at(10, 0).to_html(), KitArt.c("mint", 2).to_html())
	assert_eq(KitCard.chip("gold", "RISK", 0).at(20, 10).to_html(), board.to_html())
	assert_ne(KitCard.chip("gold", "RISK", 1).at(10, 0).to_html(), KitArt.c("mint", 2).to_html())
	var p0 := KitCard.state_pips(0)
	var p1 := KitCard.state_pips(1)
	var p2 := KitCard.state_pips(2)
	assert_eq(p0.at(1, 1).to_html(), KitArt.c("orange", 3).to_html(), "one orange pip")
	assert_eq(p0.at(5, 1).to_html(), KitArt.c("ink", 2).to_html())
	assert_eq(p1.at(5, 1).to_html(), KitArt.c("mint", 3).to_html(), "two mint pips")
	assert_eq(p1.at(9, 1).to_html(), KitArt.c("ink", 2).to_html())
	assert_eq(p2.at(9, 1).to_html(), KitArt.c("gold", 4).to_html(), "three gold pips")


func test_a_chip_keeps_its_state_through_the_eject_the_floor_and_the_re_slot() -> void:
	await _boot()
	await _kill_all()
	for id: String in ["booster", "level_up", "time_reload", "anticipation"]:
		game.card.slot_in(id)
	assert_true(game.card.upgrade(0))
	assert_true(game.card.upgrade(0))
	assert_eq(game.card.module("booster").state, CardModule.OVERCLOCKED)
	# The AI's offer is a prototype; the bay it takes gives up an overclocked chip.
	game._show_offer({"id": "gold", "flavour": "", "line": ""})
	assert_true(game.take_offer())
	game._on_swap_chosen(0)
	assert_eq(game.card.module("gold").state, CardModule.PROTOTYPE, "offered as a prototype")
	assert_eq(game.dropped.size(), 1)
	assert_eq(String(game.dropped[0]["id"]), "booster")
	assert_eq(int(game.dropped[0]["state"]), CardModule.OVERCLOCKED, "the chip on the floor keeps its state")
	assert_eq(game._drop_views[0].state, CardModule.OVERCLOCKED, "and shows it")
	# Taken back (the card is full: it swaps with bay 1, a prototype).
	game.dropped[0]["lock"] = 0
	assert_true(game.take_drop(0))
	assert_eq(game.panels.mode, &"swap")
	game._on_swap_chosen(1)
	assert_eq(game.card.module("booster").state, CardModule.OVERCLOCKED, "re-slotted in its state")
	assert_eq(String(game.dropped[0]["id"]), "level_up")
	assert_eq(int(game.dropped[0]["state"]), CardModule.PROTOTYPE)
	# A free bay: the same.
	game.card.eject(2)
	game.dropped[0]["lock"] = 0
	game.card.eject(game.card.find("gold"))
	game.drop_chip("timer", 3, game.current, CardModule.ONE)
	game.dropped[game.dropped.size() - 1]["lock"] = 0
	assert_true(game.take_drop(game.dropped.size() - 1))
	assert_eq(game.card.module("timer").state, CardModule.ONE)


func test_the_tower_shows_an_upgrade_and_the_boot_flag_sets_states() -> void:
	await _boot()
	_slot("gold")
	_slot("timer", 2)
	assert_eq(game.upgrade_bay(1), -1, "overclocked already")
	assert_false(game.tower.state_flashing(0))
	assert_eq(game.upgrade_bay(0), 0)
	assert_eq(game.card.module("gold").state, CardModule.ONE)
	assert_true(game.tower.state_flashing(0), "the bay and its pips blink")
	assert_eq(game.last_upgrade, 0)
	game.tower.time_shift += int(Tower.STATE_FLASH * 1000.0) + 50
	assert_false(game.tower.state_flashing(0))
	# A random upgrade is one pick_rng draw, whatever the card holds.
	var twin := _rng(1)
	twin.state = RunState.pick_rng.state
	twin.randi_range(0, 9999)
	assert_eq(game.upgrade_random(), 0, "the only bay that can go up")
	assert_eq(RunState.pick_rng.state, twin.state, "one draw on pick_rng")
	assert_eq(game.upgrade_random(), -1, "nothing left to upgrade")
	assert_eq(game.upgrades, 2)
	assert_eq(game.card.states(), [2, 2, -1, -1] as Array[int])


# --- luck --------------------------------------------------------------------------------------

func _d6(rng: RandomNumberGenerator) -> int:
	return rng.randi_range(1, 6)


func _worth(v: Variant) -> float:
	return float(v)


func test_luck_roll_is_plain_without_lucky_7_and_better_with_it() -> void:
	await _boot()
	var rng := _rng(99)
	var twin := _rng(99)
	for i in 30:
		assert_eq(int(game.luck_roll(rng, _d6, _worth, 6, 1)), twin.randi_range(1, 6), "the draw as it is")
	assert_eq(rng.state, twin.state, "one draw each")
	assert_eq(game.luck_draws, 30)
	assert_eq(game.luck_improved, 0)
	# A prototype: rolled twice, the better kept.
	var lucky := _slot("lucky_7")
	var improved := 0
	for i in 60:
		var a := twin.randi_range(1, 6)
		var b := twin.randi_range(1, 6)
		assert_eq(int(game.luck_roll(rng, _d6, _worth, 6, 1)), maxi(a, b), "the better of two")
		improved += int(b > a)
	assert_eq(rng.state, twin.state, "two draws each")
	assert_eq(int(lucky.get(&"improved")), improved, "it knows when it helped")
	assert_gt(improved, 0)
	assert_true(lucky.call(&"blinking"), "its plate blinks")
	assert_true(bool(lucky.widget_state()["blink"]))
	# 1.0: never the dud.
	lucky.upgrade()
	for i in 300:
		assert_ne(int(game.luck_roll(rng, _d6, _worth, 6, 1)), 1, "no dud")
	# Overclocked: the jackpot, and the stream still moves by one draw.
	lucky.upgrade()
	twin.state = rng.state
	twin.randi_range(1, 6)
	assert_eq(int(game.luck_roll(rng, _d6, _worth, 6, 1)), 6)
	assert_eq(rng.state, twin.state)
	# Ejected: plain again.
	game.card.eject(game.card.find("lucky_7"))
	twin.state = rng.state
	assert_eq(int(game.luck_roll(rng, _d6, _worth, 6, 1)), twin.randi_range(1, 6))


func test_every_luck_draw_of_the_run_goes_through_the_helper_on_its_own_stream() -> void:
	await _boot()
	var gold := _slot("gold")
	var crates := _slot("crates", 1)
	var booster := _slot("booster")
	var locked := _slot("locked_room")
	# Gold's reel: loot_rng.
	var pick := RunState.pick_rng.state
	var loot := RunState.loot_rng.state
	var n := game.luck_draws
	gold.call(&"spin")
	assert_eq(game.luck_draws, n + 1, "the reel")
	assert_ne(RunState.loot_rng.state, loot)
	assert_eq(RunState.pick_rng.state, pick)
	# A crate's content: loot_rng, drawn as it breaks.
	await _fight()
	var standing: Array = crates.call(&"standing")
	assert_gt(standing.size(), 0)
	n = game.luck_draws
	crates.call(&"break_crate", standing[0])
	assert_eq(game.luck_draws, n + 1, "the crate")
	assert_true(String(crates.get(&"last")) in ["bits", "heart", "feet", "hands"])
	# The Booster's silver or gold: loot_rng (which mods: pick_rng, no luck).
	n = game.luck_draws
	booster.set(&"packs", 1)
	loot = RunState.loot_rng.state
	assert_true(booster.call(&"open"))
	assert_eq(game.luck_draws, n + 1, "one card, one draw")
	assert_ne(RunState.loot_rng.state, loot)
	# The Locked room's cache.
	await _kill_all()
	assert_true(locked.call(&"cache_waits"))
	(locked.get(&"_cache") as CardCache).time_shift = 1000
	n = game.luck_draws
	assert_true(locked.call(&"open_cache"))
	assert_eq(game.luck_draws, n + 2, "the cache: rich, then (M102) the prototype's heart")
	# Level-up's random gun is no luck draw.
	game.card.eject(game.card.find("gold"))
	var lv := _slot("level_up")
	n = game.luck_draws
	lv.call(&"level_now")
	assert_eq(game.luck_draws, n)


func test_lucky_7_changes_the_other_modules_draws() -> void:
	await _boot()
	var gold := _slot("gold")
	var lucky := _slot("lucky_7", 1)
	var bits := game.bits
	for i in 200:
		assert_ne(int(gold.call(&"spin")), 4, "1.0: no skull")
	lucky.upgrade()
	# M74f: a prototype Gold has no seven: its jackpot is the gem.
	assert_eq(int(gold.call(&"spin")), 2, "overclocked on a prototype reel: the gem")
	gold.upgrade()
	bits = game.bits
	var rank := game.loadout().current().rank
	for i in 5:
		assert_eq(int(gold.call(&"spin")), 1, "overclocked: the seven")
	assert_eq(game.bits - bits, 5 * Tuning.card_gold_seven_bits, "a seven pays 77 bits")
	assert_eq(Tuning.card_gold_seven_bits, 77)
	assert_eq(game.loadout().current().rank, rank, "and never a rank")
	# The Booster: every card gold. The crate: everything. The cache: rich.
	var booster := _slot("booster", 1)
	for i in 6:
		for c: Dictionary in booster.call(&"deal"):
			assert_true(bool(c["gold"]))
	game.card.eject(game.card.find("booster"))
	var crates := _slot("crates", 1)
	assert_eq(String(crates.call(&"content")), String(crates.get_script().ALL))


# --- the modules, state by state --------------------------------------------------------------

func test_gold_loses_its_skulls_as_it_goes_up() -> void:
	await _boot()
	var m := _slot("gold")
	var skulls: Array[int] = []
	for st in 3:
		var total := 0
		for o: Array in m.call(&"odds"):
			total += int(o[1])
			if int(o[0]) == 4:
				skulls.append(int(o[1]))
		assert_eq(total, 100, "the strip stays 100")
		m.upgrade()
	assert_eq(skulls, [Tuning.card_gold_skull, Tuning.card_gold_skull_1, Tuning.card_gold_skull_2] as Array[int])
	# M74f: overclocked keeps 1.0's skulls (its seven is amplified instead: test_m74f).
	assert_true(skulls[0] > skulls[1] and skulls[1] == skulls[2] and skulls[2] == 10)


func test_time_reload_hot_rounds_grow_and_the_overclocked_ones_are_big() -> void:
	await _boot()
	var m := _slot("time_reload")
	var w := game.loadout().current()
	assert_eq(int(m.call(&"hot_rounds", w)), Tuning.card_hot_rounds, "a prototype: the first rounds")
	assert_lt(Tuning.card_hot_rounds, w.magazine())
	# A perfect reload, the real way.
	w.spend_round()
	assert_true(game.reload_now())
	w.reload_ticks = HotReload.gold_from()
	assert_eq(game.loadout().press_reload(), &"perfect")
	await wait_physics_frames(2)
	assert_eq(w.hot_left, Tuning.card_hot_rounds)
	m.upgrade()
	assert_eq(int(m.call(&"hot_rounds", w)), w.magazine(), "1.0: the whole magazine")
	assert_false(bool(m.call(&"big_rounds")), "1.0: plain hot rounds")
	m.upgrade()
	assert_true(bool(m.call(&"big_rounds")), "M74f overclocked: big rounds, no shock wave")
	assert_false(&"waves" in m)
	m.call(&"_landed", w)
	assert_eq(w.hot_left, w.magazine())


func test_slow_motion_slows_deeper_by_state_then_refunds_kills() -> void:
	await _boot()
	var m := _slot("slow_motion")
	await _fight()
	var foe := _foes()[0] as Node2D
	m.set(&"held", true)
	await wait_physics_frames(2)
	assert_true(bool(m.get(&"active")))
	assert_true(RunState.has_time_factor(&"card_slow"), "a prototype slows time")
	assert_eq((m.call(&"frozen") as Array).size(), 0)
	m.set(&"held", false)
	await wait_physics_frames(2)
	m.upgrade()
	m.set(&"meter", 1.0)
	m.set(&"held", true)
	await wait_physics_frames(2)
	assert_true(bool(m.get(&"active")))
	# M117.6 (owner: "V1 & V2 shouldn't stop enemies"): 1.0 slows deeper, nothing is frozen.
	assert_true(RunState.has_time_factor(&"card_slow"), "1.0: a deeper slow")
	assert_almost_eq(float(m.call(&"world_factor")), Tuning.card_slow_factor_1, 0.0001)
	assert_ne(foe.process_mode, Node.PROCESS_MODE_DISABLED, "M117.6: the enemies are not frozen")
	assert_eq((m.call(&"frozen") as Array).size(), 0)
	assert_false(bool(m.widget_state()["stop"]))
	# Overclocked: a kill while it runs gives meter back.
	m.set(&"meter", 0.5)
	m.call(&"on_kill", foe, DamageInfo.make(1.0, &"projectile", &"player", Vector2.ZERO))
	assert_almost_eq(float(m.get(&"meter")), 0.5, 0.001, "no refund at 1.0")
	m.set(&"held", false)
	await wait_physics_frames(2)
	assert_false(RunState.has_time_factor(&"card_slow"), "time runs again when it ends")
	m.upgrade()
	m.set(&"meter", 1.0)
	m.set(&"held", true)
	await wait_physics_frames(2)
	m.set(&"meter", 0.5)
	m.call(&"on_kill", foe, DamageInfo.make(1.0, &"projectile", &"player", Vector2.ZERO))
	assert_almost_eq(float(m.get(&"meter")), 0.5 + Tuning.card_slow_kill_refund, 0.001, "the refund")
	game.card.eject(game.card.find("slow_motion"))
	assert_ne(foe.process_mode, Node.PROCESS_MODE_DISABLED, "ejected: they move again")


func test_teleport_gains_its_blast_then_a_second_charge() -> void:
	await _boot()
	var m := _slot("teleport")
	await _fight()
	var foe := _foes()[0] as Node2D
	var h := Component.find(foe, Health) as Health
	h.base_max_hp = 50.0
	foe.global_position = StageRoom.middle() + Vector2(30, 0)
	game.player.global_position = StageRoom.middle()
	var hp := h.hp()
	assert_eq(int(m.call(&"max_charges")), 1)
	assert_true(m.call(&"blink", Vector2.LEFT))
	assert_eq(h.hp(), hp, "a prototype: no blast")
	assert_eq(int(m.get(&"blasts")), 0)
	assert_false(m.call(&"blink", Vector2.LEFT), "one charge")
	m.upgrade()
	m.set(&"charges", 1)
	foe.global_position = game.player.global_position + Vector2(30, 0)
	assert_true(m.call(&"blink", Vector2.RIGHT))
	assert_eq(int(m.get(&"blasts")), 1, "1.0: the blast where the player left")
	assert_almost_eq(h.hp(), hp - Tuning.card_teleport_blast_damage, 0.01)
	m.upgrade()
	assert_eq(int(m.call(&"max_charges")), Tuning.card_teleport_charges)
	assert_eq(Tuning.card_teleport_charges, 2)
	m.set(&"charges", 2)
	m.set(&"cooldown", 0.0)
	game.player.global_position = StageRoom.middle()
	assert_true(m.call(&"blink", Vector2.LEFT))
	game.player.global_position = StageRoom.middle()
	assert_true(m.call(&"blink", Vector2.LEFT), "overclocked: two charges")
	assert_false(m.call(&"blink", Vector2.RIGHT))


func test_anticipation_adds_door_signs_then_an_automatic_slow() -> void:
	await _boot()
	var m := _slot("anticipation")
	assert_not_null(m.call(&"marks"), "a prototype shows the tells")
	assert_null(game.room_view.signs, "but no door signs")
	m.upgrade()
	assert_eq(game.room_view.signs, game.stage, "1.0: the doors show what waits")
	await _fight()
	var foe := _foes()[0] as Node2D
	foe.global_position = game.player.global_position + Vector2(Tuning.card_antic_range * 0.5, 0)
	foe.set(&"_windup_left", 0.5)
	(foe.get_node(^"Visual") as RectVisual).telegraph = 1.0
	assert_true(m.call(&"threat"))
	await wait_physics_frames(2)
	assert_eq(int(m.get(&"slows")), 0, "no slow at 1.0")
	m.upgrade()
	(foe.get_node(^"Visual") as RectVisual).telegraph = 1.0
	foe.global_position = game.player.global_position + Vector2(Tuning.card_antic_range * 0.5, 0)
	m.call(&"tick", 1.0 / 60.0)
	assert_eq(int(m.get(&"slows")), 1, "overclocked: time slows as the attack comes")
	assert_true(RunState.has_time_factor(&"card_antic"))
	assert_true(m.call(&"slowing"))
	m.call(&"tick", 1.0 / 60.0)
	assert_eq(int(m.get(&"slows")), 1, "one at a time")
	game.card.eject(game.card.find("anticipation"))
	assert_false(RunState.has_time_factor(&"card_antic"), "ejected: time runs")


func test_auto_fire_is_slower_as_a_prototype_and_fires_the_other_gun_overclocked() -> void:
	await _boot()
	var m := _slot("auto_fire")
	game.loadout().give(&"shotgun", 1)
	await _fight()
	var foe := _foes()[0] as Node2D
	for e in _foes():
		(Component.find(e, Health) as Health).base_max_hp = 9999.0
	foe.global_position = game.player.global_position + Vector2(120, 0)
	var w := game.loadout().current()
	var s0 := int(m.get(&"shots"))
	w.ready_in = 0.0
	m.call(&"tick", 1.0 / 60.0)
	assert_eq(int(m.get(&"shots")), s0 + 1)
	var slow := w.ready_in
	m.upgrade()
	w.ready_in = 0.0
	m.call(&"tick", 1.0 / 60.0)
	assert_eq(int(m.get(&"shots")), s0 + 2)
	assert_almost_eq(slow, w.ready_in / Tuning.card_autofire_proto_rate, 0.001, "a prototype waits longer between two shots")
	assert_eq(int(m.get(&"other_shots")), 0)
	m.upgrade()
	var other := game.loadout().slots[1]
	var left := other.mag_left
	m.call(&"tick", 1.0 / 60.0)
	assert_eq(int(m.get(&"other_shots")), 1, "overclocked: the other gun fires too")
	assert_eq(other.mag_left, left - 1, "from its own magazine")
	m.call(&"tick", 1.0 / 60.0)
	assert_eq(int(m.get(&"other_shots")), 1, "at a slower rate")


func test_crates_swarm_champion_and_timer_by_state() -> void:
	await _boot()
	# Crates: one crate and no buff as a prototype.
	var crates := _slot("crates")
	var r := await _fight()
	var list: Array = crates.call(&"crates_of", r)
	while list.size() < 3:
		list.append([4 + list.size() * 3, StageRoom.rows - 5, "", false])
	game.enter_room(r.index, "")
	game.player.global_position = StageRoom.middle()
	await wait_physics_frames(3)
	assert_eq((crates.call(&"standing") as Array).size(), 1, "a prototype: one crate a room")
	list[0][2] = "feet"
	crates.call(&"break_crate", (crates.call(&"standing") as Array)[0])
	assert_eq(String(crates.get(&"last")), "bits", "and never a buff")
	crates.upgrade()
	assert_eq((crates.call(&"standing") as Array).size(), 2, "1.0: all of them")
	game.card.eject(game.card.find("crates"))
	await _kill_all()
	# Swarm: the extra enemies pay double at 1.0 and pop when overclocked.
	var swarm := _slot("swarm")
	await _fight()
	var extra: Node = null
	for e in _foes():
		if e.has_meta(&"card_swarm_extra"):
			extra = e
	assert_not_null(extra, "the extra ones are marked")
	swarm.call(&"on_enemy_died", extra)
	assert_eq(int(swarm.get(&"bonus_bits")), 0, "a prototype: nothing more")
	extra.set_meta(&"card_swarm_extra", true)
	extra.remove_meta(&"card_swarm_popped")   # M102: a horde enemy pays and pops once
	swarm.upgrade()
	swarm.call(&"on_enemy_died", extra)
	assert_eq(int(swarm.get(&"bonus_bits")), Tuning.card_bits_per_kill, "1.0: double bits")
	assert_eq(int(swarm.get(&"pops")), 0)
	extra.set_meta(&"card_swarm_extra", true)
	extra.remove_meta(&"card_swarm_popped")
	swarm.upgrade()
	swarm.call(&"on_enemy_died", extra)
	assert_gte(int(swarm.get(&"pops")), 1, "overclocked: it pops (M102: and its pop may chain to a neighbour)")
	game.card.eject(game.card.find("swarm"))
	await _kill_all()
	# Champion: M75 (owner) every common enemy when overclocked; the bounty is bits, a heart from
	# 1.0 (overclocked: once a room, from the last champion).
	var champ := _slot("champion", 2)
	await _fight()
	var commons := 0
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not e.is_queued_for_deletion() and e.get(&"card_plain") != true and int(e.get(&"generation")) <= 0:
			commons += 1
	assert_gt(commons, 1)
	assert_eq((champ.call(&"champions") as Array).size(), commons, "all of them champions")
	var rank := game.loadout().current().rank
	var hearts := _hearts_on_floor()
	_kill((champ.call(&"champions") as Array)[0])
	await wait_physics_frames(4)
	assert_eq(int(champ.get(&"paid")), 1)
	assert_eq(_hearts_on_floor(), hearts, "no heart before the last one")
	assert_eq(int(champ.get(&"hearts")), 0)
	for c in (champ.call(&"champions") as Array):
		_kill(c)
	await wait_physics_frames(4)
	assert_eq(int(champ.get(&"paid")), commons)
	assert_eq(int(champ.get(&"hearts")), 1, "one heart a room (the clear takes it to the player)")
	assert_eq(game.loadout().current().rank, rank, "never a rank")
	game.card.eject(game.card.find("champion"))
	await _kill_all()
	# Timer: the streak multiplies from 1.0; under half the par doubles when overclocked.
	var timer := _slot("timer")
	timer.set(&"streak", 3)
	assert_eq(int(timer.call(&"pay")), Tuning.card_timer_bits, "a prototype pays the base")
	timer.upgrade()
	assert_eq(int(timer.call(&"pay")), Tuning.card_timer_bits * 3, "1.0: times the streak")
	timer.set(&"streak", 99)
	assert_eq(int(timer.call(&"pay")), Tuning.card_timer_bits * Tuning.card_timer_streak_max, "capped")
	timer.set(&"streak", 1)
	timer.set(&"par", 10.0)
	timer.set(&"left", 6.0)
	assert_eq(int(timer.call(&"pay")), Tuning.card_timer_bits)
	timer.upgrade()
	assert_eq(int(timer.call(&"pay")), Tuning.card_timer_bits * 2, "overclocked: double under half the par")
	timer.set(&"left", 4.0)
	assert_eq(int(timer.call(&"pay")), Tuning.card_timer_bits)


# --- weapons rank up through Level-up only ---------------------------------------------------

func test_a_level_ranks_a_gun_up_with_no_panel_and_which_one_is_the_state() -> void:
	await _boot()
	var lo := game.loadout()
	lo.give(&"shotgun", 1)
	var m := _slot("level_up")
	# A prototype: a random held gun under the cap, one pick_rng draw.
	var twin := _rng(1)
	twin.state = RunState.pick_rng.state
	var want := twin.randi_range(0, 1)
	var ranks := _ranks()
	m.set(&"waiting", 1)
	await wait_physics_frames(2)
	assert_eq(game.panels.mode, &"", "no panel")
	assert_false(get_tree().paused, "no pause")
	assert_eq(_ranks(), ranks + 1)
	assert_eq(lo.slots[want].rank, 2, "the gun pick_rng chose (slots in index order)")
	assert_eq(RunState.pick_rng.state, twin.state)
	assert_eq(int((m.get(&"last") as Dictionary)["slot"]), want)
	# One gun at the cap: the random one is the other, still one draw.
	lo.set_weapon(lo.slots[0].def.id, Tuning.card_rank_cap)
	var r1 := lo.slots[1].rank
	m.call(&"level_now")
	assert_eq(lo.slots[1].rank, r1 + 1, "never a maxed gun")
	# 1.0: the gun in hand; the other when that one is maxed.
	m.upgrade()
	lo.set_weapon(lo.slots[0].def.id, 1)
	lo.set_weapon(lo.slots[1].def.id, 1)
	lo.select_slot(1)
	var pick := RunState.pick_rng.state
	m.call(&"level_now")
	assert_eq(lo.slots[1].rank, 2, "the gun in hand")
	assert_eq(lo.slots[0].rank, 1)
	assert_eq(RunState.pick_rng.state, pick, "no draw at 1.0")
	lo.set_weapon(lo.slots[1].def.id, Tuning.card_rank_cap)
	m.call(&"level_now")
	assert_eq(lo.slots[0].rank, 2, "the other one when the gun in hand is maxed")
	# Every gun at the cap: a heart (M75: up to the state's bonus hearts, then a heal, no damage).
	lo.set_weapon(lo.slots[0].def.id, Tuning.card_rank_cap)
	var h := Component.find(game.player, Health) as Health
	var hearts := h.max_hp()
	m.call(&"level_now")
	assert_eq(h.max_hp(), hearts + 1.0, "a heart")
	assert_eq(String((m.get(&"last") as Dictionary)["kind"]), "hp")
	game.level_hearts = 2   # 1.0's two given
	var boost := lo.boost
	m.call(&"level_now")
	assert_eq(lo.boost, boost, "M75: no damage")
	assert_eq(h.max_hp(), hearts + 1.0, "no heart past 1.0's two")
	# Overclocked: the cap is one higher while it is slotted.
	m.upgrade()
	assert_eq(lo.rank_cap, Tuning.card_rank_cap + Tuning.card_level_cap_bonus)
	m.call(&"level_now")
	assert_eq(lo.slots[1].rank, Tuning.card_rank_cap + 1, "one rank past the cap")
	assert_eq(int(game.tower.card(1)["pips"]), Tuning.card_rank_cap + 1, "the card shows the extra cell")
	game.card.eject(game.card.find("level_up"))
	assert_eq(lo.rank_cap, Tuning.card_rank_cap, "ejected: the cap is the run's again")
	assert_eq(lo.slots[1].rank, Tuning.card_rank_cap + 1, "the rank it gave stays")


func test_a_level_sends_a_pop_to_the_weapon_card_and_flashes_its_new_cell() -> void:
	await _boot()
	var m := _slot("level_up", 1)
	var pops := 0
	m.call(&"level_now")
	for c in game._ui.get_children():
		pops += int(c is LevelPop)
	assert_eq(pops, 1, "a pop flies from the widget")
	assert_false(game.tower.rank_flashing(0), "the cell waits for it")
	game.tower.time_shift += int(LevelPop.FLY * 1000.0) + 20
	assert_true(game.tower.rank_flashing(0), "then the new rank cell flashes")
	game.tower.time_shift += int(Tower.RANK_FLASH * 1000.0) + 20
	assert_false(game.tower.rank_flashing(0))
	# reduce_flashing: no fly, no blink; the cell just changes.
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	for c in game._ui.get_children():
		if c is LevelPop:
			c.free()
	var rank := game.loadout().current().rank
	m.call(&"level_now")
	pops = 0
	for c in game._ui.get_children():
		pops += int(c is LevelPop)
	assert_eq(pops, 0, "no fly")
	assert_false(game.tower.rank_flashing(0))
	assert_eq(int(game.tower.card(0)["rank"]), rank + 1)


func test_nothing_but_level_up_ranks_a_weapon() -> void:
	await _boot(7, "terminal")
	var t := game.terminal
	for r in t.rows():
		assert_ne(String(r["kind"]), "rank", "the terminal sells no rank")
	game.bits = 9999
	var ranks := _ranks()
	for i in t.count() - 1:
		t.buy(i)
		if game.panels.mode != &"":
			game._on_replaced(-1)
		t.cancel()   # M74b: the machine's chip goes back (was cancel_choice)
		t.finish_flash()
	for w in game.loadout().slots:
		assert_eq(w.rank, 1, "what the terminal sold is rank 1")
	assert_eq(_ranks(), game.loadout().slots.size())
	assert_gte(_ranks(), ranks)
	assert_false(game.has_method(&"open_level"), "the level's choice is gone")
	assert_false(game.has_method(&"open_pick"), "and the pack's pick")
	assert_false(&"level_opts" in game.tower)


# --- Infinite ammo -----------------------------------------------------------------------------

func test_infinite_ammo_spends_nothing_reloads_nothing_and_hides_the_rounds() -> void:
	await _boot()
	var lo := game.loadout()
	var w := lo.current()
	w.spend_round()
	await wait_process_frames(2)
	var kit := game.player.get_node(^"Kit") as KitActor
	assert_eq(kit.ammo_max, w.magazine(), "the rounds show without it")
	var m := _slot("infinite_ammo", 1)
	assert_eq(CardModules.tag_of("infinite_ammo"), "CONTROL")
	assert_true(game.endless)
	assert_eq(w.mag_left, w.magazine())
	for i in w.magazine() * 3:
		w.spend_round()
	assert_eq(w.mag_left, w.magazine(), "no round is spent")
	assert_false(w.reloading(), "nothing reloads")
	assert_false(game.reload_now(), "R does nothing")
	assert_false(w.start_reload())
	await wait_process_frames(2)
	assert_eq(kit.ammo_max, 0, "no bullet row and no reload ring over the player")
	assert_true(bool(game.tower.card(0)["endless"]), "the weapon card shows the infinity mark")
	# A weapon that comes in later is endless too.
	lo.give(&"shotgun", 1)
	await wait_physics_frames(2)
	assert_true(lo.slots[1].card_endless)
	# Ejected: magazines come back, full.
	game.card.eject(game.card.find("infinite_ammo"))
	assert_false(game.endless)
	assert_false(w.card_endless)
	assert_eq(w.mag_left, w.magazine())
	w.spend_round()
	assert_eq(w.mag_left, w.magazine() - 1)
	assert_true(game.reload_now())
	assert_eq(int(m.get(&"shots")), 0)


func test_infinite_ammo_is_slower_as_a_prototype_and_ramps_when_overclocked() -> void:
	await _boot()
	var w := game.loadout().current()
	var m := _slot("infinite_ammo")
	assert_almost_eq(float(m.call(&"rate")), Tuning.card_endless_proto_rate, 0.001)
	assert_lt(Tuning.card_endless_proto_rate, 1.0)
	m.call(&"tick", 0.0)   # it has seen the weapon (play ticks it every frame)
	w.ready_in = 0.0
	assert_true(game.loadout().try_fire(Vector2.RIGHT))
	var plain := w.ready_in
	m.call(&"tick", 0.0)
	assert_almost_eq(w.ready_in, plain / Tuning.card_endless_proto_rate, 0.001, "a prototype: a longer wait after each shot")
	assert_eq(int(m.get(&"shots")), 1)
	m.upgrade()
	assert_eq(float(m.call(&"rate")), 1.0, "1.0: no penalty")
	w.ready_in = 0.0
	assert_true(game.loadout().try_fire(Vector2.RIGHT))
	plain = w.ready_in
	m.call(&"tick", 0.0)
	assert_almost_eq(w.ready_in, plain, 0.0001)
	m.upgrade()
	m.set(&"held", true)
	m.call(&"tick", Tuning.card_endless_ramp_s / 2.0)
	assert_almost_eq(float(m.get(&"ramp")), 0.5, 0.01)
	m.call(&"tick", Tuning.card_endless_ramp_s)
	assert_almost_eq(float(m.call(&"rate")), Tuning.card_endless_ramp_cap, 0.001, "overclocked: it ramps to the cap while fire is held")
	w.ready_in = 0.0
	assert_true(game.loadout().try_fire(Vector2.RIGHT))
	plain = w.ready_in
	m.call(&"tick", 0.0)
	assert_almost_eq(w.ready_in, plain / Tuning.card_endless_ramp_cap, 0.001)
	m.set(&"held", false)
	m.call(&"tick", 1.0 / 60.0)
	assert_eq(float(m.get(&"ramp")), 0.0, "and resets on release")


func test_with_infinite_ammo_time_reload_the_ring_reloads_by_itself() -> void:
	# M74f: no R press any more: each full turn of the ring is a perfect reload by itself.
	await _boot()
	_slot("infinite_ammo", 1)
	var tr := _slot("time_reload")
	var w := game.loadout().current()
	assert_true(tr.call(&"combo"))
	tr.call(&"tick", Tuning.card_combo_cycle_s * 0.25)
	assert_almost_eq(float(tr.call(&"ring_pos")), 0.25, 0.01, "the ring turns")
	game.press(&"reload")
	assert_eq(w.hot_left, 0, "R does nothing")
	assert_eq(int(tr.get(&"combo_hits")), 0)
	tr.call(&"tick", Tuning.card_combo_cycle_s * 0.8)
	assert_eq(int(tr.get(&"combo_hits")), 1, "a full turn")
	assert_eq(w.hot_left, Tuning.card_hot_rounds, "hot rounds, as the state gives")
	assert_almost_eq(float(tr.call(&"ring_pos")), 0.05, 0.01, "the next turn goes on")
	assert_false(w.reloading(), "still nothing reloads")
	await wait_process_frames(2)
	var kit := game.player.get_node(^"Kit") as KitActor
	assert_gt(kit.ammo_max, 0, "the ring over the player")
	assert_almost_eq(kit.ammo_from, Tuning.card_combo_cue_from, 0.001)
	# Without Infinite ammo the ring does not turn.
	game.card.eject(game.card.find("infinite_ammo"))
	tr.call(&"tick", 1.0)
	assert_eq(float(tr.get(&"ring_t")), 0.0)


# --- the terminal --------------------------------------------------------------------------------

func test_the_terminal_rows_and_the_two_weapons_from_one_draw() -> void:
	var twin := _rng(1)
	RunState.reset(1)
	await _boot(7, "terminal")
	var t := game.terminal
	var kinds: Array[String] = []
	for r in t.rows():
		kinds.append(String(r["kind"]))
	assert_eq(kinds, ["weapon", "weapon", "heal", "up_random", "up_pick"] as Array[String])
	assert_eq(t.count(), 8, "then the socket, DEPLOY and (M96) the serpent's Rewire")
	assert_eq(t.weapon_ids.size(), 2)
	assert_ne(t.weapon_ids[0], t.weapon_ids[1], "two different weapons")
	for id in t.weapon_ids:
		assert_null(game.loadout().held(StringName(id)), "neither is held")
		assert_true(id in CardTerminal.POOL)
	# One draw makes the socket's module; M77: then each weapon by rarity (CardGuns.draw: a tier,
	# then a gun in it), the second never the first.
	twin.state = RunState.pick_rng.state
	var before := twin.state
	t.open(game, twin, 1)
	var after_one := _rng(1)
	after_one.state = before
	after_one.randi_range(0, 9999)
	var first := CardGuns.draw(game, after_one, Tuning.card_rarity_weights)
	var second := CardGuns.draw(game, after_one, Tuning.card_rarity_weights, [first])
	assert_eq(t.weapon_ids, [first, second] as Array[String], "the same draws")
	assert_eq(twin.state, after_one.state, "the same draws")
	assert_eq(int(t.rows()[0]["price"]), CardTerminal.gun_price(first))
	assert_eq(int(t.rows()[3]["price"]), -1, "nothing to upgrade on an empty card")
	assert_eq(Tuning.card_term_up_random_price, 150)   # M113.6: 100 -> 150
	assert_eq(Tuning.card_term_up_pick_price, 200)   # owner 2026-12-08: 250 -> 150; M113.6: -> 200
	assert_eq(t.module_state()["price"], Tuning.card_term_module_price)


## M77c: a weapon bought drops on the armory's floor (paid at once); E there fills the free slot,
## else swaps it with the gun in hand, which drops with its ranks and mods (no "which slot" panel).
func test_a_terminal_weapon_is_rank_one_and_a_full_hand_swaps_the_gun_in_hand() -> void:
	await _boot(7, "terminal")
	var t := game.terminal
	var lo := game.loadout()
	lo.set_weapon(&"pistol", 3)
	CardBullets.give(lo.slots[0], "pierce", false)
	game.bits = 1000
	var first := t.weapon_ids[0]
	assert_true(t.buy(0))
	assert_eq(game.bits, 1000 - CardTerminal.gun_price(first))
	assert_false(t.buy(0), "sold")
	assert_true(game.floor_guns.take(0))
	assert_eq(lo.slots.size(), 2)
	assert_eq(String(lo.slots[1].def.id), first)
	assert_eq(lo.slots[1].rank, 1, "rank 1 whatever the stage")
	var second := t.weapon_ids[1]
	assert_true(t.buy(1))
	assert_eq(game.panels.mode, &"", "no panel")
	lo.active = 0
	assert_true(game.floor_guns.take(0))
	assert_eq(String(lo.slots[0].def.id), second, "the gun in hand is swapped")
	assert_eq(lo.slots[0].rank, 1)
	var old: Weapon = game.floor_guns.guns[0]["weapon"]
	assert_eq(String(old.def.id), "pistol", "the pistol dropped")
	assert_eq(old.rank, 3, "with its ranks")
	assert_eq(old.card_mods.size(), 1, "and its bullet mods")
	assert_eq(game.bits, 1000 - CardTerminal.gun_price(first) - CardTerminal.gun_price(second))
	assert_true("weapon:%s" % second in t.bought)
	assert_true(bool(t.rows()[1]["sold"]))


## M74b: the upgrades are the upgrade machine's now (its chip pops out onto the floor one state
## up; test_m74c.gd covers the machine in full). The draw and the prices are M74's.
func test_the_terminal_upgrades_a_random_module_or_the_one_you_choose() -> void:
	await _boot(7, "terminal")
	var t := game.terminal
	_slot("gold")
	_slot("timer", 2)
	_slot("booster")
	var up_random := 3
	var up_pick := 4
	assert_eq(String(t.rows()[up_random]["kind"]), "up_random")
	game.bits = Tuning.card_term_up_random_price - 1
	assert_false(t.buy(up_random), "too dear")
	assert_eq(game.card.states(), [0, 2, 0, -1] as Array[int])
	game.bits = 1000
	var twin := _rng(1)
	twin.state = RunState.pick_rng.state
	var want: int = [0, 2][twin.randi_range(0, 9999) % 2]
	var want_id := game.card.at(want).id
	assert_true(t.buy(up_random))
	assert_eq(game.bits, 1000 - Tuning.card_term_up_random_price)
	assert_eq(RunState.pick_rng.state, twin.state, "one pick_rng draw")
	assert_null(game.card.at(want), "the chip left its bay for the machine")
	t.finish_flash()
	var d: Dictionary = game.dropped.back()
	assert_eq(String(d["id"]), want_id)
	assert_eq(int(d["state"]), CardModule.ONE, "one module below overclocked went up")
	assert_eq(game.last_upgrade, want)
	assert_true(game.tower.state_flashing(want), "the tower shows which")
	assert_true("upgrade:%s" % want_id in t.bought)
	# The one you choose: dragged into the socket, paid on CONFIRM.
	game.bits = 1000
	assert_false(t.buy(up_pick), "nothing in the socket")
	assert_false(t.load_bay(1), "an overclocked module is no choice")
	assert_false(t.load_bay(3), "nor an empty bay")
	var other := 2 if want == 0 else 0
	assert_true(t.load_bay(other))
	assert_eq(game.bits, 1000, "nothing is paid yet")
	t.key(_key(KEY_ESCAPE))
	assert_true(t.loaded.is_empty(), "Esc gives it back")
	assert_eq(game.bits, 1000)
	assert_true(t.load_bay(other))
	assert_true(t.buy(up_pick))
	assert_eq(game.bits, 1000 - Tuning.card_term_up_pick_price)
	t.finish_flash()
	assert_eq(int(game.dropped.back()["state"]), CardModule.ONE)
	# Too dear: CONFIRM does nothing.
	game.bits = Tuning.card_term_up_pick_price - 1
	assert_true(t.load_bay(1) == false)
	# The socket's module comes as a prototype, onto the floor.
	game.bits = 1000
	var id := t.module_id
	assert_true(t.buy(t.module_index()))
	assert_false(game.card.has(id), "not slotted")
	assert_eq(int(game.dropped.back()["state"]), CardModule.PROTOTYPE, "sold as a prototype")


func test_a_boss_kill_gives_one_free_random_upgrade_through_its_core() -> void:
	await _boot(11, "boss")
	_slot("gold")
	_slot("timer", 2)
	var boss: Node = null
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if e is CardBoss:
			boss = e
	assert_not_null(boss)
	var bits := game.bits
	(Component.find(boss, Health) as Health).kill(DamageInfo.make(9999.0, &"projectile", &"player", Vector2.ZERO))
	await wait_physics_frames(6)
	# M74e: the free upgrade is an item now: the core lies on the floor until it is taken.
	assert_eq(game.upgrades, 0, "nothing upgraded while the core lies on the floor")
	assert_ne(game.core_spot(), Vector2.INF, "the boss dropped its upgrade core")
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true   # no flight: at once
	assert_eq(game.take_core(), 0, "the one module below overclocked")
	assert_eq(game.upgrades, 1, "one free upgrade")
	assert_eq(game.card.module("gold").state, CardModule.ONE)
	assert_eq(game.card.module("timer").state, CardModule.OVERCLOCKED)
	assert_eq(game.last_upgrade, 0)
	assert_gte(game.bits, bits, "it costs nothing")


# --- the two new modules' art ------------------------------------------------------------------

func test_fifteen_modules_and_the_two_new_ones_have_an_icon_a_chip_and_a_widget() -> void:
	var ids := CardModules.ids()
	assert_eq(ids.size(), 33, "M134: thirty-three")
	var sorted := ids.duplicate()
	sorted.sort()
	assert_eq(ids, sorted, "String order")
	assert_eq(CardModules.tag_of("infinite_ammo"), "CONTROL")
	assert_eq(CardModules.tag_of("lucky_7"), "LOOT")
	var blank := KitBuf.new(16, 16).img.get_data()
	for id: String in ["infinite_ammo", "lucky_7"]:
		assert_ne(KitCard.icon(id, CardModules.tag_of(id)).img.get_data(), blank, "%s has an icon" % id)
	assert_ne(KitCard.icon("infinite_ammo", "CONTROL").img.get_data(), KitCard.icon("lucky_7", "LOOT").img.get_data())
	# The belt runs while it fires; the seven's plate blinks when it improved a draw, and
	# carries no counter (the same plate whatever it did before).
	assert_ne(KitCard.widget("infinite_ammo", {"fire": true}, 0.0).img.get_data(), KitCard.widget("infinite_ammo", {"fire": true}, 0.1).img.get_data())
	assert_ne(KitCard.widget("infinite_ammo", {"ramp": 0.0}, 0.0).img.get_data(), KitCard.widget("infinite_ammo", {"ramp": 1.0}, 0.0).img.get_data())
	assert_ne(KitCard.widget("lucky_7", {"blink": true}, 0.0).img.get_data(), KitCard.widget("lucky_7", {"blink": false}, 0.0).img.get_data())
	assert_eq(KitCard.widget("lucky_7", {"blink": false, "improved": 3}, 0.0).img.get_data(), KitCard.widget("lucky_7", {"blink": false, "improved": 40}, 0.0).img.get_data())
