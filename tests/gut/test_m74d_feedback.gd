extends GutTest
## M74d (owner playtest 2026-12-03): the armory's DEPLOY plate is reached the way a player does
## it (the movement actions, then E or a click); a chip on the floor makes the plate blink and
## the mascot speak before DEPLOY goes; the acquiring plate stays up about two seconds with a
## short controlled slow-down at the slot; hovering a module on the tower shows its plate.
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m74d_check/runs.jsonl"
const MOVES: Array[StringName] = [&"move_up", &"move_down", &"move_left", &"move_right", &"interact"]

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


func after_each() -> void:
	for a in MOVES:
		if InputMap.has_action(a):
			Input.action_release(a)
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	Telemetry.log_path = Telemetry.DEFAULT_PATH


func _boot(seed_n := 7, room := "terminal") -> void:
	CardGame.next_stage_no = maxi(1, CardGame.next_stage_no)   # M85: stage 1, the old first stage, unless a later one is asked (the run starts at the KEY STAGE, 0)
	CardGame.next_seed = seed_n
	CardGame.next_room = room
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func _art() -> Vector2:
	return game.player.global_position / CardGame.WORLD_PX


## Holds `action` until the player's art x (axis 0) or y (axis 1) passes `goal` (a negative goal:
## until it is under -goal), or `frames` run out.
func _walk(action: StringName, axis: int, goal: float, frames := 240) -> void:
	Input.action_press(action)
	for i in frames:
		await wait_physics_frames(1)
		var v := _art()[axis]
		if (goal >= 0.0 and v >= goal) or (goal < 0.0 and v <= -goal):
			break
	Input.action_release(action)
	await wait_physics_frames(2)


## From the entry, with the movement actions only: up to the wall, then right under the plate.
func _walk_to_deploy() -> void:
	var r := game.terminal.item_rect(game.terminal.deploy_index())
	await _walk(&"move_up", 1, -(KitTerm.WALL_H + 2.0), 120)
	await _walk(&"move_right", 0, r.get_center().x, 300)


func _press_e() -> void:
	Input.action_press(&"interact")
	await wait_physics_frames(2)
	Input.action_release(&"interact")
	await wait_physics_frames(2)


func _mouse(art: Vector2, pressed: bool) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = game._ui.position + art * game.k
	return e


# --- DEPLOY, the way a player does it ---------------------------------------------------------------

func test_walking_to_the_plate_and_pressing_e_deploys() -> void:
	await _boot()
	var t := game.terminal
	await _walk_to_deploy()
	var r := t.item_rect(t.deploy_index())
	assert_almost_eq(_art().x, r.get_center().x, 12.0, "the player walked under the plate (at %s)" % str(_art()))
	assert_eq(t.near_item(), t.deploy_index(), "DEPLOY is in reach (at %s)" % str(_art()))
	assert_eq(t._near_name(), "deploy", "the plate is lit and shows its E key")
	await _press_e()
	assert_false(t.is_open, "E deployed")
	assert_eq(game.stage_no, 2, "the next stage loaded")
	assert_true(game.room_view.visible)


func test_clicking_the_plate_deploys() -> void:
	await _boot()
	var t := game.terminal
	var at := Vector2(game.room_at) + t.item_rect(t.deploy_index()).get_center()
	Input.parse_input_event(_mouse(at, true))
	Input.parse_input_event(_mouse(at, false))
	await wait_physics_frames(3)
	assert_false(t.is_open, "a click on the plate deploys from anywhere in the room")
	assert_eq(game.stage_no, 2)


func test_a_chip_on_the_floor_blinks_the_plate_and_the_mascot_says_so() -> void:
	await _boot()
	var t := game.terminal
	game.drop_chip("gold", -1, CardGame.TERMINAL_ROOM, 0)
	await _walk_to_deploy()
	await _press_e()
	assert_true(t.is_open, "the first press warns")
	assert_true(t.asking(), "the plate blinks")
	assert_string_contains(game.perch.line, "FLOOR")
	await _press_e()
	assert_false(t.is_open, "the second press goes")
	assert_eq(game.stage_no, 2)


# --- the acquiring plate stays readable ---------------------------------------------------------------

func test_the_slot_slows_the_game_briefly_then_eases_back() -> void:
	await _boot(7, "")
	game._slow_ids["gold"] = true   # M74e: only a module just acquired from an offer slows the game
	game._on_seated(0, "gold")
	assert_true(RunState.has_time_factor(CardGame.INSTALL_SLOW), "a controlled slow-down at the slot")
	assert_almost_eq(float(RunState._time_factors[CardGame.INSTALL_SLOW]), Tuning.card_install_slow, 0.001)
	# Real seconds (--fixed-fps runs faster than real time): move its start back.
	await wait_physics_frames(2)
	assert_true(RunState.has_time_factor(CardGame.INSTALL_SLOW), "held")
	game._slow_from -= int((Tuning.card_install_slow_s + Tuning.card_install_ease_s * 0.5) * 1000.0)
	await wait_process_frames(2)
	var f := float(RunState._time_factors.get(CardGame.INSTALL_SLOW, 1.0))
	assert_gt(f, Tuning.card_install_slow, "easing back")
	assert_lt(f, 1.0)
	game._slow_from -= int(Tuning.card_install_ease_s * 1000.0)
	await wait_process_frames(2)
	assert_false(RunState.has_time_factor(CardGame.INSTALL_SLOW), "full speed again")


func test_no_slow_down_in_the_armory_or_under_reduce_flashing() -> void:
	await _boot()
	game._slow_ids["gold"] = true
	game._on_seated(0, "gold")
	assert_false(RunState.has_time_factor(CardGame.INSTALL_SLOW), "nothing fights in the armory")
	game.free()
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	await _boot(7, "")
	game._slow_ids["gold"] = true
	game._on_seated(0, "gold")
	assert_false(RunState.has_time_factor(CardGame.INSTALL_SLOW))


func test_the_plate_shows_the_module_state() -> void:
	var tags: Array = []
	for st in 3:
		tags.append(InstallFx.plate_buf("gold", 2, false, st).img.get_data())
	assert_ne(tags[0], tags[1])
	assert_ne(tags[1], tags[2])
	assert_ne(InstallFx.plate_buf("gold", 2, false).img.get_data(), tags[1], "the state is on the plate")
	assert_lt(InstallFx.plate_buf("level_up", 2, false, 2).w, 140, "still a small plate")


# --- hovering a module unit ---------------------------------------------------------------------------

func _move(art: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = game._ui.position + art * game.k
	Input.parse_input_event(e)
	await wait_process_frames(2)


func test_hovering_a_module_shows_its_plate_and_it_goes_after_the_mouse_leaves() -> void:
	await _boot(7, "")
	game.card.slot_in("gold", 0, CardModule.ONE)
	game.card.slot_in("timer", 1, CardModule.OVERCLOCKED)
	if is_instance_valid(game.install_fx):
		game.install_fx.queue_free()
	await wait_process_frames(2)
	await _move(game.tower.bay_chip_at(1))
	var fx := game.hover_fx
	assert_true(is_instance_valid(fx), "a plate beside the hovered bay")
	assert_true(fx.hover)
	assert_eq(fx.bay, 1)
	assert_eq(fx.id, "timer")
	assert_eq(fx.state, CardModule.OVERCLOCKED)
	assert_eq(fx.frame(), 2, "whole at once")
	assert_false(fx.hint_shown(), "no room hint")
	assert_false(RunState.has_time_factor(CardGame.INSTALL_SLOW), "no slow-down")
	fx.time_shift = 5000
	await wait_process_frames(2)
	assert_true(is_instance_valid(fx) and fx.frame() == 2, "held while hovering")
	# An empty bay: nothing.
	await _move(game.tower.bay_chip_at(2))
	assert_false(is_instance_valid(game.hover_fx) and game.hover_fx.frame() >= 0, "an empty bay shows nothing")
	await _move(game.tower.bay_chip_at(0))
	assert_eq(game.hover_fx.id, "gold")
	# Off the tower: it lingers, then goes.
	await _move(Vector2(game.room_at) + Vector2(200, 150))
	fx = game.hover_fx
	assert_eq(fx.frame(), 2, "it lingers a moment")
	fx.time_shift = int((Tuning.card_hover_linger + 0.05) * 1000.0)
	await wait_process_frames(2)
	assert_false(is_instance_valid(fx) and fx.frame() >= 0, "gone shortly after")


func test_no_hover_plate_while_dragging_in_the_armory() -> void:
	await _boot()
	var t := game.terminal
	game.card.slot_in("gold", -1, 0)
	if is_instance_valid(game.install_fx):
		game.install_fx.queue_free()
	await wait_process_frames(2)
	await _move(game.tower.bay_chip_at(0))
	assert_true(is_instance_valid(game.hover_fx) and game.hover_fx.frame() == 2, "hover works in the armory")
	assert_true(t.open_rewire(), "M96: the armory's chip drag starts in the serpent's Rewire overlay")
	Input.parse_input_event(_mouse(game.tower.bay_chip_at(0), true))
	await wait_process_frames(2)
	assert_true(t.drag_active())
	await _move(game.tower.bay_chip_at(0) + Vector2(4, 2))
	assert_false(is_instance_valid(game.hover_fx), "no hover plate while a chip is dragged")
	Input.parse_input_event(_mouse(game.tower.bay_chip_at(0), false))
	await wait_process_frames(2)
