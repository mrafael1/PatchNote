extends GutTest
## M145.2 (pre-playtest bug pass, modules B): the beast form's end under the Rewire overlay frees the
## guns; CHEATER's security never walks into the next room; the beast's leap press is not also a
## blink or a slow; REROLL with nothing left to redraw costs nothing; a module knocked offline ends
## what only its tick would end; the Shop never turns a pending offer carrier into its room. Every
## test here fails without its fix.

const DT := 1.0 / 60.0
const TEST_LOG := "user://m145_2_check/runs.jsonl"

var game: CardGame


func before_each() -> void:
	SaveGame.go_inert()
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


func after_each() -> void:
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
	SaveGame.go_inert()


func _boot(room := "", seed_n := 7) -> void:
	CardGame.next_stage_no = 1
	CardGame.next_seed = seed_n
	CardGame.next_room = room
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true
	game.legends_shown[CardCombos.CHEATER] = true   # M127: CHEATER's showcase stops the game


func _slot(id: String, state := 0) -> CardModule:
	assert_true(game.card.slot_in(id, -1, state), "slot %s" % id)
	return game.card.module(id)


func _beast(t: CardModule) -> void:
	for i in Tuning.card_beast_kills:
		t.on_kill(null, DamageInfo.make(1.0, &"projectile", &"player"))
	t.set(&"pressed", true)
	t.tick(DT)
	assert_true(bool(t.call(&"in_form")), "the form runs")


func _security() -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not e.is_queued_for_deletion() and e.has_meta(&"card_security"):
			n += 1
	return n


# --- 7. the form ends under the Rewire overlay -------------------------------------------------------

func test_the_form_ending_under_the_rewire_overlay_leaves_the_guns_free() -> void:
	await _boot("terminal")
	await wait_physics_frames(4)
	assert_true(game.terminal.is_open, "the armory")
	var t := _slot("transform", CardModule.ONE)
	_beast(t)
	assert_true(bool(game.player.get(&"fire_locked")), "the guns wait in form")
	assert_true(game.terminal.open_rewire())
	t.tick(Tuning.card_beast_s_1 + 1.0)
	assert_false(bool(t.call(&"in_form")), "the form ran out under the overlay")
	game.terminal.close_rewire()
	t.tick(DT)
	assert_false(bool(game.player.get(&"fire_locked")), "the overlay's snapshot does not lock the guns again")


# --- 8. CHEATER caught after leaving the room ---------------------------------------------------------

func test_cheater_caught_after_the_player_left_sends_no_security_into_the_next_room() -> void:
	await _boot()
	_slot("gold")
	_slot("lucky_7")
	var m := _slot("shop")
	var shop_room := int(m.call(&"room_index"))
	game.enter_room(shop_room, "s")
	await wait_physics_frames(4)
	assert_eq(String(m.call(&"slot_mode")), "cheater")
	var r: Rect2 = m.call(&"slots_rect")
	game.player.global_position = Vector2(r.get_center().x, r.end.y - 8) * CardGame.WORLD_PX
	await wait_physics_frames(2)
	game.bits = 100
	var full := int(ceil(1.0 / Tuning.card_cheat_suspicion - 0.001))
	for i in full:
		assert_true(m.call(&"spin"), "spin %d" % i)
		if i < full - 1:
			m.call(&"_settle")
	var other := -1
	for room in game.stage.rooms:
		if room.index != shop_room and room.kind == StageRoom.NORMAL:
			other = room.index
			break
	assert_true(other >= 0)
	game.enter_room(other, "n")   # the last spin settles on the way out
	await wait_physics_frames(3)
	assert_eq(int(m.get(&"caught")), 1, "still caught: the machine locks")
	assert_true(m.call(&"slot_locked"))
	assert_eq(_security(), 0, "no security in the room the player walked into")


# --- 9. the beast's leap press is the leap only ------------------------------------------------------

func test_the_leap_press_in_beast_form_neither_blinks_nor_slows() -> void:
	await _boot()
	var t := _slot("transform", CardModule.ONE)
	var tp := _slot("teleport")
	_beast(t)
	assert_eq(game.card.dash_owner(), tp, "Teleport owns the dash key")
	var charges := int(tp.get(&"charges"))
	var at := game.player.global_position
	(game.player.get(&"input") as PlayerInput).move = Vector2.RIGHT
	tp.set(&"pressed", true)
	tp.tick(DT)
	assert_eq(int(tp.get(&"charges")), charges, "no charge spent")
	assert_eq(game.player.global_position, at, "no blink")
	game.card.eject(game.card.find("teleport"))
	var sm := _slot("slow_motion")
	assert_eq(game.card.dash_owner(), sm)
	sm.set(&"held", true)
	sm.tick(DT)
	assert_false(bool(sm.get(&"active")), "no slow on the leap's key")
	assert_false(RunState.has_time_factor(&"card_slow"))


# --- 10. REROLL with nothing to redraw ---------------------------------------------------------------

func test_reroll_with_the_weapon_and_the_mod_sold_cannot_be_bought() -> void:
	await _boot()
	var m := _slot("shop", CardModule.ONE)
	game.enter_room(int(m.call(&"room_index")), "s")
	await wait_physics_frames(4)
	game.bits = 999
	assert_true(m.call(&"can_buy", "reroll"), "a reroll with stock to redraw")
	var sold := (m.call(&"_memo") as Dictionary)["sold"] as Dictionary
	sold["weapon"] = true
	sold["mod"] = true
	assert_false(m.call(&"can_buy", "reroll"), "nothing left to redraw")
	assert_false(m.call(&"buy", "reroll"))
	assert_eq(game.bits, 999, "no bits taken")


# --- 11. knocked offline mid-effect -----------------------------------------------------------------

func test_slow_motion_knocked_offline_lets_time_run() -> void:
	await _boot()
	var sm := _slot("slow_motion")
	sm.set(&"held", true)
	sm.tick(DT)
	assert_true(bool(sm.get(&"active")))
	assert_true(RunState.has_time_factor(&"card_slow"))
	sm.on_offline(true)
	assert_false(bool(sm.get(&"active")), "the slow ends")
	assert_false(RunState.has_time_factor(&"card_slow"), "time runs again")


func test_transform_knocked_offline_ends_the_form_and_frees_the_guns() -> void:
	await _boot()
	var t := _slot("transform")
	_beast(t)
	assert_true(bool(game.player.get(&"fire_locked")))
	t.on_offline(true)
	assert_false(bool(t.call(&"in_form")), "the form ends")
	assert_false(bool(game.player.get(&"fire_locked")), "the guns are back")


# --- 26. the Shop keeps the offer carriers -----------------------------------------------------------

func test_the_shop_room_is_never_a_pending_offer_carrier_while_another_room_can_take_it() -> void:
	await _boot()
	var plain := -1
	for r in game.stage.rooms:
		if r.kind != StageRoom.NORMAL or r.index == game.current or r.visited:
			continue
		if plain < 0:
			plain = r.index
			r.offer = false
		else:
			r.offer = true
			r.carry_done = false
			r.cleared = false
	assert_true(plain >= 0)
	var m := _slot("shop")
	assert_eq(int(m.call(&"room_index")), plain, "the one room with no offer to come")
