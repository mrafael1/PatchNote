extends SceneTree
## M118: windowed captures of the Patch Notes board and WHAT'S NEW (mockup v38d), to look at.
##
##   godot --path . -s tools/card_board_shots.gd -- [out_dir] [--small]
##
## The title and its sticky note (and hovered), WHAT'S NEW growing out of it, open, flying back, the hub with its PATCH NOTES folder (two NEW combos), the board
## with seven found (two NEW), with every combo found, and a later build's two boards (made-up
## combos). --small boots on the smallest art frame (534 x 300). The profile is off under -s: the
## found combos live in memory only, the save is never opened. A hard timer quits the tool.

const HARD_QUIT := 120.0
const SEVEN: Array[String] = ["YEET", "FISHING BOT", "BULLET TIME", "DEAD-EYE", "FOCUS", "ONE CUT", "HIGH ROLLER"]
var _dir := "res://.check/m118"
var _small := false
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[board_shots] hard quit")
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
	print("[board_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a == "--small":
			_small = true
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	var prof: GDScript = load("res://core/card_profile.gd")
	prof.call(&"clear_discovered")
	for n: String in SEVEN:
		prof.call(&"discover", "combos", n)
	var seen: Array[String] = []
	for n: String in SEVEN:
		if n != "ONE CUT" and n != "HIGH ROLLER":
			seen.append(n)
	seen.sort()
	prof.set(&"combos_seen", seen)
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = 7
	script.force_title = true
	if _small:
		script.force_art = Vector2i(534, 300)
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(40)
	await _shot("00a_title_note")
	var title: Node = _game.title
	var note: Rect2 = title.call(&"note_rect")
	title.scene.call(&"set_mouse", note.get_center())
	await _wait(2)
	await _shot("00b_title_note_hover")
	title.scene.call(&"set_mouse", Vector2.ZERO)
	_game.call(&"open_whats_new")
	await _wait(6)
	await _shot("00c_whats_new_opening")
	await _wait(30)
	await _shot("00d_whats_new")
	_game.whats_new.call(&"close")
	await _wait(14)
	await _shot("00e_whats_new_flying_back")
	await _wait(30)
	await _shot("00f_note_after")
	if is_instance_valid(_game.whats_new):
		_game.call(&"close_whats_new")
	_game.title.zoomed = true
	_game.call(&"_on_title", "play")
	await _wait(40)
	var hub: Node = _game.hub
	var icons: Array = (load("res://card/card_hub.gd") as GDScript).get_script_constant_map()["ICONS"]
	for i in icons.size():
		if String(icons[i].id) == "patch_notes":
			hub.call(&"set_sel", i)
	await _wait(50)
	await _shot("01_hub_patch_notes")
	hub.call(&"confirm")
	await _wait(60)
	await _shot("02_board_seven_two_new")
	var board: Node = _game.patch_board
	board.set(&"sel", 13)   # FOCUS, found
	await _wait(2)
	await _shot("03_board_focus_read")
	board.set(&"sel", 17)   # an unfound 3+ one
	await _wait(2)
	await _shot("04_board_unfound_read")
	# Every combo found.
	var all: Array = []
	for row: Array in (load("res://card/card_combos.gd") as GDScript).get(&"TABLE"):
		if not String(row[0]) in all:
			all.append(String(row[0]))
	board.call(&"setup", "M118", (load("res://card/card_combos.gd") as GDScript).get(&"TABLE"), all, [])
	await _wait(2)
	await _shot("05_board_all_found")
	# A later build: 14 more pairs and two more 3+ combos, two boards.
	var table: Array = ((load("res://card/card_combos.gd") as GDScript).get(&"TABLE") as Array).duplicate()
	var ids: Array = (load("res://card/card_modules.gd") as GDScript).get(&"DEFS").keys()
	ids.sort()
	for i in 14:
		table.append(["FUTURE %d" % (i + 1), [String(ids[(i * 5 + 1) % ids.size()]), String(ids[(i * 7 + 4) % ids.size()])]])
	table.append(["FUTURE 15", [String(ids[2]), String(ids[9]), String(ids[15])]])
	table.append(["FUTURE 16", [String(ids[3]), String(ids[10]), String(ids[16])]])
	board.set(&"calm", true)
	board.call(&"setup", "M118", table, SEVEN + ["FUTURE 3", "FUTURE 8"], ["FUTURE 8"])
	await _wait(2)
	await _shot("06_later_board_1")
	board.call(&"flip", 1)
	await _wait(2)
	await _shot("07_later_board_2")
	board.call(&"close")
	await _wait(20)
	await _shot("08_hub_after")
	quit(0)
