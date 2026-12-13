extends GutTest
## M78b (PLAN 0.17): the design's other five combos (PARRY BLINK, DEAD-EYE, ROULETTE ROUTE, the
## runs STEP MODE and HOUSE EDGE) and the full-card offer dropped on a bay. Every test here fails
## on the M78a.1 tree (66d74c1: no such combos in CardCombos, no Teleport.parry, no split, no SPIN
## card, no stepping, no Gold.house_stop, no offer drag).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m78b_check/runs.jsonl"

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


func after_each() -> void:
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	HumanInput.hud_drag = false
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


func _boot(seed_n := 7, room := "") -> void:
	CardGame.next_stage_no = maxi(1, CardGame.next_stage_no)   # M85: stage 1, the old first stage, unless a later one is asked (the run starts at the KEY STAGE, 0)
	CardGame.next_seed = seed_n
	CardGame.next_room = room
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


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


func _at(id: String, bay: int, state := 0) -> CardModule:
	assert_true(game.card.slot_in(id, bay, state), "slot %s in bay %d" % [id, bay])
	return game.card.module(id)


func _settle() -> void:
	game.tower.time_shift += 5000
	await wait_process_frames(3)
	await wait_physics_frames(2)


func _mouse(ui: Vector2, button := MOUSE_BUTTON_LEFT, pressed := true) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = game._ui.position + ui * game.k
	game._unhandled_input(ev)


func _move_to(ui: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = game._ui.position + ui * game.k
	game._unhandled_input(ev)


func _bay_ui(i: int) -> Vector2:
	return game.tower.bay_chip_at(i)


## A beetle that does not die from one hit, at `off` from the player.
func _foe(off: Vector2) -> Node2D:
	var foe := CardFoes.spawn("beetle", game.player.global_position + off) as Node2D
	await wait_physics_frames(2)
	var h := Component.find(foe, Health) as Health
	h.base_max_hp = 500.0
	h.hp_ratio = 1.0
	return foe


func _slow_factor() -> float:
	return float(RunState._time_factors.get(&"card_slow", 1.0))


# --- the rule: touching bays, unbroken runs -----------------------------------------------------

func test_the_five_combos_live_only_while_their_bays_touch() -> void:
	# M95: the seams link by colour (the upper's bottom = the lower's top); the named boosts are gone.
	assert_eq(CardCombos.find(["teleport", "anticipation", "", ""]), [], "orange over violet: no link")
	assert_eq(CardCombos.find(["anticipation", "booster", "teleport", ""]), [], "apart")
	assert_eq(CardCombos.find(["", "slow_motion", "quick_draw", ""]), [["POWER LINK", 1, 2]], "red over red")
	assert_eq(CardCombos.find(["quick_draw", "", "slow_motion", ""]), [])
	assert_eq(CardCombos.find(["", "", "gold", "path"]), [], "red over violet")
	assert_eq(CardCombos.find(["path", "booster", "gold", ""]), [["BITS LINK", 1, 2]], "only mint over mint")
	# STEP MODE: the three in a run, any order (BULLET TIME stays inside it where its pair touches).
	for order: Array in [["level_up", "slow_motion", "anticipation"], ["anticipation", "level_up", "slow_motion"], ["slow_motion", "anticipation", "level_up"]]:
		var ids: Array = order + [""]
		var names := CardCombos.find(ids).map(func(f: Array) -> String: return String(f[0]))
		assert_true("STEP MODE" in names, "STEP MODE in %s" % [order])
		assert_false("HOUSE EDGE" in names)
	assert_eq(CardCombos.find(["level_up", "slow_motion", "", "anticipation"]), [], "an empty bay breaks the run")
	assert_eq(CardCombos.find(["level_up", "booster", "slow_motion", "anticipation"]), [], "a foreign module breaks it")
	# HOUSE EDGE: the full card, any order.
	var full := CardCombos.find(["gold", "anticipation", "level_up", "slow_motion"]).map(func(f: Array) -> String: return String(f[0]))
	assert_true("HOUSE EDGE" in full and "STEP MODE" in full)
	assert_eq(CardCombos.links(["level_up", "slow_motion", "anticipation", "gold"]), [true, true, true] as Array[bool])
	assert_eq(CardCombos.gap_names(["level_up", "slow_motion", "anticipation", "gold"])[0], ["STEP MODE", "HOUSE EDGE"])


func test_parry_blink_reflects_shots_along_the_blink_card_wide() -> void:
	await _boot()
	await _kill_all()
	var tp := _at("teleport", 0)
	_at("booster", 1)
	_at("parry", 2)   # M117.6: Teleport + Parry (was Anticipation)
	assert_true(game.card.has_combo(CardCombos.PARRY_BLINK), "M89: works apart")
	tp.set(&"charges", 3)
	var back := game.player.global_position
	var shot2 := CardFoes.shoot(back + Vector2(-40, 0), Vector2(1, 0), 50.0) as Node2D
	var far := CardFoes.shoot(back + Vector2(-40, 300), Vector2(1, 0), 50.0) as Node2D
	await wait_physics_frames(2)
	var before := get_tree().get_nodes_in_group(&"player_projectile").size()
	tp.set(&"cooldown", 0.0)
	assert_true(bool(tp.call(&"blink", Vector2(-1, 0))))
	assert_eq(int(tp.get(&"parried")), 1, "PARRY BLINK: the shot on the line is reflected")
	assert_true(shot2.is_queued_for_deletion() or not is_instance_valid(shot2))
	assert_true(is_instance_valid(far) and not far.is_queued_for_deletion(), "a shot off the line stays")
	await wait_physics_frames(2)
	var mine := get_tree().get_nodes_in_group(&"player_projectile")
	assert_eq(mine.size(), before + 1, "it flies back as the player's")
	var p := mine[mine.size() - 1]
	assert_almost_eq(float(p.get(&"damage")), Tuning.card_parry_damage, 0.001)
	assert_lt((p.get(&"velocity") as Vector2).x, 0.0, "back the way it came")
	assert_eq(game.combos_fired, 1)
	assert_eq(game.card.boost("dash_cooldown"), 0.0)
	game.card.move(2, 1)
	assert_eq(game.card.boost("dash_cooldown"), 0.0, "M95: orange over violet, no link (SIDESTEP is gone)")


func test_parry_blink_hits_a_telling_enemy_on_the_line() -> void:
	await _boot()
	await _kill_all()
	var tp := _at("teleport", 0)
	_at("parry", 1)   # M117.6: Teleport + Parry
	var foe := await _foe(Vector2(80, 0))
	var h := Component.find(foe, Health) as Health
	var hp := h.hp()
	assert_eq(int(tp.call(&"parry", game.player.global_position, game.player.global_position + Vector2(200, 0))), 0, "not telling: nothing")
	(foe.get_node(^"Visual") as RectVisual).telegraph = 1.0
	assert_true(TellMarks.telling(foe))
	assert_eq(int(tp.call(&"parry", game.player.global_position, game.player.global_position + Vector2(200, 0))), 1)
	assert_almost_eq(h.hp(), hp - Tuning.card_parry_damage, 0.001, "the reflected hit")


func test_dead_eye_splits_a_draw_shot_fired_in_slow_motion_card_wide() -> void:
	await _boot()
	await _kill_all()
	var qd := _at("quick_draw", 0)
	_at("booster", 1)
	var slow := _at("slow_motion", 2)
	var a := await _foe(Vector2(120, 0))
	var b := await _foe(Vector2(0, 160))
	var c := await _foe(Vector2(-200, 0))
	await _foe(Vector2(0, -400))
	slow.set(&"held", true)
	await wait_physics_frames(2)
	assert_true(bool(slow.get(&"active")))
	assert_true(bool(qd.call(&"dead_eye")), "M89: apart, in slow motion")
	var shot := Shooter.PROJECTILE.instantiate() as Node2D
	shot.position = game.world.to_local(game.player.global_position)
	shot.set(&"velocity", Vector2(0, -900))
	shot.set(&"faction", &"player")
	shot.set(&"weapon_id", &"pistol")
	qd.set(&"boost_left", 3.0)   # M90: the first shot of a boost (a switch just happened)
	qd.set(&"_first", true)
	var before := get_tree().get_nodes_in_group(&"player_projectile").size()
	qd.on_shot(shot)
	assert_eq(int(qd.get(&"splits")), 1, "DEAD-EYE")
	assert_gt((shot.get(&"velocity") as Vector2).normalized().dot((a.global_position - game.player.global_position).normalized()), 0.99, "the shot turns to the nearest")
	await wait_physics_frames(2)
	var mine := get_tree().get_nodes_in_group(&"player_projectile")
	assert_eq(mine.size(), before + Tuning.card_deadeye_targets - 1, "copies fly at the next two")
	var aims: Array = []
	for p in mine.slice(before):
		assert_true(bool(p.get(&"draw_shot")) and p.has_meta(&"card_draw"), "each copy is a draw shot")
		aims.append((p.get(&"velocity") as Vector2).normalized())
	var to_b := (b.global_position - game.player.global_position).normalized()
	var to_c := (c.global_position - game.player.global_position).normalized()
	assert_true(aims.any(func(v: Vector2) -> bool: return v.dot(to_b) > 0.99), "the second nearest")
	assert_true(aims.any(func(v: Vector2) -> bool: return v.dot(to_c) > 0.99), "the third nearest")
	assert_eq(game.combos_fired, 1)
	shot.free()
	slow.set(&"held", false)
	await wait_physics_frames(2)
	assert_false(bool(qd.call(&"dead_eye")), "out of slow motion: a plain draw shot")
	var m := float(qd.call(&"mult"))
	game.card.move(2, 1)
	assert_almost_eq(float(qd.call(&"mult")), m, 0.0001, "M95: cyan over violet, no link (STEADY HAND is gone)")


func test_roulette_route_deals_a_spin_card_the_reel_resolves_card_wide() -> void:
	await _boot()
	var path := _at("path", 0)
	_at("level_up", 1)
	_at("gold", 2)
	var to := -1
	for r in game.stage.rooms:
		if r.kind == StageRoom.NORMAL and r.index != game.current:
			to = r.index
			break
	var hand: Array = (path.call(&"draw_hand", to) as Array).duplicate()
	assert_true("spin" in hand, "M89: apart, the SPIN card too")
	game.card.eject(1)
	game.card.move(2, 1)
	assert_true(game.card.has_combo(CardCombos.ROULETTE_ROUTE))
	hand = (path.call(&"draw_hand", to) as Array).duplicate()
	assert_eq(String(hand[hand.size() - 1]), "spin", "the last card is the reel's")
	assert_eq(path.call(&"card_info", "spin", to)["reward"], "spin")
	var pick0 := RunState.pick_rng.state
	var loot0 := RunState.loot_rng.state
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.loot_rng.seed
	rng.state = loot0
	var w := Tuning.card_roulette_weights
	var roll := rng.randi_range(0, w[0] + w[1] + w[2] + w[3] - 1)
	var want := ""
	for j in 4:
		if roll < w[j]:
			want = String(path.CARDS[j])
			break
		roll -= w[j]
	path.call(&"deal", to, "spin")
	assert_ne(RunState.loot_rng.state, loot0, "the reel draws on loot_rng")
	assert_eq(String(path.get(&"last_spin")), want, "a weighted draw (no Lucky 7: one roll)")
	assert_eq(path.call(&"dealt_as", to), want)
	var kinds := {"fight": StageRoom.NORMAL, "cache": StageRoom.CACHE, StageRoom.ELITE: StageRoom.ELITE, "restore": StageRoom.FOUNTAIN}
	assert_eq(game.stage.rooms[to].kind, kinds[want], "the room becomes what the reel picked")
	if want != StageRoom.ELITE:
		assert_eq(RunState.pick_rng.state, pick0, "the spin draws nothing on pick_rng")
	var gold := game.card.module("gold")
	assert_eq(int(gold.get(&"last")), int(path.SPIN_SYM[want]), "Gold's reel shows it")
	assert_true(bool(gold.widget_state()["spin"]), "and spins to it")
	assert_eq(game.combos_fired, 1)


func test_step_mode_freezes_the_world_while_still_and_slows_it_while_acting() -> void:
	# M78c (owner): STEP MODE is an upgrade: still = frozen and free, acting = the usual slow.
	await _boot()
	await _kill_all()
	_at("level_up", 0)
	_at("booster", 1)
	var slow := _at("slow_motion", 2)
	_at("anticipation", 3)
	var foe := await _foe(Vector2(200, 0))
	game.force_act = 0
	slow.set(&"held", true)
	await wait_physics_frames(3)
	assert_false(bool(slow.get(&"stepping")), "broken run: the usual slow")
	assert_almost_eq(_slow_factor(), Tuning.card_slow_factor, 0.0001)
	assert_eq(foe.process_mode, Node.PROCESS_MODE_INHERIT)
	game.card.eject(1)
	game.card.move(0, 1)   # [ "", level_up, slow_motion, anticipation ]
	assert_true(game.card.has_combo(CardCombos.STEP_MODE))
	await wait_physics_frames(3)
	assert_true(bool(slow.get(&"stepping")), "the run formed while held: STEP MODE")
	assert_eq(foe.process_mode, Node.PROCESS_MODE_DISABLED, "standing still: the world is frozen")
	assert_false(RunState.has_time_factor(&"card_slow"), "a real freeze, not a tiny time factor")
	assert_almost_eq(Tuning.card_step_still, 0.0, 0.0001)
	var m0 := float(slow.get(&"meter"))
	await wait_physics_frames(20)
	assert_almost_eq(float(slow.get(&"meter")), m0, 0.0001, "standing still to plan is free")
	game.force_act = 1
	await wait_physics_frames(2)
	assert_eq(foe.process_mode, Node.PROCESS_MODE_INHERIT, "acting: the world runs...")
	assert_almost_eq(_slow_factor(), Tuning.card_slow_factor, 0.0001, "...at the slow, never faster")
	assert_almost_eq(RunState.player_rate(), Tuning.card_slow_player / Tuning.card_slow_factor, 0.0001, "the player at 0.7")
	var m1 := float(slow.get(&"meter"))
	await wait_physics_frames(10)
	assert_lt(float(slow.get(&"meter")), m1, "acting drains the meter")
	game.force_act = 0
	await wait_physics_frames(2)
	assert_eq(foe.process_mode, Node.PROCESS_MODE_DISABLED, "still again: frozen again")
	assert_almost_eq(RunState.player_rate(), Tuning.card_slow_player, 0.0001, "the player at 0.7 in a frozen world")
	game.card.eject(1)
	await wait_physics_frames(3)
	assert_false(bool(slow.get(&"stepping")), "broken: back to the plain slow")
	assert_eq(foe.process_mode, Node.PROCESS_MODE_INHERIT)
	slow.set(&"held", false)
	await wait_physics_frames(3)
	assert_false(RunState.has_time_factor(&"card_slow"), "released: time runs")
	assert_eq(RunState.player_rate(), 1.0)


func test_a_level_in_step_mode_gives_free_turns_that_keep_the_world_frozen() -> void:
	await _boot()
	await _kill_all()
	var lv := _at("level_up", 0)
	var slow := _at("slow_motion", 1)
	_at("anticipation", 2, CardModule.ONE)
	var foe := await _foe(Vector2(200, 0))
	lv.call(&"level_now")
	assert_eq(int(slow.get(&"turns")), Tuning.card_step_turns, "a level gives free turns")
	assert_eq(game.combos_fired, 1)
	slow.set(&"turns", 0)
	game.card.eject(2)
	lv.call(&"level_now")
	assert_eq(int(slow.get(&"turns")), 0, "broken: none")
	_at("anticipation", 2)
	slow.call(&"add_turns", 99)
	assert_eq(int(slow.get(&"turns")), Tuning.card_step_turns_cap, "capped")
	slow.set(&"turns", 1)
	game.force_act = 0
	slow.set(&"held", true)
	await wait_physics_frames(3)
	assert_eq(foe.process_mode, Node.PROCESS_MODE_DISABLED, "still: frozen")
	var m0 := float(slow.get(&"meter"))
	game.force_act = 1
	await wait_physics_frames(2)
	assert_eq(int(slow.get(&"turns")), 0, "an action spends a free turn")
	assert_true(bool(slow.call(&"in_turn")))
	assert_eq(foe.process_mode, Node.PROCESS_MODE_DISABLED, "the world stays frozen for it")
	assert_false(RunState.has_time_factor(&"card_slow"))
	await wait_physics_frames(6)
	assert_almost_eq(float(slow.get(&"meter")), m0, 0.0001, "a free turn costs no meter")
	slow.set(&"_turn_until", 0.0)   # its card_step_turn_s ran out
	await wait_physics_frames(2)
	assert_false(bool(slow.call(&"in_turn")))
	assert_eq(foe.process_mode, Node.PROCESS_MODE_INHERIT, "still acting: the world runs again")
	assert_almost_eq(_slow_factor(), Tuning.card_slow_factor, 0.0001)
	slow.set(&"held", false)
	await wait_physics_frames(2)


# --- M78c: classic bullet time ------------------------------------------------------------------

func test_slow_motion_alone_slows_the_player_to_0_7() -> void:
	await _boot()
	await _kill_all()
	var slow := _at("slow_motion", 0)
	assert_eq(RunState.player_rate(), 1.0)
	slow.set(&"held", true)
	await wait_physics_frames(3)
	assert_true(bool(slow.get(&"active")))
	assert_almost_eq(Tuning.card_slow_player, 0.7, 0.0001)
	assert_almost_eq(_slow_factor(), 0.4, 0.0001, "the world at 0.4")
	var rate := Tuning.card_slow_player / Tuning.card_slow_factor
	assert_almost_eq(RunState.player_rate(), rate, 0.0001, "the player at 0.7 of real time (1.75 of the world's)")
	var mover := Component.find(game.player, Mover) as Mover
	var lo := game.loadout()
	assert_almost_eq(mover.time_mult, rate, 0.0001, "his moves")
	assert_almost_eq(lo.time_mult, rate, 0.0001, "his fire rate and reload")
	var w := lo.current()
	w.ready_in = 1.0
	var t0 := RunState.game_time
	await wait_physics_frames(3)
	assert_almost_eq((1.0 - w.ready_in) / (RunState.game_time - t0), rate, 0.01, "the cooldown runs on his time")
	var shot := RunState.spawn(Shooter.PROJECTILE, game.world.to_local(game.player.global_position) + Vector2(0, -60),
			{&"kind": &"player_projectile", &"faction": &"player", &"velocity": Vector2(600, 0)}) as Node2D
	var foe_shot := CardFoes.shoot(game.player.global_position + Vector2(0, 80), Vector2(1, 0), 600.0) as Node2D
	await wait_physics_frames(2)
	var a := shot.position.x
	var b := foe_shot.position.x
	await wait_physics_frames(1)
	assert_almost_eq((shot.position.x - a) / (foe_shot.position.x - b), rate, 0.01, "his shots fly 1.75x the world's")
	slow.set(&"held", false)
	await wait_physics_frames(2)
	assert_eq(RunState.player_rate(), 1.0, "released: back to one time")
	assert_eq(mover.time_mult, 1.0)


func test_slow_motion_1_0_slows_deeper_and_the_player_less() -> void:
	# M117.6 (owner: "V1 & V2 shouldn't stop enemies: 25%/15% for enemies & 80%/90% player").
	await _boot()
	await _kill_all()
	var slow := _at("slow_motion", 0, CardModule.ONE)
	var foe := await _foe(Vector2(200, 0))
	slow.set(&"held", true)
	await wait_physics_frames(3)
	assert_true(bool(slow.get(&"active")))
	assert_eq(foe.process_mode, Node.PROCESS_MODE_INHERIT, "the world is slowed, not stopped")
	assert_almost_eq(_slow_factor(), Tuning.card_slow_factor_1, 0.0001)
	assert_almost_eq(RunState.player_rate(), Tuning.card_slow_player_1 / Tuning.card_slow_factor_1, 0.0001)
	slow.set(&"held", false)
	await wait_physics_frames(2)


func test_house_edge_stops_a_reel_window_per_action_and_the_line_pays() -> void:
	await _boot()
	await _kill_all()
	_at("level_up", 0)
	var slow := _at("slow_motion", 1)
	_at("anticipation", 2)
	game.force_act = 0
	slow.set(&"held", true)
	await wait_physics_frames(2)
	game.force_act = 1
	await wait_physics_frames(2)
	assert_eq(game.combos_fired, 1, "STEP MODE only (its start)")
	var gold := _at("gold", 3)
	assert_true(game.card.has_combo(CardCombos.HOUSE_EDGE))
	var bits := game.bits
	var loot0 := RunState.loot_rng.state
	for i in 3:
		game.force_act = 0
		await wait_physics_frames(2)
		game.force_act = 1
		await wait_physics_frames(2)
		if i < 2:
			assert_eq((gold.get(&"house") as Array).size(), i + 1, "one window per action")
	assert_ne(RunState.loot_rng.state, loot0, "each window a loot_rng draw")
	assert_eq(int(gold.get(&"lines")), 1, "the third window pays the line")
	assert_eq((gold.get(&"house") as Array).size(), 0)
	assert_eq(game.bits - bits, int(gold.get(&"line_paid")))
	assert_eq(game.combos_fired, 2, "the line's spark")
	# Holding still is no action: no window.
	game.force_act = 1
	await wait_physics_frames(4)
	assert_eq((gold.get(&"house") as Array).size(), 0, "one action, however long")
	game.card.eject(3)
	game.force_act = 0
	await wait_physics_frames(2)
	game.force_act = 1
	await wait_physics_frames(2)
	assert_eq(int(gold.get(&"lines")), 1, "ejected: nothing")
	slow.set(&"held", false)
	await wait_physics_frames(2)


func test_a_run_passes_the_spark_gap_by_gap_and_names_every_combo_on_hover() -> void:
	await _boot()
	await _kill_all()
	_at("level_up", 0)
	_at("slow_motion", 1)
	_at("anticipation", 2)
	await _settle()
	game.tower.time_shift += 1000
	await wait_process_frames(2)
	game.combo_fired(CardCombos.STEP_MODE, "level_up")
	# M83: the source's teeth flash (no spark any more), passed on gap by gap.
	assert_eq(game.tower.fire_lit(0), 1, "Level-up's teeth flash")
	assert_eq(game.tower.fire_lit(1), 0, "the next gap waits")
	game.tower.time_shift += int(Tower.FIRE_RUN * 1000.0) + 1
	assert_eq(game.tower.fire_lit(1), 1, "then it passes on")
	assert_eq(game.tower.gap_names(1), ["STEP MODE"], "M95: the run (red over violet makes no link)")


# --- the full-card offer, dropped on a bay --------------------------------------------------------

func _full_card_offer(id: String, layout: Array) -> void:
	await _boot()
	await _kill_all()
	for i in layout.size():
		_at(String(layout[i]), i)
	await _settle()
	assert_true(game.card.full())
	game._show_offer({"id": id, "flavour": "", "line": ""})
	await wait_process_frames(2)


func test_hovering_a_bay_with_the_offer_shows_the_red_edge_and_the_links() -> void:
	await _full_card_offer("anticipation", ["timer", "booster", "slow_motion", "level_up"])   # M95: no link yet
	var chip := game.offer_chip_rect().get_center()
	_mouse(chip)
	assert_false(game.offer_held.is_empty(), "the offered chip is in the mouse's hand")
	assert_true(HumanInput.hud_drag, "the press fires no shot")
	_move_to(_bay_ui(1) + Vector2(0, 3))
	assert_eq(game.tower.replace_bay, 1, "the widget it would replace")
	assert_eq(game.tower.hint["link"], [0, 1, 2], "M95: a SWIFT LINK (violet over violet) and STEP MODE would form")
	assert_eq(game.tower.hint["break"], [])
	assert_true(game.tower.hint_rects().has(Rect2(game.tower.unit_at(1), Vector2(KitCard.WW, KitCard.WH))), "the red dashed edge")
	_move_to(_bay_ui(3) + Vector2(0, 3))
	assert_eq(game.tower.replace_bay, 3)
	assert_eq(game.tower.hint["link"], [], "M95: red over violet: nothing would form")
	_move_to(Vector2(200, 100))
	assert_eq(game.tower.replace_bay, -1, "off the tower: nothing")
	_mouse(Vector2(200, 100), MOUSE_BUTTON_LEFT, false)
	assert_true(game.offer_held.is_empty(), "let go elsewhere: it goes back")
	assert_false(HumanInput.hud_drag)
	assert_eq(String(game.offer["id"]), "anticipation", "the offer stays")
	assert_eq(game.card.ids(), ["timer", "booster", "slow_motion", "level_up"] as Array[String])


func test_a_drop_that_breaks_a_link_warns_with_the_x() -> void:
	await _full_card_offer("gold", ["slow_motion", "quick_draw", "booster", "level_up"])   # M95: red over red at gap 0
	_mouse(game.offer_chip_rect().get_center())
	_move_to(_bay_ui(1) + Vector2(0, 3))
	assert_eq(game.tower.hint["break"], [0], "the POWER LINK would break")
	assert_eq(game.tower.hint["lose"], [0], "Slow motion would lose it (the replaced one has the red edge)")
	_mouse(Vector2.ZERO, MOUSE_BUTTON_RIGHT)
	assert_true(game.offer_held.is_empty(), "right click: it goes back")
	assert_eq(game.tower.replace_bay, -1)


func test_dropping_the_offer_on_a_bay_installs_it_and_drops_the_old_one() -> void:
	await _full_card_offer("anticipation", ["teleport", "booster", "slow_motion", "level_up"])
	var installs := game.installs
	var until := Time.get_ticks_msec() + 150
	while Time.get_ticks_msec() < until:
		await wait_process_frames(1)
	var fly := game.sound.count_of(&"inst_fly")
	var chip := game.offer_chip_rect().get_center()
	var chip0 := game.chip_at()
	_mouse(chip)
	_move_to(_bay_ui(1) + Vector2(0, 3))
	_mouse(_bay_ui(1) + Vector2(0, 3), MOUSE_BUTTON_LEFT, false)
	assert_eq(game.card.ids(), ["teleport", "anticipation", "slow_motion", "level_up"] as Array[String], "it replaced the bay's module")
	assert_eq(game.offer_drops, 1)
	assert_true(game.offer.is_empty(), "the offer is taken")
	assert_eq(game.dropped.size(), 1, "the replaced one lands in the room, as the swap panel sends it")
	assert_eq(String(game.dropped[0]["id"]), "booster")
	assert_true(game.tower._anims.has(1) and not game.tower.reinstalling(1), "a real install")
	var let_go := (_bay_ui(1) + Vector2(0, 3) - (chip - chip0)).round() + Vector2(0, -1)
	assert_eq(game.tower._anims[1]["from"], let_go, "it flies from where it was let go")
	assert_true(game.tower.lift.is_empty() and game.tower.replace_bay == -1)
	assert_eq(game.tower.phase_of(1), "out", "the replaced module goes out first, as the swap panel's")
	game.tower.time_shift += int(Tower.OUT_TIME * 1000.0) + 5
	await wait_process_frames(2)
	assert_eq(game.tower.phase_of(1), "fly", "the chip flies in")
	await wait_process_frames(2)
	assert_eq(game.sound.count_of(&"inst_fly"), fly + 1, "the install's score")
	await _settle()
	assert_eq(game.installs, installs + 1, "it installs")
	assert_true(game.card.has_combo(CardCombos.BULLET_TIME))
	assert_false(game.card.has_combo(CardCombos.PARRY_BLINK), "M117.6: PARRY BLINK is Teleport + Parry now")


func test_the_offer_cannot_be_dragged_in_a_fight_or_on_a_card_with_room_and_e_still_opens_the_swap() -> void:
	await _boot()
	for i in 3:
		_at(["teleport", "booster", "slow_motion"][i], i)
	await _settle()
	game._show_offer({"id": "anticipation", "flavour": "", "line": ""})
	assert_false(game.can_drop_offer(), "enemies alive")
	await _kill_all()
	await _settle()
	assert_false(game.can_drop_offer(), "a free bay: E slots it there")
	_at("level_up", 3)
	await _settle()
	assert_true(game.can_drop_offer())
	assert_true(game.take_offer(), "E still opens the swap panel")
	assert_eq(game.panels.mode, &"swap")
	assert_false(game.can_drop_offer(), "not while it is open")
	game._on_swap_chosen(1)
	assert_eq(game.card.ids(), ["teleport", "anticipation", "slow_motion", "level_up"] as Array[String])
	assert_eq(String(game.dropped[0]["id"]), "booster", "the panel and the drop share one path")


func test_the_spin_card_and_the_red_edge_art() -> void:
	var g := KitPath.spin_card()
	assert_eq(Vector2i(g.w, g.h), KitPath.CARD)
	var n := KitPath.spin_card(KitPath.CARD_NARROW)
	assert_eq(n.w, KitPath.CARD_NARROW)
	assert_eq(KitPath.kind_icon("spin"), "unknown")
