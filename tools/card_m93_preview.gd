extends SceneTree
## M93: the review preview of two mockups, over the real card run (never the save: the run scene
## does not open it). A real window.
##
##   godot --path . -s tools/card_m93_preview.gd                      (interactive)
##   godot --path . -s tools/card_m93_preview.gd -- --shots [out_dir]  (captures, then quits)
##
## Keys (interactive):
##   F1  the edge-pins board on / off (SINGLE bridge, SANDWICH, HELD chip hints)
##   F2  SECRET COMBO + COMBO banner: holds, folds into chips, docks in the buff bar
##   F3  two snaps together: both dock
##   F4  a timed buff (Quick-draw x2, 6 s): its 2 px bar drains, then it leaves
##   F5  empty the buff bar            Esc quits
##   Hover a docked chip: the rack's dark tags (name, readout).
## The mockups (RouteMock, BuffBar, the banner's dock mode) are added here only.
## --shots writes shot_*.png into out_dir (default res://.check/m93). A hard timer quits it.

const HARD_QUIT := 240.0
var _dir := "res://.check/m93"
var _shots := false
var _seed := 7
var _game: Node          # a CardGame (untyped: a tool script compiles before the autoloads exist)
var _bar: Node2D         # BuffBar
var _route: Node2D       # RouteMock
var _down := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--shots":
			_shots = true
		elif a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
		elif not a.begins_with("--"):
			_dir = a
	if _shots:
		create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
			print("[m93_preview] hard quit")
			quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _real(s: float) -> void:
	var until := Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame


func _start() -> void:
	root.get_node("RunState").call(&"clear_pauses")
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = _seed
	script.dev_keys_override = 0
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(10)
	_game.loadout().give(&"shotgun")
	_game.loadout().select_slot(0)
	# The buff bar, right of the status bar, same top and height.
	var status: Node2D = _game.hud.status
	_bar = (load("res://card/buff_bar.gd") as GDScript).new()
	_bar.name = "BuffBarMock"
	_bar.z_index = 3
	_game._ui.add_child(_bar)
	_bar.landed.connect(func() -> void: status.call(&"flash"))
	_game.combo_banner.dock_fn = func(i: int) -> Vector2: return _bar.next_at(i)
	_game.combo_banner.docked.connect(func(e: Dictionary) -> void: _bar.take(e))
	_route = (load("res://card/route_mock.gd") as GDScript).new()
	_route.name = "RouteMock"
	var size: Vector2i = _route.SIZE
	_route.position = Vector2(_game.room_at) + Vector2((_game.art.x - _game.room_at.x - size.x) / 2, 44)
	_route.visible = false
	_game._ui.add_child(_route)
	if not _shots:
		var layer := CanvasLayer.new()
		layer.layer = 50
		var legend := Label.new()
		legend.text = "M93 preview   F1 edge pins board   F2 secret combo + combo -> dock   F3 two combos -> dock   F4 timed buff   F5 empty bar   hover a chip   Esc quit"
		legend.add_theme_font_size_override(&"font_size", 13)
		legend.position = Vector2(8, root.size.y - 24)
		layer.add_child(legend)
		root.add_child(layer)


func _sync() -> void:
	if not is_instance_valid(_game) or _bar == null:
		return
	var status: Node2D = _game.hud.status
	var sz: Vector2i = status.call(&"size")
	_bar.position = _game.hud.position + status.position + Vector2(sz.x + 2, 0)
	_bar.mouse = _game._mouse_ui


func _banner(secret: String, snaps: Array) -> void:
	_game.combo_banner.clear()
	if secret != "":
		_game.combo_banner.secret(secret)
	for s: String in snaps:
		_game.combo_banner.snap(s)


func _pressed(key: Key) -> bool:
	var now := Input.is_physical_key_pressed(key)
	var was := bool(_down.get(key, false))
	_down[key] = now
	return now and not was


func _keys() -> void:
	if _pressed(KEY_F1):
		_route.visible = not _route.visible
	if _pressed(KEY_F2):
		_banner("FISHING BOT", ["REEL-IN"])
	if _pressed(KEY_F3):
		_banner("", ["OVERVOLT", "AUTO FIRE ++"])
	if _pressed(KEY_F4):
		_bar.add("timed", "QUICK-DRAW", "X2 DAMAGE", "quick_draw", 6.0)
	if _pressed(KEY_F5):
		_bar.clear()
	if _pressed(KEY_ESCAPE):
		quit()


## The art frame, sampled back to native art px, then `scale` times bigger.
func _shot(name: String, crop := Rect2i(), scale := 3) -> void:
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	var k := int(_game.k)
	var at := Vector2i(_game._ui.position)
	var art: Vector2i = _game.art
	var out := Image.create(art.x, art.y, false, Image.FORMAT_RGBA8)
	for y in art.y:
		for x in art.x:
			out.set_pixel(x, y, shot.get_pixel(mini(at.x + x * k + k / 2, shot.get_width() - 1), mini(at.y + y * k + k / 2, shot.get_height() - 1)))
	if crop.size != Vector2i.ZERO:
		out = out.get_region(crop.intersection(Rect2i(Vector2i.ZERO, art)))
	out.resize(out.get_width() * scale, out.get_height() * scale, Image.INTERPOLATE_NEAREST)
	var p := "%s/shot_%s.png" % [_dir, name]
	print("[m93_preview] %s (%d)" % [p, out.save_png(p)])


func _capture() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	var art: Vector2i = _game.art
	var top := Rect2i(_game.room_at.x, 0, art.x - _game.room_at.x, 100)
	await _real(0.8)
	# 1. The pins board.
	_route.visible = true
	await _real(0.3)
	await _shot("pins_0_board", Rect2i(Vector2i(_route.position) - Vector2i(4, 4), Vector2i(_route.SIZE) + Vector2i(8, 8)), 4)
	await _real(0.27)
	await _shot("pins_1_board_beat", Rect2i(Vector2i(_route.position) - Vector2i(4, 4), Vector2i(_route.SIZE) + Vector2i(8, 8)), 4)
	await _shot("pins_2_in_game", Rect2i(), 2)
	_route.visible = false
	# 2. The banner docks: the hold, the fold, the flight, docked; then two snaps and a timed buff.
	await _shot("dock_0_empty_bar", top, 3)
	_banner("FISHING BOT", ["REEL-IN"])
	await _real(0.9)
	await _shot("dock_1_hold", top, 3)
	var banner: Node2D = _game.combo_banner
	while is_instance_valid(banner) and not banner.queue.is_empty() and float(banner.age) < float(banner.call(&"hold_end")) + 0.03:
		await process_frame
	await _shot("dock_2_fold", top, 3)
	while not banner.queue.is_empty() and float(banner.age) < float(banner.call(&"hold_end")) + 0.3:
		await process_frame
	await _shot("dock_3_fly", top, 3)
	while not banner.queue.is_empty():
		await process_frame
	await _wait(2)
	await _shot("dock_4_landed_flash", top, 3)
	_banner("", ["OVERVOLT", "AUTO FIRE ++"])
	while not banner.queue.is_empty():
		await process_frame
	_bar.add("timed", "QUICK-DRAW", "X2 DAMAGE", "quick_draw", 6.0)
	await _real(2.0)
	await _shot("dock_5_bar_full_timed", top, 3)
	# 3. The hover tags: on a snap chip, then on the timed one.
	_game._mouse_ui = _bar.position + Vector2(8 + 18 + 8, 10)
	_sync()
	await _wait(3)
	await _shot("dock_6_hover_snap", top, 3)
	_game._mouse_ui = _bar.position + Vector2(8 + 18 * 4 + 8, 10)
	_sync()
	await _wait(3)
	await _shot("dock_7_hover_timed", top, 3)
	print("[m93_preview] done")
	quit()


func _run() -> void:
	await _wait(6)
	await _start()
	if _shots:
		_capture.call_deferred()
	while true:
		await process_frame
		if not _shots or true:
			_sync()
		if not _shots:
			_keys()
