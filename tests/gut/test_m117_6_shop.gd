extends GutTest
## M117.6 (mockup v36h, owner 2026-12-13): the in-run shop. Its room holds one thing, the cable
## serpent's tail standing out of a floor gland; E there opens ONE dialogue over the paused run (the
## offers with their prices, SELL in the same panel). The prices and rules are M75's. HIGH ROLLER
## (Shop + Gold) wakes three wall racks as a slot machine; CHEATER (+ Lucky 7, the first legendary
## combo) rigs it to win, each win fills a SUSPICION meter, full brings security and locks it.
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m117_6_check/runs.jsonl"
const KEYS: Array[StringName] = [&"move_up", &"move_down", &"move_left", &"move_right", &"interact"]

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


func after_each() -> void:
	for a in KEYS:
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


func _boot(seed_n := 7) -> void:
	CardGame.next_stage_no = maxi(1, CardGame.next_stage_no)
	CardGame.next_seed = seed_n
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true
	game.legends_shown[CardCombos.CHEATER] = true   # M127: CHEATER's showcase stops the game; test_m127 covers it


func _slot(id: String, state := 0) -> CardModule:
	assert_true(game.card.slot_in(id, -1, state), "slot %s" % id)
	return game.card.module(id)


## The Shop slotted and its room entered.
func _shop(state := 0) -> CardModule:
	var m := _slot("shop", state)
	game.enter_room(int(m.call(&"room_index")), "s")
	await wait_physics_frames(4)
	return m


func _tap(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	game._unhandled_input(ev)


func _press(action: StringName) -> void:
	Input.action_press(action)
	await wait_physics_frames(2)
	Input.action_release(action)
	await wait_physics_frames(2)


func _at_tail(m: CardModule) -> void:
	game.player.global_position = (Vector2(m.call(&"tail_foot")) + Vector2(0, 16)) * CardGame.WORLD_PX
	await wait_physics_frames(2)


func _at_slots(m: CardModule) -> void:
	var r: Rect2 = m.call(&"slots_rect")
	game.player.global_position = Vector2(r.get_center().x, r.end.y - 8) * CardGame.WORLD_PX
	await wait_physics_frames(2)


func _foes() -> Array[Node]:
	var out: Array[Node] = []
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not e.is_queued_for_deletion():
			out.append(e)
	return out


func _health() -> Health:
	return Component.find(game.player, Health) as Health


# --- 1. the room ---------------------------------------------------------------------------------

func test_the_shop_room_holds_the_tail_and_nothing_blocks_the_door_lanes() -> void:
	await _boot()
	_slot("gold")   # HIGH ROLLER: the racks are up too
	var m := await _shop()
	var r := game.stage.rooms[game.current]
	assert_eq(r.kind, StageRoom.SHOP)
	assert_true(r.blocks.is_empty() and r.props.is_empty() and r.spawns.is_empty(), "the room is empty")
	var stalls := m.get(&"stalls") as ShopStalls
	assert_true(is_instance_valid(stalls), "the tail stands")
	assert_eq(stalls.get_child_count(), 0, "one drawn thing, no body")
	assert_eq(Vector2(m.call(&"tail_foot")), (StageRoom.middle() / CardGame.WORLD_PX).round(), "in the room's middle")
	# The machine hangs in the north wall left of the north door's lane, out of the west lane's rows.
	var lane_x := StageGen.lane_cols().x * 16
	var at := Vector2(m.call(&"slots_at"))
	assert_lt(at.x + KitShop.MACHINE.x, float(lane_x), "the racks end before the north lane")
	assert_lt(at.y + KitShop.MACHINE.y, float(StageGen.lane_rows().x * 16), "and above the west / east lanes")
	# No kiosk sprite left: the old stall art is not drawn (the art kit draws the tail and the gland).
	assert_eq(KitShop.tail(0, 0).w, KitShop.TAIL.x)
	assert_gt(KitShop.TAIL.y, 2 * 22, "about two players tall")


func test_the_tail_sways_and_leans_toward_a_close_player() -> void:
	await _boot()
	var m := await _shop()
	var stalls := m.get(&"stalls") as ShopStalls
	var foot := Vector2(m.call(&"tail_foot"))
	game.player.global_position = (foot + Vector2(30, 10)) * CardGame.WORLD_PX
	await wait_physics_frames(1)
	assert_gt(stalls.pose().y, 0, "leans right to a player on its right")
	game.player.global_position = (foot + Vector2(-30, 10)) * CardGame.WORLD_PX
	await wait_physics_frames(1)
	assert_lt(stalls.pose().y, 0)
	game.player.global_position = (foot + Vector2(0, 200)) * CardGame.WORLD_PX
	await wait_physics_frames(1)
	assert_eq(stalls.pose().y, 0, "far: upright")
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	assert_eq(stalls.pose().x, 0, "reduce flashing: no sway")


# --- 2. the dialogue -------------------------------------------------------------------------------

func test_e_at_the_tail_opens_the_dialogue_with_the_offers_and_sell() -> void:
	await _boot()
	var m := await _shop(CardModule.ONE)
	await _press(&"interact")
	assert_false(m.call(&"panel_open"), "away from the tail: nothing")
	await _at_tail(m)
	await _press(&"interact")
	var p := m.get(&"panel") as ShopPanel
	assert_true(is_instance_valid(p), "E: the dialogue")
	assert_true(get_tree().paused and RunState.is_paused_for(m.get(&"PAUSE")), "the run waits")
	assert_eq(p.get_parent(), game._ui, "on the frame's UI")
	var room_y := float(game.room_at.y)
	assert_gt(p.position.y + KitShop.PANEL.y / 2.0, room_y + StageRoom.art_size().y / 2.0, "in the room's lower half")
	assert_eq(p.line(), "PLUGGED IN. HERE IS THE STOCK.")
	var kinds: Array = []
	for c: Dictionary in p.cells():
		kinds.append(c["kind"])
	assert_eq(kinds, ["heart", "weapon", "mod", "reroll"], "1.0's stock, each a cell with its price")
	assert_true(bool(p.cells()[0]["sel"]), "the first cell chosen")
	_tap(KEY_D)
	assert_eq(p.sel, 1)
	assert_true(bool(p.cells()[1]["sel"]) and not bool(p.cells()[0]["sel"]), "the brackets move")
	# Q flips to SELL in the same panel; with a chip slotted, it goes on the counter.
	assert_true(game.card.slot_in("timer", -1, CardModule.ONE))
	_tap(KEY_Q)
	assert_eq(p.page, "sell")
	assert_eq(String(p.cells()[0]["item"]), "timer")
	assert_eq(int(p.cells()[0]["pays"]), Tuning.card_shop_sell_1)
	assert_eq(String((m.get(&"selling") as Dictionary).get("id", "")), "timer", "on the counter")
	# Esc: closed, the chip back in its bay, the run goes on.
	_tap(KEY_ESCAPE)
	assert_false(m.call(&"panel_open"))
	assert_true((m.get(&"selling") as Dictionary).is_empty(), "given back")
	assert_true(game.card.has("timer"))
	assert_false(get_tree().paused)


func test_buying_in_the_dialogue_charges_the_same_prices() -> void:
	await _boot()
	var m := await _shop()
	game.bits = 200
	var h := _health()
	h.hp_ratio = (h.max_hp() - 1.0) / h.max_hp()
	await _at_tail(m)
	await _press(&"interact")
	var p := m.get(&"panel") as ShopPanel
	var hp := h.hp()
	_tap(KEY_E)
	assert_almost_eq(h.hp(), hp + 1.0, 0.01, "a heart")
	assert_eq(game.bits, 200 - Tuning.card_shop_heart_price, "M75's heart price")
	assert_true(bool(p.cells()[0]["sold"]), "a bought cell empties")
	var weapon_price := int(m.call(&"price", "weapon"))
	assert_eq(weapon_price, int(m.call(&"base_price", "weapon")), "prototype: full price")
	# A click on the weapon's cell buys it too.
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	assert_true(p.handle(click, p.cell_rect(1).get_center()))
	assert_eq(game.bits, 200 - Tuning.card_shop_heart_price - weapon_price)
	assert_gt(game.floor_guns.count_in(game.current), 0, "the gun on the floor")
	_tap(KEY_ESCAPE)
	# 1.0: 30% off.
	game.card.upgrade(game.card.find("shop"))
	assert_eq(int(m.call(&"price", "heart")), roundi(Tuning.card_shop_heart_price * (1.0 - Tuning.card_shop_discount)))
	assert_eq(int(m.call(&"price", "mod")), roundi(Tuning.card_shop_mod_price * (1.0 - Tuning.card_shop_discount)))


# --- 3. the slot machine ---------------------------------------------------------------------------

func test_the_slot_machine_needs_the_combo() -> void:
	assert_true(CardCombos.HIGH_ROLLER in CardCombos.formed(["shop", "", "", "gold"]), "HIGH ROLLER works apart")
	assert_true(CardCombos.CHEATER in CardCombos.formed(["lucky_7", "shop", "", "gold"]), "CHEATER anywhere on the card")
	assert_false(CardCombos.CHEATER in CardCombos.formed(["lucky_7", "", "", "gold"]), "CHEATER needs the Shop")
	assert_eq(CardCombos.find(["lucky_7", "shop", "gold", ""]), [], "not a run of touching bays")
	await _boot()
	var m := await _shop()
	game.bits = 50
	assert_eq(String(m.call(&"slot_mode")), "", "the Shop alone: no machine")
	assert_true((m.call(&"slot_view") as Dictionary).is_empty())
	await _at_slots(m)
	assert_false(m.call(&"spin"), "no machine, no spin")
	assert_eq(game.bits, 50)
	_slot("gold")
	assert_eq(String(m.call(&"slot_mode")), "normal", "HIGH ROLLER")
	assert_true(m.call(&"near_slots"))
	await _press(&"interact")
	assert_eq(int(m.get(&"spins")), 1, "E under the racks spins")
	assert_eq(game.bits, 50 - Tuning.card_slot_price, "5 bits a spin")
	assert_false(m.call(&"panel_open"), "the racks are not the tail")
	assert_false(m.call(&"spin"), "not while it turns")
	var spin: Dictionary = m.get(&"last_spin")
	var due: Variant = m.call(&"line_pay", spin["reels"])
	var bits := game.bits
	var hp := _health().hp()
	for i in 120:
		await wait_physics_frames(1)
		if not m.call(&"spinning"):
			break
	assert_false(m.call(&"spinning"), "the reels stop")
	if due is String:
		assert_almost_eq(_health().hp(), hp + 1.0, 0.01)
	elif int(due) > 0:
		assert_eq(int(m.get(&"spill")) + int(m.get(&"spilled")), int(due), "the pay comes out as bits on the floor")
	assert_lte(game.bits, bits + (0 if due is String else int(due)), "only what is picked up")
	assert_true(game.sound.played.has(&"reel_tick"))
	_slot("lucky_7")
	assert_eq(String(m.call(&"slot_mode")), "cheater", "CHEATER")


func test_the_pay_table() -> void:
	var shop: GDScript = load("res://card/modules/mod_shop.gd")
	assert_eq(shop.call(&"line_pay", [0, 4, 0]), 0, "a skull anywhere: nothing")
	assert_eq(shop.call(&"line_pay", [4, 4, 4]), 0)
	assert_eq(shop.call(&"line_pay", [0, 0, 2]), Tuning.card_slot_pair, "two alike")
	assert_eq(shop.call(&"line_pay", [2, 3, 2]), Tuning.card_slot_pair)
	assert_eq(shop.call(&"line_pay", [0, 0, 0]), 15, "3 coins")
	assert_eq(shop.call(&"line_pay", [2, 2, 2]), 30, "3 gems")
	assert_eq(shop.call(&"line_pay", [3, 3, 3]), "heart", "3 hearts: a heart")
	assert_eq(shop.call(&"line_pay", [1, 1, 1]), 77, "7 7 7")
	assert_eq(shop.call(&"line_pay", [0, 1, 2]), 0, "nothing alike")
	assert_eq(Tuning.card_slot_price, 5)
	assert_eq(Tuning.card_slot_weights, [5, 1, 3, 2, 2] as Array[int], "coin 5, seven 1, gem 3, heart 2, skull 2")
	assert_eq(Tuning.card_cheat_weights, [5, 1, 3, 1, 0] as Array[int], "the cheat: no skull")


func test_cheater_always_wins_then_gets_caught() -> void:
	await _boot()
	_slot("gold")
	_slot("lucky_7")
	var m := await _shop()
	assert_eq(String(m.call(&"slot_mode")), "cheater")
	await _at_slots(m)
	game.bits = 100
	var foes := _foes().size()
	var pays: Array = []
	var full := int(ceil(1.0 / Tuning.card_cheat_suspicion - 0.001))
	for i in full:
		assert_true(m.call(&"spin"), "spin %d" % i)
		var reels: Array = (m.get(&"last_spin") as Dictionary)["reels"]
		assert_true(reels[0] == reels[1] and reels[1] == reels[2], "rigged: three alike")
		assert_ne(int(reels[0]), 4, "never a skull")
		var pay: Variant = (m.get(&"last_spin") as Dictionary)["pay"]
		if not pay is String:
			pays.append([int(reels[0]), int(pay)])
			assert_eq(int(pay), roundi(Tuning.card_slot_pay[int(reels[0])] * (1.0 + Tuning.card_cheat_grow * i)), "the pay grows with each win")
		assert_almost_eq(float(m.call(&"suspicion")), minf(1.0, Tuning.card_cheat_suspicion * (i + 1)), 0.001, "suspicion rises per win")
		assert_false((m.call(&"slot_view") as Dictionary).has("sus"), "M117.6.1: the suspicion stays hidden")
		if i < full - 1:
			m.call(&"_settle")
			assert_false(m.call(&"slot_locked"))
	assert_eq(_foes().size(), foes, "no security before the reels stop")
	m.call(&"_settle")
	assert_true(m.call(&"slot_locked"), "caught: locked")
	assert_eq(int(m.get(&"caught")), 1)
	await wait_physics_frames(3)
	assert_eq(_foes().size(), foes + Tuning.card_cheat_security, "security in the shop room")
	for e in _foes():
		if e.has_meta(&"card_security"):
			assert_lt((e as Node2D).global_position.distance_to(StageRoom.middle()), 1000.0, "in this room")
	var bits := game.bits
	assert_false(m.call(&"spin"), "locked for the rest of the stage")
	assert_eq(game.bits, bits)
	assert_eq(String((m.call(&"slot_view") as Dictionary)["msg"]), "CHEATER DETECTED")
	# M117.6.1: the alarm runs (its layer over the room), the tail sinks into its gland and stays
	# down, the dialogue is refused.
	var stalls := m.get(&"stalls") as ShopStalls
	await wait_physics_frames(2)
	assert_true(m.call(&"alarm_on"), "the alarm while security lives")
	assert_true(stalls.alarm_shown(), "its lamps and its red wash")
	assert_true(m.call(&"tail_hidden"))
	var until := Time.get_ticks_msec() + 700
	while Time.get_ticks_msec() < until:
		await wait_process_frames(1)
	assert_almost_eq(float(m.call(&"tail_sink")), 1.0, 0.001, "down in the gland")
	await _at_tail(m)
	assert_false(m.call(&"near"), "nothing to talk to")
	await _press(&"interact")
	assert_false(m.call(&"open_panel"), "no dialogue while it hides")
	assert_false(m.call(&"panel_open"))
	for e in _foes():
		if e.has_meta(&"card_security"):
			e.queue_free()
	await wait_physics_frames(3)
	assert_false(m.call(&"alarm_on"), "security gone: the alarm stops")
	assert_false(stalls.alarm_shown())
	assert_true(m.call(&"tail_hidden"), "the tail stays down for the stage")
	# The lock is the stage's: a new stage, a new machine.
	game.memo.clear()
	assert_false(m.call(&"slot_locked"))


func test_the_slots_draw_only_from_loot_rng() -> void:
	await _boot()
	_slot("gold")
	var m := await _shop()
	await _at_slots(m)
	game.bits = 100
	var gp := RunState.gameplay_rng.state
	var pk := RunState.pick_rng.state
	var dr := RunState.director_rng.state
	var lt := RunState.loot_rng.state
	assert_true(m.call(&"spin"))
	assert_eq(RunState.gameplay_rng.state, gp, "no gameplay draw (the hash stays)")
	assert_eq(RunState.pick_rng.state, pk)
	assert_eq(RunState.director_rng.state, dr)
	assert_ne(RunState.loot_rng.state, lt, "the reels are loot")
	var src := FileAccess.get_file_as_string("res://card/modules/mod_shop.gd")
	for bad: String in ["randf()", "randi()", "randomize()", ".pick_random()", ".shuffle()"]:
		assert_false(bad in src, "no bare %s" % bad)
	for f: String in ["res://card/shop_stalls.gd", "res://card/shop_panel.gd", "res://systems/skins/art/kit_shop.gd"]:
		var text := FileAccess.get_file_as_string(f)
		assert_false("_rng" in text, "%s draws nothing" % f)
	assert_false("Tuning." in FileAccess.get_file_as_string("res://systems/skins/art/kit_shop.gd"), "the art reads no Tuning")


# --- M117.6.1: the owner's feedback ------------------------------------------------------------------

func test_every_reel_symbol_is_centred_in_its_window() -> void:
	var w := KitShop.WINDOW
	assert_eq(KitShop.SYM_H, w.size.y, "a stopped reel shows one cell, whole")
	for cheat: bool in [false, true]:
		var st := KitShop.strip(cheat)
		for k in KitShop.SYMS:
			var lo := Vector2i(99, 99)
			var hi := Vector2i(-1, -1)
			for j in KitShop.SYM_H:
				for i in st.w:
					if not st.at(i, k * KitShop.SYM_H + j).is_equal_approx(KitArt.DEEP):
						lo = Vector2i(mini(lo.x, i), mini(lo.y, j))
						hi = Vector2i(maxi(hi.x, i), maxi(hi.y, j))
			var left := lo.x
			var right := st.w - 1 - hi.x
			var top := lo.y
			var bottom := KitShop.SYM_H - 1 - hi.y
			assert_lte(absi(left - right), 1, "symbol %d: equal side margins (%d, %d)" % [k, left, right])
			assert_lte(absi(top - bottom), 1, "symbol %d: equal top and bottom (%d, %d)" % [k, top, bottom])
			if (st.w - (hi.x - lo.x + 1)) % 2 == 0:
				assert_eq(left, right, "symbol %d: an even gap splits evenly" % k)


func test_the_price_tag_sits_centred_and_cheater_draws_no_meter() -> void:
	assert_eq(KitShop.TAG.position.x * 2 + KitShop.TAG.size.x, KitShop.RACKS_W, "the tag centred under the racks")
	var tag := KitShop.price_tag(5)
	assert_eq(tag.at(0, 0), KitArt.ink())
	var lit := 0
	for j in tag.h:
		for i in tag.w:
			if tag.at(i, j).is_equal_approx(KitArt.c("gold", 4)):
				lit += 1
	assert_gt(lit, 8, "the cost in big digits")
	# The racks' gap and the space under them: the same with or without CHEATER (no pips).
	var plain := KitShop.machine(false, false, false, false, 5)
	var cheat := KitShop.machine(true, false, false, false, 5)
	for j in range(KitShop.RACK.y, KitShop.TAG.position.y):
		for i in KitShop.MACHINE.x:
			assert_eq(cheat.at(i, j), plain.at(i, j), "no suspicion pip at %d,%d" % [i, j])


func test_a_win_spills_bits_on_the_floor_and_the_wallet_waits() -> void:
	await _boot()
	_slot("gold")
	_slot("lucky_7")
	var m := await _shop()
	await _at_slots(m)
	game.bits = 50
	assert_true(m.call(&"spin"))
	var pay: Variant = (m.get(&"last_spin") as Dictionary)["pay"]
	var bits := game.bits
	# Away from the fan (the pull radius), the reels stop and the bits fly out.
	var fr := StageRoom.floor_rect()
	game.player.global_position = fr.end - Vector2(30, 30)
	for i in 200:
		await wait_physics_frames(1)
		if not m.call(&"spinning") and int(m.get(&"spill")) == 0:
			break
	if pay is String:
		pass_test("a heart: nothing to spill")
		return
	assert_eq(game.bits, bits, "not one bit in the wallet")
	assert_eq(int(m.get(&"spilled")), int(pay), "every bit thrown out")
	await wait_physics_frames(40)   # the arcs land
	var spots: Array[Vector2] = []
	for e in get_tree().get_nodes_in_group(&"pickup"):
		var pk := e as Pickup
		if pk != null and not pk.is_queued_for_deletion() and pk.weapon_id == CardGame.BIT:
			spots.append(pk.global_position)
	assert_eq(spots.size(), int(pay), "the pay lies on the floor")
	assert_eq(game.bits, bits)
	for at in spots:
		game.player.global_position = at
		await wait_physics_frames(3)
	await wait_physics_frames(20)
	assert_eq(game.bits, bits + int(pay), "walked over: collected")


func test_the_bits_leave_from_the_racks_not_the_tag() -> void:
	# M117.6c (owner): the bits come out of the machine's reel windows, not the text under it.
	await _boot()
	_slot("gold")
	var m := await _shop()
	var top := Vector2(m.call(&"slots_at"))
	var racks := Rect2(top, Vector2(KitShop.RACKS_W, KitShop.RACK.y))
	for n in 6:
		var at: Vector2 = m.call(&"rack_mouth", n) / CardGame.WORLD_PX
		assert_true(racks.has_point(at), "throw %d leaves from a rack (%s in %s)" % [n, at, racks])
	var xs := {}
	for n in 3:
		xs[int((m.call(&"rack_mouth", n) as Vector2).x)] = true
	assert_eq(xs.size(), 3, "each of the three racks throws in turn")


func test_a_spin_left_behind_drops_its_bits_in_the_room() -> void:
	await _boot()
	_slot("gold")
	_slot("lucky_7")
	var m := await _shop()
	var shop_room := game.current
	await _at_slots(m)
	game.bits = 50
	assert_true(m.call(&"spin"))
	var pay: Variant = (m.get(&"last_spin") as Dictionary)["pay"]
	var bits := game.bits
	var other := int(game.room().doors.values()[0])
	game.enter_room(other, "s")
	await wait_physics_frames(3)
	assert_false(m.call(&"spinning"), "settled on the way out")
	if pay is String:
		return
	assert_eq(game.bits, bits, "not to the wallet")
	var kept: Array = game.floor_items.get(shop_room, [])
	var n := 0
	for d: Dictionary in kept:
		if StringName(d["id"]) == CardGame.BIT:
			n += 1
	assert_eq(n, int(pay), "on the shop room's floor")


func test_the_dialogue_is_cables_with_its_usb_head() -> void:
	var f := KitShop.frame("HI.", "buy")
	var n := KitShop.NAME
	var want := KitBuf.new(f.w, f.h)
	KitArt.text(want, "CABLE", n.position.x + (n.size.x - KitArt.text_width("CABLE")) / 2, n.position.y + 2, KitArt.c("cyan", 3))
	var hits := 0
	for j in range(n.position.y, n.end.y):
		for i in range(n.position.x, n.end.x):
			if want.filled(i, j):
				assert_eq(f.at(i, j), KitArt.c("cyan", 3), "CABLE's letters at %d,%d" % [i, j])
				hits += 1
	assert_gt(hits, 10)
	# The portrait: the plug's steel (the tail's head), not the bust.
	var p := KitShop.PORTRAIT
	var steel := 0
	for j in range(p.position.y, p.end.y):
		for i in range(p.position.x, p.end.x):
			if f.at(i, j).is_equal_approx(KitArt.c("grey", 3)):
				steel += 1
	assert_gt(steel, 20, "the USB plug")
	assert_false("KitSerpent.bust" in FileAccess.get_file_as_string("res://systems/skins/art/kit_shop.gd").replace("## ", ""), "no bust")


func test_a_reroll_does_not_flash_the_tail() -> void:
	await _boot()
	var m := await _shop(CardModule.ONE)
	game.bits = 200
	var stalls := m.get(&"stalls") as ShopStalls
	var before := stalls.bought_at
	assert_true(m.call(&"buy", "reroll"))
	assert_eq(stalls.bought_at, before, "a reroll: the tail does not react")
	assert_true(m.call(&"buy", "mod"))
	assert_ne(stalls.bought_at, before, "a purchase nods it")
	# The nod is no wash: the tail's buffer has no white-washed pixel.
	var up := KitShop.tail(0, 0, 0)
	var nod := KitShop.tail(0, 0, 2)
	var colours := {}
	for b: KitBuf in [up]:
		for j in b.h:
			for i in b.w:
				if b.filled(i, j):
					colours[b.at(i, j).to_html()] = true
	for j in nod.h:
		for i in nod.w:
			if nod.filled(i, j):
				assert_true(colours.has(nod.at(i, j).to_html()), "the nod keeps the tail's own colours")


func test_overclocked_stock_sometimes_holds_a_link_lv_up() -> void:
	await _boot()
	var m := await _shop(CardModule.OVERCLOCKED)
	# Its chance, on pick_rng (only overclocked).
	var hits := 0
	var pk := RunState.pick_rng.state
	for i in 400:
		if String(m.call(&"_draw_link")) != "":
			hits += 1
	assert_ne(RunState.pick_rng.state, pk, "drawn on pick_rng")
	assert_between(hits, 100, 180, "about %d%% of stocks" % roundi(Tuning.card_shop_link_chance * 100.0))
	(game.memo["shop"] as Dictionary)["link"] = "RAPID LINK"
	assert_eq((m.call(&"kinds") as Array), ["heart", "weapon", "mod", "reroll", "link", "sell"], "its own cell, before SELL")
	assert_eq(int(m.call(&"price", "link")), 0, "free like the rest")
	await _at_tail(m)
	await _press(&"interact")
	var p := m.get(&"panel") as ShopPanel
	var cell: Dictionary = p.cells()[4]
	assert_eq(String(cell["kind"]), "link")
	assert_eq(String(cell["ramp"]), "cyan", "the link's colour")
	p.choose(4)
	var before := float(game.card.link_extra.get("RAPID LINK", 0.0))
	_tap(KEY_E)
	assert_almost_eq(float(game.card.link_extra.get("RAPID LINK", 0.0)), before + Tuning.card_term_link_step, 0.0001, "one LV up")
	assert_true(bool(m.call(&"sold", "link")))
	_tap(KEY_ESCAPE)
	# 1.0: never.
	game.card.eject(game.card.find("shop"))
	var m1 := _slot("shop", CardModule.ONE)
	for i in 50:
		assert_eq(String(m1.call(&"_draw_link")), "", "1.0: no LINK LV UP")

