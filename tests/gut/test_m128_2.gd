extends GutTest
## M128.2 (owner feedback 2026-12-14 on M128 / M128.1): the turn panel with a key cap on every button
## and card; RELOAD is an action (one of the two shots, M132.4 one of the 3 actions; the hand: one of the 3 plays; Time-reload's
## first a turn is free) and nothing reloads by itself in a turn fight; SHOT waits on an empty
## magazine; Infinite ammo needs no reload; elites, champions and bosses take
## Tuning.card_strategy_big_dmg damage in turn fights only; T turns STRATEGY MODE off and on; the
## hand was dealt out of a booster pack (M132.3: the hand is gone). These fail on the M128.1 tree
## (2e03eef): no CardStrategy.reload / toggle / panel_rect / deal_frac, no Health.taken_mult, and an
## empty gun there reloads by itself on the enemy's turn.

const TEST_LOG := "user://m128_2_check/runs.jsonl"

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
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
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


## STRATEGY MODE (bays 0 2 3); its showcase seen. (M132.3: STRATEGY DECK's hand and its tests are gone.)
func _combo() -> void:
	game.legends_shown[CardCombos.STRATEGY_MODE] = true
	var ids := ["slow_motion", "anticipation", "path"]
	var bays := [0, 2, 3]
	for i in 3:
		assert_true(game.card.slot_in(ids[i], int(bays[i])))


## A clean room, then a fight in it (a tough beetle, or `id`), until your turn.
func _fight(id := "beetle", off := Vector2(300, 0)) -> Node2D:
	await _kill_all()
	game.room().cleared = false
	var foe := CardFoes.spawn(id, game.player.global_position + off) as Node2D
	await wait_physics_frames(2)
	var h := Component.find(foe, Health) as Health
	h.base_max_hp = 500.0
	h.hp_ratio = 1.0
	await _until_your_turn()
	return foe


func _until_your_turn(frames := 200) -> void:
	for i in frames:
		if game.strategy.your_turn():
			return
		await wait_physics_frames(1)


func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.pressed = true
	ev.keycode = code
	ev.physical_keycode = code
	game._unhandled_input(ev)


# --- 1. RELOAD is an action ---------------------------------------------------------------------------

func test_an_empty_gun_cannot_shoot_and_reload_fills_it_at_once_for_a_shot() -> void:
	await _boot()
	_combo()
	var foe := await _fight()
	var s := game.strategy
	var w := game.loadout().current()
	assert_true(w.has_magazine())
	assert_false(s.can_reload(), "a full magazine: nothing to reload")
	assert_true(s.off(CardStrategy.RELOAD))
	w.mag_left = 0
	assert_true(s.empty())
	assert_false(s.can_shoot(), "SHOT waits on an empty magazine")
	assert_true(s.off(CardStrategy.SHOT))
	s.mode = CardStrategy.SHOT
	assert_false(s.shoot_at(foe.global_position))
	assert_eq(s.said, "EMPTY: RELOAD")
	assert_eq(s.actions, Tuning.card_strategy_actions, "a refused shot costs nothing")
	assert_true(s.can_reload())
	_key(KEY_R)
	assert_eq(w.mag_left, w.magazine(), "R: the magazine is full at once")
	assert_false(w.reloading())
	assert_eq(s.reloads, 1)
	assert_eq(s.actions, Tuning.card_strategy_actions - 1, "it cost one action (M132.4)")
	assert_true(s.shoot_at(foe.global_position), "and a shot fires")
	assert_true(s.shoot_at(foe.global_position), "and the last action's shot")
	assert_eq(s.actions, 0)
	w.mag_left = 0
	assert_false(s.can_reload(), "no action left: no RELOAD either")


func test_nothing_reloads_by_itself_in_a_turn_fight_and_real_time_reloads_again() -> void:
	await _boot()
	_combo()
	var foe := await _fight()
	var s := game.strategy
	var w := game.loadout().current()
	w.mag_left = 1
	s.mode = CardStrategy.SHOT
	assert_true(s.shoot_at(foe.global_position))
	assert_eq(w.mag_left, 0)
	assert_false(w.reloading(), "the last round starts no reload")
	s.end_turn()
	await _until_your_turn()
	assert_eq(s.turn, 2)
	assert_eq(w.mag_left, 0, "the enemy's turn reloaded nothing (M128 did)")
	assert_false(w.reloading())
	# Real time again (the fight over): an empty gun reloads as it would have.
	s.leave()
	assert_true(w.reloading(), "out of the turn fight the empty gun reloads")


func test_time_reload_makes_one_reload_a_turn_free() -> void:
	await _boot()
	_combo()
	assert_true(game.card.slot_in("time_reload", 1))
	await _fight()
	var s := game.strategy
	var w := game.loadout().current()
	w.mag_left = 0
	assert_eq(s.reload_cost(), "FREE")
	assert_true(s.reload())
	assert_eq(s.actions, Tuning.card_strategy_actions, "the first one is free")
	w.mag_left = 0
	assert_eq(s.reload_cost(), "1 ACTION")
	assert_true(s.reload())
	assert_eq(s.actions, Tuning.card_strategy_actions - 1, "the second costs an action")


func test_infinite_ammo_needs_no_reload() -> void:
	await _boot()
	_combo()
	assert_true(game.card.slot_in("infinite_ammo", 1))
	await wait_physics_frames(3)
	var foe := await _fight()
	var s := game.strategy
	var w := game.loadout().current()
	assert_true(w.card_endless)
	var mag := w.mag_left
	s.mode = CardStrategy.SHOT
	assert_true(s.shoot_at(foe.global_position))
	assert_true(s.shoot_at(foe.global_position))
	assert_eq(w.mag_left, mag, "no round spent")
	assert_false(s.empty())
	assert_false(s.reload_needed())
	assert_true(s.off(CardStrategy.RELOAD))
	assert_false(s.reload())
	assert_eq(s.said, "NO NEED")


# --- 2. the big ones in turn fights ----------------------------------------------------------------------

func test_elites_champions_and_bosses_take_more_damage_in_turn_fights_only() -> void:
	assert_eq(Tuning.card_strategy_big_dmg, 1.6)
	await _boot()
	_combo()
	var elite := await _fight(KitStage.ELITE)
	var s := game.strategy
	assert_true(s.fighting())
	assert_true(CardStrategy.big(elite))
	var beetle := CardFoes.spawn("beetle", game.player.global_position + Vector2(-260, 0)) as Node2D
	beetle.set_meta(&"card_champion", true)
	var plain := CardFoes.spawn("beetle", game.player.global_position + Vector2(0, 200)) as Node2D
	await wait_physics_frames(2)
	s.tick(0.0)
	for e: Node2D in [elite, beetle, plain]:
		var h := Component.find(e, Health) as Health
		h.base_max_hp = 500.0
		h.hp_ratio = 1.0
	var he := Component.find(elite, Health) as Health
	var hc := Component.find(beetle, Health) as Health
	var hp := Component.find(plain, Health) as Health
	for h: Health in [he, hc, hp]:
		var before := h.hp()
		h.take(DamageInfo.make(10.0, &"projectile", &"player", Vector2.ZERO))
		assert_almost_eq(before - h.hp(), 16.0 if h != hp else 10.0, 0.01, "x1.6 on the big ones, a common as ever")
	# T off: real time, the old numbers.
	s.toggle()
	assert_false(s.fighting())
	var b2 := he.hp()
	he.take(DamageInfo.make(10.0, &"projectile", &"player", Vector2.ZERO))
	assert_almost_eq(b2 - he.hp(), 10.0, 0.01, "out of turn fights an elite takes its plain damage")
	assert_eq(hc.taken_mult, 1.0)


func test_a_boss_takes_more_damage_in_a_turn_fight() -> void:
	await _boot()
	_combo()
	var boss := await _fight("boss", Vector2(0, -260))
	assert_true(CardStrategy.big(boss))
	assert_eq((Component.find(boss, Health) as Health).taken_mult, Tuning.card_strategy_big_dmg)


# --- 3. the toggle ----------------------------------------------------------------------------------------

func test_t_turns_strategy_mode_off_and_on() -> void:
	await _boot()
	_combo()
	await _fight()
	var s := game.strategy
	assert_true(s.your_turn())
	assert_eq(CardStrategy.TOGGLE_KEY, KEY_T)
	_key(KEY_T)
	assert_false(s.enabled)
	assert_false(s.fighting(), "OFF: real time at once")
	assert_false(get_tree().paused)
	assert_false(HumanInput.turn_hold)
	assert_true(s.idle_off(), "the OFF plate shows in the fight")
	await wait_physics_frames(5)
	assert_false(s.fighting(), "and stays real time")
	assert_true(game.card.has_combo(CardCombos.STRATEGY_MODE), "the combo stays formed")
	var notes := game.strategy_notes()
	assert_true(bool((notes[CardCombos.STRATEGY_MODE] as Array)[2]), "its chip greyed")
	assert_string_contains(String((notes[CardCombos.STRATEGY_MODE] as Array)[0]), "TURNS")
	_key(KEY_T)
	assert_true(s.enabled)
	assert_true(s.your_turn(), "ON in a fight: your turn at once")
	assert_true(get_tree().paused)
	assert_string_contains(String((game.strategy_notes()[CardCombos.STRATEGY_MODE] as Array)[0]), "REAL TIME")


func test_the_toggle_resets_when_the_combo_forms_again() -> void:
	await _boot()
	_combo()
	await wait_physics_frames(2)
	var s := game.strategy
	assert_true(s.enabled, "ON when the combo forms")
	s.toggle()
	assert_false(s.enabled)
	assert_eq(game.card.eject(3), "path")
	await wait_physics_frames(2)
	assert_false(s.on_card())
	assert_true(s.enabled, "the combo broke: ON again for its next forming")
	s.toggle()
	assert_true(s.enabled, "T does nothing without the combo")


# --- 4. the panel ------------------------------------------------------------------------------

func test_every_button_and_card_shows_its_key_and_the_panel_stays_in_the_room() -> void:
	await _boot()
	_combo()
	await _fight()
	var s := game.strategy
	var keys: Array = s.buttons().map(func(b: Dictionary) -> String: return String(b["key"]))
	assert_eq(keys, ["1", "2", "3", "R", "SPACE"])
	var room := Rect2(Vector2(game.room_at), Vector2(StageRoom.art_size()))
	var pr := s.panel_rect()
	assert_true(room.encloses(pr), "inside the room")
	assert_lte(pr.end.y, room.end.y - 16.0, "above the room's last row (the console line stays clear)")
	for b: Dictionary in s.buttons():
		assert_true(pr.encloses(b["rect"]), "%s on the panel" % b["id"])
	# A click on RELOAD reloads (the gun empty).
	game.loadout().current().mag_left = 0
	var r: Dictionary = s.buttons().filter(func(b: Dictionary) -> bool: return b["id"] == CardStrategy.RELOAD)[0]
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = game._ui.position + (r["rect"] as Rect2).get_center() * game.k
	game._unhandled_input(click)
	assert_eq(s.reloads, 1, "the RELOAD button")
