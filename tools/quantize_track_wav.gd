extends SceneTree
## M138.1: renders QUANTIZE's track (QuantizeTrack.render_mix: the steps of a snapped fight at the CLOCK's
## beat, from game time 12 s = tick 20) to a WAV to listen to, and measures it: the loudest onsets
## (the kicks) found in the audio itself, their spacing (the tempo) and how far each lies from its tick.
## Headless; writes outside the game folders.
##
##   godot --headless --path . -s tools/quantize_track_wav.gd -- [out_dir] [seconds]

var _dir := "res://.check/m138_1"
var _seconds := 9.6


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_dir = args[0]
	if args.size() > 1:
		_seconds = float(args[1])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	var tr: GDScript = load("res://card/quantize_track.gd")
	var rate: int = tr.get(&"RATE")
	var period := float(root.get_node(^"Tuning").get(&"card_clock_period"))
	var t0 := 20.0 * period
	var t_ms := Time.get_ticks_msec()
	var mix: PackedFloat32Array = tr.call(&"render_mix", t0, _seconds)
	print("[track_wav] rendered %.1f s in %d ms" % [_seconds, Time.get_ticks_msec() - t_ms])
	var w: AudioStreamWAV = (load("res://systems/sound_kit.gd") as GDScript).call(&"wav", mix)
	var path := "%s/quantize_track.wav" % _dir
	print("[track_wav] %s (%d)" % [path, w.save_to_wav(ProjectSettings.globalize_path(path))])
	# Onsets: a 5 ms smoothed |x|; a rise to 3x what it was 25 ms before and above 0.25 is an onset
	# (one at most every 150 ms).
	var win := int(0.005 * rate)
	var env := PackedFloat32Array()
	env.resize(mix.size())
	var acc := 0.0
	for i in mix.size():
		acc += absf(mix[i])
		if i >= win:
			acc -= absf(mix[i - win])
		env[i] = acc / win
	var back := int(0.025 * rate)
	var onsets: Array[float] = []
	var last := -100000
	for i in range(back, env.size()):
		if env[i] > 0.25 and env[i] > 3.0 * env[i - back] + 0.02 and i - last > int(0.15 * rate):
			onsets.append(float(i) / rate)
			last = i
	var gaps: Array[float] = []
	for j in range(1, onsets.size()):
		gaps.append(onsets[j] - onsets[j - 1])
	var mean := 0.0
	for g in gaps:
		mean += g
	mean = mean / maxf(1.0, gaps.size())
	var worst := 0.0
	for o in onsets:
		var off := o - roundf(o / period) * period
		worst = maxf(worst, absf(off))
	print("[track_wav] onsets %d: %s" % [onsets.size(), str(onsets.map(func(x: float) -> String: return "%.3f" % x))])
	print("[track_wav] mean gap %.4f s -> %.2f BPM (period %.3f s = %.1f BPM); worst onset off its tick %.1f ms" % [mean, 60.0 / maxf(mean, 0.001), period, 60.0 / period, worst * 1000.0])
	quit(0)
