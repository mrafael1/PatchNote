extends SceneTree
## M87 (PLAN 0.18, the friends build): windowed captures of the start screen with its new buttons
## (CONTROLS, OPEN LOG FOLDER; and OPEN LOG FOLDER selected after a press, Blob's line), the controls
## card (from the start screen, and over the tutorial's room 1), the feedback panel after a death
## (empty, then filled with a typed note), the end screen after it, and the pause screen. A real window
## at 1920x1080.
##
##   godot --path . -s tools/card_m87_shots.gd -- [out_dir]
##
## Writes into out_dir (default res://.check/m87), the art frame at 2x. The profile runs on a scratch
## save (user://m87_shots/save.json, wiped first) and the run log on a scratch file
## (user://m87_shots/card_runs.jsonl); the log folder is never opened (a stub records it). Never the
## real save or log. A hard timer quits the tool whatever happens.

const HARD_QUIT := 180.0
const SCRATCH := "user://m87_shots/save.json"
const SCRATCH_LOG := "user://m87_shots/card_runs.jsonl"
var _dir := "res://.check/m87"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)
var _cg: GDScript
var _log: GDScript
var _opened: Array[String] = []


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m87_shots] hard quit")
		quit(1))
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dir = a
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _real(s: float) -> void:
	var until := Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame


func _x(img: Image, z: int) -> Image:
	var c := img.duplicate() as Image
	c.resize(c.get_width() * z, c.get_height() * z, Image.INTERPOLATE_NEAREST)
	return c


func _save(img: Image, name: String) -> void:
	var p := "%s/%s.png" % [_dir, name]
	print("[m87_shots] %s (%d) %dx%d" % [p, img.save_png(p), img.get_width(), img.get_height()])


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


func _shot(name: String) -> void:
	print("[m87_shots] %s: line=\"%s\"" % [name, str(_game.perch.line)])
	_save(_x(await _native(), 2), name)


func _rs() -> Node:
	return root.get_node("RunState")


func _key(code: Key, unicode := 0) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.unicode = unicode
	e.pressed = true
	return e


func _boot(tut: bool, title := false, controls := false) -> void:
	if is_instance_valid(_game):
		_game.queue_free()
		await _wait(3)
	_rs().call(&"clear_pauses")
	_cg.next_seed = 11
	_cg.next_room = ""
	_cg.next_stage_no = 0
	_cg.next_difficulty = 0
	_cg.next_tutorial = tut
	_cg.force_title = title
	_cg.force_controls = controls
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)   # not the current scene: the game's reloads only count
	await _wait(10)
	_rs().invincible = true


func _run() -> void:
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	DisplayServer.window_set_position(Vector2i.ZERO)
	await _wait(4)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_cg = load("res://card/card_game.gd")
	_log = load("res://card/card_run_log.gd")
	var tele: GDScript = load("res://systems/telemetry.gd")
	var profile: GDScript = load("res://core/card_profile.gd")
	DirAccess.make_dir_recursive_absolute("user://m87_shots")
	for f: String in [SCRATCH, SCRATCH_LOG]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	profile.path = SCRATCH
	profile.force = true
	profile.call(&"load_profile")
	tele.card_log_path = SCRATCH_LOG
	_log.force = true
	_log.opener = func(p: String) -> void: _opened.append(p)

	# The start screen with the new buttons; then OPEN LOG FOLDER pressed.
	await _boot(false, true)
	await _real(0.3)
	print("[m87_shots] title: ids %s" % str(_game.title.IDS))
	await _shot("title")
	_game.title.sel = 4
	_game.title.queue_redraw()
	_game._on_title("log")
	await _wait(4)
	print("[m87_shots] log folder opened: %s" % str(_opened))
	await _shot("title_log_folder")

	# The controls card from the start screen.
	_game.title.sel = 2
	_game.title.queue_redraw()
	_game._on_title("controls")
	await _wait(4)
	await _shot("controls_card")
	_game._unhandled_input(_key(KEY_ENTER))
	await _wait(2)
	print("[m87_shots] controls closed: %s, title back %s" % [str(_game.controls), str(is_instance_valid(_game.title))])

	# Over the tutorial's room 1 (once a process on a real boot).
	await _boot(true, false, true)
	await _real(0.3)
	await _shot("controls_tutorial")
	_game._unhandled_input(_key(KEY_ESCAPE))
	await _wait(2)

	# A death: the feedback panel, then filled, then the end screen.
	await _boot(false)
	_game.card.slot_in("grapple", 0, 0)
	_game.card.slot_in("auto_fire", 1, 1)
	_game.play_msec = 312000
	await _real(0.5)
	_game._on_player_died()
	await _wait(4)
	await _shot("feedback_empty")
	for e: InputEventKey in [_key(KEY_4), _key(KEY_DOWN), _key(KEY_RIGHT), _key(KEY_RIGHT), _key(KEY_DOWN), _key(KEY_RIGHT), _key(KEY_DOWN)]:
		_game._unhandled_input(e)
	for ch: String in "more guns please":
		_game._unhandled_input(_key(KEY_A, ch.unicode_at(0)))
	await _wait(3)
	await _shot("feedback_filled")
	_game._unhandled_input(_key(KEY_DOWN))
	await _wait(2)
	await _shot("feedback_send")
	_game._unhandled_input(_key(KEY_ENTER))
	await _wait(4)
	await _shot("end_after_feedback")
	print("[m87_shots] log: %s" % FileAccess.get_file_as_string(SCRATCH_LOG).strip_edges())

	# The v1.0 win's panel heading, and the pause screen.
	await _boot(false)
	_game.shipped = true
	_game._finish(&"clean")
	await _wait(4)
	await _shot("feedback_win")
	_game._unhandled_input(_key(KEY_ESCAPE))
	await _boot(false)
	await _real(0.3)
	_game._unhandled_input(_key(KEY_ESCAPE))
	await _wait(3)
	await _shot("pause")

	_log.force = false
	_log.opener = Callable()
	tele.card_log_path = "user://playtest/card_runs.jsonl"
	profile.force = false
	profile.path = "user://save/save.json"
	_game.queue_free()
	await _wait(3)
	quit(0)
