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
	assert_eq(game.variant_for(5, null), "", "the dev boot's variant is its own slot's only")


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
