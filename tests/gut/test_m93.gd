extends GutTest
## M93 (owner 2026-12-07): a press on the left HUD, or while a module chip is held, is not a shot
## (HumanInput's latch, written by the card run); and the mockups' logic (edge pins from the snap
## table, the buff bar, the banner's dock mode). These fail on the M92 tree (acc4033): no
## HumanInput.shot_allowed, no CardGame.pointer_over_hud, no CardCombos.partners, no BuffBar.

const TEST_LOG := "user://m93_check/runs.jsonl"

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	HumanInput.hud_drag = false
	HumanInput.release_hud()


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	HumanInput.hud_drag = false
	HumanInput.release_hud()
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	Telemetry.log_path = Telemetry.DEFAULT_PATH


func _boot() -> void:
	CardGame.next_stage_no = 1
	CardGame.next_seed = 7
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


# --- 1. the firing block ----------------------------------------------------------------------

func test_a_press_that_begins_on_the_hud_is_not_a_shot_until_released() -> void:
	assert_true(HumanInput.shot_allowed(true, true), "in the room: a shot")
	assert_false(HumanInput.shot_allowed(false, false))
	HumanInput.over_hud = true
	assert_false(HumanInput.shot_allowed(true, true), "pressed on the HUD: not a shot")
	HumanInput.over_hud = false
	assert_false(HumanInput.shot_allowed(true, false), "still held, the pointer back in the room: still not a shot")
	assert_false(HumanInput.shot_allowed(false, false))
	assert_true(HumanInput.shot_allowed(true, true), "released and pressed again in the room: a shot")
	# A press that began in the room keeps firing when the aim sweeps over the rack.
	HumanInput.over_hud = true
	assert_true(HumanInput.shot_allowed(true, false))
	assert_false(HumanInput.shot_allowed(false, false))
	HumanInput.over_hud = false


func test_a_held_chip_blocks_the_shot_even_off_the_hud() -> void:
	HumanInput.dragging_module = true
	assert_false(HumanInput.shot_allowed(true, false), "a chip in the hand: no shot, wherever the pointer is")
	HumanInput.dragging_module = false
	assert_false(HumanInput.shot_allowed(true, false), "the same press after the drop: still the HUD's")
	assert_false(HumanInput.shot_allowed(false, false))
	assert_true(HumanInput.shot_allowed(true, true))


func test_the_run_tells_the_input_where_the_pointer_is_and_what_is_held() -> void:
	await _boot()
	game._mouse_ui = Vector2(CardGame.TOWER_W - 2, 120)
	assert_true(game.pointer_over_hud(), "on the rack")
	await wait_process_frames(2)
	assert_true(HumanInput.over_hud)
	game._mouse_ui = Vector2(CardGame.TOWER_W + 40, 120)
	assert_false(game.pointer_over_hud(), "in the room")
	await wait_process_frames(2)
	assert_false(HumanInput.over_hud)
	assert_false(game.dragging_module())
	# A rack chip in the hand (the pointer far from the rack).
	assert_true(game.card.slot_in("grapple", 0))
	game.held = {"bay": 0, "grab": Vector2.ZERO, "at": Vector2(300, 150)}
	assert_true(game.dragging_module())
	await wait_process_frames(2)
	assert_true(HumanInput.dragging_module)
	game.held = {}
	await wait_process_frames(2)
	assert_false(HumanInput.dragging_module)
	# Leaving the run lets go of the trigger.
	HumanInput.over_hud = true
	HumanInput.ui_press = true
	game.queue_free()
	await wait_physics_frames(3)
	assert_false(HumanInput.over_hud)
	assert_false(HumanInput.ui_press)


# --- 2. the mockups' logic --------------------------------------------------------------------

func test_pins_come_from_the_snap_table_and_every_module_has_one() -> void:
	assert_eq(CardCombos.partners("auto_fire"), ["infinite_ammo", "quick_draw", "anticipation", "grapple"] as Array[String])
	assert_eq(CardCombos.partners("flask"), ["locked_room"] as Array[String])
	var most := 0
	for id: String in CardModules.DEFS:
		var n := CardCombos.partners(id).size()
		most = maxi(most, n)
		assert_gt(n, 0, "%s snaps with something: no neutral module today" % id)
	assert_lte(most, KitRoute.MAX_PINS, "no module needs more pins than an edge holds")
	# The sandwich: Auto-fire between Infinite ammo and Quick-draw is live on both edges.
	assert_true(RouteMock.linked("infinite_ammo", "auto_fire") and RouteMock.linked("auto_fire", "quick_draw"))
	assert_eq(RouteMock.lit_of("auto_fire", "quick_draw"), [false, true, false, false])
	assert_false(RouteMock.linked("auto_fire", "flask"))
	assert_false(RouteMock.linked("auto_fire", ""))


func test_the_banner_docks_into_the_buff_bar() -> void:
	var bar := BuffBar.new()
	autofree(bar)
	bar.position = Vector2(300, 3)
	var b := ComboBanner.new()
	autofree(b)
	b.position = Vector2(420, 40)
	b.dock_fn = func(i: int) -> Vector2: return bar.next_at(i)
	b.docked.connect(func(e: Dictionary) -> void: bar.take(e))
	var landed := [0]
	bar.landed.connect(func(_kind: String, _src: String) -> void: landed[0] += 1)
	b.secret(CardCombos.FISHING_BOT)
	b.snap("REEL-IN")
	assert_eq(ComboBanner.chips_of(b.showing()).size(), 2, "a chip for the combo, a chip for the snap")
	assert_almost_eq(b.hold_end(), ComboBanner.DROP + ComboBanner.HOLD, 0.0001, "about 1.3 s to read it")
	b.advance(b.hold_end() + 0.01)
	assert_true(bar.chips.is_empty(), "folding: not docked yet")
	b.advance(b.life())
	assert_true(b.queue.is_empty())
	assert_eq(bar.chips.size(), 2)
	assert_eq(String(bar.chips[0]["kind"]), "secret")
	assert_eq(String(bar.chips[1]["kind"]), "snap")
	assert_eq(String(bar.chips[1]["readout"]), "-15% HOOK COOLDOWN")
	assert_eq(landed[0], 2, "the bar says so for each chip")
	assert_eq(bar.next_at(), bar.position + Vector2(KitRoute.slot_at(2)), "the next open seat")
	# The pointer on the snap's chip.
	bar.mouse = bar.position + Vector2(KitRoute.slot_at(1)) + Vector2(4, 4)
	assert_eq(bar.hovered(), 1)
	bar.mouse = Vector2.INF
	assert_eq(bar.hovered(), -1)
	# A timed buff drains and leaves; the permanent ones stay.
	bar.add("timed", "QUICK-DRAW", "X2 DAMAGE", "quick_draw", 3.0)
	bar.advance(1.5)
	assert_almost_eq(float(bar.chips[2]["left"]), 1.5, 0.0001)
	bar.advance(1.6)
	assert_eq(bar.chips.size(), 2)
	# Without dock_fn (the game) the banner fades as before.
	var plain := ComboBanner.new()
	autofree(plain)
	plain.secret(CardCombos.HOT_LOOP)
	assert_eq(plain.life(), ComboBanner.LIFE)


func test_the_game_builds_no_pins_board() -> void:
	await _boot()
	# M94: the buff bar and the banner's dock are live; the demo board stays a mockup.
	assert_true(game.combo_banner.dock_fn.is_valid())
	for n in game.find_children("*", "Node2D", true, false):
		assert_false(n is RouteMock, "no mockup node in the run")
	# The run warms its module scripts on threads (CardModules): a file that ends right after a
	# boot quits while they load, which prints a script error at exit. Let them finish.
	await wait_physics_frames(40)
