extends GutTest
## M71b (PLAN 0.16): the Game Card. Nothing is active on an empty card; each of the six
## modules does its job when slotted and stops when ejected while what it gave stays; Slow
## motion takes the dash and gives it back; the AI offers only after a clear, never a slotted
## module, the same sequence for a seed; the swap on a full card; a widget per slotted module.

var game: CardGame


func before_each() -> void:
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN


func after_each() -> void:
	if is_instance_valid(game):
		game.free()
	game = null
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO


func _rng(seed_n: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_n
	return r


func _boot(seed_n := 7) -> void:
	CardGame.next_seed = seed_n
	CardGame.next_stage_no = maxi(1, CardGame.next_stage_no)   # M85: stage 1, the old first stage, unless a later one is asked (the run starts at the KEY STAGE, 0)
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)


func _kill_all() -> void:
	for round_n in 3:
		for e in get_tree().get_nodes_in_group(&"enemy"):
			var h := Component.find(e, Health) as Health
			if h != null and not h.dead:
				h.kill(DamageInfo.make(99.0, &"projectile", &"player", (e as Node2D).global_position))
		await wait_physics_frames(4)


func _go(side: String) -> void:
	game.player.global_position = StageRoom.door_gap(side).get_center() + Vector2(Stage.DIRS[side]) * 20.0
	await wait_physics_frames(3)


func _hit() -> DamageInfo:
	return DamageInfo.make(1.0, &"projectile", &"player", Vector2.ZERO)


# --- the framework -----------------------------------------------------------------------------

func test_registry_is_six_sorted_string_ids() -> void:
	var ids := CardModules.ids()
	# M73: thirteen now; the first six are still there, the list still sorted as Strings.
	for first: String in ["anticipation", "booster", "gold", "level_up", "slow_motion", "time_reload"]:
		assert_true(first in ids, first)
	var sorted_ids := ids.duplicate()
	sorted_ids.sort()
	assert_eq(ids, sorted_ids)
	for id in ids:
		var m := CardModules.make(id)
		assert_not_null(m, id)
		assert_eq(m.id, id)
		assert_true(KitCard.TAGS.has(m.tag), "%s has a known tag" % id)
		assert_eq(m.slot, -1, "a fresh module is not slotted")
	assert_null(CardModules.make("nope"))


func test_empty_card_has_nothing_active() -> void:
	await _boot()
	var lo := game.loadout()
	assert_eq(game.card.size(), 4, "four slots")
	assert_eq(game.card.count(), 0)
	assert_false(lo.hot_reload, "no timed reload")
	assert_false(RunState.has_time_factor(&"card_slow"))
	assert_false(bool(game.player.get(&"dash_locked")), "the dash is the player's")
	assert_null(game.get_node_or_null(^"CardGems"), "no XP gems")
	assert_null(game.world.get_node_or_null(^"TellMarks"), "no tells")
	assert_null(game.room_view.signs, "no door signs")
	for i in 4:
		assert_eq(game.tower.widget_of(i), "")
	var side: String = game.room().doors.keys()[0]
	await _go(side)
	for e in get_tree().get_nodes_in_group(&"enemy"):
		assert_false(e.has_meta(&"card_gold"), "no gold enemy")
		assert_false((e.get_node(^"Kit") as KitActor).gold)
	var bits := game.bits
	await _kill_all()
	assert_eq(game.bits, bits, "a kill pays nothing by itself (bits are picked up)")
	assert_eq(game.panels.mode, &"", "no panel opened")


func test_slot_eject_swap_rules() -> void:
	await _boot()
	var c := game.card
	assert_true(c.slot_in("booster"))
	assert_false(c.slot_in("booster"), "not twice")
	assert_false(c.slot_in("nope"))
	assert_eq(c.find("booster"), 0)
	assert_true(c.slot_in("gold", 3))
	assert_false(c.slot_in("level_up", 3), "the bay is taken")
	assert_eq(c.ids(), ["booster", "", "", "gold"] as Array[String])
	assert_eq(c.eject(0), "booster")
	assert_eq(c.eject(0), "", "an empty bay")
	assert_false(c.swap(0, "level_up"), "a swap needs a module in the bay")
	assert_true(c.swap(3, "level_up"))
	assert_eq(c.ids(), ["", "", "", "level_up"] as Array[String])


# --- the six modules ---------------------------------------------------------------------------

func test_booster_packs_from_kills_and_eject_keeps_weapons() -> void:
	await _boot()
	game.card.slot_in("booster")
	var m := game.card.module("booster")
	for i in Tuning.card_pack_every - 1:
		m.on_kill(null, _hit())
	assert_eq(int(m.get(&"packs")), 0)
	m.on_kill(null, _hit())
	assert_eq(int(m.get(&"packs")), 1, "six kills, a pack")
	assert_eq(int(m.widget_state()["packs"]), 1)
	var lo := game.loadout()
	assert_eq(lo.slots.size(), 1)
	assert_true(m.call(&"open"), "F opens it")
	# M74: no pick, no pause, no weapon: a bullet-mod card lies on the floor (test_m74 has the rest).
	assert_eq(game.panels.mode, &"")
	assert_false(get_tree().paused, "nothing stops")
	assert_eq((m.get(&"cards") as Array).size(), 1, "a prototype deals one card")
	assert_eq(int(m.get(&"packs")), 0)
	assert_eq(lo.slots.size(), 1, "a pack gives no weapon")
	var card: ModCard = (m.get(&"cards") as Array)[0]
	card.from = Vector2.ZERO
	assert_true(m.call(&"take", card))
	assert_eq(lo.current().card_mods.size(), 1, "its mod is on the gun in hand")
	for i in 3:
		m.on_kill(null, _hit())
	game.card.eject(0)
	assert_eq(lo.current().card_mods.size(), 1, "the mods it gave stay")
	assert_false(m.call(&"open"), "ejected: nothing to open")
	game.press(&"open_pack")
	assert_eq(game.panels.mode, &"")


func test_level_up_gems_fill_levels_and_eject_stops_them() -> void:
	await _boot()
	game.card.slot_in("level_up")
	var m := game.card.module("level_up")
	var gems := game.get_node_or_null(^"CardGems")
	assert_not_null(gems, "enemies drop gems now")
	m.call(&"_on_gem", 5)   # M77f: the first threshold is 6 (twice the Auto path's 3)
	assert_eq(int(m.get(&"waiting")), 0)
	assert_gt(float(m.widget_state()["xp"]), 0.0)
	m.call(&"_on_gem", 1)
	assert_eq(int(m.get(&"waiting")), 1, "the first threshold")
	var lo := game.loadout()
	var ranks := 0
	for w in lo.slots:
		ranks += w.rank
	await wait_physics_frames(2)
	# M74: a level is no choice: a held gun ranks up by itself, nothing opens.
	assert_eq(game.panels.mode, &"", "no panel")
	assert_false(get_tree().paused)
	var ranks2 := 0
	for w in lo.slots:
		ranks2 += w.rank
	var hp2 := (Component.find(game.player, Health) as Health).max_hp()
	assert_eq(ranks2, ranks + 1, "the pistol ranked up")
	assert_true(bool(m.widget_state()["flash"]), "the bar's flourish")
	game.card.eject(0)
	await wait_physics_frames(2)
	assert_false(is_instance_valid(gems) and gems.is_inside_tree(), "no more gems")
	var ranks3 := 0
	for w in lo.slots:
		ranks3 += w.rank
	assert_eq(ranks3, ranks2, "what it gave stays")
	assert_eq((Component.find(game.player, Health) as Health).max_hp(), hp2)


func test_time_reload_adds_the_window_and_eject_keeps_plain_reloads() -> void:
	await _boot()
	var lo := game.loadout()
	var w := lo.current()
	w.spend_round()
	assert_true(game.reload_now())
	w.reload_ticks = HotReload.gold_from()
	assert_eq(lo.press_reload(), &"", "no window without the module")
	assert_true(w.reloading())
	w.reload_left = 0.001
	await wait_physics_frames(2)
	assert_eq(w.hot_left, 0)
	game.card.slot_in("time_reload")
	assert_true(lo.hot_reload)
	w.spend_round()
	assert_true(game.reload_now())
	w.reload_ticks = HotReload.gold_from()
	assert_eq(lo.press_reload(), &"perfect", "R in the gold window")
	assert_false(w.reloading())
	assert_eq(w.mag_left, w.magazine())
	assert_gt(w.hot_left, 0, "hot rounds")
	w.spend_round()
	game.reload_now()
	w.reload_ticks = 1
	assert_eq(lo.press_reload(), &"jam", "R outside it jams")
	game.card.eject(0)
	assert_false(lo.hot_reload, "ejected: no window")
	assert_eq(w.hot_left, 0, "and no hot rounds")
	assert_true(w.has_magazine(), "the magazine stays")
	assert_true(w.reloading(), "a plain reload goes on")


func test_slow_motion_replaces_the_dash_and_gives_it_back() -> void:
	await _boot()
	game.card.slot_in("slow_motion")
	var m := game.card.module("slow_motion")
	assert_true(bool(game.player.get(&"dash_locked")), "no dash while it is slotted")
	assert_true(game.card.dash_replaced())
	m.set(&"held", true)
	m.tick(1.0 / 60.0)
	assert_true(bool(m.get(&"active")))
	assert_true(RunState.has_time_factor(&"card_slow"), "time slows through RunState")
	for i in 30:
		m.tick(1.0 / 60.0)
	assert_lt(float(m.get(&"meter")), 1.0, "the meter drains")
	for i in 400:
		m.tick(1.0 / 60.0)
	assert_false(bool(m.get(&"active")), "an empty meter ends it")
	assert_false(RunState.has_time_factor(&"card_slow"))
	m.tick(1.0 / 60.0)
	assert_false(bool(m.get(&"active")), "the key must be let go first")
	m.set(&"held", false)
	for i in 120:
		m.tick(1.0 / 60.0)
	assert_gt(float(m.get(&"meter")), Tuning.card_slow_min, "it refills")
	m.set(&"held", true)
	m.tick(1.0 / 60.0)
	assert_true(RunState.has_time_factor(&"card_slow"))
	game.card.eject(0)
	assert_false(RunState.has_time_factor(&"card_slow"), "ejected: time runs")
	assert_false(bool(game.player.get(&"dash_locked")), "and the dash is back")


func test_gold_enemies_reel_and_eject() -> void:
	await _boot()
	game.card.slot_in("gold", -1, CardModule.ONE)   # M74f: the seven is a 1.0 feature
	var m := game.card.module("gold")
	var e := CardFoes.spawn("beetle", StageRoom.floor_rect().get_center() + Vector2(200, 0))
	await wait_physics_frames(3)
	assert_true(e.has_meta(&"card_gold"))
	assert_true((e.get_node(^"Kit") as KitActor).gold, "it looks gold")
	assert_almost_eq((Component.find(e, Health) as Health).base_max_hp, Tuning.chaser_hp * Tuning.card_gold_hp * CardFoes.common_hp(1) * Tuning.card_beetle_hp, 0.01)   # M103: the stage ramp; M120: the beetle x0.7
	var bits := game.bits
	var want := 0
	var sevens := 0
	var rank := game.loadout().current().rank
	for i in 40:
		match int(m.call(&"spin")):
			0:
				want += Tuning.card_gold_bits
			2:
				want += Tuning.card_gold_gem_bits
			1:
				sevens += 1
				want += Tuning.card_gold_seven_bits   # M74: a seven pays bits, never a rank
	assert_eq(int(m.get(&"spins")), 40)
	assert_eq(game.bits - bits, want, "coins and gems pay bits")
	assert_gt(want, 0)
	assert_gt(sevens, 0)
	assert_eq(game.loadout().current().rank, rank, "M74: a 7 is no rank any more")
	(Component.find(e, Health) as Health).kill(DamageInfo.make(99.0, &"projectile", &"player", e.global_position))
	await wait_physics_frames(2)
	assert_eq(int(m.get(&"spins")), 41, "a gold kill spins the reel")
	var paid := game.bits
	game.card.eject(0)
	var e2 := CardFoes.spawn("beetle", StageRoom.floor_rect().get_center() + Vector2(200, 0))
	await wait_physics_frames(3)
	assert_false(e2.has_meta(&"card_gold"), "ejected: plain enemies")
	assert_false((e2.get_node(^"Kit") as KitActor).gold)
	assert_eq(game.bits, paid, "the bits stay")


func test_anticipation_marks_and_door_signs() -> void:
	await _boot()
	game.card.slot_in("anticipation")
	game.card.upgrade(0)   # M74: the door signs come with 1.0
	var marks := game.world.get_node_or_null(^"TellMarks") as TellMarks
	assert_not_null(marks)
	var side: String = game.room().doors.keys()[0]
	var behind := game.stage.rooms[game.room().doors[side]]
	var sign := game.room_view.sign_of(side)
	assert_eq(int(sign["count"]), behind.spawns.size(), "the door shows what waits")
	assert_eq(bool(sign["safe"]), behind.spawns.is_empty() or behind.cleared)
	var spy := CardFoes.spawn("spy", StageRoom.floor_rect().get_center() + Vector2(250, 0))
	await wait_physics_frames(3)
	spy.set(&"_windup_left", -1.0)
	(spy.get_node(^"Visual") as RectVisual).telegraph = 0.0
	assert_eq(marks.marks().size(), 0, "nothing to tell yet")
	spy.set(&"_windup_left", 0.3)
	assert_true(TellMarks.telling(spy))
	var got := marks.marks()
	assert_eq(got.size(), 1)
	assert_eq(String(got[0]["kind"]), "line", "the spy's line of fire")
	assert_eq(int(game.card.module("anticipation").widget_state()["tells"]), 1)
	game.card.eject(0)
	await wait_physics_frames(2)
	assert_false(is_instance_valid(marks) and marks.is_inside_tree(), "ejected: no marks")
	assert_eq(game.room_view.sign_of(side), {})


func test_bullet_time_needs_touching_bays() -> void:
	# M78a (v16): TIME x2 (any two TIME modules on the card) became BULLET TIME, positional: Slow
	# motion and Anticipation must sit in touching bays.
	await _boot()
	game.card.slot_in("slow_motion")
	game.card.slot_in("booster")
	var m := game.card.module("slow_motion")
	m.set(&"held", true)
	m.tick(1.0 / 60.0)
	m.set(&"meter", 0.5)
	m.on_kill(null, _hit())
	assert_almost_eq(float(m.get(&"meter")), 0.5, 0.0001, "no bonus alone")
	game.card.slot_in("anticipation")
	assert_eq(game.card.combos(), [], "bays 0 and 2 do not touch")
	m.on_kill(null, _hit())
	assert_almost_eq(float(m.get(&"meter")), 0.5 + Tuning.card_combo_bullet_refund, 0.0001, "M89: BULLET TIME works apart")
	assert_true(game.card.move(2, 1))
	assert_eq(game.card.combos(), [], "M95: touching, but Slow motion's red bottom misses Anticipation's violet top")
	m.on_kill(null, _hit())
	assert_almost_eq(float(m.get(&"meter")), 0.5 + 2.0 * Tuning.card_combo_bullet_refund, 0.0001, "BULLET TIME still on")


# --- the offer ---------------------------------------------------------------------------------

func test_offer_rhythm_and_never_a_slotted_module() -> void:
	assert_true(CardOffers.due(1))
	assert_false(CardOffers.due(2))
	assert_true(CardOffers.due(3))
	assert_false(CardOffers.due(4))
	assert_true(CardOffers.due(5))
	var card := GameCard.new(null, 4)
	for id: String in ["booster", "gold", "level_up", "time_reload"]:
		card.slot_in(id)
	var offers := CardOffers.new()
	var rng := _rng(3)
	for i in 30:
		var o := offers.make(card, i % 4, 5.0 * i, rng)
		assert_false(card.has(String(o["id"])), "never a slotted module")
	card = GameCard.new(null, CardModules.ids().size())
	for id in CardModules.ids():
		card.slot_in(id)
	assert_eq(offers.make(card, 0, 0.0, rng), {}, "nothing left to offer")


func test_offer_is_reactive_when_the_room_went_badly() -> void:
	var card := GameCard.new(null, 4)
	var offers := CardOffers.new()
	var o := offers.make(card, Tuning.card_hits_reactive, 5.0, _rng(1))
	assert_eq(String(o["id"]), "anticipation")
	assert_eq(String(o["flavour"]), "reactive")
	o = offers.make(card, 0, Tuning.card_slow_clear_s + 1.0, _rng(1))
	assert_eq(String(o["id"]), "booster")


func test_same_seed_same_offer_sequence() -> void:
	var runs: Array = []
	for n in 2:
		var card := GameCard.new(null, 4)
		var offers := CardOffers.new()
		var rng := _rng(77)
		var seq: Array = []
		for i in 9:
			var o := offers.room_cleared(card, 0, 5.0, rng)
			seq.append(String(o.get("id", "")) + "|" + String(o.get("flavour", "")))
			if not o.is_empty() and not card.full():
				card.slot_in(String(o["id"]))
		runs.append(seq)
	assert_eq(runs[0], runs[1])
	assert_ne(runs[0][0], "|", "the first cleared room brings one")
	assert_eq(runs[0][1], "|", "the second does not")


func test_offer_only_after_a_clear_take_and_decline() -> void:
	await _boot()
	assert_true(game.offer.is_empty(), "nothing offered at the start")
	var side: String = game.room().doors.keys()[0]
	await _go(side)
	await wait_physics_frames(10)
	assert_gt(game.enemies_left(), 0)
	assert_true(game.offer.is_empty(), "never mid-fight")
	assert_false(game.take_offer())
	await _kill_all()
	await wait_physics_frames(4)
	assert_true(game.room().cleared)
	# M106: a clear pops no chip (a carrier brings it); the mascot's offer path is still tested.
	assert_true(game.offer.is_empty(), "M106: no chip after a clear")
	game._show_offer(game.offers.debug_next(game.card))
	assert_false(game.offer.is_empty())
	assert_false(game.perch.away, "M74f: the mascot stays on its ledge")
	assert_eq(game.perch.line, String(game.offer.get("line", game.perch.line)), "and says the offer's line from there")
	var id := String(game.offer["id"])
	game.player.global_position = game.offer_spot + Vector2(Tuning.card_offer_reach * 3.0, 0)
	await wait_process_frames(2)
	game.press(&"interact")
	assert_false(game.card.has(id), "too far to take")
	assert_false(game.offer_view.cap_shown(), "no key far away")
	await wait_process_frames(2)
	assert_eq(game.tower.preview, "")
	game.player.global_position = game.offer_spot + Vector2(Tuning.TILE * 1.9, 0)
	await wait_process_frames(2)
	assert_true(game.offer_view.cap_shown(), "the E cap pops when close")
	assert_eq(game.tower.preview, id, "the tower shows where it would go")
	game.press(&"interact")
	assert_true(game.card.has(id), "E takes it")
	assert_true(game.offer.is_empty())
	assert_false(game.perch.away)
	assert_eq(game.tower.widget_of(game.card.find(id)), id, "its widget is on the tower")
	await wait_process_frames(2)
	assert_eq(game.tower.preview, "")
	# Walking out declines (M153: once the clear's door has slid open behind the player).
	while Time.get_ticks_msec() < game._door_hold:
		await wait_process_frames(1)
	game._show_offer(game.offers.debug_next(game.card))
	var other := String(game.offer["id"])
	await _go(Stage.OPPOSITE[side])
	assert_true(game.offer.is_empty())
	assert_false(game.card.has(other))


func test_full_card_swap() -> void:
	await _boot()
	for id: String in ["booster", "slow_motion", "gold", "level_up"]:
		game.card.slot_in(id)
	assert_true(game.card.full())
	game._show_offer({"id": "anticipation", "flavour": "plain", "line": "x"})
	game.player.global_position = game.offer_spot
	game.press(&"interact")
	assert_eq(game.panels.mode, &"swap", "a full card asks which one goes")
	assert_true(get_tree().paused)
	assert_true(game.tower.swap_on)
	game.close_swap()
	assert_false(get_tree().paused)
	assert_eq(game.card.ids(), ["booster", "slow_motion", "gold", "level_up"] as Array[String], "cancel keeps the card")
	assert_false(game.offer.is_empty(), "the offer still stands")
	game.take_offer()
	var ev := InputEventKey.new()
	ev.keycode = KEY_2
	ev.pressed = true
	game.panels.key(ev)
	assert_eq(game.tower.swap_sel, 1)
	assert_true(bool(game.panels.lose["dash"]), "the panel shows the dash coming back")
	ev = InputEventKey.new()
	ev.keycode = KEY_ENTER
	ev.pressed = true
	game.panels.key(ev)
	assert_eq(game.card.ids(), ["booster", "anticipation", "gold", "level_up"] as Array[String])
	assert_false(bool(game.player.get(&"dash_locked")), "slow motion went: the dash is back")
	assert_false(get_tree().paused)
	assert_true(game.offer.is_empty())


# --- the art -----------------------------------------------------------------------------------

func test_a_widget_and_a_chip_per_module() -> void:
	var seen := {}
	for id in CardModules.ids():
		var w := KitCard.widget(id, {}, 0.0)
		assert_eq(Vector2i(w.w, w.h), Vector2i(KitCard.WW, KitCard.WH), id)
		assert_gt(w.count(), KitCard.WW * KitCard.WH * 9 / 10, "%s fills its mount" % id)
		var chip := KitCard.chip(id, CardModules.tag_of(id))
		assert_eq(Vector2i(chip.w, chip.h), KitCard.CHIP)
		var key := chip.img.get_data().hex_encode()
		assert_false(seen.has(key), "%s has its own chip" % id)
		seen[key] = true
	await _boot()
	for id: String in ["gold", "booster", "time_reload", "anticipation"]:
		game.card.slot_in(id)
	for i in 4:
		assert_eq(game.tower.widget_of(i), game.card.at(i).id)


# --- M71b.1 ------------------------------------------------------------------------------------

func _fire(from: Vector2, dir: Vector2) -> Node2D:
	return RunState.spawn(preload("res://entities/projectile.tscn"), from, {&"velocity": dir * Tuning.projectile_speed,
		&"faction": &"player", &"kind": &"player_projectile", &"damage": 0.01}) as Node2D


func _fly(shot: Node2D, frames: int) -> void:
	for i in frames:
		if not is_instance_valid(shot) or shot.is_queued_for_deletion():
			return
		await wait_physics_frames(1)


func test_a_shot_at_the_drawn_body_always_hits() -> void:
	await _boot()
	RunState.invincible = true
	var c := StageRoom.floor_rect().get_center()
	for id: String in CardFoes.IDS:
		for gold: bool in [false, true]:
			if gold:
				game.card.slot_in("gold")
			for dist: float in [40.0, 160.0, 300.0]:
				# Aimed at the middle, at the head (above the body's own box) and grazing each flank.
				for spot: String in ["mid", "head", "left", "right"]:
					for e in get_tree().get_nodes_in_group(&"enemy"):
						e.free()
					for s in get_tree().get_nodes_in_group(&"player_projectile"):
						s.free()
					var foe := CardFoes.spawn(id, c) as Node2D
					foe.set_physics_process(false)
					await wait_physics_frames(2)
					# M107: a spy's first frame may already set a move (it comes in without sight): stand it still.
					var mv: Variant = foe.get(&"mover")
					if mv is Mover:
						(mv as Mover).wish = Vector2.ZERO
						(mv as Mover).process_mode = Node.PROCESS_MODE_DISABLED
						(foe as CharacterBody2D).velocity = Vector2.ZERO
					var box := (foe.get_node(^"Kit") as KitActor).body_rect()
					box.position += foe.global_position
					var hp := Component.find(foe, Health) as Health
					var before := hp.hp()
					var target := box.get_center()
					var from := target + Vector2(0, dist + box.size.y / 2.0)
					var dir := Vector2.UP
					match spot:
						"head":
							target = Vector2(box.get_center().x, box.position.y + 4.0)
							from = target + Vector2(-(dist + box.size.x / 2.0), 0)
							dir = Vector2.RIGHT
						"left":
							from.x = box.position.x + 2.0
						"right":
							from.x = box.end.x - 2.0
					var shot := _fire(from, dir)
					await _fly(shot, 60)
					assert_lt(hp.hp(), before, "%s%s at %d px, %s" % [id, " (gold)" if gold else "", int(dist), spot])
			if gold:
				game.card.eject(0)


func test_a_shot_past_the_sprite_misses_and_walls_still_stop_it() -> void:
	await _boot()
	var c := StageRoom.floor_rect().get_center()
	var foe := CardFoes.spawn("beetle", c) as Node2D
	foe.set_physics_process(false)
	await wait_physics_frames(2)
	var box := (foe.get_node(^"Kit") as KitActor).body_rect()
	box.position += foe.global_position
	var hp := Component.find(foe, Health) as Health
	var before := hp.hp()
	var shot := _fire(Vector2(box.end.x + Tuning.card_shot_grace + 6.0, box.end.y + 200.0), Vector2.UP)
	await _fly(shot, 30)
	assert_eq(hp.hp(), before, "a shot beside the sprite does not hit")
	assert_eq(CardGame._segment_enters(Vector2(0, 0), Vector2(10, 0), Rect2(4, -1, 2, 2)), 0.4)
	assert_eq(CardGame._segment_enters(Vector2(0, 5), Vector2(10, 5), Rect2(4, -1, 2, 2)), -1.0)


func test_every_weapon_has_a_magazine_and_reloads() -> void:
	await _boot()
	var lo := game.loadout()
	lo.give(&"shotgun")
	await wait_physics_frames(2)
	assert_false(lo.hot_reload, "no timing window in the base game")
	assert_eq(lo.held(&"pistol").magazine(), Tuning.card_mag_default)
	assert_eq(lo.held(&"shotgun").magazine(), Tuning.card_mag_shotgun)
	assert_eq(int(game.tower.card(0)["max_rounds"]), Tuning.card_mag_default, "the tower's tray is real")
	var w := lo.current()
	for i in w.magazine():
		assert_false(w.reloading())
		w.spend_round()
	assert_true(w.reloading(), "an empty magazine reloads by itself")
	assert_false(lo.can_fire(), "no shot while it reloads")
	assert_almost_eq(w.reload_total, Tuning.card_reload_s, 0.001)
	await wait_process_frames(2)
	var kit := game.player.get_node(^"Kit") as KitActor
	assert_eq(kit.ammo_max, w.magazine(), "the rounds show over the player")
	assert_gte(kit.ammo_frac, 0.0, "dimmed with a fill while reloading")
	lo.select_slot(1)
	await wait_physics_frames(int(Tuning.card_reload_s * 60.0) + 4)
	assert_eq(w.mag_left, w.magazine(), "the holstered weapon finished its reload")
	lo.select_slot(0)
	assert_false(game.reload_now(), "a full magazine does not reload")
	w.spend_round()
	assert_true(game.reload_now(), "R reloads early")
	lo.replace_slot(1, &"launcher", 1)
	await wait_physics_frames(2)
	assert_eq(lo.slots[1].magazine(), Tuning.card_mag_launcher, "a weapon a pack dealt gets one too")
	# A pick or slow motion mid-reload leaves it running.
	game.card.slot_in("slow_motion")
	game.card.module("slow_motion").set(&"held", true)
	game.ask_replace(&"laser", func(_c: Dictionary) -> void: pass)   # M74: the one panel left that asks
	game._on_replaced(-1)
	assert_true(w.reloading(), "still reloading after the pick")
	await wait_physics_frames(int(Tuning.card_reload_s * 60.0 / Tuning.card_slow_factor) + 10)   # game time is slowed
	assert_eq(w.mag_left, w.magazine())


# --- M71b.2 ------------------------------------------------------------------------------------

func test_install_sequence_phases_and_the_seat() -> void:
	assert_eq(Tower.phase_at(-0.1), "out")
	assert_eq(Tower.phase_at(0.1), "fly")
	assert_eq(Tower.phase_at(0.3), "seat")
	assert_eq(Tower.phase_at(0.7), "build")
	assert_eq(Tower.phase_at(1.0), "sweep")
	assert_eq(Tower.phase_at(Tower.IN_TIME), "")
	assert_eq(Tower.phase_at(0.1, true), "fly")
	assert_eq(Tower.phase_at(Tower.PLAIN_TIME, true), "", "reduce_flashing: a quick slide and fade")
	assert_between(Tower.IN_TIME, 0.9, 1.2)
	var seat := Vector2(70, 100)
	assert_eq(Tower.fly_pos(Vector2(300, 200), seat, 0.0), Vector2(300, 200))
	assert_eq(Tower.fly_pos(Vector2(300, 200), seat, 1.0).round(), seat, "the chip lands in its bay")
	assert_lt(Tower.fly_pos(Vector2(300, 200), seat, 0.5).y, 150.0, "on an arc")
	await _boot()
	game.card.slot_in("booster")
	assert_true(game.card.has("booster"), "the mechanic is live at once")
	assert_eq(game.tower.phase_of(0), "fly")
	assert_eq(game.installs, 0)
	game.tower.time_shift += int((Tower.FLY + 0.05) * 1000.0)
	await wait_process_frames(2)
	assert_eq(game.installs, 1, "the chip seated: the game got its hit")
	assert_eq(game.tower.phase_of(0), "seat")
	game.tower.time_shift += int(Tower.IN_TIME * 1000.0)
	OS.delay_msec(80)
	await wait_process_frames(3)
	assert_eq(game.tower.phase_of(0), "", "the sequence ends")
	assert_false(RunState.has_time_factor(CardGame.HITSTOP), "the hit-stop is over")
	game.card.eject(0)
	assert_eq(game.tower.widget_of(0), "")
	# A sweep runs each widget's gauge once without touching the module.
	for id in CardModules.ids():
		var s := {"fill": 0.0, "xp": 0.0}
		var mid := KitCard.sweep_state(id, s, 0.5)
		assert_ne(mid, s, "%s sweeps" % id)
		assert_eq(s, {"fill": 0.0, "xp": 0.0})


func test_rounds_are_bullets_and_the_reload_is_a_bar() -> void:
	var seen := {}
	for kind: String in ["pistol", "shotgun", "launcher", "laser"]:
		var full := KitCard.ammo_row(kind, 4, 4, 0)
		var spent := KitCard.ammo_row(kind, 1, 4, 0)
		assert_eq(full.w, 4 * KitCard.round_width(kind) + 1, "%s: a compact row" % kind)
		assert_ne(full.img.get_data(), spent.img.get_data(), "%s: spent rounds are gone from the row" % kind)
		var key := KitCard.round_buf(kind).img.get_data().hex_encode()
		assert_false(seen.has(key), "%s has its own round" % kind)
		seen[key] = true
	# M117.6: the reload is a horizontal bar (the ring before).
	var bar0 := KitCard.reload_bar("pistol", 0.1)
	var bar1 := KitCard.reload_bar("pistol", 0.9)
	assert_eq(Vector2i(bar0.w, bar0.h), Vector2i(KitCard.BAR_W, KitCard.BAR_H))
	assert_ne(bar0.img.get_data(), bar1.img.get_data(), "it fills")
	assert_ne(KitCard.reload_bar("pistol", 0.5, 0.4, 0.6).img.get_data(), KitCard.reload_bar("pistol", 0.5).img.get_data(), "the window is drawn")
	assert_ne(KitCard.reload_bar("pistol", 0.5, 0.4, 0.6, true).img.get_data(), KitCard.reload_bar("pistol", 0.5, 0.4, 0.6).img.get_data(), "a jam is red")
	await _boot()
	game.loadout().give(&"shotgun")
	var kit := game.player.get_node(^"Kit") as KitActor
	var w := game.loadout().current()
	await wait_process_frames(2)
	assert_eq(kit.ammo_kind, "pistol")
	assert_false(kit.reload_bar_shown(), "the bullets show")
	w.spend_round()
	game.reload_now()
	await wait_process_frames(2)
	assert_true(kit.reload_bar_shown(), "reloading: the bar takes their place")
	assert_eq(kit.ammo_to, 0.0, "no window without Time-reload")
	game.card.slot_in("time_reload")
	await wait_process_frames(2)
	assert_gt(kit.ammo_to, kit.ammo_from, "Time-reload: the gold arc")
	w.reload_ticks = 1
	game.loadout().press_reload()
	await wait_process_frames(2)
	assert_true(kit.ammo_jam, "a miss jams the bar")
	game.loadout().select_slot(1)
	await wait_process_frames(2)
	assert_eq(kit.ammo_kind, "shotgun")
	assert_false(kit.reload_bar_shown())


func test_m147_2_the_preview_ghost_shows_the_chips_own_state() -> void:
	await _boot()
	var side: String = game.room().doors.keys()[0]
	await _go(side)
	await _kill_all()
	await wait_physics_frames(4)
	for st in [CardModule.PROTOTYPE, CardModule.OVERCLOCKED, CardModule.ONE]:
		game._show_offer(game.offers.debug_next(game.card))
		game.offer["state"] = st
		game.player.global_position = game.offer_spot + Vector2(Tuning.TILE * 1.9, 0)
		await wait_process_frames(2)
		assert_eq(game.tower.preview, String(game.offer["id"]))
		assert_eq(game.tower.preview_state, st, "the ghost is the chip's state, not always 1.0")
