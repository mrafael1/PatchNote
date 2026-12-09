extends GutTest
## M102 (owner 2026-12-09, FEEDBACK 2026-12-08 item 10): enemies are deadlier, so the dash matters.
## The rule these numbers must keep: walking alone does not dodge a shot, the dash does.


func test_every_enemy_shot_outruns_a_walking_player() -> void:
	for key: String in ["shooter_projectile_speed", "heap_packet_speed", "kernel_shard_speed"]:
		assert_gt(float(Tuning.get(key)), Tuning.player_speed * 1.1, key)


func test_a_dash_still_outruns_every_shot() -> void:
	var dash_speed := Tuning.dash_distance / Tuning.dash_time
	for key: String in ["shooter_projectile_speed", "heap_packet_speed", "kernel_shard_speed"]:
		assert_lt(float(Tuning.get(key)), dash_speed, key)


func test_the_dash_is_back_before_the_next_shot() -> void:
	assert_lt(Tuning.dash_cooldown + Tuning.dash_time, Tuning.shooter_fire_interval * Tuning.card_normal_cooldown, "one dash per shot, on Normal too")
	assert_lte(Tuning.player_hit_invuln, 0.5, "a hit buys little free time")


# --- M102.1: attacks to dash through (the Gungeon-style pass) ---------------------------------

const TEST_LOG := "user://m102_check/runs.jsonl"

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


func _boot(difficulty := Difficulty.EASY) -> void:
	CardGame.next_stage_no = 1
	CardGame.next_seed = 7
	CardGame.next_difficulty = difficulty
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate() as CardGame
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func _enemy_shots() -> int:
	var n := 0
	for p in get_tree().get_nodes_in_group(&"enemy_projectile"):
		if not p.is_queued_for_deletion():
			n += 1
	return n


func test_the_spy_waits_then_fires_a_fan() -> void:
	await _boot()
	var before := _enemy_shots()
	var spy := CardFoes.spawn("spy", game.player.global_position + Vector2(280, 0))
	await wait_physics_frames(int(Tuning.shooter_first_shot * 60.0) - 4)
	assert_eq(int(spy.get(&"windups")), 0, "no tell before the first-shot delay")
	assert_eq(_enemy_shots(), before, "and no bullet")
	for i in 240:
		await wait_physics_frames(1)
		if _enemy_shots() > before:
			break
	assert_eq(_enemy_shots() - before, Tuning.shooter_fan, "one tell, a fan of bullets")
	assert_gte(Tuning.shooter_windup, 0.4, "a tell long enough to read")


func test_the_beetle_tells_then_lunges_and_a_mini_never_does() -> void:
	await _boot()
	var beetle := CardFoes.spawn("beetle", game.player.global_position + Vector2(420, 0)) as EnemyWalker
	var jumped := false
	var told := false
	for i in 300:
		await wait_physics_frames(1)
		if not is_instance_valid(beetle):
			break
		told = told or beetle.jump == EnemyWalker.Jump.TELL
		if beetle.jump == EnemyWalker.Jump.TELL:
			assert_eq(beetle.card_tells().size(), 1, "the lane is stated while it tells")
		if beetle.jumps > 0:
			jumped = true
			break
	assert_true(told, "it tells first")
	assert_true(jumped, "then it lunges")
	var mini := RunState.spawn(Spawner.SCENES[&"chaser"], game.player.global_position + Vector2(-400, 0),
		{&"from_spawner": true, &"generation": 1}) as EnemyWalker
	assert_false(mini.call(&"_lunges"), "a split's mini only walks")
	var thread := HeapFoes.spawn("thread", game.player.global_position + Vector2(0, 200)) as EnemyWalker
	assert_false(thread.call(&"_lunges"), "the stage kinds keep their own attacks")


func test_the_hurt_elite_throws_a_second_ring() -> void:
	await _boot()
	assert_gte(Tuning.card_elite_ring, 16)
	var elite := RunState.spawn(load("res://card/elite.tscn") as PackedScene, game.player.global_position + Vector2(300, 0), {&"from_spawner": true})
	await wait_physics_frames(2)
	(elite.get(&"health") as Health).hp_ratio = 0.4
	var first := -1
	var gap := -1
	for i in 400:
		await wait_physics_frames(1)
		if first < 0 and int(elite.get(&"rings")) == 1:
			first = i
		if int(elite.get(&"rings")) >= 2:
			gap = i - first
			break
	assert_between(gap, 1, int(Tuning.card_elite_echo_s * 60.0) + 3, "a second ring right after the first, from one tell")


func test_normal_reaches_the_bomb_and_the_stage_kinds() -> void:
	await _boot(Difficulty.NORMAL)
	assert_almost_eq(HeapFoe.tell_s(1.0), Tuning.heap_tell * Tuning.card_normal_pause, 0.0001, "stage 2 tells")
	assert_almost_eq(KernelFoe.ktell(1.0), Tuning.kernel_tell * Tuning.card_normal_pause, 0.0001, "stage 3 tells")
	var bomb := CardFoes.spawn("bomb", game.player.global_position + Vector2(40, 0))
	for i in 30:
		await wait_physics_frames(1)
		if float(bomb.get(&"_fuse_left")) >= 0.0:
			break
	assert_almost_eq(float(bomb.get(&"_fuse_left")), Tuning.bomber_windup * Tuning.card_normal_pause, 0.05, "the bomb's fuse")


func test_the_glitch_takes_the_stage_hp() -> void:
	await _boot()
	var a := CardFoes.spawn("glitch", game.player.global_position + Vector2(300, 0), 1)
	var b := CardFoes.spawn("glitch", game.player.global_position + Vector2(-300, 0), 3)
	await wait_physics_frames(2)
	assert_almost_eq((b.get(&"health") as Health).max_hp(), (a.get(&"health") as Health).max_hp() * Tuning.card_s3_hp * CardFoes.common_hp(3) / CardFoes.common_hp(1), 0.001)


# --- M102.2: the first two bosses ---------------------------------------------------------------

func test_the_boss_hurts_where_its_legs_and_claws_are_drawn() -> void:
	await _boot()
	RunState.invincible = false
	var boss := CardFoes.spawn("boss", game.player.global_position + Vector2(400, 0), 1)
	await wait_physics_frames(2)
	var hp := Component.find(game.player, Health) as Health
	var before := hp.hp()
	boss.call(&"_touch", game.player, Vector2.LEFT)
	assert_eq(hp.hp(), before, "far away: nothing")
	game.player.global_position = (boss as Node2D).global_position + Vector2(-85, 0)   # beside the body, on a leg
	boss.call(&"_touch", game.player, Vector2.LEFT)
	assert_lt(hp.hp(), before, "the legs hurt (the old box stopped at 68 px)")


func test_the_boss_throws_a_ring_where_its_rush_ends() -> void:
	await _boot()
	var boss := CardFoes.spawn("boss", game.player.global_position + Vector2(300, 0), 1)
	var seen := 0
	for i in 900:
		await wait_physics_frames(1)
		if (boss.get(&"attacks_done") as Array).has(&"charge"):
			seen = _enemy_shots()
			break
	assert_gte(seen, Tuning.card_boss_charge_burst, "bullets in the air the frame the rush ends")


# --- M102.3: the dash, back at 0.8 s, longer and shown --------------------------------------------

func test_the_dash_leaves_afterimages_and_stays_bright() -> void:
	assert_eq(Tuning.dash_cooldown, 0.8, "owner 2026-12-09: the sweet spot")
	assert_almost_eq(Tuning.dash_time, 0.2, 0.0001)
	await _boot()
	var kit := game.player.get_node(^"Kit") as KitActor
	assert_eq((kit.get(&"_trail") as Array).size(), 0)
	(game.player.get(&"dasher") as Dasher).use(Vector2.RIGHT, Vector2.RIGHT)
	var most := 0
	var dimmed := false
	for i in 12:
		await wait_physics_frames(1)
		await get_tree().process_frame
		most = maxi(most, (kit.get(&"_trail") as Array).size())
		if (game.player.get(&"mover") as Mover).is_dashing() and game.player.modulate.a < 1.0:
			dimmed = true
	assert_gte(most, 2, "afterimages behind the dash")
	assert_false(dimmed, "the player is not dimmed while it dashes")
