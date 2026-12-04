extends SceneTree
## M80 (PLAN 0.17, owner picks 2026-12-04): the five new combos in action. A real window at
## 1920x1080; each shot also saves the tower cropped at 2x.
##
##   godot --path . -s tools/card_m80_shots.gd -- [out_dir] [--seed=N]
##
##   a_crown        IDENTITY THEFT: the hook pulled a champion's crown off; it sits on the player's
##                  head, the common enemy pulled in, the spark from Grapple to Champion
##   b_yeet         YEET: a crate mid-throw along the pull, toward an enemy behind the player
##   c_debt         PAY TO WIN: bought on credit: the red, grumpy piggy on the floor and on the
##                  widget, the red debt bar under the balance
##   d_noon         HIGH NOON: a fight room's start: the holstered gun's ring full (weapon card,
##                  widget), the spark from Timer to Quick-draw
##   e_panic        PANIC ROOM: the sealed room's cache opened: a pack rises, the Booster's stack
##                  shows it
##   f_tag          the mouse on a jumper: IDENTITY THEFT's name tag (YEET's jumper below)
##
## Never opens the save (the run scene does not). A hard timer quits the tool whatever happens.

const HARD_QUIT := 150.0
var _dir := "res://.check/m80/shots"
var _seed := 7
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m80_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _real(s: float) -> void:
	var until := Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame


func _shot(name: String) -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s.png" % [_dir, name]
	print("[m80_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])
	var at: Vector2 = _game._ui.position
	var k := int(_game.k)
	var part := image.get_region(Rect2i(Vector2i(at), Vector2i(112 * k, 300 * k)).intersection(Rect2i(Vector2i.ZERO, image.get_size())))
	part.resize(part.get_width() * 2, part.get_height() * 2, Image.INTERPOLATE_NEAREST)
	part.save_png("%s/%s_tower.png" % [_dir, name])
	return image


func _kill_all() -> void:
	for round_n in 3:
		for e in get_nodes_in_group(&"enemy"):
			for c in e.get_children():
				if c.has_method(&"kill") and c.has_method(&"heal") and not bool(c.get(&"dead")):
					c.call(&"kill", load("res://core/damage_info.gd").call(&"make", 999.0, &"projectile", &"player", (e as Node2D).global_position))
		await _wait(6)


func _boot(layout: Array) -> void:
	if is_instance_valid(_game):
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
	await _kill_all()
	for i in layout.size():
		var part := String(layout[i]).split(":")
		if part[0] != "":
			_game.card.slot_in(part[0], i, int(part[1]) if part.size() > 1 else 0)
	_game.tower.time_shift += 5000   # the installs are over
	await _wait(8)
	_game.tower.time_shift += 1000   # the jumpers' blinks too
	await _wait(4)


## A beetle at world point `at`, held still (its process off) so the shot shows it in place.
func _foe(at: Vector2) -> Node2D:
	var foe := (load("res://card/card_foes.gd") as GDScript).call(&"spawn", "beetle", at) as Node2D
	await _wait(3)
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	return foe


## The first fight room not cleared, entered by its first door.
func _fight_room() -> void:
	for r in _game.stage.rooms:
		if String(r.kind) == "normal" and int(r.index) != int(_game.current) and not bool(r.cleared):
			_game.call(&"enter_room", r.index, String((r.doors as Dictionary).keys()[0]))
			return


## The spark of the newest fire, `ms` into its run.
func _spark_at(ms: int) -> void:
	var t: Object = _game.tower
	var fires: Dictionary = t.get(&"_fires")
	for g: int in fires.keys():
		fires[g]["t0"] = int(fires[g]["t0"]) - ms


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	await _wait(6)
	var tuning: Object = root.get_node("Tuning")

	# a. IDENTITY THEFT: the hook pulls the crown off; the crown on the player's head.
	await _boot(["grapple", "champion", "booster", "gold"])
	var champ: Object = _game.card.module("champion")
	champ.set(&"_want", 1)
	var p0: Vector2 = _game.player.global_position
	var foe := (load("res://card/card_foes.gd") as GDScript).call(&"spawn", "beetle", p0 + Vector2(220, -6)) as Node2D
	await _wait(40)   # crowned (the transform's spark landed)
	var gr: Object = _game.card.module("grapple")
	print("[m80_shots] throw ", gr.call(&"throw", Vector2(1, 0)))
	for i in 60:
		if not is_instance_valid(gr.get(&"hook")):
			break
		await _wait(1)
	if is_instance_valid(foe):
		foe.process_mode = Node.PROCESS_MODE_DISABLED
	print("[m80_shots] thefts ", gr.get(&"thefts"), " worn ", champ.get(&"worn"))
	await _foe(p0 + Vector2(-300, 120))
	_spark_at(60)
	await _wait(1)
	await _shot("a_crown")

	# b. YEET: a crate mid-throw along the pull.
	await _boot(["grapple", "crates", "booster", "gold"])
	var cr: Object = _game.card.module("crates")
	p0 = _game.player.global_position
	var tile := Vector2i((p0 / tuning.TILE).floor())
	(_game.memo as Dictionary).get_or_add("crates", {})[_game.current] = [[tile.x + 4, tile.y, "", false]]
	cr.call(&"_show", _game.room())
	await _wait(3)
	var crate: Node2D = (cr.call(&"standing") as Array)[0]
	var from := p0 + Vector2(0, -6)
	var dir := (crate.position - from).normalized()
	await _foe(crate.position - dir * 7.5 * tuning.TILE)
	gr = _game.card.module("grapple")
	gr.call(&"throw", dir)
	for i in 60:
		var air: Array = cr.call(&"in_air")
		if not air.is_empty() and float((air[0] as Object).get(&"travelled")) > 2.5 * tuning.TILE:
			break
		await _wait(1)
	for t: Node in cr.call(&"in_air"):
		t.process_mode = Node.PROCESS_MODE_DISABLED   # held mid-flight for the shot
	print("[m80_shots] yeets ", gr.get(&"yeets"))
	_spark_at(60)
	await _wait(2)
	await _shot("b_yeet")

	# c. PAY TO WIN: bought on credit, the bank in debt.
	await _boot(["bank", "shop", "booster", "gold"])
	var bank: Object = _game.card.module("bank")
	print("[m80_shots] borrow ", bank.call(&"borrow", 26), " debt ", bank.get(&"debt"))
	_game.combo_fired("PAY TO WIN", "shop")
	await _foe(_game.player.global_position + Vector2(260, -80))
	await _real(0.4)
	_spark_at(60)
	await _wait(2)
	await _shot("c_debt")

	# d. HIGH NOON: a fight room's start, the holstered ring full.
	await _boot(["quick_draw", "timer", "booster", "gold"])
	_game.loadout().give(&"shotgun", 1)
	_game.loadout().select_slot(0)
	_fight_room()
	await _wait(10)
	var qd: Object = _game.card.module("quick_draw")
	print("[m80_shots] noon ", qd.get(&"noons"), " ring ", qd.call(&"ring"))
	for e in get_nodes_in_group(&"enemy"):
		e.process_mode = Node.PROCESS_MODE_DISABLED
	_spark_at(60)
	await _wait(2)
	await _shot("d_noon")

	# e. PANIC ROOM: the sealed room's cache adds a pack.
	await _boot(["locked_room", "booster", "gold", "timer"])
	_fight_room()
	await _wait(8)
	await _kill_all()
	await _wait(10)
	var bo: Object = _game.card.module("booster")
	bo.set(&"packs", 0)
	var lr: Object = _game.card.module("locked_room")
	print("[m80_shots] cache ", lr.call(&"cache_waits"), " open ", lr.call(&"open_cache"), " packs ", bo.get(&"packs"))
	await _real(0.35)
	_spark_at(60)
	await _wait(1)
	await _shot("e_panic")

	# f. The name tag on a new combo's jumper.
	await _boot(["champion", "grapple", "crates", "booster"])
	_game.tower.set(&"hover_gap", 0)
	await _wait(3)
	await _shot("f_tag")
	quit(0)
