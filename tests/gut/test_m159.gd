extends GutTest
## M159 (mockup v60, owner 2026-12-18): stages that stand in a slot of the run. The pick (half and
## half by the run's seed, no stream draw), the look (Stage.look, the room view's biome), the dev boot.
## M159a SANDBOX (THE RASTER's slot) and its GREYBOX: boxes marked, dropped, solid for the stage.
## All fail before M159 (no StageVariants, no SandboxDrops).

const TEST_LOG := "user://test_m159_card.jsonl"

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


func _clear_foes() -> void:
	for e in get_tree().get_nodes_in_group(&"enemy"):
		e.queue_free()
	for s in get_tree().get_nodes_in_group(&"enemy_projectile"):
		s.queue_free()


## The first normal room of the shown stage, entered (its fight on).
func _normal_room() -> StageRoom:
	for r in game.stage.rooms:
		if r.kind == StageRoom.NORMAL and not r.cleared:
			game.enter_room(r.index, String(r.doors.keys()[0]))
			return r
	return null


func test_the_pick_is_half_and_half_by_seed_and_the_same_each_time() -> void:
	var on := 0
	for s in range(1, 201):
		var v := StageVariants.pick(s, 4)
		assert_eq(v, StageVariants.pick(s, 4), "the same seed, the same pick")
		assert_true(v == "" or v == "sandbox")
		if v != "":
			on += 1
	assert_between(on, 70, 130, "about half of 200 seeds play SANDBOX: %d" % on)
	for slot in [0, 3, 6]:
		assert_eq(StageVariants.pick(5, slot), "", "slot %d has no variant" % slot)
	for slot: int in StageVariants.OF:
		var v := String(StageVariants.OF[slot])
		if not v in StageVariants.BUILT:
			for s in range(1, 40):
				assert_eq(StageVariants.pick(s, slot), "", "%s is not built: the original plays" % v)


func test_the_pick_draws_on_no_stream_and_the_layout_text_ignores_it() -> void:
	var states: Array = []
	for k: StringName in [&"director_rng", &"gameplay_rng", &"loot_rng", &"pick_rng"]:
		states.append((RunState.get(k) as RandomNumberGenerator).state)
	for s in 50:
		StageVariants.pick(s, 4)
	var i := 0
	for k: StringName in [&"director_rng", &"gameplay_rng", &"loot_rng", &"pick_rng"]:
		assert_eq((RunState.get(k) as RandomNumberGenerator).state, states[i], "%s untouched" % k)
		i += 1
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var st := StageGen.generate(rng, -1, 4)
	var before := st.text()
	st.variant = "sandbox"
	assert_eq(st.text(), before, "the generator's digest does not see the variant")
	assert_eq(st.look(), "sandbox")
	st.variant = ""
	assert_eq(st.look(), "raster")


func test_a_dev_boot_plays_the_variant_asked_and_only_in_its_slot() -> void:
	await _boot(4, "sandbox")
	assert_eq(game.stage.variant, "sandbox")
	assert_eq(game.room_view.biome, "sandbox", "the room view wears SANDBOX")
	assert_eq(game.stage.biome, "raster", "the slot is still THE RASTER's (its foes, its events)")
	assert_not_null(game.greybox, "GREYBOX runs in SANDBOX")
	assert_eq(game.variant_for(5, null), StageVariants.pick(RunState.run_seed, 5), "after the boot, the seed picks again")


func test_a_dev_boot_variant_of_another_slot_is_not_played() -> void:
	await _boot(5, "sandbox")
	assert_eq(game.stage.variant, "", "SANDBOX is not THE NETWORK's variant")
	assert_eq(game.room_view.biome, "network")


func test_a_dev_boot_without_a_variant_plays_the_original() -> void:
	await _boot(4, "")
	assert_eq(game.stage.variant, "")
	assert_eq(game.room_view.biome, "raster")
	assert_null(game.greybox)


func test_greybox_marks_a_spot_then_drops_a_solid_box_there() -> void:
	await _boot(4, "sandbox")
	var r := _normal_room()   # its foes stay (the fight is what runs the drops; the player cannot die)
	assert_not_null(r)
	await wait_physics_frames(2)
	var gb := game.greybox
	assert_true(gb.active, "a normal room's fight runs the drops")
	var lead := Tuning.sandbox_drop_lead
	gb.left = 0.05
	await wait_physics_frames(6)
	assert_ne(gb.spot.size, Vector2i.ZERO, "a spot is marked a while before the box")
	var q := gb.spot
	assert_eq(gb.drops, 0, "not yet landed")
	gb.left = 0.05
	await wait_physics_frames(6)
	assert_eq(gb.drops, 1)
	assert_true(q in gb.room_boxes(), "it landed on the marked spot")
	await wait_physics_frames(2)
	var c := SandboxDrops.world_rect(q).get_center()
	var hit := game.get_world_2d().direct_space_state.intersect_point(_point(c))
	assert_false(hit.is_empty(), "the box is a wall (bodies, shots, sight)")
	assert_true(lead > 0.0)


func _point(at: Vector2) -> PhysicsPointQueryParameters2D:
	var q := PhysicsPointQueryParameters2D.new()
	q.position = at
	q.collision_mask = Tuning.LAYER_WORLD
	return q


func test_spots_stay_off_the_lanes_and_clear_of_blocks_props_and_boxes() -> void:
	await _boot(4, "sandbox")
	var r := _normal_room()
	await wait_physics_frames(2)
	var gb := game.greybox
	var lc := StageGen.lane_cols()
	var lr := StageGen.lane_rows()
	var spots := gb.spots()
	assert_gt(spots.size(), 0)
	for q in spots:
		assert_false(q.position.x + q.size.x > lc.x and q.position.x < lc.y, "off the n-s lane: %s" % q)
		assert_false(q.position.y + q.size.y > lr.x and q.position.y < lr.y, "off the w-e lane: %s" % q)
		for b: Array in r.blocks:
			assert_false(Rect2i(b[0], b[1], b[2], b[3]).grow(1).intersects(q), "a tile clear of a block")
	gb.land(spots[0])
	for q in gb.spots():
		assert_false(spots[0].grow(1).intersects(q), "a tile clear of a landed box")


func test_a_box_crushes_the_player_and_pushes_them_out() -> void:
	await _boot(4, "sandbox")
	_clear_foes()
	_normal_room()
	await wait_physics_frames(2)
	_clear_foes()
	RunState.invincible = false
	RunState.set(&"_grace_until", -1.0)   # the room's entry grace
	var gb := game.greybox
	var q: Rect2i = gb.spots()[0]
	var area := SandboxDrops.world_rect(q)
	game.player.global_position = area.get_center()
	var hp := Component.find(game.player, Health) as Health
	var was := hp.hp()
	gb.land(q)
	assert_eq(gb.crushed, 1)
	assert_lt(hp.hp(), was, "one heart")
	assert_false(area.has_point(game.player.global_position), "out from under it")


func test_the_boxes_stay_with_the_room_and_stop_with_the_fight() -> void:
	await _boot(4, "sandbox")
	_clear_foes()
	var r := _normal_room()
	await wait_physics_frames(2)
	var gb := game.greybox
	var q: Rect2i = gb.spots()[0]
	gb.land(q)
	gb.stop()
	assert_false(gb.active)
	assert_eq(gb.spot.size, Vector2i.ZERO)
	game.enter_room(game.stage.start, "")
	await wait_physics_frames(2)
	assert_eq(gb.room_boxes().size(), 0, "another room, its own boxes")
	game.enter_room(r.index, String(r.doors.keys()[0]))
	await wait_physics_frames(2)
	assert_true(q in gb.room_boxes(), "the box is still there")


func test_no_drops_outside_a_normal_fight() -> void:
	await _boot(4, "sandbox")
	game.dev_room(StageRoom.ELITE)
	await wait_physics_frames(2)
	assert_false(game.greybox.active, "not in the elite's room")
	game.enter_room(game.stage.start, "")
	await wait_physics_frames(2)
	assert_false(game.greybox.active, "not in the start room")


# --- M159b THE CLOUD and DRIFT ----------------------------------------------------------------

func test_the_cloud_stands_in_the_networks_slot_half_and_half() -> void:
	var on := 0
	for s in range(1, 201):
		if StageVariants.pick(s, 5) == "cloud":
			on += 1
	assert_between(on, 70, 130, "about half of 200 seeds play THE CLOUD: %d" % on)


func test_a_cloud_boot_wears_the_cloud_and_runs_drift() -> void:
	await _boot(5, "cloud")
	assert_eq(game.stage.variant, "cloud")
	assert_eq(game.room_view.biome, "cloud")
	assert_eq(game.stage.biome, "network")
	assert_not_null(game.drift)
	assert_null(game.greybox)
	assert_eq(game.drift.banks.size(), Tuning.cloud_banks, "the start room has its banks")


func test_a_bank_drifts_and_wraps_round() -> void:
	await _boot(5, "cloud")
	var d := game.drift
	var a := d.centre(0)
	await wait_physics_frames(30)
	var b := d.centre(0)
	assert_ne(a.x, b.x, "it drifts")
	assert_eq(a.y, b.y, "along its row")
	var fr := StageRoom.floor_rect()
	d.set(&"_from", RunState.game_time - 1000.0)
	var c := d.centre(0)
	assert_between(c.x, fr.position.x - CloudDrift.HALF.x * CloudDrift.PX - 1.0, fr.end.x + CloudDrift.HALF.x * CloudDrift.PX + 1.0, "it wraps round, never leaves the room for good")


func test_a_bank_breaks_sight_both_ways() -> void:
	await _boot(5, "cloud")
	var d := game.drift
	var c := d.centre(0)
	var left := c - Vector2(CloudDrift.HALF.x * CloudDrift.PX + 60.0, 0)
	var right := c + Vector2(CloudDrift.HALF.x * CloudDrift.PX + 60.0, 0)
	assert_true(d.cuts(left, right), "across the bank")
	assert_true(d.cuts(right, left), "both ways")
	assert_true(d.cuts(c, right), "from inside it")
	assert_true(d.inside(c))
	var above := c - Vector2(0, CloudDrift.HALF.y * CloudDrift.PX + 80.0)
	assert_false(d.cuts(above + Vector2(-300, 0), above + Vector2(300, 0)) and not d.inside(above), "a line clear of it is seen")
	var clip := d.clip(left, right)
	assert_lt(clip.distance_to(left), left.distance_to(c), "a ray stops at the bank's edge")


func test_a_sniper_cannot_see_the_player_in_a_bank() -> void:
	await _boot(5, "cloud")
	for e in get_tree().get_nodes_in_group(&"enemy"):
		e.queue_free()
	await wait_physics_frames(2)
	var d := game.drift
	d.set(&"_from", RunState.game_time)
	var c := d.centre(0)
	var foe := CardFoes.spawn("reroute", c + Vector2(CloudDrift.HALF.x * CloudDrift.PX + 200.0, 0), 5) as KernelFoe
	await wait_physics_frames(2)
	assert_false(foe.in_sight(foe.global_position, c), "the bank hides the player")
	var clear := c + Vector2(0, CloudDrift.HALF.y * CloudDrift.PX + 140.0)
	assert_eq(foe.in_sight(foe.global_position, clear), not d.cuts(foe.global_position, clear), "outside the banks, as before")


func test_no_banks_in_the_boss_arena() -> void:
	await _boot(5, "cloud")
	game.dev_room("boss")
	await wait_physics_frames(2)
	# M164: the arena has none of its own; NIMBUS brings its two (test_m164). Without the boss: none.
	for e in get_tree().get_nodes_in_group(&"enemy"):
		e.queue_free()
	game.drift.enter(game.room())
	assert_eq(game.drift.banks.size(), 0)


func test_the_player_draws_over_the_banks() -> void:
	await _boot(5, "cloud")
	await wait_physics_frames(2)
	assert_gt(game.player.z_index, game.drift.z_index, "you always read yourself")


# --- M159c POWER SUPPLY and ARC ---------------------------------------------------------------

func test_a_psu_boot_wears_the_supply_and_runs_arc() -> void:
	await _boot(1, "psu")
	assert_eq(game.stage.variant, "psu")
	assert_eq(game.room_view.biome, "psu")
	assert_eq(game.stage.biome, "", "its gameplay is THE BOARD's")
	assert_not_null(game.arcs)
	assert_null(game.drift)
	assert_eq(game.arcs.caps.size(), 0, "no capacitors in the start room")


func test_capacitor_pairs_stand_off_the_lanes_and_clear_of_blocks() -> void:
	await _boot(1, "psu")
	var lc := StageGen.lane_cols()
	var lr := StageGen.lane_rows()
	var n := 0
	for r in game.stage.rooms:
		var caps := PsuArcs.place(r)
		if r.kind != StageRoom.NORMAL and r.kind != StageRoom.ELITE:   # M162: THE BREAKER's room has them too
			assert_eq(caps.size(), 0, "only fight rooms")
			continue
		assert_eq(caps.size() % 2, 0, "in pairs")
		n += caps.size() / 2
		for c in caps:
			var t := Vector2i((c / Tuning.TILE).floor())
			assert_false(t.x >= lc.x and t.x < lc.y, "off the lane columns")
			assert_false(t.y >= lr.x and t.y < lr.y, "off the lane rows")
			for q: Array in r.blocks:
				assert_false(Rect2i(int(q[0]), int(q[1]), int(q[2]), int(q[3])).has_point(t), "not on a block")
		assert_eq(PsuArcs.place(r), caps, "the same each time (the room's salt)")
	assert_gt(n, 0, "the stage has some")


func _arc_room() -> StageRoom:
	for r in game.stage.rooms:
		if r.kind == StageRoom.NORMAL and PsuArcs.place(r).size() >= 2:
			game.enter_room(r.index, String(r.doors.keys()[0]))
			return r
	return null


func test_a_pair_charges_then_its_arc_hurts_the_player_on_it_once() -> void:
	await _boot(1, "psu")
	var r := _arc_room()   # its foes stay (the fight is what runs the arcs)
	assert_not_null(r)
	await wait_physics_frames(2)
	var a := game.arcs
	assert_true(a.active)
	RunState.invincible = false
	RunState.set(&"_grace_until", -1.0)
	var mid := (a.top(0) + a.top(1)) / 2.0
	game.player.global_position = mid
	a.left[0] = 0.02
	await wait_physics_frames(3)
	assert_eq(a.state[0], PsuArcs.Arc.CHARGE, "it charges first (the tell)")
	assert_eq(a.hurt, 0, "the tell hurts no one")
	var hp := (Component.find(game.player, Health) as Health).hp()
	game.player.global_position = mid
	a.left[0] = 0.02
	await wait_physics_frames(3)
	game.player.global_position = mid
	await wait_physics_frames(6)
	assert_eq(a.arcs, 1, "it snapped")
	assert_gte(a.hurt, 1, "the player on it (once)")
	assert_eq((Component.find(game.player, Health) as Health).hp(), hp - Tuning.psu_arc_damage)


func test_an_arc_hurts_an_enemy_on_it() -> void:
	await _boot(1, "psu")
	_arc_room()
	await wait_physics_frames(2)
	var a := game.arcs
	game.player.global_position = a.top(0) + Vector2(0, 200)
	var foe := CardFoes.spawn("beetle", (a.top(0) + a.top(1)) / 2.0, 1) as Node2D
	await wait_physics_frames(1)
	var hp := Component.find(foe, Health) as Health
	var before := hp.hp()
	a.state[0] = PsuArcs.Arc.CHARGE
	a.left[0] = 0.0
	foe.global_position = (a.top(0) + a.top(1)) / 2.0
	await wait_physics_frames(2)
	assert_true(not is_instance_valid(foe) or hp.hp() < before, "the arc hurts an enemy too")


func test_a_shot_bursts_a_capacitor_and_its_pair_never_arcs_again() -> void:
	await _boot(1, "psu")
	var r := _arc_room()
	await wait_physics_frames(2)
	var a := game.arcs
	assert_false(a.on_wall_hit(a.caps[0] - Vector2(0, 10), false), "an enemy's shot does not")
	assert_true(a.on_wall_hit(a.caps[0] - Vector2(0, 10), true), "a player's shot does")
	assert_true(a.is_burst(0))
	assert_false(a.pair_live(0))
	a.left[0] = 0.0
	await wait_physics_frames(4)
	assert_eq(a.state[0], PsuArcs.Arc.CALM, "a burst pair stays calm")
	await wait_physics_frames(2)
	var hit := game.get_world_2d().direct_space_state.intersect_point(_point(a.caps[0] - Vector2(0, PsuArcs.BODY.y / 2.0)))
	assert_true(hit.is_empty(), "no wall left where it stood")
	# Back in the room later: still burst.
	game.enter_room(game.stage.start, "")
	await wait_physics_frames(2)
	game.enter_room(r.index, String(r.doors.keys()[0]))
	await wait_physics_frames(2)
	assert_true(game.arcs.is_burst(0), "burst for the stage")


func test_a_blast_bursts_the_capacitors_in_it() -> void:
	await _boot(1, "psu")
	_arc_room()
	await wait_physics_frames(2)
	var a := game.arcs
	a.on_blast(a.caps[1], 30.0)
	assert_true(a.is_burst(1))


func test_the_arcs_stop_with_the_fight() -> void:
	await _boot(1, "psu")
	_arc_room()
	await wait_physics_frames(2)
	var a := game.arcs
	a.stop()
	a.left[0] = 0.0
	await wait_physics_frames(4)
	assert_false(a.active)
	assert_eq(a.arcs, 0, "no arc once the fight is over")


# --- M159d RECYCLE BIN and RESTORE ------------------------------------------------------------

func test_a_bin_boot_wears_the_bin_and_runs_restore() -> void:
	await _boot(2, "bin")
	assert_eq(game.stage.variant, "bin")
	assert_eq(game.room_view.biome, "bin")
	assert_eq(game.stage.biome, "heap", "its gameplay is THE HEAP's")
	assert_not_null(game.restore)
	assert_null(game.arcs)


func _one_foe() -> Node2D:
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if e.has_meta(BinRestore.ID_META):
			return e as Node2D
	return null


func _kill(foe: Node2D) -> void:
	(Component.find(foe, Health) as Health).take(DamageInfo.make(999.0, &"projectile", &"player", foe.global_position))
	await wait_physics_frames(2)


func test_a_kill_leaves_a_file_that_restores_its_enemy() -> void:
	await _boot(2, "bin")
	_normal_room()
	await wait_physics_frames(3)
	var rs := game.restore
	assert_true(rs.active)
	var foe := _one_foe()
	assert_not_null(foe, "the room's spawns carry their id")
	var id := String(foe.get_meta(BinRestore.ID_META))
	game.player.global_position = StageRoom.floor_rect().position + Vector2(30, 30)
	foe.global_position = StageRoom.middle()
	await wait_physics_frames(1)
	await _kill(foe)
	assert_eq(rs.pending(), 1, "its deleted file")
	rs.files[0]["left"] = 0.02
	await wait_physics_frames(3)
	assert_eq(rs.restored, 1, "back")
	assert_eq(rs.pending(), 0)
	await wait_physics_frames(2)
	var back: Node2D = null
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if e.has_meta(BinRestore.RESTORED):
			back = e
	assert_not_null(back)
	assert_eq(String(back.get_meta(BinRestore.ID_META)), id, "the same kind")
	await _kill(back)
	assert_eq(rs.pending(), 0, "a restored enemy leaves no file")


func test_walking_over_a_file_shreds_it_for_bits() -> void:
	await _boot(2, "bin")
	_normal_room()
	await wait_physics_frames(3)
	var rs := game.restore
	var foe := _one_foe()
	game.player.global_position = StageRoom.floor_rect().position + Vector2(30, 30)
	foe.global_position = StageRoom.middle()
	await wait_physics_frames(1)
	await _kill(foe)
	assert_eq(rs.pending(), 1)
	var serial := int(game.get(&"_serial"))
	game.player.global_position = rs.files[0]["at"]
	await wait_physics_frames(3)
	assert_eq(rs.shredded, 1)
	assert_eq(rs.pending(), 0)
	assert_eq(rs.restored, 0, "shredded, it never comes back")
	assert_eq(int(game.get(&"_serial")), serial + Tuning.bin_shred_bits, "it drops bits")


func test_the_room_is_not_clear_while_a_file_waits() -> void:
	await _boot(2, "bin")
	var r := _normal_room()
	await wait_physics_frames(3)
	var rs := game.restore
	game.player.global_position = StageRoom.floor_rect().position + Vector2(30, 30)
	var foes := get_tree().get_nodes_in_group(&"enemy")
	for e in foes:
		(e as Node2D).global_position = StageRoom.middle()
	await wait_physics_frames(1)
	for e in foes:
		if is_instance_valid(e):
			(Component.find(e, Health) as Health).take(DamageInfo.make(999.0, &"projectile", &"player", StageRoom.middle()))
	await wait_physics_frames(4)
	assert_gt(rs.pending(), 0)
	assert_eq(game.enemies_left(), 0)
	assert_false(r.cleared, "a file still waits")
	game.player.global_position = rs.files[0]["at"]
	for f in rs.files:
		f["at"] = rs.files[0]["at"]
	await wait_physics_frames(4)
	assert_eq(rs.pending(), 0)
	assert_true(r.cleared, "all shredded: clear")
	assert_false(rs.active, "RESTORE stops with the fight")


func test_no_files_past_the_cap_or_outside_a_normal_fight() -> void:
	await _boot(2, "bin")
	var rs := game.restore
	assert_false(rs.active, "the start room")
	game.dev_room(StageRoom.ELITE)
	await wait_physics_frames(3)
	assert_true(rs.active, "M162: UNDELETE's room runs RESTORE too")
	_normal_room()
	await wait_physics_frames(3)
	var fake := Node2D.new()
	fake.set_meta(BinRestore.ID_META, "racer")
	for i in Tuning.bin_files_max + 2:
		rs.on_kill(fake, StageRoom.middle())
	assert_eq(rs.pending(), Tuning.bin_files_max)
	fake.free()
