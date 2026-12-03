extends SceneTree
## M77c: the prototype chip beside the v14 mockup's (modules4.html, `protoCanvas`), for the
## builder to look at (works headless). One row per module (Time-reload, Booster, Slow motion,
## Gold, Level-up): the mockup's chip (when `--mock=<png>` gives a render of it: the 24 x 28
## outlined chips at (4 + i * 36, 404), as tools/.. scratch HTML draws them), the game's chip as
## the floor and the offer draw it (outlined), both at 8x; then at 4x the chip in its tower bay,
## on the mascot's stand, and at 1x as they show on screen.
##
##   godot --headless --path . -s tools/card_m77c_chip.gd -- [out.png] [--mock=<mockup.png>]

const IDS: Array[String] = ["time_reload", "booster", "slow_motion", "gold", "level_up"]


func _initialize() -> void:
	_run.call_deferred()


func _put(img: Image, src: Image, at: Vector2i, zoom: int) -> void:
	var c := src.duplicate() as Image
	if c.get_format() != img.get_format():
		c.convert(img.get_format())
	c.resize(c.get_width() * zoom, c.get_height() * zoom, Image.INTERPOLATE_NEAREST)
	img.blend_rect(c, Rect2i(Vector2i.ZERO, c.get_size()), at)


func _run() -> void:
	var out := "res://.check/m77c/chip/sheet.png"
	var mock: Image = null
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mock="):
			mock = Image.load_from_file(a.trim_prefix("--mock="))
		elif not a.begins_with("--"):
			out = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out.get_base_dir()))
	var kc: GDScript = load("res://systems/skins/art/kit_card.gd")
	var ka: GDScript = load("res://systems/skins/art/kit_art.gd")
	var cm: GDScript = load("res://card/card_modules.gd")
	var rh := 236
	var img := Image.create_empty(1000, rh * IDS.size() + 8, false, Image.FORMAT_RGBA8)
	img.fill(ka.c("ink", 1))
	for r in IDS.size():
		var id := IDS[r]
		var tag: String = cm.tag_of(id)
		var y := 4 + r * rh
		if mock != null:
			_put(img, mock.get_region(Rect2i(4 + r * 36, 404, 24, 28)), Vector2i(4, y), 8)
		var chip: Object = (kc.chip(id, tag, 0) as Object).call(&"outlined", ka.ink())
		_put(img, chip.get(&"img"), Vector2i(212, y), 8)
		_put(img, (kc.bay_with_chip(id, tag, r + 1, 0, "", false, 0) as Object).get(&"img"), Vector2i(424, y), 4)
		_put(img, (kc.offered_chip(id, tag, 0) as Object).get(&"img"), Vector2i(570, y), 4)
		if mock != null:
			_put(img, mock.get_region(Rect2i(4 + r * 36, 404, 24, 28)), Vector2i(720, y), 1)
			_put(img, mock.get_region(Rect2i(4 + r * 36, 404, 24, 28)), Vector2i(760, y), 2)
		_put(img, chip.get(&"img"), Vector2i(720, y + 60), 1)
		_put(img, chip.get(&"img"), Vector2i(760, y + 60), 2)
	print("[m77c_chip] %s (%d)" % [out, img.save_png(out)])
	quit(0)
