extends GutTest
## M120 (the owner's balance pass, 2026-12-13): combat snappy, not spongy, and fair.
##   1. A flatter common-enemy HP ramp (Tuning.card_stage_hp grows 0.15 a stage, was 0.2); the
##      Ladybug (the beetle) has 30% less base HP, the Troy Horse (the trojan) 25% less.
##   2. Ranged enemies (the spy) never run from the player in shown STAGE 1-2 (stage_no 0-1), still
##      do from stage_no 2 on; every ranged common's cooldown is x Tuning.card_ranged_cd_mult.
##   3. Shown STAGE 1-2's epic (the virus elite) spawns at its room's centre and stays there (a
##      leash back after a push); from stage_no 2 on the epic is free as before.
##   4. Gravity (the GRAVITY BUG, the WELL) moves the player only: no walker drifts, no shot bends.
## Every test fails on the M117.6 commit (563f67e).

const TEST_LOG := "user://m120_check/runs.jsonl"
## M117.6's ramp, for the "lower than before" check.
const OLD_STAGE_HP: Array[float] = [1.0, 1.2, 1.4, 1.6, 1.8, 2.0, 2.2]

var game: CardGame
var _saved := {}


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


func after_each() -> void:
	for k: String in _saved:
		Tuning.set(k, _saved[k])
	_saved.clear()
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


func _tune(key: String, value: Variant) -> void:
	if not _saved.has(key):
		_saved[key] = Tuning.get(key)
	Tuning.set(key, value)


func _boot(stage_n := 1, seed_n := 7, room := "") -> void:
	CardGame.next_seed = seed_n
	CardGame.next_stage_no = stage_n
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


func _clear() -> void:
	for e in _foes():
		e.queue_free()
	await wait_physics_frames(2)


func _max_hp(e: Node) -> float:
	return (Component.find(e, Health) as Health).max_hp()


# --- 1. HP ---------------------------------------------------------------------------------------

func test_the_stage_ramp_grows_a_quarter_slower() -> void:
	var ramp: Array[float] = Tuning.card_stage_hp
	assert_eq(ramp.size(), OLD_STAGE_HP.size(), "one value per stage, shown STAGE 1-7")
	for i in ramp.size():
		if i < 3:   # M155 (owner 2026-12-18, v56b) raised shown STAGE 4-7 to 1.5, 1.7, 2.05, 2.3
			assert_almost_eq(ramp[i], 1.0 + 0.15 * i, 0.0001, "shown STAGE %d: x%.2f" % [i + 1, 1.0 + 0.15 * i])
		if i > 0 and i < 3:
			assert_lt(ramp[i], OLD_STAGE_HP[i], "shown STAGE %d is lower than before" % (i + 1))
			assert_almost_eq(ramp[i] - 1.0, (OLD_STAGE_HP[i] - 1.0) * 0.75, 0.0001, "the growth is cut by 25%")
		assert_almost_eq(CardFoes.common_hp(i), Tuning.card_hp_all * ramp[i], 0.0001)
	assert_eq(ramp.slice(3), [1.5, 1.7, 2.05, 2.3] as Array[float], "M155: the late stages")


func test_the_ladybug_and_the_troy_horse_have_less_base_hp() -> void:
	await _boot(1)
	await _clear()
	var mid := StageRoom.middle()
	game.player.global_position = mid + Vector2(-500, 0)
	assert_almost_eq(Tuning.card_beetle_hp, 0.7, 0.0001, "the Ladybug: -30%")
	assert_almost_eq(Tuning.tank_hp, 9.0, 0.0001, "the Troy Horse: 12 -> 9 (-25%)")
	var beetle := CardFoes.spawn("beetle", mid, 1)
	var worm := CardFoes.spawn("worm", mid + Vector2(0, 120), 1)
	var trojan := CardFoes.spawn("trojan", mid + Vector2(0, -120), 1)
	await wait_physics_frames(2)
	assert_almost_eq(_max_hp(beetle), Tuning.chaser_hp * CardFoes.common_hp(1) * 0.7, 0.001, "a BOARD beetle: 3 x 1.3 x 1.15 x 0.7")
	assert_almost_eq(_max_hp(worm), Tuning.lancer_hp * CardFoes.common_hp(1), 0.001, "the other kinds take no cut")
	assert_almost_eq(_max_hp(trojan), 9.0, 0.001, "a BOARD trojan: 9 HP (no stage ramp, as M103.1)")
	var b2 := CardFoes.spawn("beetle", mid + Vector2(120, 0), 2)
	await wait_physics_frames(2)
	assert_almost_eq(_max_hp(b2), Tuning.chaser_hp * Tuning.card_s2_hp * CardFoes.common_hp(2) * 0.7, 0.001, "in THE HEAP too")


# --- 2. ranged enemies ---------------------------------------------------------------------------

## The player and a spy `gap` tiles apart on the room's top row, the spy of stage `stage_n`.
func _spy(stage_n: int, gap: float) -> Node2D:
	var f := StageRoom.floor_rect()
	var at := f.position + Vector2(2.0, 1.5) * Tuning.TILE
	game.player.global_position = at
	var spy := CardFoes.spawn("spy", at + Vector2(gap * Tuning.TILE, 0), stage_n) as Node2D
	await wait_physics_frames(2)
	return spy


func test_a_spy_never_runs_in_shown_stage_1_and_2() -> void:
	await _boot(1)
	for stage_n in [0, 1]:
		await _clear()
		var spy := await _spy(stage_n, 3.0)
		assert_false(bool(spy.get(&"can_run")), "stage_no %d: no evasive run" % stage_n)
		for i in 4:
			game.player.global_position = spy.global_position + Vector2(-2.5 * Tuning.TILE, 0)
			await wait_physics_frames(30)
		assert_eq(int(spy.get(&"runs")), 0, "stage_no %d: closed in on for 2 s, it never ran" % stage_n)


func test_a_spy_still_runs_from_stage_3_on() -> void:
	await _boot(1)
	for stage_n in [2, 3, 6]:
		await _clear()
		var spy := await _spy(stage_n, 3.0)
		assert_true(bool(spy.get(&"can_run")), "stage_no %d can run" % stage_n)
		await wait_physics_frames(int(Tuning.card_run_time * 60.0))
		assert_eq(int(spy.get(&"runs")), 1, "stage_no %d: it runs when closed in on" % stage_n)
	assert_false(CardFoes.ranged_runs(1))
	assert_true(CardFoes.ranged_runs(2))


func test_ranged_cooldowns_are_a_quarter_longer() -> void:
	assert_almost_eq(Tuning.card_ranged_cd_mult, 1.25, 0.0001)
	assert_almost_eq(CardFoes.ranged_cd(), 1.25, 0.0001)
	await _boot(1)
	await _clear()
	var spy := await _spy(1, 11.0)
	var gun := Component.find(spy, Shooter) as Shooter
	if gun == null:
		gun = spy.get(&"shooter") as Shooter
	assert_almost_eq(gun.cooldown, (Tuning.shooter_fire_interval - Tuning.shooter_windup) * RunState.rules.enemy_cooldown_mult * 1.25, 0.0001,
		"the spy's cooldown x1.25; its tell (shooter_windup) is as it was")
	# The pointer: its next mark is card_ranged_cd_mult later than before.
	var pointer := HeapFoes.spawn("pointer", StageRoom.middle() + Vector2(200, 0)) as Node2D
	await wait_physics_frames(2)
	pointer.set(&"_next", 0.0)
	await wait_physics_frames(2)
	var nxt := float(pointer.get(&"_next"))
	assert_gt(nxt, Tuning.heap_pointer_every * RunState.rules.enemy_cooldown_mult * 1.25 - 0.1, "the pointer waits x1.25 (%.2f)" % nxt)


# --- 3. the epic ---------------------------------------------------------------------------------

func _elite() -> Node2D:
	for e in _foes():
		if e.get(&"card_elite") == true:
			return e as Node2D
	return null


func test_the_boards_epic_spawns_at_its_rooms_centre() -> void:
	await _boot(1, 7, StageRoom.ELITE)
	await wait_physics_frames(2)
	var e := _elite()
	assert_not_null(e, "the elite room's epic")
	assert_almost_eq(e.global_position, StageRoom.middle(), Vector2(6, 6), "at the room's centre")
	assert_eq(e.get(&"anchor_at"), StageRoom.middle(), "anchored there")


func test_the_key_stages_epics_spawn_at_their_rooms_centre() -> void:
	await _boot(0)
	var seen := 0
	for r: StageRoom in game.stage.rooms:
		if r.kind != StageRoom.ELITE:
			continue
		game.enter_room(r.index, String(r.doors.keys()[0]))
		await wait_physics_frames(3)
		var e := _elite()
		assert_not_null(e)
		assert_almost_eq(e.global_position, StageRoom.middle(), Vector2(6, 6), "room %d's epic at the centre" % r.index)
		assert_eq(e.get(&"anchor_at"), StageRoom.middle())
		seen += 1
	assert_eq(seen, 2, "both epic rooms")


## The player kites the epic around the room for `secs` seconds; returns its furthest distance
## from `from`.
func _kite(e: Node2D, from: Vector2, secs: float) -> float:
	var far := 0.0
	var spots: Array[Vector2] = [Vector2(-7, -3), Vector2(7, -3), Vector2(7, 4), Vector2(-7, 4)]
	var frames := int(secs * 60.0)
	for i in frames:
		if i % 60 == 0:
			game.player.global_position = from + spots[(i / 60) % spots.size()] * Tuning.TILE
		await wait_physics_frames(1)
		if not is_instance_valid(e):
			break
		far = maxf(far, e.global_position.distance_to(from))
	return far


func test_an_anchored_epic_stays_by_the_centre_while_kited() -> void:
	await _boot(1)
	await _clear()
	var mid := StageRoom.middle()
	for stage_n in [0, 1]:
		assert_true(CardFoes.epic_anchored(stage_n))
		var e := CardFoes.spawn(StageRoom.ELITE, mid, stage_n) as Node2D
		await wait_physics_frames(2)
		var far := await _kite(e, mid, 4.0)
		assert_lte(far, Tuning.card_epic_leash + 6.0, "stage_no %d: kited 4 s, it kept within the leash (%.0f px)" % [stage_n, far])
		assert_gt(int(e.get(&"rings")), 0, "it still throws its rings")
		# Pushed off (a knockback, the hook), it walks back.
		e.global_position = mid + Vector2(3.0 * Tuning.TILE, 0)
		await wait_physics_frames(90)
		assert_lte(e.global_position.distance_to(mid), Tuning.card_epic_leash + 6.0, "stage_no %d: back on its spot" % stage_n)
		e.queue_free()
		await wait_physics_frames(2)


func test_from_stage_3_on_the_epic_is_free() -> void:
	for stage_n in [2, 3, 4, 5, 6]:
		assert_false(CardFoes.epic_anchored(stage_n), "stage_no %d is not anchored" % stage_n)
	await _boot(1)
	await _clear()
	var mid := StageRoom.middle()
	var w := CardFoes.spawn(StageRoom.ELITE, mid, 2) as Node2D   # THE HEAP's warden
	await wait_physics_frames(2)
	assert_null(w.get(&"anchor_at"), "THE HEAP's epic carries no anchor")
	w.queue_free()
	# The virus elite with no anchor (as before M120) walks off its spot after the player.
	var free_e := RunState.spawn(CardFoes.ELITE_SCENE, mid, {&"from_spawner": true}) as Node2D
	await wait_physics_frames(2)
	assert_eq(free_e.get(&"anchor_at"), Vector2.INF)
	var far := await _kite(free_e, mid, 4.0)
	assert_gt(far, 2.0 * Tuning.TILE, "unanchored, it walks after the player (%.0f px)" % far)


# --- 4. gravity ----------------------------------------------------------------------------------

func test_the_gravity_bug_moves_the_player_only() -> void:
	_tune("kernel_grav_lead", 0.05)
	_tune("kernel_grav_bar", 0.05)
	_tune("kernel_grav_pull_s", 5.0)
	await _boot(3)
	await _clear()
	var mid := StageRoom.middle()
	game.player.global_position = mid
	var bug := game.start_gravity(3)
	var beetle := CardFoes.spawn("beetle", mid + Vector2(-300, 150), 3)
	await wait_seconds(0.25)
	assert_true(bug.pulling())
	var pm := Component.find(game.player, Mover) as Mover
	assert_almost_eq(pm.drift_used, Vector2.UP * pm.speed * Tuning.kernel_grav_player, Vector2(0.5, 0.5), "the player drifts")
	var bm := Component.find(beetle, Mover) as Mover
	assert_eq(bm.drift_used, Vector2.ZERO, "an enemy does not")
	var shot := CardFoes.shoot(mid + Vector2(0, 150), Vector2.RIGHT, 200.0)
	var mine := RunState.spawn(Shooter.PROJECTILE, mid + Vector2(0, -150), {&"kind": &"player_projectile", &"faction": &"player",
		&"velocity": Vector2.LEFT * 300.0, &"damage": 1.0})
	await wait_physics_frames(10)
	assert_eq(shot.get(&"velocity"), Vector2.RIGHT * 200.0, "an enemy shot flies straight")
	assert_eq(mine.get(&"velocity"), Vector2.LEFT * 300.0, "a player shot flies straight")


func test_the_well_pulls_the_player_and_bends_no_shot() -> void:
	await _boot(3)
	await _clear()
	var mid := StageRoom.middle()
	game.player.global_position = mid + Vector2(200, 0)
	var well := KernelFoes.spawn("gwell", mid)
	await wait_physics_frames(2)
	well.set(&"_left", 0.0)
	for i in 90:
		await wait_physics_frames(1)
		if bool(well.call(&"pulling")):
			break
	assert_true(bool(well.call(&"pulling")))
	var shot := CardFoes.shoot((well as Node2D).global_position + Vector2(-150, -120), Vector2.RIGHT, 200.0)
	var mine := RunState.spawn(Shooter.PROJECTILE, (well as Node2D).global_position + Vector2(-150, 120), {&"kind": &"player_projectile",
		&"faction": &"player", &"velocity": Vector2.RIGHT * 200.0, &"damage": 1.0})
	await wait_physics_frames(6)
	var pm := Component.find(game.player, Mover) as Mover
	assert_lt(pm.drift_used.x, -1.0, "the player is drawn toward it")
	assert_eq(shot.get(&"velocity"), Vector2.RIGHT * 200.0, "an enemy shot is not bent")
	assert_eq(mine.get(&"velocity"), Vector2.RIGHT * 200.0, "a player shot is not bent")
	assert_eq(int(well.get(&"bent")), 0)
