extends GutTest
## M64.14 (owner: "panels sides should differ from [on the player] and have elements integrated
## corresponding to their panel"; then "option 1: A is the best, dash bar shouldn't increase when
## health augment; option 3: B is the best; propose the 2 options to user"): the panel draws its
## pieces in one of two looks, HEARTS (rows or stacks of ten hearts, a dash bar of one size) or
## CAMCORDER (battery packs of five, a tick meter, a tape counter), flat in a band and upright in a
## column; the box follows max health; the player picks the look the first time a piece lands in the
## panel (HudSetup's LOOK step), and Options > HUD has the same row. Presentation only.

const S8 := &"s2_02_day_one"
const TEST_LOG := "user://m64_14_test/t.jsonl"
const HUD_KEYS: Array[String] = ["hud_layout", "hud_at_hp", "hud_at_count", "hud_at_dash", "hud_at_ammo", "hud_genre_ui", "hud_panel_look"]
const PIECES: Array[StringName] = [&"hp", &"dash", &"count", &"ammo"]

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
	if FileAccess.file_exists(TEST_LOG):
		DirAccess.remove_absolute(TEST_LOG)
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


func _hosted(id: StringName) -> GameHost:
	SaveGame.go_inert()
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


func _pixel(h: GameHost, style: StringName) -> CabinetFrame:
	Skins.use(Skins.pixel())
	for e in get_errors():
		if e.contains_text("Camera2D overridden to physics process mode"):
			e.handled = true
	HudStyle.apply_session(style)
	h.relayout(Vector2(1600, 900))
	var cab := h.rail as CabinetFrame
	cab.refresh()
	await wait_process_frames(2)
	return cab


# --- The setting ----------------------------------------------------------------------------------

func test_the_look_is_a_setting_hearts_until_picked() -> void:
	assert_eq(HudStyle.PANEL_LOOKS, [HudStyle.HEARTS, HudStyle.CAMCORDER] as Array[StringName])
	assert_eq(HudStyle.panel_look_picked(), &"", "not asked yet")
	assert_eq(HudStyle.panel_look(), HudStyle.HEARTS, "not asked draws the hearts")
	var k := HudStyle.key()
	HudStyle.set_panel_look(HudStyle.CAMCORDER)
	assert_eq(int(Settings.get_value("hud_panel_look")), 2)
	assert_eq(HudStyle.panel_look(), HudStyle.CAMCORDER)
	assert_ne(HudStyle.key(), k, "the cabinet relayouts on a new look")
	HudStyle.set_panel_look(&"nope")
	assert_eq(HudStyle.panel_look(), HudStyle.CAMCORDER, "an unknown look changes nothing")


# --- The geometry (pure) ----------------------------------------------------------------------------

## Shapes follow the edge: flat (wider than tall) in a band, upright (taller than wide) in a column;
## every piece inside the box; the box grows with max health; the dash keeps one size (owner).
func test_each_look_is_flat_in_a_band_upright_in_a_column_and_the_dash_never_grows() -> void:
	for look in HudStyle.PANEL_LOOKS:
		for up: bool in [false, true]:
			var tag := "%s %s" % [look, "column" if up else "band"]
			var dash5: Rect2i = CabinetLayout.panel_slots(look, up, 5)[HudStyle.DASH]
			for mx in [1, 5, 8, 10, 15, 20, 40]:
				var sl := CabinetLayout.panel_slots(look, up, mx)
				var box := Rect2i(Vector2i.ZERO, sl.size as Vector2i)
				if up:
					assert_gt(box.size.y, box.size.x, "%s %d: upright" % [tag, mx])
				else:
					assert_gt(box.size.x, box.size.y, "%s %d: flat" % [tag, mx])
				for p in PIECES:
					assert_true(box.encloses(sl[p]), "%s %d: %s inside the box" % [tag, mx, p])
				assert_eq((sl[HudStyle.DASH] as Rect2i).size, dash5.size, "%s %d: the dash keeps its size" % [tag, mx])
				var d: Rect2i = sl[HudStyle.DASH]
				if up:
					assert_gt(d.size.y, d.size.x, "%s: the dash stands up" % tag)
				else:
					assert_gt(d.size.x, d.size.y, "%s: the dash lies flat" % tag)
	# Max health grows the box: the hearts' stacks (a column), the packs (a band).
	assert_gt(CabinetLayout.panel_slots(HudStyle.HEARTS, true, 10).size.y, CabinetLayout.panel_slots(HudStyle.HEARTS, true, 5).size.y)
	assert_gt((CabinetLayout.panel_slots(HudStyle.HEARTS, false, 15)[HudStyle.HP] as Rect2i).size.y,
			(CabinetLayout.panel_slots(HudStyle.HEARTS, false, 10)[HudStyle.HP] as Rect2i).size.y, "a second row of hearts at 11")
	assert_gt(CabinetLayout.panel_slots(HudStyle.CAMCORDER, false, 15).size.x, CabinetLayout.panel_slots(HudStyle.CAMCORDER, false, 5).size.x,
			"a pack more every five")
	assert_eq(CabinetLayout.panel_slots(HudStyle.HEARTS, false, 40), CabinetLayout.panel_slots(HudStyle.HEARTS, false, 20), "room for 20 at most")


## The vitals box in every layout: off the view, in its band or column, and the path's dock after it.
func test_the_vitals_box_sits_in_its_panel_for_each_look() -> void:
	for look in HudStyle.PANEL_LOOKS:
		HudStyle.set_panel_look(look)
		for id in HudStyle.LAYOUTS:
			for mx in [5, 15]:
				var l := CabinetLayout.layout_for(Vector2(1600, 900), true, id, Vector2.ZERO, 0.0, mx)
				var tag := "%s %s %d" % [look, id, mx]
				var v: Rect2 = l.vitals
				assert_false(v.intersects(l.view), tag + ": off the view")
				assert_true((l.get("column", l.deck) as Rect2).grow(1.0).encloses(v), tag + ": in its panel")
				assert_false(v.intersects(l.host), tag + ": beside the camera")
				var want := Vector2(CabinetLayout.panel_slots(look, HudStyle.column(id), mx).size) * CabinetLayout.ART
				assert_eq(v.size, want, tag + ": the look's box")
				if not HudStyle.column(id):
					assert_gt(Vector2(l.dock_at).x, v.end.x, tag + ": the dock after the box")


# --- The live panel -----------------------------------------------------------------------------------

func test_the_live_panel_draws_the_picked_look_in_its_box() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	var h := await _hosted(S8)
	for id: StringName in [HudStyle.BOTTOM, HudStyle.SIDE]:
		HudStyle.set_layout(id)
		for look in HudStyle.PANEL_LOOKS:
			HudStyle.set_panel_look(look)
			var cab := await _pixel(h, HudStyle.PANEL)
			var tag := "%s %s" % [id, look]
			assert_true(cab.vitals.shown(), tag + ": the panel shows")
			assert_eq(cab.vitals.upright(), id == HudStyle.SIDE, tag)
			var box: Rect2 = cab.layout.vitals
			var want := Vector2(CabinetLayout.panel_slots(look, id == HudStyle.SIDE, cab.hp_room(), cab.panel_pieces()).size) * cab.art()
			assert_almost_eq(box.size, want, Vector2(1.5, 1.5), tag + ": the look's box (whole px)")
			for p: StringName in [HudStyle.HP, HudStyle.DASH, HudStyle.COUNT]:
				var r: Rect2 = cab.vitals.piece_rect(p)
				assert_true(box.grow(1.0).encloses(r), "%s: %s in the box" % [tag, p])
				assert_eq(cab.setup.piece_box(p), r.grow(HudSetup.GRAB * cab.s()), "%s: %s is picked up where it is drawn (M64.16: plus the grab margin)" % [tag, p])


# --- The question ---------------------------------------------------------------------------------------

func test_the_first_piece_in_the_panel_asks_the_look_once() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	var h := await _hosted(S8)
	var cab := await _pixel(h, HudStyle.PLAYER)
	var setup: HudSetup = cab.setup
	SaveGame.set_setting("reduce_flashing", true)
	# A tool's host: the piece goes to the panel, and nothing asks.
	setup.place_pieces([HudStyle.DASH] as Array[StringName])
	assert_true(setup.place_at(HudStyle.IN_PANEL))
	assert_eq(setup.step, HudSetup.IDLE, "a tool's host never asks the look")
	assert_false(setup.wants_look())
	assert_eq(HudStyle.panel_look_picked(), &"")
	setup.force = true
	setup.place_pieces([HudStyle.HP] as Array[StringName])
	assert_eq(setup.step, HudSetup.PLACE)
	assert_true(setup.place_at(HudStyle.IN_PANEL))
	# M64.15: no question by itself any more (the switch on the panel); the cards still open on demand.
	assert_eq(setup.step, HudSetup.IDLE, "M64.15: the first piece in the panel asks nothing")
	assert_true(setup.said.has(HudSetup.Q_SWITCH), "the AI points at the switch, once")
	assert_eq(HudStyle.panel_look_picked(), &"")
	setup.ask_look()
	assert_true(setup.holding())
	assert_true(get_tree().paused, "the fight holds while it is asked")
	assert_true(setup.said.has(HudSetup.Q_LOOK))
	var cs := setup.look_cards()
	assert_eq(cs.size(), 2)
	assert_false(cs[0].intersects(cs[1]))
	assert_true(setup.view_rect().encloses(cs[0]) and setup.view_rect().encloses(cs[1]), "over the view")
	setup.hover_look(cs[1].get_center())
	assert_eq(setup.look_hover, 1)
	setup.answer_look(1)
	assert_eq(HudStyle.panel_look(), HudStyle.CAMCORDER)
	assert_eq(setup.step, HudSetup.IDLE, "the placing goes on (nothing left: it closes)")
	assert_false(get_tree().paused)
	await wait_process_frames(2)
	var want := Vector2(CabinetLayout.panel_slots(HudStyle.CAMCORDER, false, cab.hp_room(), cab.panel_pieces()).size) * cab.art()
	assert_almost_eq((cab.layout.vitals as Rect2).size, want, Vector2(1.5, 1.5), "the panel redrew in the camera's look")
	# Asked once: the next piece in the panel goes there without the question.
	setup.place_pieces([HudStyle.COUNT] as Array[StringName])
	assert_true(setup.place_at(HudStyle.IN_PANEL))
	assert_eq(setup.step, HudSetup.IDLE)


func test_a_preset_that_fills_the_panel_asks_the_look_after_no() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	var h := await _hosted(S8)
	var cab := await _pixel(h, HudStyle.PANEL)
	var setup: HudSetup = cab.setup
	setup.force = true
	setup.ask_move()
	setup.answer_move(false)
	assert_eq(setup.step, HudSetup.IDLE, "M64.15: the PANEL preset asks nothing: the switch is on the panel")
	assert_true(setup.said.has(HudSetup.Q_SWITCH))
	setup.pick_style(0)
	assert_eq(HudStyle.panel_look_picked(), HudStyle.HEARTS, "hearts picked (no longer just the default)")
	assert_eq(setup.step, HudSetup.IDLE)
	assert_false(get_tree().paused)
	setup.ask_move()
	setup.answer_move(false)
	assert_eq(setup.step, HudSetup.IDLE, "asked once")
	# A preset with nothing in the panel never asks.
	_reset()
	HudStyle.apply_session(HudStyle.PLATE)
	setup.ask_move()
	setup.answer_move(false)
	assert_eq(setup.step, HudSetup.IDLE)


func test_the_options_have_the_look() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	var h := await _hosted(S8)
	await _pixel(h, HudStyle.PANEL)
	var o := h.game.pause_menu.options
	o.open(4)
	var row := o.control_for("hud_panel_look") as OptionButton
	assert_not_null(row)
	assert_eq(row.item_count, 3)
	row.item_selected.emit(2)
	assert_eq(HudStyle.panel_look(), HudStyle.CAMCORDER)
	o.close()
