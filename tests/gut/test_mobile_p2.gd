extends GutTest
## Mobile Port Phase 2 (owner 2026-12-18): chips and the mouse-only screens by finger, behind
## Mobile.is_mobile() (Mobile.force here). In the drawer a tap picks a chip (its plate), a tap on
## another bay swaps the two, no shot fired; a hold-and-drag still swaps, the drop target lit.
## CURSOR and PORT FORWARDING read the aim's reticle on a phone and the mouse on a desktop. The hub's
## FREE_BITS.EXE takes one tap on a phone (two clicks on a desktop); the settings board drops the
## window rows; the LINKS chart has a BACK plate; the feedback note asks for the OS keyboard; the
## controls card shows the thumbs' layout; Rewire's socket takes a tap. A desktop keeps every one of
## these as it was. All of the phone halves fail on the Phase 1 code.

const TEST_LOG := "user://mobile_p2_check/runs.jsonl"

var game: CardGame
var _flash_was: Variant
var _size_was := Vector2i.ZERO


func before_each() -> void:
	SaveGame.go_inert()
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	_flash_was = (SaveGame.state().settings as Dictionary).get("reduce_flashing")
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	Mobile.force = -1
	if _size_was != Vector2i.ZERO:
		get_tree().root.size = _size_was
		_size_was = Vector2i.ZERO
	if _flash_was == null:
		(SaveGame.state().settings as Dictionary).erase("reduce_flashing")
	else:
		(SaveGame.state().settings as Dictionary)["reduce_flashing"] = _flash_was
	for a: StringName in [&"move_left", &"move_right", &"move_up", &"move_down", &"aim_left", &"aim_right",
			&"aim_up", &"aim_down", &"shoot", &"dash"]:
		Input.action_release(a)
	RunState.invincible = false
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	Telemetry.log_path = Telemetry.DEFAULT_PATH


func after_all() -> void:
	for id: String in CardModules.DEFS:
		var path := String(CardModules.DEFS[id]["script"])
		if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_get(path)


func _boot(phone: bool, room := "") -> void:
	Mobile.force = 1 if phone else 0
	if phone:
		_size_was = Vector2i(get_tree().root.size)
		get_tree().root.size = Mobile.PREVIEW
	CardGame.next_seed = 7
	CardGame.next_stage_no = 1
	CardGame.next_room = room
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


## The tower at rest (every install played out).
func _settle() -> void:
	for i in 600:
		if not game.tower.busy():
			return
		await wait_physics_frames(1)


func _mouse(at: Vector2, down: bool) -> InputEventMouseButton:
	var c := InputEventMouseButton.new()
	c.button_index = MOUSE_BUTTON_LEFT
	c.pressed = down
	c.position = at
	c.global_position = at
	return c


func _move(at: Vector2) -> InputEventMouseMotion:
	var m := InputEventMouseMotion.new()
	m.position = at
	m.global_position = at
	return m


## The screen point of a tower point (tower art px) on the open drawer.
func _on_drawer(p: Vector2) -> Vector2:
	return game.frame_rect().position + (game.tower.base + p * game.mobile.drawer_scale()) * game.k


## A finger's tap at screen point `at`: what the thumbs' layer says of it, then the emulated click.
func _tap(at: Vector2) -> void:
	game.touch.touch(0, at, true)
	game._input(_mouse(at, true))
	game._unhandled_input(_mouse(at, true))
	game.touch.touch(0, at, false)
	game._unhandled_input(_mouse(at, false))


func _ids() -> Array:
	return game.card.ids().slice(0, 3)


func _rounds() -> int:
	return int(game.tower.card(game.loadout().active).get("rounds", -1))


func _drawer_with(ids: Array) -> void:
	for id: String in ids:
		game.card.slot_in(id)
	await _settle()
	game.mobile.set_open(true)
	await wait_process_frames(2)


func test_a_tap_picks_a_chip_and_a_tap_on_another_bay_swaps_them_without_a_shot() -> void:
	await _boot(true)
	await _drawer_with(["parry", "flask", "crates"])
	assert_eq(_ids(), ["parry", "flask", "crates"])
	var rounds := _rounds()
	var a := _on_drawer(Tower.chip_rect(0).get_center())
	assert_eq(game.touch.hit(a), "drawer")
	_tap(a)
	assert_eq(game.tap_sel, 0, "a tap picks the chip")
	assert_eq(game.tower.touch_sel, 0, "its bay is lit")
	assert_true(game.held.is_empty(), "nothing is dragged")
	assert_eq(game.swaps, 0)
	await wait_process_frames(2)
	assert_true(is_instance_valid(game.hover_fx), "its info plate shows")
	assert_eq(game.hover_fx.bay, 0)
	assert_eq(game.hover_fx.id, "parry")
	assert_true(game.mobile.open, "the drawer stays out")
	# The second tap, anywhere on another bay (its widget, not only its chip): the two trade places.
	_tap(_on_drawer(game.tower.widget_rect(2).get_center()))
	assert_eq(game.swaps, 1, "one swap")
	assert_eq(_ids(), ["crates", "flask", "parry"])
	assert_eq(game.tap_sel, -1, "the pick is over")
	assert_eq(game.tower.touch_sel, -1)
	assert_true(game.held.is_empty())
	assert_false(Input.is_action_pressed(&"shoot"), "no trigger")
	await wait_physics_frames(4)
	assert_false((game.player.get(&"input") as HumanInput).fire, "no shot")
	assert_eq(_rounds(), rounds, "no round left the gun")
	await _settle()
	# A tap on the picked chip puts it down; a tap on the room closes the drawer and the pick.
	_tap(_on_drawer(Tower.chip_rect(1).get_center()))
	assert_eq(game.tap_sel, 1)
	_tap(_on_drawer(Tower.chip_rect(1).get_center()))
	assert_eq(game.tap_sel, -1, "tapped again: put down")
	assert_eq(game.swaps, 1)
	_tap(_on_drawer(Tower.chip_rect(1).get_center()))
	var room := game.world_to_screen(StageRoom.middle())
	assert_eq(game.touch.hit(room), "room")
	_tap(room)
	assert_false(game.mobile.open, "a tap on the room: the drawer goes in")
	await wait_process_frames(2)
	assert_eq(game.tap_sel, -1, "and the pick with it")


func test_a_hold_and_drag_still_swaps_and_lights_its_drop_target() -> void:
	await _boot(true)
	await _drawer_with(["parry", "flask", "crates"])
	var a := _on_drawer(Tower.chip_rect(0).get_center())
	var b := _on_drawer(Tower.chip_rect(1).get_center())
	game.touch.touch(0, a, true)
	game._unhandled_input(_mouse(a, true))
	assert_false(game.held.is_empty(), "the press takes the chip")
	assert_eq(game.tower.touch_sel, -1, "no target yet")
	game.touch.drag(0, b)
	game._unhandled_input(_move(b))
	assert_true(bool(game.held.get("moved", false)), "past a tap's wander: a drag")
	assert_eq(game.tower.touch_sel, 1, "the bay under the finger is lit")
	assert_eq(game.mobile.pan, 0.0, "a held chip does not pan the drawer")
	var lift: Vector2 = game.tower.lift["at"]
	assert_lt(lift.y, Tower.seat_at(1).y, "the chip rides over the finger")
	game.touch.touch(0, b, false)
	game._unhandled_input(_mouse(b, false))
	assert_eq(game.swaps, 1)
	assert_eq(_ids(), ["flask", "parry", "crates"])
	assert_eq(game.tower.touch_sel, -1)
	assert_eq(game.tap_sel, -1, "a drag is not a pick")


func test_a_desktop_click_on_a_chip_picks_nothing() -> void:
	await _boot(false)
	for id: String in ["parry", "flask"]:
		game.card.slot_in(id)
	await _settle()
	var a := game.frame_rect().position + Tower.chip_rect(0).get_center() * game.k
	game._unhandled_input(_mouse(a, true))
	assert_false(game.held.is_empty(), "the press takes the chip, as ever")
	assert_eq((game.tower.lift["at"] as Vector2), Tower.seat_at(0) + Vector2(0, -1), "lifted one px, as ever")
	game._unhandled_input(_mouse(a, false))
	assert_true(game.held.is_empty())
	assert_eq(game.tap_sel, -1, "no tap pick on a desktop")
	assert_eq(game.tower.touch_sel, -1)
	var b := game.frame_rect().position + Tower.chip_rect(1).get_center() * game.k
	game._unhandled_input(_mouse(b, true))
	game._unhandled_input(_mouse(b, false))
	assert_eq(game.swaps, 0, "two clicks swap nothing")
	assert_eq(game.card.ids().slice(0, 2), ["parry", "flask"])


func test_cursor_and_port_forwarding_aim_at_the_reticle_on_a_phone() -> void:
	await _boot(true)
	game.card.slot_in("cursor")
	game.card.slot_in("port_forwarding")
	await wait_physics_frames(3)
	game.player.global_position = StageRoom.middle()
	var cur := game.card.module("cursor")
	var port := game.card.module("port_forwarding")
	var t := game.touch
	assert_true(t.pointer_held())
	var a := t.aim_rest()
	t.touch(1, a, true)
	t.drag(1, a + Vector2(-1, 0) * TouchControls.STICK_R * t.u())
	await wait_physics_frames(3)
	var ret := t.reticle_world()
	var want := game.player.global_position + Vector2(-TouchControls.REACH_FAR, 0)
	assert_almost_eq(ret.x, want.x, 2.0, "the full throw reaches REACH_FAR")
	assert_almost_eq(ret.y, want.y, 2.0)
	assert_eq(cur.call(&"pointer_now"), ret, "CURSOR's pointer is the reticle")
	assert_eq(port.call(&"pointer_now"), ret, "PORT FORWARDING's too")
	assert_eq(cur.get(&"at"), ret, "the pointer's body stands there")
	# Half a throw: nearer. The thumb lets go (to press the module's button): it stays.
	t.drag(1, a + Vector2(-0.65, 0) * TouchControls.STICK_R * t.u())
	await wait_physics_frames(2)
	var near := t.reticle_world()
	assert_lt(game.player.global_position.distance_to(near), TouchControls.REACH_FAR - 40.0)
	assert_gt(game.player.global_position.distance_to(near), TouchControls.RETICLE_D + 40.0)
	t.touch(1, a, false)
	await wait_physics_frames(2)
	assert_eq(t.reticle_world(), near, "it stays where it was left")
	port.set(&"pressed", true)
	await wait_physics_frames(2)
	assert_eq(int(port.get(&"placed")), 1, "the module's key places a port")
	assert_eq((port.get(&"ports") as Array)[0], near.round(), "at the reticle")


func test_cursor_and_port_forwarding_read_the_mouse_on_a_desktop() -> void:
	await _boot(false)
	game.card.slot_in("cursor")
	game.card.slot_in("port_forwarding")
	await wait_physics_frames(3)
	assert_null(game.touch)
	game._mouse_ui = Vector2(300, 150)
	var mouse := game.screen_to_world(game.get_viewport().get_mouse_position())
	assert_eq(game.card.module("cursor").call(&"pointer_now"), mouse, "the mouse, as ever")
	assert_eq(game.card.module("port_forwarding").call(&"pointer_now"), mouse)


func _hub() -> CardHub:
	var h := CardHub.new()
	h.frame = Vector2i(640, 360)
	h.tutorial_due = true
	h.workshop_due = true
	h.run_due = true
	h.intro_due = false
	h.live = true
	h.sel = h.first_sel()
	add_child_autofree(h)
	return h


func _exe(h: CardHub) -> Vector2:
	for j in CardHub.FILES.size():
		if CardHub.FILES[j].id == "exe":
			return h.file_rect(j).get_center()
	return Vector2.INF


func test_free_bits_exe_takes_one_tap_on_a_phone_and_two_clicks_on_a_desktop() -> void:
	Mobile.force = 1
	var h := _hub()
	h.handle(_mouse(Vector2.ZERO, true), _exe(h))
	assert_not_null(h.intro, "one tap replays the intro")
	Mobile.force = 0
	var d := _hub()
	d.handle(_mouse(Vector2.ZERO, true), _exe(d))
	assert_null(d.intro, "a desktop: one click is a line")
	assert_true(d.line.contains("REPLAY THE INTRO"))
	d.handle(_mouse(Vector2.ZERO, true), _exe(d))
	assert_not_null(d.intro, "the second click plays it")


func test_the_settings_board_drops_the_window_rows_on_a_phone() -> void:
	Mobile.force = 0
	var desk := SettingsBoard.keys()
	assert_eq(desk.size(), 13)
	for k: String in Settings.PHONE_SKIPS:
		assert_true(k in desk, "%s on a desktop" % k)
	Mobile.force = 1
	var phone := SettingsBoard.keys()
	assert_eq(phone.size(), 11, "the window's three rows and MUTE WHEN UNFOCUSED fewer; HAPTICS and JOYSTICKS more")
	assert_false("mute_unfocused" in phone)
	for k: String in Settings.PHONE_SKIPS:
		assert_false(k in phone, "%s is the OS's on a phone: no row" % k)
	assert_true("fps_cap" in phone, "the battery's row stays")
	assert_eq(SettingsBoard.groups().size(), 3, "the three groups stay")
	assert_eq(SettingsBoard.row_at(Vector2(60, SettingsBoard.row_y(5) + 5)), 5)
	assert_eq(String(SettingsBoard.rows()[5][0]), "fps_cap", "FPS CAP moved up to DISPLAY's first row")
	assert_gt(SettingsBoard.art(5).count(), 10000, "the board draws")
	var b := SettingsBoard.new()
	add_child_autofree(b)
	b.sel = 4
	b.move(1)
	assert_eq(b.sel, 5)
	b.change(5, 1)
	assert_true("fps_cap" in b.touched)
	Settings.set_value("fps_cap", 0)


func test_the_links_chart_closes_on_its_back_plate_on_a_phone() -> void:
	for phone: bool in [true, false]:
		Mobile.force = 1 if phone else 0
		var c := LinksChart.new()
		LinksChart.last_section = 0
		add_child_autofree(c)
		c.set_section(0)
		var at := LinksChart.back_rect().get_center()
		c.handle(_mouse(Vector2.ZERO, true), Vector2(KitLinks.tab_rect(2).get_center()))
		assert_eq(c.page, 2, "a tab takes a tap")
		assert_false(c.done)
		c.handle(_mouse(Vector2.ZERO, true), at)
		assert_eq(c.done, phone, "BACK closes it on a phone; a desktop keeps Tab and Esc")
	LinksChart.last_page = 0


func test_the_feedback_note_asks_for_the_keyboard_on_a_phone() -> void:
	var note := FeedbackPanel.ROWS.find("note")
	for phone: bool in [true, false]:
		Mobile.force = 1 if phone else 0
		var f := FeedbackPanel.new()
		add_child_autofree(f)
		f.handle(_mouse(Vector2.ZERO, true), FeedbackPanel.option_rect(note, 0).get_center())
		assert_eq(f.row, note)
		assert_eq(f.kb_on, phone, "a tap on NOTE asks for the OS keyboard on a phone only")
		assert_eq(f.kb_asked, 1 if phone else 0)
		var key := InputEventKey.new()
		key.pressed = true
		key.unicode = 104   # the OS keyboard's "h": no keycode, a character
		f.handle(key)
		assert_eq(f.note, "H", "its letters type")
		f.handle(_mouse(Vector2.ZERO, true), FeedbackPanel.option_rect(0, 3).get_center())
		assert_false(f.kb_on, "another row puts it away")
		assert_eq(f.picks[0], 3, "and takes its tap")
		f.handle(_mouse(Vector2.ZERO, true), FeedbackPanel.option_rect(7, 1).get_center())
		assert_true(f.finished, "SKIP by a tap")


func test_the_controls_card_shows_the_thumbs_on_a_phone() -> void:
	Mobile.force = 1
	var phone := ControlsCard.text(ControlsCard.KEYBOARD)
	assert_true(phone.contains("TOUCH"), "the page's name")
	assert_true(phone.contains("LEFT STICK"))
	assert_true(phone.contains("TAP 2 CHIPS"))
	assert_false(phone.contains("LEFT CLICK"), "no mouse")
	assert_false(phone.contains("KEYBOARD"))
	assert_gt(ControlsCard.art(ControlsCard.KEYBOARD).count(), 10000)
	for r: Array in ControlsCard.touch_rows():
		var x := ControlsCard.KEYS_X
		for t: String in r[1]:
			x += KitArt.text_width(t.trim_prefix("~")) + (5 if t.begins_with("~") else 11)
		assert_lt(x, ControlsCard.GX + ControlsCard.GW, "%s fits its row" % r[0])
	Mobile.force = 0
	var desk := ControlsCard.text(ControlsCard.KEYBOARD)
	assert_true(desk.contains("KEYBOARD"))
	assert_true(desk.contains("LEFT CLICK"))
	assert_false(desk.contains("THUMB"))


func test_rewire_takes_a_tap_on_its_socket_and_on_a_chip_of_the_drawer() -> void:
	await _boot(true, "terminal")
	for id: String in ["parry", "flask"]:
		game.card.slot_in(id)
	await _settle()
	var term := game.terminal
	assert_true(term.is_open, "the armory")
	assert_true(term.open_rewire())
	var socket := Rect2(KitRewire.socket_rect(term.size.x)).get_center()
	assert_true(term.click(socket))
	assert_eq(String(term.loaded.get("id", "")), "parry", "a tap on the socket loads the first chip")
	term.click(socket)
	assert_eq(String(term.loaded.get("id", "")), "flask", "the next tap, the next chip")
	# The drawer: a tap on a chip sends that one, and the drawer goes in.
	game.mobile.set_open(true)
	await wait_process_frames(2)
	assert_true(game.mobile.open, "the drawer opens over the overlay")
	_tap(_on_drawer(Tower.chip_rect(0).get_center()))
	assert_eq(String(term.loaded.get("id", "")), "parry", "the tapped chip is in the socket")
	assert_eq(game.tap_sel, -1)
	assert_eq(game.swaps, 0)
	assert_false(game.mobile.open, "the drawer gets out of the way")
	term.close_rewire()


func test_a_desktop_socket_click_still_gives_the_chip_back() -> void:
	await _boot(false, "terminal")
	game.card.slot_in("parry")
	await _settle()
	var term := game.terminal
	assert_true(term.open_rewire())
	var socket := Rect2(KitRewire.socket_rect(term.size.x)).get_center()
	assert_false(term.click(socket), "an empty socket takes no click")
	assert_true(term.loaded.is_empty())
	assert_true(term.load_bay(0))
	assert_true(term.click(socket), "a click on the waiting chip gives it back")
	assert_true(term.loaded.is_empty())
	term.close_rewire()


func test_a_screen_over_the_run_takes_every_tap() -> void:
	await _boot(true)
	var t := game.touch
	assert_eq(t.hit(t.aim_rest()), "aim")
	assert_false(t.covered())
	game.open_links()
	assert_true(t.covered(), "the LINKS chart is up")
	assert_false(t.controls_shown())
	assert_false(t.tab_shown())
	assert_eq(t.hit(t.aim_rest()), "", "no stick under the chart")
	assert_false(t.touch(0, t.aim_rest(), true))
	# The chart's BACK plate, through the game's own routing.
	var at := game.frame_rect().position + (game.links_chart.position + LinksChart.back_rect().get_center() * game.links_chart.scale.x) * game.k
	game._unhandled_input(_mouse(at, true))
	await wait_process_frames(2)
	assert_false(is_instance_valid(game.links_chart), "closed by a tap")


func test_a_full_cards_swap_is_answered_on_the_drawer() -> void:
	await _boot(true)
	var ids: Array = ["parry", "flask", "crates", "booster", "timer", "gold", "magnet"].slice(0, KitTower.units)
	for id: String in ids:
		game.card.slot_in(id)
	await _settle()
	assert_true(game.card.full())
	game._show_offer({"id": "grapple", "state": 0})
	assert_true(game.take_offer(), "a full card: the swap asks which bay gives way")
	assert_eq(game.panels.mode, &"swap")
	await wait_process_frames(2)
	assert_true(game.mobile.forced())
	assert_eq(game.mobile.slide, 1.0, "the drawer is out for it, at once")
	assert_true(game.tower.visible)
	assert_ne(game.panels.dock, Vector2.INF, "the lose / gain panel sits right of the drawer")
	assert_gte(game.panels.dock.x, game.mobile.drawer_rect().end.x)
	var bay := _on_drawer(Tower.chip_rect(1).get_center())
	game._unhandled_input(_mouse(bay, true))
	assert_eq(game.panels.sel, 1, "a tap picks the bay")
	assert_eq(game.panels.mode, &"swap")
	# A tap on the room calls it off (a phone has no Esc).
	game._unhandled_input(_mouse(game.world_to_screen(StageRoom.middle() + Vector2(300, 0)), true))
	assert_eq(game.panels.mode, &"", "a tap on the room: the card stays")
	assert_eq(game.card.ids()[1], "flask")
	await wait_process_frames(2)
	assert_eq(game.mobile.slide, 0.0, "the drawer goes back in")
	assert_eq(game.panels.dock, Vector2.INF)
	# Again, and the second tap on the same bay swaps.
	assert_true(game.take_offer())
	await wait_process_frames(2)
	game._unhandled_input(_mouse(bay, true))
	game._unhandled_input(_mouse(bay, true))
	assert_eq(game.panels.mode, &"")
	assert_eq(game.card.ids()[1], "grapple", "the offered module took the tapped bay")


func test_the_rewire_overlay_takes_the_taps_the_sticks_would() -> void:
	await _boot(true, "terminal")
	var t := game.touch
	assert_eq(t.hit(t.aim_rest()), "aim")
	assert_false(t.button("dash").is_empty())
	assert_true(game.terminal.open_rewire())
	assert_true(t.turn_held())
	assert_eq(t.hit(t.aim_rest()), "", "no aim stick over the overlay's cards")
	assert_eq(t.hit(t.move_rest()), "")
	assert_true(t.button("dash").is_empty(), "DASH steps aside")
	assert_false(t.button("pause").is_empty(), "pause stays")
	game.terminal.close_rewire()
	assert_eq(t.hit(t.aim_rest()), "aim", "shut: the sticks are back")


## The device crash (a SIGSEGV in the audio thread at a loop's end): a looped stream's data runs past
## `loop_end`, so the mixer's read-ahead stays inside the buffer; its samples read back unchanged.
func test_a_looped_stream_keeps_guard_samples_past_its_loop_end() -> void:
	var s := PackedFloat32Array([0.1, -0.2, 0.3, -0.4])
	var w := SoundKit.wav(s, true)
	assert_eq(w.loop_end, 4, "the loop ends at its last sample")
	assert_eq(w.data.size(), (4 + SoundKit.LOOP_GUARD) * 2, "guard samples after it")
	assert_eq(w.data.decode_s16(4 * 2), w.data.decode_s16(0), "the guard is the loop's start again")
	assert_eq(SoundKit.samples_of(w).size(), 4, "read back without the guard")
	assert_eq(SoundKit.wav(s).data.size(), 8, "a one-shot is unchanged")
