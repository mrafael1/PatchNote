extends SceneTree
## M71c.1: windowed captures of the feedback patch, for the builder to look at: the held gun
## (a strip of 8 directions for the pistol and the shotgun, and a fight), the pistol-only tower
## and its key caps, the pack (tear, fan, cards, replace, taken), the level's choice on the
## tower, a gold card, the reel pop, the terminal (default, too dear, bought), the boss door on
## each side. A hard timer quits the tool whatever happens.
##
##   godot --path . -s tools/card_patch_shots.gd -- [out_dir] [--seed=N] [--size=WxH] [--only=name,name]
##
## Never opens the save (the run scene does not).

const HARD_QUIT := 240.0
var _dir := "res://.check/m71c_1"
var _seed := 7
var _only: Array = []
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[patch_shots] hard quit")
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
	print("[patch_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])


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
	print("[patch_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])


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

	if _want("guns"):
		# The strip: 8 directions, the pistol then the shotgun, the player alone.
		await _boot("")
		await _clear_room()
		_game.player.global_position = room_script.middle()
		await _wait(4)
		var cell := 150
		# A plain input the tool steers (the mouse is not ours in a tool run).
		var pad: Node = load("res://core/player_input.gd").new()
		_game.player.add_child(pad)
		_game.player.set(&"input", pad)
		var strip := Image.create(cell * 8, cell * 2, false, Image.FORMAT_RGBA8)
		for row in 2:
			if row == 1:
				_game.loadout().give(&"shotgun")
				_game.loadout().select_slot(1)
			for d in 8:
				var at: Vector2 = root.get_canvas_transform() * (_game.player as Node2D).global_position
				pad.set(&"aim_dir", Vector2.from_angle(d * TAU / 8.0))
				await _wait(4)
				await RenderingServer.frame_post_draw
				var img := root.get_texture().get_image()
				strip.blit_rect(img, Rect2i(int(at.x) - cell / 2, int(at.y) - cell / 2 - 10, cell, cell), Vector2i(d * cell, row * cell))
		strip.resize(strip.get_width() * 2, strip.get_height() * 2, Image.INTERPOLATE_NEAREST)
		print("[patch_shots] guns_strip ", strip.save_png("%s/1_guns_strip.png" % _dir))

	if _want("fight"):
		# A fight with the pistol alone: the tower's second card is an empty seat.
		await _boot("")
		var foe: Node2D = null
		for i in 240:
			await physics_frame
			for e in get_nodes_in_group(&"enemy"):
				foe = e
			if foe != null and i > 60:
				break
		_game.player.global_position = room_script.middle() + Vector2(-120, 60)
		var pad2: Node = load("res://core/player_input.gd").new()
		_game.player.add_child(pad2)
		_game.player.set(&"input", pad2)
		pad2.set(&"fire", true)
		for i in 44:
			await physics_frame
			if is_instance_valid(foe):
				pad2.set(&"aim_dir", (foe.global_position - (_game.player as Node2D).global_position).normalized())
		await _shot("2_fight_pistol_only")
		pad2.set(&"fire", false)
		await _crop("3_tower_pistol_only", _tower_rect())

	if _want("keys"):
		await _boot("", ["booster", "slow_motion", "time_reload", "gold"])
		await _clear_room()
		await _wait(80)
		var r := _tower_rect()
		await _crop("4_tower_keys_top", Rect2i(r.position, Vector2i(r.size.x, r.size.y / 2)), 2)
		await _crop("4b_tower_keys_bottom", Rect2i(r.position + Vector2i(0, r.size.y / 2), Vector2i(r.size.x, r.size.y / 2)), 2)

	if _want("pack"):
		await _boot("", ["booster"])
		await _clear_room()
		var m: RefCounted = _game.card.module("booster")
		m.set(&"packs", 3)
		m.call(&"open")
		_game.panels.set(&"_opened", now.call() - 450)
		await _shot("5_pack_tear")
		_game.panels.set(&"_opened", now.call() - 655)
		await _shot("6_pack_fan")
		_game.panels.skip_open()
		_game.panels.hot = 1
		await _wait(8)
		await _shot("7_pack_cards_hover")
		_game.call(&"_on_picked", 1)
		_game.panels.set(&"_left_at", now.call() - 110)
		await _shot("8_pack_taken")
		await _wait(40)
		# Both slots full now? The first pack filled slot 2: the next one asks.
		m.call(&"open")
		_game.panels.skip_open()
		await _wait(4)
		_game.call(&"_on_picked", 0)
		await _wait(6)
		await _shot("9_pack_replace")
		_game.call(&"_on_replaced", 1)
		await _wait(30)

	if _want("level"):
		await _boot("", ["level_up"])
		await _clear_room()
		_game.loadout().give(&"shotgun")
		_game.loadout().set_weapon(&"shotgun", 2)
		var m: RefCounted = _game.card.module("level_up")
		m.set(&"waiting", 1)
		await _wait(20)
		await _shot("10_level_choice")
		var r := _tower_rect()
		await _crop("11_level_choice_tower", Rect2i(r.position, Vector2i(r.size.x, r.size.y * 2 / 5)), 2)
		_game.call(&"_on_picked", 1)
		await _wait(3)
		await _crop("12_level_taken_tower", Rect2i(r.position, Vector2i(r.size.x, r.size.y * 2 / 5)), 2)
		# A maxed weapon: its card turns gold (the sweep, then the card at rest).
		_game.loadout().set_weapon(&"pistol", 5)
		await _wait(4)
		await _crop("13_gold_card_sweep", Rect2i(r.position, Vector2i(r.size.x, r.size.y * 2 / 5)), 2)
		m.set(&"waiting", 1)
		await _wait(40)
		await _crop("14_gold_card_level", Rect2i(r.position, Vector2i(r.size.x, r.size.y * 2 / 5)), 2)
		_game.call(&"_on_picked", 0)

	if _want("reel"):
		await _boot("", ["gold"])
		await _clear_room()
		var mid: Vector2 = room_script.middle()
		var a: Node = _game.reel_pop(mid + Vector2(-260, 0), 0, "+3")
		var b: Node = _game.reel_pop(mid + Vector2(-90, 60), 0, "+3")
		var c: Node = _game.reel_pop(mid + Vector2(80, -40), 1, "+1")
		var d: Node = _game.reel_pop(mid + Vector2(250, 80), 4, "")
		var e: Node = _game.reel_pop(mid + Vector2(250, -120), 3, "+1")
		a.set(&"time_shift", 200)
		b.set(&"time_shift", 640)
		c.set(&"time_shift", 480)
		d.set(&"time_shift", 640)
		e.set(&"time_shift", 700)
		await _shot("15_reel_pops")

	if _want("terminal"):
		await _boot("terminal")
		_game.bits = 64
		await _wait(20)
		await _shot("16_terminal")
		_game.bits = 9
		_game.terminal.sel = 1
		_game.terminal.buy(1)
		await _shot("17_terminal_too_dear")
		_game.bits = 120
		await _wait(30)
		_game.terminal.buy(1)
		_game.terminal.set(&"_fly_at", Time.get_ticks_msec() - 90)
		await _shot("18_terminal_bought")
		_game.terminal.sel = _game.terminal.module_index()
		await _wait(30)
		await _shot("19_terminal_module")
		root.get_node("RunState").clear_pauses()

	if _want("doors"):
		# The boss door on each side it can appear on (seeds until the four are seen).
		var seen := {}
		var keep := _seed
		for s in range(1, 40):
			if seen.size() >= 4:
				break
			_seed = s
			await _boot("door")
			var side := String(_game.stage.gate()[1])
			if seen.has(side):
				continue
			seen[side] = s
			_game.key = &"none"
			var gap: Rect2 = room_script.door_gap(side)
			var at: Vector2 = root.get_canvas_transform() * gap.get_center()
			var k: float = _game.get(&"k")
			var half := int(40 * k)
			await _wait(20)
			await _crop("20_boss_door_%s_seed%d" % [side, s], Rect2i(int(at.x) - half, int(at.y) - half, half * 2, half * 2), 2)
		_seed = keep
		print("[patch_shots] door sides: ", seen)

	print("[patch_shots] done")
	quit()
