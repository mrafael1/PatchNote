extends GutTest
## M112a (v21 stages_design.md 2 and 5, owner 2026-12-10 "build stages"): stage 6 is THE SOURCE
## (shown as STAGE 7), reachable by a dev boot only: a 15-room stage on the KERNEL's 5 x 4 map (the
## minimap keeps its size) in the editor's look; its five enemies (null, loop, merge, todo,
## deprecated) do what the design says; two fight rooms a stage are REVERT rooms (WALL BARs on
## all four walls, then every enemy stands where it stood 3 s ago, never inside a wall, a prop or
## the player; HP and the player untouched); enemy shots travel x1.3 there and are glyph
## key-caps; a normal run still ends at DDOS.EXE (Tuning.card_stages 5) until M112b, which also
## replaces the stage's stand-in elite and boss.
## Every test here fails on 6876f7d (no SourcePlan, SourceFoes, RevertEvent, KitSource; stage 6
## was a copy of stage 1 that a boot could not reach).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m112a_check/runs.jsonl"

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


func _boot(seed_n := 7, stage_n := 6, room := "") -> void:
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
		for group: StringName in [&"enemy_projectile", &"player_projectile"]:
			for s in get_tree().get_nodes_in_group(group):
				s.queue_free()
		await wait_physics_frames(3)


func _kill(e: Node) -> void:
	var h := Component.find(e, Health) as Health
	h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))


func _mid() -> Vector2:
	return StageRoom.floor_rect().get_center()


## One stage 6 enemy at `at` from the room's middle, the player `off` from the middle; the room
## has nothing else.
func _one(id: String, off := Vector2(300, 0), at := Vector2.ZERO) -> Node:
	await _clear()
	game.player.global_position = _mid() + off
	var e := CardFoes.spawn(id, _mid() + at, 6)
	await wait_physics_frames(2)
	assert_not_null(e, "spawned %s" % id)
	return e


func _gen(seed_n: int, stage_n := 6) -> Stage:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	return StageGen.generate(rng, -1, stage_n)


func _php() -> Health:
	return Component.find(game.player, Health) as Health


func _hp(e: Node) -> Health:
	return Component.find(e, Health) as Health


## The player can be hurt from now on (the room's grace is over).
func _mortal() -> void:
	for i in 200:
		if not RunState.in_grace():
			break
		await wait_physics_frames(1)
	RunState.invincible = false


## The enemies wake (the 0.4 s they go about their business is over).
func _awake() -> void:
	await wait_seconds(Tuning.card_aggro_delay + 0.1)


func _bits() -> int:
	var n := 0
	for p in get_tree().get_nodes_in_group(&"pickup"):
		if not p.is_queued_for_deletion() and StringName(p.get(&"pickup_kind")) != &"heal":
			n += 1
	return n


# --- the stage -------------------------------------------------------------------------------------

func test_stage_6_is_the_source_15_rooms_solvable_and_the_same_from_a_seed() -> void:
	for s in [1, 2, 3, 7, 11, 42, 77, 123]:
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		var st := StageGen.generate(rng, -1, 6)
		assert_eq(st.stage_no, 6)
		assert_eq(st.biome, "source")
		assert_eq(st.rooms.size(), 15, "15 rooms (seed %d)" % s)
		assert_eq(st.rooms.size(), Tuning.card_stage_rooms[5])
		assert_eq(st.grid, StageGen.KERNEL_GRID, "the KERNEL's 5 x 4 map: the minimap keeps its size")
		assert_true(st.connected() and st.solvable(), "seed %d can be finished" % s)
		assert_true(st.elite >= 0 and st.fountain >= 0 and st.boss >= 0)
		var cells := {}
		for r in st.rooms:
			assert_eq(r.stage_no, 6)
			assert_true(r.cell.x >= 0 and r.cell.y >= 0 and r.cell.x < st.grid.x and r.cell.y < st.grid.y, "on the map")
			assert_false(cells.has(r.cell), "one room a cell")
			cells[r.cell] = true
		var rng2 := RandomNumberGenerator.new()
		rng2.seed = s
		var again := StageGen.generate(rng2, -1, 6)
		assert_eq(again.text(), st.text(), "the same stage from the same seed (%d)" % s)
		assert_eq(rng2.state, rng.state, "...and the same draws")
		assert_ne(_gen(s + 100).text(), st.text(), "another seed, another stage")
		assert_true(st.gravity_rooms().is_empty(), "no GRAVITY BUG here")
	assert_eq(_gen(7, 5).rooms.size(), 13, "THE NETWORK keeps its 13")


func test_the_minimap_fits_as_the_kernels_does() -> void:
	assert_eq(KitProps.minimap_size(StageGen.KERNEL_GRID.x, StageGen.KERNEL_GRID.y), KitProps.minimap_size(5, 4))
	await _boot(7, 6)
	var here := game.hud.map_rect()
	game.free()
	game = null
	await wait_physics_frames(2)
	RunState.reset(1)
	await _boot(7, 5)
	assert_eq(here, game.hud.map_rect(), "the 15-room map covers what the 13-room one does, no more")


func test_revert_is_in_exactly_two_fight_rooms_never_the_first() -> void:
	for s in range(1, 25):
		var st := _gen(s)
		var ev := st.event_rooms()
		assert_eq(ev.size(), Tuning.card_s6_revert_rooms, "seed %d" % s)
		assert_eq(ev.size(), 2)
		var first := KernelPlan.fights(st)[0]
		for i in ev:
			assert_eq(st.rooms[i].kind, StageRoom.NORMAL, "a fight room")
			assert_eq(st.rooms[i].event, "revert")
			assert_ne(i, first.index, "never the first fight room")
			assert_true(st.rooms[i].text().ends_with(" event=revert"), "in the stage's text (the digest)")
	for r in _gen(7, 5).rooms:
		assert_ne(r.event, "revert", "THE NETWORK keeps its LAG")


func test_spawn_rules_debuts_and_the_mix() -> void:
	var seen := {}
	var own_n := 0
	var dep_n := 0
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
				assert_true(SourceFoes.has(q[0]) or NetworkFoes.has(q[0]) or RasterFoes.has(q[0]), "a S6, S5 or S4 id: %s" % q[0])
				assert_false(String(q[0]) in ["bug", "half", "bot"], "a part is never a room's spawn")
			if i < SourcePlan.KINDS.size():
				assert_eq(ids.slice(1), ["deprecated", "deprecated"] as Array[String], "a debut room: the new kind and two DEPRECATED")
				assert_true(ids[0] in SourcePlan.KINDS)
				debuted.append(ids[0])
				continue
			var kinds := {}
			var bodies := 0
			for id in ids:
				kinds[id] = true
				seen[id] = true
				bodies += SourcePlan.bodies(id)
				all_n += 1
				if id in SourcePlan.OWN:
					own_n += 1
				if id == "deprecated":
					dep_n += 1
			assert_lte(kinds.size(), SourcePlan.MAX_KINDS, "at most 4 kinds a room")
			assert_lte(ids.count("null"), 1, "one null")
			assert_lte(ids.count("loop"), 1, "one loop")
			for id in SourcePlan.TWO_EACH:
				assert_lte(ids.count(id), 2, "at most two %s" % id)
			assert_lte(ids.count("botnet"), 1, "the earlier stages' rules hold")
			assert_lte(bodies, Tuning.card_s6_enemies_max + SourcePlan.LOOP - 1, "the cap (a loop may end a room)")
			assert_gte(bodies, 3)
		debuted.sort()
		var want := SourcePlan.KINDS.duplicate()
		want.sort()
		assert_eq(debuted, want, "each of the five debuts once (seed %d)" % s)
		assert_eq(st.rooms[st.elite].spawns[0][0], StageRoom.ELITE)
		assert_eq(st.rooms[st.boss].spawns, [["boss", StageRoom.cols / 2, (StageRoom.rows + 1) / 2 - 2]])
	for id in SourcePlan.KINDS:
		assert_true(seen.has(id), "%s shows up in mixed rooms" % id)
	var network := false
	var raster := false
	for id: String in seen:
		network = network or id in NetworkPlan.KINDS
		raster = raster or id in RasterPlan.KINDS
		assert_false(id in KernelPlan.KINDS or id in KernelPlan.HEAP_KINDS or id in CardFoes.IDS, "no KERNEL, HEAP or plain BOARD kind: %s" % id)
	assert_true(network and raster, "NETWORK and RASTER kinds stay in the mix")
	# M158: an uncapped sniper counts one body (a botnet four): rooms hold a few more earlier ids.
	assert_between(float(own_n) / float(all_n), 0.25, 0.55, "about 45 in 100 are the stage's own")
	assert_between(float(dep_n) / float(all_n), 0.15, 0.5, "DEPRECATED has its own share (and fills in)")
	assert_eq(SourcePlan.bodies("loop"), 6, "a loop counts its bugs")
	assert_eq(SourcePlan.bodies("merge"), 2, "a merge conflict counts both halves")
	assert_eq(Tuning.card_s6_share, [45, 20, 15] as Array[int])


func test_a_boot_reaches_stage_6_the_runs_last_stage() -> void:
	assert_eq(Tuning.card_stages_built, 6)
	await _boot(7, 6)
	assert_eq(game.stage_no, 6)
	assert_eq(CardGame.shown_stage(game.stage_no), 7, "shown as STAGE 7")
	assert_eq(game.stage.stage_no, 6)
	assert_eq(game.stage.biome, "source")
	assert_eq(game.room_view.biome, "source", "baked in the editor's look")
	assert_eq(game.stage.rooms.size(), 15)
	assert_not_null(game.source_marks)
	# M112b: the stage's own elite and boss (the stand-ins are gone).
	var elite := CardFoes.spawn(StageRoom.ELITE, _mid(), 6)
	var boss := CardFoes.spawn("boss", _mid() + Vector2(0, -150), 6)
	await wait_physics_frames(2)
	assert_true(elite is LinterElite, "THE LINTER is the stage's elite")
	assert_true(boss is CompilerBoss, "THE COMPILER is the stage's boss")


func test_past_the_built_stages_a_boot_stops_at_stage_6() -> void:
	await _boot(7, 9)
	assert_eq(game.stage_no, 6, "never past the last stage built")


## M112b: the stage is in the normal run (Tuning.card_stages 6; test_m112b). With the run cut at
## THE NETWORK, as it was in M112a, DDOS.EXE still ends it.
func test_a_run_cut_at_the_network_still_ends_at_ddos_exe() -> void:
	assert_eq(Tuning.card_stages, 6, "M112b: the run's last stage is THE SOURCE")
	_tune("card_stages", 5)
	await _boot(7, 5, "boss")
	await wait_physics_frames(3)
	assert_eq(game.stage.biome, "network")
	assert_true(game.boss is DdosBoss, "DDOS.EXE")
	_kill(game.boss)
	await wait_physics_frames(2)
	assert_true(game.shipped, "stage 5 is the run's last stage: its boss ends the run")
	assert_eq(game.reward, "", "no module offer, no door to stage 6")


# --- the numbers -----------------------------------------------------------------------------------

func test_enemy_shots_are_a_step_faster_and_are_glyph_key_caps() -> void:
	assert_eq(CardFoes.shot_speed(6), Tuning.card_shot_speed[6])
	assert_eq(CardFoes.shot_speed(6), 1.3)
	assert_gt(CardFoes.shot_speed(6), CardFoes.shot_speed(5))
	assert_eq(Tuning.card_shot_speed.slice(0, 6), [1.0, 1.0, 1.0, 1.0, 1.1, 1.2] as Array[float], "the earlier stages' are as they were")
	await _boot(7, 6)
	await _clear()
	var fast := CardFoes.shoot(_mid(), Vector2.RIGHT, 400.0)
	assert_almost_eq((fast.get(&"velocity") as Vector2).x, 520.0, 0.01, "stage 6: x1.3")
	var g := SourceFoe.glyph_at(_mid() + Vector2(0, 100), Vector2.LEFT, "{")
	assert_eq(String(g.get_meta(&"card_glyph")), "{", "the stage's shot shape: a glyph key-cap")
	assert_almost_eq((g.get(&"velocity") as Vector2).x, -Tuning.source_glyph_speed * 1.3, 0.01)
	for ch: String in [";", "{", "}"]:
		assert_true(KitSource.GLYPHS.has(ch))
		assert_eq(KitArt.frames(KitSource.GLYPHS[ch]), 2)
	assert_ne(KitArt.sprite("glyph_open", 0).img.get_data(), KitArt.sprite("glyph_close", 0).img.get_data())
	await wait_physics_frames(2)   # the shots join the world (it frees them): no orphan at exit


func test_stage_6_numbers() -> void:
	assert_eq(Tuning.card_s6_enemies, 2.1)
	assert_eq(Tuning.card_s6_enemies_max, 13)
	assert_eq(Tuning.card_stage_hp[6], 2.3)   # M120: the flatter ramp (2.2 before); M155: 1.9 -> 2.3
	assert_eq(Tuning.card_stage_hp.slice(0, 6), [1.0, 1.15, 1.3, 1.5, 1.7, 2.05] as Array[float], "the earlier stages' ramp (M120: the flatter one; M155)")
	assert_eq(Tuning.card_stage_rooms.slice(0, 5), [9, 11, 13, 13, 13] as Array[int])
	await _boot(7, 6)
	await _clear()
	var b5 := CardFoes.spawn("beetle", _mid() + Vector2(0, 100), 5)
	var b6 := CardFoes.spawn("beetle", _mid() + Vector2(0, -100), 6)
	var f6 := CardFoes.spawn("firewall", _mid() + Vector2(200, 0), 6)
	var o6 := CardFoes.spawn("overheat", _mid() + Vector2(-200, 0), 6)
	var p6 := CardFoes.spawn("ping", _mid() + Vector2(200, 150), 6)
	var l6 := CardFoes.spawn("loop", _mid() + Vector2(-250, 150), 6)
	await wait_physics_frames(2)
	var hp := func(e: Node) -> float: return (Component.find(e, Health) as Health).max_hp()
	assert_almost_eq(hp.call(b6), Tuning.chaser_hp * Tuning.card_s6_hp * Tuning.card_hp_all * Tuning.card_stage_hp[6] * Tuning.card_beetle_hp, 0.001)
	assert_gt(hp.call(b6), hp.call(b5), "tougher than in THE NETWORK")
	assert_almost_eq(hp.call(f6), Tuning.network_firewall_hp * Tuning.card_s6_hp_network * Tuning.card_hp_all * Tuning.card_stage_hp[6], 0.001, "a NETWORK kind: its own ramp")
	assert_almost_eq(hp.call(o6), Tuning.raster_overheat_hp * Tuning.card_s6_hp_raster * Tuning.card_hp_all * Tuning.card_stage_hp[6], 0.001, "a RASTER kind: its own ramp")
	assert_eq(hp.call(p6), 2.0, "a PING keeps its 2 HP")
	assert_almost_eq(hp.call(l6), Tuning.source_loop_hp * Tuning.card_hp_all * Tuning.card_stage_hp[6], 0.001, "a SOURCE kind: the stage's ramp")
	assert_eq(KernelFoe.ktell(1.0), maxf(Tuning.kernel_tell_min, Tuning.kernel_tell * RunState.rules.enemy_pause_mult), "the tell time is the KERNEL's")


func test_bits_are_x2_25_one_more_a_kill_and_another_every_fourth() -> void:
	await _boot(7, 6)
	await _clear()
	for p in get_tree().get_nodes_in_group(&"pickup"):
		p.queue_free()
	await wait_physics_frames(2)
	game.player.global_position = _mid() + Vector2(0, 250)
	game.kills = 0
	for i in 4:
		var b := CardFoes.spawn("beetle", _mid() + Vector2(-300 + i * 200, -150), 6)
		await wait_physics_frames(2)
		_kill(b)
		await wait_physics_frames(2)
	assert_eq(_bits(), 4 * Tuning.card_bits_per_kill + 4 + 1, "4 kills: 4 extra bits and one more on the fourth")
	assert_eq(4 + 1, roundi(4 * 1.25), "x2.25 as the earlier stages count it: +1.25 bits a kill (stage 5: +1)")


# --- the enemies -----------------------------------------------------------------------------------

func test_null_erases_every_shot_crossing_it_the_players_too() -> void:
	_tune("source_null_speed", 0.0)
	await _boot(7, 6)
	var n := await _one("null", Vector2(300, 150), Vector2.ZERO)
	var hole := n as SourceNull
	var beetle := CardFoes.spawn("beetle", _mid() + Vector2(-380, -200), 6)   # the room still fights: the hole stays
	await wait_physics_frames(2)
	assert_eq(String(n.get(&"card_look")), "nullhole")
	assert_true(hole.holds(hole.global_position + Vector2(Tuning.source_null_rx - 4.0, 0)))
	assert_false(hole.holds(hole.global_position + Vector2(Tuning.source_null_rx + 4.0, 0)))
	assert_false(hole.holds(hole.global_position + Vector2(0, Tuning.source_null_ry + 4.0)), "an ellipse, flatter than wide")
	# An enemy shot flying through is erased; one passing beside it flies on.
	var through := CardFoes.shoot(hole.global_position + Vector2(-150, 0), Vector2.RIGHT, 300.0)
	var beside := CardFoes.shoot(hole.global_position + Vector2(-150, Tuning.source_null_ry + 40.0), Vector2.RIGHT, 300.0)
	var mine := RunState.spawn(Shooter.PROJECTILE, hole.global_position + Vector2(150, 0), {&"kind": &"player_projectile", &"faction": &"player",
		&"velocity": Vector2(-300, 0), &"damage": 1.0})
	await wait_seconds(0.6)
	assert_false(is_instance_valid(through) and not through.is_queued_for_deletion(), "the enemy's shot is erased")
	assert_false(is_instance_valid(mine) and not mine.is_queued_for_deletion(), "the player's too")
	assert_true(is_instance_valid(beside) and not beside.is_queued_for_deletion(), "a shot beside it flies on")
	assert_eq(hole.erased, 2)
	assert_eq(_hp(n).hp_ratio, 1.0, "the player's shot did not hurt it")
	# Nothing targets it, nothing hurts it; it is walkable.
	assert_false(EnemyCommon.targetable(n), "no target for auto-aim, homing, hooks, the Trainer")
	assert_false(_hp(n).take(DamageInfo.make(5.0, &"explosion", &"player", hole.global_position)), "nothing hurts it")
	assert_eq(hole.collision_layer, 0, "no body in the way")
	await _mortal()
	var hp0 := _php().hp()
	game.player.global_position = hole.global_position
	await wait_seconds(0.4)
	assert_eq(_php().hp(), hp0, "walkable: standing on it does not hurt")
	RunState.invincible = true
	game.player.global_position = _mid() + Vector2(300, 150)
	# It closes once the room is otherwise clear: no bits, no tally.
	for p in get_tree().get_nodes_in_group(&"pickup"):
		p.queue_free()
	game.tally.clear()
	assert_lt(hole.closing, 0.0, "it stays while the room fights")
	beside.queue_free()
	_kill(beetle)
	await wait_physics_frames(3)
	var bits := _bits()
	await wait_seconds(Tuning.source_null_close + 0.3)
	assert_false(is_instance_valid(n) and not n.is_queued_for_deletion(), "the hole closed")
	assert_eq(_bits(), bits, "it drops nothing")
	assert_false(game.tally.has("nullhole"), "in no tally")


func test_null_drifts_a_tile_a_second_and_bounces() -> void:
	await _boot(7, 6)
	var n := await _one("null", Vector2(300, 150), Vector2(-100, 0))
	var hole := n as SourceNull
	CardFoes.spawn("beetle", _mid() + Vector2(-380, -200), 6)
	_tune("chaser_speed", 0.0)
	await _awake()
	var from := hole.global_position
	await wait_seconds(1.0)
	assert_almost_eq(hole.global_position.distance_to(from), Tuning.TILE, 14.0, "about a tile a second")
	assert_eq(Tuning.source_null_speed, Tuning.TILE)
	# At a wall it turns back in.
	var fr := StageRoom.floor_rect()
	hole.global_position = Vector2(fr.end.x - 30.0, _mid().y)
	hole.way = Vector2.RIGHT
	await wait_seconds(0.5)
	assert_lt(hole.way.x, 0.0, "it bounced off the east wall")
	assert_true(fr.has_point(hole.global_position), "it stays on the floor")


func test_infinite_loop_holds_five_bugs_on_a_ring_one_back_at_a_time() -> void:
	_tune("source_loop_back", 0.6)
	_tune("source_loop_speed", 0.0)
	await _boot(7, 6)
	var c := await _one("loop", Vector2(0, 330), Vector2(0, -120))
	var core := c as SourceLoop
	await wait_physics_frames(4)
	assert_eq(Tuning.source_loop_bugs, 5)
	assert_eq(core.alive_bugs(), 5, "5 bugs")
	assert_eq(String(c.get(&"card_look")), "loopcore")
	var bugs: Array = core.bugs.duplicate()
	for i in bugs.size():
		var b := bugs[i] as SourceBug
		assert_eq(String(b.get(&"card_look")), "loopbug")
		assert_true(b.card_no_bits and b.card_plain, "a bug drops nothing")
		assert_eq(_hp(b).max_hp(), Tuning.source_bug_hp, "1 HP")
		assert_almost_eq(b.global_position.distance_to(core.global_position), Tuning.source_loop_ring, 8.0, "on the ring")
	assert_eq(String((core.source_marks() as Array)[0]["kind"]), "ring", "the ring is drawn")
	# The ring turns.
	var a0 := ((bugs[0] as Node2D).global_position - core.global_position).angle()
	await wait_seconds(0.5)
	var a1 := ((bugs[0] as Node2D).global_position - core.global_position).angle()
	assert_almost_eq(absf(angle_difference(a0, a1)), Tuning.source_loop_turn * 0.5, 0.15, "it turns 1.5 rad a second")
	# Two dead bugs come back one at a time, each on a SPOT shown first.
	_kill(bugs[1])
	_kill(bugs[3])
	await wait_physics_frames(3)
	assert_eq(core.alive_bugs(), 3)
	var spot_seen := false
	var t_first := -1
	var t_second := -1
	for i in 200:
		await get_tree().physics_frame
		for mk: Dictionary in core.heap_marks():
			spot_seen = spot_seen or String(mk["kind"]) == "spot"
		if t_first < 0 and core.alive_bugs() == 4:
			t_first = i
		if core.alive_bugs() == 5:
			t_second = i
			break
	assert_true(spot_seen, "a red SPOT rides the place it comes back on")
	assert_gt(t_first, 0)
	assert_almost_eq((t_second - t_first) / 60.0, 0.6, 0.1, "one every source_loop_back, not both at once")
	assert_eq(core.made, 7)
	# The core dies: the bugs die with it, in no tally.
	game.tally.clear()
	_kill(c)
	await wait_physics_frames(4)
	for e in _foes():
		assert_ne(String(e.get(&"heap_kind")), "bug", "the loop ends with its core")
	assert_eq(int(game.tally.get("loopcore", 0)), 1)
	assert_false(game.tally.has("loopbug"), "a bug counts in no tally")


func test_the_loops_bugs_hurt_the_core_does_not_and_it_comes_at_you() -> void:
	await _boot(7, 6)
	var c := await _one("loop", Vector2(0, 250), Vector2(0, -200))
	var core := c as SourceLoop
	await _awake()
	var d0 := core.global_position.distance_to(game.player.global_position)
	await wait_seconds(1.0)
	assert_lt(core.global_position.distance_to(game.player.global_position), d0 - 40.0, "the core walks at the player")
	_tune("source_loop_speed", 0.0)
	await _mortal()
	var hp0 := _php().hp()
	game.player.global_position = core.global_position
	await wait_seconds(0.5)
	assert_eq(_php().hp(), hp0, "the core itself does not hurt")
	# On the ring a bug comes round and touches.
	for i in 400:
		game.player.global_position = core.global_position + Vector2(Tuning.source_loop_ring, 0)
		await get_tree().physics_frame
		if _php().hp() < hp0:
			break
	assert_lt(_php().hp(), hp0, "a bug on the ring hurts on touch")
	RunState.invincible = true


func test_merge_conflict_is_two_halves_that_fire_glyphs() -> void:
	_tune("source_merge_first", 0.2)
	_tune("source_merge_every", 0.8)
	await _boot(7, 6)
	var a := await _one("merge", Vector2(350, 100), Vector2(-250, -100))
	var left := a as SourceMerge
	var right := left.partner as SourceMerge
	assert_not_null(right, "it comes as a pair")
	assert_eq(left.side, -1)
	assert_eq(right.side, 1)
	assert_eq(right.partner, left)
	assert_true(right.kit_flip and not left.kit_flip, "the right half is the art flipped")
	assert_eq(CardFoes.look_of(left), "mergehalf")
	assert_almost_eq(_hp(left).max_hp(), Tuning.source_merge_hp * Tuning.card_hp_all * Tuning.card_stage_hp[6], 0.001)
	var seen := {}
	for i in 240:
		await get_tree().physics_frame
		for s in _shots():
			if s.has_meta(&"card_glyph"):
				seen[String(s.get_meta(&"card_glyph"))] = true
		if seen.size() >= 2:
			break
	assert_true(seen.has("{") and seen.has("}"), "each half fires its own bracket")
	assert_gte(left.shots, 1)
	assert_gte(right.shots, 1)
	assert_lt(right.global_position.distance_to(left.global_position), 4.0 * Tuning.source_merge_gap + 40.0, "the halves stay together")


func test_a_merge_half_returns_unless_both_die_within_two_seconds() -> void:
	_tune("source_merge_speed", 0.0)
	_tune("source_merge_every", 100.0)
	await _boot(7, 6)
	assert_eq(Tuning.source_merge_window, 2.0)
	var a := await _one("merge", Vector2(350, 200), Vector2(-250, -100))
	var left := a as SourceMerge
	var right := left.partner as SourceMerge
	for p in get_tree().get_nodes_in_group(&"pickup"):
		p.queue_free()
	await wait_physics_frames(2)
	var fell := left.global_position
	_kill(left)
	await wait_physics_frames(3)
	assert_false(right.lost.is_empty(), "the survivor starts the countdown")
	assert_eq(right.lost["at"], fell)
	assert_eq(String((right.source_marks() as Array)[0]["kind"]), "half", "the lost half is drawn where it fell")
	assert_eq(String((right.card_tells() as Array)[-1]["kind"]), "spot", "Anticipation marks it")
	await wait_seconds(1.5)
	assert_eq(right.returns, 0, "not before 2 s")
	await wait_seconds(0.8)
	assert_eq(right.returns, 1, "then the dead half returns")
	var back := right.partner as SourceMerge
	assert_true(is_instance_valid(back) and back != left)
	assert_eq(back.side, -1, "the same half")
	assert_lt(back.global_position.distance_to(fell), 2.0, "where it fell")
	assert_eq(_hp(back).hp_ratio, 1.0, "whole")
	assert_true(back.returned and back.card_no_bits, "a returned half drops nothing")
	assert_eq(back.partner, right)
	assert_true(right.lost.is_empty())
	# Kill both within the window: nothing returns.
	_kill(back)
	await wait_seconds(0.5)
	_kill(right)
	await wait_seconds(2.5)
	for e in _foes():
		assert_ne(String(e.get(&"heap_kind")), "merge", "both within 2 s: it is resolved")


func test_a_merge_half_never_returns_onto_the_player() -> void:
	_tune("source_merge_speed", 0.0)
	_tune("source_merge_every", 100.0)
	_tune("source_merge_window", 0.4)
	await _boot(7, 6)
	var a := await _one("merge", Vector2(350, 200), Vector2(-250, -100))
	var left := a as SourceMerge
	var right := left.partner as SourceMerge
	var fell := left.global_position
	_kill(left)
	await wait_physics_frames(2)
	game.player.global_position = fell   # the player stands where it fell
	await wait_seconds(0.7)
	assert_eq(right.returns, 1)
	var back := right.partner as Node2D
	assert_gt(back.global_position.distance_to(game.player.global_position), Tuning.source_revert_clear, "not on the player")
	assert_true(StageRoom.floor_rect().has_point(back.global_position))
	assert_true(SourceFoe.free_at(back, back.global_position), "nor in a wall")


func test_todo_is_a_1_hp_wireframe_that_compiles_into_a_brute() -> void:
	_tune("source_todo_compile", 1.5)
	_tune("source_todo_speed", 0.0)
	_tune("source_todo_range", 0.0)
	await _boot(7, 6)
	var t := await _one("todo", Vector2(0, 100), Vector2.ZERO)
	var todo := t as SourceTodo
	assert_eq(Tuning.source_todo_hp, 1.0)
	assert_eq(_hp(t).max_hp(), 1.0, "1 HP whatever the stage")
	assert_eq(todo.hunt, SourceTodo.Hunt.WIRE)
	assert_true(String(todo.card_look).begins_with("todo_wire"))
	assert_false(todo.compiled)
	await _mortal()
	var hp0 := _php().hp()
	game.player.global_position = todo.global_position + Vector2(10, 0)
	await _awake()
	var at0 := todo.global_position
	await wait_seconds(0.3)
	assert_eq(_php().hp(), hp0, "the wireframe hurts nobody")
	assert_eq(todo.global_position, at0, "it stands while it compiles")
	assert_eq(String((todo.source_marks() as Array)[0]["kind"]), "bar", "a compile bar under it")
	assert_between(todo.progress(), 0.1, 0.9)
	RunState.invincible = true
	game.player.global_position = _mid() + Vector2(0, 300)
	await wait_seconds(1.0)
	assert_true(todo.compiled, "it compiled")
	assert_eq(String(todo.card_look), "todo")
	assert_almost_eq(_hp(t).max_hp(), 1.0 * Tuning.source_todo_brute_hp * Tuning.card_hp_all * Tuning.card_stage_hp[6], 0.001, "x6 HP (times the stage's ramp)")
	assert_eq(Tuning.source_todo_brute_hp, 6.0)
	assert_eq(_hp(t).hp_ratio, 1.0)
	assert_true((todo.source_marks() as Array).is_empty(), "no bar once it is built")
	assert_ne(KitArt.sprite("todo_wire0", 0).img.get_data(), KitArt.sprite("todo_wire2", 0).img.get_data(), "the wireframe fills as it compiles")
	assert_lt(KitArt.sprite("todo_wire0", 0).count(), KitArt.sprite("todo_wire2", 0).count())


func test_a_wireframe_killed_in_time_never_compiles() -> void:
	await _boot(7, 6)
	var t := await _one("todo", Vector2(300, 100), Vector2.ZERO)
	assert_eq(Tuning.source_todo_compile, 4.0, "4 s to kill it")
	game.tally.clear()
	assert_true(_hp(t).take(DamageInfo.make(1.0, &"projectile", &"player", (t as Node2D).global_position)))
	assert_true(_hp(t).dead, "one hit")
	await wait_physics_frames(3)
	assert_eq(int(game.tally.get("todo_wire0", 0)), 1)


func test_the_compiled_todo_is_the_hunter_a_fast_chaser_that_lunges() -> void:
	_tune("source_todo_compile", 0.1)
	await _boot(7, 6)
	var t := await _one("todo", Vector2(430, 150), Vector2(-430, -150))
	var todo := t as SourceTodo
	await _awake()
	await wait_seconds(0.3)
	assert_true(todo.compiled)
	assert_gt(Tuning.source_todo_speed, Tuning.chaser_speed, "faster than a beetle")
	assert_gte(Tuning.source_todo_speed, Tuning.network_bot_speed, "as fast as the NETWORK's hunter")
	# Out of its lunge range it runs at the player.
	_tune("source_todo_range", 0.0)
	var d0 := todo.global_position.distance_to(game.player.global_position)
	await wait_seconds(1.0)
	var d1 := todo.global_position.distance_to(game.player.global_position)
	assert_lt(d1, d0 - 200.0, "it comes for the player, fast")
	# In range and in sight: a LANE, then the lunge.
	_tune("source_todo_range", 7.0 * Tuning.TILE)
	var lane_seen := false
	for i in 240:
		await get_tree().physics_frame
		for mk: Dictionary in todo.heap_marks():
			lane_seen = lane_seen or String(mk["kind"]) == "lane"
		if todo.lunges >= 1:
			break
	assert_true(lane_seen, "a LANE first")
	assert_gte(todo.lunges, 1, "then it lunges")
	await _mortal()
	var hp0 := _php().hp()
	for i in 600:
		await get_tree().physics_frame
		if _php().hp() < hp0:
			break
	assert_lt(_php().hp(), hp0, "it catches a player who stands still")
	RunState.invincible = true


func test_deprecated_is_an_old_kind_in_grey_that_bursts_into_six_warnings() -> void:
	await _boot(7, 6)
	await _clear()
	game.player.global_position = _mid() + Vector2(0, 300)
	var looks := {}
	for i in 3:
		var at := StageRoom.tile_center(6 + i, 6)
		var d := CardFoes.spawn("deprecated", at, 6)
		await wait_physics_frames(2)
		assert_true(d.has_meta(SourceFoes.DEP_META))
		var kind := SourceFoes.dep_kind(at)
		assert_eq(CardFoes.look_of(d), "dep_" + kind, "by its tile: no draw")
		looks[kind] = d
	assert_eq(looks.size(), 3, "a beetle, a spy and a bomb")
	var beetle: Node = looks["beetle"]
	assert_true(beetle is EnemyWalker)
	assert_almost_eq(_hp(beetle).max_hp(), Tuning.chaser_hp * Tuning.card_s6_hp * Tuning.card_hp_all * Tuning.card_stage_hp[6] * Tuning.card_beetle_hp, 0.001, "its old self with the stage's HP")
	assert_eq((beetle.get_node(^"Kit") as KitActor).look, "dep_beetle", "it wears the struck-through look")
	_kill(looks["spy"])
	_kill(looks["bomb"])
	await wait_physics_frames(3)
	for s in _shots():
		s.queue_free()
	await wait_seconds(1.0)   # the bomb's own blast is over
	for s in _shots():
		s.queue_free()
	await wait_physics_frames(2)
	game.tally.clear()
	var at_b := (beetle as Node2D).global_position
	_kill(beetle)
	await wait_physics_frames(2)
	var tris: Array[Node] = []
	for s in _shots():
		if s.has_meta(&"card_warn"):
			tris.append(s)
	assert_eq(tris.size(), 6, "6 warning triangles")
	assert_eq(Tuning.source_dep_triangles, 6)
	var dirs: Array[float] = []
	for s in tris:
		var v: Vector2 = s.get(&"velocity")
		assert_almost_eq(v.length(), Tuning.source_dep_speed * 1.3, 0.5)
		assert_lt((s as Node2D).global_position.distance_to(at_b), 60.0, "from where it died")
		dirs.append(v.angle())
	dirs.sort()
	for i in range(1, dirs.size()):
		assert_almost_eq(dirs[i] - dirs[i - 1], TAU / 6.0, 0.01, "evenly round it")
	assert_eq(int(game.tally.get("dep_beetle", 0)), 1, "tallied by its look")
	# The art: grey, struck through; the old kind's size plus the strike.
	var old := KitArt.sprite("beetle", 0)
	var dep := KitArt.sprite("dep_beetle", 0)
	assert_eq(dep.w, old.w + 4)
	assert_eq(dep.at(1, old.h / 2), KitArt.c("bone", 4), "the strike runs through it")
	var orange := {}
	for c: Color in KitArt.ramp("orange"):
		orange[c.to_rgba32()] = true
	for y in dep.h:
		for x in dep.w:
			assert_false(orange.has(dep.at(x, y).to_rgba32()), "no colour left")
	assert_eq(KitArt.frames("warntri"), 2)
	for s in _shots():
		s.queue_free()
	await wait_physics_frames(2)


func test_no_source_body_is_red_or_gold_and_the_art_is_drawn() -> void:
	var red := {}
	var gold := {}
	for c: Color in KitArt.ramp("red"):
		red[c.to_rgba32()] = true
	for c: Color in KitArt.ramp("gold"):
		gold[c.to_rgba32()] = true
	for look: String in ["loopcore", "loopbug", "mergehalf", "todo", "nullhole", "dep_beetle", "dep_spy", "dep_bomb", "todo_wire0", "todo_wire2"]:
		assert_gt(KitArt.frames(look), 0, look)
		for f in mini(2, KitArt.frames(look)):
			var b := KitArt.sprite(look, f)
			assert_not_null(b)
			assert_gt(b.count(), 20, "%s is drawn" % look)
			var reds := 0
			var golds := 0
			for y in b.h:
				for x in b.w:
					if gold.has(b.at(x, y).to_rgba32()):
						golds += 1
					if red.has(b.at(x, y).to_rgba32()):
						reds += 1
			assert_eq(golds, 0, "%s frame %d has no gold" % [look, f])
			assert_eq(reds, 0, "%s frame %d has no red" % [look, f])
	for look: String in ["loopcore", "loopbug", "mergehalf", "todo"]:
		assert_eq(KitArt.frames(look), 3, "%s: two moves and the tell" % look)
		assert_ne(KitArt.sprite(look, 2).img.get_data(), KitArt.sprite(look, 0).img.get_data(), "%s has a tell frame" % look)
	assert_ne(KitArt.sprite("nullhole", 0).img.get_data(), KitArt.sprite("nullhole", 1).img.get_data(), "the hole's ring turns")
	var room := KitHeap.room(27, 18, ["n", "e"], [[5, 5, 3, 2]], 3, "source")
	assert_eq(Vector2i(room.w, room.h), Vector2i(27 * 16, 18 * 16))
	var dark := {}
	for c: Color in KitArt.ramp("source"):
		dark[c.to_rgba32()] = true
	var n := 0
	for y in range(40, 260, 7):
		for x in range(24, 400, 5):
			if dark.has(room.at(x, y).to_rgba32()):
				n += 1
	assert_gt(n, 800, "a neutral dark floor")
	var words := 0
	var diffs := 0
	for l in KitSource.lines(27, 18, 3):
		words += (l["words"] as Array).size()
		diffs += 1 if int(l["diff"]) != 0 else 0
	assert_gt(words, 40, "code lines on it")
	assert_gt(diffs, 0, "and diff rows")
	assert_eq(room.at(16 + 14, 2 * 16 + 6), KitArt.c("source", 3), "indent guides")
	assert_eq(room.at(40, 16), KitArt.WHITE, "the tab bar's top edge on the north face")
	assert_ne(room.img.get_data(), KitHeap.room(27, 18, ["n", "e"], [[5, 5, 3, 2]], 3, "network").img.get_data())
	assert_ne(room.img.get_data(), KitHeap.room(27, 18, ["n", "e"], [[5, 5, 3, 2]], 4, "source").img.get_data(), "another salt, other code")
	assert_eq(KitHeap.dress(room, 27, 18, ["n", "e"], [[5, 5, 3, 2]], StageGen.cluster("tl"), 3, "normal", true, "source", 2), [] as Array[int])
	assert_gt(KitSource.revert_mark(9, 9).count(), 12)
	assert_ne(KitRaster.event_mark("revert", 9, 9).img.get_data(), KitRaster.event_mark("lag", 9, 9).img.get_data())
	assert_ne(KitRaster.event_plate("revert").img.get_data(), KitRaster.event_plate("lag").img.get_data())
	var trainer: GDScript = load("res://card/modules/mod_trainer.gd")
	assert_eq(trainer.attack_of("mergehalf"), "shot", "the Trainer knows the new kinds' attacks")
	assert_eq(trainer.attack_of("todo"), "lunge")
	assert_eq(trainer.attack_of("dep_spy"), "shot")
	assert_eq(trainer.attack_of("dep_bomb"), "blast")
	assert_eq(trainer.attack_of("loopcore"), "melee")


func test_source_kinds_are_tallied_and_targetable_as_every_kind() -> void:
	await _boot(7, 6)
	var c := await _one("loop", Vector2(0, 330), Vector2(0, -150))
	await wait_physics_frames(4)
	assert_true(EnemyCommon.targetable(c))
	assert_true(EnemyCommon.targetable((c as SourceLoop).bugs[0]))
	assert_false((c.call(&"card_tells") as Array).is_empty(), "Anticipation's radar reads the ring")
	game.tally.clear()
	_kill(c)
	await wait_physics_frames(3)
	var m := await _one("merge", Vector2(0, 330), Vector2(0, -150))
	assert_true(EnemyCommon.targetable(m))
	var mate: Node = m.get(&"partner")
	_kill(m)
	_kill(mate)
	await wait_physics_frames(3)
	assert_eq(int(game.tally.get("mergehalf", 0)), 2, "kills are tallied by look (the run log)")
	assert_eq(int(game.tally.get("loopcore", 0)), 1)


# --- the caret --------------------------------------------------------------------------------------

func test_the_caret_blinks_on_a_code_line_and_is_steady_under_reduce_flashing() -> void:
	await _boot(7, 6)
	var at := game.source_marks.caret_at()
	assert_ne(at, Vector2.INF, "a caret in every room of THE SOURCE")
	assert_true(StageRoom.floor_rect().has_point(at), "on the floor")
	assert_eq(at, Vector2(KitSource.caret_spot(StageRoom.cols, StageRoom.rows, game.room().salt)) * 3.0, "after a code line, by the room's salt")
	var lit := {}
	for i in 40:
		lit[SourceMarks.caret_lit()] = true
		await wait_seconds(0.05)
	assert_eq(lit.size(), 2, "it blinks")
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	for i in 20:
		assert_true(SourceMarks.caret_lit(), "steady under reduce_flashing")
		await wait_seconds(0.05)
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	game.free()
	game = null
	await wait_physics_frames(2)
	RunState.reset(1)
	await _boot(7, 5)
	assert_eq(game.source_marks.caret_at(), Vector2.INF, "no caret in THE NETWORK")


# --- REVERT ----------------------------------------------------------------------------------------

func _revert() -> RevertEvent:
	var r := RevertEvent.new()
	r.game = game
	game.world.add_child(r)
	r.left = 1000.0
	return r


## `e` walks east `frames` physics frames, `step` px each, from where it is. Returns its spots.
func _walk(e: Node2D, frames: int, step := 2.0) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i in frames:
		e.global_position += Vector2(step, 0)
		out.append(e.global_position)
		await get_tree().physics_frame   # exactly one tick (GUT's wait_physics_frames(1) is two)
	return out


func test_revert_snaps_every_enemy_to_where_it_stood_three_seconds_ago() -> void:
	_tune("network_firewall_speed", 0.0)
	await _boot(7, 6)
	await _clear()
	game.player.global_position = _mid() + Vector2(0, 320)
	var e := CardFoes.spawn("firewall", _mid() + Vector2(-400, -150), 6) as Node2D
	await wait_physics_frames(2)
	var ev := _revert()
	assert_eq(RevertEvent.keep(), 180, "3 s of physics frames")
	assert_eq(Tuning.source_revert_back, 3.0)
	var spots := await _walk(e, 240)
	var h := _hp(e)
	h.take(DamageInfo.make(3.0, &"explosion", &"player", e.global_position))
	var hp0 := h.hp()
	var p0 := game.player.global_position
	var was := e.global_position
	assert_eq(ev.snap(), 1)
	assert_lt(e.global_position.distance_to(spots[spots.size() - 180]), 5.0, "where it stood 3 s ago")
	assert_gt(e.global_position.distance_to(was), 300.0, "a real jump")
	assert_eq(h.hp(), hp0, "its HP does not change (it keeps the damage taken)")
	assert_eq(game.player.global_position, p0, "the player does not move")
	assert_eq(ev.reverts, 1)
	assert_eq(ev.moved, 1)
	# An enemy younger than 3 s goes back to where it came in.
	var young := CardFoes.spawn("firewall", _mid() + Vector2(-300, 100), 6) as Node2D
	await wait_physics_frames(2)
	var born := young.global_position
	await _walk(young, 40)
	ev.snap()
	assert_lt(young.global_position.distance_to(born), 6.0, "its oldest spot")
	ev.queue_free()
	await wait_physics_frames(2)


func test_revert_never_lands_an_enemy_in_a_wall_a_prop_or_the_player() -> void:
	_tune("network_firewall_speed", 0.0)
	await _boot(7, 6)
	await _clear()
	var fr := StageRoom.floor_rect()
	game.player.global_position = _mid() + Vector2(0, 250)
	var e := CardFoes.spawn("firewall", _mid() + Vector2(300, -100), 6) as Node2D
	await wait_physics_frames(3)
	var ev := _revert()
	var here := e.global_position
	var in_wall := Vector2(fr.position.x - 20.0, _mid().y)
	var on_player := game.player.global_position + Vector2(20, 0)
	var free_spot := _mid() + Vector2(-300, -100)
	assert_false(SourceFoe.free_at(e, in_wall), "that spot is in the west wall")
	assert_true(SourceFoe.free_at(e, free_spot))
	# The oldest spot is in a wall, the next on the player, the third is free: it lands on the third.
	e.set_meta(RevertEvent.TRAIL, PackedVector2Array([in_wall, on_player, free_spot, here]))
	assert_eq(ev.target(e), free_spot)
	ev.snap()
	assert_eq(e.global_position, free_spot, "the first free spot after the one of 3 s ago")
	assert_gt(e.global_position.distance_to(game.player.global_position), Tuning.source_revert_clear)
	# No free spot at all: it stays where it is.
	here = e.global_position
	e.set_meta(RevertEvent.TRAIL, PackedVector2Array([in_wall, on_player, here]))
	assert_eq(ev.snap(), 0, "nobody moved")
	assert_eq(e.global_position, here)
	# A prop blocks as a wall does.
	var r := game.room()
	var blocked := Vector2.INF
	for w in r.wall_rects():
		if fr.grow(-60.0).encloses(w):
			blocked = w.get_center()
			break
	if blocked != Vector2.INF:
		assert_false(SourceFoe.free_at(e, blocked), "a block or a prop is no landing spot")
		e.set_meta(RevertEvent.TRAIL, PackedVector2Array([blocked, here]))
		ev.snap()
		assert_eq(e.global_position, here)
	# The player walked onto the landing spot during the bars: it is picked again at the snap.
	e.set_meta(RevertEvent.TRAIL, PackedVector2Array([free_spot + Vector2(0, 150), free_spot, here]))
	game.player.global_position = free_spot + Vector2(0, 150)
	ev.snap()
	assert_eq(e.global_position, free_spot)
	ev.queue_free()
	await wait_physics_frames(2)


func test_revert_leaves_a_loops_bugs_on_their_ring_and_runs_its_cycle() -> void:
	_tune("source_loop_speed", 0.0)
	_tune("source_revert_first", 0.3)
	_tune("source_revert_bar", 0.4)
	_tune("source_revert_every", 0.5)
	await _boot(7, 6)
	var c := await _one("loop", Vector2(0, 330), Vector2(-200, -120))
	var core := c as SourceLoop
	await wait_physics_frames(4)
	var ev := RevertEvent.new()
	ev.game = game
	game.world.add_child(ev)
	assert_eq(ev.state, RevertEvent.Rev.CALM)
	assert_eq(ev.bar_u(), 0.0)
	var counts: Array[int] = []
	ev.reverted.connect(func(n: int) -> void: counts.append(n))
	var bar_seen := false
	var plan_seen := false
	for i in 200:
		await get_tree().physics_frame
		if ev.state == RevertEvent.Rev.BAR:
			bar_seen = true
			plan_seen = plan_seen or not ev.plan.is_empty()
			assert_between(ev.bar_u(), 0.0, 1.0)
		if ev.reverts >= 2:
			break
	assert_true(bar_seen, "the WALL BARs fill first")
	assert_true(plan_seen, "the landing spots are shown while they fill")
	assert_eq(ev.reverts, 2, "a fixed cycle")
	assert_eq(counts.size(), 2)
	assert_eq(ev.bodies().size(), 1, "the core only: the bugs follow their ring")
	for b: Variant in core.bugs:
		assert_almost_eq((b as Node2D).global_position.distance_to(core.global_position), Tuning.source_loop_ring, 8.0)
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	await wait_process_frames(3)   # it draws under reduce_flashing too
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	ev.queue_free()
	await wait_physics_frames(2)
	assert_false(c.has_meta(RevertEvent.TRAIL), "the event takes its trails with it")


func test_a_revert_room_starts_the_event_and_the_clear_ends_it() -> void:
	await _boot(7, 6)
	assert_null(game.stage_event, "the start room has none")
	var evs := game.stage.event_rooms()
	assert_eq(evs.size(), 2)
	var r := game.stage.rooms[evs[0]]
	game.enter_room(r.index, String(r.doors.keys()[0]))
	await wait_physics_frames(3)
	assert_true(game.stage_event is RevertEvent, "the fight room reverts")
	assert_null(game.gravity_bug)
	assert_true(game.revert_said, "Blob speaks of the first one")
	var ev := game.stage_event as RevertEvent
	assert_almost_eq(ev.left, Tuning.source_revert_first, 0.2)
	await _clear()
	await wait_seconds(Tuning.source_null_close + 0.4)   # a NULL closes on its own
	await wait_physics_frames(3)
	assert_true(r.cleared)
	assert_null(game.stage_event, "it ends with the fight")
	assert_false(is_instance_valid(ev) and not ev.is_queued_for_deletion())
	game.enter_room(r.index, String(r.doors.keys()[0]))
	await wait_physics_frames(2)
	assert_null(game.stage_event, "a cleared room is calm")


func test_revert_is_marked_on_the_minimap_and_the_door_plate() -> void:
	await _boot(7, 6)
	var evs := game.stage.event_rooms()
	var r := game.stage.rooms[evs[0]]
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
	assert_eq(String(game.room_view.sign_of(out_side)["event"]), "revert", "the door plate says it")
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
	var plain := KitProps.minimap(5, 4, cells, kinds, game.stage.links, before.index, [], 6, seen)
	var marked := KitProps.minimap(5, 4, cells, kinds, game.stage.links, before.index, [], 6, seen, [], false, false, [], {r.index: "revert"})
	var lagged := KitProps.minimap(5, 4, cells, kinds, game.stage.links, before.index, [], 6, seen, [], false, false, [], {r.index: "lag"})
	assert_eq(Vector2i(plain.w, plain.h), KitProps.minimap_size(5, 4), "15 rooms on the same map")
	assert_ne(marked.img.get_data(), plain.img.get_data(), "the minimap cell wears the mark")
	assert_ne(marked.img.get_data(), lagged.img.get_data(), "its own mark, not LAG's")
	var at := KitProps.minimap_cell(r.cell)
	var red := KitArt.c("red", 3)
	var found := false
	for y in range(at.y, at.y + KitProps.MAP_CH):
		for x in range(at.x, at.x + KitProps.MAP_CW):
			if marked.at(x, y) == red:
				found = true
	assert_true(found, "in the tell's red")
