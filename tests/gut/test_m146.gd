extends GutTest
## M146 (PLAN 0.21; mockup v51b/v51c): the first run opens with a four-room tutorial corridor
## (POWER ON, FIRST BLOOD, FIRST MODULE with Parry, INSTALLER.EXE) whose way out swaps BOOT SECTOR in
## place (no reload); the hub keeps UPGRADES, CODEX, RUN 1-7 and DEBUG ROOM locked until a first run
## ends (a new sparse key, `first_run_done`), then plays an unlock; the 5th bay is installed with the
## save (no gift). Every disk test uses a scratch path.

const TEST_DIR := "user://m146_check"
const TEST_SAVE := "user://m146_check/save.json"
const TEST_LOG := "user://m146_check/runs.jsonl"
const TEST_CARD_LOG := "user://m146_check/card_runs.jsonl"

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


func _profile_on() -> void:
	CardProfile.path = TEST_SAVE
	CardProfile.force = true


func _write_raw(d: Dictionary) -> void:
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()


func _read_raw() -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE))
	return d if d is Dictionary else {}


func _boot(tut := true, seed_n := 7, frames := 3) -> void:
	CardGame.next_seed = seed_n
	CardGame.next_tutorial = tut
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	if frames > 0:
		await wait_physics_frames(frames)


func _foes() -> Array[Node]:
	var out: Array[Node] = []
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not e.is_queued_for_deletion():
			out.append(e)
	return out


func _kill(e: Node) -> void:
	var h := Component.find(e, Health) as Health
	h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))


## Every queued corridor line said (the console's bubbles skipped).
func _flush() -> void:
	for i in 8:
		game.perch.line = ""
		game.tutorial._pump()


func _streams() -> Array[int]:
	return [RunState.director_rng.state, RunState.gameplay_rng.state, RunState.loot_rng.state, RunState.pick_rng.state]


func _icon(id: String) -> int:
	for i in CardHub.ICONS.size():
		if String(CardHub.ICONS[i].id) == id:
			return i
	return -1


# --- the corridor's map ------------------------------------------------------------------------

func test_the_corridor_is_four_rooms_with_a_preset_parry_and_draws_nothing() -> void:
	var states := _streams()
	var s := CardTutorial.stage()
	assert_eq(_streams(), states, "no stream is drawn")
	assert_eq(CardTutorial.ROOMS, 4)
	assert_eq(s.rooms.size(), 4)
	assert_eq(s.grid, Vector2i(4, 1))
	assert_true(s.connected())
	assert_eq([CardTutorial.POWER, CardTutorial.FIGHT_ROOM, CardTutorial.MODULE, CardTutorial.BOSS_ROOM], [0, 1, 2, 3])
	assert_eq(s.rooms[CardTutorial.POWER].spawns.size(), 0, "room 1: no enemies")
	var fight: Array = s.rooms[CardTutorial.FIGHT_ROOM].spawns
	assert_eq(fight.size(), 3, "room 2: three bugs")
	for sp: Array in fight:
		assert_eq(String(sp[0]), "beetle", "walkers only: sleeping bugs, no shooter")
	var mod := s.rooms[CardTutorial.MODULE]
	assert_eq(String(mod.spawns[0][0]), CardTutorial.CARRIER_FOE, "s0 is the carrier (the lowest spawn key)")
	assert_eq(String(mod.spawns[1][0]), "spy", "s1 the shooter")
	assert_true(mod.offer)
	assert_eq(String(mod.carry.get("id", "")), "parry", "Parry is preset: no pick_rng draw")
	assert_eq(s.rooms[CardTutorial.BOSS_ROOM].exit_side, "e", "room 4's east wall is the way out")
	assert_eq(s.biome, "", "the corridor's own look")


# --- room 2: FIRST BLOOD -----------------------------------------------------------------------

func test_room_2_bugs_sleep_until_shot_and_the_last_one_wakes() -> void:
	await _boot()
	game.tutorial.said.clear()   # room 1's line said at boot
	game.enter_room(CardTutorial.FIGHT_ROOM, "w")
	await wait_physics_frames(3)
	var foes := _foes()
	assert_eq(foes.size(), 3)
	for e in foes:
		assert_true(e.has_meta(EnemyCommon.SLEEP_META), "asleep")
		assert_gt(float(e.get_meta(EnemyCommon.SLEEP_META)), RunState.game_time + 100.0, "far past the run's 0.4 s")
	_flush()
	assert_true(CardTutorial.L_BLOOD in game.tutorial.said, "click to shoot")
	assert_eq(game.tutorial.step, CardTutorial.SHOOT)
	assert_false(InputSetup.expand_caps(CardTutorial.L_RELOAD) in game.tutorial.said, "no R line: the magazine is not empty")
	_kill(foes[0])
	_kill(foes[1])
	await wait_physics_frames(4)
	var left := _foes()
	assert_eq(left.size(), 1)
	assert_false(left[0].has_meta(EnemyCommon.SLEEP_META), "two down: the third wakes")
	_flush()
	assert_eq(game.tutorial.said, [CardTutorial.L_BLOOD], "M146 review: no line for the waking bug")
	# The R line, once, when a magazine is empty.
	var w := game.loadout().current()
	w.card_mag = 6
	w.mag_left = 0
	await wait_physics_frames(2)
	_flush()
	assert_true(InputSetup.expand_caps(CardTutorial.L_RELOAD) in game.tutorial.said, "empty: the R line")
	_kill(left[0])
	await wait_physics_frames(4)
	assert_false(game.room_view.door_shut("e"), "clear: the door opens")
	_flush()
	var r_line := InputSetup.expand_caps(CardTutorial.L_RELOAD)
	assert_eq(game.tutorial.said.filter(func(l: String) -> bool: return l != r_line),
			[CardTutorial.L_BLOOD, CardTutorial.L_DOOR], "M146 review: two lines in room 2 (the R line aside)")


# --- room 3: FIRST MODULE ----------------------------------------------------------------------

func test_room_3_the_carrier_drops_parry_the_shooter_wakes_slow_and_a_parry_opens() -> void:
	await _boot()
	var pick := RunState.pick_rng.state
	game.tutorial.said.clear()   # room 1's line said at boot
	game.enter_room(CardTutorial.MODULE, "w")
	await wait_physics_frames(3)
	assert_eq(game.carriers, 1, "the preset carry has its carrier")
	assert_eq(RunState.pick_rng.state, pick, "made with no draw")
	var carrier: Node = null
	var spy: Node = null
	for e in _foes():
		if e.has_meta(CardGame.CARRY_META):
			carrier = e
		if String(e.get_meta(CardGame.SPAWN_KEY, "")) == CardTutorial.SHOOTER_KEY:
			spy = e
	assert_not_null(carrier, "s0 carries Parry")
	assert_not_null(spy)
	assert_gt(float(spy.get_meta(EnemyCommon.SLEEP_META, 0.0)), RunState.game_time + 100.0, "the shooter sleeps")
	assert_eq((spy.get(&"shooter") as Shooter).cooldown, Tuning.tut_parry_cd, "its slow cooldown")
	assert_true(game.room_view.door_shut("e"))
	assert_false(game.perch.line.contains("ATE MY"), "M146 review: the game's carrier line is off in the corridor")
	_kill(carrier)
	await wait_physics_frames(3)
	assert_true(game.room().carry_done)
	assert_false(game.perch.line.contains("TAKE IT"), "M146 review: L_CHIP, not the game's drop line")
	assert_eq(game.tutorial.step, CardTutorial.TAKE)
	var at := -1
	for i in game.dropped.size():
		if String(game.dropped[i]["id"]) == "parry":
			at = i
	assert_gt(at, -1, "its chip on the floor")
	game.player.global_position = Vector2(game.dropped[at]["spot"])
	await wait_physics_frames(1)
	assert_true(game.take_drop(at), "E takes it")
	await wait_physics_frames(2)
	assert_true(game.card.has("parry"))
	assert_eq(game.tutorial.step, CardTutorial.PARRY)
	assert_false(spy.has_meta(EnemyCommon.SLEEP_META), "the shooter wakes")
	_flush()
	assert_true(game.tutorial.parry_line() in game.tutorial.said, "SPACE as a shot arrives")
	assert_true(game.tutorial.parry_line().contains(game.module_key_label("parry")))
	# Its shots fly slow (CardGame._on_shot asks the corridor).
	var shot := CardFoes.shoot(Vector2(400, 300), Vector2.RIGHT, 200.0)
	assert_almost_eq((shot.get(&"velocity") as Vector2).x, 200.0 * Tuning.tut_parry_shot, 0.01, "half speed in room 3")
	assert_true(game.room_view.door_shut("e"), "not yet")
	var m := game.card.module("parry")
	m.set(&"returned", int(m.get(&"returned")) + 1)   # a shot sent back
	await wait_physics_frames(2)
	assert_eq(game.tutorial.step, CardTutorial.TO_ROOM4)
	assert_false(game.room_view.door_shut("e"), "sent back: the door opens")
	_flush()
	assert_eq(game.tutorial.said, [InputSetup.expand_caps(CardTutorial.L_CHIP), game.tutorial.parry_line()],
			"M146 review: two lines in room 3")


# --- room 4: INSTALLER.EXE ---------------------------------------------------------------------

func test_room_4_parry_sends_an_enemy_shot_back_and_shots_keep_their_speed() -> void:
	await _boot()
	game.card.slot_in("parry")
	game.enter_room(CardTutorial.BOSS_ROOM, "w")
	await wait_physics_frames(3)
	assert_not_null(game.boss as InstallerBoss)
	assert_eq(game.tutorial.slow(), 1.0, "room 4's ring keeps its speed")
	var p := game.player.global_position
	var shot := CardFoes.shoot(p + Vector2(Tuning.card_parry_arc * 0.5, 0), Vector2.LEFT, 60.0)
	assert_almost_eq((shot.get(&"velocity") as Vector2).length(), 60.0, 0.01)
	await wait_physics_frames(1)
	var m := game.card.module("parry")
	m.set(&"pressed", true)
	await wait_physics_frames(3)
	assert_gt(int(m.get(&"returned")), 0, "Parry sends it back")


# --- the handoff --------------------------------------------------------------------------------

func test_the_way_out_hands_over_to_boot_sector_in_place() -> void:
	# A plain run of the same seed, its streams right after its first room.
	await _boot(false, 11, 0)
	var plain := _streams()
	var plain_start := game.stage.start
	game.free()
	game = null
	RunState.reset(1)
	_profile_on()
	CardProfile.load_profile()   # a brand-new save: the corridor's first time
	assert_true(CardProfile.tutorial_due() and CardProfile.first_run_due())
	await _boot(true, 11)
	assert_false(game.tutorial.can_skip, "a first corridor is played through")
	game.card.slot_in("parry")
	var h := Component.find(game.player, Health) as Health
	for i in Tuning.card_hearts + 2:
		h._invuln_until = -1.0
		h.take(DamageInfo.make(1.0, &"projectile", &"enemy", game.player.global_position))
	assert_almost_eq(h.hp(), 1.0, 0.001, "the corridor stops at one heart")
	game.kills = 5
	var t := game.tutorial
	t.finish()
	# M147: pick_rng parts ways: the corridor was the west wing, so the start room makes no carrier
	# offer for the west classic room (a plain run's first pick_rng draw). The other three match.
	assert_eq(_streams().slice(0, 3), plain.slice(0, 3), "BOOT SECTOR's streams start as a corridor-less run's")
	assert_eq(game.restarts, 0, "no reload")
	assert_null(game.tutorial)
	assert_true(t.done and t.paid)
	assert_eq(game.stage.biome, "boot")
	assert_eq(game.stage.start, plain_start)
	assert_eq(game.current, game.stage.start)
	assert_eq(RunState.rules.hp_floor, 0, "the run can end")
	assert_true(game.perch.visible)
	assert_true(game.card.has("parry"), "Parry stays on the card")
	assert_almost_eq(h.hp(), h.max_hp(), 0.001, "the run starts whole")
	assert_true(game.perch.line.contains("SEE HOW YOUR MODULES LINK."), "SYSOP's Tab line (the boss never fell: said here)")
	assert_eq(game.kills, 0, "the run's counts start here")
	assert_eq(game.play_msec, 0)
	assert_eq(game.bytes_run, CardUpgrades.BYTES_TUTORIAL, "the end card shows the corridor's BYTES")
	assert_eq(CardProfile.bytes, CardUpgrades.BYTES_TUTORIAL, "+20 BYTES")
	assert_false(CardProfile.tutorial_due())
	assert_true(CardProfile.first_run_due(), "the first run is still on")
	var raw := _read_raw()
	assert_true(bool(raw.settings.get("tutorial_done", false)))
	assert_false(bool(raw.settings.get("first_run_done", true)), "written false, not yet done")
	t.finish()
	assert_eq(CardProfile.bytes, CardUpgrades.BYTES_TUTORIAL, "paid once")
	await wait_physics_frames(2)
	assert_false(is_instance_valid(t), "the corridor's node is gone")
	assert_false(CardGame.next_tutorial)
	# Any ending marks the first run (before the reload: the next hub sees it).
	game._finish(&"crashed")
	assert_false(CardProfile.first_run_due(), "a death ends the first run")
	assert_true(bool(_read_raw().settings.get("first_run_done", false)))


func test_a_quit_inside_the_corridor_replays_it_and_the_hub_replay_pays_nothing() -> void:
	_profile_on()
	CardProfile.load_profile()
	await _boot(true)
	game._on_menu(CardTitle.TO_TITLE)
	assert_true(CardProfile.tutorial_due(), "a quit mid-corridor: the next RUN 1-4 replays it")
	assert_true(CardProfile.first_run_due(), "not an ending")
	assert_eq(CardProfile.bytes, 0, "nothing paid")
	assert_true(CardGame.next_hub)
	game.free()
	game = null
	CardGame.next_hub = false
	CardGame.next_title = false
	# The TUTORIAL folder's replay, the corridor done once: back on the hub, nothing paid.
	CardProfile.mark_tutorial_done()
	CardGame.tutorial_to_hub = true
	await _boot(true)
	var t := game.tutorial
	t.finish()
	assert_false(t.paid)
	assert_eq(CardProfile.bytes, 0)
	assert_true(CardGame.next_hub, "back on the hub")
	assert_not_null(game.tutorial, "no handoff")
	assert_true(CardProfile.first_run_due(), "a replay is not a run")


func test_the_pause_menus_quit_after_the_corridor_ends_the_first_run() -> void:
	_profile_on()
	CardProfile.load_profile()
	CardProfile.mark_tutorial_done()
	await _boot(false)
	assert_null(game.tutorial)
	game._on_menu(CardTitle.TO_TITLE)
	assert_false(CardProfile.first_run_due(), "any ending: a quit to the hub too")
	assert_false(CardProfile.hub_locked())


# --- the hub -----------------------------------------------------------------------------------

func test_the_hub_locks_upgrades_codex_and_run_1_7_until_a_first_run() -> void:
	var h := CardHub.new()
	h.frame = Vector2i(640, 360)
	h.tutorial_due = true
	h.workshop_due = true
	h.run_due = true
	h.sel = h.first_sel()
	add_child_autofree(h)
	for id: String in [CardHub.UPGRADES, CardHub.PATCH_NOTES, CardHub.RUN, CardHub.DEBUG]:
		assert_true(h.locked(id), "%s locked" % id)
		assert_eq(h._tag(id)[0], "LOCKED")
	for id: String in [CardHub.RUN_QUICK, CardHub.TUTORIAL, CardHub.SETTINGS, CardHub.QUIT]:
		assert_false(h.locked(id), "%s open" % id)
	assert_eq(h.first_sel(), _icon(CardHub.RUN_QUICK), "the robot starts on RUN 1-4")
	assert_eq(h._tag(CardHub.TUTORIAL), ["", ""], "TUTORIAL open, not highlighted")
	assert_true(h.line.begins_with("RUN 1-4: START HERE"))
	h.set_sel(_icon(CardHub.RUN))
	h.confirm()
	assert_eq(h.mode, "desk", "RUN 1-7 is locked")
	assert_true(h.line.contains("FINISH A RUN FIRST"))
	h.set_sel(_icon(CardHub.RUN_QUICK))
	h.confirm()
	assert_eq(h.mode, "enter", "RUN 1-4 goes")
	h.run_due = false
	assert_eq(h.first_sel(), CardHub.HOME)
	assert_false(h.locked(CardHub.RUN), "workshop_due locks nothing now")


func test_the_first_hub_after_the_first_run_plays_the_unlock_once() -> void:
	var due := CardHub.new()
	due.run_due = true
	add_child_autofree(due)
	var h := CardHub.new()
	h.bytes = 40
	h.workshop_due = true
	add_child_autofree(h)
	assert_true(h.unlocking, "the unlock plays")
	assert_eq(h.sel, _icon(CardHub.UPGRADES), "the robot goes to UPGRADES")
	assert_true(h.line.begins_with("UPGRADES: OPEN!") and h.line.contains("BYTES"), "SYSOP says what BYTES are")
	assert_eq(h._tag(CardHub.RUN)[0], "LOCKED", "RUN 1-7 waits for its turn")
	h.sel = _icon(CardHub.RUN)
	h.confirm()   # Enter or a click on a folder still drawn LOCKED
	assert_ne(h.mode, "enter", "a folder drawn LOCKED does not open before its unlock")
	assert_eq(h.target, -1, "the robot does not walk in")
	h.sel = _icon(CardHub.UPGRADES)
	h.step(0.5)
	assert_between(h.unlock_of(CardHub.UPGRADES), 0.0, 1.0)
	h.step(1.0)
	assert_eq(h.unlock_of(CardHub.RUN), 1.0)
	assert_eq(h._tag(CardHub.RUN), ["INFECTED", "red"])
	assert_eq(h._tag(CardHub.UPGRADES), ["NEW", "gold"])
	var again := CardHub.new()
	add_child_autofree(again)
	assert_false(again.unlocking, "once a process")
	# reduce_flashing: the end state at once, the line still said.
	CardHub.reset_statics()
	var due2 := CardHub.new()
	due2.run_due = true
	add_child_autofree(due2)
	var calm := CardHub.new()
	calm.calm = true
	add_child_autofree(calm)
	assert_eq(calm.unlock_t, CardHub.UNLOCK_TIME)
	assert_eq(calm.unlock_of(CardHub.RUN), 1.0)
	assert_true(calm.line.begins_with("UPGRADES"))


## Polish (owner 2026-12-16): an arrow and a highlight on RUN 1-4 while the rest is locked, then on
## UPGRADES (after its unlock) until it is first opened.
func test_the_hub_points_at_run_1_4_then_at_upgrades() -> void:
	var locked := CardHub.new()
	locked.run_due = true
	locked.workshop_due = true
	add_child_autofree(locked)
	assert_eq(locked.guide_icon(), _icon(CardHub.RUN_QUICK), "everything locked: RUN 1-4")
	locked.mode = "enter"
	assert_eq(locked.guide_icon(), -1, "not while the robot goes in")
	var h := CardHub.new()
	h.workshop_due = true
	add_child_autofree(h)
	assert_true(h.unlocking)
	assert_eq(h.guide_icon(), -1, "not over the unlock")
	h.step(CardHub.UNLOCK_TIME + 0.1)
	assert_eq(h.guide_icon(), _icon(CardHub.UPGRADES), "after the first run: UPGRADES")
	var seen := CardHub.new()
	add_child_autofree(seen)
	assert_eq(seen.guide_icon(), -1, "the workshop opened once: no arrow")


func test_the_title_desktop_and_the_landed_hub_stand_on_run_1_4() -> void:
	_profile_on()
	CardProfile.load_profile()
	CardProfile.mark_intro_seen()
	await _boot(false)
	game.open_title()
	assert_eq(game.title.ids, [CardTitle.PLAY] as Array[String], "PLAY alone while the hub is locked")
	var desk := game.title.scene.desktop
	assert_true(desk.run_due)
	assert_eq(desk.sel, desk.first_sel())
	assert_eq(desk.sel, _icon(CardHub.RUN_QUICK))
	var h := CardHub.new()
	h.run_due = true
	h.live = false
	add_child_autofree(h)
	h.sel = CardHub.HOME   # mirrored from a desktop on RUN 1-7
	h.land()
	assert_eq(h.sel, _icon(CardHub.RUN_QUICK), "landing re-picks RUN 1-4")


func test_the_title_gate_follows_the_first_run_not_the_workshop() -> void:
	var d := SaveGame.new_state()
	d.settings = {"reduce_flashing": false, "asked": true, "tutorial_done": true, "has_seen_intro": true}
	_write_raw(d)   # a save that played its tutorial before M146, UPGRADES never opened
	_profile_on()
	CardProfile.load_profile()
	assert_false(CardProfile.workshop_seen)
	assert_false(CardProfile.hub_locked(), "an old save is never locked")
	await _boot(false)
	game.open_title()
	assert_eq(game.title.ids, CardTitle.IDS, "the whole start screen, workshop or not")


# --- the save ----------------------------------------------------------------------------------

func test_first_run_done_absent_is_done_new_is_due_and_half_way_stays_locked() -> void:
	var old := SaveGame.new_state()
	_write_raw(old)
	_profile_on()
	CardProfile.load_profile()
	assert_false(CardProfile.first_run_due(), "an existing save without the key: done")
	assert_false(CardProfile.hub_locked())
	_wipe()
	SaveGame.go_inert()
	CardProfile.load_profile()
	assert_true(CardProfile.first_run_due(), "no file: a brand-new save")
	assert_true(CardProfile.hub_locked())
	CardProfile.mark_build("M146")   # the first write makes the file
	assert_false(bool(_read_raw().settings.get("first_run_done", true)), "false written into the new file")
	# A save made new on M139-M145, its tutorial not finished: tutorial_done false, no first_run_done.
	var half := SaveGame.new_state()
	half.settings = {"reduce_flashing": false, "asked": false, "tutorial_done": false, "has_seen_intro": true}
	_write_raw(half)
	SaveGame.go_inert()
	CardProfile.load_profile()
	assert_true(CardProfile.first_run_due(), "half-way: its first run is still to come")
	CardProfile.mark_tutorial_done()
	assert_true(CardProfile.hub_locked(), "the corridor done, the run not yet")
	SaveGame.go_inert()
	CardProfile.load_profile()   # a relaunch after the corridor, before the run ends
	assert_false(CardProfile.tutorial_due())
	assert_true(CardProfile.hub_locked(), "a half-way save stays locked after a relaunch")
	assert_true(CardProfile.mark_first_run_done())
	assert_false(CardProfile.hub_locked())
	assert_false(CardProfile.mark_first_run_done(), "once")
	CardProfile.force = false
	SaveGame.go_inert()
	CardProfile.load_profile()
	assert_false(CardProfile.hub_locked(), "inert (tests, tools): never locked")


# --- the workshop ------------------------------------------------------------------------------

func test_the_workshop_has_no_gift_and_the_free_bay_reads_installed_for_the_playtest() -> void:
	await _boot(false)
	game.open_workshop()
	assert_not_null(game.workshop)
	assert_false(game.workshop.installing(), "no gift animation on the first visit")
	assert_false(game.workshop.has_method(&"gift"))
	assert_false(CardWorkshop.playtest_free(CardUpgrades.BAY), "a test profile has no free bay")
	var plain := CardWorkshop.holo_buf(CardUpgrades.BAY, 0, true, true, 0)
	CardProfile.free_on = true
	assert_true(CardWorkshop.playtest_free(CardUpgrades.BAY))
	assert_false(CardWorkshop.playtest_free(CardUpgrades.KIT))
	assert_eq(CardUpgrades.level(CardUpgrades.BAY), 0, "installed with the save")
	var free := CardWorkshop.holo_buf(CardUpgrades.BAY, 0, true, true, 0)
	var differ := 0
	for y in range(80, CardWorkshop.HH):
		for x in CardWorkshop.HW:
			if free.at(x, y) != plain.at(x, y):
				differ += 1
	assert_gt(differ, 20, "two lines under the hologram: INSTALLED / FOR THE PLAYTEST")
	CardProfile.free_on = false
