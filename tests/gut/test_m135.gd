extends GutTest
## M135 (owner go 2026-12-15, FUTURE_MODULES "Second brainstorm"): the PORT FORWARDING module (CONTROL,
## keyed): its key places port A at the pointer, then B, then replaces the older; a shot entering one
## port leaves the other at the same heading and speed, twice at most. PROTOTYPE your shots, the pair
## lasts 6 s; 1.0 the ports stay; OVERCLOCKED enemy shots too and walking into a port carries you to
## the other (M137.1 re-split: 1.0's x1.25 is gone, the carry moved from evolved to OVERCLOCKED; the
## evolution's overcharge is test_m137_1's). Overheat heats on each port placed; STRATEGY MODE's PORT
## action costs 1 and shots go through the ports on your turn too.
## Every test fails on the M134.1 tree (no port_forwarding module, no KEYED entry, no PortFx, no PORT
## action). The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m135_check/runs.jsonl"
const PROJECTILE := preload("res://entities/projectile.tscn")
const ID := "port_forwarding"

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
	if is_instance_valid(game):
		if game.strategy != null:
			game.strategy.leave()
		await wait_physics_frames(2)
		game.free()
	game = null
	HumanInput.turn_hold = false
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


## The free spot nearest `p` (a port's mouth clear of walls and blocks), by a small spiral.
func _free(o: CardModule, p: Vector2) -> Vector2:
	for r in range(0, 200, 6):
		for i in 16:
			var q := p + Vector2.RIGHT.rotated(TAU * i / 16.0) * r
			if bool(o.call(&"free_at", q)):
				return q.round()
	return Vector2.INF


## A pair of ports on a line through the room's middle: A left of it, B right of it, `gap` apart.
func _pair(o: CardModule, gap := 240.0) -> Array[Vector2]:
	var mid := StageRoom.floor_rect().get_center()
	var a := _free(o, mid + Vector2(-gap / 2.0, 40))
	var b := _free(o, Vector2(a.x + gap, a.y))
	assert_ne(a, Vector2.INF, "a free spot for A")
	assert_ne(b, Vector2.INF, "a free spot for B")
	assert_true(bool(o.call(&"place", a)) and bool(o.call(&"place", b)), "both placed")
	return [a, b] as Array[Vector2]


func _shot(at: Vector2, vel: Vector2, enemy := false, dmg := 4.0) -> Node2D:
	var s := RunState.spawn(PROJECTILE, at, {&"kind": &"enemy_projectile" if enemy else &"player_projectile",
		&"faction": &"enemy" if enemy else &"player", &"velocity": vel, &"damage": dmg, &"lifetime": 3.0}) as Node2D
	return s


# --- 1. the module, its key and its art ----------------------------------------------------------

func test_port_forwarding_is_a_keyed_control_module_with_teeth_art_and_three_widgets() -> void:
	assert_true(CardModules.has(ID))
	assert_eq(CardModules.tag_of(ID), "CONTROL")
	assert_eq(CardModules.title_of(ID), "Port forwarding")
	assert_false(CardModules.replaces_dash(ID))
	assert_true(ID in CardGame.KEYED, "it places ports with a module key")
	assert_eq(CardCombos.edge_colours(ID), ["cyan", "orange"] as Array[String])
	assert_true(KitStates.COLOUR.has(ID) and KitStates.PLATES.has(ID) and ID in KitStates.BY_LEVEL)
	assert_true(KitStates.KEYS.has(ID), "the overclock keeps its key cap")
	var icon := KitCard.icon(ID, "CONTROL")
	assert_gt(icon.count(), 40, "its icon draws")
	var top := 99
	var bottom := -1
	for y in icon.h:
		for x in icon.w:
			if icon.filled(x, y):
				top = mini(top, y)
				bottom = maxi(bottom, y)
	assert_lte(bottom - top + 1, 14, "the icon fits the install plate's 14 px row")
	var s := {"a": true, "b": true, "life": 0.5}
	var a := KitCard.widget(ID, s, 0.2, 0).img.get_data()
	var b := KitCard.widget(ID, s, 0.2, 1).img.get_data()
	var c := KitCard.widget(ID, s, 0.2, 2).img.get_data()
	assert_ne(a, b, "1.0: the timer turns infinite")
	assert_ne(b, c, "OVERCLOCKED adds the enemy-shot lamp and the runner")
	assert_ne(KitCard.widget(ID, {"a": true, "b": true, "life": 0.2}, 0.0, 0).img.get_data(), KitCard.widget(ID, {"a": true, "b": true, "life": 1.0}, 0.0, 0).img.get_data(), "the timer drains")
	assert_ne(KitCard.widget(ID, {"a": true, "b": false}, 0.0, 0).img.get_data(), KitCard.widget(ID, {"a": true, "b": true}, 0.0, 0).img.get_data(), "an unplaced port shows")
	assert_ne(KitCard.widget(ID, {"foe": true}, 0.0, 2).img.get_data(), KitCard.widget(ID, {}, 0.0, 2).img.get_data(), "the enemy-shot lamp lights")
	assert_ne(KitCard.widget(ID, {"evo": true}, 0.0, 2).img.get_data(), KitCard.widget(ID, {}, 0.0, 2).img.get_data(), "the overcharge lamp (M137.1)")


func test_it_holds_the_next_free_module_key() -> void:
	await _boot()
	_slot(ID, 1)
	await wait_physics_frames(1)
	assert_eq(game.module_key_label(ID), "SPACE", "alone: SPACE")
	_slot("parry", 0)
	await wait_physics_frames(1)
	assert_eq(game.module_key_label(ID), "Q", "under Parry: Q")
	assert_eq(get_tree().get_nodes_in_group(&"card_port_fx").size(), 1, "the ports' looks")


# --- 2. placing ----------------------------------------------------------------------------------

func test_presses_place_a_then_b_then_replace_the_older_and_never_in_a_wall() -> void:
	await _boot()
	var o := _slot(ID, 0)
	var mid := StageRoom.floor_rect().get_center()
	var p1 := _free(o, mid + Vector2(-150, 0))
	var p2 := _free(o, mid + Vector2(150, 0))
	var p3 := _free(o, mid + Vector2(0, 80))
	o.set(&"pointer", p1)
	o.set(&"pressed", true)
	await wait_physics_frames(1)
	var ports: Array = o.get(&"ports")
	assert_eq(ports[0], p1, "the first press: A at the pointer")
	assert_eq(ports[1], Vector2.INF)
	assert_false(bool(o.call(&"linked")), "one port forwards nothing")
	o.set(&"pointer", p2)
	o.set(&"pressed", true)
	await wait_physics_frames(1)
	ports = o.get(&"ports")
	assert_eq(ports[1], p2, "the second: B")
	assert_true(bool(o.call(&"linked")))
	o.set(&"pointer", p3)
	o.set(&"pressed", true)
	await wait_physics_frames(1)
	ports = o.get(&"ports")
	assert_eq(ports[0], p3, "the third replaces the older (A)")
	assert_eq(ports[1], p2, "B stays")
	assert_eq(int(o.get(&"placed")), 3)
	# A wall, the tower: refused, nothing moves.
	o.set(&"pointer", Vector2(20, 20))
	o.set(&"pressed", true)
	await wait_physics_frames(1)
	assert_eq(int(o.get(&"refused")), 1, "a wall: refused")
	assert_eq(int(o.get(&"placed")), 3)
	assert_false(bool(o.call(&"free_at", (Vector2(4, 40) - Vector2(game.room_at)) * CardGame.WORLD_PX)), "the tower: never")
	assert_false(bool(o.call(&"free_at", Vector2(StageRoom.floor_rect().position.x + 5.0, mid.y))), "its mouth would touch the wall")


# --- 3. forwarding -------------------------------------------------------------------------------

func test_a_player_shot_entering_a_leaves_b_at_the_same_heading_and_speed() -> void:
	await _boot()
	var o := _slot(ID, 0)
	var pr := _pair(o)
	var shot := _shot(pr[0] + Vector2(-70, 0), Vector2(420, 0))
	for i in 30:
		await wait_physics_frames(1)
		if int(o.get(&"forwarded")) > 0:
			break
	assert_eq(int(o.get(&"forwarded")), 1, "forwarded")
	assert_true(is_instance_valid(shot))
	assert_eq(shot.get(&"velocity"), Vector2(420, 0), "the same heading and speed")
	assert_gt(shot.global_position.x, pr[1].x + Tuning.card_port_radius - 1.0, "out of B's mouth")
	assert_almost_eq(shot.global_position.y, pr[1].y, 1.0, "on B's line")
	assert_eq(float(shot.get(&"damage")), 4.0, "PROTOTYPE: no boost")
	assert_eq(int(shot.get_meta(&"card_port_hops")), 1)


func test_a_shot_cannot_loop_for_ever() -> void:
	await _boot()
	var o := _slot(ID, 0)
	var pr := _pair(o)
	# Between the ports, heading left into A: it leaves B heading left, back into A... twice at most.
	var shot := _shot((pr[0] + pr[1]) / 2.0, Vector2(-600, 0))
	await wait_physics_frames(90)
	assert_eq(int(o.get(&"forwarded")), Tuning.card_port_hops, "forwarded twice, then it flies on")
	if is_instance_valid(shot):
		assert_lt(shot.global_position.x, pr[0].x, "past A at last")


func test_prototype_ports_go_after_six_seconds_one_point_oh_stay_with_no_boost() -> void:
	await _boot()
	var o := _slot(ID, 0)
	_pair(o)
	assert_almost_eq(float(o.get(&"life")), Tuning.card_port_life, 0.01)
	await wait_physics_frames(roundi(Tuning.card_port_life * 60.0) - 30)
	assert_true(bool(o.call(&"linked")), "still there before 6 s")
	await wait_physics_frames(40)
	assert_false(bool(o.call(&"linked")), "gone after 6 s")
	assert_eq((o.get(&"ports") as Array)[0], Vector2.INF)
	game.card.eject(0)
	o = _slot(ID, 0, CardModule.ONE)
	var pr := _pair(o)
	await wait_physics_frames(roundi(Tuning.card_port_life * 60.0) + 30)
	assert_true(bool(o.call(&"linked")), "1.0: they stay")
	# A tough beetle out of B's mouth, standing still (a body the shot hits).
	game.room().cleared = false
	var foe := CardFoes.spawn("beetle", pr[1] + Vector2(90, 0)) as Node2D
	await wait_physics_frames(2)
	var h := Component.find(foe, Health) as Health
	h.base_max_hp = 500.0
	h.hp_ratio = 1.0
	foe.set(&"disable_mode", CollisionObject2D.DISABLE_MODE_KEEP_ACTIVE)
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	foe.global_position = pr[1] + Vector2(90, 0)
	await wait_physics_frames(1)
	var shot := _shot(pr[0] + Vector2(-70, 0), Vector2(420, 0))
	for i in 40:
		await wait_physics_frames(1)
		if h.hp() < 500.0:
			break
	assert_eq(int(o.get(&"boosted")), 0, "M137.1: no x1.25 at 1.0")
	assert_almost_eq(h.hp(), 500.0 - 4.0, 0.01, "a forwarded shot hits as hard as ever")
	assert_false(is_instance_valid(shot) and not shot.is_queued_for_deletion(), "it landed")


func test_prototype_and_one_point_oh_never_forward_enemy_shots_overclocked_does() -> void:
	await _boot()
	for st in [CardModule.PROTOTYPE, CardModule.ONE, CardModule.OVERCLOCKED]:
		var o := _slot(ID, 0, st)
		var pr := _pair(o)
		var shot := _shot(pr[0] + Vector2(-70, 0), Vector2(420, 0), true)
		await wait_physics_frames(20)
		if st < CardModule.OVERCLOCKED:
			assert_eq(int(o.get(&"forwarded")), 0, "state %d: an enemy shot goes through" % st)
		else:
			assert_eq(int(o.get(&"foe_forwarded")), 1, "OVERCLOCKED: forwarded")
			assert_true(is_instance_valid(shot) and StringName(shot.get(&"faction")) == &"enemy", "still the enemy's")
			assert_eq(float(shot.get(&"damage")), 4.0, "no boost on an enemy shot")
			assert_gt(shot.global_position.x, pr[1].x, "out of B")
		if is_instance_valid(shot):
			shot.queue_free()
		game.card.eject(0)
		await wait_physics_frames(1)


# --- 4. the carry (M137.1: OVERCLOCKED) ----------------------------------------------------------

func test_overclocked_walking_into_a_port_carries_the_player_to_the_other() -> void:
	# M137.1: the carry is OVERCLOCKED's now (it was the evolution's).
	await _boot()
	var o := _slot(ID, 0, CardModule.ONE)
	var pr := _pair(o)
	game.player.global_position = pr[0] + Vector2(-80, 0)
	await wait_physics_frames(2)
	game.player.global_position = pr[0]
	await wait_physics_frames(2)
	assert_eq(int(o.get(&"carries")), 0, "1.0: nothing")
	assert_true(o.upgrade(), "OVERCLOCKED now")
	game.player.global_position = pr[0] + Vector2(-80, 0)
	await wait_physics_frames(2)
	game.player.global_position = pr[0] + Vector2(-5, 0)
	await wait_physics_frames(1)
	assert_eq(int(o.get(&"carries")), 1, "carried")
	assert_almost_eq(_me().distance_to(pr[1]), 0.0, 1.0, "to B")
	assert_true((Component.find(game.player, Health) as Health).is_invulnerable(), "brief i-frames")
	await wait_physics_frames(10)
	assert_eq(int(o.get(&"carries")), 1, "standing in B: no carry back")
	# Out and in again, after the gap: back to A.
	game.player.global_position = pr[1] + Vector2(80, 0)
	await wait_physics_frames(roundi(Tuning.card_port_carry_gap * 60.0) + 2)
	game.player.global_position = pr[1]
	await wait_physics_frames(1)
	assert_eq(int(o.get(&"carries")), 2)
	assert_almost_eq(_me().distance_to(pr[0]), 0.0, 1.0, "back to A")


# --- 5. Overheat and STRATEGY MODE ---------------------------------------------------------------

func test_overheat_heats_on_each_port_and_its_delay_refuses_one() -> void:
	await _boot()
	var heat := _slot("overheat", 0)
	var o := _slot(ID, 1)
	await wait_physics_frames(2)
	o.set(&"pointer", _free(o, StageRoom.floor_rect().get_center() + Vector2(-120, 0)))
	o.set(&"pressed", true)
	await wait_physics_frames(2)
	assert_eq(int(o.get(&"placed")), 1)
	assert_almost_eq(float(heat.get(&"heat")), Tuning.card_heat_use, 0.02, "a port heats 25%")
	heat.set(&"heat", 1.0)
	(Component.find(game.player, Health) as Health).set(&"_invuln_until", -1.0)
	await wait_physics_frames(2)
	assert_true(bool(heat.call(&"cooling")))
	o.set(&"pressed", true)
	await wait_physics_frames(1)
	assert_eq(int(o.get(&"placed")), 1, "refused while it cools")
	assert_eq(int(o.get(&"refused")), 1)


func test_strategy_mode_port_action_costs_one_and_shots_go_through_on_your_turn() -> void:
	await _boot()
	game.legends_shown[CardCombos.STRATEGY_MODE] = true
	for i in 3:
		assert_true(game.card.slot_in(["slow_motion", "anticipation", "path"][i], [0, 2, 3][i]))
	var o := _slot(ID, 1)
	game.room().cleared = false
	var foe := CardFoes.spawn("beetle", _me() + Vector2(330, 0)) as Node2D
	await wait_physics_frames(2)
	(Component.find(foe, Health) as Health).base_max_hp = 500.0
	for i in 200:
		if game.strategy.your_turn():
			break
		await wait_physics_frames(1)
	var s := game.strategy
	assert_true(s.your_turn())
	assert_eq(s.mod_ids(), [ID] as Array[String], "PORT on the panel")
	assert_eq(s.mod_label(ID), "PORT")
	assert_eq(s.readout(ID), "PORT A")
	o.set(&"pressed", true)
	await wait_physics_frames(1)
	assert_eq(int(o.get(&"placed")), 0, "its real-time key does nothing in a turn fight")
	var mid := StageRoom.floor_rect().get_center()
	var a := _free(o, mid + Vector2(-120, 60))
	var b := _free(o, Vector2(a.x + 240, a.y))
	assert_true(s.mod_pick(ID))
	assert_eq(s.mode, ID, "it aims: a click places it")
	assert_true(s.act(a))
	assert_eq(int(o.get(&"placed")), 1)
	assert_eq(s.actions, Tuning.card_strategy_actions - 1, "one action")
	assert_eq(s.readout(ID), "PORT B")
	assert_false(s.mod_act(ID, Vector2(20, 20)), "a wall: refused")
	assert_eq(s.actions, Tuning.card_strategy_actions - 1, "nothing spent")
	assert_true(s.mod_act(ID, b))
	assert_eq(s.actions, Tuning.card_strategy_actions - 2)
	assert_true(bool(o.call(&"linked")))
	# A shot on your turn is run at once (CardStrategy.land, the world held): it goes through them.
	var n0 := int(s.landed)
	_shot(a + Vector2(-70, 0), Vector2(420, 0))
	await wait_physics_frames(3)   # (RunState.spawn is deferred; the strategy lands it the next tick)
	assert_gt(int(s.landed), n0, "landed on your turn")
	assert_eq(int(o.get(&"forwarded")), 1, "forwarded on your turn")
	assert_true(s.your_turn(), "the world still held")
