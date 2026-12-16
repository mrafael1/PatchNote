extends SceneTree
## M126: windowed captures of the UPGRADES workshop (mockup v42), to look at.
##
##   godot --path . -s tools/card_workshop_shots.gd -- [out_dir]
##
## The workshop alone, x2 in a 1280 x 720 window. Never opens the save (a tool run: CardProfile is
## off; BYTES and upgrades are set in memory). 1_few_runs (130 BYTES, kit and locker V0.1),
## 2_first_visit (20 BYTES, nothing), 2b_playtest_bay (M146: the free bay, INSTALLED FOR THE
## PLAYTEST), 3_all_installed, 3b_all_installed_backup (the backup chosen),
## 4_short (the bay chosen, 20 BYTES short), then the starter kit's install at p 0.2 / 0.42 / 0.64 /
## 0.8 (5_install_*), and 6_calm_064 (reduce_flashing: no white frame). A hard timer quits the tool.

const HARD_QUIT := 60.0
var _dir := "res://.check/m126"
var _ws: Node2D
var _prof: GDScript


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[workshop_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _shot(name: String) -> void:
	_ws.queue_redraw()
	await _wait(2)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s.png" % [_dir, name]
	print("[workshop_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])


func _save(bytes: int, ups: Dictionary) -> void:
	_prof.call(&"clear_upgrades")
	_prof.set(&"bytes", bytes)
	_prof.set(&"upgrades", ups)


func _fresh(t: float) -> void:
	if is_instance_valid(_ws):
		_ws.free()
	_ws = (load("res://card/card_workshop.gd") as GDScript).new()
	_ws.scale = Vector2(2, 2)
	root.add_child(_ws)
	_ws.set_process(false)
	_ws.set(&"t", t)


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(Vector2i(1280, 720))
	_prof = load("res://core/card_profile.gd")
	if _prof.call(&"on"):
		print("[workshop_shots] the profile is on: refusing to run")
		quit(1)
		return
	await _wait(4)
	_save(130, {"kit": 0, "gun": 0})
	_fresh(0.4)
	await _shot("1_few_runs")
	_save(20, {})
	_fresh(0.4)
	await _shot("2_first_visit")
	# M146: a real profile's free 5th bay (CardProfile.free_on): INSTALLED FOR THE PLAYTEST, no gift.
	_prof.set(&"free_on", true)
	_fresh(0.4)
	_ws.set(&"sel", 2)
	await _shot("2b_playtest_bay")
	_prof.set(&"free_on", false)
	_save(0, {"kit": 2, "gun": 2, "bay": 0, "backup": 0})
	_fresh(0.4)
	await _shot("3_all_installed")
	_ws.set(&"sel", 3)
	await _shot("3b_all_installed_backup")
	_save(80, {"kit": 1})
	_fresh(0.4)
	_ws.set(&"sel", 2)
	await _shot("4_short")
	for p: float in [0.2, 0.42, 0.64, 0.8]:
		_save(130, {"kit": 0, "gun": 0})
		_fresh(0.3)
		_ws.call(&"install", 0)
		_ws.get(&"inst")["p"] = p
		await _shot("5_install_%03d" % roundi(p * 100.0))
	_save(130, {"kit": 0, "gun": 0})
	_fresh(0.3)
	_ws.set(&"calm", true)
	_ws.call(&"install", 0)
	_ws.get(&"inst")["p"] = 0.64
	await _shot("6_calm_064")
	quit(0)
