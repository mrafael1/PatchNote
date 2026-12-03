extends SceneTree
## M71c.2: windowed captures of the second feedback patch, for the builder to look at: slow
## motion off and on in one fight, the level tile under the hearts, an ejected chip in the room,
## the pack cards at stage 1 and 2, the Booster widget at 0, 1 and 3 packs. A hard timer quits
## the tool whatever happens.
##
##   godot --path . -s tools/card_patch2_shots.gd -- [out_dir] [--seed=N] [--size=WxH] [--only=name,name]
##
## Never opens the save (the run scene does not).

const HARD_QUIT := 240.0
var _dir := "res://.check/m71c_2"
var _seed := 7
var _only: Array = []
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[patch2_shots] hard quit")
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
	print("[patch2_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])


func _want(name: String) -> bool:
	return _only.is_empty() or name in _only


func _boot(room: String, modules: Array = []) -> void:
	if is_instance_valid(_game):
		Input.action_release(&"shoot")
		root.get_node("RunState").clear_pauses()
		_game.queue_free()
		await _wait(3)
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = _seed
	script.next_room = room
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(10)
	root.get_node("RunState").invincible = true
	for id: String in modules:
		_game.card.slot_in(id)
	await _wait(30)


func _kill(e: Node) -> void:
	var h: Node = e.get(&"health")
	if h != null:
		h.call(&"kill", load("res://core/damage_info.gd").make(9999.0, &"projectile", &"player", (e as Node2D).global_position, &""))


func _hurt(left: int) -> void:
	var h: Node = _game.player.get(&"health")
	h.set(&"hp_ratio", float(left) / float(h.call(&"max_hp")))


func _boss() -> Node:
	for e in get_nodes_in_group(&"enemy"):
		if e.get(&"card_boss") == true:
			return e
	return null


## Runs until the boss telegraphs `attack` and is `part` through the tell. False on a timeout.
func _until_tell(attack: StringName, part: float) -> bool:
	for i in 2400:
		await physics_frame
		var b := _boss()
		if b == null:
			return false
		if StringName(b.get(&"attack")) == attack and int(b.get(&"act")) == 1 and float(b.call(&"tell_progress")) >= part:
			await process_frame
			return true
	return false


## A part of the screen (pixels), `scale` times larger, nearest.
func _crop(name: String, r: Rect2i, scale := 1) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image().get_region(r)
	if scale > 1:
		image.resize(r.size.x * scale, r.size.y * scale, Image.INTERPOLATE_NEAREST)
	var path := "%s/%s.png" % [_dir, name]
	print("[patch2_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])


func _tower_rect() -> Rect2i:
	var k: float = _game.get(&"k")
	var at: Vector2 = (_game.get(&"_ui") as Node2D).position
	return Rect2i(int(at.x), int(at.y), int(104 * k), int(root.size.y - at.y))


func _clear_room() -> void:
	for e in get_nodes_in_group(&"enemy"):
		e.queue_free()
	await _wait(3)


func _run() -> void:
	var size := Vector2i(1920, 1080)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
		elif a.begins_with("--only="):
			_only = Array(a.trim_prefix("--only=").split(","))
		elif a.begins_with("--size="):
			var parts := a.trim_prefix("--size=").split("x")
			size = Vector2i(int(parts[0]), int(parts[1]))
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(size)
	for i in 6:
		await process_frame
	var room_script: GDScript = load("res://card/stage_room.gd")
	var now := func() -> int: return Time.get_ticks_msec()

	if _want("slow"):
		# The same fight, slow motion off then on (and the meter nearly empty).
		await _boot("", ["slow_motion"])
		var m: RefCounted = _game.card.module("slow_motion")
		_game.player.global_position = room_script.middle() + Vector2(-120, 60)
		var pad: Node = load("res://core/player_input.gd").new()
		_game.player.add_child(pad)
		_game.player.set(&"input", pad)
		pad.set(&"fire", true)
		pad.set(&"aim_dir", Vector2.RIGHT)
		var foes: GDScript = load("res://card/card_foes.gd")
		var volley := func() -> void:
			for j in 5:
				foes.call(&"shoot", room_script.middle() + Vector2(380, -260 + j * 40), Vector2(-1, 0.25 + j * 0.12), 260.0)
		await _wait(100)
		volley.call()
		await _wait(40)
		await _shot("1_slow_off")
		m.set(&"held", true)
		volley.call()
		await _wait(40)
		await _shot("2_slow_on")
		var k: float = _game.get(&"k")
		var ui: Vector2 = (_game.get(&"_ui") as Node2D).position
		var at: Vector2 = ui + (Vector2(_game.room_at) + (_game.player as Node2D).global_position / 3.0) * k
		await _crop("2b_slow_on_player", Rect2i(int(at.x) - 300, int(at.y) - 200, 600, 400), 2)
		for i in 1200:
			await physics_frame
			if float(m.get(&"meter")) < 0.15:
				break
		await process_frame
		await _shot("3_slow_low_meter")
		m.set(&"held", false)
		pad.set(&"fire", false)
		await _wait(30)
		await _shot("3b_slow_released")
		# reduce_flashing: the flat tint only.
		var save: GDScript = load("res://core/save_game.gd")
		(save.call(&"state").settings as Dictionary)["reduce_flashing"] = true
		m.set(&"meter", 1.0)
		m.set(&"held", true)
		await _wait(30)
		await _shot("3c_slow_reduce_flashing")
		m.set(&"held", false)
		(save.call(&"state").settings as Dictionary)["reduce_flashing"] = false

	if _want("level"):
		await _boot("", ["level_up"])
		await _clear_room()
		_game.loadout().give(&"shotgun")
		var m: RefCounted = _game.card.module("level_up")
		m.set(&"waiting", 1)
		await _wait(40)
		await _shot("4_level_choice")
		var k: float = _game.get(&"k")
		var ui: Vector2 = (_game.get(&"_ui") as Node2D).position
		await _crop("5_level_tile_under_hearts", Rect2i(int(ui.x), int(ui.y), int(260 * k), int(120 * k)), 2)
		_game.call(&"_on_picked", 0)
		await _wait(30)
		# The hearts at their cap: the damage tile, same place.
		var h: Node = _game.player.get(&"health")
		h.set(&"base_max_hp", 8.0)
		m.set(&"waiting", 1)
		await _wait(40)
		await _crop("6_level_tile_boost", Rect2i(int(ui.x), int(ui.y), int(260 * k), int(120 * k)), 2)
		_game.call(&"_on_picked", 0)
		await _wait(10)

	if _want("drop"):
		await _boot("", ["booster", "level_up", "time_reload", "anticipation"])
		await _clear_room()
		_game.player.global_position = room_script.middle() + Vector2(-200, 80)
		await _wait(10)
		_game.call(&"_show_offer", {"id": "gold", "flavour": "", "line": ""})
		_game.take_offer()
		await _wait(10)
		_game.call(&"_on_swap_chosen", 0)
		for i in 9:
			await process_frame
		await _shot("7_chip_in_the_air")
		await _wait(60)
		await _shot("8_chip_on_the_floor_far")
		var d: Dictionary = _game.dropped[0]
		d["lock"] = 0
		_game.player.global_position = Vector2(d["spot"]) + Vector2(-50, 30)
		await _wait(30)
		await _shot("9_chip_on_the_floor_near")
		var k: float = _game.get(&"k")
		var ui: Vector2 = (_game.get(&"_ui") as Node2D).position
		var at: Vector2 = ui + (Vector2(_game.room_at) + Vector2(d["spot"]) / 3.0) * k
		await _crop("9b_chip_prompt", Rect2i(int(at.x) - 200, int(at.y) - 200, 400, 300), 2)

	if _want("pack"):
		for stage: int in [1, 2]:
			await _boot("", ["booster"])
			await _clear_room()
			_game.stage_no = stage
			await _wait(120)
			var m: RefCounted = _game.card.module("booster")
			m.set(&"packs", 1)
			m.call(&"open")
			_game.panels.skip_open()
			await _wait(10)
			await _shot("10_pack_cards_stage_%d" % stage)
			_game.call(&"_on_picked", 0)
			await _wait(40)

	if _want("booster"):
		await _boot("", ["booster"])
		await _clear_room()
		var m: RefCounted = _game.card.module("booster")
		var r := _tower_rect()
		await _wait(120)
		for n: int in [0, 1, 3]:
			m.set(&"packs", n)
			await _wait(12)
			await _crop("11_booster_widget_%d" % n, Rect2i(r.position + Vector2i(0, r.size.y / 6), Vector2i(r.size.x, r.size.y / 3)), 2)

	print("[patch2_shots] done")
	quit()
