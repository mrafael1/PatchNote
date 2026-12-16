extends SceneTree
## M123: windowed captures of the hub, SYSOP's desktop (mockup v34b).
##
##   godot --path . -s tools/card_hub_shots.gd -- [out_dir]
##
## Real window. Never opens the save (a tool run: CardProfile is off). At 1602 x 900 (art 534 x 300):
## 1_hub (RUN 1-7 chosen), 1c_locked (M146: before a first run's end), 1b_quick (M120.1: RUN 1-4 chosen; 5_deploy goes into it), 2_tutorial (TUTORIAL chosen, the robot beside it), 3_tray (SHUT DOWN lit),
## 5_deploy (the bars closed), 6_settings (the board over
## the hub); then at 1920 x 1080 (art 640 x 360): 7_hub_wide; then PLAY's push landing on the hub:
## 8_push_30 / 8_push_60 / 8_push_100, 9_back_50 (SHUT DOWN's pull out), 10_quit_to_hub (a boot after
## the run's QUIT); M120.2: 11_training (the DEBUG ROOM's training ground), 12_training_kill, 13_training_back
## (the target back on its spot); M120.3: 14_cable_near (the E cap), 15_cable_modules (OC), 16_cable_links,
## 17_cable_taken (the chip on the floor, the DPS meter). A hard timer quits the tool.

const HARD_QUIT := 90.0
var _dir := "res://.check/m123"
var _game: Node


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[hub_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


## Real seconds (the window's refresh may be above 60 Hz: frames would not time the push).
func _wait_s(sec: float) -> void:
	await create_timer(sec, true).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s.png" % [_dir, name]
	print("[hub_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	return e


func _boot(win: Vector2i, art: Vector2i, skip := true) -> void:
	DisplayServer.window_set_size(win)
	await _wait(6)
	var cg: Script = load("res://card/card_game.gd")
	cg.next_seed = 7
	cg.force_title = true
	cg.title_shown = false
	cg.force_art = art
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(30)
	if not skip:
		return
	_game.title.zoomed = true
	_game._on_title("play")
	await _wait(40)


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	await _boot(Vector2i(1602, 900), Vector2i(534, 300))
	var hub: Node2D = _game.hub
	await _wait(80)
	await _shot("1_hub")
	# M146: a save before its first run's end: UPGRADES, CODEX, RUN 1-7 and DEBUG locked, RUN 1-4 chosen.
	hub.set(&"run_due", true)
	hub.set_sel(hub.call(&"first_sel"))
	await _wait(90)
	await _shot("1c_locked")
	hub.set(&"run_due", false)
	hub.set_sel(3)   # M120.1: RUN 1-4 (the icons: TUTORIAL, UPGRADES, DEBUG, RUN 1-4, RUN 1-7, SETTINGS, SHUT DOWN)
	await _wait(90)
	await _shot("1b_quick")
	hub.set_sel(0)
	await _wait(120)
	await _shot("2_tutorial")
	hub.set_sel(6)
	await _wait(90)
	await _shot("3_tray")
	hub.set_sel(3)
	await _wait(10)
	hub.confirm()
	for i in 900:
		await process_frame
		if hub.mode == "deploy" and hub.mode_t > 1.3:
			break
	await _shot("5_deploy")
	_game.free()
	await _boot(Vector2i(1602, 900), Vector2i(534, 300))
	_game._on_hub("settings")
	await _wait(10)
	await _shot("6_settings")
	_game.free()
	await _boot(Vector2i(1920, 1080), Vector2i(640, 360))
	await _wait(60)
	await _shot("7_hub_wide")
	_game.free()
	await _boot(Vector2i(1602, 900), Vector2i(534, 300), false)
	_game.title.take(0)
	await _wait_s(0.45)
	await _shot("8_push_30")
	await _wait_s(0.45)
	await _shot("8_push_60")
	await _wait_s(0.8)
	await _shot("8_push_100")
	_game._on_hub("quit")
	await _wait_s(0.75)
	await _shot("9_back_50")
	_game.free()
	var cg: Script = load("res://card/card_game.gd")
	cg.next_hub = true
	await _boot(Vector2i(1602, 900), Vector2i(534, 300), false)
	await _wait(20)
	await _shot("10_quit_to_hub")
	_game.free()
	# M120.2: the DEBUG ROOM's training ground (a boot as the hub's reload makes it), a target shot.
	cg.next_training = true
	var prof: Script = load("res://core/card_profile.gd")   # M120.3: a few finds for the cable (memory only: the tool's profile is off)
	for m: String in ["grapple", "crates", "auto_fire", "gold", "katana", "shop"]:
		prof.discover("modules", m)
	for g: String in ["shotgun", "laser"]:
		prof.discover("guns", g)
	await _boot(Vector2i(1602, 900), Vector2i(534, 300), false)
	await _wait(60)
	await _shot("11_training")
	var tr: Node = _game.get(&"training")
	var foe: Node = tr.slots[2].foe
	foe.get_node(^"Health").call(&"kill", DamageInfo.make(999.0, &"projectile", &"player", (foe as Node2D).global_position))
	await _wait_s(0.5)
	await _shot("12_training_kill")
	await _wait_s(1.5)
	await _shot("13_training_back")
	# M120.3: the cable's dialogue: MODULES overclocked, then LINKS after one LV UP.
	var pl: Node2D = _game.get(&"player")
	pl.global_position = tr.call(&"cable_foot") * 3.0 + Vector2(0, 30)
	await _wait(20)
	await _shot("14_cable_near")
	tr.call(&"open_panel")
	var panel: Node = tr.get(&"panel")
	panel.call(&"step_state", 1)
	panel.call(&"step_state", 1)
	await _wait(10)
	await _shot("15_cable_modules")
	panel.call(&"act")
	panel.call(&"set_page", "links")
	panel.call(&"act")
	await _wait(10)
	await _shot("16_cable_links")
	panel.call(&"close")
	await _wait(40)
	await _shot("17_cable_taken")
	_game.free()
	quit(0)
