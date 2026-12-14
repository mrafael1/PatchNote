extends GutTest
## M132.4 (owner feedback 2026-12-15 on STRATEGY MODE / STRATEGY SQUAD): your turn is one pool of
## Tuning.card_strategy_actions (3) actions, any mix (MOVE, DASH, SHOT, RELOAD: 1 each; END TURN
## free); the old 1 move + 2 shots allowances are gone. STRATEGY SQUAD's monsters play after your
## turn, in a SQUAD phase of their own (the world still held), one after the other in team order,
## Tuning.card_squad_actions (2) each; NEXT (Tab) passes; after the last the enemies play. T's tag
## has a big key cap. These fail on the M132.3 tree (82cd674): a 3rd move, a 3rd shot and a 2nd move
## after a dash are refused there, a dash and RELOAD cost a shot, END TURN goes straight to the
## enemies with the monsters ordered inside your turn, and there is no CardStrategy.actions /
## squad_turn / TAG_CAP_H / tag_cap_w / Tuning.card_strategy_actions.

const TEST_LOG := "user://m132_4_check/runs.jsonl"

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


## STRATEGY MODE in bays 0 2 3 (its showcase seen).
func _combo() -> void:
	game.legends_shown[CardCombos.STRATEGY_MODE] = true
	for i in 3:
		assert_true(game.card.slot_in(["slow_motion", "anticipation", "path"][i], [0, 2, 3][i]))


## STRATEGY SQUAD (Trainer in bay 1) with `n` monsters captured beside the player. Returns the Trainer.
func _squad(n: int) -> CardModule:
	game.legends_shown[CardCombos.STRATEGY_MODE] = true
	game.legends_shown[CardCombos.STRATEGY_SQUAD] = true
	var ids := ["slow_motion", "trainer", "anticipation", "path"]
	for i in 4:
		assert_true(game.card.slot_in(ids[i], i))
	var tr := game.card.module("trainer")
	tr.set(&"state", 1)   # a second cage
	await _kill_all()
	for k in n:
		var e := CardFoes.spawn("beetle", game.player.global_position + [Vector2(-90, 0), Vector2(90, 40)][k]) as Node2D
		await wait_physics_frames(2)
		assert_true(bool(tr.call(&"capture", e, true)), "captured %d" % k)
		await wait_physics_frames(2)
	assert_eq((tr.get(&"team") as Array).size(), n)
	return tr


## A fight: a tough beetle at `off` from the player; then your turn.
func _fight(off := Vector2(330, 0)) -> Node2D:
	game.room().cleared = false
	var foe := CardFoes.spawn("beetle", game.player.global_position + off) as Node2D
	await wait_physics_frames(2)
	var h := Component.find(foe, Health) as Health
	h.base_max_hp = 500.0
	h.hp_ratio = 1.0
	await _until_your_turn()
	return foe


func _until_your_turn() -> void:
	for i in 200:
		if game.strategy.your_turn():
			return
		await wait_physics_frames(1)


func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.pressed = true
	ev.keycode = code
	ev.physical_keycode = code
	game._unhandled_input(ev)


## A spot `d` world px from `from` toward the floor's middle (or sideways), off the blocks.
func _toward_mid(from: Vector2, d: float) -> Vector2:
	var mid := StageRoom.floor_rect().get_center()
	var dir := (mid - from).normalized() if mid.distance_to(from) > 1.0 else Vector2.DOWN
	return from + dir * d


# --- 1. three actions, any mix -------------------------------------------------------------------------

func test_the_old_allowances_are_gone_and_a_turn_has_three_actions() -> void:
	assert_eq(Tuning.card_strategy_actions, 3)
	assert_eq(Tuning.card_squad_actions, 2)
	assert_eq(Tuning.get("card_strategy_shots"), null, "the shot allowance's Tuning key is gone")
	var s := CardStrategy.new()
	assert_eq(s.get(&"moved"), null, "no move allowance")
	assert_eq(s.get(&"shots"), null, "no shot allowance")
	for m: StringName in [&"select_unit", &"unit_at", &"_deal_squad"]:
		assert_false(s.has_method(m), "M132.3's unit selection is gone: %s" % m)
	assert_eq(CardCombos.legend_lines(CardCombos.STRATEGY_MODE)[1], "3 ACTIONS A TURN, THEN THE ENEMIES PLAY")


func test_three_shots_are_allowed_and_a_fourth_is_refused() -> void:
	await _boot()
	_combo()
	var foe := await _fight(Vector2(240, 0))
	var s := game.strategy
	assert_eq(s.actions, 3)
	var h := Component.find(foe, Health) as Health
	s.mode = CardStrategy.SHOT
	for k in 3:
		var hp := h.hp()
		assert_true(s.shoot_at(foe.global_position), "shot %d" % (k + 1))
		await wait_physics_frames(2)   # it enters the tree next tick; tick() lands it (as in test_m128)
		assert_true(s.your_turn())
		assert_lt(h.hp(), hp, "shot %d landed" % (k + 1))
		assert_eq(s.actions, 2 - k)
	assert_false(s.shoot_at(foe.global_position), "a 4th is refused")
	assert_false(s.can_move() or s.can_move(true) or s.can_reload(), "nothing else either")
	assert_true(s.your_turn(), "END TURN stays yours to press")
	assert_true(s.end_turn(), "and costs nothing")


func test_three_moves_are_allowed_and_a_fourth_is_refused() -> void:
	await _boot()
	_combo()
	await _fight(Vector2(330, -100))
	var s := game.strategy
	for k in 3:
		var from: Vector2 = game.player.global_position
		assert_true(s.move_to(_toward_mid(from, 60.0)), "move %d" % (k + 1))
		assert_lte(game.player.global_position.distance_to(from), Tuning.card_strategy_move + 1.0)
		assert_eq(s.actions, 2 - k)
	assert_false(s.move_to(_toward_mid(game.player.global_position, 60.0)), "a 4th is refused")
	assert_true(s.off(CardStrategy.MOVE) and s.off(CardStrategy.DASH) and s.off(CardStrategy.SHOT))


func test_any_mix_dash_and_reload_cost_one_action_each() -> void:
	await _boot()
	_combo()
	var foe := await _fight(Vector2(330, 0))
	var s := game.strategy
	# DASH: 1 action (it cost a shot before), and a move after it is still allowed.
	assert_true(s.move_to(_toward_mid(game.player.global_position, 200.0), true))
	assert_eq(s.actions, 2, "DASH costs 1")
	assert_true(s.move_to(_toward_mid(game.player.global_position, 40.0)), "a MOVE after a DASH")
	assert_eq(s.actions, 1)
	# RELOAD: 1 action (no Time-reload on the card).
	var w := game.loadout().current()
	w.mag_left = 0
	assert_eq(s.reload_cost(), "1 ACTION")
	assert_eq(s.readout(CardStrategy.RELOAD), "1 ACTION")
	assert_true(s.reload())
	assert_eq(s.actions, 0, "RELOAD costs 1")
	assert_false(s.shoot_at(foe.global_position), "the 4th action (a shot) is refused")
	# The button texts: no shot cost anywhere.
	for id: String in [CardStrategy.MOVE, CardStrategy.DASH, CardStrategy.SHOT, CardStrategy.RELOAD, CardStrategy.END]:
		assert_false(s.readout(id).contains("SHOT"), "%s: %s" % [id, s.readout(id)])
	assert_eq(s.readout(CardStrategy.DASH), "%d TILES" % roundi(Tuning.card_strategy_dash / Tuning.TILE))
	# Next turn: refilled.
	s.end_turn()
	await _until_your_turn()
	assert_eq(s.actions, 3)


# --- 2. the squad's own turn ---------------------------------------------------------------------------

func test_the_squad_cannot_act_during_your_turn() -> void:
	await _boot()
	await _squad(2)
	await _fight()
	var s := game.strategy
	assert_true(s.your_turn())
	assert_false(s.squad_turn())
	assert_eq(s.unit, -1)
	for i in 2:
		assert_false(s.can_unit_move(i) or s.can_unit_act(i), "monster %d waits" % i)
		assert_false(s.unit_move(i, s.unit_body(i).global_position + Vector2(40, 0)), "monster %d: no order" % i)
	_key(KEY_TAB)
	assert_true(s.your_turn(), "Tab does nothing on your turn")
	assert_eq(s.unit, -1)
	assert_eq(s.button_ids(), [CardStrategy.MOVE, CardStrategy.DASH, CardStrategy.SHOT, CardStrategy.RELOAD, CardStrategy.END] as Array[String])
	# A click on a monster does not select it: the player's MOVE goes there.
	var a := s.actions
	assert_true(s.act(s.unit_body(0).global_position + Vector2(0, -12)))
	assert_eq(s.unit, -1)
	assert_eq(s.actions, a - 1, "the click was your MOVE")
	assert_eq(s.unit_moves, 0)


func test_after_end_turn_the_squad_plays_monster_by_monster_then_the_enemies() -> void:
	await _boot()
	var tr := await _squad(2)
	var foe := await _fight()
	var s := game.strategy
	var t0 := RunState.game_time
	assert_eq(s.readout(CardStrategy.END), "SQUAD PLAYS")
	_key(KEY_SPACE)
	assert_true(s.squad_turn(), "END TURN: the SQUAD phase")
	assert_eq(s.plate_label(), "SQUAD TURN")
	assert_true(get_tree().paused, "the world still held")
	assert_eq(s.squad_units(), [0, 1] as Array[int])
	assert_eq(s.unit, 0, "team order: the first monster")
	assert_false(s.can_unit_move(1), "the second waits its go")
	assert_eq(s.readout(CardStrategy.NEXT), s.unit_name(1))
	# Monster 0: two moves (any mix), a third refused; spent, it hands over by itself.
	var b0 := s.unit_body(0)
	assert_true(s.unit_move(0, b0.global_position + Vector2(0, 60)))
	assert_eq(s.unit_actions(0), 1)
	assert_eq(s.unit, 0, "one action left: still its go")
	assert_true(s.unit_move(0, b0.global_position + Vector2(0, 60)))
	assert_eq(s.unit_actions(0), 0)
	assert_false(s.unit_move(0, b0.global_position + Vector2(0, 60)), "a 3rd is refused")
	assert_eq(s.unit, 1, "spent: the second monster is up")
	assert_true(s.squad_turn())
	assert_eq(s.unit_actions(1), Tuning.card_squad_actions)
	assert_eq(s.readout(CardStrategy.NEXT), "FOES")
	# Monster 1: an attack, then NEXT (Tab) passes: after the last, the enemies play.
	var b1 := s.unit_body(1)
	foe.global_position = b1.global_position + Vector2(50, 0)
	var h := Component.find(foe, Health) as Health
	var hp0 := h.hp()
	s.mode = CardStrategy.ATTACK
	assert_true(s.act(foe.global_position), "a click: its ATTACK")
	assert_lt(h.hp(), hp0)
	assert_eq(s.unit_actions(1), 1)
	assert_eq(RunState.game_time, t0, "the squad's turn runs no game time")
	_key(KEY_TAB)
	assert_false(s.squad_turn())
	assert_false(s.your_turn())
	assert_false(get_tree().paused, "the enemies' turn: the world runs")
	assert_eq(s.unit, -1)
	await _until_your_turn()
	assert_almost_eq(RunState.game_time - t0, Tuning.card_strategy_enemy_s, 0.0001, "one second of the enemies")
	assert_eq(s.unit_moves, 2)
	assert_eq(s.unit_attacks, 1)
	assert_eq(int(tr.get(&"team_shots")), 0)


func test_end_turn_in_the_squad_phase_skips_to_the_enemies_and_no_squad_means_no_phase() -> void:
	await _boot()
	await _squad(2)
	await _fight()
	var s := game.strategy
	s.end_turn()
	assert_true(s.squad_turn())
	_key(KEY_SPACE)
	assert_false(s.squad_turn(), "Space in the squad phase: the enemies play")
	assert_false(get_tree().paused)
	await _until_your_turn()
	# The monsters asleep: no squad phase, END TURN goes straight to the enemies.
	var team: Array = game.card.module("trainer").get(&"team")
	for m: Dictionary in team:
		m["asleep"] = true
	assert_eq(s.squad_count(), 0)
	assert_eq(s.readout(CardStrategy.END), "FOES PLAY %d S" % roundi(Tuning.card_strategy_enemy_s))
	s.end_turn()
	assert_false(s.squad_turn())
	assert_false(get_tree().paused)


# --- 3. T's tag ---------------------------------------------------------------------------------------

func test_t_tag_has_a_big_padded_key_cap_level_with_its_text() -> void:
	var cap := CardStrategy.toggle_cap()
	# The big cap: the display font's capital (9 rows), with a clear row above and below and
	# TAG_KEY_PAD columns each side, inside the rim; the lip under it.
	assert_eq(CardStrategy.TAG_CAP_H, 15.0)
	assert_eq(CardStrategy.TAG_GLYPH_Y, 2.0, "one clear row between the rim and the glyph (M132.3: none)")
	assert_eq(CardStrategy.TAG_GLYPH_Y + 9.0 + 1.0 + 2.0 + 1.0, CardStrategy.TAG_CAP_H, "glyph, a clear row, the lip, the rim")
	assert_gte(CardStrategy.TAG_KEY_PAD, 3.0)
	assert_eq(CardStrategy.tag_cap_w(cap), KitArt.text_width(cap, true) + 2.0 * CardStrategy.TAG_KEY_PAD + 2.0)
	assert_gt(CardStrategy.tag_cap_w(cap), CardStrategy.cap_w(cap), "wider than the M132.3 cap")
	# In the tag: 2 rows of the tag above and below the cap, the plate as high as the tag.
	assert_eq(CardStrategy.TAG_H, 19.0)
	assert_eq(CardStrategy.PLATE_H, CardStrategy.TAG_H, "the plate and the tag level")
	assert_eq(CardStrategy.TAG_CAP.y, 2.0)
	assert_eq(CardStrategy.TAG_H - (CardStrategy.TAG_CAP.y + CardStrategy.TAG_CAP_H), 2.0, "as much under the cap as over it")
	# The text and the cap share a centre line; the plate's big text too.
	var cap_mid := CardStrategy.TAG_CAP.y + CardStrategy.TAG_CAP_H / 2.0
	var text_mid := CardStrategy.tag_text_at("REAL TIME").y + CardStrategy.TEXT_ROWS / 2.0
	assert_almost_eq(text_mid, cap_mid, 0.51, "REAL TIME level with the cap")
	assert_almost_eq(CardStrategy.PLATE_TEXT_Y + 9.0 / 2.0, CardStrategy.PLATE_H / 2.0, 0.51, "the plate's text centred")
	# The panel's top row holds the cap clear of its dither row and the buttons.
	assert_lte(CardStrategy.TAG_CAP.y + CardStrategy.TAG_CAP_H, CardStrategy.PANEL_HEAD - 3.0)
	assert_almost_eq(CardStrategy.HEAD_TEXT_Y + CardStrategy.TEXT_ROWS / 2.0, cap_mid, 0.51, "the top row's text level with the cap")
	# The boss room's panel on top under the taller plate.
	assert_gte(CardStrategy.TOP_Y_BOSS, CardStrategy.PLATE_Y_BOSS + CardStrategy.PLATE_H + 2.0)
