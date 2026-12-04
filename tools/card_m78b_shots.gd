extends SceneTree
## M78b (PLAN 0.17): the design's other five combos in action and the full-card offer dropped on a
## bay. A real window at 1920x1080; each shot also saves the tower cropped at 2x.
##
##   godot --path . -s tools/card_m78b_shots.gd -- [out_dir] [--seed=N]
##
##   a_parry        PARRY BLINK: a blink through three enemy shots, reflected (the player's now),
##                  the spark from Teleport to Anticipation
##   b_dead_eye     DEAD-EYE: in slow motion a draw shot splits to the three nearest enemies
##   c_route_spin   ROULETTE ROUTE: the route screen's hand, its last card the SPIN card
##   c_route_reel   ...taken: Gold's reel spins to the room it picked
##   s_slow_alone   M78c: slow motion alone (bullet time): the world at 0.4, the player at 0.7,
##                  his shots in the air
##   d_step         STEP MODE (M78c): slow motion held, standing still: the world frozen (an enemy
##                  shot held), free turns from a level; the spark passed along the run
##   e_house        HOUSE EDGE: three actions, three windows (the third pays the line)
##   f_offer_link   the full-card offer held over bay 2: the red dashed edge on Booster, two lime
##                  jumpers (PARRY BLINK, BULLET TIME) and STEP MODE's below
##   f_offer_break  another offer held over Anticipation: the red edge, the red X (BULLET TIME
##                  lost), Slow motion's amber border
##   f_offer_drop   let go: the replaced module goes out, the offered chip flies in (a real install)
##   g_tags         the mouse on a jumper inside the full run: every combo it carries, stacked
##
## Never opens the save (the run scene does not). A hard timer quits the tool whatever happens.

const HARD_QUIT := 150.0
var _dir := "res://.check/m78b/shots"
var _seed := 7
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m78b_shots] hard quit")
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
	print("[m78b_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])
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


## A beetle at `off` from the player, held still (its process off) so the shot shows it in place.
func _foe(off: Vector2) -> Node2D:
	var foe := (load("res://card/card_foes.gd") as GDScript).call(&"spawn", "beetle", _game.player.global_position + off) as Node2D
	await _wait(3)
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	return foe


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
	var foes_gd: GDScript = load("res://card/card_foes.gd")

	# a. PARRY BLINK: three enemy shots on the blink's line.
	await _boot(["teleport", "anticipation", "booster", "gold"])
	var p0: Vector2 = _game.player.global_position
	for y: float in [-10.0, 6.0, 20.0]:
		foes_gd.call(&"shoot", p0 + Vector2(90 + y * 3.0, y), Vector2(-1, 0), 60.0)
	await _foe(Vector2(420, -30))
	await _wait(3)
	var tp: Object = _game.card.module("teleport")
	tp.set(&"charges", 3)
	print("[m78b_shots] blink ", tp.call(&"blink", Vector2(1, 0)), " parried ", tp.get(&"parried"))
	await _wait(5)
	_spark_at(60)
	await _wait(1)
	await _shot("a_parry")

	# b. DEAD-EYE: a draw shot in slow motion splits to the three nearest.
	await _boot(["quick_draw", "slow_motion", "booster", "gold"])
	for off: Vector2 in [Vector2(260, -40), Vector2(60, 220), Vector2(-280, 60), Vector2(300, 300)]:
		await _foe(off)
	var slow: Object = _game.card.module("slow_motion")
	slow.set(&"held", true)
	await _wait(4)
	var qd: Object = _game.card.module("quick_draw")
	var shot := (load("res://entities/projectile.tscn") as PackedScene).instantiate() as Node2D
	shot.position = _game.world.to_local(_game.player.global_position)
	shot.set(&"velocity", Vector2(900, 0))
	shot.set(&"faction", &"player")
	shot.set(&"kind", &"player_projectile")
	qd.set(&"armed", true)
	qd.set(&"_drawn", null)
	qd.set(&"_armed_frame", Engine.get_physics_frames())
	qd.call(&"on_shot", shot)
	_game.world.add_child(shot)
	await _real(0.5)
	await _shot("b_dead_eye")
	slow.set(&"held", false)

	# c. ROULETTE ROUTE: the route screen's SPIN card, then Gold's reel.
	await _boot(["path", "gold", "booster", "level_up"])
	var to := -1
	var side := ""
	var r: Object = _game.stage.rooms[_game.current]
	for s: String in (r.get(&"doors") as Dictionary).keys():
		if bool(_game.card.module("path").call(&"deals", r.doors[s])):
			to = int(r.doors[s])
			side = s
			break
	print("[m78b_shots] route to ", to, " ", side)
	_game.call(&"open_route", to, side)
	await _real(1.2)
	await _shot("c_route_spin")
	var hand: Array = _game.card.module("path").get(&"hand")
	_game.call(&"route_go", hand.size() - 1, true)
	await _real(0.25)
	await _shot("c_route_reel")
	print("[m78b_shots] spun ", _game.card.module("path").get(&"last_spin"))

	# s. M78c: slow motion alone, bullet time.
	await _boot(["slow_motion", "booster", "gold", "path"])
	for off: Vector2 in [Vector2(260, -60), Vector2(-220, 140)]:
		var f2 := await _foe(off)
		f2.process_mode = Node.PROCESS_MODE_INHERIT
	slow = _game.card.module("slow_motion")
	slow.set(&"held", true)
	await _wait(3)
	for i in 3:
		root.get_node("RunState").call(&"spawn", load("res://entities/projectile.tscn"), _game.world.to_local(_game.player.global_position) + Vector2(20 + 30 * i, -4 * i),
				{&"kind": &"player_projectile", &"faction": &"player", &"velocity": Vector2(700, -60 * i)})
	await _real(0.25)
	print("[m78b_shots] player rate ", root.get_node("RunState").call(&"player_rate"))
	await _shot("s_slow_alone")
	slow.set(&"held", false)

	# d. STEP MODE: slow motion held, standing still; a level gave free turns.
	await _boot(["level_up", "slow_motion", "anticipation", "booster"])
	for off: Vector2 in [Vector2(240, -60), Vector2(-200, 120)]:
		var f := await _foe(off)
		f.process_mode = Node.PROCESS_MODE_INHERIT
	foes_gd.call(&"shoot", _game.player.global_position + Vector2(160, 20), Vector2(-1, 0), 300.0)
	_game.force_act = 0
	slow = _game.card.module("slow_motion")
	slow.set(&"held", true)
	await _wait(4)
	_game.card.module("level_up").call(&"level_now")
	await _wait(2)
	_spark_at(int(_game.tower.FIRE_RUN * 1000.0) + 40)
	await _wait(1)
	print("[m78b_shots] step ", slow.get(&"stepping"), " turns ", slow.get(&"turns"))
	await _shot("d_step")

	# e. HOUSE EDGE: two actions, two windows stopped.
	await _boot(["level_up", "slow_motion", "anticipation", "gold"])
	_game.force_act = 0
	slow = _game.card.module("slow_motion")
	slow.set(&"held", true)
	await _wait(3)
	# Act until the line pays (the third window), then shoot at once: three pops in the air.
	var gold: Object = _game.card.module("gold")
	for i in 12:
		_game.force_act = 1
		await _wait(4)
		_game.force_act = 0
		await _wait(4)
		if int(gold.get(&"lines")) > 0:
			break
	print("[m78b_shots] house lines ", gold.get(&"lines"), " paid ", gold.get(&"line_paid"))
	await _shot("e_house")
	slow.set(&"held", false)
	_game.force_act = -1

	# f. The full-card offer dropped on a bay.
	await _boot(["teleport", "booster", "slow_motion", "level_up"])
	_game.call(&"_show_offer", {"id": "anticipation", "flavour": "", "line": ""})
	await _real(0.6)
	var t: Object = _game.tower
	var chip: Vector2 = (_game.call(&"offer_chip_rect") as Rect2).get_center()
	print("[m78b_shots] grab offer ", _game.call(&"grab_offer", chip))
	var over: Vector2 = t.call(&"bay_chip_at", 1) + Vector2(-4, 2)
	_game.call(&"drag_offer", over)
	await _wait(3)
	print("[m78b_shots] hint ", t.get(&"hint"))
	await _shot("f_offer_link")
	_game.call(&"drop_offer", over)
	var anims: Dictionary = t.get(&"_anims")
	anims[1]["t0"] = int(t.call(&"_now")) - 350 - 140
	await _wait(1)
	await _shot("f_offer_drop")
	await _boot(["slow_motion", "anticipation", "booster", "level_up"])
	_game.call(&"_show_offer", {"id": "gold", "flavour": "", "line": ""})
	await _real(0.6)
	t = _game.tower
	chip = (_game.call(&"offer_chip_rect") as Rect2).get_center()
	_game.call(&"grab_offer", chip)
	over = t.call(&"bay_chip_at", 1) + Vector2(-4, 2)
	_game.call(&"drag_offer", over)
	await _wait(3)
	print("[m78b_shots] hint ", t.get(&"hint"))
	await _shot("f_offer_break")
	_game.call(&"cancel_held")

	# g. The name tags of a gap inside the full run.
	await _boot(["level_up", "slow_motion", "anticipation", "gold"])
	_game.tower.set(&"hover_gap", 1)
	await _wait(3)
	await _shot("g_tags")
	quit(0)
