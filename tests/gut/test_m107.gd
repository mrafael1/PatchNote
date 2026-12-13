extends GutTest
## M107 (owner 2026-12-09: "shooters should stay away and shoot"; "hold position is the most
## important one"; run only for the spy and the pointer): a ranged enemy that sees the player in
## range holds its ground (it walked in to 8 tiles before); the spy and the pointer run from a
## player inside 5 tiles. All fail on M106.

const TEST_LOG := "user://m107_check/runs.jsonl"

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


func _clear() -> void:
	for e in _foes():
		e.queue_free()
	await wait_physics_frames(2)


## The player and a foe of `id` `gap` tiles apart on the room's top row (open floor; asserted).
func _pair(id: String, gap: float) -> Node2D:
	var f := StageRoom.floor_rect()
	var at := f.position + Vector2(2.0, 1.5) * Tuning.TILE
	game.player.global_position = at
	var foe: Node2D = (HeapFoes.spawn(id, at + Vector2(gap * Tuning.TILE, 0)) if id == "pointer"
			else CardFoes.spawn(id, at + Vector2(gap * Tuning.TILE, 0), 2)) as Node2D   # M120: a spy runs from stage_no 2 on
	await wait_physics_frames(2)
	assert_false(EnemyCommon.ray_hits_world(foe, foe.global_position, at), "open floor between them")
	return foe


func test_a_spy_in_sight_and_range_holds_its_ground() -> void:
	await _boot()
	await _clear()
	var spy := await _pair("spy", 11.0)
	var d0 := spy.global_position.distance_to(game.player.global_position)
	assert_eq(EnemyCommon.keep(spy, game.player.global_position - spy.global_position, Tuning.shooter_near, Tuning.shooter_range), EnemyCommon.Keep.HOLD)
	await wait_physics_frames(90)
	var d1 := spy.global_position.distance_to(game.player.global_position)
	assert_gt(d1, d0 - Tuning.TILE, "it did not walk in (%.0f -> %.0f)" % [d0, d1])


func test_out_of_range_it_comes_in() -> void:
	await _boot()
	await _clear()
	var spy := await _pair("spy", 6.0)
	assert_eq(EnemyCommon.keep(spy, Vector2(Tuning.shooter_range + Tuning.TILE, 0), Tuning.shooter_near, Tuning.shooter_range), EnemyCommon.Keep.APPROACH)


func test_the_spy_runs_when_closed_in_on() -> void:
	await _boot()
	await _clear()
	var spy := await _pair("spy", 3.0)
	var d0 := spy.global_position.distance_to(game.player.global_position)
	await wait_physics_frames(int(Tuning.card_run_time * 60.0))
	assert_eq(int(spy.get(&"runs")), 1, "one run")
	var d1 := spy.global_position.distance_to(game.player.global_position)
	assert_gt(d1 - d0, Tuning.shooter_speed * Tuning.card_run_time * 1.3, "faster than its walk (%.0f -> %.0f)" % [d0, d1])
	await wait_physics_frames(10)
	assert_eq(int(spy.get(&"runs")), 1, "then not again at once")


func test_the_pointer_holds_and_runs() -> void:
	await _boot()
	await _clear()
	var p := await _pair("pointer", 3.0)
	await wait_physics_frames(10)
	assert_eq(int(p.get(&"runs")), 1, "it runs when closed in on")
	await _clear()
	p = await _pair("pointer", 11.0)
	var d0 := p.global_position.distance_to(game.player.global_position)
	await wait_physics_frames(90)
	assert_gt(p.global_position.distance_to(game.player.global_position), d0 - Tuning.TILE, "it holds in range")
