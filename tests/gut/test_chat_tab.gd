extends GutTest
## M64.10 (PLAN v10.5 0.15.4 items 5-6): the chat as a slide-out tab (closed to a slim tab in play,
## open about 30% of the screen on an ask, on Enter or on a tab click; instant under reduce
## flashing), the AI's bubble on the arena (bottom-left on BOTTOM, top-left on TOP, the cam and its
## bubble in the view's top-right on SIDE), the HUD's places without the AI's corner, and the Arcade
## dock's boosters (a count on every one, the gauge's gold state, one dim booster when none waits).
## Hosts here are tool hosts on an inert save (never live, no window change).

const S8 := &"s2_02_day_one"
const TEST_LOG := "user://m64_10_test/t.jsonl"
const WINDOW := Vector2(1600, 900)
const LAYOUTS: Array[StringName] = [&"bottom", &"top", &"side"]

var _was: ArtSkin
var host: GameHost
var game: Main
var cab: CabinetFrame


func before_each() -> void:
	_was = Skins.current
	Telemetry.log_path = TEST_LOG
	SaveGame.go_inert()
	Settings.set_value("hud_layout", 0)


func after_each() -> void:
	if host != null and is_instance_valid(host):
		host.queue_free()
	host = null
	cab = null
	await wait_physics_frames(3)
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	if FileAccess.file_exists(TEST_LOG):
		DirAccess.remove_absolute(TEST_LOG)
	Settings.set_value("hud_layout", 0)
	SaveGame.set_setting("reduce_flashing", false)
	RunState.invincible = false
	RunState.clear_pauses()
	CampaignDB.active = false
	CampaignDB.jumped = false
	SaveGame.go_inert()
	RunState.reset(0)
	RunState.world = null
	Skins.disabled = false
	Skins.use(_was)
	Main.next_seed = -1
	HudStyle.apply_session(&"")


## S8 on Arsenal in a tool host with the cabinet on (Pixel), on layout `layout` (0 BOTTOM, 1 TOP, 2 SIDE).
func _cabinet(layout := 0) -> void:
	SaveGame.go_inert()
	Skins.use(null)
	Settings.set_value("hud_layout", layout)
	Main.next_seed = 5
	assert_true(CampaignDB.answer_fork(&"fork_path", &"path_arsenal"))
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(S8))
	game = load("res://main.tscn").instantiate()
	host = GameHost.host_for_tools(game)
	add_child(host)
	if game.stage_card != null:
		game.stage_card.skip()
	await wait_physics_frames(2)
	RunState.invincible = true
	host.skip_handoff()
	for b: StringName in [&"cards", &"levelups", &"pickups"]:
		RunState.add_basic(b)
	await wait_physics_frames(2)
	Skins.use(Skins.pixel())
	for e in get_errors():
		if e.contains_text("Camera2D overridden to physics process mode"):
			e.handled = true
	assert_true(host.rail is CabinetFrame, "the cabinet is on")
	cab = host.rail as CabinetFrame
	host.relayout(WINDOW)
	await wait_process_frames(2)
	cab.refresh()


func _settle(frames := 30) -> void:
	for i in frames:
		await wait_process_frames(1)


# --- 1. The tab (pure layout) ---------------------------------------------------------------------

func test_the_closed_chat_is_a_slim_tab_and_the_game_gets_the_width() -> void:
	for id in LAYOUTS:
		var closed := CabinetLayout.layout_for(WINDOW, false, id, Vector2.ZERO, 0.0)
		var open := CabinetLayout.layout_for(WINDOW, false, id, Vector2.ZERO, 1.0)
		var tab: Rect2 = closed.tab
		assert_true(Rect2(Vector2.ZERO, WINDOW).encloses(tab), "%s: the tab on screen" % id)
		assert_lt(tab.size.x, WINDOW.x * 0.04, "%s: a slim tab" % id)
		assert_gt(tab.end.x, WINDOW.x - 20.0, "%s: on the right edge" % id)
		assert_gte((closed.chat as Rect2).position.x, WINDOW.x - 1.0, "%s: the closed chat is off screen" % id)
		assert_almost_eq((open.chat as Rect2).size.x / WINDOW.x, 0.30, 0.02, "%s: open, about 30%% wide" % id)
		assert_true(Rect2(Vector2.ZERO, WINDOW).grow(1.0).encloses(open.chat), "%s: open, on screen" % id)
		assert_lt((closed.view as Rect2).end.x, tab.position.x, "%s: the view stops left of the tab" % id)
		assert_lt((closed.frame as Rect2).end.x, tab.position.x + 1.0, "%s: the cabinet too" % id)
	# BOTTOM / TOP: the game gets the width. M64.11 (owner): the open chat overlays the cabinet's right
	# part: nothing moves, and the view's open part (where an ask lays out) stops left of the chat.
	for id: StringName in [&"bottom", &"top"]:
		var closed := CabinetLayout.layout_for(WINDOW, false, id, Vector2.ZERO, 0.0)
		var open := CabinetLayout.layout_for(WINDOW, false, id, Vector2.ZERO, 1.0)
		for key: String in ["frame", "marquee", "view", "deck", "host", "cap"]:
			assert_eq(open[key], closed[key], "%s: the %s keeps its place under the open chat" % [id, key])
		assert_true((open.chat as Rect2).intersects(open.view), "%s: the open chat covers the view's right part" % id)
		assert_eq(closed.open_view, closed.view, "%s: closed, the whole view is open" % id)
		var ov: Rect2 = open.open_view
		assert_lt(ov.end.x, (open.chat as Rect2).position.x, "%s: the open part stops left of the chat" % id)
		assert_gt(ov.size.x, 0.7 * (open.view as Rect2).size.x, "%s: most of the view stays open" % id)
		assert_gt((closed.view as Rect2).size.x, 1100.0, "%s: a big view" % id)


func test_the_slide_moves_the_chat_in_from_the_right() -> void:
	var xs: Array[float] = []
	for k: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
		xs.append((CabinetLayout.chat_at(k) as Rect2).position.x)
	for i in range(1, xs.size()):
		assert_lt(xs[i], xs[i - 1], "it slides left as it opens")


# --- 2. The tab (live) ----------------------------------------------------------------------------

func test_the_chat_is_closed_in_play_and_opens_on_an_ask() -> void:
	await _cabinet()
	await _settle(10)
	assert_false(cab.asks_open(), "plain play: nothing asked")
	assert_eq(cab.chat_k, 0.0, "closed in play")
	assert_true(cab.tab.visible, "the tab shows")
	assert_gt((cab.layout.view as Rect2).end.x, (cab.layout.tab as Rect2).position.x - 200.0 * float(cab.layout.s), "the game gets the width")
	# An ask (the play gate here: the game holds for an answer).
	host.gate = true
	await _settle(40)
	assert_true(cab.asks_open())
	assert_eq(cab.chat_k, 1.0, "the ask opened it")
	assert_true(cab.tab.visible, "M64.11: open, the tab is the close arrow")
	assert_eq(Rect2(cab.tab.position, cab.tab.size), cab.handle_rect(cab.layout), "on the chat's left edge")
	assert_lt(cab.tab.position.x, (cab.layout.chat as Rect2).position.x, "left of the chat")
	cab.cap_box.text = "which one?"
	assert_false(cab.cap_box.bubble_shown(), "the open chat shows the line: no bubble over the ask's cards")
	assert_almost_eq((cab.layout.chat as Rect2).size.x / (WINDOW.x * float(cab.layout.s)), 0.30, 0.02, "about 30% of the screen")
	# The answer: play resumes and it slides back.
	host.gate = false
	await _settle(40)
	assert_eq(cab.chat_k, 0.0, "closed when play resumes")
	assert_true(cab.tab.visible)
	assert_true(cab.cap_box.bubble_shown(), "the bubble is back on the arena")


func test_enter_and_the_tab_open_it_and_a_click_or_enter_close_it() -> void:
	await _cabinet()
	await _settle(5)
	# What Enter does in play (GameHost._input -> open_talk): the input opens in the chat. A tool
	# host is never live (it drops a talk on its next frame), so the frame's step is driven here.
	host.terminal.chat_input.open_talk(GameHost.TALK_PLACEHOLDER)
	assert_true(host.talking())
	assert_true(cab.chat_wanted(), "talking wants the chat")
	cab._chat_step(1.0)
	assert_eq(cab.chat_k, 1.0, "Enter opened it")
	host.close_talk()   # Enter again (said) or Esc
	assert_false(cab.chat_wanted())
	cab._chat_step(1.0)
	assert_eq(cab.chat_k, 0.0, "and closed it")
	# A tab click where talking is not allowed (a tool host): it opens and stays (pinned).
	assert_false(host.talk_allowed())
	cab.tab_pressed()
	await _settle(40)
	assert_true(cab.pinned)
	assert_eq(cab.chat_k, 1.0, "the tab opened it")
	# A click on the game view closes it.
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = host.game_rect().get_center()
	host._input(click)
	await _settle(40)
	assert_false(cab.pinned)
	assert_eq(cab.chat_k, 0.0, "a click on the view closed it")


func test_the_lines_said_while_closed_count_on_the_tab() -> void:
	await _cabinet()
	await _settle(5)
	cab.unread = 0
	host.terminal.said.emit("one", &"happy", 2)
	host.terminal.said.emit("two", &"happy", 2)
	assert_eq(cab.unread, 2)
	host.gate = true
	await _settle(40)
	assert_eq(cab.unread, 0, "opening reads them")


func test_reduce_flashing_opens_and_closes_at_once() -> void:
	await _cabinet()
	SaveGame.set_setting("reduce_flashing", true)
	await _settle(3)
	host.gate = true
	await wait_process_frames(2)
	assert_eq(cab.chat_k, 1.0, "open in one frame")
	host.gate = false
	await wait_process_frames(2)
	assert_eq(cab.chat_k, 0.0, "closed in one frame")
	# Without it, the slide takes a few frames.
	SaveGame.set_setting("reduce_flashing", false)
	host.gate = true
	await wait_process_frames(2)
	assert_lt(cab.chat_k, 1.0, "a slide")
	assert_gt(cab.chat_k, 0.0)


# --- 3. The bubble on the arena -------------------------------------------------------------------

func test_the_bubble_sits_on_the_arena_per_layout() -> void:
	for id in HudStyle.LAYOUTS:
		var l := CabinetLayout.layout_for(WINDOW, false, id, Vector2.ZERO, 0.0)
		var v: Rect2 = l.view
		var cap: Rect2 = l.cap
		assert_true(v.encloses(cap), "%s: the bubble on the arena" % id)
		match id:
			&"bottom":
				assert_lt(cap.position.x - v.position.x, 40.0, "bottom: on the left")
				assert_gt(cap.end.y, v.get_center().y, "bottom: low")
				assert_false(l.cam_on_view, "bottom: the cam stays in the panel")
				assert_false(v.intersects(l.host), "bottom: the cam is not on the view")
			&"top":
				assert_lt(cap.position.x - v.position.x, 40.0, "top: on the left")
				assert_lt(cap.position.y, v.get_center().y, "top: high")
				assert_false(l.cam_on_view, "top: the cam stays in the panel")
			&"side", &"left":
				# M64.14 (owner): the cam in the column, as in a band; the bubble in the view's top
				# corner beside the column.
				assert_false(l.cam_on_view, "%s: the cam stays in the column" % id)
				var h: Rect2 = l.host
				assert_true((l.column as Rect2).encloses(h), "%s: the cam in the column" % id)
				assert_false(v.intersects(h), "%s: the cam is not on the view" % id)
				if id == &"side":
					assert_lt(v.end.x - cap.end.x, 40.0, "side: the bubble by the column (right)")
				else:
					assert_lt(cap.position.x - v.position.x, 40.0, "left: the bubble by the column (left)")
				assert_lt(cap.position.y, v.get_center().y, "%s: high" % id)
		var z := CabinetLayout.mascot_zone(l)
		assert_true(z.encloses(cap), "%s: the AI's zone covers its bubble" % id)


func test_the_live_caption_follows_the_layout() -> void:
	for i in 3:
		await _cabinet(i)
		var v: Rect2 = cab.layout.view
		assert_true(v.grow(1.0).encloses(cab.layout.cap), "%s: the caption on the view" % LAYOUTS[i])
		assert_false(bool(cab.layout.cam_on_view), "%s: the cam never on the view once seated (M64.14)" % LAYOUTS[i])
		assert_true(game.mascot.captioned(), "%s: no second floating bubble" % LAYOUTS[i])
		host.queue_free()
		host = null
		await wait_physics_frames(3)


# --- 4. The HUD keeps out of the AI's corner ------------------------------------------------------

func test_the_hud_places_skip_the_ai_corner() -> void:
	var want := {&"bottom": HudStyle.PLATE_BL, &"top": HudStyle.PLATE_TL, &"side": HudStyle.PLATE_TR}
	for i in 3:
		var id: StringName = LAYOUTS[i]
		Settings.set_value("hud_layout", i)
		assert_eq(HudStyle.blocked(), want[id], "%s: the AI's corner" % id)
		assert_false(HudStyle.open_places().has(want[id]), "%s: no place there" % id)
		assert_eq(HudStyle.open_places().size(), HudStyle.PLACES.size() - 1)
		# A piece moved there by hand (or a preset that puts it there) goes to the corner across.
		HudStyle.set_place(&"count", want[id])
		assert_ne(HudStyle.assigned(&"count"), want[id], "%s: moved away" % id)
		HudStyle.set_place(&"count", &"")
		for piece in HudStyle.PLACED:
			assert_ne(HudStyle.assigned(piece), want[id], "%s: %s's default is not the AI's corner" % [id, piece])


func test_no_plate_lands_on_the_ai_zone_live() -> void:
	for i in 3:
		await _cabinet(i)
		var z := CabinetLayout.mascot_zone(cab.layout)
		var setup: Node = cab.setup
		for p: StringName in HudStyle.open_places():
			var r: Rect2 = setup.call(&"zone_of", p, &"count")
			if r.size.x > 0.0 and p != HudStyle.ON_PLAYER and p != HudStyle.IN_PANEL:
				assert_false(r.intersects(z), "%s: %s keeps out of the AI's zone" % [LAYOUTS[i], p])
		assert_false(setup.call(&"places").has(HudStyle.blocked()), "%s: the placing offers no AI corner" % LAYOUTS[i])
		host.queue_free()
		host = null
		await wait_physics_frames(3)


# --- 5. The booster dock --------------------------------------------------------------------------

func _tiers(plain: int, gold: int) -> void:
	var r := game.path_runner
	r.tiers = PackedInt32Array([plain, gold, 0])
	r._want = plain + gold
	cab.refresh()


func test_the_dock_counts_every_booster_and_dims_one_when_empty() -> void:
	await _cabinet()
	var dock := cab.dock
	_tiers(0, 0)
	var pk := dock.package()
	assert_eq((pk.boosters as Array).size(), 1, "empty: one booster")
	assert_true(pk.boosters[0].dim, "dimmed")
	assert_eq(pk.boosters[0].badge, "")
	_tiers(1, 0)
	assert_eq(dock.package().boosters[0].badge, "x1", "a big count on one too")
	assert_false(dock.package().boosters[0].dim)
	_tiers(BoosterPack.merge_at() - 1, 0)
	assert_true(dock.package().goldy, "two plain: the gauge turns gold")
	_tiers(0, 1)
	assert_false(dock.package().goldy)
	_tiers(1, 1)
	var bs: Array = dock.package().boosters
	assert_eq(bs.size(), 2, "gold and plain side by side")
	assert_eq([bs[0].badge, bs[1].badge], ["x1", "x1"], "each with its own count")


func test_the_merge_plays_once_and_its_sparks_wait_on_reduce_flashing() -> void:
	await _cabinet()
	var dock := cab.dock
	_tiers(0, 1)
	assert_eq(float(dock.package().slide), -1.0, "no merge playing")
	dock.play_merge(0.5)
	var k := float(dock.package().slide)
	assert_gt(k, 0.4)
	assert_lt(k, 1.0)
	await wait_process_frames(2)
	var src := FileAccess.get_file_as_string("res://ui/cabinet/cabinet_dock.gd")
	assert_true(src.contains("if still:\n\t\t_draw_booster(r, &\"gold\")"), "reduce flashing: straight to the gold, no blink")
	assert_false(src.contains("randf") or src.contains("randi"), "no RNG in the dock")


# --- M64.11 (owner 2026-12-01): the tail, the bubble off the asks, the overlay, the close arrow -------

## S8 is no flow chapter: the game gets the row a flow chapter builds (Main._ready).
func _row() -> void:
	if game.choice_row == null:
		game.choice_row = ChoiceRow.new()
		game.add_child(game.choice_row)
		await wait_process_frames(1)
		host.relayout(WINDOW)

func test_the_tail_points_at_the_camera_per_layout() -> void:
	var want := {0: &"down", 1: &"up", 2: &"right"}
	for layout: int in want:
		await _cabinet(layout)
		await _settle(3)
		assert_eq(cab.cap_box.tail_side(), want[layout], "layout %d: the tail toward the camera" % layout)
		var cap: Rect2 = cab.layout.cap
		var cam: Rect2 = cab.layout.host
		match want[layout]:
			&"down":
				assert_gt(cam.position.y, cap.end.y, "BOTTOM: the camera is under the bubble")
			&"up":
				assert_lt(cam.end.y, cap.position.y, "TOP: the camera is over the bubble")
			_:
				assert_gt(cam.position.x, cap.end.x - 1.0, "SIDE: the camera is right of the bubble")
		host.queue_free()
		await wait_physics_frames(2)
	for orn: StringName in [&"bub_tail_d", &"bub_tail_u"]:
		assert_true(CabinetArt.ORN.has(orn), "Pixel draws %s" % orn)
		var ci := Control.new()
		var drawn := []
		ci.draw.connect(func() -> void: drawn.append(MinimalArt.orn(ci, orn, Vector2.ZERO, Vector2(21, 21), 3.0)))
		add_child_autofree(ci)
		ci.queue_redraw()
		await wait_process_frames(2)
		assert_eq(drawn.slice(0, 1), [true], "Minimal and Splat draw %s" % orn)


func test_the_bubble_never_covers_an_asks_cards_or_the_pack_stage() -> void:
	await _cabinet()
	await _settle(3)
	await _row()
	cab.snap_chat(false)
	cab.cap_box.text = "the last three: which ones go in the game?"
	cab.cap_box._chars = 0.0   # a line still typing out
	assert_true(cab.cap_box.bubble_shown(), "in play the bubble is on the arena")
	var f := ChangeDB.get_fork(&"fork_enemy")
	game.choice_row.open("which ones?", f.changes(), {}, {}, true)
	await _settle(2)
	assert_eq(cab.chat_k, 0.0, "the chat is closed (the row opened alone)")
	assert_false(cab.cap_box.bubble_shown(), "cards up, chat closed: no bubble over them")
	cab.snap_chat(true)
	assert_false(cab.cap_box.bubble_shown(), "nor with the chat open")
	game.choice_row.close()
	cab.snap_chat(false)
	assert_true(cab.cap_box.bubble_shown(), "back once the cards are gone")
	cab.packs.active = true
	assert_false(cab.cap_box.bubble_shown(), "no bubble over the pack stage")
	cab.packs.active = false


func test_the_open_chat_overlays_and_the_cards_centre_beside_it() -> void:
	for layout: int in [0, 1]:
		await _cabinet(layout)
		await _settle(3)
		await _row()
		cab.snap_chat(false)
		var closed: Dictionary = cab.layout.duplicate()
		cab.snap_chat(true)
		await _settle(2)
		var l: Dictionary = cab.layout
		for key: String in ["frame", "view", "deck", "marquee"]:
			assert_eq(l[key], closed[key], "layout %d: the %s stays put" % [layout, key])
		var v: Rect2 = l.view
		var ov: Rect2 = l.open_view
		assert_lt(ov.end.x, (l.chat as Rect2).position.x, "the open part is left of the chat")
		assert_gt(game.choice_row.cover, 0.1, "the row is told the chat's share")
		var f := ChangeDB.get_fork(&"fork_enemy")
		game.choice_row.input_delay = 0.0
		game.choice_row.open("the last three: which ones go in the game? one, two, or all three.", f.changes(), {}, {}, true)
		await _settle(3)
		# The row's own coordinates (the game's, over the view): the open part's right edge there.
		var room: Rect2 = game.choice_row.room()
		var limit := room.end.x
		assert_almost_eq(limit / room.size.x, 1.0, 0.001)
		assert_almost_eq(game.choice_row._root.size.x * (1.0 - game.choice_row.cover), limit, 1.0)
		assert_almost_eq(game.choice_row.cover, 1.0 - (ov.end.x - v.position.x) / v.size.x, 0.002, "the chat's share of the view")
		var parts: Array[Control] = []
		for c in game.choice_row.cards:
			parts.append(c)
		parts.append_array([game.choice_row.confirm_button, game.choice_row._hint, game.choice_row._head])
		for c: Control in parts:
			var r := c.get_global_rect()
			assert_lte(r.end.x, limit + 0.5, "layout %d: %s clear of the chat" % [layout, c.name])
			assert_gte(r.position.x, 0.0)
		var mid := game.choice_row._row.get_global_rect().get_center().x
		assert_almost_eq(mid, limit * 0.5, 4.0, "the cards centre in the open part")
		# The pack stage: a 4-card front row (the fuse card) fits it too.
		for i in 4:
			var cr: Rect2 = cab.packs.card_rect(i, 4)
			assert_true(ov.encloses(cr), "layout %d: pack card %d inside the open part" % [layout, i])
		game.choice_row.close()
		cab.snap_chat(false)
		assert_eq(game.choice_row.cover, 0.0, "closed: the whole view")
		host.queue_free()
		await wait_physics_frames(2)


func test_the_close_arrow_shuts_the_chat() -> void:
	await _cabinet()
	await _settle(3)
	cab.tab_pressed()   # a tool host: the tab pins it open
	await _settle(40)
	assert_eq(cab.chat_k, 1.0)
	assert_true(cab.tab.visible, "the close arrow shows on the open chat")
	cab.tab_pressed()   # the arrow, or the tab clicked again
	await _settle(40)
	assert_eq(cab.chat_k, 0.0, "it slid shut")
	# During an ask: shut until the ask ends; the tab opens it again; a new ask opens it.
	host.gate = true
	await _settle(40)
	assert_eq(cab.chat_k, 1.0, "the ask opened it")
	cab.tab_pressed()
	await _settle(40)
	assert_eq(cab.chat_k, 0.0, "the arrow shut it over the ask")
	cab.tab_pressed()
	await _settle(40)
	assert_eq(cab.chat_k, 1.0, "the tab opens it again")
	cab.tab_pressed()
	await _settle(40)
	host.gate = false
	await _settle(5)
	assert_false(cab.dismissed, "the ask's end forgets it")
	host.gate = true
	await _settle(40)
	assert_eq(cab.chat_k, 1.0, "a new ask opens it")
