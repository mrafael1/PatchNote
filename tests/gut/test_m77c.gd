extends GutTest
## M77c: the owner's playtest of M77 (2026-12-04). A replaced gun drops to the floor (kept as it
## was) and E on a floor gun swaps it with the gun in hand, everywhere: a floor gun, the Locked
## room's cache gun, the armory and the Shop (both drop what they sell). Fusion has no rank
## condition; Evolve's prototype evolves the gun in hand at once, its 1.0 speeds the dash's
## recovery. Danger as red bars on the Mutation banner, Gold's coin and Lucky 7's red icon, the
## offer line, the Evolve breadboard's "D". Real input where it can be (E, G, the dash key).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m77c_check/runs.jsonl"
const KEYS: Array[StringName] = [&"move_up", &"move_down", &"move_left", &"move_right", &"interact", &"shoot", &"dash"]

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
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	Telemetry.log_path = Telemetry.DEFAULT_PATH


func _boot(seed_n := 7) -> void:
	CardGame.next_stage_no = maxi(1, CardGame.next_stage_no)   # M85: stage 1, the old first stage, unless a later one is asked (the run starts at the KEY STAGE, 0)
	CardGame.next_seed = seed_n
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func _slot(id: String, state := 0) -> CardModule:
	assert_true(game.card.slot_in(id, -1, state), "slot %s" % id)
	return game.card.module(id)


func _lo() -> Loadout:
	return game.loadout()


func _hand(ids: Array, ranks: Array = []) -> void:
	var lo := _lo()
	lo.clear()
	for i in ids.size():
		var r := int(ranks[i]) if i < ranks.size() else 1
		if i == 0:
			lo.replace_slot(0, StringName(ids[i]), r)
		else:
			lo.set_weapon(StringName(ids[i]), r)
	lo.active = 0
	game.lend_magazines()


func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	await wait_physics_frames(2)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	await wait_physics_frames(2)


## The floor gun `id` of the room shown now (-1 none).
func _floor(id: String) -> int:
	for i in game.floor_guns.guns.size():
		var d: Dictionary = game.floor_guns.guns[i]
		if String(d["gun"]) == id and int(d["room"]) == game.here():
			return i
	return -1


func _unlock() -> void:
	for d in game.floor_guns.guns:
		d["lock"] = 0


# --- 1. guns swap like modules ------------------------------------------------------------------

func test_e_swaps_a_floor_gun_with_the_gun_in_hand_and_the_old_one_keeps_everything() -> void:
	await _boot()
	_hand(["pistol", "shotgun"], [1, 3])
	_lo().active = 1
	var shotgun := _lo().current()
	CardBullets.give(shotgun, "pierce", true)
	CardGuns.evolve(shotgun)
	var spot := game.player.global_position + Vector2(40, 0)
	game.floor_guns.place("laser", game.current, spot)
	game.player.global_position = spot
	await wait_physics_frames(2)
	await _key(KEY_E)
	assert_eq(game.panels.mode, &"", "no 'which slot' panel")
	assert_eq(String(_lo().slots[1].def.id), "laser", "the laser took the gun in hand's slot")
	assert_eq(String(_lo().slots[0].def.id), "pistol", "the holstered gun stays")
	var i := _floor("shotgun")
	assert_gt(i, -1, "the shotgun dropped to the floor")
	var d: Dictionary = game.floor_guns.guns[i]
	assert_eq(d["weapon"], shotgun, "the very same gun")
	assert_true(Vector2(d["spot"]).distance_to(spot) < 1.0, "where the laser lay")
	# Locked for a moment (the E that dropped it must not take it back), then it swaps back.
	await _key(KEY_E)
	assert_eq(String(_lo().slots[1].def.id), "laser", "locked: nothing happened")
	_unlock()
	await _key(KEY_E)
	var back := _lo().slots[1]
	assert_eq(back, shotgun, "the shotgun is back")
	assert_eq(back.rank, 3, "its rank kept")
	assert_eq(back.card_mods.size(), 1, "its bullet mod kept")
	assert_true(CardGuns.evolved(back), "its evolution kept")
	assert_gt(_floor("laser"), -1, "the laser lies there now")


func test_e_fills_a_free_slot_and_drops_nothing() -> void:
	await _boot()
	_hand(["pistol"])
	var spot := game.player.global_position + Vector2(40, 0)
	game.floor_guns.place("revolver", game.current, spot)
	game.player.global_position = spot
	await wait_physics_frames(2)
	await _key(KEY_E)
	assert_eq(_lo().slots.size(), 2)
	assert_eq(String(_lo().slots[1].def.id), "revolver")
	assert_eq(game.floor_guns.guns.size(), 0, "nothing dropped")


func test_the_locked_room_cache_gun_swaps_too() -> void:
	await _boot()
	_hand(["pistol", "shotgun"])
	var lr := _slot("locked_room", CardModule.OVERCLOCKED)
	var spot := game.player.global_position + Vector2(60, 0)
	lr.call(&"_place_gun", "laser", spot, Vector2.INF)
	game.player.global_position = spot
	await wait_physics_frames(30)
	assert_true(bool(lr.call(&"take_gun")))
	assert_eq(String(_lo().current().def.id), "laser")
	assert_gt(_floor("pistol"), -1, "the gun in hand dropped where the cache's lay")


func test_the_armory_drops_a_bought_gun_on_its_floor() -> void:
	await _boot()
	game.open_terminal()
	await wait_physics_frames(3)
	var t := game.terminal
	_hand(["pistol", "shotgun"])
	game.bits = 1000
	var gun := t.weapon_ids[0]
	if _lo().held(StringName(gun)) != null:
		gun = t.weapon_ids[1]
	var i := t.weapon_ids.find(gun)
	assert_true(t.buy(i))
	assert_eq(game.panels.mode, &"", "no panel")
	assert_eq(game.bits, 1000 - CardTerminal.gun_price(gun), "paid on purchase")
	var at := _floor(gun)
	assert_gt(at, -1, "it lies on the armory's floor")
	assert_eq(int(game.floor_guns.guns[at]["room"]), CardGame.TERMINAL_ROOM)
	assert_true(game.terminal.floor_world().has_point(Vector2(game.floor_guns.guns[at]["spot"])))
	game.player.global_position = game.floor_guns.guns[at]["spot"]
	_unlock()
	await wait_physics_frames(2)
	await _key(KEY_E)
	assert_not_null(_lo().held(StringName(gun)), "E takes it")
	assert_gt(_floor("pistol"), -1, "the pistol in hand dropped")


func test_the_shop_drops_a_bought_gun_under_its_kiosk() -> void:
	await _boot()
	_hand(["pistol", "shotgun"])
	var shop := _slot("shop", CardModule.PROTOTYPE)
	game.enter_room(int(shop.call(&"room_index")), "")
	await wait_physics_frames(3)
	game.bits = 1000
	var gun := String(shop.call(&"item", "weapon"))
	assert_true(bool(shop.call(&"buy", "weapon")))
	assert_eq(game.panels.mode, &"", "no panel")
	assert_gt(_floor(gun), -1, "it lies on the floor (M117.6: below the tail, out of its reach)")
	var spot: Vector2 = game.floor_guns.guns[_floor(gun)]["spot"]
	assert_gt(spot.distance_to(Vector2(shop.call(&"tail_foot")) * CardGame.WORLD_PX), Tuning.card_shop_reach * CardGame.WORLD_PX, "E there takes the gun, not the dialogue")
	assert_eq(_lo().slots.size(), 2, "the hand is untouched until E")


# --- 2. Fusion and Evolve -----------------------------------------------------------------------

func test_fusion_needs_no_rank_and_no_level_up() -> void:
	await _boot()
	_slot("fusion", CardModule.PROTOTYPE)
	_hand(["pistol", "laser"], [1, 2])
	await wait_physics_frames(2)
	await _key(CardGame.MODULE_KEYS[game.module_key("fusion")])
	assert_eq(_lo().slots.size(), 1, "fused at rank 1 and 2, no Level-up")
	assert_eq(String(_lo().current().def.id), "bit_gun")
	assert_eq(_lo().current().rank, 2, "M99: every state keeps the higher rank (was rank 1 at prototype)")


func test_fusion_1_0_keeps_the_higher_rank() -> void:
	await _boot()
	_slot("fusion", CardModule.ONE)
	_hand(["shotgun", "launcher"], [2, 1])
	await wait_physics_frames(2)
	await _key(CardGame.MODULE_KEYS[game.module_key("fusion")])
	assert_eq(String(_lo().current().def.id), "ram_launcher")
	assert_eq(_lo().current().rank, 2)


func test_evolve_1_0_evolves_the_gun_in_hand_at_once_then_each_gun_drawn() -> void:
	# M82: at 1.0 (the swap); the prototype leaves the guns alone (next test).
	await _boot()
	_hand(["pistol", "shotgun"])
	var e := _slot("evolve", CardModule.ONE)
	await wait_physics_frames(2)
	assert_true(CardGuns.evolved(_lo().slots[0]), "the gun in hand, rank 1, no Level-up")
	assert_false(CardGuns.evolved(_lo().slots[1]), "the holstered gun waits")
	await _key(KEY_Q)
	await wait_physics_frames(2)
	assert_true(CardGuns.evolved(_lo().slots[1]), "drawn: it evolves")
	assert_eq(int(e.get(&"evolved_guns")), 2)


func test_a_fused_gun_drops_the_evolutions_and_evolves_again() -> void:
	await _boot()
	_slot("fusion", CardModule.PROTOTYPE)
	_hand(["pistol", "laser"])
	_slot("evolve", CardModule.ONE)
	await wait_physics_frames(2)
	await _key(CardGame.MODULE_KEYS[game.module_key("fusion")])
	var w := _lo().current()
	assert_eq(String(w.def.id), "bit_gun")
	await wait_physics_frames(2)
	assert_true(CardGuns.evolved(w), "the fused gun evolves again at once")


## M82 (the swap, its own commit): the prototype boosts the dash and evolves no gun; 1.0 evolves it.
func test_evolve_prototype_boosts_the_dash_and_leaves_the_gun() -> void:
	await _boot()
	_hand(["pistol"])
	var e := _slot("evolve", CardModule.PROTOTYPE)
	await wait_physics_frames(2)
	assert_true(bool(e.call(&"dash_evolved")), "the prototype's dash")
	assert_almost_eq(game.dash_recovery(), Tuning.card_evo_dash_recovery, 0.001)
	assert_false(CardGuns.evolved(_lo().current()), "the prototype evolves no gun")
	assert_eq(int(e.get(&"evolved_guns")), 0)
	var st: Dictionary = e.call(&"widget_state")
	assert_eq(st["reach"], [true, false, false], "D G M opens left to right: D first")
	game.card.upgrade(game.card.find("evolve"))
	await wait_physics_frames(2)
	assert_true(CardGuns.evolved(_lo().current()), "1.0: the gun in hand evolves")
	assert_true(bool(e.call(&"dash_evolved")), "and the dash stays")
	st = e.call(&"widget_state")
	assert_eq(st["reach"], [true, true, false])


func test_evolve_prototype_speeds_the_classic_dash_and_a_dash_module() -> void:
	await _boot()
	var d := Component.find(game.player, Dasher) as Dasher
	Input.action_press(&"move_right")
	await wait_physics_frames(2)
	Input.action_press(&"dash")
	await wait_physics_frames(2)
	Input.action_release(&"dash")
	var plain := 0
	while not d.is_ready() and plain < 600:
		await wait_physics_frames(1)
		plain += 1
	_slot("evolve", CardModule.PROTOTYPE)
	await wait_physics_frames(2)
	Input.action_press(&"dash")
	await wait_physics_frames(2)
	Input.action_release(&"dash")
	var fast := 0
	while not d.is_ready() and fast < 600:
		await wait_physics_frames(1)
		fast += 1
	Input.action_release(&"move_right")
	assert_gt(plain, 10)
	assert_lt(fast, plain * 0.75, "the dash comes back faster (%d vs %d frames)" % [fast, plain])
	assert_almost_eq(game.dash_recovery(), Tuning.card_evo_dash_recovery, 0.001)
	var tp := _slot("teleport", CardModule.PROTOTYPE)
	tp.set(&"charges", 0)
	tp.set(&"cooldown", 1.0)
	await wait_physics_frames(30)
	assert_lt(float(tp.get(&"cooldown")), 1.0 - 0.5 * 1.2, "Teleport's charge recharges faster too")


# --- 3. the review's art and words --------------------------------------------------------------

func test_the_mutation_banner_shows_danger_as_red_bars() -> void:
	var g := KitMods2.rule_banner("giants", "GIANTS", 2)
	var red := 0
	var gold := 0
	for y in g.h:
		for x in g.w:
			var c := g.at(x, y)
			if c.is_equal_approx(KitArt.c("red", 2)):
				red += 1
			elif c.is_equal_approx(KitArt.c("gold", 3)):
				gold += 1
	assert_gt(red, 20, "two lit red bars")
	assert_eq(gold, 0, "no gold star")


func test_gold_is_a_coin_and_lucky_7_is_a_clover() -> void:
	var lucky := KitCard.icon("lucky_7", "LOOT")
	var leaf := 0
	for y in 16:
		for x in 16:
			if lucky.filled(x, y) and lucky.at(x, y).is_equal_approx(KitArt.c("lime", 2)):
				leaf += 1
	assert_gt(leaf, 30, "M134.1 (owner 2026-12-15): the Lucky Charm is a green four-leaf clover (M90's red horseshoe, M77c's red 7 before it)")
	var gold := KitCard.icon("gold", "RISK")
	# M82 (v17 batch 2): the name and the icon match: a gold coin of the coin family (lemon face, a
	# dark-orange rim), not the red disc with a square hole.
	var face := 0
	for y in 16:
		for x in 16:
			face += int(gold.at(x, y).is_equal_approx(KitArt.c("gold", 3)))
	assert_gt(face, 40, "a gold coin")
	assert_true(gold.at(5, 0 + 1).is_equal_approx(KitArt.c("gold", 0)), "the coin family's dark-orange rim")
	assert_false(gold.at(10, 6).is_equal_approx(Color.WHITE), "no white 7 stroke")


func test_the_offer_line_and_the_route_footer() -> void:
	assert_eq(CardOffers.UNTESTED, "TRY THIS?")
	assert_eq(CardOffers.UNTESTED, CardOffers.UNTESTED.to_upper())


func test_the_evolve_breadboard_keeps_its_d_readable() -> void:
	# M82 (v17): the letters sit in their own D G M cells (not on the plate), so the breadboard
	# leaves the whole row as 1.0 draws it.
	var s := {"gun": "pistol", "lamps": [true, false, false], "reach": [true, false, false]}
	var one := KitCard.widget("evolve", s, 0.0, 1)
	var proto := KitCard.widget("evolve", s, 0.0, 0)
	for y in range(29, 41):
		for x in range(3, 61):
			assert_eq(proto.at(x, y), one.at(x, y), "the D G M row at %d,%d untouched" % [x, y])
			if proto.at(x, y) != one.at(x, y):
				return
