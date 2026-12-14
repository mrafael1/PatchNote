extends GutTest
## M132 (owner approved as drafted 2026-12-14): the OVERHEAT module (RISK): no cooldown on the dash
## and the module keys, each use heats a bar that cools. Pairs COOLANT (Flask) and RED HOT (Parry).
## M132.2 (owner 2026-12-14, after playing it): a full bar starts a 2 s COOLING delay at every state
## (no dash, no module key; the bar drains over it); PROTOTYPE also pays a heart, 1.0 pays nothing
## (the x1.25 boost is gone), OVERCLOCKED vents and pays nothing, evolved a room's first full bar has
## no delay; COOLANT's drink ends the delay.
## The M132.2 tests fail on the M132.1 tree (no cooling(), no CardGame.heat_locked, a heart at 1.0,
## the dash never refused).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m132_check/runs.jsonl"

var game: CardGame


func before_each() -> void:
	SaveGame.go_inert()
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


func after_each() -> void:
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


func _boot() -> void:
	CardGame.next_stage_no = 1
	CardGame.next_seed = 7
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true
	game.legend_show.manual = true
	await _kill_all()
	await wait_physics_frames(1)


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
				h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position, &""))
		await wait_physics_frames(4)
	for p in get_tree().get_nodes_in_group(&"enemy_projectile"):
		p.queue_free()
	await wait_physics_frames(1)


func _slot(id: String, bay: int, state := 0) -> CardModule:
	assert_true(game.card.slot_in(id, bay, state), "slot %s in bay %d" % [id, bay])
	return game.card.module(id)


func _me() -> Vector2:
	return game.player.global_position


func _health() -> Health:
	return Component.find(game.player, Health) as Health


func _dasher() -> Dasher:
	return Component.find(game.player, Dasher) as Dasher


## A held-still enemy `off` from the player (40 HP).
func _foe(off: Vector2) -> Node2D:
	var foe := CardFoes.spawn("trojan", _me() + off) as Node2D
	await wait_physics_frames(2)
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	foe.global_position = _me() + off
	var h := Component.find(foe, Health) as Health
	h.min_max_hp = 40.0
	h.hp_ratio = 1.0
	return foe


func _hp(foe: Node) -> float:
	return (Component.find(foe, Health) as Health).hp()


## Mortal, no i-frames left, full hearts.
func _mortal() -> Health:
	RunState.invincible = false
	var h := _health()
	h.set(&"_invuln_until", -1.0)
	h.hp_ratio = 1.0
	return h


# --- 1. the module and the table ----------------------------------------------------------------

func test_overheat_is_a_risk_module_with_teeth_art_and_three_widgets() -> void:
	assert_true(CardModules.has("overheat"))
	assert_eq(CardModules.tag_of("overheat"), "RISK")
	assert_eq(CardModules.title_of("overheat"), "Overheat")
	assert_false(CardModules.replaces_dash("overheat"), "the dash stays the dash")
	assert_eq(CardCombos.edge_colours("overheat"), ["orange", "violet"] as Array[String])
	assert_true(KitStates.COLOUR.has("overheat") and KitStates.PLATES.has("overheat") and "overheat" in KitStates.BY_LEVEL)
	assert_gt(KitCard.icon("overheat", "RISK").count(), 40, "its icon draws")
	var s := {"heat": 0.6}
	var a := KitCard.widget("overheat", s, 0.2, 0).img.get_data()
	var b := KitCard.widget("overheat", s, 0.2, 1).img.get_data()
	var c := KitCard.widget("overheat", s, 0.2, 2).img.get_data()
	assert_ne(a, b)
	assert_ne(b, c)
	assert_ne(KitCard.widget("overheat", {"heat": 0.9}, 0.0, 0).img.get_data(), KitCard.widget("overheat", {"heat": 0.1}, 0.0, 0).img.get_data(), "the bar shows the heat")
	assert_ne(KitCard.widget("overheat", {"heat": 0.5, "lock": 0.5}, 0.0, 1).img.get_data(), KitCard.widget("overheat", {"heat": 0.5}, 0.0, 1).img.get_data(), "the delay mark lights while it cools")
	assert_ne(KitCard.widget("overheat", {"heat": 0.3, "vent": true}, 0.0, 2).img.get_data(), KitCard.widget("overheat", {"heat": 0.3}, 0.0, 2).img.get_data(), "the vent lamp")


func test_coolant_and_red_hot_are_card_wide_pairs_in_the_table() -> void:
	assert_eq(CardCombos.members(CardCombos.COOLANT), ["overheat", "flask"])
	assert_eq(CardCombos.members(CardCombos.RED_HOT), ["overheat", "parry"])
	for name: String in [CardCombos.COOLANT, CardCombos.RED_HOT]:
		assert_true(CardCombos.DESC.has(name) and String(CardCombos.DESC[name]).length() <= 22, "%s's line" % name)
		assert_eq(CardCombos.source(name), "overheat")
		assert_true(KitRoute.GLYPHS.has(name), "%s has a glyph" % name)
		assert_false(CardCombos.snaps(name), "%s: card-wide" % name)
		assert_false(CardCombos.legendary(name))
	assert_true(CardCombos.COOLANT in CardCombos.formed(["overheat", "gold", "", "flask"]), "COOLANT works card-wide")
	assert_true(CardCombos.RED_HOT in CardCombos.formed(["parry", "", "gold", "overheat"]), "RED HOT works card-wide")
	assert_false(CardCombos.RED_HOT in CardCombos.formed(["overheat", "", "", ""]))
	assert_eq(CardCombos.TABLE.size(), 46)   # M138.2: MUTAGEN, GUN DOG, BLOWBACK, CTRL+Z; M138: QUANTIZE; M137.2: CLICK TO HOOK, COPY PASTE, IN TIME; M137.1: STRATEGY SQUAD folded into STRATEGY MODE; M137: HOTFIX; M134.1: PIGGYBACK's second row (Bank + Level-up)   # M132.5: SHORT CIRCUIT parked; M132.2: JUMPER is gone


# --- 2. no cooldown, heat --------------------------------------------------------------------------

func test_the_dash_has_no_cooldown_each_dash_heats_and_an_eject_gives_both_back() -> void:
	await _boot()
	var o := _slot("overheat", 0)
	var d := _dasher()
	assert_true(d.try_dash(Vector2.RIGHT))
	await wait_physics_frames(2)
	assert_true(d.is_ready(), "no cooldown")
	assert_almost_eq(float(o.get(&"heat")), Tuning.card_heat_use, 0.02, "a dash heats 25%")
	assert_true(d.try_dash(Vector2.LEFT))
	await wait_physics_frames(2)
	assert_almost_eq(float(o.get(&"heat")), 2.0 * Tuning.card_heat_use, 0.03, "two dashes: 50%")
	assert_eq(int(o.get(&"uses")), 2)
	game.card.eject(0)
	assert_eq(float(o.get(&"heat")), 0.0, "ejected: the heat is gone")
	assert_true(d.try_dash(Vector2.RIGHT))
	await wait_physics_frames(2)
	assert_false(d.is_ready(), "ejected: the dash cools again")


func test_every_module_key_loses_its_cooldown_and_heats() -> void:
	await _boot()
	var o := _slot("overheat", 0)
	var tele := _slot("teleport", 1)
	var parry := _slot("parry", 2)
	await wait_physics_frames(1)
	var max_c := int(tele.call(&"max_charges"))
	assert_true(bool(tele.call(&"blink", Vector2.RIGHT)))
	await wait_physics_frames(2)
	assert_eq(int(tele.get(&"charges")), max_c, "the blink is back at once")
	assert_eq(float(tele.get(&"cooldown")), 0.0)
	assert_almost_eq(float(o.get(&"heat")), Tuning.card_heat_use, 0.02, "a blink heats 25%")
	assert_true(bool(parry.call(&"start")))
	parry.set(&"stance_left", 0.0)
	parry.call(&"_end")   # a miss: it would cool 1.5 s
	await wait_physics_frames(2)
	assert_eq(float(parry.get(&"cool_left")), 0.0, "a missed parry does not cool")
	assert_almost_eq(float(o.get(&"heat")), 2.0 * Tuning.card_heat_use, 0.03, "a stance heats 25%")
	game.card.eject(1)
	var hook := _slot("grapple", 1)
	await wait_physics_frames(1)
	hook.set(&"cooldown", 1.5)
	await wait_physics_frames(1)
	assert_eq(float(hook.get(&"cooldown")), 0.0, "the hook's cooldown too")
	game.card.eject(1)
	var beast := _slot("transform", 1, CardModule.ONE)
	beast.set(&"_leap_cool", 1.0)
	beast.set(&"gauge", 99)
	await wait_physics_frames(1)
	assert_eq(float(beast.get(&"_leap_cool")), 0.0, "the beast's leap too")
	assert_eq(int(beast.get(&"gauge")), 99, "a gauge is not a cooldown: untouched")


func test_heat_cools_twenty_percent_a_second() -> void:
	await _boot()
	var o := _slot("overheat", 0)
	o.set(&"heat", 0.6)
	await wait_physics_frames(60)
	assert_almost_eq(float(o.get(&"heat")), 0.6 - Tuning.card_heat_cool, 0.03, "one second: -20%")


func test_a_prototype_full_bar_waits_out_i_frames_then_costs_a_heart_and_locks() -> void:
	await _boot()
	var o := _slot("overheat", 0)
	var h := _mortal()
	var hp := h.hp()
	h.grant_invulnerability(0.5)
	o.set(&"heat", 1.0)
	await wait_physics_frames(3)
	assert_eq(h.hp(), hp, "i-frames: the bar waits")
	assert_eq(float(o.get(&"heat")), 1.0, "...full")
	assert_true(bool(o.widget_state()["wait"]))
	assert_false(bool(o.call(&"cooling")), "no delay yet")
	await wait_physics_frames(40)
	assert_almost_eq(h.hp(), hp - Tuning.card_heat_heart, 0.001, "then the heart")
	assert_eq(int(o.get(&"hearts")), 1)
	assert_true(bool(o.call(&"cooling")), "and the cooling delay")
	assert_eq(int(o.get(&"locks")), 1)
	await wait_physics_frames(roundi(Tuning.card_heat_lock * 60.0) + 2)
	assert_false(bool(o.call(&"cooling")))
	assert_eq(float(o.get(&"heat")), 0.0, "the bar drained to empty over the delay")
	assert_almost_eq(h.hp(), hp - Tuning.card_heat_heart, 0.001, "one heart only")


func test_while_the_full_bar_waits_the_dash_cools_as_usual() -> void:
	await _boot()
	var o := _slot("overheat", 0)
	_mortal().grant_invulnerability(1.0)
	o.set(&"heat", 1.0)
	await wait_physics_frames(2)
	var d := _dasher()
	assert_true(d.try_dash(Vector2.RIGHT))
	await wait_physics_frames(2)
	assert_false(d.is_ready(), "no endless i-frame chain at a full bar")


# --- 3. the states ------------------------------------------------------------------------------------

func test_the_cooling_delay_refuses_the_dash_then_allows_it() -> void:
	await _boot()
	var o := _slot("overheat", 0, CardModule.ONE)
	var d := _dasher()
	assert_eq(Tuning.card_heat_lock, 2.0)
	for i in 5:
		assert_true(d.try_dash(Vector2.RIGHT if i % 2 == 0 else Vector2.LEFT), "dash %d: no cooldown" % i)
		await wait_physics_frames(14)
	assert_true(bool(o.call(&"cooling")), "the fifth dash filled the bar (4 x 25% less what cooled): cooling")
	assert_true(game.heat_locked())
	assert_true(bool(game.player.get(&"dash_locked")), "the dash key is locked")
	assert_false(d.try_dash(Vector2.RIGHT), "the dash is refused")
	await wait_physics_frames(60)
	assert_false(d.try_dash(Vector2.RIGHT), "still refused a second in")
	assert_almost_eq(float(o.get(&"heat")), float(o.get(&"lock_left")) / Tuning.card_heat_lock, 0.02, "the bar drains with the delay")
	assert_between(float(o.get(&"heat")), 0.2, 0.6)
	assert_eq(int(o.get(&"uses")), 5, "nothing heats while it cools")
	await wait_physics_frames(70)
	assert_false(bool(o.call(&"cooling")), "2 s later it is over")
	assert_false(bool(game.player.get(&"dash_locked")))
	assert_true(d.try_dash(Vector2.RIGHT), "the dash is back")
	await wait_physics_frames(2)
	assert_true(d.is_ready(), "with no cooldown, as before")


func test_the_cooling_delay_refuses_every_module_key() -> void:
	await _boot()
	var o := _slot("overheat", 0, CardModule.ONE)
	var tele := _slot("teleport", 1)
	var parry := _slot("parry", 2)
	var beast := _slot("transform", 3, CardModule.ONE)
	await wait_physics_frames(1)
	beast.set(&"gauge", 999)
	assert_true(bool(beast.call(&"full")))
	o.set(&"heat", 1.0)
	await wait_physics_frames(2)
	assert_true(bool(o.call(&"cooling")))
	assert_false(bool(tele.call(&"blink", Vector2.RIGHT)), "no blink")
	assert_false(bool(parry.call(&"start")), "no parry")
	assert_false(bool(beast.call(&"start")), "no form")
	assert_gt(float(beast.get(&"_leap_cool")), 1.0, "the leap is held")
	game.card.eject(3)
	var hook := _slot("grapple", 3)
	await wait_physics_frames(2)
	assert_false(bool(hook.call(&"throw", Vector2.RIGHT)), "no hook")
	var src := FileAccess.get_file_as_string("res://card/modules/mod_slow_motion.gd") + FileAccess.get_file_as_string("res://card/modules/mod_trainer.gd") \
			+ FileAccess.get_file_as_string("res://card/card_strategy.gd")
	assert_eq(src.count("game.heat_locked()"), 3, "Slow motion's start, Trainer's E and STRATEGY MODE's DASH ask too")
	await wait_physics_frames(roundi(Tuning.card_heat_lock * 60.0))
	assert_false(bool(o.call(&"cooling")))
	assert_true(bool(parry.call(&"start")), "after it: the parry")
	assert_true(bool(tele.call(&"blink", Vector2.RIGHT)) or bool(tele.call(&"blink", Vector2.LEFT)), "and the blink")


func test_one_point_oh_a_full_bar_takes_no_heart_only_the_delay() -> void:
	await _boot()
	var o := _slot("overheat", 0, CardModule.ONE)
	var h := _mortal()
	var hp := h.hp()
	o.set(&"heat", 1.0)
	await wait_physics_frames(2)
	assert_eq(h.hp(), hp, "1.0: no heart")
	assert_eq(int(o.get(&"hearts")), 0)
	assert_true(bool(o.call(&"cooling")), "only the delay")
	assert_eq(int(o.get(&"vents")), 0)
	assert_false(game.has_method(&"heat_boost"), "the x1.25 boost is gone")
	assert_false(o.has_method(&"boosting"))
	assert_null(Tuning.get(&"card_heat_boost"))


func test_overclocked_vents_a_blast_and_locks_with_no_heart() -> void:
	await _boot()
	var o := _slot("overheat", 0, CardModule.OVERCLOCKED)
	var foe := await _foe(Vector2(60, 0))
	var far := await _foe(Vector2(Tuning.card_heat_vent_radius + 120.0, 0))
	var h := _mortal()
	var hp := h.hp()
	o.set(&"heat", 1.0)
	await wait_physics_frames(2)
	assert_almost_eq(_hp(foe), 40.0 - Tuning.card_heat_vent_damage, 0.01, "the vent hits the near one")
	assert_eq(_hp(far), 40.0, "not past its radius")
	assert_eq(h.hp(), hp, "no heart")
	assert_eq(int(o.get(&"vents")), 1)
	assert_true(bool(o.call(&"cooling")), "and the delay")
	await wait_physics_frames(roundi(Tuning.card_heat_lock * 60.0) + 2)
	o.set(&"heat", 1.0)
	await wait_physics_frames(2)
	assert_eq(h.hp(), hp, "the second: no heart either")
	assert_eq(int(o.get(&"vents")), 2)


func test_evolved_the_rooms_first_full_bar_has_no_delay() -> void:
	await _boot()
	var o := _slot("overheat", 0, CardModule.OVERCLOCKED)
	o.set_evolved(true)
	var foe := await _foe(Vector2(60, 0))
	var h := _mortal()
	var hp := h.hp()
	o.set(&"heat", 1.0)
	await wait_physics_frames(2)
	assert_false(bool(o.call(&"cooling")), "the room's first: no cooling delay")
	assert_eq(int(o.get(&"free_vents")), 1)
	assert_eq(int(o.get(&"vents")), 1, "it still vents")
	assert_lt(_hp(foe), 40.0)
	assert_lt(float(o.get(&"heat")), 0.01, "the bar is empty")
	assert_true(_dasher().try_dash(Vector2.RIGHT), "the dash goes on")
	await wait_physics_frames(14)
	o.set(&"heat", 1.0)
	await wait_physics_frames(2)
	assert_true(bool(o.call(&"cooling")), "the second: the delay")
	assert_eq(h.hp(), hp, "never a heart overclocked")
	await wait_physics_frames(roundi(Tuning.card_heat_lock * 60.0) + 2)
	o.on_room_entered(game.room())
	o.set(&"heat", 1.0)
	await wait_physics_frames(2)
	assert_false(bool(o.call(&"cooling")), "a new room: free again")
	assert_eq(int(o.get(&"free_vents")), 2)


func test_evolved_at_prototype_the_free_bar_costs_no_heart_either() -> void:
	await _boot()
	var o := _slot("overheat", 0)
	o.set_evolved(true)
	var h := _mortal()
	var hp := h.hp()
	o.set(&"heat", 1.0)
	await wait_physics_frames(2)
	assert_eq(h.hp(), hp, "the room's first: free")
	assert_false(bool(o.call(&"cooling")))
	h.set(&"_invuln_until", -1.0)
	o.set(&"heat", 1.0)
	await wait_physics_frames(2)
	assert_almost_eq(h.hp(), hp - 1.0, 0.001, "the second costs the heart")
	assert_true(bool(o.call(&"cooling")), "and the delay")


# --- 4. the pairs --------------------------------------------------------------------------------------

func test_coolant_a_drink_empties_the_bar() -> void:
	await _boot()
	var o := _slot("overheat", 0)
	var flask := _slot("flask", 1)
	await wait_physics_frames(1)
	_health().hp_ratio = 0.5
	o.set(&"heat", 0.8)
	assert_true(bool(flask.call(&"drink")))
	await wait_physics_frames(1)
	assert_eq(float(o.get(&"heat")), 0.0, "COOLANT: empty")
	assert_eq(int(o.get(&"cools")), 1)
	game.card.eject(1)
	o.set(&"heat", 0.8)
	await wait_physics_frames(1)
	assert_gt(float(o.get(&"heat")), 0.7, "no Flask, no COOLANT")


func test_coolant_a_drink_ends_the_cooling_delay() -> void:
	await _boot()
	var o := _slot("overheat", 0, CardModule.ONE)
	var flask := _slot("flask", 1)
	await wait_physics_frames(1)
	_health().hp_ratio = 0.5
	o.set(&"heat", 1.0)
	await wait_physics_frames(10)
	assert_true(bool(o.call(&"cooling")))
	assert_false(_dasher().try_dash(Vector2.RIGHT))
	assert_true(bool(flask.call(&"drink")))
	await wait_physics_frames(2)
	assert_false(bool(o.call(&"cooling")), "COOLANT: the delay is over")
	assert_eq(float(o.get(&"heat")), 0.0)
	assert_eq(int(o.get(&"cools")), 1)
	assert_true(_dasher().try_dash(Vector2.RIGHT), "the dash is back at once")


func test_red_hot_a_parry_vents_and_over_half_heat_returns_the_shot_burning() -> void:
	await _boot()
	var o := _slot("overheat", 0)
	var parry := _slot("parry", 1)
	await wait_physics_frames(1)
	o.set(&"heat", 0.8)
	assert_true(bool(parry.call(&"start")))
	assert_true(bool(parry.guard_hit(DamageInfo.make(2.0, &"projectile", &"enemy", _me() + Vector2(80, 0)))))
	assert_eq(int(o.get(&"burning")), 1, "over half heat: burning")
	var shots: Array = o.get(&"shots")
	assert_eq(shots.size(), 1)
	assert_almost_eq(float((shots[0] as Node).get(&"damage")), 2.0 * Tuning.card_parry_back_mult * Tuning.card_redhot_mult, 0.001, "x1.5")
	await wait_physics_frames(1)
	# The stance heated 25% (1.0 at most), the parry vented 30%.
	assert_almost_eq(float(o.get(&"heat")), 1.0 - Tuning.card_redhot_vent, 0.02, "the parry vents")
	assert_eq(int(o.get(&"red_vents")), 1)
	o.set(&"heat", 0.1)
	parry.set(&"stance_left", 0.0)
	assert_true(bool(parry.call(&"start")))
	assert_true(bool(parry.guard_hit(DamageInfo.make(2.0, &"projectile", &"enemy", _me() + Vector2(80, 0)))))
	assert_eq(int(o.get(&"burning")), 1, "cool: a plain return")
