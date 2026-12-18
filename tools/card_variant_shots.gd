extends SceneTree
## M159: windowed captures of the stages that stand in a slot (mockup v60), for the builder to
## look at. Each variant: its start room (the minimap's name tag), a fight room as generated, the
## same room cleared, its hazard mid-action. M159a SANDBOX: GREYBOX's marked spot, a box mid-fall,
## landed boxes; one with reduce_flashing on.
##
##   godot --path . -s tools/card_variant_shots.gd -- [out_dir] [--only=sandbox|cloud|psu|bin]
##
## Real window at 1602 x 900. Never opens the save (the run scene does not). The player is
## invincible. A hard timer quits the tool whatever happens.

const HARD_QUIT := 420.0
const SLOTS := {"psu": 1, "bin": 2, "sandbox": 4, "cloud": 5}
var _dir := "res://.check/m159"
var _only := ""
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[card_variant_shots] hard quit")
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
	print("[card_variant_shots] %s (%d)" % [path, image.save_png(path)])


func _clear() -> void:
	for group: StringName in [&"enemy", &"enemy_projectile"]:
		for e in get_nodes_in_group(group):
			e.queue_free()
	await _wait(4)


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.trim_prefix("--only=")
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(Vector2i(1602, 900))
	for i in 6:
		await process_frame
	var built: Array = (load("res://card/stage_variants.gd") as GDScript).get(&"BUILT")
	for v: String in ["sandbox", "cloud", "psu", "bin"]:
		if (_only == "" or _only == v) and v in built:
			await _variant(v)
	print("[card_variant_shots] done")
	quit(0)


func _boot(v: String) -> void:
	if is_instance_valid(_game):
		_game.queue_free()
		await _wait(4)
	var card_game: GDScript = load("res://card/card_game.gd")
	card_game.next_seed = 7
	card_game.next_stage_no = SLOTS[v]
	card_game.next_variant = v
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(40)
	root.get_node("RunState").invincible = true


## A fight room with blocks or props, not a map-event room (-1: none).
func _fight_room() -> int:
	var stage: Object = _game.stage
	var events: Array = stage.event_rooms()
	for r in stage.rooms:
		if r.kind == "normal" and not (r.index in events) and (r.blocks.size() + r.props.size()) > 1:
			return r.index
	for r in stage.rooms:
		if r.kind == "normal":
			return r.index
	return -1


func _variant(v: String) -> void:
	await _boot(v)
	await _shot("%s_00_start_room" % v)
	var pick := _fight_room()
	_game.enter_room(pick, String(_game.stage.rooms[pick].doors.keys()[0]))
	await _wait(50)
	await _shot("%s_01_fight_room" % v)
	match v:
		"sandbox":
			await _sandbox()
		"cloud":
			await _cloud()
		"psu":
			await _psu()
		"bin":
			await _bin()
	await _clear()
	await _wait(40)
	await _shot("%s_09_fight_room_cleared" % v)


func _settings() -> Dictionary:
	return (load("res://core/save_game.gd") as GDScript).call(&"state").settings


func _sandbox() -> void:
	var gb: Node = _game.get(&"greybox")
	# Two boxes already down, a third marked, then mid-fall.
	var spots: Array = gb.call(&"spots")
	gb.call(&"land", spots[0])
	spots = gb.call(&"spots")
	gb.call(&"land", spots[spots.size() - 1])
	gb.set(&"left", 0.0)
	gb.set(&"spot", Rect2i())
	await _wait(2)
	gb.set(&"left", 0.6)
	await _wait(2)
	await _shot("sandbox_02_marked")
	gb.set(&"left", 0.1)
	await _wait(1)
	await _shot("sandbox_03_falling")
	await _wait(12)
	await _shot("sandbox_04_landed")
	_settings()["reduce_flashing"] = true
	gb.set(&"left", 0.0)
	gb.set(&"spot", Rect2i())
	await _wait(2)
	gb.set(&"left", 0.2)
	await _wait(2)
	await _shot("sandbox_05_marked_reduce_flashing")
	_settings()["reduce_flashing"] = false


func _cloud() -> void:
	await _clear()
	var d: Node = _game.get(&"drift")
	var foes: GDScript = load("res://card/card_foes.gd")
	var fr: Rect2 = (load("res://card/stage_room.gd") as GDScript).call(&"floor_rect")
	# The player in the first bank; a PORT SCANNER on the north row looking down at it.
	d.set(&"_from", root.get_node("RunState").game_time)
	var c: Vector2 = d.call(&"centre", 0)
	_game.player.global_position = c
	foes.spawn("scanner", Vector2(c.x - 140.0, fr.position.y + 30.0), 5)
	foes.spawn("ping", fr.position + fr.size * Vector2(0.8, 0.7), 5)
	await _wait(70)
	_game.player.global_position = d.call(&"centre", 0)
	await _wait(2)
	await _shot("cloud_02_player_in_a_bank")
	_game.player.global_position = fr.position + fr.size * Vector2(0.15, 0.85)
	await _wait(40)
	await _shot("cloud_03_banks_drifting")


func _psu() -> void:
	var arcs: Node = _game.get(&"arcs")
	var place: GDScript = load("res://card/psu/psu_arcs.gd")
	# A room with two pairs (else one), entered with its fight on.
	var best := -1
	for r in _game.stage.rooms:
		var n: int = (place.call(&"place", r) as Array).size()
		if r.kind == "normal" and n >= 2 and (best < 0 or n > (place.call(&"place", _game.stage.rooms[best]) as Array).size()):
			best = r.index
	_game.enter_room(best, String(_game.stage.rooms[best].doors.keys()[0]))
	await _wait(30)
	var st: Array = arcs.get(&"state")
	var lf: Array = arcs.get(&"left")
	# Pair 0 charging, pair 1 (if any) calm.
	st[0] = 1
	lf[0] = 0.9
	await _wait(2)
	await _shot("psu_02_charging")
	lf[0] = 0.0
	await _wait(2)
	await _shot("psu_03_arc")
	await _wait(30)
	var caps: Array = arcs.get(&"caps")
	arcs.call(&"burst_cap", caps.size() - 1)
	await _wait(10)
	await _shot("psu_04_burst")
	_settings()["reduce_flashing"] = true
	st[0] = 1
	lf[0] = 0.0
	await _wait(2)
	await _shot("psu_05_arc_reduce_flashing")
	_settings()["reduce_flashing"] = false


func _bin() -> void:
	var rs: Node = _game.get(&"restore")
	var fr: Rect2 = (load("res://card/stage_room.gd") as GDScript).call(&"floor_rect")
	# Three kills: two files waiting (one nearly restored), one being shredded under the player.
	var foes: Array = []
	for e in root.get_tree().get_nodes_in_group(&"enemy"):
		if e.has_meta(&"bin_id"):
			foes.append(e)
	var spots: Array[Vector2] = [fr.position + fr.size * Vector2(0.3, 0.4), fr.position + fr.size * Vector2(0.55, 0.3), fr.position + fr.size * Vector2(0.7, 0.65)]
	_game.player.global_position = fr.position + fr.size * Vector2(0.15, 0.8)
	for i in mini(3, foes.size()):
		var e: Node2D = foes[i]
		e.global_position = spots[i]
		await _wait(1)
		var hp: Node = (load("res://core/component.gd") as GDScript).call(&"find", e, load("res://components/health.gd"))
		hp.call(&"take", (load("res://core/damage_info.gd") as GDScript).call(&"make", 999.0, &"projectile", &"player", spots[i]))
		await _wait(2)
	var files: Array = rs.get(&"files")
	if files.size() > 0:
		files[0]["left"] = 0.4
	await _wait(10)
	await _shot("bin_02_files")
	if files.size() > 0:
		await _wait(30)
		await _shot("bin_03_restored")
	if files.size() > 0:
		_game.player.global_position = files[files.size() - 1]["at"]
		await _wait(4)
		await _shot("bin_04_shredded")
