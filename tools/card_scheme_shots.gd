extends SceneTree
## M117.5: a contact sheet of every module's hover plate (the "scheme": InstallFx.plate_buf), for
## the builder to look at. Pure images, so it runs headless:
##
##   godot --headless --path . -s tools/card_scheme_shots.gd -- [out_dir]
##
## One sheet (scheme.png): a row per module (all of CardModules, sorted), its plate whole (frame 2)
## with no state, V0.1, 1.0 and OC, scaled x4 on a grey ground; a red mark at the row's left when
## anything is drawn on the row above the plate's bottom ink. A second sheet (icons.png): every
## module's chip in its three states, x6, and each icon's window margins in the log. Never opens the save.

const SCALE := 4
const GAP := 6
var _dir := "res://.check/m117_5"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and not args[0].begins_with("--"):
		_dir = args[0]
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	var fx: GDScript = load("res://card/install_fx.gd")
	var mods: GDScript = load("res://card/card_modules.gd")
	var ids: Array = mods.ids()
	var states := [-1, 0, 1, 2]
	var plates := []
	var col_w := [0, 0, 0, 0]
	for id: String in ids:
		var row := []
		for s in states.size():
			var b: RefCounted = fx.plate_buf(id, 2, false, states[s])
			row.append(b.img)
			col_w[s] = maxi(col_w[s], (b.img as Image).get_width())
		plates.append(row)
	var cell_h := 32 + GAP
	var total_w := GAP + 4
	for cw: int in col_w:
		total_w += cw + GAP
	var sheet := Image.create_empty(total_w, GAP + cell_h * ids.size(), false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.42, 0.42, 0.45))
	var bad := 0
	for r in plates.size():
		var y := GAP + r * cell_h
		var x := GAP + 4
		for s in states.size():
			var im: Image = plates[r][s]
			sheet.blend_rect(im, Rect2i(0, 0, im.get_width(), im.get_height()), Vector2i(x, y))
			for i in range(1, im.get_width() - 1):
				if _drawn(im, i, im.get_height() - 2):
					sheet.fill_rect(Rect2i(1, y + 27, 3, 4), Color(1, 0, 0))
					bad += 1
					break
			x += col_w[s] + GAP
	sheet.resize(sheet.get_width() * SCALE, sheet.get_height() * SCALE, Image.INTERPOLATE_NEAREST)
	var path := "%s/scheme.png" % _dir
	print("[scheme_shots] %s (%d) %dx%d, %d plates touch the row above the bottom ink" % [path, sheet.save_png(path), sheet.get_width(), sheet.get_height(), bad])
	# M117.6: the Infinite ammo chip icon alone at x8 (the owner's "glasses" icon).
	var kc: GDScript = load("res://systems/skins/art/kit_card.gd")
	var inf: Image = (kc.icon("infinite_ammo", "CONTROL").img as Image).duplicate()
	inf.resize(128, 128, Image.INTERPOLATE_NEAREST)
	inf.save_png("%s/inf_icon.png" % _dir)
	_icons(ids)
	quit(0)


## icons.png: every module's chip (V0.1, 1.0, OC), seven to a row, x6, the icon's window margins
## printed to the log (left right top bottom; the window is cols 0..15, rows 0..14).
func _icons(ids: Array) -> void:
	var kc: GDScript = load("res://systems/skins/art/kit_card.gd")
	var mods: GDScript = load("res://card/card_modules.gd")
	var cw := (22 + 2) * 3 + 6
	var chh := 26 + 6
	var cols := 7
	var sheet := Image.create_empty(cols * cw + 6, ceili(ids.size() / float(cols)) * chh + 6, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.42, 0.42, 0.45))
	for n in ids.size():
		var id: String = ids[n]
		for st in 3:
			var c: Image = kc.chip(id, mods.tag_of(id), st).img
			sheet.blend_rect(c, Rect2i(0, 0, c.get_width(), c.get_height()), Vector2i(6 + (n % cols) * cw + st * 24, 6 + (n / cols) * chh))
		var r: Rect2i = kc.icon(id, mods.tag_of(id)).img.get_used_rect()
		print("[scheme_shots] icon %-14s L%d R%d T%d B%d" % [id, r.position.x, 15 - (r.end.x - 1), r.position.y, 14 - (r.end.y - 1)])
	sheet.resize(sheet.get_width() * 6, sheet.get_height() * 6, Image.INTERPOLATE_NEAREST)
	var path := "%s/icons.png" % _dir
	print("[scheme_shots] %s (%d) %dx%d" % [path, sheet.save_png(path), sheet.get_width(), sheet.get_height()])


## True when the plate's row `j` at `i` differs from its plain ground (the dark fill and its scan line).
func _drawn(im: Image, i: int, j: int) -> bool:
	if i < 4:
		return false
	var ground := im.get_pixel(im.get_width() - 3, j)
	return not im.get_pixel(i, j).is_equal_approx(ground)
