extends SceneTree
## M144: windowed captures of the run-end card (the SYSOP OS report window, mockup v49e).
##
##   godot --path . -s tools/card_end_m144_shots.gd -- [out_dir] [--only=clean,crash,shipped,more,calm,hub,pad]
##
## clean: STAGE CLEAN on stage 3, four sockets, two tags, one codex icon: mid-count and finished.
## crash: CRASHED on stage 4: mid-count and finished.
## shipped: V1.0 SHIPPED with the EXPANSION BAY's five sockets, three codex icons and two BEST tags.
## more: six combos found for the first time (four icons and "+2").
## calm: reduce_flashing mid-count (no lit row) and mid-drop (the chips just there).
## hub: the finished card with HUB picked. pad: the status line in the pad's names.
## Real window at 1602 x 900. Never opens the save (the run scene does not; the records are set in
## memory). A hard timer quits the tool whatever happens.

const HARD_QUIT := 180.0
var _dir := "res://.check/shots_m144"
var _only: Array = []
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m144_shots] hard quit")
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
	print("[m144_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])


func _want(name: String) -> bool:
	return _only.is_empty() or name in _only


func _calm(on: bool) -> void:
	var settings: Dictionary = (load("res://core/save_game.gd") as GDScript).call(&"state").settings
	settings["reduce_flashing"] = on


func _profile() -> GDScript:
	return load("res://core/card_profile.gd")


func _boot(bay := false) -> void:
	if is_instance_valid(_game):
		root.get_node("RunState").clear_pauses()
		_game.queue_free()
		await _wait(3)
	_profile().set(&"upgrades", {"bay": 0} if bay else {})
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = 7
	script.next_room = ""
	script.next_stage_no = 0
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(10)
	root.get_node("RunState").invincible = true
	await _wait(20)


## The run as it ends: `mods` [id, state] slotted from bay 0, `passives` [kind, name, src] on the bar,
## the numbers, and `codex` the combos found for the first time.
func _setup(stage_no: int, mods: Array, passives: Array, codex: Array, nums: Array) -> void:
	_game.stage_no = stage_no
	for i in mods.size():
		_game.card.slot_in(String(mods[i][0]), i, int(mods[i][1]))
	for p: Array in passives:
		_game.buff_bar.add(String(p[0]), String(p[1]), "", String(p[2]))
	_game.codex_new.clear()
	for n: String in codex:
		_game.codex_new.append(n)
	_game.combos_run.clear()
	for n: String in codex:
		_game.combos_run[n] = true
	_game.rooms_cleared = int(nums[0])
	_game.kills = int(nums[1])
	_game.bits_found = int(nums[2])
	_game.play_msec = int(nums[3]) * 1000
	_game.bytes_run = int(nums[4])
	if _game.legend_show != null:
		_game.legend_show.clear()   # a legendary's showcase would play over the end


func _finish(how: StringName) -> Node:
	_game._finish(how)
	var c: Node = _game.end_card
	c.manual = true
	return c


func _at(c: Node, t: float) -> void:
	c.age = t
	c.queue_redraw()
	await _wait(2)


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = Array(a.trim_prefix("--only=").split(","))
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(Vector2i(1602, 900))
	for i in 6:
		await process_frame
	var prof := _profile()
	prof.call(&"clear_discovered")
	prof.call(&"clear_records")

	if _want("clean"):
		await _boot()
		_setup(2, [["katana", 1], ["magnet", 0], ["level_up", 2], ["bank", 0]],
				[["secret", "ONE CUT", "parry"], ["snap", "RAPID LINK", "auto_fire"]], ["ONE CUT"], [18, 96, 402, 845, 24])
		var c := _finish(&"clean")
		await _at(c, 1.6)
		await _shot("clean_1_mid")
		await _at(c, 99.0)
		await _shot("clean_2_done")

	if _want("crash"):
		await _boot()
		_setup(3, [["grapple", 0], ["swarm", 1], ["shop", 0]], [["secret", "HOT LOOP", "time_reload"]], ["HOT LOOP"], [22, 131, 388, 1190, 12])
		var c := _finish(&"crashed")
		await _at(c, 2.2)
		await _shot("crash_1_mid")
		await _at(c, 99.0)
		await _shot("crash_2_done")

	if _want("shipped"):
		prof.set(&"records", {"run": {"bugs": 400, "bits": 1000, "ship_s": 3600}})
		await _boot(true)
		_setup(6, [["lucky_7", 2], ["shop", 2], ["gold", 1], ["katana", 2], ["magnet", 1]],
				[["secret", "CHEATER", "shop"], ["secret", "HIGH ROLLER", "lucky_7"], ["snap", "RAPID LINK", "auto_fire"]],
				["CHEATER", "HIGH ROLLER", "BULLET TIME"], [61, 588, 904, 2897, 140])
		_game.shipped = true
		var c := _finish(&"clean")
		await _at(c, 3.6)
		await _shot("shipped_1_mid_drop")
		await _at(c, 99.0)
		await _shot("shipped_2_done")
		prof.call(&"clear_records")

	if _want("more"):
		await _boot()
		_setup(1, [["grapple", 0], ["crates", 0], ["auto_fire", 1], ["slow_motion", 0]],
				[["secret", "YEET", "grapple"], ["secret", "FISHING BOT", "auto_fire"]],
				["YEET", "FISHING BOT", "BULLET TIME", "HOT LOOP", "DEAD-EYE", "CHEATER"], [9, 44, 120, 400, 8])
		var c := _finish(&"clean")
		await _at(c, 99.0)
		await _shot("more_done")

	if _want("calm"):
		_calm(true)
		await _boot()
		_setup(2, [["katana", 1], ["magnet", 0], ["level_up", 2], ["bank", 0]],
				[["secret", "ONE CUT", "parry"]], ["ONE CUT"], [18, 96, 402, 845, 24])
		var c := _finish(&"clean")
		await _at(c, 1.6)
		await _shot("calm_1_mid")
		await _at(c, 3.45)
		await _shot("calm_2_mid_drop")
		_calm(false)

	if _want("hub"):
		await _boot()
		_setup(0, [["grapple", 0]], [], [], [3, 12, 30, 95, 0])
		var c := _finish(&"crashed")
		await _at(c, 99.0)
		c.call(&"handle", _key(KEY_RIGHT))
		await _wait(2)
		await _shot("hub_selected")

	if _want("pad"):
		(load("res://core/input_setup.gd") as GDScript).set(&"pad_used", true)
		await _wait(3)
		if is_instance_valid(_game) and is_instance_valid(_game.end_card):
			_game.end_card.queue_redraw()
			await _wait(2)
			await _shot("pad_hint")
		(load("res://core/input_setup.gd") as GDScript).set(&"pad_used", false)

	print("[m144_shots] done")
	quit()


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	return e
