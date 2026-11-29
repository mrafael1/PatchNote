extends GutTest
## M62b (PLAN v10 0.10.2 "Assets branch" A4-A6, 0.10.3 "HUD styles"): the HUD, in the look's
## chapter. A4 is fork_hud's row (ON THE PLAYER, PANEL, CORNER PLATE), each card the shared `hud`
## tape with its style drawn over it. A pick lands the style piece by piece (A5: health, then the
## dash or the ammo, then the count; `hud` cues) around a few enemies, then "keep it, or try
## another?": keep ends the chapter with A6's line; another brings the row back (the current style
## marked) and the new pick lands faster. FLAT at A1 asks no HUD. The style persists (the save's
## fork_hud answer) and draws in every later session; Survival's ammo goes where the dash goes.
## The answers are inputs: no hash may move for the style alone (presentation only).

const S4 := &"s1_04_level"
const S8 := &"s2_02_day_one"
const LOOK1 := &"s1_look"
const LOOK2 := &"s2_look"
const TEST_LOG := "user://m62b_test/t.jsonl"

var _was: ArtSkin


func before_each() -> void:
	_was = Skins.current
	Telemetry.log_path = TEST_LOG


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
	RunState.invincible = false
	RunState.reset(0)
	RunState.world = null
	Skins.use(_was)
	HudStyle.apply_session(&"")


func _game(id: StringName) -> Main:
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(id))
	Main.next_seed = 7
	var game: Main = load("res://main.tscn").instantiate()
	add_child_autofree(game)
	await wait_physics_frames(1)
	RunState.invincible = true
	return game


func _until_open(g: Main, frames := 600) -> int:
	for f in frames:
		if g.flow_asks.is_open():
			return f
		await wait_physics_frames(1)
	return -1


func _answer(g: Main, id: StringName) -> void:
	assert_true(g.flow_asks.answer_id(id), "%s can be picked" % id)
	await wait_physics_frames(1)


## The landing plays out: its clock jumps past the last cue, then every enemy it brought dies.
func _land_out(g: Main) -> void:
	await wait_physics_frames(2)
	g.run_loop.goal_clock += 60.0
	for i in 40:
		await wait_physics_frames(2)
		for e in get_tree().get_nodes_in_group(&"enemy"):
			if is_instance_valid(e) and not e.is_queued_for_deletion():
				var h := Component.find(e, Health) as Health
				if h != null:
					h.kill(DamageInfo.make(999.0, &"projectile", &"player"))
		if not g.look_beats.busy() and RunLoop.enemies_left() == 0:
			break
	await wait_physics_frames(2)


## Steps the goal clock to `t` seconds after `t0` and lets the due cues fire.
func _clock_to(g: Main, t0: float, t: float) -> void:
	g.run_loop.goal_clock = t0 + t
	await wait_physics_frames(3)


func _ids(list: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for c: Change in list:
		out.append(c.id)
	return out


func _lines(g: Main) -> Array[String]:
	var out: Array[String] = g.session_runner.said.duplicate()
	for l in g.session_runner.queued_lines():
		out.append(l.text)
	return out


## s1_look up to A4: Pixel picked and landed, A3 yes.
func _to_a4(g: Main) -> void:
	await _until_open(g)
	await _answer(g, &"look_pixel")
	await _land_out(g)
	await _until_open(g)
	await _answer(g, &"like_yes")
	assert_gte(await _until_open(g), 0, "A4 opens")


# --- Data -------------------------------------------------------------------------------------

func test_the_look_chapters_land_the_hud_in_order() -> void:
	for id in [LOOK1, LOOK2]:
		var s := CampaignDB.get_session(id)
		assert_eq(s.problems(), [] as Array[String], "%s is whole" % id)
		assert_true(&"fork_hud" in s.asked_forks() and &"fork_hud_keep" in s.asked_forks(), String(id))
		for again in [false, true]:
			var pieces: Array[StringName] = []
			for c in s.hud_land_cues(again):
				assert_eq(c.problem, "", c.source)
				if c.action == &"hud":
					pieces.append(c.target)
			assert_eq(pieces, HudStyle.PIECES, "%s: health, then the dash, then the count" % id)
		assert_lt(s.hud_land_cues(true).back().value, s.hud_land_cues(false).back().value, "the second landing is faster")
		assert_eq(Array(s.beats).slice(-3), ["a4_hud", "a5_hud_land", "a6_done"])
	assert_eq(CampaignDB.BEATS[CampaignDB.BEATS.find("a6_done") + 1], "g1_genre", "M63a: then the genre's G1")
	assert_true(&"dash" in CampaignDB.get_session(LOOK1).basics, "the dash piece has a dash to show")
	var keep := ChangeDB.get_fork(&"fork_hud_keep")
	assert_eq(keep.question, "keep it, or try another?")
	assert_eq(_ids(keep.changes()), [&"hud_keep", &"hud_another"] as Array[StringName], "KEEP first: the tools keep")
	for c in keep.changes():
		assert_eq(c.kind, &"like", "%s: a judgement, never shipped" % c.id)
	assert_eq(ChangeDB.get_fork(&"fork_hud").again_question, "which one, then?")
	assert_eq(CampaignDB.problems(), [] as Array[String])


func test_a_hud_cue_outside_its_grammar_is_a_problem() -> void:
	var bad := Cue.parse("at 1: hud wings")
	assert_string_contains(bad.problem, "hud takes one of")
	assert_eq(Cue.parse("at 1: hud dash").target, &"dash")
	var s: SessionDef = CampaignDB.get_session(LOOK1).duplicate()
	s.hud_land = PackedStringArray(["at 1: hud dash", "at 2: hud hp", "at 3: give laser", "kills 2: hud count"])
	var p := "\n".join(s.problems())
	assert_string_contains(p, "hud_land")
	s = CampaignDB.get_session(S4).duplicate()
	s.cues = PackedStringArray(Array(s.cues) + ["at 1: hud hp"])
	assert_string_contains("\n".join(s.problems()), "hud", "a hud cue lands a picked style (hud_land only)")


# --- HudStyle ---------------------------------------------------------------------------------

func test_hud_style_places_each_piece_per_style() -> void:
	HudStyle.apply_session(&"")
	assert_eq(HudStyle.style, HudStyle.PLAYER, "no pick: ON THE PLAYER, today's")
	for piece in HudStyle.PIECES:
		assert_true(HudStyle.shown(piece), "%s shown" % piece)
	assert_eq([HudStyle.place(HudStyle.HP), HudStyle.place(HudStyle.DASH), HudStyle.place(HudStyle.COUNT)],
			[HudStyle.ON_PLAYER, HudStyle.ON_PLAYER, HudStyle.PLATE_TL])
	HudStyle.apply_session(&"plate")
	assert_eq([HudStyle.place(HudStyle.HP), HudStyle.place(HudStyle.DASH), HudStyle.place(HudStyle.COUNT)],
			[HudStyle.PLATE_TR, HudStyle.PLATE_BR, HudStyle.PLATE_TL])
	HudStyle.apply_session(&"panel")
	assert_true(HudStyle.panel())
	for piece in HudStyle.PIECES:
		assert_eq(HudStyle.place(piece), HudStyle.IN_PANEL)
	HudStyle.apply_session(&"neon")
	assert_eq(HudStyle.style, HudStyle.PLAYER, "an unknown pick falls back")
	var v := HudStyle.version
	HudStyle.land(&"plate")
	assert_gt(HudStyle.version, v)
	for piece in HudStyle.PIECES:
		assert_eq(HudStyle.place(piece), &"", "landing: nothing built yet (%s)" % piece)
	HudStyle.reveal(HudStyle.HP)
	assert_eq(HudStyle.place(HudStyle.HP), HudStyle.PLATE_TR)
	assert_eq(HudStyle.place(HudStyle.COUNT), &"")
	HudStyle.apply_session(&"panel", true)
	assert_false(HudStyle.shown(HudStyle.HP), "held: a chapter still to ask the HUD")


# --- A4-A6 live --------------------------------------------------------------------------------

func test_a4_row_then_a5_lands_piece_by_piece_then_another_then_keep() -> void:
	SaveGame.go_inert()
	var g := await _game(LOOK1)
	assert_true(Main.hud_held(RunState.session), "the chapter asks the HUD: none built yet")
	assert_false(HudStyle.shown(HudStyle.HP))
	await _to_a4(g)
	assert_eq(g.flow_asks.fork.id, &"fork_hud")
	assert_eq(g.flow_asks.question_of(g.flow_asks.fork), "now the HUD. where should your health go?")
	assert_eq(_ids(g.flow_asks.options), [&"hud_player", &"hud_panel", &"hud_plate"] as Array[StringName])
	assert_eq(_ids(g.flow_asks.pickable()).size(), 3, "all three built")
	g.choice_row.input_delay = 0.0
	for i in 3:
		assert_true(g.choice_row.press(i))
		var tp := g.choice_row.big.tape_player
		assert_not_null(tp, "card %d plays a tape" % i)
		assert_eq(tp.tape.id, &"hud", "one shared tape")
		assert_eq(tp.hud, HudStyle.STYLES[i], "its style drawn over it")
	g.choice_row.collapse()
	# A5: PANEL lands piece by piece.
	await _answer(g, &"hud_panel")
	assert_eq(HudStyle.style, HudStyle.PANEL)
	assert_eq(g.look_beats.hud_lands, 1)
	assert_true(g.look_beats.busy(), "the HUD lands")
	var t0: float = g.look_beats._cues[0].value - 0.3
	for piece in HudStyle.PIECES:
		assert_false(HudStyle.shown(piece), "%s not built yet" % piece)
	await _clock_to(g, t0, 1.2)
	assert_true(HudStyle.shown(HudStyle.HP), "health first")
	assert_false(HudStyle.shown(HudStyle.DASH))
	await _clock_to(g, t0, 4.7)
	assert_true(HudStyle.shown(HudStyle.DASH), "then the dash")
	assert_false(HudStyle.shown(HudStyle.COUNT))
	await _clock_to(g, t0, 7.7)
	assert_true(HudStyle.shown(HudStyle.COUNT), "then the count")
	assert_true(_lines(g).has("health first."))
	assert_true(_lines(g).has("then the dash."))
	await _land_out(g)
	assert_gte(await _until_open(g), 0, "keep it, or try another?")
	assert_eq(g.flow_asks.fork.id, &"fork_hud_keep")
	await _answer(g, &"hud_another")
	assert_gte(await _until_open(g), 0, "A4 again")
	assert_eq(g.flow_asks.fork.id, &"fork_hud")
	assert_eq(g.flow_asks.question_of(g.flow_asks.fork), "which one, then?")
	assert_eq(g.flow_asks.marks()[&"hud_panel"], &"current", "the current style marked")
	await _answer(g, &"hud_player")
	assert_eq(g.look_beats.hud_lands, 2)
	assert_eq(HudStyle.style, HudStyle.PLAYER)
	assert_false(HudStyle.shown(HudStyle.HP), "built again, from nothing")
	assert_lt(g.look_beats._cues.back().value - g.look_beats._cues[0].value,
			CampaignDB.get_session(LOOK1).hud_land_cues(false).back().value - 0.3, "faster")
	await _land_out(g)
	for piece in HudStyle.PIECES:
		assert_true(HudStyle.shown(piece), "%s built" % piece)
	assert_gte(await _until_open(g), 0, "keep it, or try another? again")
	assert_eq(g.flow_asks.fork.id, &"fork_hud_keep")
	await _answer(g, &"hud_keep")
	for f in 900:
		if g.flow_over:
			break
		await wait_physics_frames(1)
	assert_true(g.flow_over, "keep ends the chapter")
	assert_eq(g.session_outcome(), &"won")
	assert_true(_lines(g).has("it's prettier. there is still no game in here."), "A6, toward S4")
	assert_false(_lines(g).has("ok. boxes it is. there is still no game in here."))
	assert_eq(_ids(g.flow_asks.shipped_picks()), [&"look_pixel", &"hud_player"] as Array[StringName],
			"the look and the last style ship, never a keep or another")
	g.flow_next()
	assert_true(SaveGame.has_shipped(&"hud_player"))
	assert_false(SaveGame.has_shipped(&"hud_panel"))
	assert_false(SaveGame.has_shipped(&"hud_keep") or SaveGame.has_shipped(&"hud_another"))
	assert_eq(CampaignDB.hud_pick(), &"player")
	assert_eq(SaveGame.campaign_beat(), "a6_done")
	assert_eq(CampaignDB.current().id, &"s1_genre", "M63a: the genre right after A6, then S4")


func test_flat_asks_no_hud_and_says_its_own_line() -> void:
	SaveGame.go_inert()
	var g := await _game(LOOK1)
	await _until_open(g)
	await _answer(g, &"look_pixel")
	await _land_out(g)
	await _until_open(g)
	await _answer(g, &"like_no")
	await _until_open(g)
	await _answer(g, &"look_flat")
	for f in 900:
		if g.flow_over:
			break
		await wait_physics_frames(1)
	assert_true(g.flow_over, "FLAT: nothing more is asked")
	assert_false(g.flow_asks.asked.any(func(a: Dictionary) -> bool: return String(a.fork).begins_with("fork_hud")),
			"no HUD asks after FLAT")
	assert_true(_lines(g).has("ok. boxes it is. there is still no game in here."))
	assert_false(_lines(g).has("it's prettier. there is still no game in here."))
	g.flow_next()
	assert_eq(CampaignDB.hud_pick(), &"", "no style: today's flat HUD")


func test_s2_look_closes_toward_s9_with_its_line() -> void:
	var s := CampaignDB.get_session(LOOK2)
	var texts: Array[String] = []
	for l in s.after_pick_lines():
		texts.append(l.text)
	assert_true(texts.has("It plays, and now it looks like a game. Back to the toys."))
	assert_true(texts.has("Still a spreadsheet, then. Fine by me. Back to the toys."), "M63a: the intro says it plays first")
	assert_eq(s.intro_lines()[0].text, "It plays. It still looks like a spreadsheet.")
	var ctx := CampaignDB.line_context(s, &"won", 0)
	ctx.shipped = ["look_pixel", "hud_plate"]
	var said := Line.passing(s.after_pick_lines(), ctx).map(func(l: Line) -> String: return l.text)
	assert_eq(said, ["It plays, and now it looks like a game. Back to the toys."])


# --- Persistence --------------------------------------------------------------------------------

func test_the_picked_style_applies_in_every_later_session() -> void:
	SaveGame.go_inert()
	SaveGame.ship(&"look_pixel", &"patch")
	SaveGame.ship(&"hud_plate", &"patch")
	assert_eq(CampaignDB.hud_pick(), &"plate")
	var g := await _game(S4)
	assert_false(Main.hud_held(RunState.session))
	assert_eq(HudStyle.style, HudStyle.PLATE, "S4 boots on the save's style")
	for piece in HudStyle.PIECES:
		assert_true(HudStyle.shown(piece), "%s built" % piece)
	assert_not_null(g)


# --- Drawing ------------------------------------------------------------------------------------

func _hosted(id: StringName, path := &"") -> GameHost:
	SaveGame.go_inert()
	if path != &"":
		assert_true(CampaignDB.answer_fork(&"fork_path", path))
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(id))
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


func test_each_style_draws_where_it_says_and_survival_ammo_goes_with_the_dash() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	var h := await _hosted(S8, &"path_survival")
	# ON THE PLAYER: the plate's count, the hearts and the ring on the player, no panel.
	var cab := await _pixel(h, HudStyle.PLAYER)
	assert_true(cab.plate.visible, "the count's plate")
	assert_false(cab.vitals.visible, "no panel")
	assert_eq(cab.corners.items(HudStyle.PLATE_TL), [HudStyle.COUNT] as Array[StringName], "the count alone top left")
	for c: StringName in [HudStyle.PLATE_TR, HudStyle.PLATE_BL, HudStyle.PLATE_BR]:
		assert_true(cab.corners.items(c).is_empty(), "no other plate (%s)" % c)
	assert_false(cab.layout.has("vitals"))
	assert_eq(cab.player_hud.rounds().kind, &"pips", "Survival's rounds ride the player")
	# CORNER PLATE: three plates, nothing but the battery on the player.
	cab = await _pixel(h, HudStyle.PLATE)
	assert_true(cab.plate.visible, "the count top left")
	assert_eq(cab.corners.items(HudStyle.PLATE_TR), [HudStyle.HP] as Array[StringName], "the hearts top right")
	var br: Array[StringName] = cab.corners.items(HudStyle.PLATE_BR)
	assert_eq(br, [HudStyle.DASH, HudStyle.AMMO] as Array[StringName], "the dash and the ammo bottom right, one plate")
	assert_gt(cab.corners.plate_w(br), 2 * HudKit.PIP_STEP, "the plate is wide enough for the rounds")
	var hr: Rect2 = cab.corners.plate_rect(HudStyle.PLATE_TR)
	assert_gt(hr.position.x, cab.corners.size.x * 0.5, "on the right")
	assert_gt(cab.corners.plate_rect(HudStyle.PLATE_BR).position.y, cab.corners.size.y * 0.5, "at the bottom")
	# PANEL: the deck makes room; nothing on the view.
	cab = await _pixel(h, HudStyle.PANEL)
	assert_true(cab.layout.has("vitals"), "the layout made the panel's room")
	assert_lt(cab.layout.cap.size.x, CabinetLayout.layout_for(Vector2(1600, 900)).cap.size.x, "the caption narrower")
	assert_true(cab.vitals.visible and cab.vitals.shown())
	assert_false(cab.plate.visible, "no plate on the view")
	assert_false(cab.corners.visible)
	var v: Rect2 = cab.layout.vitals
	var dock_x := CabinetLayout.DECK.position.x + 513.0
	assert_lt(CabinetLayout.VITALS.end.x, dock_x, "left of the dock")
	assert_gt(CabinetLayout.VITALS.position.x, CabinetLayout.CAPTION_PANEL.end.x, "right of the caption")
	assert_gt(v.size.x, 0.0)
	# Back to ON THE PLAYER: the deck is the caption's again.
	cab = await _pixel(h, HudStyle.PLAYER)
	assert_false(cab.layout.has("vitals"))
	await wait_process_frames(2)   # every style draws without an engine error


func test_a_piece_not_landed_is_not_drawn() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	var h := await _hosted(S4)
	var cab := await _pixel(h, HudStyle.PLATE)
	HudStyle.land(HudStyle.PLATE)
	cab.refresh()
	await wait_process_frames(2)
	assert_false(cab.plate.visible, "the count not landed")
	assert_eq(cab.corners.corner_of(HudStyle.HP), &"")
	HudStyle.reveal(HudStyle.HP)
	await wait_process_frames(2)
	assert_eq(cab.corners.corner_of(HudStyle.HP), HudStyle.PLATE_TR, "the hearts landed")
	assert_false(cab.plate.visible)
	HudStyle.reveal(HudStyle.COUNT)
	await wait_process_frames(2)
	assert_true(cab.plate.visible, "the count landed")


# --- The tape and the row -----------------------------------------------------------------------

func test_the_hud_tape_holds_vitals_and_each_style_draws_over_it() -> void:
	var t := Tape.named(&"hud")
	assert_not_null(t)
	assert_eq(t.problems(), [] as Array[String])
	assert_true(t.has_vitals())
	var v := t.vitals_at(0)
	assert_eq(int(v.hp.max), 5)
	assert_true(bool(v.dash.on), "the dash is on the tape")
	assert_true(bool(v.count.on), "and the count")
	var lost := false
	for f in t.frame_count():
		lost = lost or int(t.vitals_at(f).hp.hp) < int(t.vitals_at(f).hp.max)
	assert_true(lost, "a heart is lost on the tape (a mortal bot)")
	assert_eq(Tape.named(&"fight").vitals_at(0), {}, "an older tape has none")
	var broken: Tape = t.duplicate()
	broken.vitals = PackedFloat32Array([1, 2, 3])
	assert_string_contains("\n".join(broken.problems()), "vitals")
	for style in HudStyle.STYLES:
		var tp := TapePlayer.new()
		tp.tape = t
		tp.look = TapePlayer.PIXEL
		tp.hud = style
		tp.size = Vector2(640, 360)
		add_child_autofree(tp)
		await wait_process_frames(2)
		assert_gt(tp.drawn_frames, 0, "%s draws" % style)
		var parts := tp.hud_parts(Rect2(Vector2.ZERO, tp.size))
		assert_eq((parts.panel as Rect2).has_area(), style == HudStyle.PANEL, "%s: a deck strip only for PANEL" % style)


func test_the_row_fades_under_the_player_and_its_hint_reads() -> void:
	var row := ChoiceRow.new()
	add_child_autofree(row)
	await wait_process_frames(1)
	var opts: Array[Change] = []
	opts.assign(ChangeDB.get_fork(&"fork_hud").changes())
	row.open("now the HUD. where should your health go?", opts)
	await wait_process_frames(2)
	assert_gte(row._hint.get_theme_color(&"font_color").a, 0.85, "the hint reads over brick")
	var p := Node2D.new()
	add_child_autofree(p)
	row.player = p
	p.global_position = Vector2(-500, -500)
	await wait_process_frames(2)
	assert_false(row.covered())
	assert_almost_eq(row._column.modulate.a, 1.0, 0.01)
	SaveGame.set_setting("reduce_flashing", true)
	var card := row.cards[1].get_global_rect()
	p.global_position = card.get_center()
	await wait_process_frames(2)
	assert_true(row.covered(), "the player stands on a card")
	assert_almost_eq(row._column.modulate.a, ChoiceRow.FADED, 0.01, "reduce flashing: at once")
	p.global_position = Vector2(-500, -500)
	await wait_process_frames(2)
	assert_almost_eq(row._column.modulate.a, 1.0, 0.01, "back once it walks out")
	row.close()
