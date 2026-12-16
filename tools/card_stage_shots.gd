extends SceneTree
## M71c: windowed captures of the stage's ends (PLAN 0.16), for the builder to look at.
##
##   godot --path . -s tools/card_stage_shots.gd -- [out_dir] [--seed=N] [--size=WxH] [--only=name,name] [--stage=N]
##
## M124.1: `--stage` (default 1, THE BOARD) boots that stage; the run starts at the KEY STAGE now, so
## without it the tool landed in stage 0's start room.
##
## Never opens the save (the run scene does not). The elite mid-fight, the key card on the
## floor and in the HUD slot, the fountain before and after, the locked boss door, the boss in
## both phases with an attack telegraphed, a glitch frame, the reward chip, the terminal, the
## end summary, the minimap with its icons; M145.2: the Rewire overlay lit by a pad (`--only=rewire`). A hard timer quits the tool whatever happens.

const HARD_QUIT := 240.0
var _dir := "res://.check/m71c"
var _seed := 7
var _stage := 1
var _only: Array = []
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[stage_shots] hard quit")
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
	print("[stage_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])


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
	script.next_stage_no = _stage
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
		if StringName(b.get(&"attack")) == attack and int(b.get(&"act")) == 1 and b.has_method(&"tell_progress") and float(b.call(&"tell_progress")) >= part:
			await process_frame
			return true
	return false


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
		elif a.begins_with("--stage="):
			_stage = int(a.trim_prefix("--stage="))
		elif a.begins_with("--only="):
			_only = Array(a.trim_prefix("--only=").split(","))
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	var size := Vector2i(1920, 1080)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--size="):
			var parts := a.trim_prefix("--size=").split("x")
			size = Vector2i(int(parts[0]), int(parts[1]))
	DisplayServer.window_set_size(size)
	for i in 6:
		await process_frame
	var room_script: GDScript = load("res://card/stage_room.gd")

	if _want("elite"):
		# The elite mid-fight (its ring telegraphed), then its key card on the floor, then held.
		await _boot("elite", ["anticipation"])
		_game.player.global_position = room_script.middle() + Vector2(-300, 170)
		Input.action_press(&"shoot")
		var elite: Node = null
		for e in get_nodes_in_group(&"enemy"):
			if e.get(&"card_elite") == true:
				elite = e
		for i in 600:
			await physics_frame
			if elite != null:
				Input.warp_mouse(root.get_canvas_transform() * (elite as Node2D).global_position)
			if elite != null and not (elite.call(&"card_tells") as Array).is_empty() and i > 30:
				break
		await _wait(8)
		await _shot("1_elite_fight")
		Input.action_release(&"shoot")
		_game.player.global_position = room_script.middle() + Vector2(-420, 240)
		await _wait(2)
		if elite != null:
			(elite as Node2D).global_position = room_script.middle() + Vector2(60, 40)
			_kill(elite)
		for n in 3:
			for e in get_nodes_in_group(&"enemy"):
				_kill(e)
			await _wait(6)
		for p in get_nodes_in_group(&"pickup"):
			if StringName(p.get(&"weapon_id")) != &"keycard":
				p.queue_free()   # the bits would fly in and hide the card
		_game.player.global_position = _game.key_spot + Vector2(-190, 60)
		await _wait(40)
		await _shot("2_key_on_floor")
		_game.player.global_position = _game.key_spot + Vector2(-40, 20)
		await _wait(26)
		await _shot("3_key_in_slot")

	if _want("fountain"):
		await _boot("fountain")
		_hurt(1)
		_game.player.global_position = _game.station.position + Vector2(-70, 46)
		await _wait(30)
		await _shot("4_fountain_before")
		_game.press(&"interact")
		await _wait(22)
		await _shot("5_fountain_healing")
		await _wait(120)
		await _shot("6_fountain_after")

	if _want("door"):
		# The boss door without the card: the shake and the slot asking; then with it.
		await _boot("door")
		_game.key = &"none"
		var gate: Array = _game.stage.gate()
		var side := String(gate[1])
		var dirs := {"n": Vector2.UP, "e": Vector2.RIGHT, "s": Vector2.DOWN, "w": Vector2.LEFT}
		var gap: Rect2 = room_script.door_gap(side)
		_game.player.global_position = gap.get_center() - dirs[side] * 40.0
		await _wait(5)
		await _shot("7_door_locked")
		_game.key = &"held"
		_game.set(&"_bump_at", -100000)
		await _wait(60)
		_game.player.global_position = gap.get_center() - dirs[side] * 120.0
		await _wait(2)
		_game.player.global_position = gap.get_center() - dirs[side] * 40.0
		await _wait(12)
		await _shot("8_door_opening")
		await _wait(50)
		await _shot("8b_door_open")

	if _want("boss"):
		await _boot("boss", ["anticipation"])
		_game.player.global_position = room_script.middle() + Vector2(-260, 230)
		await _wait(20)
		await _shot("9_boss_enter")
		if _stage != 1:
			# M124.2: another stage's boss: one shot well into its first telegraph (card_tells), then on.
			var seen := 0
			for i in 900:
				await physics_frame
				var bb := _boss()
				seen = seen + 1 if bb != null and not (bb.call(&"card_tells") as Array).is_empty() else 0
				if seen >= 24:
					break
			await _shot("10_boss_tell")
			quit(0)   # the rest of this section is VIRUS.EXE's (its attacks, its zones)
			return
		elif await _until_tell(&"ring", 0.6):
			await _shot("10_boss_p1_ring_tell")
		if await _until_tell(&"charge", 0.7):
			await _shot("11_boss_p1_charge_tell")
		if await _until_tell(&"bugs", 0.6):
			await _shot("12_boss_p1_bugs_tell")
		var b := _boss()
		var h: Node = b.get(&"health")
		h.set(&"hp_ratio", 0.48)
		for i in 600:
			await physics_frame
			if int(b.get(&"act")) == 4:
				break
		await _wait(20)
		await _shot("13_boss_shift_glitch")
		if await _until_tell(&"corrupt", 0.7):
			await _shot("14_boss_p2_corrupt_tell")
		for i in 240:
			await physics_frame
			var burning := false
			for z: Dictionary in b.get(&"zones"):
				burning = burning or float(z["age"]) >= float(z["tell"])
			if burning:
				break
		await process_frame
		await _shot("15_boss_p2_zones_burn")
		if await _until_tell(&"ring", 0.95):
			await _shot("16_boss_p2_ring_glitch")
		for i in 300:
			await physics_frame
			if _game.room_view.glitching():
				break
		await process_frame
		await _shot("17_room_glitch")
		h.set(&"hp_ratio", 0.12)
		await _wait(4)
		_kill(b)
		await _wait(26)
		await _shot("18_boss_death")
		for i in 400:
			await physics_frame
			if not (_game.offer as Dictionary).is_empty():
				break
		await _wait(50)
		await _shot("19_reward")
		_game.player.global_position = _game.offer_spot + Vector2(-30, 30)
		await _wait(30)
		await _shot("19b_reward_near")

	if _want("terminal"):
		await _boot("terminal", ["gold", "booster"])
		_hurt(2)
		await _wait(20)
		await _shot("20_terminal")
		_game.terminal.buy(0)
		_game.terminal.sel = _game.terminal.module_index()
		await _wait(12)
		await _shot("21_terminal_module")
		_game.rooms_cleared = 7
		_game.kills = 38
		_game.bits_found = 96
		_game.play_msec = 412000
		_game.terminal.buy(_game.terminal.deploy_index())
		await _wait(12)
		await _shot("22_end_summary")

	if _want("rewire"):
		# M145.2: the Rewire overlay driven without a mouse (a pad or the arrow keys).
		await _boot("terminal", ["gold", "booster"])
		_game.bits = 999
		_game.terminal.open_rewire()
		_game.terminal.pad_step(Vector2i.RIGHT)   # ROLL lit
		await _wait(12)
		await _shot("24_rewire_pad_roll")
		_game.terminal.pad_step(Vector2i.DOWN)   # a chip in the socket, CONFIRM lit
		await _wait(12)
		await _shot("25_rewire_pad_confirm")
		_game.terminal.pad_step(Vector2i.RIGHT)   # the first LINK BOOST card
		await _wait(12)
		await _shot("26_rewire_pad_link")

	if _want("map"):
		# The minimap with every room seen: walk the whole stage by hand.
		await _boot("")
		for r in _game.stage.rooms:
			if r.index != _game.stage.boss and r.index != _game.stage.elite and r.index != _game.stage.start:
				r.visited = true
		_game.hud.set(&"_map_key", "")
		await _wait(10)
		await _shot("23_minimap_icons")
	quit()
