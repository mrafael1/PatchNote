extends SceneTree
## Mobile Port Phase 1: windowed captures of the phone layout (Mobile.force on) in a 20:9 window, for
## the builder to look at.
##
##   godot --path . -s tools/card_mobile_shots.gd -- [out_dir] [--size=WxH] [--seed=N] [--only=a,b]
##
## Default 1600 x 720 (a real 20:9 phone; the 640 x 360 art at k = 2, as a 2400 x 1080 phone at k = 3).
## Shots: 1_fight (the tower in, the room centred, both sticks held, the red tab, the combat pill),
## 2_cleared (the mint tab, an offer by the player: the E TAKE button), 3_drawer (the drawer out over
## the dimmed room, a chip's plate), 3b_drawer_panned (the drawer pushed up: its last bays),
## 4_armory (the armory, the Gun Bench, the controls). Never opens the save (the run scene does not).
## A hard timer quits the tool whatever happens.

const HARD_QUIT := 150.0
const MODULES: Array[String] = ["parry", "flask", "crates", "booster"]
var _dir := "res://.check/mobile_p1"
var _seed := 7
var _only: Array = []
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[mobile_shots] hard quit")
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
	print("[mobile_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])


func _want(name: String) -> bool:
	return _only.is_empty() or name in _only


func _boot(room: String, stage_no: int) -> void:
	if is_instance_valid(_game):
		_release()
		root.get_node("RunState").clear_pauses()
		_game.queue_free()
		await _wait(3)
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = _seed
	script.next_room = room
	script.next_stage_no = stage_no
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(10)
	root.get_node("RunState").invincible = true
	for id in MODULES:
		_game.card.slot_in(id)
	await _wait(170)   # the install plates play out (about two seconds)


func _release() -> void:
	if is_instance_valid(_game) and _game.touch != null:
		_game.touch.release_all()


func _kill_all() -> void:
	for e in get_nodes_in_group(&"enemy"):
		var h: Node = e.get(&"health")
		if h != null:
			h.call(&"kill", load("res://core/damage_info.gd").make(9999.0, &"projectile", &"player", (e as Node2D).global_position, &""))


func _report(tag: String) -> void:
	var t: Node = _game.touch
	var m: RefCounted = _game.mobile
	print("[mobile_shots] %s: window %s art %s k %d u %d frame %s room_at %s tab %s slide %.2f E '%s' keyed %d enemies %d" % [tag,
			root.size, _game.art, _game.k, t.call(&"u"), _game.frame_rect(), _game.room_at,
			"red" if m.call(&"locked") else "mint", m.get(&"slide"), t.call(&"interact_word"),
			(t.call(&"module_buttons") as Array).size(), _game.enemies_left()])


func _run() -> void:
	var size: Vector2i = load("res://core/mobile.gd").PREVIEW
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
		elif a.begins_with("--size="):
			var parts := a.trim_prefix("--size=").split("x")
			size = Vector2i(int(parts[0]), int(parts[1]))
		elif a.begins_with("--only="):
			_only = Array(a.trim_prefix("--only=").split(","))
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	load("res://core/mobile.gd").force = 1
	DisplayServer.window_set_size(size)
	for i in 6:
		await process_frame
	var room_script: GDScript = load("res://card/stage_room.gd")

	if _want("1_fight") or _want("2_cleared") or _want("3_drawer"):
		await _boot("", 1)
		_game.dev_room("elite")
		await _wait(30)
		var t: Node = _game.touch
		var uu: int = t.call(&"u")
		var r: int = t.get(&"STICK_R")
		# The left thumb walks right and up a little, the right one aims at the elite and fires.
		_game.player.global_position = room_script.middle() + Vector2(-330, 90)
		var m: Vector2 = t.call(&"move_rest") + Vector2(-10, -20) * uu
		t.call(&"touch", 0, m, true)
		t.call(&"drag", 0, m + Vector2(0.3, -1.0).normalized() * r * 0.35 * uu)
		var target := room_script.middle() as Vector2
		for e in get_nodes_in_group(&"enemy"):
			target = (e as Node2D).global_position
		var a: Vector2 = t.call(&"aim_rest") + Vector2(-14, -16) * uu
		t.call(&"touch", 1, a, true)
		for i in 40:
			var dir := (target - (_game.player as Node2D).global_position).normalized()
			t.call(&"drag", 1, a + dir * r * 0.9 * uu)
			await physics_frame
		await _wait(2)
		_report("fight")
		var inp: Object = _game.player.get(&"input")
		print("[mobile_shots] player at screen %s, aim_dir %s, aim stick %s" % [_game.world_to_screen((_game.player as Node2D).global_position),
				inp.get(&"aim_dir") if inp != null else "none", t.get(&"aim")])
		if _want("1_fight"):
			await _shot("1_fight")
		_release()
		_kill_all()
		await _wait(8)
		_kill_all()
		await _wait(50)
		# An offer by the player: the E button shows (TAKE).
		_game.call(&"_show_offer", _game.offers.call(&"debug_next", _game.card))
		await _wait(4)
		_game.player.global_position = _game.offer_spot + Vector2(-40, 20)
		await _wait(25)
		_report("cleared")
		if _want("2_cleared"):
			await _shot("2_cleared")
		# The play zoom: the body by the north wall, then by the south wall (the frame follows).
		if _want("5_top") or _want("6_bottom"):
			var home: Vector2 = _game.player.global_position
			var room_h: float = float(_game.touch.call(&"room_rect").size.y) / _game.k * 3.0
			for south: bool in [false, true]:
				_game.player.global_position.y = room_h * (0.82 if south else 0.2)
				await _wait(60)
				print("[mobile_shots] k %d cam %.1f" % [_game.k, _game.mobile.cam])
				await _shot("6_bottom" if south else "5_top")
			_game.player.global_position = home
			await _wait(30)
		# The drawer: tap the tab, then a press on bay 1's chip (its plate).
		var tab: Vector2 = (t.call(&"tab_rect") as Rect2).get_center()
		t.call(&"touch", 5, tab, true)
		t.call(&"touch", 5, tab, false)
		await _wait(25)
		var s: float = _game.mobile.call(&"drawer_scale")
		var chip: Vector2 = (load("res://card/tower.gd").chip_rect(1) as Rect2).get_center()
		var at: Vector2 = _game.frame_rect().position + ((_game.tower as Node2D).position + chip * s) * _game.k
		Input.warp_mouse(at)
		await _wait(40)
		_report("drawer")
		print("[mobile_shots] drawer scale %.3f: a tower art px = %d screen px" % [s, roundi(s * _game.k)])
		if _want("3_drawer"):
			await _shot("3_drawer")
		Input.warp_mouse(Vector2(size) - Vector2(4, 4))
		_game.mobile.call(&"pan_by", -400.0)
		await _wait(10)
		if _want("3_drawer"):
			await _shot("3b_drawer_panned")

	if _want("4_armory"):
		await _boot("terminal", 1)
		await _wait(30)
		# By the Gun Bench (the terminal's item 0): E BUY shows.
		var bench: Rect2 = _game.terminal.call(&"item_rect", 0)
		_game.player.global_position = (bench.get_center() + Vector2(0, bench.size.y / 2.0 + 12.0)) * 3.0
		await _wait(20)
		_report("armory")
		await _shot("4_armory")

	load("res://core/mobile.gd").force = -1
	quit()
