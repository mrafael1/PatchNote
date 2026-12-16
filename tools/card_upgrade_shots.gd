extends SceneTree
## M126: windowed captures of the permanent upgrades in a run: the starter kit's chips and the gun
## locker's guns on the first room's floor, then the 5th bay (EXPANSION BAY) holding five modules,
## two of them linked across bays 4-5.
##
##   godot --path . -s tools/card_upgrade_shots.gd -- [out_dir] [--size=WxH]
##
## A -s tool: CardProfile is off (the save is never read or written); the upgrades are set in memory.

const HARD_QUIT := 60.0
var _dir := "res://.check/m126_run"
var _game: Node


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[upgrade_shots] hard quit")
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
	print("[upgrade_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])


func _run() -> void:
	var size := Vector2i(1602, 900)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--size="):
			var parts := a.trim_prefix("--size=").split("x")
			size = Vector2i(int(parts[0]), int(parts[1]))
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(size)
	for i in 6:
		await process_frame
	# M146: the hub's gates: a new save (RUN 1-4 first, UPGRADES / CODEX / RUN 1-7 locked), the
	# first hub after the first run (the unlock mid-effect, twice), then open.
	var hub_script: GDScript = load("res://card/card_hub.gd")
	hub_script.call(&"reset_statics")
	for st: Array in [["0_hub_new", true, -1.0], ["0_hub_unlock_a", false, 0.3], ["0_hub_unlock_b", false, 0.8], ["0_hub_open", false, -1.0]]:
		var hub: Node2D = hub_script.new()
		hub.set(&"tutorial_due", st[1])
		hub.set(&"run_due", st[1])
		hub.set(&"workshop_due", true)
		hub.set(&"bytes", 20)
		hub.scale = Vector2(3, 3)
		hub.set(&"sel", hub.call(&"first_sel"))
		root.add_child(hub)
		if float(st[2]) >= 0.0:
			hub.set_process(false)   # the unlock's clock by hand
			hub.set(&"unlock_t", float(st[2]))
			hub.queue_redraw()
		await _wait(20)
		await _shot(st[0])
		hub.queue_free()
		await _wait(2)
		if String(st[0]) == "0_hub_unlock_a":
			hub_script.call(&"reset_statics")   # the unlock once more for the second shot
			var due: Node2D = hub_script.new()
			due.set(&"run_due", true)
			root.add_child(due)
			due.queue_free()
	var profile: GDScript = load("res://core/card_profile.gd")
	profile.upgrades = {"kit": 1, "gun": 2, "bay": 0, "backup": 0}
	load("res://card/card_game.gd").next_seed = 7
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	root.get_node("RunState").invincible = true
	await _wait(40)
	var tag := "%dx%d" % [_game.art.x, _game.art.y]
	await _shot("1_starters_" + tag)
	for id: String in ["grapple", "auto_fire", "crates", "slow_motion", "anticipation"]:
		_game.card.slot_in(id)
	await _wait(150)
	await _shot("2_five_bays_" + tag)
	profile.upgrades = {}
	quit(0)
