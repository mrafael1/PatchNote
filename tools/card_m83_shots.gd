extends SceneTree
## M83 (v18 combo snap): windowed captures of the puzzle teeth, the meshed rests, the snap, the
## unplug, the fire and the names. A real window at 1920x1080.
##
##   godot --path . -s tools/card_m83_shots.gd -- [out_dir] [--seed=N]
##
## Writes into out_dir (default res://.check/m83), crops of the tower (x 0..101, y 58..307) at 3x:
##   rest_<scene>.png         a tower at rest (no combo, pair, 3-run, two pairs, full card, OC,
##                            Evolve + combo, V0.1), plus rest_<scene>_gaps_x6.png (its 3 gaps)
##   snap_<scene>_<ms>.png    the snap's frames (pair, 3-run cascade); snap_rf_*: reduce flashing
##   unplug_<ms>.png          a real swap's drop: the teeth unmesh, the partner springs back
##   fire_<ms>.png            a fire: the source's teeth, then the target's border; fire_rf_*
##   swap_preview.png / hover_tags.png / mascot_line.png   the names (wider crops)
## Never opens the save (the run scene does not; reduce_flashing is set in memory only). A hard timer
## quits the tool whatever happens.

const HARD_QUIT := 300.0
var _dir := "res://.check/m83"
var _seed := 7
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)

const SCENES := {
	"s0_no_combo": ["grapple:1", "bank:1", "auto_fire:1", "timer:1"],
	"s1_pair": ["grapple:1", "auto_fire:1", "bank:1", "timer:1"],
	"s2_run3": ["slow_motion:1", "level_up:1", "anticipation:1", "crates:1"],
	"s3_two_pairs": ["auto_fire:1", "grapple:1", "champion:1", "bank:1"],
	"s3b_full_card": ["gold:1", "level_up:1", "slow_motion:1", "anticipation:1"],
	"s5_oc": ["teleport:2", "anticipation:2", "slow_motion:2", "quick_draw:2"],
	"s4_evolve": ["evolve:2", "slow_motion:2", "anticipation:1", "bank:1"],
	"s7_v01": ["slow_motion:0", "anticipation:0", "bank:0", "timer:0"],
}


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m83_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _real(s: float) -> void:
	var until := Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame


func _x(img: Image, z: int) -> Image:
	var c := img.duplicate() as Image
	c.resize(c.get_width() * z, c.get_height() * z, Image.INTERPOLATE_NEAREST)
	return c


func _save(img: Image, name: String) -> void:
	var p := "%s/%s.png" % [_dir, name]
	print("[m83_shots] %s (%d) %dx%d" % [p, img.save_png(p), img.get_width(), img.get_height()])


func _rf(on: bool) -> void:
	var sg: GDScript = load("res://core/save_game.gd")
	(sg.call(&"state").settings as Dictionary)["reduce_flashing"] = on


## The art frame, sampled back to native art px.
func _native() -> Image:
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	var k := int(_game.k)
	var at := Vector2i(_game._ui.position)
	var art: Vector2i = _game.art
	var out := Image.create(art.x, art.y, false, Image.FORMAT_RGBA8)
	for y in art.y:
		for x in art.x:
			out.set_pixel(x, y, shot.get_pixel(mini(at.x + x * k + k / 2, shot.get_width() - 1), mini(at.y + y * k + k / 2, shot.get_height() - 1)))
	return out


func _boot(layout: Array) -> void:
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
	for round_n in 3:
		for e in get_nodes_in_group(&"enemy"):
			for c in e.get_children():
				if c.has_method(&"kill") and c.has_method(&"heal") and not bool(c.get(&"dead")):
					c.call(&"kill", load("res://core/damage_info.gd").call(&"make", 999.0, &"projectile", &"player", (e as Node2D).global_position))
		await _wait(6)
	for i in layout.size():
		if String(layout[i]) == "":
			continue
		var part := String(layout[i]).split(":")
		_game.card.slot_in(part[0], i, int(part[1]) if part.size() > 1 else 0)
	_game.tower.time_shift += 5000
	await _wait(8)
	_game.tower.time_shift += 2000
	await _wait(6)
	if is_instance_valid(_game.install_fx):
		_game.install_fx.queue_free()
	if is_instance_valid(_game.hover_fx):
		_game.hover_fx.queue_free()
	_game.perch.line = ""
	await _wait(4)


func _crop(nat: Image, w := 102, y0 := 58, h := 250) -> Image:
	return nat.get_region(Rect2i(0, y0, w, h))


func _rest(name: String) -> void:
	await _boot(SCENES[name])
	await _real(0.2)
	var nat := await _native()
	var t: Node = _game.tower
	print("[m83_shots] rest %s combos=%s offsets=%s states=%s" % [name, str(_game.card.combos()), str(t.offsets()),
		str([t.gap_state(0), t.gap_state(1), t.gap_state(2)])])
	_save(_x(_crop(nat), 3), "rest_" + name)
	var strip := Image.create(70, 3 * 25, false, Image.FORMAT_RGBA8)
	var pos: Array = t.offsets()
	for g in 3:
		var s: Dictionary = t.seam(g, pos)
		strip.blit_rect(nat, Rect2i(0, int(s["cy"]) - 12, 70, 25), Vector2i(0, g * 25))
	_save(_x(strip, 6), "rest_%s_gaps_x6" % name)


## The tower's clock stops (its _process off), so a staged frame shows exactly the time asked for.
func _freeze(on: bool) -> void:
	var t: Node2D = _game.tower
	t.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_ALWAYS


## Joint `gaps[0]`'s link shown `ms` ago, every later joint 133 ms after the one above (a cascade).
func _at_ms(gaps: Array, ms: int) -> void:
	var t: Node2D = _game.tower
	var now := int(t._now())
	for j in gaps.size():
		t._gap_t0[gaps[j]] = now - ms + j * 133
	var slam := false
	for g: int in gaps:
		slam = slam or t.gap_state(g) == "slam"
	t.position = Vector2(0, 1) if slam else Vector2.ZERO   # the slam's 1 px drop (_process is off)
	t.queue_redraw()


func _snap(name: String, gaps: Array, times: Array, h: int, rf := false) -> void:
	await _boot(SCENES[name])
	_rf(rf)
	_freeze(true)
	for ms: int in times:
		_at_ms(gaps, ms)
		var nat := await _native()
		var t: Node = _game.tower
		print("[m83_shots] snap %s %d ms: states=%s offsets=%s pos.y=%d" % [name, ms, str([t.gap_state(0), t.gap_state(1), t.gap_state(2)]),
			str(t.offsets()), int(t.position.y)])
		_save(_x(_crop(nat, 102, 58, h), 3), "snap_%s%s_%03d" % ["rf_" if rf else "", name, ms])
	_freeze(false)
	_rf(false)


func _unplug() -> void:
	# A real drop: Champion (bay 2) and Bank (bay 3) trade places; IDENTITY THEFT unmeshes, grapple
	# springs back while the two moved modules replay their install; FISHING BOT stays meshed.
	await _boot(SCENES["s3_two_pairs"])
	var nat0 := await _native()
	_save(_x(_crop(nat0, 102, 58, 170), 3), "unplug_before")
	var t: Node = _game.tower
	_game.swap_units(2, 3)
	_freeze(true)
	var t0 := int(t._gap_t0[1])
	for ms: int in [0, 33, 66, 100, 133, 200]:
		t.time_shift = t0 + ms - int(t._clock)
		t.queue_redraw()
		var nat := await _native()
		print("[m83_shots] unplug %d ms: states=%s offsets=%s" % [ms, str([t.gap_state(0), t.gap_state(1), t.gap_state(2)]), str(t.offsets())])
		_save(_x(_crop(nat, 102, 58, 170), 3), "unplug_%03d" % ms)
	_freeze(false)


func _fire(rf := false) -> void:
	await _boot(SCENES["s1_pair"])
	_rf(rf)
	var t: Node = _game.tower
	_freeze(true)
	for ms: int in ([0, 33, 66, 100, 133, 200] if not rf else [0, 150, 320]):
		t.fire(0, 1, 0, "", "auto_fire")
		t._fires[0]["t0"] = int(t._now()) - ms
		t.queue_redraw()
		var nat := await _native()
		print("[m83_shots] fire%s %d ms: lit=%d border=%d state=%s" % ["_rf" if rf else "", ms, int(t.fire_lit(0)), int(t.border_bay(0)), t.gap_state(0)])
		_save(_x(_crop(nat, 102, 58, 112), 3), "fire_%s%03d" % ["rf_" if rf else "", ms])
	_freeze(false)
	_rf(false)


func _names() -> void:
	await _boot(["grapple:1", "auto_fire:1", "slow_motion:1", "anticipation:1"])
	var t: Node = _game.tower
	var cc: GDScript = load("res://card/card_combos.gd")
	var ids: Array = _game.card.ids()
	t.lift = {"bay": 1, "at": Vector2(t.seat_at(3)) + Vector2(4, -6), "shown": true}
	t.hint = cc.call(&"preview", ids, 1, 3)
	t.hint_names = cc.call(&"preview_names", ids, cc.call(&"moved", ids, 1, 3))
	await _wait(2)
	var nat := await _native()
	print("[m83_shots] swap hint=%s names=%s" % [str(t.hint), str(t.hint_names)])
	_save(_x(_crop(nat, 230), 3), "swap_preview")
	await _boot(SCENES["s3b_full_card"])
	t = _game.tower
	t.tags_out = true
	t.hover_gap = 2
	await _wait(2)
	_save(_x(_crop(await _native(), 230), 3), "hover_tags")
	t.tags_out = false
	t.queue_redraw()
	await _wait(2)
	_save(_x(_crop(await _native(), 230), 3), "hover_tags_fight")
	t.hover_gap = -1
	# The mascot's line on the first snap of a combo (a fresh slot: the real snap plays).
	await _boot(["grapple:1", "", "", ""])
	_game.card.slot_in("auto_fire", 1, 1)
	_game.tower.time_shift += 5000
	await _wait(6)
	_game.tower.time_shift += 1000
	await _wait(6)
	if is_instance_valid(_game.install_fx):
		_game.install_fx.queue_free()
	await _wait(2)
	var full := await _native()
	print("[m83_shots] mascot line=%s" % str(_game.perch.line))
	var art: Vector2i = _game.art
	_save(_x(full.get_region(Rect2i(0, art.y - 120, 260, 120)), 3), "mascot_line")


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			_seed = int(a.substr(7))
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	await _wait(6)
	for name: String in SCENES:
		await _rest(name)
	await _snap("s1_pair", [0], [0, 33, 66, 100, 133, 166, 200, 233, 266, 300, 400], 112)
	await _snap("s2_run3", [0, 1], [0, 66, 133, 200, 233, 266, 300, 366, 500], 170)
	await _snap("s1_pair", [0], [0], 112, true)
	await _snap("s2_run3", [0, 1], [0, 133], 170, true)
	await _unplug()
	await _fire()
	await _fire(true)
	await _names()
	print("[m83_shots] done")
	quit(0)
