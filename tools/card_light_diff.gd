extends SceneTree
## Mobile Port Phase 1: the floor light drawn once per art px (RoomView.art_light, a SubViewport at the
## room's art size) against the old per-screen-px path, pixel for pixel, in a real window.
##
##   godot --path . -s tools/card_light_diff.gd -- [out_dir] [--size=WxH] [--stages=0,2,3] [--seed=N]
##
## For each lit stage: boots its start room (or `--room=`), lets it settle, pauses the world, hides the
## machine's HUD layer (its lights blink by real time), then shoots the window with art_light on and
## off and counts the pixels that differ. Writes <stage>_art.png, <stage>_old.png and, when any differ,
## <stage>_diff.png. Prints "[light_diff] stage N: D of T px differ" and a last "[light_diff] total D".
## Never opens the save (the run scene does not). A hard timer quits the tool whatever happens.

const HARD_QUIT := 180.0
var _dir := "res://.check/mobile_p1/light"
var _game: Node


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[light_diff] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame
	await process_frame


func _grab() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func _run() -> void:
	var size := Vector2i(1602, 900)
	var stages: Array[int] = [0, 2, 3, 4, 5, 6]
	var seed_n := 7
	var room := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--size="):
			var parts := a.trim_prefix("--size=").split("x")
			size = Vector2i(int(parts[0]), int(parts[1]))
		elif a.begins_with("--stages="):
			stages.clear()
			for n in a.trim_prefix("--stages=").split(","):
				stages.append(int(n))
		elif a.begins_with("--seed="):
			seed_n = int(a.trim_prefix("--seed="))
		elif a.begins_with("--room="):
			room = a.trim_prefix("--room=")
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(size)
	for i in 6:
		await process_frame
	var view_script: GDScript = load("res://card/room_view.gd")
	var total := 0
	for st in stages:
		if is_instance_valid(_game):
			root.get_node("RunState").clear_pauses()
			_game.queue_free()
			await _wait(3)
		view_script.set(&"art_light", true)
		var script: GDScript = load("res://card/card_game.gd")
		script.next_seed = seed_n
		script.next_stage_no = st
		script.next_room = room
		_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
		root.add_child(_game)
		current_scene = _game
		root.get_node("RunState").invincible = true
		await _wait(40)
		var view: Node = _game.room_view
		print("[light_diff] stage %d biome %s lit %s art %s k %d" % [st, view.biome, view.call(&"lit_by_art"), _game.art, _game.k])
		root.get_node("RunState").set_pause(&"light_diff", true)
		(_game.get_node("Machine") as CanvasLayer).visible = false
		await _wait(4)
		var a := await _grab()
		view.call(&"use_art_light", false)
		await _wait(2)
		var b := await _grab()
		print("[light_diff] stage %d old path lit_by_art %s" % [st, view.call(&"lit_by_art")])
		a.save_png("%s/stage%d_art.png" % [_dir, st])
		b.save_png("%s/stage%d_old.png" % [_dir, st])
		var diff := Image.create(a.get_width(), a.get_height(), false, Image.FORMAT_RGBA8)
		var n := 0
		for y in a.get_height():
			for x in a.get_width():
				if a.get_pixel(x, y) != b.get_pixel(x, y):
					n += 1
					diff.set_pixel(x, y, Color.WHITE)
		if n > 0:
			diff.save_png("%s/stage%d_diff.png" % [_dir, st])
		total += n
		print("[light_diff] stage %d: %d of %d px differ" % [st, n, a.get_width() * a.get_height()])
		view_script.set(&"art_light", true)
	print("[light_diff] total %d" % total)
	quit()
