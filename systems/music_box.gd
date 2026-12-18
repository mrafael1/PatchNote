class_name MusicBox
extends Node
## M140 (mockup v48, owner 2026-12-15: "ambient sounds are really good"): the loops. The title and the
## hub each have a theme (the Music bus) and a room tone under it (the Ambience bus); each stage has a
## loop (its bed, a calm layer and its dots) and a fight layer of the same length, both on Ambience.
## The fight layer starts with the calm one, silent, and fades in (FIGHT_IN) while a room's enemies
## live, out (FIGHT_OUT) once it is clear; a boss and a snapped QUANTIZE (its own track) mute it.
## Loops are rendered in code from SoundMenus' data with SoundKit's synth (no audio file), on the
## a thread, once a process each; a slot asked for before its loop is ready starts when it is.
## A big sting (Sound) ducks everything here DUCK_DB for SoundKit.DUCK_MS. Under a tool run (Sound's
## `silent`) nothing is rendered nor played; the bookkeeping (`now`) still runs. Presentation only:
## the noise comes from generators seeded by the loop's key, never from a RunState stream.

const RATE := SoundKit.RATE
const FADE := 0.8           ## a slot's fade in / out, seconds (title / hub / stage changes)
const FIGHT_IN := 0.6
const FIGHT_OUT := 2.0
const DUCK_DB := -7.0
## M140 (owner: "music was a bit low"): every loop 3 dB over the mockup's (title / hub then sit about
## 1 dB under the card sounds' median, the stage beds a few dB lower: they stay behind the play).
const LOOP_GAIN_DB := 3.0
const SLOTS: Array[String] = ["music", "room", "calm", "fight", "elite", "boss"]
## M161 (mockup v61): the M159 stages that have loops of their own (the others play their slot's).
const VARIANTS: Array[String] = ["psu", "bin", "sandbox", "cloud"]
const BOSS_OUT := 2.0

static var main: MusicBox
static var _cache := {}      ## loop key -> AudioStreamWAV
static var _queue: Array = []    ## loop keys waiting for the thread, in order
static var _busy := ""           ## the loop the thread renders now
static var _thread: Thread

var silent := Sound.silent_for(OS.get_cmdline_args(), OS.get_cmdline_user_args())
var now := {}                ## slot -> loop key playing (or waiting to)
var _players := {}           ## slot -> AudioStreamPlayer
var _gain := {}              ## slot -> linear 0..1 now
var _target := {}            ## slot -> linear target
var _rate := {}              ## slot -> gain per second toward the target
var _db := {}                ## slot -> the loop's own volume, dB
var _duck_until := 0
var _fight_at := -1          ## msec the fight layer's fade-in starts (the calm loop's next beat), -1 none


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	main = self
	AudioBuses.ensure()
	if not silent:   # the first screens' loops, in the order a fresh boot needs them
		for key: String in ["title_room", "title", "hub_room", "hub", "stage_boot", "stage_boot_fight"]:
			request(key)
	for s: String in SLOTS:
		var p := AudioStreamPlayer.new()
		p.name = "Loop_%s" % s
		p.bus = AudioBuses.MUSIC if s == "music" else AudioBuses.AMBIENCE
		add_child(p)
		_players[s] = p
		_gain[s] = 0.0
		_target[s] = 0.0
		_rate[s] = 1.0 / FADE
		_db[s] = -80.0


func _exit_tree() -> void:
	if main == self:
		main = null
	if _thread != null:   # a quit mid-render waits for it (a thread left running crashes the exit)
		var samples: PackedFloat32Array = _thread.wait_to_finish()
		_cache[_busy] = SoundKit.wav(samples, true)
		_thread = null
		_busy = ""


static func duck_all() -> void:
	if main != null and is_instance_valid(main):
		main._duck_until = Time.get_ticks_msec() + SoundKit.DUCK_MS


# --- what plays ------------------------------------------------------------------------------------

## The title ("title") or the hub ("hub"): its theme and its room tone; the stage's loops fade out.
func screen(track: String) -> void:
	_point("music", track, FADE)
	_point("room", track + "_room", FADE)
	_point("calm", "", FADE)
	_point("fight", "", FADE)
	_point("elite", "", FADE)
	_point("boss", "", FADE)


## A stage's loops by its biome (StageGen's: "boot", "" the board, "heap" ... "source"); the themes
## fade out. The fight layer starts silent (fight()).
## M161: `variant` (Stage.variant) picks an M159 stage's own loops; its elite layer starts silent too
## (elite()), its boss loop when the boss does (boss()).
func stage(biome: String, variant := "") -> void:
	var id := stage_id(biome, variant)
	_point("music", "", FADE)
	_point("room", "", FADE)
	if now.get("calm", "") != "stage_" + id:
		_point("calm", "stage_" + id, FADE)
		_point("fight", "stage_%s_fight" % id, 0.0, 0.0)
		_point("elite", "stage_%s_elite" % id if _stage_of("stage_" + id).has("elite") else "", 0.0, 0.0)
		_point("boss", "", FADE)
		if not silent and _stage_of("stage_" + id).has("boss"):
			request("stage_%s_boss" % id)   # rendered ahead: the boss door is rooms away


## M161: the elite layer in while the stage's elite lives (a stage without one: nothing).
func elite(on: bool) -> void:
	if now.get("elite", "") == "":
		return
	var t := 1.0 if on else 0.0
	if not is_equal_approx(float(_target["elite"]), t):
		_target["elite"] = t
		_rate["elite"] = 1.0 / (FIGHT_IN if on else FIGHT_OUT)


## M161: the stage's boss loop while its boss lives: the calm loop and its layers give way to it and
## come back when it dies. False when the stage has none (the caller keeps the boss pulse).
func boss(on: bool) -> bool:
	var key := String(now.get("calm", "")) + "_boss"
	if _stage_of(key).is_empty() or not _stage_of(key).has("boss"):
		return false
	if on == (String(now.get("boss", "")) == key):
		return true
	_point("boss", key if on else "", FADE if on else BOSS_OUT)
	_target["calm"] = 0.0 if on else 1.0
	_rate["calm"] = 1.0 / (FADE if on else BOSS_OUT)
	return true


## The fight layer in (a room's enemies live) or out.
## It comes in on the beat (the mockup's default): the fade waits for the calm loop's next quarter note.
func fight(on: bool) -> void:
	if now.get("fight", "") == "":
		return
	if on:
		if _fight_at < 0 and not is_equal_approx(float(_target["fight"]), 1.0):
			_fight_at = Time.get_ticks_msec() + int(_to_beat() * 1000.0)
		return
	_fight_at = -1
	if not is_equal_approx(float(_target["fight"]), 0.0):
		_target["fight"] = 0.0
		_rate["fight"] = 1.0 / FIGHT_OUT


## Seconds to the calm loop's next beat (60 / bpm); 0 when it is not playing.
func _to_beat() -> float:
	var calm: AudioStreamPlayer = _players["calm"]
	var st := _stage_of(String(now.get("fight", "")))
	if not calm.playing or st.is_empty():
		return 0.0
	var beat := 60.0 / float(st["bpm"])
	return fposmod(beat - fposmod(calm.get_playback_position(), beat), beat)


## Everything fades out over `seconds` (PLAY's dive: the title's 1.5 s).
func stop(seconds := FADE) -> void:
	for s: String in SLOTS:
		_point(s, "", seconds)


static func stage_id(biome: String, variant := "") -> String:
	if variant in VARIANTS:
		return variant
	match biome:
		"boot", "heap", "kernel", "raster", "network", "source":
			return biome
	return "board"


## Points `slot` at loop `key` ("" none): the old one fades out over `fade`, then the new one fades
## in to `gain`.
func _point(slot: String, key: String, fade: float, gain := 1.0) -> void:
	if slot == "fight":
		_fight_at = -1
	if String(now.get(slot, "")) == key:
		_target[slot] = gain if key != "" else 0.0
		return
	now[slot] = key
	_target[slot] = 0.0
	_rate[slot] = 1.0 / maxf(fade, 0.01)
	if key == "":
		return
	if not silent and not OS.has_environment("MB_OFF"):
		request(key)
	_players[slot].set_meta(&"next", key)
	_players[slot].set_meta(&"next_gain", gain)


func _process(delta: float) -> void:
	_adopt()
	if _fight_at >= 0 and Time.get_ticks_msec() >= _fight_at:
		_fight_at = -1
		_target["fight"] = 1.0
		_rate["fight"] = 1.0 / FIGHT_IN
	var duck := DUCK_DB if Time.get_ticks_msec() < _duck_until else 0.0
	for s: String in SLOTS:
		var p: AudioStreamPlayer = _players[s]
		var g := float(_gain[s])
		var t := float(_target[s])
		g = move_toward(g, t, float(_rate[s]) * delta)
		_gain[s] = g
		# The old loop has faded out: the next one starts (once it is rendered).
		if p.has_meta(&"next") and g <= 0.0:
			var key := String(p.get_meta(&"next"))
			if _cache.has(key):
				p.remove_meta(&"next")
				p.stop()
				p.stream = _cache[key]
				_db[s] = loop_db(key)
				_target[s] = float(p.get_meta(&"next_gain", 1.0))
				_rate[s] = 1.0 / FADE if s != "fight" and s != "elite" else 1.0 / FIGHT_IN
				if not silent:
					p.play()
					if (s == "fight" or s == "elite") and _players["calm"].playing:
						p.seek(_players["calm"].get_playback_position())   # the two layers keep in step
		if g <= 0.0 and String(now.get(s, "")) == "" and p.playing:
			p.stop()
		p.volume_db = float(_db[s]) + linear_to_db(maxf(g, 0.0001)) + duck


# --- rendering -------------------------------------------------------------------------------------

## Queues loop `key` for rendering (once a process). One Thread renders them in turn (as SoundKit
## does: a worker-pool lambda crashed the boot).
static func request(key: String) -> void:
	if _cache.has(key) or key in _queue or key == _busy:
		return
	_queue.append(key)


## A finished render becomes a stream; the next queued loop starts (the main thread).
static func _adopt() -> void:
	if _thread != null:
		if _thread.is_alive():
			return
		var samples: PackedFloat32Array = _thread.wait_to_finish()
		_thread = null
		_cache[_busy] = SoundKit.wav(samples, true)
		_busy = ""
	if _queue.is_empty():
		return
	_busy = String(_queue.pop_front())
	_thread = Thread.new()
	_thread.start(render.bind(_busy))

## A loop's own volume, dB.
static func loop_db(key: String) -> float:
	if SoundMenus.TRACKS.has(key):
		return float(SoundMenus.TRACKS[key]["db"]) + LOOP_GAIN_DB
	var st := _stage_of(key)
	if key.ends_with("_elite") or key.ends_with("_boss"):
		st = st.get(key.get_slice("_", 2), {})
	return float(st.get("db", -14.0)) + LOOP_GAIN_DB


static func _stage_of(key: String) -> Dictionary:
	for st: Dictionary in SoundMenus.STAGES:
		if key == "stage_" + String(st["id"]) or key == "stage_%s_fight" % st["id"]:
			return st
		if (key == "stage_%s_elite" % st["id"] and st.has("elite")) or (key == "stage_%s_boss" % st["id"] and st.has("boss")):
			return st
	return {}


## Loop `key`'s samples: "title" / "title_room" / "hub" / "hub_room" (SoundMenus.TRACKS),
## "stage_<id>" (a stage's bed, calm layer and dots), "stage_<id>_fight", or (M161) "stage_<id>_elite"
## / "stage_<id>_boss".
static func render(key: String) -> PackedFloat32Array:
	if SoundMenus.TRACKS.has(key):
		var tr: Dictionary = SoundMenus.TRACKS[key]
		return render_loop(key, tr, tr.get("voices", {}), tr.get("seq", {}), tr.get("bed", []), tr.get("dots", []))
	var st := _stage_of(key)
	if st.is_empty():
		return PackedFloat32Array()
	var tr := {"bpm": st["bpm"], "bars": 8}
	if key.ends_with("_elite"):
		var e: Dictionary = st["elite"]
		return render_loop(String(st["id"]) + "_elite", tr, e["voices"], e["seq"], [], [])
	if key.ends_with("_boss"):
		var b: Dictionary = st["boss"]
		return render_loop(String(st["id"]) + "_boss", {"bpm": b["bpm"], "bars": 8}, b["voices"], b["seq"], b.get("bed", []), b.get("dots", []))
	if key.ends_with("_fight"):
		var f: Dictionary = st["fight"]
		return render_loop(String(st["id"]) + "_fight", tr, f["voices"], f["seq"], [], [])
	return render_loop(String(st["id"]), tr, st["voices"], echo_seq(st), st["bed"], st["dots"])


static func tokens(s: String) -> PackedStringArray:
	var out := PackedStringArray()
	for t in s.strip_edges().split(" ", false):
		out.append(t)
	return out


## A stage's sequence with its echo voices (a voice copying another `shift` steps later).
static func echo_seq(st: Dictionary) -> Dictionary:
	var seq: Dictionary = (st["seq"] as Dictionary).duplicate()
	var echoes: Dictionary = st.get("echoOf", {})
	for vn: String in echoes:
		var src := String(echoes[vn][0])
		var shift := int(echoes[vn][1])
		var tk := tokens(String(st["seq"][src]))
		var n := tk.size()
		var o := PackedStringArray()
		for i in n:
			o.append(tk[posmod(i - shift, n)])
		seq[vn] = " ".join(o)
	return seq


## A seeded generator from a key (the mockup seeds its own by the key too).
static func _rng(key: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = key.hash()
	return r


## SoundKit.render's layers at `at0` seconds, every frequency times `ratio`, every volume times `gain`.
static func _layers(out: PackedFloat32Array, rng: RandomNumberGenerator, ls: Array, at0: float, ratio: float, gain: float) -> void:
	for l: Array in ls:
		var o: Dictionary = l[6] if l.size() > 6 else {}
		if l[3] is Array:
			var at := float(l[1]) + at0
			for f in l[3]:
				SoundKit.add(out, rng, int(l[0]), at, float(l[2]), float(f) * ratio, float(f) * ratio, float(l[5]) * gain, o)
				at += float(l[2])
		else:
			SoundKit.add(out, rng, int(l[0]), float(l[1]) + at0, float(l[2]), float(l[3]) * ratio, float(l[4]) * ratio, float(l[5]) * gain, o)


## The mockup's renderLoop: a step is an eighth note; the bed runs whole cycles over the loop and is
## crossfaded over the wrap; the voices' notes and the dots are laid in; whatever runs past the end
## wraps round to the start; then the limiter.
static func render_loop(key: String, tr: Dictionary, voices: Dictionary, seq: Dictionary, bed_l: Array, dots: Array) -> PackedFloat32Array:
	var step_s := 30.0 / float(tr["bpm"])
	var steps := int(tr["bars"]) * (int(tr["beats"]) * 2 if tr.has("beats") else 8)
	var n := roundi(steps * step_s * RATE)
	var ls_s := float(n) / RATE
	var out := PackedFloat32Array()
	out.resize(n + RATE * 4)
	var rng := _rng(key)
	var fix := func(ls: Array) -> Array:
		var res := []
		for x: Array in ls:
			var y := x.duplicate()
			if y[2] is String:
				y[2] = ls_s
			elif float(y[2]) < 0.0:
				y[2] = -float(y[2]) * step_s
			res.append(y)
		return res
	# The bed, a quarter second past the end, crossfaded into its start: no click at the wrap.
	var fq := roundi(RATE / 4.0)
	var bed := PackedFloat32Array()
	bed.resize(n + fq)
	for l: Array in fix.call(bed_l):
		var y := l.duplicate()
		if float(y[3]) > 0.0:
			y[3] = maxf(1.0, roundf(float(y[3]) * ls_s)) / ls_s
			y[4] = y[3]
		y[2] = (n + fq + 0.5) / RATE
		_layers(bed, rng, [y], 0.0, 1.0, 1.0)
	if not bed_l.is_empty():
		for i in n:
			out[i] += bed[n + i] * (1.0 - float(i) / fq) + bed[i] * (float(i) / fq) if i < fq else bed[i]
	for vn: String in voices:
		if not seq.has(vn):
			continue
		var v: Dictionary = voices[vn]
		var tk := tokens(String(seq[vn]))
		var ls: Array = fix.call(v["l"])
		var root := float(v.get("root", 1.0))
		var vol := float(v.get("vol", 1.0))
		for i in tk.size():
			if tk[i] == ".":
				continue
			for semi in tk[i].split(","):
				_layers(out, rng, ls, i * step_s, root * pow(2.0, float(semi) / 12.0), vol)
	for d: Dictionary in dots:
		var r := _rng(key + String(d.get("seed", "")))
		var ls: Array = fix.call(d["l"])
		var ats := []
		if d.has("at"):
			for a in d["at"]:
				ats.append(float(a) * step_s)
		else:
			for i in int(d["n"]):
				ats.append(r.randf() * ls_s)
		var gain: Array = d["gain"]
		for a: float in ats:
			var g := float(gain[0]) + (float(gain[1]) - float(gain[0])) * r.randf()
			var ratio := 1.0
			if d.has("notes"):
				var notes: Array = d["notes"]
				ratio = float(notes[int(r.randf() * notes.size()) % notes.size()])
			_layers(out, r, ls, a, ratio, g)
	var res := PackedFloat32Array()
	res.resize(n)
	for i in n:
		res[i] = out[i]
	for i in range(n, out.size()):
		res[i % n] += out[i]
	return res
