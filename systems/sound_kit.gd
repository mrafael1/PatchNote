class_name SoundKit
extends RefCounted
## M72: the Game Card run's sounds, as data, and the small synth that renders them. No audio
## files: every sound is a few layers (a click, a body, a tail) of square / saw / sine /
## triangle / noise with an attack-hold-decay envelope, an exponential pitch sweep, vibrato,
## a duty cycle that can move, one-pole low / high pass, sample-hold (bit-crush) and short
## note sequences; the mix goes through a soft limiter. Sound builds them when `card` is set.
## Presentation only. Noise comes from a generator seeded by the key (no RunState stream).

const RATE := 22050
const SQ := 0
const SA := 1
const SI := 2
const TR := 3
const NO := 4
const KNEE := 0.6            ## the limiter is linear under this and never passes 1.0
## Keys that loop while something lasts (CardSound starts and stops them).
const LOOPS: Array[StringName] = [&"slow_drone", &"term_hum", &"boss_pulse"]
## Big stings: while one rings, what starts on the SFX bus starts DUCK_DB lower for DUCK_MS.
## M152: keys nothing plays any more (mockup v55b C1 dropped the install's ticks). Kept: their
## players are unnamed, and removing them would move the card hash's auto-named nodes (M108).
const RETIRED: Array[StringName] = [&"inst_trace", &"inst_build"]
const STINGS: Array[StringName] = [&"inst_seat", &"boss_phase", &"keycard", &"boss_intro", &"boss_death"]
## Asked for before the sounds are rendered, these play as soon as they are.
const STINGS_KEPT: Array[StringName] = [&"run_start"]
const DUCK_MS := 320
const DUCK_DB := -7.0

## key -> {d: seconds, db: the player's volume, gap: min msec between two plays, poly: voices,
## bus: "S" SFX / "U" UI / "V" Voice, when: the moment it plays, desc: its design,
## l: layers [wave, at, seconds, f0 (or [notes]), f1, volume, {a attack, c decay curve,
## hold 0..1 of the length at full level, duty, duty1, vib Hz, vibd depth, lp, hp 0..1, step}]}
const CARD := {
	# --- weapons ---
	&"gun_pistol": {"d": 0.11, "db": -9.0, "gap": 40, "poly": 3, "bus": "S", "when": "the pistol fires", "desc": "square 25% duty 1100>320 Hz snap, noise click, 180>70 Hz sine thump",
		"l": [[SQ, 0, 0.08, 1100, 320, 0.28, {"duty": 0.25, "c": 2.2}], [NO, 0, 0.03, 0, 0, 0.3, {"c": 3.0, "hp": 0.5}], [SI, 0, 0.1, 180, 70, 0.4, {"c": 2.0}]]},
	&"gun_revolver": {"d": 0.2, "db": -8.0, "gap": 60, "poly": 3, "bus": "S", "when": "the revolver fires", "desc": "heavy: saw 520>110 Hz crack, low-passed noise tail, 130>45 Hz sine boom",
		"l": [[SA, 0, 0.1, 520, 110, 0.3, {"c": 2.0, "lp": 0.5}], [NO, 0, 0.16, 0, 0, 0.3, {"c": 2.5, "lp": 0.35}], [SI, 0, 0.2, 130, 45, 0.55, {"c": 1.8}]]},
	&"gun_shotgun": {"d": 0.24, "db": -8.0, "gap": 80, "poly": 2, "bus": "S", "when": "the shotgun fires", "desc": "wide noise burst (low-passed, crushed), 110>40 Hz sine punch, square 300>90 Hz grit",
		"l": [[NO, 0, 0.22, 0, 0, 0.45, {"c": 2.2, "lp": 0.45, "step": 2}], [SI, 0, 0.2, 110, 40, 0.55, {"c": 1.6}], [SQ, 0, 0.07, 300, 90, 0.16, {"c": 2.0}]]},
	&"gun_launcher": {"d": 0.26, "db": -8.0, "gap": 120, "poly": 2, "bus": "S", "when": "the launcher fires", "desc": "hollow thoomp: triangle 240>60 Hz, soft noise puff, rising 300>700 Hz whistle",
		"l": [[TR, 0, 0.2, 240, 60, 0.6, {"c": 1.6}], [NO, 0, 0.1, 0, 0, 0.22, {"c": 2.0, "lp": 0.2}], [SI, 0.04, 0.2, 300, 700, 0.1, {"a": 0.03, "c": 1.2}]]},
	&"gun_laser": {"d": 0.12, "db": -11.0, "gap": 45, "poly": 3, "bus": "S", "when": "the laser fires", "desc": "zap: square 12% duty 2400>500 Hz with 45 Hz vibrato over a sine 1200>300 Hz",
		"l": [[SQ, 0, 0.11, 2400, 500, 0.2, {"duty": 0.12, "vib": 45.0, "vibd": 0.06, "c": 1.6}], [SI, 0, 0.12, 1200, 300, 0.28, {"c": 1.6}]]},
	&"gun_hot": {"d": 0.1, "db": -9.0, "gap": 40, "poly": 3, "bus": "S", "when": "a hot round fires (over the weapon's shot)", "desc": "bright ring on top: triangle 1800>2600 Hz and a 3200 Hz sine ping",
		"l": [[TR, 0, 0.08, 1800, 2600, 0.22, {"c": 1.5}], [SI, 0, 0.1, 3200, 3000, 0.14, {"c": 2.5}]]},
	&"gun_empty": {"d": 0.04, "db": -12.0, "gap": 140, "poly": 1, "bus": "S", "when": "the trigger on an empty or reloading magazine", "desc": "dry click: 2 ms noise tick and a 900 Hz triangle blip",
		"l": [[NO, 0, 0.012, 0, 0, 0.6, {"c": 2.0, "hp": 0.6}], [TR, 0.004, 0.03, 900, 700, 0.4, {"c": 2.5}]]},
	&"reload_start": {"d": 0.14, "db": -11.0, "gap": 120, "poly": 1, "bus": "S", "when": "a reload starts", "desc": "magazine out: two noise clicks and a 420>260 Hz square slide",
		"l": [[NO, 0, 0.02, 0, 0, 0.5, {"c": 2.0, "hp": 0.4}], [SQ, 0.02, 0.08, 420, 260, 0.26, {"duty": 0.3, "c": 1.4}], [NO, 0.1, 0.03, 0, 0, 0.5, {"c": 2.5, "lp": 0.5}]]},
	&"reload_done": {"d": 0.13, "db": -10.0, "gap": 120, "poly": 1, "bus": "S", "when": "a reload ends (plain)", "desc": "magazine in: noise clack, 150>90 Hz sine seat, 660 Hz square tick",
		"l": [[NO, 0, 0.03, 0, 0, 0.3, {"c": 2.5, "lp": 0.6}], [SI, 0, 0.1, 150, 90, 0.35, {"c": 2.0}], [SQ, 0.05, 0.05, 660, 660, 0.14, {"duty": 0.25, "c": 1.5}]]},
	&"reload_perfect": {"d": 0.22, "db": -8.0, "gap": 120, "poly": 1, "bus": "S", "when": "a perfect reload (Time-reload's gold window)", "desc": "bright rising blip: square arpeggio 880-1320-1760 Hz, 2640 Hz sine sparkle",
		"l": [[SQ, 0, 0.045, [880.0, 1320.0, 1760.0], 0, 0.2, {"duty": 0.25, "c": 0.8}], [SI, 0.09, 0.13, 2640, 2640, 0.14, {"c": 2.0}], [NO, 0, 0.02, 0, 0, 0.2, {"c": 2.5, "hp": 0.5}]]},
	&"reload_jam": {"d": 0.2, "db": -9.0, "gap": 150, "poly": 1, "bus": "S", "when": "a jam (the reload key outside the gold)", "desc": "dull buzz: saw 95>80 Hz low-passed with a 30 Hz wobble, noise clunk",
		"l": [[SA, 0, 0.2, 95, 80, 0.42, {"lp": 0.25, "vib": 30.0, "vibd": 0.08, "c": 0.9}], [NO, 0, 0.04, 0, 0, 0.25, {"c": 2.0, "lp": 0.3}]]},
	&"weapon_switch": {"d": 0.09, "db": -12.0, "gap": 80, "poly": 1, "bus": "S", "when": "the other weapon is drawn", "desc": "two quick ticks: 500 then 760 Hz triangle, soft noise swish",
		"l": [[TR, 0, 0.035, 500, 500, 0.24, {"c": 1.5}], [TR, 0.045, 0.04, 760, 760, 0.24, {"c": 1.5}], [NO, 0, 0.08, 0, 0, 0.08, {"a": 0.02, "c": 1.5, "hp": 0.4}]]},
	&"foe_shot": {"d": 0.1, "db": -14.0, "gap": 70, "poly": 2, "bus": "S", "when": "an enemy fires", "desc": "soft pew: triangle 520>260 Hz",
		"l": [[TR, 0, 0.1, 520, 260, 0.3, {"c": 1.8}]]},
	# --- hits ---
	&"hit_foe": {"d": 0.06, "db": -11.0, "gap": 35, "poly": 3, "bus": "S", "when": "a shot hurts an enemy", "desc": "tick: square 340>140 Hz and a noise snap",
		"l": [[SQ, 0, 0.05, 340, 140, 0.22, {"c": 2.0}], [NO, 0, 0.03, 0, 0, 0.22, {"c": 2.5, "hp": 0.3}]]},
	&"kill_small": {"d": 0.14, "db": -8.0, "gap": 40, "poly": 3, "bus": "S", "when": "a small enemy dies (beetle, worm, glitch)", "desc": "pop: sine 600>120 Hz, crushed noise puff",
		"l": [[SI, 0, 0.12, 600, 120, 0.42, {"c": 2.0}], [NO, 0, 0.1, 0, 0, 0.24, {"c": 2.5, "step": 3}]]},
	&"kill_normal": {"d": 0.2, "db": -7.0, "gap": 40, "poly": 3, "bus": "S", "when": "an enemy dies (spy, bomb)", "desc": "crunch: sine 420>60 Hz, square 210>50 Hz, noise burst",
		"l": [[SI, 0, 0.18, 420, 60, 0.42, {"c": 1.8}], [SQ, 0, 0.1, 210, 50, 0.14, {"c": 2.0}], [NO, 0, 0.14, 0, 0, 0.26, {"c": 2.5, "lp": 0.5, "step": 2}]]},
	&"kill_trojan": {"d": 0.34, "db": -6.0, "gap": 60, "poly": 2, "bus": "S", "when": "a trojan (the tank) dies", "desc": "heavy collapse: sine 200>32 Hz boom, saw 120>40 Hz, long low-passed noise",
		"l": [[SI, 0, 0.32, 200, 32, 0.6, {"c": 1.5}], [SA, 0, 0.18, 120, 40, 0.18, {"c": 1.8, "lp": 0.4}], [NO, 0, 0.3, 0, 0, 0.3, {"c": 2.2, "lp": 0.3, "step": 2}]]},
	&"kill_gold": {"d": 0.22, "db": -8.0, "gap": 50, "poly": 2, "bus": "S", "when": "a gold enemy dies (over its kill)", "desc": "coin: square 1568 then 2093 Hz, 12% duty, ringing sine 3136 Hz",
		"l": [[SQ, 0, 0.05, 1568, 1568, 0.18, {"duty": 0.12, "c": 0.8}], [SQ, 0.05, 0.14, 2093, 2093, 0.18, {"duty": 0.12, "c": 1.8}], [SI, 0.05, 0.17, 3136, 3136, 0.08, {"c": 2.0}]]},
	&"blast": {"d": 0.42, "db": -5.0, "gap": 60, "poly": 2, "bus": "S", "when": "a bomb or a rocket explodes", "desc": "boom: sine 140>30 Hz, long low-passed noise, crushed noise crack",
		"l": [[SI, 0, 0.4, 140, 30, 0.65, {"c": 1.4}], [NO, 0, 0.4, 0, 0, 0.4, {"c": 2.0, "lp": 0.25, "step": 2}], [NO, 0, 0.06, 0, 0, 0.3, {"c": 2.0, "step": 4}]]},
	&"wall_tick": {"d": 0.03, "db": -22.0, "gap": 50, "poly": 2, "bus": "S", "when": "a shot of yours hits a wall", "desc": "very quiet tick: 1400>1000 Hz triangle",
		"l": [[TR, 0, 0.03, 1400, 1000, 0.3, {"c": 2.0}]]},
	&"hurt": {"d": 0.26, "db": -5.0, "gap": 150, "poly": 1, "bus": "S", "when": "the player loses a heart", "desc": "sting: saw 260>70 Hz crushed, noise slap, 90>45 Hz sine thud",
		"l": [[SA, 0, 0.22, 260, 70, 0.36, {"c": 1.6, "step": 3}], [NO, 0, 0.08, 0, 0, 0.3, {"c": 2.0}], [SI, 0, 0.22, 90, 45, 0.5, {"c": 1.6}]]},
	# M145 (mockup v50): the drop into danger, BACKUP SAVE's reboot.
	&"bios_beep": {"d": 0.13, "db": -15.0, "gap": 300, "poly": 1, "bus": "S", "when": "the hit that drops you to 25% of the hearts or less (once)", "desc": "BIOS POST beep: square 1000 Hz, 0.11 s, soft",
		"l": [[SQ, 0, 0.11, 1000, 1000, 0.2, {"duty": 0.5, "c": 0.3, "lp": 0.6}]]},
	&"backup_restore": {"d": 0.64, "db": -9.0, "gap": 800, "poly": 1, "bus": "S", "when": "BACKUP SAVE's revive (after the hit and the still moment)", "desc": "three disk-seek noise ticks from 0.22 s, rising chirps 660>880, 880>1175, 1320>1760 Hz, a noise snap as the floppy breaks",
		"l": [[NO, 0.22, 0.02, 0, 0, 0.3, {"c": 2.0, "hp": 0.4}], [NO, 0.31, 0.02, 0, 0, 0.3, {"c": 2.0, "hp": 0.4}], [NO, 0.40, 0.02, 0, 0, 0.3, {"c": 2.0, "hp": 0.4}],
			[TR, 0.30, 0.06, 660, 880, 0.26, {"c": 1.4}], [TR, 0.41, 0.06, 880, 1175, 0.26, {"c": 1.4}], [TR, 0.50, 0.12, 1320, 1760, 0.22, {"c": 1.6}],
			[NO, 0.50, 0.1, 0, 0, 0.22, {"c": 2.2, "step": 3}]]},
	&"death": {"d": 0.8, "db": -5.0, "gap": 500, "poly": 1, "bus": "S", "when": "the player dies (the run crashes)", "desc": "power-down: saw 330>30 Hz with a slowing wobble, crushed noise, sub drop",
		"l": [[SA, 0, 0.8, 330, 30, 0.36, {"c": 1.1, "vib": 9.0, "vibd": 0.08, "step": 2}], [NO, 0, 0.5, 0, 0, 0.22, {"c": 1.6, "step": 6}], [SI, 0, 0.7, 110, 28, 0.45, {"c": 1.2}]]},
	# --- movement and time ---
	&"dash_card": {"d": 0.14, "db": -12.0, "gap": 100, "poly": 1, "bus": "S", "when": "the player dashes", "desc": "whoosh: high-passed noise swell and a 500>1100 Hz sine streak",
		"l": [[NO, 0, 0.14, 0, 0, 0.28, {"a": 0.04, "c": 1.4, "hp": 0.3}], [SI, 0, 0.1, 500, 1100, 0.12, {"a": 0.02, "c": 1.5}]]},
	&"slow_in": {"d": 0.32, "db": -8.0, "gap": 150, "poly": 1, "bus": "S", "when": "slow motion starts", "desc": "pitch-down whoosh: sine 900>110 Hz, low-passed noise falling, sub 70 Hz swell",
		"l": [[SI, 0, 0.3, 900, 110, 0.32, {"c": 1.2}], [NO, 0, 0.26, 0, 0, 0.2, {"c": 1.5, "lp": 0.2}], [SI, 0.05, 0.27, 70, 55, 0.4, {"a": 0.08, "c": 1.0}]]},
	&"slow_out": {"d": 0.22, "db": -9.0, "gap": 150, "poly": 1, "bus": "S", "when": "slow motion ends", "desc": "rise: sine 140>880 Hz, high-passed noise lift",
		"l": [[SI, 0, 0.2, 140, 880, 0.3, {"a": 0.02, "c": 1.3}], [NO, 0, 0.2, 0, 0, 0.12, {"a": 0.08, "c": 1.5, "hp": 0.4}]]},
	&"slow_drone": {"d": 0.5, "db": -16.0, "gap": 0, "poly": 1, "bus": "S", "when": "loops while slow motion is held", "desc": "soft low drone: 56 Hz and 84 Hz sines with a 4 Hz beat (a seamless half-second loop)",
		"l": [[SI, 0, 0.5, 56, 56, 0.4, {"a": 0.0, "c": 0.0}], [SI, 0, 0.5, 84, 84, 0.22, {"a": 0.0, "c": 0.0}], [SI, 0, 0.5, 60, 60, 0.2, {"a": 0.0, "c": 0.0}]]},
	&"time_tick": {"d": 0.07, "db": -10.0, "gap": 60, "poly": 2, "bus": "S", "when": "a kill refills the slow meter (the TIME x2 pair)", "desc": "glass tick: sine 1760 Hz with a 2640 Hz overtone",
		"l": [[SI, 0, 0.07, 1760, 1760, 0.26, {"c": 2.2}], [SI, 0, 0.05, 2640, 2640, 0.12, {"c": 2.5}]]},
	# --- pickups ---
	&"bit": {"d": 0.06, "db": -12.0, "gap": 25, "poly": 3, "bus": "S", "when": "a bit is picked up (the pitch climbs on a quick chain)", "desc": "blip: square 25% duty 1320 Hz then 1760 Hz",
		"l": [[SQ, 0, 0.025, 1320, 1320, 0.22, {"duty": 0.25, "c": 0.8}], [SQ, 0.025, 0.035, 1760, 1760, 0.22, {"duty": 0.25, "c": 1.6}]]},
	&"heart": {"d": 0.24, "db": -8.0, "gap": 100, "poly": 1, "bus": "S", "when": "a heart is picked up", "desc": "warm two-note: triangle 523 then 784 Hz over a sine octave",
		"l": [[TR, 0, 0.09, 523, 523, 0.34, {"c": 1.0}], [TR, 0.09, 0.15, 784, 784, 0.34, {"c": 1.6}], [SI, 0.09, 0.15, 1568, 1568, 0.1, {"c": 2.0}]]},
	&"gem_xp": {"d": 0.07, "db": -13.0, "gap": 30, "poly": 3, "bus": "S", "when": "an XP gem is picked up (Level-up)", "desc": "soft chime: sine 990>1480 Hz",
		"l": [[SI, 0, 0.07, 990, 1480, 0.3, {"c": 1.6}]]},
	&"keycard": {"d": 0.5, "db": -5.0, "gap": 400, "poly": 1, "bus": "S", "when": "the key card is picked up", "desc": "the important motif: square 659-988-1319-1976 Hz, a fifth under it, long sine ring",
		"l": [[SQ, 0, 0.08, [659.0, 988.0, 1319.0, 1976.0], 0, 0.2, {"duty": 0.25, "c": 0.7}], [TR, 0, 0.08, [330.0, 494.0, 659.0, 988.0], 0, 0.16, {"c": 0.7}], [SI, 0.24, 0.26, 1976, 1976, 0.16, {"c": 1.8}]]},
	# --- rooms ---
	&"door_open": {"d": 0.2, "db": -11.0, "gap": 200, "poly": 1, "bus": "S", "when": "the room's doors light up (it is cleared)", "desc": "servo: square 220>440 Hz with low-pass, latch click",
		"l": [[SQ, 0, 0.16, 220, 440, 0.42, {"lp": 0.3, "c": 1.0}], [NO, 0.16, 0.03, 0, 0, 0.25, {"c": 2.0, "hp": 0.3}]]},
	&"room_clear": {"d": 0.3, "db": -8.0, "gap": 300, "poly": 1, "bus": "S", "when": "the last enemy of a room dies", "desc": "short positive sting: triangle 523-659-784 Hz, square octave tick",
		"l": [[TR, 0, 0.07, [523.0, 659.0, 784.0], 0, 0.3, {"c": 0.8}], [SQ, 0.14, 0.14, 1568, 1568, 0.1, {"duty": 0.25, "c": 2.0}]]},
	# M148 (owner 2026-12-17, mockup v52): THE BOOT SECTOR's living rooms.
	&"cleanse": {"d": 0.7, "db": -12.0, "gap": 400, "poly": 1, "bus": "S", "when": "the cleanse runs out from the last kill (a contaminated room is cleared)", "desc": "rising wash: sine 320>1400 Hz with a high-passed noise swell, after the clear sting",
		"l": [[SI, 0.18, 0.5, 320, 1400, 0.3, {"a": 0.05, "c": 0.9}], [NO, 0.18, 0.45, 0, 0, 0.14, {"a": 0.12, "c": 1.4, "hp": 0.5}]]},
	&"full_clear": {"d": 0.95, "db": -6.0, "gap": 800, "poly": 1, "bus": "S", "when": "M160: FULL STAGE CLEAR (the stage's last fight room cleared)", "desc": "a rising chime: triangle 523-659-784-1047-1319 Hz steps an octave under a 25% square, then a long high sine ring",
		"l": [[TR, 0, 0.09, [523.0, 659.0, 784.0, 1047.0, 1319.0], 0, 0.2, {"c": 0.8}], [SQ, 0, 0.09, [1047.0, 1319.0, 1568.0, 2093.0, 2637.0], 0, 0.07, {"duty": 0.25, "c": 0.8}], [SI, 0.36, 0.55, 2637, 2637, 0.14, {"c": 1.8}]]},
	&"prop_break": {"d": 0.16, "db": -9.0, "gap": 60, "poly": 2, "bus": "S", "when": "a floor prop breaks (cover in THE BOOT SECTOR)", "desc": "crunch: low-passed crushed noise, square 200>80 Hz thud, a high-passed rattle",
		"l": [[NO, 0, 0.12, 0, 0, 0.4, {"c": 1.8, "lp": 0.5, "step": 2}], [SQ, 0, 0.08, 200, 80, 0.2, {"c": 2.0}], [NO, 0.05, 0.08, 0, 0, 0.2, {"c": 2.0, "hp": 0.5}]]},
	&"door_bump": {"d": 0.14, "db": -9.0, "gap": 300, "poly": 1, "bus": "S", "when": "a push at a shut door", "desc": "dull bump: sine 110>60 Hz, metal rattle (noise, band-limited)",
		"l": [[SI, 0, 0.12, 110, 60, 0.5, {"c": 1.8}], [NO, 0, 0.1, 0, 0, 0.2, {"c": 2.0, "lp": 0.4, "step": 3}]]},
	&"boss_door": {"d": 0.62, "db": -6.0, "gap": 500, "poly": 1, "bus": "S", "when": "the key card opens the boss door", "desc": "unlock sequence: three lock clicks rising, a 80>50 Hz sine slide as the door goes, final chord 392+587 Hz",
		"l": [[SQ, 0, 0.05, 700, 700, 0.2, {"duty": 0.2, "c": 2.0}], [SQ, 0.1, 0.05, 880, 880, 0.2, {"duty": 0.2, "c": 2.0}], [SQ, 0.2, 0.05, 1100, 1100, 0.2, {"duty": 0.2, "c": 2.0}],
			[SI, 0.28, 0.34, 80, 50, 0.5, {"a": 0.03, "c": 1.2}], [NO, 0.28, 0.3, 0, 0, 0.14, {"c": 1.5, "lp": 0.2}], [TR, 0.4, 0.22, 392, 392, 0.18, {"c": 1.6}], [TR, 0.4, 0.22, 587, 587, 0.14, {"c": 1.6}]]},
	&"room_whoosh": {"d": 0.16, "db": -17.0, "gap": 150, "poly": 1, "bus": "S", "when": "walking through a door (the room changes)", "desc": "subtle air: low-passed noise swell",
		"l": [[NO, 0, 0.16, 0, 0, 1.3, {"a": 0.06, "c": 1.4, "lp": 0.15}]]},
	# --- modules ---
	&"offer_hop": {"d": 0.22, "db": -11.0, "gap": 200, "poly": 1, "bus": "S", "when": "the mascot hops in with an offer", "desc": "three hop blips: sine 440>660, 520>780, 620>930 Hz",
		"l": [[SI, 0, 0.05, 440, 660, 0.3, {"c": 1.4}], [SI, 0.08, 0.05, 520, 780, 0.3, {"c": 1.4}], [SI, 0.16, 0.06, 620, 930, 0.3, {"c": 1.4}]]},
	&"prompt_pop": {"d": 0.04, "db": -20.0, "gap": 150, "poly": 1, "bus": "U", "when": "an E key cap pops up", "desc": "very quiet pop: sine 700>1000 Hz",
		"l": [[SI, 0, 0.04, 700, 1000, 0.3, {"c": 1.6}]]},
	&"chip_take": {"d": 0.1, "db": -10.0, "gap": 100, "poly": 1, "bus": "S", "when": "a chip is taken (E)", "desc": "pluck: triangle 660>990 Hz, noise tick",
		"l": [[TR, 0, 0.1, 660, 990, 0.32, {"c": 1.6}], [NO, 0, 0.015, 0, 0, 0.2, {"c": 2.0, "hp": 0.5}]]},
	# M147.2 (owner 2026-12-17): the chip's state. M152 (mockup v55b C1): heard as the install's verdict,
	# over its family chord at the end, no longer at the pickup.
	&"chip_proto": {"d": 0.28, "db": -12.0, "gap": 100, "poly": 1, "bus": "S", "when": "install verdict: a prototype (over the done chord)", "desc": "unfinished: triangle 523 Hz, then a falling minor third 440>415 Hz, low-passed",
		"l": [[TR, 0.04, 0.09, 523, 523, 0.3, {"c": 1.6, "lp": 0.5}], [TR, 0.13, 0.14, 440, 415, 0.3, {"c": 1.4, "lp": 0.45}]]},
	&"chip_v1": {"d": 0.16, "db": -13.0, "gap": 100, "poly": 1, "bus": "S", "when": "install verdict: a 1.0 chip (over the done chord)", "desc": "clean certified ding: sine 1319 Hz with a 1976 Hz overtone",
		"l": [[SI, 0.04, 0.12, 1319, 1319, 0.28, {"c": 2.0}], [SI, 0.04, 0.1, 1976, 1976, 0.1, {"c": 2.4}]]},
	&"chip_oc": {"d": 0.24, "db": -11.0, "gap": 100, "poly": 1, "bus": "S", "when": "install verdict: an OVERCLOCKED chip (over the done chord)", "desc": "hot spark-up: square 25% duty 1047-1568-2093 Hz, a crackle and a 2637 Hz ring",
		"l": [[SQ, 0.04, 0.035, [1047.0, 1568.0, 2093.0], 0, 0.18, {"duty": 0.25, "c": 0.8}], [NO, 0.04, 0.05, 0, 0, 0.12, {"c": 2.0, "hp": 0.5, "step": 3}], [SI, 0.14, 0.1, 2637, 2637, 0.1, {"c": 2.2}]]},
	&"inst_fly": {"d": 0.26, "db": -12.0, "gap": 100, "poly": 1, "bus": "S", "when": "install: the chip flies to its bay", "desc": "whirr: square 180>720 Hz with 38 Hz vibrato, low-passed",
		"l": [[SQ, 0, 0.26, 180, 720, 0.45, {"a": 0.02, "vib": 38.0, "vibd": 0.05, "lp": 0.35, "c": 0.6}]]},
	&"inst_seat": {"d": 0.24, "db": -4.0, "gap": 100, "poly": 1, "bus": "S", "when": "install: the chip seats (the hit-stop)", "desc": "CLUNK: noise clack, square 160>70 Hz, sine 85>38 Hz low thump",
		"l": [[NO, 0, 0.04, 0, 0, 0.4, {"c": 2.0, "lp": 0.6}], [SQ, 0, 0.1, 160, 70, 0.2, {"c": 2.0}], [SI, 0, 0.24, 85, 38, 0.7, {"c": 1.5}]]},
	&"inst_trace": {"d": 0.05, "db": -12.0, "gap": 30, "poly": 3, "bus": "S", "when": "install: a trace lights (three, each higher)", "desc": "tick: square 12% duty 880 Hz, played at x1, x1.26, x1.5",
		"l": [[SQ, 0, 0.05, 880, 880, 0.24, {"duty": 0.12, "c": 2.0}]]},
	&"inst_build": {"d": 0.035, "db": -15.0, "gap": 30, "poly": 3, "bus": "S", "when": "install: the widget's frame and panels build", "desc": "relay click: noise tick with a 1500 Hz triangle",
		"l": [[NO, 0, 0.012, 0, 0, 0.3, {"c": 2.0, "hp": 0.4}], [TR, 0, 0.035, 1500, 1200, 0.2, {"c": 2.2}]]},
	&"inst_sweep": {"d": 0.24, "db": -13.0, "gap": 100, "poly": 1, "bus": "S", "when": "install: the gauge sweeps", "desc": "sweep: sine 300>1500 Hz",
		"l": [[SI, 0, 0.24, 300, 1500, 0.28, {"a": 0.02, "c": 0.8}]]},
	&"inst_done_time": {"d": 0.36, "db": -7.0, "gap": 100, "poly": 1, "bus": "S", "when": "install done, a TIME module", "desc": "open fifth, glassy: sines 440 + 660 Hz with slow vibrato, 1320 Hz shimmer",
		"l": [[SI, 0, 0.36, 440, 440, 0.26, {"vib": 6.0, "vibd": 0.01, "c": 1.4}], [SI, 0, 0.36, 660, 660, 0.2, {"vib": 6.0, "vibd": 0.01, "c": 1.4}], [SI, 0.04, 0.3, 1320, 1320, 0.08, {"c": 2.0}]]},
	&"inst_done_loot": {"d": 0.32, "db": -7.0, "gap": 100, "poly": 1, "bus": "S", "when": "install done, a LOOT module", "desc": "bright major arpeggio: square 25% duty 523-659-784-1047 Hz",
		"l": [[SQ, 0, 0.06, [523.0, 659.0, 784.0, 1047.0], 0, 0.2, {"duty": 0.25, "c": 0.8}], [SI, 0.18, 0.14, 2093, 2093, 0.1, {"c": 2.0}]]},
	&"inst_done_risk": {"d": 0.34, "db": -7.0, "gap": 100, "poly": 1, "bus": "S", "when": "install done, a RISK module", "desc": "tense tritone: saw 311 + 440 Hz low-passed, dice rattle (crushed noise)",
		"l": [[SA, 0, 0.34, 311, 311, 0.18, {"lp": 0.4, "c": 1.4}], [SA, 0, 0.34, 440, 440, 0.16, {"lp": 0.4, "c": 1.4}], [NO, 0, 0.1, 0, 0, 0.16, {"c": 1.5, "step": 5}]]},
	&"inst_done_forge": {"d": 0.36, "db": -7.0, "gap": 100, "poly": 1, "bus": "S", "when": "install done, a FORGE module", "desc": "anvil power chord: saw 196 + 294 Hz, metallic 1175 Hz triangle strike",
		"l": [[SA, 0, 0.36, 196, 196, 0.2, {"lp": 0.5, "c": 1.5}], [SA, 0, 0.36, 294, 294, 0.16, {"lp": 0.5, "c": 1.5}], [TR, 0, 0.12, 1175, 1175, 0.2, {"c": 2.5}], [NO, 0, 0.02, 0, 0, 0.25, {"c": 2.0, "hp": 0.5}]]},
	&"inst_done_control": {"d": 0.3, "db": -7.0, "gap": 100, "poly": 1, "bus": "S", "when": "install done, a CONTROL module", "desc": "clean fourth: triangle 392 + 523 Hz, precise 1568 Hz square tick",
		"l": [[TR, 0, 0.3, 392, 392, 0.28, {"c": 1.5}], [TR, 0, 0.3, 523, 523, 0.24, {"c": 1.5}], [SQ, 0, 0.04, 1568, 1568, 0.12, {"duty": 0.12, "c": 2.0}]]},
	&"inst_done_move": {"d": 0.3, "db": -7.0, "gap": 100, "poly": 1, "bus": "S", "when": "install done, a MOVE module (M73)", "desc": "leaping octave: sine 330>660 Hz slide under a 660 + 990 Hz triangle fifth, airy noise tail",
		"l": [[SI, 0, 0.12, 330, 660, 0.26, {"c": 0.9}], [TR, 0.08, 0.22, 660, 660, 0.24, {"c": 1.5}], [TR, 0.08, 0.22, 990, 990, 0.18, {"c": 1.5}], [NO, 0, 0.14, 0, 0, 0.07, {"a": 0.03, "c": 1.5, "hp": 0.5}]]},
	# --- M73: the second batch of modules ---
	&"tele_out": {"d": 0.16, "db": -8.0, "gap": 120, "poly": 1, "bus": "S", "when": "Teleport: the player blinks away (the blast is the bomb's)", "desc": "zip up: square 12% duty 300>2400 Hz, high-passed noise whip",
		"l": [[SQ, 0, 0.12, 300, 2400, 0.22, {"duty": 0.12, "c": 0.9}], [NO, 0, 0.1, 0, 0, 0.16, {"a": 0.01, "c": 1.6, "hp": 0.6}], [SI, 0, 0.08, 150, 80, 0.3, {"c": 2.0}]]},
	&"tele_in": {"d": 0.18, "db": -10.0, "gap": 120, "poly": 1, "bus": "S", "when": "Teleport: the player lands", "desc": "pop back: sine 1800>500 Hz drop, 2600 Hz triangle sparkle",
		"l": [[SI, 0, 0.12, 1800, 500, 0.26, {"c": 1.4}], [TR, 0.05, 0.12, 2600, 2600, 0.12, {"c": 2.2}], [NO, 0, 0.02, 0, 0, 0.2, {"c": 2.5, "hp": 0.5}]]},
	&"crate_break": {"d": 0.2, "db": -8.0, "gap": 60, "poly": 2, "bus": "S", "when": "Crates: a crate breaks", "desc": "wood crack: crushed low-passed noise burst, square 220>90 Hz knock, two plank ticks",
		"l": [[NO, 0, 0.12, 0, 0, 0.4, {"c": 2.0, "lp": 0.4, "step": 3}], [SQ, 0, 0.07, 220, 90, 0.26, {"c": 1.8}], [TR, 0.07, 0.03, 700, 500, 0.18, {"c": 2.0}], [TR, 0.12, 0.03, 520, 380, 0.14, {"c": 2.0}]]},
	&"crate_buff": {"d": 0.26, "db": -8.0, "gap": 150, "poly": 1, "bus": "S", "when": "Crates: a crate gives a room buff", "desc": "power-up: triangle 523-784-1047 Hz steps, 2093 Hz sine ring",
		"l": [[TR, 0, 0.06, [523.0, 784.0, 1047.0], 0, 0.26, {"c": 0.9}], [SI, 0.14, 0.12, 2093, 2093, 0.1, {"c": 2.0}]]},
	&"champ_spawn": {"d": 0.4, "db": -7.0, "gap": 400, "poly": 1, "bus": "S", "when": "Champion: a room's champion stands up", "desc": "herald: saw 147-196 Hz two-note horn, low-passed, 73 Hz sine under it",
		"l": [[SA, 0, 0.19, [147.0, 196.0], 0, 0.26, {"lp": 0.45, "c": 0.7}], [SI, 0, 0.4, 73, 73, 0.3, {"c": 1.3}], [NO, 0, 0.03, 0, 0, 0.14, {"c": 2.0, "lp": 0.4}]]},
	&"champ_kill": {"d": 0.42, "db": -6.0, "gap": 400, "poly": 1, "bus": "S", "when": "Champion: it dies and its bounty is paid", "desc": "bounty: square 25% duty 392-523-659-1047 Hz, 2093 Hz sine shine, low 98>49 Hz thud",
		"l": [[SQ, 0, 0.07, [392.0, 523.0, 659.0, 1047.0], 0, 0.2, {"duty": 0.25, "c": 0.8}], [SI, 0.24, 0.18, 2093, 2093, 0.1, {"c": 2.0}], [SI, 0, 0.14, 98, 49, 0.4, {"c": 1.8}]]},
	&"room_seal": {"d": 0.3, "db": -7.0, "gap": 300, "poly": 1, "bus": "S", "when": "Locked room: the doors shut behind the player", "desc": "bars drop: sine 120>45 Hz slam, metal rattle (band-limited noise), 311 Hz saw sting",
		"l": [[SI, 0, 0.16, 120, 45, 0.5, {"c": 1.8}], [NO, 0, 0.12, 0, 0, 0.26, {"c": 1.8, "lp": 0.6, "hp": 0.2}], [SA, 0.04, 0.24, 311, 300, 0.12, {"lp": 0.4, "c": 1.5}]]},
	&"cache_open": {"d": 0.36, "db": -7.0, "gap": 300, "poly": 1, "bus": "S", "when": "Locked room: the data cache opens", "desc": "latch and data: noise click, sine 784-988-1175-1568 Hz run, soft 2349 Hz shimmer",
		"l": [[NO, 0, 0.03, 0, 0, 0.3, {"c": 2.2, "lp": 0.6}], [SI, 0.03, 0.06, [784.0, 988.0, 1175.0, 1568.0], 0, 0.24, {"c": 0.9}], [SI, 0.2, 0.16, 2349, 2349, 0.08, {"c": 2.0}]]},
	&"timer_beat": {"d": 0.3, "db": -7.0, "gap": 300, "poly": 1, "bus": "S", "when": "Timer: the room is cleared under par", "desc": "bell twice: sine 1319 Hz and 1760 Hz dings with a 2637 Hz overtone",
		"l": [[SI, 0, 0.14, 1319, 1319, 0.26, {"c": 2.2}], [SI, 0.1, 0.2, 1760, 1760, 0.26, {"c": 2.0}], [SI, 0.1, 0.16, 2637, 2637, 0.08, {"c": 2.4}]]},
	&"timer_over": {"d": 0.24, "db": -11.0, "gap": 300, "poly": 1, "bus": "S", "when": "Timer: the par passes (no penalty)", "desc": "clock winds down: triangle 440>220 Hz with a slow wobble, one soft tick",
		"l": [[TR, 0, 0.24, 440, 220, 0.26, {"vib": 9.0, "vibd": 0.03, "c": 1.2}], [NO, 0, 0.015, 0, 0, 0.2, {"c": 2.0, "hp": 0.5}]]},
	# --- M75: the third batch of modules ---
	&"inst_done_chaos": {"d": 0.34, "db": -7.0, "gap": 100, "poly": 1, "bus": "S", "when": "install done, a CHAOS module (M75)", "desc": "wobbling mutation: square 30% duty 330>494 Hz with a fast vibrato, 988 Hz sine blip",
		"l": [[SQ, 0, 0.3, 330, 494, 0.2, {"duty": 0.3, "vib": 14.0, "vibd": 0.04, "c": 1.2}], [SI, 0.16, 0.12, 988, 988, 0.14, {"c": 2.0}]]},
	&"inst_done_map": {"d": 0.32, "db": -7.0, "gap": 100, "poly": 1, "bus": "S", "when": "install done, a MAP module (M75)", "desc": "map unrolls: triangle 262-392-523 Hz steps, a papery noise brush",
		"l": [[TR, 0, 0.08, [262.0, 392.0, 523.0], 0, 0.26, {"c": 1.2}], [NO, 0, 0.2, 0, 0, 0.08, {"a": 0.04, "c": 1.4, "hp": 0.4}]]},
	&"hook_throw": {"d": 0.14, "db": -10.0, "gap": 120, "poly": 1, "bus": "S", "when": "Grapple: the hook flies out", "desc": "chain whip: noise burst high-passed, square 900>1500 Hz zip",
		"l": [[NO, 0, 0.1, 0, 0, 0.18, {"a": 0.005, "c": 1.6, "hp": 0.6}], [SQ, 0, 0.1, 900, 1500, 0.12, {"duty": 0.15, "c": 1.0}]]},
	# M108: the Katana and the Parry.
	&"blade_swing": {"d": 0.1, "db": -11.0, "gap": 60, "poly": 2, "bus": "S", "when": "Katana: a cut", "desc": "air cut: high-passed noise swish falling, a thin 1800>700 Hz sine edge",
		"l": [[NO, 0, 0.09, 0, 0, 0.26, {"a": 0.01, "c": 1.4, "hp": 0.55}], [SI, 0, 0.08, 1800, 700, 0.1, {"c": 1.6}]]},
	&"blade_wave": {"d": 0.16, "db": -12.0, "gap": 60, "poly": 2, "bus": "S", "when": "Katana overclocked: the sword wave leaves", "desc": "hum streak: triangle 700>1400 Hz, soft noise tail",
		"l": [[TR, 0, 0.14, 700, 1400, 0.2, {"a": 0.01, "c": 1.2}], [NO, 0, 0.12, 0, 0, 0.08, {"c": 1.6, "hp": 0.4}]]},
	&"blade_strike": {"d": 0.22, "db": -7.0, "gap": 120, "poly": 1, "bus": "S", "when": "ONE CUT: the shadow strike", "desc": "one clean cut: noise snap, square 12% duty 2600>500 Hz, a 90>45 Hz sine thud",
		"l": [[NO, 0, 0.03, 0, 0, 0.4, {"c": 2.5, "hp": 0.5}], [SQ, 0, 0.12, 2600, 500, 0.2, {"duty": 0.12, "c": 1.8}], [SI, 0.02, 0.2, 90, 45, 0.45, {"c": 1.8}]]},
	&"parry_stance": {"d": 0.07, "db": -13.0, "gap": 80, "poly": 1, "bus": "S", "when": "Parry: the stance starts", "desc": "guard up: a 620 Hz triangle tick and a short noise breath",
		"l": [[TR, 0, 0.05, 620, 560, 0.24, {"c": 1.6}], [NO, 0, 0.06, 0, 0, 0.08, {"a": 0.01, "c": 1.5, "hp": 0.5}]]},
	&"parry_hit": {"d": 0.24, "db": -7.0, "gap": 60, "poly": 2, "bus": "S", "when": "Parry: a shot or a touch is parried", "desc": "steel ring: 2100 + 3150 Hz sines ringing out, a noise clank, a square 1400 Hz ping",
		"l": [[SI, 0, 0.24, 2100, 2080, 0.22, {"c": 2.2}], [SI, 0, 0.2, 3150, 3120, 0.12, {"c": 2.6}], [NO, 0, 0.025, 0, 0, 0.35, {"c": 2.5, "hp": 0.4}], [SQ, 0, 0.05, 1400, 1400, 0.12, {"duty": 0.25, "c": 1.8}]]},
	# M109: the Transform and the Trainer.
	&"beast_on": {"d": 0.4, "db": -7.0, "gap": 200, "poly": 1, "bus": "S", "when": "Transform: the beast form starts", "desc": "a growl rising: saw 70>180 Hz low-passed, a square 110>260 Hz under it, a noise breath",
		"l": [[SA, 0, 0.38, 70, 180, 0.34, {"lp": 0.4, "c": 1.2}], [SQ, 0.04, 0.3, 110, 260, 0.14, {"duty": 0.3, "c": 1.4}], [NO, 0, 0.2, 0, 0, 0.1, {"a": 0.02, "c": 1.5, "hp": 0.3}]]},
	&"beast_swipe": {"d": 0.12, "db": -9.0, "gap": 60, "poly": 2, "bus": "S", "when": "Transform: the claws swipe (lower: the leap leaves)", "desc": "three claws: a wide noise swish, a saw 500>160 Hz rip",
		"l": [[NO, 0, 0.11, 0, 0, 0.32, {"a": 0.008, "c": 1.3, "hp": 0.35}], [SA, 0, 0.09, 500, 160, 0.16, {"lp": 0.6, "c": 1.5}]]},
	&"beast_slam": {"d": 0.3, "db": -5.0, "gap": 150, "poly": 1, "bus": "S", "when": "Transform 1.0: the leap lands", "desc": "a heavy landing: sine 120>38 Hz thud, a low-passed noise crunch",
		"l": [[SI, 0, 0.28, 120, 38, 0.55, {"c": 1.8}], [NO, 0, 0.14, 0, 0, 0.3, {"c": 2.0, "lp": 0.35}]]},
	&"beast_roar": {"d": 0.6, "db": -5.0, "gap": 300, "poly": 1, "bus": "S", "when": "Transform overclocked: the form ends on a roar (higher: the elite's attack, evolved)", "desc": "a roar: saw 160>60 Hz with a slow wobble, a square 90 Hz body, noise on top",
		"l": [[SA, 0, 0.58, 160, 60, 0.36, {"lp": 0.5, "c": 1.1}], [SQ, 0, 0.5, 92, 80, 0.16, {"duty": 0.4, "c": 1.2}], [NO, 0.02, 0.45, 0, 0, 0.16, {"a": 0.03, "c": 1.3, "hp": 0.25}]]},
	&"monster_capture": {"d": 0.3, "db": -8.0, "gap": 150, "poly": 1, "bus": "S", "when": "Trainer: an enemy is captured", "desc": "caught: a triangle 330>660 Hz sweep, then two 880 + 1320 Hz chirps",
		"l": [[TR, 0, 0.14, 330, 660, 0.26, {"c": 1.3}], [SI, 0.14, 0.07, 880, 880, 0.2, {"c": 1.6}], [SI, 0.22, 0.08, 1320, 1320, 0.2, {"c": 1.6}]]},
	&"monster_level": {"d": 0.28, "db": -9.0, "gap": 150, "poly": 1, "bus": "S", "when": "Trainer: a monster gains a level", "desc": "three rising triangle notes 523 / 659 / 784 Hz",
		"l": [[TR, 0, 0.09, 523, 523, 0.22, {"c": 1.5}], [TR, 0.09, 0.09, 659, 659, 0.22, {"c": 1.5}], [TR, 0.18, 0.1, 784, 784, 0.24, {"c": 1.5}]]},
	&"monster_down": {"d": 0.3, "db": -10.0, "gap": 150, "poly": 1, "bus": "S", "when": "Trainer: a monster falls asleep", "desc": "a falling sigh: triangle 440>180 Hz, a soft noise tail",
		"l": [[TR, 0, 0.28, 440, 180, 0.22, {"c": 1.2}], [NO, 0.05, 0.2, 0, 0, 0.06, {"c": 1.6, "hp": 0.4}]]},
	&"hook_pull": {"d": 0.18, "db": -9.0, "gap": 120, "poly": 1, "bus": "S", "when": "Grapple: an enemy is pulled in", "desc": "reel in: saw 220>440 Hz low-passed, ratchet ticks",
		"l": [[SA, 0, 0.18, 220, 440, 0.2, {"lp": 0.5, "c": 1.2}], [NO, 0, 0.16, 0, 0, 0.1, {"c": 1.5, "step": 6}]]},
	&"flask_drink": {"d": 0.3, "db": -9.0, "gap": 200, "poly": 1, "bus": "S", "when": "Flask: a drink", "desc": "gulp and glow: sine 300>180 Hz gulp, then 660 + 990 Hz sines rising",
		"l": [[SI, 0, 0.1, 300, 180, 0.3, {"c": 1.2}], [SI, 0.1, 0.2, 660, 880, 0.16, {"c": 1.4}], [SI, 0.12, 0.18, 990, 1320, 0.1, {"c": 1.6}]]},
	&"piggy_shot": {"d": 0.08, "db": -15.0, "gap": 90, "poly": 2, "bus": "S", "when": "Bank: the piggy shoots", "desc": "small pop: square 25% duty 700>400 Hz",
		"l": [[SQ, 0, 0.07, 700, 400, 0.2, {"duty": 0.25, "c": 1.4}]]},
	&"rule_on": {"d": 0.3, "db": -10.0, "gap": 300, "poly": 1, "bus": "S", "when": "Mutation: a room rule is on", "desc": "warped chime: triangle 523>587 Hz with wide vibrato, 1046 Hz sine echo",
		"l": [[TR, 0, 0.26, 523, 587, 0.22, {"vib": 7.0, "vibd": 0.05, "c": 1.2}], [SI, 0.1, 0.18, 1046, 1046, 0.1, {"c": 1.8}]]},
	# M78a (v16 positional slots): the couplers and the drag-swap (the tag pairs' zip and stamp are gone).
	&"link_click": {"d": 0.08, "db": -9.0, "gap": 60, "poly": 2, "bus": "S", "when": "a combo's teeth bite (the snap's slam)", "desc": "relay click: high-passed noise tick, square 25% duty 2400>1800 Hz snap, sine 900>700 Hz body",
		"l": [[NO, 0, 0.012, 0, 0, 0.35, {"c": 2.5, "hp": 0.6}], [SQ, 0.004, 0.03, 2400, 1800, 0.2, {"duty": 0.25, "c": 2.0}], [SI, 0.01, 0.07, 900, 700, 0.3, {"c": 1.8}]]},
	&"link_pop": {"d": 0.09, "db": -11.0, "gap": 60, "poly": 2, "bus": "S", "when": "a combo's teeth unmesh (a link breaks)", "desc": "dull pop: sine 520>220 Hz, low-passed noise tick",
		"l": [[SI, 0, 0.08, 520, 220, 0.4, {"c": 1.6}], [NO, 0, 0.02, 0, 0, 0.25, {"c": 2.0, "lp": 0.3}]]},
	&"unit_lift": {"d": 0.07, "db": -12.0, "gap": 80, "poly": 1, "bus": "U", "when": "the mouse lifts a unit off the tower (the drag-swap)", "desc": "soft lift: triangle 300>620 Hz, a tiny high-passed tick",
		"l": [[TR, 0, 0.06, 300, 620, 0.45, {"c": 1.2}], [NO, 0, 0.01, 0, 0, 0.2, {"c": 2.0, "hp": 0.5}]]},
	&"unit_drop": {"d": 0.13, "db": -10.0, "gap": 80, "poly": 1, "bus": "S", "when": "dropped units slide into their new bays", "desc": "slide and seat: low-passed noise slide, square 180>120 Hz thunk at its end",
		"l": [[NO, 0, 0.1, 0, 0, 0.25, {"c": 1.0, "lp": 0.25}], [SQ, 0.08, 0.05, 180, 120, 0.3, {"duty": 0.5, "c": 2.0, "lp": 0.4}]]},
	&"eject": {"d": 0.3, "db": -8.0, "gap": 150, "poly": 1, "bus": "S", "when": "a module is ejected", "desc": "power-down: square 500>90 Hz low-passed, then a spring pop (sine 300>900 Hz)",
		"l": [[SQ, 0, 0.2, 500, 90, 0.22, {"lp": 0.35, "c": 1.0}], [SI, 0.2, 0.08, 300, 900, 0.3, {"c": 1.6}], [NO, 0.2, 0.02, 0, 0, 0.25, {"c": 2.0}]]},
	&"chip_land": {"d": 0.14, "db": -10.0, "gap": 100, "poly": 1, "bus": "S", "when": "an ejected chip lands on the floor", "desc": "plastic clack and a small bounce: two triangle ticks 900, 1100 Hz, sine 140 Hz tap",
		"l": [[TR, 0, 0.03, 900, 700, 0.3, {"c": 2.0}], [SI, 0, 0.06, 140, 90, 0.35, {"c": 2.0}], [TR, 0.09, 0.03, 1100, 900, 0.18, {"c": 2.0}]]},
	&"swap_open": {"d": 0.14, "db": -12.0, "gap": 150, "poly": 1, "bus": "U", "when": "the swap opens (the card is full)", "desc": "question: square 440 then 392 Hz, 25% duty",
		"l": [[SQ, 0, 0.06, 440, 440, 0.2, {"duty": 0.25, "c": 1.0}], [SQ, 0.07, 0.07, 392, 392, 0.2, {"duty": 0.25, "c": 1.5}]]},
	&"swap_move": {"d": 0.03, "db": -16.0, "gap": 30, "poly": 2, "bus": "U", "when": "the swap's choice moves", "desc": "tick: triangle 1000 Hz",
		"l": [[TR, 0, 0.03, 1000, 950, 0.3, {"c": 2.0}]]},
	&"swap_cancel": {"d": 0.1, "db": -13.0, "gap": 100, "poly": 1, "bus": "U", "when": "the swap is cancelled", "desc": "soft down: triangle 500>330 Hz",
		"l": [[TR, 0, 0.1, 500, 330, 0.28, {"c": 1.4}]]},
	# --- Booster ---
	&"pack_ready": {"d": 0.2, "db": -8.0, "gap": 200, "poly": 1, "bus": "S", "when": "the Booster's gauge fills: a pack waits", "desc": "ready ding: square 1047 then 1568 Hz, 25% duty, sine ring",
		"l": [[SQ, 0, 0.06, 1047, 1047, 0.2, {"duty": 0.25, "c": 0.9}], [SQ, 0.06, 0.14, 1568, 1568, 0.2, {"duty": 0.25, "c": 1.8}], [SI, 0.06, 0.14, 3136, 3136, 0.06, {"c": 2.0}]]},
	&"pack_rise": {"d": 0.22, "db": -11.0, "gap": 150, "poly": 1, "bus": "U", "when": "a pack rises (F)", "desc": "lift: sine 220>660 Hz, soft noise",
		"l": [[SI, 0, 0.22, 220, 660, 0.3, {"a": 0.02, "c": 0.9}], [NO, 0, 0.2, 0, 0, 0.08, {"a": 0.05, "c": 1.2, "lp": 0.3}]]},
	&"pack_shake": {"d": 0.12, "db": -12.0, "gap": 100, "poly": 1, "bus": "U", "when": "the pack shakes", "desc": "rattle: crushed noise in three bursts",
		"l": [[NO, 0, 0.03, 0, 0, 0.3, {"c": 1.5, "step": 4}], [NO, 0.045, 0.03, 0, 0, 0.3, {"c": 1.5, "step": 4}], [NO, 0.09, 0.03, 0, 0, 0.3, {"c": 1.5, "step": 4}]]},
	&"pack_rip": {"d": 0.16, "db": -9.0, "gap": 150, "poly": 1, "bus": "U", "when": "the pack tears", "desc": "noise rip: high-passed noise with a rising crush, 1200>300 Hz saw scratch",
		"l": [[NO, 0, 0.16, 0, 0, 0.4, {"a": 0.01, "c": 1.2, "hp": 0.35}], [SA, 0, 0.12, 1200, 300, 0.1, {"c": 1.2, "step": 3}]]},
	&"pack_flip": {"d": 0.06, "db": -11.0, "gap": 40, "poly": 3, "bus": "U", "when": "a pack card flips (three, each higher)", "desc": "flick: noise tick and a 784 Hz triangle, played at x1, x1.19, x1.41",
		"l": [[NO, 0, 0.02, 0, 0, 0.25, {"c": 2.0, "hp": 0.3}], [TR, 0.005, 0.055, 784, 784, 0.28, {"c": 1.8}]]},
	&"pick_hover": {"d": 0.025, "db": -19.0, "gap": 40, "poly": 2, "bus": "U", "when": "the cursor reaches a card or a tile", "desc": "tiny tick: sine 1200 Hz",
		"l": [[SI, 0, 0.025, 1200, 1200, 0.3, {"c": 2.0}]]},
	&"pick_take": {"d": 0.2, "db": -8.0, "gap": 100, "poly": 1, "bus": "U", "when": "a pack card is taken (and stamped on the weapon card)", "desc": "take and stamp: triangle 660>1320 Hz, then a noise slap with a 150 Hz sine",
		"l": [[TR, 0, 0.09, 660, 1320, 0.28, {"c": 1.2}], [NO, 0.1, 0.03, 0, 0, 0.3, {"c": 2.0}], [SI, 0.1, 0.1, 150, 80, 0.4, {"c": 1.8}]]},
	&"pick_skip": {"d": 0.1, "db": -13.0, "gap": 100, "poly": 1, "bus": "U", "when": "a pack is skipped", "desc": "shrug: triangle 440>300 Hz",
		"l": [[TR, 0, 0.1, 440, 300, 0.28, {"c": 1.4}]]},
	# --- Level-up ---
	&"level_sting": {"d": 0.34, "db": -6.0, "gap": 200, "poly": 1, "bus": "S", "when": "a level is reached (the choice opens)", "desc": "level sting: square 392-523-659-784 Hz, saw fifth under, sine top",
		"l": [[SQ, 0, 0.055, [392.0, 523.0, 659.0, 784.0], 0, 0.2, {"duty": 0.25, "c": 0.7}], [SA, 0, 0.22, 196, 196, 0.12, {"lp": 0.4, "c": 1.2}], [SI, 0.165, 0.17, 1568, 1568, 0.12, {"c": 1.8}]]},
	&"level_ok": {"d": 0.09, "db": -9.0, "gap": 100, "poly": 1, "bus": "U", "when": "a level's choice is confirmed (the pip snaps in)", "desc": "pip snap: noise tick, square 988>1319 Hz",
		"l": [[NO, 0, 0.015, 0, 0, 0.3, {"c": 2.0, "hp": 0.4}], [SQ, 0.01, 0.08, 988, 1319, 0.2, {"duty": 0.25, "c": 1.6}]]},
	&"rank_gild": {"d": 0.36, "db": -9.0, "gap": 200, "poly": 1, "bus": "S", "when": "a weapon reaches the rank cap (its card turns gold)", "desc": "shimmer: sine arpeggio 1568-1976-2349-3136 Hz with vibrato tail",
		"l": [[SI, 0, 0.05, [1568.0, 1976.0, 2349.0, 3136.0], 0, 0.2, {"c": 0.8}], [SI, 0.2, 0.16, 3136, 3136, 0.12, {"vib": 12.0, "vibd": 0.02, "c": 1.6}]]},
	# --- Gold reel ---
	&"reel_tick": {"d": 0.025, "db": -14.0, "gap": 45, "poly": 2, "bus": "S", "when": "the reel spins over a kill (a tick per symbol)", "desc": "ratchet tick: square 12% duty 1500 Hz",
		"l": [[SQ, 0, 0.025, 1500, 1300, 0.26, {"duty": 0.12, "c": 2.0}]]},
	&"reel_stop": {"d": 0.07, "db": -10.0, "gap": 60, "poly": 2, "bus": "S", "when": "the reel stops", "desc": "clack: noise tick and a 240>120 Hz sine",
		"l": [[NO, 0, 0.02, 0, 0, 0.3, {"c": 2.0}], [SI, 0, 0.07, 240, 120, 0.4, {"c": 2.0}]]},
	&"reel_coin": {"d": 0.16, "db": -9.0, "gap": 60, "poly": 2, "bus": "S", "when": "the reel pays bits", "desc": "coin: square 12% duty 1319 then 1976 Hz",
		"l": [[SQ, 0, 0.04, 1319, 1319, 0.2, {"duty": 0.12, "c": 0.8}], [SQ, 0.04, 0.12, 1976, 1976, 0.2, {"duty": 0.12, "c": 1.8}]]},
	&"reel_gem": {"d": 0.22, "db": -8.0, "gap": 60, "poly": 2, "bus": "S", "when": "the reel pays a gem (many bits)", "desc": "crystal: sine 1760-2217-2637 Hz with a long top note",
		"l": [[SI, 0, 0.04, [1760.0, 2217.0], 0, 0.24, {"c": 0.8}], [SI, 0.08, 0.14, 2637, 2637, 0.24, {"vib": 9.0, "vibd": 0.01, "c": 1.8}]]},
	&"reel_heart": {"d": 0.22, "db": -8.0, "gap": 60, "poly": 2, "bus": "S", "when": "the reel pays a heart", "desc": "warm: triangle 587 then 880 Hz",
		"l": [[TR, 0, 0.08, 587, 587, 0.34, {"c": 1.0}], [TR, 0.08, 0.14, 880, 880, 0.34, {"c": 1.6}]]},
	&"reel_seven": {"d": 0.42, "db": -6.0, "gap": 200, "poly": 1, "bus": "S", "when": "the reel shows a seven (the jackpot)", "desc": "small fanfare: square 784-988-1175-1568 Hz, harmony a third under, held top",
		"l": [[SQ, 0, 0.06, [784.0, 988.0, 1175.0], 0, 0.2, {"duty": 0.25, "c": 0.7}], [TR, 0, 0.06, [622.0, 784.0, 988.0], 0, 0.14, {"c": 0.7}], [SQ, 0.18, 0.24, 1568, 1568, 0.2, {"duty": 0.25, "vib": 8.0, "vibd": 0.01, "c": 1.5}], [TR, 0.18, 0.24, 1175, 1175, 0.12, {"c": 1.5}]]},
	&"reel_skull": {"d": 0.2, "db": -8.0, "gap": 60, "poly": 2, "bus": "S", "when": "the reel shows a skull (nothing)", "desc": "thud: sine 120>45 Hz, crushed saw 90 Hz",
		"l": [[SI, 0, 0.2, 120, 45, 0.55, {"c": 1.6}], [SA, 0, 0.1, 90, 70, 0.16, {"c": 1.5, "step": 4}]]},
	# --- tells, the elite, the boss ---
	&"tell_ping": {"d": 0.09, "db": -15.0, "gap": 180, "poly": 1, "bus": "S", "when": "Anticipation: an enemy winds up", "desc": "soft ping: sine 1480 Hz with a 2220 Hz overtone",
		"l": [[SI, 0, 0.09, 1480, 1480, 0.3, {"c": 2.0}], [SI, 0, 0.06, 2220, 2220, 0.1, {"c": 2.5}]]},
	&"elite_tell": {"d": 0.3, "db": -8.0, "gap": 200, "poly": 1, "bus": "S", "when": "the elite winds up its ring", "desc": "charge-up: saw 110>440 Hz low-passed with 20 Hz vibrato",
		"l": [[SA, 0, 0.3, 110, 440, 0.5, {"a": 0.05, "lp": 0.4, "vib": 20.0, "vibd": 0.04, "c": 0.4}]]},
	&"elite_fire": {"d": 0.18, "db": -7.0, "gap": 150, "poly": 1, "bus": "S", "when": "the elite throws its ring", "desc": "burst: square 440>110 Hz, noise ring-out, sine 90 Hz",
		"l": [[SQ, 0, 0.14, 440, 110, 0.22, {"c": 1.6}], [NO, 0, 0.16, 0, 0, 0.22, {"c": 2.0, "hp": 0.2}], [SI, 0, 0.16, 90, 50, 0.4, {"c": 1.6}]]},
	&"boss_intro": {"d": 0.6, "db": -4.0, "gap": 800, "poly": 1, "bus": "S", "when": "the boss room seals behind the player", "desc": "intro hit: sine 60>30 Hz slam, saw 73 + 110 Hz growl, crushed noise crash",
		"l": [[SI, 0, 0.6, 60, 30, 0.7, {"c": 1.4}], [SA, 0, 0.5, 73, 73, 0.2, {"lp": 0.3, "c": 1.2}], [SA, 0, 0.5, 110, 104, 0.16, {"lp": 0.3, "c": 1.2}], [NO, 0, 0.3, 0, 0, 0.3, {"c": 2.0, "step": 3}]]},
	&"boss_tell_ring": {"d": 0.3, "db": -7.0, "gap": 200, "poly": 1, "bus": "S", "when": "the boss telegraphs its ring", "desc": "rising siren: square 330>660 Hz, 25% duty, 14 Hz vibrato",
		"l": [[SQ, 0, 0.3, 330, 660, 0.4, {"a": 0.03, "duty": 0.25, "vib": 14.0, "vibd": 0.04, "c": 0.4}]]},
	&"boss_tell_charge": {"d": 0.34, "db": -7.0, "gap": 200, "poly": 1, "bus": "S", "when": "the boss telegraphs its charge", "desc": "revving growl: saw 55>165 Hz with a speeding 12 Hz chop, low-passed",
		"l": [[SA, 0, 0.34, 55, 165, 0.4, {"a": 0.03, "lp": 0.35, "vib": 12.0, "vibd": 0.15, "c": 0.3}]]},
	&"boss_tell_bugs": {"d": 0.3, "db": -8.0, "gap": 200, "poly": 1, "bus": "S", "when": "the boss calls bugs", "desc": "chittering call: five square blips 1400-1100-1500-1000-1300 Hz, crushed",
		"l": [[SQ, 0, 0.05, [1400.0, 1100.0, 1500.0, 1000.0, 1300.0], 0, 0.36, {"duty": 0.3, "c": 1.2, "step": 3}]]},
	&"boss_tell_corrupt": {"d": 0.34, "db": -8.0, "gap": 200, "poly": 1, "bus": "S", "when": "the boss telegraphs its corrupt zones", "desc": "falling digital drone: square 880>220 Hz heavily crushed, noise hiss under",
		"l": [[SQ, 0, 0.34, 880, 220, 0.34, {"a": 0.02, "step": 8, "c": 0.5}], [NO, 0, 0.34, 0, 0, 0.16, {"a": 0.05, "step": 10, "c": 0.6}]]},
	&"boss_fire_ring": {"d": 0.2, "db": -6.0, "gap": 100, "poly": 2, "bus": "S", "when": "the boss throws a ring", "desc": "burst: square 660>165 Hz, noise spray, sine 80 Hz",
		"l": [[SQ, 0, 0.16, 660, 165, 0.22, {"duty": 0.25, "c": 1.6}], [NO, 0, 0.18, 0, 0, 0.24, {"c": 2.0, "hp": 0.2}], [SI, 0, 0.2, 80, 45, 0.45, {"c": 1.6}]]},
	&"boss_fire_charge": {"d": 0.3, "db": -5.0, "gap": 100, "poly": 1, "bus": "S", "when": "the boss rushes", "desc": "lunge: noise roar swelling, saw 165>55 Hz, sine 70 Hz body",
		"l": [[NO, 0, 0.3, 0, 0, 0.3, {"a": 0.05, "c": 1.2, "lp": 0.3}], [SA, 0, 0.26, 165, 55, 0.3, {"lp": 0.4, "c": 1.2}], [SI, 0, 0.28, 70, 40, 0.45, {"c": 1.2}]]},
	&"boss_fire_bugs": {"d": 0.2, "db": -7.0, "gap": 100, "poly": 1, "bus": "S", "when": "the called bugs land", "desc": "three wet pops: sine 500>150, 420>130, 560>170 Hz",
		"l": [[SI, 0, 0.07, 500, 150, 0.4, {"c": 1.8}], [SI, 0.06, 0.07, 420, 130, 0.4, {"c": 1.8}], [SI, 0.12, 0.08, 560, 170, 0.4, {"c": 1.8}]]},
	&"boss_fire_corrupt": {"d": 0.26, "db": -6.0, "gap": 100, "poly": 1, "bus": "S", "when": "the corrupt zones go live", "desc": "bit-crushed crash: noise held 12 samples, square 110 Hz crushed",
		"l": [[NO, 0, 0.26, 0, 0, 0.36, {"c": 1.6, "step": 12}], [SQ, 0, 0.2, 110, 82, 0.2, {"step": 6, "c": 1.4}]]},
	&"boss_hit": {"d": 0.09, "db": -8.0, "gap": 40, "poly": 3, "bus": "S", "when": "a shot hurts the boss", "desc": "meaty tick: square 220>90 Hz, sine 120>60 Hz, noise snap",
		"l": [[SQ, 0, 0.07, 220, 90, 0.22, {"c": 2.0}], [SI, 0, 0.09, 120, 60, 0.4, {"c": 2.0}], [NO, 0, 0.03, 0, 0, 0.22, {"c": 2.5}]]},
	&"boss_phase": {"d": 0.56, "db": -4.0, "gap": 800, "poly": 1, "bus": "S", "when": "the boss shifts to phase 2", "desc": "glitch burst: six stuttered crushed square chunks at jumping pitches, crushed noise, sub hit",
		"l": [[SQ, 0, 0.06, [220.0, 880.0, 165.0, 1320.0, 110.0, 660.0], 0, 0.22, {"step": 7, "c": 0.3}], [NO, 0, 0.5, 0, 0, 0.2, {"step": 14, "c": 1.0}], [SI, 0, 0.5, 70, 32, 0.55, {"c": 1.3}]]},
	&"boss_tear": {"d": 0.07, "db": -14.0, "gap": 220, "poly": 1, "bus": "S", "when": "the room's tiles tear at a boss attack", "desc": "digital artefact: crushed square 1760>220 Hz, noise held 16 samples",
		"l": [[SQ, 0, 0.07, 1760, 220, 0.2, {"step": 9, "c": 1.0}], [NO, 0, 0.05, 0, 0, 0.16, {"step": 16, "c": 1.0}]]},
	&"boss_death": {"d": 1.3, "db": -4.0, "gap": 2000, "poly": 1, "bus": "S", "when": "the boss dies and glitches out", "desc": "descending stutter (eight crushed square chunks 880 down to 110 Hz, noise, sub), then a clean resolve: sines 262 + 392 + 523 Hz",
		"l": [[SQ, 0, 0.09, [880.0, 660.0, 740.0, 440.0, 494.0, 220.0, 165.0, 110.0], 0, 0.22, {"step": 6, "c": 0.4}], [NO, 0, 0.72, 0, 0, 0.18, {"step": 12, "c": 0.8}], [SI, 0, 0.72, 90, 30, 0.45, {"c": 1.0}],
			[SI, 0.76, 0.54, 262, 262, 0.22, {"a": 0.02, "c": 1.6}], [SI, 0.76, 0.54, 392, 392, 0.18, {"a": 0.02, "c": 1.6}], [SI, 0.76, 0.54, 523, 523, 0.16, {"a": 0.02, "c": 1.6}]]},
	&"reward_chip": {"d": 0.3, "db": -7.0, "gap": 300, "poly": 1, "bus": "S", "when": "the boss's reward chip appears", "desc": "reveal: sine 523-784-1047 Hz, triangle octave, sparkle 2093 Hz",
		"l": [[SI, 0, 0.07, [523.0, 784.0, 1047.0], 0, 0.28, {"c": 0.8}], [TR, 0, 0.07, [262.0, 392.0, 523.0], 0, 0.14, {"c": 0.8}], [SI, 0.2, 0.1, 2093, 2093, 0.1, {"c": 2.0}]]},
	# --- the fountain, the terminal, the run ---
	&"fountain_use": {"d": 0.4, "db": -7.0, "gap": 300, "poly": 1, "bus": "S", "when": "the restore station heals", "desc": "rising sparkle: sine 523-659-784-1047-1319-1568 Hz, soft noise wash",
		"l": [[SI, 0, 0.05, [523.0, 659.0, 784.0, 1047.0, 1319.0, 1568.0], 0, 0.26, {"c": 0.8}], [NO, 0, 0.36, 0, 0, 0.06, {"a": 0.1, "c": 1.2, "hp": 0.5}], [SI, 0.3, 0.1, 3136, 3136, 0.08, {"c": 2.0}]]},
	&"fountain_no": {"d": 0.14, "db": -12.0, "gap": 300, "poly": 1, "bus": "S", "when": "the restore station refuses (no heart missing)", "desc": "soft no: triangle 330 then 277 Hz",
		"l": [[TR, 0, 0.06, 330, 330, 0.3, {"c": 1.0}], [TR, 0.07, 0.07, 277, 277, 0.3, {"c": 1.5}]]},
	&"term_on": {"d": 0.36, "db": -9.0, "gap": 500, "poly": 1, "bus": "U", "when": "the terminal opens", "desc": "CRT hum-on: sine 50>100 Hz swell, 15 kHz-style whine (sine 3000>4200 Hz, faint), relay click",
		"l": [[SI, 0, 0.36, 50, 100, 0.4, {"a": 0.1, "c": 0.8}], [SI, 0, 0.3, 3000, 4200, 0.04, {"a": 0.05, "c": 1.0}], [NO, 0, 0.02, 0, 0, 0.3, {"c": 2.0}]]},
	&"term_move": {"d": 0.03, "db": -16.0, "gap": 30, "poly": 2, "bus": "U", "when": "the terminal's cursor moves", "desc": "tick: square 12% duty 880 Hz",
		"l": [[SQ, 0, 0.03, 880, 880, 0.26, {"duty": 0.12, "c": 2.0}]]},
	&"term_buy": {"d": 0.3, "db": -8.0, "gap": 150, "poly": 1, "bus": "U", "when": "a terminal purchase (the bits tick down)", "desc": "six bit ticks falling 1760>988 Hz, then a 523 + 784 Hz confirm",
		"l": [[SQ, 0, 0.028, [1760.0, 1568.0, 1397.0, 1319.0, 1175.0, 988.0], 0, 0.18, {"duty": 0.12, "c": 1.4}], [TR, 0.18, 0.12, 523, 523, 0.24, {"c": 1.5}], [TR, 0.18, 0.12, 784, 784, 0.2, {"c": 1.5}]]},
	&"term_no": {"d": 0.12, "db": -11.0, "gap": 150, "poly": 1, "bus": "U", "when": "the terminal: not enough bits", "desc": "short buzz: saw 110 Hz crushed, two pulses",
		"l": [[SA, 0, 0.05, 110, 110, 0.36, {"step": 3, "c": 0.5}], [SA, 0.065, 0.055, 110, 104, 0.36, {"step": 3, "c": 0.8}]]},
	&"term_deploy": {"d": 0.5, "db": -5.0, "gap": 800, "poly": 1, "bus": "U", "when": "DEPLOY (the stage ends clean)", "desc": "deploy: square 392-523-784 Hz, held 1047 Hz with a fifth, sine 65 Hz launch thump",
		"l": [[SQ, 0, 0.07, [392.0, 523.0, 784.0], 0, 0.2, {"duty": 0.25, "c": 0.7}], [SQ, 0.21, 0.29, 1047, 1047, 0.2, {"duty": 0.25, "vib": 7.0, "vibd": 0.01, "c": 1.4}], [TR, 0.21, 0.29, 784, 784, 0.14, {"c": 1.4}], [SI, 0.21, 0.25, 65, 40, 0.45, {"c": 1.4}]]},
	&"term_hum": {"d": 0.5, "db": -26.0, "gap": 0, "poly": 1, "bus": "U", "when": "loops while the terminal is open (AMBIENCE)", "desc": "room tone: 100 Hz and 200 Hz sines with a 2 Hz beat (seamless loop)",
		"l": [[SI, 0, 0.5, 100, 100, 0.4, {"a": 0.0, "c": 0.0}], [SI, 0, 0.5, 200, 200, 0.12, {"a": 0.0, "c": 0.0}], [SI, 0, 0.5, 102, 102, 0.2, {"a": 0.0, "c": 0.0}]]},
	&"boss_pulse": {"d": 1.0, "db": -22.0, "gap": 0, "poly": 1, "bus": "S", "when": "loops while the boss lives (AMBIENCE)", "desc": "tension pulse: two 55>40 Hz sine beats a second (a heartbeat-slow machine thud, seamless loop)",
		"l": [[SI, 0, 0.22, 55, 40, 0.5, {"a": 0.01, "c": 2.0}], [SI, 0.5, 0.22, 49, 38, 0.36, {"a": 0.01, "c": 2.0}]]},
	&"run_start": {"d": 0.34, "db": -7.0, "gap": 800, "poly": 1, "bus": "S", "when": "the run starts", "desc": "boot sting: square 262-392-523 Hz, sine sub 65 Hz, noise power click",
		"l": [[SQ, 0, 0.07, [262.0, 392.0, 523.0], 0, 0.2, {"duty": 0.25, "c": 0.7}], [SI, 0, 0.3, 65, 50, 0.35, {"c": 1.4}], [NO, 0, 0.02, 0, 0, 0.25, {"c": 2.0}], [SI, 0.21, 0.13, 1047, 1047, 0.12, {"c": 1.8}]]},
	&"run_end": {"d": 0.56, "db": -6.0, "gap": 800, "poly": 1, "bus": "S", "when": "the end screen (a clean stage)", "desc": "end sting: square 523-659-784 Hz then a held 1047 Hz chord with 659 and 784 under",
		"l": [[SQ, 0, 0.08, [523.0, 659.0, 784.0], 0, 0.2, {"duty": 0.25, "c": 0.7}], [SQ, 0.24, 0.32, 1047, 1047, 0.18, {"duty": 0.25, "c": 1.4}], [TR, 0.24, 0.32, 659, 659, 0.14, {"c": 1.4}], [TR, 0.24, 0.32, 784, 784, 0.12, {"c": 1.4}]]},
	&"run_crash": {"d": 0.5, "db": -7.0, "gap": 800, "poly": 1, "bus": "S", "when": "the end screen after a death (CRASHED)", "desc": "crash sting: saw 196-185-165-147 Hz crushed, falling, low sine under",
		"l": [[SA, 0, 0.11, [196.0, 185.0, 165.0, 147.0], 0, 0.24, {"step": 3, "lp": 0.5, "c": 0.6}], [SI, 0, 0.5, 73, 49, 0.35, {"c": 1.2}]]},
	# --- the mascot ---
	&"mascot_happy": {"d": 0.16, "db": -12.0, "gap": 250, "poly": 1, "bus": "V", "when": "the mascot speaks, happy", "desc": "chirp: three rising voiced blips (triangle 700>900, 900>1150, 1100>1500 Hz, 30 Hz vibrato)",
		"l": [[TR, 0, 0.045, 700, 900, 0.3, {"vib": 30.0, "vibd": 0.04, "c": 1.0}], [TR, 0.055, 0.045, 900, 1150, 0.3, {"vib": 30.0, "vibd": 0.04, "c": 1.0}], [TR, 0.11, 0.05, 1100, 1500, 0.3, {"vib": 30.0, "vibd": 0.04, "c": 1.2}]]},
	&"mascot_worried": {"d": 0.18, "db": -12.0, "gap": 250, "poly": 1, "bus": "V", "when": "the mascot speaks, worried or thinking", "desc": "chirp: two falling voiced blips (triangle 800>560, 640>420 Hz, wobbling)",
		"l": [[TR, 0, 0.07, 800, 560, 0.3, {"vib": 22.0, "vibd": 0.06, "c": 1.0}], [TR, 0.09, 0.09, 640, 420, 0.3, {"vib": 22.0, "vibd": 0.06, "c": 1.2}]]},
	&"mascot_surprised": {"d": 0.16, "db": -11.0, "gap": 250, "poly": 1, "bus": "V", "when": "the mascot speaks, surprised", "desc": "chirp: one fast jump (triangle 600>1800 Hz) and a high blip 1700 Hz",
		"l": [[TR, 0, 0.07, 600, 1800, 0.32, {"vib": 35.0, "vibd": 0.03, "c": 0.8}], [TR, 0.09, 0.07, 1700, 1600, 0.26, {"vib": 35.0, "vibd": 0.03, "c": 1.4}]]},
}

## Rendered first by the thread: what the first second of a run can ask for.
const FIRST: Array[StringName] = [&"run_start", &"gun_pistol", &"hit_foe", &"kill_small", &"kill_normal", &"bit", &"hurt"]
static var _cache := {}      ## key -> AudioStreamWAV (rendered once per process)
static var _thread: Thread
static var _working := true  ## the thread has not finished its work
static var _made := {}
static var _done := false
static var last_build_ms := 0.0
static var thread_ms := 0.0  ## what the thread's rendering took
static var _keys: Array = []


## M140: every key SoundKit renders: the card's (CARD), then the menus' (SoundMenus.SOUNDS, mockup v48).
static func keys() -> Array:
	if _keys.is_empty():
		_keys = CARD.keys() + SoundMenus.SOUNDS.keys()
	return _keys


## M140: a key's spec (CARD's shape), from CARD or SoundMenus.SOUNDS; empty when unknown.
static func spec(key: StringName) -> Dictionary:
	if CARD.has(key):
		return CARD[key]
	return SoundMenus.SOUNDS.get(key, {})


## M140 (owner 2026-12-15: "check so that previous sound & new ones share the same volume"): the menus'
## sounds measured 4 dB under the card's (median level, RMS + the player's dB): they get it back here.
const MENU_GAIN_DB := 4.0


## A key's player volume, dB (the menus' with MENU_GAIN_DB).
static func db_of(key: StringName) -> float:
	return float(spec(key).get("db", -10.0)) + (MENU_GAIN_DB if SoundMenus.SOUNDS.has(key) else 0.0)


static func has(key: StringName) -> bool:
	return CARD.has(key) or SoundMenus.SOUNDS.has(key)


static func bus_of(key: StringName) -> StringName:
	match String(spec(key).get("bus", "S")):
		"U":
			return AudioBuses.UI
		"V":
			return AudioBuses.VOICE
		"M":
			return AudioBuses.MUSIC
		"A":
			return AudioBuses.AMBIENCE
	return AudioBuses.SFX


## Every card sound as a stream, rendered now if it is not yet (it waits for start()'s thread).
## `fresh` renders them all again (the tests and the sound sheet time it).
static func build(fresh := false) -> Dictionary:
	join()
	var t0 := Time.get_ticks_usec()
	var out := {}
	for key: StringName in keys():
		if fresh or not _cache.has(key):
			_cache[key] = wav(render(key), key in LOOPS)
		out[key] = _cache[key]
	last_build_ms = (Time.get_ticks_usec() - t0) / 1000.0
	_done = true
	return out


## Renders them on a thread (a real boot: the whole set takes close to a second, too long to
## stall the first frame). done() says when; build() then returns them at once.
static func start() -> void:
	if _done or _thread != null:
		return
	_thread = Thread.new()
	_thread.start(_work)


static func _work() -> void:
	var t0 := Time.get_ticks_usec()
	var made := {}
	for key: StringName in FIRST:
		made[key] = wav(render(key), key in LOOPS)
	for key: StringName in keys():
		if not made.has(key):
			made[key] = wav(render(key), key in LOOPS)
	_made = made
	thread_ms = (Time.get_ticks_usec() - t0) / 1000.0
	_working = false


static func done() -> bool:
	if _thread != null and not _working:
		join()
	return _done


## Forgets what was rendered (tests: the threaded boot starts from nothing).
static func reset() -> void:
	join()
	_cache = {}
	_done = false


## Waits for the thread, if one runs, and keeps what it made.
static func join() -> void:
	if _thread == null:
		return
	_thread.wait_to_finish()
	_thread = null
	_working = true
	for key: StringName in _made:
		_cache[key] = _made[key]
	_made = {}
	_done = _cache.size() >= keys().size()


## One sound's samples before the limiter.
static func render(key: StringName) -> PackedFloat32Array:
	var spec: Dictionary = spec(key)
	var out := PackedFloat32Array()
	out.resize(int(float(spec["d"]) * RATE))
	var rng := RandomNumberGenerator.new()
	rng.seed = String(key).hash()
	for l: Array in spec["l"]:
		var o: Dictionary = l[6] if l.size() > 6 else {}
		if l[3] is Array:
			var at := float(l[1])
			for f: float in l[3]:
				add(out, rng, int(l[0]), at, float(l[2]), f, f, float(l[5]), o)
				at += float(l[2])
		else:
			add(out, rng, int(l[0]), float(l[1]), float(l[2]), float(l[3]), float(l[4]), float(l[5]), o)
	return out


## Adds one layer to `out`, `at` seconds in.
static func add(out: PackedFloat32Array, rng: RandomNumberGenerator, wave: int, at: float, seconds: float,
		f0: float, f1: float, volume: float, o: Dictionary) -> void:
	var i0 := int(at * RATE)
	var n := mini(int(seconds * RATE), out.size() - i0)
	if n <= 0:
		return
	var attack := maxf(1.0, float(o.get("a", 0.003)) * RATE)
	var curve := float(o.get("c", 1.8))
	var hold := float(o.get("hold", 0.0))
	var duty := float(o.get("duty", 0.5))
	var vib := float(o.get("vib", 0.0)) * TAU / RATE
	var vibd := float(o.get("vibd", 0.0))
	var lp := float(o.get("lp", 0.0))
	var hp := float(o.get("hp", 0.0))
	var step := int(o.get("step", 1))
	var dc := 2.0 * duty - 1.0   # a narrow pulse leans to one side: centred
	var freq := f0 / RATE
	var grow := pow(f1 / f0, 1.0 / n) if f0 > 0.0 and f1 > 0.0 else 1.0
	var phase := 0.0
	var s := 0.0
	var low := 0.0
	var inv := 1.0 / n
	for i in n:
		phase += freq * (1.0 + vibd * sin(vib * i)) if vib > 0.0 else freq
		freq *= grow
		if phase >= 1.0:
			phase -= 1.0
		if step <= 1 or i % step == 0:
			match wave:
				SQ:
					s = (1.0 if phase < duty else -1.0) - dc
				SA:
					s = phase * 2.0 - 1.0
				SI:
					s = sin(phase * TAU)
				TR:
					s = 1.0 - 4.0 * absf(phase - 0.5)
				_:
					s = rng.randf() * 2.0 - 1.0
		var x := s
		if lp > 0.0:
			low += lp * (x - low)
			x = low
		elif hp > 0.0:
			low += hp * (x - low)
			x -= low
		var t := i * inv
		var env := 1.0
		if curve > 0.0 and t > hold:
			var u := 1.0 - (t - hold) / (1.0 - hold)
			env = u * u if curve == 2.0 else (u if curve == 1.0 else pow(u, curve))
		if i < attack:
			env *= i / attack
		out[i0 + i] += x * env * volume


## The soft limiter: linear under KNEE, then it bends and never reaches 1.0.
static func limit(x: float) -> float:
	var a := absf(x)
	if a <= KNEE:
		return x
	return signf(x) * (KNEE + (1.0 - KNEE) * tanh((a - KNEE) / (1.0 - KNEE)) * 0.98)


## A loop's data ends with LOOP_GUARD samples of its own start: the mixer's interpolation reads a
## little past `loop_end`, and with the data ending right there it read past the buffer (a crash in
## the audio thread on Android, where the next page may not be readable).
const LOOP_GUARD := 16


static func wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var data := PackedByteArray()
	var guard := LOOP_GUARD if loop and not samples.is_empty() else 0
	data.resize((samples.size() + guard) * 2)
	for i in samples.size():
		var x := samples[i]
		if x > KNEE or x < -KNEE:
			x = limit(x)
		data.encode_s16(i * 2, int(x * 32767.0))
	for i in guard:   # the loop's first samples again, after its end
		data.encode_s16((samples.size() + i) * 2, data.decode_s16((i % samples.size()) * 2))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w


## A stream's samples back as floats (the tests and the sound sheet read them).
static func samples_of(stream: AudioStreamWAV) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var data := stream.data  ## once: each stream.data read copies the whole array
	var n := data.size() / 2
	if stream.loop_mode != AudioStreamWAV.LOOP_DISABLED and stream.loop_end > 0:
		n = mini(n, stream.loop_end)   # not the loop's guard samples
	out.resize(n)
	for i in n:
		out[i] = data.decode_s16(i * 2) / 32767.0
	return out


## {peak, rms, dc, seconds} of a stream.
static func stats(stream: AudioStreamWAV) -> Dictionary:
	var s := samples_of(stream)
	var peak := 0.0
	var sum := 0.0
	var sq := 0.0
	for x in s:
		peak = maxf(peak, absf(x))
		sum += x
		sq += x * x
	var n := maxi(1, s.size())
	return {"peak": peak, "rms": sqrt(sq / n), "dc": sum / n, "seconds": float(s.size()) / stream.mix_rate}
