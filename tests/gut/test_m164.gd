extends GutTest
## M164 (mockup v61): the four M159 stages have a boss of their own (VariantBoss): a cycle of
## telegraphed attacks, a second phase at half its HP, and one mechanic each from its stage.

const TEST_LOG := "user://test_m164_card.jsonl"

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


## The stage's boss, in its arena.
func _boss() -> VariantBoss:
	game.dev_room(StageRoom.BOSS)
	await wait_physics_frames(6)
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if e is VariantBoss:
			return e
	return null


## Runs until the boss has done `what` once more. False on a timeout.
func _until(boss: VariantBoss, what: StringName, frames := 1500) -> bool:
	var before := boss.attacks_done.count(what)
	for i in frames:
		await wait_physics_frames(1)
		if not is_instance_valid(boss):
			return false
		if boss.attacks_done.count(what) > before:
			return true
	return false


func _half(boss: VariantBoss) -> void:
	boss.health.hp_ratio = 0.4
	for i in 400:
		await wait_physics_frames(1)
		if boss.phase == 2:
			return


func test_each_variant_has_its_own_boss_and_the_originals_keep_theirs() -> void:
	await _boot(1, "")
	var looks := {"psu": [1, "overvolt"], "bin": [2, "thebin"], "sandbox": [4, "cube"], "cloud": [5, "nimbus"]}
	for v: String in looks:
		assert_eq(KitArt.frames(String(looks[v][1])), 3)
		assert_ne(VariantBosses.title(v), "")
		var b := CardFoes.spawn("boss", Vector2(600, 300), int(looks[v][0]), v)
		assert_true(b is VariantBoss, v)
		if b != null:
			assert_eq(CardFoes.look_of(b), String(looks[v][1]))
			assert_true(b.get(&"card_boss") == true)
			b.queue_free()
	var old := CardFoes.spawn("boss", Vector2(600, 300), 5, "")
	assert_false(old is VariantBoss, "THE NETWORK keeps DDOS.EXE")
	old.queue_free()
	assert_eq(VariantBosses.title(""), "")


func test_every_attack_is_told_first_and_phase_two_comes_at_half() -> void:
	await _boot(1, "psu")
	var boss := await _boss()
	assert_not_null(boss)
	assert_almost_eq(boss.health.base_max_hp, Tuning.psu_overvolt_hp, 0.01)
	assert_true(await _until(boss, &"ring"))
	assert_eq(boss.tells_shown.slice(0, boss.attacks_done.size()), boss.attacks_done, "told, then done, in order")
	boss.health.hp_ratio = 0.4
	var guarded := false
	for i in 400:
		await wait_physics_frames(1)
		if boss.shifting:
			guarded = not boss.health.take(DamageInfo.make(5.0, &"projectile", &"player", boss.global_position))
		if boss.phase == 2:
			break
	assert_eq(boss.phase, 2)
	assert_true(guarded, "nothing lands while it changes")
	assert_eq(CardFoes.look_of(boss), "overvolt2")


func test_overvolt_arcs_three_sides_and_the_resting_side_is_safe() -> void:
	await _boot(1, "psu")
	var boss := await _boss() as Node
	assert_eq((boss.get(&"pylons") as Array).size(), 4)
	var pyl: Array = boss.get(&"pylons")
	assert_eq((boss.call(&"square_lines", 0) as Array).size(), 3, "one side rests")
	# The first square rests side 0 (the top): stand on it, then on a live side.
	RunState.invincible = false
	var hp := Component.find(game.player, Health) as Health
	var top: Vector2 = ((pyl[0] as Vector2) + (pyl[1] as Vector2)) * 0.5 - Vector2(0, 12)
	var before := hp.hp_ratio
	for i in 1500:
		game.player.global_position = top
		await wait_physics_frames(1)
		if int(boss.get(&"squares")) >= 1 and float(boss.get(&"snap")) <= 0.0:
			break
	assert_eq(int(boss.get(&"squares")), 1)
	assert_eq(int(boss.get(&"arc_hits")), 0, "the resting side does not arc")
	var right: Vector2 = ((pyl[1] as Vector2) + (pyl[2] as Vector2)) * 0.5 - Vector2(0, 12)
	for i in 1500:
		game.player.global_position = right   # the second square rests side 1 (the right)...
		await wait_physics_frames(1)
		if int(boss.get(&"squares")) >= 2 and float(boss.get(&"snap")) <= 0.0:
			break
	assert_eq(int(boss.get(&"arc_hits")), 0, "the rest moves round: now the right side")
	for i in 1500:
		game.player.global_position = right   # ...the third rests the bottom: the right side arcs
		await wait_physics_frames(1)
		if int(boss.get(&"arc_hits")) > 0 or int(boss.get(&"squares")) >= 4:
			break
	RunState.invincible = true
	assert_eq(int(boss.get(&"arc_hits")), 1, "a live side costs a heart, once an arc")
	assert_lt(hp.hp_ratio, before + 0.001)


func test_the_bin_throws_brings_adds_whose_files_heal_it_unless_shredded() -> void:
	await _boot(2, "bin")
	var boss := await _boss()
	game.player.global_position = boss.global_position + Vector2(0, 320)
	assert_true(await _until(boss, &"throw"))
	await wait_physics_frames(10)
	var adds: Array[Node] = []
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if e != boss:
			adds.append(e)
	assert_gt(adds.size(), 0, "a landing brought enemies")
	for i in adds.size():
		var a := adds[i]
		(a as Node2D).global_position = boss.global_position + Vector2(300, 150 + 90 * i)
		(Component.find(a, Health) as Health).take(DamageInfo.make(999.0, &"projectile", &"player", Vector2.ZERO))
	await wait_physics_frames(3)
	var files: Array = boss.get(&"files")
	assert_eq(files.size(), adds.size(), "each leaves a file")
	# Shred one by walking over it; the bin swallows the rest.
	game.player.global_position = files[0]
	await wait_physics_frames(3)
	assert_eq(int(boss.get(&"shredded")), 1)
	game.player.global_position = boss.global_position + Vector2(-300, 300)
	boss.health.hp_ratio = 0.8
	var left := (boss.get(&"files") as Array).size()
	if left > 0:
		assert_true(await _until(boss, &"pull"))
		assert_eq(int(boss.get(&"swallowed")), left)
		assert_almost_eq(boss.health.hp_ratio, 0.8 + left * Tuning.bin_boss_heal / Tuning.bin_boss_hp, 0.02, "each file heals it")
		assert_eq((boss.get(&"files") as Array).size(), 0)
	else:
		pass_test("the one file was shredded")


func test_the_bin_shuts_its_lid_in_phase_two() -> void:
	await _boot(2, "bin")
	var boss := await _boss()
	game.player.global_position = boss.global_position + Vector2(0, 330)
	await _half(boss)
	assert_true(await _until(boss, &"lid"))
	assert_true(boss.shut)
	assert_eq(CardFoes.look_of(boss), "thebin_shut")
	assert_false(boss.health.take(DamageInfo.make(5.0, &"projectile", &"player", boss.global_position)), "nothing lands on a shut lid")
	await wait_physics_frames(int(Tuning.bin_boss_lid * 60.0) + 10)
	assert_false(boss.shut, "it opens again")
	assert_eq(CardFoes.look_of(boss), "thebin")


func test_the_cube_drops_copies_and_shoves_one() -> void:
	await _boot(4, "sandbox")
	var boss := await _boss()
	var gb := game.greybox
	assert_true(await _until(boss, &"copy"))
	assert_eq(gb.room_boxes().size(), 1, "a copy stands")
	assert_eq(int(boss.get(&"copies")), 1)
	var q: Rect2i = gb.room_boxes()[0]
	# Stand far along a row from the copy: the shove slides it that way.
	var c := SandboxDrops.world_rect(q).get_center()
	var fr := StageRoom.floor_rect()
	var far := Vector2(fr.end.x - 60.0 if c.x < fr.get_center().x else fr.position.x + 60.0, c.y)
	var s: Dictionary = {}
	for i in 2400:
		game.player.global_position = far
		await wait_physics_frames(1)
		if int(boss.get(&"slid")) > 0:
			break
		if not (boss.get(&"slides") as Array).is_empty() and s.is_empty():
			s = (boss.get(&"slides") as Array)[0]
			assert_eq((boss.call(&"heap_marks") as Array).size(), 1, "its lane is shown first")
	assert_gt(int(boss.get(&"slid")), 0, "a copy slid")
	assert_false(s.is_empty())
	if not s.is_empty():
		assert_true((s["dest"] as Rect2i) in gb.room_boxes(), "and stands where it stopped")
		assert_eq((s["dest"] as Rect2i).position.y, (s["q"] as Rect2i).position.y, "along one axis")


func test_the_cube_never_stands_more_copies_than_its_cap() -> void:
	await _boot(4, "sandbox")
	var boss := await _boss()
	for i in Tuning.sandbox_cube_copies + 2:
		boss._cycle_at = 0
		assert_true(await _until(boss, &"copy"))
	assert_eq(game.greybox.room_boxes().size() + (boss.get(&"slides") as Array).size(), Tuning.sandbox_cube_copies)


func test_nimbus_rains_a_curtain_with_one_gap_and_brings_banks() -> void:
	await _boot(5, "cloud")
	var boss := await _boss()
	assert_eq(game.drift.banks.size(), Tuning.cloud_banks, "banks drift through its arena")
	for s in get_tree().get_nodes_in_group(&"enemy_projectile"):
		s.queue_free()
	assert_true(await _until(boss, &"curtain"))
	var xs: Array[float] = []
	for s in get_tree().get_nodes_in_group(&"enemy_projectile"):
		if not s.is_queued_for_deletion():
			xs.append((s as Node2D).global_position.x)
	xs.sort()
	assert_gt(xs.size(), 10)
	var wide := 0
	for i in xs.size() - 1:
		if xs[i + 1] - xs[i] > Tuning.cloud_nimbus_drop_gap * 1.5:
			wide += 1
			assert_gt(xs[i + 1] - xs[i], Tuning.cloud_nimbus_gap * 0.8, "wide enough to stand in")
	assert_eq(wide, 1, "one gap")


func test_nimbus_bolts_strike_where_the_player_stands() -> void:
	await _boot(5, "cloud")
	var boss := await _boss()
	var spot := StageRoom.floor_rect().get_center() + Vector2(-200, 150)
	RunState.invincible = false
	for i in 1500:
		game.player.global_position = spot
		for s in get_tree().get_nodes_in_group(&"enemy_projectile"):
			s.queue_free()   # only the lightning
		await wait_physics_frames(1)
		if int(boss.get(&"bolts")) > 0:
			break
	RunState.invincible = true
	assert_eq(int(boss.get(&"bolts")), 1)


func test_nimbus_goes_dark_in_phase_two() -> void:
	await _boot(5, "cloud")
	var boss := await _boss()
	game.player.global_position = StageRoom.floor_rect().get_center() + Vector2(0, 250)
	await _half(boss)
	assert_eq(CardFoes.look_of(boss), "nimbus2")
	var darkest := 0.0
	for i in 400:
		await wait_physics_frames(1)
		darkest = maxf(darkest, float(boss.get(&"dark")))
	assert_gt(int(boss.get(&"outages")), 0)
	assert_almost_eq(darkest, 1.0, 0.01)
