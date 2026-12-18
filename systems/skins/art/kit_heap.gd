class_name KitHeap
extends RefCounted
## M79a (v15 stages_design.md 3.1 and 3.2, the stages mockup's scenes 1-3): stage 2's art, THE
## HEAP. The room (the `heap` floor in allocated blocks with their stamps, freed holes, pointer
## arrows and rivets; the walls as RAM sticks laid on their side: a grey board of ink chips, a
## grey lip with a bone contact pin every 3 px, a teal PCB face), its dressing (bins, freed-block
## stacks, capacitor cans, the data pipe), the doors' cyan latch clips, the six enemies (frames 0
## and 1 move, 2 is the tell), the square packet, the leak's puddle, the pointer's crosshair, the
## badges over a head, an offline bay's static. Also stage 3's `monolith` walls (the owner kept
## them; stage 3 itself is a later milestone): biome "kernel".
## Drawn in code into KitBuf: no image file. Presentation only: no RNG, no Tuning, no rules.

const T := 16
const FRAMES := {
	"leak0": 3, "leak1": 3, "leak2": 3, "racer1": 3, "racer2": 3, "collector": 3, "fork": 3,
	"thread": 3, "pointer": 3, "mimic": 3, "packet": 2,
	"defrag_head": 3, "defrag_open": 3, "defrag_block": 3, "defrag_lit": 3,
}
## The side-view bodies (they face the player, as the worm does).
const FACING := {"racer1": true, "racer2": true, "mimic": true}
const LEAK_W: Array[int] = [12, 15, 18]
const LEAK_H: Array[int] = [14, 18, 22]


static func draw(name: String, f: int) -> KitBuf:
	match name:
		"leak0", "leak1", "leak2":
			return leak(int(name.substr(4)), f)
		"racer1", "racer2":
			return racer(int(name.substr(5)), f)
		"collector":
			return collector(f)
		"fork":
			return fork(f)
		"thread":
			return thread(f)
		"pointer":
			return pointer(f)
		"mimic":
			return mimic(f)
		"defrag_head", "defrag_open":
			return defrag_head(f, name == "defrag_open")
		"defrag_block", "defrag_lit":
			return defrag_block(f, name == "defrag_lit")
		"packet":
			var r := KitArt.ramp("red")
			var b := KitBuf.new(4, 4).rect(0, 0, 4, 4, r[2 + f]).rect(1, 1, 2, 2, r[4] if f == 0 else KitArt.WHITE)
			return b.put(0, 0, r[3 + f])
	return KitBuf.new(8, 8).rect(0, 0, 8, 8, Color.MAGENTA)


# --- the enemies ----------------------------------------------------------------------------------

## MEMORY LEAK, size 0..2: an orange droplet under a little RAM-stick cap, two white eyes.
static func leak(size: int, f: int) -> KitBuf:
	var w := LEAK_W[size]
	var h := LEAK_H[size]
	var tell := f == 2
	var o := KitArt.ramp("orange")
	var gr := KitArt.ramp("grey")
	var b := KitBuf.new(w + 4, h + 3)
	var cx := (w + 4) / 2.0
	var cap_w := maxi(6, roundi(w * 0.75))
	var cap_x := roundi(cx - cap_w / 2.0)
	var top := 4
	var ry := (h - top) / 2.0 + (0.5 if tell else 0.0)
	var rx := w / 2.0 + (1.0 if tell else 0.0) - (0.5 if f == 1 else 0.0)
	var cy := top + ry + (0.6 if f == 1 else 0.0)
	b.ball(cx, cy, rx, ry, o)
	# The neck under the cap: a droplet's point.
	b.rect(cx - 2, top - 1, 4, 3, o[3]).put(cx - 1, top - 1, o[4]).put(cx + 1, top + 1, o[2])
	# The cap: a RAM stick, its chips and its contact pins.
	b.rect(cap_x, 0, cap_w, 3, gr[3]).rect(cap_x, 0, cap_w, 1, gr[4])
	for x in range(cap_x + 1, cap_x + cap_w - 1, 2):
		b.put(x, 1, KitArt.ink())
	for x in range(cap_x + 1, cap_x + cap_w - 1, 2):
		b.put(x, 3, KitArt.c("bone", 3))
	var ey := roundi(cy - ry * 0.15)
	var es := 2 if size == 0 else 3
	var gap := maxi(2, roundi(w * 0.18))
	for sx: int in [-1, 1]:
		var ex := roundi(cx + sx * gap) - (es if sx < 0 else 0)
		b.rect(ex, ey, es, es, KitArt.WHITE)
		b.put(ex + (es - 1 if sx < 0 else 0), ey + es - 1, KitArt.c("red", 2) if tell else KitArt.ink())
	if tell:
		b.rect(cx - 2, ey + es + 1, 4, 2, KitArt.c("red", 1)).put(cx - 2, ey + es + 1, KitArt.WHITE).put(cx + 1, ey + es + 1, KitArt.WHITE)
	if f == 1:
		b.put(cx + rx * 0.5, h + 1, o[3]).put(cx + rx * 0.5, h + 2, o[2])   # it drips
	return b


## RACE CONDITION, runner `n` (1 or 2): a lime arrowhead, its number on its back, a bone stripe.
static func racer(n: int, f: int) -> KitBuf:
	var b := KitBuf.new(19, 14)
	var l := KitArt.ramp("lime")
	var tell := f == 2
	var s := 1.0 if tell else 0.0
	var poly := PackedVector2Array([Vector2(1 - s, 1 - s), Vector2(9, 3 - s), Vector2(16 + s, 6), Vector2(9, 9 + s),
		Vector2(1 - s, 11 + s), Vector2(5, 6)])
	for y in 14:
		for x in 19:
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), poly):
				var col: Color = l[3] if y < 5 else (l[2] if y < 7 else l[1])
				if y <= 2 or (y == 3 and x > 6):
					col = l[4]
				b.put(x, y, col)
	b.rect(4, 6, 10, 1, KitArt.c("bone", 3)).put(4, 6, KitArt.c("bone", 2))
	# Its number, painted on its back.
	if n == 1:
		b.rect(7, 2, 1, 4, KitArt.ink()).put(6, 3, KitArt.ink())
	else:
		b.rect(6, 2, 3, 1, KitArt.ink()).put(8, 3, KitArt.ink()).rect(6, 4, 3, 1, KitArt.ink()).put(6, 5, KitArt.ink()).rect(6, 5, 3, 1, KitArt.ink())
	if tell:
		b.rect(12, 3, 3, 3, KitArt.WHITE).put(13, 4, KitArt.c("red", 2))
		b.rect(13, 7, 4, 2, KitArt.c("red", 1)).put(14, 7, KitArt.WHITE).put(16, 7, KitArt.WHITE)
	else:
		b.rect(12, 4, 2, 2, KitArt.WHITE).put(13, 5, KitArt.ink())
	var k := 1 if f == 1 else 0
	b.rect(5 + k, 11, 1, 2, l[0]).rect(9 - k, 10, 1, 3, l[0]).put(4 + k * 2, 13, l[1]).put(10 - k, 13, l[1])
	return b


## GARBAGE COLLECTOR: a trash-can robot on treads, an orange lid for a mouth, a cyan recycle mark.
static func collector(f: int) -> KitBuf:
	var b := KitBuf.new(20, 25)
	var gr := KitArt.ramp("grey")
	var o := KitArt.ramp("orange")
	var tell := f == 2
	# Treads.
	b.rect(1, 20, 18, 4, KitArt.ink()).rect(2, 21, 16, 2, gr[1])
	for x in range(2 + f % 2, 18, 3):
		b.put(x, 21, gr[3])
	# The can.
	b.rect(2, 8, 16, 12, gr[2]).rect(2, 8, 2, 12, gr[3]).rect(16, 8, 2, 12, gr[1]).rect(2, 8, 16, 1, gr[4])
	b.rect(4, 17, 12, 1, gr[1]).rect(4, 15, 12, 1, gr[1])
	# Eyes and the recycle mark.
	b.rect(5, 10, 3, 2, KitArt.WHITE).rect(12, 10, 3, 2, KitArt.WHITE)
	b.put(6 if not tell else 5, 11, KitArt.c("red", 2) if tell else KitArt.ink()).put(13 if not tell else 14, 11, KitArt.c("red", 2) if tell else KitArt.ink())
	var cy := KitArt.ramp("cyan")
	b.rect(8, 12, 4, 1, cy[3]).rect(7, 13, 1, 2, cy[3]).rect(12, 13, 1, 2, cy[2]).rect(8, 15, 4, 1, cy[2]).put(11, 12, cy[4])
	# The lid (open wide on the tell: a red mouth, white teeth).
	var ly := 4 if not tell else 1
	b.rect(1, ly, 18, 3, o[2]).rect(1, ly, 18, 1, o[3]).rect(8, ly - 2, 4, 2, o[3]).put(8, ly - 2, o[4])
	if tell:
		b.rect(3, 4, 14, 4, KitArt.c("red", 1))
		for x in range(3, 17, 2):
			b.put(x, 4, KitArt.WHITE)
	else:
		b.rect(2, 7, 16, 1, KitArt.ink())
	return b


## FORK: a server box on four feet, two horn antennas, a round spawn port (it fills on the tell).
static func fork(f: int) -> KitBuf:
	var b := KitBuf.new(22, 20)
	var gr := KitArt.ramp("grey")
	var cy := KitArt.ramp("cyan")
	var tell := f == 2
	b.line(5, 6, 3, 1, gr[2]).line(16, 6, 18, 1, gr[2])
	b.rect(2, 0, 2, 2, cy[3]).rect(18, 0, 2, 2, cy[3]).put(2, 0, cy[4]).put(18, 0, cy[4])
	b.rect(1, 5, 20, 10, gr[2]).rect(1, 5, 20, 2, gr[3]).rect(1, 5, 20, 1, gr[4]).rect(19, 7, 2, 8, gr[1]).rect(1, 14, 20, 1, gr[1])
	for i in 2:
		b.rect(3, 8 + i * 2, 4, 1, KitArt.ink())
	b.put(17, 8, KitArt.c("mint", 3)).put(17, 10, KitArt.c("mint", 2) if f == 1 else gr[1])
	b.disc(11, 10, 3.6, KitArt.ink())
	if tell:
		b.disc(11, 10, 2.6, KitArt.c("bone", 4)).put(10, 10, KitArt.c("red", 2)).put(12, 10, KitArt.c("red", 2))
	else:
		b.disc(11, 10, 2.6, cy[1]).disc(11, 10, 1.4, cy[2]).put(10, 9, cy[4])
	var k := 1 if f == 1 else 0
	for x: int in [3, 7, 13, 17]:
		b.rect(x + (k if x < 11 else -k), 15, 2, 3, KitArt.c("violet", 0)).put(x + (k if x < 11 else -k), 15, KitArt.c("violet", 1))
	return b


## A THREAD: an 8 x 8 cyan square with one eye, two little feet.
static func thread(f: int) -> KitBuf:
	var b := KitBuf.new(9, 10)
	var cy := KitArt.ramp("cyan")
	var tell := f == 2
	b.rect(0, 0, 9, 8, cy[2]).rect(0, 0, 9, 1, cy[3]).rect(0, 0, 1, 8, cy[3]).put(0, 0, cy[4]).rect(8, 1, 1, 7, cy[1]).rect(0, 7, 9, 1, cy[1])
	b.rect(4, 2, 3, 3, KitArt.WHITE).put(5 if not tell else 4, 3, KitArt.c("red", 2) if tell else KitArt.ink())
	var k := 1 if f == 1 else 0
	b.put(2 + k, 8, cy[0]).put(6 - k, 8, cy[0]).put(2 + k, 9, cy[0]).put(6 - k, 9, cy[0])
	return b


## DANGLING POINTER: a white mouse-cursor arrow, one eye at its tip, a broken magenta tail.
static func pointer(f: int) -> KitBuf:
	var rows := [
		"k.........",
		"kk........",
		"kdk.......",
		"kddk......",
		"kdddk.....",
		"kddddk....",
		"kdddddk...",
		"kddddddk..",
		"kdddddddk.",
		"kddddkkkkk",
		"kddkdk....",
		"kdk.kdk...",
		"kk..kdk...",
		".....kk...",
	]
	var b := KitBuf.new(12, 20).grid(rows, KitArt._char_map(["bone", "bone"]), 1, 0)
	var tell := f == 2
	b.rect(2, 3, 2, 2, KitArt.WHITE).put(3 if not tell else 2, 4, KitArt.c("red", 2) if tell else KitArt.c("cyan", 2))
	var m := KitArt.ramp("magenta")
	var k := 1 if f == 1 else 0
	b.put(6, 14, m[3]).put(7 + k, 15, m[2]).put(6 + k, 16, m[3]).put(7, 17, m[2]).put(7 - k, 18, m[4])
	return b


## The plain MIMIC awake: a chip's casing in grey (a body is never gold), a magenta label, a mouth of
## teeth and pin legs.
static func mimic(f: int) -> KitBuf:
	var b := KitBuf.new(18, 20)
	var gr := KitArt.ramp("grey")
	var m := KitArt.ramp("magenta")
	var tell := f == 2
	var top := 0 if tell else 1
	b.rect(1, top, 16, 14, gr[2]).rect(1, top, 16, 1, gr[4]).rect(1, top, 1, 14, gr[3]).rect(16, top + 1, 1, 13, gr[1])
	b.rect(3, top + 2, 12, 4, m[2]).rect(3, top + 2, 12, 1, m[3]).put(7, top + 3, m[4]).put(8, top + 3, m[4])
	b.put(4, top + 4, KitArt.c("red", 3)).put(13, top + 4, KitArt.c("red", 3))
	b.rect(4, top + 3, 2, 2, KitArt.WHITE).rect(12, top + 3, 2, 2, KitArt.WHITE)
	b.put(5, top + 4, KitArt.c("red", 2)).put(12, top + 4, KitArt.c("red", 2))
	var mh := 4 if tell else 2
	b.rect(3, top + 7, 12, mh, KitArt.c("red", 1))
	for x in range(3, 15, 2):
		b.put(x, top + 7, KitArt.WHITE).put(x + 1, top + 6 + mh, KitArt.WHITE)
	var k := 1 if f == 1 else 0
	for i in 4:
		var x := 3 + i * 4
		b.rect(x, 15, 1, 3, KitArt.c("bone", 3)).put(x + (k if i % 2 == 0 else -k), 18, KitArt.c("bone", 2))
	return b


## M79b DEFRAG's head (40 x 40): a grey memory block with a cyan face plate, the kit's slit eyes
## and a row of teeth; `open` (the payoff, a peek): the jaw drops, a red maw, the eyes white.
## Frame 1 shifts the LED row; frame 2 (the tell) narrows the eyes red.
static func defrag_head(f: int, open := false) -> KitBuf:
	var b := KitBuf.new(40, 42)
	var gr := KitArt.ramp("grey")
	var cy := KitArt.ramp("cyan")
	var tell := f == 2
	b.rect(1, 1, 38, 36, KitArt.ink()).rect(2, 2, 36, 34, gr[2]).rect(2, 2, 36, 2, gr[4]).rect(2, 2, 2, 34, gr[3]).rect(36, 4, 2, 32, gr[1]).rect(4, 34, 32, 2, gr[1])
	# Rivets and the LED row on its brow.
	for q: Array in [[5, 5], [33, 5], [5, 31], [33, 31]]:
		b.put(q[0], q[1], gr[4]).put(q[0] + 1, q[1] + 1, gr[0])
	for i in 5:
		b.rect(11 + i * 4, 6, 2, 2, cy[4] if (i + f) % 2 == 0 else cy[1])
	# The face plate.
	b.rect(6, 10, 28, 20, KitArt.ink()).rect(7, 11, 26, 18, cy[1]).rect(7, 11, 26, 1, cy[2])
	var eye: Color = KitArt.c("red", 3) if tell else (KitArt.WHITE if open else cy[4])
	var eh := 1 if tell else (4 if open else 2)
	b.rect(9, 14, 8, eh, eye).rect(23, 14, 8, eh, eye)
	if not tell and not open:
		b.put(14, 15, KitArt.ink()).put(25, 15, KitArt.ink())
	if open:
		b.rect(9, 20, 22, 11, KitArt.c("red", 1)).rect(10, 22, 20, 7, KitArt.c("red", 0))
		for x in range(9, 31, 3):
			b.rect(x, 20, 2, 2, KitArt.WHITE).rect(x + 1, 29, 2, 2, KitArt.WHITE)
		b.rect(1, 36, 38, 5, KitArt.ink()).rect(3, 37, 34, 3, gr[2])
	else:
		b.rect(9, 22, 22, 4, KitArt.ink())
		for x in range(9, 31, 3):
			b.rect(x, 22, 2, 2, KitArt.WHITE).put(x + 1, 25, KitArt.WHITE)
	return b


## M79b one of DEFRAG's blocks (22 x 22): grey with a cyan cell LED and a fragment notch; `lit`:
## the weak point, cyan[4] all over with a white corner tick (no halo). Frame 2 (a volley's
## tell): two red ticks on its flanks.
static func defrag_block(f: int, lit := false) -> KitBuf:
	var b := KitBuf.new(22, 22)
	var gr := KitArt.ramp("grey")
	var cy := KitArt.ramp("cyan")
	var base: Color = cy[3] if lit else gr[2]
	var hi: Color = cy[4] if lit else gr[4]
	var lo: Color = cy[1] if lit else gr[1]
	b.rect(0, 0, 22, 22, KitArt.ink()).rect(1, 1, 20, 20, base).rect(1, 1, 20, 1, hi).rect(1, 1, 1, 20, hi).rect(20, 2, 1, 19, lo).rect(2, 20, 19, 1, lo)
	b.rect(5, 5, 12, 12, lo).rect(6, 6, 10, 10, base)
	var led: Color = KitArt.WHITE if lit else (cy[4] if f == 1 else cy[2])
	b.rect(9, 9, 4, 4, KitArt.ink()).rect(10, 10, 2, 2, led)
	b.rect(15, 1, 3, 2, KitArt.ink()).put(16, 3, KitArt.ink())   # a fragment notch
	if lit:
		b.rect(2, 2, 4, 1, KitArt.WHITE).rect(2, 2, 1, 4, KitArt.WHITE)
	if f == 2:
		b.rect(0, 8, 2, 6, KitArt.c("red", 3)).rect(20, 8, 2, 6, KitArt.c("red", 3))
	return b


# --- floor marks and badges -----------------------------------------------------------------------

## A leak's puddle, `r` art px half wide: a violet pool with a dotted red hazard rim (`f`: which
## dots are lit).
static func puddle(r: int, f: int) -> KitBuf:
	var ry := maxi(3, roundi(r * 0.67))
	var b := KitBuf.new(r * 2 + 2, ry * 2 + 2)
	var v := KitArt.ramp("violet")
	var cx := r + 1.0
	var cy := ry + 1.0
	b.ell(cx, cy, r, ry, v[1]).ell(cx - 0.5, cy - 0.6, r - 1.5, ry - 1.2, v[2]).ell(cx - r * 0.35, cy - ry * 0.35, r * 0.35, ry * 0.3, v[3])
	var steps := r * 3
	for i in steps:
		if (i + f) % 3 != 0:
			continue
		var a := TAU * i / steps
		b.put(roundi(cx - 0.5 + cos(a) * (r + 0.2)), roundi(cy - 0.5 + sin(a) * (ry + 0.2)), KitArt.c("red", 3))
	return b


## A freed puddle popping, step 0..2: a widening ring of violet drops.
static func pop(i: int) -> KitBuf:
	var b := KitBuf.new(17, 13)
	var v := KitArt.ramp("violet")
	var r := 2.5 + i * 2.5
	for k in 8:
		var a := TAU * k / 8.0
		b.put(roundi(8 + cos(a) * r), roundi(6 + sin(a) * r * 0.7), v[3] if i < 2 else v[2])
	if i == 0:
		b.ell(8.5, 6.5, 3, 2, v[2])
	return b


## The pointer's magenta crosshair SPOT (`f`: its ticks in or out).
static func crosshair(f: int) -> KitBuf:
	var b := KitBuf.new(17, 17)
	var m := KitArt.ramp("magenta")
	for i in 16:
		if i % 2 == 0:
			var a := TAU * i / 16.0
			b.put(roundi(8 + cos(a) * 5.0), roundi(8 + sin(a) * 5.0), m[3])
	var o := 1 if f == 1 else 0
	b.rect(8, 0 + o, 1, 3, m[3]).rect(8, 14 - o, 1, 3, m[3]).rect(0 + o, 8, 3, 1, m[3]).rect(14 - o, 8, 3, 1, m[3])
	b.rect(7, 7, 3, 3, m[1]).put(8, 8, KitArt.WHITE)
	return b


## Over a head: "lock" (a deadlocked racer's hourglass) or "n:<count>" (a collector's LCD).
static func badge(key: String) -> KitBuf:
	if key.begins_with("tag:"):
		return KitKernel.tag_badge(key.substr(4))   # M81a: the tag a hacked mimic copied
	if key == "q":
		return KitKernel.question()   # M81b: the KEYLOGGER's stalled replay
	if key == "crown":
		# M81c: ROOT's champion echo (RISK's copy): a small crown.
		var cb := KitBuf.new(11, 8)
		var gd := KitArt.ramp("gold")
		cb.rect(0, 3, 11, 5, KitArt.ink()).rect(1, 4, 9, 3, gd[3]).rect(1, 4, 9, 1, gd[4])
		for x: int in [1, 5, 9]:
			cb.rect(x - 1, 0, 3, 4, KitArt.ink()).rect(x, 1, 1, 3, gd[4])
		cb.put(5, 5, KitArt.c("red", 3))
		return cb
	if key.begins_with("n:"):
		var s := key.substr(2)
		var w := s.length() * 4 + 3
		var b := KitBuf.new(w, 9).rect(0, 0, w, 9, KitArt.ink())
		KitArt.digits(b, s, 2, 2, KitArt.WHITE)
		return b
	var g := KitBuf.new(9, 11)
	var bn := KitArt.ramp("bone")
	var cy := KitArt.ramp("cyan")
	g.rect(0, 0, 9, 2, bn[3]).rect(0, 9, 9, 2, bn[3]).rect(0, 0, 9, 1, bn[4]).rect(0, 10, 9, 1, bn[2])
	g.rect(1, 2, 1, 7, bn[2]).rect(7, 2, 1, 7, bn[2])
	g.rect(2, 2, 5, 1, cy[3]).rect(3, 3, 3, 1, cy[3]).put(4, 4, cy[4]).put(4, 5, cy[2]).rect(3, 7, 3, 1, cy[2]).rect(2, 8, 5, 1, cy[3])
	return g.outlined(KitArt.ink())


## An offline bay's widget: magenta static (`k` the frame; -1: a steady tint, reduce_flashing) in a
## red frame, a small antenna mark in its corner.
static func static_veil(w: int, h: int, k: int) -> KitBuf:
	var b := KitBuf.new(w, h)
	var m := KitArt.ramp("magenta")
	if k < 0:
		b.tint(0, 0, w, h, KitArt.alpha(m[1], 0.78))
	else:
		for y in h:
			for x in w:
				var v := KitArt.hash3(x, y + k * 97, 131) % 10
				var col: Color = [m[0], m[1], m[1], m[2], m[2], m[3], KitArt.ink(), m[1], m[4], m[0]][v]
				b.put(x, y, KitArt.alpha(col, 0.86))
	var r := KitArt.c("red", 3)
	b.rect(0, 0, w, 1, r).rect(0, h - 1, w, 1, r).rect(0, 0, 1, h, r).rect(w - 1, 0, 1, h, r)
	# The antenna: who took it.
	b.rect(w - 9, 3, 7, 7, KitArt.ink()).rect(w - 6, 5, 1, 4, r).rect(w - 8, 4, 1, 1, r).rect(w - 4, 4, 1, 1, r).put(w - 7, 5, r).put(w - 5, 5, r)
	return b


## The heap's doors: two cyan latch clips on the posts (a door buffer's size, turned like it).
static func latch_clips(side: String) -> KitBuf:
	var th := 32 if side == "n" else 16
	var b := KitBuf.new(32, th)
	var cy := KitArt.ramp("cyan")
	for sx: int in [1, 28]:
		b.rect(sx - 1, th - 14, 5, 4, KitArt.ink()).rect(sx, th - 13, 3, 2, cy[2]).rect(sx, th - 13, 3, 1, cy[4])
	for i in KitArt.SIDES.find(side):
		b = b.rot90()
	return b


# --- the room ---------------------------------------------------------------------------------------

## A whole room in THE HEAP ("heap") or stage 3's monolith ("kernel"), the same layout as
## KitArt.room: row 0 the north cap, row 1 its face, the last row and the side columns the caps.
static func room(cols: int, rows: int, doors: Array, blocks: Array, salt := 0, biome := "heap") -> KitBuf:
	KitArt.ramp("ink")
	if biome == "raster":
		return KitRaster.room(cols, rows, doors, blocks, salt)   # M110a: stage 4
	if biome == "network":
		return KitNetwork.room(cols, rows, doors, blocks, salt)   # M111a: stage 5
	if biome == "source":
		return KitSource.room(cols, rows, doors, blocks, salt)   # M112a: stage 6
	if biome == "sandbox":
		return KitSandbox.room(cols, rows, doors, blocks, salt)   # M159a: THE RASTER's variant
	if biome == "cloud":
		return KitCloud.room(cols, rows, doors, blocks, salt)   # M159b: THE NETWORK's variant
	if biome == "psu":
		return KitPsu.room(cols, rows, doors, blocks, salt)   # M159c: THE BOARD's variant
	if biome == "bin":
		return KitBin.room(cols, rows, doors, blocks, salt)   # M159d: THE HEAP's variant
	var kernel := biome == "kernel"
	var b := KitBuf.new(cols * T, rows * T)
	if kernel:
		_kernel_floor(b, cols, rows, salt)
	else:
		_heap_floor(b, cols, rows, salt)
	_walls(b, cols, rows, salt, kernel)
	var x1 := (cols - 1) * T
	var y1 := (rows - 1) * T
	var sh := KitArt.SHADE
	b.tint(T, 2 * T, (cols - 2) * T, 4, sh).tint(T, 2 * T + 4, 4, (rows - 3) * T - 4, sh)
	b.tint(x1 - 1, 2 * T + 4, 1, (rows - 3) * T - 5, sh).tint(T + 4, y1 - 1, (cols - 2) * T - 4, 1, sh)
	for q: Array in blocks:
		var bx: int = q[0] * T
		var by: int = q[1] * T
		var bw: int = q[2] * T
		var bh: int = q[3] * T
		for i in 4:
			b.tint(bx + bw + i, by + i + 1, 1, bh - i - 1, sh).tint(bx + i + 1, by + bh + i, bw + 3 - i, 1, sh)
		b.blit(block(q[2], q[3], q[0], q[1], kernel), bx, by)
	var mc := KitArt.door_col(cols)
	var mr := KitArt.door_row(rows)
	var gr := KitArt.ramp("monolith" if kernel else "grey")
	if "n" in doors:
		b.rect(mc * T - 1, T, 1, T, KitArt.ink()).rect(mc * T + 32, T, 1, T, KitArt.ink())
	if "s" in doors:
		for cx: int in [mc * T - 4, mc * T + 32]:
			b.rect(cx, y1, 4, 6, KitArt.ink()).rect(cx + 1, y1 + 1, 1, 4, gr[4]).rect(cx + 2, y1 + 1, 1, 4, gr[2])
	for side: String in ["w", "e"]:
		if side in doors:
			var lx := 10 if side == "w" else x1
			for cy: int in [mr * T - 4, mr * T + 32]:
				b.rect(lx, cy, 6, 4, KitArt.ink()).rect(lx + 1, cy + 1, 4, 1, gr[4]).rect(lx + 1, cy + 2, 4, 1, gr[2])
	return b


## The heap floor: muted teal tiles grouped into allocated blocks (2x1, 2x2, 3x2) with a lighter
## bevel top-left and a dark seam bottom-right; a block may carry an address stamp, a freed hole,
## a pointer arrow or four rivets; faint traces and a few corrupt specks between them.
static func _heap_floor(b: KitBuf, cols: int, rows: int, salt: int) -> void:
	var h := KitArt.ramp("heap")
	b.rect(T, 2 * T, (cols - 2) * T, (rows - 3) * T, h[2])
	for q: Rect2i in cells(cols, rows, salt):
		_alloc(b, q.position.x, q.position.y, q.size.x, q.size.y, salt)
	# Faint traces between the blocks and a few corrupt specks.
	for i in 5:
		var hx := 2 * T + KitArt.hash3(salt, i, 71) % ((cols - 5) * T)
		var hy := 3 * T + KitArt.hash3(salt, i, 72) % ((rows - 6) * T)
		var ln := 10 + KitArt.hash3(salt, i, 73) % 18
		b.rect(hx, hy, ln, 1, h[1]).rect(hx + ln, hy, 1, 6, h[1]).put(hx + ln, hy + 6, h[3])
	for i in 9:
		var px := T + 4 + KitArt.hash3(salt, i, 74) % ((cols - 2) * T - 8)
		var py := 2 * T + 4 + KitArt.hash3(salt, i, 75) % ((rows - 3) * T - 8)
		b.put(px, py, KitArt.c("magenta", 1))


## The heap floor's allocated blocks, in tiles (Rect2i: column, row, width, height), in the order the
## floor draws them. M124.2: RoomLight lights them as memory cells.
static func cells(cols: int, rows: int, salt: int) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	var r := 2
	while r < rows - 1:
		var bh := mini(2, rows - 1 - r)
		var c := 1
		while c < cols - 1:
			var hs := KitArt.hash3(c + salt * 131, r, 70)
			var bw := mini(2 + hs % 2, cols - 1 - c)
			if bh == 2 and (hs >> 4) % 3 == 0:
				out.append(Rect2i(c, r, bw, 1))
				out.append(Rect2i(c, r + 1, bw, 1))
			else:
				out.append(Rect2i(c, r, bw, bh))
			c += bw
		r += bh
	return out


const HEX := "0123456789ABCDEF"

static func _alloc(b: KitBuf, c: int, r: int, w: int, hh: int, salt: int) -> void:
	var h := KitArt.ramp("heap")
	var x := c * T
	var y := r * T
	var pw := w * T
	var ph := hh * T
	b.rect(x, y, pw, 1, h[3]).rect(x, y, 1, ph, h[3]).rect(x + pw - 1, y, 1, ph, h[1]).rect(x, y + ph - 1, pw, 1, h[1])
	b.put(x, y, h[4]).put(x + pw - 1, y + ph - 1, h[0])
	# The tile seams inside a block: faint.
	for i in range(1, w):
		b.rect(x + i * T, y + 2, 1, ph - 4, KitArt.alpha(h[1], 0.5))
	var v := KitArt.hash3(c + salt * 7, r, 76) % 14
	match v:
		0, 1:
			var s := HEX[KitArt.hash3(c, r, 77) % 16] + HEX[KitArt.hash3(c, r, 78) % 16]
			KitArt.text(b, s, x + 4, y + 4, KitArt.c("cyan", 1))
		2:
			var hx := x + 3
			var hy := y + 3
			var hw := mini(pw - 6, T + 6)
			var hhh := mini(ph - 6, 10)
			b.rect(hx, hy, hw, hhh, KitArt.c("ink", 1))
			for i in range(0, hw, 2):
				b.put(hx + i, hy, h[4]).put(hx + i, hy + hhh - 1, h[4])
			for j in range(0, hhh, 2):
				b.put(hx, hy + j, h[4]).put(hx + hw - 1, hy + j, h[4])
		3:
			var ax := x + 5
			var ay := y + 6
			var cy := KitArt.c("cyan", 2)
			b.rect(ax, ay + 1, 5, 1, cy).rect(ax + 4, ay, 1, 3, cy).put(ax + 5, ay + 1, cy).put(ax + 3, ay - 1, cy).put(ax + 3, ay + 3, cy)
		4, 5:
			for q: Array in [[3, 3], [pw - 4, 3], [3, ph - 4], [pw - 4, ph - 4]]:
				b.put(x + q[0], y + q[1], h[4]).put(x + q[0] + 1, y + q[1] + 1, h[1])
		6:
			b.rect(x + pw / 2 - 3, y + ph / 2, 7, 1, h[1]).rect(x + pw / 2 - 3, y + ph / 2 + 2, 7, 1, h[1]).rect(x + pw / 2 - 3, y + ph / 2 + 4, 7, 1, h[1])


## Stage 3's floor (its walls are the point here): near-black violet plates, faint code dashes.
static func _kernel_floor(b: KitBuf, cols: int, rows: int, salt: int) -> void:
	var k := KitArt.ramp("kernel")
	b.rect(T, 2 * T, (cols - 2) * T, (rows - 3) * T, k[3])
	for r in range(2, rows - 1, 2):
		for c in range(1, cols - 1, 2):
			var x := c * T
			var y := r * T
			b.rect(x, y, 2 * T, 1, k[4]).rect(x, y, 1, 2 * T, k[4]).rect(x + 2 * T - 1, y, 1, 2 * T, k[2]).rect(x, y + 2 * T - 1, 2 * T, 1, k[2])
			b.rect(x + T, y + 3, 1, 2 * T - 6, k[2]).rect(x + 3, y + T, 2 * T - 6, 1, k[2])
			var hs := KitArt.hash3(c + salt * 13, r, 80)
			if hs % 3 == 0:
				for i in 3:
					b.rect(x + 5, y + 6 + i * 3, 4 + (hs >> (4 + i)) % 12, 1, k[4])
			elif hs % 7 == 1:
				KitArt.text(b, "{ }", x + 6, y + 10, KitArt.c("magenta", 1))


## The walls. THE HEAP: RAM sticks laid on their side (a grey board of ink chips, a grey lip with a
## bone contact pin every 3 px, the north face a teal PCB edge with ink SMD parts). The kernel:
## monolith, nearly white, its face engraved with ink glyphs, a magenta LED every 8 px on its lip.
static func _walls(b: KitBuf, cols: int, rows: int, salt: int, kernel: bool) -> void:
	var w := cols * T
	var hgt := rows * T
	var x1 := (cols - 1) * T
	var y1 := (rows - 1) * T
	var g := KitArt.ramp("monolith" if kernel else "grey")
	var board: Color = g[3] if kernel else g[1]
	var chip: Color = g[1] if kernel else KitArt.ink()
	var pin := KitArt.c("magenta", 3) if kernel else KitArt.c("bone", 3)
	var every := 8 if kernel else 3
	# Caps: the board all round.
	b.rect(0, 0, w, T, board).rect(0, y1, w, T, board).rect(0, 0, T, hgt, board).rect(x1, 0, T, hgt, board)
	if not kernel:
		for x in range(6, w - 10, 12):
			b.rect(x, 3, 8, 6, chip).rect(x + 1, 3, 6, 1, g[2])
			b.rect(x, y1 + 8, 8, 5, chip).rect(x + 1, y1 + 8, 6, 1, g[2])
		for y in range(T + 6, hgt - T, 12):
			b.rect(3, y, 6, 8, chip).rect(3, y + 1, 1, 6, g[2])
			b.rect(x1 + 7, y, 6, 8, chip).rect(x1 + 7, y + 1, 1, 6, g[2])
	else:
		for x in range(4, w - 8, 9):
			b.rect(x, 5, 5, 1, g[2])
	# The lips, light from the top-left: north (under row 0), south (top of the last row),
	# west (right edge of column 0), east (left edge of the last column).
	b.rect(0, 11, w, 1, g[0]).rect(0, 12, w, 1, g[4]).rect(0, 13, w, 1, g[3]).rect(0, 14, w, 1, g[2]).rect(0, 15, w, 1, KitArt.ink())
	b.rect(0, y1, w, 1, KitArt.ink()).rect(0, y1 + 1, w, 1, g[4]).rect(0, y1 + 2, w, 1, g[3]).rect(0, y1 + 3, w, 1, g[2]).rect(0, y1 + 4, w, 1, g[0])
	b.rect(T - 1, T, 1, hgt - 2 * T, KitArt.ink()).rect(T - 2, T, 1, hgt - 2 * T, g[3]).rect(T - 3, T, 1, hgt - 2 * T, g[4]).rect(T - 4, T, 1, hgt - 2 * T, g[2]).rect(T - 5, T, 1, hgt - 2 * T, g[0])
	b.rect(x1, T, 1, hgt - 2 * T, KitArt.ink()).rect(x1 + 1, T, 1, hgt - 2 * T, g[4]).rect(x1 + 2, T, 1, hgt - 2 * T, g[3]).rect(x1 + 3, T, 1, hgt - 2 * T, g[2]).rect(x1 + 4, T, 1, hgt - 2 * T, g[0])
	for x in range(1, w - 1, every):
		b.put(x, 13, pin).put(x, y1 + 2, pin)
	for y in range(T + 1, hgt - T, every):
		b.put(T - 3, y, pin).put(x1 + 2, y, pin)
	# The north face (row 1): a teal PCB edge with SMD parts, or the engraved monolith.
	var fy := T
	if kernel:
		b.rect(T, fy, w - 2 * T, T, g[3]).rect(T, fy, w - 2 * T, 1, g[4]).rect(T, fy + 14, w - 2 * T, 2, g[1])
		var glyphs: Array[String] = ["{ }", ";", "//", "{", "}"]
		for i in range(0, (cols - 2) / 3):
			var s := glyphs[KitArt.hash3(i, salt, 81) % glyphs.size()]
			KitArt.text(b, s, T + 6 + i * 48, fy + 5, KitArt.ink())
	else:
		var h := KitArt.ramp("heap")
		b.rect(T, fy, w - 2 * T, T, h[3]).rect(T, fy, w - 2 * T, 1, h[4]).rect(T, fy + 13, w - 2 * T, 1, h[1]).rect(T, fy + 14, w - 2 * T, 2, h[0])
		for x in range(T + 3, w - T - 4, 7):
			var hs := KitArt.hash3(x, salt, 82) % 6
			if hs == 0:
				b.rect(x, fy + 4, 3, 2, KitArt.ink()).put(x, fy + 4, g[3])
			elif hs == 1:
				b.rect(x, fy + 8, 2, 1, KitArt.ink()).rect(x + 3, fy + 8, 2, 1, KitArt.ink())
			elif hs == 2:
				b.put(x + 1, fy + 3, KitArt.c("bone", 3)).put(x + 1, fy + 10, h[1])
		b.rect(T, fy + 11, w - 2 * T, 1, h[2])
	# Corner posts where two lips meet.
	for q: Array in [[T - 7, T + 9], [x1, T + 9], [T - 7, y1], [x1, y1]]:
		b.rect(q[0], q[1], 7, 7, KitArt.ink()).rect(q[0] + 1, q[1] + 1, 5, 5, g[3]).rect(q[0] + 1, q[1] + 1, 4, 1, g[4]).rect(q[0] + 1, q[1] + 1, 1, 4, g[4])
		b.put(q[0] + 2, q[1] + 2, KitArt.WHITE).put(q[0] + 5, q[1] + 5, g[1])


## An interior block (cover): THE HEAP's is a grey RAM module (its plated top with chips and a
## label, a teal PCB face one tile tall); the kernel's a monolith slab with an engraved face.
static func block(tw: int, thh: int, c0: int, r0: int, kernel := false) -> KitBuf:
	var w := tw * T
	var h := thh * T
	var th := h - T
	var b := KitBuf.new(w, h)
	var g := KitArt.ramp("monolith" if kernel else "grey")
	var face := KitArt.ramp("monolith" if kernel else "heap")
	b.rect(0, 0, w, th, KitArt.ink()).rect(1, 1, w - 2, th - 1, g[2 if kernel else 3])
	b.rect(1, 1, w - 2, 1, g[4]).rect(1, 1, 1, th - 1, g[4]).rect(w - 2, 2, 1, th - 2, g[1]).rect(2, th - 1, w - 3, 1, g[1])
	if not kernel:
		for i in tw:
			for j in thh - 1:
				var x := i * T + 3
				var y := j * T + 4
				if (KitArt.hash3(c0 + i, r0 + j, 83) % 3) != 0:
					b.rect(x, y, 10, 7, KitArt.ink()).rect(x + 1, y, 8, 1, g[2])
					for p in range(x + 1, x + 10, 2):
						b.put(p, y + 7, g[4])
				else:
					b.rect(x + 1, y + 2, 8, 3, g[1]).put(x + 2, y + 3, KitArt.c("mint", 3))
	else:
		b.rect(4, 4, w - 8, 1, g[1])
	var y0 := th
	b.rect(0, y0, w, T, KitArt.ink()).rect(1, y0, w - 2, T - 1, face[3]).rect(1, y0, w - 2, 1, face[4]).rect(1, y0 + 12, w - 2, 2, face[1])
	if kernel:
		KitArt.text(b, "//", 4, y0 + 4, KitArt.ink())
	else:
		for x in range(4, w - 4, 6):
			b.put(x, y0 + 4, KitArt.ink()).put(x + 1, y0 + 4, KitArt.ink()).put(x + 2, y0 + 8, KitArt.c("bone", 3))
	return b


# --- the dressing ---------------------------------------------------------------------------------

## Dresses a baked heap room in place (KitProps.dress's job for THE HEAP): the special rooms keep
## their own floor (KitStage.floor_of), the north face carries the data pipe, the stage's floor
## props (StageRoom.props: they block the way) are drawn as bins, freed-block stacks and
## capacitor cans. No red in props. Returns no racks.
static func dress(g: KitBuf, cols: int, rows: int, doors: Array, _blocks: Array, props: Array, salt: int, kind := "normal",
		moody := true, biome := "heap", depth := 0) -> Array[int]:
	var w := cols * T
	if biome == "raster":
		return KitRaster.dress(g, cols, rows, props, salt, kind)   # M110a: stage 4 keeps its wine floor in every room
	if biome == "network":
		return KitNetwork.dress(g, cols, rows, props, salt, kind)   # M111a: stage 5 keeps its plates and trays in every room
	if biome == "source":
		return KitSource.dress(g, cols, rows, props, salt, kind)   # M112a: stage 6 keeps its code lines in every room
	if biome == "sandbox":
		return KitSandbox.dress(g, cols, rows, props, salt, kind)   # M159a
	if biome == "cloud":
		return KitCloud.dress(g, cols, rows, props, salt, kind)   # M159b
	if biome == "psu":
		return KitPsu.dress(g, cols, rows, props, salt, kind)   # M159c
	if biome == "bin":
		return KitBin.dress(g, cols, rows, props, salt, kind)   # M159d
	if kind == "elite" or kind == "fountain" or (kind == "boss" and biome != "kernel"):
		KitStage.floor_of(g, kind, cols, rows, moody)
	if kind == "boss" and biome == "heap":
		_stamp_blocks(g, cols, rows)
	if biome == "kernel":
		# M81a: THE KERNEL's rings, corruption by depth and props (no data pipe: the monolith face
		# carries its engraved glyphs). Its boss room keeps the kernel floor (ROOT's dir).
		KitKernel.dress(g, cols, rows, props, salt, kind, depth)
		return []
	# The data pipe along the north face, broken by the door.
	var gr := KitArt.ramp("monolith" if biome == "kernel" else "grey")
	var segs: Array = [[T + 8, w - T - 8]]
	if "n" in doors:
		var dx := KitArt.door_col(cols) * T
		segs = [[T + 8, dx - 6], [dx + 38, w - T - 8]]
	for s: Array in segs:
		var x0: int = s[0]
		var x1: int = s[1]
		if x1 - x0 < 20:
			continue
		g.rect(x0, T + 5, x1 - x0, 4, KitArt.ink()).rect(x0 + 1, T + 6, x1 - x0 - 2, 2, gr[3]).rect(x0 + 1, T + 6, x1 - x0 - 2, 1, gr[4])
		for x in range(x0 + 12, x1 - 6, 24):
			g.rect(x, T + 4, 3, 6, KitArt.ink()).rect(x + 1, T + 5, 1, 4, gr[2])
		var px := x0 + 20 + KitArt.hash3(salt, x0, 84) % maxi(1, x1 - x0 - 40)
		g.rect(px, T + 6, 3, 2, KitArt.WHITE)
	for q: Array in props:
		floor_prop(g, String(q[0]), int(q[1]), int(q[2]))
	return []


## The boss room's floor stamp: a heap-blocks icon in two floor tones (as stage 1 stamps its own).
static func _stamp_blocks(g: KitBuf, cols: int, rows: int) -> void:
	var h := KitArt.ramp("heap")
	var mid := Vector2i(cols * T / 2, (2 * T + rows * T - T) / 2)
	for i in 4:
		var x := mid.x - 30 + i * 15
		var y := mid.y + 10 - (i % 2) * 15
		g.rect(x, y, 13, 13, h[1]).rect(x + 1, y + 1, 11, 11, h[3]).rect(x + 1, y + 1, 11, 1, h[4])


## A heap floor prop by the stage's kind ("crate", "crate_cyan", "can_*"), in the same footprint.
static func floor_prop(g: KitBuf, kind: String, x: int, y: int) -> void:
	var gr := KitArt.ramp("grey")
	match kind:
		"crate":
			# A garbage bin (12 x 14) with a recycle mark.
			g.tint(x + 3, y + 15, 14, 3, KitArt.SHADE)
			g.rect(x + 2, y + 3, 12, 14, KitArt.ink()).rect(x + 3, y + 4, 10, 12, gr[2]).rect(x + 3, y + 4, 2, 12, gr[3]).rect(x + 11, y + 4, 2, 12, gr[1])
			g.rect(x + 1, y + 2, 14, 3, KitArt.ink()).rect(x + 2, y + 2, 12, 2, gr[3]).rect(x + 2, y + 2, 12, 1, gr[4])
			var m := KitArt.ramp("mint")
			g.rect(x + 6, y + 8, 4, 1, m[3]).rect(x + 5, y + 9, 1, 3, m[3]).rect(x + 10, y + 9, 1, 3, m[2]).rect(x + 6, y + 12, 4, 1, m[2])
		"crate_cyan":
			# A stack of freed blocks: three hollow squares.
			g.tint(x + 2, y + 15, 17, 3, KitArt.SHADE)
			var h := KitArt.ramp("heap")
			for q: Array in [[0, 9], [8, 9], [4, 1]]:
				g.rect(x + q[0], y + q[1], 8, 8, KitArt.ink()).rect(x + q[0] + 1, y + q[1] + 1, 6, 6, h[3]).rect(x + q[0] + 2, y + q[1] + 2, 4, 4, KitArt.ink())
				g.rect(x + q[0] + 1, y + q[1] + 1, 6, 1, h[4])
		_:
			# A capacitor can: a cyan sleeve (grey for the orange ones), a bone top cross.
			var r := KitArt.ramp("grey" if kind == "can_orange" else "cyan")
			g.tint(x + 1, y + 13, 11, 3, KitArt.SHADE)
			g.rect(x, y + 1, 10, 13, KitArt.ink()).rect(x + 1, y, 8, 15, KitArt.ink()).rect(x + 1, y + 1, 8, 3, gr[3])
			g.rect(x + 4, y + 1, 2, 3, KitArt.c("bone", 3)).rect(x + 3, y + 2, 4, 1, KitArt.c("bone", 3))
			g.rect(x + 1, y + 4, 8, 9, r[1]).rect(x + 2, y + 4, 3, 9, r[2]).rect(x + 2, y + 5, 1, 4, r[4]).rect(x + 1, y + 13, 8, 1, gr[1])
