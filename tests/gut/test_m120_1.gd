extends GutTest
## M120.1 (owner 2026-12-13, for Playtest 2.0): two RUN drives on the hub. RUN 1-4 is the quick run
## (the run as it was before stages 5-7: ROOT, THE KERNEL, last); RUN 1-7 is the whole run. Both are
## open; the hub's choice sets the run's last stage (CardGame.last_stage()), kept by the tutorial and
## restarts (`next_quick`); the run log says which (`run_stages`).
## Every test here fails without M120.1 (no RUN_QUICK, no last_stage(), no run_stages).
## The card run opens neither the save nor the telemetry log; the logs are redirected anyway.

const TEST_LOG := "user://m120_1_check/runs.jsonl"
const TEST_CARD_LOG := "user://m120_1_check/card_runs.jsonl"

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
	CardGame.next_quick = false


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	CardGame.next_quick = false
	RunState.invincible = false
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	SaveGame.go_inert()
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	Telemetry.card_log_path = Telemetry.CARD_PATH


## CardModules.warm() loads on threads at a boot; let it finish before the process quits.
func after_all() -> void:
	for id: String in CardModules.DEFS:
		var path := String(CardModules.DEFS[id]["script"])
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			ResourceLoader.load_threaded_get(path)


func _idx(id: String) -> int:
	for i in CardHub.ICONS.size():
		if CardHub.ICONS[i].id == id:
			return i
	return -1


func _boot(stage_n := 0, room := "") -> void:
	CardGame.next_seed = 7
	CardGame.next_stage_no = stage_n
	CardGame.next_room = room
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func test_the_hub_shows_both_drives_and_rides_the_quick_one_in() -> void:
	var h := CardHub.new()
	h.frame = Vector2i(534, 300)
	add_child_autofree(h)
	var q := _idx(CardHub.RUN_QUICK)
	var f := _idx(CardHub.RUN)
	assert_gte(q, 0, "RUN 1-4 is a folder")
	assert_eq(CardHub.HOME, f, "RUN 1-7 stays chosen at the start")
	assert_false(h.icon_rect(q).intersects(h.icon_rect(f)), "two folders apart")
	assert_false(Rect2(KitHub.QUICK_WIN).intersects(Rect2(KitHub.RUN_WIN)), "two windows apart")
	assert_true(Rect2(0, 0, KitHub.FW, KitHub.FH).encloses(Rect2(KitHub.RUN_WIN)), "on screen")
	assert_true(h._line_of(CardHub.RUN_QUICK).contains("4 SECTORS"))
	var got: Array[String] = []
	h.chosen.connect(func(id: String) -> void: got.append(id))
	h.set_sel(q)
	h.confirm()
	for k in 600:
		h.step(1.0 / 60.0)
		if not got.is_empty():
			break
	assert_eq(got, [CardHub.RUN_QUICK] as Array[String], "deployed into RUN 1-4")


func test_the_choice_sets_the_runs_last_stage() -> void:
	await _boot()
	assert_eq(game.last_stage(), Tuning.card_stages, "the whole run by default")
	game.open_hub(false, true)
	game._on_hub(CardHub.RUN_QUICK)
	assert_true(game.quick)
	assert_true(CardGame.next_quick, "kept for the tutorial's reload and restarts")
	assert_eq(game.last_stage(), Tuning.card_quick_stages, "RUN 1-4 ends at ROOT")
	assert_eq(CardGame.shown_stage(game.last_stage()), 4)
	assert_eq(CardRunLog.record(game, "quit")["run_stages"], 4, "the log says which run")
	game.open_hub(false, true)
	game._on_hub(CardHub.RUN)
	assert_false(CardGame.next_quick)
	assert_eq(CardGame.shown_stage(game.last_stage()), 7)
	assert_eq(CardRunLog.record(game, "quit")["run_stages"], 7)


func test_root_ends_the_quick_run() -> void:
	CardGame.next_quick = true
	await _boot(3, "boss")
	await wait_physics_frames(3)
	assert_true(game.quick, "a boot after the hub's choice keeps it")
	assert_true(game.boss is RootBoss)
	var h := Component.find(game.boss, Health) as Health
	h.kill(DamageInfo.make(999.0, &"projectile", &"player", (game.boss as Node2D).global_position))
	await wait_physics_frames(2)
	assert_true(game.shipped, "ROOT is the quick run's last boss: v1.0")
	assert_eq(game.reward, "", "no module offer")
