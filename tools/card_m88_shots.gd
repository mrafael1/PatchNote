extends SceneTree
## M88 (owner 2026-12-06, friends exe feedback): windowed captures of the KEY STAGE with its classic
## rooms (the start room and its minimap, a classic room, an epic room), the start screen with the
## FEEDBACK button, the feedback panel over it, and the end screen's new SPACE / ENTER rows. A real
## window at 1920x1080.
##
##   godot --path . -s tools/card_m88_shots.gd -- [out_dir]
##
## Writes into out_dir (default res://.check/m88), the art frame at 2x. The profile runs on a scratch
## save (user://m88_shots/save.json, wiped first) and the run log on a scratch file
## (user://m88_shots/card_runs.jsonl). Never the real save or log. A hard timer quits the tool.

const HARD_QUIT := 180.0
const SCRATCH := "user://m88_shots/save.json"
const SCRATCH_LOG := "user://m88_shots/card_runs.jsonl"
var _dir := "res://.check/m88"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)
var _cg: GDScript
var _log: GDScript


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m88_shots] hard quit")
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
	print("[m88_shots] %s (%d) %dx%d" % [p, img.save_png(p), img.get_width(), img.get_height()])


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
	print("[m88_shots] %s: line=\"%s\"" % [name, str(_game.perch.line)])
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
	DirAccess.make_dir_recursive_absolute("user://m88_shots")
	for f: String in [SCRATCH, SCRATCH_LOG]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	profile.path = SCRATCH
	profile.force = true
	profile.call(&"load_profile")
	tele.card_log_path = SCRATCH_LOG
	_log.force = true
	_log.opener = func(p: String) -> void: pass

	# The start screen with FEEDBACK; then the panel over it.
	await _boot(false, true)
	await _real(0.3)
	_game.title.sel = _game.title.IDS.find("feedback")
	_game.title.queue_redraw()
	await _wait(2)
	await _shot("title_feedback")
	_game._on_title("feedback")
	await _wait(4)
	await _shot("title_feedback_panel")
	_game._unhandled_input(_key(KEY_4))
	for i in 4:
		_game._unhandled_input(_key(KEY_DOWN))
	_game._unhandled_input(_key(KEY_ENTER))
	await _wait(4)
	await _shot("title_feedback_sent")
	print("[m88_shots] log: %s" % FileAccess.get_file_as_string(SCRATCH_LOG).strip_edges())

	# The KEY STAGE: the start room (minimap), a classic room west, the epic room behind it.
	await _boot(false)
	await _real(0.5)
	var st: Object = _game.stage
	var kinds: Array = []
	for r: Object in st.rooms:
		kinds.append("%s@%s" % [str(r.kind), str(r.cell)])
	print("[m88_shots] key stage rooms: %s" % str(kinds))
	await _shot("key_start")
	_game.enter_room(1, "e")
	await _real(0.8)
	await _shot("key_classic_west")
	_game.enter_room(2, "e")
	await _real(0.8)
	await _shot("key_epic_west")
	_game.enter_room(5, "n")
	await _real(0.8)
	await _shot("key_classic_south")

	# The end screen after a death: no panel, the new rows.
	await _boot(false)
	_game.card.slot_in("grapple", 0, 0)
	_game.play_msec = 125000
	await _real(0.4)
	_game._on_player_died()
	await _wait(4)
	print("[m88_shots] feedback panel after death: %s" % str(_game.feedback))
	await _shot("end_death")

	_log.force = false
	_log.opener = Callable()
	tele.card_log_path = "user://playtest/card_runs.jsonl"
	profile.force = false
	profile.path = "user://save/save.json"
	_game.queue_free()
	await _wait(3)
	quit(0)
