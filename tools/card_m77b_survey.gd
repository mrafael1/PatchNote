extends SceneTree
## M77b, the polish review: every piece side by side, for the reviewer to look at.
## `--sheets` (works headless): `cards.png` (every gun's weapon card: rank 1, rank 3, maxed at 5,
## rank 6 with its star, held, no cells; then each evolved drawing), `beats.png` (the room beats'
## words at their in-game size, on a floor tile colour: LVL UP, MAX, FUSED, EVOLVED, the reel's
## +77, the par readout, the lucky 7, the EVOLVED tab, the FUSE prompt). Without it (a real
## window, 1920x1080): the beats that can land at once (a level to rank 6 with Evolve slotted),
## the HUD row with buffs and the minimap's icons, a module offer.
##
##   godot --path . -s tools/card_m77b_survey.gd -- [out_dir] [--sheets] [--seed=N]
##
## Never opens the save (the run scene does not). A hard timer quits the tool whatever happens.

const HARD_QUIT := 180.0
var _dir := "res://.check/m77b/after"
var _seed := 7
var _game: Node


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m77b_survey] hard quit")
		quit(1))
	_run.call_deferred()


func _put(img: Image, src: Image, at: Vector2i, zoom: int) -> void:
	var c := src.duplicate() as Image
	c.resize(c.get_width() * zoom, c.get_height() * zoom, Image.INTERPOLATE_NEAREST)
	img.blend_rect(c, Rect2i(Vector2i.ZERO, c.get_size()), at)


func _cards() -> void:
	var kt: GDScript = load("res://systems/skins/art/kit_tower.gd")
	var ka: GDScript = load("res://systems/skins/art/kit_art.gd")
	var cg: GDScript = load("res://card/card_guns.gd")
	var ids: Array = []
	ids.append_array(cg.POOL)
	ids.append_array(cg.FUSED)
	var evo: Array = []
	for id: String in cg.POOL:
		evo.append(id + "@evo")
	ids.append_array(evo)
	var cw := 60
	var chh := 80
	var cols := 7
	var img := Image.create_empty(cw * cols + 8, chh * ids.size() + 8, false, Image.FORMAT_RGBA8)
	img.fill(ka.c("floor", 2))
	for r in ids.size():
		var id: String = ids[r]
		var base := id.trim_suffix("@evo")
		var tier: int = cg.tier(base)
		var mag := 6 if base in ["pistol", "revolver"] else (4 if base in ["shotgun", "launcher", "overflow_rail"] else (8 if base == "laser" else 30))
		var specs := [
			[true, 1, mag, 6, false, 5, false],    # rank 1, cells 6 (cap 5)
			[true, 3, mag / 2, 6, false, 5, false],
			[true, 5, mag, 6, true, 5, false],     # maxed at 5
			[true, 6, mag, 6, true, 6, true],      # rank 6, its star
			[false, 2, mag, 6, false, 5, false],   # held
			[true, 1, 0, 0, false, 99, false],     # no cells, empty magazine
			[true, 1, mag, 3, false, 3, false],    # Level-up prototype: 3 cells
		]
		for c in specs.size():
			var s: Array = specs[c]
			var b: Object = kt.weapon_card(id, s[0], 1, s[1], s[2], mag, false, s[3], s[4], true, s[5], s[6], tier, 4 if tier == 3 else -1)
			img.blend_rect(b.get(&"img"), Rect2i(0, 0, b.get(&"w"), b.get(&"h")), Vector2i(4 + c * cw, 4 + r * chh))
	img.resize(img.get_width() * 3, img.get_height() * 3, Image.INTERPOLATE_NEAREST)
	var path := "%s/cards.png" % _dir
	print("[m77b_survey] %s (%d)" % [path, img.save_png(path)])


func _beats() -> void:
	var ka: GDScript = load("res://systems/skins/art/kit_art.gd")
	var km: GDScript = load("res://systems/skins/art/kit_mods.gd")
	var kf: GDScript = load("res://systems/skins/art/kit_forge.gd")
	var img := Image.create_empty(420, 120, false, Image.FORMAT_RGBA8)
	img.fill(ka.c("floor", 2))
	var x := 4
	var parts: Array = []
	parts.append(km.lvl_up_text())
	parts.append(km.lvl_max_text())
	parts.append(load("res://card/level_beat.gd").word_buf("FUSED", "magenta"))
	parts.append(load("res://card/level_beat.gd").word_buf("EVOLVED", "lime"))
	parts.append((ka.text_buf("+77", ka.c("gold", 4), false, null, ka.c("orange", 1)) as Object).call(&"outlined", ka.ink()))
	parts.append(km.par_tag("0:13", "won"))
	parts.append(kf.evolved_tab())
	parts.append(kf.fuse_prompt("bit_gun", "G", true))
	for p: Object in parts:
		img.blend_rect(p.get(&"img"), Rect2i(0, 0, p.get(&"w"), p.get(&"h")), Vector2i(x, 8))
		x += int(p.get(&"w")) + 6
	img.resize(img.get_width() * 4, img.get_height() * 4, Image.INTERPOLATE_NEAREST)
	var path := "%s/beats.png" % _dir
	print("[m77b_survey] %s (%d)" % [path, img.save_png(path)])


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
	print("[m77b_survey] %s (%d)" % [path, image.save_png(path)])
	return image


func _crop(image: Image, name: String, r: Rect2i, zoom := 1) -> void:
	var part := image.get_region(r.intersection(Rect2i(Vector2i.ZERO, image.get_size())))
	if zoom > 1:
		part.resize(part.get_width() * zoom, part.get_height() * zoom, Image.INTERPOLATE_NEAREST)
	part.save_png("%s/%s.png" % [_dir, name])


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


func _live() -> void:
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	await _wait(6)
	# 1. A level to rank 6 with Evolve slotted: MAX and EVOLVED land in the same moment.
	await _boot(["level_up:2", "evolve:0"])
	var lo: Object = _game.loadout()
	lo.call(&"clear")
	lo.call(&"replace_slot", 0, &"shotgun", 5)
	lo.set(&"active", 0)
	_game.lend_magazines()
	await _real(1.5)
	(_game.card.module("level_up") as Object).call(&"level_now")
	for i in 4:
		await _real(0.15)
		var img := await _shot("live_stack_%d" % i)
		_crop(img, "live_stack_%d_zoom" % i, _player_rect(40), 2)
	await _real(1.5)
	# 2. The HUD row: hearts, bits, buffs under the hearts, the par clock, the minimap.
	await _boot(["crates:2", "timer:1", "shop:1", "mutation:1"], 60)
	var cr: Object = _game.card.module("crates")
	if cr != null:
		cr.call(&"start_buff", "feet")
		cr.call(&"start_buff", "hands")
	await _real(0.6)
	var img2 := await _shot("live_hud")
	var k: int = int(_game.k)
	var ra: Vector2i = _game.room_at
	_crop(img2, "live_hud_left", Rect2i(ra * k, Vector2i(200, 60) * k), 2)
	_crop(img2, "live_hud_right", Rect2i((ra + Vector2i(_game.art.x - ra.x - 110, 0)) * k, Vector2i(110, 70) * k), 2)


func _run() -> void:
	var sheets := false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
		elif a == "--sheets":
			sheets = true
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	if sheets:
		_cards()
		_beats()
	else:
		await _live()
	print("[m77b_survey] done")
	quit()
