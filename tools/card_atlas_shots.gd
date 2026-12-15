extends SceneTree
## Polish pass (2026-12-15): one atlas of the card's looks, for the owner's art / UI / combo review.
##
##   godot --path . -s tools/card_atlas_shots.gd -- [out_dir] [--only=modules|combos|links|shots]
##
## Real window at 1602 x 900, seed 7, stage 1, the player invincible. Default out: .check/atlas.
##   modules/<id>_<state>.png   every module in every state (PROTOTYPE, 1.0, OVERCLOCKED), its bay x3;
##                              sheet_modules_<n>.png the same as contact sheets (rows: modules, cols: states)
##   combos/<NN>_<name>_*.png   every TABLE row (pairs and legendaries) slotted on a fresh run: _banner
##                              (the SECRET COMBO plate, or the showcase at 1.6 s), _docked (the chip in
##                              the buff bar, or the showcase at 2.4 s), _tower (the bays, x3)
##   links/<colour>_x<n>.png    every colour link (LINKS) snapped once, twice, three times: the frame
##                              and _tower (x3)
##   shots/<gun>[_evo]_<a|b>.png every gun firing right, plain and evolved, 4 and 14 frames after the
##                              trigger (x2 round the player); then the pistol with each bullet mod
## The profile is off under -s: the save is never opened. A hard timer quits the tool.

const HARD_QUIT := 1500.0
const TAG := "[atlas]"
var _dir := "res://.check/atlas"
var _only := ""
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("%s hard quit" % TAG)
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame
	await process_frame


func _frame() -> Image:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func _save(image: Image, rel: String) -> void:
	var path := "%s/%s.png" % [_dir, rel]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	print("%s %s (%d) %dx%d" % [TAG, path, image.save_png(path), image.get_width(), image.get_height()])


func _crop(image: Image, r: Rect2i, zoom: int) -> Image:
	r = r.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	var z := image.get_region(r)
	z.resize(z.get_width() * zoom, z.get_height() * zoom, Image.INTERPOLATE_NEAREST)
	return z


func _rs() -> Node:
	return root.get_node(^"RunState")


func _settings() -> Dictionary:
	return (load("res://core/save_game.gd") as GDScript).call(&"state").settings


func _boot() -> void:
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = 7
	script.next_stage_no = 1
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(40)
	_rs().set(&"invincible", true)


func _end_game() -> void:
	if _game.get(&"strategy") != null:
		_game.strategy.leave()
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
	for p in get_nodes_in_group(&"pickup"):
		p.get_parent().remove_child(p)
		p.queue_free()
	await _wait(2)


func _me() -> Vector2:
	return _game.player.global_position


## Bay `i`'s rect in window px (with `pad` art px round it).
func _bay_px(i: int, pad := Vector2i(10, 4)) -> Rect2i:
	var kt: Script = load("res://systems/skins/art/kit_tower.gd")
	var r: Rect2 = Rect2(kt.bay_rect(i)).grow_individual(pad.x, pad.y, pad.x, pad.y)
	var xf: Transform2D = (_game.tower as Node2D).get_global_transform_with_canvas()
	var a := xf * r.position
	var b := xf * r.end
	return Rect2i(Vector2i(a), Vector2i(b - a))


func _tower_px() -> Rect2i:
	var r := _bay_px(0, Vector2i(24, 10))
	for i in int(_game.tower.call(&"bay_count")):
		r = r.merge(_bay_px(i, Vector2i(24, 10)))
	return r


func _eject_all() -> void:
	for i in (_game.card.get(&"slots") as Array).size():
		_game.card.call(&"eject", i)


func _quiet() -> void:
	_game.combo_banner.call(&"clear")
	_game.legend_show.call(&"clear")
	_game.buff_bar.call(&"clear")


# --- modules -----------------------------------------------------------------------------------------

func _modules() -> void:
	var ids: Array[String] = (load("res://card/card_modules.gd") as GDScript).call(&"ids")
	await _boot()
	await _kill_all()
	var crops := {}   # "id:state" -> Image
	for s in 3:
		# two at a time in bays 0 and 2 (they do not touch: no link teeth lit between them)
		var k := 0
		while k < ids.size():
			_eject_all()
			await _wait(2)
			_quiet()
			var pair: Array[String] = [ids[k]]
			if k + 1 < ids.size():
				pair.append(ids[k + 1])
			for j in pair.size():
				_game.card.call(&"slot_in", pair[j], j * 2, s)
			await _wait(110)
			_quiet()
			await _kill_all()
			await _wait(2)
			var img := await _frame()
			for j in pair.size():
				var c := _crop(img, _bay_px(j * 2), 3)
				crops["%s:%d" % [pair[j], s]] = c
				_save(c, "modules/%s_%d" % [pair[j], s])
			k += 2
	_eject_all()
	await _end_game()
	# contact sheets, nine modules a sheet
	var any: Image = crops.values()[0]
	var cw := any.get_width() + 8
	var ch := any.get_height() + 8
	var per := 9
	var sheet_n := 0
	var bg := Color(0.08, 0.08, 0.1)
	for start in range(0, ids.size(), per):
		var rows := mini(per, ids.size() - start)
		var sheet := Image.create(cw * 3 + 8, ch * rows + 8, false, Image.FORMAT_RGBA8)
		sheet.fill(bg)
		for r in rows:
			for s in 3:
				var c: Image = crops.get("%s:%d" % [ids[start + r], s])
				if c != null:
					c.convert(Image.FORMAT_RGBA8)
					sheet.blit_rect(c, Rect2i(Vector2i.ZERO, c.get_size()), Vector2i(8 + s * cw, 8 + r * ch))
		sheet_n += 1
		_save(sheet, "sheet_modules_%d" % sheet_n)
		print("%s sheet %d rows: %s" % [TAG, sheet_n, ", ".join(ids.slice(start, start + rows))])


# --- combos ------------------------------------------------------------------------------------------

func _slug(s: String) -> String:
	return s.to_lower().replace(" ", "_").replace("+", "_").replace("-", "_")


func _combos() -> void:
	var cc: GDScript = load("res://card/card_combos.gd")
	var table: Array = cc.get(&"TABLE")
	var n := 0
	for row: Array in table:
		n += 1
		var name := String(row[0])
		var members: Array = row[1]
		var tag := "combos/%02d_%s_%s" % [n, _slug(name), "_".join(members)]
		await _boot()
		var legend := bool(cc.call(&"legendary", name))
		if legend:
			_game.legend_show.manual = true
		await _kill_all()
		for i in members.size():
			_game.card.call(&"slot_in", String(members[i]), i, 1)
		if legend:
			await _wait(150)
			await _kill_all()
			_quiet()
			_game.legends_shown.clear()
			_game.call(&"call_out_legend", name)
			_game.legend_show.call(&"advance", 0.0)
			for t: float in [1.6, 2.4]:
				_game.legend_show.set(&"age", t)
				_game.legend_show.call(&"advance", 0.0)
				await _wait(3)
				_save(await _frame(), "%s_%s" % [tag, "banner" if t < 2.0 else "docked"])
			_game.legend_show.call(&"advance", 4.0)
			await _wait(30)
		else:
			# the plate shows once the installs are done; catch it held, then docked in the bar
			var shown := false
			for f in 260:
				await _wait(1)
				if not (_game.combo_banner.call(&"showing") as Dictionary).is_empty():
					shown = true
					break
			await _wait(40)
			_save(await _frame(), tag + "_banner")
			await _wait(260)
			print("%s %s banner seen: %s" % [TAG, name, shown])
			_save(await _frame(), tag + "_docked")
		await _kill_all()
		_save(_crop(await _frame(), _tower_px(), 3), tag + "_tower")
		await _end_game()


# --- links -------------------------------------------------------------------------------------------

## A run of 2..4 modules whose every seam is colour `c` (upper bottom == lower top == c).
func _chain(c: String, seams: int) -> Array[String]:
	var edges: Dictionary = (load("res://card/card_combos.gd") as GDScript).get(&"EDGES")
	var ids: Array[String] = []
	for id: String in edges:
		ids.append(id)
	ids.sort()
	var path: Array[String] = []
	return _dfs(edges, ids, c, seams + 1, path)


func _dfs(edges: Dictionary, ids: Array[String], c: String, want: int, path: Array[String]) -> Array[String]:
	if path.size() == want:
		return path
	for id in ids:
		if id in path:
			continue
		var e: Array = edges[id]
		if path.size() > 0 and String(e[0]) != c:
			continue
		if path.size() < want - 1 and String(e[1]) != c:
			continue
		var next := path.duplicate()
		next.append(id)
		var got := _dfs(edges, ids, c, want, next)
		if not got.is_empty():
			return got
	var none: Array[String] = []
	return none


func _links() -> void:
	var links: Array = (load("res://card/card_combos.gd") as GDScript).get(&"LINKS")
	for row: Array in links:
		var c := String(row[5])
		for seams in [1, 2, 3]:
			var chain := _chain(c, seams)
			if chain.is_empty():
				print("%s no %s chain of %d seams" % [TAG, c, seams])
				continue
			await _boot()
			await _kill_all()
			for i in chain.size():
				_game.card.call(&"slot_in", chain[i], i, 1)
			await _wait(150)
			await _kill_all()
			_game.combo_banner.call(&"clear")
			await _wait(4)
			var img := await _frame()
			var tag := "links/%s_x%d" % [c, seams]
			print("%s %s: %s" % [TAG, tag, ", ".join(chain)])
			_save(img, tag)
			_save(_crop(img, _tower_px(), 3), tag + "_tower")
			await _end_game()


# --- shots -------------------------------------------------------------------------------------------

func _foe(at: Vector2) -> Node2D:
	var foe := (load("res://card/card_foes.gd") as GDScript).call(&"spawn", "beetle", at) as Node2D
	await _wait(2)
	var h: Node = _comp(foe, "Health")
	h.set(&"base_max_hp", 5000.0)
	h.set(&"hp_ratio", 1.0)
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	foe.global_position = at
	return foe


func _gun(id: String, evo: bool, mod := "") -> void:
	await _kill_all()
	for p in get_nodes_in_group(&"player_projectile"):
		p.queue_free()
	var lo: Object = _game.call(&"loadout")
	lo.call(&"clear")
	lo.call(&"replace_slot", 0, StringName(id), 3)
	lo.set(&"active", 0)
	_game.call(&"lend_magazines")
	var w: Object = lo.call(&"current")
	if w == null:
		print("%s no gun %s" % [TAG, id])
		return
	if evo:
		(load("res://card/card_guns.gd") as GDScript).call(&"evolve", w)
	if mod != "":
		(load("res://card/card_bullets.gd") as GDScript).call(&"give", w, mod, false, 2)
	await _foe(_me() + Vector2(230, 0))
	await _wait(20)
	var tag := "shots/%s%s%s" % [id, "_evo" if evo else "", ("_" + mod) if mod != "" else ""]
	var box := Rect2i(Vector2i(_game.player.get_global_transform_with_canvas().origin) - Vector2i(150, 110), Vector2i(560, 220))
	for f in 14:
		lo.call(&"try_fire", Vector2.RIGHT)
		await _wait(1)
		if f == 3:
			_save(_crop(await _frame(), box, 2), tag + "_a")
	_save(_crop(await _frame(), box, 2), tag + "_b")
	await _wait(30)


func _shots() -> void:
	var cg: GDScript = load("res://card/card_guns.gd")
	var guns: Array[String] = []
	guns.append_array(cg.get(&"POOL") as Array[String])
	guns.append_array(cg.get(&"FUSED") as Array[String])
	await _boot()
	await _kill_all()
	for id in guns:
		await _gun(id, false)
		await _gun(id, true)
	for mod: String in (load("res://card/card_bullets.gd") as GDScript).get(&"IDS"):
		await _gun("pistol", false, mod)
	await _end_game()


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7)
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(Vector2i(1602, 900))
	for i in 6:
		await process_frame
	_settings()["reduce_flashing"] = false
	if _only in ["", "modules"]:
		await _modules()
	if _only in ["", "combos"]:
		await _combos()
	if _only in ["", "links"]:
		await _links()
	if _only in ["", "shots"]:
		await _shots()
	print("%s done" % TAG)
	quit(0)
