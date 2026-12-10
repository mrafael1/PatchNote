extends SceneTree
## M112a: windowed captures of stage 6, THE SOURCE (shown as STAGE 7), for the builder to look at:
## the biome (the start room, a fight room as generated and cleared), the 15-room minimap, each of
## its five enemies mid-attack (the NULL erasing shots, the loop's ring and a bug coming back, a
## merge half returning, the TODO's wireframe, its lane and its lunge, the DEPRECATED kinds and
## their warning triangles), then a REVERT room (the door plate and the minimap mark, the wall
## bars with the ghosts, the snap, the same under reduce_flashing).
## M112b (--only=b): THE LINTER (its rule plates, the icon over the player, a breach's squiggle,
## LANE and zap, the x2 window), the elite pair and the key card, THE COMPILER (the build log and
## the framed bay, LEX's three glyph volleys, LINK's belt, gear, BUILD bar and wave, RELEASE's
## rings, 3-LANE fan and dash, the eject and the end), the seven pips, DDOS.EXE's nodes clear of
## the mascot, its ball stopping short of the mascot's corner, its mid-run reward and the armory
## line before stage 7.
##
##   godot --path . -s tools/card_source_shots.gd -- [out_dir] [--only=a|b]
##
## Real window at 1602 x 900. Never opens the save (the run scene does not). The player is
## invincible. A hard timer quits the tool whatever happens.

const HARD_QUIT := 540.0
var _dir := "res://.check/m112a"
var _only := ""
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
	if _only != "b":
		await _boot(6)
		await _shot("00_start_room")
		await _rooms()
		await _enemies()
		await _revert()
		paused = false
		_game.queue_free()
		for i in 6:
			await process_frame
	if _only != "a":
		await _linter()
		await _compiler()
		await _ddos()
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


# --- M112b -----------------------------------------------------------------------------------------

## The player walks a small circle round `c` (never standing still) for `frames` ticks, or until
## `node`'s `prop` is `value`.
func _circle(c: Vector2, frames: int, node: Object = null, prop: StringName = &"", value: Variant = null) -> void:
	for i in frames:
		if node != null and is_instance_valid(node) and node.get(prop) == value:
			break
		_game.player.global_position = c + Vector2.from_angle(i * 0.12) * 46.0
		await physics_frame
	await process_frame


func _again() -> void:
	paused = false
	_game.queue_free()
	for i in 6:
		await process_frame
	paused = false


func _linter() -> void:
	var room_script: GDScript = load("res://card/stage_room.gd")
	var info: GDScript = load("res://core/damage_info.gd")
	await _boot(6)
	await _shot("68_minimap_seven_pips")
	_game.dev_room("elite")
	await _wait(12)
	await _shot("70_elite_pair_room")
	var l: Node = null
	var pair: Node = null
	for e in get_nodes_in_group(&"enemy"):
		if e.get(&"heap_kind") == "linter":
			l = e
		elif e.has_meta(&"card_no_key"):
			pair = e
		else:
			e.queue_free()
	var mid: Vector2 = room_script.floor_rect().get_center()
	var at := mid + Vector2(-60, 230)
	# The pair elite first: no key on it.
	_kill(pair)
	await _circle(at, 40)
	await _shot("71_pair_elite_down_no_key")
	# Free time: the next rule's plate is outlined.
	await _circle(at, 600, l, &"on", false)
	await _circle(at, 30)
	await _shot("72_linter_free_next_rule_outlined")
	# NO STANDING STILL: in force, then broken.
	await _circle(at, 600, l, &"on", true)
	await _circle(at, 40)
	await _shot("73_linter_no_standing_still")
	await _hold(at, l, &"breach", 1, 300)
	await _stay(at, 12)
	await _shot("74_linter_breach_squiggle_and_lane")
	await _hold(at, l, &"breach", 2, 300)
	await _stay(at, 4)
	await _shot("75_linter_zap")
	# NO DASH and NO FIRING.
	await _circle(at, 900, l, &"rule", 1)
	await _circle(at, 900, l, &"on", true)
	await _circle(at, 50)
	await _shot("76_linter_no_dash")
	await _circle(at, 900, l, &"rule", 2)
	await _circle(at, 900, l, &"on", true)
	await _circle(at, 50)
	await _shot("77_linter_no_firing")
	# Its guard is down as NO FIRING ends.
	await _circle(at, 900, l, &"on", false)
	await _circle(at, 20)
	l.get_node("Health").take(info.make(4.0, &"projectile", &"player", l.global_position + Vector2(0, 60)))
	await _circle(at, 6)
	await _shot("78_linter_guard_down_x2")
	_kill(l)
	await _circle(at, 50)
	await _shot("79_linter_down_key_card")
	await _again()


func _compiler() -> void:
	var room_script: GDScript = load("res://card/stage_room.gd")
	var info: GDScript = load("res://core/damage_info.gd")
	await _boot(6)
	_game.card.slot_in("booster", -1, 0)
	_game.card.slot_in("gold", -1, 2)
	_game.card.slot_in("teleport", -1, 0)
	_game.card.slot_in("level_up", -1, 2)
	await _wait(4)
	_game.dev_room("boss")
	await _wait(6)
	var c: Node = _game.boss
	var fr: Rect2 = room_script.floor_rect()
	var mid: Vector2 = fr.get_center()
	var south := mid + Vector2(-80, 250)
	for i in 600:
		if int(c.log_shown) >= 2:
			break
		_game.player.global_position = south
		await physics_frame
	await _stay(south, 12)
	await _shot("80_compiler_build_log_second_line_bay_framed")
	for i in 600:
		if int(c.log_shown) >= c.log_rows.size():
			break
		_game.player.global_position = south
		await physics_frame
	await _stay(south, 20)
	await _shot("81_compiler_build_log_full")
	await _hold(south, c, &"act", 2, 600)
	await _stay(south, 10)
	await _shot("82_compiler_plates_and_name")
	# LEX: ";" "{" "}".
	await _hold(south, c, &"act", 3, 600)
	await _stay(south, 22)
	await _shot("83_lex_semicolon_tell")
	await _hold(south, c, &"act", 4, 300)
	await _stay(south, 26)
	await _shot("84_lex_semicolon_fans")
	await _hold(south, c, &"act", 3, 600)
	await _hold(south, c, &"act", 4, 300)
	await _stay(south, 34)
	await _shot("85_lex_open_brace_fan")
	await _hold(south, c, &"act", 3, 600)
	await _hold(south, c, &"act", 4, 300)
	await _stay(south, 38)
	await _shot("86_lex_close_brace_ring")
	# LINK.
	c.plates = 0
	c.get_node("Health").hp_ratio = 0.6
	var west := mid + Vector2(-330, 120)
	await _stay(west, 30)
	await _shot("87_link_shift_line")
	await _hold(west, c, &"act", 2, 600)
	await _stay(west, 150)
	await _shot("88_link_belt_gear_build_bar")
	for i in 900:
		if c.wave_told():
			break
		_game.player.global_position = west
		await physics_frame
	await _stay(west, 24)
	await _shot("89_link_wave_on_the_belt")
	for i in 600:
		if int(c.waves) >= 1:
			break
		_game.player.global_position = west
		await physics_frame
	await _stay(west, 30)
	await _shot("90_link_wave_shipped")
	for i in 600:
		if c.gear_lit():
			break
		_game.player.global_position = west
		await physics_frame
	c.gear.get_node("Health").take(info.make(1.0, &"projectile", &"player", c.gear.global_position + Vector2(0, 40)))
	await _stay(west, 40)
	await _shot("91_link_gear_hit_stalled")
	# RELEASE.
	c.get_node("Health").hp_ratio = 0.28
	await _stay(west, 40)
	await _shot("92_release_shift")
	var out := mid + Vector2(410, 300)
	await _hold(out, c, &"act", 2, 600)
	for i in 300:
		if float(c.rings_u) >= 1.0:
			break
		_game.player.global_position = out
		await physics_frame
	await _stay(out, 10)
	await _shot("93_release_white_and_mint_rings")
	await _hold(out, c, &"act", 5, 600)
	await _stay(out, 20)
	await _shot("94_release_three_lane_tell")
	await _hold(out, c, &"act", 6, 300)
	await _stay(out, 5)
	await _shot("95_release_three_lanes_zap")
	var nw := mid + Vector2(-380, -230)
	await _hold(nw, c, &"act", 7, 600)
	await _stay(nw, 20)
	await _shot("96_release_dash_tell")
	await _hold(nw, c, &"act", 8, 300)
	await _stay(nw, 4)
	await _shot("97_release_dash")
	await _hold(nw, c, &"act", 2, 900)
	_kill(c)
	await _wait(14)
	await _shot("98_compiler_ejects")
	for i in 400:
		await process_frame
		if _game.ended != &"":
			break
	for i in 30:
		await process_frame
	await _shot("99_end_summary_v1_shipped")
	await _again()


## DDOS.EXE: the leftovers of M111b and its mid-run fall.
func _ddos() -> void:
	var room_script: GDScript = load("res://card/stage_room.gd")
	await _boot(5, "boss")
	var d: Node = _game.boss
	var fr: Rect2 = room_script.floor_rect()
	var mid: Vector2 = fr.get_center()
	var south := mid + Vector2(120, 230)
	await _hold(south, d, &"act", 1, 900)
	await _stay(south, 60)
	await _shot("a0_ddos_wall_node_clear_of_the_mascot")
	d.get_node("Health").hp_ratio = 0.2
	var corner := Vector2(fr.position.x + 90.0, fr.end.y - 60.0)
	await _hold(corner, d, &"act", 6, 1500)
	await _stay(corner, 26)
	await _shot("a1_ddos_lane_at_the_mascots_corner")
	await _hold(corner, d, &"act", 8, 600)
	await _stay(mid + Vector2(300, -100), 24)
	await _shot("a2_ddos_ball_stuck_short_of_the_corner")
	_kill(d)
	await _wait(30)
	await _shot("a3_ddos_mid_run_glitches_out")
	for i in 300:
		await physics_frame
		if _game.reward != "":
			break
	await _wait(50)
	await _shot("a4_ddos_mid_run_reward_and_core")
	_game.open_terminal()
	await _wait(50)
	await _shot("a5_armory_line_before_stage_7")
