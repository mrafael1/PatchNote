extends SceneTree
## M91 (module widgets by state): the real card run's tower with the redrawn widgets slotted in,
## each layout at V0.1 / 1.0 / OVERCLOCKED side by side. A real window at 1920x1080.
##
##   godot --path . -s tools/card_m91_towers.gd -- [out_dir] [--seed=N]
##
## Writes into out_dir (default res://.check/m91): live_<n>_x3.png, one a layout (LAYOUTS), the
## three states left to right. Never opens the save (the run scene does not). A hard timer quits.

const HARD_QUIT := 420.0
const LAYOUTS := [["teleport", "champion", "locked_room", "auto_fire"], ["grapple", "time_reload", "anticipation", "flask"],
	["slow_motion", "crates", "swarm", "timer"], ["path", "mutation", "fusion", "shop"]]
var _dir := "res://.check/m91"
var _seed := 7
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m91_towers] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _real(s: float) -> void:
	var until := Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame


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


func _boot(layout: Array) -> void:
	if is_instance_valid(_game):
		Input.action_release(&"shoot")
		_game.queue_free()
		await _wait(3)
	root.get_node("RunState").call(&"clear_pauses")
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = _seed
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(10)
	root.get_node("RunState").invincible = true
	_game.loadout().give(&"shotgun")
	_game.loadout().select_slot(0)
	for i in layout.size():
		var part := String(layout[i]).split(":")
		_game.card.slot_in(part[0], i, int(part[1]))
	_game.tower.time_shift += 5000
	await _wait(8)
	_game.tower.time_shift += 1000
	await _real(0.6)


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	await _wait(6)
	for n in LAYOUTS.size():
		var sheet: Image
		for st in 3:
			var lay: Array = []
			for id: String in LAYOUTS[n]:
				lay.append("%s:%d" % [id, st])
			await _boot(lay)
			var nat := await _native()
			var tower := nat.get_region(Rect2i(0, 0, 102, nat.get_height()))
			if sheet == null:
				sheet = Image.create(102 * 3 + 8, tower.get_height(), false, Image.FORMAT_RGBA8)
				sheet.fill(Color(0.05, 0.1, 0.13))
			sheet.blit_rect(tower, Rect2i(Vector2i.ZERO, tower.get_size()), Vector2i(st * 106, 0))
		sheet.resize(sheet.get_width() * 3, sheet.get_height() * 3, Image.INTERPOLATE_NEAREST)
		var p := "%s/live_%d_x3.png" % [_dir, n + 1]
		print("[m91_towers] %s (%d)" % [p, sheet.save_png(p)])
	print("[m91_towers] done")
	quit()
