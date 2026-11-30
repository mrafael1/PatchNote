extends GutTest
## M62c (PLAN v10 0.10.7, the owner's HUD layout rework): three layouts for the AI (BOTTOM, TOP,
## the side column), each HUD piece placed on its own (the player, the panel, any of the four
## corner plates; pieces on one corner share one plate), M62b's styles as presets, the genre's UI
## as a bottom strip or in the panel, and the questions that set all of it (HudSetup). All of it is
## the player's settings (the save's `settings` block, sparse: an old save reads M62b's screen),
## and none of it opens by itself in a tool, a bot or a hash run.

const S4 := &"s1_04_level"
const S8 := &"s2_02_day_one"
const LOOK1 := &"s1_look"
const TEST_LOG := "user://m62c_test/t.jsonl"
const TEST_SAVE := "user://m62c_test/save.json"
const OLD_SAVE := "res://tests/gut/save_m43_owner_shape.json"
const HUD_KEYS: Array[String] = ["hud_layout", "hud_at_hp", "hud_at_count", "hud_at_dash", "hud_at_ammo", "hud_genre_ui"]
const WINDOWS: Array[Vector2] = [Vector2(1600, 900), Vector2(1920, 1080), Vector2(1280, 720)]

var _was: ArtSkin


func before_each() -> void:
	_was = Skins.current
	Telemetry.log_path = TEST_LOG
	SaveGame.go_inert()
	_reset()


func after_each() -> void:
	await wait_physics_frames(2)
	Main.carried_lines.clear()
	Main.clear_start()
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	for path in [TEST_LOG, TEST_SAVE, TEST_SAVE + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	RunState.clear_pauses()
	CampaignDB.active = false
	CampaignDB.jumped = false
	SaveGame.set_setting("reduce_flashing", false)
	SaveGame.go_inert()
	_reset()
	RunState.invincible = false
	RunState.reset(0)
	RunState.world = null
	Skins.use(_was)
	HudStyle.apply_session(&"")


func _reset() -> void:
	for key in HUD_KEYS:
		Settings.set_value(key, 0)


func _hosted(id: StringName, path := &"") -> GameHost:
	SaveGame.go_inert()
	if path != &"":
		assert_true(CampaignDB.answer_fork(&"fork_path", path))
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(id))
	Main.next_seed = 7
	var g: Main = load("res://main.tscn").instantiate()
	var h := GameHost.host_for_tools(g)
	add_child_autofree(h)
	if g.stage_card != null:
		g.stage_card.skip()
	await wait_physics_frames(2)
	RunState.invincible = true
	h.skip_handoff()
	await wait_physics_frames(2)
	return h


func _pixel(h: GameHost, style: StringName, window := Vector2(1600, 900)) -> CabinetFrame:
	Skins.use(Skins.pixel())
	for e in get_errors():
		if e.contains_text("Camera2D overridden to physics process mode"):
			e.handled = true
	HudStyle.apply_session(style)
	h.relayout(window)
	var cab := h.rail as CabinetFrame
	cab.refresh()
	await wait_process_frames(2)
	return cab


func _until_open(g: Main, frames := 600) -> int:
	for f in frames:
		if g.flow_asks.is_open():
			return f
		await wait_physics_frames(1)
	return -1


func _land_out(g: Main) -> void:
	await wait_physics_frames(2)
	g.run_loop.goal_clock += 60.0
	for i in 40:
		await wait_physics_frames(2)
		for e in get_tree().get_nodes_in_group(&"enemy"):
			if is_instance_valid(e) and not e.is_queued_for_deletion():
				var hl := Component.find(e, Health) as Health
				if hl != null:
					hl.kill(DamageInfo.make(999.0, &"projectile", &"player"))
		if not g.look_beats.busy() and RunLoop.enemies_left() == 0:
			break
	await wait_physics_frames(2)


# --- The layouts (pure) -------------------------------------------------------------------------

func test_each_layout_keeps_the_view_whole_and_nothing_over_it() -> void:
	for w in WINDOWS:
		for id in HudStyle.LAYOUTS:
			for panel: bool in [false, true]:
				var l := CabinetLayout.layout_for(w, panel, id, Vector2(414, 252) if id == HudStyle.SIDE else Vector2.ZERO)
				var tag := "%s %s panel=%s" % [w, id, panel]
				var v: Rect2 = l.view
				assert_true(Rect2(Vector2.ZERO, w).encloses(v), tag + ": the view in the window")
				assert_almost_eq(v.size.x / v.size.y, 16.0 / 9.0, 0.02, tag + ": 16:9")
				for part: String in ["deck", "chat", "host", "cap"]:
					assert_true(Rect2(Vector2.ZERO, w).grow(1.0).encloses(l[part]), "%s: %s in the window" % [tag, part])
					assert_false(v.intersects(l[part]), "%s: %s not over the view" % [tag, part])
				assert_false((l.chat as Rect2).intersects(l.deck), tag + ": the chat beside the deck")
				assert_eq(l.has("vitals"), panel, tag + ": the panel's room only when used")
				if panel:
					assert_false(v.intersects(l.vitals), tag + ": the panel not over the view")
	var w0 := Vector2(1600, 900)
	var b := CabinetLayout.layout_for(w0)
	assert_eq(b.layout, HudStyle.BOTTOM, "no id: today's layout")
	assert_eq(str(CabinetLayout.layout_for(w0, false, HudStyle.BOTTOM)), str(b))
	assert_gt((b.deck as Rect2).position.y, (b.view as Rect2).end.y - 1.0, "BOTTOM: the band under the view")
	var t := CabinetLayout.layout_for(w0, false, HudStyle.TOP)
	assert_lt((t.deck as Rect2).end.y, (t.view as Rect2).position.y + 1.0, "TOP: the band over the view")
	assert_eq((t.view as Rect2).size, (b.view as Rect2).size, "TOP: the same view size")
	var s := CabinetLayout.layout_for(w0, true, HudStyle.SIDE, Vector2(414, 252))
	assert_gt((s.column as Rect2).position.x, (s.view as Rect2).end.x, "SIDE: the column right of the view")
	for part: String in ["deck", "chat", "host", "cap", "pdeck", "vitals"]:
		assert_true((s.column as Rect2).grow(1.0).encloses(s[part]), "SIDE: %s in the column" % part)
	assert_false((s.pdeck as Rect2).intersects(s.chat), "SIDE: the panel card under the chat")
	assert_false(CabinetLayout.layout_for(w0, false, HudStyle.SIDE).has("pdeck"), "SIDE: no panel card with nothing in it")


# --- HudStyle: presets, moves, plates -----------------------------------------------------------

func test_presets_are_a_start_and_each_piece_moves_on_its_own() -> void:
	HudStyle.apply_session(&"plate")
	assert_eq(HudStyle.plates(), {HudStyle.PLATE_TL: [HudStyle.COUNT], HudStyle.PLATE_TR: [HudStyle.HP],
			HudStyle.PLATE_BR: [HudStyle.DASH, HudStyle.AMMO]})
	# The owner's example: life on the player; kills, dash and ammo on one top-right plate.
	HudStyle.set_place(HudStyle.HP, HudStyle.ON_PLAYER)
	for p: StringName in [HudStyle.COUNT, HudStyle.DASH, HudStyle.AMMO]:
		HudStyle.set_place(p, HudStyle.PLATE_TR)
	assert_eq(HudStyle.place(HudStyle.HP), HudStyle.ON_PLAYER)
	assert_eq(HudStyle.plates(), {HudStyle.PLATE_TR: [HudStyle.COUNT, HudStyle.DASH, HudStyle.AMMO]}, "one shared plate")
	assert_false(HudStyle.panel())
	# No blocked corner: every piece can go to every place.
	for p in HudStyle.PLACED:
		for where in HudStyle.PLACES:
			HudStyle.set_place(p, where)
			assert_eq(HudStyle.place(p), where, "%s -> %s" % [p, where])
	# A move outlives a session's boot; a new preset (land) is a new start.
	HudStyle.set_place(HudStyle.HP, HudStyle.PLATE_BL)
	HudStyle.apply_session(&"panel")
	assert_eq(HudStyle.place(HudStyle.HP), HudStyle.PLATE_BL, "the move stays under another preset")
	HudStyle.land(&"panel")
	for p in HudStyle.PLACED:
		assert_eq(HudStyle.moved(p), &"", "%s back to the preset" % p)
		assert_eq(HudStyle.assigned(p), HudStyle.IN_PANEL)
	for key in HUD_KEYS:
		assert_eq(int(Settings.get_value(key)), 0, key + " back to its default")


func test_top_mirrors_a_presets_corners_and_keeps_a_move() -> void:
	HudStyle.apply_session(&"plate")
	HudStyle.set_layout(HudStyle.TOP)
	assert_eq(HudStyle.layout(), HudStyle.TOP)
	assert_eq(HudStyle.place(HudStyle.COUNT), HudStyle.PLATE_BL)
	assert_eq(HudStyle.place(HudStyle.HP), HudStyle.PLATE_BR)
	assert_eq(HudStyle.place(HudStyle.DASH), HudStyle.PLATE_TR)
	HudStyle.set_place(HudStyle.COUNT, HudStyle.PLATE_TL)
	assert_eq(HudStyle.place(HudStyle.COUNT), HudStyle.PLATE_TL, "a piece moved by hand is where the player put it")
	HudStyle.set_layout(HudStyle.SIDE)
	assert_eq(HudStyle.place(HudStyle.HP), HudStyle.PLATE_TR, "SIDE: as BOTTOM")
	HudStyle.set_layout(&"mascot_in_arena")
	assert_eq(HudStyle.layout(), HudStyle.SIDE, "an unknown layout changes nothing (the mockup's C is not built)")
	assert_eq(HudStyle.LAYOUTS.size(), 3, "exactly three layouts")


func test_the_genre_ui_is_a_strip_or_in_the_panel() -> void:
	assert_eq(HudStyle.genre_ui(), &"", "not asked")
	assert_false(HudStyle.genre_strip(&"hand"), "not asked: Arcade's hand in the deck, as before")
	assert_false(HudStyle.genre_strip(&"ammo"), "Survival's gun too")
	assert_true(HudStyle.genre_strip(&"items"), "Auto's XP bar on the view, as before")
	HudStyle.set_genre_ui(HudStyle.STRIP)
	for kind: StringName in [&"hand", &"items", &"ammo"]:
		assert_true(HudStyle.genre_strip(kind), String(kind))
	HudStyle.set_genre_ui(HudStyle.IN_PANEL)
	for kind: StringName in [&"hand", &"items", &"ammo"]:
		assert_false(HudStyle.genre_strip(kind), String(kind))


# --- The save -----------------------------------------------------------------------------------

func test_the_settings_persist_sparse_and_an_old_save_reads_todays_screen() -> void:
	DirAccess.make_dir_recursive_absolute(TEST_SAVE.get_base_dir())
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(FileAccess.get_file_as_string(OLD_SAVE))
	f.close()
	SaveGame.go_live(TEST_SAVE)
	assert_eq(SaveGame.last_load, SaveGame.LOADED, "a save from before M62c loads")
	assert_eq(HudStyle.layout(), HudStyle.BOTTOM)
	assert_eq(HudStyle.genre_ui(), &"")
	for p in HudStyle.PLACED:
		assert_eq(HudStyle.moved(p), &"")
	HudStyle.set_layout(HudStyle.SIDE)
	HudStyle.set_place(HudStyle.HP, HudStyle.ON_PLAYER)
	HudStyle.set_place(HudStyle.COUNT, HudStyle.PLATE_TR)
	HudStyle.set_genre_ui(HudStyle.STRIP)
	Settings.commit()
	SaveGame.go_inert()
	_reset()
	assert_eq(HudStyle.layout(), HudStyle.BOTTOM)
	SaveGame.go_live(TEST_SAVE)
	assert_eq(SaveGame.last_load, SaveGame.LOADED)
	assert_eq(HudStyle.layout(), HudStyle.SIDE, "the layout persists")
	assert_eq(HudStyle.moved(HudStyle.HP), HudStyle.ON_PLAYER, "a placement persists")
	assert_eq(HudStyle.moved(HudStyle.COUNT), HudStyle.PLATE_TR)
	assert_eq(HudStyle.moved(HudStyle.DASH), &"", "an untouched piece stays the preset's")
	assert_eq(HudStyle.genre_ui(), HudStyle.STRIP, "the genre's place persists")
	SaveGame.go_inert()


# --- Drawing in the cabinet -----------------------------------------------------------------------

func test_a_custom_placement_draws_one_shared_plate_and_the_hearts_on_the_player() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	var h := await _hosted(S8, &"path_survival")
	HudStyle.set_place(HudStyle.HP, HudStyle.ON_PLAYER)
	for p: StringName in [HudStyle.COUNT, HudStyle.DASH, HudStyle.AMMO]:
		HudStyle.set_place(p, HudStyle.PLATE_TR)
	for id in HudStyle.LAYOUTS:
		HudStyle.set_layout(id)
		var cab := await _pixel(h, HudStyle.PLATE)
		assert_eq(cab.layout.layout, id, "the cabinet took the layout")
		assert_eq(cab.corners.items(HudStyle.PLATE_TR), [HudStyle.COUNT, HudStyle.DASH, HudStyle.AMMO] as Array[StringName], String(id))
		for c: StringName in [HudStyle.PLATE_TL, HudStyle.PLATE_BL, HudStyle.PLATE_BR]:
			assert_true(cab.corners.items(c).is_empty(), "%s: nothing on %s" % [id, c])
		var r: Rect2 = cab.corners.plate_rect(HudStyle.PLATE_TR)
		assert_true(Rect2(Vector2.ZERO, cab.corners.size).encloses(r), "%s: the plate inside the view" % id)
		assert_gt(r.position.x, cab.corners.size.x * 0.5)
		assert_lt(r.end.y, cab.corners.size.y * 0.5)
		assert_true(cab.player_hud.hearts_under() or HudStyle.place(HudStyle.HP) == HudStyle.ON_PLAYER, "the hearts ride the player")
		assert_false(cab.layout.has("vitals"), "%s: no panel, nothing is in it" % id)
		assert_false(cab.vitals.visible)
	# Every corner takes a plate, and two plates never overlap.
	var places := [HudStyle.PLATE_TL, HudStyle.PLATE_TR, HudStyle.PLATE_BL, HudStyle.PLATE_BR]
	HudStyle.set_layout(HudStyle.BOTTOM)
	for i in 4:
		HudStyle.set_place(HudStyle.PLACED[i], places[i])
	var cab2 := await _pixel(h, HudStyle.PLATE)
	var seen: Array[Rect2] = []
	for c: StringName in places:
		var r2: Rect2 = cab2.corners.plate_rect(c)
		assert_true(r2.has_area(), "a plate on %s" % c)
		assert_true(Rect2(Vector2.ZERO, cab2.corners.size).encloses(r2), "%s inside the view" % c)
		for o in seen:
			assert_false(o.intersects(r2), "plates apart")
		seen.append(r2)
	await wait_process_frames(2)


func test_the_genre_dock_is_a_strip_on_the_view_or_in_the_panel() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	for path: StringName in [&"path_arsenal", &"path_survival"]:
		var h := await _hosted(S8, path)
		for id in HudStyle.LAYOUTS:
			HudStyle.set_layout(id)
			HudStyle.set_genre_ui(HudStyle.IN_PANEL)
			var cab := await _pixel(h, HudStyle.PLAYER)
			var d: Control = cab.dock if path == &"path_arsenal" else cab.survival_dock
			var tag := "%s %s" % [path, id]
			assert_true(d.shown(), tag + ": the dock shows")
			assert_eq(d.get_parent(), cab, tag + ": in the panel it is the frame's")
			var v: Rect2 = cab.layout.view
			assert_false(v.has_point(d.origin()), tag + ": off the view")
			assert_true(Rect2(Vector2.ZERO, Vector2(1600, 900)).has_point(d.origin()), tag + ": on the screen")
			if id == HudStyle.SIDE:
				assert_true((cab.layout.pdeck as Rect2).has_point(d.origin()), tag + ": in the column's panel card")
			else:
				assert_true((cab.layout.deck as Rect2).has_point(d.origin()), tag + ": in the deck")
			HudStyle.set_genre_ui(HudStyle.STRIP)
			cab = await _pixel(h, HudStyle.PLAYER)
			assert_eq(d.get_parent(), h, tag + ": a strip is the host's, over the view")
			assert_true(v.has_point(d.origin()), tag + ": on the view")
			assert_gt(d.origin().y, v.get_center().y, tag + ": always the bottom edge")
			assert_gt(cab.strip_top(), 0.0, tag + ": the bottom plates rise over it")
			if id == HudStyle.SIDE:
				assert_false(cab.layout.has("pdeck"), tag + ": no panel card left in the column")
		h.queue_free()
		await wait_physics_frames(2)
		_reset()


func test_autos_xp_bar_is_a_strip_or_joins_its_cartridges() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	var h := await _hosted(S8, &"path_auto")
	var cab := await _pixel(h, HudStyle.PLAYER)
	assert_true(cab.xp_place().is_empty(), "not asked: the bar on the view, as before")
	assert_eq(cab.auto_dock.get_parent(), cab, "the cartridges always in the panel")
	HudStyle.set_genre_ui(HudStyle.IN_PANEL)
	cab = await _pixel(h, HudStyle.PLAYER)
	assert_eq(cab.xp_place().mode, &"fold", "BOTTOM: folded beside the cartridges")
	assert_true((cab.layout.deck as Rect2).has_point(cab.xp_place().at))
	HudStyle.set_layout(HudStyle.TOP)
	cab = await _pixel(h, HudStyle.PLAYER)
	assert_true((cab.layout.deck as Rect2).has_point(cab.xp_place().at), "TOP: in the band over the view")
	HudStyle.set_layout(HudStyle.SIDE)
	cab = await _pixel(h, HudStyle.PLAYER)
	assert_eq(cab.xp_place().mode, &"line", "SIDE: a line over the cartridges")
	assert_true((cab.layout.pdeck as Rect2).has_point(cab.xp_place().at))
	HudStyle.set_genre_ui(HudStyle.STRIP)
	cab = await _pixel(h, HudStyle.PLAYER)
	assert_true(cab.xp_place().is_empty(), "a strip: on the view")
	assert_true(cab.layout.has("pdeck"), "SIDE: the cartridges keep their card")
	await wait_process_frames(2)


# --- The questions (HudSetup) -------------------------------------------------------------------

## s1_look hosted in the cabinet up to A4 (fork_hud open), the setup asking as a live chapter would.
func _to_a4(live: bool) -> GameHost:
	var h := await _hosted(LOOK1)
	var g := h.game
	assert_gte(await _until_open(g), 0)
	assert_true(g.flow_asks.answer_id(&"look_pixel"))
	await _land_out(g)
	for e in get_errors():
		if e.contains_text("Camera2D overridden to physics process mode"):
			e.handled = true
	h.relayout(Vector2(1600, 900))
	var cab := h.rail as CabinetFrame
	assert_false(cab.on, "M64.2: the look landed without the frame: the cabinet waits for the HUD's first answer")
	assert_not_null(cab.setup)
	cab.setup.force = live
	assert_gte(await _until_open(g), 0)
	assert_true(g.flow_asks.answer_id(&"like_yes"))
	await wait_physics_frames(1)
	assert_gte(await _until_open(g), 0, "A4 opens")
	assert_eq(g.flow_asks.fork.id, &"fork_hud")
	await wait_process_frames(2)
	return h


func test_a_tool_or_a_test_never_sees_the_questions() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	var h := await _to_a4(false)
	var g := h.game
	var setup: HudSetup = (h.rail as CabinetFrame).setup
	assert_false(setup.auto_on(), "a tool's host is not a live flow chapter")
	assert_eq(setup.step, HudSetup.IDLE)
	assert_true(g.choice_row.is_open(), "the preset row is up at once, as in M62b")
	assert_true(g.flow_asks.answer_id(&"hud_plate"))
	await wait_physics_frames(3)
	assert_eq(setup.step, HudSetup.IDLE, "no question about moving")
	assert_false(get_tree().paused)
	await _land_out(g)
	assert_true(HudStyle.built(), "the pieces landed by themselves")
	assert_eq(setup.said, [] as Array[String])
	for key in HUD_KEYS:
		assert_eq(int(Settings.get_value(key)), 0, key + " untouched")


func test_the_layout_is_asked_first_then_the_preset_then_no_lands_piece_by_piece() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	var h := await _to_a4(true)
	var g := h.game
	var cab := h.rail as CabinetFrame
	var setup: HudSetup = cab.setup
	# A4a: the layout cards, the preset's row waiting; the ask itself stays open and unanswered.
	assert_eq(setup.step, HudSetup.LAYOUT)
	assert_false(g.choice_row.is_open(), "the preset row waits")
	assert_true(setup.layout_row.is_open())
	assert_eq(setup.layout_row.cards.size(), 3, "BOTTOM, TOP, the side column")
	assert_false(setup.holding(), "the player roams while the cards are up")
	assert_false(get_tree().paused)
	assert_true(g.flow_asks.is_open())
	for c in setup.layout_row.cards:
		assert_eq(c.change.kind, &"hud_layout")
	setup.layout_row.expand(2)
	await wait_process_frames(2)
	var lp := setup.layout_row.find_child("Layout", true, false) as LayoutPreview
	assert_not_null(lp, "the expanded card previews its layout")
	assert_eq(lp.layout_id, HudStyle.SIDE)
	assert_gt((lp.rects().column as Rect2).position.x, (lp.rects().view as Rect2).end.x)
	setup.layout_row.collapse()
	setup.pick_layout(2)
	await wait_process_frames(3)
	assert_eq(HudStyle.layout(), HudStyle.SIDE)
	assert_eq(cab.layout.layout, HudStyle.SIDE, "the cabinet moved")
	assert_eq(setup.step, HudSetup.IDLE)
	assert_true(g.choice_row.is_open(), "now the preset row")
	assert_eq(g.choice_row.cards.size(), 3)
	assert_null(setup.layout_row)
	# A4b: the preset; A4c: "want to move anything?" holds the fight.
	assert_true(g.flow_asks.answer_id(&"hud_plate"))
	await wait_physics_frames(2)
	assert_eq(setup.step, HudSetup.MOVE)
	assert_true(setup.holding() and get_tree().paused, "the fight is held while it asks")
	assert_false(h.talk_allowed(), "Enter is not the chat's now")
	assert_true(HudKeysProbe.none_built(), "nothing landed yet")
	setup.answer_move(false)
	assert_false(get_tree().paused)
	assert_eq(setup.step, HudSetup.IDLE)
	# "no, it's fine": the pieces still land one by one, on their cues.
	var t0: float = g.run_loop.goal_clock
	var order: Array[StringName] = []
	for i in 600:
		g.run_loop.goal_clock += 0.1
		await wait_physics_frames(1)
		assert_ne(setup.step, HudSetup.PLACE, "no piece stops for placing")
		for p in HudStyle.PIECES:
			if HudStyle.shown(p) and not p in order:
				order.append(p)
		var n := order.size()
		if n == 3:
			break
		assert_true(n == 0 or g.run_loop.goal_clock > t0, "")
	assert_eq(order, HudStyle.PIECES, "health, then the dash, then the count: one at a time")
	assert_true(setup.said.has(HudSetup.Q_LAYOUT) and setup.said.has(HudSetup.Q_MOVE) and setup.said.has(HudSetup.A_MOVE_NO))
	# The layout is asked once: "try another" brings the presets back, not the layouts.
	await _land_out(g)
	assert_gte(await _until_open(g), 0)
	assert_eq(g.flow_asks.fork.id, &"fork_hud_keep")
	assert_true(g.flow_asks.answer_id(&"hud_another"))
	await wait_physics_frames(1)
	assert_gte(await _until_open(g), 0)
	await wait_process_frames(2)
	assert_eq(g.flow_asks.fork.id, &"fork_hud")
	assert_eq(setup.step, HudSetup.IDLE, "not the layouts again")
	assert_true(g.choice_row.is_open())


func test_yes_stops_each_piece_for_its_place() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	var h := await _to_a4(true)
	var g := h.game
	var cab := h.rail as CabinetFrame
	var setup: HudSetup = cab.setup
	SaveGame.set_setting("reduce_flashing", true)   # no flight: a place is taken at once
	setup.pick_layout(0)
	await wait_process_frames(2)
	assert_true(g.flow_asks.answer_id(&"hud_plate"))
	await wait_physics_frames(2)
	setup.answer_move(true)
	assert_true(setup.moving)
	# The hearts land: they stop in the middle, the fight held, six places lit.
	for i in 600:
		if setup.step == HudSetup.PLACE:
			break
		g.run_loop.goal_clock += 0.1
		await wait_physics_frames(1)
	assert_eq(setup.step, HudSetup.PLACE)
	assert_eq(setup.piece, HudStyle.HP, "health first")
	assert_true(get_tree().paused, "held")
	assert_eq(setup.places(), HudStyle.PLACES)
	assert_eq(setup.current(), HudStyle.PLATE_TR, "the preset's place is the one Enter keeps")
	assert_eq(HudStyle.place(HudStyle.HP), &"", "the real hearts wait while the ghost is up")
	var view: Rect2 = cab.layout.view
	for w in HudStyle.CORNERS:
		assert_true(view.grow(1.0).encloses(setup.zone_of(w)), "%s: its zone on the view" % w)
	assert_false(view.intersects(setup.zone_of(HudStyle.IN_PANEL)), "the panel's zone off the view")
	# A drag: grabbed in the middle, dropped near the bottom-left corner.
	setup.press(setup.centre())
	var bl := setup.zone_of(HudStyle.PLATE_BL).get_center()
	setup.drag(bl + Vector2(30, -20))
	assert_eq(setup.hover, HudStyle.PLATE_BL)
	setup.release(bl + Vector2(30, -20))
	assert_eq(HudStyle.moved(HudStyle.HP), HudStyle.PLATE_BL, "dropped there")
	assert_eq(HudStyle.place(HudStyle.HP), HudStyle.PLATE_BL, "and built")
	assert_false(get_tree().paused, "the fight goes on")
	assert_eq(setup.step, HudSetup.IDLE)
	# The dash: a key; then the count: a click on the corner the hearts took (one shared plate).
	for i in 600:
		if setup.step == HudSetup.PLACE:
			break
		g.run_loop.goal_clock += 0.1
		await wait_physics_frames(1)
	assert_eq(setup.piece, HudStyle.DASH)
	assert_false(setup.place_at(HudStyle.STRIP), "a strip is not a piece's place")
	assert_true(setup.place_at(HudStyle.ON_PLAYER))
	assert_eq(HudStyle.place(HudStyle.DASH), HudStyle.ON_PLAYER)
	for i in 600:
		if setup.step == HudSetup.PLACE:
			break
		g.run_loop.goal_clock += 0.1
		await wait_physics_frames(1)
	assert_eq(setup.piece, HudStyle.COUNT)
	setup.press(setup.zone_of(HudStyle.PLATE_BL).position + Vector2(4, 4))
	assert_eq(HudStyle.plates().get(HudStyle.PLATE_BL), [HudStyle.HP, HudStyle.COUNT] as Array[StringName])
	assert_true(setup.said.has(HudSetup.A_MERGED), "the AI says they share a plate")
	assert_eq(setup.step, HudSetup.IDLE)
	assert_false(get_tree().paused)
	assert_true(HudStyle.built())
	await wait_process_frames(2)
	assert_eq(cab.corners.items(HudStyle.PLATE_BL), [HudStyle.HP, HudStyle.COUNT] as Array[StringName], "drawn as one plate")


func test_the_genre_question_and_the_options_edit() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	var h := await _hosted(S8, &"path_survival")
	var cab := await _pixel(h, HudStyle.PLATE)
	var setup: HudSetup = cab.setup
	SaveGame.set_setting("reduce_flashing", true)
	assert_false(setup.genre_due(), "a tool's host: never owed")
	await wait_process_frames(4)
	assert_eq(setup.step, HudSetup.IDLE)
	setup.force = true
	assert_true(setup.genre_due(), "a live chapter with the gun's dock up and no answer yet")
	setup._genre_step(HudSetup.GENRE_WAIT_S + 0.1)
	assert_eq(setup.step, HudSetup.PLACE, "Survival: the ammo first")
	assert_eq(setup.piece, HudStyle.AMMO)
	assert_true(setup.place_at(HudStyle.PLATE_TL))
	assert_eq(setup.step, HudSetup.GENRE, "then the genre's UI")
	assert_eq(setup.places(), HudStyle.GENRE_PLACES, "two options: a strip, or in the panel")
	assert_true(get_tree().paused)
	assert_true(setup.place_at(HudStyle.STRIP))
	assert_eq(HudStyle.genre_ui(), HudStyle.STRIP)
	assert_eq(setup.step, HudSetup.IDLE)
	assert_false(get_tree().paused)
	assert_false(setup.genre_due(), "asked once")
	await wait_process_frames(2)
	assert_eq(cab.survival_dock.get_parent(), h, "the gun is a strip now")
	assert_eq(cab.corners.corner_of(HudStyle.AMMO), HudStyle.PLATE_TL)
	# Options > HUD: the tab's rows are the same settings, and its button opens the placing.
	var o := h.game.pause_menu.options
	assert_eq(OptionsScreen.TABS[4], "HUD")
	o.open(4)
	assert_eq((o.control_for("hud_genre_ui") as OptionButton).selected, 1, "the row shows the strip")
	assert_eq((o.control_for("hud_at_ammo") as OptionButton).selected, 3)
	(o.control_for("hud_layout") as OptionButton).item_selected.emit(1)
	assert_eq(HudStyle.layout(), HudStyle.TOP)
	assert_false(o._hud_move.disabled, "a cabinet game is on")
	o.close()
	setup.edit()
	assert_eq(setup.step, HudSetup.PLACE)
	var asked: Array[StringName] = [setup.piece]
	while setup.step != HudSetup.IDLE:
		assert_true(setup.keep(), "Enter keeps %s" % setup.piece)
		if setup.piece != &"":
			asked.append(setup.piece)
	assert_eq(asked, [HudStyle.HP, HudStyle.COUNT, HudStyle.DASH, HudStyle.AMMO, HudSetup.GENRE_PIECE] as Array[StringName])
	assert_eq(HudStyle.moved(HudStyle.HP), &"", "keeping moves nothing")
	assert_eq(HudStyle.genre_ui(), HudStyle.STRIP)
	assert_false(get_tree().paused)


class HudKeysProbe:
	static func none_built() -> bool:
		for p in HudStyle.PIECES:
			if HudStyle.shown(p):
				return false
		return true


## M64.1: "want to move anything?": the two keys are the kit's plates; the one under the mouse
## lights (gold), neither once the mouse leaves; a new question starts unlit.
func test_the_move_keys_light_under_the_mouse() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	var h := await _hosted(S8, &"path_survival")
	var cab := await _pixel(h, HudStyle.PLATE)
	var setup: HudSetup = cab.setup
	setup.force = true
	setup.ask_move()
	assert_eq(setup.move_hover, -1)
	var bs := setup.move_buttons()
	assert_false(bs[0].intersects(bs[1]))
	setup.hover_move(bs[1].get_center())
	assert_eq(setup.move_hover, 1, "no, lit")
	setup.hover_move(bs[0].get_center())
	assert_eq(setup.move_hover, 0, "yes, lit")
	setup.hover_move(bs[0].position - Vector2(40, 40))
	assert_eq(setup.move_hover, -1)
	setup.hover_move(bs[0].get_center())
	setup.answer_move(false)
	setup.ask_move()
	assert_eq(setup.move_hover, -1, "a new question starts unlit")
	setup.answer_move(false)
