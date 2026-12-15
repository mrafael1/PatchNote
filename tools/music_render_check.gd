extends SceneTree
## M140: renders every loop MusicBox plays and every SoundMenus one-shot, and prints each one's
## length, render time, peak and RMS (a loop that clips or is silent shows here). With --wav=<dir>
## (a res:// or absolute folder) it also writes them as .wav files to listen to.
## godot --headless --path . -s tools/music_render_check.gd [-- --wav=res://.check/m140_wav]
## Loaded by path (load()): a -s tool cannot compile class names that need autoloads.


func _init() -> void:
	var wav_dir := ""
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--wav="):
			wav_dir = a.substr(6)
		if a.begins_with("--only="):
			only = a.substr(7)
	if wav_dir != "":
		DirAccess.make_dir_recursive_absolute(wav_dir)
	var box: GDScript = load("res://systems/music_box.gd")
	var kit: GDScript = load("res://systems/sound_kit.gd")
	var menus: GDScript = load("res://systems/sound_menus.gd")
	var keys: Array = (menus.get("TRACKS") as Dictionary).keys()
	for st: Dictionary in menus.get("STAGES"):
		keys.append("stage_" + String(st["id"]))
		keys.append("stage_%s_fight" % st["id"])
	for key: String in keys:
		if only != "" and key != only:
			continue
		var t0 := Time.get_ticks_msec()
		var s: PackedFloat32Array = box.call("render", key)
		var ms := Time.get_ticks_msec() - t0
		var w: AudioStreamWAV = kit.call("wav", s, true)
		var st: Dictionary = kit.call("stats", w)
		print("[music] %-22s %5.1f s  render %5d ms  peak %.2f  rms %.3f  db %s" % [key, st.seconds, ms, st.peak, st.rms, box.call("loop_db", key)])
		if wav_dir != "":
			w.save_to_wav(wav_dir.path_join(key + ".wav"))
	for key: StringName in (menus.get("SOUNDS") as Dictionary):
		var w: AudioStreamWAV = kit.call("wav", kit.call("render", key))
		var st: Dictionary = kit.call("stats", w)
		if st.peak < 0.01 or st.peak > 0.99:
			print("[sound] %s peak %.3f (check)" % [key, st.peak])
		if wav_dir != "":
			w.save_to_wav(wav_dir.path_join(String(key) + ".wav"))
	print("[sound] %d one-shots rendered" % (menus.get("SOUNDS") as Dictionary).size())
	quit()
