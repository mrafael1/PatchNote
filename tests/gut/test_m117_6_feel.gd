extends GutTest
## M117.6 (owner feedback, three feel items): the Time-reload's ring is a horizontal bar and a
## perfect reload pops "PERFECT" (a flash, a squash, a kick); Slow motion 1.0 / overclocked slow the
## world deeper without freezing it (25% / 15%, the player 80% / 90%, the overclocked kill refund
## kept; owner follow-up: overclocked as 1.0, no jump at the start); PARRY BLINK is Teleport + Parry
## with the Parry look. Every test here fails on the M117.5 tree (no KitCard.reload_bar, no
## perfect_pops, 1.0 froze the enemies, PARRY BLINK was Teleport + Anticipation, no parry_tp_fx).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m117_6_check/runs.jsonl"

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


func after_each() -> void:
	Input.action_release(&"move_right")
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


func _boot(seed_n := 7) -> void:
	CardGame.next_stage_no = maxi(1, CardGame.next_stage_no)
	CardGame.next_seed = seed_n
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


# --- A: the reload bar and the perfect pop -------------------------------------------------------

func test_the_reload_is_a_horizontal_bar_with_a_gold_zone_and_a_marker() -> void:
	var bar := KitCard.reload_bar("pistol", 0.2, 0.4, 0.6)
	assert_eq(Vector2i(bar.w, bar.h), Vector2i(KitCard.BAR_W, KitCard.BAR_H))
	assert_gt(bar.w, bar.h * 3, "a line, not a ring")
	# The marker runs left to right: its white column moves with frac.
	assert_lt(KitCard.bar_x(0.1), KitCard.bar_x(0.9))
	assert_eq(bar.img.get_pixel(KitCard.bar_x(0.2), 0), Color.WHITE, "the marker stands proud of the bar")
	var mid := KitCard.bar_x(0.5)
	assert_eq(bar.img.get_pixel(mid, 3), KitArt.c("gold", 3), "the window is a bright gold zone")
	var jam := KitCard.reload_bar("pistol", 0.2, 0.4, 0.6, true)
	assert_ne(jam.img.get_pixel(KitCard.bar_x(0.1), 3), bar.img.get_pixel(KitCard.bar_x(0.1), 3), "a jam turns it red")


func test_a_perfect_reload_pops_perfect_flashes_and_kicks_a_jam_does_not() -> void:
	await _boot()
	await _kill_all()
	_at("time_reload", 0)
	var kit := game.player.get_node(^"Kit") as KitActor
	var w := game.loadout().current()
	w.spend_round()
	game.reload_now()
	await wait_process_frames(2)
	assert_true(kit.reload_bar_shown())
	assert_gt(kit.ammo_to, kit.ammo_from, "the gold zone")
	# A miss: a jam, no pop.
	w.reload_ticks = 1
	assert_eq(game.loadout().press_reload(), &"jam")
	await wait_process_frames(2)
	assert_true(kit.ammo_jam)
	assert_eq(game.perfect_pops, 0, "a jam does not pop")
	assert_false(kit.perfect_shown())
	# The next reload, pressed in the gold zone: PERFECT.
	w.reload_left = 0.0
	await wait_physics_frames(10)
	assert_false(w.reloading(), "the jammed reload ended")
	w.spend_round()
	game.reload_now()
	await wait_process_frames(2)
	w.reload_ticks = HotReload.gold_from()
	assert_eq(game.loadout().press_reload(), &"perfect", "timing rules unchanged")
	await wait_process_frames(2)
	assert_eq(game.perfect_pops, 1, "the beat")
	assert_eq(kit.perfects, 1)
	assert_true(kit.perfect_shown(), "PERFECT over the player")
	assert_ne(game.perfect_shake(game._perfect_shake_at + 10), Vector2.ZERO, "a short kick")
	assert_eq(game.perfect_shake(game._perfect_shake_at + CardGame.PERFECT_SHAKE_MS + 1), Vector2.ZERO, "and it ends")
	await wait_process_frames(3)
	assert_eq(game.perfect_pops, 1, "once a reload")


# --- B: slow motion by state ------------------------------------------------------------------------

func test_slow_motion_numbers_by_state() -> void:
	assert_almost_eq(Tuning.card_slow_factor, 0.4, 0.0001, "the prototype unchanged")
	assert_almost_eq(Tuning.card_slow_player, 0.7, 0.0001)
	assert_almost_eq(Tuning.card_slow_factor_1, 0.25, 0.0001)
	assert_almost_eq(Tuning.card_slow_player_1, 0.8, 0.0001)
	assert_false("card_slow_factor_2" in Tuning, "M117.6 owner: overclocked slows no further")


func test_slow_motion_1_0_and_overclocked_slow_the_enemies_never_freeze_them() -> void:
	await _boot()
	await _kill_all()
	var slow := _at("slow_motion", 0, CardModule.ONE)
	var foe := await _foe(Vector2(260, 0))
	slow.set(&"held", true)
	await wait_physics_frames(3)
	assert_true(bool(slow.get(&"active")))
	assert_almost_eq(_slow_factor(), 0.25, 0.0001, "1.0: the world at 25%")
	assert_almost_eq(RunState.player_rate(), 0.8 / 0.25, 0.0001, "the player at 80%")
	assert_eq(foe.process_mode, Node.PROCESS_MODE_INHERIT, "not frozen")
	assert_eq((slow.call(&"frozen") as Array).size(), 0)
	var at := foe.global_position
	await wait_physics_frames(40)
	assert_ne(foe.global_position, at, "the enemy still moves, slowly")
	slow.set(&"held", false)
	await wait_physics_frames(2)
	assert_false(RunState.has_time_factor(&"card_slow"))
	slow.upgrade()
	slow.set(&"meter", 1.0)
	slow.set(&"held", true)
	await wait_physics_frames(3)
	assert_almost_eq(_slow_factor(), 0.25, 0.0001, "overclocked: as 1.0 (owner: just the refill)")
	assert_almost_eq(RunState.player_rate(), 0.8 / 0.25, 0.0001)
	assert_eq(foe.process_mode, Node.PROCESS_MODE_INHERIT, "not frozen")
	slow.set(&"meter", 0.5)
	slow.call(&"on_kill", foe, DamageInfo.make(1.0, &"projectile", &"player", Vector2.ZERO))
	assert_almost_eq(float(slow.get(&"meter")), 0.5 + Tuning.card_slow_kill_refund, 0.001, "the overclocked kill refill stays")
	slow.set(&"held", false)
	await wait_physics_frames(2)
	assert_eq(RunState.player_rate(), 1.0)


## M117.6 (owner: "in slow motion OC the player is teleported"): walking through a slow motion's
## start and end, no frame moves the player more than a full-speed step. Fails before the fix: the
## tick a slow started applied the player's factor over the world's before the time scale reached
## the delta (a 3.2x step at 1.0, 6x at the old overclocked numbers).
func test_the_player_walks_through_slow_motion_without_a_jump() -> void:
	await _boot()
	await _kill_all()
	for state: int in [CardModule.ONE, CardModule.OVERCLOCKED]:
		var slow := _at("slow_motion", 0, state)
		game.player.global_position = StageRoom.floor_rect().get_center() - Vector2(260, 0)
		Input.action_press(&"move_right")
		await wait_physics_frames(20)
		var full := 0.0
		var biggest := 0.0
		var last := game.player.global_position.x
		for i in 50:
			if i == 10:
				slow.set(&"meter", 1.0)
				slow.set(&"held", true)
			if i == 35:
				slow.set(&"held", false)
			await wait_physics_frames(1)
			var x := game.player.global_position.x
			if i < 10:
				full = maxf(full, x - last)
			else:
				biggest = maxf(biggest, x - last)
			last = x
		Input.action_release(&"move_right")
		assert_gt(full, 0.0, "it walks")
		assert_lte(biggest, full * 1.05, "state %d: no frame jumps past a full-speed step" % state)
		game.card.eject(0)
		await wait_physics_frames(3)


# --- C: PARRY BLINK ------------------------------------------------------------------------------

func test_parry_blink_is_teleport_and_parry_and_keeps_its_name() -> void:
	assert_eq(CardCombos.PARRY_BLINK, "PARRY BLINK", "owner: the old name stays")
	assert_true(CardCombos.PARRY_BLINK in CardCombos.formed(["teleport", "", "parry", ""]), "M117.6: Teleport + Parry")
	assert_false(CardCombos.PARRY_BLINK in CardCombos.formed(["teleport", "anticipation", "", ""]), "no longer with Anticipation")
	assert_eq(CardCombos.source(CardCombos.PARRY_BLINK), "teleport")
	assert_lte(String(CardCombos.DESC[CardCombos.PARRY_BLINK]).length(), 22)
	var lines := BuffBar.tip_lines({"kind": "secret", "name": CardCombos.PARRY_BLINK, "src": "teleport", "readout": "", "life": 0.0}, {})
	assert_eq(String(lines[0][0]), "PARRY BLINK", "the passives bar's tip")


func test_a_parry_blink_flashes_the_parry_arc_at_both_ends_and_parries_each_shot() -> void:
	await _boot()
	await _kill_all()
	var tp := _at("teleport", 0)
	tp.set(&"charges", 3)
	tp.set(&"cooldown", 0.0)
	assert_true(bool(tp.call(&"blink", Vector2(-1, 0))))
	assert_eq(game.parry_tp_fxs, 0, "no combo, no parry look")
	_at("parry", 2)
	assert_true(game.card.has_combo(CardCombos.PARRY_BLINK))
	await wait_physics_frames(30)
	var back := game.player.global_position
	CardFoes.shoot(back + Vector2(40, 0), Vector2(-1, 0), 50.0)
	await wait_physics_frames(2)
	tp.set(&"charges", 3)
	tp.set(&"cooldown", 0.0)
	assert_true(bool(tp.call(&"blink", Vector2(1, 0))))
	assert_eq(int(tp.get(&"parried")), 1)
	assert_eq(game.parry_tp_fxs, 1, "the parry look")
	assert_eq(game.parry_tp_hits, 1, "the reflected shot gets the parry hit")
	var arcs := 0
	var lines := 0
	for c in game.world.get_children():
		if c is KitFx and c.has_meta(&"parry_tp"):
			if (c as KitFx).rotation == 0.0 and (c as KitFx).frames[0].get_width() == (c as KitFx).frames[0].get_height():
				arcs += 1
			else:
				lines += 1
	assert_eq(arcs, 2, "the stance arc where it left and where it lands")
	assert_eq(lines, 1, "the thread between")
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	var before := game.world.get_child_count()
	game.parry_tp_fx(back, back + Vector2(200, 0), [])
	assert_eq(game.world.get_child_count(), before, "nothing drawn under reduce_flashing")
