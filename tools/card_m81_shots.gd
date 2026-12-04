extends SceneTree
## M81 (v15 stages_design.md 2 and 4, owner 2026-12-04): stage 3, THE KERNEL. A real window at
## 1920x1080; each shot also saves the room cropped (and the tower or the minimap when they matter).
##
##   godot --path . -s tools/card_m81_shots.gd -- [out_dir] [--seed=N]
##
## M81a:
##   a_kernel_room   stage 3's start room: monolith walls, the kernel floor, the 5 x 4 minimap
##   b_fight_*       a fight with each enemy: a rootkit's cracked cross, a stack 3 high, the jammer's
##                   beam on a bay, the well pulling, a hacked mimic (its tag over it)
##   c_rootkit       a rootkit erupting
##   c_stack         a stack leaning, its LANE
##   d_offline       the jammer's hold: the bay offline on the tower
##   e_gravity_bar   a GRAVITY BUG room: the red WALL BAR on the north wall
##   e_gravity_pull  ...the pull (bits and shots drifting)
##   e_plate         the door plate into a gravity room (Anticipation), the minimap mark
##   f_deep          a deep room: more corruption
##   g_mimic_chip    the dormant hacked mimic chip beside a real loose chip
## M81b: h_keylogger*, i_root_* (the entrance and phase 1).
## M81c (`--only=j` runs this part alone):
##   j_scan          phase 2's SCAN: the red scanline on the tower
##   j_copies        the red-pinned copies on its chest (bay order: LOOT, CONTROL, TIME, MAP)
##   j_phish         LOOT's PHISH told (fake bits round you)
##   j_copy_pop      a copy in use: its icon over its head, red static on the matching bay
##   j_stream        CONTROL's STREAM (one sweeping line)
##   j_field         TIME's two clock bubbles
##   j_rewire        MAP's walls stepped in
##   j_blink         MOVE's red X; j_call RISK's crowned champion; j_rank FORGE's pips + CHAOS's bars
##   j_broken        a copy broken: the mint spark on its bay, Blob
##   j_crack         phase 3: the casing cracking off
##   j_core_gravity  the core across from the pull
##   j_corrupt       CORRUPT: a bay's magenta noise and the pixel in the arena
##   j_eject_1/2     the end: 0000, the eye shut, the card ejecting
##   j_end           the v1.0 end screen
##
## Never opens the save (the run scene does not). A hard timer quits the tool whatever happens.

const HARD_QUIT := 420.0
var _dir := "res://.check/m81/shots"
var _seed := 7
var _only := ""
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m81_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _phys(frames: int) -> void:
	for i in frames:
		await physics_frame


func _shot(name: String, tower := false, minimap := false) -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s.png" % [_dir, name]
	print("[m81_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])
	var at: Vector2 = _game._ui.position
	var k := int(_game.k)
	var room_at: Vector2i = _game.room_at
	var stage_room: GDScript = load("res://card/stage_room.gd")
	var size := Vector2i(int(stage_room.get(&"cols")) * 16, int(stage_room.get(&"rows")) * 16)
	var crop := Rect2i(Vector2i(at) + room_at * k, size * k).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	image.get_region(crop).save_png("%s/%s_room.png" % [_dir, name])
	if tower:
		var part := image.get_region(Rect2i(Vector2i(at), Vector2i(112 * k, 300 * k)).intersection(Rect2i(Vector2i.ZERO, image.get_size())))
		part.resize(part.get_width() * 2, part.get_height() * 2, Image.INTERPOLATE_NEAREST)
		part.save_png("%s/%s_tower.png" % [_dir, name])
	if minimap:
		var o: Vector2i = _game.hud.call(&"map_origin")
		var kp: GDScript = load("res://systems/skins/art/kit_props.gd")
		var g: Vector2i = _game.stage.grid
		var ms: Vector2i = kp.call(&"minimap_size", g.x, g.y)
		var mr := Rect2i(Vector2i(at) + (room_at + o) * k - Vector2i(8, 8) * k, (ms + Vector2i(16, 16)) * k).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
		var part2 := image.get_region(mr)
		part2.resize(part2.get_width() * 2, part2.get_height() * 2, Image.INTERPOLATE_NEAREST)
		part2.save_png("%s/%s_map.png" % [_dir, name])
	return image


func _clear() -> void:
	for round_n in 3:
		for e in get_nodes_in_group(&"enemy"):
			_kill(e)
		await _wait(6)


func _kill(e: Node) -> void:
	for c in e.get_children():
		if c.has_method(&"kill") and c.has_method(&"heal") and not bool(c.get(&"dead")):
			c.call(&"kill", load("res://core/damage_info.gd").call(&"make", 999.0, &"projectile", &"player", (e as Node2D).global_position))


func _boot(modules: Array = [], room := "") -> void:
	if is_instance_valid(_game):
		_game.queue_free()
		await _wait(3)
	root.get_node("RunState").call(&"clear_pauses")
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = _seed
	script.next_stage_no = 3
	script.next_room = room
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(10)
	root.get_node("RunState").invincible = true
	if room == "":
		await _clear()
	for i in modules.size():
		var part := String(modules[i]).split(":")
		_game.card.slot_in(part[0], i, int(part[1]) if part.size() > 1 else 0)
	_game.tower.time_shift += 5000
	await _wait(8)


func _floor_mid() -> Vector2:
	var sr: GDScript = load("res://card/stage_room.gd")
	return (sr.call(&"floor_rect") as Rect2).get_center()


func _spawn(id: String, at: Vector2, params := {}) -> Node:
	var foes: GDScript = load("res://card/kernel/kernel_foes.gd")
	return foes.call(&"spawn", id, at, params)


func _tune(key: String, value: Variant) -> void:
	root.get_node("Tuning").set(key, value)


## The fight: one of each, placed so their tells show at once.
func _fight() -> Dictionary:
	var mid := _floor_mid()
	var p: Node2D = _game.player
	p.global_position = mid + Vector2(-40, 60)
	var out := {}
	out["rootkit"] = _spawn("rootkit", mid + Vector2(-300, -120))
	out["stack"] = _spawn("stack", mid + Vector2(260, 150))
	out["jammer"] = _spawn("jammer", mid + Vector2(330, -170))
	out["gwell"] = _spawn("gwell", mid + Vector2(-330, 170))
	out["kmimic"] = _spawn("kmimic", mid + Vector2(120, -200), {&"copy_tag": "LOOT"})
	await _phys(2)
	out["stack"].set(&"pushes", 5)
	out["jammer"].set(&"_left", 0.0)
	out["gwell"].set(&"_left", 0.0)
	out["rootkit"].set(&"_left", 0.05)
	return out


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
		elif a.begins_with("--only="):
			_only = a.trim_prefix("--only=")
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	await _wait(6)
	if _only == "j":
		await _root_late()
		quit(0)
		return

	# a. Stage 3's start room and its map.
	await _boot(["anticipation", "lucky_7", "booster", "slow_motion"])
	await _wait(20)
	print("[m81_shots] stage ", _game.stage_no, " rooms ", _game.stage.rooms.size(), " grid ", _game.stage.grid,
		" gravity ", _game.stage.gravity_rooms())
	await _shot("a_kernel_room", false, true)

	# b. The fight, at three moments.
	var f := await _fight()
	await _phys(30)
	await _shot("b_fight_1", true)
	await _phys(40)
	await _shot("b_fight_2", true)
	await _phys(60)
	await _shot("b_fight_3", true)

	# c. A rootkit erupting; a stack leaning.
	await _clear()
	var mid := _floor_mid()
	_game.player.global_position = mid + Vector2(80, 40)
	var rk := _spawn("rootkit", mid)
	for i in 400:
		await _phys(1)
		if is_instance_valid(rk) and int(rk.get(&"dig")) == 1 and float(rk.get_node(^"Visual").get(&"telegraph")) > 0.7:
			break
	await _shot("c_rootkit_tell")
	for i in 60:
		await _phys(1)
		if is_instance_valid(rk) and int(rk.get(&"eruptions")) > 0:
			break
	await _phys(2)
	await _shot("c_rootkit")
	await _clear()
	var st := _spawn("stack", mid + Vector2(-120, 0))
	_game.player.global_position = mid + Vector2(220, 0)
	await _phys(2)
	st.set(&"pushes", Tuning_get("kernel_stack_pushes") - 1)
	var hp: Node = st.get_node(^"Health")
	hp.call(&"take", load("res://core/damage_info.gd").call(&"make", 0.01, &"projectile", &"player", (st as Node2D).global_position))
	await _phys(20)
	await _shot("c_stack")

	# d. The jammer's hold: a bay offline.
	await _clear()
	var jam := _spawn("jammer", mid + Vector2(200, -60))
	_game.player.global_position = mid + Vector2(-60, 60)
	jam.set(&"_left", 0.0)
	for i in 200:
		await _phys(1)
		if int(jam.get(&"jam")) == 1 and float(jam.get_node(^"Visual").get(&"telegraph")) > 0.6:
			break
	await _shot("d_jam_charge", true)
	for i in 200:
		await _phys(1)
		if int(jam.get(&"jam")) == 2:
			break
	await _phys(6)
	await _shot("d_offline", true)

	# e. A GRAVITY BUG room.
	_tune("kernel_grav_lead", 0.4)
	await _boot(["anticipation", "lucky_7"])
	var g: Array = _game.stage.gravity_rooms()
	var gr: Object = _game.stage.rooms[g[0]]
	_game.call(&"enter_room", gr.get(&"index"), String((gr.get(&"doors") as Dictionary).keys()[0]))
	await _wait(10)
	var bug: Node = _game.gravity_bug
	for i in 300:
		await _phys(1)
		if bug != null and int(bug.get(&"state")) == 1 and float(bug.call(&"bar_u")) > 0.6:
			break
	await _shot("e_gravity_bar", false, true)
	for i in 8:
		_game.call(&"_drop", &"gem", _floor_mid() + Vector2(-200 + i * 50, 120))
	for i in 200:
		await _phys(1)
		if bug != null and bool(bug.call(&"pulling")):
			break
	await _phys(50)
	await _shot("e_gravity_pull")

	# e2. The plate into a gravity room, and its mark on the map.
	await _boot(["anticipation"])
	var into := -1
	var side := ""
	for r: Object in _game.stage.rooms:
		for s: String in r.get(&"doors"):
			if int(r.get(&"doors")[s]) == int(g[0]) and String(r.get(&"kind")) != "boss":
				into = int(r.get(&"index"))
				side = s
	if into >= 0:
		_game.call(&"enter_room", into, "")
		await _wait(4)
		await _clear()
		await _wait(30)
	await _shot("e_plate", false, true)

	# f. A deep room: the kernel more corrupt.
	var deepest: Object = null
	for r: Object in _game.stage.rooms:
		if String(r.get(&"kind")) == "normal" and (deepest == null or int(r.get(&"depth")) > int(deepest.get(&"depth"))):
			deepest = r
	_game.call(&"enter_room", deepest.get(&"index"), "")
	await _wait(4)
	await _clear()
	await _wait(30)
	await _shot("f_deep")

	# g. The dormant hacked mimic chip beside a real loose chip.
	await _boot(["grapple", "lucky_7", "booster"])
	var room: Object = _game.call(&"room")
	room.set(&"loose", {"mimic": false, "pick": 2, "col": 6, "row": 8})
	_game.call(&"_loose_chip", room)
	room.set(&"loose", {"mimic": true, "pick": 0, "col": 14, "row": 8})
	_game.call(&"_loose_chip", room)
	_game.player.global_position = _floor_mid() + Vector2(0, 200)
	await _wait(20)
	await _shot("g_mimic_chip")

	# h. M81b: the KEYLOGGER in the elite room: the footprints, the replay's LANE, the shards.
	await _boot(["anticipation"], "elite")
	var kl: Node = null
	for e in get_nodes_in_group(&"enemy"):
		if e.get(&"heap_kind") == "keylogger":
			kl = e
		elif e.get(&"heap_kind") != null or e.get(&"card_look") == null:
			_kill(e)
	print("[m81_shots] keylogger ", kl != null)
	if kl != null:
		kl.set(&"_next", 99.0)
		var m := _floor_mid()
		for i in 150:
			var a := TAU * i / 150.0
			_game.player.global_position = m + Vector2(-260 + i * 3.4, sin(a * 2.0) * 120.0 + 60.0)
			await _phys(1)
		await _shot("h_keylogger")
		kl.set(&"_next", 0.0)
		await _phys(20)
		await _shot("h_keylogger_lane")
		for i in 80:
			await _phys(1)
			if int(kl.get(&"key")) == 2 and float(kl.get(&"head")) > 200.0:
				break
		await _shot("h_keylogger_shards")

	# i. ROOT: the entrance (label rolling), phase 1's echoes, the ring, the slam, the rip.
	await _boot(["anticipation", "lucky_7", "booster"], "boss")
	_game.kills = 212
	_game.tally = {"beetle": 60, "rootkit": 30, "leak0": 12}
	for e in get_nodes_in_group(&"enemy"):
		e.queue_free()
	await _wait(3)
	_game.boss = null
	load("res://card/card_foes.gd").call(&"spawn", "boss", _floor_mid() + Vector2(0, -120), 3)
	_game.player.global_position = _floor_mid() + Vector2(0, 220)
	await _phys(30)
	await _shot("i_root_entrance")
	var rb: Node = _game.boss
	if rb != null:
		for i in 900:
			await _phys(1)
			if int(rb.get(&"act")) == 2 and float(rb.get_node(^"Visual").get(&"telegraph")) > 0.6:
				break
		await _shot("i_root_echo_spots")
		await _phys(50)
		await _shot("i_root_echoes")
		for i in 900:
			await _phys(1)
			if int(rb.get(&"act")) == 1 and (rb.get(&"attacks_done") as Array).size() >= 2:
				break
		await _phys(4)
		await _shot("i_root_ring")
		for i in 900:
			await _phys(1)
			if int(rb.get(&"act")) == 4 and float(rb.get_node(^"Visual").get(&"telegraph")) > 0.6:
				break
		await _shot("i_root_slam")
		rb.set(&"plates", 0)
		rb.get_node(^"Health").set(&"hp_ratio", 0.84)
		for i in 120:
			await _phys(1)
			if bool(rb.get(&"seam_burn")):
				break
		await _phys(10)
		await _shot("i_root_rip", false, true)

	await _root_late()
	quit(0)


func _id_of(tag: String) -> String:
	var cm: GDScript = load("res://card/card_modules.gd")
	for id: String in cm.call(&"ids"):
		if String(cm.call(&"tag_of", id)) == tag:
			return id
	return ""


func _act(rb: Node) -> int:
	return int(rb.get(&"act")) if is_instance_valid(rb) else -1


func _until(cond: Callable, frames := 900) -> void:
	for i in frames:
		if cond.call():
			return
		await _phys(1)


## j. M81c: ROOT's phase 2, phase 3 and the end.
func _root_late() -> void:
	await _boot([_id_of("LOOT"), _id_of("CONTROL"), _id_of("TIME"), _id_of("MAP")], "boss")
	var rb: Node = _game.boss
	var mid := _floor_mid()
	_game.player.global_position = mid + Vector2(-120, 200)
	await _until(func() -> bool: return _act(rb) != 0)
	rb.set(&"plates", 0)
	var hp: Node = rb.get_node(^"Health")
	hp.set(&"hp_ratio", 0.6)
	await _phys(int(1.2 * 60 * 0.55))
	await _shot("j_scan", true)
	await _until(func() -> bool: return _act(rb) != 7)
	await _phys(10)
	await _shot("j_copies")
	rb.set(&"_left", 0.0)
	await _until(func() -> bool: return _act(rb) == 8 and float(rb.get_node(^"Visual").get(&"telegraph")) > 0.6)
	await _shot("j_phish")
	await _until(func() -> bool: return float(rb.get(&"copy_pop")) > 0.3)
	await _shot("j_copy_pop", true)
	await _until(func() -> bool: return _act(rb) == 9)
	await _phys(50)
	await _shot("j_stream")
	await _until(func() -> bool: return float(rb.get(&"field_left")) > 0.0)
	_game.player.global_position = (rb.get(&"field_spots") as Array)[0]
	await _phys(20)
	await _shot("j_field")
	await _until(func() -> bool: return int(rb.get(&"wall_state")) == 2)
	await _phys(10)
	await _shot("j_rewire")
	# MOVE, RISK, FORGE and CHAOS told directly (the card holds four).
	rb.set(&"wall_state", 0)
	rb.call(&"_begin_copy", {"bay": 0, "id": _id_of("MOVE"), "tag": "MOVE", "attack": &"blink", "chip": null, "broken": false}, _game.player)
	await _phys(20)
	await _shot("j_blink")
	await _until(func() -> bool: return _act(rb) == 1)
	rb.call(&"_begin_copy", {"bay": 1, "id": _id_of("RISK"), "tag": "RISK", "attack": &"call", "chip": null, "broken": false}, _game.player)
	await _until(func() -> bool: return _act(rb) == 1)
	rb.set(&"_left", 99.0)
	await _phys(40)
	await _shot("j_call")
	rb.set(&"rank_pips", 2)
	rb.set(&"rush_left", 6.0)
	rb.set(&"copy_now", {"bay": 2, "id": _id_of("FORGE"), "tag": "FORGE", "attack": &"rank_up", "chip": null, "broken": false})
	rb.set(&"copy_pop", 3.0)
	await _phys(6)
	await _shot("j_rank")
	var cps: Array = rb.get(&"copies")
	_kill(cps[0]["chip"])
	await _phys(8)
	await _shot("j_broken", true)
	# Phase 3.
	_tune("kernel_grav_lead", 0.3)
	_tune("kernel_grav_bar", 0.6)
	hp.set(&"hp_ratio", 0.3)
	await _phys(20)
	await _shot("j_crack")
	await _until(func() -> bool: return bool(rb.get(&"core")))
	var bug: Node = _game.gravity_bug
	await _until(func() -> bool: return bug != null and bool(bug.call(&"pulling")))
	await _phys(90)
	await _shot("j_core_gravity")
	rb.set(&"corrupt_left", 0.0)
	await _until(func() -> bool: return is_instance_valid(rb.get(&"pixel") as Node))
	await _phys(40)
	await _shot("j_corrupt", true)
	# The end.
	_kill(rb)
	await _phys(14)
	await _shot("j_eject_1")
	await _phys(40)
	await _shot("j_eject_2")
	await _until(func() -> bool: return String(_game.get(&"ended")) != "", 400)
	await _wait(10)
	await _shot("j_end")


func Tuning_get(key: String) -> int:
	return int(root.get_node("Tuning").get(key))
