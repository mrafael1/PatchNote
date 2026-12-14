extends SceneTree
## M132.1: windowed captures of STAMPEDE (M129's legendary: Trainer + Swarm + Grapple) after its
## readability pass, to look at.
##
##   godot --path . -s tools/card_stampede_m132_1_shots.gd -- [out_dir]
##
## A team of three (Trainer overclocked) charges down the hook's line at three trojans that are NOT
## frozen (they walk and shoot as usual; the player is invincible): frames 4, 10 and 16 of the 0.4 s
## charge, then after it; the same charge under reduce_flashing. Seed 7, stage 1. The profile is off
## under -s: the save is never opened. A hard timer quits the tool whatever happens.

const HARD_QUIT := 120.0
var _dir := "res://.check/m132_1"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m132_1_shots] hard quit")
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
	print("[m132_1_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])


func _rs() -> Node:
	return root.get_node(^"RunState")


func _boot() -> void:
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = 7
	script.next_stage_no = 1
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(40)
	_rs().set(&"invincible", true)
	_game.legend_show.manual = true


func _end_game() -> void:
	_game.queue_free()
	await _wait(4)
	_rs().call(&"clear_pauses")


func _comp(n: Node, cls: String) -> Node:
	for c in n.get_children():
		var s: Script = c.get_script()
		if s != null and s.get_global_name() == cls:
			return c
	return null


func _dmg(n: float, at: Vector2) -> Object:
	return (load("res://core/damage_info.gd") as GDScript).call(&"make", n, &"projectile", &"player", at, &"tool")


func _me() -> Vector2:
	return _game.player.global_position


## An enemy `off` from the player, `hp` HP; `frozen` holds it still.
func _foe(off: Vector2, id := "trojan", hp := 60.0, frozen := true) -> Node2D:
	var foe: Node2D = (load("res://card/card_foes.gd") as GDScript).call(&"spawn", id, _me() + off)
	await _wait(2)
	foe.process_mode = Node.PROCESS_MODE_DISABLED if frozen else Node.PROCESS_MODE_INHERIT
	foe.global_position = _me() + off
	var h: Node = _comp(foe, "Health")
	if h != null:
		h.set(&"min_max_hp", hp)
		h.set(&"hp_ratio", 1.0)
	return foe


func _stampede(calm: bool) -> void:
	var settings: Dictionary = (load("res://core/save_game.gd") as GDScript).call(&"state").settings
	settings["reduce_flashing"] = calm
	await _boot()
	_game.legends_shown["STAMPEDE"] = true
	for id: String in ["trainer", "swarm", "grapple"]:
		_game.card.call(&"slot_in", id, -1, 2 if id == "trainer" else 0)
	await _wait(150)
	for e in get_nodes_in_group(&"enemy"):
		var h: Node = _comp(e, "Health")
		if h != null:
			h.call(&"kill", _dmg(999.0, (e as Node2D).global_position))
	await _wait(20)
	for p in get_nodes_in_group(&"pickup"):
		p.get_parent().remove_child(p)
		p.queue_free()
	_game.combo_banner.call(&"clear")
	var tr: Object = _game.card.call(&"module", "trainer")
	for off: Vector2 in [Vector2(-60, -30), Vector2(-60, 40), Vector2(-90, 0)]:
		var pet := await _foe(off, "beetle", 3.0)
		var h: Node = _comp(pet, "Health")
		h.call(&"take", _dmg(2.0, _me()))
		tr.call(&"capture", pet)
	await _wait(30)
	await _foe(Vector2(160, -10), "trojan", 60.0, false)
	await _foe(Vector2(230, 30), "trojan", 60.0, false)
	await _foe(Vector2(300, -40), "trojan", 60.0, false)
	var hook: Object = _game.card.call(&"module", "grapple")
	hook.call(&"throw", Vector2.RIGHT)
	var tag := "calm_" if calm else ""
	await _wait(4)
	await _shot("%s30_charge_f04" % tag)
	if not calm:
		await _wait(6)
		await _shot("31_charge_f10")
	else:
		await _wait(6)
	await _wait(6)
	await _shot("%s32_charge_f16" % tag)
	await _wait(14)
	await _shot("%s33_after" % tag)
	settings["reduce_flashing"] = false
	await _end_game()


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	await _stampede(false)
	await _stampede(true)
	quit(0)
