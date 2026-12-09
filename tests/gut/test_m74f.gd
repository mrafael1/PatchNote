extends GutTest
## M74f (owner verdict on the module states, 2026-12-03): Time-reload overclocked fires big
## rounds (no shock wave); Level-up's state is the rank cap (3 / 5 / 6) and rank 6 unlocks a new
## mechanic per gun (the weapon card shows the locked cells, a star at rank 6, a gold MAX beat);
## Crates buffs are timed, shown under the hearts, stronger and stacking when overclocked; Lucky
## 7 pops a red "7" where it improved a draw; Gold has no seven as a prototype and an amplified
## seven (and a heart) overclocked, its number big and lasting; Swarm / Champion transform with
## a beat from the widget while the enemy is inactive; Locked room overclocked gives a weapon on
## the floor (E); a par beaten pops "PAR" with the bits flying to the counter; Infinite ammo +
## Time-reload reloads by itself each turn of the ring. Nothing here pauses.
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m74f_check/runs.jsonl"
const MOVES: Array[StringName] = [&"move_up", &"move_down", &"move_left", &"move_right", &"interact", &"reload"]

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


func after_each() -> void:
	for a in MOVES:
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


func _shots() -> Array[Node]:
	var out: Array[Node] = []
	for p in get_tree().get_nodes_in_group(&"player_projectile"):
		if not p.is_queued_for_deletion():
			out.append(p)
	return out


## One shot of the gun in hand toward `dir`, once it is in the tree.
func _fire(dir := Vector2.RIGHT) -> Node2D:
	var before := _shots()
	var w := game.loadout().current()
	w.ready_in = 0.0
	assert_true(game.loadout().try_fire(dir))
	await wait_physics_frames(1)
	for p in _shots():
		if not (p in before):
			return p as Node2D
	return null


## The bits held plus the bits lying on the floor.
func _bits_now() -> int:
	var n := game.bits
	for p in get_tree().get_nodes_in_group(&"pickup"):
		if not p.is_queued_for_deletion() and StringName(p.get(&"weapon_id")) == CardGame.BIT:
			n += 1
	return n


func _ui_of(type: Variant) -> Array[Node]:
	var out: Array[Node] = []
	for c in game._ui.get_children():
		if is_instance_of(c, type) and not c.is_queued_for_deletion():
			out.append(c)
	return out


func _press(action: StringName) -> void:
	Input.action_press(action)
	await wait_physics_frames(2)
	Input.action_release(action)
	await wait_physics_frames(2)


## A perfect reload of the gun in hand, the real way (R inside the gold window).
func _perfect(w: Weapon) -> void:
	w.spend_round()
	assert_true(game.reload_now())
	w.reload_ticks = HotReload.gold_from()
	assert_eq(game.loadout().press_reload(), &"perfect")
	await wait_physics_frames(2)


# --- 1. Time-reload overclocked: big rounds ------------------------------------------------------

func test_overclocked_hot_rounds_are_big_rounds_and_there_is_no_wave() -> void:
	await _boot()
	var m := _slot("time_reload", 1)
	var w := game.loadout().current()
	await _perfect(w)
	var plain := await _fire()
	assert_true(plain.get(&"hot") == true, "a hot round")
	assert_false(plain.has_meta(&"card_big"), "1.0: a plain hot round")
	var plain_damage := float(plain.get(&"damage"))
	var plain_size := float(plain.get(&"size"))
	m.upgrade()
	await _perfect(w)
	assert_eq(w.hot_left, w.magazine(), "the whole magazine")
	var big := await _fire()
	assert_almost_eq(float(big.get_meta(&"card_big")), Tuning.card_big_round_scale, 0.001, "bigger")
	assert_almost_eq(float(big.get(&"size")), plain_size * Tuning.card_big_round_scale, 0.001, "its sprite")
	assert_almost_eq(float(big.get(&"damage")), plain_damage * Tuning.card_big_round_damage, 0.001, "and a little harder")
	assert_gt(float(big.get_meta(&"card_grace")), 0.0, "a larger hit box")
	assert_false(&"waves" in m, "no shock wave any more")
	assert_false("card_reload_wave_radius" in Tuning)


func test_a_big_round_hits_an_enemy_a_plain_one_passes() -> void:
	await _boot()
	await _fight()
	var foe := _foes()[0] as Node2D
	(Component.find(foe, Health) as Health).base_max_hp = 99.0
	var kit := foe.get_node(^"Kit") as KitActor
	for e in _foes():
		e.process_mode = Node.PROCESS_MODE_DISABLED
		(e as Node2D).global_position = game.player.global_position + (Vector2(200, 0) if e == foe else Vector2(-160, 180))
	var shot := await _fire(Vector2.LEFT)
	shot.set(&"velocity", Vector2(600, 0))
	var box := kit.body_rect()
	# A path just above the drawn body, past the plain grace: a plain round passes...
	var y := foe.global_position.y + box.position.y - Tuning.card_shot_grace - 2.0
	shot.global_position = Vector2(foe.global_position.x - 40.0, y)
	assert_eq(game.assist_shots(1.0 / 10.0), 0, "a plain round passes over it")
	# ...a big one hits.
	game.big_shot(shot, Tuning.card_big_round_scale, 1.0)
	shot.global_position = Vector2(foe.global_position.x - 40.0, y)
	assert_eq(game.assist_shots(1.0 / 10.0), 1, "a big round's hit box reaches it")


# --- 2. Level-up: the state is the rank cap; rank 6 ------------------------------------------------

func test_level_up_caps_the_ranks_by_state_three_five_six() -> void:
	await _boot()
	var lo := game.loadout()
	var m := _slot("level_up")
	assert_eq(lo.rank_cap, 3, "a prototype: up to rank 3")
	for i in 6:
		m.call(&"level_now")
	assert_eq(lo.slots[0].rank, 3, "stops at 3")
	var h := Component.find(game.player, Health) as Health
	assert_gt(h.max_hp(), float(Tuning.card_hearts), "every gun at the state's cap: hearts")
	m.upgrade()
	assert_eq(lo.rank_cap, 5, "1.0: up to 5")
	for i in 3:
		m.call(&"level_now")
	assert_eq(lo.slots[0].rank, 5)
	m.upgrade()
	assert_eq(lo.rank_cap, 6, "overclocked: up to 6")
	assert_false(lo.slots[0].has_trait(&"chain"))
	m.call(&"level_now")
	assert_eq(lo.slots[0].rank, 6)
	assert_false(lo.slots[0].has_trait(&"chain"), "M104: rank 6 adds no mechanic")
	assert_false(bool(game.tower.card(0)["six"]), "M104: no star either")
	var beats := _ui_of(LevelBeat)
	assert_true((beats.back() as LevelBeat).max_rank, "the gold MAX beat")
	# Ejected: the rank it gave stays; nothing more ranks.
	game.card.eject(game.card.find("level_up"))
	assert_eq(lo.slots[0].rank, 6, "what it gave stays")


func test_every_gun_has_a_rank_six_mechanic() -> void:
	await _boot()
	_slot("level_up", 2)
	var lo := game.loadout()
	for id: String in CardTerminal.POOL:
		assert_ne(CardRankSix.name_of(id), "", "%s has one" % id)
	for pair: Array in [["pistol", &"chain"], ["shotgun", &"shrapnel"], ["laser", &"overcharge"], ["launcher", &"mine_layer"]]:
		lo.clear()
		lo.set_weapon(StringName(pair[0]), 5)
		assert_false(lo.held(StringName(pair[0])).has_trait(StringName(pair[1])), "%s: not at 5" % pair[0])
		lo.set_weapon(StringName(pair[0]), 6)
		var g6 := lo.held(StringName(pair[0]))
		assert_false(g6.has_trait(StringName(pair[1])), "M104: %s: not at 6 either" % pair[0])
		CardGuns._keep_six(g6, String(pair[0]))   # M104: only a fusion keeps one now
		g6.set_rank(g6.rank)
		assert_true(g6.has_trait(StringName(pair[1])), "%s: %s kept by a fusion" % [pair[0], pair[1]])
	# The revolver's is the card run's own: the cylinder's last round, big and piercing all.
	lo.clear()
	lo.set_weapon(&"revolver", 6)
	lo.select_slot(1)
	game.lend_magazines()
	var w := lo.current()
	assert_eq(String(w.def.id), "revolver")
	CardGuns._keep_six(w, "revolver")   # M104: rank 6 alone no longer gives DEAD-EYE
	w.mag_left = 3
	var shot := await _fire()
	assert_false(shot.has_meta(&"card_deadeye"), "not before the last round")
	w.mag_left = 1
	shot = await _fire()
	assert_true(shot.has_meta(&"card_deadeye"), "the cylinder's last round")
	assert_eq(int(shot.get(&"pierce_left")), CardRankSix.PIERCE_ALL)
	assert_gt(float(shot.get_meta(&"card_big", 1.0)), 1.0)
	lo.set_weapon(&"revolver", 6)
	w = lo.current()
	w.card_six.clear()   # M104: a rank-6 revolver with no kept mechanic
	w.reload_left = 0.0
	w.reload_ticks = -1
	w.mag_left = 1
	shot = await _fire()
	assert_false(shot.has_meta(&"card_deadeye"), "M104: rank 6 alone gives none")


func test_the_weapon_card_shows_the_cap_as_locked_cells() -> void:
	await _boot()
	var c := game.tower.card(0)
	assert_eq(int(c["pips"]), 0, "owner: no Level-up and rank 1: no rank cells at all")
	var lu := _slot("level_up")
	assert_eq(int(game.tower.card(0)["pips"]), 3, "Level-up prototype: three cells (M75: no padlocked extras)")
	assert_eq(int(game.tower.card(0)["open"]), 3)
	game.card.upgrade(game.card.find("level_up"))
	assert_eq(int(game.tower.card(0)["open"]), 5)
	game.loadout().set_weapon(&"pistol", 2)
	game.card.eject(lu.slot)
	c = game.tower.card(0)
	assert_eq(int(c["pips"]), 2, "a gun Level-up ranked keeps its cells after the eject (M75: its own ranks)")
	assert_eq(int(c["open"]), 2, "the rank it has shows, the rest locked")
	assert_ne(KitTower.weapon_card("pistol", true, 1, 1, 6, 6, false, 0).img.get_data(),
			KitTower.weapon_card("pistol", true, 1, 1, 6, 6, false, 6, false, true, 1).img.get_data(), "no cells drawn at 0")
	var open3 := KitTower.weapon_card("pistol", true, 1, 1, 6, 6, false, 6, false, true, 3).img.get_data()
	var open6 := KitTower.weapon_card("pistol", true, 1, 1, 6, 6, false, 6, false, true, 6).img.get_data()
	assert_ne(open3, open6, "locked cells are drawn apart")
	var six := KitTower.weapon_card("pistol", true, 1, 6, 6, 6, false, 6, true, true, 6, true).img.get_data()
	var no_star := KitTower.weapon_card("pistol", true, 1, 6, 6, 6, false, 6, true, true, 6, false).img.get_data()
	assert_ne(six, no_star, "the rank-6 star")


## Owner (M74e play): a big magazine and Infinite ammo read cleanly: the rounds never leave the tray.
func test_the_ammo_tray_holds_every_magazine_and_endless_shows_the_mark_alone() -> void:
	var w := KitTower.CARD_W
	var x := KitTower.CARD_PAD.x
	var tray := Rect2i(x + 3, KitTower.CARD_PAD.y + KitTower.CARD_H - 13, w - 6, 10)
	var empty := KitTower.weapon_card("laser", true, 1, 1, 0, 0, false, 0).img
	for mag: int in [2, 3, 4, 6, 8, 9, 12, 16]:
		for full: int in [mag, mag / 2]:
			var img := KitTower.weapon_card("laser", true, 1, 1, full, mag, false, 0).img
			var spill := 0
			for py in img.get_height():
				for px in img.get_width():
					if not tray.grow(-1).has_point(Vector2i(px, py)) and img.get_pixel(px, py) != empty.get_pixel(px, py):
						spill += 1
			assert_eq(spill, 0, "%d / %d rounds stay inside the tray" % [full, mag])
	await _boot()
	_slot("infinite_ammo")
	await wait_process_frames(2)
	assert_true(bool(game.tower.card(0)["endless"]))
	# M77: the key ends with the rarity and the legendary shine (-1: none).
	var key := "card|%s|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d" % ["pistol", 1, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, -1]
	var key_bob := "card|%s|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d" % ["pistol", 1, 0, 1, 1, 0, 0, 0, 0, 1, 0, 0, -1]
	await wait_seconds(0.6)
	assert_true(KitArt.has_tex(key) or KitArt.has_tex(key_bob), "endless: the card is drawn with an empty tray under the mark")


## Owner (M74e play): the LVL UP beat shows the ranked gun's icon over the text.
func test_the_lvl_up_beat_shows_the_ranked_guns_icon() -> void:
	await _boot()
	game.loadout().give(&"shotgun", 1)
	var m := _slot("level_up", 1)
	game.loadout().set_weapon(&"pistol", 5)
	m.call(&"level_now")
	var beats := _ui_of(LevelBeat)
	assert_eq(beats.size(), 1)
	assert_eq(String((beats[0] as LevelBeat).gun), "shotgun", "the gun it ranked (the pistol is at the 1.0 cap)")


## Owner (M74e play): the mascot stays parked on its ledge, offers included.
func test_the_mascot_stays_on_its_ledge_when_an_offer_comes() -> void:
	await _boot()
	var at := game.perch.position
	_fight()
	await wait_physics_frames(6)
	await _kill_all()
	await wait_physics_frames(4)
	# M106: a clear pops no chip; the mascot's offer still comes from its ledge.
	game._show_offer(game.offers.debug_next(game.card))
	assert_false(game.offer.is_empty())
	assert_false(game.perch.away)
	assert_eq(game.perch.position, at, "it did not move")
	assert_ne(game.perch.line, "", "it says the offer's line from the ledge")


# --- 3. Crates: timed buffs under the hearts, stacking when overclocked ------------------------------

func test_crate_buffs_are_timed_shown_under_the_hearts_and_stack_overclocked() -> void:
	await _boot()
	var m := _slot("crates", 1)
	m.call(&"start_buff", "feet")
	m.call(&"start_buff", "hands")
	assert_false(bool(m.call(&"has_buff", "feet")), "1.0: one at a time")
	assert_eq(game.reload_mult, Tuning.card_crate_reload)
	await wait_process_frames(2)
	assert_eq(game.hud.buffs.size(), 1, "the HUD row shows it")
	assert_eq(String(game.hud.buffs[0][0]), "hands")
	m.call(&"tick", Tuning.card_crate_buff_s / 2.0)
	assert_almost_eq(float((m.call(&"active_buffs") as Array)[0][2]), 0.5, 0.01, "its bar runs down")
	m.call(&"tick", Tuning.card_crate_buff_s)
	assert_eq(game.reload_mult, 1.0, "and it ends")
	await wait_process_frames(2)
	assert_eq(game.hud.buffs.size(), 0)
	m.upgrade()
	m.call(&"start_buff", "feet")
	m.call(&"start_buff", "hands")
	assert_true(bool(m.call(&"has_buff", "feet")) and bool(m.call(&"has_buff", "hands")), "overclocked: they stack")
	assert_eq(float(game.player.get(&"speed_mult")), Tuning.card_crate_speed_2, "stronger")
	assert_eq(game.reload_mult, Tuning.card_crate_reload_2)
	m.call(&"start_buff", "feet")
	var feet: Array = (m.call(&"active_buffs") as Array)[0]
	assert_almost_eq(float(feet[1]), Tuning.card_crate_buff_s * 2.0, 0.01, "the same buff again adds its time")
	for i in 3:
		m.call(&"start_buff", "feet")
	feet = (m.call(&"active_buffs") as Array)[0]
	assert_almost_eq(float(feet[1]), Tuning.card_crate_buff_cap_s, 0.01, "up to the cap")
	await wait_process_frames(2)
	assert_eq(game.hud.buffs.size(), 2, "both on the HUD")
	# M77d review: on the hearts row, right of the north door (under the hearts they ran over the wall).
	assert_gt(game.hud.buff_at(0).x, game.hud.view_w / 2, "right of the north door")
	assert_lt(game.hud.buff_at(1).x + ViewHud.BUFF_STEP, game.hud.map_origin().x, "clear of the minimap")
	assert_lt(game.hud.buff_at(0).y, ViewHud.HEARTS_AT.y + 4, "on the hearts row, in the band over the wall")
	# A new room does not end them.
	await _fight()
	assert_true(bool(m.call(&"has_buff", "feet")))


# --- 4. Lucky 7: the red seven where it helped ---------------------------------------------------

func test_lucky_7_pops_a_red_seven_where_it_improved_a_draw() -> void:
	await _boot()
	_slot("lucky_7")
	var rng := RandomNumberGenerator.new()
	var seq := [0, 5]
	var at := Vector2(500, 300)
	game.luck_roll(rng, func(_r: RandomNumberGenerator) -> int: return seq.pop_front(), func(v: Variant) -> float: return float(v), 9, null, at)
	var pops := _ui_of(LuckyPop)
	assert_eq(pops.size(), 1, "a 7 pops")
	var pop := pops[0] as LuckyPop
	assert_eq(pop.position, Vector2(game.room_at) + (at / CardGame.WORLD_PX).round(), "where the draw happened")
	seq = [5, 0]
	game.luck_roll(rng, func(_r: RandomNumberGenerator) -> int: return seq.pop_front(), func(v: Variant) -> float: return float(v), 9, null, at)
	assert_eq(_ui_of(LuckyPop).size(), 1, "none when it did not help")
	pop.time_shift = int(LuckyPop.LIFE * 1000.0) + 20
	await wait_process_frames(2)
	assert_eq(_ui_of(LuckyPop).size(), 0, "gone in half a second")
	assert_false(get_tree().paused)


# --- 5. Gold -------------------------------------------------------------------------------------

func test_gold_seven_is_a_one_point_oh_feature_and_amplified_overclocked() -> void:
	await _boot()
	var m := _slot("gold")
	var sevens: Array[int] = []
	var skulls: Array[int] = []
	for st in 3:
		for o: Array in m.call(&"odds"):
			if int(o[0]) == 1:
				sevens.append(int(o[1]))
			if int(o[0]) == 4:
				skulls.append(int(o[1]))
		if st < 2:
			m.upgrade()
	assert_eq(sevens, [0, 5, 5] as Array[int], "no seven on a prototype's reel")
	assert_eq(skulls, [22, 10, 10] as Array[int], "overclocked keeps 10 skulls")
	var h := Component.find(game.player, Health) as Health
	h.hp_ratio = 0.5
	var hp := h.hp()
	var bits := game.bits
	var lucky := _slot("lucky_7", 2)
	assert_eq(int(m.call(&"spin")), 1, "the seven")
	assert_eq(game.bits - bits, Tuning.card_gold_seven_bits_2, "154 bits")
	assert_eq(h.hp(), hp + 1.0, "and a heart")
	assert_eq(String(m.call(&"label_for", 1)), "+%d" % Tuning.card_gold_seven_bits_2)
	game.card.eject(game.card.find("lucky_7"))
	assert_not_null(lucky)
	# Its number in the room: big, gold, and it stays 1.5x as long as a coin's.
	var seven := game.reel_pop(Vector2(400, 300), 1, "+154")
	var coin := game.reel_pop(Vector2(400, 300), 0, "+3")
	var seven_label := seven.end_time() - ReelPop.SPIN
	var normal_label := seven.total() - ReelPop.SPIN
	assert_almost_eq(seven_label, normal_label * ReelPop.SEVEN_LABEL, 0.001)
	assert_almost_eq(coin.end_time(), coin.total(), 0.001)
	seven.time_shift = int((seven.total() + 0.05) * 1000.0)
	await wait_process_frames(2)
	assert_true(is_instance_valid(seven) and not seven.is_queued_for_deletion(), "past its symbol, the number stays")


# --- 6. Swarm / Champion: the beat from the widget, the enemy inactive ------------------------------

func test_swarm_extras_and_the_champion_transform_with_a_beat_and_stay_inactive_meanwhile() -> void:
	await _boot()
	var swarm := _slot("swarm")
	await _fight()
	var beats := _ui_of(TransformFx)
	assert_gt(beats.size(), 0, "a beat per extra")
	var fx := beats[0] as TransformFx
	assert_eq(fx.from, Vector2(KitTower.mount_rect(swarm.slot).get_center()), "from the widget")
	assert_true(fx.enemy.has_meta(&"card_swarm_extra"))
	assert_eq(fx.enemy.process_mode, Node.PROCESS_MODE_DISABLED, "inactive while it transforms")
	assert_almost_eq((fx.enemy.get_node(^"Kit") as CanvasItem).modulate.a, TransformFx.GHOST, 0.01, "a ghost until the spark lands")
	assert_false(get_tree().paused, "nothing pauses")
	var enemy := fx.enemy
	var at := enemy.global_position
	await wait_physics_frames(int(TransformFx.TRAVEL * 60.0))
	assert_eq(enemy.global_position, at, "it does not move meanwhile")
	await wait_physics_frames(int(TransformFx.FLASH * 60.0) + 6)
	assert_eq(enemy.process_mode, Node.PROCESS_MODE_INHERIT, "active again")
	assert_almost_eq((enemy.get_node(^"Kit") as CanvasItem).modulate.a, 1.0, 0.01)
	assert_eq(_ui_of(TransformFx).size(), 0, "about half a second")
	game.card.eject(game.card.find("swarm"))
	await _kill_all()
	# The champion: crowned when the spark lands.
	var champ := _slot("champion")
	await _fight(1)
	var c := champ.call(&"champion") as Node
	assert_not_null(c)
	var kit := c.get_node(^"Kit") as KitActor
	assert_false(kit.crown, "not yet")
	assert_eq(c.process_mode, Node.PROCESS_MODE_DISABLED)
	await wait_physics_frames(int(TransformFx.LIFE * 60.0) + 6)
	assert_true(kit.crown, "crowned")
	assert_eq(c.process_mode, Node.PROCESS_MODE_INHERIT)
	# reduce_flashing: no beat, the change is just there.
	game.card.eject(game.card.find("champion"))
	await _kill_all()
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	champ = _slot("champion")
	await _fight(2)
	assert_eq(_ui_of(TransformFx).size(), 0)
	c = champ.call(&"champion") as Node
	assert_true((c.get_node(^"Kit") as KitActor).crown)


func test_an_inactive_transforming_enemy_does_no_contact_damage() -> void:
	await _boot()
	RunState.invincible = false
	_slot("champion")
	await _fight()
	var c := game.card.module("champion").call(&"champion") as Node2D
	for e in _foes():
		if e != c:
			(Component.find(e, Health) as Health).kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))
	var h := Component.find(game.player, Health) as Health
	var hp := h.hp()
	RunState.set(&"_grace_until", 0.0)   # the room's entry grace would hide a contact
	c.global_position = game.player.global_position
	await wait_physics_frames(int(TransformFx.TRAVEL * 60.0))
	assert_eq(h.hp(), hp, "no contact while it transforms")


# --- 7. Locked room overclocked: a weapon --------------------------------------------------------

func test_the_overclocked_cache_gives_a_weapon_taken_with_e() -> void:
	await _boot()
	var m := _slot("locked_room", 2)
	await _fight()
	await _kill_all()
	(m.get(&"_cache") as CardCache).time_shift = 1000
	var twin := RandomNumberGenerator.new()
	twin.state = RunState.pick_rng.state
	# M77: an epic with Tuning.card_cache_epic_chance (one loot_rng draw), else by rarity on pick_rng.
	var luck := RandomNumberGenerator.new()
	luck.state = RunState.loot_rng.state
	var want := CardGuns.draw_epic(game, twin) if luck.randf() < Tuning.card_cache_epic_chance else ""
	if want == "":
		want = CardGuns.draw(game, twin, Tuning.card_cache_oc_weights)   # M102: rare or better
	assert_true(m.call(&"open_cache"))
	assert_eq(String(m.call(&"gun_waiting")), want, "one pick_rng draw among the guns the hand lacks")
	assert_eq(RunState.pick_rng.state, twin.state)
	var drop := m.get(&"_gun") as GunDrop
	drop.time_shift = 1000
	# Far: E does nothing. Beside it: E takes it into the empty slot.
	game.player.global_position = m.call(&"gun_spot") + Vector2(0, Tuning.card_gun_reach + 80.0)
	await wait_physics_frames(2)
	await _press(&"interact")
	assert_eq(game.loadout().slots.size(), 1)
	game.player.global_position = m.call(&"gun_spot") + Vector2(0, 30.0)
	await wait_physics_frames(2)
	assert_true(drop.cap_shown(), "the E key over it")
	await _press(&"interact")
	assert_eq(game.loadout().slots.size(), 2)
	assert_eq(String(game.loadout().slots[1].def.id), want, "taken")
	assert_eq(int(m.get(&"guns_given")), 1)
	assert_eq(String(m.call(&"gun_waiting")), "")
	# A full hand (M77c): the next one waits in its room until taken, then swaps with the gun in
	# hand, which drops where it lay (no "which slot" panel).
	var r2 := await _fight(1)
	await _kill_all()
	(m.get(&"_cache") as CardCache).time_shift = 1000
	assert_true(m.call(&"open_cache"))
	var gun2 := String(m.call(&"gun_waiting"))
	# It waits in its room.
	await _fight(2)
	assert_eq(String(m.call(&"gun_waiting")), "")
	game.enter_room(r2.index, "")
	await wait_physics_frames(3)
	assert_eq(String(m.call(&"gun_waiting")), gun2, "back in its room")
	game.player.global_position = m.call(&"gun_spot") + Vector2(0, 30.0)
	(m.get(&"_gun") as GunDrop).time_shift = 1000
	await wait_physics_frames(2)
	var held := String(game.loadout().current().def.id)
	await _press(&"interact")
	assert_eq(game.panels.mode, &"", "no panel")
	assert_eq(String(game.loadout().current().def.id), gun2, "it took the gun in hand's slot")
	assert_eq(String(game.floor_guns.guns[0]["gun"]), held, "the gun in hand dropped")


# --- 8. Timer: the par beat -------------------------------------------------------------------------

func test_a_par_beaten_pops_par_and_flies_the_bits_to_the_counter() -> void:
	await _boot()
	var m := _slot("timer", 1)
	m.set(&"streak", 1)
	await _fight()
	assert_true(bool(m.get(&"running")))
	var foes := _foes()
	for i in foes.size() - 1:
		(Component.find(foes[i], Health) as Health).kill(DamageInfo.make(999.0, &"projectile", &"player", Vector2.ZERO))
	await wait_physics_frames(4)
	var bits := _bits_now()
	(Component.find(foes.back(), Health) as Health).kill(DamageInfo.make(999.0, &"projectile", &"player", Vector2.ZERO))
	await wait_physics_frames(4)
	var pay := int(m.get(&"last_pay"))
	assert_eq(pay, Tuning.card_timer_bits * 2, "the second par in a row: x2")
	assert_eq(_bits_now() - bits, pay + Tuning.card_bits_per_kill, "the pay added at once (and the kill's own bits)")
	var pops := _ui_of(ParPop)
	assert_eq(pops.size(), 1, "the beat")
	var pop := pops[0] as ParPop
	# M75 (owner): no "PAR" text: the room's clock readout over the player, and the multiplier.
	assert_eq(pop.text, String(m.call(&"text")), "the clock readout")
	assert_false(pop.text.contains("PAR"))
	assert_eq(pop.mult, 2, "with the multiplier")
	assert_ne(pop.spark_at(0), Vector2.INF, "the victory sparks")
	assert_eq(pop.coins, pay)
	assert_true(bool(m.widget_state().has("stamp")), "the widget stamps")
	pop.time_shift = 500   # M75: the coins leave after the sparks
	assert_ne(pop.coin_at(0), Vector2.INF, "the bits fly")
	assert_false(get_tree().paused, "nothing stops")
	# A prototype shows no multiplier.
	m.set(&"state", CardModule.PROTOTYPE)
	m.set(&"last_pay", Tuning.card_timer_bits)
	assert_eq(int(m.call(&"par_mult")), 1)
	# reduce_flashing: the stamp shows, no coin flies.
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	assert_eq(pop.coin_at(0), Vector2.INF)
	assert_eq(pop.spark_at(0), Vector2.INF, "no sparks")
	assert_eq(pop.stamp_scale(), 1.0)


# --- 9. Infinite ammo + Time-reload: the ring reloads by itself -------------------------------------

func test_with_infinite_ammo_each_turn_of_the_ring_is_a_perfect_reload_with_no_r() -> void:
	await _boot()
	_slot("infinite_ammo", 1)
	var tr := _slot("time_reload", 1)
	var w := game.loadout().current()
	w.hot_left = 0
	await wait_physics_frames(int(Tuning.card_combo_cycle_s * 60.0) + 4)
	assert_eq(int(tr.get(&"combo_hits")), 1, "one turn, one perfect reload")
	assert_eq(w.hot_left, w.magazine(), "1.0: the whole magazine hot, no R pressed")
	var kit := game.player.get_node(^"Kit") as KitActor
	assert_gt(kit.ammo_max, 0, "the ring over the player stays as the cue")
