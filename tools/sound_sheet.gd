extends SceneTree
## M72: the card run's sounds on paper, for whoever cannot listen (and an audition for whoever
## can). Writes every SoundKit sound to <out>/wav/<key>.wav, <out>/sounds.md (key, seconds,
## peak, RMS, the moment it plays, its design) and <out>/sheet.png (a contact sheet: each
## sound's waveform, and under it a strip whose brightness is how fast the wave crosses zero,
## a rough pitch-over-time). With --play it then plays them all in order, a label printed for
## each. A hard timer quits the tool whatever happens.
##
##   godot --headless --path . -s tools/sound_sheet.gd -- [out_dir]
##   godot --path . -s tools/sound_sheet.gd -- --play [--only=key,key]
##
## Never opens the save.

const HARD_QUIT := 240.0
const COLS := 6
const CELL := Vector2i(300, 78)
var _dir := "res://.check/m72"
var _play := false
var _only: Array = []


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[sound_sheet] hard quit")
		quit(1))
	_run.call_deferred()


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a == "--play":
			_play = true
		elif a.begins_with("--only="):
			_only = Array(a.trim_prefix("--only=").split(","))
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir + "/wav"))
	var kit: GDScript = load("res://systems/sound_kit.gd")
	var art: GDScript = load("res://systems/skins/art/kit_art.gd")
	var streams: Dictionary = kit.call(&"build", true)
	var first_ms: float = kit.get(&"last_build_ms")
	kit.call(&"build", true)
	print("[sound_sheet] %d sounds, synthesis %.1f ms (again: %.1f ms)" % [streams.size(), first_ms, float(kit.get(&"last_build_ms"))])
	var specs: Dictionary = kit.get(&"CARD")
	var keys: Array = streams.keys()
	var md := "# M72: the Game Card run's sounds\n\n%d sounds, %d Hz mono 16 bit, synthesized in %.0f ms.\n\n| key | s | peak | RMS | bus | dB | gap ms | plays when | design |\n|---|---|---|---|---|---|---|---|---|\n" % [
			streams.size(), int(kit.get(&"RATE")), first_ms]
	var rows := ceili(float(keys.size()) / COLS)
	var sheet: RefCounted = load("res://systems/skins/art/kit_buf.gd").new(COLS * CELL.x, rows * CELL.y)
	var ink: Color = art.call(&"c", "ink", 0)
	var line: Color = art.call(&"c", "mint", 3)
	var hot: Color = art.call(&"c", "red", 3)
	var dim: Color = art.call(&"c", "ink", 2)
	var gold: Color = art.call(&"c", "gold", 4)
	sheet.call(&"rect", 0, 0, COLS * CELL.x, rows * CELL.y, ink)
	var total := 0.0
	for n in keys.size():
		var key: StringName = keys[n]
		var stream: AudioStreamWAV = streams[key]
		var spec: Dictionary = specs[key]
		var st: Dictionary = kit.call(&"stats", stream)
		total += float(st["seconds"])
		stream.save_to_wav(ProjectSettings.globalize_path("%s/wav/%s.wav" % [_dir, key]))
		md += "| %s | %.3f | %.2f | %.3f | %s | %.0f | %d | %s | %s |\n" % [key, st["seconds"], st["peak"], st["rms"],
				spec["bus"], spec["db"], spec["gap"], spec["when"], spec["desc"]]
		# The cell: the waveform (min / max a column) between two rails at full scale.
		var s: PackedFloat32Array = kit.call(&"samples_of", stream)
		var at := Vector2i((n % COLS) * CELL.x, (n / COLS) * CELL.y)
		var w := CELL.x - 8
		var mid := at.y + 38
		sheet.call(&"rect", at.x + 4, mid - 25, w, 1, dim)
		sheet.call(&"rect", at.x + 4, mid + 25, w, 1, dim)
		# One second is the cell's width; a longer sound is squeezed to fit.
		var span := maxf(1.0, float(st["seconds"]))
		var per := int(span * int(kit.get(&"RATE")) / w)
		for x in w:
			var lo := 0.0
			var hi := 0.0
			var cross := 0
			var a := x * per
			if a >= s.size():
				break
			for i in range(a, mini(a + per, s.size())):
				lo = minf(lo, s[i])
				hi = maxf(hi, s[i])
				if i > 0 and (s[i] >= 0.0) != (s[i - 1] >= 0.0):
					cross += 1
			var clipped := hi >= 0.999 or lo <= -0.999
			sheet.call(&"rect", at.x + 4 + x, mid - roundi(hi * 25.0), 1, maxi(1, roundi((hi - lo) * 25.0)), hot if clipped else line)
			var bright := clampf(float(cross) / per * 4.0, 0.0, 1.0)
			sheet.call(&"rect", at.x + 4 + x, at.y + 68, 1, 5, dim.lerp(gold, bright))
		art.call(&"text", sheet, String(key).to_upper().replace("_", " "), at.x + 4, at.y + 2, gold)
		art.call(&"text", sheet, "%.2fS P%.2f" % [st["seconds"], st["peak"]], at.x + 190, at.y + 2, line)
	md += "\nTotal: %.1f s of sound.\n" % total
	var f := FileAccess.open(_dir + "/sounds.md", FileAccess.WRITE)
	f.store_string(md)
	f.close()
	var png := "%s/sheet.png" % _dir
	print("[sound_sheet] %s (%d), %s/sounds.md, %s/wav/*.wav, %.1f s in all" % [png, (sheet.get(&"img") as Image).save_png(png), _dir, _dir, total])
	if _play:
		AudioBuses.ensure()
		var player := AudioStreamPlayer.new()
		root.add_child(player)
		for key: StringName in keys:
			if not _only.is_empty() and String(key) not in _only:
				continue
			var spec: Dictionary = specs[key]
			print("[sound_sheet] %-20s %s" % [key, spec["when"]])
			player.stream = streams[key]
			player.volume_db = float(spec["db"])
			player.play()
			await create_timer(maxf(0.55, float(spec["d"]) * (2.0 if key in kit.get(&"LOOPS") else 1.0) + 0.4)).timeout
			player.stop()
	print("[sound_sheet] done")
	quit()
