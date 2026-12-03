extends SceneTree
## M71c.1: a contact sheet of the held guns (every weapon, 16 directions, x6), for the builder.
##   godot --headless --path . -s tools/card_gun_strip.gd -- [out.png]
func _initialize() -> void:
	var out := "res://.check/m71c_1/gun_sheet.png"
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			out = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out.get_base_dir()))
	var guns: GDScript = load("res://systems/skins/art/kit_guns.gd")
	var art: GDScript = load("res://systems/skins/art/kit_art.gd")
	var kinds: Array = guns.HELD.keys()
	var cell := 36
	var img := Image.create(cell * 16, cell * kinds.size() + 40, false, Image.FORMAT_RGBA8)
	img.fill(art.c("floor", 2))
	for j in kinds.size():
		for i in 16:
			var h: Dictionary = guns.held(kinds[j], i)
			var b: Image = h["buf"].img
			var grip: Vector2i = h["grip"]
			img.blend_rect(b, Rect2i(0, 0, b.get_width(), b.get_height()), Vector2i(i * cell + cell / 2 - grip.x, j * cell + cell / 2 - grip.y))
	var x := 2
	for k: String in kinds:
		var big: Image = guns.big(k).img
		img.blend_rect(big, Rect2i(0, 0, big.get_width(), big.get_height()), Vector2i(x, cell * kinds.size() + 4))
		x += big.get_width() + 6
	img.resize(img.get_width() * 4, img.get_height() * 4, Image.INTERPOLATE_NEAREST)
	print("[gun_strip] ", out, " ", img.save_png(out))
	quit()
