extends GutTest
## M80 (PLAN 0.17, owner picks 2026-12-04): five more combos on touching bays: IDENTITY THEFT
## (Grapple + Champion), YEET (Grapple + Crates), PAY TO WIN (Bank + Shop), HIGH NOON (Quick-draw
## + Timer), PANIC ROOM (Locked room + Booster). Every test here fails on the M79b tree (89d283a:
## no such combos in CardCombos, no Champion.steal, no Crates.yeet / CrateThrow, no Bank debt or
## credit, no HIGH NOON window or Timer.add_par, no pack from the cache).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m80_check/runs.jsonl"

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


func after_each() -> void:
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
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


func _at(id: String, bay: int, state := 0) -> CardModule:
	assert_true(game.card.slot_in(id, bay, state), "slot %s in bay %d" % [id, bay])
	return game.card.module(id)


## A beetle at world point `at`, hard to kill, held still (its process off).
func _foe_at(at: Vector2, hp := 500.0) -> Node2D:
	var foe := CardFoes.spawn("beetle", at) as Node2D
	await wait_physics_frames(2)
	var h := Component.find(foe, Health) as Health
	h.base_max_hp = hp
	h.hp_ratio = 1.0
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	return foe


## The Champion module crowns the next enemy that comes in (as a fight room's first).
func _champion_at(champ: CardModule, at: Vector2) -> Node2D:
	champ.set(&"_want", 1)
	var foe := CardFoes.spawn("beetle", at) as Node2D
	await wait_physics_frames(2)
	assert_true(foe.has_meta(&"card_champion"), "a champion")
	var h := Component.find(foe, Health) as Health
	h.base_max_hp = 600.0
	h.hp_ratio = 1.0
	return foe


## A fight room (NORMAL, not the one shown), entered from its first door.
func _fight_room(skip: Array = []) -> StageRoom:
	for r in game.stage.rooms:
		if r.kind == StageRoom.NORMAL and r.index != game.current and not r.cleared and not (r.index in skip):
			game.enter_room(r.index, String(r.doors.keys()[0]))
			return r
	return null


## One standing crate of the Crates module, `tiles` to the right of the player (the room's list).
func _crate(cr: CardModule, tiles := 4) -> CardCrate:
	var p := Vector2i((game.player.global_position / Tuning.TILE).floor())
	(game.memo.get_or_add("crates", {}) as Dictionary)[game.current] = [[p.x + tiles, p.y, "", false]]
	cr.call(&"_show", game.room())
	var standing: Array = cr.call(&"standing")
	assert_eq(standing.size(), 1, "a crate stands")
	return standing[0] as CardCrate


func _hook_gone(gr: CardModule) -> void:
	for i in 60:
		if not is_instance_valid(gr.get(&"hook")):
			break
		await wait_physics_frames(2)


# --- the rule: touching bays ----------------------------------------------------------------------

## M89: the five pairs work card-wide. M95: the seams snap by colour (EDGES), not by pair: every
## module wears teeth on both edges.
func test_the_five_combos_work_card_wide_and_every_module_has_teeth() -> void:
	var pairs := {"IDENTITY THEFT": ["grapple", "champion", "BOUNTY HOOK"], "YEET": ["grapple", "crates", "SLINGSHOT"],
		"PAY TO WIN": ["bank", "shop", "INTEREST"], "HIGH NOON": ["quick_draw", "timer", "OVERTIME"],
		"PANIC ROOM": ["locked_room", "booster", "LOCKDOWN"]}
	for name: String in pairs.keys():
		var a := String(pairs[name][0])
		var b := String(pairs[name][1])
		var tag := String(pairs[name][2])
		assert_eq(CardCombos.members(name), [a, b], name)
		assert_true(name in CardCombos.formed([a, "gold", b, ""]), "%s works apart" % name)
		assert_false(name in CardCombos.formed([a, "", "", ""]), "%s needs both" % name)
		assert_eq(CardCombos.find([a, "", "", b]), [], "%s: bays 1 and 4 do not touch" % tag)
	assert_eq(CardCombos.TABLE.size(), 46)   # M138.2: MUTAGEN, GUN DOG, BLOWBACK, CTRL+Z; M138: QUANTIZE; M137.2: CLICK TO HOOK, COPY PASTE, IN TIME; M137.1: STRATEGY SQUAD folded into STRATEGY MODE; M137: HOTFIX; M134.1: PIGGYBACK's second row (Bank + Level-up); M132.5: SHORT CIRCUIT parked; M132.3: STRATEGY SQUAD for STRATEGY DECK; M132.2: JUMPER gone; M132: COOLANT, RED HOT; M131: SHORT CIRCUIT; M130: the Magnet's four pairs; M108: ONE CUT; M108.7: FOCUS (two rows); M109: ALPHA; M117.6: HIGH ROLLER, CHEATER; M128: STRATEGY MODE for STEP MODE and HOUSE EDGE; M128.1: STRATEGY DECK; M129: 9 pairs, STAMPEDE, BLADE DANCE
	for f: String in DirAccess.get_files_at("res://card/modules"):
		if f.begins_with("mod_") and f.ends_with(".gd"):
			var id := f.trim_prefix("mod_").trim_suffix(".gd")
			assert_eq(CardCombos.edge_colours(id).size(), 2, "%s wears teeth" % id)
			assert_true(CardCombos.EDGES.has(id), "%s has its two colours" % id)
	assert_eq(CardCombos.EDGES.size(), 35, "every module has teeth")


func test_the_hover_tag_names_the_new_combos() -> void:
	await _boot()
	await _kill_all()
	_at("anticipation", 0)
	_at("auto_fire", 1)
	_at("evolve", 2)
	assert_eq(game.tower.gap_names(0), ["RAPID LINK"], "M95: cyan over cyan")
	assert_eq(game.tower.gap_names(1), ["POWER LINK"], "red over red")
	assert_eq(game.card.links(), [true, true, false] as Array[bool])
	var glyphs := KitArt._small_glyphs()
	var names: Array[String] = [CardCombos.IDENTITY_THEFT, CardCombos.YEET, CardCombos.PAY_TO_WIN, CardCombos.HIGH_NOON, CardCombos.PANIC_ROOM]
	for row: Array in CardCombos.LINKS:   # M95: every link tag and readout is drawable
		names.append(String(row[0]))
		names.append(String(row[4]))
	for name: String in names:
		for ch in name:
			assert_true(ch == " " or glyphs.has(ch), "%s: the font has %s" % [name, ch])
		var tag := KitSlots.name_tag(name)
		assert_eq(tag.w, KitArt.text_width(name) + 5)


# --- IDENTITY THEFT -----------------------------------------------------------------------------------

func test_identity_theft_pulls_the_crown_off_card_wide() -> void:
	await _boot()
	await _kill_all()
	var gr := _at("grapple", 0)
	_at("booster", 1)
	var champ := _at("champion", 2)
	var foe := await _champion_at(champ, game.player.global_position + Vector2(150, -6))
	var h := Component.find(foe, Health) as Health
	assert_true(game.card.has_combo(CardCombos.IDENTITY_THEFT))
	var hp_max := h.max_hp()
	gr.set(&"cooldown", 0.0)
	assert_true(bool(gr.call(&"throw", (foe.global_position - game.player.global_position).normalized())))
	await _hook_gone(gr)
	assert_eq(int(gr.get(&"thefts")), 1, "IDENTITY THEFT")
	assert_false(foe.has_meta(&"card_champion"), "a common enemy now")
	assert_false(foe in (champ.call(&"champions") as Array))
	assert_almost_eq(h.max_hp(), hp_max / Tuning.card_champion_hp, 0.01, "a common enemy's HP")
	assert_eq(int(gr.get(&"pulls")), 1, "the hook then pulls it as a common one")
	var kit := foe.get_node(^"Kit") as KitActor
	assert_false(kit.crown, "its crown is gone...")
	assert_true(bool(champ.get(&"worn")))
	assert_true((game.player.get_node(^"Kit") as KitActor).crown, "...onto the player's head")
	assert_eq(int(champ.get(&"paid")), 0, "no bounty yet")
	assert_eq(game.combos_fired, 1, "its jumper fires from Grapple")
	assert_eq(game.card.boost("champion_bits"), 0.0, "M89: apart, no boost")
	game.card.move(2, 1)
	assert_eq(game.card.boost("champion_bits"), 0.0, "M95: no link (BOUNTY HOOK is gone)")


func test_the_crown_takes_the_next_hit_and_pays_the_bounty() -> void:
	await _boot()
	await _kill_all()
	_at("grapple", 0)
	var champ := _at("champion", 1, CardModule.ONE)
	var foe := await _champion_at(champ, game.player.global_position + Vector2(150, 0))
	assert_true(bool(champ.call(&"steal", foe)))
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	var foe2 := await _champion_at(champ, game.player.global_position + Vector2(-150, 0))
	foe2.process_mode = Node.PROCESS_MODE_DISABLED
	assert_false(bool(champ.call(&"steal", foe2)), "one crown at a time: a second champion is only hurt")
	assert_true(foe2.has_meta(&"card_champion"))
	var memo := game.memo["champion"] as Dictionary
	assert_eq(int(memo.get(game.current, 0)), 1, "the room's champion is spent at the steal")
	await wait_physics_frames(2)
	var pickups := get_tree().get_nodes_in_group(&"pickup").size()
	var bits0 := game.bits
	var info := DamageInfo.make(1.0, &"contact", &"enemy", game.player.global_position)
	assert_true(champ.guard_hit(info), "the hit knocks the crown off...")
	assert_false(bool(champ.get(&"worn")))
	assert_false((game.player.get_node(^"Kit") as KitActor).crown)
	assert_eq(int(champ.get(&"paid")), 1, "...and the bounty pays")
	assert_eq(int(champ.get(&"crowns_paid")), 1)
	assert_eq(int(champ.get(&"hearts")), 1, "1.0: the heart too")
	assert_eq(int(memo.get(game.current, 0)), 1, "counted once")
	await wait_physics_frames(3)
	assert_gte(get_tree().get_nodes_in_group(&"pickup").size() - pickups + game.bits - bits0, Tuning.card_champion_bits, "its bits drop")
	assert_false(champ.guard_hit(info), "no crown: the next hit is a hit")
	# The stolen enemy dying pays nothing more.
	(Component.find(foe, Health) as Health).kill(DamageInfo.make(999.0, &"projectile", &"player", foe.global_position))
	await wait_physics_frames(2)
	assert_eq(int(champ.get(&"paid")), 1)


func test_a_room_clear_cashes_the_crown_and_an_eject_takes_it_unpaid() -> void:
	await _boot()
	await _kill_all()
	_at("grapple", 0)
	var champ := _at("champion", 1)
	var foe := await _champion_at(champ, game.player.global_position + Vector2(150, 0))
	assert_true(bool(champ.call(&"steal", foe)))
	champ.on_room_cleared(game.room())
	assert_eq(int(champ.get(&"paid")), 1, "a room cleared with the crown on pays it")
	assert_false(bool(champ.get(&"worn")), "and the crown is cashed in")
	champ.on_room_cleared(game.room())
	assert_eq(int(champ.get(&"paid")), 1, "once")
	var foe2 := await _champion_at(champ, game.player.global_position + Vector2(-150, 0))
	assert_true(bool(champ.call(&"steal", foe2)))
	game.card.eject(1)
	assert_false((game.player.get_node(^"Kit") as KitActor).crown, "ejected: the crown goes...")
	assert_eq(int(champ.get(&"paid")), 1, "...unpaid")


# --- YEET -------------------------------------------------------------------------------------------

func test_yeet_throws_the_crate_along_the_pull_and_it_breaks_on_an_enemy_card_wide() -> void:
	await _boot()
	await _kill_all()
	var gr := _at("grapple", 0)
	_at("booster", 1)
	var cr := _at("crates", 2)
	var p0 := game.player.global_position
	var crate := _crate(cr)
	var from := p0 + Vector2(0, -6)
	assert_true(game.card.has_combo(CardCombos.YEET))
	game.player.global_position = p0
	await wait_physics_frames(2)
	var dir := (crate.position - from).normalized()
	var foe := await _foe_at(crate.position - dir * 7.0 * Tuning.TILE)
	var h := Component.find(foe, Health) as Health
	var hp := h.hp()
	var loot0 := RunState.loot_rng.state
	gr.set(&"cooldown", 0.0)
	assert_true(bool(gr.call(&"throw", dir)))
	for i in 30:
		if int(gr.get(&"yeets")) > 0:
			break
		await wait_physics_frames(1)
	assert_eq(int(gr.get(&"yeets")), 1, "YEET: the hook grabbed the crate")
	assert_eq(int(gr.get(&"zips")), 0, "no zip")
	assert_eq((cr.call(&"standing") as Array).size(), 0, "it left its tile")
	# M117.6: reeled in and held; a click throws it at the aim (here back the way the hook came).
	await _hook_gone(gr)
	assert_true(is_instance_valid(cr.get(&"held")), "M117.6: the player holds it")
	assert_eq((cr.call(&"in_air") as Array).size(), 0, "held, not thrown")
	var pin := game.player.get(&"input") as PlayerInput
	pin.fire = true
	pin.aim_dir = -dir
	cr.tick(1.0 / 60.0)
	pin.fire = false
	assert_eq((cr.call(&"in_air") as Array).size(), 1, "it flies")
	var t := (cr.call(&"in_air") as Array)[0] as CrateThrow
	assert_lt(t.dir.dot(dir), -0.99, "toward the aim")
	assert_eq(game.combos_fired, 1, "its jumper fires from Grapple")
	for i in 40:
		if int(cr.get(&"broken")) > 0:
			break
		await wait_physics_frames(2)
	assert_eq(int(cr.get(&"broken")), 1, "it broke")
	assert_eq(int(cr.get(&"thrown_hits")), 1, "on the enemy")
	assert_almost_eq(h.hp(), hp - Tuning.card_yeet_damage, 0.001, "which it hurt")
	# Its loot: the same luck draw on loot_rng as a crate shot open, spilled where it broke.
	var loot1 := RunState.loot_rng.state
	assert_ne(loot1, loot0, "the content is drawn as it breaks")
	RunState.loot_rng.state = loot0
	assert_eq(String(cr.call(&"content")), String(cr.get(&"last")), "exactly a normal crate's draw")
	assert_eq(RunState.loot_rng.state, loot1, "and nothing more")
	var list: Array = (game.memo["crates"] as Dictionary)[game.current]
	assert_true(bool(list[0][3]), "broken in the room's list")
	await wait_physics_frames(3)
	var near := 0
	for p in get_tree().get_nodes_in_group(&"pickup"):
		if (p as Node2D).global_position.distance_to(foe.global_position) < 90.0:
			near += 1
	assert_gt(near, 0, "the loot spills at the enemy")


func test_a_thrown_crate_breaks_at_a_wall_or_the_end_of_its_range() -> void:
	await _boot()
	await _kill_all()
	var gr := _at("grapple", 0)
	var cr := _at("crates", 1)
	var crate := _crate(cr)
	var held: Variant = gr.call(&"grab_crate", crate, Vector2(1, 0))
	assert_true(held is CrateThrow, "grabbed")
	gr.call(&"crate_arrived", held)   # M117.6: reeled in, held
	assert_true(bool(cr.call(&"throw_held", Vector2(-1, 0))), "thrown left")
	for i in 60:
		if int(cr.get(&"broken")) > 0:
			break
		await wait_physics_frames(2)
	assert_eq(int(cr.get(&"broken")), 1, "nothing on its way: it still breaks")
	assert_eq(int(cr.get(&"thrown_hits")), 0)
	assert_false(is_instance_valid(crate), "the crate left its tile for good")
	assert_true(bool(((game.memo["crates"] as Dictionary)[game.current] as Array)[0][3]), "broken in the room's list: it never stands again")


# --- coexistence of Grapple's three combos ----------------------------------------------------------

func test_fishing_bot_and_identity_theft_coexist_the_auto_hook_steals_the_crown() -> void:
	await _boot()
	await _kill_all()
	_at("auto_fire", 0)
	var gr := _at("grapple", 1)
	var champ := _at("champion", 2)
	assert_true(game.card.has_combo(CardCombos.FISHING_BOT) and game.card.has_combo(CardCombos.IDENTITY_THEFT))
	var foe := await _champion_at(champ, game.player.global_position + Vector2(160, -6))
	gr.set(&"_auto_left", 0.0)
	gr.set(&"cooldown", 0.0)
	await wait_physics_frames(2)
	assert_eq(int(gr.get(&"auto_throws")), 1, "FISHING BOT throws at the champion")
	await _hook_gone(gr)
	assert_eq(int(gr.get(&"thefts")), 1, "and the auto hook steals its crown")
	assert_true(bool(champ.get(&"worn")))
	assert_false(foe.has_meta(&"card_champion"))
	assert_eq(game.combos_fired, 2, "both jumpers fire")


func test_fishing_bot_and_yeet_coexist_the_auto_hook_throws_a_crate_in_its_way() -> void:
	await _boot()
	await _kill_all()
	var cr := _at("crates", 0)
	var gr := _at("grapple", 1)
	_at("auto_fire", 2)
	assert_true(game.card.has_combo(CardCombos.FISHING_BOT) and game.card.has_combo(CardCombos.YEET))
	var crate := _crate(cr, 3)
	var from := game.player.global_position + Vector2(0, -6)
	await _foe_at(crate.position + (crate.position - from).normalized() * 2.0 * Tuning.TILE)
	gr.set(&"_auto_left", 0.0)
	gr.set(&"cooldown", 0.0)
	for i in 30:
		if int(gr.get(&"yeets")) > 0:
			break
		await wait_physics_frames(1)
	assert_eq(int(gr.get(&"auto_throws")), 1, "FISHING BOT throws at the enemy")
	assert_eq(int(gr.get(&"yeets")), 1, "the crate in its way is grabbed (M117.6: then held)")
	assert_eq(game.combos_fired, 2)


# --- PAY TO WIN ---------------------------------------------------------------------------------------

func _wallet(n: int) -> void:
	game.quiet_bits = true
	game.bits = n
	game.quiet_bits = false


func test_pay_to_win_sells_on_credit_card_wide() -> void:
	await _boot()
	await _kill_all()
	var bank := _at("bank", 0)
	_at("booster", 1)
	var shop := _at("shop", 2)
	shop.call(&"_open")
	_wallet(4)
	assert_true(game.card.has_combo(CardCombos.PAY_TO_WIN))
	assert_eq(int(shop.call(&"credit")), Tuning.card_credit_limit)
	assert_true(bool(shop.call(&"can_buy", "reroll")))
	var price := int(shop.call(&"price", "reroll"))
	assert_true(bool(shop.call(&"buy", "reroll")), "PAY TO WIN: it sells anyway")
	assert_eq(game.bits, 0, "the wallet goes to 0...")
	assert_eq(int(bank.get(&"debt")), price - 4, "...the rest is the bank's debt")
	assert_eq(game.combos_fired, 1, "its jumper fires from the Shop")
	var ws := bank.widget_state()
	assert_eq(int(ws["debt"]), price - 4, "the widget's red bar")
	assert_eq(int(ws["limit"]), Tuning.card_credit_limit)
	assert_true(bool(bank.call(&"in_debt")), "the piggy is red and grumpy")
	# The credit limit.
	assert_false(bool(bank.call(&"borrow", Tuning.card_credit_limit)), "never past the limit")
	assert_true(bool(bank.call(&"borrow", Tuning.card_credit_limit - int(bank.get(&"debt")))))
	assert_eq(int(shop.call(&"credit")), 0)
	assert_false(bool(shop.call(&"can_buy", "reroll")), "maxed out: the wallet is short again")
	# Broken: what is owed stays owed, but no new credit.
	game.card.eject(2)   # M89: the Shop out (a move no longer breaks a pair)
	assert_false(game.card.has_combo(CardCombos.PAY_TO_WIN))
	assert_eq(int(bank.get(&"debt")), Tuning.card_credit_limit)
	assert_eq(int(bank.call(&"credit")), 0)


func test_gains_repay_the_debt_before_anything_is_banked() -> void:
	await _boot()
	await _kill_all()
	var bank := _at("bank", 0)
	_at("shop", 1)
	_wallet(0)
	assert_true(bool(bank.call(&"borrow", 6)))
	game.bits += 3
	assert_eq(int(bank.get(&"debt")), 3, "a gain repays first")
	assert_eq(game.bits, 0, "the whole gain went to the debt")
	assert_eq(int(bank.get(&"balance")), 0, "nothing banked while in debt")
	game.bits += 20
	assert_eq(int(bank.get(&"debt")), 0, "repaid")
	# M95: INTEREST (Bank snapped to Shop) is gone: the plain share.
	var banked := floori(17 * Tuning.card_bank_share + 0.0001)
	assert_eq(int(bank.get(&"balance")), banked, "only what is left after the debt is shared")
	assert_eq(game.bits, 20 - 3 - banked)
	assert_eq(int(bank.get(&"repaid")), 6)
	# A piggy kill's pay repays before it is banked.
	bank.set(&"balance", Tuning.card_bank_investor)
	assert_true(bool(bank.call(&"borrow", 1)))
	var fired := game.combos_fired
	bank.on_kill(null, DamageInfo.make(1.0, &"projectile", &"player", Vector2.ZERO, &"card_piggy"))
	assert_eq(int(bank.get(&"debt")), 0)
	assert_eq(int(bank.get(&"balance")), Tuning.card_bank_investor + Tuning.card_piggy_pay - 1)
	assert_gt(game.combos_fired, fired, "the jumper fires from the Bank")


func test_an_eject_in_debt_settles_it_and_nothing_goes_below_zero() -> void:
	await _boot()
	await _kill_all()
	var bank := _at("bank", 0)
	_at("shop", 1)
	_wallet(2)
	bank.set(&"balance", 3)
	assert_true(bool(bank.call(&"borrow", 6)))
	game.card.eject(0)
	assert_eq(int(bank.get(&"debt")), 0, "settled")
	assert_eq(int(bank.get(&"balance")), 0)
	assert_eq(game.bits, 0, "the balance, then the wallet down to 0; the rest written off")
	assert_eq(int(bank.get(&"paid_out")), 0, "nothing paid out")
	# A gain bigger than the wallet can never push it below 0 (the repay reads the wallet).
	var b2 := _at("bank", 0)
	assert_true(bool(b2.call(&"borrow", 5)))
	_wallet(0)
	b2.on_bits(4)
	assert_eq(int(b2.get(&"debt")), 5, "nothing in the wallet: nothing repaid")
	assert_eq(game.bits, 0)


# --- HIGH NOON ------------------------------------------------------------------------------------------

## M90: Quick-draw charges nothing any more: HIGH NOON opens the fight with a free boost.
func test_high_noon_opens_a_fight_with_a_free_boost_card_wide() -> void:
	await _boot()
	await _kill_all()
	assert_true(game.loadout().give(&"shotgun", 1))
	game.loadout().select_slot(0)
	var qd := _at("quick_draw", 0)
	_at("booster", 1)
	_at("timer", 2)
	assert_true(game.card.has_combo(CardCombos.HIGH_NOON))
	_fight_room()
	await wait_physics_frames(6)
	assert_eq(int(qd.get(&"noons")), 1, "HIGH NOON (M89: apart)")
	assert_true(bool(qd.call(&"boosting")), "the fight opens boosted, with no switch")
	assert_eq(int(qd.get(&"draws")), 0, "no switch was made")
	assert_true(bool(qd.call(&"high_noon")))
	assert_eq(game.combos_fired, 1, "its jumper fires from Timer")
	assert_almost_eq(float(qd.get(&"noon_until")) - RunState.game_time, Tuning.card_noon_s, 0.2)
	assert_almost_eq(float(qd.get(&"boost_left")), Tuning.card_noon_s, 0.2, "the window's seconds of boost")
	await wait_physics_frames(int(Tuning.card_noon_s * 60.0) + 10)
	assert_false(bool(qd.call(&"boosting")), "after it: a switch is needed again")
	assert_eq(int(qd.get(&"noons")), 1, "once a room")


func test_a_draw_shot_kill_adds_to_the_par_card_wide() -> void:
	await _boot()
	await _kill_all()
	var qd := _at("quick_draw", 0)
	_at("booster", 1)
	var timer := _at("timer", 2)
	_fight_room()
	await wait_physics_frames(6)
	assert_true(bool(timer.get(&"running")), "the clock runs")
	var shot := Node2D.new()
	shot.set_meta(&"card_draw", true)
	var plain := Node2D.new()
	var foes := _foes()
	assert_gte(foes.size(), 2)
	for f in foes:
		(Component.find(f, Health) as Health).kill(DamageInfo.make(999.0, &"projectile", &"player", (f as Node2D).global_position))
	var par := float(timer.get(&"par"))
	var left := float(timer.get(&"left"))
	assert_true(game.card.has_combo(CardCombos.HIGH_NOON))
	qd.on_shot_hit(plain, foes[1], Vector2.ZERO)
	assert_eq(float(timer.get(&"par")), par, "a plain shot's kill: nothing")
	qd.on_shot_hit(shot, foes[1], Vector2.ZERO)
	assert_almost_eq(float(timer.get(&"par")), par + Tuning.card_noon_par_s, 0.0001, "a draw-shot kill: +1 s of par")
	assert_almost_eq(float(timer.get(&"left")), left + Tuning.card_noon_par_s, 0.05, "and of time left")
	qd.on_shot_hit(shot, foes[1], Vector2.ZERO)
	assert_almost_eq(float(timer.get(&"par")), par + Tuning.card_noon_par_s, 0.0001, "once a kill")
	assert_eq(int(qd.get(&"noon_kills")), 1)
	assert_eq(game.combos_fired, 2, "HIGH NOON's full ring at the fight's start, then this kill (M89: apart)")
	shot.free()
	plain.free()


# --- PANIC ROOM -----------------------------------------------------------------------------------------

func _sealed_cache(lr: CardModule, skip: Array = []) -> StageRoom:
	var r := _fight_room(skip)
	await wait_physics_frames(4)
	assert_true(bool(lr.get(&"sealed")), "the room seals")
	await _kill_all()
	await wait_physics_frames(4)
	assert_true(bool(lr.call(&"cache_waits")), "its cache appears")
	return r


func test_panic_room_adds_a_pack_from_the_sealed_rooms_cache_card_wide() -> void:
	await _boot()
	await _kill_all()
	var lr := _at("locked_room", 0)
	_at("gold", 1)
	var bo := _at("booster", 2)
	var first := await _sealed_cache(lr)
	bo.set(&"packs", 0)
	assert_true(bool(lr.call(&"open_cache")))
	assert_eq(int(bo.get(&"packs")), Tuning.card_panic_packs, "M89: apart, a pack too")
	assert_eq(game.combos_fired, 1)
	game.card.eject(1)
	game.card.move(2, 1)   # [locked_room, booster, ""]
	assert_true(game.card.has_combo(CardCombos.PANIC_ROOM))
	await _sealed_cache(lr, [first.index])
	bo.set(&"packs", 0)
	var pick0 := RunState.pick_rng.state
	assert_true(bool(lr.call(&"open_cache")))
	assert_eq(int(bo.get(&"packs")), Tuning.card_panic_packs, "PANIC ROOM: a pack on the stack")
	assert_eq(int(lr.get(&"panic_packs")), Tuning.card_panic_packs * 2)
	assert_eq(RunState.pick_rng.state, pick0, "the pack draws nothing until it is opened")
	assert_eq(game.combos_fired, 2, "its jumper fires from Locked room")
	assert_eq(game.card.boost("pack_gauge"), 0.0, "M95: LOCKDOWN is gone")
	assert_true(game.card.has_combo("LOADER LINK"), "orange over orange: the colour link")
	assert_eq(lr.state, CardModule.PROTOTYPE, "at any state (no overclock needed)")
