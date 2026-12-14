extends GutTest
## M133 (owner go 2026-12-15, FUTURE_MODULES "Second brainstorm"): the UNDO module (TIME, keyed): its
## key rewinds the player (not the world). PROTOTYPE 2 s back, position only, 8 s cooldown; 1.0 3 s
## back and the magazine; OVERCLOCKED the hearts lost in the window, once a room; evolved an echo
## replays the undone path and its shots. Overheat clears its cooldown and heats on a rewind; nothing
## happens in a STRATEGY MODE turn fight.
## Every test fails on the M132.5 tree (no undo module, no CardGame.KEYED entry, no UndoFx).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m133_check/runs.jsonl"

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
	Input.action_release(&"shoot")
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


## The player walked by hand: about `frames` physics frames, exactly `step` px right a frame (set at
## each physics frame's start, before the modules tick). Returns where it started.
func _walk(frames: int, step := 0.5) -> Vector2:
	var base := _me()
	var f0 := Engine.get_physics_frames()
	var move := func() -> void:
		if is_instance_valid(game) and is_instance_valid(game.player):
			game.player.global_position = base + Vector2(step * (Engine.get_physics_frames() - f0), 0)
			game.player.velocity = Vector2.ZERO
	get_tree().physics_frame.connect(move)
	await wait_physics_frames(frames)
	get_tree().physics_frame.disconnect(move)
	return base


## Mortal, no i-frames left, full hearts.
func _mortal() -> Health:
	RunState.invincible = false
	var h := _health()
	h.set(&"_invuln_until", -1.0)
	h.hp_ratio = 1.0
	return h


# --- 1. the module, its key and its art ----------------------------------------------------------

func test_undo_is_a_keyed_time_module_with_teeth_art_and_three_widgets() -> void:
	assert_true(CardModules.has("undo"))
	assert_eq(CardModules.tag_of("undo"), "TIME")
	assert_eq(CardModules.title_of("undo"), "Undo")
	assert_false(CardModules.replaces_dash("undo"), "the dash stays the dash")
	assert_true("undo" in CardGame.KEYED, "it takes a module key")
	assert_eq(CardCombos.edge_colours("undo"), ["cyan", "orange"] as Array[String])
	assert_true(KitStates.COLOUR.has("undo") and KitStates.PLATES.has("undo") and "undo" in KitStates.BY_LEVEL)
	assert_true(KitStates.KEYS.has("undo"), "the overclock keeps its key cap")
	assert_gt(KitCard.icon("undo", "TIME").count(), 40, "its icon draws")
	var s := {"ready": 1.0, "secs": 2, "heart": true}
	var a := KitCard.widget("undo", s, 0.2, 0).img.get_data()
	var b := KitCard.widget("undo", s, 0.2, 1).img.get_data()
	var c := KitCard.widget("undo", s, 0.2, 2).img.get_data()
	assert_ne(a, b, "1.0 adds the magazine lamp")
	assert_ne(b, c, "OVERCLOCKED adds the heart lamp")
	assert_ne(KitCard.widget("undo", {"ready": 0.4}, 0.0, 1).img.get_data(), KitCard.widget("undo", {"ready": 1.0}, 0.0, 1).img.get_data(), "the dial shows the cooldown")
	assert_ne(KitCard.widget("undo", {"heart": false}, 0.0, 2).img.get_data(), KitCard.widget("undo", {"heart": true}, 0.0, 2).img.get_data(), "the heart lamp goes dark when spent")
	assert_ne(KitCard.widget("undo", {"evo": true, "echo": true}, 0.0, 2).img.get_data(), KitCard.widget("undo", {}, 0.0, 2).img.get_data(), "the echo")


func test_it_holds_the_next_free_module_key() -> void:
	await _boot()
	_slot("undo", 1)
	await wait_physics_frames(1)
	assert_eq(game.module_key_label("undo"), "SPACE", "alone: SPACE")
	_slot("parry", 0)
	await wait_physics_frames(1)
	assert_eq(game.module_key_label("undo"), "Q", "under Parry: Q")


# --- 2. the rewind -------------------------------------------------------------------------------

func test_the_key_puts_the_player_back_two_seconds_at_prototype() -> void:
	await _boot()
	var o := _slot("undo", 0)
	await wait_physics_frames(2)
	var base := await _walk(180)
	var left := _me()
	await _key(KEY_SPACE)
	assert_eq(int(o.get(&"used")), 1, "SPACE rewound")
	assert_almost_eq(float(o.get(&"last_back")), 2.0, 0.03, "two seconds back")
	# 0.5 px a frame: 120 frames back is 60 px (less the frame or two the press took after the walk).
	assert_between(left.x - _me().x, 57.0, 60.5, "where it stood 2 s before")
	assert_almost_eq(_me().y, base.y, 0.5)
	assert_lt((o.get(&"last_from") as Vector2).distance_to(left), 1.01, "it left from where the walk ended")
	assert_eq(get_tree().get_nodes_in_group(&"card_undo_fx").size(), 1, "the rewind's looks")


func test_one_point_oh_goes_three_seconds_back() -> void:
	await _boot()
	var o := _slot("undo", 0, CardModule.ONE)
	await wait_physics_frames(2)
	await _walk(240)
	var left := _me()
	o.set(&"pressed", true)
	await wait_physics_frames(1)
	assert_eq(int(o.get(&"used")), 1)
	assert_almost_eq(float(o.get(&"last_back")), 3.0, 0.03, "three seconds back")
	assert_between(left.x - _me().x, 87.0, 90.5, "180 frames back at 0.5 px a frame")


func test_a_younger_room_goes_back_to_its_oldest_point() -> void:
	await _boot()
	var o := _slot("undo", 0)
	await wait_physics_frames(2)
	o.on_room_entered(game.room())
	var base := await _walk(30)
	o.set(&"pressed", true)
	await wait_physics_frames(1)
	assert_eq(int(o.get(&"used")), 1)
	assert_lt(float(o.get(&"last_back")), 1.0, "only half a second was recorded")
	assert_almost_eq(_me().x, base.x, 1.0, "the room's oldest point")


func test_the_cooldown_refuses_a_second_use_then_allows_it() -> void:
	await _boot()
	var o := _slot("undo", 0)
	await wait_physics_frames(2)
	await _walk(60)
	assert_true(bool(o.call(&"rewind")))
	assert_eq(float(o.get(&"cooldown")), Tuning.card_undo_cooldown)
	await _walk(30)
	assert_false(bool(o.call(&"rewind")), "cooling: refused")
	assert_eq(int(o.get(&"refused")), 1)
	assert_lt(float(o.widget_state()["ready"]), 1.0, "the widget shows it cooling")
	await _walk(roundi(Tuning.card_undo_cooldown * 60.0) - 60)
	assert_gt(float(o.get(&"cooldown")), 0.0, "still a second left")
	assert_false(bool(o.call(&"rewind")))
	await _walk(70)
	assert_eq(float(o.get(&"cooldown")), 0.0)
	assert_true(bool(o.call(&"rewind")), "8 s later: again")
	assert_eq(int(o.get(&"used")), 2)


func test_the_rewind_gives_brief_i_frames_and_stops_a_dash() -> void:
	await _boot()
	var o := _slot("undo", 0)
	await wait_physics_frames(2)
	await _walk(60)
	var h := _mortal()
	var d := Component.find(game.player, Dasher) as Dasher
	assert_true(d.try_dash(Vector2.RIGHT))
	await wait_physics_frames(1)
	h.set(&"_invuln_until", -1.0)
	assert_false(h.is_invulnerable())
	assert_true(bool(o.call(&"rewind")))
	assert_true(h.is_invulnerable(), "i-frames")
	var mover := Component.find(game.player, Mover) as Mover
	assert_false(mover.is_dashing(), "the dash stopped")
	await wait_physics_frames(roundi(Tuning.card_undo_iframes * 60.0) + 2)
	assert_false(h.is_invulnerable(), "only briefly")


func test_a_room_change_clears_the_log() -> void:
	await _boot()
	var o := _slot("undo", 0)
	await wait_physics_frames(2)
	await _walk(60)
	assert_gt(float(o.call(&"recorded")), 0.9)
	o.on_room_entered(game.room())
	assert_eq(float(o.call(&"recorded")), 0.0, "a new room: nothing to go back to")
	assert_false(bool(o.call(&"rewind")))
	assert_eq(float(o.get(&"cooldown")), 0.0, "a refused press costs nothing")


# --- 3. the states -------------------------------------------------------------------------------

func test_prototype_keeps_the_magazine_one_point_oh_gives_it_back() -> void:
	await _boot()
	var w := game.loadout().current()
	assert_true(w.has_magazine())
	var full := w.mag_left
	var o := _slot("undo", 0)
	await wait_physics_frames(2)
	await _walk(150)
	w.mag_left = 1
	await _walk(10)
	assert_true(bool(o.call(&"rewind")))
	assert_eq(w.mag_left, 1, "PROTOTYPE: the magazine as it is")
	game.card.eject(0)
	o = _slot("undo", 0, CardModule.ONE)
	w.mag_left = full
	await wait_physics_frames(2)
	await _walk(200)
	w.mag_left = 1
	await _walk(10)
	assert_true(bool(o.call(&"rewind")))
	assert_eq(w.mag_left, full, "1.0: the magazine back as it was")
	assert_eq(int(o.get(&"rounds")), full - 1)


func test_overclocked_gives_the_hearts_lost_back_once_a_room() -> void:
	await _boot()
	var o := _slot("undo", 0, CardModule.OVERCLOCKED)
	await wait_physics_frames(2)
	var h := _mortal()
	var hp := h.hp()
	await _walk(60)
	h.hp_ratio = (hp - 1.0) / h.max_hp()
	await _walk(20)
	assert_true(bool(o.call(&"rewind")))
	assert_almost_eq(h.hp(), hp, 0.001, "the heart lost in the window is back")
	assert_true(bool(o.get(&"hearts_spent")))
	assert_false(bool(o.widget_state()["heart"]), "the heart lamp goes dark")
	o.set(&"cooldown", 0.0)
	await _walk(60)
	h.hp_ratio = (hp - 1.0) / h.max_hp()
	await _walk(20)
	assert_true(bool(o.call(&"rewind")), "it still rewinds")
	assert_almost_eq(h.hp(), hp - 1.0, 0.001, "the second time this room: no heart")
	o.on_room_entered(game.room())
	assert_true(bool(o.widget_state()["heart"]), "a new room: lit again")
	o.set(&"cooldown", 0.0)
	await _walk(60)
	h.hp_ratio = (hp - 2.0) / h.max_hp()
	await _walk(20)
	assert_true(bool(o.call(&"rewind")))
	assert_almost_eq(h.hp(), hp - 1.0, 0.001, "the new room's heart comes back")


func test_one_point_oh_gives_no_heart_back() -> void:
	await _boot()
	var o := _slot("undo", 0, CardModule.ONE)
	await wait_physics_frames(2)
	var h := _mortal()
	var hp := h.hp()
	await _walk(60)
	h.hp_ratio = (hp - 1.0) / h.max_hp()
	await _walk(20)
	assert_true(bool(o.call(&"rewind")))
	assert_almost_eq(h.hp(), hp - 1.0, 0.001, "1.0: hearts stay lost")


func test_evolved_the_echo_walks_the_path_again_and_fires_the_shots() -> void:
	await _boot()
	var o := _slot("undo", 0, CardModule.OVERCLOCKED)
	o.set_evolved(true)
	await wait_physics_frames(2)
	await _walk(30)
	Input.action_press(&"shoot")
	await _walk(60)
	Input.action_release(&"shoot")
	await _walk(10)
	var fired := (o.get(&"_shots") as Array).size()
	assert_gt(fired, 0, "the shots on the path were remembered")
	assert_true(bool(o.call(&"rewind")))
	assert_eq(int(o.get(&"echoes")), 1)
	assert_ne(o.call(&"echo_at"), Vector2.INF, "the echo walks")
	await wait_physics_frames(roundi(float(o.get(&"last_back")) * 60.0) + 4)
	assert_eq(int(o.get(&"echo_shots")), fired, "every shot fired again")
	assert_eq(o.call(&"echo_at"), Vector2.INF, "then it is gone")


# --- 4. Overheat and STRATEGY MODE ----------------------------------------------------------------

func test_overheat_clears_its_cooldown_and_heats_on_a_rewind() -> void:
	await _boot()
	var heat := _slot("overheat", 0)
	var o := _slot("undo", 1)
	await wait_physics_frames(2)
	await _walk(60)
	assert_true(bool(o.call(&"rewind")))
	await wait_physics_frames(2)
	assert_eq(float(o.get(&"cooldown")), 0.0, "no cooldown with Overheat")
	# M138.2: Undo + Overheat form BLOWBACK: the rewind vents the bar and heats nothing (test_m138_2).
	assert_lt(float(heat.get(&"heat")), 0.01, "with BLOWBACK a rewind empties the bar")
	heat.set(&"heat", 1.0)
	_health().set(&"_invuln_until", -1.0)
	await wait_physics_frames(2)
	assert_true(bool(heat.call(&"cooling")))
	assert_gt(float(o.get(&"cooldown")), 1.0, "the cooling delay holds it")
	await _walk(20)
	assert_false(bool(o.call(&"rewind")), "refused while it cools")


func test_nothing_happens_in_a_strategy_mode_turn_fight() -> void:
	await _boot()
	game.legends_shown[CardCombos.STRATEGY_MODE] = true
	var ids := ["slow_motion", "anticipation", "path"]
	var bays := [0, 2, 3]
	for i in 3:
		assert_true(game.card.slot_in(ids[i], int(bays[i])))
	var o := _slot("undo", 1)
	await _walk(60)
	game.room().cleared = false
	var foe := CardFoes.spawn("beetle", _me() + Vector2(300, 0)) as Node2D
	await wait_physics_frames(2)
	var fh := Component.find(foe, Health) as Health
	fh.base_max_hp = 500.0
	fh.hp_ratio = 1.0
	for i in 200:
		if game.strategy.your_turn():
			break
		await wait_physics_frames(1)
	assert_true(game.turn_fight())
	var at := _me()
	assert_false(bool(o.call(&"rewind")), "a turn fight: no rewind")
	o.set(&"pressed", true)
	game.strategy.end_turn()
	for i in 200:
		await wait_physics_frames(1)
		if game.strategy.your_turn():
			break
	assert_eq(int(o.get(&"used")), 0, "the key did nothing on the enemies' turn either")
	assert_eq(_me(), at)
	assert_eq(float(o.get(&"cooldown")), 0.0)


func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	await wait_physics_frames(1)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	await wait_physics_frames(1)
