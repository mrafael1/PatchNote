extends GutTest
## M78a (PLAN 0.17, v16 "position is the combo", owner 2026-12-04): chips that fit together link
## when their bays touch; the drag-swap moves units (only with no enemy alive); Evolve evolves
## the overclocked chip right below it; the dash belongs to the dash module highest on the
## tower; the couplers' looks and their reduce_flashing variants. Every test here fails on the
## M77f tree (no CardCombos, no GameCard.move, no drag-swap, tag pairs, a random Evolve target,
## the newest dash module owning the key).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m78a_check/runs.jsonl"

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


func after_each() -> void:
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	Telemetry.log_path = Telemetry.DEFAULT_PATH


func _boot(seed_n := 7, room := "") -> void:
	CardGame.next_stage_no = maxi(1, CardGame.next_stage_no)   # M85: stage 1, the old first stage, unless a later one is asked (the run starts at the KEY STAGE, 0)
	CardGame.next_seed = seed_n
	CardGame.next_room = room
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func _foes() -> Array[Node]:
	var out: Array[Node] = []
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not e.is_queued_for_deletion():
			out.append(e)
	return out


func _kill_all() -> void:
	for round_n in 3:
		for e in _foes():
			var h := Component.find(e, Health) as Health
			if h != null and not h.dead:
				h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))
		await wait_physics_frames(4)


## Slots `id` in bay `bay` at `state`.
func _at(id: String, bay: int, state := 0) -> CardModule:
	assert_true(game.card.slot_in(id, bay, state), "slot %s in bay %d" % [id, bay])
	return game.card.module(id)


## The tower's installs are over (its clock moved on).
func _settle() -> void:
	game.tower.time_shift += 5000
	await wait_process_frames(3)
	await wait_physics_frames(2)


## A cleared room and a settled tower: units may move.
func _ready_to_move() -> void:
	await _kill_all()
	await _settle()
	assert_true(game.can_rearrange(), "no enemy left: units may move")


## A mouse event at `ui` (art px of the frame) through the game's own input.
func _mouse(ui: Vector2, button := MOUSE_BUTTON_LEFT, pressed := true) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = game._ui.position + ui * game.k
	game._unhandled_input(ev)


func _move_to(ui: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = game._ui.position + ui * game.k
	game._unhandled_input(ev)


func _bay_ui(i: int) -> Vector2:
	return game.tower.bay_chip_at(i)


# --- the rule -----------------------------------------------------------------------------------

## M95 (colour is the boost): two touching bays link when the upper module's bottom colour is the
## lower one's top colour; the pair interactions (TABLE) work card-wide.
func test_combos_need_touching_bays_upper_over_lower() -> void:
	assert_eq(CardCombos.find(["anticipation", "auto_fire", "", ""]), [["RAPID LINK", 0, 1]])
	assert_eq(CardCombos.find(["auto_fire", "anticipation", "", ""]), [], "M95: red over violet: the order matters")
	assert_eq(CardCombos.find(["", "", "anticipation", "auto_fire"]), [["RAPID LINK", 2, 3]])
	assert_eq(CardCombos.find(["anticipation", "booster", "auto_fire", ""]), [], "bays 0 and 2 do not touch")
	assert_eq(CardCombos.find(["anticipation", "", "", "auto_fire"]), [], "bays 0 and 3 do not touch: a column")
	assert_eq(CardCombos.find(["anticipation", "", "auto_fire", ""]), [], "an empty bay between breaks it")
	assert_eq(CardCombos.find(["anticipation", "auto_fire", "evolve", "shop"]),
			[["RAPID LINK", 0, 1], ["POWER LINK", 1, 2], ["SWIFT LINK", 2, 3]], "seams top to bottom")
	assert_eq(CardCombos.links(["anticipation", "auto_fire", "booster", "path"]), [true, false, false] as Array[bool])
	# Tags are colours only: two TIME modules or two RISK modules make nothing.
	assert_eq(CardCombos.find(["slow_motion", "flask", "swarm", "timer"]), [])
	var card := GameCard.new(null, 4)
	assert_true(card.slot_in("auto_fire", 2))
	assert_true(card.slot_in("anticipation", 0))
	assert_false(card.has_combo("RAPID LINK"), "its boost needs the bays to touch")
	assert_eq(card.boost("fire_rate"), 0.0)
	assert_eq(card.neighbours(1), [0, 2] as Array[int])
	assert_eq(card.neighbours(3), [2] as Array[int])
	assert_true(card.move(2, 1), "an empty bay takes it")
	assert_eq(card.ids(), ["anticipation", "auto_fire", "", ""] as Array[String])
	assert_true(card.has_combo("RAPID LINK"))
	assert_almost_eq(card.boost("fire_rate"), 0.15, 0.0001, "RAPID LINK: +15% fire rate")
	assert_eq(card.links(), [true, false, false] as Array[bool])
	assert_false(card.move(3, 0), "an empty bay has nothing to move")
	assert_false(card.move(1, 1))


func test_a_move_keeps_state_meters_and_the_hook_order() -> void:
	await _boot()
	var slow := _at("slow_motion", 0, CardModule.OVERCLOCKED)
	var bo := _at("booster", 1, CardModule.ONE)
	var bank := _at("bank", 2)
	slow.set(&"meter", 0.37)
	bo.set(&"packs", 2)
	bank.set(&"balance", 41)
	var before := game.card.in_seq()
	var events := []
	game.card.slotted.connect(func(i: int, id: String) -> void: events.append(["in", i, id]))
	game.card.ejected.connect(func(i: int, id: String) -> void: events.append(["out", i, id]))
	assert_true(game.swap_units(0, 2))
	assert_eq(game.card.ids(), ["bank", "booster", "slow_motion", ""] as Array[String])
	assert_eq(game.card.at(2), slow, "the same module, moved")
	assert_eq(slow.slot, 2)
	assert_eq(bank.slot, 0)
	assert_eq(slow.state, CardModule.OVERCLOCKED)
	assert_almost_eq(float(slow.get(&"meter")), 0.37, 0.0001, "meters stay")
	assert_eq(int(bo.get(&"packs")), 2, "the Booster's stack stays")
	assert_eq(int(bank.get(&"balance")), 41, "the Bank keeps its bits")
	assert_eq(events, [], "a swap is not an eject (no on_eject / on_slot)")
	assert_eq(game.card.in_seq(), before, "hooks still run in slot-in order")
	assert_true(game.swap_units(1, 3), "onto an empty bay it just moves")
	assert_eq(game.card.ids(), ["bank", "", "slow_motion", "booster"] as Array[String])
	assert_eq(game.swaps, 2)


func test_the_dash_key_belongs_to_the_dash_module_highest_on_the_tower() -> void:
	await _boot()
	var tele := _at("teleport", 2)
	var slow := _at("slow_motion", 3)
	assert_eq(game.card.dash_owner(), tele, "the higher one, though slotted first")
	assert_true(bool(slow.widget_state()["asleep"]), "the other dims")
	assert_true(game.card.move(3, 0))
	assert_eq(game.card.dash_owner(), slow, "a swap picks your dash")
	assert_true(bool(tele.widget_state()["asleep"]))
	assert_false(bool(slow.widget_state()["asleep"]))


# --- the four combos ------------------------------------------------------------------------------

func test_bullet_time_refunds_a_slow_kill_card_wide() -> void:
	await _boot()
	var slow := _at("slow_motion", 0)
	_at("anticipation", 2)
	slow.set(&"held", true)
	await wait_physics_frames(2)
	assert_true(bool(slow.get(&"active")))
	slow.set(&"meter", 0.5)
	slow.on_kill(null, DamageInfo.make(1.0, &"projectile", &"player", Vector2.ZERO))
	assert_almost_eq(float(slow.get(&"meter")), 0.5 + Tuning.card_combo_bullet_refund, 0.0001, "M89: BULLET TIME works apart")
	assert_almost_eq(Tuning.card_combo_bullet_refund, 0.12, 0.0001)
	assert_eq(game.combos_fired, 1)
	assert_eq(game.card.boost("slow_meter"), 0.0, "no snap, no boost")
	game.card.move(2, 1)
	slow.set(&"meter", 0.5)
	slow.on_kill(null, DamageInfo.make(1.0, &"projectile", &"player", Vector2.ZERO))
	assert_almost_eq(float(slow.get(&"meter")), 0.5 + Tuning.card_combo_bullet_refund, 0.0001, "the same refund snapped")
	assert_eq(game.card.boost("slow_meter"), 0.0, "M95: red over violet, no link (the named pair boosts are gone)")
	assert_eq(game.combos_fired, 2)
	slow.set(&"held", false)


func test_hot_loop_turns_the_ring_card_wide() -> void:
	await _boot()
	_at("infinite_ammo", 0)
	var tr := _at("time_reload", 2)
	assert_true(game.endless)
	assert_true(bool(tr.call(&"combo")), "M89: HOT LOOP works apart")
	var w := game.loadout().current()
	w.hot_left = 0
	tr.tick(Tuning.card_combo_cycle_s + 0.01)
	assert_eq(int(tr.get(&"combo_hits")), 1, "a full turn")
	assert_gt(w.hot_left, 0, "every turn is a perfect, hot reload")
	assert_eq(game.combos_fired, 1)
	var base := float(w.value(&"damage"))
	game.card.move(2, 1)
	game.apply_boosts()
	assert_almost_eq(float(w.value(&"damage")), base, 0.0001, "M95: cyan over red, no link (OVERVOLT is gone)")


func test_fishing_bot_throws_the_hook_card_wide() -> void:
	await _boot()
	await _kill_all()
	var gr := _at("grapple", 0)
	_at("booster", 1)
	_at("auto_fire", 2)
	var foe := CardFoes.spawn("beetle", game.player.global_position + Vector2(150, 0))
	var h := Component.find(foe, Health) as Health
	h.base_max_hp = 500.0
	h.hp_ratio = 1.0
	gr.set(&"_auto_left", 100.0)
	await wait_physics_frames(20)   # the foe's spawn settles (it is not a target at once)
	gr.set(&"_auto_left", 0.0)
	gr.set(&"cooldown", 0.0)
	await wait_physics_frames(4)
	assert_eq(int(gr.get(&"auto_throws")), 1, "M89: FISHING BOT throws itself apart")
	assert_eq(game.combos_fired, 1)
	game.card.move(2, 1)
	assert_eq(game.card.boost("dash_cooldown"), 0.0, "M95: no link (REEL-IN is gone)")


func test_card_counting_deals_the_route_with_luck_card_wide() -> void:
	await _boot()
	var path := _at("path", 0)
	_at("bank", 1)   # M89: not Gold (ROULETTE ROUTE works card-wide now)
	_at("booster", 2)
	var to := -1
	for r in game.stage.rooms:
		if r.kind == StageRoom.NORMAL and r.index != game.current:
			to = r.index
			break
	assert_true(game.card.has_combo(CardCombos.CARD_COUNTING), "M89: card-wide")
	var s0 := RunState.pick_rng.state
	var got: Array = (path.call(&"draw_hand", to) as Array).duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.pick_rng.seed
	rng.state = s0
	var n := int(path.call(&"hand_size"))
	var a: Array = path.call(&"_roll", rng, n)
	var b: Array = path.call(&"_roll", rng, n)
	assert_eq(got, b if float(path.call(&"worth", b)) > float(path.call(&"worth", a)) else a, "the better of two hands")
	assert_eq(game.combos_fired, 1)
	assert_eq(game.card.boost("pack_gauge"), 0.0)
	game.card.move(2, 1)
	assert_eq(game.card.boost("pack_gauge"), 0.0, "M95: no link (STACKED DECK is gone)")


# --- Evolve: the chip right below ---------------------------------------------------------------

func test_evolve_evolves_the_overclocked_chip_below_it_and_follows_a_swap() -> void:
	await _boot()
	await _ready_to_move()
	var e := _at("evolve", 0, CardModule.OVERCLOCKED)
	var tele := _at("teleport", 1, CardModule.OVERCLOCKED)
	var flask := _at("flask", 2, CardModule.OVERCLOCKED)
	var s0 := RunState.pick_rng.state
	await wait_physics_frames(2)
	assert_true(e.evolved(), "Evolve evolves itself")
	assert_true(tele.evolved(), "and the chip right below it")
	assert_false(flask.evolved(), "only that one")
	assert_eq(RunState.pick_rng.state, s0, "no draw: the target is a position")
	assert_eq(game.tower.conduit_gap(), 0, "its conduit runs across the gap below it")
	assert_eq(game.evo_beats.keys(), ["teleport"], "the beat played for Teleport")
	await _settle()
	# The target follows a swap, silently the second time (the beat: the bay's state flash).
	var flashed: Variant = game.tower._state_at.get(1)
	assert_true(game.card.move(1, 2))
	await wait_physics_frames(2)
	assert_false(tele.evolved(), "moved away: its evolution stops")
	assert_true(flask.evolved(), "the new chip below evolves")
	assert_ne(game.tower._state_at.get(1), flashed, "Flask's first evolution: the beat")
	flashed = game.tower._state_at.get(1)
	assert_eq(game.perch.line, "FLASK EVOLVED!")
	var charges := int(flask.get(&"charges"))
	await _settle()
	game.card.move(1, 2)
	await wait_physics_frames(2)
	assert_true(tele.evolved())
	assert_false(flask.evolved())
	assert_eq(game.tower._state_at.get(1), flashed, "Teleport again: silent")
	await _settle()
	game.card.move(1, 2)
	await wait_physics_frames(2)
	assert_true(flask.evolved())
	assert_eq(game.tower._state_at.get(1), flashed, "no beat farming")
	assert_lte(int(flask.get(&"charges")), charges, "its one-shot charge is not given twice")
	assert_eq(game.evo_beats.size(), 2)
	assert_eq(RunState.pick_rng.state, s0)


func test_evolve_needs_an_overclocked_chip_below_and_has_none_in_the_bottom_bay() -> void:
	await _boot()
	var lvl := _at("level_up", 0, CardModule.OVERCLOCKED)
	var e := _at("evolve", 1, CardModule.OVERCLOCKED)
	var bo := _at("booster", 2, CardModule.PROTOTYPE)
	await wait_physics_frames(2)
	assert_false(lvl.evolved(), "above Evolve: nothing")
	# M99.1 (owner 2026-12-09): a chip below that is not overclocked is lifted one state while it
	# sits there; its own state is untouched.
	assert_eq(bo.state, CardModule.ONE, "below, prototype: works as 1.0")
	assert_eq(bo.base_state, CardModule.PROTOTYPE, "its own state stays")
	assert_false(bo.evolved(), "lifted, not evolved")
	assert_eq(e.call(&"target"), bo)
	assert_eq(game.tower.conduit_gap(), 1, "the conduit shows the lift, as for an evolution")
	assert_eq(String(e.widget_state()["mod"]), "booster", "the widget's module icon")
	game.card.move(2, 3)
	await wait_physics_frames(2)
	assert_eq(bo.state, CardModule.PROTOTYPE, "moved away: the lift drops")
	assert_eq(game.tower.conduit_gap(), -1, "no target, no conduit")
	game.card.move(1, 2)
	await wait_physics_frames(2)
	assert_eq(bo.state, CardModule.ONE, "below again: lifted again")
	assert_eq(game.card.eject(3), "booster")
	assert_eq(bo.state, CardModule.PROTOTYPE, "ejected: the floor chip keeps its own state")
	assert_eq(game.card.out_state, CardModule.PROTOTYPE)
	game.card.move(2, 3)
	await wait_physics_frames(2)
	assert_null(e.call(&"target"), "Evolve in bay 4 has no target")


## M99.1: a 1.0 chip below Evolve works as overclocked while there, is not evolved, and can still
## be upgraded; overclocked of its own, it evolves (the lift goes).
func test_evolve_lifts_a_1_0_chip_and_evolves_an_overclocked_one() -> void:
	await _boot()
	_at("evolve", 0, CardModule.OVERCLOCKED)
	var bo := _at("booster", 1, CardModule.ONE)
	await wait_physics_frames(2)
	assert_eq(bo.state, CardModule.OVERCLOCKED, "1.0 works as overclocked")
	assert_false(bo.evolved())
	assert_false(bo.maxed(), "still upgradable: its own state is 1.0")
	assert_true(1 in game.card.upgradable())
	assert_true(game.card.upgrade(1))
	await wait_physics_frames(2)
	assert_eq(bo.base_state, CardModule.OVERCLOCKED)
	assert_eq(bo.lift, 0, "overclocked of its own: no lift")
	assert_true(bo.evolved(), "evolved instead")


# --- the drag-swap ------------------------------------------------------------------------------

func test_a_grab_in_a_fight_does_nothing() -> void:
	await _boot()
	await _settle()
	_at("slow_motion", 0)
	_at("anticipation", 2)
	await _settle()
	var foe := CardFoes.spawn("beetle", game.player.global_position + Vector2(300, 0))
	await wait_physics_frames(2)
	assert_true(is_instance_valid(foe))
	assert_false(game.can_rearrange(), "an enemy is alive")
	_mouse(_bay_ui(0))
	assert_true(game.held.is_empty(), "nothing is held")
	assert_true(game.tower.lift.is_empty(), "nothing lifts")
	_move_to(_bay_ui(1))
	_mouse(_bay_ui(1), MOUSE_BUTTON_LEFT, false)
	assert_true(game.tower.hint.is_empty(), "no preview")
	assert_eq(game.card.ids(), ["slow_motion", "", "anticipation", ""] as Array[String], "nothing moved")
	await _kill_all()
	await _settle()
	_mouse(_bay_ui(2))
	assert_false(game.held.is_empty(), "the room is clear: the unit lifts")
	_move_to(_bay_ui(1))
	_mouse(_bay_ui(1), MOUSE_BUTTON_LEFT, false)
	assert_eq(game.card.ids(), ["slow_motion", "anticipation", "", ""] as Array[String], "dropped on an empty bay: moved")


func test_the_hover_preview_shows_links_made_broken_and_who_loses_one() -> void:
	await _boot()
	await _ready_to_move()
	# M95: [slow, quick-draw, flask, lucky 7]: red over red (gap 0), mint over mint (gap 2).
	_at("slow_motion", 0)
	_at("quick_draw", 1)
	_at("flask", 2)
	_at("lucky_7", 3)
	await _settle()
	assert_true(game.tower.link_shown(0) and game.tower.link_shown(2), "both jumpers seated")
	_mouse(_bay_ui(1))
	assert_eq(int(game.tower.lift.get("bay", -1)), 1, "Quick-draw's chip lifts")
	assert_eq(game.tower.lift["at"], Tower.seat_at(1) + Vector2(0, -1), "M78a.1: the chip, risen 1 px where it was")
	assert_true(game.tower.hint.is_empty(), "over its own bay: no change")
	_move_to(_bay_ui(3))
	# [slow, quick-draw, flask, lucky 7] -> [slow, lucky 7, flask, quick-draw]
	assert_eq(game.tower.hint, {"link": [1], "break": [0], "lose": [0, 1]},
		"the BITS LINK moves to gap 2 (dashes there, NO X in gap 3: it survives), the POWER LINK breaks (X), Slow motion and Quick-draw lose a link (amber)")
	assert_eq(game.tower.lift["at"], Tower.seat_at(1) + (_bay_ui(3) - _bay_ui(1)) + Vector2(0, -1), "the chip follows the pointer")
	# M78a.1: the preview sits in the gaps between the widgets and on the widgets' own edges only.
	# M83: between the widgets where they are drawn (both links stay meshed).
	var rects := game.tower.hint_rects()
	assert_eq(rects.size(), 4, "a lime ghost, an X, two amber borders")
	for r: Rect2 in rects:
		assert_lte(r.end.x, float(Tower.unit_at(0).x + KitCard.WW), "%s: nothing over the bays' bus lines and traces" % r)
		var in_gap := false
		for g in 3:
			var top := game.tower.widget_rect(g).end.y
			var bottom := game.tower.widget_rect(g + 1).position.y
			in_gap = in_gap or (r.position.y >= top and r.end.y <= bottom)
		var on_widget := false
		for b in 4:
			on_widget = on_widget or game.tower.widget_rect(b) == r
		assert_true(in_gap or on_widget, "%s: in a gap or on a widget's edge" % r)
	# Right click: it goes back, every preview clears.
	_mouse(_bay_ui(3), MOUSE_BUTTON_RIGHT)
	assert_true(game.held.is_empty())
	assert_true(game.tower.lift.is_empty())
	assert_true(game.tower.hint.is_empty())
	assert_eq(game.card.ids(), ["slow_motion", "quick_draw", "flask", "lucky_7"] as Array[String], "the layout stays")


func test_every_cancel_restores_the_layout() -> void:
	await _boot()
	await _ready_to_move()
	_at("slow_motion", 0)
	_at("anticipation", 1)
	await _settle()
	var want := game.card.ids()
	# Esc.
	_mouse(_bay_ui(0))
	_move_to(_bay_ui(2))
	assert_false(game.tower.hint.is_empty())
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	game._unhandled_input(esc)
	assert_true(game.held.is_empty() and game.tower.lift.is_empty() and game.tower.hint.is_empty(), "Esc")
	# Released outside a bay (out in the room).
	_mouse(_bay_ui(0))
	_mouse(Vector2(300, 150), MOUSE_BUTTON_LEFT, false)
	assert_true(game.held.is_empty() and game.tower.lift.is_empty(), "released in the room")
	# Released on its own bay.
	_mouse(_bay_ui(0))
	_mouse(_bay_ui(0) + Vector2(-3, 2), MOUSE_BUTTON_LEFT, false)
	assert_true(game.held.is_empty())
	# An enemy appears while it is held.
	_mouse(_bay_ui(0))
	_move_to(_bay_ui(2))
	CardFoes.spawn("beetle", game.player.global_position + Vector2(300, 0))
	await wait_process_frames(3)
	assert_true(game.held.is_empty() and game.tower.lift.is_empty() and game.tower.hint.is_empty(), "an enemy appeared")
	assert_eq(game.card.ids(), want, "never moved")


func test_the_chip_is_the_handle_and_the_widget_stays_put_unplugged() -> void:
	# M78a.1 (owner): grabbing the widget starts nothing; the chip lifts alone.
	await _boot()
	await _ready_to_move()
	_at("slow_motion", 0)
	_at("quick_draw", 1)   # M95: red over red
	await _settle()
	game.tower.time_shift += 1000   # M83: past the POWER LINK's snap: the two rest meshed
	await wait_process_frames(2)
	_mouse(Tower.unit_at(0) + Vector2(20, 20))
	assert_true(game.held.is_empty(), "a press on the widget takes nothing")
	assert_true(game.tower.lift.is_empty())
	_mouse(Tower.unit_at(0) + Vector2(20, 20), MOUSE_BUTTON_LEFT, false)
	assert_false(game.grab(0, Tower.unit_at(0) + Vector2(30, 10)))
	assert_true(Tower.chip_rect(0).has_point(_bay_ui(0)))
	_mouse(_bay_ui(0))
	assert_false(game.held.is_empty(), "a press on the chip takes it")
	var v := game.tower.unit_view(0)
	var home: Vector2 = game.tower.widget_at(0)
	assert_eq(home, Tower.unit_at(0) + Vector2(0, 3), "M83: meshed with Quick-draw, 3 px down (M97)")
	assert_eq(v["widget"], home, "the widget stays where it is")
	assert_true(bool(v["dim"]), "unplugged: dimmed")
	assert_eq(v["chip"], Tower.seat_at(0) + Vector2(0, -1), "only the chip rises, 1 px")
	_move_to(_bay_ui(2) + Vector2(3.4, 1.6))
	v = game.tower.unit_view(0)
	assert_eq(v["widget"], home, "still there while the chip travels")
	assert_eq(v["chip"], (v["chip"] as Vector2).round(), "whole pixels")
	assert_false(bool(game.tower.unit_view(1)["dim"]), "the others stay lit")
	_mouse(_bay_ui(2) + Vector2(3.4, 1.6), MOUSE_BUTTON_RIGHT)
	assert_false(bool(game.tower.unit_view(0)["dim"]), "cancelled: plugged in again")
	assert_false(game.tower.busy(), "a cancel plays nothing")


func test_the_drop_plays_the_install_on_both_bays_and_locks_the_drag_until_settled() -> void:
	await _boot()
	await _ready_to_move()
	var slow := _at("slow_motion", 0)
	var bo := _at("booster", 1, CardModule.ONE)
	var anti := _at("quick_draw", 2)   # M95: red under Slow motion's red
	await _settle()
	bo.set(&"packs", 2)
	slow.set(&"meter", 0.4)
	var installs := game.installs
	var events := []
	game.card.slotted.connect(func(i: int, id: String) -> void: events.append(["in", i, id]))
	game.card.ejected.connect(func(i: int, id: String) -> void: events.append(["out", i, id]))
	var fly := game.sound.count_of(&"inst_fly")
	var seats := game.sound.count_of(&"inst_seat")
	var seq := [slow.seq, bo.seq, anti.seq]
	assert_false(game.tower.link_shown(0))
	var until := Time.get_ticks_msec() + 150   # past the sounds' same-key gap (wall clock)
	while Time.get_ticks_msec() < until:
		await wait_process_frames(1)
	_mouse(_bay_ui(2))
	_move_to(_bay_ui(1) + Vector2(0, 3))
	_mouse(_bay_ui(1) + Vector2(0, 3), MOUSE_BUTTON_LEFT, false)
	assert_eq(game.card.ids(), ["slow_motion", "quick_draw", "booster", ""] as Array[String], "they traded places")
	assert_eq(game.tower.phase_of(1), "fly", "the dropped chip flies into its new bay")
	assert_eq(game.tower.phase_of(2), "fly", "the other flies from its old bay")
	assert_true(game.tower.reinstalling(1) and game.tower.reinstalling(2))
	assert_false(game.tower.reinstalling(0))
	assert_eq(game.tower._anims[1]["from"], Tower.seat_at(2) + (_bay_ui(1) + Vector2(0, 3) - _bay_ui(2)) + Vector2(0, -1), "from where it was dropped")
	assert_eq(game.tower._anims[2]["from"], Tower.seat_at(1))
	assert_false(game.grab(0, _bay_ui(0)), "no new grab mid-install")
	_mouse(_bay_ui(0))
	assert_true(game.held.is_empty())
	await wait_process_frames(2)
	# The install's score (two landings at once are heard once: same-key bursts are rate-limited).
	assert_eq(game.sound.count_of(&"inst_fly"), fly + 1, "the install's score")
	game.tower.time_shift += int(Tower.FLY * 1000.0) + 10
	await wait_process_frames(2)
	assert_eq(game.tower.phase_of(1), "seat")
	assert_eq(game.sound.count_of(&"inst_seat"), seats + 1, "the seat's snap")
	assert_true(game.tower._anims[1]["seated"] and game.tower._anims[2]["seated"], "both seat")
	assert_eq(game.installs, installs, "a landing installs nothing")
	game.tower.time_shift += int((Tower.PANELS_AT - Tower.FLY) * 1000.0) + 20
	await wait_process_frames(2)
	assert_eq(game.tower.phase_of(2), "build", "the widget powers up in its new bay")
	assert_false(game.tower.link_shown(0), "the jumper waits for both installs")
	assert_true(game.tower.busy())
	game.tower.time_shift += int(Tower.IN_TIME * 1000.0)
	await wait_process_frames(3)
	assert_false(game.tower.busy(), "settled")
	assert_true(game.tower.link_shown(0), "then the new jumper meets")
	assert_eq(game.tower.gap_state(0), "charge", "M83: the snap starts")
	assert_eq(game.sound.count_of(&"link_click"), 0, "M83: the click waits for the slam")
	game.tower.time_shift += int(Tower.SLAM_AT * 1000.0) + 5
	await wait_process_frames(2)
	assert_eq(game.sound.count_of(&"link_click"), 1, "the relay click on the slam")
	assert_eq(events, [], "no on_slot / on_eject")
	assert_eq([slow.seq, bo.seq, anti.seq], seq, "seq kept")
	assert_eq(int(bo.get(&"packs")), 2, "the Booster's stack kept")
	assert_eq(game.installs, installs)
	# Back again: the old jumper pops off at the drop, before the installs.
	assert_true(game.grab(1, _bay_ui(1)))
	game.drag_to(_bay_ui(2))
	assert_true(game.drop(_bay_ui(2)))
	assert_false(game.tower.link_shown(0))
	assert_eq(game.tower.gap_state(0), "unmesh", "M83: the teeth unmesh at once")
	assert_eq(game.sound.count_of(&"link_pop"), 1)
	game.tower.time_shift += 5000
	await wait_process_frames(2)
	assert_eq(game.tower.gap_state(0), "open")
	assert_eq(game.tower.gap_state(1), "open", "open teeth between unlinked neighbours")
	assert_eq(game.tower.gap_state(2), "", "an empty bay: nothing")


func test_the_swap_install_under_reduce_flashing_is_the_plain_one() -> void:
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	await _boot()
	await _ready_to_move()
	_at("slow_motion", 0)
	_at("quick_draw", 2)   # M95: red over red once swapped
	await _settle()
	assert_true(game.swap_units(2, 1))
	assert_true(bool(game.tower._anims[1]["plain"]))
	assert_eq(game.tower.phase_of(1), "fly")
	game.tower.time_shift += int(Tower.PLAIN_FLY * 1000.0) + 10
	await wait_process_frames(2)
	assert_eq(game.tower.phase_of(1), "build", "the widget fades in")
	game.tower.time_shift += int((Tower.PLAIN_TIME - Tower.PLAIN_FLY) * 1000.0) + 10
	await wait_process_frames(3)
	assert_false(game.tower.busy(), "0.4 s")
	assert_eq(game.tower.gap_state(0), "meshed", "M83: one cut to the meshed rest")


func test_the_armory_socket_and_the_swap_share_the_drag() -> void:
	await _boot(7, "terminal")
	await wait_physics_frames(4)
	assert_true(game.terminal.is_open)
	await _settle()
	_at("slow_motion", 0)
	_at("booster", 1, CardModule.ONE)
	await _settle()
	assert_true(game.can_rearrange())
	# A drop on another bay is the swap's: the armory's chip drag is called off. (The socket is in
	# the serpent's Rewire overlay: the armory's drag starts only while it is open.)
	assert_true(game.terminal.open_rewire())
	_mouse(_bay_ui(0))
	assert_true(game.terminal.drag_active(), "the armory's drag starts from the same press")
	assert_false(game.held.is_empty())
	_move_to(_bay_ui(1))
	assert_true(bool(game.tower.lift["shown"]), "over the tower the unit itself shows")
	_mouse(_bay_ui(1), MOUSE_BUTTON_LEFT, false)
	assert_eq(game.card.ids(), ["booster", "slow_motion", "", ""] as Array[String])
	assert_false(game.terminal.drag_active())
	assert_true(game.terminal.loaded.is_empty())
	assert_eq(game.tower.hold_bay, -1)
	await _settle()
	# A drop on the socket is the armory's (CHOOSE), as before.
	var sock := Vector2(game.room_at) + Vector2(KitTerm.socket_rect(game.terminal.size.x).get_center())
	_mouse(_bay_ui(0))
	_move_to(sock)
	assert_false(bool(game.tower.lift["shown"]), "out in the room the armory's chip shows instead")
	_mouse(sock, MOUSE_BUTTON_LEFT, false)
	assert_eq(String(game.terminal.loaded.get("id", "")), "booster", "the chip waits in the socket")
	assert_true(game.held.is_empty())
	assert_eq(game.card.ids(), ["booster", "slow_motion", "", ""] as Array[String])


func test_the_shop_kiosk_and_the_swap_share_the_drag() -> void:
	await _boot()
	var shop := _at("shop", 0, CardModule.ONE)
	_at("timer", 1, CardModule.OVERCLOCKED)
	game.enter_room(int(shop.call(&"room_index")), "s")
	await wait_physics_frames(3)
	await _ready_to_move()
	assert_true(is_instance_valid(shop.get(&"stalls")), "the shop is open")
	var kinds: Array = shop.call(&"kinds")
	var kr := ShopStalls.kiosk_rect(kinds.find("sell"), kinds.size())
	var kiosk := Vector2(game.room_at) + kr.get_center()
	_mouse(_bay_ui(1))
	assert_eq(String((shop.get(&"dragging") as Dictionary).get("id", "")), "timer")
	_move_to(kiosk)
	_mouse(kiosk, MOUSE_BUTTON_LEFT, false)
	assert_eq(String((shop.get(&"selling") as Dictionary).get("id", "")), "timer", "dropped on the kiosk: loaded, as before")
	assert_true(game.held.is_empty())
	shop.call(&"_give_back")
	_mouse(_bay_ui(1))
	_move_to(_bay_ui(3))
	_mouse(_bay_ui(3), MOUSE_BUTTON_LEFT, false)
	assert_eq(game.card.ids(), ["shop", "", "", "timer"] as Array[String], "dropped on a bay: moved")
	assert_true((shop.get(&"dragging") as Dictionary).is_empty(), "the Shop's drag is called off")
	assert_eq(game.tower.hold_bay, -1)


# --- the couplers' looks ------------------------------------------------------------------------

func test_a_firing_combo_runs_a_spark_then_lights_the_target() -> void:
	await _boot()
	await _ready_to_move()
	var slow := _at("slow_motion", 0)
	_at("quick_draw", 1)   # M95: DEAD-EYE's pair, red over red
	await _settle()
	game.tower.time_shift += 1000
	await wait_process_frames(2)
	game.combo_fired(CardCombos.DEAD_EYE, "slow_motion")
	# M83: the source's teeth flash in its colour (no spark, no LED), then the target's border.
	assert_eq(game.tower.fire_lit(0), 1, "Slow motion's teeth flash, white tips")
	assert_eq(game.tower.gap_state(0), "lit")
	assert_true(bool(game.tower._fires[0]["down"]), "the source is the upper widget")
	assert_eq(String(game.tower._fires[0]["col"]), "violet", "in Slow motion's colour")
	assert_eq(game.tower.border_bay(0), -1)
	game.tower.time_shift += 70
	assert_eq(game.tower.fire_lit(0), 3, "fading")
	game.tower.time_shift += 40
	assert_eq(game.tower.fire_lit(0), 0)
	assert_eq(game.tower.border_bay(0), 1, "then Quick-draw's border lights")
	game.tower.time_shift += 100
	assert_eq(game.tower.border_bay(0), -1, "2 frames")
	# The hover tag: the mouse resting on a seam names its combo (M83: the seam where it is drawn).
	var over := Vector2(33, game.tower.seam(0, game.tower.offsets())["cy"])
	assert_eq(game.tower.gap_at(over), 0)
	assert_eq(game.tower.gap_names(0), ["POWER LINK"], "M95: the joint names the colour link")
	_move_to(over)
	assert_eq(game.tower.hover_gap, 0)
	assert_eq(slow.slot, 0)


func test_reduce_flashing_appears_in_place_and_keeps_the_led_lit() -> void:
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	await _boot()
	await _ready_to_move()
	_at("slow_motion", 0)
	_at("quick_draw", 1)   # M95: red over red
	_at("evolve", 2, CardModule.OVERCLOCKED)
	_at("flask", 3, CardModule.OVERCLOCKED)   # violet over mint: no link under Evolve
	await _settle()
	assert_true(game.tower.link_shown(0))
	game.tower._gap_t0[0] = game.tower._now()
	assert_eq(game.tower.gap_state(0), "meshed", "M83: one cut to the meshed rest")
	assert_eq(game.tower.offsets(), [3, -4, 0, 0] as Array[int], "already pulled together (M97: +3 / -4)")
	game.combo_fired(CardCombos.DEAD_EYE, "slow_motion")
	assert_eq(game.tower.fire_lit(0), 2, "the source's teeth lit, no white tips")
	assert_eq(game.tower.gap_state(0), "lit")
	game.tower.time_shift += 150
	assert_eq(game.tower.border_bay(0), -1, "no border")
	assert_eq(game.tower.gap_state(0), "lit", "still lit")
	game.tower.time_shift += 200
	assert_eq(game.tower.gap_state(0), "meshed", "0.3 s")
	assert_eq(game.tower.conduit_gap(), 2)
	var before := game.tower._evo_at
	game.tower.evo_flash()
	assert_eq(game.tower._evo_at, before, "no conduit flash")
	# The break: the pins retract only.
	game.card.eject(1)
	await wait_process_frames(2)
	assert_eq(game.tower.gap_state(0), "", "the joint is gone at once")
	assert_eq(game.tower.offsets()[0], 0, "M83: one cut home")
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	game.tower._gap_t0[0] = game.tower._now()
	assert_eq(game.tower.gap_state(0), "unmesh", "with flashing: it unmeshes first")


func test_the_coupler_art_is_the_mockups() -> void:
	# M83: the jumper and its LED are gone (test_m83 checks the teeth); the conduit and the fold stay.
	assert_false(KitSlots.new().has_method(&"coupler"), "no jumper art")
	assert_eq(KitSlots.crack().at(5, 4), KitArt.c("orange", 4), "an amber core")
	assert_eq(KitSlots.ghost().at(32, 1), KitArt.c("lime", 4), "bright lime dashes")
	var c := KitSlots.conduit(0, false)
	assert_eq(Vector2i(c.w, c.h), Vector2i(9, 13))
	assert_eq(c.at(3, 4), KitArt.c("orange", 4), "the top chevron lit")
	assert_eq(c.at(3, 9), KitArt.c("orange", 1), "the bottom one dark")
	assert_eq(KitSlots.conduit(-1, false).at(3, 9), KitArt.c("orange", 3), "steady under reduce_flashing")
	assert_eq(KitSlots.conduit(1, true).at(3, 6), Color.WHITE, "the evolution's flash")
	assert_eq(KitSlots.fold().at(5, 0), KitArt.c("lime", 4))
	# The tower's board is clear between the widgets (the couplers' space) and the pair rail is gone.
	var base := KitTower.base(300)
	for g in 3:
		var y := KitTower.unit_y(g) + KitTower.WH + 6
		assert_eq(base.at(33, y), KitArt.c("mint", 0), "gap %d is bare board" % g)
	assert_ne(base.at(95, KitTower.unit_y(1) + 30), KitArt.c("gold", 1), "no gold rail stub")
