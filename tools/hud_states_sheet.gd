extends SceneTree
## Every module's tower widget and bay chip at each state (PROTOTYPE, 1.0, OVERCLOCKED), each as
## a PNG at 3x (in .check/hud_states, gitignored), plus one self-contained HTML gallery (the
## owner asked for it, 2026-12-04) written beside them and to docs/hud_states.html (tracked). Each module
## is slotted alone in bay 0 of a fresh card run, so its widget shows its real starting readout.
##
##   godot --path . -s tools/hud_states_sheet.gd -- [out_dir]
##
## Never opens the save (the run scene does not). A hard timer quits the tool whatever happens.

const HARD_QUIT := 240.0
const ZOOM := 3
var _dir := "res://.check/hud_states"
var _game: Node


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[hud_states] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _save(buf: Object, name: String) -> void:
	var img: Image = (buf.call(&"texture") as ImageTexture).get_image()
	img.resize(img.get_width() * ZOOM, img.get_height() * ZOOM, Image.INTERPOLATE_NEAREST)
	img.save_png("%s/%s.png" % [_dir, name])


## index.html: one self-contained page (every PNG inlined as base64, so it can live in git
## without image files; the pixel-skin lint forbids PNGs outside .check/).
func _write_html(index: Array) -> void:
	var names := ["PROTOTYPE", "1.0", "OVERCLOCKED"]
	var rows := PackedStringArray()
	for row: Dictionary in index:
		var cells := ""
		for i in 3:
			var base: String = row["states"][i]
			cells += "<td><div class=\"pair\"><img src=\"%s\"><img src=\"%s\"></div></td>" % [
				_data_uri(base + "_w"), _data_uri(base + "_c")]
		rows.append("<tr><th><div class=\"id\">%s</div><div class=\"tag\">%s</div></th>%s</tr>" % [
			String(row["id"]).replace("_", " ").to_upper(), String(row["tag"]).to_upper(), cells])
	var html := """<!DOCTYPE html><html><head><meta charset="utf-8"><title>Patch Notes: module HUD states</title>
<style>
body{background:#0b0912;color:#e8dcc0;font-family:Consolas,monospace;margin:24px}
h1{font-size:20px;margin:0 0 4px} p{color:#9a8fa8;margin:0 0 16px;font-size:13px}
table{border-collapse:collapse} th,td{padding:10px 14px;border-bottom:1px solid #2a2438;vertical-align:middle}
thead th{position:sticky;top:0;background:#0b0912;font-size:13px;color:#9a8fa8}
th .id{font-size:14px} th .tag{font-size:11px;color:#9a8fa8;margin-top:4px}
.pair{display:flex;gap:10px;align-items:center}
img{image-rendering:pixelated;background:#0f3a33}
input{background:#1a1626;color:#e8dcc0;border:1px solid #3a3450;padding:6px 10px;margin-bottom:12px;font-family:inherit}
</style></head><body>
<h1>Module HUD states</h1>
<p>Each module's tower widget and bay chip, drawn by the game's own art code (KitCard) at 3x, slotted alone at the start of a run. %d modules, 3 states each. Regenerate: <code>godot --headless --path . -s tools/hud_states_sheet.gd</code> (PNGs to .check/hud_states, this page to docs/hud_states.html)</p>
<input placeholder="filter modules..." oninput="for(const r of document.querySelectorAll('tbody tr'))r.style.display=r.textContent.toLowerCase().includes(this.value.toLowerCase())?'':'none'">
<table><thead><tr><th>Module</th><th>%s</th><th>%s</th><th>%s</th></tr></thead><tbody>
%s
</tbody></table></body></html>
""" % [index.size(), names[0], names[1], names[2], "\n".join(rows)]
	for path: String in ["%s/index.html" % _dir, "res://docs/hud_states.html"]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
		var h := FileAccess.open(path, FileAccess.WRITE)
		h.store_string(html)
		h.close()


func _data_uri(name: String) -> String:
	var bytes := FileAccess.get_file_as_bytes("%s/%s.png" % [_dir, name])
	return "data:image/png;base64," + Marshalls.raw_to_base64(bytes)


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	root.get_node("RunState").call(&"clear_pauses")
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = 7
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(10)
	root.get_node("RunState").invincible = true
	await _wait(20)
	var mods: GDScript = load("res://card/card_modules.gd")
	var kit: GDScript = load("res://systems/skins/art/kit_card.gd")
	var card: Object = _game.get(&"card")
	for i in 4:
		card.call(&"eject", i)
	await _wait(5)
	var index: Array = []
	for id: String in mods.call(&"ids"):
		var row := {"id": id, "tag": String(mods.call(&"tag_of", id)), "states": []}
		for st in 3:
			card.call(&"slot_in", id, 0, st)
			await _wait(3)
			var m: Object = card.call(&"module", id)
			var s: Dictionary = m.call(&"widget_state") if m != null else {}
			var base := "%s_%d" % [id, st]
			_save(kit.call(&"widget", id, s, 0.0, st, false), base + "_w")
			_save(kit.call(&"chip", id, row["tag"], st), base + "_c")
			(row["states"] as Array).append(base)
			card.call(&"eject", 0)
			await _wait(3)
		index.append(row)
		print("[hud_states] %s" % id)
	var f := FileAccess.open("%s/index.json" % _dir, FileAccess.WRITE)
	f.store_string(JSON.stringify(index))
	f.close()
	_write_html(index)
	print("[hud_states] done %d modules" % index.size())
	quit(0)
