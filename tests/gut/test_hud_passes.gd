extends GutTest
## M64.3 (PLAN v10.1 0.11.1 decisions 4-5, 0.11.3): the HUD passes. P2 (the game HUD: the layout
## cards, then the cabinet's transform), P3 (the player HUD: life, kills and dash dragged to their
## places while the player roams, a big CONFIRM in the chat), P4 (the genre HUD: the genre's own
## pieces, each with its line, the same CONFIRM) and the last ask (IT'S PERFECT / I WANT TO REWORK
## A PART, then BASE / PLAYER / GENRE HUD). Each pass is one sim ask with one answer; where a piece
## sits is presentation. The genre's show asks P4 and the last ask at its start, its clock held.

const LOOK1 := &"s1_look"
const LOOK_LATE := &"s1_look_late"
const LOOK2 := &"s2_look"
const SHOW := &"s1_genre_show"
const TEST_LOG := "user://m64_3_test/t.jsonl"
const KEYS := ["hud_layout", "hud_at_hp", "hud_at_count", "hud_at_dash", "hud_at_ammo", "hud_genre_ui", "hud_panel_look"]

var _was: ArtSkin


func before_each() -> void:
	_was = Skins.current
	Telemetry.log_path = TEST_LOG
	SaveGame.go_inert()
	for key in KEYS:
		Settings.set_value(key, 0)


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
	SaveGame.go_inert()
	for key in KEYS:
		Settings.set_value(key, 0)
	RunState.invincible = false
	RunState.reset(0)
	RunState.world = null
	HumanInput.hud_drag = false
	Skins.use(_was)
	HudStyle.apply_session(&"")


func _quiet() -> void:
	for e in get_errors():
		if e.contains_text("Camera2D overridden to physics process mode"):
			e.handled = true


func _game(id: StringName) -> Main:
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(id))
	Main.next_seed = 7
	var game: Main = load("res://main.tscn").instantiate()
	add_child_autofree(game)
	await wait_physics_frames(1)
	return game


## A tools host around session `id` at 1600x900 (the cabinet and its HUD setup are real).
func _hosted(id: StringName) -> Array:
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(id))
	Main.next_seed = 7
	var g: Main = load("res://main.tscn").instantiate()
	var h := GameHost.host_for_tools(g)
	add_child_autofree(h)
	await wait_physics_frames(2)
	RunState.invincible = true
	h.skip_handoff()
	h.relayout(Vector2(1600, 900))
	return [g, h]


func _until_open(g: Main, frames := 600) -> int:
	for f in frames:
		if g.flow_asks.is_open():
			return f
		await wait_physics_frames(1)
	return -1


## Waits until ask `id` is the open one (an answer is applied on the next sim tick).
func _until_fork(g: Main, id: StringName, frames := 900) -> bool:
	for f in frames:
		if g.flow_asks.is_open() and g.flow_asks.fork != null and g.flow_asks.fork.id == id:
			return true
		await wait_physics_frames(1)
	return false


## M64.4: the card row opens once the AI has started its question (Main._present_ask).
func _until_row(g: Main, frames := 900) -> bool:
	for f in frames:
		if g.choice_row.is_open():
			return true
		await wait_physics_frames(1)
	return false


func _answer(g: Main, id: StringName) -> void:
	assert_true(g.flow_asks.answer_id(id), "%s can be picked" % id)
	await wait_physics_frames(1)


## The look lands to its end and the arena empties (the look chapter's A2).
func _land_out(g: Main) -> void:
	RunState.invincible = true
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


## A look chapter walked to its P2 (the look picked, landed, liked).
func _to_p2(g: Main) -> void:
	assert_gte(await _until_open(g), 0)
	await _answer(g, &"look_pixel")
	_quiet()
	await _land_out(g)
	_quiet()
	assert_gte(await _until_open(g), 0)
	await _answer(g, &"like_yes")
	assert_gte(await _until_open(g), 0)
	assert_eq(g.flow_asks.fork.id, HudBeats.BASE)


# --- The data ---------------------------------------------------------------------------------

func test_the_passes_are_asks_with_one_answer_and_ship_nothing() -> void:
	for c in ChangeDB.all:
		assert_eq(ChangeDB.problems(c), [] as Array[String], String(c.id))
	for f in ChangeDB.forks:
		assert_eq(ChangeDB.fork_problems(f), [] as Array[String], String(f.id))
	assert_eq(CampaignDB.problems(), [] as Array[String])
	# A pass with two options, or a CONFIRM that is not a pass, is a problem.
	var bad: Fork = ChangeDB.get_fork(HudBeats.PLAYER).duplicate()
	bad.options = [&"hud_player_done", &"hud_perfect"] as Array[StringName]
	assert_false(ChangeDB.fork_problems(bad).is_empty())
	bad.options = [&"look_pixel"] as Array[StringName]
	assert_false(ChangeDB.fork_problems(bad).is_empty())
	for id in [HudBeats.BASE, HudBeats.PLAYER, HudBeats.GENRE]:
		var f := ChangeDB.get_fork(id)
		assert_true(f.confirm and f.options.size() == 1, "%s: one CONFIRM" % id)
		assert_eq(f.changes()[0].kind, &"hud_pass")
		assert_eq(f.changes()[0].take.title, "CONFIRM")
	assert_true(ChangeDB.get_fork(HudBeats.PLAYER).in_chat and ChangeDB.get_fork(HudBeats.CHECK).in_chat)
	var titles: Array[String] = []
	for c in ChangeDB.get_fork(HudBeats.CHECK).changes() + ChangeDB.get_fork(HudBeats.REWORK).changes():
		titles.append(Main.chat_label(c))
	assert_eq(titles, ["IT'S PERFECT", "I WANT TO REWORK A PART", "BASE HUD", "PLAYER HUD", "GENRE HUD"] as Array[String])
	for id in [LOOK1, LOOK_LATE, LOOK2]:
		var s := CampaignDB.get_session(id)
		assert_eq(s.asked_forks(), [&"fork_look", &"fork_like", HudBeats.BASE, HudBeats.PLAYER] as Array[StringName],
				"%s: the look, then P2 and P3; no preset, no keep" % id)
		assert_true(s.hud_land.is_empty(), "%s: no preset landing" % id)
		assert_eq(s.problems(), [] as Array[String])
	var show := CampaignDB.get_session(SHOW)
	assert_eq(show.pre_forks, [HudBeats.GENRE, HudBeats.CHECK] as Array[StringName], "the show asks P4 and the last ask first")
	assert_eq(show.end_forks(), [] as Array[StringName])
	assert_eq(show.problems(), [] as Array[String])
	for s in CampaignDB.campaign.sessions:
		assert_false(&"fork_hud" in s.asked_forks() or &"fork_hud_keep" in s.asked_forks(), "%s: the presets left the flow" % s.id)
	# A hud_pass answer ships nothing (as a `like`).
	var a := FlowAsks.new()
	a.picks = [ChangeDB.get_change(&"look_pixel"), ChangeDB.get_change(&"like_yes"), ChangeDB.get_change(&"hud_base_done"),
			ChangeDB.get_change(&"hud_player_done")] as Array[Change]
	assert_eq(a.shipped_picks().map(func(c: Change) -> StringName: return c.id), [&"look_pixel"])
	a.free()


# --- The sim: tools answer each pass at their fixed tick ---------------------------------------

func test_a_tool_plays_the_look_then_p2_then_p3() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	SaveGame.ship(&"road_gameplay", &"patch")
	SaveGame.ship(&"dash_classic", &"patch")   # M64.6: an older save that played the dash's chapter (its P3 teaches none)
	SaveGame.ship(&"dashdir_move", &"patch")
	(SaveGame.campaign().done as Array).append("s1_dash")
	var g := await _game(LOOK_LATE)
	assert_eq(HudStyle.unbuilt(), [&"hp", &"count", &"dash"] as Array[StringName], "the player HUD waits for P3")
	await _to_p2(g)
	assert_true(Skins.ui_waiting(), "the frame waits for P2")
	assert_true(await _until_row(g), "no host: the pass's one card")
	await _answer(g, &"hud_base_done")
	assert_false(Skins.ui_waiting(), "P2's answer lands the frame, the chat and the mascot")
	assert_gte(await _until_open(g), 0)
	assert_eq(g.flow_asks.fork.id, HudBeats.PLAYER)
	assert_true(g.chat_ask.is_open(), "P3's CONFIRM is a chat button, not a card")
	assert_false(g.choice_row.is_open())
	assert_false(HudStyle.built())
	g.chat_ask.press(0)
	await wait_physics_frames(2)
	assert_true(HudStyle.built(), "P3's CONFIRM builds every piece")
	assert_false(g.chat_ask.is_open())
	assert_null(g.flow_asks.next_fork(), "the chapter's asks are done")
	assert_eq(g.flow_asks.shipped_picks().map(func(c: Change) -> StringName: return c.id), [&"look_pixel"])


func test_flat_skips_every_pass() -> void:
	SaveGame.ship(&"road_assets", &"patch")
	var g := await _game(LOOK1)
	# FLAT is an again card: say no to Pixel first.
	assert_gte(await _until_open(g), 0)
	await _answer(g, &"look_pixel")
	_quiet()
	await _land_out(g)
	assert_gte(await _until_open(g), 0)
	await _answer(g, &"like_no")
	assert_gte(await _until_open(g), 0)
	await _answer(g, &"look_flat")
	assert_null(g.flow_asks.next_fork(), "no look, no cabinet: no pass is asked")
	assert_eq(g.flow_asks.skipped().filter(func(id: StringName) -> bool: return id in HudBeats.FORKS).size(), HudBeats.FORKS.size())


## The show with the look and Arcade in the save.
func _show_game(path_id: StringName) -> Main:
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(SHOW))
	SaveGame.ship(&"look_pixel", &"patch")
	SaveGame.ship(path_id, &"patch")
	Main.next_seed = 7
	var game: Main = load("res://main.tscn").instantiate()
	add_child_autofree(game)
	await wait_physics_frames(1)
	return game


func test_the_show_asks_p4_and_the_last_ask_first_with_its_clock_held_and_the_rework_loop() -> void:
	var g := await _show_game(&"path_arsenal")
	assert_true(g.flow_asks.pre, "the start's asks run")
	assert_gte(await _until_open(g), 0)
	assert_eq(g.flow_asks.fork.id, HudBeats.GENRE)
	var clock := g.run_loop.goal_clock
	await wait_physics_frames(30)
	assert_eq(g.run_loop.goal_clock, clock, "the show's clock waits: no cue fires under the passes")
	assert_eq(RunLoop.enemies_left(), 0, "nothing spawns")
	await _answer(g, &"hud_genre_done")
	assert_gte(await _until_open(g), 0)
	assert_eq(g.flow_asks.fork.id, HudBeats.CHECK)
	assert_true(g.chat_ask.is_open())
	assert_eq(g.chat_ask.labels, ["IT'S PERFECT", "I WANT TO REWORK A PART"] as Array[String])
	await _answer(g, &"hud_rework")
	assert_gte(await _until_open(g), 0)
	assert_eq(g.flow_asks.fork.id, HudBeats.REWORK)
	assert_eq(g.chat_ask.labels, ["BASE HUD", "PLAYER HUD", "GENRE HUD"] as Array[String])
	await _answer(g, &"hud_rework_base")
	assert_gte(await _until_open(g), 0)
	assert_eq(g.flow_asks.fork.id, HudBeats.BASE, "the rework reopens that pass")
	await _answer(g, &"hud_base_done")
	assert_gte(await _until_open(g), 0)
	assert_eq(g.flow_asks.fork.id, HudBeats.CHECK, "then the last ask comes back")
	assert_eq(g.flow_asks.question_of(g.flow_asks.fork), ChangeDB.get_fork(HudBeats.CHECK).again_question)
	await _answer(g, &"hud_perfect")
	for i in 900:
		if not g.flow_asks.pre:
			break
		await wait_physics_frames(1)
	assert_false(g.flow_asks.pre, "the passes are over")
	await wait_physics_frames(90)
	assert_gt(g.run_loop.goal_clock, clock + 1.0, "the show plays now")
	assert_eq(g.flow_asks.shipped_picks(), [] as Array[Change])


func test_the_show_with_no_look_plays_at_once() -> void:
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(SHOW))
	SaveGame.unship(&"look_pixel")
	SaveGame.ship(&"look_flat", &"patch")
	SaveGame.ship(&"path_auto", &"patch")
	Main.next_seed = 7
	var g: Main = load("res://main.tscn").instantiate()
	add_child_autofree(g)
	await wait_physics_frames(60)
	assert_false(g.flow_asks.pre)
	assert_false(g.flow_asks.is_open())
	assert_gt(g.run_loop.goal_clock, 0.5, "FLAT: no pass, the show runs")


func test_every_drawn_look_gets_p4_and_the_last_ask() -> void:
	assert_true(HudBeats.drawn(&"pixel"))
	assert_true(HudBeats.drawn(&"minimal"), "Minimal builds the cabinet: P4 and the last ask run")
	assert_true(HudBeats.drawn(&"splat"))
	assert_false(HudBeats.drawn(&"flat"))
	assert_false(HudBeats.drawn(&""))
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(SHOW))
	SaveGame.unship(&"look_pixel")
	SaveGame.ship(&"look_minimal", &"patch")
	SaveGame.ship(&"path_auto", &"patch")
	Main.next_seed = 7
	var g: Main = load("res://main.tscn").instantiate()
	add_child_autofree(g)
	await wait_physics_frames(1)
	assert_true(g.flow_asks.pre, "Minimal: the show starts with its passes")
	assert_gte(await _until_open(g), 0)
	assert_eq(g.flow_asks.fork.id, HudBeats.GENRE)

# --- The presentation: P2's transform, P3's drag and drop ------------------------------------------

func test_p2_cards_preview_the_hud_only_and_the_pick_transforms_part_by_part() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	SaveGame.ship(&"road_gameplay", &"patch")
	SaveGame.set_setting("reduce_flashing", false)
	var gh := await _hosted(LOOK_LATE)
	var g: Main = gh[0]
	var h: GameHost = gh[1]
	assert_gte(await _until_open(g), 0)
	await _answer(g, &"look_pixel")
	_quiet()
	var cab := h.rail as CabinetFrame
	var setup: HudSetup = cab.setup
	setup.force = true
	await _land_out(g)
	_quiet()
	assert_gte(await _until_open(g), 0)
	await _answer(g, &"like_yes")
	assert_gte(await _until_open(g), 0)
	await wait_process_frames(2)
	assert_eq(setup.step, HudSetup.LAYOUT)
	assert_false(g.choice_row.is_open(), "the setup shows P2 itself")
	for c in HudSetup.layout_changes():
		assert_eq(c.take.tape, &"", "%s: no gameplay tape" % c.id)
		var card := ChoiceCard.new()
		add_child_autofree(card)
		card.setup(c, 0, true)
		assert_true(card.get_node_or_null(^"Layout") is LayoutPreview, "the layout drawn small")
		assert_null(card.tape_player)
	setup.pick_layout(2)
	await wait_process_frames(2)
	assert_eq(setup.step, HudSetup.MORPH)
	assert_true(cab.on and cab.morphing(), "the cabinet transforms")
	assert_true(g.flow_asks.is_open(), "the answer waits for the transform")
	assert_false(h.desktop.visible, "M64.13: P2 lands the frame when it opens, so the desktop is already gone")
	# One part after the other: the marquee first, the chat last.
	var started: Array[StringName] = []
	for f in 400:
		for p in CabinetFrame.MORPH_PARTS:
			if cab.morph_started(p) and not p in started:
				started.append(p)
		if not cab.morphing():
			break
		await wait_process_frames(1)
	assert_eq(started, CabinetFrame.MORPH_PARTS, "marquee, view, band, camera, chat, in order")
	assert_false(cab.morphing())
	assert_eq(cab.layout.layout, HudStyle.SIDE)
	assert_false(h.desktop.visible)
	for f in 60:
		if g.flow_asks.fork == null or g.flow_asks.fork.id != HudBeats.BASE:
			break
		await wait_physics_frames(1)
	assert_true(g.flow_asks.picks.any(func(c: Change) -> bool: return c.id == &"hud_base_done"), "then P2's one answer")


func test_p2_under_reduce_flashing_answers_at_once() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	SaveGame.ship(&"road_gameplay", &"patch")
	SaveGame.ship(&"dash_classic", &"patch")   # M64.6: an older save that played the dash's chapter (its P3 teaches none)
	SaveGame.ship(&"dashdir_move", &"patch")
	(SaveGame.campaign().done as Array).append("s1_dash")
	SaveGame.set_setting("reduce_flashing", true)
	var gh := await _hosted(LOOK_LATE)
	var g: Main = gh[0]
	var h: GameHost = gh[1]
	assert_gte(await _until_open(g), 0)
	await _answer(g, &"look_pixel")
	_quiet()
	var setup: HudSetup = (h.rail as CabinetFrame).setup
	setup.force = true
	await _land_out(g)
	_quiet()
	assert_gte(await _until_open(g), 0)
	await _answer(g, &"like_yes")
	assert_gte(await _until_open(g), 0)
	await wait_process_frames(2)
	setup.pick_layout(0)
	assert_false((h.rail as CabinetFrame).morphing(), "no transform")
	await wait_physics_frames(2)
	assert_true(g.flow_asks.picks.any(func(c: Change) -> bool: return c.id == &"hud_base_done"))
	SaveGame.set_setting("reduce_flashing", false)


func test_p3_pieces_are_dragged_while_roaming_and_confirm_shows_in_the_chat() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	SaveGame.ship(&"road_gameplay", &"patch")
	SaveGame.ship(&"dash_classic", &"patch")   # M64.6: an older save that played the dash's chapter (its P3 teaches none)
	SaveGame.ship(&"dashdir_move", &"patch")
	(SaveGame.campaign().done as Array).append("s1_dash")
	SaveGame.set_setting("reduce_flashing", true)
	var gh := await _hosted(LOOK_LATE)
	var g: Main = gh[0]
	var h: GameHost = gh[1]
	assert_gte(await _until_open(g), 0)
	await _answer(g, &"look_pixel")
	_quiet()
	var cab := h.rail as CabinetFrame
	var setup: HudSetup = cab.setup
	setup.force = true
	await _land_out(g)
	_quiet()
	assert_gte(await _until_open(g), 0)
	await _answer(g, &"like_yes")
	assert_gte(await _until_open(g), 0)
	await wait_process_frames(2)
	setup.pick_layout(0)
	assert_true(await _until_fork(g, HudBeats.PLAYER))
	await wait_process_frames(2)
	assert_eq(setup.step, HudSetup.ARRANGE)
	assert_false(setup.holding() or get_tree().paused or RunState.is_paused_except(&""), "the player roams: nothing is held")
	for f in 120:
		if setup.tray.size() == 3:
			break
		await wait_process_frames(1)
	assert_eq(setup.tray, [&"hp", &"count", &"dash"] as Array[StringName], "life, kills and dash side by side")
	assert_true(setup.said.has("your life.") and setup.said.has("your dash."))
	assert_false(g.chat_ask.is_open(), "no CONFIRM while a piece waits")
	# M64.3 fix: while the pieces wait, the panel's room is open in every layout and its zone is
	# clear of the AI's bubble (it was drawn over the full-width bubble on BOTTOM and TOP).
	var picked := HudStyle.layout()
	for id: StringName in HudStyle.LAYOUTS:
		HudStyle.set_layout(id)
		cab.refresh()
		await wait_process_frames(2)
		assert_true(cab.panel_used(), "%s: the panel's room is open while arranging" % id)
		var z := setup.zone_of(HudStyle.IN_PANEL, &"dash")
		assert_gt(z.size.x, 0.0)
		assert_false(z.intersects(cab.layout.cap as Rect2), "%s: the panel's zone is clear of the bubble" % id)
	HudStyle.set_layout(picked)
	cab.refresh()
	await wait_process_frames(2)
	# M64.5 (the flow review's G3): the room held open for a drop is a dashed "drop here", never an
	# empty plate; (h) the tray tip's box holds its whole line; (g) it never sits on the player's ring.
	var vit: Node = cab.get(&"vitals")
	assert_false(vit.call(&"holds_a_piece"), "nothing in the panel yet")
	assert_true(vit.call(&"reserved"), "a pass holds its room: drop here")
	var tip := "drag a piece where you want it (or click it, then a place)"
	var size := CabinetLayout.text_px(2, cab.s())
	var tb: Rect2 = setup.tip_box(tip, size)
	assert_lte(RailFrame.text_w(tip, RailFrame.fit(tip, size, tb.size.x - 24.0 * cab.s(), false, 9)), tb.size.x, "the tip fits its box")
	assert_false(tb.intersects(setup.zone_of(HudStyle.ON_PLAYER)), "the tip is clear of the player's ring")
	# Drag life to the top right corner, kills onto the player, dash into the panel.
	var slot: Vector2 = setup.tray_slots()[&"hp"]
	assert_eq(setup.piece_at(slot), &"hp")
	setup.pick_up(&"hp", slot)
	assert_true(setup.drop_at(HudStyle.PLATE_TR))
	setup.pick_up(&"count", setup.tray_slots()[&"count"])
	assert_true(setup.drop_at(HudStyle.ON_PLAYER))
	setup.pick_up(&"dash", setup.tray_slots()[&"dash"])
	assert_false(setup.drop_at(HudStyle.STRIP), "the strip is the genre's place, not the dash's")
	assert_true(setup.drop_at(HudStyle.IN_PANEL))
	# M64.14: the first piece in the panel asks its look first; the pass goes on after the pick.
	assert_eq(setup.step, HudSetup.LOOK, "the panel's look is asked")
	assert_false(g.chat_ask.is_open(), "no CONFIRM while the look is asked")
	setup.answer_look(0)
	assert_eq(setup.step, HudSetup.ARRANGE, "back to the pass")
	await wait_process_frames(3)
	assert_eq([HudStyle.place(&"hp"), HudStyle.place(&"count"), HudStyle.place(&"dash")],
			[HudStyle.PLATE_TR, HudStyle.ON_PLAYER, HudStyle.IN_PANEL])
	assert_true(vit.call(&"holds_a_piece"), "M64.5: the dash in it: the panel's plate")
	assert_true(g.chat_ask.is_open(), "every piece placed: the CONFIRM")
	for f in 600:
		if g.chat_ask._shown:
			break
		await wait_process_frames(1)
	assert_eq(h.terminal.ask_style, &"confirm", "drawn large")
	# M64.3 fix: while the CONFIRM is up, the AI's chatter stays out of the chat (an important line
	# still comes through); Reactions itself is untouched.
	assert_true(g.chat_ask.on_screen())
	var chatter := Line.new()
	chatter.text = "You dodge well."
	g.reactions.line_said.emit(chatter, 1)
	assert_false(g.mascot._current == chatter or g.mascot.pending_lines(0).has(chatter), "no chatter under the ask")
	var warn := Line.new()
	warn.text = "Watch out."
	g.reactions.line_said.emit(warn, 3)
	assert_true(g.mascot._current == warn or g.mascot.pending_lines(0).has(warn), "a priority 3 line still speaks")
	# The empty build-log strip is gone (no `$` row): the messages start under the header.
	var chat_view: Node = cab.get(&"chat_view")
	if chat_view != null:
		var cp: Dictionary = chat_view.call(&"parts")
		assert_eq((cp.log as Rect2).size.y, 0.0, "no `$` row: no build-log strip")
	# A placed piece can be picked up again from where it sits.
	await wait_process_frames(2)
	var box := setup.piece_box(&"hp")
	assert_gt(box.size.x, 0.0)
	assert_eq(setup.piece_at(box.get_center()), &"hp")
	setup.pick_up(&"hp", box.get_center())
	assert_false(setup.drop_at(HudStyle.PLATE_BL), "M64.10: the AI's corner (BOTTOM) takes no piece")
	setup.pick_up(&"hp", box.get_center())
	assert_true(setup.drop_at(HudStyle.PLATE_BR))
	assert_eq(HudStyle.place(&"hp"), HudStyle.PLATE_BR)
	assert_true(g.flow_asks.is_open(), "moving pieces answers nothing")
	g.chat_ask.press(0)
	await wait_physics_frames(2)
	assert_true(g.flow_asks.picks.any(func(c: Change) -> bool: return c.id == &"hud_player_done"), "CONFIRM is the answer")
	assert_eq(setup.step, HudSetup.IDLE)
	assert_true(HudStyle.built())
	assert_eq(int(Settings.get_value("hud_at_hp")), HudStyle.PLACES.find(HudStyle.PLATE_BR) + 1, "saved as the player's settings")
	SaveGame.set_setting("reduce_flashing", false)


func test_a_press_on_a_piece_is_not_a_shot() -> void:
	HumanInput.hud_drag = true
	var input := HumanInput.new()
	add_child_autofree(input)
	Input.action_press(&"shoot")
	input._physics_process(0.016)
	assert_false(input.fire)
	HumanInput.hud_drag = false
	input._physics_process(0.016)
	assert_true(input.fire)
	Input.action_release(&"shoot")


func test_p4_lines_and_places_for_each_genre() -> void:
	for kind: StringName in [&"hand", &"items", &"ammo"]:
		var pieces: Array = HudSetup.P4_PIECES[kind]
		assert_true(pieces.has(HudSetup.GENRE_PIECE), "%s: the genre's UI is placed" % kind)
		for p: StringName in pieces:
			assert_false((HudSetup.P4_LINES[kind][p] as Array).is_empty(), "%s %s says what it is for" % [kind, p])
	assert_true((HudSetup.P4_PIECES[&"ammo"] as Array).has(HudStyle.AMMO), "Survival's ammo is placed too")
	assert_ne(HudSetup.P4_LINES[&"hand"][&"genre"][0], HudSetup.P4_LINES[&"items"][&"genre"][0], "a line per path")


func test_p4_in_the_show_places_the_genre_ui_then_confirms() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	SaveGame.set_setting("reduce_flashing", true)
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(SHOW))
	SaveGame.ship(&"look_pixel", &"patch")
	SaveGame.ship(&"path_survival", &"patch")
	Main.next_seed = 7
	var g: Main = load("res://main.tscn").instantiate()
	var h := GameHost.host_for_tools(g)
	add_child_autofree(h)
	await wait_physics_frames(2)
	h.skip_handoff()
	h.relayout(Vector2(1600, 900))
	await wait_process_frames(3)
	var cab := h.rail as CabinetFrame
	assert_not_null(cab)
	assert_true(cab.on)
	cab.setup.force = true
	var setup: HudSetup = cab.setup
	assert_gte(await _until_open(g), 0)
	assert_eq(g.flow_asks.fork.id, HudBeats.GENRE)
	await wait_process_frames(2)
	assert_eq(setup.step, HudSetup.ARRANGE)
	for f in 400:
		if setup.tray.size() == 2:
			break
		await wait_process_frames(1)
	assert_eq(setup.tray, [HudSetup.GENRE_PIECE, HudStyle.AMMO] as Array[StringName], "the gun, then the ammo")
	assert_true(setup.said.has(HudSetup.P4_LINES[&"ammo"][&"genre"][0]) and setup.said.has(HudSetup.P4_LINES[&"ammo"][&"ammo"][0]))
	setup.pick_up(HudSetup.GENRE_PIECE, setup.tray_slots()[HudSetup.GENRE_PIECE])
	assert_eq(setup.places(), HudStyle.GENRE_PLACES)
	assert_true(setup.drop_at(HudStyle.STRIP))
	setup.pick_up(HudStyle.AMMO, setup.tray_slots()[HudStyle.AMMO])
	assert_eq(setup.places(), HudStyle.open_places(), "the ammo takes P3's places (M64.10: not the AI's corner)")
	assert_true(setup.drop_at(HudStyle.PLATE_TL))
	await wait_process_frames(3)
	assert_eq(HudStyle.genre_ui(), HudStyle.STRIP)
	assert_eq(HudStyle.place(HudStyle.AMMO), HudStyle.PLATE_TL)
	assert_true(g.chat_ask.is_open())
	g.chat_ask.press(0)
	assert_true(await _until_fork(g, HudBeats.CHECK), "then the last ask")
	SaveGame.set_setting("reduce_flashing", false)


## M64.4 (the flow review's T4): in the show, I WANT TO REWORK A PART -> PLAYER HUD reopens P3 (asked in
## the look's chapter, so the first time in this one) as a rework: one line (its again question, no
## "all placed?" and no second "move whatever"), every piece where it is and outlined as draggable,
## moved again, CONFIRM, then the last ask again; BASE HUD shows the layout cards again.
func test_a_rework_in_the_show_reopens_the_pass_with_its_pieces() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	SaveGame.set_setting("reduce_flashing", true)
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(SHOW))
	SaveGame.ship(&"look_pixel", &"patch")
	SaveGame.ship(&"path_arsenal", &"patch")
	SaveGame.ship(&"dash_classic", &"patch")
	Main.next_seed = 7
	var g: Main = load("res://main.tscn").instantiate()
	var h := GameHost.host_for_tools(g)
	add_child_autofree(h)
	await wait_physics_frames(2)
	h.skip_handoff()
	h.relayout(Vector2(1600, 900))
	await wait_process_frames(3)
	var cab := h.rail as CabinetFrame
	assert_not_null(cab)
	var setup: HudSetup = cab.setup
	setup.force = true
	HudStyle.build_all()   # P3 was confirmed in the look's chapter
	HudStyle.set_place(&"hp", HudStyle.PLATE_TR)
	assert_true(await _until_fork(g, HudBeats.GENRE))
	await wait_process_frames(2)
	for f in 400:
		if setup.tray.size() == 1:
			break
		await wait_process_frames(1)
	setup.pick_up(HudSetup.GENRE_PIECE, setup.tray_slots()[HudSetup.GENRE_PIECE])
	assert_true(setup.drop_at(HudStyle.STRIP))
	await wait_process_frames(3)
	g.chat_ask.press(0)
	assert_true(await _until_fork(g, HudBeats.CHECK))
	await _answer(g, &"hud_rework")
	assert_true(await _until_fork(g, HudBeats.REWORK))
	await _answer(g, &"hud_rework_player")
	assert_true(await _until_fork(g, HudBeats.PLAYER), "the rework reopens P3")
	var fork := ChangeDB.get_fork(HudBeats.PLAYER)
	assert_true(g.flow_asks.is_rework(HudBeats.PLAYER), "a rework, though P3 was never asked in this chapter")
	assert_eq(g.flow_asks.question_of(g.flow_asks.fork), fork.again_question, "its again question, not 'now your pieces'")
	var before := setup.said.size()
	await wait_process_frames(3)
	assert_eq(setup.step, HudSetup.ARRANGE)
	assert_true(setup.reworking())
	assert_eq(setup.pass_fork, HudBeats.PLAYER)
	assert_eq(setup.arranging, [&"hp", &"count", &"dash"] as Array[StringName], "the dash has shipped: it is offered")
	assert_true(setup.tray.is_empty(), "the pieces stay where they are")
	for p: StringName in setup.arranging:
		assert_gt(setup.piece_box(p).size.x, 0.0, "%s is on screen, ready to be dragged" % p)
	assert_false(setup.said.slice(before).has(HudSetup.P_READY), "no 'all placed?' on a rework")
	assert_false(setup.said.slice(before).has(HudSetup.P_REWORK), "the again question says it once")
	assert_true(g.chat_ask.is_open(), "its CONFIRM is up")
	var box := setup.piece_box(&"hp")
	assert_eq(setup.piece_at(box.get_center()), &"hp")
	setup.pick_up(&"hp", box.get_center())
	assert_true(setup.drop_at(HudStyle.PLATE_BR))
	assert_eq(HudStyle.place(&"hp"), HudStyle.PLATE_BR, "moved again")
	g.chat_ask.press(0)
	assert_true(await _until_fork(g, HudBeats.CHECK), "then the last ask comes back")
	assert_eq(g.flow_asks.question_of(g.flow_asks.fork), ChangeDB.get_fork(HudBeats.CHECK).again_question)
	await _answer(g, &"hud_rework")
	assert_true(await _until_fork(g, HudBeats.REWORK))
	await _answer(g, &"hud_rework_base")
	assert_true(await _until_fork(g, HudBeats.BASE))
	await wait_process_frames(3)
	assert_eq(setup.step, HudSetup.LAYOUT, "BASE HUD shows the layout cards")
	assert_eq(g.flow_asks.question_of(g.flow_asks.fork), ChangeDB.get_fork(HudBeats.BASE).again_question)
	SaveGame.set_setting("reduce_flashing", false)


## M64.4 (the flow review's C3): P3 offers the dash only once it has shipped; a dash that ships later
## sits by the player's life.
func test_p3_offers_the_dash_only_once_it_exists() -> void:
	RunState.carried_basics = [] as Array[StringName]
	var s := SessionDef.new()
	s.basics = [&"movement", &"shooting"] as Array[StringName]
	RunState.session = s
	assert_eq(HudSetup.player_pieces(), [&"hp", &"count"] as Array[StringName], "no dash yet: life and kills")
	s.basics.append(&"dash")
	assert_eq(HudSetup.player_pieces(), [&"hp", &"count", &"dash"] as Array[StringName])
	RunState.session = null
	var look := CampaignDB.get_session(LOOK1)
	assert_false(&"dash" in look.basics, "the assets road's look chapter comes before the dash's")
	assert_eq(CampaignDB.carried_basics(look), [] as Array[StringName])
	SaveGame.ship(&"dash_classic", &"patch")
	assert_eq(CampaignDB.carried_basics(look), [&"dash"] as Array[StringName], "a save with a dash keeps it there")


# --- The chat's buttons --------------------------------------------------------------------------

func test_chat_buttons_answer_by_click_or_number() -> void:
	var ask := ChatAsk.new()
	add_child_autofree(ask)
	var got: Array[int] = []
	ask.confirmed.connect(func(i: int) -> void: got.append(i))
	ask.open(["IT'S PERFECT", "I WANT TO REWORK A PART"] as Array[String])
	assert_eq(ask.style, &"buttons")
	var ev := InputEventAction.new()
	ev.action = &"choose_2"
	ev.pressed = true
	ask._input(ev)
	assert_eq(got, [1] as Array[int], "a number key")
	assert_true(ask.press(0))
	assert_eq(got, [1, 0] as Array[int], "a click")
	# The buttons wait under the AI's question (still unsaid); keys work at once.
	var unsaid := [true]
	ask.open(["CONFIRM"] as Array[String], true, func() -> bool: return unsaid[0])
	await wait_process_frames(2)
	assert_false(ask._shown, "the question first")
	unsaid[0] = false
	await wait_process_frames(2)
	assert_true(ask._shown, "then the buttons under it")
	assert_eq(ask.style, &"confirm")
	assert_false(ask.press(1))
	ask.close(0)
	assert_false(ask.is_open())
	var with_log := CabinetLayout.chat_parts(Rect2(0, 0, 370, 876), 3.0, 0)
	var no_log := CabinetLayout.chat_parts(Rect2(0, 0, 370, 876), 3.0, 0, true, CabinetLayout.CHAT_PILL, false)
	assert_eq((no_log.log as Rect2).size.y, 0.0, "no `$` row: the build log takes no room")
	assert_eq((no_log.messages as Rect2).position.y, (no_log.header as Rect2).end.y)
	assert_gt((no_log.messages as Rect2).size.y, (with_log.messages as Rect2).size.y)
	assert_eq(CabinetLayout.chat_parts(Rect2(0, 0, 370, 876), 3.0, 1, true, CabinetLayout.CHAT_CONFIRM).pills.size.y,
			roundf((CabinetLayout.CHAT_CONFIRM + 1) * 3.0), "the CONFIRM row is the large one")


# --- A save resumes at the pass it was in ------------------------------------------------------

func test_a_save_resumes_at_the_pass_it_was_in() -> void:
	var picks: Array[Change] = []
	for id in [&"look_pixel", &"like_no", &"look_pixel", &"like_yes", &"hud_base_done"]:
		picks.append(ChangeDB.get_change(id))
	assert_eq(Main.pass_ids(picks), ["look_pixel", "like_yes", "hud_base_done"] as Array[String])
	picks.resize(3)
	assert_eq(Main.pass_ids(picks), ["look_pixel"] as Array[String], "a look said no to is not done")
	SaveGame.set_hud_pass(LOOK_LATE, ["look_pixel", "like_yes"] as Array[String])
	var back: Variant = SaveGame.parse(JSON.parse_string(JSON.stringify(SaveGame.state())))
	assert_true(back is Dictionary)
	assert_eq((back as Dictionary).campaign.hud_pass.picks, ["look_pixel", "like_yes"])
	var bad: Dictionary = (JSON.parse_string(JSON.stringify(SaveGame.state())) as Dictionary)
	bad.campaign.hud_pass = "nope"
	var parsed: Variant = SaveGame.parse(bad)
	assert_true(parsed is Dictionary and not (parsed as Dictionary).campaign.has("hud_pass"), "a malformed key is dropped, the save loads")
	if Skins.disabled:
		return
	SaveGame.ship(&"road_gameplay", &"patch")
	SaveGame.ship(&"dash_classic", &"patch")   # M64.6: an older save that played the dash's chapter (its P3 teaches none)
	SaveGame.ship(&"dashdir_move", &"patch")
	(SaveGame.campaign().done as Array).append("s1_dash")
	var g := await _game(LOOK_LATE)
	assert_eq(g.flow_asks.picks.size(), 2, "the look's pass is restored")
	assert_true(Skins.is_on(&"player") and Skins.ui_waiting(), "the look whole, the frame still waiting for P2")
	assert_gte(await _until_open(g), 0)
	assert_eq(g.flow_asks.fork.id, HudBeats.BASE, "it resumes at P2")
	await _answer(g, &"hud_base_done")
	assert_gte(await _until_open(g), 0)
	await _answer(g, &"hud_player_done")
	CampaignDB.complete(CampaignDB.get_session(LOOK_LATE), ChangeDB.get_change(&"look_pixel"), [] as Array[Change])
	assert_false(SaveGame.campaign().has("hud_pass"), "the chapter done: nothing left to resume")
