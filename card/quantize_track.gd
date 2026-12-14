class_name QuantizeTrack
extends Node
## M138.1 (owner 2026-12-15: "QUANTIZE needs a beat / melody"): the snapped fight's track. A loop at
## exactly the CLOCK's tempo (Tuning.card_clock_period: 100 BPM), locked to the same game-time beat phase
## the rules use: every half beat of game time (from game time 0) is a step; on a tick (an even step)
## the KICK and the beat's BASS note, between two (an odd step) the HAT; the 4-bar LEAD line (A minor:
## Am, F, C, G) on its eighth notes. The kick lands on the frame the tick passes (CardSound's frame),
## so a kick is never later than a frame after its tick and never early. The line starts at bar 1 on the
## snap. When the room clears a last hit rings (END); when the player leaves it just stops (the notes'
## own tails are the fade). Every note is pitched by Sound.pitch_for(the felt time scale), as the card's
## sounds; the steps come from game time, so they follow it. Rendered in code (SoundKit's synth: no
## audio file) once, the first time QUANTIZE is on the card; played on the SFX bus (there is no music
## bus), so the SFX and master volumes and "mute when unfocused" (Master) apply; a tool run's Sound is
## silent and so is this (the bookkeeping still runs). Looks and sounds only: no RNG stream, no rule.

const RATE := SoundKit.RATE
const REST := -99
## Semitones from A2 (110 Hz), one a beat, 16 beats: Am, F, C, G.
const BASS: Array[int] = [0, 0, 12, 7, -4, -4, 8, 3, 3, 3, 15, 10, -2, -2, 10, 5]
## Semitones from A4 (440 Hz), one an eighth (a half beat), 32 of them; REST: nothing.
const LEAD: Array[int] = [0, REST, 3, REST, 7, 5, 3, REST,
	-4, REST, 0, REST, 3, REST, 0, -2,
	3, REST, 7, REST, 10, 7, 3, REST,
	2, REST, -2, REST, 2, 5, 7, REST]
## The voices: [seconds, volume dB, layers (SoundKit.add's)].
const VOICES := {
	"kick": [0.2, -9.0, [[SoundKit.SI, 0.0, 0.18, 150.0, 45.0, 0.9, {"c": 2.0}], [SoundKit.NO, 0.0, 0.012, 0.0, 0.0, 0.35, {"c": 3.0, "hp": 0.5}],
		[SoundKit.SQ, 0.0, 0.03, 220.0, 80.0, 0.14, {"duty": 0.25, "c": 2.0}]]],
	"hat": [0.05, -19.0, [[SoundKit.NO, 0.0, 0.05, 0.0, 0.0, 0.55, {"c": 3.0, "hp": 0.7}]]],
	"bass": [0.5, -13.0, [[SoundKit.TR, 0.0, 0.5, 110.0, 110.0, 0.75, {"c": 1.2, "hold": 0.3}],
		[SoundKit.SQ, 0.0, 0.5, 110.0, 110.0, 0.14, {"duty": 0.25, "c": 1.5, "lp": 0.3}]]],
	"lead": [0.26, -17.0, [[SoundKit.SQ, 0.0, 0.26, 440.0, 440.0, 0.34, {"duty": 0.25, "c": 1.4, "hold": 0.2, "vib": 6.0, "vibd": 0.004}]]],
	"end": [0.9, -8.0, [[SoundKit.SI, 0.0, 0.25, 150.0, 40.0, 0.8, {"c": 2.0}], [SoundKit.NO, 0.0, 0.8, 0.0, 0.0, 0.3, {"c": 2.2, "lp": 0.6}],
		[SoundKit.TR, 0.0, 0.8, 220.0, 220.0, 0.22, {"c": 1.6}], [SoundKit.TR, 0.0, 0.8, 261.6, 261.6, 0.18, {"c": 1.6}],
		[SoundKit.TR, 0.0, 0.8, 329.6, 329.6, 0.18, {"c": 1.6}]]],
}
const ROOTS := {"bass": 110.0, "lead": 440.0}

static var _streams := {}    ## voice -> AudioStreamWAV (rendered once a process)

var sound: Sound             ## the run's Sound (silent / muted: nothing reaches the speakers)
var on := false              ## the track runs
var kicks: Array = []        ## [beat, game time] of the last kicks (tests; the newest 16)
var hats := 0
var notes := 0               ## bass and lead notes played
var ends := 0                ## last hits (a cleared room)
var played: Array = []       ## [voice, pitch, game time] of the last `keep` (tests, the WAV tool)
var keep := 64
var _half := -1              ## the last half beat played
var _origin := 0             ## the half beat the line started on (its bar 1)
var _players := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for v: String in VOICES:
		var p := AudioStreamPlayer.new()
		p.name = "Track_%s" % v   # named: an unnamed node would take one of Godot's auto-name numbers (the hash's)
		p.stream = stream(v)
		p.max_polyphony = 3
		p.volume_db = float(VOICES[v][1])
		p.bus = AudioBuses.SFX
		add_child(p)
		_players[v] = p


## Voice `v`'s stream (rendered the first time).
static func stream(v: String) -> AudioStreamWAV:
	if not _streams.has(v):
		_streams[v] = SoundKit.wav(samples(v))
	return _streams[v]


## Voice `v`'s samples, before the limiter.
static func samples(v: String) -> PackedFloat32Array:
	var spec: Array = VOICES[v]
	var out := PackedFloat32Array()
	out.resize(int(float(spec[0]) * RATE))
	var rng := RandomNumberGenerator.new()
	rng.seed = ("quantize_" + v).hash()   # the hat's noise: its own generator (no RunState stream)
	for l: Array in spec[2]:
		SoundKit.add(out, rng, int(l[0]), float(l[1]), float(l[2]), float(l[3]), float(l[4]), float(l[5]), l[6] if l.size() > 6 else {})
	return out


static func half_period() -> float:
	return maxf(Tuning.card_clock_period, 0.01) / 2.0


## The half beat at game time `t` (a tick is an even one).
static func half_at(t: float) -> int:
	return floori(t / half_period() + 0.00001)


## The track at game time `t`: `live` (a snapped fight) plays the steps passed since the last call;
## not live, it stops (`cleared`: the room's last hit).
func update(t: float, live: bool, cleared := false) -> void:
	if not live:
		if on:
			stop(cleared)
		return
	var h := half_at(t)
	if not on:
		on = true
		_origin = h
		_half = h - 1
	if h - _half > 2:
		_half = h - 1   # a long gap (a pause): only the step now, no burst of old ones
	while _half < h:
		_half += 1
		_step(_half, t)


## Ends the track; `cleared` rings the last hit.
func stop(cleared := false) -> void:
	on = false
	_half = -1
	if cleared:
		ends += 1
		_voice("end", 1.0, -1.0)


func _step(h: int, t: float) -> void:
	var i := h - _origin
	if posmod(h, 2) == 0:
		var beat := h / 2
		kicks.append([beat, t])
		while kicks.size() > 16:
			kicks.pop_front()
		_voice("kick", 1.0, t)
		var b: int = BASS[posmod(i / 2, BASS.size())]
		_voice("bass", pow(2.0, b / 12.0), t)
		notes += 1
	else:
		hats += 1
		_voice("hat", 1.0, t)
	var l: int = LEAD[posmod(i, LEAD.size())]
	if l != REST:
		_voice("lead", pow(2.0, l / 12.0), t)
		notes += 1


func _voice(v: String, pitch: float, t: float) -> void:
	played.append([v, pitch, t])
	while played.size() > keep:
		played.pop_front()
	if sound == null or sound.silent or sound.muted or not _players.has(v):
		return
	var p := _players[v] as AudioStreamPlayer
	if not p.is_inside_tree():
		return
	p.pitch_scale = pitch * Sound.pitch_for(RunState.felt_time_scale())
	p.play()


## The WAV tool and the tests: `seconds` of the track from game time `t0` (a snapped fight, steps on
## the half beats, each voice at its pitch by resampling), mixed and limited as the card's sounds.
static func render_mix(t0: float, seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(seconds * RATE))
	var tr := QuantizeTrack.new()
	tr.keep = 1 << 20
	var h0 := half_at(t0)
	var h1 := half_at(t0 + seconds)
	for h in range(h0, h1 + 1):
		tr.update(maxf(t0, float(h) * half_period()), true)
	for e: Array in tr.played:
		var src := samples(String(e[0]))
		var pitch := float(e[1])
		var at := int((float(e[2]) - t0) * RATE)
		var n := int(src.size() / pitch)
		for j in n:
			var k := at + j
			if k < 0 or k >= out.size():
				continue
			var x := float(j) * pitch
			var a := int(x)
			var f := x - a
			var s0 := src[a] if a < src.size() else 0.0
			var s1 := src[a + 1] if a + 1 < src.size() else 0.0
			out[k] += (s0 + (s1 - s0) * f) * db_to_linear(float(VOICES[String(e[0])][1]) + 6.0)
	tr.free()
	for k in out.size():
		out[k] = SoundKit.limit(out[k])
	return out
