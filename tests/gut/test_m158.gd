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


# --- M158b PORT SCANNER ------------------------------------------------------------------------

func test_the_snipers_join_networks_kinds_with_their_own_spots() -> void:
	for id: String in ["scanner", "reroute"]:
		assert_true(id in NetworkPlan.KINDS, "%s: a NETWORK kind (SOURCE draws it too)" % id)
		assert_false(id in NetworkPlan.ONE_EACH or id in NetworkPlan.TWO_EACH, "no cap a room")
	assert_eq(NetworkPlan.relay_rows(StageRoom.rows), KitNetwork.tray_rows(StageRoom.rows), "the relays' rows are the trays'")
	assert_eq(NetworkPlan.relay_cols(StageRoom.cols), KitNetwork.tray_cols(StageRoom.cols), "the relays' columns are the trays'")
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in 20:
		assert_eq(Sniper.pick("scanner", rng).y, 3, "the scanner: the north row")
		var c := Sniper.pick("reroute", rng)
		assert_true(c.x in NetworkPlan.relay_cols(StageRoom.cols) and c.y in NetworkPlan.relay_rows(StageRoom.rows), "the relay: a crossing")


func test_the_scanner_sweeps_opens_on_the_player_and_bursts_where_they_stood() -> void:
	await _boot(5)
	var fr := StageRoom.floor_rect()
	var sc := CardFoes.spawn("scanner", Vector2(fr.get_center().x, fr.position.y + 60.0), 5) as Node2D
	assert_not_null(sc)
	var p := game.player
	p.global_position = Vector2(fr.position.x + 40.0, fr.end.y - 40.0)   # out of its swing at first
	var a0 := float(sc.get(&"angle"))
	for f in 30:
		await wait_physics_frames(1)
	assert_ne(float(sc.get(&"angle")), a0, "the cone sweeps")
	assert_eq(int(sc.get(&"scan")), 0)
	p.global_position = sc.call(&"eye") + Vector2.from_angle(float(sc.get(&"angle"))) * 300.0
	var spot := p.global_position
	await wait_physics_frames(2)
	assert_eq(int(sc.get(&"scan")), 1, "found in the cone: PORT OPEN")
	assert_eq(sc.get(&"target"), spot, "the reticle closes on where the player stood")
	p.global_position = spot + Vector2(160, 0)
	for f in int((KernelFoe.ktell(Tuning.network_scanner_lock) + 0.6) * 60.0):
		await wait_physics_frames(1)
		if int(sc.get(&"rings")) >= Tuning.network_scanner_rings:
			break
	assert_eq(int(sc.get(&"rings")), Tuning.network_scanner_rings, "the burst")
	assert_eq(_snipes(), Tuning.network_scanner_rings, "sniper shots")
	await wait_physics_frames(2)
	assert_eq(int(sc.get(&"scan")), 3, "then the cone goes dark")
	assert_eq((sc.call(&"sniper_marks") as Array).size(), 0, "no cone while it cools")


# --- M158c REROUTE -----------------------------------------------------------------------------

func test_the_relay_stands_on_a_crossing_fires_then_hops_far_from_the_player() -> void:
	await _boot(5)
	var fr := StageRoom.floor_rect()
	var re := CardFoes.spawn("reroute", fr.position + fr.size * Vector2(0.3, 0.3), 5) as Node2D
	assert_not_null(re)
	await wait_physics_frames(2)
	var crossings: Array = re.call(&"crossings")
	assert_true(re.global_position in crossings, "snapped onto a crossing")
	var p := game.player
	p.global_position = re.global_position + Vector2(Tuning.network_reroute_near + 200.0, 60.0)
	for f in int((Tuning.network_reroute_rest + KernelFoe.ktell(Tuning.network_reroute_charge) + 0.5) * 60.0):
		await wait_physics_frames(1)
		if int(re.get(&"shots")) > 0:
			break
	assert_eq(int(re.get(&"shots")), 1, "one shot after its charge")
	assert_eq(int(re.get(&"hops")), 1, "then it hops")
	for f in 120:
		await wait_physics_frames(1)
		if int(re.get(&"hop")) != 1:
			break
	var far: Vector2 = re.global_position
	assert_true(far in crossings, "onto another crossing")
	for c: Vector2 in crossings:
		assert_true(c.distance_to(p.global_position) <= far.distance_to(p.global_position) + 0.5, "the one furthest from the player")
	assert_eq(int(re.get(&"hop")), 2, "REROUTING: no shot for a moment")


func test_the_relay_hops_early_when_the_player_closes_in() -> void:
	await _boot(5)
	var fr := StageRoom.floor_rect()
	var re := CardFoes.spawn("reroute", fr.position + fr.size * Vector2(0.3, 0.3), 5) as Node2D
	for f in int((Tuning.network_reroute_rest + 0.1) * 60.0):
		await wait_physics_frames(1)
	game.player.global_position = re.global_position + Vector2(40, 0)
	await wait_physics_frames(2)
	assert_eq(int(re.get(&"hops")), 1, "too close: it hops")
	assert_eq(int(re.get(&"shots")), 0, "without a shot")
