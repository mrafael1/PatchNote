extends GutTest
## M64.16 (owner feedback 2026-12-01, twelve points): the HUD pieces' hit boxes are what is drawn; the
## bubble follows the carried camera; loose pieces fall out of the game picture; the panel fits its
## pieces; the seat can be changed again during HUD setup; Auto's XP bar sits right of the bubble on a
## bottom band; the bubble fits its sentence; the enemies come after the genre's slot; the enemies and
## the genre are dragged into the game cartridge; the tryouts play in a fixed order with no ask; an
## ask no longer opens the chat; a genre icon per path.

const S8 := &"s2_02_day_one"
const GENRE_HUD := &"s1_genre_hud"
const TEST_LOG := "user://m64_16_test/t.jsonl"
const HUD_KEYS: Array[String] = ["hud_layout", "hud_at_hp", "hud_at_count", "hud_at_dash", "hud_at_ammo", "hud_genre_ui", "hud_panel_look"]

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
	HumanInput.hud_drag = false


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


func _loose(setup: HudSetup, pieces: Array[StringName]) -> void:
	for p in pieces:
		HudStyle.hide(p)
	setup.begin_arrange(HudBeats.PLAYER, pieces)
	for i in 30:
		setup._arrange_step(0.5)


# --- 1. Hit boxes -------------------------------------------------------------------------------------

func test_a_loose_piece_is_grabbed_by_what_is_drawn() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	var h := await _hosted(S8)
	var cab := await _pixel(h, HudStyle.PLAYER)
	var setup: HudSetup = cab.setup
	_loose(setup, [HudStyle.HP, HudStyle.COUNT] as Array[StringName])
	for p: StringName in [HudStyle.HP, HudStyle.COUNT]:
		var c: Vector2 = setup.tray_slots()[p]
		var drawn := setup.ghost_size(p, 2.0)
		var box := setup.piece_box(p)
		assert_almost_eq(box.get_center(), c, Vector2(1, 1), "%s: centred on the plate" % p)
		assert_almost_eq(box.size, drawn + Vector2.ONE * 2.0 * HudSetup.GRAB * cab.s(), Vector2(1, 1), "%s: the plate plus the margin" % p)
		assert_eq(setup.piece_at(c + Vector2(drawn.x * 0.5 - 2.0, 0)), p, "%s: its edge grabs it" % p)
		assert_eq(setup.piece_at(c + Vector2(drawn.x * 0.5 + HudSetup.GRAB * cab.s() + 4.0, 0)), &"", "%s: just outside does not" % p)
	assert_lt(setup.piece_box(HudStyle.COUNT).size.x, setup.piece_box(HudStyle.HP).size.x, "the count's plate is the smaller one")
	setup.end_arrange()


func test_overlapping_boxes_give_the_nearest_piece() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	var h := await _hosted(S8)
	var cab := await _pixel(h, HudStyle.PLAYER)
	var setup: HudSetup = cab.setup
	_loose(setup, [HudStyle.HP, HudStyle.COUNT] as Array[StringName])
	var a := Vector2(700, 500)
	var b := a + Vector2(setup.ghost_size(HudStyle.HP, 2.0).x * 0.5, 0)   # the count lies over the life's right half
	setup.loose[HudStyle.HP] = {"from": a, "to": a, "t": 9.0}
	setup.loose[HudStyle.COUNT] = {"from": b, "to": b, "t": 9.0}
	assert_true(setup.piece_box(HudStyle.HP).intersects(setup.piece_box(HudStyle.COUNT)))
	assert_eq(setup.piece_at(b + Vector2(4, 0)), HudStyle.COUNT, "nearest the count: the count")
	assert_eq(setup.piece_at(a + Vector2(6, 0)), HudStyle.HP, "nearest the life: the life")
	setup.end_arrange()


func test_placed_pieces_are_grabbed_where_they_are_drawn() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	for id: StringName in [HudStyle.BOTTOM, HudStyle.SIDE]:
		_reset()
		var h := await _hosted(S8)
		HudStyle.set_layout(id)
		var cab := await _pixel(h, HudStyle.PANEL)
		var setup: HudSetup = cab.setup
		setup.begin_arrange(HudBeats.PLAYER, [HudStyle.HP, HudStyle.COUNT] as Array[StringName])
		await wait_process_frames(2)
		var g := HudSetup.GRAB * cab.s()
		for p: StringName in [HudStyle.HP, HudStyle.COUNT]:
			var slot: Rect2 = cab.vitals.call(&"piece_rect", p)
			assert_gt(slot.size.x, 0.0)
			assert_eq(setup.piece_box(p), slot.grow(g), "%s %s: its slot in the panel plus the margin" % [id, p])
			assert_eq(setup.piece_at(slot.get_center()), p)
		# On the view: around the player, each piece its own box.
		HudStyle.set_place(HudStyle.HP, HudStyle.ON_PLAYER)
		HudStyle.set_place(HudStyle.COUNT, HudStyle.ON_PLAYER)
		cab.refresh()
		await wait_process_frames(2)
		var hp := setup.piece_box(HudStyle.HP)
		var zone := setup.zone_of(HudStyle.ON_PLAYER)
		assert_lt(hp.size.y, zone.size.y * 0.5, "%s: the hearts' row, not the whole zone around the player" % id)
		assert_eq(setup.piece_at(hp.get_center()), HudStyle.HP)
		assert_eq(setup.piece_at(setup.piece_box(HudStyle.COUNT).get_center()), HudStyle.COUNT)
		setup.end_arrange()
		h.queue_free()
		await wait_process_frames(2)


# --- 3. The pieces drop out of the game ---------------------------------------------------------------

func test_loose_pieces_fall_out_of_the_game_picture() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	var h := await _hosted(S8)
	var cab := await _pixel(h, HudStyle.PLAYER)
	var setup: HudSetup = cab.setup
	HudStyle.hide(HudStyle.HP)
	HudStyle.hide(HudStyle.COUNT)
	setup.begin_arrange(HudBeats.PLAYER, [HudStyle.HP, HudStyle.COUNT] as Array[StringName])
	cab.refresh()
	await wait_process_frames(2)
	var was := setup.piece_box(HudStyle.HP).get_center()
	setup._arrange_step(HudSetup.DETACH_S + 0.05)
	assert_almost_eq(setup.tray_slots()[HudStyle.HP], was, Vector2(2, 2), "it starts where the game showed it")
	for i in 20:
		setup._arrange_step(0.5)
	var view: Rect2 = cab.layout.view
	var cabinet: Rect2 = cab.layout.frame
	for p: StringName in [HudStyle.HP, HudStyle.COUNT]:
		var box := Rect2(setup.tray_slots()[p] - setup.ghost_size(p, 2.0) * 0.5, setup.ghost_size(p, 2.0))
		assert_gt(box.position.y, view.end.y, "%s: past the arena, under the game view" % p)
		assert_almost_eq(box.end.y, cabinet.end.y - 4.0 * cab.s(), 2.0, "%s: resting on the cabinet's bottom edge" % p)
		assert_gt(box.position.x, (cab.layout.host as Rect2).end.x, "%s: clear of the AI's camera" % p)
		assert_eq(setup.piece_at(box.get_center()), p, "picked up from there")
	assert_false(setup.piece_box(HudStyle.HP).intersects(setup.piece_box(HudStyle.COUNT)), "never one on another")
	# Let go over nothing: it falls back to the floor.
	var lies: Vector2 = setup.tray_slots()[HudStyle.HP]
	setup.pick_up(HudStyle.HP, lies)
	setup.ghost = view.get_center() + Vector2(300, -200)
	setup.put_back()
	assert_almost_eq((setup.tray_slots()[HudStyle.HP] as Vector2).y, view.get_center().y - 200.0, 2.0, "let go in the air")
	for i in 10:
		setup._arrange_step(0.5)
	assert_almost_eq((setup.tray_slots()[HudStyle.HP] as Vector2).y, lies.y, 2.0, "it falls back to the floor")
	setup.end_arrange()


# --- 4. The panel fits its contents -------------------------------------------------------------------

func test_the_panel_box_is_as_big_as_what_is_in_it() -> void:
	var all: Array[StringName] = [HudStyle.HP, HudStyle.COUNT, HudStyle.DASH]
	for look: StringName in HudStyle.PANEL_LOOKS:
		for up: bool in [false, true]:
			var full: Vector2i = CabinetLayout.panel_slots(look, up, 5, all).size
			var area := {}
			for p in all:
				var one := CabinetLayout.panel_slots(look, up, 5, [p])
				var sz: Vector2i = one.size
				var slot: Rect2i = one[p]
				area[p] = sz.x * sz.y
				assert_lt(sz.x * sz.y, full.x * full.y, "%s %s: only %s is smaller than all three" % [look, up, p])
				assert_true(Rect2i(Vector2i.ZERO, sz).encloses(slot), "%s %s: %s inside its box" % [look, up, p])
				assert_gt(slot.size.x, 0)
				for q in all:
					if q != p:
						assert_eq((one[q] as Rect2i).size, Vector2i.ZERO, "%s is not in it" % q)
			for pair: Array in [[HudStyle.HP, HudStyle.DASH], [HudStyle.HP, HudStyle.COUNT], [HudStyle.COUNT, HudStyle.DASH]]:
				var two := CabinetLayout.panel_slots(look, up, 5, pair)
				var sz2: Vector2i = two.size
				assert_lte(sz2.x * sz2.y, full.x * full.y, "%s %s %s: a pair is no bigger than all" % [look, up, pair])
				assert_gte(sz2.x * sz2.y, maxi(area[pair[0]], area[pair[1]]), "%s %s %s: and no smaller than either" % [look, up, pair])
				assert_false((two[pair[0]] as Rect2i).intersects(two[pair[1]] as Rect2i), "%s %s %s: side by side" % [look, up, pair])
	# Hearts in a band: only the dash is the dash bar and its padding.
	var dash: Dictionary = CabinetLayout.panel_slots(HudStyle.HEARTS, false, 5, [HudStyle.DASH])
	assert_eq(dash.size, Vector2i((dash[HudStyle.DASH] as Rect2i).size) + Vector2i.ONE * 2 * CabinetLayout.PANEL_PAD)


func test_the_live_panel_follows_its_pieces() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	var h := await _hosted(S8)
	var cab := await _pixel(h, HudStyle.PANEL)
	await wait_process_frames(3)
	var full := (cab.layout.vitals as Rect2).size
	HudStyle.set_place(HudStyle.HP, HudStyle.ON_PLAYER)
	HudStyle.set_place(HudStyle.DASH, HudStyle.ON_PLAYER)
	cab.refresh()
	await wait_process_frames(3)
	assert_eq(cab.panel_pieces(), [HudStyle.COUNT])
	var one := (cab.layout.vitals as Rect2).size
	assert_lt(one.x, full.x, "only the count: a narrower box")
	assert_almost_eq(one, Vector2(CabinetLayout.panel_slots(HudStyle.panel_look(), false, cab.hp_room(), [HudStyle.COUNT]).size) * cab.art(), Vector2(1, 1))
	assert_true((cab.layout.deck as Rect2).encloses(cab.layout.vitals), "still inside the band")


# --- 2, 7. The bubble -----------------------------------------------------------------------------------

func test_the_bubble_follows_the_carried_camera() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	var h := await _hosted(S8)
	var cab := await _pixel(h, HudStyle.PLAYER)
	var setup: HudSetup = cab.setup
	var cap: Control = cab.cap_box
	cap.call(&"say", "first: where do i sit while you play? drag me there.")
	var seated: Rect2 = cap.call(&"full_rect")
	assert_eq(seated, cab.layout.cap, "seated: the layout's corner")
	setup.step = HudSetup.LAYOUT
	setup.cam_held = true
	setup.cam_at = Vector2(900, 400)
	var by: Rect2 = cap.call(&"full_rect")
	assert_lt(by.end.x, setup.cam_rect().position.x + 1.0, "beside the camera, on its left")
	assert_lt(absf(by.position.y - setup.cam_rect().position.y), 40.0)
	assert_eq(cap.call(&"tail_side"), &"right", "its tail toward the camera")
	setup.cam_at = Vector2(1300, 700)
	var moved: Rect2 = cap.call(&"full_rect")
	assert_gt(moved.position.x, by.position.x + 300.0, "it moves with the camera")
	setup.cam_at = Vector2(120, 300)
	var flipped: Rect2 = cap.call(&"full_rect")
	assert_gt(flipped.position.x, setup.cam_rect().end.x - 1.0, "near the left edge it flips to the camera's right")
	assert_eq(cap.call(&"tail_side"), &"left")
	assert_true(Rect2(Vector2.ZERO, Vector2(1600, 900)).encloses(cap.call(&"bubble_rect")), "always on screen")
	setup.cam_held = false
	setup.step = HudSetup.IDLE
	assert_eq(cap.call(&"full_rect"), cab.layout.cap, "seated again: back in its corner")


func test_the_bubble_is_as_big_as_its_sentence() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	var h := await _hosted(S8)
	var cab := await _pixel(h, HudStyle.PLAYER)
	var cap: Control = cab.cap_box
	var full: Rect2 = cab.layout.cap
	cap.call(&"say", "ok.")
	var small: Rect2 = cap.call(&"bubble_rect")
	cap.call(&"say", "a tank. slow, and it takes a lot of hits. shoot it from far away, and keep moving while you do. it never stops.")
	var big: Rect2 = cap.call(&"bubble_rect")
	assert_lt(small.size.x, big.size.x * 0.6, "a short line: a narrow bubble")
	assert_lt(small.size.y, big.size.y, "and a low one")
	assert_true(full.grow(1.0).encloses(small) and full.grow(1.0).encloses(big), "never past its largest box")
	assert_eq(small.end.y, full.end.y, "on the bottom band it grows up from its corner")
	assert_eq(small.position.x, full.position.x)
	var typing: Rect2 = cap.call(&"bubble_rect")
	cap.call(&"step", 0.3)
	assert_eq(cap.call(&"bubble_rect"), typing, "sized for the whole line up front: no jump while it types")
	assert_gte(small.size.x, RailFrame.text_w("ok.", cap.call(&"text_size")), "the text fits")


# --- 5. The seat, changed again ------------------------------------------------------------------------

func test_the_camera_can_be_reseated_during_a_pass() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	var h := await _hosted(S8)
	var cab := await _pixel(h, HudStyle.PLAYER)
	var setup: HudSetup = cab.setup
	SaveGame.set_setting("reduce_flashing", true)
	assert_false(setup.reseat_on(), "nothing is being set up: the camera stays")
	HudStyle.set_place(HudStyle.COUNT, HudStyle.PLATE_BR)
	setup.begin_arrange(HudBeats.PLAYER, [HudStyle.HP, HudStyle.COUNT] as Array[StringName])
	await wait_process_frames(2)
	assert_true(setup.reseat_on(), "a pass is open: the camera can be picked up")
	var host: Rect2 = cab.layout.host
	assert_true(setup.begin_reseat(host.get_center()))
	assert_true(cab.cam_hidden(), "it is in the hand: the frame draws no second camera")
	assert_true(setup.cam_in_hand())
	var view: Rect2 = cab.layout.view
	setup.cam_at = Vector2(view.get_center().x, view.position.y + 20.0)
	assert_eq(setup.seat_at(setup.cam_at), HudStyle.TOP)
	assert_true(setup.end_reseat(HudStyle.TOP), "dropped on another edge: the border goes there")
	await wait_process_frames(3)
	assert_eq(HudStyle.layout(), HudStyle.TOP)
	assert_eq(cab.layout.layout, HudStyle.TOP)
	assert_eq(setup.step, HudSetup.ARRANGE, "the pass goes on")
	assert_false(cab.cam_hidden())
	assert_true(setup.said.has(HudSetup.LAYOUT_LINE[HudStyle.TOP]))
	# The placed pieces adapt: the AI's corner stays free.
	HudStyle.set_place(HudStyle.COUNT, HudStyle.PLATE_BR)
	assert_true(setup.begin_reseat((cab.layout.host as Rect2).get_center()))
	assert_true(setup.end_reseat(HudStyle.SIDE))
	await wait_process_frames(3)
	HudStyle.set_place(HudStyle.COUNT, HudStyle.PLATE_TR)
	assert_ne(HudStyle.assigned(HudStyle.COUNT), HudStyle.blocked(), "never in the AI's corner")
	# The same edge, or nowhere: nothing changes.
	assert_true(setup.begin_reseat((cab.layout.host as Rect2).get_center()))
	assert_false(setup.end_reseat(HudStyle.SIDE))
	assert_true(setup.begin_reseat((cab.layout.host as Rect2).get_center()))
	assert_false(setup.end_reseat(&""))
	assert_eq(HudStyle.layout(), HudStyle.SIDE)
	setup.end_arrange()
	assert_false(setup.reseat_on(), "the pass closed")


# --- 6. Auto's XP bar on a bottom band -----------------------------------------------------------------

func test_autos_xp_bar_sits_right_of_the_bubble_on_a_bottom_band() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	var h := await _hosted(S8, &"path_auto")
	var cab := await _pixel(h, HudStyle.PLAYER)
	HudStyle.set_genre_ui(HudStyle.STRIP)
	cab.refresh()
	await wait_process_frames(3)
	assert_eq(cab.path_kind(), &"items")
	assert_eq(cab.strip_room(), 0.0, "the bar adds no height over the band: the bubble is not lifted")
	var cap: Rect2 = cab.layout.cap
	var plain := CabinetLayout.layout_for(Vector2(1600, 900), false, HudStyle.BOTTOM)
	assert_eq(cap, plain.cap, "the bubble where it is with no genre")
	var bar: Rect2 = cab.xp.rects().bar
	assert_gte(bar.position.x, cap.end.x, "the bar starts right of the bubble")
	assert_lte(bar.end.x, (cab.layout.view as Rect2).end.x)
	assert_gt(bar.size.x, 300.0)
	assert_true((cab.layout.view as Rect2).encloses(bar), "on the view's bottom edge")
	HudStyle.set_layout(HudStyle.TOP)
	cab.refresh()
	await wait_process_frames(3)
	assert_almost_eq((cab.xp.rects().bar as Rect2).position.x, (cab.layout.view as Rect2).position.x + CabinetXp.BAR.position.x * cab.art(), 1.0,
			"on another layout the bubble is elsewhere: the whole bar")


# --- 8, 10. The order -----------------------------------------------------------------------------------

func test_the_enemies_come_after_the_genres_slot() -> void:
	SaveGame.go_inert()
	var order: Array[StringName] = []
	var s := CampaignDB.get_session(&"s1_look")
	for i in 5:
		s = CampaignDB.next_after(s)
		order.append(s.id)
		var done: Array = SaveGame.campaign().done
		done.append(String(s.id))
		if s.id == &"s1_enemies":
			SaveGame.ship(&"enemy_tank", GameVersion.PATCH)
	assert_eq(order, [&"s1_genre_hud", &"s1_enemies", &"s1_explore", &"s1_tryout_1", &"s1_tryout_2"] as Array[StringName])


func test_a_save_that_played_its_enemies_first_still_gets_the_slot() -> void:
	SaveGame.go_inert()
	var done: Array = SaveGame.campaign().done
	for id: String in ["s1_look", "s1_enemies"]:
		done.append(id)
	SaveGame.ship(&"enemy_tank", GameVersion.PATCH)
	assert_eq(CampaignDB.road_first(), SessionDef.NEWCOMER)
	assert_eq(CampaignDB.next_after(CampaignDB.get_session(&"s1_enemies")).id, &"s1_genre_hud", "an M64.15 save at its enemies: the slot next")
	done.append("s1_genre_hud")
	assert_eq(CampaignDB.next_after(CampaignDB.get_session(&"s1_genre_hud")).id, &"s1_explore", "then on, the enemies not replayed")


func test_the_tryouts_play_in_a_fixed_order_with_no_ask() -> void:
	var f := ChangeDB.get_fork(&"fork_tryout")
	var ids: Array[StringName] = []
	for c in f.placing_order():
		ids.append(c.id)
	assert_eq(ids, [&"try_arsenal", &"try_survival", &"try_auto"] as Array[StringName])
	var h := await _hosted(&"s1_explore")
	var g: Main = h.game
	var opened: Array[StringName] = []
	g.flow_asks.ask_opened.connect(func(fk: Fork) -> void: opened.append(fk.id))
	for i in 1500:
		await wait_physics_frames(1)
		if g.flow_asks.state == FlowAsks.DONE or not g.flow_asks.picks.is_empty():
			break
	assert_eq(g.flow_asks.picks.size(), 1, "the first place is taken by itself")
	assert_eq(g.flow_asks.picks[0].id, &"try_arsenal", "arcade first")
	assert_false(opened.has(&"fork_tryout"), "nothing was asked")
	assert_false(g.choice_row.is_open())
	assert_false(g.cartridge_pick.is_open())
	# The second place: survival, and auto follows by itself.
	SaveGame.ship(&"try_arsenal", GameVersion.PATCH)
	assert_eq(f.unplaced()[0].id, &"try_survival")
	assert_true(CampaignDB.answer_fork(&"fork_tryout", f.unplaced()[0].id))
	var placed: Array[StringName] = []
	for c in f.answers_in_order():
		placed.append(c.id)
	assert_eq(placed, [&"try_arsenal", &"try_survival", &"try_auto"] as Array[StringName], "ARCADE, SURVIVAL, AUTO")
	for id: StringName in [&"s1_explore", &"s1_tryout_1", &"s1_tryout_2"]:
		assert_ne(CampaignDB.get_session(id).fork, &"fork_path")


# --- 9, 12. The cartridge --------------------------------------------------------------------------------

func _cartridge(fork_id: StringName) -> CartridgePick:
	var c := CartridgePick.new()
	add_child_autofree(c)
	c.input_delay = 0.0
	var f := ChangeDB.get_fork(fork_id)
	c.open(f.question, f.changes(), {}, f.many)
	return c


func test_enemies_are_dragged_into_the_cartridge() -> void:
	var c := _cartridge(&"fork_enemy")
	var got: Array = []
	c.confirmed.connect(func(list: Array[int]) -> void: got.append(list))
	assert_true(c.many)
	assert_eq(c.options.size(), 3)
	assert_false(c.can_confirm(), "nothing in: no confirm")
	assert_false(c.confirm())
	var cart := c.cartridge_rect()
	for i in 3:
		assert_false(cart.grow(20.0).has_point(c.home(i)), "loose, outside the cartridge")
		assert_eq(c.piece_at(c.home(i)), i, "each one is grabbed where it lies")
		assert_ne(c.line_of(i), "", "a line on hover")
	assert_eq([CartridgePick.art_id(c.options[0]), CartridgePick.art_id(c.options[1]), CartridgePick.art_id(c.options[2])],
			[&"tank", &"bomber", &"lancer"], "their own art")
	assert_true(c.drop(2, cart.get_center()), "dropped on the cartridge")
	assert_true(c.inside[2])
	assert_true(c.can_confirm())
	assert_true(c.drop(0, cart.get_center() + Vector2(10, 10)))
	assert_eq(c.picked_indices(), [0, 2] as Array[int], "any number, in option order")
	assert_ne(c.slot(0), c.slot(2), "each in its own slot")
	assert_true(c.drop(2, c.home(2)), "dragged back out")
	assert_eq(c.picked_indices(), [0] as Array[int])
	assert_true(c.toggle(1), "the 2 key puts the bomber in")
	assert_true(c.toggle(1), "and takes it out")
	assert_true(c.toggle(1))
	assert_true(c.confirm())
	assert_eq(got, [[0, 1] as Array[int]])
	assert_false(c.confirm(), "once")
	assert_false(c.toggle(0), "nothing moves after the confirm")


func test_one_genre_goes_in_the_cartridge_and_another_swaps_it() -> void:
	var c := _cartridge(&"fork_path")
	var got: Array = []
	c.confirmed.connect(func(list: Array[int]) -> void: got.append(list))
	assert_false(c.many)
	var cart := c.cartridge_rect()
	assert_true(c.drop(0, cart.get_center()))
	assert_true(c.drop(2, cart.get_center()), "another one dropped")
	assert_eq(c.picked_indices(), [2] as Array[int], "exactly one: it swapped")
	assert_true(c.toggle(1), "the 2 key swaps too")
	assert_eq(c.picked_indices(), [1] as Array[int])
	SaveGame.set_setting("reduce_flashing", true)
	assert_true(c.toggle(0))
	assert_eq(c.at[0], c.slot(0), "reduce flashing: it is there at once")
	assert_eq(c.at[1], c.home(1), "and the other back where it lay")
	assert_true(c.confirm())
	assert_eq(got, [[0] as Array[int]])
	for i in 3:
		assert_true(CartridgePick.art_id(c.options[i]) in PickArt.GENRES, "a genre icon each")


func test_the_cartridge_answers_the_same_forks() -> void:
	for fork_id: StringName in [&"fork_enemy", &"fork_path"]:
		assert_true(ChangeDB.get_fork(fork_id).cartridge, "%s" % fork_id)
	assert_false(ChangeDB.get_fork(&"fork_look").cartridge)
	var h := await _hosted(&"s1_enemies")
	var g: Main = h.game
	assert_true(g.uses_cartridge(ChangeDB.get_fork(&"fork_enemy")), "the newcomer's road: the cartridge")
	for i in 3000:
		await wait_physics_frames(1)
		for e in get_tree().get_nodes_in_group(&"enemy"):
			if is_instance_valid(e) and not e.is_queued_for_deletion():
				var hl := Component.find(e, Health) as Health
				if hl != null and not hl.dead:
					hl.kill(DamageInfo.make(999.0, &"projectile", &"player"))
		if g.flow_asks.is_open():
			break
	assert_true(g.flow_asks.is_open(), "the enemies' ask opened")
	assert_eq(g.flow_asks.fork.id, &"fork_enemy")
	g._open_row(g.flow_asks.fork)
	assert_true(g.cartridge_pick.is_open(), "it shows as the cartridge")
	assert_false(g.choice_row.is_open(), "no card row")
	g.cartridge_pick.input_delay = 0.0
	assert_true(g.cartridge_pick.toggle(0))
	assert_true(g.cartridge_pick.toggle(2))
	assert_true(g.cartridge_pick.confirm())
	await wait_physics_frames(3)
	var ids: Array[StringName] = []
	for c in g.flow_asks.picks:
		ids.append(c.id)
	assert_eq(ids, [&"enemy_tank", &"enemy_lancer"] as Array[StringName], "the same fork, both picks")
	assert_false(g.cartridge_pick.is_open(), "closed with the answer")


func test_each_genre_icon_and_the_cartridge_draw_in_every_look() -> void:
	var ci := Control.new()
	add_child_autofree(ci)
	var drawn := [0]
	ci.draw.connect(func() -> void:
		for lk: StringName in [PickArt.PIXEL, PickArt.MINIMAL, PickArt.SPLAT, PickArt.OFF]:
			PickArt.draw_cartridge(ci, lk, Rect2(10, 10, 250, 190), true)
			for id in PickArt.GENRES:
				PickArt.draw_genre(ci, lk, id, Vector2(100, 100), 38.0, 1.3)
				drawn[0] += 1)
	ci.queue_redraw()
	await wait_process_frames(3)
	assert_eq(drawn[0] % 12, 0)
	assert_gt(drawn[0], 0, "three icons in four looks")
	assert_eq(PickArt.GENRES, [&"arsenal", &"survival", &"auto"] as Array[StringName])
	var parts := PickArt.cartridge_parts(Rect2(10, 10, 250, 190))
	assert_true(Rect2(10, 10, 250, 190).encloses(parts.label), "the label the picks sit on is inside the cartridge")


# --- 11. The chat stays on its tab -----------------------------------------------------------------------

func test_an_ask_does_not_open_the_chat_and_its_buttons_are_in_the_view() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	SaveGame.set_setting("reduce_flashing", true)
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(GENRE_HUD))
	SaveGame.ship(&"look_pixel", &"patch")
	Main.next_seed = 7
	var g: Main = load("res://main.tscn").instantiate()
	var h := GameHost.host_for_tools(g)
	add_child_autofree(h)
	await wait_physics_frames(2)
	h.skip_handoff()
	h.relayout(Vector2(1600, 900))
	await wait_process_frames(3)
	for e in get_errors():
		if e.contains_text("Camera2D overridden to physics process mode"):
			e.handled = true
	var cab := h.rail as CabinetFrame
	var setup: HudSetup = cab.setup
	setup.force = true
	for f in 1500:
		if g.flow_asks.is_open():
			break
		await wait_physics_frames(1)
	assert_true(g.flow_asks.is_open(), "the slot's pass is asked")
	for f in 400:
		if setup.tray.size() == 1:
			break
		await wait_process_frames(1)
	setup.pick_up(HudSetup.GENRE_PIECE, setup.tray_slots()[HudSetup.GENRE_PIECE])
	assert_true(setup.drop_at(HudStyle.STRIP))
	for i in 900:
		await wait_physics_frames(1)
		cab._chat_step(0.1)
		if cab.view_asks.call(&"shown"):
			break
	assert_true(g.chat_ask.is_open(), "placed: the CONFIRM is asked")
	assert_true(cab.asks_open(), "an ask is up")
	assert_false(cab.chat_wanted(), "and the chat stays on its tab")
	assert_eq(cab.chat_k, 0.0)
	var va: Control = cab.view_asks
	assert_true(va.call(&"shown"), "its CONFIRM is in the game view")
	var rs: Array = va.call(&"rects")
	assert_eq(rs.size(), 1)
	if rs.size() != 1:
		return
	assert_true((cab.layout.view as Rect2).encloses(rs[0]), "inside the view")
	assert_false((rs[0] as Rect2).intersects(cab.cap_box.call(&"bubble_rect")), "clear of the bubble, where the question is")
	# The tab still opens the chat; the buttons then live there.
	cab.tab_pressed()
	cab._chat_step(1.0)
	assert_true(cab.chat_open(), "a click on the tab opens it")
	assert_false(va.call(&"shown"))
	cab.tab_pressed()
	cab._chat_step(1.0)
	assert_false(cab.chat_open(), "and closes it")
	rs = va.call(&"rects")
	assert_eq(va.call(&"button_at", (rs[0] as Rect2).get_center()), 0)
	assert_true(va.call(&"press", 0), "a click on it answers")
	for f in 900:
		if g.flow_asks.is_open() and g.flow_asks.fork.id == HudBeats.CHECK:
			break
		await wait_physics_frames(1)
	assert_eq(g.flow_asks.fork.id, HudBeats.CHECK, "the pass is confirmed: the last ask")
