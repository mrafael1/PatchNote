extends GutTest
## M128.1 (owner 2026-12-14, mockup v43): STRATEGY DECK, the 4-chip STRATEGY MODE (Slow motion +
## Anticipation + Path + Booster, anywhere): your turn's actions are a hand: draw 4 from a deck (MOVE,
## DASH, SHOT, and the bullet-mod cards of the guns you hold), play up to 3; a hand with no movement
## gets a MOVE. The draw is on RunState.pick_rng. These fail on M128: no STRATEGY_DECK in CardCombos,
## deck_on() is false (no hand).

const TEST_LOG := "user://m128_1_check/runs.jsonl"

var game: CardGame


func before_each() -> void:
	SaveGame.go_inert()
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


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


func _boot(seed_no := 7) -> void:
	CardGame.next_stage_no = 1
	CardGame.next_seed = seed_no
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func _kill_all() -> void:
	for round_n in 3:
		for e in get_tree().get_nodes_in_group(&"enemy"):
			var h := Component.find(e, Health) as Health
			if h != null and not h.dead:
				h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))
		await wait_physics_frames(4)
	for p in get_tree().get_nodes_in_group(&"enemy_projectile"):
		p.queue_free()
	await wait_physics_frames(1)


func _deck_combo() -> void:
	game.legends_shown[CardCombos.STRATEGY_MODE] = true
	game.legends_shown[CardCombos.STRATEGY_DECK] = true
	var ids := ["slow_motion", "anticipation", "path", "booster"]
	for i in 4:
		assert_true(game.card.slot_in(ids[i], i))


func _fight() -> Node2D:
	await _kill_all()
	game.room().cleared = false
	var foe := CardFoes.spawn("beetle", game.player.global_position + Vector2(260, 0)) as Node2D
	await wait_physics_frames(2)
	var h := Component.find(foe, Health) as Health
	h.base_max_hp = 500.0
	h.hp_ratio = 1.0
	for i in 200:
		if game.strategy.your_turn():
			break
		await wait_physics_frames(1)
	return foe


func _first(c: String) -> int:
	for i in game.strategy.hand.size():
		if game.strategy.hand[i]["c"] == c and game.strategy.card_open(i):
			return i
	return -1


func test_strategy_deck_forms_with_booster_anywhere() -> void:
	assert_true(CardCombos.STRATEGY_DECK in CardCombos.formed(["booster", "path", "", "anticipation", "slow_motion"]))
	assert_false(CardCombos.STRATEGY_DECK in CardCombos.formed(["path", "anticipation", "slow_motion"]), "three chips: STRATEGY MODE only")
	assert_true(CardCombos.STRATEGY_MODE in CardCombos.formed(["booster", "path", "anticipation", "slow_motion"]), "the 3-chip one stays formed")
	assert_true(CardCombos.STRATEGY_DECK in CardCombos.ANYWHERE)
	assert_true(CardCombos.legendary(CardCombos.STRATEGY_DECK))
	assert_lte(String(CardCombos.DESC[CardCombos.STRATEGY_DECK]).length(), 22)
	assert_eq(CardCombos.legend_lines(CardCombos.STRATEGY_DECK), ["YOUR ACTIONS ARE A HAND OF CARDS", "DRAW 4 EACH TURN, PLAY UP TO 3"] as Array[String])
	assert_eq(CardCombos.source(CardCombos.STRATEGY_DECK), "booster")


func test_your_turn_draws_four_and_plays_up_to_three() -> void:
	await _boot()
	_deck_combo()
	await _fight()
	var s := game.strategy
	assert_true(s.your_turn())
	assert_true(s.deck_on())
	assert_eq(s.hand.size(), Tuning.card_strategy_draw)
	assert_true(s.hand.any(func(h: Dictionary) -> bool: return h["c"] == CardStrategy.MOVE or h["c"] == CardStrategy.DASH), "a movement in every hand")
	assert_eq(s.draws, 1)
	assert_false(s.shoot_at(s.game.player.global_position + Vector2(100, 0)), "nothing selected: nothing plays")
	var n := 0
	for k in 6:
		var i := -1
		for j in s.hand.size():
			if s.card_open(j):
				i = j
				break
		if i < 0:
			break
		assert_true(s.select_card(i))
		var c := String(s.hand[i]["c"])
		var ok: bool
		if c == CardStrategy.MOVE or c == CardStrategy.DASH:
			ok = s.move_to(s.game.player.global_position + Vector2(-60, 0), c == CardStrategy.DASH)
		else:
			ok = s.shoot_at(s.game.player.global_position + Vector2(200, 0))
		assert_true(ok, "card %s plays" % c)
		n += 1
		await wait_physics_frames(1)
	assert_eq(n, Tuning.card_strategy_play, "three cards, then the hand is spent")
	assert_eq(s.played, 3)
	assert_eq(s.hand.filter(func(h: Dictionary) -> bool: return bool(h["used"])).size(), 3)
	assert_eq(s.shots, Tuning.card_strategy_shots, "no shot pips spent in the hand")
	s.end_turn()
	for i in 200:
		if s.your_turn():
			break
		await wait_physics_frames(1)
	assert_eq(s.draws, 2, "a new hand each turn")
	assert_eq(s.played, 0)


func test_the_draw_is_on_pick_rng_and_replays_per_seed() -> void:
	await _boot()
	_deck_combo()
	await _fight()
	var gp_before := RunState.gameplay_rng.state
	var hands: Array = []
	for k in 3:
		var st := RunState.pick_rng.state
		game.strategy.draw()
		assert_ne(RunState.pick_rng.state, st, "the shuffle draws from pick_rng")
		hands.append(game.strategy.hand.map(func(h: Dictionary) -> String: return h["c"]))
	assert_eq(RunState.gameplay_rng.state, gp_before, "never gameplay_rng")
	# Same pick_rng state, same hands.
	RunState.pick_rng.seed = 99
	RunState.pick_rng.state = 1234
	game.strategy.draw()
	var a: Array = game.strategy.hand.map(func(h: Dictionary) -> String: return h["c"])
	RunState.pick_rng.seed = 99
	RunState.pick_rng.state = 1234
	game.strategy.draw()
	var b: Array = game.strategy.hand.map(func(h: Dictionary) -> String: return h["c"])
	assert_eq(a, b)


func test_a_hand_with_no_movement_gets_a_move_and_one_movement_a_turn() -> void:
	await _boot()
	_deck_combo()
	await _fight()
	var s := game.strategy
	var forced := 0
	for k in 60:
		s.draw()
		var moves := s.hand.filter(func(h: Dictionary) -> bool: return h["c"] == CardStrategy.MOVE or h["c"] == CardStrategy.DASH).size()
		assert_gt(moves, 0)
		if moves == 1 and s.hand[0]["c"] == CardStrategy.MOVE:
			forced += 1
	assert_gt(forced, 0, "some hands needed the forced MOVE")
	# Two movement cards: the second is locked once one is played.
	s.hand = [{"c": CardStrategy.MOVE, "used": false}, {"c": CardStrategy.DASH, "used": false},
		{"c": CardStrategy.SHOT, "used": false}, {"c": CardStrategy.SHOT, "used": false}]
	s.played = 0
	s.moved = false
	assert_true(s.select_card(0))
	assert_true(s.move_to(game.player.global_position + Vector2(-40, 0)))
	assert_false(s.card_open(1), "the DASH card is locked: one movement a turn")
	assert_true(s.card_open(2))


func test_bullet_mod_cards_come_from_the_guns_and_shape_the_shot() -> void:
	await _boot()
	_deck_combo()
	var foe := await _fight()
	var s := game.strategy
	assert_false(CardStrategy.PIERCE in s.deck(), "no mod: no mod card")
	var w := game.loadout().current()
	w.card_mods.append({"id": "pierce", "gold": false})
	w.card_mods.append({"id": "bounce", "gold": false})
	var d := s.deck()
	assert_true(CardStrategy.PIERCE in d)
	assert_true(CardStrategy.HEAVY in d, "another mod is HEAVY")
	assert_false(CardStrategy.SPLIT in d)
	w.card_mods.clear()
	# A HEAVY card doubles the shot's damage: compare with a plain SHOT.
	var h := Component.find(foe, Health) as Health
	s.hand = [{"c": CardStrategy.SHOT, "used": false}, {"c": CardStrategy.HEAVY, "used": false},
		{"c": CardStrategy.MOVE, "used": false}, {"c": CardStrategy.SHOT, "used": false}]
	s.played = 0
	var hp0 := h.hp()
	assert_true(s.select_card(0))
	assert_true(s.shoot_at(foe.global_position))
	await wait_physics_frames(2)
	var plain := hp0 - h.hp()
	assert_gt(plain, 0.0)
	var hp1 := h.hp()
	assert_true(s.select_card(1))
	assert_true(s.shoot_at(foe.global_position))
	await wait_physics_frames(2)
	assert_almost_eq(hp1 - h.hp(), plain * 2.0, 0.01, "HEAVY: x2")
