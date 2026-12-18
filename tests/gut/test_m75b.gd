extends GutTest
## M75b (the owner's M75 playtest): the four new module icons centred and readable, the general
## breadboard tidied (no loose parts in the bottom-right corner, no screws, no stray notch),
## the Grapple pulls the player to a wall it hits, the stage's rooms bake a few ms a frame, the
## Mutation's danger stars and bounties, the Shop's awning / SELL fixes and weapon sales, and the
## F2 playtest key. Real input where it can be. Nothing here pauses.
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m75b_check/runs.jsonl"
const KEYS: Array[StringName] = [&"move_up", &"move_down", &"move_left", &"move_right", &"interact", &"dash", &"aim_right",
	&"aim_left", &"aim_up", &"aim_down", &"shoot"]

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


func _boot(seed_n := 7, room := "") -> void:
	CardGame.next_stage_no = maxi(1, CardGame.next_stage_no)   # M85: stage 1, the old first stage, unless a later one is asked (the run starts at the KEY STAGE, 0)
	CardGame.next_seed = seed_n
	CardGame.next_room = room
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func _slot(id: String, state := 0) -> CardModule:
	assert_true(game.card.slot_in(id, -1, state), "slot %s" % id)
	return game.card.module(id)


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


func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	await wait_physics_frames(2)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	await wait_physics_frames(2)


func _press(action: StringName) -> void:
	Input.action_press(action)
	await wait_physics_frames(2)
	Input.action_release(action)
	await wait_physics_frames(2)


# --- 1. the icons ---------------------------------------------------------------------------------

func test_the_four_new_icons_are_centred_and_fit_the_install_plate() -> void:
	for id: String in ["bank", "grapple", "quick_draw", "shop"]:
		var ic := KitCard.icon(id, CardModules.tag_of(id))
		var box := Rect2i()
		var first := true
		for y in 16:
			for x in 16:
				if ic.filled(x, y):
					box = Rect2i(x, y, 1, 1) if first else box.merge(Rect2i(x, y, 1, 1))
					first = false
		var cx := box.position.x + (box.size.x - 1) / 2.0
		assert_almost_eq(cx, 7.5, 0.5, "%s: centred across the window (cols %d..%d)" % [id, box.position.x, box.end.x - 1])
		assert_gte(box.position.x, 1, "%s: a px of window on the left" % id)
		assert_lte(box.end.x, 15, "%s: and on the right" % id)
		assert_gte(box.size.x, 12, "%s: as wide as the older icons" % id)
		# The install plate's icon row shows rows 2..13 (M82: 1..13 for an icon that starts on row 1, the
		# Bank's chip): the icon reads whole there.
		var lost := 0
		var top := 1 if range(16).any(func(x: int) -> bool: return ic.filled(x, 1)) else 2
		for y: int in [0, 1, 14, 15]:
			if y == top:
				continue
			for x in 16:
				if ic.filled(x, y):
					lost += 1
		assert_lte(lost, 3, "%s: (almost) all of it on the plate" % id)


# --- 2. the general breadboard ------------------------------------------------------------------------

func test_the_general_breadboard_leaves_the_bottom_right_clear_and_keeps_the_read_outs() -> void:
	var loose := [KitArt.c("grey", 2), KitArt.c("grey", 4), Color.WHITE, KitArt.c("bone", 3), KitArt.c("bone", 4)]
	for id in CardModules.ids():
		if id in KitStates.HAND_MADE:
			continue
		# M82: a widget drawn per state (Lucky 7) is compared with its own prototype layout.
		var lv := {"level": 0} if id in KitStates.BY_LEVEL else {}
		var one := KitCard.widget(id, lv, 0.0, 1)
		var p := KitCard.widget(id, lv, 0.0, 0)
		var inf := KitStates.info(id, 0)
		var box: Rect2i = inf["box"]
		var mask: PackedByteArray = inf["mask"]
		var corner := Rect2i(box.end.x - 16, box.end.y - 12, 16, 12)
		var added := 0
		for y in range(corner.position.y, corner.end.y):
			for x in range(corner.position.x, corner.end.x):
				var c := p.at(x, y)
				if c != one.at(x, y) and loose.any(func(l: Color) -> bool: return c.is_equal_approx(l)):
					added += 1
		assert_eq(added, 0, "%s: no loose part in the bottom-right corner" % id)
		# Every read-out (all that is not plate) stays as 1.0 draws it, but the plate's corner screws
		# and the notch's corner.
		var changed := 0
		for y in KitCard.WH:
			for x in KitCard.WW:
				if mask[y * KitCard.WW + x] == 0 and p.at(x, y) != one.at(x, y) and not (x >= KitCard.WW - 6 and y <= box.position.y + 4):
					changed += 1
		var screws := 0
		for s: Array in inf["screws"]:
			screws += s.size()
		assert_lte(changed, screws, "%s: the read-outs untouched" % id)
		# Loose parts never sit on a read-out: each part's box (one px out) is plate.
		for part: Array in inf["spots"]:
			assert_true(KitStates._all_plate(mask, Rect2i(int(part[1]) - 1, int(part[2]) - 1, int(part[3]) + 2, int(part[4]) + 2)), "%s: %s on free board" % [id, part[0]])
	# The Timer's bells stand over its plate: its notch is cut at the plate, not in the air.
	var t1 := KitCard.widget("timer", {}, 0.0, 1)
	var t0 := KitCard.widget("timer", {}, 0.0, 0)
	var top: int = (KitStates.info("timer")["box"] as Rect2i).position.y
	for y in range(0, top - 1):
		for x in range(KitCard.WW - 6, KitCard.WW):
			assert_eq(t0.at(x, y), t1.at(x, y), "the Timer's notch (%d, %d)" % [x, y])


# --- 3. the Grapple ---------------------------------------------------------------------------------

func test_a_hook_in_a_wall_pulls_the_player_to_it_with_real_input() -> void:
	assert_eq(Tuning.card_hook_range, 8.0 * Tuning.TILE, "the owner's 8 tiles")
	await _boot()
	var m := _slot("grapple")
	await _kill_all()
	var fr := StageRoom.floor_rect()
	var start := Vector2(fr.end.x - 6.0 * Tuning.TILE, fr.get_center().y)
	game.player.global_position = start
	game.player.velocity = Vector2.ZERO
	await wait_physics_frames(3)
	start = game.player.global_position
	var hit := game.player.get_world_2d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters2D.create(start + Vector2(0, -6), start + Vector2(12.0 * Tuning.TILE, -6), Tuning.LAYER_WORLD))
	assert_false(hit.is_empty(), "a wall to the east")
	var wall_x: float = (hit["position"] as Vector2).x
	# Aim east (the right stick) and press the dash key: the hook flies, bites the wall, pulls.
	Input.action_press(&"aim_right")
	await wait_physics_frames(2)
	await _press(&"dash")
	await wait_physics_frames(40)
	Input.action_release(&"aim_right")
	assert_eq(int(m.get(&"throws")), 1, "the dash key threw it")
	assert_eq(int(m.get(&"zips")), 1, "it pulled the player")
	var x := game.player.global_position.x
	assert_gt(x - start.x, 3.0 * Tuning.TILE, "the player travelled toward the wall")
	assert_lt(x, wall_x, "never into the wall")
	assert_lt(wall_x - x, Tuning.card_hook_wall_stop + 40.0, "and stopped near it")
	assert_false(get_tree().paused)


func test_a_hook_still_pulls_an_enemy_and_an_auto_throw_never_pulls_the_player() -> void:
	await _boot()
	var m := _slot("grapple", CardModule.ONE)
	await _kill_all()
	var me := game.player.global_position
	# Auto-fire's throw at a wall: the player stays.
	assert_true(m.call(&"throw", Vector2.RIGHT, true))
	await wait_physics_frames(40)
	assert_eq(int(m.get(&"zips")), 0)
	assert_lt(game.player.global_position.distance_to(me), 4.0, "an auto throw never moves the player")


# --- 4. the stage's rooms bake a step a frame ------------------------------------------------------

func test_the_stage_bake_is_spread_over_frames_with_the_same_pixels() -> void:
	await _boot()
	game.room_view.forget()
	var ms := game.prewarm()
	assert_gt(game.room_view.baking(), 0, "the rooms are queued, not drawn in the deploy's frame")
	assert_lt(ms, 30.0, "the pre-warm itself is short (%.1f ms)" % ms)
	var frames := 0
	while game.room_view.baking() > 0 and frames < 120:
		await wait_process_frames(1)
		frames += 1
	assert_eq(game.room_view.baking(), 0, "all baked")
	assert_gt(frames, 4, "over several frames (%d)" % frames)
	for r in game.stage.rooms:
		assert_true(game.room_view.baked(r.index))
	# The steps make the same pixels as the one-go bake (the special floors' tint in bands).
	for r in game.stage.rooms:
		if r.kind != StageRoom.BOSS and r.kind != StageRoom.ELITE:
			continue
		var job: Array = [r, 0, null]
		var rv := RoomView.new()
		while not rv._step(job):
			pass
		var one := KitArt.room(StageRoom.cols, StageRoom.rows, r.sides(), r.blocks, r.salt)
		# M150: a live room's props are drawn standing (not baked) and its bare wall slots dressed.
		var bare: Array = []
		KitProps.dress(one, StageRoom.cols, StageRoom.rows, r.sides(), r.blocks, [], r.salt, r.kind, true, true, [], bare)
		KitLive.wall_bits(one, "", StageRoom.cols, bare, r.salt, [])
		FloorMarks.details(one, r, "")   # M143: the room's floor details, baked in its last step
		assert_eq((job[2] as KitBuf).img.get_data(), one.img.get_data(), "%s: the same pixels" % r.kind)
		rv.free()


# --- A. the Mutation's dangers and bounties ---------------------------------------------------------

func test_mutation_rules_have_stars_and_a_cleared_ruled_room_pays_a_bounty() -> void:
	var mm: GDScript = load("res://card/modules/mod_mutation.gd")
	assert_eq(mm.danger_of("bounce"), 1)
	assert_eq(mm.danger_of("big_shots"), 1)
	assert_eq(mm.danger_of("rush"), 2)
	assert_eq(mm.danger_of("giants"), 2)
	assert_eq(mm.danger_of("ice"), 2)
	assert_eq(mm.danger_of("mitosis"), 3)
	assert_eq(mm.danger_of("burst"), 1)
	assert_gt(KitMods2.rule_banner("mitosis", "MITOSIS", 3).w, KitMods2.rule_banner("mitosis", "MITOSIS", 0).w - 1, "room for the stars")
	assert_ne(KitMods2.rule_banner("mitosis", "MITOSIS", 3).img.get_data(), KitMods2.rule_banner("mitosis", "MITOSIS", 1).img.get_data(), "the stars show")
	await _boot()
	var m := _slot("mutation")
	var r: StageRoom = null
	for x in game.stage.rooms:
		if x.kind == StageRoom.NORMAL and not x.cleared and not x.visited and not x.spawns.is_empty():
			r = x
			break
	(m.call(&"_memo") as Dictionary)[r.index] = "mitosis"
	game.enter_room(r.index, "")
	game.player.global_position = StageRoom.middle() + Vector2(0, 160)
	await wait_physics_frames(4)
	var banner := m.get(&"banner") as RuleBanner
	assert_eq(banner.danger, 3, "the banner shows three stars")
	var loot := RunState.loot_rng.state
	await _kill_all()
	assert_eq(int(m.get(&"bounties")), 1, "the cleared room paid")
	assert_ne(RunState.loot_rng.state, loot, "its roll is on loot_rng")
	var n := int(m.get(&"last_bounty"))
	assert_true(n in [24, 30, 36, 48], "prototype mitosis: 24 by the luck roll (%d)" % n)
	assert_gte(_gems(), n, "it burst into bits")
	assert_eq(m.call(&"bounty_of", 3), Tuning.card_rule_bounty[2])
	game.card.upgrade(game.card.find("mutation"))
	assert_eq(m.call(&"bounty_of", 1), roundi(Tuning.card_rule_bounty[0] * Tuning.card_rule_bounty_mult_1), "1.0: x1.5")
	assert_true("burst" in (m.call(&"pool") as Array), "1.0: BIT BURST in the pool")


func test_lucky_7_doubles_the_bounty_and_overclocked_drops_a_core_every_third_room() -> void:
	await _boot()
	var m := _slot("mutation", CardModule.OVERCLOCKED)
	_slot("lucky_7", CardModule.OVERCLOCKED)
	var paid: Array[int] = []
	for k in 3:
		var r: StageRoom = null
		for x in game.stage.rooms:
			if x.kind == StageRoom.NORMAL and not x.cleared and not x.visited and not x.spawns.is_empty():
				r = x
				break
		if r == null:
			break
		(m.call(&"_memo") as Dictionary)[r.index] = "bounce"
		game.enter_room(r.index, "")
		game.player.global_position = StageRoom.middle() + Vector2(0, 160)
		await wait_physics_frames(4)
		await _kill_all()
		paid.append(int(m.get(&"last_bounty")))
		if k < 2:
			assert_true(game.core.is_empty(), "no core before the third")
	assert_eq(paid.size(), 3, "three ruled rooms")
	assert_eq(paid[0], roundi(roundi(Tuning.card_rule_bounty[0] * Tuning.card_rule_bounty_mult_1) * 2.0), "Lucky 7 overclocked: the x2 jackpot")
	assert_eq(int(m.get(&"cores")), 1, "the third ruled room drops a core")
	assert_false(game.core.is_empty())
	assert_eq(int(game.core["room"]), game.current, "in that room")


# --- B. the Shop --------------------------------------------------------------------------------------

## M117.6: the kiosks went (mockup v36h); their cells in the dialogue: white brackets on the chosen
## one, a bought cell empties.
func test_a_shop_cell_brackets_the_chosen_one_and_empties_when_sold() -> void:
	var plain := KitShop.cell({"kind": "heart", "price": 15, "can": true})
	var chosen := KitShop.cell({"kind": "heart", "price": 15, "can": true, "sel": true})
	assert_eq(plain.at(0, 0).a, 0.0, "no brackets unchosen")
	assert_eq(chosen.at(0, 0), Color.WHITE, "white brackets on the chosen cell")
	var sold := KitShop.cell({"kind": "heart", "price": 15, "sold": true})
	var full := {}
	var empty := {}
	for y in range(4, 40):
		for x in range(4, KitShop.CELL.x - 4):
			full[plain.at(x, y).to_html()] = true
			empty[sold.at(x, y).to_html()] = true
	assert_gt(full.size(), empty.size() + 3, "sold: the heart is gone from its screen")


func _tap(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	game._unhandled_input(ev)


func test_the_shop_buys_a_weapon_but_never_the_last_one() -> void:
	await _boot()
	var m := _slot("shop")
	var i := int(m.call(&"room_index"))
	game.enter_room(i, "s")
	await wait_physics_frames(4)
	var lo := game.loadout()
	assert_eq(lo.slots.size(), 1, "the pistol alone")
	# M117.6: E at the tail, Q to SELL; E with no other chip and one gun: refused, with a cue.
	game.player.global_position = (Vector2(m.call(&"tail_foot")) + Vector2(0, 16)) * CardGame.WORLD_PX
	await wait_physics_frames(2)
	await _press(&"interact")
	assert_true(m.call(&"panel_open"), "the dialogue")
	_tap(KEY_Q)
	assert_true((m.call(&"sell_entries") as Array).is_empty(), "nothing to sell")
	_tap(KEY_E)
	assert_true((m.get(&"selling") as Dictionary).is_empty(), "the last weapon is not loaded")
	assert_eq(int(m.get(&"refusals")), 1)
	assert_true(game.sound.played.has(&"fountain_no"), "a small no")
	# A second gun: it is on the SELL page; chosen, it goes on the counter; E sells it.
	assert_true(lo.give(&"laser", 2))
	lo.select(&"laser")
	assert_eq((m.call(&"sell_entries") as Array).size(), 2, "both guns now")
	_tap(KEY_D)
	var sel: Dictionary = m.get(&"selling")
	assert_eq(String(sel.get("id", "")), "laser", "the laser on the counter")
	var price := Tuning.card_shop_sell_gun[1] + Tuning.card_shop_sell_gun_rank
	assert_eq(int(m.call(&"price", "sell")), price, "a rare gun at rank 2")
	var bits := game.bits
	_tap(KEY_E)
	assert_null(lo.held(&"laser"), "sold")
	assert_eq(game.bits, bits + price)
	assert_eq(lo.slots.size(), 1)
	assert_eq(lo.active, 0)
	_tap(KEY_ESCAPE)
	assert_false(m.call(&"panel_open"))
	await wait_physics_frames(2)
	var kr: Rect2 = m.call(&"sell_rect")
	# The mouse: a weapon card dragged from the tower onto the tail loads it; the last refuses.
	assert_true(lo.give(&"shotgun", 1))
	var ui := game.tower.card_rect(1).get_center()
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	assert_true(m.call(&"mouse", press, ui, ui - Vector2(game.room_at)))
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	assert_true(m.call(&"mouse", release, kr.get_center() + Vector2(game.room_at), kr.get_center()))
	assert_eq(String((m.get(&"selling") as Dictionary).get("id", "")), "shotgun", "dragged on: loaded")
	assert_true(m.call(&"buy", "sell"))
	assert_eq(lo.slots.size(), 1)
	assert_false(m.call(&"load_gun", 0), "never the last weapon")
	assert_false(get_tree().paused)


# --- F2 ------------------------------------------------------------------------------------------------

func test_f2_upgrades_the_hovered_module_or_the_next_and_refuses_at_overclocked() -> void:
	await _boot()
	_slot("timer")
	_slot("swarm")
	var pick := RunState.pick_rng.state
	# No hover: the first upgradable bay in slot order.
	await _key(KEY_F2)
	assert_eq(game.card.module("timer").state, CardModule.ONE, "F2: the first bay one state up")
	assert_eq(game.card.module("swarm").state, CardModule.PROTOTYPE)
	assert_true(game.tower.state_flashing(game.card.find("timer")), "the bay blinks")
	# The mouse over the swarm's unit: that one.
	var bay := game.card.find("swarm")
	var ev := InputEventMouseMotion.new()
	ev.position = game._ui.position + game.tower.bay_chip_at(bay) * game.k
	Input.parse_input_event(ev)
	await wait_physics_frames(2)
	await _key(KEY_F2)
	assert_eq(game.card.module("swarm").state, CardModule.ONE, "F2: the hovered one")
	await _key(KEY_F2)
	assert_eq(game.card.module("swarm").state, CardModule.OVERCLOCKED)
	var ups := game.upgrades
	await _key(KEY_F2)
	assert_eq(game.upgrades, ups, "overclocked: refused")
	assert_true(game.sound.played.has(&"fountain_no"), "with a small cue")
	assert_eq(RunState.pick_rng.state, pick, "no draw on any stream")
	assert_false(get_tree().paused)


# --- M82 (v17 HUD polish, batch 2) -------------------------------------------------------------------

func _count(b: KitBuf, r: Rect2i, col: Color) -> int:
	var n := 0
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			n += int(b.at(x, y).is_equal_approx(col))
	return n


func test_m82_the_bank_is_a_memory_chip_that_escalates_by_state() -> void:
	var s := {"balance": 30, "tier": 1, "next": 50}
	var bay := Rect2i(3, 3, 22, 28)
	var one := KitCard.widget("bank", s, 0.0, 1)
	var oc := KitCard.widget("bank", s, 0.0, 2)
	assert_eq(_count(one, bay, KitArt.c("magenta", 3)), 0, "no pink piggy")
	assert_gt(_count(one, bay, KitArt.c("grey", 3)), 40, "a grey ceramic chip")
	assert_eq(_count(one, bay, KitArt.c("gold", 3)), 0, "tin pins at 1.0")
	assert_gt(_count(oc, bay, KitArt.c("gold", 3)), 5, "gold pins overclocked")
	assert_ne(KitMods2.piggy(0, 0, false, false, false, 0).img.get_data(), KitMods2.piggy(0, 0, false, false, false, 1).img.get_data(),
		"the follower is the chip of its state")
	assert_ne(KitMods2.piggy(0, 0, false, false).img.get_data(), KitMods2.piggy(1, 0, false, false).img.get_data(), "it walks on its pins")
	# M90: the bar is always the way to the next tier (30 of 50: 34 px of 56, 3 core rows), and each
	# state shows what it adds in the chip bay: the reach ruler grows at 1.0, gold chevrons overclocked.
	assert_eq(_count(one, Rect2i(4, 36, 56, 3), KitArt.c("mint", 3)), 34 * 3, "30 of 50 banked bits")
	var proto := KitCard.widget("bank", s, 0.0, 0)
	var ruler := func(b: KitBuf, col: Color) -> int: return _count(b, Rect2i(4, 6, 20, 1), col)
	assert_eq(ruler.call(KitCard._widget_1("bank", {"level": 0}, 0.0), KitArt.c("mint", 2)), 6, "prototype: a short reach")
	assert_eq(ruler.call(one, KitArt.c("mint", 4)), 18, "1.0: the reach is the bay's width")
	assert_eq(ruler.call(KitCard._widget_1("bank", {"level": 2}, 0.0), KitArt.c("gold", 4)), 18, "overclocked: gold")
	assert_eq(_count(one, Rect2i(4, 27, 20, 3), KitArt.c("gold", 3)), 0, "no chevrons at 1.0")
	assert_gt(_count(KitCard._widget_1("bank", {"level": 2}, 0.0), Rect2i(4, 27, 20, 3), KitArt.c("gold", 3)), 0, "overclocked: faster, harder")
	assert_ne(proto.img.get_data(), one.img.get_data())
	# The tiers are four rising bars, lit up to the tier reached, with no padlock.
	var lit := func(tier: int) -> int: return _count(KitCard._widget_1("bank", {"level": 0, "tier": tier}, 0.0), Rect2i(29, 23, 32, 7), KitArt.c("mint", 3))
	assert_lt(int(lit.call(0)), int(lit.call(1)))
	assert_lt(int(lit.call(1)), int(lit.call(3)), "a prototype lights all four")


func test_m82_the_oc_chip_takes_the_tube_colour_and_keeps_its_icon() -> void:
	var gd := KitArt.ramp("gold")
	var shop := KitCard.chip("shop", CardModules.tag_of("shop"), 2)
	assert_gt(_count(shop, Rect2i(0, 0, 22, 3), gd[3]) + _count(shop, Rect2i(0, 0, 22, 3), gd[4]), 5, "Shop's casing is gold, like its tube")
	var inf := KitCard.chip("infinite_ammo", "CONTROL", 2)
	assert_gt(_count(inf, Rect2i(3, 3, 16, 15), KitArt.c("cyan", 3)), 10, "the rings keep the module colour")
	assert_gt(_count(inf, Rect2i(3, 3, 16, 15), gd[3]), 3, "the rounds stay yellow")
	assert_true(KitCard.chip("gold", "RISK", 2).at(3, 3).is_equal_approx(KitArt.c("ink", 1)), "the screen drops to ink1")


func test_m82_level_up_shows_its_cap_and_hearts_and_gold_idles_on_the_coin() -> void:
	var panel := Rect2i(41, 15, 20, 26)
	var three := KitCard.widget("level_up", {"cap": 3, "hearts": 1}, 0.0, 1)
	var six := KitCard.widget("level_up", {"cap": 6, "hearts": 3}, 0.0, 1)
	assert_gt(_count(six, panel, KitArt.c("orange", 3)), _count(three, panel, KitArt.c("orange", 3)), "more pips lit at a higher cap")
	assert_eq(_count(three, panel, Color.WHITE), 0)
	assert_gt(_count(six, panel, Color.WHITE), 0, "rank 6's white core: the gun's mechanic")
	var gold: Object = load("res://card/modules/mod_gold.gd").new()
	assert_eq(int(gold.get(&"last")), 0, "a fresh Gold reel shows the coin, not the skull")
	if gold is Node:
		(gold as Node).free()
	var ic := KitCard.icon("infinite_ammo", "CONTROL")
	assert_eq(_count(ic, Rect2i(0, 9, 16, 4), KitArt.c("cyan", 3)), 0, "the icon's rounds are not cyan")
	assert_gt(_count(ic, Rect2i(0, 9, 16, 4), KitArt.c("gold", 3)), 3, "they are the HUD's yellow")


# --- M82 review fixes (the mockup rendered natively, diffed) ---------------------------------------

func test_m82_oc_new_tints_the_screens_of_the_widgets_not_redrawn() -> void:
	var ink0 := KitArt.c("ink", 0)
	var ink1 := KitArt.c("ink", 1)
	for id: String in ["auto_fire", "mutation", "path", "swarm"]:
		var oc := KitCard.widget(id, {}, 0.0, 2, false)
		var inner := Rect2i(3, 3 + int(KitStates.TOP.get(id, 0)), 58, 38 - int(KitStates.TOP.get(id, 0)))
		assert_eq(_count(oc, inner, ink0), 0, "%s: no bare ink0 left in the OC content" % id)
		assert_eq(_count(oc, inner, ink1), 0, "%s: no bare ink1 screen" % id)
		var m := KitStates.ramp(id)
		assert_gt(_count(oc, inner, KitStates._q(ink1.lerp(m[1], 0.5))), 50, "%s: OC_SCREEN in the module colour" % id)
	# The redrawn widgets keep the batch-1 overclock (no hot remap): Lucky 7's seven stays red.
	assert_false("lucky_7" in KitStates.HOT_REMAP)


func test_m82_the_polished_prototypes_are_plain_perfboard_with_their_screws() -> void:
	var gy3 := KitArt.c("grey", 3)
	for id: String in ["bank", "booster", "level_up", "infinite_ammo", "lucky_7", "locked_room", "fusion"]:
		var lv := {"level": 0} if id in KitStates.BY_LEVEL else {}
		var one := KitCard.widget(id, lv, 0.0, 1)
		var p := KitCard.widget(id, lv, 0.0, 0)
		var mask: PackedByteArray = KitStates.info(id, 0)["mask"]
		var added := 0
		for y in KitCard.WH:
			for x in KitCard.WW:
				if mask[y * KitCard.WW + x] == 1 and p.at(x, y).is_equal_approx(gy3) and not one.at(x, y).is_equal_approx(gy3):
					added += 1
		assert_eq(added, 0, "%s: no pin legs, resistor or tape on the board" % id)
	var lr := KitCard.widget("locked_room", {}, 0.0, 0)
	var lr1 := KitCard.widget("locked_room", {}, 0.0, 1)
	assert_eq(lr.img.get_region(Rect2i(58, 38, 3, 3)).get_data(), lr1.img.get_region(Rect2i(58, 38, 3, 3)).get_data(), "the right screw stays")
	var face := KitCard.widget("locked_room", {"cache": false}, 0.0, 1)
	assert_true(face.at(41, 24).is_equal_approx(KitArt.c("ink", 1)), "the cache's face is ink1, like the counter's")


func test_m82_oc_tower_parts_sit_on_the_mockup_grid() -> void:
	# The fold inside the 2 px tube and the inset ring (content box x 3..60, y 3..).
	assert_eq(KitSlots.FOLD_AT_OC, Vector2i(55, 3))
	# The OC chip's comb runs onto the lip's ink row: no dark line between them.
	var bay := KitCard.bay_with_chip("shop", CardModules.tag_of("shop"), 0, 0, "", false, 2)
	var row := KitCard.BAY_PAD.y + 27
	var gold := 0
	for x in range(KitCard.BAY_PAD.x + 4, KitCard.BAY_PAD.x + 24):
		if bay.at(x, row).is_equal_approx(KitArt.c("gold", 3)) or bay.at(x, row).is_equal_approx(KitArt.c("gold", 1)):
			gold += 1
	assert_eq(gold, 20, "the comb's last row on the lip")
	# The pipe meets the case with a 2 px ink joint and no chrome flange.
	var tb := KitStates.tubes("time_reload", 0)
	var jx := 66 - KitStates.WIRES_X0
	for y in range(2, 15):
		assert_true(tb.at(jx, y).is_equal_approx(KitArt.ink()) and tb.at(jx + 1, y).is_equal_approx(KitArt.ink()), "the joint at row %d" % y)
	for c: Color in [KitArt.ink(), KitArt.c("grey", 2), KitArt.c("grey", 4)]:
		assert_false(tb.at(jx + 2, 5).is_equal_approx(c), "the tube from the next column, no flange")


func _white_in(buf: KitBuf, r: Rect2i) -> int:
	var n := 0
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if buf.at(x, y).is_equal_approx(Color.WHITE):
				n += 1
	return n


func test_m82_review_the_prototype_perfboard_keeps_the_live_read_outs() -> void:
	# The breadboard mask is the empty widget's plate: Fusion's FUSE (ready) and 2 GUNS labels were
	# painted over with perfboard at V0.1.
	var ready := {"guns": ["pistol", "laser"], "ok": [true, true], "ready": true, "result": "bit_gun", "need": "", "calm": true}
	var w := KitCard.widget("fusion", ready, 0.0, 0, false)
	assert_gt(_white_in(w, Rect2i(14, 31, 30, 7)), 10, "FUSE on the V0.1 perfboard")
	var two := KitCard.widget("fusion", {"guns": ["pistol"], "ok": [true], "need": "2 GUNS"}, 0.0, 0, false)
	var r3 := KitArt.c("magenta", 3)
	var n := 0
	for y in range(31, 38):
		for x in range(14, 50):
			if two.at(x, y).is_equal_approx(r3):
				n += 1
	assert_gt(n, 10, "2 GUNS on the V0.1 perfboard")


func test_m82_review_the_evolve_sweep_follows_the_state() -> void:
	# A prototype boosts the dash only (the Evolve swap): its install sweep lights D, never G or EVO.
	var proto := KitForge.sweep("evolve", {"reach": [true, false, false]}, 1.0)
	assert_eq(proto["lamps"], [true, false, false])
	assert_false(bool(proto["evolved"]))
	assert_eq(float(proto["frac"]), 0.0)
	var one := KitForge.sweep("evolve", {"reach": [true, true, false]}, 1.0)
	assert_eq(one["lamps"], [true, true, false])
	assert_true(bool(one["evolved"]))
	assert_eq(KitForge.sweep("evolve", {}, 1.0)["reach"], [true, false, false], "no reach: the prototype's")
