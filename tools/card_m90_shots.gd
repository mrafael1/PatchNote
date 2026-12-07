extends SceneTree
## M90 (the module pass: Quick-draw, Bank, Lucky Charm, Evolve): windowed captures of the four
## reworked widgets in each state, live (a boost running, bits banked, the chip below Evolve
## evolved), and of the Lucky Charm's two shows in the room (the two reels over a gold kill, the two
## dice of any other draw). A real window at 1920x1080.
##
##   godot --path . -s tools/card_m90_shots.gd -- [out_dir] [--seed=N]
##
## Writes into out_dir (default res://.check/m90):
##   tower_<st>_x3.png        the tower (Quick-draw, Bank, Evolve, Lucky Charm) in one state, 3x
##   crop_<id>_<st>_x4.png    the widget alone, 4x (st = v01 / v10 / oc)
##   idle_quick_draw_<st>_x4.png   Quick-draw with no boost running
##   reel_<phase>_x4.png      the gold kill's two reels: spin, lock (the lost roll struck out), hold
##   reel_plain_x4.png        the same kill with no charm: one reel
##   dice_<phase>_x4.png      the two dice: roll, kept
## Never opens the save (the run scene does not). A hard timer quits the tool whatever happens.

const HARD_QUIT := 300.0
const WY0 := 66
const PITCH := 57
const ST := ["v01", "v10", "oc"]
const IDS := ["quick_draw", "bank", "evolve", "lucky_7"]
var _dir := "res://.check/m90"
var _seed := 7
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m90_shots] hard quit")
		quit(1))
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
	print("[m90_shots] %s (%d) %dx%d" % [p, img.save_png(p), img.get_width(), img.get_height()])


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
	for round_n in 3:
		for e in get_nodes_in_group(&"enemy"):
			for c in e.get_children():
				if c.has_method(&"kill") and c.has_method(&"heal") and not bool(c.get(&"dead")):
					c.call(&"kill", load("res://core/damage_info.gd").call(&"make", 999.0, &"projectile", &"player", (e as Node2D).global_position))
		await _wait(6)
	for i in layout.size():
		var part := String(layout[i]).split(":")
		_game.card.slot_in(part[0], i, int(part[1]) if part.size() > 1 else 0)
	_game.tower.time_shift += 5000
	await _wait(8)
	_game.tower.time_shift += 1000
	await _wait(6)


func _towers() -> void:
	for st in 3:
		var lay: Array = []
		for id: String in IDS:
			lay.append("%s:%d" % [id, st])
		await _boot(lay)
		_game.card.module("bank").set(&"balance", [10, 30, 160][st])
		await _real(0.3)
		var idle := await _native()
		_save(_x(idle.get_region(Rect2i(0, WY0 - 1, 67, 47)), 4), "idle_quick_draw_%s_x4" % ST[st])
		# A switch: the boost starts; a third of it later the dial has drained a little.
		_game.loadout().select_slot(1)
		await _real(1.0 if st == 0 else 2.0)
		var nat := await _native()
		_save(_x(nat.get_region(Rect2i(0, 0, 102, nat.get_height())), 3), "tower_%s_x3" % ST[st])
		for i in 4:
			_save(_x(nat.get_region(Rect2i(0, WY0 + i * PITCH - 1, 67, 47)), 4), "crop_%s_%s_x4" % [IDS[i], ST[st]])
			var m: Object = _game.card.at(i)
			print("[m90_shots] state %s st=%d ws=%s" % [IDS[i], st, m.call(&"widget_state") if m != null else "-"])


func _around(nat: Image, world: Vector2, size: Vector2i) -> Image:
	var c := Vector2i(_game.room_at) + Vector2i((world / float(_game.WORLD_PX)).round())
	return nat.get_region(Rect2i(c - Vector2i(size.x / 2, size.y - 12), size).intersection(Rect2i(Vector2i.ZERO, nat.get_size())))


func _reels() -> void:
	await _boot(["gold:1"])
	var gold: Object = _game.card.module("gold")
	var at: Vector2 = (_game.player as Node2D).global_position + Vector2(160, 0)
	var foe := Node2D.new()
	foe.set_meta(&"card_gold", true)
	root.add_child(foe)
	foe.global_position = at
	gold.call(&"on_kill", foe, null)
	await _real(0.2)
	_save(_x(_around(await _native(), at, Vector2i(80, 60)), 4), "reel_plain_x4")
	await _real(1.5)
	_game.card.slot_in("lucky_7", 1, 0)
	await _wait(4)
	# A kill whose two rolls differ, so the lost reel shows another symbol than the kept one.
	for tries in 40:
		gold.call(&"on_kill", foe, null)
		var pop: Object = null
		for c in _game._ui.get_children():
			if c.get(&"lost") != null and not c.is_queued_for_deletion():
				pop = c
		if pop != null and int(pop.get(&"lost")) != int(pop.get(&"sym")):
			print("[m90_shots] reel kept=%d lost=%d" % [int(pop.get(&"sym")), int(pop.get(&"lost"))])
			break
		if pop != null:
			pop.free()
	await _real(0.2)
	_save(_x(_around(await _native(), at, Vector2i(80, 60)), 4), "reel_spin_x4")
	await _real(0.38)
	_save(_x(_around(await _native(), at, Vector2i(80, 60)), 4), "reel_lock_x4")
	await _real(0.15)
	_save(_x(_around(await _native(), at, Vector2i(80, 60)), 4), "reel_hold_x4")
	await _real(1.5)
	_game.lucky_pop(at)
	await _real(0.1)
	_save(_x(_around(await _native(), at, Vector2i(80, 60)), 4), "dice_roll_x4")
	await _real(0.25)
	_save(_x(_around(await _native(), at, Vector2i(80, 60)), 4), "dice_kept_x4")
	foe.queue_free()


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	await _wait(6)
	await _towers()
	await _reels()
	print("[m90_shots] done")
	quit(0)
