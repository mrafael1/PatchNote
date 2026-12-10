extends SceneTree
## M111a: windowed captures of stage 5, THE NETWORK (shown as STAGE 6), for the builder to look at:
## the biome (the start room and a fight room), each of its five enemies mid-attack, a LAG room
## (the door plate and the minimap mark, the ghost, the red flash), then the two M110b fixes in
## stage 4's boss room (the boss's name on its plate, DOUBLE BUFFER's posts clear of the minimap).
## M111b (`--only=c`): the minimap's six pips, MAN-IN-THE-MIDDLE (its cone, caught shots, the LANE,
## the return volley, a flank, the key card), DDOS.EXE (its bar and name, the shield, each node's
## attack, nodes down, FLOOD's bars and crossing gaps, the ring walls, UNPLUGGED's lane, the roll,
## the stuck ball, the eject and the end summary), then VSYNC.SYS as a mid-run boss (FRAME DROP's
## spots, its reward) and the armory's line before stage 6.
##
##   godot --path . -s tools/card_network_shots.gd -- [out_dir] [--only=a|b|c]
##
## Real window at 1602 x 900. Never opens the save (the run scene does not). The player is
## invincible. A hard timer quits the tool whatever happens.

const HARD_QUIT := 480.0
var _dir := "res://.check/m111a"
var _only := ""
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[card_network_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame
	await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s.png" % [_dir, name]
	print("[card_network_shots] %s (%d)" % [path, image.save_png(path)])


func _clear() -> void:
	for group: StringName in [&"enemy", &"enemy_projectile", &"network_bait"]:
		for e in get_nodes_in_group(group):
			e.queue_free()
	await _wait(4)


## Waits until `node`'s `prop` is `value` (at most `frames`).
func _until(node: Object, prop: StringName, value: int, frames := 600) -> void:
	for i in frames:
		if not is_instance_valid(node) or int(node.get(prop)) == value:
			return
		await physics_frame


## The player walks from `from` by `step` a tick for `frames` ticks.
func _walk(from: Vector2, step: Vector2, frames: int) -> void:
	for i in frames:
		_game.player.global_position = from + step * float(i)
		await physics_frame


func _boot(stage_no: int, room := "") -> void:
	var card_game: GDScript = load("res://card/card_game.gd")
	card_game.next_seed = 7
	card_game.next_stage_no = stage_no
	card_game.next_room = room
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	card_game.next_room = ""
	await _wait(40)
	root.get_node("RunState").invincible = true


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.trim_prefix("--only=")
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(Vector2i(1602, 900))
	for i in 6:
		await process_frame
	if _only == "c":
		await _run_c()
		print("[card_network_shots] done")
		quit(0)
		return
	if _only != "b":
		await _boot(5)
		await _shot("00_start_room")
		await _run_a()
		paused = false
		_game.queue_free()
		for i in 6:
			await process_frame
	if _only != "a":
		await _run_b()
	print("[card_network_shots] done")
	quit(0)


## The biome, the five enemies, LAG.
func _run_a() -> void:
	var foes: GDScript = load("res://card/card_foes.gd")
	var room_script: GDScript = load("res://card/stage_room.gd")
	var fr: Rect2 = room_script.floor_rect()
	var mid: Vector2 = fr.get_center()
	var stage: Object = _game.stage
	var events: Array = stage.event_rooms()

	# A fight room with blocks or props, as it is generated; then cleared.
	var pick := -1
	for r in stage.rooms:
		if r.kind == "normal" and not (r.index in events) and (r.blocks.size() + r.props.size()) > 1 and pick < 0:
			pick = r.index
	if pick >= 0:
		_game.enter_room(pick, String(stage.rooms[pick].doors.keys()[0]))
		await _wait(50)
		await _shot("01_fight_room")
		await _clear()
		await _wait(40)
		await _shot("02_fight_room_cleared")
	_game.enter_room(stage.start, "")
	await _wait(20)
	await _clear()
	var at: Vector2 = mid + Vector2(120, 140)
	_game.player.global_position = at

	# PING: the dashed echo line (its tell), then in flight.
	var ping: Node = foes.spawn("ping", mid + Vector2(-380, -120), 5)
	await _until(ping, &"fly", 1)
	await _wait(16)
	await _shot("10_ping_echo_line")
	await _until(ping, &"fly", 2)
	await _wait(14)
	await _shot("11_ping_in_flight")
	await _clear()

	# BOTNET: the master, its bots on their beams rushing; then a bot's return SPOT.
	_game.player.global_position = at
	var net: Node = foes.spawn("botnet", mid + Vector2(-300, -130), 5)
	await _wait(40)
	await _shot("12_botnet_bots_and_beams")
	var bots: Array = net.get(&"bots")
	if not bots.is_empty() and is_instance_valid(bots[0]):
		_kill(bots[0])
	for i in 400:
		await physics_frame
		var spot := false
		for m: Dictionary in net.call(&"heap_marks"):
			spot = spot or String(m["kind"]) == "spot"
		if spot:
			break
	await _wait(14)
	await _shot("13_botnet_bot_returns_spot")
	await _clear()

	# FIREWALL: its front toward the player, a shot stopped on it.
	_game.player.global_position = mid + Vector2(260, 60)
	var fw: Node = foes.spawn("firewall", mid + Vector2(-60, 0), 5)
	await _wait(50)
	var info: GDScript = load("res://core/damage_info.gd")
	fw.get_node("Health").take(info.make(1.0, &"projectile", &"player", fw.global_position + fw.get(&"front") * 40.0))
	await _wait(4)
	await _shot("14_firewall_front_blocks")
	_game.player.global_position = mid + Vector2(-330, -40)
	await _wait(14)
	await _shot("15_firewall_flanked")
	await _clear()

	# PHISHER: a real heart and a real bit beside its fakes (the hook stub).
	_game.player.global_position = at
	var ph: Node = foes.spawn("phisher", mid + Vector2(-260, -100), 5)
	await _wait(6)
	for n in 2:
		ph.set(&"_left", 0.0)
		var want: int = int(ph.get(&"dropped")) + 1
		for i in 300:
			await physics_frame
			if int(ph.get(&"dropped")) >= want:
				break
		await _wait(50)
	await _shot("16_phisher_fakes")
	await _clear()

	# LAG SPIKE: the mark on the player's ghost, then the rings landing on it.
	var ls: Node = foes.spawn("lagspike", mid + Vector2(-380, -150), 5)
	await _wait(6)
	await _walk(mid + Vector2(-260, 150), Vector2(4, 0), 80)
	ls.call(&"mark")
	await _walk(mid + Vector2(60, 150), Vector2(2, 0), 30)
	await _shot("17_lagspike_mark_on_ghost")
	await _walk(mid + Vector2(120, 150), Vector2(2, 0), 58)
	await _shot("18_lagspike_rings_land")
	await _clear()

	# LAG: the door plate into the room and the minimap mark, the ghost, then the red flash.
	var ev: Object = stage.rooms[events[0]]
	var before: Object = null
	for r in stage.rooms:
		for d: String in r.doors:
			if int(r.doors[d]) == ev.index and r.kind != "boss":
				before = r
	if before != null:
		before.cleared = true
		_game.enter_room(before.index, "")
		_game.room_view.signs = stage
		await _wait(30)
		await _shot("20_lag_door_plate_and_minimap")
	_game.enter_room(ev.index, String(ev.doors.keys()[0]))
	await _wait(30)
	await _shot("21_lag_room_enters")
	await _clear()
	var event: Object = _game.stage_event
	if event == null:
		# The clear ended it: a LAG of the tool's own, the same node.
		event = (load("res://card/network/lag_event.gd") as GDScript).new()
		event.game = _game
		_game.world.add_child(event)
	await _walk(mid + Vector2(-360, 120), Vector2(4, 0), 90)
	await _shot("22_lag_ghost_behind")
	var ghost: Vector2 = event.ghost_at()
	foes.shoot(ghost + Vector2(10, 0), Vector2.UP, 1.0)
	await _walk(mid + Vector2(0, 120), Vector2(4, 0), 10)
	await _shot("23_lag_ghost_red_flash")
	(load("res://core/save_game.gd") as GDScript).state().settings["reduce_flashing"] = true
	foes.shoot(event.ghost_at() + Vector2(10, 0), Vector2.UP, 1.0)
	await _walk(mid + Vector2(40, 120), Vector2(4, 0), 60)
	foes.shoot(event.ghost_at() + Vector2(10, 0), Vector2.UP, 1.0)
	await _walk(mid + Vector2(280, 120), Vector2(2, 0), 10)
	await _shot("24_lag_flash_reduce_flashing")
	(load("res://core/save_game.gd") as GDScript).state().settings["reduce_flashing"] = false
	await _clear()
	if is_instance_valid(event) and event != _game.stage_event:
		event.queue_free()   # the tool's own LAG

	# The elite room, the boss room (M111b: MAN-IN-THE-MIDDLE and DDOS.EXE; `--only=c` shows them at work).
	_game.dev_room("elite")
	await _wait(40)
	await _shot("30_elite_room")
	_game.dev_room("boss")
	await _wait(40)
	await _shot("31_boss_room")


func _kill(e: Node) -> void:
	var info: GDScript = load("res://core/damage_info.gd")
	e.get_node("Health").kill(info.make(999.0, &"projectile", &"player", e.global_position))


## The two M110b fixes, in THE RASTER's boss room.
func _run_b() -> void:
	await _boot(4, "boss")
	var room_script: GDScript = load("res://card/stage_room.gd")
	var fr: Rect2 = room_script.floor_rect()
	var low := Vector2(fr.get_center().x, fr.end.y - 170.0)
	_game.player.global_position = low
	await _shot("40_fix_boss_name_plate")
	var v: Node = _game.boss
	await _until(v, &"act", 3, 900)
	await _wait(40)
	await _shot("41_fix_boss_name_plate_sweep")
	v.get_node("Health").hp_ratio = 0.6
	await _until(v, &"act", 6, 1200)
	_game.player.global_position = low
	await _until(v, &"beat", 2)
	await _wait(16)
	await _shot("42_fix_double_buffer_posts")
	await _until(v, &"beat", 0)
	await _wait(8)
	await _shot("43_fix_double_buffer_swapped")


## Holds the player `at` until `node`'s `prop` is `value` (at most `frames`).
func _hold(at: Vector2, node: Object, prop: StringName, value: int, frames := 900) -> void:
	for i in frames:
		if not is_instance_valid(node) or int(node.get(prop)) == value:
			return
		_game.player.global_position = at
		await physics_frame


func _stay(at: Vector2, frames: int) -> void:
	for i in frames:
		_game.player.global_position = at
		await physics_frame
	await process_frame


## M111b: the elite, the boss, the end; then VSYNC.SYS mid-run and the armory.
func _run_c() -> void:
	var room_script: GDScript = load("res://card/stage_room.gd")
	var info: GDScript = load("res://core/damage_info.gd")
	await _boot(5)
	var fr: Rect2 = room_script.floor_rect()
	var mid: Vector2 = fr.get_center()
	await _shot("60_minimap_six_pips")

	# MAN-IN-THE-MIDDLE in its room: its adds go, the player west of it.
	_game.dev_room("elite")
	await _wait(20)
	var m: Node = null
	for e in get_nodes_in_group(&"enemy"):
		if e.get(&"heap_kind") == "mitm":
			m = e
		else:
			e.queue_free()
	await _wait(4)
	var west: Vector2 = m.global_position + Vector2(-390, 70)
	await _stay(west, 40)
	await _shot("61_mitm_cone")
	for i in 5:
		m.get_node("Health").take(info.make(1.0, &"projectile", &"player", m.global_position + Vector2(-45, 6)))
		await _stay(west, 3)
	await _shot("62_mitm_caught")
	await _hold(west, m, &"relay", 1)
	await _stay(west, 24)
	await _shot("63_mitm_lane_tell")
	await _hold(west, m, &"relay", 2)
	await _stay(west + Vector2(60, 150), 14)
	await _shot("64_mitm_return_volley")
	await _hold(west + Vector2(60, 150), m, &"relay", 0)
	# Round behind it: it turns slower than the player runs.
	var east: Vector2 = m.global_position + Vector2(330, -40)
	await _stay(east, 30)
	m.get_node("Health").take(info.make(6.0, &"projectile", &"player", m.global_position + Vector2(45, 0)))
	await _stay(east, 3)
	await _shot("65_mitm_flanked")
	_kill(m)
	await _wait(50)
	await _shot("66_mitm_down_key_card")

	# DDOS.EXE: its entrance (the bar and the name), the shield, the nodes at work.
	_game.dev_room("boss")
	await _wait(24)
	await _shot("70_ddos_enters_bar_and_name")
	var d: Node = _game.boss
	var low := mid + Vector2(-230, 200)
	await _hold(low, d, &"act", 1)
	await _stay(low, 20)
	await _shot("71_ddos_shielded_four_nodes")
	var nodes: Array = d.get(&"nodes").duplicate()
	for i in 600:
		if nodes[0].telling:
			break
		_game.player.global_position = low
		await physics_frame
	await _stay(low, 16)
	await _shot("72_ddos_ping_node_echo")
	for i in 300:
		if nodes[0].pulse != Vector2.INF:
			break
		_game.player.global_position = low
		await physics_frame
	await _stay(low, 12)
	await _shot("73_ddos_ping_packet")
	for i in 600:
		if nodes[3].mark != Vector2.INF:
			break
		_game.player.global_position = low + Vector2(i * 1.5, 0)
		await physics_frame
	var here: Vector2 = _game.player.global_position
	await _stay(here, 22)
	await _shot("74_ddos_bots_wall_and_lag_mark")
	await _stay(here, 60)
	await _shot("75_ddos_all_nodes_at_work")
	_kill(nodes[2])
	_kill(nodes[0])
	await _stay(here, 40)
	await _shot("76_ddos_two_nodes_down")

	# FLOOD: the last nodes fall; the bars and their gaps, then the ring walls.
	_kill(nodes[1])
	_kill(nodes[3])
	await _hold(here, d, &"act", 4, 600)
	var safe: Vector2 = d.get_script().safe_spots(0)[2]
	await _stay(safe, 30)
	await _shot("77_ddos_flood_wall_bars")
	await _hold(safe, d, &"act", 5)
	await _stay(safe, 55)
	await _shot("78_ddos_flood_ring_walls")
	await _stay(safe, 60)
	await _shot("79_ddos_flood_walls_cross_the_safe_spot")
	await _hold(safe, d, &"act", 4, 1200)
	var safe1: Vector2 = d.get_script().safe_spots(1)[0]
	await _hold(safe1, d, &"act", 5)
	await _stay(safe1, 70)
	await _shot("80_ddos_flood_second_wave")

	# UNPLUGGED: the lane, the roll, the stuck ball.
	d.get_node("Health").hp_ratio = 0.2
	var sw := mid + Vector2(-330, 170)
	await _hold(sw, d, &"act", 6, 900)
	await _stay(sw, 26)
	await _shot("81_ddos_unplugged_lane")
	await _hold(sw + Vector2(40, -260), d, &"act", 7)
	await _stay(sw + Vector2(40, -260), 9)
	await _shot("82_ddos_rolling")
	await _hold(sw + Vector2(40, -260), d, &"act", 8)
	await _stay(sw + Vector2(40, -260), 24)
	await _shot("83_ddos_stuck_on_the_wall")
	await _hold(mid + Vector2(300, 160), d, &"act", 6)
	await _stay(mid + Vector2(300, 160), 30)
	await _shot("84_ddos_second_lane")

	# The end: its face off, the eject, the summary.
	await _hold(mid + Vector2(300, -200), d, &"act", 8)
	_kill(d)
	await _wait(14)
	await _shot("85_ddos_ejects")
	for i in 400:
		await process_frame
		if _game.ended != &"":
			break
	for i in 30:
		await process_frame
	await _shot("86_end_summary")

	# VSYNC.SYS as a mid-run boss: a new run booted into THE RASTER's boss room.
	paused = false
	_game.queue_free()
	for i in 6:
		await process_frame
	paused = false
	await _boot(4, "boss")
	var v: Node = _game.boss
	var south := Vector2(mid.x, fr.end.y - 150.0)
	_game.player.global_position = south
	await _until(v, &"act", 1, 600)
	v.get_node("Health").hp_ratio = 0.6
	await _wait(6)
	await _until(v, &"act", 6, 600)
	v.get_node("Health").hp_ratio = 0.25
	await _wait(6)
	await _until(v, &"act", 3, 1500)
	for i in 400:
		if int(v.get(&"hops")) >= 3:
			break
		await physics_frame
	await _wait(4)
	await _shot("90_fix_frame_drop_spots_clear_of_the_minimap")
	_kill(v)
	await _wait(30)
	await _shot("91_vsync_mid_run_glitches_out")
	for i in 200:
		await physics_frame
		if _game.reward != "":
			break
	await _wait(50)
	await _shot("92_vsync_mid_run_reward_and_core")
	_game.open_terminal()
	await _wait(50)
	await _shot("93_armory_line_before_stage_6")
