extends SceneTree
## M117.6: windowed captures of the Grapple feedback: the hook reeling a heart, reeling a module
## chip (and the chip at the feet after), the YEET crate held over the head, the crate in flight
## after the click, and the player wearing a stolen crown (bigger, gilded by the rush) beside a
## champion.
##
##   godot --path . -s tools/card_grapple_shots.gd -- [out_dir]
##
## Real window at 1602 x 900. Never opens the save (the run scene does not). The player is
## invincible and stands still. A hard timer quits the tool whatever happens.

const HARD_QUIT := 90.0
var _dir := "res://.check/m117_6/grapple"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[card_grapple_shots] hard quit")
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
	print("[card_grapple_shots] %s (%d)" % [path, image.save_png(path)])


func _clear() -> void:
	for e in get_nodes_in_group(&"enemy"):
		e.queue_free()
	for p in get_nodes_in_group(&"pickup"):
		p.queue_free()
	await _wait(4)


## Throws the hook along `dir`, waits until it has reeled `u` of the way in, freezes it there.
func _reel_shot(gr: Object, dir: Vector2, name: String, u := 0.45) -> void:
	gr.set(&"cooldown", 0.0)
	gr.call(&"throw", dir)
	for i in 90:
		var h: Node = gr.get(&"hook")
		if h == null or not is_instance_valid(h):
			break
		if String(h.get(&"phase")) == "reel" and float(h.get(&"age")) >= u * 0.22:
			h.process_mode = Node.PROCESS_MODE_DISABLED
			await _wait(3)
			await _shot(name)
			h.process_mode = Node.PROCESS_MODE_PAUSABLE
			break
		await physics_frame
	await _wait(30)


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(Vector2i(1602, 900))
	for i in 6:
		await process_frame
	var card_game: GDScript = load("res://card/card_game.gd")
	card_game.next_seed = 7
	card_game.next_stage_no = 1
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(30)
	root.get_node("RunState").invincible = true
	await _clear()
	var room: GDScript = load("res://card/stage_room.gd")
	var mid: Vector2 = room.floor_rect().get_center()
	var tile: float = 48.0
	_game.player.global_position = mid + Vector2(-4.0 * tile, 0)
	_game.card.slot_in("crates", 0, 0)
	_game.card.slot_in("grapple", 1, 0)
	_game.card.slot_in("champion", 2, 0)
	var gr: Object = _game.card.module("grapple")
	await _wait(40)
	await _clear()
	var me: Vector2 = _game.player.global_position
	# 1: a heart on the hook, on its way in.
	_game.drop_heart(me + Vector2(6.0 * tile, -6))
	await _wait(10)
	await _reel_shot(gr, Vector2.RIGHT, "1_reel_heart")
	# 2: a module chip on the hook, then lying at the feet.
	_game.drop_at("booster", _game.here(), 0, me + Vector2(6.0 * tile, 0))
	_game.dropped.back()["lock"] = 0
	await _wait(40)
	await _reel_shot(gr, Vector2.RIGHT, "2_reel_chip")
	await _wait(20)
	await _shot("2b_chip_at_feet")
	_game.dropped.clear()
	_game.call(&"_show_drops")
	# 3: YEET: the crate reeled in and held over the head.
	var cr: Object = _game.card.module("crates")
	var p := Vector2i((me / tile).floor())
	(_game.memo.get_or_add("crates", {}) as Dictionary)[_game.current] = [[p.x + 5, p.y, "", false]]
	cr.call(&"_show", _game.room())
	await _wait(10)
	var crate: Node2D = (cr.call(&"standing") as Array)[0]
	gr.set(&"cooldown", 0.0)
	gr.call(&"throw", (crate.position - (me + Vector2(0, -6))).normalized())
	for i in 90:
		if cr.get(&"held") != null and is_instance_valid(cr.get(&"held")):
			break
		await physics_frame
	await _wait(20)
	await _shot("3_hold_crate")
	# 4: the click: it flies toward the cursor (up and right here), caught mid-flight.
	var held: Node = cr.get(&"held")
	cr.call(&"throw_held", Vector2(1, -0.5).normalized())
	await _wait(9)
	if is_instance_valid(held):
		held.process_mode = Node.PROCESS_MODE_DISABLED
	await _wait(2)
	await _shot("4_crate_flight")
	if is_instance_valid(held):
		held.process_mode = Node.PROCESS_MODE_PAUSABLE
	await _wait(40)
	await _clear()
	# 5: the stolen crown: the player as big as a champion, gilded by the rush, a champion beside.
	var champ: Object = _game.card.module("champion")
	champ.set(&"_want", 2)
	var foes: GDScript = load("res://card/card_foes.gd")
	var stolen: Node = foes.spawn("beetle", me + Vector2(3.0 * tile, 0), 1)
	var other: Node = foes.spawn("beetle", me + Vector2(6.0 * tile, 0), 1)
	await _wait(60)
	for f: Node in [stolen, other]:
		f.set_meta(&"card_sleep_until", 1e9)
		f.set_process(false)
		f.set_physics_process(false)
	champ.call(&"steal", stolen)
	stolen.queue_free()
	await _wait(30)
	await _shot("5_crown")
	quit(0)
