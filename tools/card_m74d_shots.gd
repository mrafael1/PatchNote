extends SceneTree
## M74c: the widgets by state, for the builder to look at. `--sheet` (works headless): every
## module's widget as a prototype (breadboard), "1.0" and overclocked (liquid-cooled), each in
## its unit (the jumpers / tubes and the chip in its bay), 3x. Without it (a real window): a
## fresh run's tower of four prototypes, a late run's mixed tower, a tower of four overclocked
## (and a 3x zoom of it), the overclocked chip on the floor.
##
##   godot --path . -s tools/card_m74d_shots.gd -- [out_dir] [--sheet] [--seed=N]
##
## Never opens the save (the run scene does not). A hard timer quits the tool whatever happens.

const HARD_QUIT := 150.0
var _dir := "res://.check/m74d"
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


func _shot(name: String) -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s.png" % [_dir, name]
	print("[m74d_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])
	return image


func _boot(modules: Array, room := "", settle := 120) -> void:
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


func _crop(image: Image, name: String, r: Rect2i, zoom := 1) -> void:
	var c := image.get_region(r.intersection(Rect2i(Vector2i.ZERO, image.get_size())))
	if zoom > 1:
		c.resize(c.get_width() * zoom, c.get_height() * zoom, Image.INTERPOLATE_NEAREST)
	c.save_png("%s/%s.png" % [_dir, name])


## The tower's board (the four units) on screen.
func _board(image: Image) -> Rect2i:
	var k: float = float(_game.k)
	var ui: Vector2 = _game._ui.position
	var kt: GDScript = load("res://systems/skins/art/kit_tower.gd")
	var y0: int = kt.unit_y(0) - 6
	var y1: int = kt.unit_y(3) + 60
	return Rect2i(Vector2i((ui + Vector2(0, y0) * k).round()), Vector2i((Vector2(kt.W, y1 - y0) * k).round()))


func _sheet() -> void:
	var kc: GDScript = load("res://systems/skins/art/kit_card.gd")
	var ks: GDScript = load("res://systems/skins/art/kit_states.gd")
	var ka: GDScript = load("res://systems/skins/art/kit_art.gd")
	var cm: GDScript = load("res://card/card_modules.gd")
	var ids: Array = cm.ids()
	var cw := 100
	var ch := 62
	var img := Image.create_empty(cw * 3 + 4, ch * ids.size() + 4, false, Image.FORMAT_RGBA8)
	img.fill(ka.c("mint", 0))
	for r in ids.size():
		var id: String = ids[r]
		var tag: String = cm.tag_of(id)
		for st in 3:
			var ox := 2 + st * cw
			var oy := 2 + r * ch
			var w: Object = kc.widget(id, kc.sweep_state(id, {}, 0.6), 0.4, st)
			if st == 2:
				var cs: Object = ks.oc_case()
				img.blend_rect(cs.get(&"img"), Rect2i(0, 0, cs.get(&"w"), cs.get(&"h")), Vector2i(ox, oy + 2))
			if st != 1:
				var wires: Object = ks.jumpers(r) if st == 0 else ks.tubes(id, 3)
				img.blend_rect(wires.get(&"img"), Rect2i(0, 0, wires.get(&"w"), wires.get(&"h")), Vector2i(ox + 60, oy + 3))
			img.blend_rect(w.get(&"img"), Rect2i(0, 0, 64, 44), Vector2i(ox + 1, oy + 3))
			var bay: Object = kc.bay_with_chip(id, tag, r % 4, 0, "", false, st, 3 if st == 2 else -1)
			img.blend_rect(bay.get(&"img"), Rect2i(0, 0, bay.get(&"w"), bay.get(&"h")), Vector2i(ox + 67 - 3, oy + 3 + 16 - 11))
	img.resize(img.get_width() * 3, img.get_height() * 3, Image.INTERPOLATE_NEAREST)
	var path := "%s/0_sheet.png" % _dir
	print("[m74d_shots] %s (%d)" % [path, img.save_png(path)])


func _run() -> void:
	var sheet := false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
		elif a == "--sheet":
			sheet = true
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	if sheet:
		_sheet()
		quit()
		return
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	for i in 6:
		await process_frame

	# 1. A fresh run: four prototypes.
	await _boot(["time_reload:0", "slow_motion:0", "booster:0", "auto_fire:0"])
	var img := await _shot("1_fresh_four_prototypes")
	_crop(img, "1_fresh_tower", _board(img))
	# 2. A late run, mixed: prototype / 1.0 / overclocked / overclocked.
	await _boot(["crates:0", "level_up:1", "champion:2", "timer:2"])
	img = await _shot("2_late_mixed")
	_crop(img, "2_late_tower", _board(img))
	# 3. Four overclocked, zoomed.
	await _boot(["time_reload:2", "slow_motion:2", "booster:2", "auto_fire:2"])
	img = await _shot("3_four_overclocked")
	_crop(img, "3_four_overclocked_tower", _board(img))
	var b := _board(img)
	_crop(img, "3_four_overclocked_zoom", Rect2i(b.position, Vector2i(b.size.x, b.size.y / 2)), 2)
	# 4. More overclocked: the other modules.
	await _boot(["teleport:2", "swarm:2", "lucky_7:2", "anticipation:2"])
	img = await _shot("4_overclocked_more")
	_crop(img, "4_overclocked_more_tower", _board(img))
	await _boot(["gold:0", "locked_room:0", "infinite_ammo:0", "lucky_7:0"])
	img = await _shot("5_prototypes_more")
	_crop(img, "5_prototypes_more_tower", _board(img))
	# 6. The overclocked chip on the floor (and a 1.0 and a prototype beside it).
	await _boot(["booster:1"], "", 60)
	var p: Vector2 = _game.player.global_position
	_game.drop_chip("booster", -1, _game.here(), 2)
	_game.drop_chip("time_reload", -1, _game.here(), 2)
	_game.drop_chip("crates", -1, _game.here(), 1)
	await _wait(60)
	img = await _shot("6_overclocked_chip_floor")
	var at := Vector2i((root.get_canvas_transform() * p).round())
	_crop(img, "6_overclocked_chip_floor_zoom", Rect2i(at - Vector2i(220, 160), Vector2i(440, 320)), 2)
	quit()
