extends GutTest
## M79b (v15 stages_design.md 3.3-3.4): stage 2's elite is the WARDEN (a ring of plates that
## stops shots, gaps that stream packets after a plant, the ring reversing, a plate cracking at
## half HP, the key card) and its boss is DEFRAG (a head and seven blocks, the LIT block, the
## head opening, CRAWL / DEFRAGMENT / FRAGMENTED). Stage 1's elite and boss are unchanged.
## Every test here fails on 66d74c1 and on M79a (no heap_warden.gd, no DefragBoss).

const TEST_LOG := "user://m79_check/runs.jsonl"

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


func _boot(seed_n := 7, stage_n := 2, room := "") -> void:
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


func _clear() -> void:
	for round_n in 3:
		for e in _foes():
			var h := Component.find(e, Health) as Health
			if h != null and not h.dead:
				h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))
		await wait_physics_frames(3)


func _shot_at(target: Node2D, from: Vector2, amount := 1.0) -> bool:
	var h := Component.find(target, Health) as Health
	return h.take(DamageInfo.make(amount, &"projectile", &"player", from))


func _warden() -> Node:
	await _clear()
	var mid := StageRoom.floor_rect().get_center()
	game.player.global_position = mid + Vector2(0, 260)
	var w := CardFoes.spawn(KitStage.ELITE, mid, 2)
	await wait_physics_frames(2)
	return w


# --- the Warden ------------------------------------------------------------------------------------

func test_stage_2s_elite_is_the_warden_and_stage_1s_is_not() -> void:
	await _boot(7, 2)
	var w := await _warden()
	assert_eq(String(w.get(&"heap_kind")), "warden")
	assert_true(bool(w.get(&"card_elite")), "it keeps the key card")
	assert_not_null(w.get_node_or_null(^"Plates"))
	await _clear()
	var v := CardFoes.spawn(KitStage.ELITE, StageRoom.floor_rect().get_center(), 1)
	await wait_physics_frames(2)
	assert_null(v.get(&"heap_kind"), "stage 1's elite is the virus elite")


func test_warden_plates_turn_and_stop_shots_gaps_let_them_through() -> void:
	await _boot(7, 2)
	var w := await _warden()
	var a0 := float(w.get(&"angle"))
	await wait_physics_frames(20)
	assert_ne(float(w.get(&"angle")), a0, "the ring turns")
	var h := Component.find(w, Health) as Health
	var at := (w as Node2D).global_position
	var g: float = (w.call(&"gaps") as Array)[0]
	var plate := g + PI / int(w.get(&"plates"))   # the middle of the plate after that gap
	var hp0 := h.hp()
	assert_false(_shot_at(w, at + Vector2.from_angle(plate) * 60.0), "a shot into a plate stops")
	assert_eq(h.hp(), hp0)
	assert_eq(int(w.get(&"blocked_shots")), 1)
	assert_true(_shot_at(w, at + Vector2.from_angle(g) * 60.0), "a shot through a gap lands")
	assert_lt(h.hp(), hp0)
	assert_true(h.take(DamageInfo.make(1.0, &"explosion", &"player", at + Vector2.from_angle(plate) * 60.0)),
		"a blast gets round the plates")


func test_warden_plants_streams_from_the_gaps_and_reverses() -> void:
	await _boot(7, 2)
	var w := await _warden()
	var spin := float(w.get(&"spin"))
	var spokes := 0
	for i in 600:
		await wait_physics_frames(1)
		spokes = maxi(spokes, (w.call(&"heap_marks") as Array).size())
		if int(w.get(&"plants")) > 0:
			break
	assert_eq(spokes, Tuning.heap_warden_plates, "a red spoke out of each gap")
	assert_eq(int(w.get(&"plants")), 1)
	assert_eq(int(w.get(&"packets")), Tuning.heap_warden_plates * Tuning.heap_warden_stream, "streams out of the gaps only")
	assert_eq(float(w.get(&"spin")), -spin, "the ring reverses")


func test_warden_cracks_a_plate_at_half_and_drops_the_key() -> void:
	await _boot(7, 2)
	var w := await _warden()
	var h := Component.find(w, Health) as Health
	var gap0 := float(w.call(&"half_gap"))
	h.hp_ratio = Tuning.heap_warden_crack - 0.01
	await wait_physics_frames(2)
	assert_true(bool(w.get(&"cracked")))
	assert_eq(int(w.get(&"plates")), Tuning.heap_warden_plates - 1, "a plate cracks off")
	assert_gt(float(w.call(&"half_gap")), gap0, "the gaps get wider")
	h.kill(DamageInfo.make(999.0, &"projectile", &"player", (w as Node2D).global_position))
	await wait_physics_frames(3)
	assert_eq(game.key, &"floor", "the boss key card drops")


# --- DEFRAG ----------------------------------------------------------------------------------------

func _defrag() -> DefragBoss:
	await _clear()
	var mid := StageRoom.floor_rect().get_center()
	game.player.global_position = mid + Vector2(0, 40)
	var d := CardFoes.spawn("boss", mid + Vector2(-200, -120), 2) as DefragBoss
	await wait_physics_frames(4)
	return d


func test_stage_2s_boss_is_defrag_with_seven_blocks_and_stage_1s_is_the_virus() -> void:
	await _boot(7, 2)
	var d := await _defrag()
	assert_not_null(d, "DEFRAG")
	assert_eq(d.blocks.size(), Tuning.heap_defrag_blocks)
	assert_eq(d.lit, 0, "one block is lit")
	assert_eq(game.boss, d, "the run watches it")
	assert_eq(KitStage.boss_title(2), "DEFRAG.EXE")
	assert_eq(KitStage.boss_title(1), "VIRUS.EXE")
	await _clear()
	var v := CardFoes.spawn("boss", StageRoom.floor_rect().get_center(), 1)
	await wait_physics_frames(2)
	assert_true(v is CardBoss, "stage 1's boss is the VIRUS")


func test_the_lit_block_takes_full_damage_the_others_the_armour() -> void:
	await _boot(7, 2)
	var d := await _defrag()
	var hp0 := d.health.hp()
	var lit: Node2D = d.blocks[0]
	var other: Node2D = d.blocks[3]
	_shot_at(lit, lit.global_position)
	assert_almost_eq(hp0 - d.health.hp(), 1.0, 0.001, "the lit block: full")
	var hp1 := d.health.hp()
	_shot_at(other, other.global_position)
	assert_almost_eq(hp1 - d.health.hp(), Tuning.heap_defrag_armour, 0.001, "another block: the armour")
	var hp2 := d.health.hp()
	_shot_at(d, d.global_position)
	assert_almost_eq(hp2 - d.health.hp(), Tuning.heap_defrag_armour, 0.001, "the shut head: the armour")
	assert_almost_eq((Component.find(lit, Health) as Health).hp_ratio, 1.0, 0.001, "a block loses nothing itself")


func test_the_light_moves_to_the_tail_and_the_head_opens() -> void:
	await _boot(7, 2)
	var d := await _defrag()
	for i in Tuning.heap_defrag_lit_hits:
		var b: Node2D = d.blocks[d.lit]
		_shot_at(b, b.global_position, 0.01)
	assert_eq(d.lit, 1, "every lit_hits hits the light moves one block toward the tail")
	for k in d.blocks.size():
		if d.lit >= d.blocks.size() - 1:
			break
		for i in Tuning.heap_defrag_lit_hits:
			var b2: Node2D = d.blocks[d.lit]
			_shot_at(b2, b2.global_position, 0.01)
	assert_gt(d.open_left, 0.0, "at the tail the head opens")
	assert_eq(d.opens, 1)
	var hp := d.health.hp()
	_shot_at(d, d.global_position)
	assert_almost_eq(hp - d.health.hp(), Tuning.heap_defrag_open_mult, 0.001, "open, the head takes x2")


func test_defrag_crawls_volleys_and_bites() -> void:
	await _boot(7, 2)
	var d := await _defrag()
	var p0 := d.global_position
	var lane := false
	for i in 900:
		await wait_physics_frames(1)
		if not d.lane.is_empty():
			lane = true
		if d.attacks_done.has(DefragBoss.VOLLEY) and d.attacks_done.has(DefragBoss.BITE):
			break
	assert_ne(d.global_position, p0, "it crawls")
	assert_true(d.attacks_done.has(DefragBoss.VOLLEY), "side volley")
	assert_true(d.attacks_done.has(DefragBoss.BITE), "bite charge")
	assert_true(lane, "the bite shows its LANE first")
	assert_eq(d.tells_shown.slice(0, 2), [DefragBoss.VOLLEY, DefragBoss.BITE], "a fixed cycle")


func test_phase_2_sweeps_with_a_wall_bar_and_gaps() -> void:
	await _boot(7, 2)
	var d := await _defrag()
	d.health.hp_ratio = 0.59
	await wait_physics_frames(2)
	assert_eq(d.phase, 2)
	var bar := false
	for i in 1500:
		await wait_physics_frames(1)
		for m: Dictionary in d.heap_marks():
			if String(m["kind"]) == "bar":
				bar = true
				assert_eq((m["gaps"] as Array).size(), d.slots.size() - d.blocks.size(), "the gaps are the dark holes")
		if d.sweeps >= 2:
			break
	assert_true(bar, "a WALL BAR before the sweep")
	assert_gte(d.sweeps, 2)
	assert_true(d.in_pile, "the head hides in the pile")
	var threads := 0
	for e in _foes():
		if e.get(&"heap_kind") == "thread":
			threads += 1
	assert_gt(threads, 0, "every second sweep, threads from the gaps")


func test_phase_3_four_worms_each_die_alone_then_it_dies() -> void:
	await _boot(7, 2)
	var d := await _defrag()
	d.health.hp_ratio = 0.59
	await wait_physics_frames(2)
	d.health.hp_ratio = 0.24
	for i in 200:
		await wait_physics_frames(1)
		if d.phase == 3 and d.worms.size() == 4:
			break
	assert_eq(d.phase, 3)
	assert_eq(d.worms.size(), 4, "four short worms")
	for wm: Dictionary in d.worms:
		assert_eq((wm["blocks"] as Array).size(), 2)
	var w0: Dictionary = d.worms[0]
	var lit: Node2D = w0["blocks"][1]
	for i in 50:
		if bool(w0["dead"]):
			break
		_shot_at(lit, lit.global_position, 5.0)
	assert_eq(d.worms_alive(), 3, "each dies alone")
	assert_false(d.health.dead)
	for w in range(1, 4):
		var wm2: Dictionary = d.worms[w]
		var lit2: Node2D = wm2["blocks"][1]
		for i in 50:
			if bool(wm2["dead"]) or d.health.dead:
				break
			_shot_at(lit2, lit2.global_position, 5.0)
	await wait_physics_frames(3)
	assert_true(game.boss_dead, "the last worm ends it")
