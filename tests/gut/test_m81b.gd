extends GutTest
## M81b (v15 stages_design.md 4.4-4.5, owner 2026-12-04): stage 3's elite is the KEYLOGGER (it
## records the player's last 3 s as footprints, replays them as a LANE then a line of shards every
## 6 s, rushes along them at half HP, stalls when nothing was recorded, drops the key card) and its
## boss is ROOT (entrance: the label rolls up to the kill count and it cannot be hit; armour plates
## by kill count; phase 1 THE TALLY: echoes of the 3 most-killed kinds that chip a plate, the
## TALLY RING, CARD SLAM, the MINIMAP RIP once). Both stay inside the room through a long fight:
## no teleport, no stall. Stage 1's and 2's elite and boss are unchanged.
## Every test here fails on 89d283a and on M81a (no kernel_keylogger.gd, no RootBoss).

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


func _boot(seed_n := 7, stage_n := 3, room := "") -> void:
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


func _of(kind: String) -> Node:
	for e in _foes():
		if e.get(&"heap_kind") == kind:
			return e
	return null


func _kill(e: Node) -> void:
	var h := Component.find(e, Health) as Health
	h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))


func _hit(e: Node, amount: float) -> bool:
	var h := Component.find(e, Health) as Health
	return h.take(DamageInfo.make(amount, &"projectile", &"player", (e as Node2D).global_position))


## Walks the player in a straight line (`dir`, world px a tick) for `ticks`.
func _walk(dir: Vector2, ticks: int) -> void:
	for i in ticks:
		game.player.global_position = HeapFoe.inside(game.player.global_position + dir, 60.0)
		await wait_physics_frames(1)


# --- the routing -----------------------------------------------------------------------------------

func test_stage_3_has_the_keylogger_and_root_and_stages_1_2_are_unchanged() -> void:
	await _boot(7, 3, "elite")
	assert_not_null(_of("keylogger"), "stage 3's elite is the KEYLOGGER")
	game.free()
	await _boot(7, 3, "boss")
	await wait_physics_frames(3)
	assert_true(game.boss is RootBoss, "stage 3's boss is ROOT")
	game.free()
	await _boot(7, 2, "boss")
	await wait_physics_frames(3)
	assert_true(game.boss is DefragBoss, "stage 2 keeps DEFRAG")
	game.free()
	await _boot(7, 2, "elite")
	assert_not_null(_of("warden"), "stage 2 keeps the Warden")
	game.free()
	await _boot(7, 0, "boss")
	await wait_physics_frames(3)
	assert_false(game.boss is RootBoss or game.boss is DefragBoss, "stage 1 keeps the VIRUS")


# --- the KEYLOGGER ---------------------------------------------------------------------------------

func _keylogger() -> Node:
	await _boot(7, 3, "elite")
	var k := _of("keylogger")
	for e in _foes():
		if e != k:
			_kill(e)
	await wait_physics_frames(2)
	return k


func test_keylogger_records_the_last_3_s_as_footprints() -> void:
	var k := await _keylogger()
	k.set(&"_next", 99.0)
	game.player.global_position = StageRoom.floor_rect().get_center() + Vector2(-300, 120)
	await _walk(Vector2(6, 0), 60)
	var pts: Array = k.call(&"recorded")
	assert_gt(pts.size(), 10, "it records the walk")
	var marks: Array = k.call(&"heap_marks")
	assert_eq(marks[0]["kind"], "prints", "drawn as the player's own footprints")
	await wait_seconds(Tuning.kernel_keylogger_record + 0.3)
	assert_lte((k.call(&"recorded") as Array).size(), 1, "only the last 3 s: standing still, the old prints drop")


func test_keylogger_replays_a_lane_then_shards_along_the_path() -> void:
	var k := await _keylogger()
	k.set(&"_next", 99.0)
	var start := StageRoom.floor_rect().get_center() + Vector2(-300, 120)
	game.player.global_position = start
	await _walk(Vector2(7, 0), 60)
	k.set(&"_next", 0.0)
	await wait_physics_frames(2)
	assert_eq(int(k.get(&"key")), 1, "the tell")
	var lanes := (k.call(&"heap_marks") as Array).filter(func(m: Dictionary) -> bool: return m["kind"] == "lane")
	assert_gt(lanes.size(), 0, "a red LANE along the path")
	assert_gt((k.call(&"card_tells") as Array).size(), 0, "Anticipation reads it")
	# Stand on the path: the shards hit.
	game.player.global_position = start + Vector2(200, 0)
	RunState.invincible = false
	var hit := false
	for i in 120:
		await wait_physics_frames(1)
		if int(k.get(&"hits")) > 0:
			hit = true
			break
	RunState.invincible = true
	assert_true(hit, "the line of shards hurts on the path")
	assert_eq(int(k.get(&"replays")), 1)


func test_keylogger_stalls_with_a_question_mark_when_nothing_was_recorded() -> void:
	var k := await _keylogger()
	k.set(&"_next", 99.0)
	await wait_seconds(Tuning.kernel_keylogger_record + 0.2)
	k.set(&"_next", 0.0)
	await wait_physics_frames(2)
	assert_eq(int(k.get(&"stalls")), 1, "standing still: nothing to replay")
	assert_eq(String(k.get(&"kit_badge")), "q", "a ? over it")


func test_keylogger_blink_leaves_a_gap_and_half_hp_rushes() -> void:
	var k := await _keylogger()
	k.set(&"_next", 99.0)
	game.player.global_position = StageRoom.floor_rect().get_center() + Vector2(-300, 120)
	await _walk(Vector2(6, 0), 20)
	game.player.global_position += Vector2(Tuning.kernel_keylogger_break + 20.0, 0)
	await _walk(Vector2(6, 0), 20)
	assert_true((k.get(&"points") as Array).has(Vector2.INF), "a blink leaves a gap")
	(Component.find(k, Health) as Health).hp_ratio = 0.45
	var at: Vector2 = k.global_position
	k.set(&"_next", 0.0)
	for i in 120:
		await wait_physics_frames(1)
		if int(k.get(&"rushes")) > 0:
			break
	assert_eq(int(k.get(&"rushes")), 1, "at half HP the replay is a contact rush")
	await wait_physics_frames(30)
	assert_gt((k.global_position as Vector2).distance_to(at), 40.0, "it runs the path from its own spot")


func test_keylogger_drops_the_key_card() -> void:
	var k := await _keylogger()
	_kill(k)
	await wait_physics_frames(3)
	assert_eq(game.key, &"floor", "the boss key card")


# --- ROOT ------------------------------------------------------------------------------------------

func _root(kills := 0) -> RootBoss:
	await _boot(7, 3, "boss")
	game.kills = kills
	if kills > 0:
		game.tally = {"beetle": 40, "rootkit": 25, "leak0": 10, "bomb": 3}
		# A fresh ROOT reads the count as it spawns.
		for e in _foes():
			e.queue_free()
		await wait_physics_frames(2)
		game.boss = null
		CardFoes.spawn("boss", StageRoom.floor_rect().get_center() + Vector2(0, -120), 3)
		await wait_physics_frames(3)
	return game.boss as RootBoss


func test_root_entrance_rolls_the_label_and_cannot_be_hit() -> void:
	var r := await _root(212)
	assert_eq(r.act, RootBoss.Act.ENTER)
	assert_eq(r.count, 212)
	assert_lt(r.label_value(), 212, "the label rolls up")
	assert_false(_hit(r, 50.0), "it cannot be hit yet")
	await wait_seconds(Tuning.kernel_root_entrance + 0.1)
	assert_ne(r.act, RootBoss.Act.ENTER)
	assert_eq(r.label_value(), 212, "up to the run's kill count")


func test_root_plates_follow_the_kill_count_in_steps() -> void:
	assert_eq(RootBoss.plates_for(0), 2)
	assert_eq(RootBoss.plates_for(149), 2)
	assert_eq(RootBoss.plates_for(150), 3)
	assert_eq(RootBoss.plates_for(300), 4)
	assert_eq(RootBoss.plates_for(450), 5)
	assert_eq(RootBoss.plates_for(2000), 5, "a cap")
	var r := await _root(212)
	assert_eq(r.plates, 3)
	await wait_seconds(Tuning.kernel_root_entrance + 0.1)
	var h := Component.find(r, Health) as Health
	_hit(r, Tuning.kernel_root_plate_hp - 1.0)
	assert_eq(h.hp_ratio, 1.0, "a plate soaks the hit")
	assert_eq(r.plates, 3)
	_hit(r, 2.0)
	assert_eq(r.plates, 2, "then breaks off")
	assert_eq(r.plates_broken, 1)
	for i in 2:
		_hit(r, Tuning.kernel_root_plate_hp)
	assert_eq(r.plates, 0)
	_hit(r, 10.0)
	assert_lt(h.hp_ratio, 1.0, "then the HP takes it")
	assert_lt(r.label_value(), 212, "the label counts down with it")


func test_root_phase_1_runs_echoes_ring_and_slam_in_order() -> void:
	_tune("kernel_root_idle", 0.3)
	var r := await _root(212)
	assert_eq(r.echo_kinds, ["beetle", "rootkit", "leak0"] as Array[String], "the 3 most-killed kinds")
	var seen: Array[StringName] = []
	var echoed := false
	var ring_shards := false
	for i in 900:
		await wait_physics_frames(1)
		if r.attacks_done.size() > seen.size():
			seen.append(r.attacks_done[-1])
		if not r.echoes.is_empty():
			echoed = true
		for s in get_tree().get_nodes_in_group(&"enemy_projectile"):
			if (s as Node).has_meta(&"card_shard"):
				ring_shards = true
		if seen.size() >= 3:
			break
	assert_eq(seen, [RootBoss.ECHOES, RootBoss.RING, RootBoss.SLAM] as Array[StringName], "THE TALLY's fixed order")
	assert_true(echoed, "echoes came")
	assert_true(ring_shards, "the TALLY RING is shards")
	var e: Node = r.echoes[0] if not r.echoes.is_empty() else null
	assert_not_null(e)
	assert_true(String(e.get(&"card_look")) in r.echo_kinds, "an echo wears a most-killed kind")
	var left := r.plate_left
	_kill(e)
	await wait_physics_frames(2)
	assert_almost_eq(r.plate_left, left - Tuning.kernel_root_echo_chip, 0.01, "an echo killed chips the front plate")


func test_root_card_slam_hits_inside_its_zone() -> void:
	_tune("kernel_root_idle", 0.2)
	var r := await _root(0)
	await wait_seconds(Tuning.kernel_root_entrance + 0.1)
	r.set(&"_cycle", 2)   # the slam next
	r.set(&"_left", 0.0)
	r.act = RootBoss.Act.IDLE
	await wait_physics_frames(2)
	assert_eq(r.act, RootBoss.Act.SLAM_TELL)
	assert_true(r.slam_rect.size.x > 0.0, "a red rectangle ZONE")
	var marks := r.heap_marks()
	assert_eq(marks[0]["kind"], "rect")
	game.player.global_position = r.slam_rect.get_center()
	RunState.invincible = false
	await wait_seconds(Tuning.kernel_root_slam_tell + 0.1)
	RunState.invincible = true
	assert_eq(r.slam_hits, 1, "standing in it hurts")


func test_root_rips_the_minimap_once_and_shooting_it_snaps_it_home() -> void:
	var r := await _root(0)
	await wait_seconds(Tuning.kernel_root_entrance + 0.1)
	r.plates = 0
	(Component.find(r, Health) as Health).hp_ratio = Tuning.kernel_root_rip_at - 0.01
	await wait_physics_frames(2)
	assert_eq(r.rip_state, 1, "at 85% it rips the map")
	assert_true(game.hud.map_ripped, "the HUD's minimap is gone")
	assert_not_null(r.rip)
	assert_true((r.heap_marks() as Array).any(func(m: Dictionary) -> bool: return m["kind"] == "seam"), "the seam's cells")
	var lit := RootBoss.SEAM_ORDER[r.seam_step]
	await wait_seconds(KernelFoe.ktell(Tuning.kernel_root_seam_tell) + 0.05)
	assert_true(r.seam_burn, "a cell burns after its tell")
	game.player.global_position = RootBoss.seam_cells()[lit].get_center()
	RunState.invincible = false
	await wait_physics_frames(3)
	RunState.invincible = true
	assert_eq(r.seam_hits, 1, "standing in a burning cell hurts")
	_kill(r.rip)
	await wait_physics_frames(2)
	assert_eq(r.rip_state, 2, "shot down: it snaps home")
	assert_false(game.hud.map_ripped)
	assert_eq(r.act, RootBoss.Act.STAGGER, "the boss staggers")
	(Component.find(r, Health) as Health).hp_ratio = 0.7
	await wait_physics_frames(3)
	assert_eq(r.attacks_done.count(RootBoss.RIP), 1, "gone for the fight")


# --- the long fights: inside the room, smooth, never stalled ---------------------------------------

func _long_fight(body: Node2D, seconds: float, progress: Callable) -> void:
	var f := StageRoom.floor_rect()
	var last := body.global_position
	var worst := 0.0
	var outside := 0
	var p0: Variant = progress.call()
	var still_since := 0
	var longest_still := 0
	var n := int(seconds * 60.0)
	for i in n:
		# The player circles the room's middle (and gets in the way).
		var a := TAU * i / 240.0
		game.player.global_position = f.get_center() + Vector2(cos(a) * 260.0, sin(a) * 140.0 + 80.0)
		await wait_physics_frames(1)
		if not is_instance_valid(body):
			break
		var p := body.global_position
		worst = maxf(worst, p.distance_to(last))
		if not f.has_point(p):
			outside += 1
		if p.distance_to(last) < 0.01:
			still_since += 1
			longest_still = maxi(longest_still, still_since)
		else:
			still_since = 0
		last = p
	assert_eq(outside, 0, "never off the floor")
	assert_lt(worst, 30.0, "no teleport: at most a few px a tick")
	assert_ne(progress.call(), p0, "it kept attacking")
	assert_lt(longest_still, int(seconds * 60.0 * 0.5), "never stalled for long")


func test_root_long_fight_stays_in_the_room() -> void:
	var r := await _root(212)
	await _long_fight(r, 40.0, func() -> int: return r.attacks_done.size())
	# Through the rip too.
	r.plates = 0
	(Component.find(r, Health) as Health).hp_ratio = 0.8
	await _long_fight(r, 15.0, func() -> int: return r.attacks_done.size() * 100 + r.seam_step)


func test_keylogger_long_fight_stays_in_the_room() -> void:
	var k := await _keylogger()
	await _long_fight(k, 40.0, func() -> int: return int(k.get(&"replays")) + int(k.get(&"stalls")))
	(Component.find(k, Health) as Health).hp_ratio = 0.4
	await _long_fight(k, 20.0, func() -> int: return int(k.get(&"rushes")) + int(k.get(&"stalls")))
