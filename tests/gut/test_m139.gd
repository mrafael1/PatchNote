extends GutTest
## M139 (mockup v47c): the hub's intro on a fresh save (CardIntro): it waits on the title's glass,
## runs once the hub is live, Esc / Enter / Space / a click skip it, it ends on today's fresh-save hub
## (M146: RUN 1-4 chosen, the robot beside it) and the save remembers it (`has_seen_intro`, absent = seen).
## The four new desktop files: hover lines, NOTES.TXT's to-do, a double-click on FREE_BITS.EXE
## replays. Every disk test uses a scratch path.

const TEST_DIR := "user://m139_check"
const TEST_SAVE := "user://m139_check/save.json"
const TEST_LOG := "user://m139_check/runs.jsonl"
const TEST_CARD_LOG := "user://m139_check/card_runs.jsonl"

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
	DirAccess.make_dir_recursive_absolute(TEST_DIR)
	_wipe()


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	RunState.invincible = false
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.force_title = false
	CardGame.title_shown = false
	CardProfile.force = false
	CardProfile.path = SaveGame.DEFAULT_PATH
	CardProfile.loaded = false
	CardProfile.writable = false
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


func _read_raw() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE))


func _hub(intro := true, live := true) -> CardHub:
	var h := CardHub.new()
	h.frame = Vector2i(640, 360)
	h.tutorial_due = true
	h.workshop_due = true
	h.run_due = true   # M146: a fresh save's hub (the robot ends on RUN 1-4)
	h.intro_due = intro
	h.live = live
	h.sel = h.first_sel()
	add_child_autofree(h)
	return h


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	return e


func _click() -> InputEventMouseButton:
	var c := InputEventMouseButton.new()
	c.button_index = MOUSE_BUTTON_LEFT
	c.pressed = true
	return c


func _file(h: CardHub, id: String) -> Vector2:
	for j in CardHub.FILES.size():
		if CardHub.FILES[j].id == id:
			return h.file_rect(j).get_center()
	return Vector2.INF


func test_a_new_save_sees_it_once_and_an_old_save_never() -> void:
	_profile_on()
	CardProfile.load_profile()
	assert_true(CardProfile.intro_due(), "no file: a brand-new save plays the intro")
	CardProfile.mark_build("M139")   # the title's first write makes the file
	assert_false(bool(_read_raw().settings.has_seen_intro), "false written into the new file")
	SaveGame.go_inert()
	CardProfile.load_profile()
	assert_true(CardProfile.intro_due(), "still due at the next boot")
	assert_true(CardProfile.mark_intro_seen())
	assert_true(bool(_read_raw().settings.has_seen_intro))
	assert_false(CardProfile.mark_intro_seen(), "once")
	SaveGame.go_inert()
	CardProfile.load_profile()
	assert_false(CardProfile.intro_due(), "seen")
	# An existing save without the key (before M139): counts as seen.
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(SaveGame.new_state()))
	f.close()
	SaveGame.go_inert()
	CardProfile.load_profile()
	assert_false(CardProfile.intro_due(), "an old save never plays it")
	CardProfile.force = false
	SaveGame.go_inert()
	CardProfile.load_profile()
	assert_false(CardProfile.intro_due(), "inert (tests, tools): never")


func test_it_runs_live_and_ends_on_the_fresh_save_hub() -> void:
	var h := _hub()
	var over := [0]
	h.intro_over.connect(func() -> void: over[0] += 1)
	assert_not_null(h.intro)
	assert_true(h.intro_on())
	h.step(5.0)
	assert_almost_eq(h.intro.real, 5.0, 0.001, "live: the clock runs")
	var steps := 0
	while h.intro != null and steps < 400:
		h.step(0.1)
		steps += 1
	assert_null(h.intro, "over after its length")
	assert_almost_eq(steps * 0.1 + 5.0, CardIntro.length(), 0.15)
	assert_eq(over[0], 1, "intro_over once")
	assert_eq(String(CardHub.ICONS[h.sel].id), CardHub.RUN_QUICK, "M146: RUN 1-4 chosen")
	assert_almost_eq(Vector2(h.bot.x, h.bot.y).distance_to(h.stand(h.sel)), 0.0, 0.01, "the robot beside it")
	assert_false(h.bot.hidden)
	assert_true(h.line.begins_with("RUN 1-4:"), "SYSOP's console line is back")


func test_on_the_glass_it_waits_at_its_first_frame() -> void:
	var h := _hub(true, false)
	h.step(3.0)
	assert_eq(h.intro.real, 0.0, "the title's screen shows the clean desktop")
	assert_true(h.handle(_key(KEY_ESCAPE)), "swallowed")
	assert_not_null(h.intro, "no skip on the glass")
	h.live = true
	h.step(1.0)
	assert_almost_eq(h.intro.real, 1.0, 0.001, "it starts as the push lands")


func test_esc_enter_space_or_a_click_skip_and_nothing_else() -> void:
	for skip: Variant in [KEY_ESCAPE, KEY_ENTER, KEY_SPACE, "click"]:
		var h := _hub()
		var over := [0]
		h.intro_over.connect(func() -> void: over[0] += 1)
		h.step(2.0)
		h.handle(_key(KEY_RIGHT))
		h.handle(InputEventMouseMotion.new(), Vector2(10, 10))
		assert_not_null(h.intro, "arrows and motion do not skip")
		h.handle(_click() if skip is String else _key(skip as Key), Vector2(320, 180))
		assert_null(h.intro, "%s skips" % skip)
		assert_eq(over[0], 1)
		assert_eq(String(CardHub.ICONS[h.sel].id), CardHub.RUN_QUICK, "M146")
		assert_eq(h.mode, "desk", "the click that skipped took nothing")


func test_the_files_speak_and_the_exe_replays_it() -> void:
	var h := _hub(false)
	assert_null(h.intro)
	for j in CardHub.FILES.size():
		var r := h.file_rect(j)
		assert_true(Rect2(Vector2.ZERO, Vector2(h.frame)).encloses(r), "%s on screen" % CardHub.FILES[j].id)
		assert_eq(h.icon_at(r.get_center()), -1, "%s hides no folder" % CardHub.FILES[j].id)
		for i in CardHub.ICONS.size():
			if not CardHub.ICONS[i].get("tray", false):
				assert_false(h.icon_rect(i).grow(4).intersects(r), "%s clear of %s" % [CardHub.FILES[j].id, CardHub.ICONS[i].id])
	var sel := h.sel
	h.handle(InputEventMouseMotion.new(), _file(h, "web"))
	assert_eq(h.fsel, "web")
	assert_eq(h.line, "WEBSPIDER: OFFLINE. FOR EVERYONE'S SAFETY.")
	assert_eq(h.sel, sel, "the robot stays on its folder")
	assert_true(h.take_at(_file(h, "trash")), "the pointer's gold arrow over a file")
	for id: String in ["notes", "trash"]:
		h.handle(_click(), _file(h, id))
		assert_eq(h.win, id, "%s opens its window" % id)
		assert_true(Rect2(Vector2(0, 14), Vector2(h.frame) - Vector2(0, 37)).encloses(h.win_rect(id)), "%s's window on the desktop" % id)
		h.handle(_key(KEY_DOWN))
		assert_eq(h.win, id, "the arrows do not close it")
		h.handle(_click(), Vector2(5, 100))
		assert_eq(h.win, "", "a click closes it")
		assert_eq(h.mode, "desk", "and takes nothing")
	assert_gt(KitIntro.file_window("notes").count(), 10000)
	assert_gt(KitIntro.file_window("trash").count(), 10000)
	h.handle(_key(KEY_DOWN))
	assert_eq(h.fsel, "", "the arrows walk the folders only")
	h.handle(_click(), _file(h, "exe"))
	assert_null(h.intro, "one click: a line")
	assert_true(h.line.contains("REPLAY THE INTRO"))
	h.handle(_click(), _file(h, "exe"))
	assert_not_null(h.intro, "a double-click plays it again")
	assert_false(h.take_at(_file(h, "exe")), "nothing to take while it plays")


func test_the_script_and_its_art() -> void:
	assert_almost_eq(CardIntro.length(), 23.1, 0.01, "about 23 s (v47c)")
	for s: float in [0.0, 3.0, 7.0, 10.65, 13.2, 16.9]:
		assert_almost_eq(CardIntro.script_of(CardIntro.real_of(s)), s, 0.001)
	var h := _hub()
	var it := h.intro
	assert_eq(it.hit.size(), 3, "TUTORIAL and both drives are hit")
	var quick := h._icon_of(CardHub.RUN_QUICK)
	it.real = CardIntro.real_of(5.0)
	assert_true(it.drive_clean(quick))
	assert_eq(it.tag(quick)[0], "CLEAN")
	assert_false(it.file_shown("exe"), "the exe drops in with the download")
	it.real = CardIntro.real_of(14.0)
	assert_false(it.drive_clean(quick))
	assert_eq(it.tag(quick)[0], "INFECTED")
	assert_true(it.exe_cracked())
	it.real = CardIntro.real_of(10.2)
	assert_true(it.frozen())
	assert_eq(it.pointer_at(), h.offset() + CardIntro.EXE_AT + Vector2(11, 11), "the pointer stuck on the exe")
	for c: float in [3.5, 4.8, 5.3, 6.5, 7.3]:
		it.real = CardIntro.real_of(c)
		assert_gt(KitIntro.browser(it.browser_state()).count(), 40000, "the browser at %.1f" % c)
	for id: String in ["web", "notes", "trash"]:
		assert_gt(KitIntro.file_icon(id).count(), 80, id)
	assert_gt(KitIntro.file_icon("exe", false).count(), 150)
	assert_gt(KitIntro.file_icon("exe", true).count(), 150)
	assert_eq(KitIntro.shell(0, false).count(), KitArt.sprite("player", 0).count(), "the shell is the robot's shape")
	assert_eq(CardIntro.wrap_text("IS IT SAFE? IT SAYS \"NOT A VIRUS\"... OKAY.", 336).size(), 1)


func test_a_fresh_save_hub_plays_it_and_the_save_remembers() -> void:
	_profile_on()
	CardProfile.load_profile()
	CardGame.next_seed = 7
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	game.open_hub(false, true)
	assert_not_null(game.hub.intro, "a fresh save: the intro")
	game.hub.handle(_key(KEY_ESCAPE))
	assert_null(game.hub.intro)
	assert_false(CardProfile.intro_due(), "seen")
	assert_true(bool(_read_raw().settings.has_seen_intro), "written")
	game.close_hub()
	game.open_hub(false, true)
	assert_null(game.hub.intro, "never again")
