extends SceneTree
## M86 (PLAN 0.18, the tutorial and the start screen): windowed captures of the start screen (PLAY
## selected, the difficulty on NORMAL; the DIFFICULTY pick over it), each tutorial room with Blob's
## line (walk, dash, the Grapple offer and Grapple slotted; Auto-fire offered, the FISHING BOT snap
## and its two lines; the room 3 fight and its open way out) and the real run's first room after it
## (the M85 KEY STAGE, STAGE 1). A real window at 1920x1080.
##
##   godot --path . -s tools/card_m86_shots.gd -- [out_dir]
##
## Writes into out_dir (default res://.check/m86), the art frame at 2x (the snap's frames cropped at 3x).
## The profile runs on a scratch save (user://m86_shots/save.json, wiped first), never the real one.
## A hard timer quits the tool whatever happens.

const HARD_QUIT := 240.0
const SCRATCH := "user://m86_shots/save.json"
var _dir := "res://.check/m86"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)
var _cg: GDScript
var _tut: GDScript


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m86_shots] hard quit")
		quit(1))
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dir = a
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _real(s: float) -> void:
	var until := Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame


func _x(img: Image, z: int) -> Image:
	var c := img.duplicate() as Image
	c.resize(c.get_width() * z, c.get_height() * z, Image.INTERPOLATE_NEAREST)
	return c


func _save(img: Image, name: String) -> void:
	var p := "%s/%s.png" % [_dir, name]
	print("[m86_shots] %s (%d) %dx%d" % [p, img.save_png(p), img.get_width(), img.get_height()])


## The art frame, sampled back to native art px.
func _native() -> Image:
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	var k := int(_game.k)
	var at := Vector2i(_game._ui.position)
	var art: Vector2i = _game.art
	var out := Image.create(art.x, art.y, false, Image.FORMAT_RGBA8)
	for y in art.y:
		for x in art.x:
			out.set_pixel(x, y, shot.get_pixel(mini(at.x + x * k + k / 2, shot.get_width() - 1), mini(at.y + y * k + k / 2, shot.get_height() - 1)))
	return out


func _shot(name: String) -> void:
	print("[m86_shots] %s: line=\"%s\"" % [name, str(_game.perch.line)])
	_save(_x(await _native(), 2), name)


func _rs() -> Node:
	return root.get_node("RunState")


func _boot(tut: bool, title := false, level := 0) -> void:
	if is_instance_valid(_game):
		_game.queue_free()
		await _wait(3)
	_rs().call(&"clear_pauses")
	_cg.next_seed = 11
	_cg.next_room = ""
	_cg.next_stage_no = 0
	_cg.next_difficulty = level
	_cg.next_tutorial = tut
	_cg.force_title = title
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)   # not the current scene: the game's reloads only count (the tool boots each run)
	await _wait(10)
	_rs().invincible = true


## Blob says the tutorial's next queued line now (the bubble before it skipped).
func _next_line() -> void:
	if not _game.tutorial._queue.is_empty():
		_game.perch.line = ""
		_game.tutorial._pump()
	await _wait(3)


func _take() -> void:
	_game.player.global_position = _game.offer_spot
	await _wait(2)
	_game.take_offer()


func _settle() -> void:
	_game.tower.time_shift += 5000
	await _wait(8)
	_game.tower.time_shift += 2000
	await _wait(6)
	if is_instance_valid(_game.install_fx):
		_game.install_fx.queue_free()
	await _wait(2)


## The tower's clock stops (its _process off), so a staged frame shows exactly the time asked for.
func _freeze(on: bool) -> void:
	_game.tower.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_ALWAYS


func _run() -> void:
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	DisplayServer.window_set_position(Vector2i.ZERO)
	await _wait(4)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_cg = load("res://card/card_game.gd")
	_tut = load("res://card/card_tutorial.gd")
	var profile: GDScript = load("res://core/card_profile.gd")
	DirAccess.make_dir_recursive_absolute("user://m86_shots")
	if FileAccess.file_exists(SCRATCH):
		DirAccess.remove_absolute(SCRATCH)
	profile.path = SCRATCH
	profile.force = true
	profile.call(&"load_profile")
	print("[m86_shots] scratch save: tutorial due %s" % str(profile.call(&"tutorial_due")))

	# The start screen: PLAY selected, the difficulty on NORMAL.
	await _boot(false, true, 1)
	await _real(0.3)
	print("[m86_shots] title: sel %d level %d paused %s" % [int(_game.title.sel), int(_game.title.level), str(paused)])
	await _shot("title")
	_game._on_title("difficulty")
	await _wait(4)
	await _shot("title_difficulty_pick")
	_game.pick.take(1)
	await _wait(2)
	_game._on_title("play")
	print("[m86_shots] PLAY on a new save: next_tutorial %s, restarts %d" % [str(_cg.next_tutorial), int(_game.restarts)])

	# Room 1: walk, dash, Grapple.
	await _boot(true)
	await _real(0.4)
	await _next_line()
	await _shot("tut1_walk")
	var at: Vector2 = _game.player.global_position
	for i in 6:
		at += Vector2(48, 0)
		_game.player.global_position = at
		await _wait(2)
	await _next_line()
	await _shot("tut1_dash")
	root.get_node("EventBus").player_dashed.emit()
	await _wait(4)
	await _next_line()
	await _real(0.5)
	await _shot("tut1_grapple_offer")
	await _take()
	await _settle()
	await _next_line()
	await _shot("tut1_grapple_given")
	await _next_line()
	await _shot("tut1_door_open")

	# Room 2: Auto-fire, the snap, the two lines.
	_game.enter_room(1, "w")
	await _real(0.6)
	await _next_line()
	await _shot("tut2_auto_offer")
	await _take()
	var t: Node = _game.tower
	await _real(1.5)   # the chip flies to its bay and seats; the snap plays for real
	var line_click := str(_game.perch.line)
	await _settle()
	print("[m86_shots] snap: state %s, combo %s, line at the snap \"%s\"" % [str(t.gap_state(0)), str(_game.card.has_combo("FISHING BOT")), line_click])
	_freeze(true)   # the snap staged again frame by frame (M83's way)
	for ms: int in [66, 133, 200, 300]:
		var now := int(t._now())
		t._gap_t0[0] = now - ms
		t.position = Vector2(0, 1) if str(t.gap_state(0)) == "slam" else Vector2.ZERO
		t.queue_redraw()
		var nat := await _native()
		print("[m86_shots] snap %d ms: %s" % [ms, str(t.gap_state(0))])
		var crop := nat.get_region(Rect2i(0, 60, 110, 110))
		_save(_x(crop, 3), "tut2_snap_%03d" % ms)
	t.position = Vector2.ZERO
	_freeze(false)
	await _settle()
	_game.perch.say("CLICK! FISHING BOT.")   # the line it said at the snap, back for the full frame
	await _wait(3)
	await _shot("tut2_snapped_click")
	_game.tutorial._slot_at -= 5000
	await _wait(4)
	await _next_line()
	await _shot("tut2_line_snap_bonus")
	await _next_line()
	await _shot("tut2_line_no_snap")

	# Room 3: the fight, then the way out.
	_game.enter_room(2, "w")
	await _real(1.2)
	await _next_line()
	_game.world.process_mode = Node.PROCESS_MODE_DISABLED
	await _wait(2)
	print("[m86_shots] fight: %d enemies" % get_nodes_in_group(&"enemy").size())
	await _shot("tut3_fight")
	_game.world.process_mode = Node.PROCESS_MODE_PAUSABLE
	for round_n in 3:
		for e in get_nodes_in_group(&"enemy"):
			for c in e.get_children():
				if c.has_method(&"kill") and c.has_method(&"heal") and not bool(c.get(&"dead")):
					c.call(&"kill", load("res://core/damage_info.gd").call(&"make", 999.0, &"projectile", &"player", (e as Node2D).global_position))
		await _wait(6)
	for p in get_nodes_in_group(&"enemy_projectile"):
		p.queue_free()
	await _real(0.8)
	await _shot("tut3_door_out")
	await _next_line()
	await _shot("tut3_last_line")
	_game.tutorial.finish()
	await _wait(2)
	print("[m86_shots] finished: next_tutorial %s, saved tutorial_done %s" % [str(_cg.next_tutorial),
		str(FileAccess.get_file_as_string(SCRATCH).contains("\"tutorial_done\": true"))])

	# Through the door: the real run, fresh (the M85 KEY STAGE, STAGE 1).
	await _boot(false)
	await _real(0.6)
	print("[m86_shots] real run: stage %d keys %d, tutorial %s" % [int(_game.stage_no), int(_game.stage.keys_needed), str(_game.tutorial)])
	await _shot("stage1_after_tutorial")
	profile.force = false
	profile.path = "user://save/save.json"
	_game.queue_free()
	await _wait(3)
	quit(0)
