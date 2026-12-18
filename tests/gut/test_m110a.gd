extends GutTest
## M110a (v21 stages_design.md 2 and 3, owner 2026-12-10 "build stages"): stage 4 is THE RASTER
## (shown as STAGE 5), reachable by a dev boot only: a 13-room stage on the KERNEL's 5 x 4 map in
## the raster's look; its five enemies (overheat, zfighter, tear, deadpx, shader) do what the design
## says; two fight rooms a stage are V-SYNC TEAR rooms; enemy shots travel x1.1 there and exactly
## x1.0 before; the end of the run is keyed on Tuning.card_stages (M110b: 4, so ROOT is a mid-run
## boss and the stage's own boss ends the run; its elite and boss are tested in test_m110b).
## Every test here fails on f9a5b29 (no RasterPlan, RasterFoes, VsyncTear, KitRaster; stage 4 was
## a copy of stage 1 that a boot could not reach).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m110a_check/runs.jsonl"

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


## A Tuning value for this test only (put back after it).
func _tune(key: String, value: Variant) -> void:
	if not _saved.has(key):
		_saved[key] = Tuning.get(key)
	Tuning.set(key, value)


func _boot(seed_n := 7, stage_n := 4, room := "") -> void:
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
	for round_n in 3:
		for e in _foes():
			var h := Component.find(e, Health) as Health
			if h != null and not h.dead:
				h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))
		for s in _shots():
			s.queue_free()
		await wait_physics_frames(3)


func _kill(e: Node) -> void:
	var h := Component.find(e, Health) as Health
	h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))


## A bit dropped at `at` (it enters the tree deferred): the pickup nearest to it.
func _bit(at: Vector2) -> Node2D:
	game._drop(&"gem", at)
	await wait_physics_frames(2)
	var best: Node2D = null
	for p in get_tree().get_nodes_in_group(&"pickup"):
		var n := p as Node2D
		if n != null and not n.is_queued_for_deletion() and (best == null or n.global_position.distance_to(at) < best.global_position.distance_to(at)):
			best = n
	return best


func _mid() -> Vector2:
	return StageRoom.floor_rect().get_center()


## One stage 4 enemy at `at` from the room's middle, the player `off` from the middle; the room
## has nothing else.
func _one(id: String, off := Vector2(300, 0), at := Vector2.ZERO) -> Node:
	await _clear()
	game.player.global_position = _mid() + off
	var e := CardFoes.spawn(id, _mid() + at, 4)
	await wait_physics_frames(2)
	assert_not_null(e, "spawned %s" % id)
	return e


func _shot_hit(e: Node, amount := 0.5) -> bool:
	var h := Component.find(e, Health) as Health
	return h.take(DamageInfo.make(amount, &"projectile", &"player", (e as Node2D).global_position + Vector2(0, -30)))


func _gen(seed_n: int, stage_n := 4) -> Stage:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	return StageGen.generate(rng, -1, stage_n)


# --- the stage -------------------------------------------------------------------------------------

func test_stage_4_is_the_raster_solvable_and_the_same_from_a_seed() -> void:
	for s in [1, 2, 3, 7, 11, 42]:
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		var st := StageGen.generate(rng, -1, 4)
		assert_eq(st.stage_no, 4)
		assert_eq(st.biome, "raster")
		assert_eq(st.rooms.size(), 13, "13 rooms (seed %d)" % s)
		assert_eq(st.rooms.size(), Tuning.card_stage_rooms[3])
		assert_eq(st.grid, StageGen.KERNEL_GRID, "the KERNEL's 5 x 4 map")
		assert_true(st.connected() and st.solvable(), "seed %d can be finished" % s)
		assert_true(st.elite >= 0 and st.fountain >= 0 and st.boss >= 0)
		for r in st.rooms:
			assert_eq(r.stage_no, 4)
		var rng2 := RandomNumberGenerator.new()
		rng2.seed = s
		var again := StageGen.generate(rng2, -1, 4)
		assert_eq(again.text(), st.text(), "the same stage from the same seed (%d)" % s)
		assert_eq(rng2.state, rng.state, "...and the same draws")
		assert_ne(_gen(s + 100).text(), st.text(), "another seed, another stage")
		assert_true(st.gravity_rooms().is_empty(), "no GRAVITY BUG here")


func test_the_tear_is_in_exactly_two_fight_rooms_never_the_first() -> void:
	for s in range(1, 25):
		var st := _gen(s)
		var ev := st.event_rooms()
		assert_eq(ev.size(), Tuning.card_s4_tear_rooms, "seed %d" % s)
		assert_eq(ev.size(), 2)
		var first := KernelPlan.fights(st)[0]
		for i in ev:
			assert_eq(st.rooms[i].kind, StageRoom.NORMAL, "a fight room")
			assert_eq(st.rooms[i].event, "tear")
			assert_ne(i, first.index, "never the first fight room")
			assert_true(st.rooms[i].text().ends_with(" event=tear"), "in the stage's text (the digest)")
	for n in [1, 2, 3]:
		assert_true(_gen(7, n).event_rooms().is_empty(), "no map event in stage %d" % n)


func test_spawn_rules_debuts_and_the_mix() -> void:
	var seen := {}
	var raster_n := 0
	var all_n := 0
	for s in range(1, 31):
		var st := _gen(s)
		var fights := KernelPlan.fights(st)
		var debuted: Array[String] = []
		for i in fights.size():
			var r := fights[i]
			var ids: Array[String] = []
			for q: Array in r.spawns:
				ids.append(String(q[0]))
				assert_true(RasterFoes.has(q[0]) or KernelFoes.has(q[0]) or HeapFoes.has(q[0]) or String(q[0]) in CardFoes.IDS or q[0] == "racers",
					"a known id: %s" % q[0])
			if i < RasterPlan.KINDS.size():
				assert_eq(ids.slice(1), ["beetle", "beetle"] as Array[String], "a debut room: the new kind and two beetles")
				assert_true(ids[0] in RasterPlan.KINDS)
				debuted.append(ids[0])
				continue
			var kinds := {}
			var bodies := 0
			for id in ids:
				kinds[id] = true
				seen[id] = true
				bodies += RasterPlan.bodies(id)
				all_n += 1
				if id in RasterPlan.KINDS:
					raster_n += 1
			assert_lte(kinds.size(), RasterPlan.MAX_KINDS, "at most 4 kinds a room")
			assert_lte(ids.count("deadpx"), 1, "one dead pixel cluster")
			assert_lte(ids.count("shader"), 1, "one shader")
			for id in RasterPlan.TWO_EACH:
				assert_lte(ids.count(id), 2, "at most two %s" % id)
			assert_lte(ids.count("rootkit") + ids.count("leak") + ids.count("pointer"), 1, "one floor-pattern enemy")
			assert_lte(bodies, Tuning.card_s4_enemies_max + RasterPlan.CLUSTER - 1, "the cap (a cluster may end a room)")
			assert_gte(bodies, 3)
		debuted.sort()
		var want := RasterPlan.KINDS.duplicate()
		want.sort()
		assert_eq(debuted, want, "each of the five debuts once (seed %d)" % s)
		assert_eq(st.rooms[st.elite].spawns[0][0], StageRoom.ELITE)
		assert_eq(st.rooms[st.boss].spawns, [["boss", StageRoom.cols / 2, (StageRoom.rows + 1) / 2 - 2]])
	for id in RasterPlan.KINDS:
		assert_true(seen.has(id), "%s shows up in mixed rooms" % id)
	assert_true(seen.has("beetle") and (seen.has("rootkit") or seen.has("stack") or seen.has("jammer") or seen.has("gwell")), "old kinds stay in the mix")
	var share := float(raster_n) / float(all_n)
	assert_between(share, 0.3, 0.6, "about half the mixed rooms' enemies are the stage's own (%.2f)" % share)


func test_a_boot_reaches_stage_4_in_the_normal_run() -> void:
	assert_eq(Tuning.card_stages, 6, "M112b: the run's last stage is THE SOURCE; THE RASTER is number 4, inside it")
	assert_gte(Tuning.card_stages_built, 4)   # M111a: 5 (THE NETWORK, a dev boot only)
	await _boot(7, 4)
	assert_eq(game.stage_no, 4)
	assert_eq(CardGame.shown_stage(game.stage_no), 5, "shown as STAGE 5")
	assert_eq(game.stage.stage_no, 4)
	assert_eq(game.stage.biome, "raster")
	assert_eq(game.room_view.biome, "raster", "baked in the raster's look")
	assert_eq(game.stage.rooms.size(), 13)
	assert_not_null(game.raster_marks)
	# M110b: the stage's own elite and boss (the stand-ins are gone).
	var elite := CardFoes.spawn(StageRoom.ELITE, _mid(), 4)
	var boss := CardFoes.spawn("boss", _mid() + Vector2(0, -150), 4)
	await wait_physics_frames(2)
	assert_true(elite is ThrottlerElite, "THE THROTTLER is the stage's elite")
	assert_true(boss is VsyncBoss, "VSYNC.SYS is the stage's boss")


func test_past_the_built_stages_a_boot_stops_at_the_last_one_built() -> void:
	await _boot(7, 9)
	assert_eq(game.stage_no, Tuning.card_stages_built, "never past the last stage built (M111a: stage 5)")


func test_the_end_is_keyed_on_the_last_stage_not_on_root() -> void:
	_tune("card_stages", 3)   # the run as it was before M110b: ROOT last
	await _boot(7, 3, "boss")
	await wait_physics_frames(3)
	assert_true(game.boss is RootBoss)
	_kill(game.boss)
	await wait_physics_frames(2)
	assert_true(game.shipped, "the boss of the run's last stage ends it: v1.0")
	assert_eq(game.reward, "", "no module offer")


func test_root_is_a_mid_run_boss_once_the_run_has_a_stage_after_it() -> void:
	await _boot(7, 3, "boss")
	await wait_physics_frames(3)
	assert_true(game.boss is RootBoss)
	_kill(game.boss)
	await wait_seconds(2.0)
	assert_false(game.shipped, "ROOT is not the last boss any more")
	assert_eq(game.ended, &"", "the run goes on")
	assert_ne(game.reward, "", "its module offer comes, as DEFRAG's does")
	assert_false(game.core.is_empty(), "and its upgrade core")
	assert_true(game.tele_ready(), "the teleporter to the armory stands")
	game.open_terminal()
	await wait_physics_frames(2)
	game._on_deployed()
	await wait_physics_frames(3)
	assert_eq(game.stage_no, 4, "the armory's door leads to stage 4")
	assert_eq(game.stage.biome, "raster")
	assert_eq(game.ended, &"")


func test_the_run_ends_at_stage_4s_boss_room_when_it_is_cut_there() -> void:
	_tune("card_stages", 4)   # the run as it was before M111b: VSYNC.SYS last
	await _boot(7, 4, "boss")
	await wait_physics_frames(3)
	assert_true(game.boss is VsyncBoss, "VSYNC.SYS")
	_kill(game.boss)
	await wait_physics_frames(2)
	assert_true(game.shipped, "stage 4 as the run's last stage: its boss ends the run")


func test_vsync_is_a_mid_run_boss_once_the_run_has_a_stage_after_it() -> void:
	await _boot(7, 4, "boss")
	await wait_physics_frames(3)
	assert_true(game.boss is VsyncBoss, "VSYNC.SYS")
	_kill(game.boss)
	await wait_seconds(2.5)
	assert_false(game.shipped, "M111b: VSYNC.SYS is not the last boss any more")
	assert_eq(game.ended, &"", "the run goes on")
	assert_ne(game.reward, "", "its module offer comes")


# --- the numbers -----------------------------------------------------------------------------------

func test_enemy_shots_are_faster_from_stage_4_and_untouched_before() -> void:
	for n in 4:
		assert_eq(CardFoes.shot_speed(n), 1.0, "exactly 1.0 in stage %d" % n)
	assert_eq(CardFoes.shot_speed(4), Tuning.card_shot_speed[4])
	assert_gt(CardFoes.shot_speed(4), 1.0)
	await _boot(7, 3)
	var slow := CardFoes.shoot(_mid(), Vector2.RIGHT, 400.0)
	assert_eq((slow.get(&"velocity") as Vector2), Vector2(400.0, 0.0), "stage 3: as fired")
	await wait_physics_frames(2)   # the shot joins the world before the game goes: no orphan at exit
	game.free()
	game = null
	RunState.reset(1)
	await _boot(7, 4)
	var fast := CardFoes.shoot(_mid(), Vector2.RIGHT, 400.0)
	var packet := HeapFoes.spawn("pointer", _mid() + Vector2(0, 150))
	assert_almost_eq((fast.get(&"velocity") as Vector2).x, 400.0 * Tuning.card_shot_speed[4], 0.01, "stage 4: x1.1")
	var old := (packet as HeapFoe).packet(Vector2.LEFT, 300.0)
	assert_almost_eq((old.get(&"velocity") as Vector2).x, -300.0 * Tuning.card_shot_speed[4], 0.01, "an old kind's shot too")
	# The player's shots are not touched.
	var mine := RunState.spawn(Shooter.PROJECTILE, _mid(), {&"kind": &"player_projectile", &"faction": &"player", &"velocity": Vector2(500, 0), &"damage": 1.0})
	EventBus.projectile_fired.emit(mine)
	assert_eq((mine.get(&"velocity") as Vector2).x, 500.0)
	await wait_physics_frames(2)   # the shots join the world (it frees them): no orphan at exit


func test_stage_4_numbers() -> void:
	assert_eq(Tuning.card_s4_enemies, 1.9)
	assert_eq(Tuning.card_s4_enemies_max, 12)
	assert_eq(Tuning.card_stage_hp[4], 1.7)   # M120: the flatter ramp (1.8 before); M155: 1.6 -> 1.7
	assert_eq(Tuning.card_s4_share, [50, 25, 15] as Array[int])
	assert_eq(Tuning.card_stage_hp.slice(0, 4), [1.0, 1.15, 1.3, 1.5] as Array[float], "the earlier stages' ramp (M120: the flatter one; M155)")
	await _boot(7, 4)
	await _clear()
	var b3 := CardFoes.spawn("beetle", _mid() + Vector2(0, 100), 3)
	var b4 := CardFoes.spawn("beetle", _mid() + Vector2(0, -100), 4)
	var o4 := CardFoes.spawn("overheat", _mid() + Vector2(200, 0), 4)
	var k4 := CardFoes.spawn("jammer", _mid() + Vector2(-200, 0), 4)
	var k3 := CardFoes.spawn("jammer", _mid() + Vector2(-200, 150), 3)
	await wait_physics_frames(2)
	var hp := func(e: Node) -> float: return (Component.find(e, Health) as Health).max_hp()
	assert_almost_eq(hp.call(b4), Tuning.chaser_hp * Tuning.card_s4_hp * Tuning.card_hp_all * Tuning.card_stage_hp[4] * Tuning.card_beetle_hp, 0.001)
	assert_gt(hp.call(b4), hp.call(b3), "tougher than in THE KERNEL")
	assert_almost_eq(hp.call(o4), Tuning.raster_overheat_hp * Tuning.card_hp_all * Tuning.card_stage_hp[4], 0.001)
	assert_almost_eq(float(hp.call(k4)) / float(hp.call(k3)), Tuning.card_s4_hp_kernel * Tuning.card_stage_hp[4] / Tuning.card_stage_hp[3], 0.001, "a KERNEL kind: its own ramp")
	assert_eq(KernelFoe.ktell(1.0), maxf(Tuning.kernel_tell_min, Tuning.kernel_tell * RunState.rules.enemy_pause_mult), "the tell time is the KERNEL's")


func test_bits_are_x1_75_three_kills_in_four_drop_one_more() -> void:
	await _boot(7, 4)
	await _clear()
	for p in get_tree().get_nodes_in_group(&"pickup"):
		p.queue_free()
	await wait_physics_frames(2)
	game.player.global_position = _mid() + Vector2(0, 250)
	game.kills = 0
	for i in 4:
		var b := CardFoes.spawn("beetle", _mid() + Vector2(-300 + i * 200, -150), 4)
		await wait_physics_frames(2)
		_kill(b)
		await wait_physics_frames(2)
	var bits := 0
	for p in get_tree().get_nodes_in_group(&"pickup"):
		if not p.is_queued_for_deletion() and StringName(p.get(&"pickup_kind")) != &"heal":
			bits += 1
	assert_eq(bits, 4 * Tuning.card_bits_per_kill + 3, "4 kills: 3 extra bits")


# --- the enemies -----------------------------------------------------------------------------------

func test_overheat_leaves_burning_tiles_that_light_burn_and_go_out() -> void:
	await _boot(7, 4)
	var o := await _one("overheat", Vector2(0, 330))
	for i in int((Tuning.raster_overheat_every * 2.0 + 0.1) * 60.0):
		await wait_physics_frames(1)
	assert_gte(int(o.get(&"dropped")), 2, "a tile every 0.6 s")
	var tiles: Array = o.get(&"tiles")
	assert_false(tiles.is_empty())
	var first: Dictionary = tiles[0]
	assert_true((o as Node2D).global_position.distance_to(first["at"]) > 20.0, "it is left behind")
	var marks: Array = o.call(&"heap_marks")
	assert_eq(String(marks[0]["kind"]), "burn")
	# A fresh tile lights first: it hurts nobody. Then it burns.
	RunState.invincible = false
	var h := Component.find(game.player, Health) as Health
	var hp0 := h.hp()
	o.call(&"drop")
	var fresh: Dictionary = (o.get(&"tiles") as Array)[-1]
	(o as Node2D).global_position = _mid() + Vector2(-400, -200)   # away: only the tile can hurt
	game.player.global_position = fresh["at"]
	await wait_physics_frames(int(Tuning.raster_overheat_arm * 60.0) - 6)
	assert_eq(h.hp(), hp0, "lighting: no hurt yet")
	assert_lt(float((o.call(&"heap_marks") as Array)[-1]["u"]), 1.0)
	for i in 40:
		game.player.global_position = fresh["at"]
		await wait_physics_frames(1)
		if h.hp() < hp0:
			break
	assert_lt(h.hp(), hp0, "burning: it hurts the player standing in it")
	assert_gte(int(o.get(&"burns")), 1)
	RunState.invincible = true
	# Tiles go out after their life, and with the overheat.
	game.player.global_position = _mid() + Vector2(0, 330)
	var n0 := (o.get(&"tiles") as Array).size()
	assert_lte(n0, ceili((Tuning.raster_overheat_burn_s + Tuning.raster_overheat_arm) / Tuning.raster_overheat_every) + 2, "the oldest cool first")
	_kill(o)
	await wait_physics_frames(3)
	for e in _foes():
		assert_ne(String(e.get(&"heap_kind")), "overheat")


func test_zfighter_swaps_its_two_spots_and_only_the_solid_one_is_there() -> void:
	_tune("raster_zfighter_range", 0.0)   # no lunge here: the swap alone
	_tune("raster_zfighter_speed", 0.0)
	await _boot(7, 4)
	var z := await _one("zfighter", Vector2(0, 300), Vector2(-250, -100)) as Node2D
	var other: Vector2 = z.get(&"other")
	assert_ne(other, Vector2.INF, "it has a second spot")
	assert_gt(other.distance_to(z.global_position), 60.0)
	var solid := z.global_position
	assert_eq(_foes().size(), 1, "one body: the other spot is nothing to hit")
	for i in int(Tuning.raster_zfighter_swap * 60.0) + 6:
		await wait_physics_frames(1)
		if int(z.get(&"swaps")) > 0:
			break
	assert_eq(int(z.get(&"swaps")), 1, "they swap after 1.6 s")
	assert_almost_eq(z.global_position.distance_to(other), 0.0, 4.0, "the body stands where the other spot was")
	assert_almost_eq((z.get(&"other") as Vector2).distance_to(solid), 0.0, 4.0, "and the other spot where the body was")
	var marks: Array = z.call(&"raster_marks")
	assert_eq(String(marks[1]["kind"]), "holo", "the see-through copy is drawn at the other spot")
	assert_eq(marks[1]["at"], z.get(&"other"))
	# Never onto a wall.
	z.set(&"other", Vector2(10, 10))
	var at := z.global_position
	assert_false(bool(z.call(&"swap")), "a spot in the wall: no swap")
	assert_eq(z.global_position, at)


func test_zfighter_is_the_hunter_it_comes_fast_and_lunges_often() -> void:
	assert_gt(Tuning.raster_zfighter_speed, Tuning.chaser_speed, "faster than a beetle")
	_tune("raster_zfighter_swap", 99.0)
	await _boot(7, 4)
	var z := await _one("zfighter", Vector2(0, 0), Vector2(-420, 0)) as Node2D
	var d0 := z.global_position.distance_to(game.player.global_position)
	var saw_lane := false
	var lane_ok := false
	for i in 300:
		await wait_physics_frames(1)
		if int(z.get(&"hunt")) == 1:
			var m: Array = z.call(&"heap_marks")
			saw_lane = m.size() == 1 and String(m[0]["kind"]) == "lane"
			var l: Array = z.call(&"lane")
			lane_ok = KernelFoe.near_line(game.player.global_position, l[0], l[1], 40.0)
			break
	assert_true(saw_lane, "a LANE tells the lunge")
	assert_true(lane_ok, "...through the player")
	assert_lt(z.global_position.distance_to(game.player.global_position), d0)
	assert_almost_eq(KernelFoe.ktell(Tuning.raster_zfighter_tell), 0.6 * Tuning.kernel_tell, 0.001)
	for i in 300:
		# The player keeps away: the hunter keeps coming.
		game.player.global_position = _mid() + Vector2(380.0 * (1.0 if (i / 100) % 2 == 0 else -1.0), 0)
		await wait_physics_frames(1)
	assert_gte(int(z.get(&"lunges")), 3, "it lunges often (%d in 5 s)" % int(z.get(&"lunges")))


func test_tear_locks_its_row_then_fragments_run_the_strip() -> void:
	await _boot(7, 4)
	var t := await _one("tear", Vector2(0, 280), Vector2(100, -60)) as Node2D
	t.set(&"_left", 0.0)
	await wait_physics_frames(2)
	assert_eq(int(t.get(&"cut")), 1, "it tells")
	var fr := StageRoom.floor_rect()
	var marks: Array = t.call(&"heap_marks")
	assert_eq(String(marks[0]["kind"]), "strip")
	assert_eq((marks[0]["from"] as Vector2).x, fr.position.x, "the LANE crosses the whole room...")
	assert_eq((marks[0]["to"] as Vector2).x, fr.end.x)
	assert_almost_eq((marks[0]["from"] as Vector2).y, t.global_position.y, 2.0, "...at its row")
	assert_eq(_shots().size(), 0, "nothing fires during the tell")
	var row := float(t.get(&"row_y"))
	for i in 120:
		await wait_physics_frames(1)
		if int(t.get(&"cut")) == 0:
			break
	assert_eq(int(t.get(&"cuts")), 1)
	await wait_physics_frames(2)
	var shots := _shots()
	assert_eq(shots.size(), Tuning.raster_tear_frags * 2, "fragments both ways")
	var east := 0
	for s in shots:
		var v: Vector2 = s.get(&"velocity")
		assert_eq(v.y, 0.0, "along the strip")
		assert_almost_eq((s as Node2D).global_position.y, row, 1.0)
		assert_true(s.has_meta(&"card_frag"), "triangle fragments")
		assert_almost_eq(absf(v.x), Tuning.raster_frag_speed * Tuning.card_shot_speed[4], 0.01)
		if v.x > 0.0:
			east += 1
	assert_eq(east, Tuning.raster_tear_frags)


func test_dead_pixels_come_in_clusters_never_move_and_fire_plus_then_x() -> void:
	await _boot(7, 4)
	await _clear()
	for at: Vector2 in [Vector2(120, 150), Vector2(330, 250), Vector2(600, 400)]:
		var n := RasterFoes.cluster_size(at)
		assert_between(n, Tuning.raster_deadpx_min, Tuning.raster_deadpx_max, "3 to 5 a cluster")
	game.player.global_position = _mid() + Vector2(300, 200)
	var at0 := _mid() + Vector2(-100, -50)
	var first := CardFoes.spawn("deadpx", at0, 4)
	await wait_physics_frames(2)
	var px := _foes()
	assert_eq(px.size(), RasterFoes.cluster_size(at0), "the whole cluster at once")
	assert_eq(first, px[0])
	var where := {}
	for e in px:
		assert_eq(String(e.get(&"heap_kind")), "deadpx")
		assert_eq(int(e.get(&"cluster")), px.size())
		where[e] = (e as Node2D).global_position
	# Two beats: one pixel fires a +, the next an x. Never aimed: the same from anywhere.
	var shapes: Array[String] = []
	var dirs := []
	var beat := int(Tuning.raster_deadpx_beat * CardFoes.ranged_cd() * 60.0)   # M120: x card_ranged_cd_mult
	for b in 2:
		for s in _shots():
			s.queue_free()
		game.player.global_position = _mid() + Vector2(300.0 - 600.0 * b, 200)
		await wait_physics_frames(beat)
		var mine := _shots()
		assert_eq(mine.size(), 4, "four fragments a beat")
		var set_now: Array[Vector2] = []
		for s in mine:
			set_now.append((s.get(&"velocity") as Vector2).normalized().snapped(Vector2(0.01, 0.01)))
			assert_true(s.has_meta(&"card_frag"))
		dirs.append(set_now)
		for e in px:
			if int(e.get(&"volleys")) == 1 and not String(e.get(&"last_shape")) in shapes:
				shapes.append(String(e.get(&"last_shape")))
	assert_eq(shapes, ["+", "x"] as Array[String], "a + then an x")
	for d: Vector2 in dirs[0]:
		assert_true(is_zero_approx(d.x) or is_zero_approx(d.y), "the +: along the axes")
	for d: Vector2 in dirs[1]:
		assert_almost_eq(absf(d.x), absf(d.y), 0.02, "the x: the diagonals")
	var fired := 0
	for e in px:
		fired += int(e.get(&"volleys"))
		assert_almost_eq(((e as Node2D).global_position - (where[e] as Vector2)).length(), 0.0, 0.5, "it never moves")
	assert_eq(fired, 2, "one pixel a beat, in turn")


func test_shader_paints_the_nearest_enemy_a_bubble_that_eats_one_hit() -> void:
	await _boot(7, 4)
	var s := await _one("shader", Vector2(0, 330), Vector2(-150, 0)) as Node2D
	var near := CardFoes.spawn("trojan", _mid() + Vector2(0, -60), 4) as Node2D
	var far := CardFoes.spawn("trojan", _mid() + Vector2(200, -150), 4) as Node2D
	await wait_physics_frames(2)
	for e: Node in [near, far]:
		e.set_physics_process(false)   # they stand still: the pick is the test's
	s.set(&"_left", 0.0)
	await wait_physics_frames(2)
	assert_eq(int(s.get(&"paint_state")), 1, "its brush is up")
	assert_eq(s.get(&"pick"), near, "the nearest enemy")
	assert_eq(String((s.call(&"raster_marks") as Array)[0]["kind"]), "paint")
	assert_false(RasterFoe.painted(near), "not painted during the tell")
	for i in 60:
		await wait_physics_frames(1)
		if int(s.get(&"paints")) > 0:
			break
	assert_true(RasterFoe.painted(near), "painted")
	assert_false(RasterFoe.painted(far))
	assert_false(RasterFoe.painted(s), "never itself")
	var h := Component.find(near, Health) as Health
	var hp0 := h.hp()
	assert_false(_shot_hit(near), "the bubble eats the hit")
	assert_eq(h.hp(), hp0)
	assert_false(RasterFoe.painted(near), "and is gone")
	assert_true(_shot_hit(near), "the next hit lands")
	assert_lt(h.hp(), hp0)
	# It repaints: the nearest without a bubble.
	assert_true(RasterFoe.paint(near))
	assert_false(RasterFoe.paint(near), "one bubble at a time on a body")
	s.set(&"_left", 0.0)
	await wait_physics_frames(2)
	assert_eq(s.get(&"pick"), far, "the next one: the nearest it has not painted")
	assert_almost_eq(Tuning.raster_shader_every, 4.0, 0.001)


func test_no_raster_body_is_red_or_gold_and_the_art_is_drawn() -> void:
	var bad := {}
	for name in ["red", "gold"]:
		for c: Color in KitArt.ramp(name):
			bad[c.to_rgba32()] = name
	for look: String in ["overheat", "zfighter", "tear", "deadpx", "shader"]:
		assert_eq(KitArt.frames(look), 3, "%s: two moves and the tell" % look)
		for f in 2:
			var b := KitArt.sprite(look, f)
			assert_not_null(b)
			for y in b.h:
				for x in b.w:
					assert_false(bad.has(b.at(x, y).to_rgba32()), "%s frame %d has no %s" % [look, f, bad.get(b.at(x, y).to_rgba32(), "")])
		assert_ne(KitArt.sprite(look, 2).img.get_data(), KitArt.sprite(look, 0).img.get_data(), "%s has a tell frame" % look)
	assert_eq(KitArt.frames("frag"), 2)
	var room := KitHeap.room(27, 18, ["n", "e"], [[5, 5, 3, 2]], 3, "raster")
	assert_eq(Vector2i(room.w, room.h), Vector2i(27 * 16, 18 * 16))
	var wine := {}
	for c: Color in KitArt.ramp("raster"):
		wine[c.to_rgba32()] = true
	var n := 0
	for y in range(40, 260, 7):
		for x in range(24, 400, 5):
			if wine.has(room.at(x, y).to_rgba32()):
				n += 1
	assert_gt(n, 800, "a wine floor")
	assert_ne(room.img.get_data(), KitHeap.room(27, 18, ["n", "e"], [[5, 5, 3, 2]], 3, "kernel").img.get_data())
	assert_eq(KitHeap.dress(room, 27, 18, ["n", "e"], [[5, 5, 3, 2]], StageGen.cluster("tl"), 3, "normal", true, "raster", 2), [] as Array[int])
	assert_gt(KitRaster.tear_mark(9, 9).count(), 20)
	var trainer: GDScript = load("res://card/modules/mod_trainer.gd")
	assert_eq(trainer.attack_of("zfighter"), "lunge", "the Trainer knows the new kinds' attacks")
	assert_eq(trainer.attack_of("tear"), "shot")


# --- V-SYNC TEAR -----------------------------------------------------------------------------------

func _tear() -> VsyncTear:
	var t := VsyncTear.new()
	t.game = game
	game.world.add_child(t)
	return t


func _until(t: VsyncTear, state: int, frames := 600) -> void:
	for i in frames:
		if t.state == state:
			return
		await wait_physics_frames(1)


func test_the_cycle_alternates_halves_and_ways_on_a_fixed_beat() -> void:
	var halves := []
	var ways := []
	for n in 8:
		halves.append(VsyncTear.half_of(n))
		ways.append(VsyncTear.dir_of(n))
	assert_eq(halves, [0, 1, 0, 1, 0, 1, 0, 1], "top, bottom, top, bottom")
	assert_eq(ways, [1.0, -1.0, -1.0, 1.0, 1.0, -1.0, -1.0, 1.0], "each half goes, then comes back")
	await _boot(7, 4)
	await _clear()
	var t := _tear()
	assert_eq(t.state, VsyncTear.Tear.CALM)
	var f0 := Engine.get_physics_frames()
	var frames := 0
	await _until(t, VsyncTear.Tear.BAR)
	frames = Engine.get_physics_frames() - f0
	assert_almost_eq(frames / 60.0, Tuning.raster_vsync_lead, 0.1, "the first bars after the lead")
	assert_eq(t.half, 0)
	f0 = Engine.get_physics_frames()
	assert_between(t.bar_u(), 0.0, 0.2)
	await _until(t, VsyncTear.Tear.SLIDE)
	frames = Engine.get_physics_frames() - f0
	assert_almost_eq(frames / 60.0, Tuning.raster_vsync_bar, 0.1, "the bars fill for 1 s")
	assert_true(t.sliding())
	assert_eq(t.tears, 1)
	f0 = Engine.get_physics_frames()   # the first tear starts here; the next bars fill 8 s after its own
	await _until(t, VsyncTear.Tear.CALM)
	await _until(t, VsyncTear.Tear.BAR, 900)
	frames = Engine.get_physics_frames() - f0
	assert_almost_eq(frames / 60.0 + Tuning.raster_vsync_bar, Tuning.raster_vsync_every, 0.15, "a tear every 8 s")
	assert_eq(t.half, 1, "then the other half")
	assert_eq(t.dir, -1.0)


func test_the_half_slides_two_tiles_with_everything_on_it() -> void:
	_tune("raster_vsync_lead", 0.1)
	_tune("raster_deadpx_beat", 999.0)
	await _boot(7, 4)
	await _clear()
	var mid := _mid()
	var seam := StageEvent.seam_y()
	var top := Vector2(mid.x, seam - 120.0)
	var low := Vector2(mid.x, seam + 150.0)
	game.player.global_position = top
	# Two lone dead pixels (they never move, and here never fire): only the tear moves them.
	var e_top := RasterFoes.spawn("deadpx", top + Vector2(-90, 0), {&"slot": 0, &"cluster": 1})
	var e_low := RasterFoes.spawn("deadpx", low, {&"slot": 0, &"cluster": 1})
	var shot := CardFoes.shoot(top + Vector2(0, -60), Vector2.DOWN, 0.001)
	var mine := RunState.spawn(Shooter.PROJECTILE, top + Vector2(40, -60), {&"kind": &"player_projectile", &"faction": &"player", &"velocity": Vector2(0, 0.001), &"damage": 0.0})
	for q: Node in [shot, mine]:
		q.set(&"lifetime", 60.0)
	# A free spot out of the player's reach, free two tiles east as well.
	var spot := Vector2.INF
	for dx: float in [-330.0, -280.0, 240.0, 300.0, -400.0, 380.0]:
		var q := top + Vector2(dx, 30)
		var free := true
		for w in game.room().wall_rects():
			if w.grow(12.0).has_point(q) or w.grow(12.0).has_point(q + Vector2(96, 0)):
				free = false
		if free and spot == Vector2.INF:
			spot = q
	assert_ne(spot, Vector2.INF)
	var bit := await _bit(spot)
	var low_bit := await _bit(low + Vector2(60, 0))
	await wait_physics_frames(3)
	var t := _tear()
	await _until(t, VsyncTear.Tear.BAR)
	var was := {}
	for n: Node2D in [game.player, e_top, e_low, shot, mine, bit, low_bit]:
		was[n] = n.global_position
	var hp0 := (Component.find(game.player, Health) as Health).hp()
	RunState.invincible = false
	await _until(t, VsyncTear.Tear.SLIDE)
	await _until(t, VsyncTear.Tear.CALM)
	RunState.invincible = true
	var two := Tuning.raster_vsync_tiles * Tuning.TILE
	assert_eq(two, 96.0)
	for n: Node2D in [game.player, e_top, shot, mine, bit]:
		assert_almost_eq(n.global_position.x - (was[n] as Vector2).x, two, 1.5, "%s slid two tiles east" % n.name)
	for n: Node2D in [e_low, low_bit]:
		assert_almost_eq(n.global_position.x - (was[n] as Vector2).x, 0.0, 0.5, "the other half stays (%s)" % n.name)
	assert_eq((Component.find(game.player, Health) as Health).hp(), hp0, "no damage")
	assert_almost_eq(t.moved, two, 0.01)


func test_the_slide_never_puts_a_body_in_a_wall_a_block_or_past_the_floor() -> void:
	_tune("raster_vsync_lead", 0.1)
	_tune("raster_deadpx_beat", 999.0)
	await _boot(7, 4)
	await _clear()
	var fr := StageRoom.floor_rect()
	var seam := StageEvent.seam_y()
	# A block the test stands in the top half, two tiles wide, east of the middle.
	var wall := StaticBody2D.new()
	wall.collision_layer = Tuning.LAYER_WORLD
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(96, 96)
	cs.shape = shape
	wall.add_child(cs)
	var block := Rect2(_mid().x + 60.0, seam - 220.0, 96, 96)
	wall.position = block.get_center()
	game.world.add_child(wall)
	game.player.global_position = Vector2(block.position.x - 40.0, block.get_center().y)
	var edge := RasterFoes.spawn("deadpx", Vector2(fr.end.x - 30.0, fr.position.y + 60.0), {&"slot": 0, &"cluster": 1}) as Node2D
	var bit := await _bit(Vector2(fr.end.x - 20.0, seam - 30.0))
	await wait_physics_frames(2)
	var t := _tear()
	await _until(t, VsyncTear.Tear.SLIDE)
	await _until(t, VsyncTear.Tear.CALM)
	var p := game.player.global_position
	assert_lt(p.x, block.position.x - 5.0, "the player stops at the block (%.0f < %.0f)" % [p.x, block.position.x])
	assert_false(block.grow(4.0).has_point(p))
	assert_lt(edge.global_position.x + 10.0, fr.end.x, "the enemy stops at the east wall")
	assert_true(fr.has_point(edge.global_position))
	assert_true(fr.grow(-10.0).has_point(bit.global_position), "the bit stays on the floor")
	wall.queue_free()


func test_a_tear_room_starts_the_event_and_the_clear_ends_it() -> void:
	_tune("raster_vsync_lead", 0.2)
	_tune("raster_vsync_bar", 0.2)
	await _boot(7, 4)
	assert_null(game.stage_event, "the start room has none")
	var ev := game.stage.event_rooms()
	assert_eq(ev.size(), 2)
	var r := game.stage.rooms[ev[0]]
	game.enter_room(r.index, String(r.doors.keys()[0]))
	await wait_physics_frames(3)
	assert_true(game.stage_event is VsyncTear, "the fight room tears")
	assert_null(game.gravity_bug)
	var t := game.stage_event as VsyncTear
	await _until(t, VsyncTear.Tear.SLIDE)
	assert_true(game.tear_said, "Blob speaks of the first one")
	assert_string_contains(game.perch.line, "TEARING")
	# Under reduce_flashing it still tells and slides (its drawing is the bars and the seam).
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	await wait_process_frames(3)
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	await _clear()
	await wait_physics_frames(3)
	assert_true(r.cleared)
	assert_null(game.stage_event, "it ends with the fight")
	assert_false(is_instance_valid(t) and not t.is_queued_for_deletion())
	game.enter_room(r.index, String(r.doors.keys()[0]))
	await wait_physics_frames(2)
	assert_null(game.stage_event, "a cleared room is calm")


func test_the_tear_is_marked_on_the_minimap_and_the_door_plate() -> void:
	await _boot(7, 4)
	var ev := game.stage.event_rooms()
	var r := game.stage.rooms[ev[0]]
	var before: StageRoom = null
	var out_side := ""
	for q in game.stage.rooms:
		for d: String in q.doors:
			if int(q.doors[d]) == r.index and q.kind != StageRoom.BOSS:
				before = q
				out_side = d
	assert_not_null(before)
	game.enter_room(before.index, "")
	game.room_view.signs = game.stage
	await wait_physics_frames(2)
	assert_eq(String(game.room_view.sign_of(out_side)["event"]), "tear", "the door plate says it")
	assert_false(bool(game.room_view.sign_of(out_side)["gravity"]))
	r.cleared = true
	assert_eq(String(game.room_view.sign_of(out_side)["event"]), "", "not once its fight is over")
	r.cleared = false
	var cells: Array = []
	var kinds: Array = []
	var seen: Array = []
	for q in game.stage.rooms:
		cells.append(q.cell)
		kinds.append(q.kind)
		seen.append(q.index)
	var plain := KitProps.minimap(5, 4, cells, kinds, game.stage.links, before.index, [], 4, seen)
	var marked := KitProps.minimap(5, 4, cells, kinds, game.stage.links, before.index, [], 4, seen, [], false, false, [], {r.index: "tear"})
	assert_ne(marked.img.get_data(), plain.img.get_data(), "the minimap cell wears the mark")
	var at := KitProps.minimap_cell(r.cell)
	var red := KitArt.c("red", 3)
	var found := false
	for y in range(at.y, at.y + KitProps.MAP_CH):
		for x in range(at.x, at.x + KitProps.MAP_CW):
			if marked.at(x, y) == red:
				found = true
	assert_true(found, "in the tell's red")
