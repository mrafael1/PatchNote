extends GutTest
## M120.2 (owner 2026-12-13: "debug room should be a real simulation ... open a room with the bug
## not moving"): the hub's DEBUG ROOM boots the training ground (CardTraining): one real room, the
## six stage-1 commons as the run spawns them, held still (no walk, no attack, no wake on a hit),
## each back on its spot after a kill; the player cannot lose HP; no run line is written.
## Every test here fails without M120.2 (no CardTraining, no next_training, no TRAINING_META).
## The card run opens neither the save nor the telemetry log; the logs are redirected anyway.

const TEST_LOG := "user://m120_2_check/runs.jsonl"
const TEST_CARD_LOG := "user://m120_2_check/card_runs.jsonl"

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	Telemetry.card_log_path = TEST_CARD_LOG
	SaveGame.go_inert()
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	CardGame.next_training = false


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	CardGame.next_training = false
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	SaveGame.go_inert()
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	Telemetry.card_log_path = Telemetry.CARD_PATH


## CardModules.warm() loads on threads at a boot; let it finish before the process quits.
func after_all() -> void:
	for id: String in CardModules.DEFS:
		var path := String(CardModules.DEFS[id]["script"])
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			ResourceLoader.load_threaded_get(path)


func _boot() -> void:
	CardGame.next_seed = 7
	CardGame.next_training = true
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)


func _foes() -> Array[Node]:
	var out: Array[Node] = []
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not e.is_queued_for_deletion():
			out.append(e)
	return out


func test_the_hub_boots_the_training_ground() -> void:
	await _boot()
	game.open_hub(false, true)
	game._on_hub(CardHub.DEBUG)
	assert_true(CardGame.next_training, "the next boot is the training ground")
	assert_null(game.hub)


func test_one_real_room_with_the_six_commons_standing_still() -> void:
	await _boot()
	assert_not_null(game.training)
	assert_eq(game.stage.rooms.size(), 1, "one room")
	assert_null(game.title, "no title over it")
	var foes := _foes()
	assert_eq(foes.size(), CardTraining.FOES.size(), "the six stage-1 commons")
	var at := {}
	for e in foes:
		assert_true(e.has_meta(EnemyCommon.TRAINING_META))
		assert_true(e.has_node(^"Kit"), "dressed as in the run")
		at[e] = (e as Node2D).global_position
	# The player stands right beside a beetle: nothing walks, nothing hits.
	var hp := (Component.find(game.player, Health) as Health).hp()
	game.player.global_position = (foes[0] as Node2D).global_position + Vector2(30, 0)
	await wait_seconds(2.0)
	for e in foes:
		assert_lt((e as Node2D).global_position.distance_to(at[e]), 2.0, "%s stands still" % e.name)
	assert_eq((Component.find(game.player, Health) as Health).hp(), hp, "no hit")
	assert_eq(get_tree().get_nodes_in_group(&"enemy_projectile").size(), 0, "no shot fired")


func test_a_hit_does_not_wake_it_and_a_kill_comes_back() -> void:
	await _boot()
	var foe := game.training.slots[0].foe as Node2D
	var h := Component.find(foe, Health) as Health
	h.take(DamageInfo.make(0.5, &"projectile", &"player", foe.global_position))
	assert_true(EnemyCommon.asleep(foe), "a shot does not wake a target")
	assert_null(EnemyCommon.find_target(foe))
	h.kill(DamageInfo.make(999.0, &"projectile", &"player", foe.global_position))
	await wait_seconds(CardTraining.RESPAWN + 0.5)
	var back := game.training.slots[0].foe as Node2D
	assert_true(is_instance_valid(back) and back != foe, "a new one")
	assert_eq(back.global_position, game.training.slots[0].at, "on its spot")
	assert_true(back.has_meta(EnemyCommon.TRAINING_META))


func test_the_player_cannot_lose_hp_and_nothing_is_logged() -> void:
	await _boot()
	var ph := Component.find(game.player, Health) as Health
	var hp := ph.hp()
	ph.take(DamageInfo.make(5.0, &"contact", &"enemy", game.player.global_position))
	assert_eq(ph.hp(), hp, "the hp floor holds")
	assert_false(FileAccess.file_exists(TEST_CARD_LOG), "no run line")
	assert_true(game._logged, "no quit line either")
