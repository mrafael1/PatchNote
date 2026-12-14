extends GutTest
## M109 (owner 2026-12-09 / 2026-12-10, the v21 modules mockup): the Transform and the Trainer
## modules and their secret combo ALPHA. Every test here fails on the M108.6 tree (no such modules
## in CardModules, no ALPHA in CardCombos, no beast, no team).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m109_check/runs.jsonl"
const DT := 1.0 / 60.0


## A boss's body: an "enemy" that says card_boss.
class FakeBoss:
	extends Node2D
	var card_boss := true
	var card_plain := true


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


func _kill(e: Node, source: StringName = &"") -> void:
	var h := Component.find(e, Health) as Health
	if h != null and not h.dead:
		h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position, source))


func _kill_all() -> void:
	for round_n in 3:
		for e in _foes():
			_kill(e)
		await wait_physics_frames(4)
	for p in get_tree().get_nodes_in_group(&"enemy_projectile"):
		p.queue_free()
	await wait_physics_frames(1)


func _slot(id: String, bay: int, state := 0) -> CardModule:
	assert_true(game.card.slot_in(id, bay, state), "slot %s in bay %d" % [id, bay])
	return game.card.module(id)


func _me() -> Vector2:
	return game.player.global_position


func _pin() -> PlayerInput:
	return game.player.get(&"input") as PlayerInput


func _aim(dir: Vector2) -> void:
	_pin().aim_dir = dir


## An enemy `off` from the player, frozen so it stays put (a trojan: 12 HP, slow).
func _foe(off: Vector2, id := "trojan") -> Node2D:
	var foe := CardFoes.spawn(id, _me() + off) as Node2D
	await wait_physics_frames(2)
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	foe.global_position = _me() + off
	return foe


## `foe` is left with 1 HP (a hit nobody owns).
func _weaken(foe: Node) -> void:
	var h := Component.find(foe, Health) as Health
	h.take(DamageInfo.make(h.hp() - 1.0, &"projectile", &"player", _me(), &"test"))


func _hp(foe: Node) -> float:
	return (Component.find(foe, Health) as Health).hp()


func _tough(foe: Node, hp := 40.0) -> void:
	var h := Component.find(foe, Health) as Health
	h.min_max_hp = hp
	h.hp_ratio = 1.0


## The gauge filled by kills the module hears (no enemy needed).
func _fill(t: CardModule) -> void:
	for i in Tuning.card_beast_kills:
		t.on_kill(null, DamageInfo.make(1.0, &"projectile", &"player"))


## The form started through its key.
func _beast(t: CardModule) -> void:
	_fill(t)
	t.set(&"pressed", true)
	t.tick(DT)
	assert_true(bool(t.call(&"in_form")), "the form runs")


func _streams() -> Array[int]:
	var out: Array[int] = []
	for s: RandomNumberGenerator in [RunState.director_rng, RunState.gameplay_rng, RunState.loot_rng, RunState.pick_rng]:
		out.append(s.state)
	return out


func _player_shots() -> int:
	var n := 0
	for p in get_tree().get_nodes_in_group(&"player_projectile"):
		if not p.is_queued_for_deletion():
			n += 1
	return n + RunState.pending_count(&"player_projectile")


## A weakened trojan `off` from the player, captured. Returns the trainer's team size.
func _capture(tr: CardModule, off := Vector2(50, 0), id := "trojan") -> int:
	var foe := await _foe(off, id)
	_weaken(foe)
	assert_true(bool(tr.call(&"capture", foe)), "captured")
	await wait_physics_frames(2)
	return (tr.get(&"team") as Array).size()


func _fight_room(n: int) -> int:
	for r: StageRoom in game.stage.rooms:
		if r.kind == StageRoom.NORMAL and r.spawns.size() >= n and r.index != game.current:
			return r.index
	return -1


# --- the pool -----------------------------------------------------------------------------------

func test_both_modules_are_registered_with_their_tags_teeth_and_combo() -> void:
	assert_true(CardModules.has("transform") and CardModules.has("trainer"))
	assert_eq(CardModules.ids().size(), 33, "M134: thirty-three (M109: twenty-eight)")
	assert_eq(CardModules.tag_of("transform"), "CHAOS")
	assert_eq(CardModules.tag_of("trainer"), "CONTROL")
	assert_eq(CardCombos.EDGES["transform"], ["mint", "red"])
	assert_eq(CardCombos.EDGES["trainer"], ["cyan", "mint"])
	assert_eq(CardCombos.members(CardCombos.ALPHA), ["trainer", "transform"])
	assert_true(CardCombos.ALPHA in CardCombos.formed(["transform", "gold", "trainer"]), "card-wide: both slotted, anywhere")
	assert_false(CardCombos.ALPHA in CardCombos.formed(["transform", "gold"]))
	assert_lte(String(CardCombos.DESC[CardCombos.ALPHA]).length(), 22)
	assert_eq(String(CardCombos.SOURCE[CardCombos.ALPHA]), "transform")
	assert_ne(CardCombos.link_colour("trainer", "transform"), "", "Trainer right over Transform snaps (mint)")
	assert_true(KitRoute.GLYPHS.has("ALPHA"), "the combo's glyph on the chip")
	for id: String in ["transform", "trainer"]:
		assert_gt(KitCard.icon(id, CardModules.tag_of(id)).count(), 20, "%s has its icon" % id)
		assert_true(KitStates.COLOUR.has(id) and KitStates.PLATES.has(id) and id in KitStates.BY_LEVEL, "%s: a widget per state" % id)
		var seen := {}
		for st in 3:
			seen[KitCard.widget(id, {}, 0.0, st, false).img.get_data()] = true
		assert_eq(seen.size(), 3, "%s: three different widgets" % id)
	for key: StringName in [&"beast_on", &"beast_swipe", &"beast_slam", &"beast_roar", &"monster_capture", &"monster_level", &"monster_down"]:
		assert_true(SoundKit.CARD.has(key), "%s is a card sound" % key)
		assert_true(Sound.NAMED.has(key), "%s: its player is named (the hash's node counter)" % key)


func test_the_offer_the_boot_flag_and_the_key_can_bring_them() -> void:
	await _boot()
	var seen := {}
	var offers := CardOffers.new()
	for i in 60:
		seen[String(offers.debug_next(game.card).get("id", ""))] = true
	assert_true(seen.has("transform") and seen.has("trainer"))
	assert_eq(game.module_key_label("transform"), "", "not slotted: no key")


## M109.2 (owner 2026-12-10: "booster should be space too, flask too, fusion too; when multiple are
## held ... 2 spaces, one goes to Q => 3, one space, one Q, one C"): the keyed modules share the
## module keys down the bays; Q leaves "previous weapon" only while a second one holds it.
## Fails on M109.1 (a fixed key each: F, C, G; Parry and Transform both on SPACE).
func test_the_module_keys_are_shared_down_the_bays() -> void:
	await _boot()
	var before := InputMap.action_get_events(&"weapon_prev").size()
	for id: String in ["parry", "transform", "booster", "flask", "fusion"]:
		assert_true(id in CardGame.KEYED)
	_slot("booster", 1)
	await wait_physics_frames(2)
	assert_eq(game.module_key_label("booster"), "SPACE", "one keyed module: SPACE")
	assert_eq(String(KitCard.mod_keys.get("booster", "")), "SPACE", "the widget's cap")
	assert_eq(InputMap.action_get_events(&"weapon_prev").size(), before, "Q is still the previous weapon")
	_slot("flask", 3)
	_slot("transform", 0)
	await wait_physics_frames(2)
	assert_eq(game.module_key_label("transform"), "SPACE", "the first down the bays")
	assert_eq(game.module_key_label("booster"), "Q")
	assert_eq(game.module_key_label("flask"), "C")
	assert_eq(game.module_key_label("gold"), "", "a module with no action: no key")
	assert_eq(InputMap.action_get_events(&"weapon_prev").size(), before - 1, "Q is lent while a second module holds it")
	# The booster's key opens a pack; SPACE does not any more.
	var bo: CardModule = game.card.module("booster")
	bo.set(&"packs", 2)
	Input.action_press(game.module_action("transform"))
	await wait_physics_frames(2)
	Input.action_release(game.module_action("transform"))
	assert_eq(int(bo.get(&"packs")), 2, "SPACE is the Transform's")
	Input.action_press(game.module_action("booster"))
	await wait_physics_frames(2)
	Input.action_release(game.module_action("booster"))
	assert_eq(int(bo.get(&"packs")), 1, "Q opens the pack")
	assert_true(game.card.swap(0, "gold"))
	assert_true(game.card.swap(3, "swarm"))
	await wait_physics_frames(2)
	assert_eq(game.module_key_label("booster"), "SPACE", "alone again: back on SPACE")
	assert_eq(InputMap.action_get_events(&"weapon_prev").size(), before, "and Q is given back")


# --- Transform ---------------------------------------------------------------------------------

func test_kills_fill_the_gauge_and_it_is_kept_between_rooms() -> void:
	await _boot()
	var t := _slot("transform", 0)
	assert_eq(int(t.get(&"gauge")), 0)
	var foe := await _foe(Vector2(120, 0))
	_kill(foe)
	await wait_physics_frames(2)
	assert_eq(int(t.get(&"gauge")), 1, "a kill, a cell")
	t.set(&"pressed", true)
	t.tick(DT)
	assert_false(bool(t.call(&"in_form")), "the key on a gauge that is not full does nothing")
	for i in 5:
		t.on_kill(null, DamageInfo.make(1.0, &"projectile", &"player"))
	assert_eq(int(t.get(&"gauge")), 6)
	var side := String(game.room().doors.keys()[0])
	game.enter_room(int(game.room().doors[side]), Stage.OPPOSITE[side])
	await wait_physics_frames(2)
	assert_eq(int(t.get(&"gauge")), 6, "kept in the next room")
	assert_almost_eq(float(t.widget_state()["gauge"]), 0.5, 0.01, "the widget reads it live")
	_fill(t)
	assert_eq(int(t.get(&"gauge")), Tuning.card_beast_kills, "never past full")
	assert_true(bool(t.widget_state()["full"]))


func test_q_on_a_full_gauge_starts_the_form_6_s_then_9_s_from_1_0() -> void:
	await _boot()
	var t := _slot("transform", 0)
	_beast(t)
	assert_eq(int(t.get(&"gauge")), 0, "the gauge is spent")
	assert_almost_eq(float(t.get(&"form_left")), Tuning.card_beast_s, 0.05)
	assert_true(game.beast())
	var kit := game.player.get_node(^"Kit") as KitActor
	assert_eq(kit.beast, "beast", "the player is drawn as the beast")
	assert_gt(kit.beast_bar, 0.9, "the form's bar over it")
	# Kills in form do not fill the gauge.
	t.on_kill(null, DamageInfo.make(1.0, &"projectile", &"player"))
	assert_eq(int(t.get(&"gauge")), 0)
	t.tick(Tuning.card_beast_s + 0.1)
	assert_false(bool(t.call(&"in_form")), "it ends on its own")
	assert_eq(kit.beast, "", "the suit is back")
	assert_eq(int(t.get(&"roars")), 0, "no roar under overclocked")
	game.card.upgrade(0)
	_beast(t)
	assert_almost_eq(float(t.get(&"form_left")), Tuning.card_beast_s_1, 0.05, "9 s from 1.0")


func test_a_hit_in_form_costs_a_second_not_a_heart() -> void:
	await _boot()
	RunState.invincible = false
	var health := Component.find(game.player, Health) as Health
	var t := _slot("transform", 0)
	while RunState.in_grace():
		await wait_physics_frames(2)
	_beast(t)
	var hp := health.hp()
	var left := float(t.get(&"form_left"))
	assert_false(health.take(DamageInfo.make(1.0, &"contact", &"enemy", _me() + Vector2(30, 0))), "the hit does not land")
	assert_eq(health.hp(), hp, "no heart lost")
	assert_almost_eq(float(t.get(&"form_left")), left - Tuning.card_beast_hit_cost, 0.01, "one second of form")
	assert_eq(int(t.get(&"hits_taken")), 1)
	assert_true(health.is_invulnerable(), "a moment nothing hurts")
	# Out of form the same hit costs a heart.
	t.tick(20.0)
	assert_false(bool(t.call(&"in_form")))
	await wait_physics_frames(40)
	assert_true(health.take(DamageInfo.make(1.0, &"contact", &"enemy", _me() + Vector2(30, 0))))
	assert_lt(health.hp(), hp)
	RunState.invincible = true


func test_in_form_the_guns_the_katana_and_auto_fire_wait() -> void:
	await _boot()
	var t := _slot("transform", 0)
	var foe := await _foe(Vector2(150, 0))
	_tough(foe)
	_aim(Vector2.RIGHT)
	_beast(t)
	assert_true(bool(game.player.get(&"fire_locked")))
	var card0: Dictionary = game.tower.card(0)
	assert_true(bool(card0["locked"]), "the weapon card wears the lock")
	assert_false(bool(card0["active"]), "and is dimmed")
	var shots := _player_shots()
	for i in 6:
		_pin().fire = true   # (the real input rewrites it every tick: set, then tick, in one step)
		_aim(Vector2.RIGHT)
		t.tick(DT)
		game.player.call(&"_physics_process", DT)
	_pin().fire = false
	await wait_physics_frames(2)
	assert_eq(_player_shots(), shots, "the fire button swipes, no gun fires")
	assert_gt(int(t.get(&"swipes")), 0)
	# Auto-fire and the Katana wait too.
	var af := _slot("auto_fire", 1)
	var k := _slot("katana", 2)
	var auto := int(af.get(&"shots"))
	var cuts := int(k.get(&"swings"))
	for i in 8:
		_pin().fire = true
		_aim(Vector2.RIGHT)
		af.tick(DT)
		game.call(&"_blade_tick", DT)
	_pin().fire = false
	assert_eq(int(af.get(&"shots")), auto, "Auto-fire holds its fire")
	assert_eq(int(k.get(&"swings")), cuts, "the blade stays at the hip")
	# The form ends: Auto-fire owns the fire button again; without it the gun is free.
	t.tick(20.0)
	assert_false(game.beast())
	assert_true(bool(game.player.get(&"fire_locked")), "Auto-fire's lock is back")
	assert_false(bool(game.tower.card(0)["locked"]))
	game.card.eject(1)
	assert_false(bool(game.player.get(&"fire_locked")))


func test_the_claws_hit_a_wide_cone_toward_the_cursor() -> void:
	await _boot()
	var t := _slot("transform", 0)
	var front := await _foe(Vector2(70, 0))
	var side := await _foe(Vector2(50, 40))
	var back := await _foe(Vector2(-70, 0))
	var far := await _foe(Vector2(Tuning.card_beast_swipe_reach + 60.0, 0))
	for f: Node in [front, side, back, far]:
		_tough(f)
	_beast(t)
	assert_eq(int(t.call(&"swipe", Vector2.RIGHT)), 2, "the two in the cone")
	assert_eq(_hp(front), 40.0 - Tuning.card_beast_swipe)
	assert_eq(_hp(side), 40.0 - Tuning.card_beast_swipe)
	assert_eq(_hp(back), 40.0, "not behind")
	assert_eq(_hp(far), 40.0, "not past the reach")
	assert_eq(int(t.call(&"swipe", Vector2.RIGHT)), -1, "the claws recover first")
	t.tick(Tuning.card_beast_swipe_s + 0.01)
	assert_eq(int(t.call(&"swipe", Vector2.RIGHT)), 2)
	# Out of form there are no claws.
	t.tick(20.0)
	assert_eq(int(t.call(&"swipe", Vector2.RIGHT)), -1)


func test_1_0_the_dash_key_is_a_leap_slam_that_hurts_and_stuns_where_it_lands() -> void:
	await _boot()
	var t := _slot("transform", 0)
	_aim(Vector2.RIGHT)
	_beast(t)
	# PROTOTYPE: the dash key is the dash.
	_pin().dash_pressed = true
	game.call(&"_beast_keys")
	assert_true(_pin().dash_pressed, "the press is left to the dash")
	assert_false(bool(t.call(&"leap", Vector2.RIGHT)))
	_pin().dash_pressed = false
	t.tick(20.0)
	game.card.upgrade(0)
	_beast(t)
	var from := _me()
	var near := await _foe(Vector2(Tuning.card_beast_leap + 40.0, 0))
	var out := await _foe(Vector2(Tuning.card_beast_leap + Tuning.card_beast_slam_reach + 120.0, 0))
	var boss := FakeBoss.new()
	game.world.add_child(boss)
	boss.add_to_group(&"enemy")
	boss.global_position = _me() + Vector2(Tuning.card_beast_leap, 50)
	_tough(near)
	_tough(out)
	near.process_mode = Node.PROCESS_MODE_INHERIT   # (a body something else stopped is not stunned twice)
	from = _me()
	_aim(Vector2.RIGHT)
	_pin().dash_pressed = true
	game.call(&"_beast_keys")
	assert_false(_pin().dash_pressed, "the leap took the press: no dash, no blink")
	t.tick(DT)
	assert_eq(int(t.get(&"leaps")), 1)
	assert_true(bool(t.call(&"leaping")))
	assert_true((Component.find(game.player, Health) as Health).is_invulnerable(), "nothing hurts in the air")
	for i in 30:
		t.tick(DT)
	assert_false(bool(t.call(&"leaping")), "it landed")
	assert_almost_eq(_me().x - from.x, Tuning.card_beast_leap, 4.0, "a leap's length toward the cursor")
	assert_eq(_hp(near), 40.0 - Tuning.card_beast_slam, "the landing's damage")
	assert_eq(_hp(out), 40.0, "not past the zone")
	assert_true(bool(t.call(&"stunned", near)), "and its stun")
	assert_false(bool(t.call(&"stunned", boss)), "never a boss")
	assert_false(bool(t.call(&"leap", Vector2.LEFT)), "the leap cools")
	t.tick(Tuning.card_beast_slam_stun + 0.05)
	RunState.game_time += Tuning.card_beast_slam_stun + 0.05
	t.tick(DT)
	assert_false(bool(t.call(&"stunned", near)), "the stun ends")
	boss.remove_from_group(&"enemy")
	boss.free()


func test_a_leap_stops_before_a_wall() -> void:
	await _boot()
	var t := _slot("transform", 0, CardModule.ONE)
	_beast(t)
	var area := StageRoom.floor_rect()
	game.player.global_position = Vector2(area.end.x - 60.0, _me().y)
	assert_true(bool(t.call(&"leap", Vector2.RIGHT)))
	for i in 30:
		t.tick(DT)
	assert_lt(_me().x, area.end.x, "inside the room")
	assert_false(bool(game.player.get(&"movement_locked")), "the body is free again")


func test_overclocked_kills_extend_the_form_and_it_ends_on_a_roar() -> void:
	await _boot()
	var t := _slot("transform", 0, CardModule.OVERCLOCKED)
	var a := await _foe(Vector2(200, 0))
	var b := await _foe(Vector2(-240, 60))
	var boss := FakeBoss.new()
	game.world.add_child(boss)
	boss.add_to_group(&"enemy")
	_beast(t)
	a.process_mode = Node.PROCESS_MODE_INHERIT
	b.process_mode = Node.PROCESS_MODE_INHERIT
	var left := float(t.get(&"form_left"))
	t.on_kill(null, DamageInfo.make(1.0, &"projectile", &"player"))
	assert_almost_eq(float(t.get(&"form_left")), left + Tuning.card_beast_kill_s, 0.01, "+1.5 s a kill")
	for i in 20:
		t.on_kill(null, DamageInfo.make(1.0, &"projectile", &"player"))
	assert_almost_eq(float(t.get(&"form_given")), Tuning.card_beast_cap_s, 0.01, "15 s a form at most")
	t.tick(Tuning.card_beast_cap_s + 1.0)
	assert_false(bool(t.call(&"in_form")))
	assert_eq(int(t.get(&"roars")), 1, "the roar")
	assert_true(bool(t.call(&"stunned", a)) and bool(t.call(&"stunned", b)), "the whole room")
	assert_true((a.get_node(^"Kit") as KitActor).stunned, "stars over it")
	assert_false(bool(t.call(&"stunned", boss)), "never a boss")
	RunState.game_time += Tuning.card_beast_roar_stun + 0.1
	t.tick(DT)
	assert_false(bool(t.call(&"stunned", a)), "for 2 s")
	# An eject in form: no roar.
	_beast(t)
	game.card.eject(0)
	assert_eq(int(t.get(&"roars")), 1)
	assert_false(game.beast())
	boss.remove_from_group(&"enemy")
	boss.free()


func test_evolved_the_form_holds_the_last_elite_s_attack_once() -> void:
	await _boot()
	var t := _slot("transform", 0)
	_beast(t)
	t.set_evolved(true)
	assert_false(bool(t.call(&"elite_attack")), "no elite killed yet")
	var elite := CardFoes.spawn(KitStage.ELITE, _me() + Vector2(260, 0)) as Node2D
	await wait_physics_frames(3)
	t.on_kill(elite, DamageInfo.make(1.0, &"projectile", &"player"))
	_kill(elite)
	await wait_physics_frames(3)
	assert_ne(String(t.get(&"last_elite")), "")
	var shots := _player_shots()
	t.set(&"pressed", true)
	t.tick(DT)
	assert_eq(int(t.get(&"elite_attacks")), 1)
	assert_eq(_player_shots() - shots, Tuning.card_beast_evo_shots, "a ring of shots")
	t.set(&"pressed", true)
	t.tick(DT)
	assert_eq(int(t.get(&"elite_attacks")), 1, "once a form")
	t.set_evolved(false)
	t.tick(20.0)
	_beast(t)
	assert_false(bool(t.call(&"elite_attack")), "only evolved")


func test_the_eject_ends_the_form_and_the_gauge_goes_with_the_chip() -> void:
	await _boot()
	var before := InputMap.action_get_events(&"weapon_prev").size()
	var t := _slot("transform", 0)
	assert_eq(InputMap.action_get_events(&"weapon_prev").size(), before, "Q stays the previous weapon while it is slotted")
	for i in 5:
		t.on_kill(null, DamageInfo.make(1.0, &"projectile", &"player"))
	assert_true(game.card.swap(0, "gold"), "swapped out")
	assert_eq(InputMap.action_get_events(&"weapon_prev").size(), before)
	assert_true(game.card.swap(0, "transform"))
	assert_eq(int(game.card.module("transform").get(&"gauge")), 5, "the chip kept its fill")


# --- Trainer -----------------------------------------------------------------------------------

func test_only_a_weak_common_enemy_can_be_captured() -> void:
	await _boot()
	var tr := _slot("trainer", 0)
	var foe := await _foe(Vector2(50, 0))
	assert_false(bool(tr.call(&"capturable", foe)), "at full HP: no")
	var h := Component.find(foe, Health) as Health
	h.take(DamageInfo.make(h.max_hp() * 0.5, &"projectile", &"player", _me(), &"test"))
	assert_false(bool(tr.call(&"capturable", foe)), "at half: no")
	h.take(DamageInfo.make(h.hp() - h.max_hp() * Tuning.card_trainer_capture_hp, &"projectile", &"player", _me(), &"test"))
	assert_true(bool(tr.call(&"capturable", foe)), "at 25%: yes")
	tr.tick(DT)
	var kit := foe.get_node(^"Kit") as KitActor
	assert_eq(kit.capture, 1, "it wears the mint ring")
	assert_true(kit.capture_key, "and the key, beside the player")
	assert_true(bool(tr.widget_state()["near"]), "the widget's lamp")
	# Too far for E.
	foe.global_position = _me() + Vector2(Tuning.card_trainer_reach + 40.0, 0)
	assert_null(tr.call(&"capture_target"))
	tr.tick(DT)
	assert_eq(kit.capture, 1, "the ring stays")
	assert_false(kit.capture_key)
	# An elite, a boss and a carrier: never.
	var elite := CardFoes.spawn(KitStage.ELITE, _me() + Vector2(0, 80)) as Node2D
	await wait_physics_frames(3)
	_weaken(elite)
	assert_false(bool(tr.call(&"capturable", elite)), "never an elite")
	assert_false(bool(tr.call(&"capture", elite)))
	var boss := FakeBoss.new()
	game.world.add_child(boss)
	boss.add_to_group(&"enemy")
	assert_false(bool(tr.call(&"capturable", boss)), "never a boss")
	var carrier := await _foe(Vector2(-60, 0))
	_weaken(carrier)
	carrier.set_meta(CardGame.CARRY_META, {"id": "gold"})
	assert_false(bool(tr.call(&"capturable", carrier)), "never a module carrier")
	assert_eq((tr.get(&"team") as Array).size(), 0)
	boss.remove_from_group(&"enemy")
	boss.free()


func test_e_beside_it_captures_it_without_a_kill() -> void:
	await _boot()
	var tr := _slot("trainer", 0)
	var foe := await _foe(Vector2(50, 0), "beetle")
	_weaken(foe)
	var kills := game.kills
	var bits := get_tree().get_nodes_in_group(&"pickup").size()
	game.press(&"interact")
	await wait_physics_frames(3)
	assert_eq(int(tr.get(&"captures")), 1)
	assert_false(is_instance_valid(foe) and foe.is_in_group(&"enemy"), "it left the room's enemies")
	assert_eq(game.kills, kills, "no kill")
	assert_eq(get_tree().get_nodes_in_group(&"pickup").size(), bits, "no bits")
	var team: Array = tr.get(&"team")
	assert_eq(team.size(), 1)
	assert_eq(String(team[0]["look"]), "beetle", "it keeps its kind")
	assert_eq(int(team[0]["lv"]), 1)
	var nodes: Array = tr.call(&"nodes")
	assert_eq(nodes.size(), 1)
	var node := nodes[0] as TeamMonster
	assert_false(node.is_in_group(&"enemy"), "the monster is no enemy")
	assert_eq(game.enemies_left(), 0)
	var cage: Dictionary = (tr.widget_state()["team"] as Array)[0]
	assert_eq(String(cage["look"]), "beetle", "the cage shows it")
	assert_eq(int(cage["hp"]), int(cage["max"]))


func test_a_champion_joins_at_level_3_and_a_horde_enemy_can_be_captured() -> void:
	await _boot()
	var tr := _slot("trainer", 0, CardModule.ONE)
	var champ := await _foe(Vector2(50, 0))
	champ.set_meta(&"card_champion", true)
	_weaken(champ)
	assert_true(bool(tr.call(&"capture", champ)))
	assert_eq(int((tr.get(&"team") as Array)[0]["lv"]), Tuning.card_trainer_champion_lv)
	var horde := await _foe(Vector2(-50, 0), "beetle")
	horde.set_meta(&"card_swarm", true)
	_weaken(horde)
	assert_true(bool(tr.call(&"capture", horde)), "a horde enemy too")


func test_the_team_is_1_2_3_by_state_and_a_full_team_captures_nothing() -> void:
	await _boot()
	var tr := _slot("trainer", 0)
	assert_eq(await _capture(tr), 1)
	var foe := await _foe(Vector2(50, 0))
	_weaken(foe)
	tr.tick(DT)
	assert_eq((foe.get_node(^"Kit") as KitActor).capture, 2, "the ring is grey")
	assert_false(bool(tr.call(&"capture", foe)), "TEAM FULL")
	assert_eq(int(tr.get(&"refusals")), 1)
	assert_true(is_instance_valid(foe) and foe.is_in_group(&"enemy"), "it stays an enemy")
	assert_true(bool(tr.widget_state()["full"]))
	game.card.upgrade(0)
	assert_true(bool(tr.call(&"capture", foe)), "1.0: a second cage")
	var third := await _foe(Vector2(-50, 0))
	_weaken(third)
	assert_false(bool(tr.call(&"capture", third)), "and no third")
	assert_eq(int(tr.get(&"refusals")), 2)
	game.card.upgrade(0)
	assert_true(bool(tr.call(&"capture", third)), "overclocked: three")
	assert_eq((tr.get(&"team") as Array).size(), 3)


func test_a_captured_enemy_does_not_block_the_room_s_clear() -> void:
	await _boot()
	var tr := _slot("trainer", 0)
	var fight := _fight_room(2)
	assert_gt(fight, -1, "a fight room")
	game.enter_room(fight, "")
	await wait_physics_frames(4)
	var foes := _foes()
	assert_gt(foes.size(), 1)
	var last: Node = null
	for e in foes:
		if last == null and tr.call(&"capturable", e) == false and e.get(&"card_plain") != true and not e.has_meta(CardGame.CARRY_META):
			last = e
		else:
			_kill(e)
	assert_not_null(last, "a common enemy to keep")
	await wait_physics_frames(4)
	for e in _foes():
		if e != last:
			_kill(e)   # what a death left behind (a split)
	await wait_physics_frames(4)
	assert_false(game.room().cleared, "one enemy left")
	_weaken(last)
	assert_true(bool(tr.call(&"capture", last)))
	var key := String(last.get_meta(CardGame.SPAWN_KEY)) if last.has_meta(CardGame.SPAWN_KEY) else ""
	await wait_physics_frames(4)
	assert_true(game.room().cleared, "the room is cleared with the monster in it")
	assert_eq((tr.call(&"nodes") as Array).size(), 1)
	if key != "":
		assert_true(game.room().killed.has(key), "it does not come back on a later visit")


func test_the_team_follows_into_the_next_room() -> void:
	await _boot()
	var tr := _slot("trainer", 0)
	await _capture(tr)
	var node := (tr.call(&"nodes") as Array)[0] as TeamMonster
	var side := String(game.room().doors.keys()[0])
	game.enter_room(int(game.room().doors[side]), Stage.OPPOSITE[side])
	await wait_physics_frames(3)
	assert_true(is_instance_valid(node) and node.is_inside_tree(), "the same body")
	assert_lt(node.global_position.distance_to(_me()), Tuning.card_trainer_follow + 30.0, "beside the player")
	# And it walks after the player.
	await _kill_all()
	game.player.global_position = StageRoom.floor_rect().get_center()
	node.global_position = _me() + Vector2(260, 0)
	for i in 60:
		tr.tick(DT)
	assert_lt(node.global_position.distance_to(_me()), 130.0, "it came back to the player")


func test_a_monster_fights_and_levels_with_its_own_kills() -> void:
	await _boot()
	var tr := _slot("trainer", 0)
	await _capture(tr)
	var team: Array = tr.get(&"team")
	var node := (tr.call(&"nodes") as Array)[0] as TeamMonster
	# The player's own kill levels nothing.
	var mine := await _foe(Vector2(120, 0), "beetle")
	_kill(mine)
	await wait_physics_frames(2)
	assert_eq(int(team[0]["kills"]), 0)
	# It walks to the enemy and hits it until it dies.
	var prey := await _foe(Vector2(160, 0), "beetle")
	var hp := _hp(prey)
	for i in 400:
		tr.tick(DT)
		if not is_instance_valid(prey) or (Component.find(prey, Health) as Health).dead:
			break
	assert_true(not is_instance_valid(prey) or (Component.find(prey, Health) as Health).dead, "the monster killed it (%.1f HP)" % hp)
	await wait_physics_frames(2)
	assert_eq(int(team[0]["kills"]), 1, "its own kill")
	assert_eq(int(tr.get(&"team_kills")), 1)
	assert_eq(int(team[0]["lv"]), 1)
	tr.call(&"credit", 0)
	assert_eq(int(team[0]["lv"]), 2, "LV 2 at %d kills" % Tuning.card_trainer_levels[0])
	assert_eq(node.lv, 2, "its bar says so")
	for i in Tuning.card_trainer_levels[3]:
		tr.call(&"credit", 0)
	assert_eq(int(team[0]["lv"]), 5, "LV 5 at most")
	assert_eq(int(team[0]["hp"]), 5, "more HP with the levels")
	assert_gt(float(tr.call(&"damage_at", 5)), float(tr.call(&"damage_at", 1)), "and it hits harder")


func test_the_team_goes_for_the_enemy_the_player_last_hit() -> void:
	await _boot()
	var tr := _slot("trainer", 0)
	await _capture(tr)
	var node := (tr.call(&"nodes") as Array)[0] as TeamMonster
	var near := await _foe(Vector2(90, 0))
	var far := await _foe(Vector2(-200, 40))
	_tough(near)
	_tough(far)
	tr.on_shot_hit(null, far, far.global_position)
	assert_eq(tr.get(&"focus"), far)
	for i in 200:
		tr.tick(DT)
	assert_lt(_hp(far), 40.0, "it hit the focus")
	assert_eq(_hp(near), 40.0, "and left the nearer one")
	assert_lt(node.global_position.distance_to(far.global_position), 60.0)


func test_a_captured_shooter_keeps_its_shot() -> void:
	await _boot()
	var tr := _slot("trainer", 0)
	await _capture(tr, Vector2(50, 0), "spy")
	assert_eq(String(tr.call(&"attack_of", "spy")), "shot")
	assert_eq(String(tr.call(&"attack_of", "beetle")), "melee")
	assert_eq(String(tr.call(&"attack_of", "worm")), "lunge")
	assert_eq(String(tr.call(&"attack_of", "bomb")), "blast")
	var prey := await _foe(Vector2(200, 0))
	_tough(prey)
	var shots := _player_shots()
	for i in 90:
		tr.tick(DT)
	assert_gt(int(tr.get(&"team_shots")), 0, "it fires")
	assert_gt(_player_shots() + int(40.0 - _hp(prey)), shots, "a player's shot of its own")


func test_a_fallen_monster_sleeps_until_the_room_is_cleared() -> void:
	await _boot()
	var tr := _slot("trainer", 0)
	var fight := _fight_room(2)
	game.enter_room(fight, "")
	await wait_physics_frames(4)
	var prey := _foes()[0] as Node2D
	var foe := await _foe(Vector2(50, 0))
	_weaken(foe)
	assert_true(bool(tr.call(&"capture", foe)))
	var team: Array = tr.get(&"team")
	var node := (tr.call(&"nodes") as Array)[0] as TeamMonster
	# An enemy's shot hurts it.
	var hp := int(team[0]["hp"])
	RunState.spawn(Shooter.PROJECTILE, node.global_position + Vector2(0, -6), {&"kind": &"enemy_projectile", &"faction": &"enemy",
		&"velocity": Vector2.ZERO, &"damage": 1.0})
	await wait_physics_frames(2)
	for e in _foes():
		e.process_mode = Node.PROCESS_MODE_DISABLED
		(e as Node2D).global_position = _me() + Vector2(300, 0)
	prey.global_position = _me() + Vector2(300, 0)
	node.global_position = _me() + Vector2(-100, 0)
	tr.tick(DT)
	assert_eq(int(team[0]["hp"]), hp - 1, "a shot costs it a point")
	tr.call(&"hurt", 0, 99.0)
	assert_true(bool(team[0]["asleep"]), "at 0 HP it falls asleep")
	assert_true(node.asleep)
	assert_eq(int(tr.get(&"falls")), 1)
	assert_true(bool((tr.widget_state()["team"] as Array)[0]["asleep"]), "its cage shows it")
	var at := node.global_position
	var prey_hp := _hp(prey)
	for i in 60:
		tr.tick(DT)
	assert_eq(node.global_position, at, "a sleeper does not move")
	assert_eq(_hp(prey), prey_hp, "nor fight")
	assert_false(game.room().cleared)
	await _kill_all()
	await wait_physics_frames(4)
	assert_true(game.room().cleared)
	assert_false(bool(team[0]["asleep"]), "the clear wakes it")
	assert_eq(int(team[0]["hp"]), int(tr.call(&"max_hp_at", 1)), "at full HP")
	assert_eq(int(tr.get(&"wakes")), 1)


func test_on_eject_the_team_leaves_with_the_module() -> void:
	await _boot()
	var tr := _slot("trainer", 0, CardModule.ONE)
	await _capture(tr)
	await _capture(tr, Vector2(-50, 0), "beetle")
	var nodes: Array = tr.call(&"nodes")
	assert_eq(nodes.size(), 2)
	var foe := await _foe(Vector2(50, 0))
	_weaken(foe)
	tr.tick(DT)
	game.card.eject(0)
	await wait_physics_frames(2)
	assert_eq((tr.get(&"team") as Array).size(), 0, "the team is gone")
	for n: Variant in nodes:
		assert_false(is_instance_valid(n), "its bodies too")
	assert_eq((foe.get_node(^"Kit") as KitActor).capture, 0, "and the rings")
	# A chip swapped out carries its team back.
	var tr2 := _slot("trainer", 0, CardModule.ONE)
	foe.global_position = _me() + Vector2(50, 0)
	assert_true(bool(tr2.call(&"capture", foe)))
	tr2.call(&"credit", 0)
	tr2.call(&"credit", 0)
	assert_true(game.card.swap(0, "gold"))
	await wait_physics_frames(2)
	assert_eq((tr2.call(&"nodes") as Array).size(), 0)
	assert_true(game.card.swap(0, "trainer", CardModule.ONE))
	var back := game.card.module("trainer")
	assert_eq((back.get(&"team") as Array).size(), 1, "the swapped chip kept its team")
	assert_eq(int((back.get(&"team") as Array)[0]["lv"]), 2)


func test_overclocked_a_level_5_monster_grows_and_gains_a_shockwave() -> void:
	await _boot()
	var tr := _slot("trainer", 0, CardModule.ONE)
	await _capture(tr)
	for i in Tuning.card_trainer_levels[3]:
		tr.call(&"credit", 0)
	var node := (tr.call(&"nodes") as Array)[0] as TeamMonster
	var prey := await _foe(Vector2(100, 0))
	_tough(prey, 200.0)
	for i in 400:
		tr.tick(DT)
	assert_false(node.big, "1.0: a LV 5 monster is its own size")
	assert_eq(int(tr.get(&"waves")), 0)
	game.card.upgrade(0)
	for i in 400:
		tr.tick(DT)
	assert_true(node.big, "overclocked: it grows")
	assert_gt(int(tr.get(&"waves")), 0, "and throws its shockwave")
	assert_true(bool((tr.widget_state()["team"] as Array)[0]["big"]), "a star in its cage")


func test_evolved_the_team_s_shots_carry_the_gun_s_bullet_mods() -> void:
	await _boot()
	var tr := _slot("trainer", 0)
	await _capture(tr, Vector2(50, 0), "spy")
	var gun := game.loadout().current()
	gun.card_mods.append({"id": "pierce", "gold": false})
	var node := (tr.call(&"nodes") as Array)[0] as TeamMonster
	tr.call(&"_fire", 0, node, Vector2.RIGHT, 1.0)
	await wait_physics_frames(1)
	var plain := get_tree().get_nodes_in_group(&"player_projectile")[-1]
	assert_eq(int(plain.get(&"pierce_left")), 0, "not evolved: a plain shot")
	tr.set_evolved(true)
	tr.call(&"_fire", 0, node, Vector2.RIGHT, 1.0)
	await wait_physics_frames(1)
	var shot := get_tree().get_nodes_in_group(&"player_projectile")[-1]
	assert_gt(int(shot.get(&"pierce_left")), 0, "evolved: the gun's pierce rides it")


# --- ALPHA -------------------------------------------------------------------------------------

func test_alpha_the_beast_wears_the_best_monster_and_the_team_is_in_a_frenzy() -> void:
	await _boot()
	var t := _slot("transform", 0)
	var tr := _slot("trainer", 2, CardModule.ONE)
	assert_true(game.card.has_combo(CardCombos.ALPHA), "card-wide")
	# With an empty team: the plain beast.
	_beast(t)
	assert_eq(String(t.get(&"alpha")), "")
	assert_eq((game.player.get_node(^"Kit") as KitActor).beast, "beast")
	t.tick(20.0)
	await _capture(tr, Vector2(50, 0), "beetle")
	await _capture(tr, Vector2(-50, 0), "spy")
	tr.call(&"credit", 1)
	tr.call(&"credit", 1)
	assert_eq(String(tr.call(&"alpha_look")), "spy", "the highest level")
	assert_false(bool(tr.call(&"frenzy")))
	var fired := game.combos_fired
	_beast(t)
	assert_eq(String(t.get(&"alpha")), "spy")
	var kit := game.player.get_node(^"Kit") as KitActor
	assert_eq(kit.beast, "spy", "the beast takes its shape")
	assert_gt(kit.px, KitActor.PX, "big")
	assert_gt(game.combos_fired, fired, "the combo fires")
	assert_true(bool(tr.call(&"frenzy")))
	var team: Array = tr.get(&"team")
	var hp := int(team[0]["hp"])
	tr.call(&"hurt", 0, 99.0)
	assert_eq(int(team[0]["hp"]), hp, "in a frenzy it cannot fall")
	team[0]["cool"] = 1.0
	tr.tick(0.1)
	assert_almost_eq(float(team[0]["cool"]), 1.0 - 0.1 * Tuning.card_alpha_frenzy, 0.001, "attacks x1.5")
	assert_true(((tr.call(&"nodes") as Array)[0] as TeamMonster).frenzy, "the mark over it")
	# The form ends: the frenzy too.
	t.tick(20.0)
	assert_false(bool(tr.call(&"frenzy")))
	assert_eq(kit.px, KitActor.PX)
	tr.call(&"hurt", 0, 99.0)
	assert_true(bool(team[0]["asleep"]))
	# Without Trainer: no ALPHA.
	game.card.eject(2)
	_beast(t)
	assert_eq(String(t.get(&"alpha")), "")


# --- determinism, looks ----------------------------------------------------------------------------

func test_the_beast_and_the_team_draw_no_stream() -> void:
	await _boot()
	var t := _slot("transform", 0, CardModule.OVERCLOCKED)
	var tr := _slot("trainer", 1, CardModule.OVERCLOCKED)
	var foe := await _foe(Vector2(50, 0), "spy")
	_weaken(foe)
	var prey := await _foe(Vector2(120, 0))
	_tough(prey, 500.0)
	t.set_evolved(true)
	t.set(&"last_elite", "virus")
	_aim(Vector2.RIGHT)
	var before := _streams()
	# (Nothing dies here: a kill's drop is the loot stream's own draw.)
	assert_true(bool(tr.call(&"capture", foe)))
	for i in Tuning.card_trainer_levels[3]:
		tr.call(&"credit", 0)
	_beast(t)
	t.call(&"swipe", Vector2.RIGHT)
	assert_true(bool(t.call(&"leap", Vector2.RIGHT)))
	t.set(&"pressed", true)
	for i in 120:
		t.tick(DT)
		tr.tick(DT)
	assert_eq(int(t.get(&"elite_attacks")), 1)
	assert_gt(int(tr.get(&"team_shots")) + int(tr.get(&"waves")), 0)
	t.tick(30.0)
	assert_eq(int(t.get(&"roars")), 1)
	assert_eq(_streams(), before, "no draw on any RunState stream")


func test_no_hit_stop_and_no_rings_under_reduce_flashing() -> void:
	await _boot()
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	var t := _slot("transform", 0, CardModule.OVERCLOCKED)
	var foe := await _foe(Vector2(70, 0))
	_tough(foe)
	_beast(t)
	var stops := game.blade_stops
	var fx := game.world.get_child_count()
	assert_eq(int(t.call(&"swipe", Vector2.RIGHT)), 1)
	assert_eq(game.blade_stops, stops, "no hit-stop")
	t.call(&"roar")
	assert_eq(game.world.get_child_count(), fx + 1, "the claws' arc only (its white frame skipped), no ring")


func test_the_beast_has_three_poses_and_never_wears_red_or_gold() -> void:
	var seen := {}
	for pose in 3:
		seen[KitMods4.beast(pose, 0).img.get_data()] = true
	assert_eq(seen.size(), 3, "idle, swipe, slam")
	assert_ne(KitMods4.beast(0, 0).img.get_data(), KitMods4.beast(0, 1).img.get_data(), "idle breathes")
	var b := KitMods4.beast(1, 0)
	var bad := {}
	for name: String in ["red", "gold"]:
		for c: Color in KitArt.ramp(name):
			bad[c.to_rgba32()] = true
	var n := 0
	for y in b.h:
		for x in b.w:
			if bad.has(b.at(x, y).to_rgba32()):
				n += 1
	assert_eq(n, 0, "the beast is the player's cyan suit")
	# A captured monster wears the team's mint.
	var m := KitMods4.recolour(KitArt.sprite("beetle", 0), "mint")
	var mint := {}
	for c: Color in KitArt.ramp("mint"):
		mint[c.to_rgba32()] = true
	var mn := 0
	for y in m.h:
		for x in m.w:
			if mint.has(m.at(x, y).to_rgba32()):
				mn += 1
	assert_gt(mn, 30)


## Owner 2026-12-10 ("when you de transform to human again => small invincibility window"): the
## form's end leaves card_beast_end_iframes of invulnerability. Fails without it (none after the form).
func test_the_form_s_end_leaves_a_short_invulnerability() -> void:
	await _boot()
	var t := _slot("transform", 0)
	_beast(t)
	RunState.invincible = false
	var health := Component.find(game.player, Health) as Health
	health.set(&"_invuln_until", -1.0)
	t.set(&"form_left", 0.01)
	t.tick(0.05)
	assert_false(bool(t.call(&"in_form")), "the form is over")
	assert_true(health.is_invulnerable(), "nothing hurts right after")
	RunState.game_time += Tuning.card_beast_end_iframes + 0.05
	assert_false(health.is_invulnerable(), "only for a moment")
	RunState.invincible = true
