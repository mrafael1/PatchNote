extends GutTest
## M124 (owner 2026-12-12, the "Living light" mockup: "light is current"): THE BOOT SECTOR's room is
## lit by its own machine. The baked room draws through the light shader (Floor child) in the boot
## stage only; its door buses (the baked ones, KitProps.bus_path) are powered from the doors inward
## when a fight room wakes; a kill sends a pulse along the nearest bus to its door; a clear sends one
## out on every bus; shots, doors and bits light the floor and wear halos. All fail on M123 (no
## RoomLight, no Floor child, no bus_path).

const TEST_LOG := "user://m124_check/runs.jsonl"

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
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	Telemetry.log_path = Telemetry.DEFAULT_PATH


func _boot(stage_no := 0) -> void:
	CardGame.next_seed = 7
	CardGame.next_stage_no = stage_no
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func _room_of(wing: String, kind: String) -> StageRoom:
	for r in game.stage.rooms:
		if r.wing == wing and r.kind == kind:
			return r
	return null


func test_the_bus_path_is_the_one_the_floor_bakes() -> void:
	# The lit bus must sit on the baked one: dress() now draws bus_path's points.
	var cols := StageRoom.BASE_COLS
	var rows := StageRoom.BASE_ROWS
	for salt in [3, 77, 4021]:
		var g := KitBuf.new(cols * 16, rows * 16)
		KitProps.dress(g, cols, rows, ["w"], [], [], salt, "normal", true, true)
		var pts := KitProps.bus_path("w", cols, rows, [], salt, false)
		assert_eq(pts.size(), 4, "a run, a jog, a run")
		var mid: Array = pts[1]
		assert_eq(g.at(mid[0], mid[1]), KitArt.c("floor", 3), "the baked bus passes its corner")
	var stub := KitProps.bus_path("e", cols, rows, [], 5, true)
	assert_eq(stub.size(), 2, "a special room's bus is a stub")


func test_only_the_boot_stage_lights_its_floor() -> void:
	await _boot()
	assert_not_null(game.room_view.light, "THE BOOT SECTOR is lit")
	var fl := game.room_view.get_node("Floor") as Node2D
	assert_true(fl.material is ShaderMaterial, "its floor draws through the light shader")
	assert_true(fl.show_behind_parent, "under the doors, traces and plates")
	game.free()
	await _boot(1)
	assert_not_null(game.room_view.light, "M124.1: THE BOARD is lit too")
	assert_eq(game.room_view.light.ramp, KitProps.bus_ramp(), "its buses carry gold power")
	game.free()
	await _boot(2)
	assert_not_null(game.room_view.light, "M124.2: THE HEAP is lit too")
	game.free()
	await _boot(3)
	assert_not_null(game.room_view.light, "M124.3: THE KERNEL is lit too")
	game.free()
	await _boot(4)
	assert_not_null(game.room_view.light, "M124.4: RASTER is lit too")
	game.free()
	await _boot(5)
	assert_not_null(game.room_view.light, "M124.5: NETWORK is lit too")
	game.free()
	await _boot(6)
	assert_not_null(game.room_view.light, "M124.6: SOURCE is lit too: every stage is")
	game.room_view.biome = "unknown"   # a look with no light of its own
	game.room_view.show_room(game.room())
	assert_null(game.room_view.light, "a look RoomLight does not know is not lit")
	assert_null((game.room_view.get_node("Floor") as Node2D).material, "its floor is drawn as baked")


func test_a_fight_room_wakes_then_kills_and_the_clear_pulse_to_the_doors() -> void:
	await _boot()
	var room := _room_of("e", StageRoom.NORMAL)
	game.enter_room(room.index, "w")
	var light: RoomLight = game.room_view.light
	assert_false(light.buses.is_empty(), "its door buses")
	assert_almost_eq(light.power(), 0.0, 0.001, "asleep when shown")
	assert_almost_eq(light.ambient(), RoomLight.AMB_ASLEEP, 0.001)
	await wait_seconds(RoomLight.WAKE_DELAY + RoomLight.WAKE_S + 0.2)
	assert_almost_eq(light.power(), 1.0, 0.001, "awake: the buses are powered")
	assert_gt(light.segs.size(), 0, "the powered buses light the floor")
	light.pulses.clear()
	var px: Array[Vector2i] = light.buses[0]["px"]
	light.on_kill(Vector2(px[-1]))
	assert_eq(light.pulses.size(), 1, "a kill sends a pulse")
	assert_lt(float(light.pulses[0]["v"]), 0.0, "toward the door")
	light.pulses.clear()
	room.cleared = true
	light.tick(0.016, game.room_view)
	assert_eq(light.pulses.size(), light.buses.size(), "the clear sends one out on every bus")
	assert_gte(light.clear_t, 0.0)
	for i in 200:
		light.tick(0.016, game.room_view)
	assert_gt(light.ambient(), RoomLight.AMB_FIGHT, "a cleared room settles brighter")


func test_a_kill_in_the_boot_stage_reaches_the_room_light() -> void:
	await _boot()
	var room := _room_of("e", StageRoom.NORMAL)
	game.enter_room(room.index, "w")
	var light: RoomLight = game.room_view.light
	light.pulses.clear()
	var foe := Node2D.new()
	foe.global_position = StageRoom.middle()
	add_child_autofree(foe)
	game._on_enemy_killed(foe, null)
	assert_eq(light.pulses.size(), 1, "the game tells the room light about the kill")
	assert_ne(game.kill_shake(game._kill_shake_at + 10), Vector2.ZERO, "and the camera kicks")
	assert_eq(game.kill_shake(game._kill_shake_at + CardGame.KILL_SHAKE_MS), Vector2.ZERO, "briefly")


func test_shots_doors_and_bits_light_the_floor_and_wear_halos() -> void:
	await _boot()
	var room := _room_of("e", StageRoom.NORMAL)
	game.enter_room(room.index, "w")
	var light: RoomLight = game.room_view.light
	await wait_physics_frames(2)
	var doors := 0
	for side: String in room.sides():
		doors += 1
	assert_gte(light.halos.size(), doors, "each door's lock wears a halo")
	var shot := Node2D.new()
	shot.add_to_group(&"player_projectile")
	shot.global_position = StageRoom.middle()
	var before := light.points.size()
	add_child(shot)   # a stand-in, gone before the game's next frame reads its shots
	light.on_shot(StageRoom.middle() / RoomView.PX)
	light.tick(0.016, game.room_view)
	shot.free()
	assert_eq(light.points.size(), before + 2, "the shot and its muzzle light the floor")
	var gold := KitArt.c("gold", 4)
	var golds := 0
	for h: Array in light.halos:
		if h[2] == gold:
			golds += 1
	assert_gte(golds, 2, "both wear a gold halo")
	var tex := RoomView.halo(6, gold)
	assert_gt(tex.at(6, 6).a, tex.at(6, 1).a, "a halo's rings step up to its middle")


## M124.1: a stand-in for CardBoss: what RoomLight reads of it.
class FakeBoss extends Node2D:
	var card_boss := true
	var k := 0.0

	func tell_progress() -> float:
		return k


func test_m124_1_the_boards_lamps_and_monitors_are_recorded() -> void:
	var cols := StageRoom.BASE_COLS
	var rows := StageRoom.BASE_ROWS
	var found := 0
	for salt in [3, 77, 4021, 9]:
		var lamps: Array = []
		KitProps.dress(KitBuf.new(cols * 16, rows * 16), cols, rows, ["w", "e"], [], [], salt, "normal", true, true, lamps)
		found += lamps.size()
		for q: Array in lamps:
			assert_true(q[2] is Color, "each with its colour")
	assert_gt(found, 4, "the side lamps at least (two a side, off the doors)")


func test_m124_1_a_boss_tell_is_a_brownout_and_its_release_flashes() -> void:
	await _boot(1)
	var light: RoomLight = game.room_view.light
	var room := game.room()
	room.cleared = true
	light.show(room, "")
	var calm := light.ambient()
	var boss := FakeBoss.new()
	boss.add_to_group(&"enemy")
	add_child(boss)   # a stand-in, gone before the game's next frame reads its enemies
	boss.k = 0.8
	light.tick(0.016, game.room_view)
	assert_almost_eq(light.drain(), 0.8, 0.001, "the buses drain toward the boss")
	assert_almost_eq(light.ambient(), calm - RoomLight.BROWNOUT * 0.8, 0.001, "the room dims")
	assert_gt(light.pulses.size(), 0, "power runs to the boss")
	boss.k = 0.0
	light.tick(0.016, game.room_view)
	assert_gt(light.ambient(), calm, "the release flashes")
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	boss.k = 0.9
	light.tick(0.3, game.room_view)
	boss.k = 0.0
	light.tick(0.016, game.room_view)
	assert_almost_eq(light.ambient(), calm, 0.001, "no flash under reduce_flashing")
	boss.free()


func test_m124_2_the_heaps_blocks_blink_a_kill_frees_one_and_the_clear_defrags() -> void:
	var cols := StageRoom.BASE_COLS
	var rows := StageRoom.BASE_ROWS
	var tiles := 0
	for q: Rect2i in KitHeap.cells(cols, rows, 11):
		tiles += q.size.x * q.size.y
	assert_eq(tiles, (cols - 2) * (rows - 3), "the blocks tile the floor")
	await _boot(2)
	var room: StageRoom = null
	for r in game.stage.rooms:
		if r.kind == StageRoom.NORMAL and not r.cleared and room == null:
			room = r
	game.enter_room(room.index, "")
	var light: RoomLight = game.room_view.light
	assert_true(light.buses.is_empty(), "no buses: its light is its memory")
	assert_gt(light.cells.size(), 20, "its blocks")
	light.awake_t = 5.0   # awake
	var lit := {}
	for i in 12:
		light.tick(0.3, game.room_view)
		for k in light.cells.size():
			if light.cell_state[k] == 1:
				lit[k] = true
	assert_gt(lit.size(), 4, "blocks are allocated over time")
	assert_lt(light.rects.size(), light.cells.size(), "not all at once")
	var at := Vector2(light.cells[3].get_center())
	light.on_kill(at)
	light.tick(0.016, game.room_view)
	assert_eq(light.cell_state[3], 2, "a kill frees the block under it: a flash...")
	light.tick(RoomLight.FREE_FLASH + 0.05, game.room_view)
	assert_eq(light.cell_state[3], 0, "...then it is dark")
	room.cleared = true
	light.tick(0.016, game.room_view)
	light.tick(RoomLight.SWEEP_S * 0.95, game.room_view)
	var on := 0
	for k in light.cells.size():
		on += 1 if light.cell_state[k] != 0 else 0
	assert_gt(on, light.cells.size() * 3 / 4, "the clear's defrag sweep lights the room")


func test_m124_3_the_kernels_rings_ripple_a_kill_flashes_its_ring_the_clear_powers_them() -> void:
	var cols := StageRoom.BASE_COLS
	var rows := StageRoom.BASE_ROWS
	var dots := 0
	for i in 3:
		dots += KitKernel.ring_dots(cols, rows, i).size()
	assert_gt(dots, 100, "the rings' dots, as dress() draws them")
	await _boot(3)
	var room: StageRoom = null
	for r in game.stage.rooms:
		if r.kind == StageRoom.NORMAL and not r.cleared and room == null:
			room = r
	game.enter_room(room.index, "")
	var light: RoomLight = game.room_view.light
	assert_eq(light.rings.size(), 3, "three privilege rings")
	light.awake_t = 5.0
	var peak := PackedFloat32Array([0.0, 0.0, 0.0])
	var low := PackedFloat32Array([9.0, 9.0, 9.0])
	for f in 60:
		light.tick(RoomLight.RIPPLE_S / 40.0, game.room_view)
		for i in 3:
			peak[i] = maxf(peak[i], light.ring_k[i])
			low[i] = minf(low[i], light.ring_k[i])
	for i in 3:
		assert_gt(peak[i], 0.8, "the ripple reaches ring %d" % i)
		assert_lt(low[i], 0.2, "and leaves it")
	var on_ring := Vector2(light.rings[1].x + light.rings[1].z, light.rings[1].y)
	light.on_kill(on_ring)
	light.tick(0.016, game.room_view)
	assert_gt(light.ring_k[1], 1.0, "a kill flashes the ring it fell on")
	room.cleared = true
	light.tick(0.016, game.room_view)
	light.tick(RoomLight.RING_FLASH_S, game.room_view)
	for i in 3:
		assert_gt(light.ring_k[i], 0.5, "the clear powers ring %d" % i)


func test_m124_4_rasters_beam_sweeps_lights_the_triads_a_kill_redraws_its_row() -> void:
	await _boot(4)
	var room: StageRoom = null
	for r in game.stage.rooms:
		if r.kind == StageRoom.NORMAL and not r.cleared and room == null:
			room = r
	game.enter_room(room.index, "")
	var light: RoomLight = game.room_view.light
	assert_gt(light.triads.size() + light.hots.size(), 0, "the floor's triads and hot patches")
	light.awake_t = 5.0
	var top := 32.0
	var bottom := (StageRoom.rows - 1) * 16.0
	var seen_bottom := false
	var flared := {}
	for f in 80:
		light.tick(RoomLight.BEAM_S / 60.0, game.room_view)
		seen_bottom = seen_bottom or light.beam_y > bottom - 20.0
		for i in light.triad_k.size():
			if light.triad_k[i] > 0.9:
				flared[i] = true
	assert_true(seen_bottom, "the beam sweeps the floor")
	assert_eq(flared.size(), light.triads.size(), "it flares every triad it passes")
	var low := 9.0
	for k in light.triad_k:
		low = minf(low, k)
	assert_lt(low, 0.6, "and they fade")
	light.on_kill(Vector2(100, 120))
	light.tick(0.016, game.room_view)
	var line := false
	for i in light.rects.size():
		line = line or (absf(light.rects[i].y - 119.0) < 0.1 and light.rects[i].w == 2.0)
	assert_true(line, "a kill redraws its row")
	assert_gt(light.beam_y, top - 1.0, "the beam stays on the screen")


func test_m124_5_networks_packets_run_the_trays_a_kill_bursts_them_a_boss_floods_them() -> void:
	await _boot(5)
	var room: StageRoom = null
	for r in game.stage.rooms:
		if r.kind == StageRoom.NORMAL and not r.cleared and room == null:
			room = r
	game.enter_room(room.index, "")
	var light: RoomLight = game.room_view.light
	assert_eq(light.trays.size(), KitNetwork.tray_rows(StageRoom.rows).size() + KitNetwork.tray_cols(StageRoom.cols).size(), "every tray")
	light.awake_t = 5.0
	var moved := false
	for f in 30:
		var before := light.packets.map(func(p: Dictionary) -> float: return float(p["pos"]))
		light.tick(0.05, game.room_view)
		moved = moved or (not before.is_empty() and float(light.packets[0]["pos"]) != float(before[0]))
	assert_gt(light.packets.size(), 3, "packets are sent")
	assert_true(moved, "and run along the trays")
	light.packets.clear()
	light.on_kill(Vector2(200, 100))
	assert_eq(light.packets.size(), 4, "a kill bursts packets both ways along a tray of each kind")
	var boss := FakeBoss.new()
	boss.add_to_group(&"enemy")
	boss.position = Vector2(300, 120) * RoomView.PX
	add_child(boss)
	boss.k = 0.6
	light.tick(0.016, game.room_view)
	light.tick(0.016, game.room_view)   # the brownout is read after the packets move: one frame late
	var toward := 0
	for p: Dictionary in light.packets:
		var tr: Array = light.trays[int(p["tray"])]
		var target: float = (300.0 if bool(tr[0]) else 110.0)
		toward += 1 if signf(float(p["v"])) == signf(target - float(p["pos"])) else 0
	assert_eq(toward, light.packets.size(), "a boss's tell floods every packet toward it")
	boss.free()


func test_m124_6_sources_pointer_runs_the_code_a_kill_sets_a_breakpoint_the_clear_compiles() -> void:
	await _boot(6)
	var room: StageRoom = null
	for r in game.stage.rooms:
		if r.kind == StageRoom.NORMAL and not r.cleared and room == null:
			room = r
	game.enter_room(room.index, "")
	var light: RoomLight = game.room_view.light
	assert_gt(light.code.size(), 8, "the room's code lines")
	light.awake_t = 5.0
	var run := {}
	for f in 60:
		light.tick(RoomLight.STEP_S, game.room_view)
		run[light.exec_trace[0]] = true
	assert_gt(run.size(), 8, "the pointer steps through the code")
	var lit := 0
	for k in light.line_k:
		lit += 1 if k > 0.05 else 0
	assert_between(lit, 1, RoomLight.TRACE.size(), "it lights the line it runs and a short trace")
	var line := light.code[5]
	light.on_kill(Vector2(100, float(line["y"]) + 1.0))
	light.tick(0.016, game.room_view)
	assert_true(5 in light.breaks, "a kill sets a breakpoint on its line")
	assert_gt(light.line_k[5], 1.0, "and flashes it")
	room.cleared = true
	light.tick(0.016, game.room_view)
	light.tick(RoomLight.COMPILE_S * 0.98, game.room_view)
	lit = 0
	for k in light.line_k:
		lit += 1 if k > 0.05 else 0
	assert_gt(lit, light.code.size() / 3, "the clear compiles the file: a sweep of lit lines")
