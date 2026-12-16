extends SceneTree
## M117.4: windowed captures of the LINKS chart (mockup v37f), for the builder to look at.
##
##   godot --path . -s tools/card_links_shots.gd -- [out_dir] [--small]
##
## A run (seed 7) with two link chips and a secret combo on the passives bar, then the chart opened
## from the bar on each of its four pages (M146: the tutorial's chart beat is gone). --small
## boots the run on the smallest art frame (534 x 300: the chart keeps whole screen px, centred).
## Never opens the save (the run scene does not). A hard timer quits the tool whatever happens.

const HARD_QUIT := 120.0
var _dir := "res://.check/m117_4"
var _small := false
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[links_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame
	await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s%s.png" % [_dir, name, "_small" if _small else ""]
	print("[links_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])


func _boot(tut: bool) -> void:
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = 7
	script.next_tutorial = tut
	if _small:
		script.force_art = Vector2i(534, 300)
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(40)


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a == "--small":
			_small = true
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	await _boot(false)
	var bar: Node = _game.buff_bar
	bar.call(&"add", "snap", "RAPID LINK", "+30% FIRE RATE", "auto_fire", 0.0, 2)
	bar.call(&"add", "snap", "POWER LINK", "+10% DAMAGE", "swarm", 0.0, 1)
	bar.call(&"add", "secret", "YEET", "", "", 0.0, 1)
	await _wait(10)
	await _shot("00_run_bar")
	_game.call(&"open_links")
	for p in 4:
		_game.links_chart.call(&"set_page", p)
		await _wait(4)
		await _shot("%02d_page_%d" % [p + 1, p + 1])
	# M118: the CODEX section (the Patch Notes board in the chart), a combo found and NEW.
	(load("res://core/card_profile.gd") as GDScript).call(&"discover", "combos", "YEET")
	_game.links_chart.call(&"set_section", 1)
	await _wait(6)
	await _shot("05_codex")
	_game.call(&"close_links")
	await _wait(4)
	_game.queue_free()
	await _wait(4)
	root.get_node(^"RunState").call(&"clear_pauses")
	# M146: the tutorial's chart beat (06) went with its links room.
	quit(0)
