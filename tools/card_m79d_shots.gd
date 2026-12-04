extends SceneTree
## M79d (owner playtest on M79c): a real window at 1920x1080; each shot also saves the room cropped.
##
##   godot --path . -s tools/card_m79d_shots.gd -- [out_dir] [--seed=N]
##
##   a_drops_left   stage 1, a cleared room: bits in a ring, a heart and a floor gun dropped
##   a_drops_away   ...the player walked into another room (none of them there)
##   a_drops_back   ...back: every bit, the heart and the gun where they lay
##   b_worms_auto   stage 2's DEFRAG in phase 3 (four worms, the head hidden), Auto-fire slotted,
##                  the player on the empty middle: the gun aims at a worm, not the middle
##
## Never opens the save (the run scene does not). A hard timer quits the tool whatever happens.

const HARD_QUIT := 120.0
var _dir := "res://.check/m79d/shots"
var _seed := 7
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m79d_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s.png" % [_dir, name]
	print("[m79d_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])
	var at: Vector2 = _game._ui.position
	var k := int(_game.k)
	var room_at: Vector2i = _game.room_at
	var stage_room: GDScript = load("res://card/stage_room.gd")
	var size := Vector2i(int(stage_room.get(&"cols")) * 16, int(stage_room.get(&"rows")) * 16)
	var crop := Rect2i(Vector2i(at) + room_at * k, size * k).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	image.get_region(crop).save_png("%s/%s_room.png" % [_dir, name])


func _clear() -> void:
	for round_n in 3:
		for e in get_nodes_in_group(&"enemy"):
			for c in e.get_children():
				if c.has_method(&"kill") and c.has_method(&"heal") and not bool(c.get(&"dead")):
					c.call(&"kill", load("res://core/damage_info.gd").call(&"make", 999.0, &"projectile", &"player", (e as Node2D).global_position))
		await _wait(6)


func _boot(stage_n: int) -> void:
	if is_instance_valid(_game):
		_game.queue_free()
		await _wait(3)
	root.get_node("RunState").call(&"clear_pauses")
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = _seed
	script.next_stage_no = stage_n
	script.next_room = ""
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(10)
	root.get_node("RunState").invincible = true
	await _clear()
	_game.tower.time_shift += 5000
	await _wait(8)


func _floor() -> Rect2:
	return (load("res://card/stage_room.gd") as GDScript).call(&"floor_rect")


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	root.size = Vector2i(1920, 1080)
	await _wait(4)

	# --- a: a room's drops stay on its floor ---
	await _boot(1)
	var fr := _floor()
	var home: int = _game.current
	_game.player.global_position = fr.position + Vector2(60, 60)
	var mid := fr.get_center()
	_game.drop_bits(mid + Vector2(80, 0), 6, 70.0)
	_game.drop_heart(mid + Vector2(260, 30))
	_game.floor_guns.place("shotgun", home, mid + Vector2(-200, 40))
	await _wait(30)
	await _shot("a_drops_left")
	var away := -1
	for i in _game.stage.rooms.size():
		if i != home and String(_game.stage.rooms[i].kind) != "boss":
			away = i
			break
	_game.enter_room(away, "")
	await _wait(4)
	await _clear()
	_game.player.global_position = fr.position + Vector2(60, 60)
	await _wait(20)
	await _shot("a_drops_away")
	_game.enter_room(home, "")
	_game.player.global_position = fr.position + Vector2(60, 60)
	await _wait(30)
	print("[m79d_shots] back: %d pickups, %d guns" % [get_nodes_in_group(&"pickup").size(), int(_game.floor_guns.count_in(home))])
	await _shot("a_drops_back")

	# --- b: phase 3, Auto-fire aims at a worm ---
	await _boot(2)
	_game.card.slot_in("auto_fire", 0, 0)
	var mid2 := _floor().get_center()
	_game.player.global_position = mid2 + Vector2(0, 40)
	var d: Node2D = load("res://card/card_foes.gd").call(&"spawn", "boss", mid2 + Vector2(-200, -120), 2)
	await _wait(6)
	(d.get(&"health") as Node).set(&"hp_ratio", 0.59)
	await _wait(4)
	(d.get(&"health") as Node).set(&"hp_ratio", 0.24)
	for i in 400:
		await physics_frame
		if int(d.get(&"phase")) == 3 and (d.get(&"worms") as Array).size() == 4:
			break
	for i in 90:
		_game.player.global_position = d.global_position
		await physics_frame
	var auto: Object = _game.card.module("auto_fire")
	var t: Variant = auto.get(&"target")
	print("[m79d_shots] phase %d, auto-fire target: %s (the head is %s)" % [int(d.get(&"phase")), t, d])
	if t is Node2D:
		# The tool's own mark (not the game's): a white line from the player to Auto-fire's target.
		var line := Line2D.new()
		line.width = 4.0
		line.default_color = Color.WHITE
		line.z_index = 50
		line.add_point(_game.world.to_local(_game.player.global_position))
		line.add_point(_game.world.to_local((t as Node2D).global_position))
		_game.world.add_child(line)
		await _wait(2)
	await _shot("b_worms_auto")
	quit(0)
