extends SceneTree
## M91 (module widgets by state, first batch: Teleport, Champion, Locked room): one sheet, a row a
## module, a column a state (V0.1, 1.0, OVERCLOCKED), 4x. Draws the widgets only: no scene, no save.
##
##   godot --headless --path . -s tools/card_m91_shots.gd -- [out.png]
##
## Default out: res://.check/m91/sheet_x4.png
## (The art scripts are loaded at run time: the autoloads they read do not exist when a -s script compiles.)

const IDS: Array[String] = ["teleport", "champion", "locked_room"]
const LIVE := {"teleport": {"charges": 2, "held": 1, "side": 0}, "champion": {"hp": 0.6, "stars": 1}, "locked_room": {"open": false, "cache": true}}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var out := "res://.check/m91/sheet_x4.png"
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			out = a
	var card: Script = load("res://systems/skins/art/kit_card.gd")
	var ww := int(card.get("WW"))
	var wh := int(card.get("WH"))
	var w := ww + 8
	var h := wh + 8
	var sheet := Image.create(w * 3, h * IDS.size(), false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.05, 0.1, 0.13))
	for j in IDS.size():
		for st in 3:
			var b: Object = card.call("widget", IDS[j], (LIVE[IDS[j]] as Dictionary).duplicate(), 0.0, st)
			var img: Image = b.get("img")
			sheet.blend_rect(img, Rect2i(0, 0, img.get_width(), img.get_height()), Vector2i(st * w + 4 - (img.get_width() - ww) / 2, j * h + 4 - (img.get_height() - wh) / 2))
	sheet.resize(sheet.get_width() * 4, sheet.get_height() * 4, Image.INTERPOLATE_NEAREST)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out.get_base_dir()))
	print("saved ", out, " err ", sheet.save_png(out))
	quit()
