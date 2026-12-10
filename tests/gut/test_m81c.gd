extends GutTest
## M81c (v15 stages_design.md 4.5, owner 2026-12-04): ROOT's phase 2 COPY (SCAN, then red-pinned
## copies of the card's chips read in bay order, one attack per TAG, weak points that take the attack
## back), phase 3 ROOT ACCESS (the casing cracks off, a faster core, a GRAVITY BUG with no cap that
## keeps the player's own time, the core floats across from the pull, CORRUPT with its pixel) and the
## end (0000, the eject, "PATCHED. ...SHIP IT.", no module offer, the run ends as v1.0). Every part
## stays on the floor and moves smoothly through a long fight.
## Every test here fails on e4412a3 (M81b: no phase 2 or 3, no copies, no v1.0 end).

const TEST_LOG := "user://m81_check/runs.jsonl"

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


func _tune(key: String, value: Variant) -> void:
	if not _saved.has(key):
		_saved[key] = Tuning.get(key)
	Tuning.set(key, value)


func _boot(seed_n := 7, stage_n := 3, room := "boss") -> void:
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


func _all(kind: String) -> Array[Node]:
	var out: Array[Node] = []
	for e in _foes():
		if e.get(&"heap_kind") == kind:
			out.append(e)
	return out


func _kill(e: Node) -> void:
	(Component.find(e, Health) as Health).kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))


## The first module (ids sorted as Strings) with `tag`.
func _id_of(tag: String) -> String:
	for id in CardModules.ids():
		if CardModules.tag_of(id) == tag:
			return id
	return ""


## ROOT past its entrance, plates gone, the card as given (bay -> tag, "" empty).
func _root(bays: Array = []) -> RootBoss:
	await _boot()
	var r := game.boss as RootBoss
	for i in bays.size():
		if String(bays[i]) != "":
			assert_true(game.card.slot_in(_id_of(String(bays[i])), i), "slotted %s in bay %d" % [bays[i], i])
	while r.act == RootBoss.Act.ENTER:
		await wait_physics_frames(1)
	r.plates = 0
	return r


func _hp(r: Node) -> Health:
	return Component.find(r, Health) as Health


## Phase 2 entered and SCAN run through: the copies are in.
func _to_copies(r: RootBoss) -> void:
	_hp(r).hp_ratio = 0.6
	await wait_physics_frames(2)
	while r.act == RootBoss.Act.SCAN:
		await wait_physics_frames(1)


func _copy_of(tag: String) -> Dictionary:
	return {"bay": 0, "id": _id_of(tag) if tag != "GUN" else "", "tag": tag, "attack": RootBoss.BY_TAG.get(tag, RootBoss.VOLLEY),
		"chip": null, "broken": false}


## Runs one copy through its tell and use (the cycle is held off after it).
func _run_copy(r: RootBoss, tag: String) -> void:
	r._begin_copy(_copy_of(tag), game.player)
	var n := 0
	while r.act != RootBoss.Act.IDLE and n < 600:
		await wait_physics_frames(1)
		n += 1
	r.set(&"_left", 99.0)


# --- phase 2: COPY ---------------------------------------------------------------------------------

func test_phase_2_scans_the_tower_then_copies_the_card_in_bay_order() -> void:
	var r := await _root(["LOOT", "", "TIME", "MAP"])
	_hp(r).hp_ratio = 0.6
	await wait_physics_frames(3)
	assert_eq(r.phase, 2, "phase 2 at 66%")
	assert_eq(r.act, RootBoss.Act.SCAN, "it scans first")
	await wait_seconds(Tuning.kernel_root_scan * 0.5)
	assert_gt(game.offline_veil.scan_u, 0.1, "a scanline runs down the tower")
	assert_true(r.targetable(), "it can still be hit while it scans (no lock)")
	while r.act == RootBoss.Act.SCAN:
		await wait_physics_frames(1)
	assert_eq(game.offline_veil.scan_u, -1.0, "the scanline is gone")
	var tags: Array[String] = []
	for c: Dictionary in r.copies:
		tags.append(String(c["tag"]))
	assert_eq(tags, ["LOOT", "GUN", "TIME", "MAP"] as Array[String], "one copy a bay, in bay order; an empty bay copies the gun")
	assert_eq(StringName(r.copies[0]["attack"]), RootBoss.PHISH)
	assert_eq(StringName(r.copies[1]["attack"]), RootBoss.VOLLEY)
	assert_eq(_all("rcopy").size(), 4, "four red-pinned copies on its chest")
	for k in 4:
		var chip := r.copies[k]["chip"] as Node2D
		assert_almost_eq(chip.global_position.distance_to(r.global_position + RootBoss.CHEST[k]), 0.0, 30.0, "in chest bay %d" % k)
		assert_true(EnemyCommon.targetable(chip), "a copy is a target")
	# It uses them in bay order.
	r.set(&"_left", 0.0)
	await wait_physics_frames(2)
	assert_eq(StringName(r.copy_now["attack"]), RootBoss.PHISH, "bay 0 first")
	assert_eq(r.act, RootBoss.Act.COPY_TELL)


func test_a_bare_card_still_gets_a_fight() -> void:
	var r := await _root([])
	await _to_copies(r)
	assert_eq(r.copies.size(), game.card.size(), "every empty bay copies the gun in hand")
	for c: Dictionary in r.copies:
		assert_eq(String(c["tag"]), "GUN")


func test_a_copy_in_use_pops_its_icon_and_red_static_but_the_module_keeps_working() -> void:
	var r := await _root(["TIME", "MOVE"])
	await _to_copies(r)
	r.set(&"_left", 0.0)
	var seen := false
	var off := false
	for i in 200:
		await wait_physics_frames(1)
		if r.copy_pop > 0.0:
			seen = seen or game.offline_veil.copy_bay == 0
			off = off or game.card.is_offline(0)
		if r.attacks_done.has(RootBoss.FIELD):
			break
	assert_true(r.attacks_done.has(RootBoss.FIELD), "TIME's copy went off")
	assert_true(seen, "the matching bay shows red static for the moment")
	assert_false(off, "the module keeps working")
	await wait_seconds(Tuning.kernel_root_copy_pop + 0.1)
	assert_eq(game.offline_veil.copy_bay, -1, "only for that moment")


func test_loot_phish_pops_fake_bits_round_you() -> void:
	var r := await _root()
	r.set(&"_left", 99.0)
	RunState.invincible = false
	r._begin_copy(_copy_of("LOOT"), game.player)
	assert_eq(r.phish.size(), Tuning.kernel_root_phish_n, "5 fake bits on SPOTs")
	var kinds: Array[String] = []
	for m: Dictionary in r.heap_marks():
		kinds.append(String(m["kind"]))
	assert_has(kinds, "fake", "drawn as red-rimmed fake bits")
	var at := game.player.global_position
	for i in int(Tuning.kernel_root_phish_s * 60.0) + 10:
		game.player.global_position = at
		await wait_physics_frames(1)
	assert_eq(r.phish_hits, 1, "standing on one when it pops hurts")


func test_forge_rank_up_stacks_pips_and_breaking_the_chip_clears_them() -> void:
	var r := await _root(["FORGE"])
	await _to_copies(r)
	r.set(&"_left", 99.0)
	for i in 4:
		await _run_copy(r, "FORGE")
	assert_eq(r.rank_pips, Tuning.kernel_root_rank_max, "+1 a use, at most +3")
	var forge: Node = r.copies[0]["chip"]
	_kill(forge)
	await wait_physics_frames(2)
	assert_eq(r.rank_pips, 0, "breaking the chip clears them")


func test_control_stream_is_one_sweeping_line() -> void:
	var r := await _root()
	r.set(&"_left", 99.0)
	r._begin_copy(_copy_of("CONTROL"), game.player)
	while r.act == RootBoss.Act.COPY_TELL:
		await wait_physics_frames(1)
	assert_eq(r.act, RootBoss.Act.STREAM)
	var a0 := r.stream_angle()
	var lanes := 0
	for m: Dictionary in r.heap_marks():
		if String(m["kind"]) == "lane":
			lanes += 1
	assert_eq(lanes, 1, "one line, never a fan")
	while r.act == RootBoss.Act.STREAM:
		await wait_physics_frames(1)
	assert_gt(r.stream_shots, 10, "a stream of shards")
	assert_true(r.attacks_done.has(RootBoss.STREAM_A))
	assert_ne(a0, r.stream_angle(), "it swept")


func test_time_slow_field_slows_you_inside_its_bubbles() -> void:
	var r := await _root()
	await _run_copy(r, "TIME")
	assert_eq(r.field_spots.size(), 2, "two bubbles")
	game.player.global_position = r.field_spots[0]
	await wait_physics_frames(3)
	assert_almost_eq(float(game.player.get(&"puddle_mult")), Tuning.heap_leak_slow, 0.001, "slowed to 60% inside")
	await wait_seconds(Tuning.kernel_root_field_s)
	assert_eq(float(game.player.get(&"puddle_mult")), 1.0, "the bubbles go")


func test_move_blink_glides_to_the_x_and_the_spot_it_left_explodes() -> void:
	var r := await _root()
	RunState.invincible = false
	var from := r.global_position
	r._begin_copy(_copy_of("MOVE"), game.player)
	var x := r.blink_to
	assert_has(r.heap_marks().map(func(m: Dictionary) -> String: return String(m["kind"])), "x", "a red X SPOT")
	var last := r.global_position
	var worst := 0.0
	var left_at := Vector2.INF
	for i in 120:
		if left_at == Vector2.INF:
			game.player.global_position = HeapFoe.inside(from + Vector2(0, 300), 40.0)
		await wait_physics_frames(1)
		worst = maxf(worst, r.global_position.distance_to(last))
		if r.act == RootBoss.Act.BLINK and left_at == Vector2.INF:
			left_at = r.boom_at
			from = left_at
		if left_at != Vector2.INF:
			game.player.global_position = left_at   # stand where it left: the blast comes
		last = r.global_position
		if r.attacks_done.has(RootBoss.BLINK_A):
			break
	assert_ne(left_at, Vector2.INF, "the spot it left is marked")
	assert_lt(r.global_position.distance_to(x), from.distance_to(x) * 0.5, "it dashed to the X (the ledges may stop it short)")
	assert_lt(worst, 30.0, "a glide, never a jump")
	r.set(&"_left", 99.0)
	for i in int(Tuning.kernel_root_blink_boom * 60.0) + 5:
		if r.boom_at == Vector2.INF:
			break
		game.player.global_position = from
		await wait_physics_frames(1)
	assert_eq(r.boom_hits, 1, "the spot it left explodes")


func test_risk_call_brings_one_crowned_champion_echo() -> void:
	var r := await _root()
	await _run_copy(r, "RISK")
	var champs := _all("ghost").filter(func(e: Node) -> bool: return e.get(&"champion") == true)
	assert_eq(champs.size(), 1, "one champion echo")
	var c: Node = champs[0]
	assert_eq(String(c.get(&"kit_badge")), "crown", "crowned")
	assert_almost_eq(_hp(c).max_hp(), Tuning.kernel_ghost_hp * Tuning.kernel_root_call_hp, 0.01)
	var before := get_tree().get_nodes_in_group(&"pickup").size()
	_kill(c)
	await wait_physics_frames(3)
	assert_gte(get_tree().get_nodes_in_group(&"pickup").size() - before, Tuning.kernel_root_call_bits, "a fixed bit reward")


func test_map_rewire_tells_wall_bars_then_steps_the_walls_in() -> void:
	var r := await _root()
	r.set(&"_left", 99.0)
	r._begin_copy(_copy_of("MAP"), game.player)
	assert_has(r.heap_marks().map(func(m: Dictionary) -> String: return String(m["kind"])), "wallbar", "a WALL BAR first")
	while r.act == RootBoss.Act.COPY_TELL:
		await wait_physics_frames(1)
	assert_eq(r.wall_state, 2, "the walls step in")
	var f := StageRoom.floor_rect()
	game.player.global_position = Vector2(f.position.x + 10.0, f.get_center().y)
	await wait_physics_frames(2)
	assert_gt(game.player.global_position.x, f.position.x + RootBoss.TILE, "a tile in: you are pushed off it")
	await wait_seconds(Tuning.kernel_root_wall_s + 0.1)
	assert_eq(r.wall_state, 0, "for 5 s")


func test_chaos_mutate_rushes_its_rests_for_a_while() -> void:
	var r := await _root()
	var calm := r._rest()
	await _run_copy(r, "CHAOS")
	assert_gt(r.rush_left, 0.0, "the RUSH rule is on")
	assert_almost_eq(r._rest(), calm * Tuning.kernel_root_rush_mult, 0.001, "shorter rests")
	await wait_seconds(Tuning.kernel_root_rush_s + 0.1)
	assert_almost_eq(r._rest(), calm, 0.001, "for 10 s")


func test_a_copy_is_a_weak_point_and_breaking_it_takes_the_attack_back() -> void:
	var r := await _root(["CONTROL", "TIME"])
	await _to_copies(r)
	r.set(&"_left", 99.0)
	var chip: Node = r.copies[0]["chip"]
	assert_almost_eq(_hp(chip).max_hp(), _hp(r).max_hp() * Tuning.kernel_root_copy_hp, 0.01, "its own bar: 6% of the boss")
	var before := _hp(r).hp()
	_hp(chip).take(DamageInfo.make(1.0, &"projectile", &"player", (chip as Node2D).global_position))
	assert_almost_eq(_hp(r).hp(), before - 1.0, 0.01, "a hit on it hurts the boss")
	# A shot that lands on the chest bay hits the copy.
	var c_before := _hp(chip).hp()
	_hp(r).take(DamageInfo.make(1.0, &"projectile", &"player", (chip as Node2D).global_position))
	assert_almost_eq(_hp(chip).hp(), c_before - 1.0, 0.01, "a shot on its bay hits the copy")
	_kill(chip)
	await wait_physics_frames(2)
	assert_true(bool(r.copies[0]["broken"]))
	assert_eq(r.copies_broken, 1)
	assert_eq(game.perch.line, "GOT THAT ONE BACK.", "Blob says so")
	assert_true(game.offline_veil.get(&"_pops").has(0), "a mint spark at the matching bay")
	for i in 3:
		r.set(&"_left", 0.0)
		while r.act == RootBoss.Act.IDLE:
			await wait_physics_frames(1)
		assert_ne(StringName(r.copy_now.get("attack", &"")), RootBoss.STREAM_A, "CONTROL's copy is gone")
		r._drop_tell()
		r.act = RootBoss.Act.IDLE
	# All broken (the two empty bays' gun copies too): the ring and the slam.
	for k in range(1, r.copies.size()):
		if is_instance_valid(r.copies[k]["chip"]):
			_kill(r.copies[k]["chip"])
	await wait_physics_frames(2)
	r.set(&"_left", 0.0)
	await wait_physics_frames(2)
	assert_true(r.act == RootBoss.Act.RING_TELL or r.act == RootBoss.Act.SLAM_TELL, "the tally's ring and slam come back (act %d phase %d)" % [r.act, r.phase])


# --- phase 3: ROOT ACCESS --------------------------------------------------------------------------

func _to_core(r: RootBoss) -> void:
	_hp(r).hp_ratio = 0.3
	var n := 0
	while not r.core and n < 600:
		await wait_physics_frames(1)
		n += 1


func test_phase_3_cracks_the_casing_and_the_core_keeps_the_first_copy_faster() -> void:
	var r := await _root(["MOVE", "LOOT"])
	await _to_copies(r)
	_hp(r).hp_ratio = 0.3
	await wait_physics_frames(2)
	assert_eq(r.phase, 3)
	assert_eq(r.act, RootBoss.Act.CRACK, "the casing cracks off first (no attack)")
	assert_eq(_all("rcopy").size(), 0, "the copies go with the casing")
	while not r.core:
		await wait_physics_frames(1)
	assert_eq(r.card_look, "root_core", "a smaller core")
	var cs := r.get_node(^"CollisionShape2D") as CollisionShape2D
	assert_lt((cs.shape as RectangleShape2D).size.x, KernelFoes.BOX["root"].x, "a smaller box")
	assert_not_null(game.gravity_bug, "the GRAVITY BUG")
	assert_eq(game.gravity_bug.max_flips, -1, "with no cap")
	r.set(&"_left", 0.0)
	await wait_physics_frames(2)
	assert_eq(StringName(r.copy_now["attack"]), RootBoss.BLINK_A, "its first copied attack (bay 0)")
	assert_almost_eq(r._tell_full, KernelFoe.ktell(Tuning.kernel_root_copy_tell) * Tuning.kernel_root_core_fast, 0.001, "faster")


func test_the_core_floats_across_from_the_pull() -> void:
	_tune("kernel_grav_lead", 0.05)
	_tune("kernel_grav_bar", 0.05)
	_tune("kernel_grav_pull_s", 30.0)
	_tune("kernel_root_corrupt_every", 99.0)
	var r := await _root()
	await _to_core(r)
	r.set(&"_left", 99.0)
	var n := 0
	while not game.gravity_bug.pulling() and n < 600:
		await wait_physics_frames(1)
		n += 1
	var d := game.gravity_bug.dir
	await wait_seconds(3.0)
	var c := StageRoom.floor_rect().get_center()
	assert_lt((r.global_position - c).dot(d), -40.0, "on the far side from the wall it pulls to")


func test_gravity_in_phase_3_keeps_the_players_own_time() -> void:
	_tune("kernel_grav_lead", 0.05)
	_tune("kernel_grav_bar", 0.05)
	_tune("kernel_grav_pull_s", 30.0)
	_tune("kernel_root_corrupt_every", 99.0)
	var r := await _root()
	assert_true(game.card.slot_in("slow_motion", 0))
	await _to_core(r)
	r.set(&"_left", 99.0)
	var n := 0
	while not game.gravity_bug.pulling() and n < 600:
		await wait_physics_frames(1)
		n += 1
	var slow := game.card.module("slow_motion")
	slow.set(&"held", true)
	await wait_seconds(0.3)
	var rate := RunState.player_rate()
	assert_gt(rate, 1.0, "slow motion's player factor is on")
	var pm := Component.find(game.player, Mover) as Mover
	assert_eq(pm.time_mult, rate, "the player's own time")
	assert_true(game.gravity_bug.pulling(), "still pulling")
	assert_almost_eq(pm.drift_used.length(), pm.speed * Tuning.kernel_grav_player, 0.5, "the same push, on the player's own time")
	assert_eq(RunState.player_rate(), rate, "gravity leaves the factor alone")
	slow.set(&"held", false)


func test_corrupt_takes_one_bay_off_and_its_pixel_brings_it_back() -> void:
	_tune("kernel_root_corrupt_every", 1.0)
	var r := await _root(["LOOT", "TIME", "", "MAP"])
	await _to_core(r)
	r.set(&"_left", 99.0)
	# M103: the player away from the tower side, where the pixel flies out (a stage-3 map with the
	# boss door on the west wall left it there, and a touch brings the bay back at once).
	game.player.global_position = StageRoom.floor_rect().get_center() + Vector2(200, 120)
	while r.corrupts == 0:
		await wait_physics_frames(1)
	assert_eq(r.corrupt_bay, 0, "the first filled bay")
	assert_true(game.card.is_offline(0), "its module goes off")
	var px := _all("kpixel")
	assert_eq(px.size(), 1, "a corrupted pixel flies out")
	assert_true(StageRoom.floor_rect().has_point((px[0] as Node2D).global_position), "into the arena")
	assert_true(EnemyCommon.targetable(px[0]))
	_kill(px[0])
	await wait_physics_frames(2)
	assert_false(game.card.is_offline(0), "shot: the bay is back at once")
	assert_eq(r.restores, 1)
	# The next one goes to the next filled bay; touching its pixel brings it back too.
	r.corrupt_left = 0.0
	await wait_physics_frames(2)
	assert_eq(r.corrupt_bay, 1, "the next filled bay")
	var p2 := _all("kpixel")[0] as Node2D
	for i in 5:
		game.player.global_position = p2.global_position if is_instance_valid(p2) else game.player.global_position
		await wait_physics_frames(1)
	assert_false(game.card.is_offline(1), "touched: back at once")
	assert_eq(r.restores, 2)
	# Left alone it comes back by itself and the pixel goes; one bay at a time.
	_tune("kernel_root_corrupt_s", 0.5)
	game.player.global_position = StageRoom.floor_rect().end - Vector2(40, 40)
	await wait_physics_frames(2)
	r.corrupt_left = 0.0
	await wait_physics_frames(2)
	assert_eq(r.corrupt_bay, 3, "an empty bay is skipped")
	var off := 0
	for i in game.card.size():
		off += int(game.card.is_offline(i))
	assert_eq(off, 1, "only one bay at a time")
	game.player.global_position = StageRoom.floor_rect().end - Vector2(40, 40)
	await wait_seconds(0.8)
	assert_false(game.card.is_offline(3), "it restores by itself")
	assert_eq(_all("kpixel").size(), 0, "and the pixel goes")


# --- the end ---------------------------------------------------------------------------------------

## M110b: ROOT is a mid-run boss (Tuning.card_stages 4). Its end keeps its beat (0000, the eye
## shut, the eject, the echoes as bits, the gravity off), then the run goes on as after DEFRAG:
## a core, its module, the teleporter. The v1.0 ending itself is the last boss's (test_m110b,
## and the next test with the run cut at THE KERNEL).
func test_the_end_ejects_root_and_the_run_goes_on_with_its_reward() -> void:
	var r := await _root(["LOOT"])
	await _to_core(r)
	r.set(&"_left", 99.0)
	var echo := KernelFoes.spawn("ghost", StageRoom.floor_rect().get_center() + Vector2(100, 100), {&"echo_look": "beetle", &"root": r})
	await wait_physics_frames(2)
	var before := get_tree().get_nodes_in_group(&"pickup").size()
	_kill(r)
	assert_eq(r.label_value(), 0, "the label reads 0000")
	assert_eq(r.card_look, "core_off", "the eye closes")
	await wait_physics_frames(2)
	assert_false(is_instance_valid(r), "the body goes: its last frame ejects")
	var gone := game.world.get_node_or_null(^"BossDeath") as BossDeath
	assert_not_null(gone)
	assert_true(gone.eject, "the card ejects like a chip")
	assert_false(is_instance_valid(echo) and not echo.is_queued_for_deletion(), "the echoes go...")
	assert_gt(get_tree().get_nodes_in_group(&"pickup").size(), before, "...as bits")
	assert_eq(game.gravity_bug, null, "the gravity stops")
	assert_false(game.shipped, "ROOT is not the last boss any more")
	assert_ne(game.perch.line, "PATCHED. ...SHIP IT.", "no SHIP IT here")
	assert_false(game.core.is_empty(), "its upgrade core lies there")
	await wait_seconds(BossDeath.EJECT_TIME + 0.6)
	assert_eq(game.ended, &"", "the run goes on")
	assert_ne(game.reward, "", "its module comes")
	assert_true(game.perch.line.begins_with("ROOT IS DOWN") or game.perch.line == "IT DROPPED A MODULE!", "Blob: %s" % game.perch.line)
	assert_true(game.tele_ready(), "the teleporter to the armory stands")


func test_with_the_run_cut_at_the_kernel_root_ends_it_as_v1_with_no_offer() -> void:
	_tune("card_stages", 3)
	var r := await _root(["LOOT"])
	await _to_core(r)
	r.set(&"_left", 99.0)
	var echo := KernelFoes.spawn("ghost", StageRoom.floor_rect().get_center() + Vector2(100, 100), {&"echo_look": "beetle", &"root": r})
	await wait_physics_frames(2)
	var before := get_tree().get_nodes_in_group(&"pickup").size()
	_kill(r)
	assert_eq(r.label_value(), 0, "the label reads 0000")
	assert_eq(r.card_look, "core_off", "the eye closes")
	await wait_physics_frames(2)
	assert_false(is_instance_valid(r), "the body goes: its last frame ejects")
	var gone := game.world.get_node_or_null(^"BossDeath") as BossDeath
	assert_not_null(gone)
	assert_true(gone.eject, "the card ejects like a chip")
	assert_false(is_instance_valid(echo) and not echo.is_queued_for_deletion(), "the echoes go...")
	assert_gt(get_tree().get_nodes_in_group(&"pickup").size(), before, "...as bits")
	assert_eq(game.gravity_bug, null, "the gravity stops")
	assert_eq(game.reward, "", "no module offer")
	assert_eq(game.perch.line, "PATCHED. ...SHIP IT.", "Blob")
	assert_eq(game.ended, &"", "the eject plays first")
	for i in int((BossDeath.EJECT_TIME + 0.5) * 60.0):
		if game.ended != &"":
			break
		await wait_frames(1)   # the end pauses the tree: count frames, not seconds
	assert_eq(game.ended, &"clean", "then the run ends")
	assert_true(game.shipped, "as v1.0")
	assert_eq(String(game.end_rows()[0]), "ROOT PATCHED")
	assert_eq(game.reward, "", "still no offer")


func test_stage_2_boss_still_rewards() -> void:
	await _boot(7, 2, "boss")
	await wait_physics_frames(3)
	_kill(game.boss)
	await wait_seconds(2.0)
	assert_false(game.shipped, "DEFRAG is not the last boss")
	assert_eq(game.ended, &"", "the run goes on")
	assert_ne(game.reward, "", "its module offer comes")


# --- the long fight --------------------------------------------------------------------------------

func _long_fight(bodies: Callable, seconds: float, progress: Callable) -> void:
	var f := StageRoom.floor_rect()
	var r := game.boss as Node2D
	var last := r.global_position
	var worst := 0.0
	var outside := 0
	var p0: Variant = progress.call()
	var still_since := 0
	var longest_still := 0
	var n := int(seconds * 60.0)
	for i in n:
		var a := TAU * i / 240.0
		game.player.global_position = f.get_center() + Vector2(cos(a) * 260.0, sin(a) * 140.0 + 80.0)
		await wait_physics_frames(1)
		if not is_instance_valid(r):
			break
		for b: Node2D in bodies.call():
			if is_instance_valid(b) and not f.has_point(b.global_position):
				outside += 1
		var p := r.global_position
		worst = maxf(worst, p.distance_to(last))
		if p.distance_to(last) < 0.01:
			still_since += 1
			longest_still = maxi(longest_still, still_since)
		else:
			still_since = 0
		last = p
	assert_eq(outside, 0, "every part stays on the floor")
	assert_lt(worst, 30.0, "no teleport: at most a few px a tick")
	assert_ne(progress.call(), p0, "it kept attacking")
	assert_lt(longest_still, int(seconds * 60.0 * 0.5), "never stalled for long")


func test_root_long_fight_through_phases_2_and_3_stays_in_the_room() -> void:
	var r := await _root(["LOOT", "MOVE", "MAP", "TIME"])
	var parts := func() -> Array:
		var out: Array = [r]
		for k in ["rcopy", "kpixel", "ghost"]:
			out.append_array(_all(k))
		return out
	_hp(r).hp_ratio = 0.6
	await _long_fight(parts, 40.0, func() -> int: return r.attacks_done.size())
	assert_gt(r.attacks_done.filter(func(a: StringName) -> bool: return a in RootBoss.BY_TAG.values()).size(), 3, "its copies ran")
	_hp(r).hp_ratio = 0.3
	await _long_fight(parts, 40.0, func() -> int: return r.attacks_done.size())
	assert_true(r.core, "phase 3 ran")
	assert_gt(r.corrupts, 0, "CORRUPT ran")
	assert_gt(game.gravity_bug.flips, 1, "the gravity flipped")
