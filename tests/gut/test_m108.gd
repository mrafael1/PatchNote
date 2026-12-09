extends GutTest
## M108 (owner 2026-12-09, the v21 modules mockup): the Katana and the Parry modules and their
## secret combo ONE CUT. Every test here fails on the M107 tree (no such modules in CardModules, no
## blade in CardGuns, no ONE CUT in CardCombos).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m108_check/runs.jsonl"
const DT := 1.0 / 60.0


## A boss's body for the parry: an "enemy" that says card_boss.
class FakeBoss:
	extends Node2D
	var card_boss := true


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
	CardGame.next_stage_no = 1
	CardGame.next_seed = seed_n
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true
	await _kill_all()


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


func _slot(id: String, bay: int, state := 0) -> CardModule:
	assert_true(game.card.slot_in(id, bay, state), "slot %s in bay %d" % [id, bay])
	return game.card.module(id)


func _me() -> Vector2:
	return game.player.global_position


func _aim(dir: Vector2) -> void:
	(game.player.get(&"input") as PlayerInput).aim_dir = dir


## A trojan (12 HP, slow) `off` from the player, frozen so it stays put.
func _foe(off: Vector2) -> Node2D:
	var foe := CardFoes.spawn("trojan", _me() + off) as Node2D
	await wait_physics_frames(2)
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	foe.global_position = _me() + off
	return foe


func _hp(foe: Node) -> float:
	return (Component.find(foe, Health) as Health).hp()


## An enemy shot `off` from the player flying along `vel`, fired from `origin`.
func _shot(off: Vector2, vel: Vector2, origin := Vector2.ZERO) -> Node2D:
	var p := RunState.spawn(Shooter.PROJECTILE, _me() + off, {&"kind": &"enemy_projectile", &"faction": &"enemy",
		&"velocity": vel, &"damage": 1.0, &"origin": origin if origin != Vector2.ZERO else _me() + off * 6.0}) as Node2D
	await wait_physics_frames(2)
	return p


func _enemy_shots() -> int:
	var n := 0
	for p in get_tree().get_nodes_in_group(&"enemy_projectile"):
		if not p.is_queued_for_deletion():
			n += 1
	return n


func _player_shots() -> Array[Node]:
	var out: Array[Node] = []
	for p in get_tree().get_nodes_in_group(&"player_projectile"):
		if not p.is_queued_for_deletion():
			out.append(p)
	return out


# --- the registry ----------------------------------------------------------------------------

func test_both_modules_are_registered_with_their_tags_teeth_and_combo() -> void:
	assert_true(CardModules.has("katana") and CardModules.has("parry"))
	assert_eq(CardModules.tag_of("katana"), "FORGE")
	assert_eq(CardModules.tag_of("parry"), "TIME")
	assert_eq(CardCombos.EDGES["katana"], ["red", "violet"])
	assert_eq(CardCombos.EDGES["parry"], ["violet", "cyan"])
	assert_eq(CardCombos.members(CardCombos.ONE_CUT), ["katana", "parry"])
	assert_true(CardCombos.ONE_CUT in CardCombos.formed(["parry", "gold", "katana"]), "card-wide: both slotted, anywhere")
	assert_false(CardCombos.ONE_CUT in CardCombos.formed(["parry", "gold"]))
	assert_lte(String(CardCombos.DESC[CardCombos.ONE_CUT]).length(), 22)
	assert_eq(String(CardCombos.SOURCE[CardCombos.ONE_CUT]), "parry")
	# The blade is a weapon the pool never deals.
	assert_not_null(WeaponDB.get_weapon(&"katana"))
	assert_false("katana" in CardGuns.POOL, "never a drop")
	for id: String in ["katana", "parry"]:
		assert_true(id in CardModules.ids(), "%s is in the offer pool's list" % id)
		assert_gt(KitCard.icon(id, CardModules.tag_of(id)).count(), 20, "%s has its icon" % id)


func test_the_offer_can_bring_them() -> void:
	await _boot()
	var seen := {}
	var offers := CardOffers.new()
	for i in 40:
		seen[String(offers.debug_next(game.card).get("id", ""))] = true
	assert_true(seen.has("katana") and seen.has("parry"))


# --- Katana ------------------------------------------------------------------------------------

func test_katana_takes_the_slot_in_hand_and_an_eject_gives_the_gun_back() -> void:
	await _boot()
	var lo := game.loadout()
	var gun := lo.current()
	assert_eq(String(gun.def.id), "pistol")
	var m := _slot("katana", 0)
	assert_true(CardGuns.is_blade(lo.current()), "the blade is in hand")
	assert_eq(lo.slots.size(), 1)
	assert_eq(m.get(&"stored"), gun, "the gun is stored in the module")
	assert_eq(game.tower.card(0)["blade"], 0, "the blade's card shows the string, at rest")
	assert_eq(game.tower.card(0)["max_rounds"], 0, "no magazine")
	lo.upgrade(&"katana")
	lo.upgrade(&"katana")
	assert_eq(lo.current().rank, 3, "it ranks like a gun")
	game.card.eject(0)
	assert_eq(lo.current(), gun, "the gun is back")
	assert_eq(lo.slots.size(), 1)
	# Slotted again: the blade kept its rank.
	_slot("katana", 0)
	assert_true(CardGuns.is_blade(lo.current()))
	assert_eq(lo.current().rank, 3)


func test_the_blade_never_fires_and_has_no_magazine() -> void:
	await _boot()
	_slot("katana", 0)
	var lo := game.loadout()
	await wait_physics_frames(3)
	assert_false(lo.current().has_magazine(), "lend_magazines skips the blade")
	assert_false(lo.try_fire(Vector2.RIGHT), "Loadout never fires it")
	await wait_physics_frames(2)
	assert_eq(_player_shots().size(), 0)


func test_the_string_two_cuts_then_a_wide_finisher() -> void:
	await _boot()
	var m := _slot("katana", 0)
	var front := await _foe(Vector2(60, 0))
	var side := await _foe(Vector2(60, 0).rotated(deg_to_rad(-70.0)))   # 70 degrees off: outside a cut's cone, inside the finisher's
	var back := await _foe(Vector2(-60, 0))
	var far := await _foe(Vector2(Tuning.card_katana_reach + 60.0, 0))
	var base := float(game.loadout().current().value(&"damage"))
	assert_eq(m.call(&"swing", Vector2.RIGHT), 1)
	assert_almost_eq(_hp(front), Tuning.tank_hp - base, 0.01)
	assert_eq(int(m.get(&"shown")), 1)
	assert_eq(game.tower.card(0)["blade"], 1, "the card's tray lights the first cut")
	m.call(&"swing", Vector2.RIGHT)
	assert_almost_eq(_hp(front), Tuning.tank_hp - base * 2.0, 0.01)
	assert_almost_eq(_hp(side), Tuning.tank_hp, 0.01, "the cuts miss what stands at 70 degrees")
	assert_eq(m.call(&"swing", Vector2.RIGHT), 2, "the finisher is wide")
	assert_almost_eq(_hp(front), Tuning.tank_hp - base * (2.0 + Tuning.card_katana_finisher), 0.01)
	assert_almost_eq(_hp(side), Tuning.tank_hp - base * Tuning.card_katana_finisher, 0.01)
	assert_almost_eq(_hp(back), Tuning.tank_hp, 0.01, "never behind")
	assert_almost_eq(_hp(far), Tuning.tank_hp, 0.01, "never past its reach")
	assert_eq(int(m.get(&"step")), 0, "the string starts again")
	assert_eq(int(m.get(&"shown")), 3)
	assert_eq(_player_shots().size(), 0, "the prototype throws no wave")


func test_fire_swings_at_the_blade_s_own_pace_and_the_string_breaks() -> void:
	await _boot()
	var m := _slot("katana", 0)
	m.set(&"held", true)
	_aim(Vector2.RIGHT)
	m.call(&"blade_tick", DT)
	assert_eq(int(m.get(&"swings")), 1)
	m.call(&"blade_tick", DT)
	assert_eq(int(m.get(&"swings")), 1, "the blade's cooldown runs")
	game.loadout().current().ready_in = 0.0
	_aim(Vector2.RIGHT)
	m.call(&"blade_tick", DT)
	assert_eq(int(m.get(&"swings")), 2)
	m.set(&"held", false)
	m.call(&"blade_tick", Tuning.card_katana_string_s + 2.0)
	assert_eq(int(m.get(&"step")), 0, "a pause breaks the string")
	assert_eq(int(m.get(&"shown")), 0)
	# The other weapon in hand: no swing.
	game.hand_gun("revolver", null, _me())
	game.loadout().select_slot(1)
	m.set(&"held", true)
	_aim(Vector2.RIGHT)
	m.call(&"blade_tick", DT)
	assert_eq(int(m.get(&"swings")), 2)


func test_rank_makes_the_blade_hit_harder_and_swing_faster() -> void:
	await _boot()
	var m := _slot("katana", 0)
	var d1 := float(m.call(&"cut_damage", 0))
	var s1 := float(m.call(&"swing_s"))
	for i in 4:
		game.loadout().upgrade(&"katana")
	assert_eq(game.loadout().current().rank, 5)
	assert_gt(float(m.call(&"cut_damage", 0)), d1)
	assert_lt(float(m.call(&"swing_s")), s1)


func test_level_up_overclocked_stops_the_blade_at_rank_5() -> void:
	await _boot()
	_slot("katana", 0)
	var lv := _slot("level_up", 1, CardModule.OVERCLOCKED)
	var lo := game.loadout()
	assert_eq(lo.rank_cap, Tuning.card_rank_cap + Tuning.card_level_cap_bonus)
	assert_eq(lv.call(&"open_slots"), [0], "the blade ranks like a gun")
	lo.current().set_rank(Tuning.card_rank_cap)
	assert_eq(lv.call(&"open_slots"), [], "no rank 6 for the blade")


func test_the_lethal_dash_is_the_1_0_state_s() -> void:
	await _boot()
	var m := _slot("katana", 0, CardModule.PROTOTYPE)
	var foe := await _foe(Vector2(70, 0))
	var dasher := Component.find(game.player, Dasher) as Dasher
	assert_true(dasher.try_dash(Vector2.RIGHT))
	await wait_physics_frames(16)
	assert_eq(int(m.get(&"dash_cuts")), 0, "the prototype's dash cuts nothing")
	assert_almost_eq(_hp(foe), Tuning.tank_hp, 0.01)
	m.upgrade()
	game.player.global_position = foe.global_position + Vector2(-70, 0)
	dasher.set(&"_cooldown_left", 0.0)
	await wait_physics_frames(2)
	assert_true(dasher.try_dash(Vector2.RIGHT))
	await wait_physics_frames(16)
	assert_eq(int(m.get(&"dash_cuts")), 1, "once a dash")
	assert_almost_eq(_hp(foe), Tuning.tank_hp - float(game.loadout().current().value(&"damage")) * Tuning.card_katana_dash_mult, 0.01)
	assert_gt(_me().x, foe.global_position.x, "the dash went through it")


func test_the_lethal_dash_runs_along_teleport_s_blink() -> void:
	await _boot()
	var m := _slot("katana", 0, CardModule.ONE)
	var tele := _slot("teleport", 1)
	var foe := await _foe(Vector2(70, 0))
	assert_true(bool(tele.call(&"blink", Vector2.RIGHT)))
	await wait_physics_frames(2)
	assert_eq(int(m.get(&"dash_cuts")), 1)
	assert_lt(_hp(foe), Tuning.tank_hp)


func test_overclocked_each_swing_throws_a_wave_that_the_slot_s_mods_ride() -> void:
	await _boot()
	var m := _slot("katana", 0, CardModule.ONE)
	m.call(&"swing", Vector2.RIGHT)
	await wait_physics_frames(2)
	assert_eq(_player_shots().size(), 0, "1.0: no wave")
	m.upgrade()
	game.loadout().current().ready_in = 0.0
	m.call(&"swing", Vector2.RIGHT)
	await wait_physics_frames(2)
	assert_eq(int(m.get(&"waves")), 1)
	var shots := _player_shots()
	assert_eq(shots.size(), 1)
	var wave := shots[0]
	assert_eq(String(wave.get_meta(&"card_src", "")), "katana", "the wave is the blade's shot (bullet mods ride it)")
	assert_eq(CardGuns.shot_look(wave), "wave")
	assert_almost_eq(float(wave.get(&"damage")), float(m.call(&"cut_damage", 0)) * Tuning.card_katana_wave_mult, 0.01)
	assert_gte(int(wave.get(&"pierce_left")), 99, "through enemies")


func test_evolved_swings_cut_enemy_shots() -> void:
	await _boot()
	var m := _slot("katana", 1, CardModule.OVERCLOCKED)
	await _shot(Vector2(50, 0), Vector2(-30, 0))
	m.call(&"swing", Vector2.RIGHT)
	assert_eq(int(m.get(&"shots_cut")), 0, "not evolved: the shot flies on")
	assert_eq(_enemy_shots(), 1)
	_slot("evolve", 0, CardModule.OVERCLOCKED)
	await wait_physics_frames(3)
	assert_true(m.evolved(), "Evolve overclocked right above it")
	game.loadout().current().ready_in = 0.0
	m.call(&"swing", Vector2.RIGHT)
	assert_eq(int(m.get(&"shots_cut")), 1)
	await wait_physics_frames(2)
	assert_eq(_enemy_shots(), 0)


func test_fusion_refuses_the_blade_and_evolve_counts_it_as_a_gun() -> void:
	await _boot()
	var lo := game.loadout()
	game.hand_gun("revolver", null, _me())
	assert_true(CardGuns.can_fuse(lo, 0), "two guns fuse")
	lo.select_slot(0)
	_slot("katana", 0)
	assert_eq(lo.slots.size(), 2)
	assert_false(CardGuns.can_fuse(lo, 0), "never with the blade")
	assert_null(CardGuns.infusable(lo))
	var blade := lo.current()
	assert_true(CardGuns.evolve(blade), "Evolve evolves it like a gun")
	assert_almost_eq(float(blade.value(&"damage")), 3.0 * Tuning.card_evo_damage, 0.01)


func test_a_gun_from_the_floor_never_takes_the_blade_s_slot() -> void:
	await _boot()
	var lo := game.loadout()
	_slot("katana", 0)
	var blade := lo.current()
	assert_not_null(game.hand_gun("revolver", null, _me()), "the free slot takes it")
	assert_eq(lo.slots.size(), 2)
	lo.select_slot(lo.slots.find(blade))
	assert_not_null(game.hand_gun("shotgun", null, _me()), "the blade in hand: the other slot gives way")
	assert_true(blade in lo.slots)
	assert_eq(String(lo.slots[1 - lo.slots.find(blade)].def.id), "shotgun")
	# The Shop never takes the blade for sale.
	var shop := _slot("shop", 1)
	assert_false(bool(shop.call(&"load_gun", lo.slots.find(blade))))


func test_auto_fire_swings_at_an_enemy_in_reach_only() -> void:
	await _boot()
	var m := _slot("katana", 0)
	_slot("auto_fire", 1)
	var foe := await _foe(Vector2(Tuning.card_katana_reach + 90.0, 0))
	await wait_physics_frames(20)
	assert_eq(int(m.get(&"swings")), 0, "out of reach: no swing")
	foe.global_position = _me() + Vector2(50, 0)
	await wait_physics_frames(20)
	assert_gt(int(m.get(&"swings")), 0)
	assert_lt(_hp(foe), Tuning.tank_hp)


func test_quick_draw_boosts_a_cut() -> void:
	await _boot()
	var m := _slot("katana", 0)
	var qd := _slot("quick_draw", 1)
	var plain := float(m.call(&"cut_damage", 0))
	qd.call(&"_start", 2.0)
	assert_almost_eq(float(m.call(&"cut_damage", 0)), plain * float(qd.call(&"mult")), 0.01)


# --- Parry -------------------------------------------------------------------------------------

func test_a_timed_parry_sends_the_shot_back_at_the_cursor_and_costs_no_cooldown() -> void:
	await _boot()
	var m := _slot("parry", 0)
	assert_almost_eq(float(m.call(&"window")), Tuning.card_parry_window, 0.001)
	await _shot(Vector2(30, 0), Vector2(-30, 0))
	m.set(&"pressed", true)
	_aim(Vector2.UP)
	m.tick(DT)
	assert_eq(int(m.get(&"parries")), 1)
	assert_eq(int(m.get(&"returned")), 1)
	assert_eq(float(m.get(&"cool_left")), 0.0)
	await wait_physics_frames(2)
	assert_eq(_enemy_shots(), 0, "the enemy's shot is gone")
	var back := _player_shots()
	assert_eq(back.size(), 1)
	assert_almost_eq(float(back[0].get(&"damage")), Tuning.card_parry_back_mult, 0.01, "x2")
	assert_gt((back[0].get(&"velocity") as Vector2).normalized().dot(Vector2.UP), 0.99, "toward the cursor")
	assert_eq(game.blade_stops, 1, "a tiny hit-stop")
	# The stance ends: no miss, no cooldown; the next stance starts at once.
	m.tick(1.0)
	assert_eq(int(m.get(&"misses")), 0)
	assert_true(bool(m.call(&"start")))


func test_a_missed_stance_cools_down() -> void:
	await _boot()
	var m := _slot("parry", 0)
	await _shot(Vector2(200, 0), Vector2(-30, 0))   # far from the arc
	m.set(&"pressed", true)
	m.tick(DT)
	assert_true(bool(m.call(&"in_stance")))
	m.tick(Tuning.card_parry_window + 0.01)
	assert_false(bool(m.call(&"in_stance")))
	assert_eq(int(m.get(&"misses")), 1)
	assert_eq(int(m.get(&"parries")), 0)
	assert_almost_eq(float(m.get(&"cool_left")), Tuning.card_parry_miss_s, 0.001)
	assert_false(bool(m.call(&"start")), "cooling")
	assert_eq(_enemy_shots(), 1)
	m.tick(Tuning.card_parry_miss_s + 0.01)
	assert_true(bool(m.call(&"start")))


func test_a_shot_outside_the_stance_is_not_parried() -> void:
	await _boot()
	var m := _slot("parry", 0)
	assert_false(game._guard_hit(DamageInfo.make(1.0, &"projectile", &"enemy", _me())))
	assert_false(game._guard_hit(DamageInfo.make(1.0, &"contact", &"enemy", _me())))
	assert_eq(int(m.get(&"parries")), 0)


func test_a_touch_is_parried_pushed_back_and_stunned() -> void:
	await _boot()
	var m := _slot("parry", 0)
	var foe := await _foe(Vector2(34, 0))
	foe.process_mode = Node.PROCESS_MODE_INHERIT
	assert_true(bool(m.call(&"start")))
	assert_true(game._guard_hit(DamageInfo.make(1.0, &"contact", &"enemy", foe.global_position)), "the touch does not hurt")
	assert_eq(int(m.get(&"touches")), 1)
	assert_eq(int(m.get(&"parries")), 1)
	var x0 := foe.global_position.x
	assert_eq(foe.process_mode, Node.PROCESS_MODE_DISABLED, "stunned at once")
	await wait_physics_frames(12)
	assert_gt(foe.global_position.x, x0 + Tuning.card_parry_push * 0.7, "pushed back")
	assert_true(bool(m.call(&"stunned", foe)), "then stunned")
	assert_eq(foe.process_mode, Node.PROCESS_MODE_DISABLED)
	await wait_physics_frames(roundi((Tuning.card_parry_stun_s + Tuning.card_parry_push_s) * 60.0) + 2)
	assert_false(bool(m.call(&"stunned", foe)))
	assert_eq(foe.process_mode, Node.PROCESS_MODE_INHERIT)


func test_a_boss_s_body_a_slam_and_a_blast_are_not_parried() -> void:
	await _boot()
	var m := _slot("parry", 0)
	var boss := FakeBoss.new()
	boss.add_to_group(&"enemy")
	game.world.add_child(boss)
	boss.global_position = _me() + Vector2(30, 0)
	assert_true(bool(m.call(&"start")))
	assert_false(game._guard_hit(DamageInfo.make(1.0, &"contact", &"enemy", boss.global_position)), "a boss's body")
	assert_false(game._guard_hit(DamageInfo.make(1.0, &"slam", &"enemy", boss.global_position)), "a slam")
	assert_false(game._guard_hit(DamageInfo.make(1.0, &"explosion", &"enemy", _me())), "a blast")
	assert_eq(int(m.get(&"parries")), 0)
	# Its shots are.
	assert_true(game._guard_hit(DamageInfo.make(1.0, &"projectile", &"enemy", _me() + Vector2(10, 0))), "a boss's shot")
	assert_eq(int(m.get(&"parries")), 1)
	boss.free()


func test_1_0_a_wider_window_and_a_parry_gives_the_dash_back() -> void:
	await _boot()
	var m := _slot("parry", 0)
	var dasher := Component.find(game.player, Dasher) as Dasher
	await _shot(Vector2(30, 0), Vector2(-30, 0))
	dasher.set(&"_cooldown_left", 0.6)
	m.set(&"pressed", true)
	m.tick(DT)
	assert_eq(int(m.get(&"parries")), 1)
	assert_gt(float(dasher.get(&"_cooldown_left")), 0.0, "the prototype leaves the dash alone")
	m.tick(1.0)
	m.upgrade()
	assert_almost_eq(float(m.call(&"window")), Tuning.card_parry_window_1, 0.001)
	await _shot(Vector2(30, 0), Vector2(-30, 0))
	dasher.set(&"_cooldown_left", 0.6)
	m.set(&"pressed", true)
	m.tick(DT)
	assert_eq(int(m.get(&"parries")), 2)
	assert_eq(float(dasher.get(&"_cooldown_left")), 0.0)
	assert_eq(int(m.get(&"dash_resets")), 1)


func test_overclocked_a_parry_starts_overdrive_and_another_refills_it() -> void:
	await _boot()
	var m := _slot("parry", 0, CardModule.ONE)
	await _shot(Vector2(30, 0), Vector2(-30, 0))
	m.set(&"pressed", true)
	m.tick(DT)
	assert_eq(float(m.get(&"overdrive_left")), 0.0, "1.0: no Overdrive")
	assert_eq(game.overdrive(), 0.0)
	m.tick(1.0)
	m.upgrade()
	await _shot(Vector2(30, 0), Vector2(-30, 0))
	m.set(&"pressed", true)
	m.tick(DT)
	assert_almost_eq(float(m.get(&"overdrive_left")), Tuning.card_parry_overdrive_s, 0.02)
	assert_almost_eq(game.overdrive(), Tuning.card_parry_overdrive, 0.001)
	game.apply_boosts()
	assert_almost_eq(float(game.player.get(&"boost_speed")), 1.0 + Tuning.card_parry_overdrive, 0.001, "move speed")
	assert_almost_eq(float(game.loadout().current().card_boost.get(&"cooldown", 1.0)), 1.0 / (1.0 + Tuning.card_parry_overdrive), 0.001, "fire rate (and the blade's swings)")
	m.tick(2.0)
	assert_lt(float(m.get(&"overdrive_left")), 2.0)
	await _shot(Vector2(30, 0), Vector2(-30, 0))
	m.set(&"pressed", true)
	m.tick(DT)
	assert_almost_eq(float(m.get(&"overdrive_left")), Tuning.card_parry_overdrive_s, 0.02, "refilled")
	m.tick(Tuning.card_parry_overdrive_s + 0.1)
	assert_eq(game.overdrive(), 0.0)


func test_evolved_one_parry_returns_every_shot_near() -> void:
	await _boot()
	var m := _slot("parry", 1, CardModule.OVERCLOCKED)
	_slot("evolve", 0, CardModule.OVERCLOCKED)
	await wait_physics_frames(3)
	assert_true(m.evolved())
	await _shot(Vector2(30, 0), Vector2(-30, 0))
	await _shot(Vector2(0, 80), Vector2(0, 30))                                   # near, flying away
	await _shot(Vector2(0, -(Tuning.card_parry_evo_reach + 60.0)), Vector2(0, 30))   # too far
	m.set(&"pressed", true)
	m.tick(DT)
	assert_eq(int(m.get(&"returned")), 2)
	await wait_physics_frames(2)
	assert_eq(_enemy_shots(), 1)


func test_no_hit_stop_under_reduce_flashing() -> void:
	await _boot()
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	var m := _slot("parry", 0)
	await _shot(Vector2(30, 0), Vector2(-30, 0))
	m.set(&"pressed", true)
	m.tick(DT)
	assert_eq(int(m.get(&"parries")), 1)
	assert_eq(game.blade_stops, 0)
	assert_false(RunState.has_time_factor(CardGame.BLADE_STOP))


# --- ONE CUT -----------------------------------------------------------------------------------

func test_one_cut_a_parry_lands_behind_the_attacker_with_a_critical() -> void:
	await _boot()
	var k := _slot("katana", 0)
	var p := _slot("parry", 2)
	var foe := await _foe(Vector2(140, 0))
	await _shot(Vector2(30, 0), Vector2(-30, 0), foe.global_position)
	var base := float(game.loadout().current().value(&"damage"))
	p.set(&"pressed", true)
	p.tick(DT)
	assert_eq(int(p.get(&"one_cuts")), 1)
	assert_eq(int(k.get(&"strikes")), 1)
	assert_gt(_me().x, foe.global_position.x, "the player is behind the attacker")
	assert_almost_eq(_hp(foe), Tuning.tank_hp - base * Tuning.card_onecut_mult, 0.01, "x3")
	assert_eq(int(k.get(&"waves")), 0, "no wave below overclocked")
	assert_gt(game.combos_fired, 0)


func test_one_cut_overclocked_adds_the_wave_and_overdrive() -> void:
	await _boot()
	var k := _slot("katana", 0, CardModule.OVERCLOCKED)
	var p := _slot("parry", 1, CardModule.OVERCLOCKED)
	var foe := await _foe(Vector2(140, 0))
	await _shot(Vector2(30, 0), Vector2(-30, 0), foe.global_position)
	p.set(&"pressed", true)
	p.tick(DT)
	assert_eq(int(k.get(&"strikes")), 1)
	assert_eq(int(k.get(&"waves")), 1)
	assert_gt(float(p.get(&"overdrive_left")), 0.0)


func test_one_cut_needs_both_modules() -> void:
	await _boot()
	var p := _slot("parry", 0)
	var foe := await _foe(Vector2(140, 0))
	var at := _me()
	await _shot(Vector2(30, 0), Vector2(-30, 0), foe.global_position)
	p.set(&"pressed", true)
	p.tick(DT)
	assert_eq(int(p.get(&"parries")), 1)
	assert_eq(int(p.get(&"one_cuts")), 0)
	assert_eq(_me(), at)
	assert_almost_eq(_hp(foe), Tuning.tank_hp, 0.01)


func test_one_cut_never_teleports_into_a_boss() -> void:
	await _boot()
	var k := _slot("katana", 0)
	var p := _slot("parry", 1)
	var boss := FakeBoss.new()
	boss.add_to_group(&"enemy")
	game.world.add_child(boss)
	boss.global_position = _me() + Vector2(Tuning.card_onecut_boss_reach + 80.0, 0)
	var at := _me()
	await _shot(Vector2(30, 0), Vector2(-30, 0), boss.global_position)
	p.set(&"pressed", true)
	p.tick(DT)
	assert_eq(int(p.get(&"parries")), 1, "a boss's shot is parried")
	assert_eq(int(k.get(&"strikes")), 0, "too far: no strike")
	assert_eq(_me(), at, "and no teleport")
	p.tick(1.0)
	boss.global_position = _me() + Vector2(Tuning.card_onecut_boss_reach - 20.0, 0)
	await _shot(Vector2(30, 0), Vector2(-30, 0), boss.global_position)
	p.set(&"pressed", true)
	p.tick(DT)
	assert_eq(int(k.get(&"strikes")), 1, "in reach: the strike lands")
	assert_eq(_me(), at, "still no teleport")
	boss.free()


# --- determinism -------------------------------------------------------------------------------

func test_the_blade_and_the_parry_draw_no_stream() -> void:
	await _boot()
	var k := _slot("katana", 0, CardModule.OVERCLOCKED)
	var p := _slot("parry", 1, CardModule.OVERCLOCKED)
	var foe := await _foe(Vector2(140, 0))
	await _shot(Vector2(30, 0), Vector2(-30, 0), foe.global_position)
	var before: Array[int] = []
	for s: RandomNumberGenerator in [RunState.director_rng, RunState.gameplay_rng, RunState.loot_rng, RunState.pick_rng]:
		before.append(s.state)
	# (Nothing dies here: a kill's drop is the loot stream's own draw.)
	for i in 3:
		k.call(&"swing", Vector2.LEFT)
	assert_eq(int(k.call(&"dash_cut", _me() + Vector2(-60, 0), _me() + Vector2(-200, 0))), 0)
	p.set(&"pressed", true)
	p.tick(DT)
	assert_eq(int(p.get(&"one_cuts")), 1)
	assert_eq(int(k.get(&"waves")), 4)
	var after: Array[int] = []
	for s: RandomNumberGenerator in [RunState.director_rng, RunState.gameplay_rng, RunState.loot_rng, RunState.pick_rng]:
		after.append(s.state)
	assert_eq(after, before, "no draw on any RunState stream")


## M108.1 (owner: "I don't see any katana movement when attacking, only effect"): the blade in hand
## sweeps the cut's cone, then points back along the aim. Fails on M108 (no KitActor.swing).
func test_the_blade_in_hand_sweeps_through_the_cut() -> void:
	var kit := KitActor.new()
	kit.aim = Vector2.RIGHT
	assert_eq(kit.gun_index(), KitGuns.dir_index(Vector2.RIGHT), "at rest the blade points along the aim")
	kit.swing(Vector2.RIGHT, 110.0, false)
	var a := kit.hold_dir().angle()
	assert_almost_eq(a, deg_to_rad(-55.0), 0.2, "a swing starts on one edge of the cone")
	assert_ne(kit.gun_index(), KitGuns.dir_index(Vector2.RIGHT), "so the blade is drawn turned")
	kit.swing(Vector2.RIGHT, 110.0, true)
	assert_gt(kit.hold_dir().angle(), 0.5, "the second cut comes from the other side")
	kit._swing_t = 1.0
	assert_eq(kit.hold_dir(), Vector2.RIGHT, "after the cut it follows the aim again")
	kit.free()


## M108.1 (owner playtest: "katana does not destroy crate"): a swing breaks a Crates crate in its
## cone, and leaves one behind the player alone. Fails on M108 (the blade ignored crates).
func test_a_swing_breaks_a_crate_in_its_cone() -> void:
	await _boot()
	game.card.slot_in("katana", 0, 0)
	game.card.slot_in("crates", 1, 0)
	await wait_physics_frames(2)
	var k: RefCounted = game.card.module("katana")
	var crates: RefCounted = game.card.module("crates")
	var p := Vector2i((game.player.global_position / Tuning.TILE).floor())
	(game.memo.get_or_add("crates", {}) as Dictionary)[game.current] = [[p.x + 1, p.y, "", false]]
	crates.call(&"_show", game.room())
	var standing: Array = crates.call(&"standing")
	assert_eq(standing.size(), 1, "a crate stands a tile to the right")
	game.loadout().current().ready_in = 0.0
	k.call(&"swing", Vector2.LEFT)
	assert_eq(int(k.get(&"crates_cut")), 0, "a swing the other way leaves it standing")
	game.loadout().current().ready_in = 0.0
	k.call(&"swing", Vector2.RIGHT)
	assert_eq(int(k.get(&"crates_cut")), 1, "a swing at it breaks it")
	assert_eq((crates.call(&"standing") as Array).size(), 0, "no crate stands")


## M108.2 (owner: "backing on hit a bit & hit animation"): a cut enemy slides back along the cut
## and its sprite jolts. Fails on M108.1 (the impulse alone never moved a walking enemy; no jolt).
func test_a_cut_enemy_slides_back_and_jolts() -> void:
	await _boot()
	_slot("katana", 0)
	await wait_physics_frames(2)
	var k: RefCounted = game.card.module("katana")
	var foe := await _foe(Vector2(40, 0))
	foe.process_mode = Node.PROCESS_MODE_DISABLED   # it does not walk: only the shove moves it
	var x0 := foe.global_position.x
	k.call(&"swing", Vector2.RIGHT)
	var kit := foe.get_node_or_null(^"Kit") as KitActor
	if kit != null:
		assert_gt(kit._jolt().x, 0.0, "the sprite jolts along the cut")
	for i in 12:
		k.call(&"tick", DT)
	assert_almost_eq(foe.global_position.x - x0, Tuning.card_katana_shove, 2.0, "it slid back the shove's length")


func test_the_blade_is_longer_than_a_gun_and_reaches_past_two_tiles() -> void:
	assert_gt(KitGuns.reach("katana"), KitGuns.reach("shotgun"), "the blade outreaches the longest plain gun")
	assert_gt(Tuning.card_katana_reach, 2.0 * Tuning.TILE)
