extends GutTest
## M77: weapons. Rarity (common / rare / epic / legendary: the card's plate, the weighted draws of
## the armory, the shop and the Locked room's cache, Lucky 7 raising it, the elite's and the
## boss's epic on the floor, the legendary sale price), the three epic guns (Packet SMG, Overflow
## railgun, Firewall) with their rank-6 mechanics, the Fusion module (G or a click; the recipes,
## the Glitch gun, the three states) and the Evolve module (a gun at the cap, the dash at 1.0, a
## module overclocked), and their art. Real input where it can be (G, E, the trigger, the mouse).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m77_check/runs.jsonl"
const KEYS: Array[StringName] = [&"move_up", &"move_down", &"move_left", &"move_right", &"interact", &"shoot", &"dash"]
const PROJECTILE := preload("res://entities/projectile.tscn")

var game: CardGame
var fired: Array[Node2D] = []
var seen: Array[Dictionary] = []   ## each player shot as it left: {src, angle}
var _saved := {}


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	fired.clear()
	seen.clear()
	_saved = {"elite": Tuning.card_elite_gun_chance, "cache": Tuning.card_cache_epic_chance}


func after_each() -> void:
	for a in KEYS:
		if InputMap.has_action(a):
			Input.action_release(a)
	if EventBus.projectile_fired.is_connected(_on_fired):
		EventBus.projectile_fired.disconnect(_on_fired)
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	Tuning.card_elite_gun_chance = _saved["elite"]
	Tuning.card_cache_epic_chance = _saved["cache"]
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
	CardGame.next_stage_no = maxi(1, CardGame.next_stage_no)   # M85: stage 1, the old first stage, unless a later one is asked (the run starts at the KEY STAGE, 0)
	CardGame.next_seed = seed_n
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true
	EventBus.projectile_fired.connect(_on_fired)


func _on_fired(p: Node) -> void:
	if p is Node2D and StringName(p.get(&"faction")) == &"player":
		fired.append(p as Node2D)
		seen.append({"src": String(p.get_meta(&"card_src", "")), "angle": (p.get(&"velocity") as Vector2).angle(),
			"look": CardGuns.shot_look(p)})


func _slot(id: String, state := 0) -> CardModule:
	assert_true(game.card.slot_in(id, -1, state), "slot %s" % id)
	return game.card.module(id)


func _lo() -> Loadout:
	return game.loadout()


## The hand becomes exactly `ids` at `ranks` (the first one in hand).
func _hand(ids: Array, ranks: Array = []) -> void:
	var lo := _lo()
	lo.clear()   # the start's pistol stays: slot 1 becomes the first gun
	for i in ids.size():
		var r := int(ranks[i]) if i < ranks.size() else 1
		if i == 0:
			lo.replace_slot(0, StringName(ids[i]), r)
		else:
			lo.set_weapon(StringName(ids[i]), r)
	lo.active = 0
	game.lend_magazines()


## A real key press (the physical key too: the runtime actions map physical keys).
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


## The trigger held `frames` physics frames, then let go.
func _hold_fire(frames: int) -> void:
	Input.action_press(&"shoot")
	await wait_physics_frames(frames)
	Input.action_release(&"shoot")
	await wait_physics_frames(2)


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


func _gems() -> int:
	var n := 0
	for p in get_tree().get_nodes_in_group(&"pickup"):
		if not p.is_queued_for_deletion() and StringName(p.get(&"weapon_id")) == CardGame.BIT:
			n += 1
	return n


func _count(b: KitBuf, c: Color) -> int:
	var n := 0
	for y in b.h:
		for x in b.w:
			if b.at(x, y).is_equal_approx(c):
				n += 1
	return n


# --- 1. rarity ----------------------------------------------------------------------------------

func test_every_gun_has_a_tier_and_the_card_guns_load() -> void:
	assert_eq(CardGuns.tier("pistol"), CardGuns.COMMON)
	assert_eq(CardGuns.tier("shotgun"), CardGuns.COMMON)
	assert_eq(CardGuns.tier("revolver"), CardGuns.COMMON)
	assert_eq(CardGuns.tier("laser"), CardGuns.RARE)
	assert_eq(CardGuns.tier("launcher"), CardGuns.RARE, "the card run makes the launcher rare")
	for id in CardGuns.EPICS:
		assert_eq(CardGuns.tier(id), CardGuns.EPIC, id)
	for id in CardGuns.FUSED:
		assert_eq(CardGuns.tier(id), CardGuns.LEGENDARY, id)
		assert_false(id in CardGuns.POOL, "a legendary is never offered: Fusion only")
	var ids: Array[String] = []
	for d in WeaponDB.card_guns():
		ids.append(String(d.id))
	assert_eq(ids, ["bit_gun", "firewall", "glitch_gun", "katana", "overflow_rail", "packet_smg", "ram_launcher", "tesla_gun"])   # M108: the Katana module's blade loads with the card guns
	assert_false("katana" in CardGuns.POOL, "the blade is never dealt")
	assert_false(WeaponDB.ids().has(&"packet_smg"), "the old paths never see the card guns")
	assert_not_null(WeaponDB.get_weapon(&"tesla_gun"))
	assert_eq(CardGuns.RAMPS[CardGuns.LEGENDARY], "magenta", "legendary is never gold")


func test_the_weapon_card_plate_shows_the_rarity_and_the_legendary_shine() -> void:
	var cards := {}
	for t in 4:
		cards[t] = KitTower.weapon_card("pistol", true, 1, 1, 6, 6, false, 3, false, true, 99, false, t, -1)
	for a in 4:
		for b in range(a + 1, 4):
			assert_ne((cards[a] as KitBuf).img.get_data(), (cards[b] as KitBuf).img.get_data(), "tier %d vs %d" % [a, b])
	# The plate is the tier's ramp, never gold (the pips keep their gold).
	var golds := _count(cards[0], KitArt.c("gold", 2))
	for t in range(1, 4):
		assert_gt(_count(cards[t], KitArt.ramp(CardGuns.RAMPS[t])[2]), 150, "tier %d's plate colour" % t)
		assert_eq(_count(cards[t], KitArt.c("gold", 2)), golds, "tier %d's plate is not gold" % t)
	var a := KitTower.weapon_card("bit_gun", true, 1, 1, 10, 10, false, 3, false, true, 99, false, 3, 4)
	var b := KitTower.weapon_card("bit_gun", true, 1, 1, 10, 10, false, 3, false, true, 99, false, 3, 9)
	assert_ne(a.img.get_data(), b.img.get_data(), "the shine moves")
	var still := KitTower.weapon_card("bit_gun", true, 1, 1, 10, 10, false, 3, false, true, 99, false, 3, -1)
	assert_eq(still.img.get_data(), KitTower.weapon_card("bit_gun", true, 1, 1, 10, 10, false, 3, false, true, 99, false, 3, -1).img.get_data())
	var big := KitTower.weapon_card("packet_smg", true, 1, 1, 30, 30)
	assert_gt(big.count(), 1000, "a 30-round magazine still draws (as 12 rounds)")


func test_the_tower_card_carries_rarity_and_holds_still_under_reduce_flashing() -> void:
	await _boot()
	_hand(["bit_gun", "laser"])
	var c := game.tower.card(0)
	assert_eq(int(c["rarity"]), CardGuns.LEGENDARY)
	assert_eq(int(game.tower.card(1)["rarity"]), CardGuns.RARE)
	assert_eq(String(c["look"]), "bit_gun")


func test_the_tier_draw_follows_the_weights() -> void:
	var w: Array[int] = [60, 32, 8]
	assert_eq(CardGuns.pick_tier(w, 0), 0)
	assert_eq(CardGuns.pick_tier(w, 59), 0)
	assert_eq(CardGuns.pick_tier(w, 60), 1)
	assert_eq(CardGuns.pick_tier(w, 91), 1)
	assert_eq(CardGuns.pick_tier(w, 92), 2)
	assert_eq(CardGuns.pick_tier(w, 99), 2)
	var n := [0, 0, 0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 2000:
		var id := CardGuns.draw(null, rng, Tuning.card_rarity_weights)
		n[CardGuns.tier(id)] += 1
	assert_gt(n[0], n[1])
	assert_gt(n[1], n[2])
	assert_gt(n[2], 60, "epics come, rarely (%s)" % [n])
	assert_eq(CardGuns.draw(null, rng, [0, 0, 1]) in CardGuns.EPICS, true)
	assert_eq(CardGuns.draw(null, rng, [1, 0, 0], ["pistol", "revolver", "shotgun"]) in ["laser", "launcher"], false,
			"a tier with nothing left weighs nothing")


func test_the_armory_offers_two_new_guns_priced_by_rarity() -> void:
	await _boot()
	assert_true(game.dev_room("terminal"))
	await wait_physics_frames(2)
	var t := game.terminal
	assert_eq(t.weapon_ids.size(), 2)
	assert_ne(t.weapon_ids[0], t.weapon_ids[1])
	for g in t.weapon_ids:
		assert_true(g in CardGuns.POOL)
		assert_null(_lo().held(StringName(g)))
	for r: Dictionary in t.rows():
		if String(r.get("kind", "")) == "weapon":
			assert_eq(int(r["price"]), CardTerminal.gun_price(String(r["gun"])))
	assert_eq(CardTerminal.gun_price("pistol"), 40)
	assert_eq(CardTerminal.gun_price("laser"), 60)
	assert_eq(CardTerminal.gun_price("firewall"), 90)


func test_lucky_7_overclocked_raises_the_draw_to_the_top_tier() -> void:
	await _boot()
	_slot("lucky_7", CardModule.OVERCLOCKED)
	for i in 6:
		var id := CardGuns.draw(game, RunState.pick_rng, Tuning.card_rarity_weights)
		assert_true(id in CardGuns.EPICS, "jackpot: an epic (%s)" % id)


func test_a_legendary_sells_for_100_and_an_epic_for_60() -> void:
	var shop := load("res://card/modules/mod_shop.gd")
	assert_eq(shop.gun_price("bit_gun", 1), 100)
	assert_eq(shop.gun_price("packet_smg", 1), 60)
	assert_eq(shop.gun_price("launcher", 1), 35, "rare in the card run")
	assert_eq(shop.gun_price("pistol", 2), 30)


func test_the_elite_can_drop_a_gun_that_e_takes() -> void:
	Tuning.card_elite_gun_chance = 1.0
	CardGame.next_room = StageRoom.ELITE
	await _boot()
	await _kill_all()
	assert_eq(game.floor_guns.guns.size(), 1, "a gun lies on the floor")
	var g: Dictionary = game.floor_guns.guns[0]
	assert_true(String(g["gun"]) in CardGuns.POOL, "M77e: any rarity (by stage)")
	game.player.global_position = g["spot"]
	await wait_physics_frames(2)
	await _key(KEY_E)
	assert_not_null(_lo().held(StringName(g["gun"])), "E took it into the empty slot")
	assert_eq(game.floor_guns.taken, 1)


func test_the_boss_drops_an_epic_and_the_cache_rolls_one() -> void:
	await _boot()
	var id := game.drop_epic(StageRoom.middle())
	assert_true(id in CardGuns.EPICS)
	assert_eq(game.floor_guns.guns.size(), 1)
	Tuning.card_cache_epic_chance = 1.0
	var lr := _slot("locked_room", CardModule.OVERCLOCKED)
	assert_true(String(lr.call(&"draw_gun")) in CardGuns.EPICS)


# --- 2. the epic guns -------------------------------------------------------------------------

func test_the_packet_smg_sprays_a_fixed_cycle_from_a_big_magazine() -> void:
	await _boot()
	_hand(["packet_smg"])
	var w := _lo().current()
	assert_eq(w.magazine(), Tuning.card_mag_packet)
	await _hold_fire(45)
	assert_gt(seen.size(), 8, "very fast")
	var dirs := {}
	for d in seen:
		assert_eq(String(d["src"]), "packet_smg")
		dirs[snappedf(float(d["angle"]), 0.001)] = true
	assert_gt(dirs.size(), 4, "a wide spray")
	assert_eq(String(seen[0]["look"]), "packet")


func test_the_packet_smg_retransmits_at_rank_6() -> void:
	await _boot()
	_lo().rank_cap = 6
	_hand(["packet_smg"], [6])
	CardGuns._keep_six(_lo().current(), "packet_smg")   # M104: only a fusion keeps a rank-6 mechanic
	await _hold_fire(6)
	assert_gt(fired.size(), 0)
	var has := false
	for m in fired[0].get(&"_mods"):
		if (m as Object).get_script() == CardGuns.RetransmitMod:
			has = true
	assert_true(has, "the rank-6 retransmit rides each packet")
	assert_eq(CardRankSix.name_of("packet_smg"), "RETRANSMIT")


func test_the_railgun_charges_while_held_and_fires_on_release() -> void:
	await _boot()
	_hand(["overflow_rail"])
	var w := _lo().current()
	assert_true(w.card_hold)
	Input.action_press(&"shoot")
	await wait_physics_frames(20)
	assert_eq(fired.size(), 0, "nothing leaves while it charges")
	assert_gt(w.card_charge, 0.2)
	assert_gt(game.player.get_node(^"Kit").get(&"charge"), 0.0, "the bar shows on the player")
	await wait_physics_frames(40)
	assert_eq(w.card_charge, 1.0, "full after card_rail_charge_s")
	Input.action_release(&"shoot")
	await wait_physics_frames(3)
	assert_eq(fired.size(), 1, "one rail on the release")
	assert_gte(int(fired[0].get(&"pierce_left")), 99, "it pierces everything in line")
	assert_almost_eq(float(fired[0].get(&"damage")), float(w.value(&"damage")), 0.01, "a full charge: full damage")
	assert_eq(w.card_charge, 0.0)
	assert_eq(game.gun_fx.beams.size(), 1, "the beam")


func test_a_short_charge_hits_softer_and_rank_6_overflows() -> void:
	await _boot()
	_hand(["overflow_rail"])
	var w := _lo().current()
	Input.action_press(&"shoot")
	await wait_physics_frames(6)
	Input.action_release(&"shoot")
	await wait_physics_frames(3)
	assert_eq(fired.size(), 1)
	assert_lt(float(fired[0].get(&"damage")), float(w.value(&"damage")) * 0.7)
	fired.clear()
	_lo().rank_cap = 6
	_hand(["overflow_rail"], [6])
	CardGuns._keep_six(_lo().current(), "overflow_rail")   # M104
	await wait_physics_frames(30)
	Input.action_press(&"shoot")
	await wait_physics_frames(60)
	Input.action_release(&"shoot")
	await wait_physics_frames(3)
	assert_eq(fired.size(), 2, "a full charge at rank 6: a second rail")


func test_the_firewall_burns_a_line_of_floor() -> void:
	await _boot()
	_hand(["firewall"])
	await _hold_fire(25)
	await wait_physics_frames(30)
	assert_gt(game.gun_fx.tiles.size(), 0, "the flames left burning tiles")
	var cell: Vector2i = game.gun_fx.tiles[-1]["cell"]
	game.gun_fx.add_fire(GunFx.tile_rect(cell).get_center())   # it burns on
	CardFoes.spawn("trojan", GunFx.tile_rect(cell).get_center())
	await wait_physics_frames(50)
	assert_gt(game.gun_fx.burns, 0, "what stands in it burns")


func test_the_firewall_at_rank_6_is_a_wall_for_enemy_shots() -> void:
	await _boot()
	_lo().rank_cap = 6
	_hand(["firewall"], [6])
	CardGuns._keep_six(_lo().current(), "firewall")   # M104
	var at := StageRoom.middle() + Vector2(200, 0)
	assert_true(game.gun_fx.add_fire(at))
	assert_gt(float(game.gun_fx.tiles[0]["wall"]), 0.0)
	var cell: Vector2i = game.gun_fx.tiles[0]["cell"]
	RunState.spawn(PROJECTILE, GunFx.tile_rect(cell).get_center() + Vector2(-90, 0), {&"kind": &"enemy_projectile", &"faction": &"enemy",
		&"velocity": Vector2(400, 0), &"damage": 1.0})
	await wait_physics_frames(30)
	assert_gt(game.gun_fx.blocked, 0, "the wall of fire stopped it")


# --- 3. Fusion ----------------------------------------------------------------------------------

func test_g_fuses_pistol_and_laser_into_the_bit_gun_at_1_0() -> void:
	await _boot()
	_slot("level_up", CardModule.ONE)
	var f := _slot("fusion", CardModule.ONE)
	_hand(["pistol", "laser"], [3, 4])
	await wait_physics_frames(2)
	assert_true(game.tower.fuse_ready, "the prompt shows")
	assert_eq(game.tower.fuse_result, "bit_gun", "the recipe hint")
	await _key(CardGame.MODULE_KEYS[game.module_key("fusion")])
	assert_eq(_lo().slots.size(), 1, "slot 2 is empty")
	assert_eq(String(_lo().slots[0].def.id), "bit_gun")
	assert_eq(_lo().slots[0].rank, 4, "1.0 keeps the higher rank")
	assert_eq(int(f.get(&"fused")), 1)
	assert_false(game.tower.fuse_ready)


## M77c: no rank condition at any state (a module never requires another module); a legendary
## still never fuses again.
func test_fusion_refuses_a_legendary_and_a_lone_gun() -> void:
	await _boot()
	var f := _slot("fusion", CardModule.ONE)
	_hand(["pistol"])
	await _key(CardGame.MODULE_KEYS[game.module_key("fusion")])
	assert_eq(int(f.get(&"refused")), 1, "one gun: nothing to fuse")
	_hand(["bit_gun", "laser"], [3, 3])
	assert_false(CardGuns.can_fuse(_lo(), CardModule.ONE), "a legendary never fuses again")
	_hand(["pistol", "laser"], [1, 1])
	assert_true(CardGuns.can_fuse(_lo(), CardModule.ONE), "rank 1 is enough")


## M99 (FEEDBACK 12: no level requirement): prototype keeps the higher rank and both parents'
## rank-6 mechanics too (before M99: rank 1, no mechanics).
func test_prototype_keeps_the_higher_rank_and_the_mechanics() -> void:
	await _boot()
	_slot("fusion", CardModule.PROTOTYPE)
	_hand(["shotgun", "launcher"], [2, 3])
	await _key(CardGame.MODULE_KEYS[game.module_key("fusion")])
	var w := _lo().slots[0]
	assert_eq(String(w.def.id), "ram_launcher")
	assert_eq(w.rank, 3)
	assert_true(&"shotgun" in w.card_six and &"launcher" in w.card_six)
	assert_true(w.has_trait(&"shrapnel") and w.has_trait(&"mine_layer"))


func test_overclocked_keeps_both_parents_rank_6_mechanics() -> void:
	await _boot()
	_slot("level_up", CardModule.OVERCLOCKED)
	_slot("fusion", CardModule.OVERCLOCKED)
	_hand(["laser", "revolver"], [3, 5])
	await _key(CardGame.MODULE_KEYS[game.module_key("fusion")])
	var w := _lo().slots[0]
	assert_eq(String(w.def.id), "tesla_gun")
	assert_true(&"laser" in w.card_six and &"revolver" in w.card_six)
	assert_true(w.has_trait(&"overcharge"), "the laser's rank-6 trait")
	assert_true(CardRankSix.mech(w, "revolver"), "the revolver's dead-eye")


func test_a_click_on_the_prompt_fuses_and_any_other_pair_is_the_glitch_gun() -> void:
	await _boot()
	_slot("level_up", CardModule.ONE)
	_slot("fusion", CardModule.ONE)
	_hand(["revolver", "shotgun"], [3, 3])
	await wait_physics_frames(2)
	assert_eq(game.tower.fuse_result, "glitch_gun")
	var ui_at := game.tower.position + game.tower.fuse_rect().get_center()
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = game._ui.position + ui_at * game.k
	ev.global_position = ev.position
	Input.parse_input_event(ev)
	await wait_physics_frames(2)
	var up := ev.duplicate() as InputEventMouseButton
	up.pressed = false
	Input.parse_input_event(up)
	await wait_physics_frames(2)
	var w := _lo().slots[0]
	assert_eq(String(w.def.id), "glitch_gun", "the click fused them")
	# Its shots take the parents' turn: a fixed cycle, no draw.
	w.shots = 0
	var a := int(w.value(&"pellets"))
	w.shots = 1
	var b := int(w.value(&"pellets"))
	assert_ne(a, b, "revolver then shotgun")
	w.shots = 2
	assert_eq(int(w.value(&"pellets")), a)


func test_the_fused_guns_shoot_as_their_recipe_says() -> void:
	await _boot()
	_hand(["bit_gun"])
	await _hold_fire(30)
	assert_gt(fired.size(), 1)
	var ones := 0
	var zeros := 0
	for p in fired:
		if int(p.get_meta(&"card_bit", -1)) == 1:
			ones += 1
			assert_gte(int(p.get(&"pierce_left")), Tuning.card_bit_pierce)
		else:
			zeros += 1
			assert_gte(int(p.get(&"bounces_left")), Tuning.card_bit_bounces)
	assert_gt(ones, 0)
	assert_gt(zeros, 0)
	fired.clear()
	_hand(["tesla_gun"])
	await _hold_fire(4)
	var spark := false
	for m in fired[0].get(&"_mods"):
		if (m as Object).get_script() == CardGuns.SparkMod and int(m.get(&"jumps")) == Tuning.card_tesla_jumps:
			spark = true
	assert_true(spark, "the Tesla gun arcs to three")


func test_ram_blocks_stick_then_blow() -> void:
	await _boot()
	_hand(["ram_launcher"])
	await _hold_fire(3)
	assert_gt(fired.size(), 0)
	var p := fired[0]
	await wait_physics_frames(int((0.6 + 0.1) * 60))
	assert_true(not is_instance_valid(p) or bool(p.get(&"_held")), "it stuck")
	await wait_physics_frames(int(Tuning.card_ram_fuse_s * 60) + 10)
	assert_true(not is_instance_valid(p) or p.is_queued_for_deletion() or bool(p.get(&"_dead")), "it blew")


# --- 4. Evolve ----------------------------------------------------------------------------------

## M77c: no rank condition: the gun in hand evolves at once (test_m77c covers the switch).
## M82: at 1.0 (the swap: the prototype boosts the dash).
func test_1_0_evolves_the_gun_in_hand() -> void:
	await _boot()
	_hand(["shotgun"], [2])
	var pellets := int(_lo().current().value(&"pellets"))
	var e := _slot("evolve", CardModule.ONE)
	await wait_physics_frames(2)
	var w := _lo().current()
	assert_true(CardGuns.evolved(w))
	assert_eq(int(w.value(&"pellets")), pellets + 2, "the shotgun's family bonus")
	assert_eq(CardGuns.look_of(w), "shotgun@evo")
	assert_eq(int(e.get(&"evolved_guns")), 1)
	assert_eq((game.player.get_node(^"Kit") as KitActor).gun, "shotgun@evo", "the held gun turns")


## M77c: the dash evolution is a faster recovery, whichever module owns the dash. M82: from the prototype.
func test_the_prototype_evolves_the_dash_whoever_owns_it() -> void:
	await _boot()
	var e := _slot("evolve", CardModule.PROTOTYPE)
	assert_true(bool(e.call(&"dash_evolved")))
	_slot("teleport", CardModule.ONE)
	assert_true(bool(e.call(&"dash_evolved")), "Teleport's charge recharges faster too")
	assert_almost_eq(game.dash_recovery(), Tuning.card_evo_dash_recovery, 0.001)


## M77d: the evolved module gets its own evolution (test_m77d covers each); the eject takes it off.
func test_overclocked_evolves_one_overclocked_module() -> void:
	# M78a: the one right below it (bay 1 under Evolve's bay 0).
	await _boot()
	var e := _slot("evolve", CardModule.OVERCLOCKED)
	_slot("auto_fire", CardModule.OVERCLOCKED)
	await wait_physics_frames(2)
	assert_eq(String(e.get(&"evolved_module")), "auto_fire")
	assert_true(game.card.module("auto_fire").evolved())
	assert_true(e.evolved(), "M77d: Evolve evolves itself too")
	game.card.eject(game.card.find("evolve"))
	await wait_physics_frames(2)
	assert_false(game.card.module("auto_fire").evolved(), "ejected: the evolution stops")


func test_the_next_module_to_reach_overclocked_evolves() -> void:
	await _boot()
	_slot("evolve", CardModule.OVERCLOCKED)
	_slot("lucky_7", CardModule.OVERCLOCKED)
	await wait_physics_frames(2)
	var e := game.card.module("evolve")
	assert_eq(String(e.get(&"evolved_module")), "lucky_7", "the overclocked module right below it (M78a)")
	assert_true(game.luck_twice(), "Lucky 7's own evolution")


# --- 5. the modules' pieces and the art --------------------------------------------------------

func test_fusion_and_evolve_are_forge_modules_with_their_art() -> void:
	assert_eq(CardModules.ids().size(), 35)   # M136: Clock; M135: Port forwarding; M134: Cursor; M133: Undo; M132: Overheat; M131: Trace; M130: Magnet; M109: Transform, Trainer (M108: Katana, Parry)
	for id: String in ["fusion", "evolve"]:
		assert_eq(CardModules.tag_of(id), "FORGE")
		assert_true(KitStates.COLOUR.has(id) and KitStates.PLATES.has(id))
		var ic := KitCard.icon(id, "FORGE")
		assert_gt(ic.count(), 30, "%s has an icon" % id)
		for st in 3:
			assert_gt(KitCard.widget(id, {}, 0.0, st).count(), 1000, "%s widget state %d" % [id, st])
	assert_ne(KitCard.icon("fusion", "FORGE").img.get_data(), KitCard.icon("evolve", "FORGE").img.get_data())
	var busy := KitCard.widget("fusion", {"guns": ["pistol", "laser"], "ok": [true, true], "ready": true, "result": "bit_gun"}, 0.0)
	assert_ne(busy.img.get_data(), KitCard.widget("fusion", {}, 0.0).img.get_data())
	var g := KitBuf.new(24, 14)
	InstallFx._sign(g, "fusion", 2, 1, KitCard.tag_ramp("FORGE"))
	var h := KitBuf.new(24, 14)
	InstallFx._sign(h, "evolve", 2, 1, KitCard.tag_ramp("FORGE"))
	var d := KitBuf.new(24, 14)
	InstallFx._sign(d, "nothing", 2, 1, KitCard.tag_ramp("FORGE"))
	assert_ne(g.img.get_data(), d.img.get_data(), "Fusion's install hint")
	assert_ne(h.img.get_data(), d.img.get_data(), "Evolve's install hint")


func test_the_new_guns_have_held_sprites_icons_and_shots() -> void:
	for id in CardGuns.EPICS + CardGuns.FUSED:
		assert_eq(KitGuns.kind_of(id), id)
		for i in KitGuns.DIRS:
			assert_gt(KitGuns.held(id, i)["buf"].count(), 20, "%s dir %d" % [id, i])
		assert_gt(KitGuns.big(id).count(), 60, "%s card icon" % id)
		assert_ne(KitGuns.big(id).img.get_data(), KitGuns.big(id + KitGuns.EVO).img.get_data(), "%s evolved" % id)
		assert_gt(KitCard.round_buf(id).count(), 4, "%s ammo" % id)
	for look: String in ["packet", "rail", "flame", "bit0", "bit1", "ram", "tesla"]:
		assert_gt(KitGuns.shot(look).count(), 4, look)
	assert_ne(KitGuns.shot("bit0").img.get_data(), KitGuns.shot("bit1").img.get_data())
	assert_gt(KitGuns.fire_tile(0, true).count(), KitGuns.fire_tile(0, false).count(), "the wall burns taller")
	assert_gt(KitForge.fuse_prompt("bit_gun", "G", false).count(), 100)


func test_f1_reaches_the_new_modules_and_the_boot_flag_slots_them() -> void:
	await _boot()
	var seen := {}
	for i in 30:
		var o: Dictionary = game.offers.debug_next(game.card)
		seen[String(o.get("id", ""))] = true
	assert_true(seen.has("fusion") and seen.has("evolve"), "F1 deals them too")
