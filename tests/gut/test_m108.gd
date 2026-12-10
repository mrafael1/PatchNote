extends GutTest
## M108 (owner 2026-12-09, the v21 modules mockup): the Katana and the Parry modules and their
## secret combo ONE CUT. Every test here fails on the M107 tree (no such modules in CardModules, no
## blade in CardGuns, no ONE CUT in CardCombos).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m108_check/runs.jsonl"
const TOUGH := 40.0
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


## `foe` is left with 1 HP (a hit nobody owns).
func _weaken(foe: Node) -> void:
	var h := Component.find(foe, Health) as Health
	h.take(DamageInfo.make(h.hp() - 1.0, &"projectile", &"player", _me(), &"test"))


## Pixels from the player to the first wall along `dir` (600 at most).
func _free(dir: Vector2) -> float:
	var d := 8.0
	while d < 600.0 and not EnemyCommon.ray_hits_world(game.player, _me(), _me() + dir * d):
		d += 8.0
	return d


## `foe` gets 40 HP (ONE CUT's strike is 18: it must live through it).
func _tough(foe: Node) -> void:
	var h := Component.find(foe, Health) as Health
	h.min_max_hp = TOUGH
	h.hp_ratio = 1.0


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
	assert_eq(game.tower.card(0)["blade"], 8, "the blade's card shows the edge, ready")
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


## M108.3 (owner 2026-12-10: "a strong slash", not a string to spam): one wide slash, the same every
## time. Fails on M108.2 (a 110 degree cut for 3, a string with a finisher).
func test_one_strong_slash_cuts_a_wide_cone() -> void:
	await _boot()
	var m := _slot("katana", 0)
	var front := await _foe(Vector2(60, 0))
	var side := await _foe(Vector2(60, 0).rotated(deg_to_rad(-65.0)))   # inside the 150 degree cone
	var back := await _foe(Vector2(-60, 0))
	var far := await _foe(Vector2(Tuning.card_katana_reach + Tuning.card_katana_lunge + 80.0, 0))
	var base := float(game.loadout().current().value(&"damage"))
	assert_almost_eq(base, 8.0, 0.01, "the strong slash's damage at rank 1 (M108.4: 6 to 8)")
	assert_eq(m.call(&"swing", Vector2.RIGHT), 2, "the front and the side, in one slash")
	assert_almost_eq(_hp(front), Tuning.tank_hp - base, 0.01)
	assert_almost_eq(_hp(side), Tuning.tank_hp - base, 0.01)
	assert_almost_eq(_hp(back), Tuning.tank_hp, 0.01, "never behind")
	assert_almost_eq(_hp(far), Tuning.tank_hp, 0.01, "never past the lunge and the reach")
	game.loadout().current().ready_in = 0.0
	m.call(&"swing", Vector2.RIGHT)
	assert_almost_eq(_hp(side), maxf(0.0, Tuning.tank_hp - base * 2.0), 0.01, "every slash is the same: no string, no finisher")
	assert_eq(_player_shots().size(), 0, "the prototype throws no wave")


## M108.3: the slash lunges the player forward (Tuning.card_katana_lunge), without the dash's
## invulnerability or cooldown. Fails on M108.2 (a swing never moved the player).
func test_the_slash_lunges_the_player_forward() -> void:
	await _boot()
	var m := _slot("katana", 0)
	var dasher := Component.find(game.player, Dasher) as Dasher
	var at := _me()
	m.call(&"swing", Vector2.RIGHT)
	assert_eq(int(m.get(&"lunges")), 1)
	await wait_physics_frames(10)
	assert_almost_eq(_me().x - at.x, Tuning.card_katana_lunge, 2.0, "1.25 tiles, then the player stands")
	assert_almost_eq(_me().y, at.y, 2.0)
	assert_true(dasher.is_ready(), "the lunge is not the dash: its cooldown is untouched")
	assert_false((Component.find(game.player, Health) as Health).is_invulnerable(), "and nothing protects it")


## M108.3: the lunge stops short of an enemy ahead (the blade reaches it, the body does not run
## into it), and a wall stops it.
func test_the_lunge_stops_short_of_an_enemy_and_at_a_wall() -> void:
	await _boot()
	var m := _slot("katana", 0)
	var at := _me()
	var foe := await _foe(Vector2(70, 0))
	assert_almost_eq(float(m.call(&"lunge_len", at, Vector2.RIGHT)), 70.0 - Tuning.card_katana_lunge_gap, 0.01)
	assert_eq(m.call(&"swing", Vector2.RIGHT), 1)
	await wait_physics_frames(10)
	assert_lt(_me().x, foe.global_position.x - 40.0, "the player stays in front of it")
	foe.free()
	# A wall: slash after slash toward the room's left wall, the player ends against it.
	var x0 := _me().x
	for i in 14:
		x0 = _me().x
		game.loadout().current().ready_in = 0.0
		m.call(&"swing", Vector2.LEFT)
		await wait_physics_frames(8)
	assert_eq(int(m.get(&"lunges")), 15)
	assert_almost_eq(_me().x, x0, 1.0, "the wall stopped the lunge")
	assert_false(EnemyCommon.ray_hits_world(game.player, at, _me()), "and the player is still inside the room")


## M108.3: the edge recovers for the blade's cooldown (0.5 s) after a slash; the card's tray and the
## widget read it. Fails on M108.2 (0.22 s between cuts, a string readout).
func test_the_edge_recovers_before_the_next_slash() -> void:
	await _boot()
	var m := _slot("katana", 0)
	assert_almost_eq(float(m.call(&"swing_s")), 0.9, 0.001, "M108.8 (owner: a bit too strong): 0.65 to 0.9 s")
	assert_eq(game.tower.card(0)["blade"], 8, "the tray: the edge ready")
	assert_almost_eq(float(m.widget_state()["edge"]), 1.0, 0.001)
	m.set(&"held", true)
	_aim(Vector2.RIGHT)
	m.call(&"blade_tick", DT)
	assert_eq(int(m.get(&"swings")), 1)
	assert_eq(game.tower.card(0)["blade"], 0, "the tray empties on the slash")
	assert_almost_eq(float(m.widget_state()["edge"]), 0.0, 0.001)
	m.call(&"blade_tick", DT)
	assert_eq(int(m.get(&"swings")), 1, "holding fire does not slash while the edge recovers")
	game.loadout().current().ready_in = 0.45
	assert_eq(game.tower.card(0)["blade"], 4, "half recovered")
	game.loadout().current().ready_in = 0.0
	m.call(&"blade_tick", DT)
	assert_eq(int(m.get(&"swings")), 2)
	# The other weapon in hand: no slash.
	game.hand_gun("revolver", null, _me())
	game.loadout().select_slot(1)
	game.loadout().slots[0].ready_in = 0.0
	m.call(&"blade_tick", DT)
	assert_eq(int(m.get(&"swings")), 2)


func test_rank_makes_the_blade_hit_harder_and_swing_faster() -> void:
	await _boot()
	var m := _slot("katana", 0)
	var d1 := float(m.call(&"cut_damage"))
	var s1 := float(m.call(&"swing_s"))
	for i in 4:
		game.loadout().upgrade(&"katana")
	assert_eq(game.loadout().current().rank, 5)
	assert_gt(float(m.call(&"cut_damage")), d1)
	assert_lt(float(m.call(&"swing_s")), s1)


## M113.3 (owner 2026-12-10): overclocked Level-up takes the held blade to rank 6 before any other
## gun, and rank 6 cuts harder and swings faster than 5. Fails on M112b (the blade stopped at 5, so
## the level went to the holstered gun).
func test_level_up_overclocked_takes_the_held_blade_to_rank_6() -> void:
	await _boot()
	var k := _slot("katana", 0)
	var lv := _slot("level_up", 1, CardModule.OVERCLOCKED)
	var lo := game.loadout()
	assert_eq(lo.rank_cap, Tuning.card_rank_cap + Tuning.card_level_cap_bonus)
	assert_true(lo.give(&"shotgun", 1), "a second gun in the hand")
	assert_eq(lo.slots.size(), 2, "the blade and the shotgun")
	for i in lo.slots.size():
		if CardGuns.is_blade(lo.slots[i]):
			lo.select_slot(i)
	assert_true(CardGuns.is_blade(lo.current()), "the blade in hand")
	var other := lo.slots[1 - lo.active]
	var other_rank := other.rank
	lo.current().set_rank(Tuning.card_rank_cap)
	var dmg5 := float(lo.current().value(&"damage"))
	var swing5 := float(k.call(&"swing_s"))
	assert_true(lo.active in lv.call(&"open_slots"), "the blade can go to 6")
	var got: Dictionary = lv.call(&"level_now")
	assert_eq(int(got["slot"]), lo.active, "the held blade first")
	assert_eq(lo.current().rank, 6)
	assert_eq(other.rank, other_rank, "the other gun waits")
	assert_gt(float(lo.current().value(&"damage")), dmg5, "rank 6 cuts harder")
	assert_lt(float(k.call(&"swing_s")), swing5, "and recovers faster")
	assert_false(lo.active in lv.call(&"open_slots"), "and stops at 6")


## M108.9 (owner 2026-12-10: "increase dash range & cooldown reset on kill is a bit much for one
## module. V1 => dash reset on kill"): at 1.0 the dash is the classic one (its length, its
## cooldown) and cuts nothing. Fails on M108.8 (1.6 times as far, 1.5 times the cooldown).
func test_1_0_the_dash_is_the_classic_one_and_cuts_nothing() -> void:
	await _boot()
	var m := _slot("katana", 0, CardModule.PROTOTYPE)
	var dasher := Component.find(game.player, Dasher) as Dasher
	game.player.global_position = Vector2(_me().x - _free(Vector2.LEFT) + 60.0, _me().y)
	await wait_physics_frames(2)
	var start := _me()
	assert_true(dasher.try_dash(Vector2.RIGHT))
	await wait_physics_frames(40)
	var plain := _me().x - start.x
	m.upgrade()
	game.player.global_position = start
	dasher.set(&"_cooldown_left", 0.0)
	await wait_physics_frames(2)
	var foe := await _foe(Vector2(70, 0))
	assert_true(dasher.try_dash(Vector2.RIGHT))
	assert_almost_eq(float(dasher.get(&"_cooldown_left")), Tuning.dash_cooldown, 0.02, "the classic cooldown")
	await wait_physics_frames(40)
	assert_almost_eq(_me().x - start.x, plain, 3.0, "as far as the classic dash")
	assert_gt(_me().x, foe.global_position.x, "through the enemy")
	assert_almost_eq(_hp(foe), Tuning.tank_hp, 0.01, "the dash cuts nothing")


## M108.3: at 1.0 a kill by the blade brings the dash back at once (the blink too); a prototype's
## kill does not. Fails on M108.2 (no refresh).
func test_1_0_a_blade_kill_refreshes_the_dash() -> void:
	await _boot()
	var m := _slot("katana", 0, CardModule.PROTOTYPE)
	var dasher := Component.find(game.player, Dasher) as Dasher
	var foe := await _foe(Vector2(60, 0))
	_weaken(foe)
	dasher.set(&"_cooldown_left", 1.0)
	m.call(&"swing", Vector2.RIGHT)
	assert_eq(int(m.get(&"kills")), 1)
	assert_false(dasher.is_ready(), "the prototype: a kill gives no dash")
	m.upgrade()
	var foe2 := await _foe(Vector2(60, 0))
	dasher.set(&"_cooldown_left", 1.0)
	game.loadout().current().ready_in = 0.0
	m.call(&"swing", Vector2.RIGHT)
	assert_lt(_hp(foe2), Tuning.tank_hp)
	assert_false(dasher.is_ready(), "a cut that does not kill gives no dash")
	_weaken(foe2)
	game.loadout().current().ready_in = 0.0
	m.call(&"swing", Vector2.RIGHT)
	assert_eq(int(m.get(&"kills")), 2)
	assert_true(dasher.is_ready(), "1.0: the kill brought the dash back")
	assert_eq(int(m.get(&"dash_refreshes")), 1)
	# The blink's cooldown too.
	var tele := _slot("teleport", 1)
	tele.set(&"cooldown", 2.0)
	var foe3 := await _foe(Vector2(60, 0))
	_weaken(foe3)
	game.loadout().current().ready_in = 0.0
	m.call(&"swing", Vector2.RIGHT)
	assert_almost_eq(float(tele.get(&"cooldown")), 0.0, 0.001)


## M108.4 (owner 2026-12-10: "small freeze on impact"): a slash that hits freezes
## Tuning.card_katana_hit_stop frames and shakes the camera, one that kills card_katana_kill_stop;
## a slash through the air does neither. Fails on M108.3 (a stop of 3 frames on a kill only).
func test_a_slash_that_hits_freezes_and_a_kill_freezes_longer() -> void:
	await _boot()
	var m := _slot("katana", 0)
	m.call(&"swing", Vector2.RIGHT)
	assert_eq(game.blade_stops, 0, "nothing hit: no stop")
	assert_eq(game.blade_shakes, 0)
	var foe := await _foe(Vector2(60, 0))
	game.loadout().current().ready_in = 0.0
	m.call(&"swing", Vector2.RIGHT)
	assert_eq(game.blade_stops, 1)
	assert_eq(game.blade_stop_frames, Tuning.card_katana_hit_stop)
	assert_eq(game.blade_shakes, 1, "the camera shakes on a hit")
	assert_true(RunState.has_time_factor(CardGame.BLADE_STOP))
	_weaken(foe)
	game.loadout().current().ready_in = 0.0
	m.call(&"swing", Vector2.RIGHT)
	assert_eq(game.blade_stops, 2)
	assert_eq(game.blade_stop_frames, Tuning.card_katana_kill_stop)
	assert_gt(Tuning.card_katana_kill_stop, Tuning.card_katana_hit_stop)


## M108.4 (owner: "dashing reset auto, so you can attack dash attack"): a dash clears the edge's
## recovery at once (the blink too). Fails on M108.3 (the recovery ran on through a dash).
func test_a_dash_clears_the_slash_s_recovery() -> void:
	await _boot()
	var m := _slot("katana", 0)
	var dasher := Component.find(game.player, Dasher) as Dasher
	m.call(&"swing", Vector2.RIGHT)
	assert_gt(game.loadout().current().ready_in, 0.5)
	assert_eq(game.tower.card(0)["blade"], 0)
	assert_true(dasher.try_dash(Vector2.RIGHT))
	assert_eq(game.loadout().current().ready_in, 0.0, "the dash gives the slash back")
	assert_eq(int(m.get(&"resets")), 1)
	assert_eq(game.tower.card(0)["blade"], 8, "the card's edge bar snaps to ready")
	await wait_physics_frames(20)
	# Teleport owns the dash key: its blink clears it too.
	var tele := _slot("teleport", 1)
	m.call(&"tick", DT)
	game.loadout().current().ready_in = 0.4
	tele.set(&"used", int(tele.get(&"used")) + 1)
	m.call(&"tick", DT)
	assert_eq(game.loadout().current().ready_in, 0.0)


## M108.4 (owner: "maybe combined with anticipation or slow motion it could create slow motion
## when slashing kills an enemy"): only with one of them on the card, only on a kill, off at 0, and
## it ends by itself. Fails on M108.3 (no such slow-motion).
func test_a_killing_slash_slows_time_with_slow_motion_or_anticipation_only() -> void:
	await _boot()
	var m := _slot("katana", 0)
	var foe := await _foe(Vector2(60, 0))
	_weaken(foe)
	m.call(&"swing", Vector2.RIGHT)
	assert_eq(int(m.get(&"kill_slows")), 0, "the Katana alone: no slow-motion")
	assert_false(RunState.has_time_factor(&"card_katana_slow"))
	_slot("anticipation", 1)
	foe = await _foe(Vector2(60, 0))
	game.loadout().current().ready_in = 0.0
	m.call(&"swing", Vector2.RIGHT)
	assert_eq(int(m.get(&"kill_slows")), 0, "a slash that does not kill: none")
	_weaken(foe)
	game.loadout().current().ready_in = 0.0
	m.call(&"swing", Vector2.RIGHT)
	assert_eq(int(m.get(&"kill_slows")), 1)
	assert_true(RunState.has_time_factor(&"card_katana_slow"))
	m.set(&"_slow_until", RunState.real_time() - 0.01)
	m.call(&"tick", DT)
	assert_false(RunState.has_time_factor(&"card_katana_slow"), "it ends by itself")
	var keep := Tuning.card_katana_kill_slow
	Tuning.card_katana_kill_slow = 0.0
	foe = await _foe(Vector2(60, 0))
	_weaken(foe)
	game.loadout().current().ready_in = 0.0
	m.call(&"swing", Vector2.RIGHT)
	Tuning.card_katana_kill_slow = keep
	assert_eq(int(m.get(&"kill_slows")), 1, "0 switches it off")
	assert_false(RunState.has_time_factor(&"card_katana_slow"))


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
	assert_almost_eq(float(wave.get(&"damage")), float(m.call(&"cut_damage")) * Tuning.card_katana_wave_mult, 0.01)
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
	assert_almost_eq(float(blade.value(&"damage")), 8.0 * Tuning.card_evo_damage, 0.01)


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
	var foe := await _foe(Vector2(Tuning.card_katana_reach + Tuning.card_katana_lunge + 60.0, 0))
	await wait_physics_frames(20)
	assert_eq(int(m.get(&"swings")), 0, "past the lunge and the reach: no slash")
	foe.global_position = _me() + Vector2(50, 0)
	await wait_physics_frames(20)
	assert_gt(int(m.get(&"swings")), 0)
	assert_lt(_hp(foe), Tuning.tank_hp)


func test_quick_draw_boosts_a_cut() -> void:
	await _boot()
	var m := _slot("katana", 0)
	var qd := _slot("quick_draw", 1)
	var plain := float(m.call(&"cut_damage"))
	qd.call(&"_start", 2.0)
	assert_almost_eq(float(m.call(&"cut_damage")), plain * float(qd.call(&"mult")), 0.01)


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

## M108.3 (owner 2026-12-10: "instead of teleporting behind, you activate your dash automatically
## to enemy's back"): the parry starts a dash through the attacker; the x3 strike lands when it
## ends, and the dash's own cooldown is untouched. Fails on M108.2 (a teleport, the strike at once).
func test_one_cut_a_parry_dashes_behind_the_attacker_then_strikes() -> void:
	await _boot()
	var k := _slot("katana", 0)
	var p := _slot("parry", 2)
	var foe := await _foe(Vector2(140, 0))
	_tough(foe)
	var at := _me()
	var dasher := Component.find(game.player, Dasher) as Dasher
	var mover := Component.find(game.player, Mover) as Mover
	await _shot(Vector2(30, 0), Vector2(-30, 0), foe.global_position)
	var base := float(game.loadout().current().value(&"damage"))
	p.set(&"pressed", true)
	p.tick(DT)
	assert_eq(int(p.get(&"one_cuts")), 1)
	assert_eq(int(k.get(&"strike_dashes")), 1)
	assert_eq(_me(), at, "no teleport: the player has not moved yet")
	assert_true(mover.is_dashing(), "a dash carries them")
	assert_true((Component.find(game.player, Health) as Health).is_invulnerable(), "nothing hurts on the way")
	assert_eq(int(k.get(&"strikes")), 0, "the strike waits for the dash")
	assert_almost_eq(_hp(foe), TOUGH, 0.01)
	await wait_physics_frames(3)
	assert_gt(_me().x, at.x + 20.0, "on the way")
	assert_lt(_me().x, foe.global_position.x + Tuning.card_onecut_behind - 10.0, "not there yet")
	await wait_physics_frames(10)
	assert_eq(int(k.get(&"strikes")), 1)
	assert_gt(_me().x, foe.global_position.x, "the player is behind the attacker")
	assert_almost_eq(_hp(foe), TOUGH - base * Tuning.card_onecut_mult, 0.01, "x3")
	assert_eq(int(k.get(&"waves")), 0, "no wave below overclocked")
	assert_true(dasher.is_ready(), "the dash's cooldown was not spent")
	assert_gt(game.combos_fired, 0)


func test_one_cut_overclocked_adds_the_wave_and_overdrive() -> void:
	await _boot()
	var k := _slot("katana", 0, CardModule.OVERCLOCKED)
	var p := _slot("parry", 1, CardModule.OVERCLOCKED)
	var foe := await _foe(Vector2(140, 0))
	await _shot(Vector2(30, 0), Vector2(-30, 0), foe.global_position)
	p.set(&"pressed", true)
	p.tick(DT)
	assert_gt(float(p.get(&"overdrive_left")), 0.0)
	await wait_physics_frames(12)
	assert_eq(int(k.get(&"strikes")), 1)
	assert_eq(int(k.get(&"waves")), 1)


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


func test_one_cut_never_dashes_through_a_boss() -> void:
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
	assert_eq(_me(), at, "and no dash")
	assert_eq(int(k.get(&"strike_dashes")), 0)
	p.tick(1.0)
	boss.global_position = _me() + Vector2(Tuning.card_onecut_boss_reach - 20.0, 0)
	await _shot(Vector2(30, 0), Vector2(-30, 0), boss.global_position)
	p.set(&"pressed", true)
	p.tick(DT)
	assert_eq(int(k.get(&"strikes")), 1, "in reach: the strike lands")
	assert_false((Component.find(game.player, Mover) as Mover).is_dashing(), "still no dash")
	assert_eq(int(k.get(&"strike_dashes")), 0)
	boss.free()


# --- determinism -------------------------------------------------------------------------------

func test_the_blade_and_the_parry_draw_no_stream() -> void:
	await _boot()
	var k := _slot("katana", 0, CardModule.OVERCLOCKED)
	var p := _slot("parry", 1, CardModule.OVERCLOCKED)
	var foe := await _foe(Vector2(140, 0))
	_tough(foe)
	await _shot(Vector2(30, 0), Vector2(-30, 0), foe.global_position)
	var before: Array[int] = []
	for s: RandomNumberGenerator in [RunState.director_rng, RunState.gameplay_rng, RunState.loot_rng, RunState.pick_rng]:
		before.append(s.state)
	# (Nothing dies here: a kill's drop is the loot stream's own draw.)
	for i in 3:
		game.loadout().current().ready_in = 0.0
		k.call(&"swing", Vector2.LEFT)
	(Component.find(game.player, Dasher) as Dasher).try_dash(Vector2.LEFT)
	p.set(&"pressed", true)
	p.tick(DT)
	assert_eq(int(p.get(&"one_cuts")), 1)
	k.tick(0.2)   # the dash to its back ends: the strike
	assert_eq(int(k.get(&"strikes")), 1)
	assert_eq(int(k.get(&"waves")), 4)
	var after: Array[int] = []
	for s: RandomNumberGenerator in [RunState.director_rng, RunState.gameplay_rng, RunState.loot_rng, RunState.pick_rng]:
		after.append(s.state)
	assert_eq(after, before, "no draw on any RunState stream")


## M108.5 (owner 2026-12-10: "I meant katana on same position, low on hips but behind player"):
## at rest the blade trails from the hip behind the player, a little down, drawn behind the body,
## and ignores the aim (only the facing mirrors it); a slash is the draw-cut from the hip, under
## and across the cone to past the aim, then back. Fails on M108.4 (the blade lay across the back,
## its handle over the shoulder, and a cut came over the head).
func test_the_blade_rests_at_the_hip_behind_the_body() -> void:
	var kit := KitActor.new()
	kit.gun = "katana"
	kit.aim = Vector2.RIGHT
	var rest := kit.hold_dir()
	assert_false(kit.gun_behind(), "M108.6: at rest it is drawn in front of the body")
	assert_lt(rest.x, -0.5, "the blade trails behind, away from the facing")
	assert_gt(rest.y, 0.2, "and a little down")
	assert_lt(absf(rest.y), 0.3, "M108.7: near level (15 degrees under), not 30")
	assert_gt(kit.rest_grip().x, 0.0, "M108.7: the hand on the handle, out in front of the hip")
	assert_gt(kit.rest_grip().y, 0.0, "low: under the body's middle")
	for aim: Vector2 in [Vector2(0.2, -1.0).normalized(), Vector2(0.2, 1.0).normalized(), Vector2(1.0, 0.6).normalized()]:
		kit.aim = aim
		assert_almost_eq(kit.hold_dir().angle(), rest.angle(), 0.001, "it never follows the cursor")
		assert_false(kit.gun_behind())
	kit.aim = Vector2.LEFT
	assert_gt(kit.hold_dir().x, 0.5, "mirrored when the player faces left")
	assert_lt(kit.rest_grip().x, 0.0)
	kit.aim = Vector2.RIGHT
	kit.swing(Vector2.RIGHT, 150.0, false)
	assert_almost_eq(kit.hold_dir().angle(), rest.angle(), 0.01, "the cut starts from the hip")
	kit._swing_t = KitActor.SWING_TIME * 0.2
	assert_gt(kit.hold_dir().y, 0.3, "it passes under the player, not over the head")
	kit._swing_t = KitActor.SWING_TIME * 0.25
	assert_gt(kit.hold_dir().dot(Vector2.RIGHT), 0.0, "then it is across the front")
	assert_false(kit.gun_behind(), "and in front of the body")
	kit._swing_t = KitActor.SWING_TIME - 0.001
	assert_lt(kit.hold_dir().angle(), deg_to_rad(-70.0), "it ends past the cone's far edge, over the aim")
	kit._swing_t = 10.0
	assert_almost_eq(kit.hold_dir().angle(), rest.angle(), 0.001, "then it is back at the hip")
	kit.free()


## M108.5 (owner: "I want the slash to be beautiful and full (white on V0.1 & V1 & blue on OC)"):
## the stroke is a filled lune, not an outline arc, bone-white below overclocked and cyan on it.
## Fails on M108.4 (a band 9 px deep at most: the stroke's middle depth was empty; five frames).
func test_the_slash_is_a_filled_stroke_white_then_cyan_overclocked() -> void:
	var r := 35
	var full := KitMods3.slash(r, 150, KitMods3.SLASH_FULL, false)
	var c := r + 1
	for depth: int in [1, 6, 11, 14, 22, 30]:
		assert_true(full.filled(c + r - depth, c), "the stroke is solid %d px inside its edge" % depth)
	assert_eq(full.at(c + r - 1, c), Color.WHITE, "a white edge")
	# M108.7: the whole frame is the sheet (down to the player); the next one is a stroke again,
	# sharp at both ends: far thinner near an end than in the middle.
	var thin := KitMods3.slash(r, 150, KitMods3.SLASH_FULL + 1, false)
	assert_false(thin.filled(c + 4, c), "then it leaves the player: a stroke, not the fan")
	var mid := 0
	var end := 0
	for d in r:
		mid += int(thin.filled(c + r - d, c))
		var v := Vector2.from_angle(deg_to_rad(68.0)) * (r - d - 0.5)
		end += int(thin.filled(c + int(v.x), c + int(v.y)))
	assert_gt(mid, 12)
	assert_lt(end, mid / 2, "it tapers to its ends")
	var cyan: Array = KitArt.ramp("cyan")
	var bone: Array = KitArt.ramp("bone")
	var hot := KitMods3.slash(r, 150, KitMods3.SLASH_FULL, true)
	var seen_cyan := false
	var seen_bone_in_hot := false
	var seen_cyan_in_cold := false
	for j in full.h:
		for i in full.w:
			if hot.filled(i, j):
				seen_cyan = seen_cyan or hot.at(i, j) in cyan
				seen_bone_in_hot = seen_bone_in_hot or (hot.at(i, j) in bone and hot.at(i, j) != Color.WHITE)
			if full.filled(i, j):
				seen_cyan_in_cold = seen_cyan_in_cold or full.at(i, j) in cyan
	assert_true(seen_cyan, "overclocked: the cyan ramp")
	assert_false(seen_bone_in_hot)
	assert_false(seen_cyan_in_cold, "below overclocked: white and bone only")
	# It grows from the lower edge (where the blade comes from), then is whole.
	var first := KitMods3.slash(r, 150, 0, false)
	var low := Vector2.from_angle(deg_to_rad(60.0)) * (r - 2.5)
	var high := Vector2.from_angle(deg_to_rad(-60.0)) * (r - 2.5)
	assert_true(first.filled(c + int(low.x), c + int(low.y)), "the first frame: the lower part")
	assert_false(first.filled(c + int(high.x), c + int(high.y)), "not yet the upper one")
	assert_true(full.filled(c + int(high.x), c + int(high.y)))


## M108.5 (owner: "OC slash should be the full size of slash"): the wave is drawn as the slash's
## whole stroke and cuts what the drawing covers. Fails on M108.4 (an 8 x 17 crescent; the shot's
## ray cut only what stood on its centre line).
func test_the_wave_is_the_slash_s_size_and_cuts_off_its_centre_line() -> void:
	await _boot()
	_slot("katana", 0, 2)
	await wait_physics_frames(2)
	var k: RefCounted = game.card.module("katana")
	_aim(Vector2.RIGHT)
	# Past the slash's own reach (lunge included), 2 tiles off the centre line: only the wave's stroke gets there.
	var foe := await _foe(Vector2(6.0 * Tuning.TILE, 1.9 * Tuning.TILE))
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	var hp := _hp(foe)
	k.call(&"swing", Vector2.RIGHT)
	assert_almost_eq(_hp(foe), hp, 0.001, "the slash itself does not reach it")
	for i in 40:
		await wait_physics_frames(1)
		k.call(&"tick", DT)
	assert_gt(int(k.get(&"wave_cuts")), 0, "the wave's stroke cut it")
	assert_lt(_hp(foe), hp)
	var art := KitGuns.shot("wave", 0)
	var r: int = roundi(Tuning.card_katana_reach / KitFx.PX)
	assert_gte(art.w, r * 2, "the wave is drawn at the slash's size")
	assert_gte(art.h, r * 2)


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
	assert_gt(KitGuns.reach("katana"), KitGuns.reach("pistol"), "the blade outreaches a pistol")
	assert_lt(KitGuns.reach("katana"), 21, "M108.4: a fifth shorter than M108.3's (24)")
	assert_gt(Tuning.card_katana_reach, 2.0 * Tuning.TILE)


## M108.7 (owner 2026-12-10 on the v22 mockup: "katana should be sheathed by default", "a little
## white shine animation on sheath + white 4px star light when slash is ready"). Fails on M108.6
## (no sheath, no shine: KitActor.sheathed / ready_glint and KitMods3.sheath / ready_star are new).
func test_the_blade_is_sheathed_and_shines_when_the_slash_is_ready() -> void:
	var kit := KitActor.new()
	kit.gun = "katana"
	kit.aim = Vector2.RIGHT
	kit._process(0.016)
	assert_true(kit.sheathed(), "at rest: in its sheath")
	assert_lt(kit.ready_glint(), 0.0, "ready from the start: no shine")
	kit.blade_ready = false
	kit.swing(Vector2.RIGHT, 150.0, false)
	kit._process(0.016)
	assert_false(kit.sheathed(), "drawn through the cut")
	kit.blade_ready = true   # a dash gave the slash back mid-cut
	kit._process(0.016)
	assert_lt(kit.ready_glint(), 0.0, "no shine while the blade is out")
	kit._swing_t = KitActor.SWING_HOLD
	kit._process(0.016)
	assert_true(kit.sheathed())
	assert_between(kit.ready_glint(), 0.0, 0.2, "back in the sheath and ready: the shine starts")
	kit._process(KitActor.READY_TIME)
	assert_lt(kit.ready_glint(), 0.0, "and ends")
	kit.blade_ready = false
	kit._process(0.016)
	kit.blade_ready = true
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	kit._process(0.016)
	assert_lt(kit.ready_glint(), 0.0, "never under reduce_flashing")
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	kit.gun = "pistol"
	assert_false(kit.sheathed(), "a gun has no sheath")
	kit.free()
	# The sheath: as long as the blade past its guard, gold at its mouth and on its cap, red lacquer.
	var sh := KitMods3.sheath()
	assert_eq(sh.w, KitMods3.SHEATH_LEN + 2)
	assert_true(sh.at(1, 2) in KitArt.ramp("gold"), "the mouth")
	assert_true(sh.at(KitMods3.SHEATH_LEN, 2) in KitArt.ramp("gold"), "the cap")
	assert_true(sh.at(5, 2) in KitArt.ramp("red"))
	# The star: four points, 5 px across at its largest, white.
	var star := KitMods3.ready_star(1)
	assert_true(star.filled(0, 2) and star.filled(4, 2) and star.filled(2, 0) and star.filled(2, 4))
	assert_false(star.filled(0, 0))
	assert_eq(star.at(2, 2), Color.WHITE)
	assert_false(KitMods3.ready_star(0).filled(1, 2), "it starts as a dot")


## M108.7 (owner: "sheet + lunge streak animation", the mockup's C): a slash that lunges leaves a
## streak along the lunge, widening toward the player; the wave keeps its crescent. Fails on
## M108.6 (no streak; slash_fx took no lunge).
func test_a_lunging_slash_leaves_a_streak_and_the_wave_stays_a_crescent() -> void:
	var st := KitMods3.lunge_streak(20, 0, false)
	var mid := KitMods3.STREAK_H / 2
	assert_true(st.filled(19, mid - 4), "wide at the player's end")
	assert_false(st.filled(3, mid - 4), "a point where the lunge began")
	assert_eq(st.at(19, mid), Color.WHITE)
	assert_true(KitMods3.lunge_streak(20, 2, true).at(19, mid) in KitArt.ramp("cyan"), "overclocked: cyan")
	assert_false(KitMods3.lunge_streak(20, 3, false).filled(19, mid - 3), "it thins out")
	var wave := KitMods3.wave_shot(0)
	var c := KitMods3.wave_r + 1
	assert_false(wave.filled(c + 6, c), "the wave is the crescent still, not the sheet")
	await _boot()
	var k := _slot("katana", 0)
	_aim(Vector2.RIGHT)
	k.call(&"swing", Vector2.RIGHT)
	var streaks := game.world.get_children().filter(func(n: Node) -> bool: return n.has_meta(&"lunge_streak"))
	assert_eq(streaks.size(), 1, "a slash with a lunge: one streak")
	assert_lt((streaks[0] as Node2D).position.x, _me().x + Tuning.card_katana_lunge, "behind where the lunge ends")
	# No lunge (an enemy right ahead): no streak.
	for n: Node in streaks:
		n.free()
	await _foe(Vector2(Tuning.card_katana_lunge_gap + 2.0, 0))
	game.loadout().current().ready_in = 0.0
	(Component.find(game.player, Mover) as Mover).stop()
	k.call(&"swing", Vector2.RIGHT)
	assert_eq(game.world.get_children().filter(func(n: Node) -> bool: return n.has_meta(&"lunge_streak")).size(), 0)


## M108.7 (owner 2026-12-10: "Katana + Anticipation secret combo could also work with slow motion
## & its name FOCUS is good"): the kill's slow-motion is the secret combo FOCUS, formed by the
## Katana with Anticipation or with Slow motion, listed once with both. Fails on M108.6 (no FOCUS).
func test_focus_is_a_secret_combo_with_anticipation_or_slow_motion() -> void:
	assert_true(CardCombos.FOCUS in CardCombos.formed(["katana", "", "anticipation", ""]))
	assert_true(CardCombos.FOCUS in CardCombos.formed(["slow_motion", "gold", "", "katana"]))
	assert_false(CardCombos.FOCUS in CardCombos.formed(["slow_motion", "anticipation", "", ""]), "it needs the Katana")
	assert_eq(CardCombos.formed(["katana", "anticipation", "slow_motion", ""]).count(CardCombos.FOCUS), 1, "both: once")
	assert_lte(String(CardCombos.DESC[CardCombos.FOCUS]).length(), 22)
	assert_eq(CardCombos.source(CardCombos.FOCUS), "katana")
	assert_true(KitRoute.GLYPHS.has(CardCombos.FOCUS))
	await _boot()
	var m := _slot("katana", 0)
	assert_false(game.card.has_combo(CardCombos.FOCUS))
	_slot("slow_motion", 2)
	assert_true(game.card.has_combo(CardCombos.FOCUS))
	var foe := await _foe(Vector2(60, 0))
	_weaken(foe)
	m.call(&"swing", Vector2.RIGHT)
	assert_eq(int(m.get(&"kill_slows")), 1, "the kill slows time")
	m.call(&"on_eject")


## M108.9 (owner 2026-12-10: "precedent slash projectile disappear if you dash and slash to send
## another one"): a second wave thrown while the first still flies leaves the first alone.
func test_a_second_wave_leaves_the_first_flying() -> void:
	await _boot()
	var k := _slot("katana", 0, CardModule.OVERCLOCKED)
	_aim(Vector2.RIGHT)
	k.call(&"swing", Vector2.RIGHT)
	await wait_physics_frames(6)
	var first: Node = (k.get(&"_waves") as Array)[0]
	assert_true(is_instance_valid(first) and not first.is_queued_for_deletion())
	(Component.find(game.player, Dasher) as Dasher).try_dash(Vector2.RIGHT)
	await wait_physics_frames(2)
	assert_eq(game.loadout().current().ready_in, 0.0, "the dash gave the slash back")
	k.call(&"swing", Vector2.RIGHT)
	await wait_physics_frames(3)
	assert_true(is_instance_valid(first) and not first.is_queued_for_deletion() and (first as Node2D).visible, "the first wave still flies")
	assert_eq((k.get(&"_waves") as Array).size(), 2)
	# At the end of its range it thins out where it was (it does not just vanish).
	await wait_physics_frames(40)
	assert_eq((k.get(&"_waves") as Array).size(), 0)
	assert_eq(int(k.get(&"wave_fades")), 2, "each wave fades at its end")


## M113.2 (owner 2026-12-10: "looks like it should hit but doesn't, especially bosses"): the slash
## cuts a body the stroke overlaps, measured to its nearest point, not its centre. A ROOT-sized body
## (192 x 156) whose centre is past the old reach but whose front edge is inside it is cut; one
## wholly past the reach is not. Fails on M112b (the centre was out of reach: no cut).
func test_a_big_body_is_cut_where_the_stroke_overlaps_it() -> void:
	await _boot()
	var m := _slot("katana", 0)
	var dir := Vector2.RIGHT if _free(Vector2.RIGHT) > _free(Vector2.LEFT) else Vector2.LEFT
	var old_reach := Tuning.card_katana_reach + Tuning.card_katana_lunge + 14.0
	var big := await _foe(dir * (old_reach + 60.0))
	var cs := big.get_node(^"CollisionShape2D") as CollisionShape2D
	var shape := RectangleShape2D.new()
	shape.size = Vector2(192, 156)
	cs.shape = shape
	_tough(big)
	var front: Vector2 = m.call(&"body_point", big, _me())
	assert_almost_eq(front.distance_to(_me()), old_reach + 60.0 - 96.0, 1.0, "its nearest point is its front edge")
	assert_eq(m.call(&"swing", dir), 1, "the stroke overlaps its front: cut")
	assert_lt(_hp(big), TOUGH, "it took the cut")
	# Wholly past the reach: no cut.
	game.loadout().current().ready_in = 0.0
	await wait_physics_frames(10)
	big.global_position = _me() + dir * (old_reach + 96.0 + 40.0)
	var hp := _hp(big)
	assert_eq(m.call(&"swing", dir), 0, "past the reach, edge and all: no cut")
	assert_almost_eq(_hp(big), hp, 0.01)
