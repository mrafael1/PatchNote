extends SceneTree
## M82 (v17 HUD polish, batches 1 and 2): windowed captures of every module widget by state, the
## Bank's in-world chip follower and the full left HUD tower in a fight. A real window at 1920x1080.
##
##   godot --path . -s tools/card_m82_shots.gd -- [out_dir] [--seed=N] [--only=groups|bank|fight]
##
## Writes into out_dir (default res://.check/m82):
##   tower_g<N>_<st>_x3.png   a tower of four modules in one state, 3x (st = v01 / v10 / oc)
##   <id>_<st>.png            the module's unit (widget + pipe + chip bay + pips), 4x
##   crop_<id>_<st>_x4.png    the widget alone (with the OC case), 4x
##   bank_world_<st>.png      the Bank's chip follower beside the player, 3x
##   fight_tower_<st>.png     the whole left HUD tower in a fight (V1.0 and overclocked), 3x
##   fight_<st>.png           the full screen of that fight
## Never opens the save (the run scene does not). A hard timer quits the tool whatever happens.

const HARD_QUIT := 420.0
const WY0 := 66
const PITCH := 57
const ST := ["v01", "v10", "oc"]
const GROUPS := [
	["evolve", "fusion", "shop", "locked_room"],
	["lucky_7", "booster", "gold", "level_up"],
	["time_reload", "slow_motion", "infinite_ammo", "auto_fire"],
	["anticipation", "champion", "crates", "swarm"],
	["teleport", "timer", "quick_draw", "bank"],
	["grapple", "flask", "mutation", "path"],
]
var _dir := "res://.check/m82"
var _seed := 7
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m82_shots] hard quit")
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
	print("[m82_shots] %s (%d) %dx%d" % [p, img.save_png(p), img.get_width(), img.get_height()])


## The art frame, sampled back to native art px (the full screen shot kept in meta "shot").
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
	_game.set_meta(&"shot", shot)
	return out


func _boot(layout: Array, clear: bool) -> void:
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
	_game.loadout().give(&"laser")
	if clear:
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


func _groups() -> void:
	for gi in GROUPS.size():
		for st in 3:
			var lay: Array = []
			for id: String in GROUPS[gi]:
				lay.append("%s:%d" % [id, st])
			await _boot(lay, true)
			await _real(0.3)
			var nat := await _native()
			_save(_x(nat.get_region(Rect2i(0, 0, 102, nat.get_height())), 3), "tower_g%d_%s_x3" % [gi + 1, ST[st]])
			for i in 4:
				var id: String = GROUPS[gi][i]
				var uy := WY0 + i * PITCH
				_save(_x(nat.get_region(Rect2i(0, uy - 1, 102, 57)), 4), "%s_%s" % [id, ST[st]])
				_save(_x(nat.get_region(Rect2i(0, uy - 1, 67, 47)), 4), "crop_%s_%s_x4" % [id, ST[st]])
				var m: Object = _game.card.at(i)
				print("[m82_shots] state %s st=%d ws=%s" % [id, st, m.call(&"widget_state") if m != null else "-"])


## The Bank's chip follower trotting after the player, in each state.
func _bank() -> void:
	for st in 3:
		await _boot(["bank:%d" % st], true)
		var p := _game.player as Node2D
		for i in 90:
			p.global_position += Vector2(1.5, 0.4)
			await physics_frame
		await _real(0.4)
		await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image()
		var c := p.get_global_transform_with_canvas().origin
		var r := Rect2i(Vector2i(c) - Vector2i(220, 150), Vector2i(440, 300)).intersection(Rect2i(Vector2i.ZERO, shot.get_size()))
		_save(_x(shot.get_region(r), 3), "bank_world_%s" % ST[st])


## The whole left HUD tower in a fight, at V1.0 and overclocked.
func _fights() -> void:
	for st: int in [1, 2]:
		var lay: Array = []
		for id: String in ["evolve", "bank", "level_up", "lucky_7"]:
			lay.append("%s:%d" % [id, st])
		await _boot(lay, false)
		var side: String = _game.room().doors.keys()[0]
		var gap: Rect2 = load("res://card/stage_room.gd").door_gap(side)
		var dirs := {"n": Vector2.UP, "e": Vector2.RIGHT, "s": Vector2.DOWN, "w": Vector2.LEFT}
		_game.player.global_position = gap.get_center() + dirs[side] * 20.0
		await _wait(24)
		var foe := get_first_node_in_group(&"enemy") as Node2D
		if foe != null:
			Input.warp_mouse(root.get_canvas_transform() * foe.global_position)
		Input.action_press(&"shoot")
		await _wait(50)
		var nat := await _native()
		_save(_x(nat.get_region(Rect2i(0, 0, 102, nat.get_height())), 3), "fight_tower_%s" % ST[st])
		_save(_game.get_meta(&"shot") as Image, "fight_%s" % ST[st])
	Input.action_release(&"shoot")


func _run() -> void:
	var only := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
		elif a.begins_with("--only="):
			only = a.trim_prefix("--only=")
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	await _wait(6)
	if only == "" or only == "groups":
		await _groups()
	if only == "" or only == "bank":
		await _bank()
	if only == "" or only == "fight":
		await _fights()
	print("[m82_shots] done")
	quit(0)
