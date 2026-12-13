extends GutTest
## M120.3 (owner 2026-12-13): the training ground gains a TELEPORTER to the hub, the CABLE (free
## stock of every module and gun discovered, each module in a chosen state, link LV UPs) and a DPS
## meter in the minimap's place. Discovery is a sparse save key (`card_discovered`), written by
## CardProfile; an old save without it loads with nothing discovered.
## Every test here fails without M120.3 (no CardProfile.discover, TrainingPanel, ViewHud.dps).
## Disk tests use a scratch save path; the logs are redirected.

const TEST_DIR := "user://m120_3_check"
const TEST_SAVE := "user://m120_3_check/save.json"
const TEST_LOG := "user://m120_3_check/runs.jsonl"
const TEST_CARD_LOG := "user://m120_3_check/card_runs.jsonl"

var game: CardGame


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(TEST_DIR)
	Telemetry.log_path = TEST_LOG
	Telemetry.card_log_path = TEST_CARD_LOG
	SaveGame.go_inert()
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	CardGame.next_training = false
	CardProfile.clear_discovered()


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	CardGame.next_training = false
	CardGame.next_hub = false
	CardGame.next_title = false
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardProfile.force = false
	CardProfile.path = SaveGame.DEFAULT_PATH
	CardProfile.loaded = false
	CardProfile.writable = false
	CardProfile.clear_discovered()
	for f: String in [TEST_SAVE, TEST_SAVE + ".tmp"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	SaveGame.go_inert()
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	Telemetry.card_log_path = Telemetry.CARD_PATH


## CardModules.warm() loads on threads at a boot; let it finish before the process quits.
func after_all() -> void:
	for id: String in CardModules.DEFS:
		var path := String(CardModules.DEFS[id]["script"])
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			ResourceLoader.load_threaded_get(path)


func _boot(train := true) -> void:
	CardGame.next_seed = 7
	CardGame.next_training = train
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	return e


# --- discovery ---------------------------------------------------------------------------------------

func test_a_slotted_module_and_a_held_gun_are_discovered() -> void:
	await _boot(false)
	game.card.slot_in("crates")
	game.hand_gun("shotgun", null, game.player.global_position)
	assert_true("crates" in CardProfile.found("modules"))
	assert_true("shotgun" in CardProfile.found("guns"))
	assert_false(CardProfile.discover("modules", "crates"), "once")


func test_discovery_is_written_and_read_back_and_an_old_save_loads() -> void:
	# An old save (no card_discovered) loads with nothing found.
	var old := SaveGame.new_state()
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(old))
	f.close()
	CardProfile.path = TEST_SAVE
	CardProfile.force = true
	CardProfile.load_profile()
	assert_true(CardProfile.writable)
	assert_eq(CardProfile.found("modules").size(), 0)
	assert_true(CardProfile.discover("modules", "grapple"))
	assert_true(CardProfile.discover("guns", "laser"))
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE))
	assert_eq(raw[CardProfile.DISCOVERED]["modules"], ["grapple"], "written as a sparse key")
	assert_true(raw.has("settings"), "the rest of the file kept")
	CardProfile.clear_discovered()
	CardProfile.load_profile()
	assert_eq(CardProfile.found("guns"), ["laser"] as Array[String], "read back")


# --- the training ground ----------------------------------------------------------------------------

func test_the_teleporter_warps_back_to_the_hub() -> void:
	await _boot()
	assert_true(is_instance_valid(game.training.tele), "the pad stands")
	assert_eq(game.training.tele.tag, "HUB")
	game.player.global_position = CardTraining.tele_at()
	await wait_physics_frames(2)
	assert_true(game.training.leaving, "stepped on: warping out")
	await wait_seconds(1.5)
	assert_true(CardGame.next_hub, "the next boot is the hub")


func test_the_cable_gives_found_modules_in_a_state_guns_and_link_levels() -> void:
	CardProfile.discover("modules", "crates")
	CardProfile.discover("modules", "not_a_module")
	CardProfile.discover("guns", "shotgun")
	await _boot()
	var tr := game.training
	assert_eq(tr.modules(), ["crates"] as Array[String], "found modules the game has")
	assert_eq(tr.guns(), ["pistol", "shotgun"] as Array[String], "the pistol always, then the found guns")
	game.player.global_position = CardTraining.cable_foot() * CardGame.WORLD_PX + Vector2(0, 30)
	assert_true(tr.near_cable())
	game.press(&"interact")
	assert_true(tr.panel_open(), "E at the tail opens the dialogue")
	assert_true(RunState.is_paused_for(TrainingPanel.PAUSE), "the room waits")
	var p := tr.panel
	p.handle(_key(KEY_W))
	p.handle(_key(KEY_W))
	assert_eq(p.state, CardModule.OVERCLOCKED)
	assert_eq(String(p.cells()[0]["label"]), "OC")
	var drops := game.dropped.size()
	assert_true(p.act(), "taken, free")
	assert_eq(game.dropped.size(), drops + 1, "a chip on the floor")
	assert_eq(int(game.dropped.back()["state"]), CardModule.OVERCLOCKED)
	p.handle(_key(KEY_Q))
	assert_eq(p.page, "guns")
	var guns := game.floor_guns.count_in(game.current)
	p.choose(1)
	assert_true(p.act())
	assert_eq(game.floor_guns.count_in(game.current), guns + 1, "a gun on the floor")
	p.handle(_key(KEY_Q))
	assert_eq(p.page, "links")
	var name := String(p.cells()[0]["id"])
	assert_eq(tr.link_lv(name), 0)
	assert_true(p.act())
	assert_eq(tr.link_lv(name), 1, "a LV UP")
	p.handle(_key(KEY_ESCAPE))
	await wait_physics_frames(1)
	assert_false(tr.panel_open(), "Esc leaves")
	assert_false(get_tree().paused, "the room goes on")


func test_the_dps_meter_takes_the_minimaps_place() -> void:
	await _boot()
	assert_false(game.hud.dps.is_empty(), "the meter is up")
	var foe := game.training.slots[2].foe as Node2D   # the trojan: HP to spare
	var h := Component.find(foe, Health) as Health
	h.take(DamageInfo.make(1.0, &"projectile", &"player", foe.global_position))
	h.take(DamageInfo.make(1.0, &"projectile", &"player", foe.global_position))
	h.take(DamageInfo.make(5.0, &"contact", &"enemy", foe.global_position))   # not the player's: not counted
	await wait_physics_frames(2)
	assert_almost_eq(float(game.hud.dps["total"]), 2.0, 0.01, "the player's damage")
	assert_gt(float(game.hud.dps["dps"]), 0.0)
	var peak := float(game.hud.dps["peak"])
	assert_gt(peak, 0.0)
	await wait_seconds(CardTraining.IDLE_RESET + 0.3)
	assert_eq(float(game.hud.dps["dps"]), 0.0, "idle: it resets")
	assert_eq(float(game.hud.dps["total"]), 0.0)
	assert_eq(float(game.hud.dps["peak"]), peak, "the peak stays")


func test_the_targets_drop_no_bits_and_no_hearts() -> void:
	await _boot()
	for s: Dictionary in game.training.slots:
		var foe := s.foe as Node2D
		var h := Component.find(foe, Health) as Health
		h.kill(DamageInfo.make(999.0, &"projectile", &"player", foe.global_position))
	await wait_physics_frames(3)
	assert_eq(get_tree().get_nodes_in_group(Pickup.GEM_GROUP).size(), 0, "no bits")
	var hearts := 0
	for p in get_tree().get_nodes_in_group(&"entities"):
		if p is Pickup and StringName(p.get(&"pickup_kind")) == &"heal":
			hearts += 1
	assert_eq(hearts, 0, "no hearts")
	assert_eq(game.bits, 0)
