extends GutTest
## M105 (owner 2026-12-09: "enemies can spawn really close to you; they should be going about their
## business, as in Enter the Gungeon, and aggro after 0.3-0.5 s"): a room's enemies sleep for
## Tuning.card_aggro_delay after the player comes in (no target: they sway in place, no attack) or
## until hurt; a spawn tile within Tuning.card_spawn_gap tiles of the player moves to its mirror.
## All fail on M104 (no sleep, no gap).

const TEST_LOG := "user://m105_check/runs.jsonl"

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


func _boot() -> void:
	CardGame.next_stage_no = 1
	CardGame.next_seed = 7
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


## Walks into the first fight room next to the start.
func _enter_fight() -> void:
	for side: String in game.room().doors:
		var to := int(game.room().doors[side])
		if not game.stage.rooms[to].spawns.is_empty() and game.stage.rooms[to].kind == StageRoom.NORMAL:
			game.enter_room(to, Stage.OPPOSITE[side])
			await wait_physics_frames(1)
			return
	fail_test("no fight room next to the start")


func test_a_rooms_enemies_sleep_then_aggro() -> void:
	await _boot()
	await _enter_fight()
	var foes := _foes()
	assert_gt(foes.size(), 0)
	for e in foes:
		assert_true(EnemyCommon.asleep(e), "asleep as the player comes in")
		assert_null(EnemyCommon.find_target(e), "no target yet")
	await wait_physics_frames(int(Tuning.card_aggro_delay * 60.0) + 4)
	for e in _foes():
		assert_false(EnemyCommon.asleep(e), "awake after the delay")
		assert_not_null(EnemyCommon.find_target(e))


func test_a_hurt_enemy_wakes_at_once() -> void:
	await _boot()
	await _enter_fight()
	var e: Node = _foes()[0]
	assert_true(EnemyCommon.asleep(e))
	(Component.find(e, Health) as Health).take(DamageInfo.make(0.01, &"projectile", &"player", (e as Node2D).global_position))
	assert_false(EnemyCommon.asleep(e), "shot: awake")


func test_no_enemy_spawns_near_the_player() -> void:
	await _boot()
	await _enter_fight()
	var p: Vector2 = game.player.global_position
	var r := game.room()
	var gap := Tuning.card_spawn_gap * Tuning.TILE
	var moved := 0
	for s: Array in r.spawns:
		var at := StageRoom.tile_center(s[1], s[2])
		var got := game._spawn_point(r, s[1], s[2])
		if at.distance_to(p) < gap and got != at:
			moved += 1
			assert_gt(got.distance_to(p), at.distance_to(p), "moved farther away")
	# A spawn right by the player always moves when its mirror is open floor.
	var c := Vector2i(StageRoom.cols / 2, 4)
	game.player.global_position = StageRoom.tile_center(c.x, c.y - 1)
	var near := game._spawn_point(r, c.x, c.y)
	assert_gt(near.distance_to(game.player.global_position), gap * 0.9, "a tile next to the player moves across the room")
