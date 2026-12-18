extends GutTest
## M163 (mockup v61): the four M159 stages have two monsters of their own each. They stand in for
## some of the slot's kinds at spawn time (a fixed table: the layout and its draws do not move).

const TEST_LOG := "user://test_m163_card.jsonl"

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	CardGame.next_variant = ""


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	CardGame.next_variant = ""
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null


func _boot(stage_no: int, variant: String) -> void:
	CardGame.next_seed = 7
	CardGame.next_stage_no = stage_no
	CardGame.next_variant = variant
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


## A fight room of the stage, entered, emptied of its enemies and shots.
func _room() -> StageRoom:
	var room: StageRoom = null
	for r in game.stage.rooms:
		if r.kind == StageRoom.NORMAL and not r.cleared:
			game.enter_room(r.index, String(r.doors.keys()[0]))
			room = r
			break
	await wait_physics_frames(3)
	# One enemy stays, asleep in a corner: the fight (and the stage's hazard) stays on.
	var kept := false
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not kept and e.get(&"card_elite") != true:
			kept = true
			e.set_meta(EnemyCommon.SLEEP_META, RunState.game_time + 9999.0)
			(e as Node2D).global_position = StageRoom.floor_rect().position + Vector2(40, 40)
		else:
			e.queue_free()
	await wait_physics_frames(int(Tuning.card_room_grace * 60.0) + 8)
	for s in get_tree().get_nodes_in_group(&"enemy_projectile"):
		s.queue_free()
	await wait_physics_frames(2)
	return room


func _foe(id: String, at: Vector2) -> Node2D:
	var f := CardFoes.spawn(id, at, game.stage.stage_no, game.stage.variant) as Node2D
	await wait_physics_frames(2)
	return f


func _hp() -> float:
	return (Component.find(game.player, Health) as Health).hp_ratio


func test_the_swap_table_keeps_the_layout_and_only_touches_its_variant() -> void:
	assert_eq(VariantFoes.swap("", "worm"), "worm", "no variant: the slot's kind")
	assert_eq(VariantFoes.swap("psu", "worm"), "fuse")
	assert_eq(VariantFoes.swap("psu", "beetle"), "beetle", "a kept kind")
	assert_eq(VariantFoes.swap("cloud", "worm"), "worm", "another variant's row is not read")
	for v: String in VariantFoes.SWAP:
		var made := {}
		for k: String in VariantFoes.SWAP[v]:
			made[VariantFoes.SWAP[v][k]] = true
			assert_true(VariantFoes.has(String(VariantFoes.SWAP[v][k])))
		assert_eq(made.size(), 2, "%s adds its two kinds" % v)
	for id in VariantFoes.IDS:
		assert_eq(KitArt.frames(id), 3, "%s has its frames" % id)


func test_a_variant_stage_spawns_its_kinds_and_the_original_does_not() -> void:
	await _boot(1, "psu")
	await _room()
	var f := await _foe("worm", StageRoom.middle())
	assert_eq(CardFoes.look_of(f), "fuse", "POWER SUPPLY: a worm's spawn is a FUSE")
	var plain := CardFoes.spawn("worm", StageRoom.middle() + Vector2(90, 0), 1, "") as Node2D
	await wait_physics_frames(2)
	assert_ne(CardFoes.look_of(plain), "fuse", "THE BOARD keeps its worm")


func test_a_fuse_blows_after_it_dies() -> void:
	await _boot(1, "psu")
	await _room()
	var at := StageRoom.middle()
	var f := await _foe("fuse", at)
	f.set_meta(EnemyCommon.SLEEP_META, RunState.game_time + 99.0)
	var before := _hp()
	(Component.find(f, Health) as Health).take(DamageInfo.make(999.0, &"projectile", &"player", at))
	await wait_physics_frames(1)
	game.player.global_position = at + Vector2(30, 0)
	RunState.invincible = false
	await wait_physics_frames(3)
	assert_eq(get_tree().get_nodes_in_group(&"sky_strike").size(), 1, "its ring is marked")
	assert_eq(_hp(), before, "not yet: the ring is a tell")
	for i in int(Tuning.psu_fuse_blast_tell * 60.0) + 6:
		game.player.global_position = at + Vector2(30, 0)
		await wait_physics_frames(1)
	RunState.invincible = true
	assert_lt(_hp(), before, "standing in it costs a heart")
	assert_eq(get_tree().get_nodes_in_group(&"sky_strike").size(), 0)


func test_a_surge_plugs_in_and_its_pair_charges_twice_as_fast() -> void:
	await _boot(1, "psu")
	await _room()
	var arcs := game.arcs
	assert_gt(arcs.pairs(), 0)
	for p in arcs.pairs():
		arcs.state[p] = PsuArcs.Arc.CALM
		arcs.left[p] = 30.0
	game.player.global_position = arcs.caps[0] + Vector2(0, 200)
	var s := await _foe("surge", arcs.caps[0] + Vector2(20, 20))
	s.set_meta(EnemyCommon.SLEEP_META, 0.0)
	await wait_physics_frames(60)
	assert_eq(int(s.get(&"cap")), 0, "plugged into the capacitor next to it")
	assert_true(arcs.is_plugged(0))
	var a := arcs.left[0]
	await wait_physics_frames(60)
	assert_almost_eq(a - arcs.left[0], Tuning.psu_surge_mult, 0.1, "its calm second counts double")
	s.queue_free()
	await wait_physics_frames(20)
	assert_false(arcs.is_plugged(0), "unplugged once it is gone")


func test_a_temp_spawn_is_a_group_and_each_leaves_its_own_file() -> void:
	await _boot(2, "bin")
	await _room()
	assert_eq(VariantFoes.swap("bin", "collector"), "temp")
	for e in get_tree().get_nodes_in_group(&"enemy"):
		e.queue_free()   # the kept one may be a TEMP
	await wait_physics_frames(1)
	await _foe("temp", StageRoom.middle())
	var temps: Array[Node] = []
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if CardFoes.look_of(e) == "temp" and not e.is_queued_for_deletion():
			temps.append(e)
	assert_eq(temps.size(), Tuning.bin_temp_group)
	for t in temps:
		assert_eq(String(t.get_meta(BinRestore.ID_META)), "temp1", "its file restores one TEMP")
	var one := await _foe("temp1", StageRoom.middle() + Vector2(0, 150))
	assert_eq(CardFoes.look_of(one), "temp")
	var n := 0
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if CardFoes.look_of(e) == "temp" and not e.is_queued_for_deletion():
			n += 1
	assert_eq(n, Tuning.bin_temp_group + 1, "temp1 is one body")


func test_a_crumple_tells_rolls_bounces_and_rests_and_shreds_files() -> void:
	await _boot(2, "bin")
	await _room()
	var at := StageRoom.middle()
	game.player.global_position = at + Vector2(-250, 0)
	var c := await _foe("crumple", at + Vector2(150, 0))
	c.set_meta(EnemyCommon.SLEEP_META, 0.0)
	var fake := Node2D.new()
	fake.set_meta(BinRestore.ID_META, "beetle")
	game.restore.on_kill(fake, at + Vector2(60, 0))   # on its line to the player
	fake.free()
	var seen := {}
	for i in 600:
		await wait_physics_frames(1)
		seen[int(c.get(&"roll"))] = true
		if (c.call(&"heap_marks") as Array).size() > 0:
			seen["lane"] = true
		if int(c.get(&"rolls")) >= 1 and int(c.get(&"roll")) == 0:
			break
	assert_true(seen.has(1) and seen.has(2) and seen.has("lane"), "it told (a lane) and rolled")
	assert_eq(int(c.get(&"roll")), 0, "then it rests")
	assert_eq(int(c.get(&"bounces")), Tuning.bin_crumple_bounces + 1, "after its bounces")
	assert_gt(int(c.get(&"shredded")), 0, "the file on its line is shredded")
	assert_eq(game.restore.pending(), 0)


func test_a_tpose_slides_on_one_axis_and_passes_boxes() -> void:
	await _boot(4, "sandbox")
	await _room()
	var at := StageRoom.middle()
	game.player.global_position = at + Vector2(-300, 60)
	var t := await _foe("tpose", at + Vector2(200, 0))
	t.set_meta(EnemyCommon.SLEEP_META, 0.0)
	assert_eq((t as CharacterBody2D).collision_mask, 0, "it clips through the world")
	var y := t.global_position.y
	await wait_physics_frames(30)
	assert_eq(t.get(&"axis"), Vector2.LEFT, "the axis where the player is furthest")
	assert_almost_eq(t.global_position.y, y, 0.5, "a straight line")
	assert_lt(t.global_position.x, at.x + 200.0 - 20.0)


func test_a_gizmo_marks_a_spot_then_lands_a_box_there() -> void:
	await _boot(4, "sandbox")
	await _room()
	var gb := game.greybox
	gb.active = false   # no drop of its own in the way
	var g := await _foe("gizmo", StageRoom.middle())
	g.set_meta(EnemyCommon.SLEEP_META, 0.0)
	g.set(&"_next", 0.0)
	await wait_physics_frames(4)
	var target: Rect2i = g.get(&"target")
	assert_ne(target.size, Vector2i.ZERO, "a spot is marked")
	assert_eq(gb.room_boxes().size(), 0)
	await wait_physics_frames(int(KernelFoe.ktell(Tuning.sandbox_gizmo_tell) * 60.0) + 6)
	assert_eq(int(g.get(&"drags")), 1)
	assert_true(target in gb.room_boxes(), "the box landed on the mark")
	# The next drag moves that box: still one box.
	g.set(&"_next", 0.0)
	await wait_physics_frames(int(KernelFoe.ktell(Tuning.sandbox_gizmo_tell) * 60.0) + 12)
	assert_eq(int(g.get(&"drags")), 2)
	assert_eq(gb.room_boxes().size(), 1, "dragged, not added")


func test_a_gizmo_killed_mid_drag_leaves_the_box() -> void:
	await _boot(4, "sandbox")
	await _room()
	game.greybox.active = false
	var g := await _foe("gizmo", StageRoom.middle())
	g.set_meta(EnemyCommon.SLEEP_META, 0.0)
	g.set(&"_next", 0.0)
	await wait_physics_frames(4)
	g.queue_free()
	await wait_physics_frames(120)
	assert_eq(game.greybox.room_boxes().size(), 0)


func test_a_drizzle_floats_over_the_player_and_rains_down() -> void:
	await _boot(5, "cloud")
	await _room()
	var at := StageRoom.middle()
	game.player.global_position = at + Vector2(0, 150)
	var d := await _foe("drizzle", at + Vector2(200, 100))
	d.set_meta(EnemyCommon.SLEEP_META, 0.0)
	var down := 0
	for i in 260:
		await wait_physics_frames(1)
		for s in get_tree().get_nodes_in_group(&"enemy_projectile"):
			if (s.get(&"velocity") as Vector2).normalized().dot(Vector2.DOWN) > 0.99:
				down += 1
	assert_lt(absf(d.global_position.x - game.player.global_position.x), 30.0, "over the player")
	assert_lt(d.global_position.y, game.player.global_position.y - 100.0)
	assert_gt(int(d.get(&"drops")), 0)
	assert_gt(down, 0, "its shots fall straight down")


func test_an_uplink_shot_lands_on_the_player_even_in_a_bank() -> void:
	await _boot(5, "cloud")
	await _room()
	var drift := game.drift
	var spot := drift.centre(0) if not drift.banks.is_empty() else StageRoom.middle()
	var u := await _foe("uplink", HeapFoe.inside(spot + Vector2(300, 0)))
	u.set_meta(EnemyCommon.SLEEP_META, 0.0)
	u.set(&"_next", 0.0)
	RunState.invincible = false
	var before := _hp()
	for i in int(KernelFoe.ktell(Tuning.cloud_uplink_tell) * 60.0) + 12:
		game.player.global_position = drift.centre(0) if not drift.banks.is_empty() else spot
		await wait_physics_frames(1)
	RunState.invincible = true
	assert_eq(int(u.get(&"sent")), 1)
	assert_eq(int(u.get(&"landed")), 1, "hidden in a bank and hit all the same")
	assert_lt(_hp(), before)
