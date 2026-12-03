extends SceneTree
## M77: the weapons milestone's looks, for the builder to look at. A real window (no
## --fixed-fps) at 1920x1080: the tower's weapon cards by rarity (common + rare, epic +
## legendary with its prism), each new gun held and firing (its shots, the railgun's charge bar
## and beam, the Firewall's burning floor), the FUSE prompt between two cards with the Fusion
## and Evolve widgets, the fused gun after G, an evolved gun's card, an epic lying on the floor,
## the armory's weapon wall by rarity, and an evolved module's EVOLVED tab.
##
##   godot --path . -s tools/card_m77_shots.gd -- [out_dir] [--seed=N]
##
## Never opens the save (the run scene does not). A hard timer quits the tool whatever happens.

const HARD_QUIT := 240.0
var _dir := "res://.check/m77"
var _seed := 7
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m77_shots] hard quit")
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
	print("[m77_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])
	return image


func _crop(image: Image, name: String, r: Rect2i, zoom := 1) -> void:
	var part := image.get_region(r.intersection(Rect2i(Vector2i.ZERO, image.get_size())))
	if zoom > 1:
		part.resize(part.get_width() * zoom, part.get_height() * zoom, Image.INTERPOLATE_NEAREST)
	part.save_png("%s/%s.png" % [_dir, name])


## The tower's top (the two weapon cards and the first two bays) on the screen.
func _tower_rect(h := 150) -> Rect2i:
	var at: Vector2 = _game._ui.position
	return Rect2i(Vector2i(at), Vector2i(102 * int(_game.k), h * int(_game.k)))


## The player and what is round it on the screen.
func _player_rect(r := 70) -> Rect2i:
	var p: Vector2 = _game.player.get_global_transform_with_canvas().origin
	return Rect2i(Vector2i(p) - Vector2i(r * 3, r * 3), Vector2i(r * 6, r * 6))


func _boot(modules: Array, settle := 40) -> void:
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
	for spec: String in modules:
		var part := spec.split(":")
		_game.card.slot_in(part[0], -1, int(part[1]) if part.size() > 1 else 0)
	await _wait(settle)


func _hand(ids: Array, ranks: Array = []) -> void:
	var lo: Object = _game.loadout()
	lo.call(&"clear")
	for i in ids.size():
		var r := int(ranks[i]) if i < ranks.size() else 1
		if i == 0:
			lo.call(&"replace_slot", 0, StringName(ids[i]), r)
		else:
			lo.call(&"set_weapon", StringName(ids[i]), r)
	lo.set(&"active", 0)
	_game.lend_magazines()


func _aim(dir: Vector2) -> void:
	var p: Vector2 = _game.player.get_global_transform_with_canvas().origin
	Input.warp_mouse(p + dir * 300.0)


func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	await _real(0.05)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	await _real(0.1)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for a: String in args:
		if a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	await _wait(6)

	# 1. Rarity on the tower: common + rare, then epic + legendary (the prism).
	await _boot(["level_up:1"])
	_hand(["pistol", "laser"], [2, 1])
	await _real(0.4)
	var img := await _shot("m77_tower_common_rare")
	_crop(img, "m77_tower_common_rare_zoom", _tower_rect(62), 2)
	_hand(["firewall", "tesla_gun"], [1, 3])
	await _real(0.6)
	img = await _shot("m77_tower_epic_legendary")
	_crop(img, "m77_tower_epic_legendary_zoom", _tower_rect(62), 2)

	# 2. The epics firing.
	for spec: Array in [["packet_smg", Vector2.RIGHT, 0.5], ["firewall", Vector2(1, 0.3).normalized(), 0.7]]:
		_hand([spec[0]])
		_aim(spec[1])
		await _real(0.2)
		Input.action_press(&"shoot")
		await _real(float(spec[2]))
		img = await _shot("m77_fire_%s" % spec[0])
		Input.action_release(&"shoot")
		_crop(img, "m77_fire_%s_zoom" % spec[0], _player_rect(90), 1)
	await _real(0.3)
	img = await _shot("m77_firewall_floor")
	_hand(["overflow_rail"])
	_aim(Vector2.LEFT)
	await _real(0.2)
	Input.action_press(&"shoot")
	await _real(0.5)
	img = await _shot("m77_rail_charging")
	_crop(img, "m77_rail_charging_zoom", _player_rect(40), 2)
	await _real(0.5)
	Input.action_release(&"shoot")
	await _wait(3)
	var rw: Object = _game.loadout().call(&"current")
	print("[m77_shots] rail after release: charge %.2f rounds %d beams %d" % [float(rw.get(&"card_charge")), int(rw.get(&"mag_left")), _game.gun_fx.beams.size()])
	img = await _shot("m77_rail_beam")

	# 3. Fusion: the prompt with the recipe hint, then G.
	await _boot(["level_up:1", "fusion:1", "evolve:1"])
	_hand(["pistol", "laser"], [3, 4])
	await _real(0.6)
	img = await _shot("m77_fuse_prompt")
	_crop(img, "m77_fuse_prompt_zoom", _tower_rect(), 2)
	await _key(KEY_G)
	await _real(0.12)
	img = await _shot("m77_fusing")
	_crop(img, "m77_fusing_zoom", _tower_rect(62), 2)
	await _real(0.8)
	img = await _shot("m77_fused")
	_crop(img, "m77_fused_zoom", _tower_rect(62), 2)
	_aim(Vector2.RIGHT)
	Input.action_press(&"shoot")
	await _real(0.4)
	img = await _shot("m77_fire_bit_gun")
	Input.action_release(&"shoot")
	_crop(img, "m77_fire_bit_gun_zoom", _player_rect(90), 1)

	# 4. Evolve: a shotgun at the cap evolves (the beat, the card, the held gun).
	await _boot(["level_up:0", "evolve:2", "auto_fire:2"])
	_hand(["shotgun", "revolver"], [2, 1])
	await _real(0.3)
	_game.loadout().call(&"upgrade", &"shotgun")
	await _real(0.25)
	img = await _shot("m77_evolve_beat")
	_crop(img, "m77_evolve_beat_zoom", _player_rect(40), 2)
	await _real(0.8)
	img = await _shot("m77_evolved")
	_crop(img, "m77_evolved_tower_zoom", _tower_rect(), 2)

	# 5. An epic on the floor (the boss's), the armory's wall by rarity.
	await _boot([])
	_game.drop_epic(_game.player.global_position + Vector2(160, -60), Vector2.ZERO)
	await _real(1.2)
	img = await _shot("m77_floor_epic")
	_crop(img, "m77_floor_epic_zoom", _player_rect(80), 2)
	_game.dev_room("terminal")
	await _real(1.0)
	img = await _shot("m77_armory")
	print("[m77_shots] done")
	quit()
