extends SceneTree
## M139: windowed captures of the hub's intro (mockup v47c) at its beats, then the live hub after it
## (a file hovered), and the panic under reduce_flashing.
##
##   godot --path . -s tools/card_intro_shots.gd -- [out_dir]
##
## A -s tool: CardProfile is off (the save is never read or written); the hub is made by hand.

const HARD_QUIT := 90.0
## [name, script second] (the intro's own clock; holds included by CardIntro.real_of).
const BEATS := [["00_clean", 0.3], ["01_zoom", 2.15], ["02_typing", 3.9], ["03_results", 5.55], ["04_scam", 6.5],
	["05_download", 7.4], ["06_doubt", 8.95], ["07_freeze", 10.19], ["08_tear", 10.8], ["09_burst", 11.4],
	["10_infect", 12.5], ["11_trace", 13.4], ["12_shell", 13.85], ["13_fill", 14.15], ["14_brackets", 14.8],
	["15_walk", 16.3]]
var _dir := "res://.check/m139"


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[intro_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s.png" % [_dir, name]
	print("[intro_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])


func _hub(calm: bool) -> Node2D:
	var hub: Node2D = load("res://card/card_hub.gd").new()
	hub.set(&"frame", Vector2i(640, 360))
	hub.scale = Vector2(2, 2)
	hub.set(&"version", "BUILD M139")
	hub.set(&"tutorial_due", true)
	hub.set(&"workshop_due", true)
	hub.set(&"run_due", true)   # M146: a fresh save: the robot walks to RUN 1-4
	hub.set(&"calm", calm)
	hub.set(&"intro_due", true)
	hub.set(&"sel", hub.call(&"first_sel"))
	root.add_child(hub)
	hub.set_process(false)   # the clock is set by hand
	return hub


func _at(hub: Node2D, s: float) -> void:
	var intro: RefCounted = hub.get(&"intro")
	intro.set(&"real", _intro().real_of(s))
	hub.queue_redraw()


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(Vector2i(1280, 720))
	for i in 6:
		await process_frame
	var hub: Node2D = _hub(false)
	for b: Array in BEATS:
		_at(hub, float(b[1]))
		await _shot(String(b[0]))
	# The end: the live hub (the intro done), then FREE_BITS.EXE hovered.
	hub.call(&"finish_intro")
	hub.call(&"step", 0.5)
	await _shot("16_end")
	hub.call(&"handle", _motion(), (hub.call(&"file_rect", 3) as Rect2).get_center())
	hub.call(&"step", 1.3)
	await _shot("17_hover_exe")
	var notes := (hub.call(&"file_rect", 1) as Rect2).get_center()
	hub.call(&"handle", _motion(), notes)
	hub.call(&"handle", _click(), notes)
	hub.call(&"step", 0.3)
	await _shot("18_notes")
	hub.call(&"handle", _click(), Vector2(10, 100))
	var trash := (hub.call(&"file_rect", 2) as Rect2).get_center()
	hub.call(&"handle", _motion(), trash)
	hub.call(&"handle", _click(), trash)
	hub.call(&"step", 0.05)
	await _shot("18b_trash_opening")
	hub.call(&"step", 0.3)
	await _shot("18c_trash")
	hub.queue_free()
	await process_frame
	var calm: Node2D = _hub(true)
	_at(calm, 11.6)
	await _shot("19_panic_calm")
	print("[intro_shots] intro %.2f s real" % _intro().length())
	quit(0)


func _intro() -> GDScript:
	return load("res://card/card_intro.gd")


func _motion() -> InputEventMouseMotion:
	return InputEventMouseMotion.new()


func _click() -> InputEventMouseButton:
	var c := InputEventMouseButton.new()
	c.button_index = MOUSE_BUTTON_LEFT
	c.pressed = true
	return c
