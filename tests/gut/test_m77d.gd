extends GutTest
## M77d: the per-module evolutions (owner 2026-12-04). Evolve overclocked evolves itself and one
## other overclocked module; an evolved module keeps the EVOLVED tab and gains its OWN extra (no
## generic per-tag bonus). One test per evolution: each first checks the module WITHOUT its
## evolution (so it fails on M77c's tree, where no module has one), then with it. Real input
## where it can be (the trigger, Q, G, C, E, walking onto a card or a cache).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m77d_check/runs.jsonl"
const KEYS: Array[StringName] = [&"move_up", &"move_down", &"move_left", &"move_right", &"interact", &"reload", &"shoot",
	&"weapon_prev", &"weapon_next", &"dash", &"flask"]
const PROJECTILE := preload("res://entities/projectile.tscn")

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
	if InputMap.has_action(CardGame.FUSE):
		Input.action_release(CardGame.FUSE)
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


func _boot(seed_n := 7, room := "") -> void:
	CardGame.next_stage_no = maxi(1, CardGame.next_stage_no)   # M85: stage 1, the old first stage, unless a later one is asked (the run starts at the KEY STAGE, 0)
	CardGame.next_seed = seed_n
	CardGame.next_room = room
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func _slot(id: String, state := CardModule.OVERCLOCKED) -> CardModule:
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


func _foes() -> Array[Node]:
	var out: Array[Node] = []
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not e.is_queued_for_deletion():
			out.append(e)
	return out


func _shots() -> Array[Node]:
	var out: Array[Node] = []
	for p in get_tree().get_nodes_in_group(&"player_projectile"):
		if not p.is_queued_for_deletion():
			out.append(p)
	return out


func _pickups() -> int:
	var n := 0
	for p in get_tree().get_nodes_in_group(&"pickup"):
		if not p.is_queued_for_deletion() and StringName(p.get(&"weapon_id")) == CardGame.BIT:
			n += 1
	return n


func _health() -> Health:
	return Component.find(game.player, Health) as Health


func _kill(e: Node) -> void:
	var h := Component.find(e, Health) as Health
	if h != null and not h.dead:
		h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))


func _kill_all() -> void:
	for round_n in 3:
		for e in _foes():
			_kill(e)
		await wait_physics_frames(4)


func _fight(skip := 0) -> StageRoom:
	var found: StageRoom = null
	for r in game.stage.rooms:
		if r.kind == StageRoom.NORMAL and not r.cleared:
			if skip <= 0:
				found = r
				break
			skip -= 1
	game.enter_room(found.index, "")
	game.player.global_position = StageRoom.middle()
	await wait_physics_frames(4)
	return found


func _press(action: StringName) -> void:
	Input.action_press(action)
	await wait_physics_frames(2)
	Input.action_release(action)
	await wait_physics_frames(2)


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


func _no_pause() -> void:
	assert_false(get_tree().paused, "nothing pauses")
	assert_false(RunState.has_time_factor(CardGame.HITSTOP), "no hit-stop")


func _sturdy(foe: Node, hp := 50.0) -> void:
	var h := Component.find(foe, Health) as Health
	h.base_max_hp = hp
	h.hp_ratio = 1.0


# --- Evolve itself ------------------------------------------------------------------------------

func test_evolve_overclocked_evolves_itself_and_one_module_kept_by_id() -> void:
	await _boot()
	var e := _slot("evolve", CardModule.ONE)
	_slot("teleport")
	await wait_physics_frames(2)
	assert_false(e.evolved(), "1.0: nothing evolves")
	assert_false(game.card.module("teleport").evolved())
	game.card.upgrade(game.card.find("evolve"))
	await wait_physics_frames(2)
	assert_true(e.evolved(), "overclocked: Evolve evolves itself")
	assert_true(game.card.module("teleport").evolved(), "and the one other overclocked module")
	assert_eq(String(e.get(&"evolved_module")), "teleport")
	# Ejected and slotted again, the module is evolved again (kept by id).
	var bay := game.card.find("teleport")
	game.card.eject(bay)
	assert_true(game.card.slot_in("teleport", bay, CardModule.OVERCLOCKED))
	await wait_physics_frames(2)
	assert_true(game.card.module("teleport").evolved(), "re-slotted, evolved again")
	game.card.eject(game.card.find("evolve"))
	assert_false(game.card.module("teleport").evolved(), "Evolve ejected: the evolution stops")
	_no_pause()


# --- CONTROL ------------------------------------------------------------------------------------

func test_time_reload_evolved_every_reload_is_perfect() -> void:
	await _boot()
	_hand(["pistol"])
	var m := _slot("time_reload")
	var w := _lo().current()
	# Not evolved: the last round spent starts a plain reload.
	w.mag_left = 1
	Input.action_press(&"shoot")
	await wait_physics_frames(6)
	Input.action_release(&"shoot")
	await wait_physics_frames(2)
	assert_true(w.reloading(), "not evolved: it reloads")
	w.reload_left = 0.0
	w.reload_ticks = -1
	w.mag_left = w.magazine()
	await wait_physics_frames(20)
	var perfect := _lo().perfect_reloads
	m.set_evolved(true)
	w.mag_left = 1
	Input.action_press(&"shoot")
	await wait_physics_frames(6)
	Input.action_release(&"shoot")
	await wait_physics_frames(2)
	assert_false(w.reloading(), "evolved: no reload to wait for")
	assert_eq(_lo().perfect_reloads, perfect + 1, "it was a perfect reload, no R")
	assert_gt(w.hot_left + w.shots, 0, "with its hot rounds")
	assert_gt(int(game.evo_signs.get("time_reload", 0)), 0, "its sign")


func test_infinite_ammo_evolved_starts_the_ramp_full() -> void:
	await _boot()
	var m := _slot("infinite_ammo")
	Input.action_press(&"shoot")
	await wait_physics_frames(3)
	assert_lt(float(m.call(&"rate")), Tuning.card_endless_ramp_cap - 0.1, "not evolved: it ramps up from x1")
	Input.action_release(&"shoot")
	await wait_physics_frames(3)
	m.set_evolved(true)
	Input.action_press(&"shoot")
	await wait_physics_frames(3)
	assert_almost_eq(float(m.call(&"rate")), Tuning.card_endless_ramp_cap, 0.001, "evolved: full at once")
	assert_eq(float(m.get(&"ramp")), 1.0)
	Input.action_release(&"shoot")


func test_auto_fire_evolved_fires_the_holstered_gun_at_full_rate() -> void:
	await _boot()
	_hand(["pistol", "shotgun"])
	var m := _slot("auto_fire")
	m.set(&"aim", Vector2.RIGHT)
	var o := _lo().slots[1]
	m.call(&"_fire_other", _lo())
	var slow := float(m.get(&"_other_in"))
	assert_almost_eq(slow, float(o.value(&"cooldown")) / Tuning.card_autofire_other_rate, 0.001, "not evolved: its slow rate")
	m.set(&"_other_in", 0.0)
	m.set_evolved(true)
	m.call(&"_fire_other", _lo())
	assert_almost_eq(float(m.get(&"_other_in")), float(o.value(&"cooldown")), 0.001, "evolved: its full rate")
	assert_eq(int(m.get(&"other_shots")), 2)


## M90: every switch boosts at every state now; evolved, a kill made during the boost refills it.
func test_quick_draw_evolved_a_kill_refills_the_boost() -> void:
	await _boot()
	assert_true(_lo().give(&"shotgun", 1))
	_lo().select_slot(0)
	var m := _slot("quick_draw")
	await _press(&"weapon_prev")
	assert_eq(int(m.get(&"draws")), 1, "the switch starts the boost")
	await wait_physics_frames(60)
	var left := float(m.get(&"boost_left"))
	var whole := float(m.call(&"boost_s"))   # this file slots modules above the prototype
	assert_lt(left, whole - 0.5, "a second of it has gone")
	m.on_kill(null, null)
	assert_almost_eq(float(m.get(&"boost_left")), left, 0.05, "not evolved: a kill refills nothing")
	m.set_evolved(true)
	m.on_kill(null, null)
	assert_almost_eq(float(m.get(&"boost_left")), whole, 0.001, "evolved: back to full")
	assert_eq(int(m.get(&"refills")), 1)
	m.set(&"boost_left", 0.0)
	m.on_kill(null, null)
	assert_eq(int(m.get(&"refills")), 1, "no boost running: a kill starts none")
	_no_pause()


# --- TIME ---------------------------------------------------------------------------------------

func test_slow_motion_evolved_shots_hang_while_it_runs_then_go_at_once() -> void:
	await _boot()
	var m := _slot("slow_motion", CardModule.ONE)
	m.set(&"held", true)
	await wait_physics_frames(2)
	assert_true(bool(m.get(&"active")))   # M117.6: 1.0 slows (no stop); the shots still hang while it runs
	Input.action_press(&"shoot")
	await wait_physics_frames(4)
	Input.action_release(&"shoot")
	await wait_physics_frames(1)
	assert_eq((m.call(&"hung") as Array).size(), 0, "not evolved: shots fly on")
	m.set(&"held", false)
	await wait_physics_frames(30)
	m.set(&"meter", 1.0)
	m.set_evolved(true)
	m.set(&"held", true)
	await wait_physics_frames(2)
	Input.action_press(&"shoot")
	await wait_physics_frames(4)
	Input.action_release(&"shoot")
	var hung: Array = m.call(&"hung")
	assert_gt(hung.size(), 0, "evolved: they hang")
	# M77d review: each one fired from the same muzzle hangs a step further along its way, so the
	# stack reads as its count (they hung one on another).
	var muzzle := game.player.global_position + Vector2(30, 0)
	var extra: Array[Node2D] = []
	for i in 2:
		var p := RunState.spawn(PROJECTILE, muzzle, {&"kind": &"player_projectile", &"faction": &"player",
			&"velocity": Vector2.RIGHT * 600.0, &"damage": 1.0}) as Node2D
		m.call(&"on_shot", p)
		extra.append(p)
	assert_gt(extra[0].global_position.distance_to(extra[1].global_position), 8.0, "apart, not one on another")
	var shot := hung[0] as Node2D
	var at := shot.global_position
	await wait_physics_frames(10)
	assert_eq(shot.global_position, at, "still where it was")
	var meter := float(m.get(&"meter"))
	assert_lt(meter, 1.0, "the meter drains as usual")
	m.set(&"held", false)
	await wait_physics_frames(3)
	assert_eq((m.call(&"hung") as Array).size(), 0, "time runs: they all go")
	assert_gt(int(m.get(&"released")), 0)
	if is_instance_valid(shot):
		assert_ne(shot.global_position, at, "and it moves on")


func test_anticipation_evolved_slows_enemy_shots_and_wind_ups() -> void:
	await _boot()
	var m := _slot("anticipation")
	var a := RunState.spawn(PROJECTILE, StageRoom.middle() + Vector2(300, -200), {&"kind": &"enemy_projectile", &"faction": &"enemy",
		&"velocity": Vector2(-300, 0), &"damage": 1.0})
	await wait_physics_frames(2)
	assert_almost_eq((a.get(&"velocity") as Vector2).length(), 300.0, 0.5, "not evolved: full speed")
	m.set_evolved(true)
	var b := RunState.spawn(PROJECTILE, StageRoom.middle() + Vector2(300, 200), {&"kind": &"enemy_projectile", &"faction": &"enemy",
		&"velocity": Vector2(-300, 0), &"damage": 1.0})
	await wait_physics_frames(2)
	assert_almost_eq((b.get(&"velocity") as Vector2).length(), 300.0 * Tuning.card_evo_antic_shot, 0.5, "evolved: slowed")
	# A spy's wind-up runs slower.
	var spy := CardFoes.spawn("spy", StageRoom.middle() + Vector2(0, -260))
	await wait_physics_frames(3)
	spy.set(&"_windup_left", 3.0)
	await wait_physics_frames(30)
	var left := float(spy.get(&"_windup_left"))
	assert_almost_eq(3.0 - left, 0.5 * Tuning.card_evo_antic_windup, 0.05, "30 frames took 0.5 s x the share off it")
	assert_gt(int(m.get(&"slowed_windups")), 0)


func test_flask_evolved_holds_one_more_charge_and_heals_two() -> void:
	await _boot()
	var m := _slot("flask")
	assert_eq(int(m.call(&"max_charges")), Tuning.card_flask_charges_1)
	var h := _health()
	h.base_max_hp = 8.0
	h.hp_ratio = 3.0 / 8.0
	await _press(game.module_action("flask"))
	assert_almost_eq(h.hp(), 4.0, 0.01, "not evolved: one heart")
	m.set_evolved(true)
	assert_eq(int(m.call(&"max_charges")), Tuning.card_flask_charges_1 + Tuning.card_evo_flask_charges, "one more charge")
	assert_eq(int(m.get(&"charges")), Tuning.card_flask_charges_1 - 1 + Tuning.card_evo_flask_charges, "it comes full")
	await _press(game.module_action("flask"))
	assert_almost_eq(h.hp(), 4.0 + Tuning.card_evo_flask_heal, 0.01, "evolved: two hearts")


# --- MOVE ---------------------------------------------------------------------------------------

func test_teleport_evolved_leaves_a_decoy_the_enemies_target() -> void:
	await _boot()
	var m := _slot("teleport")
	await _fight()
	var foe := _foes()[0]
	foe.remove_meta(EnemyCommon.SLEEP_META)   # M105: awake now (a room's enemies sleep 0.4 s)
	_sturdy(foe, 500.0)
	(foe as Node2D).global_position = StageRoom.middle() + Vector2(0, 300)
	game.player.global_position = StageRoom.middle()
	assert_true(m.call(&"blink", Vector2.RIGHT))
	assert_eq(EnemyCommon.find_target(foe), game.player, "not evolved: they target the player")
	m.set(&"charges", 3)
	m.set_evolved(true)
	game.player.global_position = StageRoom.middle()
	var from := game.player.global_position
	assert_true(m.call(&"blink", Vector2.LEFT))
	var decoy := EnemyCommon.find_target(foe)
	assert_true(decoy is CardDecoy, "evolved: they target the decoy")
	assert_eq(decoy.global_position, from, "where the player left")
	assert_eq(EnemyCommon.find_player(foe), game.player, "their hits are still the player's")
	await wait_seconds(Tuning.card_evo_decoy_s + 0.3)
	assert_eq(EnemyCommon.find_target(foe), game.player, "then the player again")


## M77d review: a decoy draws the walk, never the hit: a chaser standing on the player still hurts
## it. Fails on c3523d6, where the contact check measured to the decoy and found no Health on it.
func test_teleport_decoy_never_shields_the_player_from_contact() -> void:
	await _boot()
	var m := _slot("teleport")
	await _fight()
	await _kill_all()
	var c := CardFoes.spawn("beetle", StageRoom.middle() + Vector2(0, 200)) as Node2D
	await wait_physics_frames(30)
	for f in _foes():
		if f != c:
			_kill(f)
	_sturdy(c, 500.0)
	await wait_physics_frames(3)
	var h := _health()
	h.base_max_hp = 20.0
	h.hp_ratio = 1.0
	m.set_evolved(true)
	m.set(&"charges", 3)
	game.player.global_position = StageRoom.middle()
	assert_true(m.call(&"blink", Vector2.LEFT))
	assert_true(EnemyCommon.find_target(c) is CardDecoy, "a decoy stands")
	RunState.invincible = false
	var before := h.hp()
	for f in 90:
		c.global_position = game.player.global_position + Vector2(8, 0)
		await wait_physics_frames(1)
	RunState.invincible = true
	assert_lt(h.hp(), before, "the chaser on top of the player hurts it, decoy or not")


## M77d review: after a decoy ends the next one needs Tuning.card_evo_decoy_rest_s (two charges and
## Evolve's quick recovery kept one up all the time); a blink while one stands moves it.
func test_teleport_decoy_rests_between_decoys() -> void:
	await _boot()
	var m := _slot("teleport")
	await _fight()
	m.set_evolved(true)
	m.set(&"charges", 3)
	game.player.global_position = StageRoom.middle()
	assert_true(m.call(&"blink", Vector2.LEFT))
	var first := m.get(&"decoy") as CardDecoy
	assert_true(is_instance_valid(first))
	game.player.global_position = StageRoom.middle() + Vector2(0, 60)
	m.set(&"charges", 3)
	assert_true(m.call(&"blink", Vector2.RIGHT))
	assert_eq(m.get(&"decoy"), first, "a blink while it stands moves it")
	assert_eq(first.global_position, StageRoom.middle() + Vector2(0, 60), "to where the player left")
	assert_eq(int(m.get(&"decoys")), 1)
	await wait_seconds(Tuning.card_evo_decoy_s + 0.2)
	game.player.global_position = StageRoom.middle()
	m.set(&"charges", 3)
	assert_true(m.call(&"blink", Vector2.LEFT))
	assert_null(get_tree().get_first_node_in_group(&"card_decoy"), "no new decoy during the rest")
	await wait_seconds(Tuning.card_evo_decoy_rest_s)
	game.player.global_position = StageRoom.middle()
	m.set(&"charges", 3)
	assert_true(m.call(&"blink", Vector2.LEFT))
	assert_true(get_tree().get_first_node_in_group(&"card_decoy") is CardDecoy, "then one again")
	assert_eq(int(m.get(&"decoys")), 2)


func test_grapple_evolved_the_pulled_enemy_explodes_on_arrival() -> void:
	await _boot()
	var m := _slot("grapple", CardModule.ONE)   # 1.0: no chain to a second enemy, for the measure
	await _fight()
	var foes := _foes()
	for i in range(2, foes.size()):
		_kill(foes[i])
	await wait_physics_frames(3)
	var pulled := foes[0] as Node2D
	var near := foes[1] as Node2D
	_sturdy(pulled)
	_sturdy(near)
	near.process_mode = Node.PROCESS_MODE_DISABLED   # it stands beside the player for the measure
	near.global_position = game.player.global_position + Vector2(50, 60)
	var nh := Component.find(near, Health) as Health
	pulled.global_position = game.player.global_position + Vector2(240, 0)
	assert_true(m.call(&"throw", Vector2.RIGHT))
	await wait_physics_frames(40)
	assert_eq(int(m.get(&"pulls")), 1)
	assert_almost_eq(nh.hp(), 50.0, 0.01, "not evolved: no blast")
	await wait_seconds(Tuning.card_hook_stun_s + 0.2)
	m.set(&"cooldown", 0.0)
	m.set_evolved(true)
	pulled.global_position = game.player.global_position + Vector2(240, 0)
	var ph := Component.find(pulled, Health) as Health
	var php := ph.hp()
	var me := _health().hp()
	assert_true(m.call(&"throw", Vector2.RIGHT))
	await wait_physics_frames(40)
	assert_eq(int(m.get(&"blasts")), 1, "evolved: it exploded on arrival")
	assert_lt(nh.hp(), 50.0, "the enemy beside it is hurt")
	assert_lt(ph.hp(), php - Tuning.card_hook_damage + 0.01, "and the pulled one")
	assert_eq(_health().hp(), me, "never the player")
	near.process_mode = Node.PROCESS_MODE_INHERIT


# --- FORGE --------------------------------------------------------------------------------------

func test_level_up_evolved_every_level_also_gives_a_max_heart() -> void:
	await _boot()
	var m := _slot("level_up")
	var h := _health()
	var hp0 := h.base_max_hp
	m.call(&"level_now")
	assert_eq(String((m.get(&"last") as Dictionary)["kind"]), "upgrade")
	assert_eq(h.base_max_hp, hp0, "not evolved: a rank, no heart")
	m.set_evolved(true)
	for i in 3:
		m.call(&"level_now")
	assert_eq(h.base_max_hp, hp0 + 3.0 * Tuning.card_evo_level_hearts, "evolved: a max heart every level, no cap")
	assert_eq(int(m.get(&"evo_hearts")), 3)


## M99 (FEEDBACK 12): one merge charge per state, one more evolved. Prototype: two guns become
## one; 1.0: a third gun merges into that legendary; overclocked: a fourth; evolved: a fifth.
func test_fusion_merge_charges_follow_the_state() -> void:
	await _boot()
	var m := _slot("fusion", CardModule.PROTOTYPE)
	_hand(["pistol", "laser"], [2, 2])
	await _key(CardGame.MODULE_KEYS[game.module_key("fusion")])
	assert_eq(String(_lo().slots[0].def.id), "bit_gun")
	assert_eq(CardGuns.merges(_lo().slots[0]), 1)
	_lo().set_weapon(&"shotgun", 4)
	assert_eq(_lo().slots.size(), 2)
	await _key(CardGame.MODULE_KEYS[game.module_key("fusion")])
	assert_eq(int(m.get(&"refused")), 1, "prototype: one merge, spent")
	assert_true(m.upgrade())
	assert_true(bool(m.call(&"ready")), "1.0: the FUSE prompt shows")
	assert_eq(String(m.call(&"result")), "bit_gun", "the legendary stays itself")
	await _key(CardGame.MODULE_KEYS[game.module_key("fusion")])
	var w := _lo().slots[0]
	assert_eq(_lo().slots.size(), 1, "the third gun is spent")
	assert_eq(String(w.def.id), "bit_gun")
	assert_eq(w.rank, 4, "it takes the higher rank")
	assert_true(&"shotgun" in w.card_six, "it keeps the shotgun's rank-6 mechanic")
	assert_true(w.has_trait(&"shrapnel"), "the shrapnel trait")
	assert_eq(CardGuns.merges(w), 2, "3 guns in one")
	assert_eq(m.widget_state()["ok"], [false], "1.0 spent: the legendary is not lit")
	assert_eq(String(m.widget_state()["final"]), CardGuns.look_of(w), "the result slot keeps it")
	_lo().set_weapon(&"revolver", 1)
	await _key(CardGame.MODULE_KEYS[game.module_key("fusion")])
	assert_eq(_lo().slots.size(), 2, "1.0: no third merge")
	assert_true(m.upgrade())
	assert_eq(m.widget_state()["ok"], [true, true], "M99.1: a charge left: the legendary stays lit")
	await _key(CardGame.MODULE_KEYS[game.module_key("fusion")])
	assert_eq(_lo().slots.size(), 1, "overclocked: a fourth gun merges")
	assert_true(CardRankSix.mech(w, "revolver"), "the revolver's dead-eye")
	assert_eq(CardGuns.merges(w), 3)
	_lo().set_weapon(&"launcher", 1)
	await _key(CardGame.MODULE_KEYS[game.module_key("fusion")])
	assert_eq(_lo().slots.size(), 2, "overclocked: 4 guns at most")
	m.set_evolved(true)
	await _key(CardGame.MODULE_KEYS[game.module_key("fusion")])
	assert_eq(_lo().slots.size(), 1, "evolved: one more merge")
	assert_eq(CardGuns.merges(w), 4)
	assert_eq(int(m.get(&"infused")), 3)
	# M99.1: the last fusion stays on the widget: the legendary sits in the result slot, "MAX".
	var ws: Dictionary = m.widget_state()
	assert_eq(String(ws["final"]), CardGuns.look_of(w))
	assert_eq(String(ws["need"]), "MAX")
	assert_eq(ws["ok"], [false], "no merge left: not lit")


func test_evolve_evolved_the_holstered_gun_evolves_too() -> void:
	await _boot()
	_hand(["pistol", "shotgun"])
	var e := _slot("evolve", CardModule.ONE)
	await wait_physics_frames(2)
	assert_true(CardGuns.evolved(_lo().slots[0]))
	assert_false(CardGuns.evolved(_lo().slots[1]), "1.0: the holstered gun waits")
	game.card.upgrade(game.card.find("evolve"))
	await wait_physics_frames(2)
	assert_true(e.evolved())
	assert_true(CardGuns.evolved(_lo().slots[1]), "evolved: the holstered gun too")
	assert_eq(_lo().active, 0, "no switch needed")


# --- LOOT ---------------------------------------------------------------------------------------

func test_booster_evolved_every_card_can_be_taken() -> void:
	await _boot()
	var m := _slot("booster")
	m.call(&"add_pack")
	assert_true(m.call(&"open"))
	var cards: Array = (m.get(&"cards") as Array).duplicate()
	assert_eq(cards.size(), 2)
	await wait_seconds(ModCard.LAND + 0.1)
	m.call(&"take", cards[0])
	assert_eq(String((cards[1] as ModCard).out), "fizzled", "not evolved: its sibling fizzles")
	m.set_evolved(true)
	m.call(&"add_pack")
	assert_true(m.call(&"open"))
	cards = (m.get(&"cards") as Array).duplicate()
	for c in cards:
		(c as ModCard).from = Vector2.ZERO   # landed (its drop is real time)
	# Walk onto the first card: it is taken; its sibling stays, its clock stands still.
	game.player.global_position = (cards[0] as ModCard).spot
	await wait_physics_frames(3)
	assert_eq(String((cards[0] as ModCard).out), "taken")
	assert_eq(String((cards[1] as ModCard).out), "", "evolved: the sibling stays")
	await wait_physics_frames(30)
	assert_eq(float((cards[1] as ModCard).age), 0.0, "no clock: it never fizzles")
	game.player.global_position = (cards[1] as ModCard).spot
	await wait_physics_frames(3)
	assert_eq(String((cards[1] as ModCard).out), "taken", "both taken")


func test_crates_evolved_each_crate_holds_two_buffs() -> void:
	await _boot()
	var m := _slot("crates")
	var r := await _fight()
	var list: Array = m.call(&"crates_of", r)
	while list.size() < 2:
		list.append([4 + list.size() * 4, StageRoom.rows - 5, "", false])
	list[0][2] = "bits"
	list[1][2] = "bits"
	game.enter_room(r.index, "")
	await wait_physics_frames(3)
	var crates: Array = m.call(&"standing")
	m.call(&"break_crate", crates[0])
	assert_false(bool(m.call(&"has_buff", "feet")) or bool(m.call(&"has_buff", "hands")), "not evolved: bits only")
	m.set_evolved(true)
	m.call(&"break_crate", crates[1])
	assert_true(bool(m.call(&"has_buff", "feet")) and bool(m.call(&"has_buff", "hands")), "evolved: both buffs, and the bits")
	assert_eq((m.call(&"active_buffs") as Array).size(), 2, "both under the hearts")


func test_lucky_7_evolved_every_lucky_draw_happens_twice() -> void:
	await _boot()
	var l := _slot("lucky_7")
	var g := _slot("gold", CardModule.ONE)
	await _fight()
	var foes := _foes()
	_kill(foes[0])
	await wait_physics_frames(3)
	assert_eq(int(g.get(&"spins")), 1, "not evolved: one spin a gold kill")
	l.set_evolved(true)
	_kill(foes[1])
	await wait_physics_frames(3)
	assert_eq(int(g.get(&"spins")), 3, "evolved: the reel spins twice")
	assert_eq(int(l.get(&"twice")), 1)


## M77d review: a module never needs another: Lucky 7 evolved alone draws every kill's heart
## chance twice. Fails on c3523d6 (alone it never drew anything twice).
func test_lucky_7_evolved_alone_draws_the_kill_hearts_twice() -> void:
	await _boot()
	var l := _slot("lucky_7")
	l.set_evolved(true)
	var kills := 0
	for room_n in 6:
		await _fight()
		for e in _foes():
			_kill(e)
			kills += 1
		await _kill_all()
		if int(l.get(&"twice")) > 0:
			break
	assert_gt(int(l.get(&"twice")), 0, "alone, some draw happened twice (%d kills)" % kills)
	_no_pause()


func test_bank_evolved_the_piggy_gets_a_twin() -> void:
	await _boot()
	var m := _slot("bank")
	await wait_physics_frames(2)
	assert_true(is_instance_valid(m.get(&"piggy")))
	assert_false(is_instance_valid(m.get(&"twin")), "not evolved: one piggy")
	m.set_evolved(true)
	await wait_physics_frames(2)
	var twin := m.get(&"twin") as Piggy
	assert_true(is_instance_valid(twin), "evolved: a twin")
	assert_true(twin.twin)
	await wait_physics_frames(60)
	assert_gt(twin.global_position.distance_to((m.get(&"piggy") as Piggy).global_position), 30.0, "on the player's other side")
	assert_gt(absf(twin.global_position.x - game.player.global_position.x), 60.0, "clear of the held gun (the review)")
	game.card.eject(game.card.find("bank"))
	assert_false(is_instance_valid(twin) and not twin.is_queued_for_deletion(), "it goes with the bank")


# --- RISK ---------------------------------------------------------------------------------------

func test_gold_evolved_every_spin_pays_at_least_seven() -> void:
	await _boot()
	var m := _slot("gold")
	assert_eq(int(m.call(&"bits_of", 4)), 0, "not evolved: a skull pays nothing")
	assert_eq(int(m.call(&"bits_of", 0)), Tuning.card_gold_bits, "a coin its own")
	m.set_evolved(true)
	assert_eq(int(m.call(&"bits_of", 4)), Tuning.card_evo_gold_min, "evolved: a skull pays 7")
	assert_eq(int(m.call(&"bits_of", 3)), Tuning.card_evo_gold_min, "a heart too")
	for i in 20:
		var before := game.bits
		m.call(&"spin")
		assert_gte(game.bits - before, Tuning.card_evo_gold_min, "every spin")


func test_swarm_evolved_extras_fight_for_the_player_then_turn() -> void:
	await _boot()
	var m := _slot("swarm")
	await _fight()
	assert_eq((m.call(&"allies") as Array).size(), 0, "not evolved: no ally")
	m.set_evolved(true)
	await _fight(1)
	var allies: Array = m.call(&"allies")
	assert_gt(allies.size(), 0, "evolved: the extras are allies")
	await wait_seconds(1.0)
	for a in m.call(&"allies"):
		assert_true((a as Node).has_meta(&"card_ally"))
		assert_eq((a as Node).process_mode, Node.PROCESS_MODE_DISABLED, "its own attack is off")
		assert_true(((a as Node).get_node(^"Kit") as KitActor).ally, "the lime ring")
	assert_gt(int(m.get(&"ally_shots")), 0, "they shoot the other enemies")
	for a in m.call(&"allies"):
		# M77d review: the arrival's white frame clears (the kit runs while the body is off).
		assert_eq(float(((a as Node).get_node(^"Kit") as KitActor).get(&"_flash")), 0.0, "not frozen white")
	await wait_seconds(Tuning.card_evo_ally_s)
	assert_eq((m.call(&"allies") as Array).size(), 0, "then they turn")
	assert_gt(int(m.get(&"turned")), 0)
	for e in _foes():
		assert_false(e.has_meta(&"card_ally"))
	_no_pause()


func test_champion_evolved_drops_a_mod_card() -> void:
	await _boot()
	var m := _slot("champion", CardModule.ONE)
	await _fight()
	await wait_seconds(0.8)
	_kill(m.call(&"champion"))
	await wait_physics_frames(4)
	assert_eq(int(m.get(&"dropped_cards")), 0, "not evolved: bits and a heart only")
	m.set_evolved(true)
	await _fight(1)
	await wait_seconds(0.8)
	_kill(m.call(&"champion"))
	await wait_physics_frames(4)
	assert_eq(int(m.get(&"dropped_cards")), 1, "evolved: a mod card")
	var c := (m.get(&"cards") as Array)[0] as ModCard
	c.from = Vector2.ZERO   # landed (its drop is real time)
	var w := _lo().current()
	var mods := w.card_mods.size()
	game.player.global_position = c.spot
	await wait_physics_frames(3)
	assert_eq(c.out, "taken", "walked onto: taken")
	assert_eq(w.card_mods.size(), mods + 1, "its mod on the gun in hand (no Booster needed)")


func test_timer_evolved_the_par_is_longer() -> void:
	await _boot()
	var m := _slot("timer")
	await _fight()
	await wait_physics_frames(3)
	var n := game.enemies_left()
	var plain := Tuning.card_timer_base + Tuning.card_timer_per_enemy * n
	assert_almost_eq(float(m.get(&"par")), plain, 0.01, "not evolved: the plain par")
	m.set_evolved(true)
	await _fight(1)
	await wait_physics_frames(3)
	var n2 := game.enemies_left()
	assert_almost_eq(float(m.get(&"par")), (Tuning.card_timer_base + Tuning.card_timer_per_enemy * n2) * Tuning.card_evo_par_mult, 0.01,
		"evolved: 25% longer")


## The player stands beside the room's cache (landed: its drop is real time), no offer near.
func _beside_cache(m: CardModule) -> void:
	await wait_physics_frames(4)
	var cache := m.get(&"_cache") as CardCache
	cache.time_shift = 1000
	game.offer = {}
	var body := cache.rect()
	game.player.global_position = Vector2(body.position.x - 30.0, body.get_center().y)
	await wait_physics_frames(2)


func test_locked_room_evolved_the_cache_offers_a_core() -> void:
	await _boot()
	var m := _slot("locked_room")
	await _fight()
	await _kill_all()
	await _beside_cache(m)
	await _press(&"interact")
	assert_eq(int(m.get(&"opened")), 1)
	assert_true(game.core.is_empty(), "not evolved: no core")
	m.set_evolved(true)
	await _fight(1)
	await _kill_all()
	await _beside_cache(m)
	await _press(&"interact")
	assert_eq(int(m.get(&"opened")), 2)
	assert_false(game.core.is_empty(), "evolved: an upgrade core")
	assert_eq(int(m.get(&"cores_offered")), 1)


# --- CHAOS / MAP --------------------------------------------------------------------------------

func test_mutation_evolved_e_chooses_between_two_rules_at_the_door() -> void:
	await _boot()
	var m := _slot("mutation")
	await _fight()
	assert_ne(String(m.get(&"rule")), "")
	assert_eq(String(m.get(&"alt")), "", "not evolved: one rule")
	m.set_evolved(true)
	var r := await _fight(1)
	var first := String(m.get(&"rule"))
	var other := String(m.get(&"alt"))
	assert_ne(other, "", "evolved: a second rule")
	assert_ne(other, first)
	var banner := m.get(&"banner") as RuleBanner
	assert_eq(banner.alt, other, "the banner shows it")
	await _press(&"interact")
	assert_eq(String(m.get(&"rule")), other, "E swaps to it")
	assert_eq(int(m.get(&"swaps")), 1)
	assert_eq(String(m.call(&"rule_of", r.index)), other, "kept for the stage")
	await _press(&"interact")
	assert_eq(String(m.get(&"rule")), other, "once")
	_no_pause()


func test_shop_evolved_restocks_one_free_item_after_a_room_cleared() -> void:
	await _boot()
	var m := _slot("shop", CardModule.ONE)
	var memo: Dictionary = game.memo["shop"]
	(memo["sold"] as Dictionary)["heart"] = true
	await _fight()
	await _kill_all()
	await wait_physics_frames(4)
	assert_true(bool(m.call(&"sold", "heart")), "not evolved: it stays sold out")
	m.set_evolved(true)
	await _fight(1)
	await _kill_all()
	await wait_physics_frames(4)
	assert_false(bool(m.call(&"sold", "heart")), "evolved: restocked")
	assert_eq(int(m.call(&"price", "heart")), 0, "free")
	assert_eq(int(m.get(&"restocks")), 1)


func test_path_evolved_a_picked_room_gives_double_rewards() -> void:
	await _boot()
	var m := _slot("path")
	var dealt: Array[StageRoom] = []
	for r in game.stage.rooms:
		if dealt.size() < 2 and bool(m.call(&"deals", r.index)):
			dealt.append(r)
	assert_eq(dealt.size(), 2)
	m.call(&"deal", dealt[0].index, "fight")
	m.call(&"deal", dealt[1].index, "fight")
	assert_eq(int(m.call(&"reward_mult", dealt[0].index)), 1, "not evolved: x1")
	game.enter_room(dealt[0].index, "")
	game.player.global_position = StageRoom.middle()
	await wait_physics_frames(4)
	var before := _pickups() + game.bits
	_kill(_foes()[0])
	await wait_physics_frames(3)
	assert_eq(_pickups() + game.bits - before, Tuning.card_bits_per_kill, "not evolved: a kill's bits")
	m.set_evolved(true)
	game.enter_room(dealt[1].index, "")
	game.player.global_position = StageRoom.middle()
	await wait_physics_frames(4)
	assert_eq(int(m.call(&"reward_mult", dealt[1].index)), Tuning.card_evo_path_mult)
	before = _pickups() + game.bits
	_kill(_foes()[0])
	await wait_physics_frames(3)
	assert_eq(_pickups() + game.bits - before, Tuning.card_bits_per_kill * Tuning.card_evo_path_mult, "evolved: double")
