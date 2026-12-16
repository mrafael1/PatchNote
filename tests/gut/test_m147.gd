extends GutTest
## M147 (owner 2026-12-16, the "smart move"): a first run's tutorial corridor IS BOOT SECTOR's west
## wing. Its handoff enters the start room from the west with the west (mint) stage key held (KEYS
## 1/2, the plate, the lit trace), the west wing's two rooms visited and cleared (the minimap shows
## the west side done), the start room's west door shut behind the player; only the east epic is
## left. A plain run is unchanged (two keys, six rooms, every door open). Every disk test uses a
## scratch path.

const TEST_DIR := "user://m147_check"
const TEST_SAVE := "user://m147_check/save.json"
const TEST_LOG := "user://m147_check/runs.jsonl"
const TEST_CARD_LOG := "user://m147_check/card_runs.jsonl"

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	Telemetry.card_log_path = TEST_CARD_LOG
	SaveGame.go_inert()
	RunState.difficulty = Difficulty.EASY
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	CardGame.next_difficulty = -1
	CardGame.next_tutorial = false
	CardGame.force_title = false
	CardGame.title_shown = false
	CardGame.tutorial_to_hub = false
	CardGame.next_hub = false
	CardHub.reset_statics()
	CardProfile.clear_upgrades()
	DirAccess.make_dir_recursive_absolute(TEST_DIR)
	_wipe()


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
	CardGame.next_tutorial = false
	CardGame.force_title = false
	CardGame.title_shown = false
	CardGame.tutorial_to_hub = false
	CardGame.next_hub = false
	CardGame.next_title = false
	CardHub.reset_statics()
	CardProfile.force = false
	CardProfile.path = SaveGame.DEFAULT_PATH
	CardProfile.loaded = false
	CardProfile.writable = false
	CardProfile.clear_upgrades()
	CardProfile.free_on = false
	_wipe()
	SaveGame.go_inert()
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	Telemetry.card_log_path = Telemetry.CARD_PATH


func after_all() -> void:
	for id: String in CardModules.DEFS:
		var path := String(CardModules.DEFS[id]["script"])
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			ResourceLoader.load_threaded_get(path)


func _wipe() -> void:
	for f: String in [TEST_SAVE, TEST_SAVE + ".tmp"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)


func _boot(tut := true, seed_n := 11, frames := 3) -> void:
	CardGame.next_seed = seed_n
	CardGame.next_tutorial = tut
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	if frames > 0:
		await wait_physics_frames(frames)


## A brand-new save's first run, played through the corridor and handed over to BOOT SECTOR.
func _first_run_handed_over(seed_n := 11) -> void:
	CardProfile.path = TEST_SAVE
	CardProfile.force = true
	CardProfile.load_profile()
	assert_true(CardProfile.tutorial_due() and CardProfile.first_run_due())
	await _boot(true, seed_n)
	game.tutorial.finish()
	await wait_physics_frames(2)


func _room_of(wing: String, kind: String) -> StageRoom:
	for r in game.stage.rooms:
		if r.wing == wing and r.kind == kind:
			return r
	return null


func _stage_keys_on_floor() -> int:
	var n := 0
	for p in get_tree().get_nodes_in_group(&"pickup"):
		if not p.is_queued_for_deletion() and StringName(p.get(&"weapon_id")) == CardGame.STAGE_KEY:
			n += 1
	return n


func test_the_first_runs_handoff_holds_the_west_key_and_the_west_wing_is_done() -> void:
	await _first_run_handed_over()
	assert_null(game.tutorial, "handed over")
	assert_eq(game.stage.biome, "boot")
	assert_eq(game.stage.rooms.size(), 6, "the stage is generated whole (no draw skipped)")
	assert_eq(game.stage.keys_needed, 2)
	assert_true(game.corridor_wing)
	assert_eq(game.keys, 1, "KEYS 1/2: the corridor's INSTALLER held the west key")
	assert_eq(game.hud.keys, 1, "the HUD's key slot")
	assert_eq(game.keys_from, ["w"] as Array[String], "the mint (west) key")
	assert_eq(_stage_keys_on_floor(), 0, "granted, not dropped: a rushed door cannot lose it")
	var start := game.room()
	assert_eq(game.current, game.stage.start)
	assert_eq(game.room_view.key_sign, {StageGen.KEY_EXIT: [1, 2]}, "the armory door's plate reads 1/2")
	assert_true(game.room_view.key_wires.has("w"), "the west trace is lit")
	assert_false(game.room_view.key_wires.has("e"), "the east one is dim")
	assert_eq(game.room_view.door_kind("w"), "locked", "the corridor's way in is shut behind the player")
	assert_eq(game.room_view.sealed_sides, ["w"])
	assert_eq(game.room_view.door_kind("e"), "open")
	assert_eq(game.room_view.door_kind("s"), "open")
	assert_true(start.doors.has("w"), "the map keeps its links (the minimap draws the west side)")
	for kind: String in [StageRoom.NORMAL, StageRoom.ELITE]:
		var west := _room_of("w", kind)
		assert_true(west.visited and west.cleared, "the west %s counts as done" % kind)
		var east := _room_of("e", kind)
		assert_false(east.visited or east.cleared, "the east %s is still to do" % kind)
	assert_false(_room_of("s", StageRoom.NORMAL).visited, "the pit stop is still to do")
	var seen := game.stage.visited()
	assert_true(_room_of("w", StageRoom.ELITE).index in seen and _room_of("w", StageRoom.NORMAL).index in seen,
			"the minimap shows the west wing visited")
	var line := game.perch.line
	assert_true(line.contains("SEE HOW YOUR MODULES LINK."), "the Tab line (the boss never fell)")
	assert_true(line.ends_with(" ONE EPIC BUG HOLDS THE LAST KEY."), line)
	assert_false(line.contains("TWO EPIC"))


func test_the_west_door_stays_shut_and_the_east_key_alone_opens_the_armory() -> void:
	await _first_run_handed_over()
	assert_false(game.try_door("w"), "no way back into the corridor")
	assert_eq(game.perch.line, "THE WEST WING'S DONE. EAST.")
	game._bump_at = 0
	assert_false(game.try_door(StageGen.KEY_EXIT), "1/2: still shut")
	var east := _room_of("e", StageRoom.ELITE)
	game.enter_room(east.index, "w")
	game._on_pickup(&"gem", CardGame.STAGE_KEY)
	assert_eq(game.keys, 2)
	assert_eq(game.keys_from, ["w", "e"] as Array[String])
	assert_eq(game.perch.line, "BOTH KEYS. TO THE ARMORY DOOR!")
	game.enter_room(game.stage.start, "e")
	assert_eq(game.room_view.key_sign, {StageGen.KEY_EXIT: [2, 2]})
	assert_eq(game.room_view.door_kind("w"), "locked", "shut on every visit")
	assert_true(game.try_door(StageGen.KEY_EXIT), "the east key alone completes it")
	assert_true(game.stage.keys_open)


func test_a_backup_revive_after_the_handoff_keeps_the_key_and_the_sealed_wing() -> void:
	await _first_run_handed_over()
	game.backup_left = true
	var h := Component.find(game.player, Health) as Health
	h.hp_ratio = 1.0 / h.max_hp()
	var hit := DamageInfo.make(1.0, &"projectile", &"enemy", game.player.global_position)
	RunState.game_time += 100.0   # past the grace
	assert_true(game._backup_revive(hit), "BACKUP SAVE fires")
	assert_eq(game.keys, 1)
	assert_true(game.corridor_wing)
	game.enter_room(_room_of("s", StageRoom.NORMAL).index, "n")
	game.enter_room(game.stage.start, "s")
	assert_eq(game.room_view.door_kind("w"), "locked")
	assert_eq(game.room_view.key_sign, {StageGen.KEY_EXIT: [1, 2]})


func test_the_next_stage_and_the_hub_replay_carry_no_corridor_wing() -> void:
	await _first_run_handed_over()
	game._swap_in(StageGen.generate(RunState.director_rng, -1, 1))
	assert_false(game.corridor_wing, "a stage swap clears it")
	assert_eq(game.keys, 0)
	game.free()
	game = null
	# The TUTORIAL folder's replay: back on the hub, no BOOT SECTOR, no key.
	CardGame.tutorial_to_hub = true
	await _boot(true)
	game.tutorial.finish()
	assert_false(game.corridor_wing)
	assert_eq(game.keys, 0)
	assert_true(CardGame.next_hub)


## Review fix: the Shop never puts its room in the sealed west classic room. Slotted in the pit
## stop after the east classic room was visited, the only reachable NORMAL room left is the east one
## (without the fix the fallback pool held the west room too: pick_rng took it on some draws).
func test_the_shop_never_lands_in_the_sealed_west_room() -> void:
	await _first_run_handed_over()
	var west := _room_of("w", StageRoom.NORMAL)
	var east := _room_of("e", StageRoom.NORMAL)
	var pit := _room_of("s", StageRoom.NORMAL)
	assert_true(game.sealed_room(west))
	assert_false(game.sealed_room(east) or game.sealed_room(pit))
	east.visited = true
	game.enter_room(pit.index, "n")
	assert_true(game.card.slot_in("shop", -1, 0), "slot shop")
	var m := game.card.module("shop")
	for i in 12:
		var got := int(m.call(&"room_index"))
		assert_eq(got, east.index, "draw %d: the shop is the east classic room, never the west one" % i)
		if got >= 0:
			game.stage.rooms[got].kind = StageRoom.NORMAL
		game.memo.erase("shop")
		m.call(&"_ensure")
	assert_eq(west.kind, StageRoom.NORMAL)


func test_a_plain_run_is_unchanged_two_keys_six_rooms_every_door_open() -> void:
	await _boot(false)
	assert_false(game.corridor_wing)
	assert_eq(game.stage.rooms.size(), 6)
	assert_eq(game.stage.keys_needed, 2)
	assert_eq(game.keys, 0)
	assert_true(game.keys_from.is_empty())
	assert_eq(game.room_view.key_sign, {StageGen.KEY_EXIT: [0, 2]})
	assert_eq(game.room_view.door_kind("w"), "open")
	assert_true(game.room_view.sealed_sides.is_empty())
	assert_eq(game.stage.visited(), [game.stage.start] as Array[int], "only the start room")
	assert_eq(game.sealed_side(game.room()), "")
	for r in game.stage.rooms:
		assert_false(game.sealed_room(r), "a plain run seals no room")
	assert_eq(game.perch.line, "TWO EPIC BUGS HOLD THE ARMORY KEYS.")
