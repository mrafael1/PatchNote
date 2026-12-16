extends GutTest
## M146.1 (PLAN 0.21.4): SYSOP's first-time coach lines (CardCoach). Each fires once a save and stores
## its sparse key (never again after a profile reload); none mid-fight (queued, one a room clear);
## skipped when the player already did the thing; SETTINGS > COMFORT > SYSOP TIPS off silences them;
## an inert profile does nothing. The first death's line is the end card's; the hub's never doubles
## M146's unlock line. Every disk test uses a scratch path.

const TEST_DIR := "user://m146_1_check"
const TEST_SAVE := "user://m146_1_check/save.json"
const TEST_LOG := "user://m146_1_check/runs.jsonl"
const TEST_CARD_LOG := "user://m146_1_check/card_runs.jsonl"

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


## A brand-new save on the scratch path (every coach line due).
func _new_profile() -> void:
	CardProfile.path = TEST_SAVE
	CardProfile.force = true
	CardProfile.load_profile()


func _write_raw(d: Dictionary) -> void:
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()


func _read_raw() -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE))
	return d if d is Dictionary else {}


func _boot(seed_n := 7) -> void:
	CardGame.next_seed = seed_n
	CardGame.next_tutorial = false
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)


## SYSOP's console idle, then a few frames for the coach.
func _idle(frames := 3) -> void:
	game.perch.line = ""
	game.perch.waiting = false
	await wait_physics_frames(frames)


func _drop_here(id := "parry") -> void:
	game.drop_at(id, game.here(), 0, game.player.global_position + Vector2(60, 0))


func _fight_room() -> int:
	for r: StageRoom in game.stage.rooms:
		if r.kind == StageRoom.NORMAL and not r.spawns.is_empty() and not r.cleared:
			return r.index
	return -1


func _kill_all() -> void:
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not e.is_queued_for_deletion():
			var h := Component.find(e, Health) as Health
			if h != null:
				h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))


# --- once a save ---------------------------------------------------------------------------------

func test_the_chip_line_fires_once_stores_its_key_and_never_again_after_a_reload() -> void:
	_new_profile()
	assert_true(CardCoach.due("chip"), "a brand-new save: due")
	await _boot()
	assert_not_null(game.coach)
	await _idle()
	assert_false("chip" in game.coach.said, "no chip, no line")
	_drop_here()
	await _idle()
	assert_eq(game.coach.said, ["chip"] as Array[String], "said once the chip lies there")
	assert_eq(game.perch.line, InputSetup.expand_caps(CardCoach.LINES["chip"]))
	assert_false(game.perch.line.contains("{key:"), "the player's key, not a token")
	assert_ne(game.coach.mark_at(), Vector2.INF, "the tutorial's arrow over the chip")
	assert_not_null(game._ui.get_node_or_null(^"CoachGuide"), "the mark's node (live only)")
	assert_eq(game.coach.banner_now(), game.perch.line, "Polish (owner 2026-12-16): the line shows on the room too")
	assert_true(bool(Settings.get_value("coach_chip")), "remembered")
	assert_true(bool(_read_raw().settings.get("coach_chip", false)), "written to the save")
	await _idle()
	assert_eq(game.coach.banner_now(), "", "the banner goes with its line")
	assert_eq(game.coach.said.size(), 1, "never twice")
	# A relaunch: the key is on the save.
	game.free()
	game = null
	SaveGame.go_inert()
	CardProfile.load_profile()
	assert_false(CardCoach.due("chip"), "said: not due after a reload")
	assert_true(CardCoach.due("core"), "the others still are")
	await _boot()
	_drop_here()
	await _idle()
	assert_false("chip" in game.coach.said, "not again")


func test_a_line_waits_for_the_fight_then_one_a_room() -> void:
	_new_profile()
	await _boot()
	var fight := _fight_room()
	assert_gt(fight, -1)
	game.enter_room(fight, "w")
	await wait_physics_frames(3)
	assert_gt(game.enemies_left(), 0, "a fight")
	game.coach.on_link()
	game.coach.on_combo()
	await _idle()
	assert_true(game.coach.said.is_empty(), "never mid-fight")
	assert_eq(game.coach.queue, ["link", "combo"] as Array[String], "queued in order")
	for i in 30:
		_kill_all()
		await wait_physics_frames(2)
		if game.room().cleared:
			break
	assert_true(game.room().cleared)
	await _idle()
	assert_eq(game.coach.said, ["link"] as Array[String], "the clear: the first one")
	await _idle()
	assert_eq(game.coach.said, ["link"] as Array[String], "one a room")
	game.enter_room(game.stage.start, "e")
	await wait_physics_frames(2)
	await _idle()
	assert_eq(game.coach.said, ["link", "combo"] as Array[String], "the next room: the next one")


func test_a_line_is_skipped_when_the_player_already_did_the_thing() -> void:
	_new_profile()
	await _boot()
	game.perch.say("A LONG LINE ON THE CONSOLE.")
	_drop_here()
	await wait_physics_frames(2)
	assert_eq(game.coach.queue, ["chip"] as Array[String], "it waits for the console")
	var i := game.dropped.size() - 1
	assert_true(game.take_drop(i), "the player takes it first")
	assert_false("chip" in game.coach.queue)
	assert_true(bool(Settings.get_value("coach_chip")), "done counts as said")
	await _idle()
	assert_false("chip" in game.coach.said, "never said")
	# A core taken before its line: skipped too.
	game.cores_taken = 1
	game.core = {"room": game.here(), "spot": game.player.global_position + Vector2(40, 0), "lock": 0}
	await _idle()
	assert_false("core" in game.coach.said)
	assert_true(bool(Settings.get_value("coach_core")))
	game.core = {}


func test_sysop_tips_off_silences_every_line() -> void:
	_new_profile()
	Settings.set_value("sysop_tips", false)
	await _boot()
	_drop_here()
	game.coach.on_link()
	await _idle()
	assert_true(game.coach.said.is_empty(), "nothing said")
	assert_true(game.coach.queue.is_empty(), "nothing queued")
	assert_false(bool(Settings.get_value("coach_chip")), "nothing stored")
	assert_eq(game.coach.on_finish(&"crashed"), [], "no death line")
	assert_eq(CardCoach.hub_line(5, false), "", "no hub line")
	game.perch.say("ANY LINE.")
	game.coach.hint("ANY LINE.")
	assert_eq(game.coach.banner_now(), "", "no banner on the room either")
	assert_true("sysop_tips" in SettingsBoard.keys(), "the board's row")
	var comfort: Array = SettingsBoard.GROUPS[2][1]
	assert_eq(String(comfort[-1][0]), "sysop_tips", "COMFORT > SYSOP TIPS")
	assert_eq(String(comfort[-1][1]), "SYSOP TIPS")
	assert_true(bool(Settings.default_of("sysop_tips")), "on by default")
	assert_lt(SettingsBoard.row_y(SettingsBoard.rows().size() - 1) + 13, SettingsBoard.H - 24, "the last row clears the legend")


func test_an_inert_profile_says_and_stores_nothing() -> void:
	# The card hash, tools and -- --inert-save: CardProfile is off.
	assert_false(CardProfile.on())
	assert_false(CardCoach.due("chip"))
	var writes := CardProfile.writes
	await _boot()
	_drop_here()
	game.coach.on_link()
	game.coach.on_armory()
	await _idle()
	assert_true(game.coach.said.is_empty())
	assert_true(game.coach.queue.is_empty())
	assert_null(game._ui.get_node_or_null(^"CoachGuide"), "no node")
	assert_eq(game.coach.on_finish(&"crashed"), [])
	game.coach.done("chip")
	assert_eq(CardProfile.writes, writes, "nothing written")


func test_the_corridors_parry_leaves_the_chip_line_due_for_the_run() -> void:
	# M146.1 review: a new save plays the corridor; taking Parry there must not store coach_chip,
	# or BOOT SECTOR's first floor chip never gets its line and arrow.
	_new_profile()
	CardGame.next_seed = 7
	CardGame.next_tutorial = true
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	assert_not_null(game.tutorial, "the corridor")
	game.enter_room(CardTutorial.MODULE, "w")
	await wait_physics_frames(3)
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not e.is_queued_for_deletion() and e.has_meta(CardGame.CARRY_META):
			var h := Component.find(e, Health) as Health
			h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))
	await wait_physics_frames(3)
	var at := -1
	for i in game.dropped.size():
		if String(game.dropped[i]["id"]) == "parry":
			at = i
	assert_gt(at, -1, "Parry on the floor")
	game.player.global_position = Vector2(game.dropped[at]["spot"])
	await wait_physics_frames(1)
	assert_true(game.take_drop(at), "E takes it")
	assert_true(game.card.has("parry"))
	assert_false(bool(Settings.get_value("coach_chip")), "the corridor taught it: not stored")
	assert_true(CardCoach.due("chip"), "still due for the run's first floor chip")


# --- the first death and the hub ------------------------------------------------------------------

func test_the_first_death_says_what_the_run_did_not_do_on_the_end_card() -> void:
	_new_profile()
	await _boot()
	assert_eq(game.coach.death_pick(), "link", "no link snapped")
	game.snaps = 1
	assert_eq(game.coach.death_pick(), "armory", "no armory reached")
	game.coach.armory_seen = true
	assert_eq(game.coach.death_pick(), "recompile")
	game.recompiles = 1
	assert_eq(game.coach.death_pick(), "dash")
	game.snaps = 0
	game.coach.armory_seen = false
	game.recompiles = 0
	game._finish(&"crashed")
	assert_eq(game.end_card.data["line"], CardCoach.DEATH_ROWS["link"], "SYSOP's tip in place of his quip")
	for row: String in game.end_card.data["line"]:
		assert_lte(row.length(), 26, "a row fits the card")
	var raw := _read_raw()
	assert_true(bool(raw.settings.get("coach_death", false)))
	assert_true(bool(raw.settings.get("first_run_done", false)))
	assert_false(bool(raw.settings.get("coach_chip", true)), "the lines not said yet are written due (absent would read said)")
	assert_true("death" in game.coach.said)
	# The next death: the usual quip.
	game.free()
	game = null
	SaveGame.go_inert()
	CardProfile.load_profile()
	assert_true(CardCoach.due("chip"), "still due after the relaunch")
	await _boot()
	game._finish(&"crashed")
	assert_false(game.end_card.data["line"] in CardCoach.DEATH_ROWS.values(), "his own line again")
	assert_false("death" in game.coach.said)


func test_the_hub_line_once_and_never_with_the_unlock() -> void:
	_new_profile()
	assert_eq(CardCoach.hub_line(5, false), "", "the first run is still to come")
	CardProfile.mark_tutorial_done()
	CardProfile.mark_first_run_done()
	assert_true(CardCoach.due("hub"))
	assert_true(CardHub.unlock_coming(false) == false, "no hub showed the lock in this process")
	assert_eq(CardCoach.hub_line(5, CardHub.unlock_coming(false)), CardCoach.HUB_LINE % 5)
	assert_eq(CardCoach.hub_line(5, false), "", "once")
	# The unlock plays on this hub (a hub showed the lock earlier in this process): its own line says
	# what BYTES are; the coach's is only remembered.
	CardProfile.store("coach_hub", false)
	var locked := CardHub.new()
	locked.run_due = true
	add_child(locked)
	locked.free()
	assert_true(CardHub.unlock_coming(false))
	assert_eq(CardCoach.hub_line(5, CardHub.unlock_coming(false)), "", "no double")
	assert_false(CardCoach.due("hub"), "remembered")


func test_the_hub_says_the_upgrades_line_with_the_robot_on_upgrades() -> void:
	_new_profile()
	CardProfile.mark_tutorial_done()
	CardProfile.mark_first_run_done()
	CardProfile.mark_intro_seen()
	await _boot()
	game.open_hub(false, true)
	await wait_physics_frames(2)
	assert_eq(game.hub.line, CardCoach.HUB_LINE % CardProfile.bytes)
	assert_eq(String(CardHub.ICONS[game.hub.sel].id), CardHub.UPGRADES)
	game.close_hub()


## Polish (owner 2026-12-16): the LINKS button wears a "!" badge on a first-run save until the chart
## is opened once; remembered on the save; an existing save never shows it.
func test_the_links_button_badge_until_the_chart_opens_once() -> void:
	_new_profile()
	await _boot()
	await _idle()
	assert_true(game.buff_bar.nudge, "a brand-new save: the badge")
	game.open_links()
	game.close_links()
	await _idle()
	assert_false(game.buff_bar.nudge, "opened once: gone")
	assert_true(bool(_read_raw().settings.get("coach_tab", false)), "written to the save")
	game.free()
	game = null
	CardProfile.load_profile()
	assert_false(CardCoach.due("tab"), "never again after a relaunch")
	# An existing save (the owner's) reads it as done: test_an_existing_save_... loops every IDS, "tab" too.


## Polish (owner 2026-12-16): the hub's line shows on the desktop beside its folder, not only in the
## taskbar; over a tray button; none while going in.
func test_the_hub_line_shows_on_a_plate_beside_its_folder() -> void:
	var h := CardHub.new()
	h.frame = Vector2i(KitHub.FW, KitHub.FH)
	add_child_autofree(h)
	h.set_sel(1)   # UPGRADES, down the left
	var r := h.plate_rect()
	var icon := h.icon_rect(1)
	assert_gt(r.size.x, 0.0, "a plate")
	assert_gt(r.position.x, icon.end.x, "right of the folder")
	assert_lt(r.end.y, float(h.frame.y - 23), "over the taskbar, on the desktop")
	assert_true(Rect2(Vector2.ZERO, Vector2(h.frame)).encloses(r), "inside the frame")
	h.set_sel(4)   # RUN 1-7, near the right edge
	assert_true(Rect2(Vector2.ZERO, Vector2(h.frame)).encloses(h.plate_rect()), "kept inside the frame")
	var quit := 7
	h.set_sel(quit)
	assert_lt(h.plate_rect().end.y, h.icon_rect(quit).position.y, "over a tray button")
	h.mode = "enter"
	assert_eq(h.plate_rect().size.x, 0.0, "none while going in")


# --- the save ------------------------------------------------------------------------------------

func test_an_existing_save_reads_the_coach_lines_as_said_and_a_half_way_one_as_due() -> void:
	var old := SaveGame.new_state()
	old.settings = {"reduce_flashing": false, "asked": true, "tutorial_done": true}
	_write_raw(old)
	CardProfile.path = TEST_SAVE
	CardProfile.force = true
	CardProfile.load_profile()
	for id: String in CardCoach.IDS:
		assert_false(CardCoach.due(id), "the owner's save: %s read as said" % id)
	var half := SaveGame.new_state()
	half.settings = {"reduce_flashing": false, "asked": false, "tutorial_done": false, "has_seen_intro": true}
	_write_raw(half)
	SaveGame.go_inert()
	CardProfile.load_profile()
	for id: String in CardCoach.IDS:
		assert_true(CardCoach.due(id), "a first run still to come: %s due" % id)
	assert_true(CardProfile.store("coach_link", true))
	assert_true(bool(_read_raw().settings.get("coach_link", false)), "only gains keys")
	assert_true(_read_raw().has("schema"), "the rest kept")


func test_the_run_log_line_lists_the_coach_lines() -> void:
	_new_profile()
	await _boot()
	_drop_here()
	await _idle()
	var line := CardRunLog.record(game, "death")
	assert_eq(line.get("coach"), ["chip"])
