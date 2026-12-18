extends SceneTree
## M155: windowed captures of the armory's gun bench (mockup v56b), for the builder to look at.
##
##   godot --path . -s tools/card_bench_shots.gd -- [out_dir] [--size=WxH]
##
## Never opens the save (the run scene does not). The bench at +0 standing by it, the blink of a
## step just bought, +2 with too few bits (red price), +3 MAX, the shotgun switched to hand (its own
## +0), and an empty hand. M155.1: the shotgun bought to +3 beside the holstered +3 pistol (08).

const HARD_QUIT := 120.0
var _dir := "res://.check/m155"
var _game: Node


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[bench_shots] hard quit")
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
	print("[bench_shots] %s (%d)" % [path, image.save_png(path)])


func _run() -> void:
	var size := Vector2i(1280, 720)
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
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = 7
	script.next_room = "terminal"
	script.next_stage_no = 3
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(10)
	root.get_node("RunState").invincible = true
	await _wait(40)
	var t: Node2D = _game.terminal
	var kit: GDScript = load("res://systems/skins/art/kit_term.gd")
	var r: Rect2i = kit.bench_rect()
	_game.player.global_position = Vector2(r.get_center().x, kit.WALL_H + 10) * 3.0
	_game.bits = 120
	await _wait(10)
	await _shot("01_bench_plus0")
	t.buy(0)
	await _wait(6)
	await _shot("02_bench_bought_blink")
	await _wait(50)
	await _shot("03_bench_plus1_after")
	_game.bits = 400
	t.buy(0)
	_game.bits = 40
	await _wait(60)
	await _shot("04_bench_plus2_too_few_bits")
	_game.bits = 200
	t.buy(0)
	await _wait(60)
	await _shot("05_bench_max")
	var lo: Node = _game.loadout()
	lo.call(&"set_weapon", &"shotgun", 1)
	lo.set(&"active", 1)
	_game.bits = 90
	await _wait(20)
	await _shot("06_bench_shotgun_in_hand")
	# M155.1: a long barrel at +3 in hand, the pistol's +3 holstered beside it (the HUD's tags).
	_game.bits = 400
	for n in 3:
		t.buy(0)
	await _wait(60)
	await _shot("08_bench_shotgun_plus3")
	lo.call(&"clear")
	await _wait(20)
	await _shot("07_bench_empty_hand")
	quit(0)
