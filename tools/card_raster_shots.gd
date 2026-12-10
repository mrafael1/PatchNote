extends SceneTree
## M110a: windowed captures of stage 4, THE RASTER, for the builder to look at: the biome (the
## start room and a fight room), each of its five enemies mid-attack, and a V-SYNC TEAR room
## mid-tell and mid-slide.
##
##   godot --path . -s tools/card_raster_shots.gd -- [out_dir]
##
## Real window at 1602 x 900. Never opens the save (the run scene does not). The player is
## invincible. A hard timer quits the tool whatever happens.

const HARD_QUIT := 150.0
var _dir := "res://.check/m110a"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[card_raster_shots] hard quit")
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
	print("[card_raster_shots] %s (%d)" % [path, image.save_png(path)])


func _clear() -> void:
	for group: StringName in [&"enemy", &"enemy_projectile"]:
		for e in get_nodes_in_group(group):
			e.queue_free()
	await _wait(4)


## Waits until `node`'s `prop` is `value` (at most `frames`).
func _until(node: Object, prop: StringName, value: int, frames := 600) -> void:
	for i in frames:
		if not is_instance_valid(node) or int(node.get(prop)) == value:
			return
		await physics_frame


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
	card_game.next_stage_no = 4
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(40)
	root.get_node("RunState").invincible = true
	var foes: GDScript = load("res://card/card_foes.gd")
	var room_script: GDScript = load("res://card/stage_room.gd")
	var mid: Vector2 = room_script.floor_rect().get_center()
	await _shot("00_start_room")

	# A fight room with blocks or props, as it is generated (its enemies as they spawn).
	var stage: Object = _game.stage
	var events: Array = stage.event_rooms()
	var pick := -1
	for r in stage.rooms:
		if r.kind == "normal" and not (r.index in events) and (r.blocks.size() + r.props.size()) > 1 and pick < 0:
			pick = r.index
	if pick >= 0:
		_game.enter_room(pick, String(stage.rooms[pick].doors.keys()[0]))
		await _wait(50)
		await _shot("01_fight_room")
		await _clear()
		await _wait(40)
		await _shot("02_fight_room_cleared")
	_game.enter_room(stage.start, "")
	await _wait(20)
	await _clear()
	var at: Vector2 = mid + Vector2(0, 120)
	_game.player.global_position = at

	# OVERHEAT: its trail of burning tiles.
	var heat: Node = foes.spawn("overheat", mid + Vector2(-420, -160), 4)
	for i in 400:
		await physics_frame
		if (heat.get(&"tiles") as Array).size() >= 4:
			break
	await _shot("10_overheat_tiles")
	await _clear()

	# Z-FIGHTER: the two spots, then its lunge's LANE, then the lunge.
	var z: Node = foes.spawn("zfighter", mid + Vector2(-380, -120), 4)
	await _wait(30)
	await _shot("11_zfighter_two_spots")
	await _until(z, &"hunt", 1)
	await _wait(12)
	await _shot("12_zfighter_lane")
	await _until(z, &"hunt", 2)
	await _wait(3)
	await _shot("13_zfighter_lunge")
	await _clear()

	# TEAR: the row LANE, then the fragments along the strip.
	_game.player.global_position = at
	var tear: Node = foes.spawn("tear", mid + Vector2(260, -110), 4)
	await _wait(10)
	tear.set(&"_left", 0.0)
	await _until(tear, &"cut", 1)
	await _wait(18)
	await _shot("14_tear_lane")
	await _until(tear, &"cut", 2)
	await _wait(26)
	await _shot("15_tear_fragments")
	await _clear()

	# DEAD PIXELS: a cluster, a volley in the air (the + then the x).
	_game.player.global_position = at
	var px: Node = foes.spawn("deadpx", mid + Vector2(-200, -90), 4)
	for i in 300:
		await physics_frame
		if get_nodes_in_group(&"enemy_projectile").size() >= 4:
			break
	await _wait(20)
	await _shot("16_deadpx_plus")
	await _wait(60)
	await _shot("17_deadpx_x")
	await _clear()

	# SHADER: its brush up (the paint line), then the bubble on a beetle.
	_game.player.global_position = at + Vector2(0, 160)
	var shader: Node = foes.spawn("shader", mid + Vector2(-260, -120), 4)
	var trojan: Node = foes.spawn("trojan", mid + Vector2(120, -140), 4)
	await _wait(6)
	shader.set(&"_left", 0.0)
	await _until(shader, &"paint_state", 1)
	await _wait(12)
	await _shot("18_shader_paint")
	for i in 200:
		await physics_frame
		if int(shader.get(&"paints")) > 0:
			break
	await _wait(10)
	await _shot("19_shader_bubble")
	await _clear()

	# V-SYNC TEAR: the door plate into the room, the room mid-tell, then mid-slide.
	var ev: Object = stage.rooms[events[0]]
	var before: Object = null
	var out_side := ""
	for r in stage.rooms:
		for d: String in r.doors:
			if int(r.doors[d]) == ev.index and r.kind != "boss":
				before = r
				out_side = d
	if before != null:
		before.cleared = true
		_game.enter_room(before.index, "")
		_game.room_view.signs = stage
		await _wait(30)
		await _shot("20_tear_door_plate_and_minimap")
	_game.enter_room(ev.index, String(ev.doors.keys()[0]))
	await _wait(10)
	var event: Object = _game.stage_event
	if event != null:
		await _until(event, &"state", 1)
		await _wait(36)
		await _shot("21_vsync_tell")
		await _until(event, &"state", 2)
		await _wait(8)
		await _shot("22_vsync_slide")
		await _until(event, &"state", 0)
		await _until(event, &"state", 1, 900)
		await _wait(40)
		await _shot("23_vsync_tell_bottom")
	print("[card_raster_shots] done")
	quit(0)
