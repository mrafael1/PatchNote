extends GutTest
## M145.2 (stage fixes before the playtest): ROOT's MINIMAP RIP shot down during SCAN or CRACK no
## longer cancels the phase change; a GARBAGE COLLECTOR walked out on alive puts what it ate back
## on that room's floor; V-SYNC TEAR never slides the player past the floor (out of an open door).
## The rip-during-SCAN/CRACK, collector-left-alive and tear tests fail without M145.2; the stagger
## between phases and the killed collector are guards that the fixes left the old paths alone.

const TEST_LOG := "user://m145_2_check/runs.jsonl"

var game: CardGame


func before_each() -> void:
	SaveGame.go_inert()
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
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	SaveGame.go_inert()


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


func _kill(e: Node) -> void:
	(Component.find(e, Health) as Health).kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))


func _clear() -> void:
	for round_n in 3:
		for e in _foes():
			var h := Component.find(e, Health) as Health
			if h != null and not h.dead:
				_kill(e)
		await wait_physics_frames(3)


# --- ROOT: the rip shot down mid phase change --------------------------------------------------------

func _root() -> RootBoss:
	await _boot(7, 3, "boss")
	var r := game.boss as RootBoss
	while r.act == RootBoss.Act.ENTER:
		await wait_physics_frames(1)
	r.plates = 0
	return r


func _hp(r: Node) -> Health:
	return Component.find(r, Health) as Health


func test_shooting_the_rip_during_scan_still_copies_the_card_in() -> void:
	var r := await _root()
	_hp(r).hp_ratio = 0.6   # past the rip's 85% and phase 2's 66% at once
	await wait_physics_frames(2)
	assert_eq(r.act, RootBoss.Act.SCAN, "phase 2 scans first")
	assert_eq(r.rip_state, 1, "the rip is out")
	assert_not_null(r.rip)
	_kill(r.rip)
	await wait_physics_frames(2)
	assert_eq(r.rip_state, 2, "shot down: it snaps home")
	assert_false(game.hud.map_ripped)
	assert_eq(r.act, RootBoss.Act.SCAN, "no stagger in the middle of the scan")
	var n := 0
	while r.act == RootBoss.Act.SCAN and n < 600:
		await wait_physics_frames(1)
		n += 1
	assert_false(r.copies.is_empty(), "the copies came in")
	assert_eq(game.offline_veil.scan_u, -1.0, "the scanline finished")


func test_shooting_the_rip_during_crack_still_sheds_to_the_core() -> void:
	var r := await _root()
	_hp(r).hp_ratio = 0.6
	await wait_physics_frames(2)
	var n := 0
	while r.act == RootBoss.Act.SCAN and n < 600:
		await wait_physics_frames(1)
		n += 1
	assert_eq(r.rip_state, 1, "the rip is still out")
	_hp(r).hp_ratio = 0.3
	await wait_physics_frames(2)
	assert_eq(r.act, RootBoss.Act.CRACK, "phase 3 cracks the casing first")
	_kill(r.rip)
	await wait_physics_frames(2)
	assert_eq(r.rip_state, 2)
	n = 0
	while not r.core and n < 600:
		await wait_physics_frames(1)
		n += 1
	assert_true(r.core, "the casing came off")
	assert_eq(r.card_look, "root_core")


func test_shooting_the_rip_between_phases_still_staggers() -> void:
	var r := await _root()
	_hp(r).hp_ratio = Tuning.kernel_root_rip_at - 0.01
	await wait_physics_frames(2)
	assert_eq(r.rip_state, 1)
	_kill(r.rip)
	await wait_physics_frames(2)
	assert_eq(r.act, RootBoss.Act.STAGGER, "the old stagger stays outside the phase changes")


# --- GARBAGE COLLECTOR: walked out on alive -------------------------------------------------------

func _bits_on_floor() -> int:
	var n := 0
	for p in get_tree().get_nodes_in_group(&"pickup"):
		if not p.is_queued_for_deletion() and StringName(p.get(&"weapon_id")) == CardGame.BIT:
			n += 1
	return n


func _kept_bits(room_index: int) -> int:
	var n := 0
	for d: Dictionary in game.floor_items.get(room_index, []):
		if StringName(d["id"]) == CardGame.BIT:
			n += 1
	return n


func test_a_collector_left_alive_gives_its_bits_back_to_the_room() -> void:
	await _boot(7, 2)
	await _clear()
	var mid := StageRoom.floor_rect().get_center()
	game.player.global_position = mid + Vector2(0, 260)
	var col := HeapFoes.spawn("collector", mid)
	await wait_physics_frames(2)
	assert_not_null(col)
	var was := game.current
	var other := -1
	for i in game.stage.rooms.size():
		if i != was and other < 0:
			other = i
	var lying := _bits_on_floor()
	col.set(&"eaten", 3)
	col.set(&"heap_bits", roundi(3 * Tuning.heap_collector_bonus))
	game.enter_room(other, "")
	assert_eq(_kept_bits(was), lying + 3, "the 3 bits it ate are in the room's floor memory")
	await wait_physics_frames(2)
	game.enter_room(was, "")
	await wait_physics_frames(2)
	assert_gte(_bits_on_floor(), lying + 3, "back in the room, they lie on the floor")


func test_a_killed_collector_pays_only_its_kill() -> void:
	await _boot(7, 2)
	await _clear()
	var mid := StageRoom.floor_rect().get_center()
	var col := HeapFoes.spawn("collector", mid)
	await wait_physics_frames(2)
	col.set(&"eaten", 3)
	col.set(&"heap_bits", roundi(3 * Tuning.heap_collector_bonus))
	var was := game.current
	_kill(col)
	await wait_physics_frames(3)
	var lying := _bits_on_floor()
	var before := game.floor_items.duplicate(true)
	await wait_physics_frames(2)
	assert_eq(game.floor_items, before, "a kill writes no floor memory")
	var other := 0 if was != 0 else 1
	game.enter_room(other, "")
	assert_eq(_kept_bits(was), lying, "only what lies on the floor is kept")


# --- V-SYNC TEAR: never out of the room ------------------------------------------------------------

func test_the_tear_never_slides_the_player_past_the_floor() -> void:
	await _boot(7, 4)
	await _clear()
	var t := VsyncTear.new()
	t.game = game
	game.world.add_child(t)
	await wait_physics_frames(1)
	var fr := StageRoom.floor_rect()
	var area := StageEvent.half_rect(0)
	t.half = 0
	game.player.global_position = Vector2(fr.end.x - 40.0, area.get_center().y)
	# An open door's gap stops enemies only: with nothing in the player's way it slides on.
	var mask := game.player.collision_mask
	game.player.collision_mask = 0
	t.slide(Vector2(VsyncTear.slide_px(), 0.0))
	game.player.collision_mask = mask
	assert_true(fr.has_point(game.player.global_position), "the player stays on the floor (at %s)" % game.player.global_position)
	assert_lte(game.player.global_position.x, fr.end.x - 14.0 + 0.01)
	t.queue_free()
