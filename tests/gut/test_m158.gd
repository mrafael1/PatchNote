extends GutTest
## M158 (mockup v58, owner 2026-12-18: "I like the 3"; a room can hold only snipers, no minimum or
## maximum; their shots break cover; the static ones come back in SOURCE): the three snipers.
## M158a RAYTRACER: a static lens in RASTER that charges with the player in sight, locks, fires
## one fast fragment down its ray. All fail before M158a (no such kind).

const TEST_LOG := "user://test_m158_card.jsonl"

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null


func _boot(stage_no: int) -> void:
	CardGame.next_seed = 7
	CardGame.next_stage_no = stage_no
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true
	for e in get_tree().get_nodes_in_group(&"enemy"):
		e.queue_free()
	for s in get_tree().get_nodes_in_group(&"enemy_projectile"):
		s.queue_free()
	await wait_physics_frames(3)


func _snipes() -> int:
	var n := 0
	for s in get_tree().get_nodes_in_group(&"enemy_projectile"):
		if Sniper.is_snipe(s):
			n += 1
	return n


func test_the_raytracer_joins_rasters_kinds_and_stands_by_a_wall() -> void:
	assert_true("raytracer" in RasterPlan.KINDS, "a RASTER kind (so SOURCE and NETWORK draw it too)")
	assert_false("raytracer" in RasterPlan.ONE_EACH or "raytracer" in RasterPlan.TWO_EACH, "no cap a room")
	assert_true(RasterFoes.has("raytracer"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 40:
		var c := Sniper.pick("raytracer", rng)
		var by_wall := c.x == 3 or c.x == StageRoom.cols - 4 or c.y == 4 or c.y == StageRoom.rows - 4
		assert_true(by_wall, "by a wall: %s" % c)


func test_the_raytracer_charges_locks_and_fires_one_snipe() -> void:
	await _boot(4)
	var fr := StageRoom.floor_rect()
	var ray := CardFoes.spawn("raytracer", fr.position + fr.size * Vector2(0.8, 0.5), 4) as Node2D
	assert_not_null(ray)
	var p := game.player
	p.global_position = fr.position + fr.size * Vector2(0.35, 0.5)
	var start := ray.global_position
	var locked := false
	var lock_dir := Vector2.ZERO
	for f in int((Tuning.raster_raytracer_charge + 1.0) * 60.0):
		await wait_physics_frames(1)
		if int(ray.get(&"ray")) == 1:
			locked = true
			lock_dir = ray.get(&"lock_dir")
			break
	assert_true(locked, "the charge fills with the player in sight: LOCK")
	assert_eq(int(ray.get(&"shots")), 0, "nothing flies while the red ray holds")
	assert_gt(lock_dir.dot((p.global_position - ray.call(&"lens")).normalized()), 0.98, "locked on where the player stood")
	assert_eq((ray.call(&"sniper_marks") as Array)[0]["lock"], true, "the ray shows red")
	for f in int((KernelFoe.ktell(Tuning.raster_raytracer_lock) + 0.2) * 60.0):
		await wait_physics_frames(1)
		if int(ray.get(&"shots")) > 0:
			break
	assert_eq(int(ray.get(&"shots")), 1, "one shot down the ray")
	assert_eq(_snipes(), 1, "a sniper's shot (it breaks cover)")
	assert_eq(ray.global_position, start, "it never moves")


func test_out_of_range_the_charge_stays_empty() -> void:
	await _boot(4)
	var fr := StageRoom.floor_rect()
	var ray := CardFoes.spawn("raytracer", Vector2(fr.position.x + 60.0, fr.get_center().y), 4) as Node2D
	game.player.global_position = ray.global_position + Vector2(Tuning.raster_raytracer_range + 60.0, 0)
	for f in 90:
		await wait_physics_frames(1)
	assert_eq(float(ray.get(&"charge")), 0.0, "no sight, no charge")
	assert_eq(int(ray.get(&"shots")), 0)


func test_a_snipe_breaks_the_prop_it_stops_on() -> void:
	await _boot(4)
	var r := game.room()
	if r.props.is_empty():
		r.props.append(["crate", 200, 120])
	var at := r.prop_rect(0).get_center()
	game.call(&"_cover_hit", at, false)
	assert_false(0 in r.broken, "a plain shot chips it")
	game.call(&"_cover_hit", at, true)
	assert_true(0 in r.broken, "a sniper's shot breaks it")
