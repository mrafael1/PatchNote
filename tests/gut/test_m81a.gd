extends GutTest
## M81a (v15 stages_design.md 2 and 4.1-4.3, owner 2026-12-04): stage 3 is THE KERNEL. After stage
## 2 the run goes to a 13-room stage on a 5 x 4 map in the kernel's look (monolith walls); its four
## new enemies (rootkit, stack, jammer, well) and the hacked mimic do what the design says; two
## fight rooms a stage are GRAVITY BUG rooms; the jammer takes a module offline (M79a's mechanism)
## and gives it back with its state; stages 1 and 2 are untouched.
## Every test here fails on 89d283a (no KernelPlan, KernelFoes, GravityBug, Mover.drift; stage 3
## was a 9-room copy of stage 1).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m81_check/runs.jsonl"
## StageGen.generate(seed) for stage 1 on 66d74c1 (test_m79a's pin): "seed:md5:rng state after".
## M100: stage 1 as of M97 (M85, M88, M89.2 and M97 changed its rooms on purpose; the draws kept).
## M103: fuller BOARD fight rooms (card_s1_enemies): more spawn draws, re-pinned on purpose.
const STAGE1 := "1:cb0e88fbee75a9b7dd3176c0a177ff47:-426336759102952331,2:4822ef19bae6082d359459460047bd4a:8672452129083375606,3:6f60b5169ee72f6a71290fed14b8ff22:1091002521900510023,7:66cfce5b4f7156808dd345f6495f6603:-9200333971620620806,11:1c33cca751648581777b9909b3dbcad3:4374193225973176866,42:5ba5f6127a6158731e0915e5a0f8cb2b:5856916313833547794"
## StageGen.generate(seed, -1, 2) for stage 2 on 89d283a, the same way.
## M100: stage 2 as of M97 (its rooms changed on purpose since M81a; the draws kept).
## M103: fuller HEAP fight rooms (card_s2_enemies 1.45): re-pinned on purpose.
const STAGE2 := "1:82e1ebbfd8c352329a764ba39933cb5f:-7282568227041374368,2:c28f988f4032d628d2155fe761b001b6:-5006651384874417881,3:0c21fa9358cfc822994345eadadbce2f:-8178908036573781564,7:73e9de9c3b37e905f8d0ac2b730c8e9f:321100693093673300,11:128d9b22027a1debf107b85174d48af7:-1438722866007948042,42:b2ecbd167c4bd66a1004be8bd3403c3c:-4908041324367808263"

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


func _boot(seed_n := 7, stage_n := 1) -> void:   # M85: stage 1, the old first stage
	CardGame.next_seed = seed_n
	CardGame.next_stage_no = stage_n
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


func _clear() -> void:
	for round_n in 3:
		for e in _foes():
			var h := Component.find(e, Health) as Health
			if h != null and not h.dead:
				h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))
		await wait_physics_frames(3)


func _kill(e: Node) -> void:
	var h := Component.find(e, Health) as Health
	h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))


## One kernel enemy near the room's middle, the player `off` away; the room has nothing else.
func _one(id: String, off := Vector2(300, 0), params := {}) -> Node:
	await _clear()
	var mid := StageRoom.floor_rect().get_center()
	game.player.global_position = mid + off
	var e := KernelFoes.spawn(id, mid, params)
	await wait_physics_frames(2)
	assert_not_null(e, "spawned %s" % id)
	return e


func _shot_hit(e: Node, amount := 0.01) -> bool:
	var h := Component.find(e, Health) as Health
	return h.take(DamageInfo.make(amount, &"projectile", &"player", (e as Node2D).global_position + Vector2(0, -30)))


# --- the stage -------------------------------------------------------------------------------------

func test_stages_1_and_2_are_untouched() -> void:
	var one := []
	var two := []
	for s in [1, 2, 3, 7, 11, 42]:
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		var st := StageGen.generate(rng)
		one.append("%d:%s:%d" % [s, st.text().md5_text(), rng.state])
		var rng2 := RandomNumberGenerator.new()
		rng2.seed = s
		var st2 := StageGen.generate(rng2, -1, 2)
		two.append("%d:%s:%d" % [s, st2.text().md5_text(), rng2.state])
		assert_true(st.gravity_rooms().is_empty() and st2.gravity_rooms().is_empty(), "no gravity before stage 3")
	assert_eq(",".join(one), STAGE1, "stage 1's layouts, spawns and draws")
	assert_eq(",".join(two), STAGE2, "stage 2's layouts, spawns and draws are those of M103")


func test_stage_3_is_the_kernel_with_13_rooms() -> void:
	await _boot(7)
	game.next_stage()
	await wait_physics_frames(2)
	game.next_stage()
	await wait_physics_frames(3)
	assert_eq(game.stage_no, 3)
	assert_eq(game.stage.stage_no, 3)
	assert_eq(game.stage.rooms.size(), Tuning.card_stage_rooms[2])
	assert_eq(game.stage.rooms.size(), 13)
	assert_eq(game.stage.biome, "kernel")
	assert_eq(game.room_view.biome, "kernel", "baked in the kernel's look: monolith walls")
	assert_eq(game.stage.grid, Vector2i(5, 4))
	assert_true(game.stage.connected() and game.stage.solvable())
	var kinds := {}
	for r in game.stage.rooms:
		kinds[r.kind] = true
		for s: Array in r.spawns:
			kinds[String(s[0])] = true
	for k: String in KernelPlan.KINDS:
		assert_true(kinds.has(k), "stage 3 debuts %s" % k)
	assert_true(kinds.has(StageRoom.BOSS) and kinds.has(StageRoom.ELITE))
	# The minimap is drawn for 5 x 4 and fits in the view's top-right, clear of the boss bar's row.
	await wait_process_frames(2)
	var sz := KitProps.minimap_size(5, 4)
	var at := game.hud.map_origin()
	assert_eq(game.hud.stage.grid, Vector2i(5, 4))
	assert_gt(at.x, 0)
	assert_lt(at.x + sz.x, game.hud.view_w, "inside the view")
	assert_lt(at.y + sz.y, StageRoom.art_size().y / 3, "in the top third of the room")


func test_stage_flag_starts_in_stage_3() -> void:
	await _boot(3, 3)
	assert_eq(game.stage.stage_no, 3)
	assert_eq(game.stage.rooms.size(), 13)


func test_stage_3_fight_rooms_are_fuller_and_mixed() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var st := StageGen.generate(rng, -1, 3)
	var debut := 0
	var counted := 0
	for r in st.rooms:
		if r.kind != StageRoom.NORMAL or r.spawns.is_empty():
			continue
		var ids: Array = r.spawns.map(func(s: Array) -> String: return String(s[0]))
		var kinds := {}
		for id: String in ids:
			kinds[id] = true
		assert_lte(kinds.size(), 4, "at most 4 kinds a room")
		var floor_n := 0
		for k: String in KernelPlan.FLOOR_KINDS:
			floor_n += ids.count(k)
		assert_lte(floor_n, 1, "at most one floor-pattern enemy")
		if ids.size() == 3 and ids.count("beetle") == 2 and KernelPlan.KINDS.has(String(ids[0])):
			debut += 1
		counted += 1
	assert_eq(debut, KernelPlan.KINDS.size(), "each new kind debuts alone with two beetles")
	assert_gt(counted, 6)


# --- GRAVITY BUG rooms -----------------------------------------------------------------------------

func test_gravity_bug_is_in_exactly_two_rooms_per_seed() -> void:
	var seen := {}
	for s in [1, 2, 3, 7, 11, 42]:
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		var st := StageGen.generate(rng, -1, 3)
		var g := st.gravity_rooms()
		assert_eq(g.size(), Tuning.card_s3_gravity_rooms, "seed %d: two gravity rooms" % s)
		var first: StageRoom = KernelPlan.fights(st)[0]
		for i in g:
			assert_eq(st.rooms[i].kind, StageRoom.NORMAL, "a fight room (never the start, elite, restore or boss)")
			assert_ne(i, first.index, "never the first fight room")
		var rng2 := RandomNumberGenerator.new()
		rng2.seed = s
		assert_eq(StageGen.generate(rng2, -1, 3).gravity_rooms(), g, "the same seed, the same rooms")
		seen[str(g)] = true
	assert_gt(seen.size(), 1, "seeds differ")


func _enter_gravity_room() -> StageRoom:
	var r: StageRoom = game.stage.rooms[game.stage.gravity_rooms()[0]]
	game.enter_room(r.index, String(r.doors.keys()[0]))
	await wait_physics_frames(2)
	return r


func test_a_gravity_room_flips_the_walls_in_order_and_ends() -> void:
	_tune("kernel_grav_lead", 0.1)
	_tune("kernel_grav_bar", 0.2)
	_tune("kernel_grav_pull_s", 0.3)
	_tune("kernel_grav_every", 0.6)
	await _boot(7, 3)
	var r := await _enter_gravity_room()
	var bug := game.gravity_bug
	assert_not_null(bug, "a gravity room's fight starts the event")
	assert_eq(bug.state, GravityBug.Grav.CALM)
	await wait_seconds(0.2)
	assert_eq(bug.state, GravityBug.Grav.BAR, "a WALL BAR fills first")
	assert_eq(bug.wall(), "n", "on the north wall")
	var walls: Array[String] = []
	var states := {}
	for i in 140:
		await wait_physics_frames(1)
		if bug.state == GravityBug.Grav.PULL and (walls.is_empty() or walls[-1] != bug.wall()):
			walls.append(bug.wall())
		states[bug.state] = true
	assert_eq(walls, ["n", "e", "s"] as Array[String], "N, E, S: three flips at most")
	assert_eq(bug.flips, Tuning.kernel_grav_flips)
	assert_eq(bug.state, GravityBug.Grav.DONE)
	assert_true(game.gravity_said, "Blob speaks on the first flip")
	await _clear()
	await wait_physics_frames(3)
	assert_true(r.cleared)
	assert_null(game.gravity_bug, "the event ends with the fight")


func test_gravity_pushes_the_player_and_bits_only() -> void:
	_tune("kernel_grav_lead", 0.05)
	_tune("kernel_grav_bar", 0.05)
	_tune("kernel_grav_pull_s", 5.0)
	await _boot(7, 3)
	await _enter_gravity_room()
	var bug := game.gravity_bug
	await _clear()
	# Keep the room's fight on: one beetle far off, one well (a floater).
	var mid := StageRoom.floor_rect().get_center()
	game.room().cleared = false
	game.gravity_bug = null
	bug = game.start_gravity(3)
	var beetle := CardFoes.spawn("beetle", mid + Vector2(-200, 100), 3)
	var well := KernelFoes.spawn("gwell", mid + Vector2(200, 100))
	game.player.global_position = mid
	await wait_seconds(0.25)
	assert_true(bug.pulling())
	var up := Vector2.UP
	var pm := Component.find(game.player, Mover) as Mover
	assert_almost_eq(pm.drift_used, up * pm.speed * Tuning.kernel_grav_player, Vector2(0.5, 0.5), "the player drifts at 40% of its speed")
	var bm := Component.find(beetle, Mover) as Mover
	assert_eq(bm.drift_used, Vector2.ZERO, "M120: walkers are not pulled (gravity moves the player only)")
	var wm := Component.find(well, Mover) as Mover
	assert_eq(wm.drift_used, Vector2.ZERO, "a floater is not pulled")
	# Walking against the pull keeps 60% of the speed.
	game.player.global_position = mid
	var input: PlayerInput = load("res://tests/gut/fixtures.gd").ScriptedInput.new()
	game.player.set_input(input)
	input.move = Vector2.DOWN
	await wait_physics_frames(30)
	var v := (game.player as CharacterBody2D).velocity
	assert_almost_eq(v.y, pm.speed * (1.0 - Tuning.kernel_grav_player), 6.0, "against it: 60%")
	input.move = Vector2.ZERO
	# An enemy bullet curves toward the wall; a bit slides.
	var shot := CardFoes.shoot(mid + Vector2(0, 150), Vector2.RIGHT, 200.0)
	game._drop(&"gem", mid + Vector2(100, 150))
	await wait_physics_frames(10)
	var sv: Vector2 = shot.get(&"velocity")
	assert_eq(sv, Vector2.RIGHT * 200.0, "M120: the shot flies straight (gravity moves the player only)")
	var moved := false
	for p in get_tree().get_nodes_in_group(&"pickup"):
		if (p as Node2D).global_position.y < mid.y + 150 - 10.0:
			moved = true
	assert_true(moved, "bits slide toward the wall")
	assert_eq(RunState.rules.gravity_enabled, false, "the old platformer gravity stays off")


func test_gravity_keeps_the_player_factor() -> void:
	_tune("kernel_grav_lead", 0.05)
	_tune("kernel_grav_bar", 0.05)
	_tune("kernel_grav_pull_s", 5.0)
	await _boot(7, 3)
	await _enter_gravity_room()
	assert_true(game.card.slot_in("slow_motion", 0))
	var slow := game.card.module("slow_motion")
	slow.set(&"held", true)
	await wait_seconds(0.3)
	assert_true(bool(slow.get(&"active")), "slow motion runs")
	var rate := RunState.player_rate()
	assert_gt(rate, 1.0, "the player factor is on")
	var pm := Component.find(game.player, Mover) as Mover
	assert_eq(pm.time_mult, rate, "the player's own time")
	assert_true(game.gravity_bug.pulling())
	assert_almost_eq(pm.drift_used.length(), pm.speed * Tuning.kernel_grav_player, 0.5, "the same push, on the player's own time")
	assert_eq(RunState.player_rate(), rate, "gravity leaves the factor alone")
	slow.set(&"held", false)


func test_gravity_marks_its_rooms_before_entry() -> void:
	await _boot(7, 3)
	var g := game.stage.gravity_rooms()
	# A door plate (Anticipation's) into a gravity room carries the mark.
	var into: StageRoom = null
	var side := ""
	for r in game.stage.rooms:
		for s: String in r.doors:
			if int(r.doors[s]) == g[0] and r.kind != StageRoom.BOSS:
				into = r
				side = s
	assert_not_null(into)
	game.enter_room(into.index, "")
	game.room_view.signs = game.stage
	await wait_physics_frames(2)
	assert_true(bool(game.room_view.sign_of(side)["gravity"]), "the door plate shows the down-arrow")
	game.stage.rooms[g[0]].cleared = true
	assert_false(bool(game.room_view.sign_of(side)["gravity"]), "not once its fight is over")
	var mark := KitKernel.grav_mark(9, 9)
	assert_eq(mark.at(4, 0), KitArt.c("red", 3), "a red arrow")
	assert_ne(KitProps.minimap(5, 4, [Vector2i(0, 0)], ["normal"], [], -1, [], 3, [0], [], false, false, [0]).at(9, 5),
		KitProps.minimap(5, 4, [Vector2i(0, 0)], ["normal"], [], -1, [], 3, [0]).at(9, 5), "the minimap cell shows it")


# --- the enemies -----------------------------------------------------------------------------------

func test_rootkit_digs_cracks_a_cross_erupts_and_surfaces() -> void:
	await _boot(7, 3)
	var rk := await _one("rootkit", Vector2(60, 0))
	assert_eq(rk.collision_layer, 0, "hidden: nothing to hit")
	assert_false(_shot_hit(rk, 1.0), "hidden: a shot does nothing")
	assert_eq(String(rk.get(&"card_look")), "rootkit_bump")
	RunState.invincible = false
	var cross_x := bool(rk.get(&"cross_x"))
	for i in 240:
		await wait_physics_frames(1)
		if int(rk.get(&"dig")) == 1:
			break
	assert_eq(int(rk.get(&"dig")), 1, "it stops and the floor cracks")
	var marks: Array = rk.call(&"heap_marks")
	assert_eq(marks.size(), 4, "four red LANEs")
	game.player.global_position = (marks[0]["to"] as Vector2).lerp(rk.global_position, 0.4)
	for i in 60:
		await wait_physics_frames(1)
		if int(rk.get(&"eruptions")) > 0:
			break
	await wait_physics_frames(3)
	assert_eq(int(rk.get(&"eruptions")), 1, "the cross erupts")
	assert_eq(int(rk.get(&"hits")), 1, "standing on a line hurts")
	assert_eq(rk.collision_layer, 4, "surfaced: it can be hit")
	assert_eq(String(rk.get(&"card_look")), "rootkit")
	RunState.invincible = true
	assert_true(_shot_hit(rk, 1.0), "surfaced: a shot lands")
	for i in 150:
		await wait_physics_frames(1)
		if int(rk.get(&"dig")) == 0:
			break
	assert_eq(int(rk.get(&"dig")), 0, "it dives again")
	assert_ne(bool(rk.get(&"cross_x")), cross_x, "the next cross is the other shape")


func test_stack_grows_with_hits_and_topples_on_its_friends() -> void:
	await _boot(7, 3)
	var st := await _one("stack", Vector2(300, 0))
	st.set(&"speed_lock", true)
	assert_eq(int(st.call(&"blocks")), 1)
	for i in 4:
		_shot_hit(st)
	assert_eq(int(st.get(&"pushes")), 4)
	assert_eq(int(st.call(&"blocks")), 3, "each bullet pushes a block")
	await wait_physics_frames(2)
	assert_eq(String(st.get(&"card_look")), "stack3")
	var friend := CardFoes.spawn("beetle", st.global_position + Vector2(150, 0), 3)
	game.player.global_position = st.global_position + Vector2(300, 0)
	await wait_physics_frames(2)
	var fh := Component.find(friend, Health) as Health
	fh.base_max_hp = 50.0
	fh.hp_ratio = 1.0
	for i in 4:
		_shot_hit(st)
	await wait_physics_frames(2)
	assert_eq(int(st.get(&"fall")), 1, "at the last push it leans")
	assert_eq((st.call(&"heap_marks") as Array).size(), 1, "a red LANE along the fall line")
	friend.global_position = (st.global_position as Vector2) + ((game.player.global_position - st.global_position) as Vector2).normalized() * 150.0
	for i in 90:
		await wait_physics_frames(1)
		if int(st.get(&"topples")) > 0:
			break
	assert_eq(int(st.get(&"topples")), 1, "it topples")
	assert_gte(int(st.get(&"crushed")), 1, "the fallen blocks hurt the enemy on the line")
	for i in 120:
		await wait_physics_frames(1)
		if int(st.get(&"fall")) == 0:
			break
	assert_eq(int(st.get(&"pushes")), 0, "and it resets")


func test_jammer_takes_the_lowest_module_offline_while_its_beam_holds() -> void:
	await _boot(7, 3)
	assert_true(game.card.slot_in("lucky_7", 0, 1))
	assert_true(game.card.slot_in("gold", 2))
	var jam := await _one("jammer", Vector2(150, 0))
	jam.set(&"_left", 0.0)
	var m := game.card.at(2)
	for i in 30:
		await wait_physics_frames(1)
		if int(jam.get(&"jam")) == 1:
			break
	assert_eq(int(jam.get(&"jam")), 1, "it charges")
	assert_eq(game.card.jam_target, 2, "the lowest bay that holds a module flashes red")
	assert_eq((jam.call(&"heap_marks") as Array)[0]["kind"], "beam")
	for i in 90:
		await wait_physics_frames(1)
		if game.card.is_offline(2):
			break
	assert_true(game.card.is_offline(2), "the beam completes: that module is offline")
	assert_null(game.card.module("gold"), "nothing finds it")
	assert_eq(game.card.at(2), m, "it stays in its bay, with its state")
	assert_eq(game.card.jam_target, -1)
	await wait_process_frames(2)
	assert_eq(game.offline_veil.shown(), [2], "the bay shows the static")
	# Out of range: it reconnects at once.
	game.player.global_position = jam.global_position + Vector2(Tuning.kernel_jammer_range + 200.0, 0)
	await wait_physics_frames(3)
	assert_false(game.card.is_offline(2), "breaking range reconnects it")
	assert_eq(game.card.module("gold"), m)
	# Killing it reconnects too.
	game.player.global_position = jam.global_position + Vector2(120, 0)
	jam.set(&"jam", 0)
	jam.set(&"_left", 0.0)
	for i in 120:
		await wait_physics_frames(1)
		if game.card.is_offline(2):
			break
	assert_true(game.card.is_offline(2))
	_kill(jam)
	assert_false(game.card.is_offline(2), "killing it reconnects the module at once")


func test_jammer_ignores_an_empty_card_and_an_overclocked_chip_resists() -> void:
	await _boot(7, 3)
	var jam := await _one("jammer", Vector2(150, 0))
	jam.set(&"_left", 0.0)
	await wait_physics_frames(30)
	assert_eq(int(jam.get(&"charges")), 0, "an empty card is ignored")
	assert_true(game.card.slot_in("gold", 1, CardModule.OVERCLOCKED))
	jam.set(&"_left", 0.0)
	for i in 120:
		await wait_physics_frames(1)
		if game.card.is_offline(1):
			break
	assert_true(game.card.is_offline(1))
	assert_lte(game.card.offline_left(1), Tuning.kernel_jammer_hold * Tuning.card_offline_oc + 0.01, "overclocked: half as long")


func test_well_pulls_the_player_and_bends_no_bullet() -> void:
	await _boot(7, 3)
	var well := await _one("gwell", Vector2(200, 0))
	well.set(&"_left", 0.0)
	for i in 90:
		await wait_physics_frames(1)
		if bool(well.call(&"pulling")):
			break
	assert_true(bool(well.call(&"pulling")), "after its tell it pulls")
	var p0: Vector2 = game.player.global_position
	var shot := CardFoes.shoot(well.global_position + Vector2(-150, -120), Vector2.RIGHT, 200.0)
	await wait_physics_frames(6)
	var pm := Component.find(game.player, Mover) as Mover
	assert_lt(pm.drift_used.x, -1.0, "the player is drawn toward it")
	assert_eq(shot.get(&"velocity"), Vector2.RIGHT * 200.0, "M120: no bullet bends (gravity moves the player only)")
	assert_eq(int(well.get(&"bent")), 0)
	assert_true(bool(well.get(&"floats")), "it floats: gravity leaves it")
	assert_eq((well.call(&"heap_marks") as Array)[0]["kind"], "inbars")
	assert_ne(p0, game.player.global_position)


func test_the_hacked_mimic_copies_a_slotted_tag() -> void:
	await _boot(7, 3)
	await _clear()
	assert_true(game.card.slot_in("lucky_7", 0))
	assert_true(game.card.slot_in("grapple", 1))
	var r: StageRoom = game.room()
	var cell := Vector2i(StageRoom.cols / 2, StageRoom.rows / 2 + 1)
	r.loose = {"mimic": true, "pick": 1, "col": cell.x, "row": cell.y}
	game._loose_chip(r)
	assert_not_null(game.mimic_view)
	assert_true(game.mimic_view.hacked)
	assert_eq(game.mimic_view.id, "grapple", "bay order: the room's pick among the filled bays")
	assert_eq(game.mimic_view.copy_tag, "MOVE")
	game.player.global_position = StageRoom.tile_center(cell.x, cell.y) + Vector2(Tuning.kernel_mimic_wake - 10.0, 0)
	await wait_physics_frames(3)
	assert_null(game.mimic_view, "it wakes from 2.5 tiles")
	var mimic: Node = null
	for e in _foes():
		if e.get(&"copy_tag") != null:
			mimic = e
	assert_not_null(mimic)
	assert_eq(String(mimic.get(&"copy_tag")), "MOVE")
	assert_eq(String(mimic.get(&"kit_badge")), "tag:MOVE", "its tag shows over it")
	assert_eq(String(mimic.get(&"card_look")), "mimic", "a neutral grey casing")


func test_each_tag_has_its_twisted_trick() -> void:
	await _boot(7, 3)
	var plain := await _one("kmimic", Vector2(200, 0), {&"copy_tag": ""})
	var base_hp := (Component.find(plain, Health) as Health).max_hp()
	var loot := await _one("kmimic", Vector2(200, 0), {&"copy_tag": "LOOT"})
	assert_eq((loot.get(&"fakes") as Array).size(), Tuning.kernel_mimic_fakes, "LOOT: fake bits")
	var forge := await _one("kmimic", Vector2(200, 0), {&"copy_tag": "FORGE"})
	assert_almost_eq((Component.find(forge, Health) as Health).max_hp(), base_hp * 1.5, 0.01, "FORGE: +50% HP")
	var risk := await _one("kmimic", Vector2(200, 0), {&"copy_tag": "RISK"})
	assert_eq(int(risk.get(&"heap_bits")), Tuning.kernel_mimic_bits * 2, "RISK: double bits")
	var time := await _one("kmimic", Vector2(200, 0), {&"copy_tag": "TIME"})
	assert_ne(time.get(&"zone"), Vector2.INF, "TIME: a slow bubble")
	var move := await _one("kmimic", Vector2(200, 0), {&"copy_tag": "MOVE"})
	var marks: Array = move.call(&"heap_marks")
	assert_true(marks.any(func(m: Dictionary) -> bool: return m["kind"] == "x"), "MOVE: a red X behind you")
	var chaos := await _one("kmimic", Vector2(200, 0), {&"copy_tag": "CHAOS"})
	assert_eq((chaos.get(&"puddles") as Array).size(), 1, "CHAOS: a leak puddle")
	game.enter_room(game.stage.rooms[game.stage.elite].doors.values()[0], "")
	await _clear()
	var map := await _one("kmimic", Vector2(200, 0), {&"copy_tag": "MAP"})
	assert_ne(String(map.get(&"sealed")), "", "MAP: a door is sealed")
	assert_eq(game.room_view.door_kind(String(map.get(&"sealed"))), "locked")
	var ctrl := await _one("kmimic", Vector2(200, 0), {&"copy_tag": "CONTROL"})
	var seen := {}
	for i in 120:
		await wait_physics_frames(1)
		for s in get_tree().get_nodes_in_group(&"enemy_projectile"):
			if (s as Node).has_meta(&"card_shard"):
				seen[s.get_instance_id()] = true
	var shots := seen.size()
	assert_gt(shots, 3, "CONTROL: a stream of diamond shards")
	assert_eq(int(ctrl.get(&"tricks")), 1)


func test_stage_3_numbers() -> void:
	await _boot(7, 3)
	await _clear()
	var mid := StageRoom.floor_rect().get_center()
	var b := CardFoes.spawn("beetle", mid, 3)
	var l := CardFoes.spawn("leak", mid + Vector2(100, 0), 3)
	await wait_physics_frames(2)
	assert_almost_eq(float(b.get(&"hp_mult")), Tuning.card_s3_hp * CardFoes.common_hp(3) * Tuning.card_beetle_hp, 0.0001, "stage 1 kinds x1.5 (M103: times the stage ramp; M120: the beetle x0.7)")
	assert_almost_eq(float(l.get(&"hp_mult")), Tuning.card_s3_hp_heap * CardFoes.common_hp(3), 0.0001, "stage 2 kinds x1.2 (on top of their own; M103: times the ramp)")
	assert_eq(KernelFoe.ktell(1.0), Tuning.kernel_tell, "tells x0.8")
	assert_eq(KernelFoe.ktell(0.2), Tuning.kernel_tell_min, "never under 0.45 s")
	var s := KernelFoe.shard_at(mid, Vector2.RIGHT)
	assert_true(s.has_meta(&"card_shard"), "stage 3 shots are diamond shards")


func test_the_kernel_art_is_drawn() -> void:
	for name: String in KitKernel.FRAMES:
		for f in int(KitKernel.FRAMES[name]):
			assert_ne(KitArt.tex(name, f), null, "%s frame %d" % [name, f])
	var kernel := KitHeap.room(StageRoom.BASE_COLS, StageRoom.BASE_ROWS, ["n", "s"], [], 3, "kernel")
	assert_eq(kernel.at(40, 12), KitArt.ramp("monolith")[4], "monolith walls")
	var deep := kernel.copy()
	KitHeap.dress(kernel, StageRoom.BASE_COLS, StageRoom.BASE_ROWS, ["n", "s"], [], [], 3, "normal", true, "kernel", 0)
	KitHeap.dress(deep, StageRoom.BASE_COLS, StageRoom.BASE_ROWS, ["n", "s"], [], [], 3, "normal", true, "kernel", 6)
	var diff := 0
	for y in range(32, StageRoom.BASE_ROWS * 16 - 16, 2):
		for x in range(16, StageRoom.BASE_COLS * 16 - 16, 2):
			if kernel.at(x, y) != deep.at(x, y):
				diff += 1
	assert_gt(diff, 20, "a deeper room is more corrupt")
	assert_eq(KitArt.size("stack4").y - KitArt.size("stack1").y, 12, "the stack grows 4 px a block")
