extends GutTest
## M117.4 (mockup v37f): the LINKS chart. Tab or a click on the passives bar opens it over the paused
## run; Tab or Esc closes it (Esc does not open the pause menu); 1-4 pick a page, Q / E flip, and it
## reopens on the page last seen. Its numbers are the game's (CardCombos.LINKS, the LV boost). In the
## tutorial its beat ends room 3's passives lesson. Every disk test uses a scratch path.

const TEST_DIR := "user://m117_4_check"
const TEST_LOG := "user://m117_4_check/runs.jsonl"

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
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
	LinksChart.last_page = 0
	LinksChart.last_section = 0   # M118
	DirAccess.make_dir_recursive_absolute(TEST_DIR)


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	RunState.clear_pauses()
	RunState.difficulty = Difficulty.EASY
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_tutorial = false
	CardGame.force_title = false
	CardGame.title_shown = false
	LinksChart.last_page = 0
	LinksChart.last_section = 0   # M118
	SaveGame.go_inert()
	Telemetry.log_path = Telemetry.DEFAULT_PATH


func _boot(tut := false) -> void:
	CardGame.next_seed = 7
	CardGame.next_tutorial = tut
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	return e


func _press(code: Key) -> void:
	game._unhandled_input(_key(code))


func _click(ui: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = game._ui.position + ui * game.k
	game._unhandled_input(e)


func test_tab_opens_and_closes_the_chart_and_pauses_the_run() -> void:
	await _boot()
	assert_false(is_instance_valid(game.links_chart))
	_press(KEY_TAB)
	assert_true(is_instance_valid(game.links_chart), "Tab opens it")
	assert_true(RunState.is_paused_for(CardGame.LINKS_PAUSE))
	assert_true(get_tree().paused, "the run waits")
	_press(KEY_TAB)
	assert_null(game.links_chart, "Tab closes it")
	assert_false(get_tree().paused, "the run goes on")


func test_esc_closes_the_chart_without_the_pause_menu() -> void:
	await _boot()
	game.open_links()
	_press(KEY_ESCAPE)
	assert_null(game.links_chart)
	assert_false(is_instance_valid(game.menu), "Esc went to the chart, not the pause menu")
	assert_false(get_tree().paused)


func test_a_click_on_the_passives_bar_opens_it() -> void:
	await _boot()
	var bar := Rect2(game.buff_bar.position, Vector2(game.buff_bar.size()))
	assert_true(game.bar_hit(bar.get_center()))
	_click(bar.get_center())
	assert_true(is_instance_valid(game.links_chart), "a click on the bar opens it")
	# The lit hole is the bar, in the chart's px.
	var c := game.links_chart
	var back := c.position + c.bar.position * c.scale.x
	assert_almost_eq(back.x, bar.position.x, 0.01)
	assert_almost_eq(back.y, bar.position.y, 0.01)


func test_keys_pick_pages_and_it_reopens_on_the_last_one() -> void:
	await _boot()
	game.open_links()
	assert_eq(game.links_chart.page, 0, "page 1 the first time")
	for i in 4:
		_press(KEY_1 + i)
		assert_eq(game.links_chart.page, i)
	_press(KEY_Q)
	assert_eq(game.links_chart.page, 2, "Q flips back")
	_press(KEY_E)
	assert_eq(game.links_chart.page, 3, "E flips on")
	_press(KEY_2)
	_press(KEY_TAB)
	game.open_links()
	assert_eq(game.links_chart.page, 1, "it reopens on the page last seen")


func test_a_click_on_a_tab_picks_its_page() -> void:
	await _boot()
	game.open_links()
	var c := game.links_chart
	var t := Rect2(KitLinks.tab_rect(2))
	var ui := c.position + t.get_center() * c.scale.x
	_click(ui)
	assert_eq(game.links_chart.page, 2)


func test_not_while_the_run_is_paused_by_something_else() -> void:
	await _boot()
	game.open_menu()
	_press(KEY_TAB)
	assert_false(is_instance_valid(game.links_chart), "the pause menu is up: no chart")
	game.close_menu()


## Page 2: each link's x1 / x2 / x3 are the game's stacked readouts.
func test_page_2_numbers_are_the_links_x1_x2_x3() -> void:
	var d := LinksChart.data()
	var links: Array = d["links"]
	assert_eq(links.size(), CardCombos.LINKS.size())
	for i in links.size():
		var row: Array = CardCombos.LINKS[i]
		for n in range(1, 4):
			var want := CardCombos.stacked_readout(String(row[0]), n)
			assert_eq(KitLinks.total(links[i], n), want.substr(0, want.find(" ")), "%s x%d" % [row[0], n])
		assert_eq(KitLinks.stat_of(links[i]), String(row[4]).substr(String(row[4]).find(" ") + 1))


## Page 4: the LV table is (base + LV x the armory's step) x 2, and the hover tags are the bar's.
func test_page_4_lv_table_is_base_plus_lv_steps_times_two() -> void:
	var d := LinksChart.data()
	var l: Dictionary = (d["links"] as Array)[0]
	var step := Tuning.card_term_link_step
	assert_eq(float(d["step"]), step)
	for lv in KitLinks.LV_ROWS:
		var want := "+%d%%" % roundi((float(CardCombos.LINKS[0][3]) + lv * step) * KitLinks.EX_N * 100.0)
		assert_eq(KitLinks.total(l, KitLinks.EX_N, step * lv), want, "LV %d" % lv)
	var tips: Array = d["tips"]
	assert_eq(String(tips[0][0]), "RAPID LINK x2")
	assert_eq(String(tips[0][2]), " (LV %d)" % KitLinks.EX_LV)
	assert_eq(String(tips[1][0]), KitLinks.total(l, KitLinks.EX_N, step * KitLinks.EX_LV) + " FIRE RATE")


## Every page draws, its own tab lit in gold with its label in ink.
func test_every_page_draws_with_its_tab_lit() -> void:
	var d := LinksChart.data()
	for p in KitLinks.PAGES.size():
		var b := KitLinks.page(p, d)
		assert_eq(Vector2i(b.w, b.h), Vector2i(KitLinks.W, KitLinks.H))
		var t := KitLinks.tab_rect(p)
		assert_eq(b.at(t.position.x + 2, t.end.y - 3), KitArt.c("gold", 2), "page %d's tab lit" % p)
		var other := KitLinks.tab_rect((p + 1) % 4)
		assert_eq(b.at(other.position.x + 2, other.end.y - 3), KitArt.c("ink", 1), "the others dark")
		assert_gt(b.count(), 60000, "page %d drew" % p)


## The x3 count is white with a glow; x1 and x2 the colour's light steps (the owner's pick B).
func test_counts_wear_their_colour_steps() -> void:
	var b := KitBuf.new(60, 20)
	KitLinks.count_text(b, "1", 2, 2, "red", 1, 1, false)
	KitLinks.count_text(b, "2", 20, 2, "red", 2, 1, false)
	KitLinks.count_text(b, "3", 40, 2, "red", 3, 1, false)
	var seen := [{}, {}, {}]
	for y in b.h:
		for x in b.w:
			if b.filled(x, y):
				seen[x / 20][b.at(x, y).to_html()] = true
	assert_true(seen[0].has(KitArt.c("red", 3).to_html()))
	assert_true(seen[1].has(KitArt.c("red", 4).to_html()))
	assert_true(seen[2].has(KitArt.WHITE.to_html()) and seen[2].has(KitArt.c("red", 2).to_html()))


## Page 1's floor chip wears its edges' bars as the floor does (no glow), the colours of its widget's teeth.
func test_page_1_floor_chip_wears_its_edge_bars() -> void:
	var e: Array = CardCombos.EDGES[KitLinks.FLOOR_ID]
	var b := KitLinks.floor_chip(KitLinks.FLOOR_ID, CardModules.tag_of(KitLinks.FLOOR_ID), CardCombos.EDGES)
	var x := roundi((b.w - 6) / 2.0)
	assert_eq(b.at(x + 2, 0), KitArt.c(String(e[0]), 3), "its top bar")
	assert_eq(b.at(x + 2, b.h - 1), KitArt.c(String(e[1]), 2), "its bottom bar")


## Tutorial room 3: the last passives beat points at the bar and ends when the chart has been opened
## and closed; the door opens then.
func test_tutorial_chart_beat_ends_when_the_chart_closes() -> void:
	await _boot(true)
	var tut := game.tutorial
	assert_eq(CardTutorial.PASSIVE_BEATS[0], [CardTutorial.L_CHART, "chart"], "the link's first beat is the chart")
	game.enter_room(CardTutorial.LINKS, "w")
	await wait_physics_frames(2)
	tut.step = CardTutorial.PASSIVES
	tut.beat = 0
	tut._beat_said = -1   # room 3's first edge beat was beat 0 too: this one is said fresh
	tut._show_beat()
	assert_eq(tut.focus(), "chart")
	assert_true(game.links_ok(), "the chart may open in the tutorial")
	_press(KEY_TAB)
	assert_true(is_instance_valid(game.links_chart))
	assert_eq(tut.step, CardTutorial.PASSIVES, "open: the beat waits")
	_press(KEY_ESCAPE)
	assert_eq(tut.focus(), "secret", "closed: the beat is done")
	tut.next()
	assert_eq(tut.focus(), "codex", "M126.2: the CODEX beat")
	tut.chart_closed()
	tut.next()
	assert_eq(tut.step, CardTutorial.TO_ROOM4, "then the door")
	assert_true(CardTutorial.L_CHART in tut.said)


## Owner 2026-12-13: room 4's fight ends on two beats pointing at the status bar's bits (a
## currency); the door opens after them.
func test_room_4_points_at_the_bits_then_opens() -> void:
	await _boot(true)
	var tut := game.tutorial
	game.enter_room(CardTutorial.FIGHT_ROOM, "w")
	await wait_physics_frames(2)
	assert_eq(tut.step, CardTutorial.FIGHT)
	tut.on_cleared(game.stage.rooms[CardTutorial.FIGHT_ROOM])
	assert_eq(tut.step, CardTutorial.BITS)
	assert_eq(tut.focus(), "bits")
	assert_true(CardTutorial.L_BITS_1 in tut.said)
	assert_true(game.room_view.door_shut("e"), "shut while the bits are told")
	var box := Rect2(game.hud.bits_box())
	assert_gt(box.size.x, 0.0, "the bits' box has a size")
	tut.next()
	assert_true(CardTutorial.L_BITS_2 in tut.said)
	tut.next()
	assert_eq(tut.step, CardTutorial.TO_ROOM5)
	await wait_physics_frames(1)
	assert_false(game.room_view.door_shut("e"), "then the door opens")


## Owner 2026-12-13: the controls card lists the chart's key.
func test_the_controls_card_lists_the_links_chart() -> void:
	var labels: Array = ControlsCard.rows().map(func(r: Array) -> String: return String(r[0]))
	assert_true("LINKS CHART" in labels)
	assert_false("FULLSCREEN" in labels, "fullscreen and sound live in SETTINGS now")
