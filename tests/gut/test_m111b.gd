extends GutTest
## M111b (v21 stages_design.md 4, owner 2026-12-10 "build stages"): stage 5's elite and boss, and
## the stage in the normal run. MAN-IN-THE-MIDDLE's capture cone turns to the player at 60 degrees
## a second; a shot that comes in through it is caught and comes back as a ring volley after a
## LANE; from outside the cone it hits; it drops the key card. DDOS.EXE: NODES (the core is
## shielded while one of its four wall nodes lives; each node sends one attack of the stage's
## commons; each dead node takes a quarter of the way to 60%), FLOOD at 60% (ring walls with
## gaps; where the gaps cross is safe), UNPLUGGED at 25% (a cable ball rolls a LANE and is stuck
## 1.5 s on the wall it hits). VSYNC.SYS is a mid-run boss; the run ends at DDOS.EXE; six pips.
## Every test here fails on 6d939c4 (no MitmElite, no DdosBoss, no DdosNode; Tuning.card_stages
## was 4 and stage 5's rooms held THE THROTTLER and VSYNC.SYS as stand-ins).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m111b_check/runs.jsonl"

var game: CardGame
var _saved := {}


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


func after_each() -> void:
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	for k: String in _saved:
		Tuning.set(k, _saved[k])
	_saved.clear()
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


func _tune(key: String, value: Variant) -> void:
	if not _saved.has(key):
		_saved[key] = Tuning.get(key)
	Tuning.set(key, value)


func _boot(seed_n := 7, stage_n := 5, room := "") -> void:
	CardGame.next_seed = seed_n
	CardGame.next_stage_no = stage_n
	CardGame.next_room = room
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


func _shots() -> Array[Node]:
	var out: Array[Node] = []
	for e in get_tree().get_nodes_in_group(&"enemy_projectile"):
		if not e.is_queued_for_deletion():
			out.append(e)
	return out


func _clear() -> void:
	for e in _foes():
		e.queue_free()
	for s in _shots():
		s.queue_free()
	await wait_physics_frames(3)


func _kill(e: Node) -> void:
	var h := Component.find(e, Health) as Health
	h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))


func _hp(e: Node) -> Health:
	return Component.find(e, Health) as Health


func _mid() -> Vector2:
	return StageRoom.floor_rect().get_center()


func _shot_from(e: Node2D, off: Vector2, kind: StringName = &"projectile") -> DamageInfo:
	return DamageInfo.make(1.0, kind, &"player", e.global_position + off)


## The start room emptied, MAN-IN-THE-MIDDLE in its middle (it does not walk), the player `off` from it.
func _mitm(off := Vector2(300, 0)) -> MitmElite:
	_tune("network_mitm_speed", 0.0)
	await _boot()
	await _clear()
	game.player.global_position = _mid() + off
	var m := CardFoes.spawn(StageRoom.ELITE, _mid(), 5) as MitmElite
	await wait_physics_frames(4)
	assert_not_null(m, "MAN-IN-THE-MIDDLE is stage 5's elite")
	return m


## Runs until the relay's state is `want`; returns the physics ticks it took.
func _relay(m: MitmElite, want: int, frames := 600) -> int:
	var f0 := Engine.get_physics_frames()
	while int(m.relay) != want and Engine.get_physics_frames() - f0 < frames:
		await get_tree().physics_frame
	return Engine.get_physics_frames() - f0


## DDOS.EXE in its room, booted (past its entrance): its nodes stand.
func _ddos() -> DdosBoss:
	await _boot(7, 5, "boss")
	await wait_physics_frames(3)
	var d := game.boss as DdosBoss
	assert_not_null(d, "DDOS.EXE is stage 5's boss")
	var n := 0
	while d.act == DdosBoss.Act.ENTER and n < 300:
		await get_tree().physics_frame
		n += 1
	await wait_physics_frames(2)
	return d


## Runs until the boss's act is `want`; returns the boss's own ticks it took.
func _until_act(d: DdosBoss, want: int, frames := 1500) -> int:
	var t0 := d.tick_n
	while int(d.act) != want and d.tick_n - t0 < frames:
		await get_tree().physics_frame
	return d.tick_n - t0


## Phase `n` entered and its shift over.
func _to_phase(d: DdosBoss, n: int) -> void:
	_hp(d).hp_ratio = (Tuning.network_ddos_phase2 if n == 2 else Tuning.network_ddos_phase3) - 0.02
	var i := 0
	while (d.phase != n or d.act == DdosBoss.Act.SHIFT) and i < 400:
		await get_tree().physics_frame
		i += 1


func _node(d: DdosBoss, attack: String) -> DdosNode:
	for t in d.nodes:
		if is_instance_valid(t) and String(t.get(&"attack")) == attack:
			return t as DdosNode
	return null


# --- MAN-IN-THE-MIDDLE -----------------------------------------------------------------------------

func test_the_capture_cone_turns_to_the_player_at_60_degrees_a_second() -> void:
	var m := await _mitm(Vector2(300, 0))
	assert_true(m.get(&"card_elite") == true and m.get(&"kit_bar") == true)
	assert_eq(CardFoes.look_of(m), "mitm")
	assert_almost_eq(Tuning.network_mitm_turn, 60.0, 0.01)
	assert_almost_eq(Tuning.network_mitm_arc, 90.0, 0.01)
	assert_gt(m.front.dot(Vector2.RIGHT), 0.99, "it faces the player at once the first time")
	assert_true(m.kit_flip, "the funnel is drawn on the side it looks")
	assert_true(m.covers(game.player.global_position))
	assert_true(m.covers(m.global_position + Vector2(100, 90)), "44 degrees off: inside the 90 degree cone")
	assert_false(m.covers(m.global_position + Vector2(100, 110)), "48 degrees off: outside")
	# The player goes round behind it: it turns at 60 degrees a second, no faster.
	game.player.global_position = _mid() + Vector2(0, 300)
	var a0 := m.front.angle()
	var f0 := Engine.get_physics_frames()
	await wait_physics_frames(30)
	var turned := rad_to_deg(absf(angle_difference(a0, m.front.angle())))
	var secs := (Engine.get_physics_frames() - f0) / 60.0
	assert_almost_eq(turned, 60.0 * secs, 3.0, "60 degrees a second")
	assert_false(m.covers(game.player.global_position), "the player is out of the cone for a while: flank it")
	await wait_seconds(1.2)
	assert_gt(m.front.dot(Vector2.DOWN), 0.99, "then it has turned to the player")
	assert_true(m.covers(game.player.global_position))
	var marks: Array = m.network_marks()
	assert_eq(String(marks[0]["kind"]), "capture", "the cone is drawn")
	assert_almost_eq(float(marks[0]["arc"]), deg_to_rad(90.0), 0.001)


func test_a_shot_into_the_cone_is_caught_and_comes_back_as_a_ring_volley_after_the_lane() -> void:
	var m := await _mitm(Vector2(300, 0))
	var h := _hp(m)
	var hp0 := h.hp()
	# Nothing caught: it has nothing to send.
	await wait_seconds(1.5)
	assert_eq(int(m.relay), MitmElite.Relay.HOLD)
	assert_eq(_shots().size(), 0, "stop firing and it has nothing to send")
	assert_true(m.heap_marks().is_empty())
	for i in 3:
		assert_false(h.take(_shot_from(m, Vector2(40, 0))), "a shot into the cone is caught")
	assert_eq(h.hp(), hp0, "no damage")
	assert_eq(m.caught, 3)
	assert_eq(m.catches, 3)
	assert_eq(int(m.network_marks()[0]["held"]), 3, "the caught shots show at its mouth")
	assert_eq(String(m.raster_marks()[0]["text"]), "CAUGHT 3", "and are counted on its plate")
	var hold := await _relay(m, MitmElite.Relay.TELL)
	assert_almost_eq(hold / 60.0, Tuning.network_mitm_hold, 0.08, "it sends them after the last catch")
	assert_eq(_shots().size(), 0, "the LANE first: nothing flies yet")
	assert_gt(m.visual.telegraph, 0.0, "frame 2 is the tell")
	var lane: Dictionary = m.heap_marks()[0]
	assert_eq(String(lane["kind"]), "lane")
	var dir := ((lane["to"] as Vector2) - (lane["from"] as Vector2)).normalized()
	assert_gt(dir.dot((game.player.global_position - (lane["from"] as Vector2)).normalized()), 0.999, "the LANE runs through the player")
	assert_false(StageRoom.floor_rect().grow(-6.0).has_point(lane["to"]), "to the wall")
	assert_eq(m.card_tells().size(), 1, "Anticipation marks it")
	var tell := await _relay(m, MitmElite.Relay.SEND)
	assert_almost_eq(tell / 60.0, KernelFoe.ktell(Tuning.network_mitm_tell), 0.06, "a 1 s LANE (x kernel_tell)")
	await _relay(m, MitmElite.Relay.HOLD)
	assert_eq(m.volleys, 1)
	assert_eq(m.sent, 3, "one ring a caught shot")
	var shots := _shots()
	assert_eq(shots.size(), 3)
	for s in shots:
		assert_true(s.has_meta(&"card_ring"), "hollow rings: the stage's shot")
		assert_gt((s.get(&"velocity") as Vector2).normalized().dot(dir), 0.999, "down the lane")
	assert_eq(m.caught, 0, "its plate is empty again")
	assert_true(m.raster_marks().is_empty())
	# At network_mitm_max it sends at once.
	for i in Tuning.network_mitm_max + 3:
		h.take(_shot_from(m, Vector2(40, 0)))
	assert_eq(m.caught, Tuning.network_mitm_max, "it holds no more than its max")
	await wait_physics_frames(2)
	assert_eq(int(m.relay), MitmElite.Relay.TELL, "full: the LANE at once")
	for s in _shots():
		s.queue_free()
	await wait_physics_frames(2)


func test_a_flank_shot_hits_and_blades_and_blasts_hit_from_any_side() -> void:
	var m := await _mitm(Vector2(300, 0))
	var h := _hp(m)
	var hp0 := h.hp()
	assert_true(h.take(_shot_from(m, Vector2(-40, 0))), "a shot from behind hits")
	assert_true(h.take(_shot_from(m, Vector2(0, 40))), "from the side too (90 degrees off)")
	assert_almost_eq(hp0 - h.hp(), 2.0, 0.01)
	assert_eq(m.caught, 0)
	assert_true(h.take(_shot_from(m, Vector2(40, 0), &"explosion")), "a blast is not a shot")
	assert_true(h.take(_shot_from(m, Vector2(40, 0), &"blade")), "a blade cuts it from the front")
	assert_true(h.take(_shot_from(m, Vector2(40, 0), &"contact")))
	var pierce := _shot_from(m, Vector2(40, 0))
	pierce.pierces = true
	assert_false(h.take(pierce), "a piercing shot is caught as any shot")
	assert_eq(m.caught, 1)
	assert_false(h.take(DamageInfo.make(1.0, &"projectile", &"enemy", m.global_position + Vector2(40, 0))) and m.caught > 1, "only the player's shots are caught")
	assert_eq(m.caught, 1)
	await _relay(m, MitmElite.Relay.HOLD)
	await wait_seconds(2.5)
	for s in _shots():
		s.queue_free()
	await wait_physics_frames(2)


func test_man_in_the_middle_stands_in_stage_5s_elite_room_and_drops_the_key_card() -> void:
	await _boot(7, 5, StageRoom.ELITE)
	await wait_physics_frames(3)
	assert_eq(game.room().kind, StageRoom.ELITE)
	var m: MitmElite = null
	for e in _foes():
		if e is MitmElite:
			m = e
		assert_false(e is ThrottlerElite, "no stand-in")
	assert_not_null(m, "it is the room's elite")
	assert_almost_eq(_hp(m).max_hp(), Tuning.network_mitm_hp, 0.01)
	assert_eq(game.key, &"none")
	_kill(m)
	await wait_physics_frames(3)
	assert_eq(game.key, &"floor", "the key card lies where it fell")


func test_the_elite_and_the_boss_wear_their_own_art() -> void:
	var a := KitNetwork.mitm(0)
	assert_eq(Vector2i(a.w, a.h), Vector2i(42, 40))
	assert_ne(a.img.get_data(), KitNetwork.mitm(2).img.get_data(), "frame 2 is the tell")
	assert_eq(KitArt.frames("mitm"), 3)
	var d := KitNetwork.ddos(0)
	assert_eq(Vector2i(d.w, d.h), Vector2i(56, 66))
	assert_ne(d.img.get_data(), KitNetwork.ddos(2).img.get_data(), "frame 2 is the tell")
	assert_ne(d.img.get_data(), KitNetwork.ddos(0, true).img.get_data(), "its face off is its own frame")
	assert_ne(KitNetwork.ddos_ball(0).img.get_data(), KitNetwork.ddos_ball(2).img.get_data(), "the stuck ball's open face")
	assert_ne(KitNetwork.ddos_ball(0).img.get_data(), KitNetwork.ddos_ball(0, true).img.get_data())
	var lamps := {}
	for id in DdosNode.IDS:
		assert_eq(KitArt.frames("node_" + id), 3)
		lamps[KitNetwork.node(0, id).img.get_data()] = true
	assert_eq(lamps.size(), 4, "each node's lamp is its attack's colour")
	for name: String in ["mitm", "ddos", "ddos_ball", "node_ping"]:
		assert_ne(KitArt.sprite(name, 0).at(KitArt.sprite(name, 0).w / 2, KitArt.sprite(name, 0).h / 2), Color.MAGENTA, "%s is drawn" % name)
	var plain := KitBuf.new(27 * 16, 18 * 16)
	var boss := KitBuf.new(27 * 16, 18 * 16)
	KitNetwork.dress(plain, 27, 18, [], 0, "fountain")
	KitNetwork.dress(boss, 27, 18, [], 0, "boss")
	assert_eq(plain.count(), 0)
	assert_eq(boss.count(), 56 * 56, "the socket is baked into the boss room's floor")


# --- DDOS.EXE: NODES -------------------------------------------------------------------------------

func test_ddos_boots_plugs_four_nodes_and_is_shielded_while_one_lives() -> void:
	await _boot(7, 5, "boss")
	await wait_physics_frames(3)
	var d := game.boss as DdosBoss
	assert_not_null(d)
	assert_false(game.boss is VsyncBoss, "no stand-in")
	assert_eq(KitStage.boss_title(5), "DDOS.EXE")
	assert_eq(KitStage.boss_title(4), "VSYNC.SYS")
	assert_eq(CardFoes.look_of(d), "ddos")
	assert_eq(d.act, DdosBoss.Act.ENTER)
	assert_false(EnemyCommon.targetable(d), "no target while it boots")
	assert_almost_eq(d.global_position.distance_to(_mid()), 0.0, 1.0, "plugged into the socket in the middle of the room")
	assert_almost_eq(d.phase_mark, 0.6, 0.001, "the bar's mark: 60%")
	var n0 := 0
	while d.act == DdosBoss.Act.ENTER and n0 < 300:
		await get_tree().physics_frame
		n0 += 1
	assert_almost_eq(n0 / 60.0, Tuning.network_ddos_entrance, 0.15, "it boots 1 s")
	await wait_physics_frames(2)
	assert_eq(d.act, DdosBoss.Act.NODES)
	assert_eq(d.nodes.size(), 4, "4 wall nodes")
	var attacks: Array[String] = []
	for t in d.nodes:
		assert_true(t is DdosNode)
		attacks.append(String(t.get(&"attack")))
		assert_almost_eq(_hp(t).max_hp(), Tuning.network_node_hp, 0.01)
		assert_true(t.get(&"kit_bar") == true and t.get(&"card_no_bits") == true and t.get(&"card_plain") == true)
		assert_true(EnemyCommon.targetable(t), "a node is a target")
		assert_eq(String(t.get(&"card_look")), "node_" + String(t.get(&"attack")))
	assert_eq(attacks, ["ping", "bots", "wall", "lag"] as Array[String], "each one known attack")
	# The shield: no hit lands, no target.
	assert_true(d.shielded())
	assert_false(EnemyCommon.targetable(d), "the shielded core is no target (auto-aim, homing, hooks, a shot's hit)")
	var h := _hp(d)
	for k: StringName in [&"projectile", &"explosion", &"blade"]:
		assert_false(h.take(DamageInfo.make(5.0, k, &"player", d.global_position)), "nothing lands through the shield (%s)" % k)
	assert_almost_eq(h.hp_ratio, 1.0, 0.0001)
	assert_eq(d.shield_hits, 3)
	var kinds: Array[String] = []
	for m: Dictionary in d.network_marks():
		kinds.append(String(m["kind"]))
	assert_eq(kinds.count("cable"), 4, "a cable to each node")
	assert_eq(kinds.count("shield"), 1, "the shield is drawn")
	assert_true(String(d.raster_marks()[0]["text"]).begins_with("SHIELDED: 4 NODES"))
	# Each dead node takes a quarter of the way to 60%; the fourth starts FLOOD.
	for i in 3:
		_kill(d.nodes[0])
		await wait_physics_frames(2)
		assert_almost_eq(h.hp_ratio, 1.0 - 0.1 * (i + 1), 0.001, "10%% a node")
		assert_true(d.shielded(), "still shielded: %d left" % d.alive_nodes())
		assert_eq(d.phase, 1)
	assert_eq(String(d.raster_marks().back()["text"]), "SHIELDED: 1 NODE")
	assert_eq(d.dead_posts.size(), 3)
	_kill(d.nodes[0])
	await wait_physics_frames(3)
	assert_false(d.shielded())
	assert_eq(d.phase, 2, "the last node down: FLOOD")
	assert_eq(d.act, DdosBoss.Act.SHIFT)
	assert_false(h.take(DamageInfo.make(5.0, &"projectile", &"player", d.global_position)), "nothing lands while it shifts")
	assert_eq(d.phase_line(), "IT FLOODS THE ROOM!\nSTAND WHERE THE GAPS CROSS.")
	await _until_act(d, DdosBoss.Act.FLOOD_TELL)
	assert_true(EnemyCommon.targetable(d), "the core is open")
	assert_true(h.take(DamageInfo.make(1.0, &"projectile", &"player", d.global_position)))
	var live := 0
	for m: Dictionary in d.network_marks():
		if String(m["kind"]) == "cable" and String(m["col"]) != "":
			live += 1
	assert_eq(live, 0, "every cable is dark")


func test_the_nodes_and_the_core_stand_clear_of_the_minimap_and_the_walls() -> void:
	var d := await _ddos()
	var map := game.hud.map_rect()
	var map_px := Rect2(map.position * CardGame.WORLD_PX, map.size * CardGame.WORLD_PX)
	var fr := StageRoom.floor_rect()
	for i in 4:
		var at := DdosBoss.post_at(i)
		var body := Rect2(at - Vector2(33, 60), Vector2(66, 120))   # the sprite and its name plate
		assert_false(map_px.intersects(body), "node %d is not under the minimap" % i)
		assert_true(fr.encloses(body), "node %d stands on the floor" % i)
		assert_almost_eq((d.nodes[i] as Node2D).global_position.distance_to(at), 0.0, 2.0, "at its post")
		assert_gt(at.distance_to(d.global_position), 300.0, "away from the core")
	assert_false(map_px.intersects(Rect2(d.global_position - DdosBoss.HALF, DdosBoss.HALF * 2.0)))
	for n in DdosBoss.WAVES.size():
		for at in DdosBoss.safe_spots(n):
			assert_false(map_px.grow(12.0).has_point(at), "wave %d: no safe spot under the minimap" % n)


func test_the_ping_node_sends_a_packet_down_a_bounced_path_and_back() -> void:
	_tune("network_node_every", 2.0)
	var d := await _ddos()
	var n := _node(d, "ping")
	for other in d.nodes.duplicate():
		if other != n:
			other.queue_free()
	await wait_physics_frames(2)
	game.player.global_position = _mid() + Vector2(-200, 250)
	var i := 0
	while not n.telling and i < 600:
		await get_tree().physics_frame
		i += 1
	assert_true(n.telling, "it tells first")
	assert_gt(n.visual.telegraph, 0.0, "frame 2")
	assert_eq(n.path.size(), Tuning.network_node_bounces + 1, "a PING's path: 2 wall bounces")
	assert_eq(n.path, NetworkPing.plan_path(n.get_world_2d().direct_space_state, [n.get_rid()], n.global_position,
		game.player.global_position - n.global_position, Tuning.network_node_bounces, 12.0), "NetworkPing's plan, no draw")
	assert_eq(n.pulse, Vector2.INF, "nothing flies yet")
	assert_eq(String(n.network_marks()[0]["kind"]), "echo", "the dashed echo line shows the path")
	assert_gt(n.card_tells().size(), 0)
	var path := n.path.duplicate()
	i = 0
	while n.telling and i < 200:
		await get_tree().physics_frame
		i += 1
	assert_almost_eq(i / 60.0, KernelFoe.ktell(Tuning.network_node_tell), 0.06)
	assert_eq(n.attacks, 1)
	assert_ne(n.pulse, Vector2.INF, "the packet is out")
	var far := 0.0
	i = 0
	while n.pulse != Vector2.INF and i < 900:
		far = maxf(far, n.pulse.distance_to(path[-1]) * -1.0 + 99999.0)
		await get_tree().physics_frame
		i += 1
	assert_almost_eq(far, 99999.0, 20.0, "it reached the path's end")
	assert_eq(n.pulse, Vector2.INF, "and came back to the node")
	# Standing on its path costs one heart a leg.
	RunState.invincible = false
	var hp0 := _hp(game.player).hp()
	i = 0
	while n.pulse_hits == 0 and i < 900:
		if n.path.size() >= 2:
			game.player.global_position = n.path[0].lerp(n.path[1], 0.5)
		await get_tree().physics_frame
		i += 1
	RunState.invincible = true
	assert_eq(n.pulse_hits, 1, "the packet hurts who it crosses")
	assert_almost_eq(hp0 - _hp(game.player).hp(), 1.0, 0.01)


func test_the_bots_node_holds_two_hunters_and_brings_a_dead_one_back() -> void:
	_tune("network_node_every", 2.0)
	var d := await _ddos()
	var n := _node(d, "bots")
	for other in d.nodes.duplicate():
		if other != n:
			other.queue_free()
	await wait_physics_frames(2)
	game.player.global_position = _mid() + Vector2(-300, 250)
	var i := 0
	while n.attacks < 1 and i < 600:
		if n.telling:
			assert_eq(n.heap_marks().size(), 2, "a SPOT where each comes in")
		await get_tree().physics_frame
		i += 1
	assert_eq(n.alive_held(), Tuning.network_node_bots, "2 bots")
	for b in n.held:
		assert_eq(String(b.get(&"card_look")), "bot", "a BOTNET's bot")
		assert_eq(b.get(&"master"), n)
		assert_true(b.get(&"card_no_bits") == true)
		assert_almost_eq(float(b.get(&"leash")), Tuning.network_node_leash, 0.01, "on a long leash: they hunt across the room")
	var b0 := n.held[0] as Node2D
	var d0 := b0.global_position.distance_to(game.player.global_position)
	await wait_seconds(0.6)
	assert_lt(b0.global_position.distance_to(game.player.global_position), d0 - 80.0, "they rush the player")
	# All alive: no new tell. One dies: it is back on the next beat.
	await wait_seconds(2.5)
	assert_eq(n.attacks, 1, "nothing to send while both live")
	_kill(n.held[0])
	await wait_physics_frames(2)
	assert_eq(n.alive_held(), 1)
	i = 0
	while n.attacks < 2 and i < 600:
		await get_tree().physics_frame
		i += 1
	assert_eq(n.alive_held(), 2, "the dead bot is back")
	assert_eq(n.made, 3)
	# They die with their node.
	var kept := n.held.duplicate()
	_kill(n)
	await wait_physics_frames(3)
	for b in kept:
		assert_true(not is_instance_valid(b) or b.is_queued_for_deletion() or _hp(b).dead, "its bots die with it")


func test_the_wall_node_holds_one_firewall_whose_front_stops_shots() -> void:
	_tune("network_node_every", 2.0)
	var d := await _ddos()
	var n := _node(d, "wall")
	for other in d.nodes.duplicate():
		if other != n:
			other.queue_free()
	await wait_physics_frames(2)
	game.player.global_position = _mid() + Vector2(300, 250)
	var i := 0
	while n.attacks < 1 and i < 600:
		await get_tree().physics_frame
		i += 1
	assert_eq(n.alive_held(), 1, "one FIREWALL")
	var fw := n.held[0] as Node2D
	assert_eq(String(fw.get(&"card_look")), "firewall")
	assert_true(fw.get(&"card_no_bits") == true and fw.get(&"card_plain") == true, "it drops nothing")
	assert_almost_eq(_hp(fw).max_hp(), Tuning.network_firewall_hp * Tuning.network_node_wall_hp, 0.01)
	await wait_physics_frames(6)
	var front: Vector2 = fw.get(&"front")
	assert_false(_hp(fw).take(DamageInfo.make(1.0, &"projectile", &"player", fw.global_position + front * 45.0)), "its front stops a shot")
	assert_true(_hp(fw).take(DamageInfo.make(1.0, &"projectile", &"player", fw.global_position - front * 45.0)), "open from behind")
	await wait_seconds(2.5)
	assert_eq(n.attacks, 1, "one at a time")
	_kill(fw)
	await wait_physics_frames(2)
	i = 0
	while n.attacks < 2 and i < 600:
		await get_tree().physics_frame
		i += 1
	assert_eq(n.alive_held(), 1, "a new one on the next beat")
	var fw2: Node = n.held[0]
	_kill(n)
	await wait_physics_frames(3)
	assert_true(not is_instance_valid(fw2) or fw2.is_queued_for_deletion() or _hp(fw2).dead, "it dies with its node")


func test_the_lag_node_marks_the_players_ghost_and_five_rings_fly_there() -> void:
	_tune("network_node_every", 2.0)
	var d := await _ddos()
	var n := _node(d, "lag")
	for other in d.nodes.duplicate():
		if other != n:
			other.queue_free()
	await wait_physics_frames(2)
	var from := _mid() + Vector2(-400, 200)
	var i := 0
	var trail: Array[Vector2] = []
	while not n.telling and i < 600:
		game.player.global_position = from + Vector2(i * 3.0, 0)
		await get_tree().physics_frame   # the player walks; then the node's tick reads where it is
		trail.append(game.player.global_position)
		i += 1
	assert_true(n.telling)
	var lag := int(Tuning.network_lagspike_lag * 60.0)
	assert_almost_eq(n.mark.distance_to(trail[trail.size() - lag]), 0.0, 12.0, "it marks where the player stood 1 s ago")
	assert_gt(n.mark.distance_to(game.player.global_position), 120.0, "your ghost, not you")
	var kinds: Array[String] = []
	for m: Dictionary in n.heap_marks() + n.network_marks():
		kinds.append(String(m["kind"]))
	assert_true("cross" in kinds and "ghost" in kinds, "a crosshair and the ghost on it")
	assert_eq(_shots().size(), 0)
	await wait_seconds(KernelFoe.ktell(Tuning.network_node_tell) + Tuning.network_lagspike_rings * Tuning.network_lagspike_gap + 0.2)
	assert_eq(n.rings, Tuning.network_lagspike_rings, "5 rings")
	assert_eq(n.mark, Vector2.INF, "the mark is gone")
	for s in _shots():
		assert_true(s.has_meta(&"card_ring"))
		s.queue_free()
	await wait_physics_frames(2)


# --- DDOS.EXE: FLOOD -------------------------------------------------------------------------------

func test_flood_at_60_percent_wall_bars_with_gaps_then_ring_walls() -> void:
	var d := await _ddos()
	await _to_phase(d, 2)
	assert_eq(d.phase, 2)
	assert_eq(d.alive_nodes(), 0, "its nodes are gone with the shield")
	assert_almost_eq(d.phase_mark, 0.25, 0.001)
	await _until_act(d, DdosBoss.Act.FLOOD_TELL)
	assert_eq(d.bars.size(), 2, "two walls a wave")
	assert_eq(d.bars, DdosBoss.bars_of(0), "a fixed cycle: no draw")
	assert_ne(DdosBoss.bars_of(1), DdosBoss.bars_of(0))
	assert_eq(DdosBoss.bars_of(DdosBoss.WAVES.size()), DdosBoss.bars_of(0), "it comes round")
	var sides := {}
	for n in DdosBoss.WAVES.size():
		for b in DdosBoss.bars_of(n):
			sides[String(b["side"])] = true
			assert_eq((b["gaps"] as Array).size(), 2, "two gaps a wall")
			for q: Vector2 in b["gaps"]:
				assert_almost_eq(q.y, Tuning.network_ddos_gap_w, 0.01)
	assert_eq(sides.size(), 4, "the waves use all four walls")
	assert_true(d.walls.is_empty(), "the WALL BARs first")
	var m: Dictionary = d.heap_marks()[0]
	assert_eq(String(m["kind"]), "flood")
	assert_lt(float(m["u"]), 1.0)
	assert_eq(d.card_tells().size(), 4, "Anticipation marks where the gaps cross")
	var tell := await _until_act(d, DdosBoss.Act.FLOOD)
	assert_almost_eq(tell / 60.0, KernelFoe.ktell(Tuning.network_ddos_flood_tell), 0.06, "told 1 s (x kernel_tell)")
	assert_eq(d.walls.size(), 2)
	assert_eq(d.floods, 1)
	var fr := StageRoom.floor_rect()
	assert_almost_eq(float(d.walls[0]["at"]), fr.position.y, 12.0, "the north wall's rings leave the north wall")
	assert_almost_eq(float(d.walls[1]["at"]), fr.position.x, 12.0, "the west wall's the west wall")
	var t0 := d.tick_n
	await _until_act(d, DdosBoss.Act.IDLE)
	assert_almost_eq((d.tick_n - t0) / 60.0, fr.size.x / Tuning.network_ddos_flood_speed, 0.15, "they cross the whole room")
	await _until_act(d, DdosBoss.Act.FLOOD_TELL)
	assert_eq(d.bars, DdosBoss.bars_of(1), "the next wave: the south and east walls")
	assert_eq(String(d.bars[0]["side"]), "s")
	assert_eq(String(d.bars[1]["side"]), "e")


func test_where_the_gaps_cross_is_safe_and_a_wall_lands_one_hit_outside() -> void:
	var fr := StageRoom.floor_rect()
	var core := Rect2(DdosBoss.socket() - DdosBoss.HALF, DdosBoss.HALF * 2.0).grow(30.0)
	for n in DdosBoss.WAVES.size():
		var spots := DdosBoss.safe_spots(n)
		assert_eq(spots.size(), 4, "the gaps cross at 4 spots")
		for at in spots:
			assert_true(fr.grow(-40.0).has_point(at), "on the floor")
			assert_false(core.has_point(at), "not on the core")
			for b in DdosBoss.bars_of(n):
				for y in range(int(fr.position.y), int(fr.end.y), 6):
					var w := {"side": b["side"], "at": float(y) if String(b["side"]) in ["n", "s"] else lerpf(fr.position.x, fr.end.x, (y - fr.position.y) / fr.size.y), "gaps": b["gaps"]}
					assert_false(DdosBoss.wall_covers(w, at), "no wall ever covers a crossing")
	# Live: two waves at a crossing cost nothing; a step out of the column costs one heart a wall.
	var d := await _ddos()
	await _to_phase(d, 2)
	RunState.invincible = false
	var h := _hp(game.player)
	var hp0 := h.hp()
	for wave in 2:
		await _until_act(d, DdosBoss.Act.FLOOD_TELL)
		var safe := DdosBoss.safe_spots(wave)[2 if wave == 0 else 3]
		while d.act == DdosBoss.Act.FLOOD_TELL or d.act == DdosBoss.Act.FLOOD:
			game.player.global_position = safe
			await get_tree().physics_frame
	assert_eq(d.wall_hits, 0, "stand where the gaps cross")
	assert_eq(h.hp(), hp0)
	await _until_act(d, DdosBoss.Act.FLOOD_TELL)
	var b2 := DdosBoss.bars_of(2)
	var row: Vector2 = b2[1]["gaps"][1]
	var col: Vector2 = b2[0]["gaps"][0]
	var out := Vector2(col.x + col.y + 60.0, row.x + row.y / 2.0)   # in the row's gap, out of the column's
	while d.act == DdosBoss.Act.FLOOD_TELL or d.act == DdosBoss.Act.FLOOD:
		game.player.global_position = out
		await get_tree().physics_frame
	RunState.invincible = true
	assert_eq(d.wall_hits, 1, "the wall whose gap it is not in lands one hit, the other none")
	assert_almost_eq(hp0 - h.hp(), 1.0, 0.01)


# --- DDOS.EXE: UNPLUGGED ---------------------------------------------------------------------------

func test_unplugged_at_25_percent_a_cable_ball_rolls_a_lane_and_is_stuck_on_the_wall() -> void:
	var d := await _ddos()
	await _to_phase(d, 3)
	assert_eq(d.phase, 3)
	assert_eq(d.phase_line(), "IT PULLED ITS OWN PLUG!\nHIT IT WHEN IT IS STUCK.")
	assert_eq(d.card_look, "ddos_ball", "a cable ball")
	assert_eq((d.get_node(^"Kit") as KitActor).look, "ddos_ball", "and drawn as one")
	assert_true(d.walls.is_empty() and d.bars.is_empty(), "the flood is over")
	game.player.global_position = _mid() + Vector2(-300, 60)   # M112b: a lane that does not end in the mascot's corner (there the ball stops short: test_m112b)
	await _until_act(d, DdosBoss.Act.ROLL_TELL)
	var from := d.global_position
	var r := DdosBoss.ball_r()
	var inner := StageRoom.floor_rect().grow(-r)
	assert_almost_eq(d.lane_to.x, inner.position.x, 0.5, "the lane ends on the wall behind the player, a radius off it")
	assert_gt((d.lane_to - from).normalized().dot((game.player.global_position - from).normalized()), 0.999, "through the player")
	assert_eq(d.lane_to, DdosBoss.roll_end(from, game.player.global_position))
	var lane: Dictionary = d.heap_marks()[0]
	assert_eq(String(lane["kind"]), "lane")
	assert_gt(float(lane["w"]), 40.0, "a wide LANE")
	assert_eq(d.card_tells().size(), 1)
	game.player.global_position = _mid() + Vector2(300, -200)   # out of the lane
	var tell := await _until_act(d, DdosBoss.Act.ROLL)
	assert_almost_eq(tell / 60.0, KernelFoe.ktell(Tuning.network_ddos_roll_tell), 0.06)
	assert_eq(d.global_position, from, "it does not move while it tells")
	var roll := await _until_act(d, DdosBoss.Act.STUCK)
	assert_almost_eq(roll / 60.0, from.distance_to(d.lane_to) / Tuning.network_ddos_roll, 0.06, "it rolls the lane")
	assert_eq(d.global_position, d.lane_to, "on the wall")
	assert_eq(d.rolls, 1)
	assert_eq(d.roll_hits, 0, "off the lane: no hit")
	assert_eq(d.attacks_done.back(), DdosBoss.ROLL)
	# Stuck 1.5 s: the punish window. Its touch hurts nobody; it takes the hits.
	RunState.invincible = false
	var hp0 := _hp(game.player).hp()
	game.player.global_position = d.global_position + Vector2(r - 10.0, 0)
	assert_true(_hp(d).take(DamageInfo.make(1.0, &"projectile", &"player", d.global_position)), "it is open")
	assert_true(EnemyCommon.targetable(d))
	assert_eq(String(d.raster_marks().back()["text"]), "STUCK")
	var stuck := await _until_act(d, DdosBoss.Act.ROLL_TELL)
	RunState.invincible = true
	assert_almost_eq(stuck / 60.0, Tuning.network_ddos_stuck, 0.06, "stuck 1.5 s on each wall hit")
	assert_eq(_hp(game.player).hp(), hp0, "the stuck ball hurts nobody")
	# On the lane: one hit a roll.
	var to := d.lane_to
	var mid := d.global_position.lerp(to, 0.5)
	game.player.global_position = mid
	assert_eq(to, DdosBoss.roll_end(d.global_position, game.player.global_position))
	RunState.invincible = false
	while d.act != DdosBoss.Act.STUCK:
		if d.act == DdosBoss.Act.ROLL_TELL:
			game.player.global_position = mid
		await get_tree().physics_frame
	RunState.invincible = true
	assert_eq(d.roll_hits, 1, "the roll lands one hit")
	assert_eq(d.rolls, 2)


# --- the run ---------------------------------------------------------------------------------------

func test_vsync_mid_run_gives_its_reward_and_the_armory_leads_to_the_network() -> void:
	assert_eq(Tuning.card_stages, 6, "M112b: the run's last stage is THE SOURCE")
	await _boot(7, 4, "boss")
	await wait_physics_frames(3)
	assert_true(game.boss is VsyncBoss)
	_kill(game.boss)
	await wait_physics_frames(2)
	var gone := game.world.get_node_or_null(^"BossDeath") as BossDeath
	assert_not_null(gone)
	assert_false(gone.eject, "a mid-run boss glitches out: no eject")
	assert_false(game.shipped, "the run does not end at VSYNC.SYS any more")
	assert_ne(game.perch.line, "PATCHED. ...SHIP IT.")
	await wait_seconds(2.5)
	assert_eq(game.ended, &"", "the run goes on")
	assert_ne(game.reward, "", "VSYNC.SYS gives a module")
	assert_false(game.core.is_empty(), "and its core")
	assert_true(game.tele_ready(), "the teleporter stands")
	game.open_terminal()
	await wait_physics_frames(2)
	assert_eq(game.perch.line, CardGame.ARMORY_LINES[5], "the mascot's armory line before stage 6")
	assert_eq(game.perch.line, "IT IS ON THE WIRE NOW.\nEVERYTHING OUT THERE IS LATE.")
	game._on_deployed()
	await wait_physics_frames(3)
	assert_eq(game.stage_no, 5)
	assert_eq(game.stage.biome, "network")
	assert_eq(game.ended, &"")


func test_vsyncs_fall_has_its_own_short_line() -> void:
	assert_true(String(CardGame.BOSS_DOWN_LINES[4]).begins_with("VSYNC.SYS IS DOWN."))
	assert_true(String(CardGame.BOSS_DOWN_LINES[3]).begins_with("ROOT IS DOWN."))
	assert_true(String(CardGame.BOSS_DOWN_LINES[5]).begins_with("DDOS.EXE IS DOWN."), "M112b: DDOS.EXE is a mid-run boss too")
	assert_false(CardGame.BOSS_DOWN_LINES.has(6), "the last boss ends the run instead")
	await _boot(7, 4, "boss")
	await wait_physics_frames(3)
	_kill(game.boss)
	var i := 0
	while not game.room().cleared and i < 120:
		await get_tree().physics_frame
		i += 1
	await wait_physics_frames(2)
	assert_true(game.perch.line.begins_with("VSYNC.SYS IS DOWN.\nTHE BUG IS ON THE WIRE."), "Blob: %s" % game.perch.line)


## M112b: the run ends at THE COMPILER (test_m112b). With the run cut at THE NETWORK, as it was
## before M112b, DDOS.EXE still ends it this way.
func test_a_run_cut_at_the_network_ends_as_v1_at_ddos() -> void:
	_tune("card_stages", 5)
	var d := await _ddos()
	assert_eq(d.end_look(), "ddos_off")
	_kill(d)
	assert_eq(d.card_look, "ddos_off", "its face goes off")
	await wait_physics_frames(2)
	var gone := game.world.get_node_or_null(^"BossDeath") as BossDeath
	assert_not_null(gone)
	assert_true(gone.eject, "the last boss ejects")
	assert_true(game.shipped)
	assert_eq(game.perch.line, "PATCHED. ...SHIP IT.")
	assert_eq(game.reward, "", "no module offer")
	assert_true(game.core.is_empty(), "no core")
	for e in _foes():
		assert_false(e is DdosNode, "its nodes go with it")
	for i in int((BossDeath.EJECT_TIME + 0.5) * 60.0):
		if game.ended != &"":
			break
		await wait_frames(1)   # the end pauses the tree: count frames, not seconds
	assert_eq(game.ended, &"clean", "the run ends")
	assert_eq(String(game.end_rows()[0]), "DDOS.EXE PATCHED", "the end names the last boss")


func test_the_ball_ejects_with_its_face_off_when_it_dies_unplugged() -> void:
	_tune("card_stages", 5)   # the run as it was before M112b: DDOS.EXE last
	var d := await _ddos()
	await _to_phase(d, 3)
	assert_eq(d.end_look(), "ddos_ball_off")
	_kill(d)
	assert_eq(d.card_look, "ddos_ball_off")
	await wait_physics_frames(2)
	assert_true(game.shipped)


func test_the_minimap_lights_six_stage_pips_in_stage_5_and_seven_fit() -> void:
	assert_eq(KitProps.STAGE_PIPS, 7, "M112b: seven pips")
	assert_eq(CardGame.shown_stage(5), 6, "THE NETWORK is shown as STAGE 6")
	var gold := KitArt.c("gold", 3)
	for grid: Vector2i in [Vector2i(4, 3), Vector2i(5, 3), Vector2i(5, 4)]:
		var sz := KitProps.minimap_size(grid.x, grid.y)
		var at5 := KitProps.minimap(grid.x, grid.y, [], [], [], -1, [], 5)
		var at4 := KitProps.minimap(grid.x, grid.y, [], [], [], -1, [], 4)
		var sixth := Vector2i(6 + 5 * KitProps.PIP_PITCH + 1, sz.y - 7)
		assert_eq(at5.at(sixth.x, sixth.y).to_html(), gold.to_html(), "stage 6's pip is lit in THE NETWORK")
		assert_ne(at4.at(sixth.x, sixth.y).to_html(), gold.to_html(), "and dark in THE RASTER")
		var lit := 0
		for i in KitProps.STAGE_PIPS:
			if at5.at(6 + i * KitProps.PIP_PITCH + 1, sz.y - 7).to_html() == gold.to_html():
				lit += 1
			assert_eq(at5.at(5 + i * KitProps.PIP_PITCH + 5, sz.y - 7).to_html(), KitArt.ink().to_html() if i < 5 else at5.at(5 + i * KitProps.PIP_PITCH + 5, sz.y - 7).to_html(), "a gap between two pips")
		assert_eq(lit, 6, "six of the seven pips are lit in stage 5")
		assert_lt(5 + 7 * KitProps.PIP_PITCH, sz.x - 15, "seven pips stop before the key's slot")


func test_vsyncs_frame_drop_spots_stand_clear_of_the_minimap() -> void:
	await _boot(7, 4, "boss")
	await wait_physics_frames(3)
	var map_left := game.hud.map_rect().position.x * CardGame.WORLD_PX
	var half := KitArt.size("vsync").x * CardGame.WORLD_PX / 2.0
	for share: float in VsyncBoss.SPOTS:
		var x := VsyncBoss.point_at(share).x
		assert_lt(x + half, map_left, "the hop spot %.2f is not under the minimap" % share)
		assert_gt(x - half, StageRoom.floor_rect().position.x, "nor in the west wall")
	assert_false(0.8 in VsyncBoss.SPOTS, "the spot at 0.8 is gone")
	assert_eq(VsyncBoss.SPOTS.size(), 8, "still a cycle of 8 hops over 5 spots")


func test_the_marks_draw_under_reduce_flashing() -> void:
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	var d := await _ddos()
	await wait_frames(3)   # the cables, the shield and the plates draw without an error
	await _to_phase(d, 2)
	await _until_act(d, DdosBoss.Act.FLOOD)
	await wait_frames(3)
	assert_eq(d.heap_marks().size(), 1, "the bars and the walls still show")
	await _to_phase(d, 3)
	await _until_act(d, DdosBoss.Act.ROLL_TELL)
	await wait_frames(3)
	assert_eq(String(d.heap_marks()[0]["kind"]), "lane")
