extends SceneTree
## M112a: windowed captures of stage 6, THE SOURCE (shown as STAGE 7), for the builder to look at:
## the biome (the start room, a fight room as generated and cleared), the 15-room minimap, each of
## its five enemies mid-attack (the NULL erasing shots, the loop's ring and a bug coming back, a
## merge half returning, the TODO's wireframe, its lane and its lunge, the DEPRECATED kinds and
## their warning triangles), then a REVERT room (the door plate and the minimap mark, the wall
## bars with the ghosts, the snap, the same under reduce_flashing).
##
##   godot --path . -s tools/card_source_shots.gd -- [out_dir]
##
## Real window at 1602 x 900. Never opens the save (the run scene does not). The player is
## invincible. A hard timer quits the tool whatever happens.

const HARD_QUIT := 300.0
var _dir := "res://.check/m112a"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[card_source_shots] hard quit")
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
	print("[card_source_shots] %s (%d)" % [path, image.save_png(path)])


func _clear() -> void:
	for round_n in 2:
		for group: StringName in [&"enemy", &"enemy_projectile", &"player_projectile", &"pickup"]:
			for e in get_nodes_in_group(group):
				e.queue_free()
		await _wait(4)


func _kill(e: Node) -> void:
	var info: GDScript = load("res://core/damage_info.gd")
	e.get_node("Health").kill(info.make(999.0, &"projectile", &"player", e.global_position))


## Holds the player `at` for `frames` ticks.
func _stay(at: Vector2, frames: int) -> void:
	for i in frames:
		_game.player.global_position = at
		await physics_frame
	await process_frame


## Holds the player `at` until `node`'s `prop` is `value` (at most `frames`).
func _hold(at: Vector2, node: Object, prop: StringName, value: int, frames := 900) -> void:
	for i in frames:
		if not is_instance_valid(node) or int(node.get(prop)) == value:
			return
		_game.player.global_position = at
		await physics_frame


func _boot(stage_no: int) -> void:
	var card_game: GDScript = load("res://card/card_game.gd")
	card_game.next_seed = 7
	card_game.next_stage_no = stage_no
	card_game.next_room = ""
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(40)
	root.get_node("RunState").invincible = true


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(Vector2i(1602, 900))
	for i in 6:
		await process_frame
	await _boot(6)
	await _shot("00_start_room")
	await _rooms()
	await _enemies()
	await _revert()
	print("[card_source_shots] done")
	quit(0)


## The biome and the minimap.
func _rooms() -> void:
	var stage: Object = _game.stage
	var events: Array = stage.event_rooms()
	var pick := -1
	for r in stage.rooms:
		if r.kind == "normal" and not (r.index in events) and (r.blocks.size() + r.props.size()) > 1 and pick < 0:
			pick = r.index
	if pick >= 0:
		_game.enter_room(pick, String(stage.rooms[pick].doors.keys()[0]))
		await _wait(50)
		await _shot("01_fight_room")
		await _clear()
		await _wait(150)   # a NULL closes on its own
		await _shot("02_fight_room_cleared")
	# Every room seen: the whole 15-room map.
	for r in stage.rooms:
		r.visited = true
	_game.enter_room(stage.start, "")
	await _wait(20)
	await _clear()
	await _shot("03_minimap_15_rooms")


func _enemies() -> void:
	var foes: GDScript = load("res://card/card_foes.gd")
	var room_script: GDScript = load("res://card/stage_room.gd")
	var shooter: GDScript = load("res://components/shooter.gd")
	var run_state: Node = root.get_node("RunState")
	var tuning: Node = root.get_node("Tuning")
	var mid: Vector2 = room_script.floor_rect().get_center()
	var low := mid + Vector2(0, 250)

	# NULL: enemy shots and the player's fly into it and are gone.
	await _clear()
	var hole: Node = foes.spawn("null", mid + Vector2(0, -40), 6)
	var keep: Node = foes.spawn("deprecated", mid + Vector2(420, -220), 6)
	await _stay(low, 30)
	await _shot("10_null_hole")
	for i in 3:
		foes.shoot(hole.global_position + Vector2(-190 - i * 26, -20 + i * 20), Vector2.RIGHT, 300.0)
		run_state.spawn(shooter.PROJECTILE, hole.global_position + Vector2(170 + i * 30, 10 - i * 12), {&"kind": &"player_projectile",
			&"faction": &"player", &"velocity": Vector2(-320, 0), &"damage": 1.0})
	await _stay(low, 18)
	await _shot("11_null_shots_fly_in")
	await _stay(low, 14)
	await _shot("12_null_erases_shots")
	_kill(keep)
	await _stay(low, 26)
	await _shot("13_null_closing")

	# INFINITE LOOP: the ring of five bugs; one killed, its SPOT on the ring.
	await _clear()
	var core: Node = foes.spawn("loop", mid + Vector2(-60, -120), 6)
	await _stay(low, 50)
	await _shot("20_loop_ring")
	_kill(core.bugs[1])
	_kill(core.bugs[3])
	await _stay(low + Vector2(200, 0), int(tuning.source_loop_back * 60.0) - 14)
	await _shot("21_loop_bug_coming_back_spot")
	await _stay(low + Vector2(200, 0), 40)
	await _shot("22_loop_bug_back")

	# MERGE CONFLICT: the pair firing brackets; one half down, its ghost; it returns.
	await _clear()
	var left: Node = foes.spawn("merge", mid + Vector2(-200, -150), 6)
	var at := mid + Vector2(260, 120)
	for i in 400:
		_game.player.global_position = at
		await physics_frame
		if int(left.shots) >= 1:
			break
	await _stay(at, 14)
	await _shot("30_merge_pair_fires_brackets")
	var right: Node = left.partner
	_kill(left)
	await _stay(at, 70)
	await _shot("31_merge_half_lost_ghost")
	for i in 300:
		_game.player.global_position = at
		await physics_frame
		if int(right.returns) >= 1:
			break
	await _stay(at, 6)
	await _shot("32_merge_half_returned")

	# TODO: the wireframe compiling, the brute, its lane, its lunge.
	await _clear()
	var todo: Node = foes.spawn("todo", mid + Vector2(-330, -140), 6)
	var todo2: Node = foes.spawn("todo", mid + Vector2(-80, -200), 6)
	todo2.built = tuning.source_todo_compile * 0.6
	var far := mid + Vector2(380, 200)
	await _stay(far, 80)
	await _shot("40_todo_wireframes_compiling")
	_kill(todo2)
	await _stay(far, 150)
	await _shot("41_todo_wireframe_nearly_built")
	await _hold(far, todo, &"hunt", 2, 900)
	await _stay(far, 16)
	await _shot("42_todo_brute_lane")
	await _hold(far, todo, &"hunt", 3, 300)
	await _stay(far, 5)
	await _shot("43_todo_brute_lunges")

	# DEPRECATED: the three old kinds struck through; then the triangles.
	await _clear()
	var deps: Array = []
	for i in 6:
		deps.append(foes.spawn("deprecated", room_script.tile_center(8 + i * 2, 5 + (i % 2) * 2), 6))
	await _stay(low, 45)
	await _shot("50_deprecated_kinds")
	for d in deps:
		if is_instance_valid(d) and String(foes.look_of(d)) != "dep_bomb":
			_kill(d)
	await _stay(low, 14)
	await _shot("51_deprecated_warning_triangles")
	await _clear()


func _revert() -> void:
	var foes: GDScript = load("res://card/card_foes.gd")
	var room_script: GDScript = load("res://card/stage_room.gd")
	var stage: Object = _game.stage
	var settings: Dictionary = (load("res://core/save_game.gd") as GDScript).state().settings
	var mid: Vector2 = room_script.floor_rect().get_center()
	var events: Array = stage.event_rooms()
	var r: Object = stage.rooms[events[0]]
	r.visited = false
	# The door plate into the room and the minimap mark.
	var before: Object = null
	var side := ""
	for q in stage.rooms:
		for d: String in q.doors:
			if int(q.doors[d]) == r.index and q.kind != "boss":
				before = q
				side = d
	if before != null:
		_game.enter_room(before.index, "")
		await _clear()
		_game.room_view.signs = stage
		_game.player.global_position = room_script.entry_point(side).lerp(mid, 0.3)
		await _wait(150)
		await _shot("60_revert_door_plate_and_minimap")
	_game.enter_room(r.index, String(r.doors.keys()[0]))
	await _wait(30)
	await _shot("61_revert_room_enters")
	await _clear()
	var ev: Object = _game.stage_event
	if ev == null:
		# The clear ended it: a REVERT of the tool's own, the same node.
		ev = (load("res://card/source/revert_event.gd") as GDScript).new()
		ev.game = _game
		_game.world.add_child(ev)
	# Three enemies walking; the bars fill, the ghosts show where they go back to.
	var a: Node = foes.spawn("loop", mid + Vector2(-350, -150), 6)
	var b: Node = foes.spawn("merge", mid + Vector2(300, -200), 6)
	var c: Node = foes.spawn("deprecated", mid + Vector2(350, 150), 6)
	ev.left = 4.0
	var at := mid + Vector2(-100, 230)
	await _hold(at, ev, &"state", 1, 600)
	await _stay(at, 20)
	await _shot("62_revert_bars_fill")
	await _stay(at, 30)
	await _shot("63_revert_bars_nearly_full_ghosts")
	await _hold(at, ev, &"state", 0, 300)
	await _stay(at, 3)
	await _shot("64_revert_snapped")
	await _stay(at, 40)
	await _shot("65_revert_calm_again")
	settings["reduce_flashing"] = true
	ev.left = 0.4
	await _hold(at, ev, &"state", 1, 600)
	await _stay(at, 40)
	await _shot("66_revert_bars_reduce_flashing")
	await _hold(at, ev, &"state", 0, 300)
	await _stay(at, 3)
	await _shot("67_revert_snapped_reduce_flashing")
	settings["reduce_flashing"] = false
