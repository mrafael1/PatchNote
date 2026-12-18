extends GutTest
## M79a (v15 stages_design.md 3, PLAN 0.16.2): stage 2 is THE HEAP. After stage 1 the run goes to
## an 11-room stage on a 5 x 3 map in the heap's look; its six enemies (leak, racers, collector,
## fork + threads, pointer, mimic) do what the brief says; stage 3's monolith walls are drawn;
## a module can go offline for a while and comes back with its state; stage 1 is untouched.
## Every test here fails on 66d74c1 (no HeapPlan, HeapFoes, KitHeap, GameCard.knock_offline;
## stage 2 was a 9-room copy of stage 1).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m79_check/runs.jsonl"
## StageGen.generate(seed) for stage 1 on 66d74c1: "seed:md5 of Stage.text():rng state after".
## M100: stage 1 as of M97 (M85, M88, M89.2 and M97 changed its rooms on purpose; the draws kept).
## M103: fuller BOARD fight rooms (card_s1_enemies): re-pinned on purpose.
const STAGE1 := "1:cb0e88fbee75a9b7dd3176c0a177ff47:-426336759102952331,2:4822ef19bae6082d359459460047bd4a:8672452129083375606,3:6f60b5169ee72f6a71290fed14b8ff22:1091002521900510023,7:66cfce5b4f7156808dd345f6495f6603:-9200333971620620806,11:1c33cca751648581777b9909b3dbcad3:4374193225973176866,42:5ba5f6127a6158731e0915e5a0f8cb2b:5856916313833547794"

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


## One heap enemy near the room's middle, the player `off` away; the room has nothing else.
func _one(id: String, off := Vector2(300, 0)) -> Node:
	await _clear()
	var mid := StageRoom.floor_rect().get_center()
	game.player.global_position = mid + off
	var e := HeapFoes.spawn(id, mid)
	await wait_physics_frames(2)
	assert_not_null(e, "spawned %s" % id)
	return e


func _bits() -> int:
	var n := 0
	for p in get_tree().get_nodes_in_group(&"pickup"):
		if not p.is_queued_for_deletion() and StringName(p.get(&"weapon_id")) == CardGame.BIT:
			n += 1
	return n


# --- the stage -------------------------------------------------------------------------------------

func test_stage_1_is_untouched() -> void:
	var out := []
	for s in [1, 2, 3, 7, 11, 42]:
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		var st := StageGen.generate(rng)
		assert_eq(st.rooms.size(), 9, "stage 1: 9 rooms")
		assert_eq(st.biome, "", "stage 1: the board's look")
		assert_eq(st.grid, Stage.GRID)
		out.append("%d:%s:%d" % [s, st.text().md5_text(), rng.state])
	assert_eq(",".join(out), STAGE1, "stage 1's layouts, spawns and draws are those of M97")


func test_stage_2_comes_after_stage_1_with_11_rooms() -> void:
	await _boot(7)
	assert_eq(game.stage.rooms.size(), 9)
	game.next_stage()
	await wait_physics_frames(3)
	assert_eq(game.stage_no, 2)
	assert_eq(game.stage.stage_no, 2)
	assert_eq(game.stage.rooms.size(), Tuning.card_stage_rooms[1])
	assert_eq(game.stage.rooms.size(), 11)
	assert_eq(game.stage.biome, "heap")
	assert_eq(game.room_view.biome, "heap", "the rooms are baked in the heap's look")
	assert_eq(game.stage.grid, Vector2i(5, 3), "the map is 5 x 3")
	assert_true(game.stage.connected() and game.stage.solvable())
	var kinds := {}
	for r in game.stage.rooms:
		kinds[r.kind] = true
		for s: Array in r.spawns:
			kinds[String(s[0])] = true
	for k: String in HeapPlan.KINDS:
		assert_true(kinds.has(k), "stage 2 debuts %s" % k)
	assert_true(kinds.has(StageRoom.BOSS) and kinds.has(StageRoom.ELITE), "it keeps its elite and boss rooms")
	# The minimap is drawn for the 5 x 3 grid.
	await wait_process_frames(2)
	assert_eq(game.hud.stage.grid, Vector2i(5, 3))
	game.next_stage()
	await wait_physics_frames(3)
	# M81a: stage 3 is THE KERNEL now (it was a stage 1 copy of 9 rooms).
	assert_eq(game.stage.rooms.size(), 13, "stage 3 is THE KERNEL's 13 rooms")
	assert_eq(game.stage.biome, "kernel")


func test_stage_flag_starts_in_stage_2() -> void:
	await _boot(3, 2)
	assert_eq(game.stage.stage_no, 2)
	assert_eq(game.stage.rooms.size(), 11)


func test_stage_2_rooms_are_the_same_for_a_seed() -> void:
	var a := RandomNumberGenerator.new()
	a.seed = 5
	var b := RandomNumberGenerator.new()
	b.seed = 5
	assert_eq(StageGen.generate(a, -1, 2).text(), StageGen.generate(b, -1, 2).text())


# --- the six enemies -------------------------------------------------------------------------------

func test_leak_grows_drips_slows_and_frees() -> void:
	await _boot(7, 2)
	var leak := await _one("leak")
	var hp0 := (Component.find(leak, Health) as Health).max_hp()
	leak.set(&"_age", Tuning.heap_leak_grow_s)
	await wait_physics_frames(2)
	assert_eq(int(leak.get(&"size")), 1, "it grows after heap_leak_grow_s")
	assert_eq(String(leak.get(&"card_look")), "leak1")
	assert_gt((Component.find(leak, Health) as Health).max_hp(), hp0, "and gains HP")
	leak.set(&"_drip", Tuning.heap_leak_drip_s)
	await wait_physics_frames(2)
	assert_eq((leak.get(&"puddles") as Array).size(), 1, "it drips a puddle")
	for i in Tuning.heap_leak_puddles + 3:
		leak.call(&"drip")
	assert_eq((leak.get(&"puddles") as Array).size(), Tuning.heap_leak_puddles, "at most heap_leak_puddles")
	# A puddle under the player slows it.
	(leak.get(&"puddles") as Array).append(game.player.global_position)
	await wait_physics_frames(2)
	assert_true(game.heap_marks.slowed)
	assert_eq(game.player.puddle_mult, Tuning.heap_leak_slow)
	_kill(leak)
	await wait_physics_frames(2)
	assert_false(game.heap_marks.slowed, "its puddles go with it")
	assert_eq(game.player.puddle_mult, 1.0)
	assert_eq(game.heap_marks.puddles().size(), 0)
	assert_gt(game.heap_marks.pops.size(), 0, "they pop")


func test_racers_come_as_a_pair_lunge_and_deadlock() -> void:
	await _boot(7, 2)
	var one := await _one("racers", Vector2(0, 120))
	var two: Node = one.get(&"partner")
	assert_true(is_instance_valid(two), "racers are a pair")
	assert_eq(two.get(&"partner"), one)
	assert_eq(int(one.get(&"number")), 1)
	assert_eq(int(two.get(&"number")), 2)
	var lane := false
	for i in 400:
		await wait_physics_frames(1)
		if not (one.call(&"heap_marks") as Array).is_empty():
			lane = true
		if int(one.get(&"lunges")) > 0 and int(two.get(&"lunges")) > 0:
			break
	assert_true(lane, "a LANE shows before the lunge")
	assert_eq(int(one.get(&"lunges")), int(two.get(&"lunges")), "both lunge together")
	assert_gt(int(one.get(&"lunges")), 0)
	_kill(one)
	await wait_physics_frames(2)
	assert_true(two.call(&"deadlocked"), "the other deadlocks")
	assert_eq(float(two.get(&"damage_mult")), Tuning.heap_racer_lock_mult)
	assert_eq(String(two.get(&"kit_badge")), "lock")
	var h := Component.find(two, Health) as Health
	var before := h.hp()
	h.take(DamageInfo.make(1.0, &"projectile", &"player", (two as Node2D).global_position))
	assert_almost_eq(before - h.hp(), Tuning.heap_racer_lock_mult, 0.01, "it takes double damage")


func test_collector_eats_bits_and_gives_them_back() -> void:
	await _boot(7, 2)
	var col := await _one("collector", Vector2(0, 260))
	var at := (col as Node2D).global_position
	for i in 4:
		game._drop(&"gem", at + Vector2(90 + i * 10, 0))
	await wait_physics_frames(2)
	for i in 300:
		await wait_physics_frames(1)
		if int(col.get(&"eaten")) >= 4:
			break
	assert_eq(int(col.get(&"eaten")), 4, "it walks to the bits and eats them")
	assert_eq(String(col.get(&"kit_badge")), "n:4", "its LCD counts them")
	assert_eq(int(col.get(&"heap_bits")), roundi(4 * Tuning.heap_collector_bonus))
	var before := _bits()
	_kill(col)
	await wait_physics_frames(3)
	assert_gte(_bits() - before, roundi(4 * Tuning.heap_collector_bonus), "killed, it drops them x1.25")


func test_fork_forks_threads_that_die_with_it() -> void:
	await _boot(7, 2)
	var fork := await _one("fork", Vector2(260, 0))
	for i in 400:
		await wait_physics_frames(1)
		if int(fork.get(&"forks")) > 0:
			break
	assert_gt(int(fork.get(&"forks")), 0, "it forks")
	var n := int(fork.call(&"alive_threads"))
	assert_eq(n, Tuning.heap_fork_threads)
	var threads: Array = (fork.get(&"threads") as Array).duplicate()
	assert_true(bool(threads[0].get(&"card_no_bits")), "a thread drops nothing")
	# M153.1 (owner's log): a thread killed and freed is dropped from the count (a freed node made the
	# filter fail every frame, and the dead thread kept counting).
	_kill(threads[0])
	await wait_physics_frames(3)
	assert_false(is_instance_valid(threads[0]), "freed")
	assert_eq(int(fork.call(&"alive_threads")), n - 1, "a freed thread no longer counts")
	threads = (fork.get(&"threads") as Array).duplicate()
	var before := _bits()
	_kill(fork)
	await wait_physics_frames(3)
	for t in threads:
		assert_true(not is_instance_valid(t) or t.is_queued_for_deletion(), "the tree dies with its root")
	# The fork's own kill drops bits; the threads none.
	assert_lte(_bits() - before, Tuning.card_bits_per_kill + 1)


func test_pointer_marks_the_old_spot_and_hits_enemies_there() -> void:
	await _boot(7, 2)
	var ptr := await _one("pointer", Vector2(260, 0))
	var marked := false
	for i in 300:
		await wait_physics_frames(1)
		if not (ptr.get(&"marks") as Array).is_empty():
			marked = true
		if int(ptr.get(&"shots")) > 0:
			break
	assert_true(marked, "a crosshair SPOT shows first")
	assert_gt(int(ptr.get(&"shots")), 0, "then a packet")
	# A beetle on the mark takes the packet's splash.
	var spot := StageRoom.floor_rect().get_center() + Vector2(-200, 100)
	var beetle := CardFoes.spawn("beetle", spot, 2)
	await wait_physics_frames(2)
	var h := Component.find(beetle, Health) as Health
	var before := h.hp()
	ptr.call(&"_splash", (beetle as Node2D).global_position)
	assert_eq(int(ptr.get(&"friendly")), 1)
	assert_lt(h.hp(), before, "friendly fire")


func test_shots_from_stage_2_are_packets() -> void:
	await _boot(7, 2)
	var ptr := await _one("pointer", Vector2(260, 0))
	var shot: Node = ptr.call(&"packet", Vector2.RIGHT)
	assert_not_null(shot)
	assert_true(shot.has_meta(&"card_packet"))


func test_stage_2_trojans_are_tougher() -> void:
	await _boot(7, 2)
	await _clear()
	var mid := StageRoom.floor_rect().get_center()
	var t1 := CardFoes.spawn("trojan", mid, 1)
	var t2 := CardFoes.spawn("trojan", mid + Vector2(100, 0), 2)
	await wait_physics_frames(2)
	assert_almost_eq((Component.find(t2, Health) as Health).max_hp(),
		(Component.find(t1, Health) as Health).max_hp() * Tuning.card_s2_hp, 0.01)   # M103.1: the trojan takes no ramp


func test_a_loose_chip_or_a_mimic() -> void:
	await _boot(7, 2)
	await _clear()
	var r: StageRoom = game.room()
	var cell := Vector2i(StageRoom.cols / 2, StageRoom.rows / 2 + 1)
	r.loose = {"mimic": false, "pick": 3, "col": cell.x, "row": cell.y}
	var had := game.dropped.size()
	game._loose_chip(r)
	assert_eq(game.dropped.size(), had + 1, "a real loose chip lies on the floor")
	assert_false(game.card.has(String(game.dropped.back()["id"])), "one the card does not hold")
	r.loose = {"mimic": true, "pick": 3, "col": cell.x, "row": cell.y}
	game._loose_chip(r)
	assert_not_null(game.mimic_view, "a mimic looks like a chip")
	assert_eq(_foes().size(), 0, "dormant: no enemy yet")
	game.player.global_position = StageRoom.tile_center(cell.x, cell.y) + Vector2(0, 20)
	await wait_physics_frames(3)
	assert_null(game.mimic_view, "close, it wakes")
	var mimic: Node = null
	for e in _foes():
		if String(e.get(&"heap_kind")) == "mimic":
			mimic = e
	assert_not_null(mimic)
	assert_true(bool(r.loose["done"]))
	assert_eq(int(mimic.get(&"heap_bits")), Tuning.heap_mimic_bits, "it bursts into bits")


func test_stage_2_bits_are_x1_25() -> void:
	await _boot(7, 2)
	await _clear()
	var mid := StageRoom.floor_rect().get_center()
	game.player.global_position = StageRoom.floor_rect().position + Vector2(60, 60)   # far from the bits
	await wait_physics_frames(2)
	var before := _bits()
	game.kills = 0
	for i in Tuning.card_s2_bits_every:
		var b := CardFoes.spawn("beetle", mid + Vector2(i * 60 - 120, 0), 2)
		await wait_physics_frames(2)
		_kill(b)
		await wait_physics_frames(2)
	assert_eq(_bits() - before, Tuning.card_bits_per_kill * Tuning.card_s2_bits_every + 1)


# --- art -------------------------------------------------------------------------------------------

func test_heap_and_monolith_walls_are_drawn() -> void:
	var heap := KitHeap.room(StageRoom.BASE_COLS, StageRoom.BASE_ROWS, ["n", "s"], [], 3, "heap")
	var kernel := KitHeap.room(StageRoom.BASE_COLS, StageRoom.BASE_ROWS, ["n", "s"], [], 3, "kernel")
	assert_eq(heap.at(40, 12), KitArt.ramp("grey")[4], "THE HEAP: a RAM stick's grey lip")
	assert_eq(kernel.at(40, 12), KitArt.ramp("monolith")[4], "the kernel: monolith walls")
	assert_eq(kernel.at(1 + 8, 13), KitArt.c("magenta", 3), "a magenta LED every 8 px on its lip")
	assert_eq(heap.at(1 + 3, 13), KitArt.c("bone", 3), "a bone pin every 3 px")
	for name: String in KitHeap.FRAMES:
		for f in int(KitHeap.FRAMES[name]):
			assert_ne(KitArt.tex(name, f), null, "%s frame %d" % [name, f])
	assert_eq(KitArt.frames("racer1"), 3)


# --- brief module loss -----------------------------------------------------------------------------

func test_a_module_goes_offline_and_comes_back_with_its_state() -> void:
	await _boot(7)
	var id := String(CardModules.ids()[0])
	assert_true(game.card.slot_in(id, 0, 1))
	var m := game.card.module(id)
	assert_true(game.card.knock_offline(0))
	assert_true(game.card.is_offline(0))
	assert_null(game.card.module(id), "offline: nothing finds it")
	assert_eq(game.card.at(0), m, "but it stays in its bay")
	assert_false(game.card.knock_offline(0), "one at a time")
	await wait_process_frames(2)
	assert_eq(game.offline_veil.shown(), [0], "its bay shows the static")
	game.card.tick_offline(Tuning.card_offline_s * 0.5)
	assert_true(game.card.is_offline(0))
	game.card.tick_offline(Tuning.card_offline_s)
	assert_false(game.card.is_offline(0), "it comes back by itself")
	assert_eq(game.card.module(id), m, "the same module")
	assert_eq(m.state, 1, "with its state")
	assert_eq(game.card.restored, 1)
	await wait_process_frames(2)
	assert_eq(game.offline_veil.shown(), [])


func test_overclocked_resists_and_eject_clears() -> void:
	await _boot(7)
	var id := String(CardModules.ids()[1])
	assert_true(game.card.slot_in(id, 1, CardModule.OVERCLOCKED))
	assert_true(game.card.knock_offline(1))
	assert_almost_eq(game.card.offline_left(1), Tuning.card_offline_s * Tuning.card_offline_oc, 0.001)
	assert_true(game.card.restore(1), "restored at once (a jammer killed)")
	assert_false(game.card.is_offline(1))
	assert_true(game.card.knock_offline(1))
	game.card.eject(1)
	assert_true(game.card.offline.is_empty(), "an eject clears it")


func test_an_offline_module_owns_no_dash() -> void:
	await _boot(7)
	var dash_id := "teleport"
	assert_true(CardModules.replaces_dash(dash_id))
	assert_true(game.card.slot_in(dash_id, 0))
	assert_not_null(game.card.dash_owner())
	game.card.knock_offline(0)
	assert_null(game.card.dash_owner(), "the classic dash is back while it is offline")
	game.card.restore(0)
	assert_not_null(game.card.dash_owner())
