extends GutTest
## M84 (PLAN 0.18, the friends playtest): the Bank's tiers at 0 / 25 / 50 / 150 and a 15-bit rant;
## the armory as a test range (the gun fires and swaps, no round is spent, the target dummy never
## dies, pays nothing, moves no meter); the difficulty (Normal a set of WorldRules multipliers, Easy
## the identity; a crowded room pays the bits Easy pays; the pick before a run; the save's sparse
## `settings.difficulty`, an old save reading as Easy; the telemetry field).
## The card run opens neither the save nor the log; both are redirected anyway.

const TEST_LOG := "user://m84_check/runs.jsonl"
const TEST_SAVE := "user://m84_check/save.json"

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.difficulty = Difficulty.EASY
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	CardGame.next_difficulty = -1


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	RunState.invincible = false
	RunState.clear_pauses()
	RunState.difficulty = Difficulty.EASY
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	CardGame.next_difficulty = -1
	SaveGame.go_inert()
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	for f: String in [TEST_SAVE, TEST_SAVE + ".tmp"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)


func _boot(seed_n := 7, room := "", level := Difficulty.EASY) -> void:
	CardGame.next_stage_no = maxi(1, CardGame.next_stage_no)   # M85: stage 1, the old first stage, unless a later one is asked (the run starts at the KEY STAGE, 0)
	CardGame.next_seed = seed_n
	CardGame.next_room = room
	CardGame.next_difficulty = level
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


## The first NORMAL room of the stage whose spawns hold at least `least` commons and no glitch (a
## glitch's minis pay as on Easy, so they would blur the bits count).
func _plain_room(least := 3) -> StageRoom:
	for r in game.stage.rooms:
		if r.kind != StageRoom.NORMAL or r.cleared or r.index == game.current:
			continue
		var ok := CardFoes.commons_in(r) >= least
		for s: Array in r.spawns:
			if String(s[0]) == "glitch":
				ok = false
		if ok:
			return r
	return null


# --- Bank ------------------------------------------------------------------------------------------

func test_bank_tiers_are_0_25_50_150_and_a_rant_costs_15() -> void:
	assert_eq([Tuning.card_bank_investor, Tuning.card_bank_ranter, Tuning.card_bank_crypto, Tuning.card_bank_rant_cost], [25, 50, 150, 15])
	await _boot()
	assert_true(game.card.slot_in("bank", 0, CardModule.OVERCLOCKED))
	var m := game.card.module("bank")
	for pair: Array in [[0, 0], [24, 0], [25, 1], [49, 1], [50, 2], [149, 2], [150, 3], [600, 3]]:
		m.set(&"balance", pair[0])
		assert_eq(int(m.call(&"tier")), pair[1], "%d banked bits" % pair[0])
	m.set(&"balance", 40)
	assert_eq(int(m.call(&"next_at")), 50, "the widget's bar runs to the Ranter's 50")
	assert_eq(int((m.call(&"widget_state") as Dictionary)["rant"]), 15)
	# Ranter: a hit costs 15 banked bits, not a heart.
	m.set(&"balance", 65)
	RunState.invincible = false
	RunState._grace_until = -1.0
	var h := Component.find(game.player, Health) as Health
	h._invuln_until = -1.0
	var hp := h.hp()
	h.take(DamageInfo.make(1.0, &"contact", &"enemy", game.player.global_position))
	assert_eq(h.hp(), hp, "the bank pays")
	assert_eq(int(m.get(&"balance")), 50)
	RunState.invincible = true


# --- the armory, a test range -----------------------------------------------------------------------

func test_the_armory_lets_you_shoot_and_swap_with_no_round_spent() -> void:
	await _boot(7, "terminal")
	assert_true(game.terminal.is_open)
	assert_false(game.player.shooting_locked, "the gun fires in the armory")
	var lo := game.loadout()
	lo.set_weapon(&"shotgun", 1)
	await wait_physics_frames(2)
	assert_eq(lo.slots.size(), 2)
	var was := lo.active
	game.player.get(&"input").set(&"_pending_step", 1)
	await wait_physics_frames(3)
	assert_ne(lo.active, was, "the weapon swap works in the armory")
	var w := lo.current()
	var rounds := w.mag_left
	for i in 4:
		w.ready_in = 0.0
		assert_true(lo.try_fire(Vector2.RIGHT), "shot %d" % i)
		await wait_physics_frames(2)
	assert_eq(w.mag_left, rounds, "no round is spent in the armory")
	assert_true(w.card_free)
	# Out of the armory, rounds are spent again.
	game.terminal.deployed.emit()
	await wait_physics_frames(3)
	assert_false(game.terminal.is_open)
	w = lo.current()
	assert_false(w.card_free)
	var full := w.mag_left
	w.ready_in = 0.0
	assert_true(lo.try_fire(Vector2.RIGHT))
	assert_eq(w.mag_left, full - 1, "a round is spent outside")


func test_the_dummy_takes_hits_never_dies_and_pays_nothing() -> void:
	await _boot(7, "terminal")
	assert_true(game.card.slot_in("bank", 0, CardModule.OVERCLOCKED))
	assert_true(game.card.slot_in("quick_draw", 1, CardModule.ONE))
	var bank := game.card.module("bank")
	bank.set(&"balance", 200)
	var qd := game.card.module("quick_draw")
	var lo := game.loadout()
	lo.set_weapon(&"shotgun", 1)
	await wait_physics_frames(2)
	var d := game.dummy
	assert_true(is_instance_valid(d), "the armory has its target dummy")
	assert_eq(d.get_parent(), game.world)
	assert_false(d.is_in_group(&"enemy"), "it is no enemy")
	assert_true(game.terminal.floor_world().has_point(d.global_position), "on the armory's floor")
	var bits := game.bits
	var kills := game.kills
	var bal := int(bank.get(&"balance"))
	var gems := [0]
	var count := func(e: Node) -> void:
		if e is Pickup:
			gems[0] += 1
	EventBus.entity_spawned.connect(count)
	var w := lo.current()
	for i in 12:
		game.player.global_position = d.global_position + Vector2(-180, -33)
		game.player.velocity = Vector2.ZERO
		w.ready_in = 0.0
		lo.try_fire(Vector2.RIGHT)
		await wait_physics_frames(4)
	EventBus.entity_spawned.disconnect(count)
	assert_gt(d.hits, 5, "the shots land on it")
	assert_gt(d.damage, 0.0)
	assert_true(is_instance_valid(d) and not d.is_queued_for_deletion(), "it never dies")
	assert_eq(game.bits, bits, "no bits")
	assert_eq(game.kills, kills, "no kills")
	assert_eq(gems[0], 0, "no drop of any kind")
	assert_eq(int(bank.get(&"balance")), bal, "the bank banks nothing")
	assert_eq(int(bank.get(&"mined")), 0, "crypto mines nothing off the dummy")
	assert_almost_eq(float(qd.call(&"ring")), 0.0, 0.0001, "the shots charge no Quick-draw ring")
	game.terminal.deployed.emit()
	await wait_physics_frames(2)
	assert_false(is_instance_valid(game.dummy), "the dummy goes with the armory")


func test_the_dummy_draws_no_rng() -> void:
	await _boot(7, "terminal")
	var states := [RunState.director_rng.state, RunState.gameplay_rng.state, RunState.loot_rng.state, RunState.pick_rng.state]
	var d := game.dummy
	for i in 20:
		d.struck(2.0)
	d._on_blast(d.global_position, 60.0)
	await wait_physics_frames(3)
	assert_eq([RunState.director_rng.state, RunState.gameplay_rng.state, RunState.loot_rng.state, RunState.pick_rng.state], states)
	assert_eq(d.hits, 21)
	assert_gt(TargetDummy.art(false).count(), 100, "it is drawn")


# --- difficulty ---------------------------------------------------------------------------------------

func test_easy_is_the_identity_and_normal_multiplies_the_rules() -> void:
	RunState.difficulty = Difficulty.EASY
	RunState.recompute()
	assert_eq(RunState.rules.to_dict(), RunState.base_rules.to_dict(), "Easy leaves every rule as it was")
	RunState.difficulty = Difficulty.NORMAL
	RunState.recompute()
	var r := RunState.rules
	assert_almost_eq(r.enemy_count_mult, Tuning.card_normal_enemies, 0.0001)
	assert_almost_eq(r.enemy_count_mult, 2.0, 0.0001, "x2 enemies by default (M85, owner 2026-12-06; M84 had x1.5)")
	assert_almost_eq(r.enemy_cooldown_mult, 0.8, 0.0001)
	assert_almost_eq(r.enemy_pause_mult, 0.8, 0.0001)
	assert_almost_eq(r.enemy_speed_mult, 1.1, 0.0001)
	assert_almost_eq(r.enemy_hp_mult, 1.0, 0.0001, "no HP change")
	RunState.reset(3)
	assert_almost_eq(RunState.rules.enemy_count_mult, 2.0, 0.0001, "a new run keeps the choice")


func test_crowd_is_deterministic_and_empty_on_easy() -> void:
	await _boot()
	var r := _plain_room(2)
	assert_not_null(r)
	assert_eq(CardFoes.crowd(r, 1.0), [], "Easy adds nobody")
	var a := CardFoes.crowd(r, 1.5)
	assert_eq(a.size(), CardFoes.extra_for(CardFoes.commons_in(r), 1.5))
	assert_eq(CardFoes.crowd(r, 1.5), a, "the same room, the same extras (no draw)")
	assert_eq(CardFoes.crowd(r, 2.0).size(), CardFoes.commons_in(r), "x2 doubles the commons")
	var taken := {}
	for s: Array in r.spawns + a:
		var c := Vector2i(int(s[1]), int(s[2]))
		assert_false(taken.has(c), "one enemy a tile")
		taken[c] = true
	for s: Array in a:
		assert_true(String(s[0]) in CardFoes.IDS, "extras are common enemies")
	assert_eq([CardFoes.extra_for(1, 1.5), CardFoes.extra_for(3, 1.5), CardFoes.extra_for(4, 1.5), CardFoes.extra_for(5, 2.0)], [1, 2, 2, 5])


func test_shared_bits_pay_a_room_what_easy_pays() -> void:
	await _boot()
	for mult: float in [1.5, 2.0]:
		for n in range(1, 9):
			var e := CardFoes.extra_for(n, mult)
			var share := CardFoes.share_of(n, e)
			game.bits_carry = 0.0
			for per_kill: int in [1, 2, 3]:
				var paid := 0
				for k in n + e:
					paid += game.shared_bits(per_kill, share)
				assert_eq(paid, n * per_kill, "%d commons x%.1f at %d a kill" % [n, mult, per_kill])
	assert_almost_eq(CardFoes.share_of(4, 0), 1.0, 0.0, "no extra: the full share")


## The same seed, the same room, Easy then Normal: Normal holds more enemies and drops as many bits.
func test_a_normal_room_holds_more_enemies_and_drops_the_same_bits() -> void:
	var counts := []
	var gems := []
	var index := -1
	for level: int in [Difficulty.EASY, Difficulty.NORMAL]:
		await _boot(11, "", level)
		var r: StageRoom = game.stage.rooms[index] if index >= 0 else _plain_room(3)
		assert_not_null(r)
		index = r.index
		var spawned := [0]
		var count := func(e: Node) -> void:
			if e is Pickup and StringName(e.get(&"pickup_kind")) == &"gem":
				spawned[0] += int(e.get(&"value"))
		game.enter_room(r.index, String(r.doors.keys()[0]))
		await wait_physics_frames(4)
		counts.append(_foes().size())
		if level == Difficulty.NORMAL:
			for f in _foes():
				assert_true(f.has_meta(CardFoes.SHARE), "each common carries its share")
		else:
			for f in _foes():
				assert_false(f.has_meta(CardFoes.SHARE), "Easy: no share, the old code path")
		EventBus.entity_spawned.connect(count)
		await _kill_all()
		await wait_physics_frames(3)
		EventBus.entity_spawned.disconnect(count)
		gems.append(spawned[0])
		game.free()
		game = null
		await wait_physics_frames(2)
	assert_eq(counts[1], counts[0] + CardFoes.extra_for(counts[0], Tuning.card_normal_enemies), "x2 commons on Normal (M85)")
	assert_eq(gems[1], gems[0], "the room drops the bits Easy drops")
	assert_gt(gems[0], 0)


func test_normal_enemies_strike_sooner_and_move_faster() -> void:
	await _boot(7, "", Difficulty.NORMAL)
	var spy := CardFoes.spawn("spy", game.player.global_position + Vector2(300, 0))
	var worm := CardFoes.spawn("worm", game.player.global_position + Vector2(-300, 0))
	await wait_physics_frames(3)
	var base := maxf(0.0, Tuning.shooter_fire_interval - Tuning.shooter_windup)
	assert_almost_eq(float((spy.get(&"shooter") as Shooter).cooldown), base * 0.8, 0.0001, "the spy's cooldown -20%")
	assert_almost_eq(float((worm.get(&"mover") as Mover).speed), Tuning.lancer_speed * 1.1, 0.01, "the worm walks 10% faster")
	game.free()
	game = null
	await wait_physics_frames(2)
	await _boot(7, "", Difficulty.EASY)
	spy = CardFoes.spawn("spy", game.player.global_position + Vector2(300, 0))
	await wait_physics_frames(3)
	assert_eq(float((spy.get(&"shooter") as Shooter).cooldown), base, "Easy: exactly as before")


func test_the_pick_opens_on_the_last_choice_and_sets_the_run() -> void:
	var pick := DifficultyPick.new()
	add_child_autofree(pick)
	var got := []
	pick.chosen.connect(func(l: int) -> void: got.append(l))
	assert_eq(pick.level, Difficulty.EASY, "Easy preselected")
	var right := InputEventKey.new()
	right.physical_keycode = KEY_RIGHT
	right.pressed = true
	assert_true(pick.handle(right))
	assert_eq(pick.level, Difficulty.NORMAL)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	assert_true(pick.handle(click, DifficultyPick.box_rect(0).get_center()))
	assert_eq(got, [Difficulty.EASY], "a click on EASY takes it")
	assert_false(pick.handle(right), "once taken it is done")
	assert_gt(DifficultyPick.art(1).count(), 1000, "drawn")
	# In the run: the pick pauses it, the choice goes into the rules.
	await _boot()
	game.open_difficulty()
	assert_true(get_tree().paused, "the run waits under the pick")
	assert_eq(game.pick.level, Difficulty.EASY)
	var two := InputEventKey.new()
	two.physical_keycode = KEY_2
	two.pressed = true
	game._unhandled_input(two)
	assert_false(is_instance_valid(game.pick) and not game.pick.is_queued_for_deletion())
	assert_false(get_tree().paused)
	assert_eq(RunState.difficulty, Difficulty.NORMAL)
	assert_almost_eq(RunState.rules.enemy_count_mult, Tuning.card_normal_enemies, 0.0001)
	assert_eq(int(SaveGame.setting("difficulty")), Difficulty.NORMAL, "kept as the last choice")
	game.open_difficulty()
	assert_eq(game.pick.level, Difficulty.NORMAL, "the next pick opens on it")


# --- save and telemetry -----------------------------------------------------------------------------

func test_the_choice_round_trips_in_the_save_and_an_old_save_is_easy() -> void:
	SaveGame.go_live(TEST_SAVE, true)
	assert_eq(Difficulty.saved(), Difficulty.EASY, "a new save: Easy")
	assert_false((SaveGame.state().settings as Dictionary).has("difficulty"), "sparse: a new save's block is unchanged")
	Difficulty.remember(Difficulty.NORMAL)
	assert_true(FileAccess.file_exists(TEST_SAVE), "written while the save is live")
	SaveGame.go_live(TEST_SAVE)
	assert_eq(SaveGame.last_load, SaveGame.LOADED)
	assert_eq(Difficulty.saved(), Difficulty.NORMAL, "read back")
	# An old save (written before M84): no key, Easy; a wrong value: Easy, never a quarantine.
	for settings: Dictionary in [{"reduce_flashing": false, "asked": true}, {"reduce_flashing": false, "asked": true, "difficulty": 7},
			{"reduce_flashing": false, "asked": true, "difficulty": "hard"}]:
		var old := SaveGame.new_state()
		old.settings = settings
		var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
		f.store_string(JSON.stringify(old))
		f.close()
		SaveGame.go_live(TEST_SAVE)
		assert_eq(SaveGame.last_load, SaveGame.LOADED, str(settings))
		assert_eq(Difficulty.saved(), Difficulty.EASY, str(settings))
	SaveGame.go_inert()


func test_telemetry_records_the_difficulty() -> void:
	RunState.difficulty = Difficulty.EASY
	assert_eq(String(Telemetry.build_record(&"test")["difficulty"]), "easy")
	RunState.difficulty = Difficulty.NORMAL
	assert_eq(String(Telemetry.build_record(&"test")["difficulty"]), "normal")
	assert_eq(Telemetry.SCHEMA, 3, "additive: the schema stays")
	assert_eq(Difficulty.from_name("Normal"), Difficulty.NORMAL)
	assert_eq(Difficulty.from_name("?"), Difficulty.EASY)
