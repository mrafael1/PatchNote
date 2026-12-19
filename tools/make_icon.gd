extends SceneTree
## Mobile Port Phase 2: draws the Android app icons with the game's art kit and saves them in
## res://boot/ beside the splash (an export preset's launcher icons must be image files: this tool is
## their source, art drawn in GDScript; the lint's exempt boot images). SYSOP, the title's mascot
## (KitSysop.body, the boot screen's own), ink-outlined, scaled in whole pixels:
##   boot/icon.png     192 x 192  the main launcher icon: SYSOP on the kit's ink, a mint rim
##   boot/icon_fg.png  432 x 432  the adaptive icon's foreground: SYSOP alone, inside the safe zone
##                                (the middle 264 px: a launcher masks the rest)
##   boot/icon_bg.png  432 x 432  the adaptive icon's background: the kit's ink
## Re-run it after a change to the art, then `--import`:
##   godot --headless --path . -s tools/make_icon.gd

const DIR := "res://boot/"


func _initialize() -> void:
	# No class names here: a tool script compiles before the autoloads.
	var kit_art: GDScript = load("res://systems/skins/art/kit_art.gd")
	var sysop: Object = (load("res://systems/skins/art/kit_sysop.gd") as GDScript).call(&"body", "happy", "", 0, 0, true, 0)
	var ink: Color = kit_art.call(&"ink")
	var mint: Color = kit_art.call(&"c", "mint", 3)
	var art: Image = (sysop.call(&"outlined", ink) as Object).get(&"img")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var ok := true
	# The main icon: the ink, a 6 px mint rim inside a 6 px ink edge, SYSOP as big as whole pixels fit.
	var main := Image.create(192, 192, false, Image.FORMAT_RGBA8)
	main.fill(mint)
	main.fill_rect(Rect2i(0, 0, 192, 192).grow(-6), ink)
	_stamp(main, art, 150)
	ok = _save(main, "icon.png") and ok
	var fg := Image.create(432, 432, false, Image.FORMAT_RGBA8)
	fg.fill(Color(1, 1, 1, 0))
	_stamp(fg, art, 240)
	ok = _save(fg, "icon_fg.png") and ok
	var bg := Image.create(432, 432, false, Image.FORMAT_RGBA8)
	bg.fill(ink)
	ok = _save(bg, "icon_bg.png") and ok
	quit(0 if ok else 1)


## `art` in the middle of `on`, at the biggest whole scale that keeps it inside `fit` px (nearest).
func _stamp(on: Image, art: Image, fit: int) -> void:
	var s := maxi(1, mini(fit / art.get_width(), fit / art.get_height()))
	var big := art.duplicate() as Image
	big.convert(Image.FORMAT_RGBA8)
	big.resize(art.get_width() * s, art.get_height() * s, Image.INTERPOLATE_NEAREST)
	var at := (on.get_size() - big.get_size()) / 2
	on.blend_rect(big, Rect2i(Vector2i.ZERO, big.get_size()), at)


func _save(img: Image, name: String) -> bool:
	var err := img.save_png(DIR + name)
	print("make_icon: %s%s %dx%d (%s)" % [DIR, name, img.get_width(), img.get_height(), error_string(err)])
	return err == OK
