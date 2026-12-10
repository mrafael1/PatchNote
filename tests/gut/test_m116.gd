extends GutTest
## M116 (owner 2026-12-10, the polish pass): the room swap is a raster wipe (RoomWipe), not a black
## fade; the KEY STAGE's armory is walked into through an airlock that shuts behind the player; the
## armory's exit is a teleporter booth with a pad (unpowered at first and while a chip lies on the
## floor); standing in the booth the player is scanned away for WARP_TICKS before the stage swaps,
## and none of it draws on a stream. The card run opens neither the save nor the telemetry log.

const TEST_LOG := "user://m116_check/runs.jsonl"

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
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	Telemetry.log_path = Telemetry.DEFAULT_PATH


func _boot(stage_no: int, room := "") -> void:
	CardGame.next_stage_no = stage_no
	CardGame.next_seed = 7
	CardGame.next_room = room
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func test_the_wipe_covers_then_clears_in_the_stage_colour() -> void:
	var w := RoomWipe.new()
	w.size = Vector2(320, 200)
	add_child_autofree(w)
	assert_eq(w.left(), 0.0, "nothing covers the room at rest")
	w.cover(0.4, "boot")
	assert_true(w.plain, "a room door fades")
	w.cover(0.4, "boot", true)
	assert_false(w.plain, "a teleport's arrival is the raster wipe")
	assert_eq(w.left(), 1.0)
	assert_eq(w.ramp, "mint", "THE BOOT SECTOR's traces")
	w.tick(0.1)
	assert_almost_eq(w.left(), 0.75, 0.001)
	w.tick(1.0)
	assert_eq(w.left(), 0.0)
	w.cover(0.4, "no such biome")
	assert_eq(w.ramp, "cyan")


func test_a_room_swap_starts_the_wipe() -> void:
	await _boot(1)
	assert_true(game._veil is RoomWipe)
	assert_eq(game._veil.left(), 0.0)
	game._wipe(Tuning.card_door_swap)
	assert_eq(game._veil.left(), 1.0)
	await wait_physics_frames(int(Tuning.card_door_swap * 60.0) + 6)
	assert_eq(game._veil.left(), 0.0, "cleared on its own")


func test_the_key_stage_armory_is_walked_into_and_the_airlock_shuts() -> void:
	await _boot(0)
	var t := game.terminal
	game.open_terminal()
	assert_true(t.is_open)
	assert_true(t.by_door, "the KEY STAGE's armory is behind a door")
	assert_eq(game.player.global_position, Vector2(KitTerm.door_entry_at(t.size.x, t.size.y)) * CardGame.WORLD_PX, "just inside the airlock")
	assert_lt(t.airlock_shut(), KitTerm.AIRLOCK_STEPS, "open behind the player at first")
	assert_eq(game._veil.left(), 1.0, "the wipe runs over the arrival")
	assert_false(game._veil.plain)
	t.time_shift += int((CardTerminal.AIRLOCK_WAIT + CardTerminal.AIRLOCK_SHUT) * 1000.0) + 200
	assert_eq(t.airlock_shut(), KitTerm.AIRLOCK_STEPS, "shut")
	var fx := 0
	for c in game.world.get_children():
		fx += int(c is TeleportFx)
	assert_eq(fx, 0, "no teleport: they walked in")


func test_reduce_flashing_has_the_airlock_shut_at_once() -> void:
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	await _boot(0)
	game.open_terminal()
	assert_eq(game.terminal.airlock_shut(), KitTerm.AIRLOCK_STEPS)


func test_a_boss_stage_armory_is_teleported_into() -> void:
	await _boot(1, "terminal")
	var t := game.terminal
	assert_true(t.is_open)
	assert_false(t.by_door)
	assert_eq(t.airlock_shut(), KitTerm.AIRLOCK_STEPS, "sealed: nobody came through it")
	assert_eq(game.player.global_position, Vector2(KitTerm.entry_at(t.size.x, t.size.y)) * CardGame.WORLD_PX)


func test_the_exit_pad_powers_up_and_goes_dark_for_a_chip_on_the_floor() -> void:
	await _boot(1, "terminal")
	var t := game.terminal
	assert_true(is_instance_valid(t.pad), "the booth has its pad")
	assert_false(t.pad.lit(), "unpowered as the armory opens")
	t.time_shift += int(CardTerminal.PAD_BOOT * 1000.0) + 200
	await wait_physics_frames(3)
	assert_true(t.pad.lit(), "powered")
	game.drop_at("gold", CardGame.TERMINAL_ROOM, CardModule.PROTOTYPE, t.entry_world())
	assert_false(t.buy(t.deploy_index()), "a chip on the floor: the first try warns")
	await wait_physics_frames(2)
	assert_false(t.pad.lit(), "dark while it warns")


func test_in_the_booth_the_player_is_scanned_away_before_the_stage_swaps() -> void:
	await _boot(1, "terminal")
	var t := game.terminal
	var before := [RunState.director_rng.state, RunState.gameplay_rng.state, RunState.loot_rng.state, RunState.pick_rng.state]
	var pad := KitTerm.pad_at(t.size.x)
	game.player.global_position = Vector2(pad.x, KitTerm.WALL_H - KitTerm.DOOR_GO - 4) * CardGame.WORLD_PX
	await wait_physics_frames(3)
	assert_true(t.is_open, "still here: the scan runs first")
	assert_false(game._warp.is_empty())
	assert_eq(game.stage_no, 1)
	assert_eq([RunState.director_rng.state, RunState.gameplay_rng.state, RunState.loot_rng.state, RunState.pick_rng.state], before, "the scan draws on no stream")
	var held: Vector2 = game.player.global_position
	await wait_physics_frames(CardGame.WARP_TICKS - 6)
	assert_true(t.is_open)
	assert_eq(game.player.global_position, held, "the player holds still")
	await wait_physics_frames(10)
	assert_false(t.is_open, "gone")
	assert_eq(game.stage_no, 2, "the next stage")
	assert_true(game._warp.is_empty())
	assert_eq(game._veil.left() > 0.0, true, "the stage wipes in")
	assert_false(is_instance_valid(t.pad), "the pad went with the armory")


func test_a_click_on_the_booth_from_across_the_room_still_goes_at_once() -> void:
	await _boot(1, "terminal")
	var t := game.terminal
	assert_true(t.buy(t.deploy_index()))
	assert_false(t.is_open)
	assert_eq(game.stage_no, 2)
