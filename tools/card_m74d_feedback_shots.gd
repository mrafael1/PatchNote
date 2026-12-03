extends SceneTree
## M74d (owner playtest): windowed captures of the fixes: the player walked (movement actions)
## to the armory's DEPLOY plate (in reach: lit, its E key), the plate blinking with a chip on
## the floor, the acquiring plate about 1.5 s after the chip seated, and the hover plate of a
## module unit (in a room and in the armory).
##
##   godot --path . -s tools/card_m74d_feedback_shots.gd -- [out_dir] [--seed=N]
##
## No --fixed-fps: the plate's clock is real time. Never opens the save (the run scene does not).
## A hard timer quits the tool whatever happens.

const HARD_QUIT := 120.0
var _dir := "res://.check/m74d_feedback"
var _seed := 7
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m74d_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame
	await process_frame


## Waits `s` real seconds.
func _real(s: float) -> void:
	var until := Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame


func _shot(name: String) -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s.png" % [_dir, name]
	print("[m74d_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])
	return image


func _crop(image: Image, name: String, r: Rect2i) -> void:
	image.get_region(r.intersection(Rect2i(Vector2i.ZERO, image.get_size()))).save_png("%s/%s.png" % [_dir, name])


func _boot(modules: Array, room := "", settle := 60) -> void:
	if is_instance_valid(_game):
		_game.queue_free()
		await _wait(3)
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = _seed
	script.next_room = room
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	script.next_room = ""
	await _wait(10)
	root.get_node("RunState").invincible = true
	for spec: String in modules:
		var part := spec.split(":")
		_game.card.slot_in(part[0], -1, int(part[1]) if part.size() > 1 else 0)
	await _wait(settle)


func _art() -> Vector2:
	return _game.player.global_position / float(_game.WORLD_PX)


## Holds `action` until the player's art coordinate `axis` passes `goal` (negative: under -goal).
func _walk(action: StringName, axis: int, goal: float) -> void:
	Input.action_press(action)
	for i in 600:
		await physics_frame
		var v: float = _art()[axis]
		if (goal >= 0.0 and v >= goal) or (goal < 0.0 and v <= -goal):
			break
	Input.action_release(action)
	await _wait(4)


func _hover(bay: int) -> void:
	var e := InputEventMouseMotion.new()
	e.position = _game._ui.position + _game.tower.bay_chip_at(bay) * float(_game.k)
	Input.warp_mouse(e.position)
	Input.parse_input_event(e)
	await _wait(6)


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	for i in 6:
		await process_frame
	var kt: GDScript = load("res://systems/skins/art/kit_term.gd")

	# 1. The armory: walked to DEPLOY with the movement actions.
	await _boot(["gold:0", "booster:1", "timer:2"], "terminal", 30)
	var t: Node2D = _game.terminal
	var w: int = t.size.x
	await _shot("0_armory_rest")
	await _walk(&"move_up", 1, -(kt.WALL_H + 2.0))
	await _walk(&"move_right", 0, kt.deploy_rect(w).get_center().x)
	print("[m74d_shots] walked to %s, near %d (deploy %d)" % [str(_art()), t.near_item(), t.deploy_index()])
	await _wait(6)
	await _shot("1_deploy_in_reach")
	# 2. A chip on the floor: the first press blinks the plate and the mascot says so.
	_game.drop_chip("swarm", -1, -1, 1)
	await _wait(30)
	t.interact()
	await _wait(3)
	await _shot("2_deploy_ask_a")
	await _real(0.3)
	await _shot("2_deploy_ask_b")
	# 3. Hover in the armory.
	await _hover(2)
	await _shot("3_hover_armory")

	# 4. The acquiring plate ~1.5 s after the chip seated (real time), in a room.
	await _boot(["booster:1", "slow_motion:2"], "", 60)
	var side: String = _game.room().doors.keys()[0]
	var gap: Rect2 = load("res://card/stage_room.gd").door_gap(side)
	var dirs := {"n": Vector2.UP, "e": Vector2.RIGHT, "s": Vector2.DOWN, "w": Vector2.LEFT}
	_game.player.global_position = gap.get_center() + dirs[side] * 20.0
	await _wait(24)
	_game.card.slot_in("time_reload", 2, 1)
	var fx: Node2D = _game.install_fx
	await _real(float(fx.get(&"delay")) + 0.15)
	print("[m74d_shots] time scale at the slot + 0.15 s: %.3f" % Engine.time_scale)
	await _shot("4a_plate_0_15s")
	await _real(1.35)
	var img := await _shot("4b_plate_1_5s")
	_crop(img, "4b_plate_1_5s_left", Rect2i(0, 0, 1100, img.get_height()))
	print("[m74d_shots] time scale at 1.5 s: %.3f" % Engine.time_scale)
	# 5. Hover in the room (the slow motion module, overclocked).
	await _real(1.0)
	await _hover(1)
	img = await _shot("5_hover_room")
	_crop(img, "5_hover_room_left", Rect2i(0, 0, 1100, img.get_height()))
	quit()
