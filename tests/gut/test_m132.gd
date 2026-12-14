extends GutTest
## M132 (owner approved as drafted 2026-12-14): the OVERHEAT module (RISK): no cooldown on the dash
## and the module keys, each use heats a bar that cools; a full bar costs a heart. 1.0 boosts the
## actives over half heat, OVERCLOCKED vents a blast and pays every other time, evolved a room's first
## full bar is free. Pairs COOLANT (Flask) and RED HOT (Parry).
## Every test here fails on the M131 tree (no "overheat" module, no such CardCombos names, no
## CardGame.heat_boost).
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
	var s := {"heat": 0.6, "hot": true}
	var a := KitCard.widget("overheat", s, 0.2, 0).img.get_data()
	var b := KitCard.widget("overheat", s, 0.2, 1).img.get_data()
	var c := KitCard.widget("overheat", s, 0.2, 2).img.get_data()
	assert_ne(a, b)
	assert_ne(b, c)
	assert_ne(KitCard.widget("overheat", {"heat": 0.9}, 0.0, 0).img.get_data(), KitCard.widget("overheat", {"heat": 0.1}, 0.0, 0).img.get_data(), "the bar shows the heat")
	assert_ne(KitCard.widget("overheat", {"heat": 0.3, "free": true}, 0.0, 2).img.get_data(), KitCard.widget("overheat", {"heat": 0.3}, 0.0, 2).img.get_data(), "the free vent")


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
	assert_eq(CardCombos.TABLE.size(), 39)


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


func test_a_full_bar_costs_a_heart_and_empties_but_waits_out_i_frames() -> void:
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
	await wait_physics_frames(40)
	assert_almost_eq(h.hp(), hp - Tuning.card_heat_heart, 0.001, "then the heart")
	assert_eq(float(o.get(&"heat")), 0.0, "and the bar is empty")
	assert_eq(int(o.get(&"hearts")), 1)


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

func test_one_point_oh_boosts_the_actives_over_half_heat() -> void:
	await _boot()
	var o := _slot("overheat", 0)
	o.set(&"heat", 0.8)
	assert_eq(game.heat_boost(), 1.0, "PROTOTYPE: no boost")
	game.card.eject(0)
	o = _slot("overheat", 0, CardModule.ONE)
	o.set(&"heat", 0.4)
	assert_eq(game.heat_boost(), 1.0, "under half: none")
	o.set(&"heat", 0.6)
	assert_eq(game.heat_boost(), Tuning.card_heat_boost, "over half: x1.25")
	var tele := _slot("teleport", 1, CardModule.ONE)
	await wait_physics_frames(1)
	o.set(&"heat", 0.7)
	assert_true(bool(tele.call(&"blink", Vector2.RIGHT)))
	assert_almost_eq(float(tele.get(&"last_blast")), Tuning.card_teleport_blast_radius * Tuning.card_heat_boost, 0.01, "the blink's blast is wider")


func test_overclocked_vents_a_blast_and_pays_every_other_time() -> void:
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
	assert_almost_eq(h.hp(), hp - 1.0, 0.001, "the first full bar: a heart")
	h.set(&"_invuln_until", -1.0)
	o.set(&"heat", 1.0)
	await wait_physics_frames(2)
	assert_almost_eq(h.hp(), hp - 1.0, 0.001, "the second: free")
	assert_eq(int(o.get(&"vents")), 2)
	h.set(&"_invuln_until", -1.0)
	o.set(&"heat", 1.0)
	await wait_physics_frames(2)
	assert_almost_eq(h.hp(), hp - 2.0, 0.001, "the third: a heart again")


func test_evolved_the_rooms_first_full_bar_is_free() -> void:
	await _boot()
	var o := _slot("overheat", 0)
	o.set_evolved(true)
	var h := _mortal()
	var hp := h.hp()
	o.set(&"heat", 1.0)
	await wait_physics_frames(2)
	assert_eq(h.hp(), hp, "the room's first: free")
	assert_eq(int(o.get(&"free_vents")), 1)
	h.set(&"_invuln_until", -1.0)
	o.set(&"heat", 1.0)
	await wait_physics_frames(2)
	assert_almost_eq(h.hp(), hp - 1.0, 0.001, "the second costs")
	o.on_room_entered(game.room())
	h.set(&"_invuln_until", -1.0)
	o.set(&"heat", 1.0)
	await wait_physics_frames(2)
	assert_almost_eq(h.hp(), hp - 1.0, 0.001, "a new room: free again")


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
