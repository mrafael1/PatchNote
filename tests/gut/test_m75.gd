extends GutTest
## M75 (the third batch of modules, the owner's "let's build next module batch"): Quick-draw,
## Grapple, Flask, Mutation, Bank and Shop, each in three states; the shotgun / launcher shells
## in a big magazine; the bullet-mod tiles off the barrel. Real input where it can be: the
## shoot / switch / dash / C / E / move actions. Nothing here pauses.
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m75_check/runs.jsonl"
const KEYS: Array[StringName] = [&"move_up", &"move_down", &"move_left", &"move_right", &"interact", &"reload", &"shoot",
	&"weapon_prev", &"weapon_next", &"dash", &"flask"]
const NEW: Array[String] = ["bank", "flask", "grapple", "mutation", "quick_draw", "shop"]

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


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	return e


func _press(action: StringName) -> void:
	Input.action_press(action)
	await wait_physics_frames(2)
	Input.action_release(action)
	await wait_physics_frames(2)


## Wall-clock seconds (the offer's throw runs on real time; --fixed-fps runs the tree ahead).
func _real(seconds: float) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		await wait_process_frames(1)


func _no_pause() -> void:
	assert_false(get_tree().paused, "nothing pauses")
	assert_false(RunState.has_time_factor(CardGame.HITSTOP), "no hit-stop")


## Walks the player (real move input) to `to` (world px); true when it got within `close`.
func _walk_to(to: Vector2, close := 10.0, frames := 600) -> bool:
	for i in frames:
		var d := to - game.player.global_position
		if d.length() <= close:
			break
		for a: StringName in [&"move_up", &"move_down", &"move_left", &"move_right"]:
			Input.action_release(a)
		if d.x > close * 0.5:
			Input.action_press(&"move_right")
		elif d.x < -close * 0.5:
			Input.action_press(&"move_left")
		if d.y > close * 0.5:
			Input.action_press(&"move_down")
		elif d.y < -close * 0.5:
			Input.action_press(&"move_up")
		await wait_physics_frames(1)
	for a: StringName in [&"move_up", &"move_down", &"move_left", &"move_right"]:
		Input.action_release(a)
	await wait_physics_frames(8)
	return game.player.global_position.distance_to(to) <= close * 2.0


# --- the registry and the art ------------------------------------------------------------------

func test_twenty_one_modules_and_the_six_new_ones_have_art_states_and_sounds() -> void:
	var ids := CardModules.ids()
	assert_eq(ids.size(), 28, "M109: twenty-eight")
	for id in NEW:
		assert_true(id in ids, id)
		assert_true(KitStates.COLOUR.has(id) and KitStates.PLATES.has(id), "%s: its colour and plate" % id)
		var a := KitCard.widget(id, KitCard.sweep_state(id, {}, 0.1), 0.2).img.get_data()
		var b := KitCard.widget(id, KitCard.sweep_state(id, {}, 0.9), 0.2).img.get_data()
		assert_true(a != b, "%s: a live widget" % id)
		assert_eq(KitCard.icon(id, CardModules.tag_of(id)).w, 16)
		assert_gt(KitCard.icon(id, CardModules.tag_of(id)).count(), 30, "%s: an icon, not the blank square" % id)
	assert_eq([CardModules.tag_of("quick_draw"), CardModules.tag_of("grapple"), CardModules.tag_of("flask"), CardModules.tag_of("mutation"),
		CardModules.tag_of("bank"), CardModules.tag_of("shop")], ["CONTROL", "MOVE", "TIME", "CHAOS", "LOOT", "MAP"])
	assert_true(CardModules.replaces_dash("grapple"))
	for key: StringName in [&"inst_done_chaos", &"inst_done_map", &"hook_throw", &"hook_pull", &"flask_drink", &"piggy_shot", &"rule_on"]:
		assert_true(SoundKit.CARD.has(key), String(key))
	assert_eq(KitStates.colour("bank"), "mint", "Bank wears no new gold")


# --- Quick-draw --------------------------------------------------------------------------------

## M90 (owner 2026-12-07): no charge and no condition: the switch itself starts the boost.
func test_quick_draw_a_switch_boosts_every_shot_for_a_few_seconds() -> void:
	await _boot()
	RunState.invincible = true
	assert_true(game.loadout().give(&"shotgun", 1))
	game.loadout().select_slot(0)
	var m := _slot("quick_draw")
	assert_eq(m.call(&"holstered"), game.loadout().slots[1])
	assert_false(bool(m.call(&"boosting")), "nothing before a switch")
	# No boost yet: a plain shot.
	var w := game.loadout().current()
	w.ready_in = 0.0
	var before := _shots()
	assert_true(game.loadout().try_fire(Vector2.RIGHT))
	await wait_physics_frames(1)
	for p in _shots():
		if not (p in before):
			assert_false(p.has_meta(&"card_draw"), "no boost before a switch")
	# The switch (Q, the real key's action) starts it at once: nothing was charged.
	await _press(&"weapon_prev")
	assert_eq(game.loadout().active, 1)
	assert_eq(int(m.get(&"draws")), 1, "a boost started")
	assert_true(bool(m.call(&"boosting")))
	assert_almost_eq(float(m.get(&"boost_left")), Tuning.card_qd_boost_s, 0.2, "the prototype's 2 s")
	w = game.loadout().current()
	var plain := float(w.value(&"damage"))
	w.ready_in = 0.0
	before = _shots()
	assert_true(game.loadout().try_fire(Vector2.RIGHT))
	await wait_physics_frames(1)
	var boosted: Array[Node] = []
	for p in _shots():
		if not (p in before) and p.has_meta(&"card_draw"):
			boosted.append(p)
	assert_gt(boosted.size(), 0, "its pellets are boosted")
	for p in boosted:
		assert_almost_eq(float(p.get_meta(&"card_big")), Tuning.card_qd_scale, 0.01, "drawn a little bigger")
		assert_almost_eq(float(p.get(&"damage")), plain * Tuning.card_qd_mult, 0.01, "x2 damage")
	# Every shot of the window, not only the first.
	w.ready_in = 0.0
	before = _shots()
	assert_true(game.loadout().try_fire(Vector2.RIGHT))
	await wait_physics_frames(1)
	var again := 0
	for p in _shots():
		if not (p in before) and p.has_meta(&"card_draw"):
			again += 1
	assert_gt(again, 0, "the second shot is boosted too")
	assert_true(game.sound.played.has(&"reload_perfect"), "its cue")
	# It runs out.
	await wait_physics_frames(int(Tuning.card_qd_boost_s * 60.0) + 10)
	assert_false(bool(m.call(&"boosting")), "over after its seconds")
	_no_pause()


func test_quick_draw_states_3s_then_6s_then_x3() -> void:
	await _boot()
	assert_true(game.loadout().give(&"shotgun", 1))
	game.loadout().select_slot(0)
	var m := _slot("quick_draw")
	assert_eq([Tuning.card_qd_boost_s, Tuning.card_qd_boost_s_1, Tuning.card_qd_mult, Tuning.card_qd_mult_2], [2.0, 4.0, 2.0, 3.0], "the owner's numbers (M103: 2 s / 4 s)")
	assert_eq([float(m.call(&"boost_s")), float(m.call(&"mult"))], [2.0, 2.0], "prototype: x2 for 2 s (M103)")
	var ws: Dictionary = m.call(&"widget_state")
	assert_eq([int(ws["secs"]), int(ws["mult"]), bool(ws["on"])], [2, 2, false])
	game.card.upgrade(game.card.find("quick_draw"))
	assert_eq([float(m.call(&"boost_s")), float(m.call(&"mult"))], [4.0, 2.0], "1.0: x2 for 4 s (M103)")
	game.card.upgrade(game.card.find("quick_draw"))
	assert_eq([float(m.call(&"boost_s")), float(m.call(&"mult"))], [4.0, 3.0], "overclocked: x3 for 4 s (M103)")
	await _press(&"weapon_prev")
	assert_eq(int(m.get(&"draws")), 1)
	assert_almost_eq(float(m.get(&"boost_left")), 4.0, 0.2)
	ws = m.call(&"widget_state")
	assert_eq([int(ws["secs"]), int(ws["mult"]), bool(ws["on"])], [4, 3, true])
	# A second switch starts it again from the top (M104: once the boost has run out).
	while bool(m.call(&"boosting")):
		await wait_physics_frames(5)
	await _press(&"weapon_prev")
	assert_eq(int(m.get(&"draws")), 2)
	assert_almost_eq(float(m.get(&"boost_left")), 4.0, 0.2, "a new switch refills it")
	# Each state has its own widget.
	var shown := {}
	for st in 3:
		shown[KitCard.widget("quick_draw", {"on": true, "boost": 1.0, "level": st, "secs": 3 if st == 0 else 6, "mult": 3 if st == 2 else 2}, 0.0).img.get_data()] = true
	assert_eq(shown.size(), 3, "three different widgets")
	game.card.eject(game.card.find("quick_draw"))
	assert_false(bool(m.call(&"boosting")), "ejected: the boost stops")


# --- Grapple -----------------------------------------------------------------------------------

func _one_foe(at: Vector2) -> Node2D:
	var foes := _foes()
	for i in range(1, foes.size()):
		_kill(foes[i])
	await wait_physics_frames(3)
	var foe := foes[0] as Node2D
	var h := Component.find(foe, Health) as Health
	h.base_max_hp = 50.0
	h.hp_ratio = 1.0
	foe.global_position = at
	return foe


func test_grapple_takes_the_dash_key_hurts_and_pulls_a_normal_enemy_and_never_the_player() -> void:
	await _boot()
	var m := _slot("grapple", CardModule.ONE)
	assert_true(bool(game.player.get(&"dash_locked")), "it takes the dash's place")
	await _fight()
	var foe: Node2D = await _one_foe(StageRoom.middle() + Vector2(220, 0))
	var h := Component.find(foe, Health) as Health
	var hp := h.hp()
	var me := game.player.global_position
	assert_true(m.call(&"throw", Vector2.RIGHT))
	await wait_physics_frames(30)
	assert_almost_eq(h.hp(), hp - Tuning.card_hook_damage, 0.01, "the hook hurts")
	assert_eq(int(m.get(&"pulls")), 1, "and pulls")
	assert_lt(foe.global_position.distance_to(game.player.global_position), Tuning.card_hook_stop + 30.0, "the enemy came to the player")
	assert_lt(game.player.global_position.distance_to(me), 4.0, "the player never moves")
	assert_true(bool(m.call(&"stunned", foe)), "1.0: stunned")
	assert_eq(foe.process_mode, Node.PROCESS_MODE_DISABLED)
	await wait_seconds(Tuning.card_hook_stun_s + 0.2)
	assert_false(bool(m.call(&"stunned", foe)), "the stun ends")
	assert_ne(foe.process_mode, Node.PROCESS_MODE_DISABLED)
	# The dash key itself (the real action): a throw while it is cool.
	m.set(&"cooldown", 0.0)
	var throws := int(m.get(&"throws"))
	Input.action_press(&"dash")
	await wait_physics_frames(2)
	Input.action_release(&"dash")
	await wait_physics_frames(2)
	assert_eq(int(m.get(&"throws")), throws + 1, "the dash key throws")
	assert_true(game.sound.played.has(&"hook_throw") and game.sound.played.has(&"hook_pull"))
	await wait_process_frames(2)
	assert_eq((game.player.get_node(^"Kit") as KitActor).ring, &"blink", "its cooldown ring")
	_no_pause()
	game.card.eject(game.card.find("grapple"))
	assert_false(bool(game.player.get(&"dash_locked")), "ejected: the dash is back")


func test_grapple_only_hurts_an_elite_and_overclocked_jumps_to_a_second_enemy() -> void:
	await _boot(7, StageRoom.ELITE)
	var m := _slot("grapple", CardModule.OVERCLOCKED)
	await wait_physics_frames(10)
	var elite: Node2D = null
	for e in _foes():
		if e.get(&"card_elite") == true:
			elite = e
	assert_not_null(elite)
	elite.process_mode = Node.PROCESS_MODE_DISABLED   # it stands still for the measure
	var others := _foes().filter(func(e: Node) -> bool: return e != elite)
	for e in others:
		_kill(e)
	await wait_physics_frames(3)
	elite.global_position = game.player.global_position + Vector2(200, 0)
	var at := elite.global_position
	var h := Component.find(elite, Health) as Health
	var hp := h.hp()
	assert_true(m.call(&"throw", Vector2.RIGHT))
	await wait_physics_frames(30)
	assert_lt(h.hp(), hp, "the elite is hurt")
	assert_eq(int(m.get(&"pulls")), 0, "never pulled")
	assert_lt(elite.global_position.distance_to(at), 2.0)
	# Overclocked: the jump to a second enemy within reach.
	var foe := CardFoes.spawn("trojan", at + Vector2(0, 120)) as Node2D
	await wait_physics_frames(4)
	var fh := Component.find(foe, Health) as Health
	fh.base_max_hp = 50.0
	fh.hp_ratio = 1.0
	var fhp := fh.hp()
	m.set(&"cooldown", 0.0)
	assert_true(m.call(&"throw", Vector2.RIGHT))
	await wait_physics_frames(40)
	assert_eq(int(m.get(&"chains")), 1, "it jumped")
	assert_lt(fh.hp(), fhp, "and hurt the second one")
	elite.process_mode = Node.PROCESS_MODE_INHERIT


## Found by the M75 hitch run: an enemy killed while stunned left a freed key in the stun list.
func test_a_stunned_enemy_can_die() -> void:
	await _boot()
	var m := _slot("grapple", CardModule.ONE)
	await _fight()
	var foe: Node2D = await _one_foe(StageRoom.middle() + Vector2(200, 0))
	m.call(&"stun", foe)
	_kill(foe)
	foe.queue_free()
	await wait_physics_frames(3)
	assert_false(is_instance_valid(foe), "gone while stunned")
	await wait_seconds(Tuning.card_hook_stun_s + 0.1)
	assert_true((m.get(&"_stunned") as Dictionary).is_empty(), "forgotten, with no error")


# --- Flask -------------------------------------------------------------------------------------

func test_flask_drinks_on_c_refuses_at_full_health_and_refills_by_kills() -> void:
	await _boot()
	var m := _slot("flask")
	await wait_physics_frames(2)
	assert_eq(game.module_key_label("flask"), "SPACE", "M109.2: alone on the card, SPACE drinks")
	assert_eq(int(m.get(&"charges")), 1, "found full")
	var h := _health()
	# At full health: refused.
	await _press(game.module_action("flask"))
	assert_eq(int(m.get(&"refused")), 1, "a drink at full health is refused")
	assert_eq(int(m.get(&"charges")), 1, "and nothing spent")
	assert_true(game.sound.played.has(&"fountain_no"), "its small cue")
	h.hp_ratio = (h.max_hp() - 1.0) / h.max_hp()
	var hp := h.hp()
	await _press(game.module_action("flask"))
	assert_almost_eq(h.hp(), hp + Tuning.card_flask_heal, 0.01, "one heart back")
	assert_eq(int(m.get(&"charges")), 0)
	assert_true(game.sound.played.has(&"flask_drink"))
	# Kills refill it.
	m.set(&"kills", Tuning.card_flask_kills - 1)
	await _fight()
	_kill(_foes()[0])
	await wait_physics_frames(3)
	assert_eq(int(m.get(&"charges")), 1, "a charge back after its kills")
	# 1.0: two charges; overclocked: a shield.
	game.card.upgrade(game.card.find("flask"))
	assert_eq(int(m.call(&"max_charges")), Tuning.card_flask_charges_1)
	assert_eq(int(m.get(&"charges")), 2, "the new charge comes full")
	game.card.upgrade(game.card.find("flask"))
	RunState.invincible = false
	RunState._grace_until = -1.0
	h.hp_ratio = (h.max_hp() - 1.0) / h.max_hp()
	await _press(game.module_action("flask"))
	assert_true(bool(m.call(&"shielded")), "overclocked: the shield")
	assert_true((game.player.get_node(^"Kit") as KitActor).shield)
	hp = h.hp()
	h._invuln_until = -1.0
	h.take(DamageInfo.make(1.0, &"contact", &"enemy", game.player.global_position))
	assert_eq(h.hp(), hp, "a hit is blocked")
	assert_eq(int(m.get(&"blocked")), 1)
	_no_pause()
	await wait_seconds(Tuning.card_flask_shield_s + 0.1)
	assert_false(bool(m.call(&"shielded")), "the shield ends")
	RunState.invincible = true


# --- Mutation ----------------------------------------------------------------------------------

func test_mutation_gives_each_fight_room_a_rule_with_a_banner_and_no_gravity() -> void:
	await _boot()
	var m := _slot("mutation")
	await wait_physics_frames(2)   # the sound watcher sees the module before its first room
	var r := await _fight()
	var rule := String(m.get(&"rule"))
	assert_true(rule in KitMods2.RULES, "a room rule: %s" % rule)
	assert_eq(String(m.call(&"rule_of", r.index)), rule, "kept for the room")
	assert_false("burst" in (m.call(&"pool") as Array), "a prototype draws from the six")
	assert_ne(rule, "burst")
	var banners := game._ui.get_children().filter(func(c: Node) -> bool: return c is RuleBanner)
	assert_eq(banners.size(), 1, "the banner")
	assert_false(RunState.rules.gravity_enabled, "no rule touches gravity")
	assert_true(game.sound.played.has(&"rule_on"))
	_no_pause()
	await wait_seconds(RuleBanner.LIFE + 0.1)
	assert_false(is_instance_valid(m.get(&"banner")), "the banner goes by itself")
	# 1.0 (owner, M75 review: no door preview): the bonus rule joins the pool.
	game.card.upgrade(game.card.find("mutation"))
	assert_eq((m.call(&"pool") as Array).size(), 7)
	assert_true("burst" in (m.call(&"pool") as Array), "1.0: BIT BURST can be drawn")
	assert_false(&"rule_signs" in game.room_view, "no badges by the doors")
	await _kill_all()
	assert_eq(String(m.get(&"rule")), "", "the rule lifts with the clear")
	# Bit burst: every kill bursts into more bits.
	assert_not_null(await _room_with(m, "burst"))
	var foe2 := _foes()[0] as Node2D
	var b2 := _pickups()
	_kill(foe2)
	await wait_physics_frames(3)
	assert_eq(_pickups() - b2, Tuning.card_bits_per_kill + Tuning.card_rule_burst_bits, "the burst")
	assert_eq(int(m.get(&"bursts")), 1)
	await _kill_all()
	assert_eq(String(m.get(&"rule")), "", "the rule lifts with the clear")


func _room_with(m: CardModule, rule: String) -> StageRoom:
	for r in game.stage.rooms:
		if r.kind == StageRoom.NORMAL and not r.cleared and not r.visited:
			(m.call(&"_memo") as Dictionary)[r.index] = rule
			game.enter_room(r.index, "")
			game.player.global_position = StageRoom.middle()
			await wait_physics_frames(4)
			assert_eq(String(m.get(&"rule")), rule)
			return r
	return null


func test_mutation_rules_do_what_they_say() -> void:
	await _boot()
	var m := _slot("mutation", CardModule.OVERCLOCKED)
	# Giants: tougher, slower, bigger.
	await _room_with(m, "giants")
	var giants := 0
	for e in _foes():
		if e.has_meta(&"card_giant"):
			giants += 1
			assert_eq((e.get_node(^"Kit") as KitActor).px, 4.0)
	assert_gt(giants, 0, "giants")
	# Ice: the player slides; the frost lies on the floor; the clear melts it.
	await _room_with(m, "ice")
	assert_eq(float(game.player.get(&"traction_mult")), Tuning.card_rule_ice)
	assert_true(game.world.get_children().any(func(c: Node) -> bool: return c is RuleFloor))
	# M75b: overclocked no longer drops one more bit a kill (the room's bounty pays instead).
	var foe := _foes()[0] as Node2D
	var bits := _pickups()
	_kill(foe)
	await wait_physics_frames(3)
	assert_eq(_pickups() - bits, Tuning.card_bits_per_kill, "M75b: no +1 a kill")
	await _kill_all()
	assert_eq(float(game.player.get(&"traction_mult")), 1.0, "melted")
	# Bounce: the player's shots bounce once more.
	await _room_with(m, "bounce")
	var w := game.loadout().current()
	w.ready_in = 0.0
	var before := _shots()
	assert_true(game.loadout().try_fire(Vector2.RIGHT))
	await wait_physics_frames(1)
	for p in _shots():
		if not (p in before):
			assert_gte(int(p.get(&"bounces_left")), 1, "rubber walls")
	# Mitosis: a common enemy splits as it dies.
	await _kill_all()
	await _room_with(m, "mitosis")
	var common: Node = null
	for e in _foes():
		if int(e.get(&"generation")) == 0 and e.get(&"archetype") != null:
			common = e
			break
	assert_not_null(common)
	_kill(common)
	await wait_physics_frames(4)
	assert_eq(int(m.get(&"splits")), 2, "two halves")
	await _kill_all()
	# Rush: faster walkers (one more walker spawned in to be sure the room has one).
	assert_not_null(await _room_with(m, "rush"), "a fight room left for it")
	CardFoes.spawn("beetle", StageRoom.middle() + Vector2(150, 0))
	await wait_physics_frames(3)
	var rushed := false
	for e in _foes():
		if e.get(&"_speed_mult") != null and float(e.get(&"_speed_mult")) > 1.01:
			rushed = true
	assert_true(rushed, "rush hour")
	game.card.eject(game.card.find("mutation"))
	assert_eq(String(m.get(&"rule")), "", "ejected: the rule lifts")


# --- Bank --------------------------------------------------------------------------------------

func test_bank_keeps_a_share_scales_the_piggy_and_pays_out_on_eject() -> void:
	await _boot()
	var m := _slot("bank")
	game.bits = 0
	m.set(&"balance", 0)
	game.bits += 100
	assert_eq(int(m.get(&"balance")), roundi(100 * Tuning.card_bank_share), "15% banked")
	assert_eq(game.bits, 100 - roundi(100 * Tuning.card_bank_share), "out of the wallet (the armory cannot spend it)")
	# The piggy follows and shoots.
	assert_true(is_instance_valid(m.get(&"piggy")))
	await _fight()
	var pig := m.get(&"piggy") as Piggy
	for i in 60:
		await wait_physics_frames(3)
		if pig.shots > 0:
			break
	assert_gt(pig.shots, 0, "the piggy shoots")
	assert_true(game.sound.played.has(&"piggy_shot"))
	# M90 (owner 2026-12-07): the tiers come with the balance at every state and only make the piggy
	# faster and harder; the upgrades scale it too (1.0 its reach, overclocked its pace and damage).
	var by_tier: Array = []
	for bal: int in [0, Tuning.card_bank_investor, Tuning.card_bank_banker, Tuning.card_bank_tycoon]:
		m.set(&"balance", bal)
		by_tier.append([int(m.call(&"tier")), float(m.call(&"fire_s")), float(m.call(&"shot_damage"))])
	assert_eq(by_tier.map(func(r: Array) -> int: return r[0]), [0, 1, 2, 3], "the prototype reaches every tier")
	for i in range(1, 4):
		assert_lt(float(by_tier[i][1]), float(by_tier[i - 1][1]), "tier %d fires faster" % i)
		assert_gt(float(by_tier[i][2]), float(by_tier[i - 1][2]), "tier %d hits harder" % i)
	assert_eq([float(by_tier[0][1]), float(by_tier[0][2])], [Tuning.card_piggy_fire_s, Tuning.card_piggy_damage], "the prototype's piggy is the old one")
	assert_eq(float(m.call(&"reach")), Tuning.card_piggy_range, "prototype: the old reach")
	game.card.upgrade(game.card.find("bank"))
	assert_eq(float(m.call(&"reach")), Tuning.card_piggy_range_1, "1.0: it reaches further")
	assert_gt(Tuning.card_piggy_range_1, Tuning.card_piggy_range)
	assert_eq([float(m.call(&"fire_s")), float(m.call(&"shot_damage"))], [by_tier[3][1], by_tier[3][2]], "1.0 changes the reach only")
	game.card.upgrade(game.card.find("bank"))
	assert_almost_eq(float(m.call(&"fire_s")), float(by_tier[3][1]) / Tuning.card_piggy_oc_rate, 0.0001, "overclocked: faster")
	assert_almost_eq(float(m.call(&"shot_damage")), float(by_tier[3][2]) * Tuning.card_piggy_oc_damage, 0.0001, "and harder")
	assert_eq(float(m.call(&"reach")), Tuning.card_piggy_range_1, "the 1.0 reach stays")
	# A hit is a hit again: the bank pays for none (the Ranter is gone).
	RunState.invincible = false
	RunState._grace_until = -1.0
	var h := _health()
	var hp := h.hp()
	h._invuln_until = -1.0
	h.take(DamageInfo.make(1.0, &"contact", &"enemy", game.player.global_position))
	assert_lt(h.hp(), hp, "the hit lands")
	assert_eq(int(m.get(&"balance")), Tuning.card_bank_tycoon, "and costs no banked bits")
	RunState.invincible = true
	# Ejected: the balance comes out as bits (none banked again).
	var bits := game.bits
	var bal := int(m.get(&"balance"))
	game.card.eject(game.card.find("bank"))
	assert_eq(game.bits, bits + bal, "paid out whole")
	assert_false(is_instance_valid(m.get(&"piggy")))
	_no_pause()


# --- Shop --------------------------------------------------------------------------------------

func test_shop_room_is_walked_into_and_its_kiosks_sell_with_e() -> void:
	await _boot()
	var m := _slot("shop")
	var i := int(m.call(&"room_index"))
	assert_gte(i, 0, "a shop room this stage")
	var r := game.stage.rooms[i]
	assert_eq(r.kind, StageRoom.SHOP)
	assert_true(r.spawns.is_empty() and r.blocks.is_empty() and r.cleared, "no fight, no blocks")
	assert_ne(i, game.stage.start)
	game.enter_room(i, "s")
	await wait_physics_frames(4)
	var stalls := m.get(&"stalls") as ShopStalls
	assert_true(is_instance_valid(stalls), "the tail stands")
	for c in stalls.get_children():
		assert_false(c is CollisionObject2D, "no body: nothing blocks the way")
	assert_eq((m.call(&"kinds") as Array), ["heart", "weapon", "sell"], "prototype: a heart, a weapon, SELL")
	game.bits = 100
	var h := _health()
	h.hp_ratio = (h.max_hp() - 1.0) / h.max_hp()
	# M117.6: walk (real input) to the tail and press E: the dialogue, over the paused run.
	var foot := Vector2(m.call(&"tail_foot"))
	assert_true(await _walk_to((foot + Vector2(0, 16)) * CardGame.WORLD_PX), "the player walks to the tail")
	assert_true(bool(m.call(&"near")))
	await _press(&"interact")
	var panel := m.get(&"panel") as ShopPanel
	assert_true(is_instance_valid(panel), "E: the dialogue")
	assert_true(get_tree().paused, "the run waits")
	# The heart (the first cell): E.
	var hp := h.hp()
	game._unhandled_input(_key(KEY_E))
	assert_almost_eq(h.hp(), hp + 1.0, 0.01, "a heart")
	assert_eq(game.bits, 100 - Tuning.card_shop_heart_price)
	# The weapon's cell: D, E. It drops on the floor below the tail; E there takes it.
	game._unhandled_input(_key(KEY_D))
	var gun := String(m.call(&"item", "weapon"))
	game._unhandled_input(_key(KEY_E))
	assert_eq(game.bits, 100 - Tuning.card_shop_heart_price - Tuning.card_shop_weapon_price)
	game._unhandled_input(_key(KEY_E))
	assert_eq(int(m.get(&"denied")), 1, "sold out: refused")
	game._unhandled_input(_key(KEY_ESCAPE))
	assert_false(is_instance_valid(m.get(&"panel")) and not (m.get(&"panel") as ShopPanel).done, "Esc: closed")
	await wait_physics_frames(2)
	assert_false(get_tree().paused)
	assert_true(game.sound.played.has(&"term_buy"), "the buy's sound")
	var spot: Vector2 = game.floor_guns.guns[-1]["spot"]
	game.floor_guns.guns[-1]["lock"] = 0
	assert_true(await _walk_to(spot, 8.0), "to the gun")
	await _press(&"interact")
	assert_not_null(game.loadout().held(StringName(gun)), "the weapon")
	assert_false(is_instance_valid(m.get(&"panel")), "the gun lies out of the tail's reach")
	# SELL (owner, M75 review), in the same panel: Q flips to it, the first slotted chip goes on the
	# counter, E sells it.
	assert_true(game.card.slot_in("gold", -1, CardModule.ONE))
	var gold_bay := game.card.find("gold")
	assert_true(await _walk_to((foot + Vector2(0, 16)) * CardGame.WORLD_PX))
	await _press(&"interact")
	panel = m.get(&"panel") as ShopPanel
	game._unhandled_input(_key(KEY_Q))
	assert_eq(panel.page, "sell")
	assert_eq(String((m.get(&"selling") as Dictionary).get("id", "")), "gold", "the chip on the counter (the Shop never sells itself)")
	assert_eq(game.tower.hold_bay, gold_bay, "its bay shows empty")
	assert_eq(int(m.call(&"price", "sell")), Tuning.card_shop_sell_1, "a 1.0 chip's price")
	var before_sale := game.bits
	game._unhandled_input(_key(KEY_E))
	assert_false(game.card.has("gold"), "sold: gone")
	assert_eq(game.bits, before_sale + Tuning.card_shop_sell_1)
	assert_eq(game.tower.hold_bay, -1)
	assert_true(game.dropped.is_empty() or not game.dropped.any(func(d: Dictionary) -> bool: return String(d["id"]) == "gold"), "no chip on the floor")
	game._unhandled_input(_key(KEY_ESCAPE))
	await wait_physics_frames(3)
	assert_true(game.sound.played.has(&"reel_coin"), "its coin")
	# Every door of the room is reachable on foot from the tail.
	for side: String in r.sides():
		var gap := StageRoom.door_gap(side)
		game.enter_room(i, "s")
		game.player.global_position = (foot + Vector2(0, 16)) * CardGame.WORLD_PX
		await wait_physics_frames(2)
		var target := gap.get_center()
		var before := game.current
		for f in 400:
			if game.current != before:
				break
			var d := target - game.player.global_position
			for a: StringName in [&"move_up", &"move_down", &"move_left", &"move_right"]:
				Input.action_release(a)
			# Line up with the door first (across the room, through the tail's spot), then go.
			var across := side in ["w", "e"]
			var line := absf(d.y) > 16.0 if across else absf(d.x) > 16.0
			if line == across:
				Input.action_press(&"move_down" if d.y > 0 else &"move_up")
			else:
				Input.action_press(&"move_right" if d.x > 0 else &"move_left")
			await wait_physics_frames(1)
		for a: StringName in [&"move_up", &"move_down", &"move_left", &"move_right"]:
			Input.action_release(a)
		assert_ne(game.current, before, "the %s door is reached on foot (stuck at %s, door %s)" % [side, game.player.global_position, gap])
	_no_pause()


func test_shop_states_and_the_minimap() -> void:
	await _boot()
	var m := _slot("shop", CardModule.ONE)
	var i := int(m.call(&"room_index"))
	assert_eq((m.call(&"kinds") as Array), ["heart", "weapon", "mod", "reroll", "sell"], "1.0: a card and a reroll")
	game.enter_room(i, "s")
	await wait_physics_frames(3)
	game.bits = 200
	var off := 1.0 - Tuning.card_shop_discount
	assert_eq(int(m.call(&"price", "heart")), roundi(Tuning.card_shop_heart_price * off), "1.0: 30% off")
	var w := game.loadout().current()
	assert_true(m.call(&"buy", "mod"))
	assert_eq(w.card_mods.size(), 1, "the card's mod on the gun in hand")
	var gun := String(m.call(&"item", "weapon"))
	assert_true(m.call(&"buy", "reroll"))
	assert_ne(String(m.call(&"item", "weapon")), gun, "a new weapon on sale")
	assert_eq(game.bits, 200 - roundi(Tuning.card_shop_mod_price * off) - roundi(Tuning.card_shop_reroll_price * off))
	# Overclocked: everything free; selling still pays.
	game.card.upgrade(game.card.find("shop"))
	for kind: String in ["heart", "weapon", "mod", "reroll"]:
		assert_eq(int(m.call(&"price", kind)), 0, "%s free" % kind)
	var hb := game.bits
	assert_true(m.call(&"buy", "weapon"))
	assert_eq(game.bits, hb)
	# The SELL kiosk by the mouse: a chip dragged from its bay and dropped on the kiosk loads, a
	# click on it sells (an overclocked chip pays the most).
	assert_true(game.card.slot_in("timer", -1, CardModule.OVERCLOCKED))
	var bay := game.card.find("timer")
	var ui := game.tower.bay_chip_at(bay)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	assert_true(m.call(&"mouse", press, ui, ui - Vector2(game.room_at)), "the chip taken from its bay")
	assert_eq(String((m.get(&"dragging") as Dictionary).get("id", "")), "timer")
	var kr: Rect2 = m.call(&"sell_rect")   # M117.6: dropped on the tail
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	assert_true(m.call(&"mouse", release, kr.get_center() + Vector2(game.room_at), kr.get_center()))
	assert_eq(String((m.get(&"selling") as Dictionary).get("id", "")), "timer", "dropped on the kiosk: loaded")
	hb = game.bits
	game.player.global_position = (Vector2(m.call(&"tail_foot")) + Vector2(0, 16)) * CardGame.WORLD_PX   # stays near
	await wait_physics_frames(2)
	assert_true(m.call(&"mouse", press, kr.get_center() + Vector2(game.room_at), kr.get_center()), "a click on it sells")
	assert_false(game.card.has("timer"))
	assert_eq(game.bits, hb + Tuning.card_shop_sell_oc)
	# Walking away gives a loaded chip back.
	assert_true(game.card.slot_in("swarm"))
	assert_true(m.call(&"load_next"))
	game.player.global_position = StageRoom.middle() + Vector2(0, 200)
	await wait_physics_frames(3)
	assert_true((m.get(&"selling") as Dictionary).is_empty(), "given back")
	assert_true(game.card.has("swarm"))
	# The minimap's shop icon; ejected: the kiosks go, the room is no shop on the map.
	assert_true(KitProps.ICON.has("shop"))
	game.card.eject(game.card.find("shop"))
	assert_false(is_instance_valid(m.get(&"stalls")))
	assert_eq(game.stage.rooms[i].kind, StageRoom.NORMAL)


# --- the owner's M74f playtest notes (folded into M75) ------------------------------------------

func test_level_up_gives_bonus_max_hearts_capped_by_its_state_and_shows_only_its_cells() -> void:
	await _boot()
	var m := _slot("level_up")
	var lo := game.loadout()
	assert_eq(int(game.tower.card(0)["pips"]), 3, "prototype: three cells, no padlocked extras")
	lo.set_weapon(&"pistol", Tuning.card_level_cap_proto)
	var h := _health()
	var hearts := h.max_hp()
	m.call(&"level_now")
	assert_eq(h.max_hp(), hearts + 1.0, "every gun at the cap: a max heart")
	assert_eq(h.hp(), h.max_hp(), "filled")
	m.call(&"level_now")
	assert_eq(h.max_hp(), hearts + 1.0, "prototype: one at most")
	assert_eq(String((m.get(&"last") as Dictionary)["kind"]), "none", "full health: nothing")
	h.hp_ratio = (h.max_hp() - 1.0) / h.max_hp()
	m.call(&"level_now")
	assert_eq(String((m.get(&"last") as Dictionary)["kind"]), "none", "M77f: no heal-on-level any more")
	assert_lt(h.hp(), h.max_hp(), "still a heart missing")
	game.card.upgrade(game.card.find("level_up"))
	assert_eq(int(game.tower.card(0)["pips"]), 5, "1.0: five cells")
	lo.set_weapon(&"pistol", Tuning.card_rank_cap)
	m.call(&"level_now")
	m.call(&"level_now")
	assert_eq(h.max_hp(), hearts + 2.0, "1.0: two at most")
	game.card.upgrade(game.card.find("level_up"))
	assert_eq(int(game.tower.card(0)["pips"]), 6, "overclocked: all six")
	lo.set_weapon(&"pistol", Tuning.card_rank_cap + Tuning.card_level_cap_bonus)
	m.call(&"level_now")
	m.call(&"level_now")
	assert_eq(h.max_hp(), hearts + 3.0, "overclocked: three at most")
	assert_eq(lo.boost, 0, "no +damage any more")
	# An eject and a re-slot does not give the hearts again.
	game.card.eject(game.card.find("level_up"))
	assert_true(game.card.slot_in("level_up", -1, CardModule.OVERCLOCKED))
	game.card.module("level_up").call(&"level_now")
	assert_eq(h.max_hp(), hearts + 3.0, "the run's count stays")


func test_overclocked_champion_crowns_every_common_enemy() -> void:
	await _boot()
	var m := _slot("champion", CardModule.OVERCLOCKED)
	await _fight()
	await wait_physics_frames(4)
	var commons := _foes().filter(func(e: Node) -> bool: return e.get(&"card_plain") != true and int(e.get(&"generation")) <= 0)
	assert_gt(commons.size(), 1)
	assert_eq((m.call(&"champions") as Array).size(), commons.size(), "all champions")
	_no_pause()


func test_the_mascot_throws_the_offered_chip_from_its_ledge() -> void:
	await _boot()
	await _fight()
	await _kill_all()
	game._show_offer({"id": "flask", "flavour": "", "line": "Try this."})
	var view := game.offer_view
	assert_false(view.landed(), "it is in the air")
	var start := view.throw_offset()
	assert_gt(start.length(), 40.0, "it leaves from the ledge, far from its spot")
	assert_lt(start.distance_to(view.from), 20.0, "near the mascot")
	assert_false(game.perch.away, "the mascot stays on its ledge")
	await _real(OfferView.THROW * 0.5)
	assert_lt(view.throw_offset().y, start.y * 0.5 - 10.0, "an arc (above the straight line)")
	await _real(OfferView.THROW * 0.5 + OfferView.BOUNCE + 0.05)
	assert_true(view.landed())
	assert_eq(view.throw_offset(), Vector2.ZERO, "on its spot")
	_no_pause()
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	game._show_offer({"id": "bank", "flavour": "", "line": ""})
	assert_true(view.landed(), "reduce_flashing: simply there")


# --- the two fixes from the M74f captures --------------------------------------------------------

func _count(b: KitBuf, r: Rect2i, col: Color) -> int:
	var n := 0
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if b.at(x, y).is_equal_approx(col):
				n += 1
	return n


func test_a_big_magazine_keeps_the_shotgun_and_launcher_shells() -> void:
	var x := KitTower.CARD_PAD.x
	var y := KitTower.CARD_PAD.y
	var tray := Rect2i(x + 3, y + KitTower.CARD_H - 13, KitTower.CARD_W - 6, 10)
	for kind: String in ["shotgun", "launcher"]:
		for n: int in [4, 6, 8]:
			var card := KitTower.weapon_card(kind, true, 1, 1, n, n)
			assert_gt(_count(card, tray, KitArt.c("red", 2)), 0, "%s x%d: shells" % [kind, n])
			assert_eq(_count(card, tray, KitArt.c("gold", 2)), 0, "%s x%d: no slim bullets" % [kind, n])
	var pistol := KitTower.weapon_card("pistol", true, 1, 1, 9, 9)
	assert_gt(_count(pistol, tray, KitArt.c("gold", 2)), 0, "a pistol keeps its slim rounds")


func test_the_bullet_mod_tiles_stay_off_the_gun() -> void:
	for gun: String in CardTerminal.POOL:
		var rows: Array = KitGuns.big_rows(gun)
		var ah := KitTower.CARD_H - 26
		var gw := String(rows[0]).length()
		var gx := ((KitTower.CARD_W - gw) >> 1) + 2
		var gy := 3 + ((ah - 3 - rows.size()) >> 1)
		for j in 2:
			var t := Rect2(Tower.mod_tile_at(j), Vector2(9, 9))
			for rj in rows.size():
				for ri in String(rows[rj]).length():
					if String(rows[rj])[ri] != ".":
						assert_false(t.grow(0.5).has_point(Vector2(gx + ri, gy + rj) + Vector2(0.5, 0.5)), "%s: tile %d covers its drawing" % [gun, j])
		assert_true(Rect2(Tower.mod_tile_at(0), Vector2(9, 9)).end.y <= KitTower.CARD_H - 13, "above the rounds tray")
