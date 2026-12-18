extends GutTest
## M162 (mockup v61): the four M159 stages have an elite of their own: the virus elite's walk, ring
## and key card, a look of its own, and one more attack that uses its stage's hazard. The original
## stages keep their elites.

const TEST_LOG := "user://test_m162_card.jsonl"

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


## The stage's elite, in its room (the fight on); its adds and their shots removed.
func _elite() -> Node2D:
	game.dev_room(StageRoom.ELITE)
	await wait_physics_frames(4)
	var elite: Node2D = null
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if e.get(&"card_elite") == true:
			elite = e
		else:
			e.queue_free()
	await wait_physics_frames(2)
	return elite


## Runs until `elite`'s special has fired once more (its tell included). False on a timeout.
func _special(elite: Node2D) -> bool:
	var before := int(elite.get(&"specials"))
	elite.set(&"burst", 0)
	elite.set(&"_next", 99.0)      # no ring in the way
	elite.set(&"_sp_next", 0.0)
	for i in 240:
		await wait_physics_frames(1)
		if int(elite.get(&"specials")) > before:
			return true
	return false


## Runs until `elite`'s special tell has started (it sleeps a moment after its spawn). False on a timeout.
func _telling(elite: Node2D) -> bool:
	elite.set(&"_next", 99.0)
	elite.set(&"_sp_next", 0.0)
	for i in 180:
		await wait_physics_frames(1)
		if elite.get(&"special") == true:
			return true
	return false


func test_each_variant_has_its_own_elite_and_the_originals_keep_theirs() -> void:
	await _boot(1, "")
	var looks := {"psu": [1, "breaker"], "bin": [2, "undelete"], "sandbox": [4, "noclip"], "cloud": [5, "thunder"]}
	for v: String in looks:
		assert_eq(KitArt.frames(String(looks[v][1])), 3, "%s has its three frames" % looks[v][1])
		assert_gt(KitArt.sprite(String(looks[v][1]), 2).count(), 200, "%s is drawn" % looks[v][1])
		var foe := CardFoes.spawn(StageRoom.ELITE, Vector2(400, 400), int(looks[v][0]), v)
		assert_not_null(foe, v)
		if foe == null:
			continue
		assert_eq(CardFoes.look_of(foe), String(looks[v][1]))
		assert_true(foe.get(&"card_elite") == true, "%s keeps the boss key card" % v)
		foe.queue_free()
	var mitm := CardFoes.spawn(StageRoom.ELITE, Vector2(400, 400), 5, "")
	assert_eq(CardFoes.look_of(mitm), "mitm", "THE NETWORK keeps MAN-IN-THE-MIDDLE")
	mitm.queue_free()
	var noclip := CardFoes.spawn(StageRoom.ELITE, Vector2(400, 400), 4, "sandbox")
	await wait_physics_frames(3)
	assert_almost_eq((Component.find(noclip, Health) as Health).base_max_hp, Tuning.sandbox_noclip_hp, 0.01, "its slot's elite's HP")
	noclip.queue_free()


func test_the_breaker_charges_every_pair_at_once() -> void:
	await _boot(1, "psu")
	var elite := await _elite()
	assert_eq(CardFoes.look_of(elite), "breaker")
	var arcs := game.arcs
	assert_true(arcs.active, "ARC runs in its room")
	assert_gt(arcs.pairs(), 0, "its room has capacitors")
	for p in arcs.pairs():
		arcs.state[p] = PsuArcs.Arc.CALM
		arcs.left[p] = 60.0
	assert_true(await _special(elite), "the lever dropped")
	for p in arcs.pairs():
		assert_eq(arcs.state[p], PsuArcs.Arc.CHARGE, "pair %d charges" % p)
	assert_true(elite.get(&"psu_immune") == true, "its own arcs pass it")


func test_the_breaker_waits_when_no_pair_is_calm() -> void:
	await _boot(1, "psu")
	var elite := await _elite()
	for i in game.arcs.caps.size():
		game.arcs.burst_cap(i)
	elite.set(&"_next", 99.0)
	elite.set(&"_sp_next", 0.0)
	await wait_physics_frames(30)
	assert_false(elite.get(&"special"), "nothing to charge: no lever")
	assert_eq(int(elite.get(&"specials")), 0)


func test_undelete_restores_every_file_at_once() -> void:
	await _boot(2, "bin")
	var elite := await _elite()
	assert_eq(CardFoes.look_of(elite), "undelete")
	var rs := game.restore
	assert_true(rs.active, "RESTORE runs in its room")
	assert_false(elite.call(&"_can_special"), "no file: nothing to restore")
	var fake := Node2D.new()
	fake.set_meta(BinRestore.ID_META, "beetle")
	var far := game.player.global_position + Vector2(260, 0)
	rs.on_kill(fake, far)
	rs.on_kill(fake, far + Vector2(0, 90))
	fake.free()
	assert_eq(rs.pending(), 2)
	assert_true(await _special(elite), "it told and fired")
	await wait_physics_frames(3)
	assert_eq(rs.restored, 2, "both came back well before their %d s" % int(Tuning.bin_restore_s))
	assert_eq(rs.pending(), 0)


func test_undelete_draws_a_line_to_each_file_while_it_tells() -> void:
	await _boot(2, "bin")
	var elite := await _elite()
	var fake := Node2D.new()
	fake.set_meta(BinRestore.ID_META, "beetle")
	game.restore.on_kill(fake, game.player.global_position + Vector2(260, 0))
	fake.free()
	assert_true(await _telling(elite), "the tell runs")
	assert_eq((elite.call(&"heap_marks") as Array).size(), 1)


func test_noclip_floats_through_walls_and_its_fan_passes_cover() -> void:
	await _boot(4, "sandbox")
	var elite := await _elite()
	assert_eq(CardFoes.look_of(elite), "noclip")
	assert_eq((elite as CharacterBody2D).collision_mask, 0, "no collision with the world")
	for s in get_tree().get_nodes_in_group(&"enemy_projectile"):
		s.queue_free()
	await wait_physics_frames(2)
	assert_true(await _special(elite), "it told and fired")
	var fan := 0
	for s in get_tree().get_nodes_in_group(&"enemy_projectile"):
		if s.has_meta(CardFoes.NOCLIP):
			fan += 1
	assert_eq(fan, Tuning.sandbox_noclip_fan, "the fan's shots pass cover")


func test_a_noclip_shot_passes_a_wall_and_ends_off_the_floor() -> void:
	await _boot(4, "sandbox")
	await _elite()
	for e in get_tree().get_nodes_in_group(&"enemy"):
		e.queue_free()
	var mid := StageRoom.middle()
	game.player.global_position = mid + Vector2(0, 200)
	var wall := StaticBody2D.new()
	wall.collision_layer = Tuning.LAYER_WORLD
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(30, 400)
	cs.shape = rect
	wall.add_child(cs)
	wall.position = mid + Vector2(100, 0)
	game.world.add_child(wall)
	await wait_physics_frames(2)
	var plain := CardFoes.shoot(mid, Vector2.RIGHT, 300.0) as Node2D
	var ghost := CardFoes.shoot(mid + Vector2(0, 40), Vector2.RIGHT, 300.0) as Node2D
	ghost.set_meta(CardFoes.NOCLIP, StageRoom.floor_rect().grow(6.0))
	await wait_physics_frames(40)   # 200 px: past the wall at 85-115
	assert_false(is_instance_valid(plain) and not plain.is_queued_for_deletion(), "a plain shot stops on the wall")
	assert_true(is_instance_valid(ghost), "the NOCLIP shot is still flying")
	if is_instance_valid(ghost):
		assert_gt(ghost.global_position.x, wall.position.x + 15.0, "past the wall")
	await wait_physics_frames(200)
	assert_false(is_instance_valid(ghost) and not ghost.is_queued_for_deletion(), "it ends where it leaves the floor")
	wall.queue_free()


func test_thunderhead_darkens_its_bank_and_that_bank_hurts() -> void:
	await _boot(5, "cloud")
	var elite := await _elite()
	assert_eq(CardFoes.look_of(elite), "thunder")
	var d := game.drift
	assert_gt(d.banks.size(), 0)
	await wait_physics_frames(3)
	assert_eq(d.storm, d.nearest(elite.global_position), "the bank nearest to it")
	assert_true(d.is_storm(d.storm))
	elite.set(&"_next", 99.0)
	elite.set(&"_sp_next", 99.0)
	RunState.invincible = false
	var hp := Component.find(game.player, Health) as Health
	var before := hp.hp_ratio
	for i in int(Tuning.cloud_storm_tick * 60.0) + 8:
		game.player.global_position = d.centre(d.storm)
		await wait_physics_frames(1)
	RunState.invincible = true
	assert_gt(d.storm_hits, 0, "standing in it hurts")
	assert_lt(hp.hp_ratio, before)
	elite.queue_free()
	await wait_physics_frames(30)
	assert_false(d.is_storm(d.storm), "the bank clears once it is gone")


func test_thunderhead_marks_spots_then_strikes_them() -> void:
	await _boot(5, "cloud")
	var elite := await _elite()
	# Away from its dark bank, so only the lightning can hurt.
	var d := game.drift
	var fr := StageRoom.floor_rect()
	var spot := Vector2(fr.position.x + 60.0, fr.end.y - 40.0)
	if (spot - d.centre(d.nearest(elite.global_position))).length() < 200.0:
		spot = Vector2(fr.end.x - 60.0, fr.position.y + 40.0)
	game.player.global_position = spot
	game.player.velocity = Vector2.ZERO
	assert_true(await _telling(elite), "the tell runs")
	var marks: Array = elite.get(&"marks")
	assert_gt(marks.size(), 0, "it marked the floor")
	assert_lt((marks[0] as Vector2).distance_to(spot), 20.0, "where the player stands")
	assert_eq((elite.call(&"heap_marks") as Array).size(), marks.size(), "each mark is shown")
	RunState.invincible = false
	for i in 120:
		game.player.global_position = spot
		await wait_physics_frames(1)
		if int(elite.get(&"specials")) > 0:
			break
	RunState.invincible = true
	assert_eq(int(elite.get(&"specials")), 1)
	assert_eq(int(elite.get(&"strikes")), 1, "the player on a mark is hit")
