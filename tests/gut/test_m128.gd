extends GutTest
## M128 (owner 2026-12-14, mockup v43): STRATEGY MODE (Slow motion + Anticipation + Path, anywhere)
## replaces STEP MODE; HOUSE EDGE is gone. With it on the card a fight is turn-based (CardStrategy):
## your turn holds the world (one movement in a ring, two shots that land at once), END TURN runs
## exactly one second of the normal game (M132.4: one pool of 3 actions, test_m132_4). These fail on the M127 tree (6d22874): no STRATEGY_MODE in
## CardCombos, no CardStrategy, no CardGame.strategy; STEP MODE and HOUSE EDGE still in the table.

const TEST_LOG := "user://m128_check/runs.jsonl"
const TEST_SAVE := "user://m128_check/save.json"
const PROJECTILE := preload("res://entities/projectile.tscn")

var game: CardGame


func before_each() -> void:
	SaveGame.go_inert()
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	CardProfile.clear_discovered()


func after_each() -> void:
	if is_instance_valid(game):
		if game.strategy != null:
			game.strategy.leave()
		await wait_physics_frames(2)
		game.free()
	game = null
	HumanInput.turn_hold = false
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	CardProfile.force = false
	CardProfile.path = SaveGame.DEFAULT_PATH
	CardProfile.loaded = false
	CardProfile.writable = false
	CardProfile.existed = false
	CardProfile.clear_discovered()


func _boot() -> void:
	CardGame.next_stage_no = 1
	CardGame.next_seed = 7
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
	for p in get_tree().get_nodes_in_group(&"enemy_projectile"):
		p.queue_free()
	await wait_physics_frames(1)


## The combo on the card (its showcase counted as seen: no 3.3 s stop in the way).
func _combo(bays := [0, 2, 3]) -> void:
	game.legends_shown[CardCombos.STRATEGY_MODE] = true
	var ids := ["slow_motion", "anticipation", "path"]
	for i in 3:
		assert_true(game.card.slot_in(ids[i], int(bays[i])))


## A clean room, then a fight in it: a tough beetle at `off` from the player (the room not cleared).
func _fight(off := Vector2(300, 0)) -> Node2D:
	await _kill_all()
	game.room().cleared = false
	var foe := CardFoes.spawn("beetle", game.player.global_position + off) as Node2D
	await wait_physics_frames(2)
	var h := Component.find(foe, Health) as Health
	h.base_max_hp = 500.0
	h.hp_ratio = 1.0
	return foe


## Your turn has begun (at most `frames` physics frames).
func _until_your_turn(frames := 200) -> void:
	for i in frames:
		if game.strategy.your_turn():
			return
		await wait_physics_frames(1)


func _enemy_shot(at: Vector2, vel: Vector2) -> Node2D:
	var p := RunState.spawn(PROJECTILE, at, {&"kind": &"enemy_projectile", &"faction": &"enemy", &"velocity": vel, &"damage": 1.0}) as Node2D
	await wait_physics_frames(1)
	return p


# --- 1. the combo -----------------------------------------------------------------------------------

func test_strategy_mode_forms_with_its_three_chips_anywhere_and_the_old_two_are_gone() -> void:
	assert_true(CardCombos.STRATEGY_MODE in CardCombos.formed(["slow_motion", "anticipation", "path", ""]))
	assert_true(CardCombos.STRATEGY_MODE in CardCombos.formed(["path", "", "flask", "slow_motion", "anticipation"]), "apart, any order")
	assert_false(CardCombos.STRATEGY_MODE in CardCombos.formed(["slow_motion", "anticipation", "level_up"]), "Level-up is not a member")
	assert_true(CardCombos.STRATEGY_MODE in CardCombos.ANYWHERE)
	assert_true(CardCombos.legendary(CardCombos.STRATEGY_MODE))
	assert_lte(String(CardCombos.DESC[CardCombos.STRATEGY_MODE]).length(), 22)
	assert_eq(CardCombos.DESC[CardCombos.STRATEGY_MODE], "FIGHTS ARE TURNS NOW")
	assert_eq(CardCombos.legend_lines(CardCombos.STRATEGY_MODE), ["FIGHTS ARE TURNS NOW", "3 ACTIONS A TURN, THEN THE ENEMIES PLAY"] as Array[String])
	assert_eq(CardCombos.source(CardCombos.STRATEGY_MODE), "slow_motion")
	for row: Array in CardCombos.TABLE:
		assert_false(String(row[0]) in ["STEP MODE", "HOUSE EDGE"], "gone from the table")
	var consts := (CardCombos as Script).get_script_constant_map()
	assert_false(consts.has("STEP_MODE") or consts.has("HOUSE_EDGE"))
	assert_false(CardCombos.formed(["level_up", "slow_motion", "anticipation", "gold"]).any(
		func(n: String) -> bool: return n in ["STEP MODE", "HOUSE EDGE"]))
	assert_false(load("res://card/modules/mod_gold.gd").new().has_method(&"house_stop"))
	assert_false(load("res://card/modules/mod_slow_motion.gd").new().has_method(&"add_turns"))


# --- 2. the turns -------------------------------------------------------------------------------------

func test_a_fight_becomes_turns_the_world_held_on_yours_then_exactly_one_second() -> void:
	await _boot()
	_combo()
	var foe := await _fight(Vector2(330, 0))
	await _until_your_turn()
	var s := game.strategy
	assert_true(s.your_turn(), "a fight with the combo: your turn")
	assert_eq(s.turn, 1)
	assert_true(get_tree().paused, "the world is held")
	assert_true(HumanInput.turn_hold, "the keys move nothing")
	var at := foe.global_position
	var t0 := RunState.game_time
	await wait_physics_frames(20)
	assert_eq(foe.global_position, at, "nothing moves on your turn")
	assert_eq(RunState.game_time, t0, "the game's clock waits")
	assert_true(s.end_turn())
	assert_false(get_tree().paused)
	await _until_your_turn()
	assert_eq(s.turn, 2)
	assert_almost_eq(RunState.game_time - t0, Tuning.card_strategy_enemy_s, 0.0001, "exactly one second of the game ran")
	assert_almost_eq(s.last_ran, Tuning.card_strategy_enemy_s, 0.0001)
	assert_ne(foe.global_position, at, "the beetle walked on its turn")
	assert_true(get_tree().paused, "and it is held again")
	assert_eq(s.actions, Tuning.card_strategy_actions, "the actions refilled (M132.4)")


func test_out_of_fights_play_is_real_time() -> void:
	await _boot()
	_combo()
	await _kill_all()
	await wait_physics_frames(3)
	assert_true(game.room().cleared)
	assert_false(game.strategy.fighting(), "a cleared room: no turns")
	assert_false(get_tree().paused)
	assert_false(HumanInput.turn_hold)
	# The fight ends with its last enemy: real time again.
	var foe := await _fight()
	await _until_your_turn()
	assert_true(game.strategy.fighting())
	(Component.find(foe, Health) as Health).kill(DamageInfo.make(999.0, &"projectile", &"player", foe.global_position))
	await wait_physics_frames(4)
	assert_false(game.strategy.fighting(), "the room is clean: the turns end")
	assert_false(get_tree().paused)
	assert_false(HumanInput.turn_hold)


func test_without_the_combo_a_fight_is_real_time() -> void:
	await _boot()
	assert_true(game.card.slot_in("slow_motion", 0))
	assert_true(game.card.slot_in("anticipation", 1))
	await _fight()
	await wait_physics_frames(5)
	assert_false(game.strategy.fighting())
	assert_false(get_tree().paused)


# --- 3. your actions ----------------------------------------------------------------------------------

func test_a_move_is_clamped_to_its_ring_and_costs_one_action() -> void:
	await _boot()
	_combo()
	await _fight(Vector2(330, -100))
	await _until_your_turn()
	var s := game.strategy
	var from: Vector2 = game.player.global_position
	var mid := StageRoom.floor_rect().get_center()
	var dir := (mid - from).normalized() if mid.distance_to(from) > 1.0 else Vector2.DOWN
	if game._on_block(from + dir * Tuning.card_strategy_move, 20.0):
		dir = Vector2.LEFT if from.x > mid.x else Vector2.RIGHT
	assert_eq(s.mode, CardStrategy.MOVE, "a turn starts on MOVE")
	assert_true(s.move_to(from + dir * 2000.0))
	assert_lte(game.player.global_position.distance_to(from), Tuning.card_strategy_move + 1.0, "never past the ring (80 art px)")
	assert_true(StageRoom.floor_rect().has_point(game.player.global_position), "on the floor")
	assert_eq(s.actions, Tuning.card_strategy_actions - 1, "M132.4: a move costs one action")
	assert_true(s.can_move() and s.can_move(true), "another movement costs another action")
	assert_eq(s.mode, CardStrategy.SHOT, "then SHOT is offered")
	assert_eq(Tuning.card_strategy_move, 5.0 * Tuning.TILE)


func test_a_dash_reaches_further_costs_an_action_and_clears_the_shots_on_its_line() -> void:
	await _boot()
	_combo()
	await _fight(Vector2(0, 260))
	await _until_your_turn()
	var s := game.strategy
	var from: Vector2 = game.player.global_position
	var mid := StageRoom.floor_rect().get_center()
	var to := from + Vector2(-1 if from.x > mid.x else 1, 0) * 340.0
	var shot := await _enemy_shot(from.lerp(to, 0.5) + Vector2(0, 10), Vector2(0, -200))
	var aside := await _enemy_shot(from.lerp(to, 0.5) + Vector2(0, 120), Vector2(0, -200))
	assert_true(s.your_turn())
	s.mode = CardStrategy.DASH
	assert_true(s.move_to(to, true))
	assert_almost_eq(game.player.global_position.distance_to(from), 340.0, 1.5, "inside the 130 px ring (390 world px)")
	assert_eq(s.actions, Tuning.card_strategy_actions - 1, "M132.4: a dash costs one action")
	assert_true(shot.is_queued_for_deletion() or bool(shot.get(&"_dead")), "the shot on its line is gone")
	assert_false(aside.is_queued_for_deletion(), "one off the line stays")
	assert_eq(Tuning.card_strategy_dash, 390.0)


func test_shots_land_at_once_on_your_turn_until_the_actions_run_out() -> void:
	await _boot()
	_combo()
	var foe := await _fight(Vector2(240, 0))
	await _until_your_turn()
	var s := game.strategy
	var h := Component.find(foe, Health) as Health
	var hp0 := h.hp()
	s.mode = CardStrategy.SHOT
	assert_true(s.shoot_at(foe.global_position))
	await wait_physics_frames(2)
	assert_true(s.your_turn() and get_tree().paused, "still your turn, the world held")
	assert_lt(h.hp(), hp0, "the shot landed at once")
	assert_eq(s.actions, Tuning.card_strategy_actions - 1)
	assert_eq(get_tree().get_nodes_in_group(&"player_projectile").filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()).size(), 0, "no shot of yours waits in the air")
	var hp1 := h.hp()
	assert_true(s.shoot_at(foe.global_position))
	await wait_physics_frames(2)
	assert_lt(h.hp(), hp1, "the second one too")
	assert_true(s.shoot_at(foe.global_position), "M132.4: a third (3 actions)")
	assert_eq(s.actions, 0)
	assert_false(s.shoot_at(foe.global_position), "no action left")
	assert_true(s.off(CardStrategy.SHOT) and s.off(CardStrategy.DASH) and s.off(CardStrategy.MOVE))


func test_keys_and_clicks_act_on_your_turn() -> void:
	await _boot()
	_combo()
	await _fight(Vector2(330, 0))
	await _until_your_turn()
	var s := game.strategy
	var ev := InputEventKey.new()
	ev.pressed = true
	ev.keycode = KEY_2
	game._unhandled_input(ev)
	assert_eq(s.mode, CardStrategy.DASH, "2: DASH")
	ev.keycode = KEY_1
	game._unhandled_input(ev)
	assert_eq(s.mode, CardStrategy.MOVE, "1: MOVE")
	# A click in the room moves (the ui point 30 art px left of the player).
	var me: Vector2 = game.player.global_position
	var ui := me / CardGame.WORLD_PX + Vector2(game.room_at) + Vector2(-30, 0)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = game._ui.position + ui * game.k
	game._unhandled_input(click)
	assert_eq(s.actions, Tuning.card_strategy_actions - 1, "the click moved")
	assert_almost_eq(game.player.global_position.x, me.x - 90.0, 3.5)
	# A click on the bar's END TURN, then Space on the next turn.
	var end: Dictionary = s.buttons().filter(func(b: Dictionary) -> bool: return b["id"] == CardStrategy.END)[0]
	click.position = game._ui.position + (end["rect"] as Rect2).get_center() * game.k
	game._unhandled_input(click)
	assert_false(s.your_turn(), "END TURN")
	await _until_your_turn()
	ev.keycode = KEY_SPACE
	game._unhandled_input(ev)
	assert_false(s.your_turn(), "Space ends the turn too")


# --- 4. Anticipation's forecast -----------------------------------------------------------------------

func test_the_forecast_flags_a_spot_a_shot_or_a_walker_reaches() -> void:
	await _boot()
	_combo()
	var foe := await _fight(Vector2(330, 0))
	await _until_your_turn()
	var s := game.strategy
	var me: Vector2 = game.player.global_position
	var spot := me + Vector2(0, -150)
	await _enemy_shot(spot + Vector2(-200, 0), Vector2(300, 0))
	var fc := s.forecast(spot)
	assert_true(bool(fc["hit"]), "the shot's line crosses that spot within its second")
	assert_eq((fc["shots"] as Array).size(), 1)
	assert_true(bool((fc["shots"] as Array)[0][2]))
	var far := s.forecast(spot + Vector2(0, 200))
	assert_false((far["shots"] as Array)[0][2], "a spot off its line is not hit by it")
	assert_eq((fc["walkers"] as Array).size(), 1, "the beetle walks")
	var beside := s.forecast(foe.global_position + Vector2(-50, 0))
	assert_true(bool(beside["hit"]), "a spot beside the beetle gets bitten")


# --- 5. modules and saves -------------------------------------------------------------------------

func test_slow_motion_sleeps_and_parry_waits_on_your_turn() -> void:
	await _boot()
	_combo()
	await _fight()
	await _until_your_turn()
	var slow := game.card.module("slow_motion")
	slow.set(&"held", true)
	game.strategy.end_turn()
	await wait_physics_frames(5)
	assert_false(bool(slow.get(&"active")), "no slow in a turn fight")
	assert_true(bool(slow.call(&"widget_state")["stop"]), "its widget shows the pause bars")
	slow.set(&"held", false)
	assert_true(game.turn_fight())


func test_an_old_save_naming_step_mode_and_house_edge_still_loads() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://m128_check"))
	var raw := SaveGame.new_state()
	raw[CardProfile.DISCOVERED] = {"modules": [], "guns": [], "combos": ["BULLET TIME", "HOUSE EDGE", "STEP MODE"]}
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(raw))
	f.close()
	CardProfile.path = TEST_SAVE
	CardProfile.force = true
	CardProfile.load_profile()
	assert_true("STEP MODE" in CardProfile.found("combos"), "the old names stay in the save")
	var n := CardGame.combo_counts()
	assert_eq(n.x, 1, "only BULLET TIME counts as found")
	var names := {}
	for row: Array in CardCombos.TABLE:
		names[String(row[0])] = true
	assert_eq(n.y, names.size())
	var b := PatchBoard.new()
	b.setup("M128")
	add_child_autofree(b)
	assert_false(b.entries.any(func(e: Dictionary) -> bool: return String(e["name"]) in ["STEP MODE", "HOUSE EDGE"]), "no cell for them")
	assert_true(b.entries.any(func(e: Dictionary) -> bool: return String(e["name"]) == CardCombos.STRATEGY_MODE))
