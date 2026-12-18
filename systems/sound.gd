class_name Sound
extends Node
## Generated sound effects (PLAN 1, "generated placeholder SFX"; M72: the card run's set is SoundKit).
## Every sound is synthesized once at startup into an AudioStreamWAV; there are no
## audio files. Presentation only: it listens to EventBus and never touches gameplay.
## Other systems may also call play() directly (UI, prompt, run loop).

const RATE := 22050
const MAX_VOICES := 4
## Minimum milliseconds between two plays of the same sound, so a burst of hits
## does not turn into noise.
const MIN_GAP_MS := {&"shoot": 45, &"enemy_shoot": 60, &"hit": 35, &"bounce": 40,
		&"kill": 30, &"land": 80, &"explosion": 50}

enum Wave { SQUARE, SAW, SINE, TRIANGLE, NOISE }

var muted := false
## M140: the card run's Sound (the one CardGame builds at boot, under the title too): the menus, the
## hub, the workshop and the intro play through it (Sound.ui). Null outside the card game.
static var main: Sound
## Under a tool script (-s: bots, captures, hashes, tests) nothing reaches the speakers; the
## play bookkeeping still runs. `-- --sound` keeps the sound for a tool run (owner, 2026-11-30).
var silent := Sound.silent_for(OS.get_cmdline_args(), OS.get_cmdline_user_args())
## name -> AudioStreamWAV, synthesized when the node enters the tree (about 85 ms).
var streams := {}

## M72: the Game Card run sets this before the node enters the tree: SoundKit's sounds are
## built too, and the old game's EventBus wiring is left out (CardSound plays the run).
var card := false
## Render the card's sounds in _ready instead of on a thread (tool runs and tests).
var card_wait := silent
var card_ready := false
var _waiting: Array[StringName] = []
## The last keys that passed the rate limit, oldest first (tests; kept under tool runs too).
const PLAYED_MAX := 96
var played: Array[StringName] = []
var play_counts := {}
var last_pitch := 1.0        ## the last play's pitch before its jitter (tests)
var build_ms := 0.0          ## what the synthesis took in _ready

var _players := {}
var _gaps := {}
var _duck_until := 0
var _last_ms := {}
var _looping := {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 1
	AudioBuses.ensure()
	var t0 := Time.get_ticks_usec()
	_build_all()
	_gaps = MIN_GAP_MS.duplicate()
	for key: StringName in streams:
		var p := AudioStreamPlayer.new()
		p.stream = streams[key]
		p.max_polyphony = MAX_VOICES
		p.volume_db = -6.0
		p.bus = AudioBuses.bus_for(key)   # M47.3 (PLAN 1.16): SFX / UI / Voice
		add_child(p)
		_players[key] = p
	set_process(false)
	if card:
		main = self
		# M72: a real boot renders the card's sounds on a thread and takes them when they are
		# ready (about a second in; the boot sting waits for them). A tool run or a test
		# (`card_wait`) renders them here.
		if card_wait or SoundKit.done():
			_adopt()
		else:
			SoundKit.start()
			set_process(true)
		build_ms = (Time.get_ticks_usec() - t0) / 1000.0
		return
	build_ms = (Time.get_ticks_usec() - t0) / 1000.0
	EventBus.projectile_fired.connect(_on_projectile_fired)
	EventBus.projectile_hit_wall.connect(_on_hit_wall)
	EventBus.entity_damaged.connect(_on_damaged)
	EventBus.enemy_killed.connect(func(_e: Node, _i: RefCounted) -> void: play(&"kill"))
	EventBus.player_hit.connect(func(_i: RefCounted) -> void: play(&"player_hit"))
	EventBus.player_died.connect(func() -> void: play(&"player_died"))
	EventBus.player_jumped.connect(func() -> void: play(&"jump"))
	EventBus.player_landed.connect(func(_p: Vector2, _s: float) -> void: play(&"land"))
	# Classic plays `dash`; the hook and the teleport have their own sounds (M42.1).
	EventBus.player_dashed.connect(_on_player_dashed)
	EventBus.player_hooked.connect(func(_a: Vector2) -> void: play(&"hook"))
	EventBus.player_hook_missed.connect(func(_f: Vector2, _t: Vector2) -> void: play(&"hook_miss"))
	EventBus.player_teleported.connect(func(_f: Vector2, _t: Vector2) -> void: play(&"teleport"))
	EventBus.player_dash_fizzled.connect(func() -> void: play(&"teleport_fizzle"))
	EventBus.explosion.connect(func(_p: Vector2, _r: float) -> void: play(&"explosion"))
	EventBus.patch_applied.connect(func(_m: Resource) -> void: play(&"patch_apply"))
	EventBus.patch_reverted.connect(func(_m: Resource) -> void: play(&"patch_revert"))
	EventBus.run_ended.connect(_on_run_ended)


func _on_player_dashed() -> void:
	if Unlocks.dash_style() == &"classic":
		play(&"dash")


## A campaign session that simply stops (S0, S1) is no loss: no jingle (M39.2).
func _on_run_ended(outcome: StringName) -> void:
	if outcome == &"stopped":
		return
	play(&"win" if outcome == &"win" else &"lose")


func _process(_delta: float) -> void:
	if SoundKit.done():
		_adopt()
		set_process(false)


func _exit_tree() -> void:
	if card:
		SoundKit.join()
		if main == self:
			main = null


## M140: plays `key` on the card game's Sound, if there is one (the menus' one-shots: no jitter).
static func ui(key: StringName, pitch := 1.0) -> void:
	if main != null and is_instance_valid(main):
		main.play(key, 0.0, pitch)


## M108: the card sounds added since the M107 hash ref; their players carry a name (see _adopt).
const NAMED: Array[StringName] = [&"blade_swing", &"blade_wave", &"blade_strike", &"parry_stance", &"parry_hit",
	&"beast_on", &"beast_swipe", &"beast_slam", &"beast_roar", &"monster_capture", &"monster_level", &"monster_down",   # M109
	&"chip_v1", &"chip_oc", &"cleanse", &"prop_break", &"chip_proto",   # M147.2, M148, M152
	&"full_clear"]   # M160


## The card's sounds are rendered: their players, what was asked for meanwhile.
func _adopt() -> void:
	var kit := SoundKit.build()
	for key: StringName in kit:
		var spec: Dictionary = SoundKit.spec(key)
		streams[key] = kit[key]
		_gaps[key] = int(spec["gap"])
		var p := AudioStreamPlayer.new()
		p.stream = kit[key]
		p.max_polyphony = int(spec.get("poly", 2))
		p.volume_db = SoundKit.db_of(key)
		p.bus = SoundKit.bus_of(key)
		# M108: a player with no name takes one of Godot's auto-name numbers, and the card
		# hash reads such a number through one unnamed foe. So new sounds get a real name.
		if NAMED.has(key) or SoundMenus.SOUNDS.has(key):   # M140: the menus' too
			p.name = "Card_%s" % key
		add_child(p)
		_players[key] = p
	card_ready = true
	for key: StringName in _waiting:
		play(key, 0.0)
	_waiting = []
	for key: StringName in _looping:
		if bool(_looping[key]) and not silent and not muted:
			(_players[key] as AudioStreamPlayer).play()


## Plays a sound by name. Unknown names are ignored. `pitch` multiplies it (M72: a chain of
## bits climbs, the install's traces rise). True when it passed the rate limit.
func play(key: StringName, pitch_jitter := 0.04, pitch := 1.0) -> bool:
	if card and not card_ready and key in SoundKit.STINGS_KEPT and not muted:
		_waiting.append(key)   # asked for before the thread was done: it plays when it is
		return false
	if muted or not _players.has(key):
		return false
	var now := Time.get_ticks_msec()
	var gap: int = _gaps.get(key, 0)
	if gap > 0 and now - int(_last_ms.get(key, -100000)) < gap:
		return false
	_last_ms[key] = now
	played.append(key)
	if played.size() > PLAYED_MAX:
		played.pop_front()
	play_counts[key] = int(play_counts.get(key, 0)) + 1
	var p := _players[key] as AudioStreamPlayer
	if SoundKit.has(key):
		# A big sting ducks what starts on the SFX bus right after it.
		var db := SoundKit.db_of(key)
		if key in SoundKit.STINGS:
			_duck_until = now + SoundKit.DUCK_MS
			MusicBox.duck_all()   # M140: the music and the ambience duck too
		elif now < _duck_until and p.bus == AudioBuses.SFX:
			db += SoundKit.DUCK_DB
		p.volume_db = db
	last_pitch = pitch * pitch_for(RunState.felt_time_scale())
	if silent or not p.is_inside_tree():   # a scene leaving the tree (the card ejects its modules on exit) plays nothing
		return true
	p.pitch_scale = last_pitch * (1.0 + _rng.randf_range(-pitch_jitter, pitch_jitter))
	p.play()
	return true


## M72: a looping key (SoundKit.LOOPS) runs while `on`. Its pitch follows the felt time scale.
func loop(key: StringName, on: bool) -> void:
	if on == looping(key):
		return
	_looping[key] = on
	if silent or muted or not _players.has(key):
		return
	var p := _players[key] as AudioStreamPlayer
	if on:
		p.play()
	else:
		p.stop()


func looping(key: StringName) -> bool:
	return bool(_looping.get(key, false))


## How many times `key` passed the rate limit (tests).
func count_of(key: StringName) -> int:
	return int(play_counts.get(key, 0))


## The volume a key's player was last started at (tests: the duck).
func db_of(key: StringName) -> float:
	return (_players[key] as AudioStreamPlayer).volume_db if _players.has(key) else 0.0


## True when a tool script drives the game (`-s` / `--script`) and `--sound` was not given.
static func silent_for(args: PackedStringArray, user_args: PackedStringArray) -> bool:
	if "--sound" in user_args:
		return false
	return "-s" in args or "--script" in args


## SFX pitch follows the time scale (B1), down to an octave and a bit below normal.
static func pitch_for(time_scale: float) -> float:
	return clampf(lerpf(0.45, 1.0, time_scale), 0.45, 1.0)


func _on_projectile_fired(p: Node) -> void:
	play(&"shoot" if p.get(&"faction") == &"player" else &"enemy_shoot")


func _on_hit_wall(p: Node, _pos: Vector2, _normal: Vector2) -> void:
	if is_instance_valid(p) and p.get(&"faction") == &"player":
		play(&"bounce")


func _on_damaged(target: Node, _info: RefCounted) -> void:
	if is_instance_valid(target) and target.is_in_group(&"enemy"):
		play(&"hit")


# --- Synthesis -------------------------------------------------------------

func _build_all() -> void:
	streams[&"shoot"] = _wav(_tone(0.07, 950, 480, Wave.SQUARE, 0.22))
	streams[&"enemy_shoot"] = _wav(_tone(0.10, 320, 190, Wave.SQUARE, 0.14))
	streams[&"hit"] = _wav(_mix(_tone(0.06, 260, 110, Wave.SQUARE, 0.18), _tone(0.05, 0, 0, Wave.NOISE, 0.15)))
	streams[&"kill"] = _wav(_mix(_tone(0.20, 420, 70, Wave.SINE, 0.35), _tone(0.16, 0, 0, Wave.NOISE, 0.22, 2.5)))
	streams[&"player_hit"] = _wav(_mix(_tone(0.28, 230, 55, Wave.SAW, 0.42), _tone(0.12, 0, 0, Wave.NOISE, 0.2)))
	streams[&"player_died"] = _wav(_mix(_tone(0.9, 320, 35, Wave.SAW, 0.45, 1.2), _tone(0.5, 0, 0, Wave.NOISE, 0.25, 1.5)))
	streams[&"jump"] = _wav(_tone(0.11, 280, 720, Wave.SQUARE, 0.16))
	streams[&"land"] = _wav(_mix(_tone(0.09, 0, 0, Wave.NOISE, 0.22, 3.0), _tone(0.08, 140, 60, Wave.SINE, 0.3)))
	streams[&"dash"] = _wav(_tone(0.14, 0, 0, Wave.NOISE, 0.2, 1.5, 0.03))
	streams[&"explosion"] = _wav(_mix(_tone(0.38, 0, 0, Wave.NOISE, 0.4, 2.0), _tone(0.32, 130, 38, Wave.SINE, 0.45)))
	streams[&"bounce"] = _wav(_tone(0.045, 1300, 900, Wave.TRIANGLE, 0.14))
	streams[&"patch_apply"] = _wav(_seq([440, 660, 880, 1320], 0.06, Wave.SQUARE, 0.16))
	streams[&"patch_revert"] = _wav(_seq([1320, 880, 660, 440], 0.06, Wave.SQUARE, 0.16))
	streams[&"prompt"] = _wav(_seq([660, 990], 0.08, Wave.SINE, 0.3))
	streams[&"click"] = _wav(_tone(0.03, 1100, 1000, Wave.SINE, 0.25))
	streams[&"compile"] = _wav(_chatter(0.7, 0.18))
	streams[&"glitch"] = _wav(_mix(_chatter(0.18, 0.14), _tone(0.18, 0, 0, Wave.NOISE, 0.12, 1.0)))
	streams[&"release_candidate"] = _wav(_seq([620, 820, 620, 820, 620, 820], 0.11, Wave.SQUARE, 0.16))
	streams[&"win"] = _wav(_seq([523, 659, 784, 1046, 1046], 0.12, Wave.SQUARE, 0.2))
	streams[&"lose"] = _wav(_seq([392, 330, 262, 196], 0.18, Wave.SAW, 0.22))
	# Appended last: the shared generator is drawn in order, so earlier sounds keep their
	# bytes. A rule edit's warning (PLAN v8 1.4): short and rising.
	streams[&"edit_warn"] = _wav(_seq([440, 587, 784], 0.09, Wave.SQUARE, 0.16))
	# The campaign's other dashes (M42.1), appended after edit_warn for the same reason.
	streams[&"hook"] = _wav(_tone(0.08, 300, 900, Wave.SQUARE, 0.16))
	streams[&"hook_miss"] = _wav(_tone(0.04, 500, 400, Wave.TRIANGLE, 0.14))
	streams[&"teleport"] = _wav(_tone(0.1, 1200, 300, Wave.SINE, 0.22))
	streams[&"teleport_fizzle"] = _wav(_tone(0.05, 200, 160, Wave.SQUARE, 0.12))
	# M50.7: the pack beats (PickPanel), appended after the dashes for the same reason: a foil
	# crinkle on the tear, a soft flip as the cards are dealt, a thud on the slot-in, a chime on
	# the fuse. UI sounds (the UI bus).
	streams[&"pack_tear"] = _wav(_mix(_chatter(0.16, 0.08), _tone(0.16, 0, 0, Wave.NOISE, 0.18, 2.2)))
	streams[&"card_flip"] = _wav(_tone(0.05, 0, 0, Wave.NOISE, 0.12, 2.5, 0.01))
	streams[&"card_slot"] = _wav(_mix(_tone(0.12, 180, 70, Wave.SINE, 0.32), _tone(0.05, 0, 0, Wave.NOISE, 0.1, 3.0)))
	streams[&"fuse_chime"] = _wav(_seq([784, 988, 1319], 0.08, Wave.TRIANGLE, 0.22))


## One voice: frequency sweeps exponentially from f0 to f1, the envelope rises over
## `attack` seconds and decays as (1 - t)^curve.
func _tone(duration: float, f0: float, f1: float, wave: Wave, volume: float,
		curve := 1.8, attack := 0.004) -> PackedFloat32Array:
	var n := int(duration * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var noise_hold := 0.0
	for i in n:
		var t := float(i) / n
		var freq := f0 * pow(f1 / f0, t) if f0 > 0.0 and f1 > 0.0 else f0
		phase = fmod(phase + freq / RATE, 1.0)
		var s := 0.0
		match wave:
			Wave.SQUARE:
				s = 1.0 if phase < 0.5 else -1.0
			Wave.SAW:
				s = phase * 2.0 - 1.0
			Wave.SINE:
				s = sin(phase * TAU)
			Wave.TRIANGLE:
				s = 1.0 - 4.0 * absf(phase - 0.5)
			Wave.NOISE:
				# Sample-and-hold at ~1/2 rate: a little darker than white noise.
				if i % 2 == 0:
					noise_hold = _rng.randf_range(-1.0, 1.0)
				s = noise_hold
		var env := minf(1.0, float(i) / maxf(1.0, attack * RATE)) * pow(1.0 - t, curve)
		out[i] = s * env * volume
	return out


## Notes one after another, each a short tone.
func _seq(freqs: Array, note: float, wave: Wave, volume: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for f: float in freqs:
		out.append_array(_tone(note, f, f, wave, volume, 0.8))
	return out


## Terminal chatter: very short blips at random pitches.
func _chatter(duration: float, volume: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	while out.size() < int(duration * RATE):
		var f := _rng.randf_range(500.0, 2200.0)
		out.append_array(_tone(0.022, f, f, Wave.SQUARE, volume, 0.5))
		var gap := PackedFloat32Array()
		gap.resize(int(_rng.randf_range(0.004, 0.02) * RATE))
		out.append_array(gap)
	return out


func _mix(a: PackedFloat32Array, b: PackedFloat32Array) -> PackedFloat32Array:
	var out := a.duplicate() if a.size() >= b.size() else b.duplicate()
	var other := b if a.size() >= b.size() else a
	for i in other.size():
		out[i] += other[i]
	return out


func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w
