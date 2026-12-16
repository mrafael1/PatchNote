extends GutTest
## M118 (mockup v38d): the Patch Notes board. Combos formed on the card are found (CardProfile's
## `card_discovered.combos`); the board shows found ones seated and named, NEW until the board has
## been seen (`combos_seen`); one board holds 20 pairs and 3 bigger combos, more make more boards,
## flipped by Q / E, the arrows past the edge, or a side arrow. The hub's PATCH NOTES folder opens
## it; WHAT'S NEW shows once over the title for a returning player (`last_build`), a click on the
## sticky note by the screen opens it again, and closing it flies the card back into the note. Every test fails without M118 (no PatchBoard, KitBoard,
## WhatsNew, CardHub.PATCH_NOTES, CardProfile.returning / mark_combos_seen).
## Disk tests use a scratch save path; the logs are redirected.

const TEST_DIR := "user://m118_check"
const TEST_SAVE := "user://m118_check/save.json"
const TEST_LOG := "user://m118_check/runs.jsonl"
const TEST_CARD_LOG := "user://m118_check/card_runs.jsonl"

var game: CardGame


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(TEST_DIR)
	Telemetry.log_path = TEST_LOG
	Telemetry.card_log_path = TEST_CARD_LOG
	SaveGame.go_inert()
	RunState.difficulty = Difficulty.EASY
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	CardGame.next_training = false
	CardGame.next_title = false
	CardGame.next_hub = false
	CardGame.force_title = false
	CardGame.title_shown = false
	CardProfile.clear_discovered()


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	CardGame.next_training = false
	CardGame.next_hub = false
	CardGame.next_title = false
	CardGame.force_title = false
	CardGame.title_shown = false
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardProfile.force = false
	CardProfile.path = SaveGame.DEFAULT_PATH
	CardProfile.loaded = false
	CardProfile.writable = false
	CardProfile.existed = false
	CardProfile.clear_discovered()
	LinksChart.last_section = 0
	LinksChart.last_page = 0
	for f: String in [TEST_SAVE, TEST_SAVE + ".tmp"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	SaveGame.go_inert()
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	Telemetry.card_log_path = Telemetry.CARD_PATH


func after_all() -> void:
	for id: String in CardModules.DEFS:
		var path := String(CardModules.DEFS[id]["script"])
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			ResourceLoader.load_threaded_get(path)


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	return e


func _click(at_button := MOUSE_BUTTON_LEFT) -> InputEventMouseButton:
	var c := InputEventMouseButton.new()
	c.button_index = at_button
	c.pressed = true
	return c


## TABLE plus `n` made-up pairs and two made-up 3-chip rows (a later build's).
func _big_table(n: int) -> Array:
	var ids: Array = CardModules.DEFS.keys()
	var out: Array = CardCombos.TABLE.duplicate()
	for i in n:
		out.append(["FUTURE %d" % i, [String(ids[i % ids.size()]), String(ids[(i + 3) % ids.size()])]])
	out.append(["FUTURE BIG A", [String(ids[1]), String(ids[2]), String(ids[5])]])
	out.append(["FUTURE BIG B", [String(ids[4]), String(ids[6]), String(ids[8])]])
	return out


## Steps `n` (a WhatsNew) through `secs` of its flight.
func _tick(n: Node, secs: float) -> void:
	for i in roundi(secs * 60.0):
		n.call(&"_process", 1.0 / 60.0)


func _board(table: Array = CardCombos.TABLE, found: Array = [], fresh: Array = []) -> PatchBoard:
	var b := PatchBoard.new()
	b.setup("M118", table, found, fresh)
	add_child_autofree(b)
	return b


func _write_save(extra: Dictionary) -> void:
	var raw := SaveGame.new_state()
	for key: String in extra:
		raw[key] = extra[key]
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(raw))
	f.close()
	CardProfile.path = TEST_SAVE
	CardProfile.force = true
	CardProfile.load_profile()


# --- the cells --------------------------------------------------------------------------------------

func test_every_combo_has_one_cell_focus_folds_its_two_recipes() -> void:
	var list := PatchBoard.entries_of(CardCombos.TABLE)
	var names := {}
	for row: Array in CardCombos.TABLE:
		names[String(row[0])] = true
	assert_eq(list.size(), names.size(), "one cell per name")
	var focus: Dictionary = list.filter(func(e: Dictionary) -> bool: return e["name"] == CardCombos.FOCUS)[0]
	assert_eq(KitBoard.sockets(focus), ["katana", "anticipation", "slow_motion"] as Array[String], "the OR socket last")
	var seen_big := false
	for e: Dictionary in list:
		var big := (e["mem"] as Array).size() > 2
		assert_false(seen_big and not big, "pairs first, then the 3+ row")
		seen_big = seen_big or big
	var strat: Dictionary = list.filter(func(e: Dictionary) -> bool: return e["name"] == CardCombos.STRATEGY_MODE)[0]
	var cheat: Dictionary = list.filter(func(e: Dictionary) -> bool: return e["name"] == CardCombos.CHEATER)[0]
	assert_false(strat["run"], "M128: STRATEGY MODE works anywhere (no run left to say BAYS TOUCHING)")
	assert_false(cheat["run"], "CHEATER works anywhere")


## M129: 25 pairs and 5 legendaries: two boards (the second holds 5 pairs, STAMPEDE and BLADE DANCE).
func test_todays_combos_fit_two_boards_on_screen_without_overlap() -> void:
	var list := PatchBoard.entries_of(CardCombos.TABLE)
	assert_eq(KitBoard.layout(list), 2)
	var frame := Rect2i(6, 36, KitBoard.W - 12, KitBoard.READ.position.y - 36)
	for i in list.size():
		var a := Rect2i(list[i]["box"])
		assert_true(frame.encloses(a), "%s above the readout" % list[i]["name"])
		for j in range(i + 1, list.size()):
			if int(list[i]["page"]) == int(list[j]["page"]):
				assert_false(a.intersects(Rect2i(list[j]["box"])), "%s / %s" % [list[i]["name"], list[j]["name"]])
	var second: Array = list.filter(func(e: Dictionary) -> bool: return int(e["page"]) == 1).map(func(e: Dictionary) -> String: return String(e["name"]))
	# M137.1: five legendaries (STRATEGY SQUAD folded): STAMPEDE moved up to the first board's 3+ row.
	assert_true(CardCombos.BLADE_DANCE in second and CardCombos.HOTFIX in second, "the newest legendaries' row is on the second board")


func test_more_combos_make_more_boards() -> void:
	var list := PatchBoard.entries_of(_big_table(2))   # M138.2: 38 + 2 pairs (board 2 full); M137.2: 34 + 5 pairs; M132: 32 + 8 pairs; M130: 29 + 10 pairs, today's 5 big + 2: three boards (M129: 25 + 14)
	assert_eq(KitBoard.layout(list), 3)
	var per := {}
	for e: Dictionary in list:
		var key := "%d|%s" % [int(e["page"]), (e["mem"] as Array).size() == 2]
		per[key] = int(per.get(key, 0)) + 1
	assert_eq(per["0|true"], KitBoard.PER)
	assert_eq(per["0|false"], KitBoard.BIG_PER)
	var today := PatchBoard.entries_of(CardCombos.TABLE)
	var pairs := today.filter(func(e: Dictionary) -> bool: return (e["mem"] as Array).size() == 2).size()
	assert_eq(per["1|true"], pairs + 2 - KitBoard.PER)
	var big := today.size() - pairs
	assert_eq(per["1|false"], KitBoard.BIG_PER)
	assert_eq(per["2|false"], big + 2 - 2 * KitBoard.BIG_PER)


# --- the board ---------------------------------------------------------------------------------------

func test_found_cells_are_seated_new_until_seen_and_the_cursor_starts_on_a_new_one() -> void:
	var b := _board(CardCombos.TABLE, [CardCombos.YEET, CardCombos.ONE_CUT], [CardCombos.ONE_CUT, CardCombos.ALPHA])
	assert_eq(b.found.size(), 2)
	assert_eq(b.fresh.keys(), [CardCombos.ONE_CUT], "NEW only on a found one")
	assert_eq(String(b.entries[b.sel]["name"]), CardCombos.ONE_CUT)
	assert_not_null(b.board_tex(0))
	assert_not_null(b.readout_tex(b.sel))


func test_keys_flip_boards_move_and_close() -> void:
	var b := _board(_big_table(14))
	assert_eq(b.pages, 3)   # M129: three with today's table
	b.calm = true
	b.handle(_key(KEY_Q))
	assert_eq(b.page, 0, "no board before the first")
	b.handle(_key(KEY_E))
	assert_eq(b.page, 1, "E: the next board")
	assert_eq(int(b.entries[b.sel]["page"]), 1, "the cursor follows")
	b.handle(_key(KEY_Q))
	assert_eq(b.page, 0, "Q (A on AZERTY): back")
	b.sel = 4   # the top row's right end
	b.handle(_key(KEY_RIGHT))
	assert_eq(b.page, 1, "RIGHT past the edge flips")
	b.handle(_click(), Vector2(KitBoard.arrow_rect(-1).get_center()))
	assert_eq(b.page, 0, "the side arrow flips")
	b.handle(_key(KEY_DOWN))
	assert_eq(int(b.entries[b.sel]["y"]), KitBoard.ROW0 + KitBoard.ROWH, "DOWN: the row under")
	var shut: Array[bool] = []
	b.closed.connect(func() -> void: shut.append(true))
	var hover := InputEventMouseMotion.new()
	b.handle(hover, Vector2(Rect2(b.entries[2]["box"]).get_center()))
	assert_eq(b.sel, 2, "the mouse reads a socket")
	b.handle(_key(KEY_ESCAPE))
	assert_eq(shut, [true])


# --- the save ----------------------------------------------------------------------------------------

func test_a_combo_formed_on_the_card_is_found() -> void:
	CardGame.next_seed = 7
	CardGame.next_training = true
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	assert_false(CardCombos.YEET in CardProfile.found("combos"))
	game.card.slot_in("grapple")
	game.card.slot_in("crates")
	await wait_physics_frames(2)
	assert_true(CardCombos.YEET in CardProfile.found("combos"), "formed = found")
	assert_eq(CardProfile.fresh_combos(), [CardCombos.YEET] as Array[String], "NEW until the board shows it")
	assert_eq(CardGame.combo_counts().z, 1)


func test_seen_combos_and_the_build_are_written_and_an_old_save_loads() -> void:
	_write_save({})   # an old save: no combos, no combos_seen, no last_build
	assert_true(CardProfile.writable)
	assert_eq(CardProfile.found("combos").size(), 0)
	assert_true(CardProfile.returning("M118"), "a save with no last_build is a returning player")
	CardProfile.discover("combos", CardCombos.FOCUS)
	assert_true(CardProfile.mark_combos_seen())
	assert_true(CardProfile.mark_build("M118"))
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE))
	assert_eq(raw[CardProfile.DISCOVERED]["combos"], [CardCombos.FOCUS])
	assert_eq(raw[CardProfile.COMBOS_SEEN], [CardCombos.FOCUS])
	assert_eq(raw[CardProfile.LAST_BUILD], "M118")
	assert_true(raw.has("settings"), "the rest kept")
	CardProfile.clear_discovered()
	CardProfile.load_profile()
	assert_eq(CardProfile.fresh_combos().size(), 0, "read back: seen")
	assert_false(CardProfile.returning("M118"), "same build: not again")
	assert_true(CardProfile.returning("M119"), "the next build: once more")


func test_a_brand_new_save_never_sees_whats_new() -> void:
	CardProfile.path = TEST_SAVE
	CardProfile.force = true
	CardProfile.load_profile()
	assert_false(CardProfile.existed)
	assert_false(CardProfile.returning("M118"))


# --- in a run: Tab's CODEX ---------------------------------------------------------------------------

func _press(code: Key) -> void:
	game._unhandled_input(_key(code))


func test_tab_has_a_codex_section_that_spends_the_new_flags() -> void:
	CardGame.next_seed = 7
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	CardProfile.discover("combos", CardCombos.YEET)
	_press(KEY_TAB)
	var c := game.links_chart
	assert_eq(c.section, 0, "LINKS first")
	assert_null(c.codex)
	# A click on the CODEX tab.
	var at := Vector2(KitLinks.section_rect(1).get_center())
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = game._ui.position + (c.position + at * c.scale.x) * game.k
	game._unhandled_input(e)
	assert_eq(c.section, 1, "the CODEX tab opens the board")
	assert_true(is_instance_valid(c.codex) and c.codex.sections)
	assert_true(c.codex.fresh.has(CardCombos.YEET), "NEW in the run too")
	# Q / E run one loop: CODEX <-> LINKS.
	_press(KEY_Q)
	assert_eq([c.section, c.page], [0, 3], "Q from CODEX: LINKS page 4")
	_press(KEY_E)
	assert_eq(c.section, 1, "E from page 4: CODEX")
	_press(KEY_E)
	assert_eq([c.section, c.codex.page], [1, 1], "M129: E, the second board")
	_press(KEY_E)
	assert_eq([c.section, c.page], [0, 0], "E past the last board: LINKS page 1")
	_press(KEY_5)
	assert_eq(c.section, 1, "5: CODEX")
	var was: int = c.codex.sel
	_press(KEY_RIGHT)
	assert_ne(c.codex.sel, was, "the arrows move the board's cursor")
	_press(KEY_TAB)
	assert_null(game.links_chart, "Tab closes it from CODEX too")
	assert_eq(CardProfile.fresh_combos().size(), 0, "seen")
	_press(KEY_TAB)
	assert_eq(game.links_chart.section, 1, "it reopens on CODEX")
	_press(KEY_1)
	assert_eq(game.links_chart.section, 0, "1: LINKS page 1")


func test_the_codex_header_carries_the_section_tabs() -> void:
	var b := _board(CardCombos.TABLE)
	b.sections = true
	b.setup("M118")
	var img := KitBoard.board(0, b._data)
	var r := KitLinks.section_rect(1, 9)
	# Polish 2026-12-15 (owner: "underline the current section"): the open tab is a mint underline.
	assert_eq(img.at(r.position.x + 6, r.end.y - 1), KitArt.c("mint", 3), "CODEX lit")
	var l := KitLinks.section_rect(0, 9)
	assert_ne(img.at(l.position.x + 6, l.end.y - 1), KitArt.c("mint", 3), "LINKS dark")


## Owner: "links should be fullscreen": every LINKS page fills the frame as CODEX does, its section
## tabs where CODEX's are (switching changes neither size nor tab place).
func test_links_fills_the_frame_with_the_tabs_where_codex_has_them() -> void:
	var d := LinksChart.data()
	for p in KitLinks.PAGES.size():
		var b := KitLinks.page(p, d)
		for at: Vector2i in [Vector2i(1, 1), Vector2i(638, 358), Vector2i(320, 3), Vector2i(8, 200)]:
			assert_eq(b.at(at.x, at.y).a, 1.0, "page %d covers %s" % [p, at])
		var r := KitLinks.section_rect(0)
		assert_eq(b.at(r.position.x + 6, r.end.y - 1), KitArt.c("mint", 3), "LINKS lit, at the board's place")
	assert_eq(KitLinks.section_rect(1), KitLinks.section_rect(1, KitLinks.SECTION_Y))


# --- the hub and the title ---------------------------------------------------------------------------

func test_the_hub_folder_walks_in_and_the_board_brings_the_robot_out() -> void:
	var h := CardHub.new()
	h.combos = Vector3i(2, 19, 1)
	add_child_autofree(h)
	var i := -1
	for j in CardHub.ICONS.size():
		if CardHub.ICONS[j].id == CardHub.PATCH_NOTES:
			i = j
	assert_gte(i, 0, "a CODEX folder (M126: was PATCH NOTES)")
	assert_true(Rect2(Vector2.ZERO, Vector2(KitHub.FW, KitHub.FH)).encloses(h.icon_rect(i)))
	var got: Array[String] = []
	h.chosen.connect(func(id: String) -> void: got.append(id))
	h.set_sel(i)
	assert_true(h.line.contains("1 NEW COMBO"))
	h.confirm()
	for k in 600:
		h.step(1.0 / 60.0)
		if not got.is_empty():
			break
	assert_eq(got, [CardHub.PATCH_NOTES] as Array[String])
	assert_eq(h.mode, "board")
	assert_true(h.bot.hidden)
	h.board_closed(Vector3i(2, 19, 0))
	assert_eq(h.mode, "desk")
	assert_false(h.bot.hidden)
	assert_true(h.line.contains("2 OF 19"))


func test_the_board_over_the_hub_spends_the_new_flags() -> void:
	await get_tree().process_frame
	CardGame.force_title = true
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	CardProfile.discover("combos", CardCombos.ALPHA)
	game.title.zoomed = true
	game._on_title(CardTitle.PLAY)
	assert_eq(game.hub.combos.z, 1)
	game._on_hub(CardHub.PATCH_NOTES)
	assert_true(is_instance_valid(game.patch_board))
	assert_true(game.patch_board.fresh.has(CardCombos.ALPHA))
	game._unhandled_input(_key(KEY_ESCAPE))
	assert_null(game.patch_board)
	assert_eq(CardProfile.fresh_combos().size(), 0, "seen")
	assert_eq(game.hub.combos, Vector3i(1, CardGame.combo_counts().y, 0))


func test_the_sticky_note_opens_whats_new_and_the_card_flies_back_into_it() -> void:
	await get_tree().process_frame
	CardGame.force_title = true
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	assert_null(game.whats_new, "an inert save is never returning")
	var t := game.title
	var at := t.note_rect().get_center()
	assert_true(t.note_under(at))
	assert_false(t.note_under(Vector2(KitDesk.screen_at(t.frame)) + Vector2(KitDesk.SW / 2, 44)), "the build number does not")
	t.handle(_click(), at)
	var wn := game.whats_new
	assert_true(is_instance_valid(wn))
	assert_ne(wn.note, Rect2(), "it lives in the note")
	assert_lt(wn.openness(), 1.0, "it grows out of the note")
	_tick(wn, 0.4)   # the title pauses the tree: the card is stepped by hand
	assert_eq(wn.openness(), 1.0, "open")
	game._unhandled_input(_key(KEY_ENTER))
	assert_true(is_instance_valid(game.whats_new), "Enter: it flies back first")
	assert_true(wn.handle(_click(), Vector2.ZERO), "input waits while it flies")
	_tick(wn, 0.3)
	assert_between(wn.openness(), 0.01, 0.99, "on its way, shrinking")
	_tick(wn, 0.3)
	assert_true(wn.landed, "landed")
	assert_null(game.whats_new, "gone")
	assert_gt(t.scene.note_bump, 0.0, "the note wiggles")
	assert_true(is_instance_valid(game.title), "the title waits under it")
