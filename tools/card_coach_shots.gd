extends SceneTree
## M146.1: windowed captures of SYSOP's first-time coach lines (CardCoach) and the SETTINGS board's
## COMFORT > SYSOP TIPS row.
##
##   godot --path . -s tools/card_coach_shots.gd -- [out_dir] [--only=chip,core,ready,link,armory,death,hub,settings]
##
## chip: a chip on the start room's floor, the line and the tutorial's arrow over it. core: a core on
## the floor (a prototype on the card), its line and the arrow. ready: two chips that could link, a
## bay apart. link: the same two snapped (the first link's line). armory: the first armory's line.
## death: the end card with the first death's tip. hub: the hub after the first run, the robot on
## UPGRADES. settings: the board with SYSOP TIPS lit (and a x4 crop of COMFORT).
## Real window at 1602 x 900. The coach talks only with a live profile: this tool forces one on a
## scratch file in the out dir (never the real save). A hard timer quits the tool whatever happens.

const HARD_QUIT := 180.0
var _dir := "res://.check/m146_1"
var _only: Array = []
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[coach_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame
	await process_frame


func _shot(name: String) -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s.png" % [_dir, name]
	print("[coach_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])
	return image


func _want(name: String) -> bool:
	return _only.is_empty() or name in _only


func _profile() -> GDScript:
	return load("res://core/card_profile.gd")


func _boot() -> void:
	if is_instance_valid(_game):
		root.get_node("RunState").clear_pauses()
		_game.queue_free()
		await _wait(3)
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = 7
	script.next_room = ""
	script.next_stage_no = 0
	script.next_tutorial = false
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(10)
	root.get_node("RunState").invincible = true
	if is_instance_valid(_game.controls):
		_game.controls.queue_free()
	_game.perch.line = ""   # the run's opening line: the console idle for the coach
	await _wait(4)


## Lets the coach say its line and the console type it out (`frames` physics frames).
func _talk(frames := 90) -> void:
	_game.perch.line = ""
	_game.perch.waiting = false
	await _wait(frames)


## Waits (at most 10 s) until the coach said line `id`, then lets the console type it.
func _said(id: String) -> void:
	for i in 600:
		if id in _game.coach.said:
			break
		await _wait(1)
	await _wait(70)


## Two modules that snap when the first sits right over the second ([] none).
func _pair() -> Array:
	var combos: GDScript = load("res://card/card_combos.gd")
	var ids: Array = (load("res://card/card_modules.gd") as GDScript).get(&"DEFS").keys()
	ids.sort()
	for a: String in ids:
		for b: String in ids:
			if a != b and bool(combos.call(&"snaps_down", a, b)):
				return [a, b]
	return []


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
	# A brand-new scratch profile in the out dir: every coach line due.
	var save_path := ProjectSettings.globalize_path(_dir + "/scratch_save.json")
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	var prof := _profile()
	prof.set(&"path", save_path)
	prof.set(&"force", true)
	prof.call(&"load_profile")
	prof.call(&"mark_intro_seen")
	prof.call(&"store", "recompile_taught", true)   # M116.1's own first-time line would take the console first

	if _want("chip"):
		await _boot()
		var p: Vector2 = _game.player.global_position
		_game.drop_at("magnet", _game.here(), 0, p + Vector2(120, 30))
		await _talk()
		await _shot("1_chip")

	if _want("core"):
		await _boot()
		_game.card.slot_in("magnet", 0, 0)
		await _wait(30)
		var p2: Vector2 = _game.player.global_position
		_game.core = {"room": _game.here(), "spot": p2 + Vector2(-120, 40), "lock": Time.get_ticks_msec() + 600000}
		_game._show_core()
		await _talk()
		await _shot("2_core")

	var pair := _pair()
	if _want("ready") and not pair.is_empty():
		await _boot()
		_game.card.slot_in(pair[0], 0, 0)
		_game.card.slot_in(pair[1], 2, 0)
		await _said("link_ready")
		await _shot("3a_link_ready")

	if _want("link") and not pair.is_empty():
		await _boot()
		_game.card.slot_in(pair[0], 0, 0)
		_game.card.slot_in(pair[1], 1, 0)
		await _said("link")
		await _shot("3b_link")

	if _want("armory"):
		await _boot()
		_game.debug_armory()
		await _wait(20)
		await _talk(100)
		await _shot("4_armory")

	if _want("death"):
		await _boot()
		_game._finish(&"crashed")
		var c: Node = _game.end_card
		c.manual = true
		c.age = 99.0
		c.queue_redraw()
		await _wait(3)
		await _shot("5_death")

	if _want("hub"):
		await _boot()
		prof.call(&"mark_tutorial_done")
		prof.call(&"mark_first_run_done")
		_game.open_hub(false, true)
		await _wait(60)
		await _shot("6_hub")
		_game.close_hub()

	if _want("settings"):
		await _boot()
		_game.open_settings()
		var keys: Array = (load("res://card/settings_board.gd") as GDScript).call(&"keys")
		_game.settings.sel = keys.find("sysop_tips")
		_game.settings.queue_redraw()
		await _wait(3)
		var board := await _shot("7_settings")
		var at: Vector2 = _game.settings.position
		var k: int = _game.k
		var o: Vector2 = _game._ui.position
		var top := int(at.y) + 200
		var z := board.get_region(Rect2i(Vector2i(int(o.x + at.x * k), int(o.y + top * k)), Vector2i(303 * k, 90 * k)))
		z.resize(z.get_width() * 4 / k, z.get_height() * 4 / k, Image.INTERPOLATE_NEAREST)
		z.save_png("%s/8_settings_comfort_zoom.png" % _dir)

	prof.set(&"force", false)
	print("[coach_shots] done")
	quit()
