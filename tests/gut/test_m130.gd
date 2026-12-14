extends GutTest
## M130 (owner picks 2026-12-14): the MAGNET module (LOOT) and its four secret pairs POLARITY (Grapple),
## COLD STORAGE (Bank), LIGHTNING ROD (Parry) and SCRAPYARD (Crates). Every test here fails on the M129
## tree (no "magnet" module, no such CardCombos names, no hooks in Bank, Parry or Crates).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m130_check/runs.jsonl"
const DT := 1.0 / 60.0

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


func _boot() -> void:
	CardGame.next_stage_no = 1
	CardGame.next_seed = 7
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true
	game.legend_show.manual = true
	await _kill_all()
	_clear_floor()
	await wait_physics_frames(1)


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
				h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position, &""))
		await wait_physics_frames(4)
	for p in get_tree().get_nodes_in_group(&"enemy_projectile"):
		p.queue_free()
	await wait_physics_frames(1)


func _clear_floor() -> void:
	for p in get_tree().get_nodes_in_group(&"pickup"):
		p.get_parent().remove_child(p)
		p.queue_free()


func _slot(id: String, bay: int, state := 0) -> CardModule:
	assert_true(game.card.slot_in(id, bay, state), "slot %s in bay %d" % [id, bay])
	return game.card.module(id)


func _me() -> Vector2:
	return game.player.global_position


## A direction from the player along which `dist` px of floor is clear of walls (the room's middle).
func _clear_dir(dist: float) -> Vector2:
	var space := game.player.get_world_2d().direct_space_state
	for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP, Vector2(1, 1).normalized(), Vector2(-1, 1).normalized()]:
		var to := _me() + d * dist
		if StageRoom.floor_rect().grow(-20.0).has_point(to) and space.intersect_ray(PhysicsRayQueryParameters2D.create(_me(), to, Tuning.LAYER_WORLD)).is_empty():
			return d
	return Vector2.ZERO


## A pickup `off` from the player (a bit, or `what` &"heal").
func _drop(off: Vector2, what: StringName = &"gem") -> Pickup:
	var before := get_tree().get_nodes_in_group(&"pickup").size()
	game._drop(what, _me() + off)
	await wait_physics_frames(1)
	var nodes := get_tree().get_nodes_in_group(&"pickup")
	assert_eq(nodes.size(), before + 1, "the pickup lies on the floor")
	return nodes[nodes.size() - 1] as Pickup


func _shot(off: Vector2, vel: Vector2) -> Node2D:
	var p := RunState.spawn(Shooter.PROJECTILE, _me() + off, {&"kind": &"enemy_projectile", &"faction": &"enemy",
		&"velocity": vel, &"damage": 1.0, &"origin": _me() + off * 4.0}) as Node2D
	await wait_physics_frames(1)
	return p


func _foe(off: Vector2) -> Node2D:
	var foe := CardFoes.spawn("trojan", _me() + off) as Node2D
	await wait_physics_frames(2)
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	foe.global_position = _me() + off
	var h := Component.find(foe, Health) as Health
	h.min_max_hp = 40.0
	h.hp_ratio = 1.0
	return foe


func _hp(foe: Node) -> float:
	return (Component.find(foe, Health) as Health).hp()


func _gone(n: Variant) -> bool:
	return not is_instance_valid(n) or (n as Node).is_queued_for_deletion()


# --- 1. the module and the table ----------------------------------------------------------------

func test_the_magnet_is_a_loot_module_with_teeth_art_and_three_widgets() -> void:
	assert_true(CardModules.has("magnet"))
	assert_eq(CardModules.tag_of("magnet"), "LOOT")
	assert_eq(CardModules.title_of("magnet"), "Magnet")
	assert_eq(CardCombos.edge_colours("magnet"), ["mint", "violet"] as Array[String])
	assert_true(KitStates.COLOUR.has("magnet") and KitStates.PLATES.has("magnet") and "magnet" in KitStates.BY_LEVEL)
	assert_gt(KitCard.icon("magnet", "LOOT").count(), 40, "its icon draws")
	var a := KitCard.widget("magnet", {"n": 3, "pull": true}, 0.2, 0).img.get_data()
	var b := KitCard.widget("magnet", {"n": 3, "pull": true}, 0.2, 1).img.get_data()
	var c := KitCard.widget("magnet", {"n": 3, "pull": true}, 0.2, 2).img.get_data()
	assert_ne(a, b)
	assert_ne(b, c)
	# 1.0's bend lamp turns the other way under LIGHTNING ROD; the counter reads the bits.
	assert_ne(KitCard.widget("magnet", {"bend": true}, 0.0, 1).img.get_data(), KitCard.widget("magnet", {"bend": true, "rod": true}, 0.0, 1).img.get_data())
	assert_ne(KitCard.widget("magnet", {"n": 1}, 0.0, 1).img.get_data(), KitCard.widget("magnet", {"n": 7}, 0.0, 1).img.get_data())


func test_the_four_pairs_are_in_the_table_with_a_line_a_source_and_a_glyph() -> void:
	var pairs := {CardCombos.POLARITY: "grapple", CardCombos.COLD_STORAGE: "bank", CardCombos.LIGHTNING_ROD: "parry",
		CardCombos.SCRAPYARD: "crates"}
	for name: String in pairs:
		assert_eq(CardCombos.members(name), ["magnet", pairs[name]], name)
		assert_true(CardCombos.DESC.has(name) and String(CardCombos.DESC[name]).length() <= 22, "%s's line" % name)
		assert_eq(CardCombos.source(name), "magnet")
		assert_true(KitRoute.GLYPHS.has(name), "%s has a glyph" % name)
		assert_true(name in CardCombos.formed(["magnet", "", "", pairs[name]]), "%s works card-wide" % name)
		assert_false(name in CardCombos.formed(["magnet", "", "", ""]), "%s needs both" % name)
	assert_eq(CardCombos.TABLE.size(), 46)   # M138.2: MUTAGEN, GUN DOG, BLOWBACK, CTRL+Z; M138: QUANTIZE; M137.2: CLICK TO HOOK, COPY PASTE, IN TIME; M137.1: STRATEGY SQUAD folded into STRATEGY MODE; M137: HOTFIX; M134.1: PIGGYBACK's second row (Bank + Level-up)   # M132.5: SHORT CIRCUIT parked; M132.2: JUMPER gone; M132: COOLANT, RED HOT; M131: SHORT CIRCUIT


# --- 2. the pull ------------------------------------------------------------------------------------

func test_a_bit_across_the_room_flies_in_and_is_taken() -> void:
	await _boot()
	var d := _clear_dir(260.0)
	assert_ne(d, Vector2.ZERO, "a clear line in the room")
	var p := await _drop(d * 260.0)
	await wait_physics_frames(30)
	assert_false(_gone(p), "without the magnet a bit that far stays on the floor")
	var m := _slot("magnet", 0)
	var bits := game.bits
	await wait_physics_frames(40)
	assert_true(_gone(p), "the magnet brought it")
	assert_eq(game.bits, bits + 1)
	assert_eq(int(m.get(&"far_bits")), 1, "pulled from across the room")


func test_a_heart_waits_while_the_hearts_are_full() -> void:
	await _boot()
	var d := _clear_dir(220.0)
	_slot("magnet", 0)
	var h := Component.find(game.player, Health) as Health
	h.hp_ratio = 1.0
	var heart := await _drop(d * 220.0, &"heal")
	await wait_physics_frames(30)
	assert_false(_gone(heart), "a full player's heart stays")
	h.hp_ratio = 0.5
	assert_lt(h.hp(), h.max_hp())
	await wait_physics_frames(40)
	assert_true(_gone(heart), "hurt: it comes")


func test_an_eject_drops_what_it_carries_and_keeps_what_it_gave() -> void:
	await _boot()
	var d := _clear_dir(300.0)
	var m := _slot("magnet", 0)
	var first := await _drop(d * 300.0)
	await wait_physics_frames(40)
	assert_true(_gone(first))
	var bits := game.bits
	var p := await _drop(d * 300.0)
	await wait_physics_frames(3)
	assert_true(bool(m.call(&"carries", p)), "on its way")
	game.card.eject(0)
	assert_eq(p.process_mode, Node.PROCESS_MODE_INHERIT, "let go: its own pull wakes")
	var at := p.global_position
	await wait_physics_frames(30)
	assert_false(_gone(p), "nothing pulls it any more")
	assert_true(p.global_position.distance_to(at) < 1.0)
	assert_eq(game.bits, bits, "the bit it brought stays in the wallet")


func test_evolved_it_drags_the_floor_guns_to_the_feet() -> void:
	await _boot()
	var d := _clear_dir(260.0)
	var m := _slot("magnet", 0, CardModule.OVERCLOCKED)
	game.floor_guns.place("shotgun", game.here(), _me() + d * 260.0)
	await wait_physics_frames(20)
	var spot := Vector2(game.floor_guns.guns[0]["spot"])
	assert_gt(spot.distance_to(_me()), 200.0, "not evolved: the gun stays")
	m.set_evolved(true)
	await wait_physics_frames(40)
	spot = Vector2(game.floor_guns.guns[0]["spot"])
	assert_lt(spot.distance_to(_me()), Tuning.card_gun_floor_reach, "at the feet: E takes it")
	assert_eq(int(m.get(&"guns_dragged")), 1)


# --- 3. the states ----------------------------------------------------------------------------------

func test_from_1_0_a_shot_coming_at_the_player_bends_away() -> void:
	await _boot()
	var m := _slot("magnet", 0)
	var s := await _shot(Vector2(-90, -12), Vector2(400, 40))
	var v0: Vector2 = s.get(&"velocity")
	m.tick(DT)
	assert_eq(Vector2(s.get(&"velocity")), v0, "a prototype bends nothing")
	m.upgrade()
	var to := _me() - s.global_position
	var before := absf(v0.angle_to(to))
	m.tick(DT)
	var v1: Vector2 = s.get(&"velocity")
	assert_gt(absf(v1.angle_to(to)), before + 0.005, "turned away from the player")
	assert_lt(absf(v1.angle_to(v0)), 0.1, "a nudge, not a wall")
	assert_eq(int(m.get(&"bent")), 1)


func test_overclocked_a_far_bit_circles_hits_and_is_taken() -> void:
	await _boot()
	var d := _clear_dir(300.0)
	var m := _slot("magnet", 0, CardModule.OVERCLOCKED)
	var foe := await _foe(Vector2(0, Tuning.card_magnet_orbit_r * 0.8))
	var hp := _hp(foe)
	var bits := game.bits
	var p := await _drop(d * 300.0)
	var circled := false
	for i in 120:
		await wait_physics_frames(1)
		if int(m.call(&"orbiting")) > 0:
			circled = true
		if _gone(p):
			break
	assert_true(circled, "it circled the player")
	assert_true(_gone(p), "then it was taken")
	assert_eq(game.bits, bits + 1)
	assert_lt(_hp(foe), hp, "the circling bit hit the enemy on its path")
	assert_eq(int(m.get(&"orbit_hits")), 1, "once an enemy a bit")


# --- 4. the pairs -----------------------------------------------------------------------------------

func test_polarity_the_hook_drags_pickups_and_shots_back() -> void:
	await _boot()
	var d := _clear_dir(320.0)
	var m := _slot("magnet", 0)
	var g := _slot("grapple", 1)
	assert_true(game.card.has_combo(CardCombos.POLARITY))
	(Component.find(game.player, Health) as Health).hp_ratio = 1.0
	var side := d.orthogonal() * 34.0
	var heart := await _drop(d * 200.0 + side, &"heal")   # a full player's heart: the magnet leaves it
	var shot := await _shot(d * 160.0 - side, d.orthogonal() * 2.0)
	assert_true(bool(g.call(&"throw", d)))
	for i in 90:
		await wait_physics_frames(1)
		if not is_instance_valid(g.get(&"hook")):
			break
	await wait_physics_frames(2)
	assert_true(_gone(heart), "the hook brought the heart in")
	assert_true(_gone(shot), "the shot it dragged is gone with it")
	assert_eq(int(m.get(&"polar_shots")), 1)
	assert_gte(int(m.get(&"polar")), 2)


func test_cold_storage_a_pulled_bit_banks_double() -> void:
	await _boot()
	var d := _clear_dir(300.0)
	_slot("magnet", 0)
	var bank := _slot("bank", 1)
	assert_true(game.card.has_combo(CardCombos.COLD_STORAGE))
	var bal := int(bank.get(&"balance"))
	var bits := game.bits
	var p := await _drop(d * 300.0)
	await wait_physics_frames(40)
	assert_true(_gone(p))
	assert_eq(int(bank.get(&"balance")), bal + Tuning.card_cold_bank, "one more bit in the bank")
	assert_eq(game.bits, bits + 1, "and the bit in the wallet")
	game.card.eject(1)
	var m := game.card.module("magnet")
	var before := int(m.get(&"cold"))
	var q := await _drop(d * 300.0)
	await wait_physics_frames(40)
	assert_true(_gone(q))
	assert_eq(int(m.get(&"cold")), before, "no bank, no double")


func test_lightning_rod_bends_shots_in_and_a_parry_returns_them() -> void:
	await _boot()
	var m := _slot("magnet", 0, CardModule.ONE)
	var parry := _slot("parry", 1)
	assert_true(game.card.has_combo(CardCombos.LIGHTNING_ROD))
	var s := await _shot(Vector2(-100, -14), Vector2(400, 30))
	var v0: Vector2 = s.get(&"velocity")
	var to := _me() - s.global_position
	m.tick(DT)
	var v1: Vector2 = s.get(&"velocity")
	assert_lt(absf(v1.angle_to(to)), absf(v0.angle_to(to)), "turned in, toward the player")
	assert_eq(m.call(&"rod_shots").size(), 1)
	parry.call(&"_success", null, _me())
	assert_true(_gone(s), "the parry sent it back")
	assert_eq(int(m.get(&"rod_returns")), 1)
	assert_gte(int(parry.get(&"returned")), 1)


func test_scrapyard_a_broken_crate_flies_in_pieces_that_hit() -> void:
	await _boot()
	var d := _clear_dir(260.0)
	var m := _slot("magnet", 0)
	var foe := await _foe(d * 130.0)
	var hp := _hp(foe)
	m.call(&"scrap", _me() + d * 260.0)
	assert_eq((m.get(&"pieces") as Array).size(), 0, "no Crates: no pieces")
	_slot("crates", 1)
	assert_true(game.card.has_combo(CardCombos.SCRAPYARD))
	m.call(&"scrap", _me() + d * 260.0)
	assert_eq((m.get(&"pieces") as Array).size(), Tuning.card_scrap_pieces)
	for i in 60:
		await wait_physics_frames(1)
		if (m.get(&"pieces") as Array).is_empty():
			break
	assert_true((m.get(&"pieces") as Array).is_empty(), "they reached the player")
	assert_almost_eq(_hp(foe), hp - Tuning.card_scrap_damage * Tuning.card_scrap_pieces, 0.01, "each piece hit it once")


func test_scrapyard_fires_from_a_crate_breaking() -> void:
	await _boot()
	var m := _slot("magnet", 0)
	var crates := _slot("crates", 1)
	var list: Array = crates.call(&"crates_of", game.room())
	if list.is_empty():
		list.append([3, 3, "bits", false])   # a room with no crate drawn: one by hand (break_at reads this list)
	crates.call(&"break_at", 0, _me() + Vector2(120, 0))
	assert_eq(int(m.get(&"scraps")), 1, "the crate flew to the player")


func test_in_play_the_room_bends_the_shots() -> void:
	await _boot()
	var m := _slot("magnet", 0, CardModule.ONE)
	var s := await _shot(Vector2(-140, -20), Vector2(220, 10))
	var v0: Vector2 = s.get(&"velocity")
	await wait_physics_frames(20)
	assert_eq(int(m.get(&"bent")), 1, "the physics ticks bend it")
	assert_ne(Vector2(s.get(&"velocity")), v0)
