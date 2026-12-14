extends GutTest
## M136 (owner go 2026-12-15, FUTURE_MODULES "Second brainstorm"): the CLOCK module (TIME, no key): the
## CPU clock ticks every card_clock_period game seconds from game time 0; a shot or a dash within
## card_clock_window of a tick is on the beat. PROTOTYPE an on-beat shot hits x1.25; 1.0 x1.5 and an
## on-beat dash has no cooldown; OVERCLOCKED three on-beat shots in a row (each on its own beat) fire a
## burst, an off-beat shot breaks the streak; evolved the burst is a ring round the player. STRATEGY
## MODE: your turn is the beat (its first SHOT). The room's light pulses on the tick in a fight (a slow
## shallow breath under reduce_flashing).
## Every test fails on the M135.1 tree (no clock module, no ClockFx, no RoomLight.beat).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m136_check/runs.jsonl"
const ID := "clock"
const CLOCK := "res://card/modules/mod_clock.gd"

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


func _shots() -> Array[Node2D]:
	var out: Array[Node2D] = []
	for p in get_tree().get_nodes_in_group(&"player_projectile"):
		if not p.is_queued_for_deletion():
			out.append(p as Node2D)
	return out


## The gun in hand fires once to the right with the module reading game time `t`; the shots in the room
## after it (the earlier ones cleared first).
func _fire(c: CardModule, t: float) -> Array[Node2D]:
	for p in get_tree().get_nodes_in_group(&"player_projectile"):
		p.queue_free()
	await wait_physics_frames(1)
	var w := game.loadout().current()
	w.ready_in = 0.0
	w.mag_left = w.magazine()
	c.set(&"test_t", t)
	assert_true(game.loadout().try_fire(Vector2.RIGHT), "fired at %.2f" % t)
	c.set(&"test_t", -1.0)
	await wait_physics_frames(2)
	return _shots()


func _tick(k: int) -> float:
	return float(k) * Tuning.card_clock_period


# --- 1. the module and its art -------------------------------------------------------------------

func test_clock_is_a_time_module_with_teeth_art_and_three_widgets() -> void:
	assert_true(CardModules.has(ID))
	assert_eq(CardModules.tag_of(ID), "TIME")
	assert_eq(CardModules.title_of(ID), "Clock")
	assert_false(CardModules.replaces_dash(ID))
	assert_false(ID in CardGame.KEYED, "no key: it acts on the beat")
	assert_eq(CardCombos.edge_colours(ID), ["orange", "orange"] as Array[String])
	assert_true(KitStates.COLOUR.has(ID) and KitStates.PLATES.has(ID) and ID in KitStates.BY_LEVEL)
	var icon := KitCard.icon(ID, "TIME")
	assert_gt(icon.count(), 40, "its icon draws")
	var top := 99
	var bottom := -1
	for y in icon.h:
		for x in icon.w:
			if icon.filled(x, y):
				top = mini(top, y)
				bottom = maxi(bottom, y)
	assert_lte(bottom - top + 1, 14, "the icon fits the install plate's 14 px row")
	var s := {"swing": 1.0, "on": true, "streak": 1}
	var a := KitCard.widget(ID, s, 0.2, 0).img.get_data()
	var b := KitCard.widget(ID, s, 0.2, 1).img.get_data()
	var c := KitCard.widget(ID, s, 0.2, 2).img.get_data()
	assert_ne(a, b, "1.0 adds the dash lamp (and x1.5)")
	assert_ne(b, c, "OVERCLOCKED adds the streak lamp")
	assert_ne(KitCard.widget(ID, {"swing": 1.0, "on": true}, 0.0, 0).img.get_data(), KitCard.widget(ID, {"swing": 0.0, "on": false}, 0.0, 0).img.get_data(), "the needle swings, the beat lights")
	assert_ne(KitCard.widget(ID, {"streak": 2}, 0.0, 2).img.get_data(), KitCard.widget(ID, {"streak": 0}, 0.0, 2).img.get_data(), "the streak's pips light")
	assert_ne(KitCard.widget(ID, {"evo": true}, 0.0, 2).img.get_data(), KitCard.widget(ID, {}, 0.0, 2).img.get_data(), "the evolved ring")
	assert_ne(KitCard.widget(ID, {"mult": 1.25}, 0.0, 0).img.get_data(), KitCard.widget(ID, {"mult": 1.5}, 0.0, 0).img.get_data(), "its multiplier reads")


# --- 2. the beat ---------------------------------------------------------------------------------

func test_the_beat_is_a_fixed_tempo_from_game_time() -> void:
	var m: GDScript = load(CLOCK)
	var p := Tuning.card_clock_period
	var w := Tuning.card_clock_window
	for k in [0, 1, 7, 100, 1001]:
		assert_almost_eq(float(m.call(&"beat_off", float(k) * p)), 0.0, 0.0001, "tick %d" % k)
		assert_true(bool(m.call(&"on_beat_at", float(k) * p + w * 0.9)), "just after tick %d" % k)
		assert_true(bool(m.call(&"on_beat_at", float(k) * p - w * 0.9 + (0.0 if k > 0 else w))), "just before tick %d" % k)
		assert_false(bool(m.call(&"on_beat_at", float(k) * p + w * 1.2)), "past the window after tick %d" % k)
		assert_false(bool(m.call(&"on_beat_at", float(k) * p + p * 0.5)), "between two ticks")
		assert_eq(int(m.call(&"beat_index", float(k) * p + w * 0.5)), k)
	assert_almost_eq(float(m.call(&"beat_off", p * 0.5)), p * 0.5, 0.0001, "half a period off between ticks")
	# The same answer each time (no RNG drawn, no state).
	var seq: Array[bool] = []
	for i in 120:
		seq.append(bool(m.call(&"on_beat_at", i / 60.0)))
	var seq2: Array[bool] = []
	for i in 120:
		seq2.append(bool(m.call(&"on_beat_at", i / 60.0)))
	assert_eq(seq, seq2)
	assert_eq(seq.count(true), 46, "2 s at 60 frames a second: the window after tick 0 (7 frames), then three whole windows of 13")


# --- 3. shots ------------------------------------------------------------------------------------

func test_an_on_beat_shot_hits_harder_prototype_x1_25_one_point_oh_x1_5_off_beat_plain() -> void:
	await _boot()
	var c := _slot(ID, 0)
	var off := await _fire(c, _tick(10) + Tuning.card_clock_period * 0.5)
	assert_eq(off.size(), 1)
	var base := float(off[0].get(&"damage"))
	assert_gt(base, 0.0)
	assert_false(off[0].has_meta(&"card_clock_beat"), "off the beat: plain")
	assert_eq(int(c.get(&"off_shots")), 1)
	var on := await _fire(c, _tick(11) + 0.05)
	assert_almost_eq(float(on[0].get(&"damage")), base * Tuning.card_clock_mult, 0.001, "PROTOTYPE on the beat: x1.25")
	assert_true(on[0].has_meta(&"card_clock_beat"), "marked (ClockFx tints it)")
	var before := await _fire(c, _tick(12) - 0.05)
	assert_almost_eq(float(before[0].get(&"damage")), base * Tuning.card_clock_mult, 0.001, "a moment before the tick counts too")
	game.card.eject(0)
	c = _slot(ID, 0, CardModule.ONE)
	var one := await _fire(c, _tick(13))
	assert_almost_eq(float(one[0].get(&"damage")), base * Tuning.card_clock_mult_1, 0.001, "1.0: x1.5")
	var plain := await _fire(c, _tick(13) + 0.2)
	assert_almost_eq(float(plain[0].get(&"damage")), base, 0.001, "1.0 off the beat: plain")
	assert_eq(get_tree().get_nodes_in_group(&"card_clock").size(), 1, "its looks (and the room's pulse)")


func test_one_point_oh_on_beat_dash_has_no_cooldown_off_beat_and_prototype_do() -> void:
	await _boot()
	var dasher := Component.find(game.player, Dasher) as Dasher
	assert_not_null(dasher)
	for st in [CardModule.PROTOTYPE, CardModule.ONE]:
		var c := _slot(ID, 0, st)
		for on in [true, false]:
			dasher.set(&"_cooldown_left", 0.0)
			await wait_physics_frames(20)   # the last dash ends
			c.set(&"test_t", _tick(20) if on else _tick(20) + 0.3)
			assert_true(dasher.try_dash(Vector2.RIGHT), "dashed")
			c.set(&"test_t", -1.0)
			var free: bool = st >= CardModule.ONE and on
			if free:
				assert_eq(float(dasher.get(&"_cooldown_left")), 0.0, "1.0 on the beat: no cooldown")
			else:
				assert_gt(float(dasher.get(&"_cooldown_left")), 0.0, "state %d %s: the cooldown runs" % [st, "on the beat" if on else "off it"])
		assert_eq(int(c.get(&"free_dashes")), 1 if st >= CardModule.ONE else 0)
		game.card.eject(0)
		await wait_physics_frames(1)


# --- 4. OVERCLOCKED and evolved ------------------------------------------------------------------

func test_overclocked_three_on_beat_shots_fire_the_burst_an_off_beat_one_breaks_the_streak() -> void:
	await _boot()
	var c := _slot(ID, 0, CardModule.OVERCLOCKED)
	await _fire(c, _tick(10))
	await _fire(c, _tick(11))
	assert_eq(int(c.get(&"streak")), 2)
	assert_eq(int(c.get(&"bursts")), 0)
	var third := await _fire(c, _tick(12) + 0.03)
	assert_eq(int(c.get(&"bursts")), 1, "the third on-beat shot fires the burst")
	assert_eq(int(c.get(&"burst_shots")), Tuning.card_clock_burst)
	assert_eq(third.size(), 1 + Tuning.card_clock_burst, "the shot and its fan")
	assert_eq(int(c.get(&"streak")), 0, "the streak starts again")
	var gun_dmg := 0.0
	var dirs: Array[float] = []
	for s in third:
		if s.has_meta(&"card_clock_burst"):
			assert_eq(String(s.get(&"source_patch")), "card:clock")
			dirs.append((s.get(&"velocity") as Vector2).angle())
		else:
			gun_dmg = float(s.get(&"damage"))
	for s in third:
		if s.has_meta(&"card_clock_burst"):
			assert_almost_eq(float(s.get(&"damage")), gun_dmg / Tuning.card_clock_mult_1 * Tuning.card_clock_burst_mult, 0.001, "a burst shot: the gun's own damage")
	for a in dirs:
		assert_lte(absf(a), deg_to_rad(Tuning.card_clock_spread) / 2.0 + 0.001, "inside the fan along the shot")
	# An off-beat shot breaks it; a second shot on the same beat neither counts nor breaks.
	await _fire(c, _tick(20))
	await _fire(c, _tick(21))
	await _fire(c, _tick(21) + 0.3)
	assert_eq(int(c.get(&"streak")), 0, "off the beat: broken")
	await _fire(c, _tick(22))
	await _fire(c, _tick(22) + 0.05)
	assert_eq(int(c.get(&"streak")), 1, "the same beat twice counts once")
	await _fire(c, _tick(23))
	assert_eq(int(c.get(&"bursts")), 1, "two so far")
	await _fire(c, _tick(24))
	assert_eq(int(c.get(&"bursts")), 2, "three beats in a row again")
	# Below OVERCLOCKED: never a burst.
	game.card.eject(0)
	c = _slot(ID, 0, CardModule.ONE)
	for k in 4:
		await _fire(c, _tick(30 + k))
	assert_eq(int(c.get(&"bursts")), 0, "1.0: no burst")


func test_evolved_the_burst_is_a_ring_round_the_player() -> void:
	await _boot()
	var c := _slot(ID, 0, CardModule.OVERCLOCKED)
	c.set_evolved(true)
	await _fire(c, _tick(10))
	await _fire(c, _tick(11))
	var shots := await _fire(c, _tick(12))
	assert_eq(int(c.get(&"burst_shots")), Tuning.card_clock_ring, "a ring of 12")
	var quarters := {}
	for s in shots:
		if s.has_meta(&"card_clock_burst"):
			var v := s.get(&"velocity") as Vector2
			quarters[int(floor(fposmod(v.angle(), TAU) / (TAU / 4.0)))] = true
			assert_lt(s.global_position.distance_to(game.player.global_position), 60.0, "round the player")
	assert_eq(quarters.size(), 4, "all round")


# --- 5. STRATEGY MODE ----------------------------------------------------------------------------

func test_strategy_mode_each_turns_first_shot_is_on_the_beat() -> void:
	await _boot()
	game.legends_shown[CardCombos.STRATEGY_MODE] = true
	game.legends_shown[CardCombos.STRATEGY_SQUAD] = true
	for i in 3:
		assert_true(game.card.slot_in(["slow_motion", "anticipation", "path"][i], [0, 2, 3][i]))
	var c := _slot(ID, 1, CardModule.OVERCLOCKED)
	game.room().cleared = false
	var foe := CardFoes.spawn("beetle", game.player.global_position + Vector2(330, 0)) as Node2D
	await wait_physics_frames(2)
	(Component.find(foe, Health) as Health).base_max_hp = 5000.0
	(Component.find(foe, Health) as Health).hp_ratio = 1.0
	for i in 200:
		if game.strategy.your_turn():
			break
		await wait_physics_frames(1)
	var s := game.strategy
	assert_true(s.your_turn())
	assert_false(ID in s.mod_ids(), "a bonus: no action of its own")
	c.set(&"test_t", _tick(10) + 0.3)   # off the real-time beat: the turn's rule wins
	assert_true(s.shoot_at(foe.global_position))
	assert_eq(int(c.get(&"on_shots")), 1, "the turn's first shot is on the beat")
	assert_eq(int(c.get(&"streak")), 1)
	var boosted := int(c.get(&"boosted"))
	assert_gt(boosted, 0)
	assert_true(s.shoot_at(foe.global_position))
	assert_eq(int(c.get(&"on_shots")), 1, "a second shot that turn: plain")
	assert_eq(int(c.get(&"boosted")), boosted, "not boosted")
	assert_eq(int(c.get(&"streak")), 1, "the streak kept")
	assert_eq(int(c.get(&"off_shots")), 0, "and not broken")
	assert_true(s.end_turn())
	for i in 300:
		if s.your_turn():
			break
		await wait_physics_frames(1)
	assert_true(s.your_turn())
	var w := game.loadout().current()
	w.mag_left = w.magazine()
	assert_true(s.shoot_at(foe.global_position))
	assert_eq(int(c.get(&"streak")), 2, "the next turn's first shot counts on")
	c.set(&"test_t", -1.0)


# --- 6. the light --------------------------------------------------------------------------------

func test_the_room_light_pulses_on_the_tick_in_a_fight_and_only_breathes_under_reduce_flashing() -> void:
	await _boot()
	var light := game.room_view.light
	assert_not_null(light, "THE BOOT SECTOR is lit")
	light.tick(0.0, game.room_view)
	assert_eq(light.beat, 0.0, "no clock: no beat")
	_slot(ID, 0)
	game.room().cleared = false
	CardFoes.spawn("beetle", game.player.global_position + Vector2(300, 0))
	await wait_physics_frames(2)
	RunState.game_time = _tick(50)
	light.tick(0.0, game.room_view)
	assert_almost_eq(light.beat, 1.0, 0.001, "the tick: a full pulse")
	var lit := light.ambient()
	RunState.game_time = _tick(50) + Tuning.card_clock_period * 0.6
	light.tick(0.0, game.room_view)
	assert_almost_eq(light.beat, 0.0, 0.001, "between ticks: none")
	assert_almost_eq(lit - light.ambient(), RoomLight.BEAT_AMB, 0.001, "the floor's ambient rose by the pulse")
	# The pulse has an edge (a jump on the tick); under reduce_flashing the breath has none, and is shallow.
	var p := Tuning.card_clock_period
	var jump := 0.0
	var step := 0.0
	var top := 0.0
	for i in 120:
		var a := float(i) / 60.0 / p
		var b := float(i + 1) / 60.0 / p
		jump = maxf(jump, absf(ClockFx.pulse(b, false) - ClockFx.pulse(a, false)))
		step = maxf(step, absf(ClockFx.pulse(b, true) - ClockFx.pulse(a, true)))
		top = maxf(top, ClockFx.pulse(a, true))
	assert_gt(jump, 0.5, "normal: a pulse on the tick")
	assert_lt(step, 0.06, "reduce_flashing: no frame-to-frame jump")
	assert_lte(top, ClockFx.CALM_K + 0.001, "reduce_flashing: a shallow breath")
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	RunState.game_time = _tick(51)
	light.tick(0.0, game.room_view)
	assert_almost_eq(light.beat, ClockFx.CALM_K, 0.001, "reduce_flashing: the breath's top on the tick")
	# Outside a fight: nothing.
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	await _kill_all()
	RunState.game_time = _tick(60)
	light.tick(0.0, game.room_view)
	assert_eq(light.beat, 0.0, "no fight: no pulse")


func test_the_aim_pointer_turns_violet_on_the_beat() -> void:
	var plain: Image = GamePointer.glyph_of(GamePointer.AIM, 0)["img"]
	var beat: Image = GamePointer.glyph_of(GamePointer.AIM, GamePointer.BEAT)["img"]
	assert_eq(plain.get_size(), beat.get_size(), "the same ticks")
	assert_ne(plain.get_data(), beat.get_data(), "in violet")
	var c := beat.get_pixel(beat.get_width() / 2, 2)
	assert_true(c.is_equal_approx(KitArt.c("violet", 4)), "a violet tick")
