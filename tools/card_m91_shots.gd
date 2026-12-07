extends SceneTree
## M91 (module widgets by state, first batch: Teleport, Champion, Locked room): one sheet, a row a
## module, a column a state (V0.1, 1.0, OVERCLOCKED), 4x. Draws the widgets only: no scene, no save.
##
##   godot --headless --path . -s tools/card_m91_shots.gd -- [out.png]
##
## Default out: res://.check/m91/sheet_x4.png
## (The art scripts are loaded at run time: the autoloads they read do not exist when a -s script compiles.)

const SHEETS := {"sheet": ["teleport", "champion", "locked_room"],
	"sheet2": ["auto_fire", "time_reload", "grapple", "slow_motion"],
	"sheet3": ["anticipation", "flask", "crates", "swarm"],
	"sheet4": ["timer", "fusion", "path", "mutation"]}
const LIVE := {"teleport": {"charges": 2, "held": 1, "side": 0}, "champion": {"hp": 0.6, "stars": 1}, "locked_room": {"open": false, "cache": true},
	"auto_fire": {"fire": true}, "time_reload": {"ammo": 6, "max": 6, "hot": 0}, "grapple": {"ready": 1.0}, "slow_motion": {"fill": 0.7, "key": "S"},
	"anticipation": {"blips": [[0.4, -0.3], [-0.5, 0.2]], "tells": 1}, "flask": {"charges": 1, "max": 0, "kills": 0.4},
	"crates": {"left": 1, "ang": 0.6}, "swarm": {"n": 12, "extra": 4},
	"timer": {"txt": "0:12", "on": true, "ticks": 8, "streak": 2}, "fusion": {"guns": ["pistol", "shotgun"], "ok": [true, true], "ready": true, "result": "", "calm": true},
	"path": {}, "mutation": {"rule": "", "burst": true, "core": 2, "core_every": 3}}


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
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out.get_base_dir()))
	for name: String in SHEETS:
		var ids: Array = SHEETS[name]
		var sheet := Image.create(w * 3, h * ids.size(), false, Image.FORMAT_RGBA8)
		sheet.fill(Color(0.05, 0.1, 0.13))
		for j in ids.size():
			for st in 3:
				var d: Dictionary = (LIVE[ids[j]] as Dictionary).duplicate()
				if ids[j] == "flask":
					d["max"] = 1 if st == 0 else 2
					d["shield"] = 0.6 if st == 2 else 0.0
				var b: Object = card.call("widget", ids[j], d, 0.0, st)
				var img: Image = b.get("img")
				sheet.blend_rect(img, Rect2i(0, 0, img.get_width(), img.get_height()), Vector2i(st * w + 4 - (img.get_width() - ww) / 2, j * h + 4 - (img.get_height() - wh) / 2))
		sheet.resize(sheet.get_width() * 4, sheet.get_height() * 4, Image.INTERPOLATE_NEAREST)
		var path := out.get_base_dir().path_join(name + "_x4.png")
		print("saved ", path, " err ", sheet.save_png(path))
	quit()
