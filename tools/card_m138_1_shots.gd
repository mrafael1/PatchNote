extends SceneTree
## M138.1: windowed captures of the owner's polish items, to look at.
##
##   godot --path . -s tools/card_m138_1_shots.gd -- [out_dir]
##
## 00: the Clock widget sheet (x3): every state, OVERCLOCKED's streak 0..3 and the burst (the pips inside
## their lamp), evolved, and QUANTIZE's x2 / x3 readout. In play (seed 7, stage 1; the tool places the
## pointer, a capture holds no OS pointer): 10 a tower chip held mid-fight with CURSOR 1.0 (the lift and
## the link preview over bay 2) and 11 after the drop (the swap's installs); 20 / 21 UNDO's heart and
## magazine icons rising over REWIND (OVERCLOCKED), 22 the same under reduce_flashing; 30 IN TIME's reload
## bar with the beat windows (violet) and the gold window, plus a x4 crop (31); 40 CLICK TO HOOK past the
## old 8-tile range, 41 its claw on the far beetle at the pointer; 50 COPY PASTE with a PROTOTYPE Cursor
## dragging a crate, 51 the copy left behind; 60 QUANTIZE's MISS (the sign), 61 the next good beat (the
## MISS gone, the combo), 62 the beat bar's side plates on the floor. Default out: .check/m138_1. The
## profile is off under -s: the save is never opened. A hard timer quits the tool.

const HARD_QUIT := 300.0
const QIDS := ["timer", "clock", "infinite_ammo"]
var _dir := "res://.check/m138_1"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m138_1_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame
	await process_frame


func _shot(name: String) -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s.png" % [_dir, name]
	print("[m138_1_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])
	return image


func _crop(image: Image, center: Vector2, size: Vector2i, k: int, name: String) -> void:
	var r := Rect2i(Vector2i(center) - size / 2, size).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	var crop := image.get_region(r)
	crop.resize(crop.get_width() * k, crop.get_height() * k, Image.INTERPOLATE_NEAREST)
	var path := "%s/%s.png" % [_dir, name]
	print("[m138_1_shots] %s (%d)" % [path, crop.save_png(path)])


func _rs() -> Node:
	return root.get_node(^"RunState")


func _settings() -> Dictionary:
	return (load("res://core/save_game.gd") as GDScript).call(&"state").settings


func _period() -> float:
	return float(root.get_node(^"Tuning").get(&"card_clock_period"))


func _boot() -> void:
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = 7
	script.next_stage_no = 1
	script.force_title = false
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


func _kill_all() -> void:
	for round_n in 3:
		for e in get_nodes_in_group(&"enemy"):
			var h: Node = _comp(e, "Health")
			if h != null and not h.get(&"dead"):
				h.call(&"kill", _dmg(999.0, (e as Node2D).global_position))
		await _wait(4)
	for p in get_nodes_in_group(&"enemy_projectile"):
		p.queue_free()
	await _wait(2)


func _me() -> Vector2:
	return _game.player.global_position


## A run with `ids` slotted in bays 0.. at `states`, its room emptied.
func _play(ids: Array, states: Dictionary = {}) -> void:
	await _boot()
	for i in ids.size():
		if String(ids[i]) != "":
			_game.card.call(&"slot_in", String(ids[i]), i, int(states.get(ids[i], 0)))
	await _wait(150)
	await _kill_all()
	for p in get_nodes_in_group(&"pickup"):
		p.get_parent().remove_child(p)
		p.queue_free()
	_game.combo_banner.call(&"clear")
	_game.legend_show.call(&"clear")
	_game.room().cleared = false


## A tough beetle at `at`, standing still.
func _foe(at: Vector2, hp := 500.0) -> Node2D:
	var foe := (load("res://card/card_foes.gd") as GDScript).call(&"spawn", "beetle", at) as Node2D
	await _wait(2)
	var h: Node = _comp(foe, "Health")
	h.set(&"base_max_hp", hp)
	h.set(&"hp_ratio", 1.0)
	foe.set(&"disable_mode", 2)   # DISABLE_MODE_KEEP_ACTIVE
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	foe.global_position = at
	return foe


# --- 00: the Clock widget sheet ---------------------------------------------------------------------

func _sheet() -> void:
	var kc: GDScript = load("res://systems/skins/art/kit_card.gd")
	var ka: GDScript = load("res://systems/skins/art/kit_art.gd")
	var big := Image.create(660, 570, false, Image.FORMAT_RGBA8)
	big.fill(ka.call(&"c", "ink", 1))
	var z := 0.87
	var rows := [
		[{"swing": 1.0, "zone": z, "on": true, "mult": 1.25, "hit": true}, 0],
		[{"swing": 0.2, "zone": z, "on": false, "mult": 1.25}, 0],
		[{"swing": -0.5, "zone": z, "on": false, "mult": 1.25, "miss": true}, 0],
		[{"swing": -0.95, "zone": z, "on": true, "mult": 1.5, "dash": true}, 1],
		[{"swing": 0.3, "zone": z, "on": false, "mult": 1.5, "streak": 0}, 2],
		[{"swing": 0.95, "zone": z, "on": true, "mult": 1.5, "streak": 1}, 2],
		[{"swing": 0.95, "zone": z, "on": true, "mult": 1.5, "streak": 2}, 2],
		[{"swing": -1.0, "zone": z, "on": true, "mult": 1.5, "streak": 3}, 2],
		[{"swing": -1.0, "zone": z, "on": true, "mult": 1.5, "streak": 0, "burst": true}, 2],
		[{"swing": 0.4, "zone": z, "on": false, "mult": 1.5, "streak": 2, "evo": true}, 2],
		[{"swing": 1.0, "zone": z, "on": true, "mult": 2.0, "streak": 0}, 2],
		[{"swing": 1.0, "zone": z, "on": true, "mult": 3.0, "streak": 0, "hit": true}, 2]]
	for i in rows.size():
		var b: Object = kc.call(&"widget", "clock", rows[i][0], 0.3, int(rows[i][1]))
		var src: Image = (b.get(&"img") as Image).duplicate()
		src.resize(src.get_width() * 3, src.get_height() * 3, Image.INTERPOLATE_NEAREST)
		big.blend_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i(6 + (i % 3) * 216, 6 + (i / 3) * 140))
	var path := "%s/00_clock_widget_sheet.png" % _dir
	print("[m138_1_shots] %s (%d)" % [path, big.save_png(path)])


# --- 10-11: CURSOR swaps a tower chip in a fight ------------------------------------------------------

func _cursor_swap() -> void:
	await _play(["cursor", "gold", "shop", ""], {"cursor": 1})
	_game.tower.time_shift += 5000
	await _wait(4)
	await _foe(_me() + Vector2(220, -40))
	await _foe(_me() + Vector2(-200, 60))
	await _wait(4)
	print("[m138_1_shots] in a fight: can_rearrange %s, can_swap_units %s" % [str(_game.call(&"can_rearrange")), str(_game.call(&"can_swap_units"))])
	var a: Vector2 = _game.tower.call(&"bay_chip_at", 1)
	var b: Vector2 = _game.tower.call(&"bay_chip_at", 2)
	print("[m138_1_shots] grab: %s" % str(_game.call(&"grab", 1, a)))
	_game.call(&"drag_to", b + Vector2(10, 6))
	_game.set(&"_mouse_ui", b + Vector2(10, 6))
	await _wait(3)
	await _shot("10_cursor_chip_held_mid_fight")
	print("[m138_1_shots] drop: %s, ids %s" % [str(_game.call(&"drop", b)), str(_game.card.call(&"ids"))])
	await _wait(30)
	await _shot("11_cursor_swapped_mid_fight")
	await _end_game()


# --- 20-22: UNDO's icons ------------------------------------------------------------------------------

func _undo(calm: bool, name: String) -> void:
	_settings()["reduce_flashing"] = calm
	await _play(["undo", "", "", ""], {"undo": 2})
	var o: Object = _game.card.call(&"module", "undo")
	_rs().set(&"invincible", false)
	var h: Node = _comp(_game.player, "Health")
	h.set(&"_invuln_until", -1.0)
	h.set(&"hp_ratio", 1.0)
	var hp: float = h.call(&"hp")
	var w: Object = _game.call(&"loadout").call(&"current")
	var base := _me()
	for i in 70:
		_game.player.global_position = base + Vector2(2.0 * i, 0)
		await _wait(1)
	h.set(&"hp_ratio", (hp - 1.0) / float(h.call(&"max_hp")))
	w.set(&"mag_left", 1)
	for i in 10:
		_game.player.global_position = base + Vector2(140.0 + 2.0 * i, 0)
		await _wait(1)
	_rs().set(&"invincible", true)
	print("[m138_1_shots] rewind: %s icons %s" % [str(o.call(&"rewind")), str((o.get(&"fx") as Object).get(&"last_icons"))])
	await _wait(3)
	await _shot(name)
	if not calm:
		await _wait(4)
		var img := await _shot("21_undo_icons_rising")
		_crop(img, (Vector2(_game.room_at) + _me() / 3.0 + Vector2(0, -34)) * float(_game.k) + Vector2(_game._ui.position), Vector2i(200, 120), 3, "21_undo_icons_zoom")
	await _end_game()
	_settings()["reduce_flashing"] = false


# --- 30-31: IN TIME's reload bar ------------------------------------------------------------------------

func _in_time() -> void:
	await _play(["clock", "", "", "time_reload"])
	await _foe(_me() + Vector2(300, -80))
	var w: Object = _game.call(&"loadout").call(&"current")
	w.call(&"spend_round")
	_game.call(&"reload_now")
	await _wait(8)
	var img := await _shot("30_in_time_reload_bar_beats")
	var kit: Object = _game.player.get_node(^"Kit")
	print("[m138_1_shots] IN TIME beats on the bar: %s" % str(kit.get(&"ammo_beats")))
	_crop(img, (Vector2(_game.room_at) + _me() / 3.0 + Vector2(0, -16)) * float(_game.k) + Vector2(_game._ui.position), Vector2i(120, 60), 4, "31_in_time_bar_zoom")
	await _end_game()


# --- 40-41: CLICK TO HOOK ---------------------------------------------------------------------------------

func _click_to_hook() -> void:
	await _play(["cursor", "", "", "grapple"], {"cursor": 1})
	var me := _me()
	var off := Vector2(470, 0)
	var fr: Rect2 = (load("res://card/stage_room.gd") as GDScript).call(&"floor_rect")
	for c: Vector2 in [Vector2(470, 0), Vector2(-470, 0), Vector2(440, 150), Vector2(-440, 150), Vector2(440, -150), Vector2(-440, -150)]:
		if fr.grow(-40.0).has_point(me + c) and not bool(_game.call(&"_on_block", me + c, 30.0)):
			off = c
			break
	var near := await _foe(me + off * 0.45)
	var far := await _foe(me + off)
	var cur: Object = _game.card.call(&"module", "cursor")
	var gr: Object = _game.card.call(&"module", "grapple")
	cur.set(&"pointer", far.global_position + Vector2(6, -6))
	await _wait(4)
	gr.call(&"throw")
	await _wait(11)
	await _shot("40_click_to_hook_past_the_old_range")
	var hook: Object = gr.get(&"hook")
	for i in 30:
		if hook == null or not is_instance_valid(hook) or String(hook.get(&"phase")) != "out":
			break
		await _wait(1)
	print("[m138_1_shots] hook phase %s head %s pointer %s" % [str(hook.get(&"phase")) if is_instance_valid(hook) else "-",
		str(hook.get(&"head")) if is_instance_valid(hook) else "-", str(far.global_position + Vector2(6, -6))])
	await _shot("41_click_to_hook_claw_on_the_far_one")
	await _end_game()


# --- 50-51: COPY PASTE at PROTOTYPE -----------------------------------------------------------------------

func _copy_paste() -> void:
	await _play(["cursor", "", "", "crates"], {"cursor": 0, "crates": 1})
	var crates: Object = _game.card.call(&"module", "crates")
	var cur: Object = _game.card.call(&"module", "cursor")
	var list: Array = crates.call(&"crates_of", _game.room())
	list.clear()
	var t := Vector2i((_me() / 48.0).floor()) + Vector2i(3, -2)
	list.append([t.x, t.y, "", false])
	crates.call(&"_show", _game.room())
	await _wait(2)
	var crate: Node2D = (crates.call(&"standing") as Array)[0]
	var from := crate.global_position
	cur.set(&"pointer", from)
	await _wait(2)
	cur.set(&"held", true)
	await _wait(2)
	for i in 20:
		cur.set(&"pointer", from + Vector2(5.0 * i, 6.0 * i))
		await _wait(1)
	print("[m138_1_shots] PROTOTYPE Cursor holds: %s" % String(cur.get(&"grab_kind")))
	await _shot("50_copy_paste_prototype_dragging")
	cur.set(&"held", false)
	await _wait(4)
	cur.set(&"pointer", from + Vector2(160, 120))
	await _wait(4)
	await _shot("51_copy_paste_prototype_copy_left")
	await _end_game()


# --- 60-62: QUANTIZE's MISS and the side plates -------------------------------------------------------------

func _fight_room() -> int:
	var ids: Array = (load("res://card/card_foes.gd") as GDScript).get(&"IDS")
	for r: Object in _game.stage.rooms:
		if String(r.get(&"kind")) != "normal" or int(r.get(&"index")) == int(_game.current):
			continue
		if (r.get(&"spawns") as Array).filter(func(s: Array) -> bool: return String(s[0]) in ids).size() >= 3:
			return int(r.get(&"index"))
	return -1


func _hold(q: Object, t: float, since_ms := 400) -> void:
	q.set(&"test_t", t)
	var clock: Object = _game.card.call(&"module", "clock")
	if clock != null:
		clock.set(&"test_t", t)
	q.set(&"beat_ms", Time.get_ticks_msec() - since_ms)


func _quantize() -> void:
	await _boot()
	_game.legends_shown["QUANTIZE"] = true
	for i in QIDS.size():
		_game.card.call(&"slot_in", QIDS[i], i)
	await _wait(120)
	await _kill_all()
	_game.combo_banner.call(&"clear")
	_game.call(&"enter_room", _fight_room(), "w")
	var q: Object = _game.quantize
	for i in 120:
		await _wait(1)
		if bool(q.get(&"snapped")):
			break
	await _wait(45)
	var P := _period()
	var n := int(q.get(&"ticked")) + 1
	q.set(&"pointer", _me() + Vector2(0, -2000))
	_hold(q, n * P - 0.25, 400)
	q.call(&"step", Vector2i(1, 0), n * P - 0.25)
	await _wait(2)
	await _shot("60_quantize_miss")
	q.set(&"combo", 8)
	q.set(&"best", 8)
	_hold(q, (n + 1) * P, 20)
	print("[m138_1_shots] good beat: %s, MISS signs left %d" % [String(q.call(&"step", Vector2i(-1, 0), (n + 1) * P)),
		(q.get(&"signs") as Array).filter(func(e: Dictionary) -> bool: return String(e["s"]) == "MISS").size()])
	q.call(&"advance_to", (n + 1) * P + 0.01)
	await _wait(2)
	var img := await _shot("61_quantize_good_beat_miss_gone")
	var room_px := Vector2(_game.room_at) * float(_game.k) + Vector2(_game._ui.position)
	var art_h: float = (load("res://card/stage_room.gd") as GDScript).call(&"art_size").y
	_crop(img, room_px + Vector2(150, art_h - 30) * float(_game.k), Vector2i(320, 100), 2, "62_quantize_side_plate_zoom")
	print("[m138_1_shots] track on %s kicks %d" % [str(_game.ears.track.on) if _game.ears.track != null else "none",
		(_game.ears.track.kicks as Array).size() if _game.ears.track != null else 0])
	await _end_game()


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_settings()["reduce_flashing"] = false
	_sheet()
	await _cursor_swap()
	await _undo(false, "20_undo_heart_and_magazine_icons")
	await _undo(true, "22_undo_icons_reduce_flashing")
	await _in_time()
	await _click_to_hook()
	await _copy_paste()
	await _quantize()
	quit(0)
