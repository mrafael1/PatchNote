extends GutTest
## M145.2 (playtest bug pass, econ / UI group): the press that takes a HOTFIX line acts in the room on
## the next tick; a pad cannot flip the Shop to SELL; the armory's Rewire overlay is mouse-only; its
## shutting restores a stale gun lock; the tutorial eats the pause menu's Enter; the pad selector reads
## only the first pad. Every test fails on the tree before M145.2. The card run opens neither the save
## nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m145_2_econ_check/runs.jsonl"
const HOTFIX_IDS: Array[String] = ["mutation", "path", "lucky_7"]

var game: CardGame


func before_each() -> void:
	SaveGame.go_inert()
	Telemetry.log_path = TEST_LOG
	RunState.difficulty = Difficulty.EASY
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	CardGame.next_difficulty = -1
	CardGame.next_tutorial = false


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	RunState.invincible = false
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	CardGame.next_difficulty = -1
	CardGame.next_tutorial = false
	SaveGame.go_inert()
	Telemetry.log_path = Telemetry.DEFAULT_PATH


func _boot(room := "", tut := false) -> void:
	CardGame.next_stage_no = 1
	CardGame.next_seed = 7
	CardGame.next_room = room
	CardGame.next_difficulty = Difficulty.EASY
	CardGame.next_tutorial = tut
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func _kill_all() -> void:
	for e in get_tree().get_nodes_in_group(&"enemy"):
		var h := Component.find(e, Health) as Health
		if h != null and not h.dead:
			h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position, &"test"))
	await wait_physics_frames(4)


func _pad_button(button: JoyButton) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = true
	return ev


# --- 23. the HOTFIX pick's press stays out of the room -----------------------------------------------

func test_taking_a_hotfix_line_makes_the_room_wait_for_a_fresh_press() -> void:
	await _boot()
	game.legend_show.manual = true
	game.legends_shown[CardCombos.HOTFIX] = true
	for i in HOTFIX_IDS.size():
		assert_true(game.card.slot_in(HOTFIX_IDS[i], i), "slot %s" % HOTFIX_IDS[i])
	await wait_physics_frames(2)
	await _kill_all()
	var fight := -1
	for r: StageRoom in game.stage.rooms:
		if r.kind == StageRoom.NORMAL and r.index != game.current and not r.cleared:
			fight = r.index
			break
	assert_gt(fight, -1, "a fight room")
	if not game.memo.has("mutation"):
		game.memo["mutation"] = {}
	(game.memo["mutation"] as Dictionary)[fight] = "bounce"
	game.enter_room(fight, "w")
	await wait_physics_frames(3)
	assert_true(game.hotfix.is_open(), "the card is up")
	var input := game.player.get(&"input") as HumanInput
	assert_not_null(input)
	assert_false(input._wait_release)
	assert_true(game.hotfix.pick(0))
	assert_eq(game._route_frame, Engine.get_physics_frames(), "E on the next tick opens nothing")
	assert_true(input._wait_release, "1-3, the click, a held key wait to be let go")


# --- 24. the Shop's SELL page on a pad ---------------------------------------------------------------

func test_a_pad_bumper_flips_the_shop_dialogue_to_sell_and_back() -> void:
	await _boot()
	assert_true(game.card.slot_in("shop", -1, CardModule.ONE))
	var m := game.card.module("shop")
	game.enter_room(int(m.call(&"room_index")), "s")
	await wait_physics_frames(4)
	game.player.global_position = (Vector2(m.call(&"tail_foot")) + Vector2(0, 16)) * CardGame.WORLD_PX
	await wait_physics_frames(2)
	Input.action_press(&"interact")
	await wait_physics_frames(2)
	Input.action_release(&"interact")
	await wait_physics_frames(2)
	var p := m.get(&"panel") as ShopPanel
	assert_true(is_instance_valid(p), "the dialogue")
	assert_eq(p.page, "buy")
	assert_true(p.handle(_pad_button(JOY_BUTTON_RIGHT_SHOULDER)))
	assert_eq(p.page, "sell", "RB: SELL")
	assert_true(p.handle(_pad_button(JOY_BUTTON_LEFT_SHOULDER)))
	assert_eq(p.page, "buy", "LB: BUY again")


# --- 25. the Rewire overlay without a mouse ----------------------------------------------------------

func test_the_rewire_overlay_steps_and_buys_without_a_mouse() -> void:
	await _boot("terminal")
	var t := game.terminal
	assert_true(game.card.slot_in("timer", 0, 0))
	assert_true(t.open_rewire())
	var pc := PadCursor.new()
	pc.game = game
	assert_eq(pc.mode(), PadCursor.REWIRE, "the pad drives the overlay")
	pc.free()
	game.bits = 9999
	# Right: ROLL, CONFIRM, the three LINK BOOST cards, LEAVE; it wraps.
	t.pad_step(Vector2i.RIGHT)
	assert_eq(t.pad_hot, "roll")
	t.pad_step(Vector2i.RIGHT)
	t.pad_step(Vector2i.RIGHT)
	assert_eq(t.pad_hot, "link0")
	assert_eq(t.link_hot, 0, "the card is lit")
	var before := game.bits
	assert_true(t.pad_take(), "confirm buys the lit link")
	assert_eq(game.bits, before - Tuning.card_term_link_price)
	# Down: the socket takes the next chip that can go up (CHOOSE); CONFIRM lit; confirm pays.
	t.pad_step(Vector2i.DOWN)
	assert_eq(int(t.loaded.get("bay", -1)), 0, "the chip in the socket")
	assert_eq(t.pad_hot, "confirm")
	assert_true(t.pad_take(), "the chosen upgrade")
	assert_true(t.loaded.is_empty())
	# Left from ROLL wraps to LEAVE; confirm there shuts the overlay.
	t.pad_hot = "roll"
	t.pad_step(Vector2i.LEFT)
	assert_eq(t.pad_hot, "leave")
	assert_true(t.pad_take())
	assert_false(t.rewire, "LEAVE")


func test_the_arrow_keys_and_enter_work_the_rewire_overlay() -> void:
	await _boot("terminal")
	var t := game.terminal
	assert_true(game.card.slot_in("timer", 0, 0), "a chip ROLL can take a tier up")
	assert_true(t.open_rewire())
	game.bits = 9999
	var ev := InputEventKey.new()
	ev.keycode = KEY_RIGHT
	ev.pressed = true
	assert_true(t.key(ev))
	assert_eq(t.pad_hot, "roll")
	var before := game.bits
	ev.keycode = KEY_ENTER
	assert_true(t.key(ev))
	assert_lt(game.bits, before, "ROLL bought with Enter")


# --- 7. the overlay's lock is what the card says when it shuts ---------------------------------------

func test_shutting_the_overlay_does_not_restore_a_stale_gun_lock() -> void:
	await _boot("terminal")
	var t := game.terminal
	game.player.set(&"fire_locked", true)   # as a beast form running when the overlay opened
	assert_true(t.open_rewire())
	await wait_physics_frames(1)
	# The form ended under the overlay (no form, no Auto-fire, no crate now).
	assert_false(game.beast())
	t.close_rewire()
	assert_false(bool(game.player.get(&"fire_locked")), "the guns fire again")
	assert_false(bool(game.player.get(&"movement_locked")))
	# Auto-fire on the card keeps its own lock.
	assert_true(game.card.slot_in("auto_fire", -1, 0))
	assert_true(t.open_rewire())
	t.close_rewire()
	assert_true(bool(game.player.get(&"fire_locked")), "Auto-fire's lock stays")


# --- 16. the tutorial leaves the pause menu its Enter ------------------------------------------------

func test_the_tutorial_leaves_enter_to_the_pause_menu() -> void:
	await _boot("", true)
	var tut := game.tutorial
	assert_not_null(tut)
	tut.step = CardTutorial.EDGES
	tut.beat = 0
	game.current = CardTutorial.LINKS
	tut._beat_t = 1.0
	assert_true(tut.waiting_next(), "a beat waits for NEXT")
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_ENTER
	ev.keycode = KEY_ENTER
	ev.pressed = true
	game.open_menu()
	assert_true(is_instance_valid(game.menu))
	tut._input(ev)
	assert_eq(tut.beat, 0, "the menu's Enter: no NEXT")
	game.close_menu()
	tut._beat_t = 1.0
	tut._input(ev)
	assert_eq(tut.beat, 1, "no menu: Enter is NEXT")


# --- 19. the pad the player uses drives the selector -------------------------------------------------

func test_the_selector_follows_the_pad_last_pressed() -> void:
	var pc := PadCursor.new()
	add_child(pc)
	var ev := _pad_button(JOY_BUTTON_X)
	ev.device = 3
	pc._input(ev)
	assert_eq(pc.device, 3, "the pad pressed is remembered")
	# Not connected (headless has none): the first connected one, else 0.
	var pads := Input.get_connected_joypads()
	assert_eq(pc._pad(), 3 if 3 in pads else (pads[0] if not pads.is_empty() else 0))
	pc.queue_free()
	InputSetup.pad_used = false
