extends GutTest
## M103 (owner playtest 2026-12-09, FEEDBACK.md): the jammer boots as the room starts and reaches
## from across the room (it no longer has to come close); common enemies are tougher (x1.3) and
## tougher again by stage; Quick-draw's numbers are in test_m75.
## Both tests fail on a81a502: the jammer only charged within 5 tiles and started roaming; a
## stage-2 beetle had HP x1.25 only.

const TEST_LOG := "user://m103_check/runs.jsonl"

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


func after_each() -> void:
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


func _boot(seed_n: int, stage_n: int) -> void:
	CardGame.next_seed = seed_n
	CardGame.next_stage_no = stage_n
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func _clear() -> void:
	for round_n in 3:
		for e in get_tree().get_nodes_in_group(&"enemy"):
			var h := Component.find(e, Health) as Health
			if h != null and not h.dead and not e.is_queued_for_deletion():
				h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))
		await wait_physics_frames(3)


func test_jammer_boots_then_reaches_from_across_the_room() -> void:
	await _boot(7, 3)
	await _clear()
	assert_true(game.card.slot_in("gold", 1))
	var mid := StageRoom.floor_rect().get_center()
	game.player.global_position = mid + Vector2(0, -6.0 * Tuning.TILE)   # far past the old 5-tile range
	var jam := KernelFoes.spawn("jammer", mid + Vector2(0, 3.0 * Tuning.TILE))
	await wait_physics_frames(2)
	assert_eq(int(jam.get(&"jam")), 4, "it starts booting")
	assert_eq((jam.call(&"heap_marks") as Array)[0]["kind"], "boot", "the boot is shown")
	assert_eq(int(jam.get(&"charges")), 0, "no beam while it boots")
	for i in int((Tuning.kernel_jammer_boot + 3.0) * 60.0):
		await wait_physics_frames(1)
		if game.card.is_offline(1):
			break
	assert_gte(int(jam.get(&"charges")), 1, "booted, it reaches for the module from afar")
	assert_true(game.card.is_offline(1), "and takes it offline")


func test_common_enemies_tougher_by_stage() -> void:
	assert_almost_eq(CardFoes.common_hp(0), 1.3, 0.0001, "every common x1.3")
	assert_almost_eq(CardFoes.common_hp(3), 1.3 * 1.5, 0.0001, "the KERNEL's ramp (M120: 1.6 to 1.45; M155: 1.5)")
	await _boot(7, 3)
	await _clear()
	var mid := StageRoom.floor_rect().get_center()
	var beetle := CardFoes.spawn("beetle", mid, 2)
	assert_almost_eq(float(beetle.get(&"hp_mult")), Tuning.card_s2_hp * CardFoes.common_hp(2) * Tuning.card_beetle_hp, 0.0001,   # M120: the Ladybug's cut
		"a stage-1 kind in the HEAP: its kind's HP times the stage ramp")
	var pointer := CardFoes.spawn("pointer", mid + Vector2(80, 0), 2)
	assert_almost_eq(float(pointer.get(&"hp_mult")), CardFoes.common_hp(2), 0.0001, "a HEAP kind takes the ramp too")


## M103.1: the trojan keeps its own HP (no ramp); a walker in sight of a player it cannot catch
## keeps chasing (no wander). Both fail on M103.
func test_trojan_takes_no_ramp() -> void:
	await _boot(7, 3)
	await _clear()
	var mid := StageRoom.floor_rect().get_center()
	var t := CardFoes.spawn("trojan", mid, 3)
	assert_almost_eq(float(t.get(&"hp_mult")), Tuning.card_s3_hp, 0.0001, "its stage's kind HP only")


func test_a_walker_in_sight_never_wanders_off() -> void:
	await _boot(7, 3)
	await _clear()
	var mid := StageRoom.floor_rect().get_center()
	game.player.global_position = mid + Vector2(-4.0 * Tuning.TILE, 0)
	var b := CardFoes.spawn("trojan", mid + Vector2(4.0 * Tuning.TILE, 0), 3)
	await wait_physics_frames(2)
	# No progress for twice the stuck time (the same distance each tick), the player in plain sight.
	var to_player: Vector2 = game.player.global_position - (b as Node2D).global_position
	for i in 40:
		b.call(&"_track_progress", to_player.length(), Tuning.stuck_time / 20.0, to_player)
	assert_lte(float(b.get(&"_wander_left")), 0.0, "never wanders off while it sees the player")
	# Behind a wall it still may (the stuck detector kept for real blocks).
	for i in 40:
		b.call(&"_track_progress", to_player.length(), Tuning.stuck_time / 20.0)
		if float(b.get(&"_wander_left")) > 0.0:
			break
	assert_gt(float(b.get(&"_wander_left")), 0.0, "with no sight given, the old detector still runs")
