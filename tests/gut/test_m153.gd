extends GutTest
## M153 (owner 2026-12-18, door-camping): walking into a fight room not cleared yet shuts the door
## the player came through behind them; the room's clear slides it open again. No lock in a cleared
## room, at a run's start (no door), in the boss's arena (all shut already) or the tutorial; Locked
## room still seals the other doors and opens them as before. All fail on M152 (no lock behind).

var game: CardGame


func before_each() -> void:
	SaveGame.go_inert()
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
	CardGame.next_stage_no = 0


func after_all() -> void:
	await wait_seconds(0.5)   # CardModules.warm's thread loads end before the process does


func _boot() -> void:
	RunState.reset(1)
	CardGame.next_seed = 7
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


## A plain fight room with at least two doors: [index, a side it has].
func _fight_room() -> Array:
	for r: StageRoom in game.stage.rooms:
		if not r.spawns.is_empty() and r.kind == StageRoom.NORMAL and r.doors.size() >= 2:
			return [r.index, String(r.doors.keys()[0])]
	return []


func _go(index: int, from: String) -> void:
	game.enter_room(index, from)
	await wait_physics_frames(3)
	await wait_process_frames(2)


func _kill_all() -> void:
	for round_n in 3:
		for e in get_tree().get_nodes_in_group(&"enemy"):
			var h := Component.find(e, Health) as Health
			if h != null and not h.dead:
				h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))
		await wait_physics_frames(4)


func test_the_way_in_shuts_until_the_room_is_clear() -> void:
	await _boot()
	var f := _fight_room()
	assert_false(f.is_empty())
	await _go(int(f[0]), String(f[1]))
	var side := String(f[1])
	assert_eq(game.behind, side)
	assert_eq(game.room_view.door_kind(side), "locked", "shut behind the player")
	assert_eq(game.behind_locks, 1)
	for other: String in game.room().doors:
		if other != side and game.room_view.door_kind(other) != "boss":
			assert_eq(game.room_view.door_kind(other), "open", "the ways on stay open: %s" % other)
	var bumps := game.locked_bumps
	game.try_door(side)
	assert_eq(game.locked_bumps, bumps + 1, "pushing it: it shakes")
	await _kill_all()
	assert_true(game.room().cleared)
	assert_eq(game.room_view.door_kind(side), "open", "the clear opens it")
	assert_eq(game.behind, "")


func test_no_lock_in_a_cleared_room_or_without_a_door() -> void:
	await _boot()
	var f := _fight_room()
	await _go(int(f[0]), "")
	assert_eq(game.behind, "", "a jump in (no door came through): nothing shuts")
	assert_eq(game.room_view.door_kind(String(f[1])), "open")
	await _kill_all()
	await _go(int(f[0]), String(f[1]))
	assert_eq(game.behind, "", "cleared: nothing shuts")
	assert_eq(game.room_view.door_kind(String(f[1])), "open")
	assert_eq(game.behind_locks, 0)


func test_leaving_through_another_door_drops_the_lock() -> void:
	await _boot()
	var f := _fight_room()
	await _go(int(f[0]), String(f[1]))
	assert_eq(game.behind, String(f[1]))
	await _go(game.stage.start, "")
	assert_eq(game.behind, "", "a new room forgets the last one's lock")


func test_locked_room_still_seals_the_others_and_opens_all() -> void:
	await _boot()
	game.card.slot_in("locked_room", -1, CardModule.ONE)
	var f := _fight_room()
	await _go(int(f[0]), String(f[1]))
	var r := game.room()
	var mod := game.card.module("locked_room")
	assert_eq(int(mod.get(&"seals")), 1, "Locked room counted its seal")
	for side: String in r.doors:
		if game.room_view.door_kind(side) != "boss":
			assert_eq(game.room_view.door_kind(side), "locked", side)
	await _kill_all()
	for side: String in r.doors:
		assert_ne(game.room_view.door_kind(side), "locked", "all open after the clear: %s" % side)


func test_not_in_the_boss_arena_and_reduce_flashing_opens_at_once() -> void:
	await _boot()
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	var f := _fight_room()
	await _go(int(f[0]), String(f[1]))
	assert_eq(game.room_view.door_kind(String(f[1])), "locked")
	await _kill_all()
	assert_eq(game.room_view.door_kind(String(f[1])), "open")
	assert_true(game.room_view._opening.is_empty(), "no slide with reduce flashing")
	for r: StageRoom in game.stage.rooms:
		if r.kind == StageRoom.BOSS:
			await _go(r.index, String(r.doors.keys()[0]))
			assert_eq(game.behind, "", "the arena shuts its own doors")
			break


## M153.1 (owner's log): the pad cursor asked a pointer that had left the tree (a scene change) if a
## menu was up: get_tree() was null. Out of the tree it answers "a menu" with no error.
func test_a_pointer_out_of_the_tree_says_menu() -> void:
	var p := GamePointer.new()
	assert_true(p.menu_up())
	p.free()
