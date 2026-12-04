class_name KitRoot
extends RefCounted
## M81b (v15 stages_design.md 4.5): ROOT's art, drawn in code. ROOT is a giant corrupted copy of
## the player's Game Card: a cracked plum casing leaking magenta and cyan fragments, 4 empty bays
## on its chest, a label strip on top (its LCD is drawn live over it), one red eye, four spider
## legs of bent bone connector pins. Frames 0 / 1 step the legs; frame 2 (the tell) rears up a
## pixel, the eye goes white with a red pupil. Also: the ripped minimap frame, the LCD digits and
## the armour plates. Looks only: no RNG, no Tuning, no rules.
## M81c: phase 3's glitching core (frames 0 / 1 jitter, 2 the tell), the shut-eye frames the end
## ejects ("root_off" the casing, "core_off" the core), the red-pinned copies of the player's chips
## on its chest ("rcopy_<tag>", one per tag, "rcopy_gun" for an empty bay), the corrupted pixel,
## RANK UP's pips and MUTATE's danger bars.

const FRAMES := {"root": 3, "rip": 2, "root_core": 3, "root_off": 1, "core_off": 1, "kpixel": 2,
	"rcopy_loot": 3, "rcopy_forge": 3, "rcopy_control": 3, "rcopy_time": 3, "rcopy_move": 3,
	"rcopy_risk": 3, "rcopy_map": 3, "rcopy_chaos": 3, "rcopy_gun": 3}
const W := 76
const H := 68
const CORE_W := 40
const CORE_H := 36


static func draw(name: String, f: int) -> KitBuf:
	match name:
		"root":
			return root(f)
		"rip":
			return rip(f)
		"root_core":
			return core(f, false)
		"root_off":
			return root(0, true)
		"core_off":
			return core(0, true)
		"kpixel":
			return pixel(f)
	if name.begins_with("rcopy_"):
		return copy(name.substr(6).to_upper(), f)
	return KitBuf.new(8, 8).rect(0, 0, 8, 8, Color.MAGENTA)


static func root(f: int, shut := false) -> KitBuf:
	var b := KitBuf.new(W, H)
	var tell := f == 2
	var lift := 1 if tell else 0
	var pl := KitArt.ramp("ink")   # the card's plum plate is the ink ramp (KitArt.panel "plum")
	var bn := KitArt.ramp("bone")
	var mg := KitArt.ramp("magenta")
	var cy := KitArt.ramp("cyan")
	var ink := KitArt.ink()
	# Legs: four bent connector pins (two a side), stepping by frame.
	for i in 2:
		var st := (1 if (i + f) % 2 == 0 else -1) if not tell else 0
		var ly := 40 + i * 10
		b.line(10, ly, 3, ly + 8 + st, bn[3]).line(3, ly + 8 + st, 4, H - 2 + (st if i == 1 else -8), bn[2])
		b.line(W - 11, ly, W - 4, ly + 8 - st, bn[3]).line(W - 4, ly + 8 - st, W - 5, H - 2 + (-st if i == 1 else -8), bn[2])
	# The casing: the card's plum slab, bevelled.
	var x0 := 8
	var y0 := 4 - lift
	var cw := W - 16
	var ch := 56
	b.rect(x0, y0, cw, ch, pl[3]).rect(x0 + 1, y0, cw - 2, 1, pl[4]).rect(x0, y0 + 1, 1, ch - 2, pl[4])
	b.rect(x0, y0 + ch - 2, cw, 2, pl[2]).rect(x0 + cw - 1, y0 + 1, 1, ch - 2, pl[2])
	# The label strip on top (the LCD and the eye go over it).
	b.rect(x0 + 6, y0 + 2, cw - 12, 11, ink).rect(x0 + 7, y0 + 3, cw - 14, 9, KitArt.c("ink", 2))
	var ex := W / 2
	b.rect(ex - 2, y0 + 13, 5, 4, ink)
	if shut:
		b.rect(ex - 1, y0 + 15, 3, 1, KitArt.c("ink", 3))   # M81c: the eye closed (the end)
	else:
		b.rect(ex - 1, y0 + 14, 3, 2, Color.WHITE if tell else KitArt.c("red", 3))
	if tell and not shut:
		b.put(ex, y0 + 15, KitArt.c("red", 3))
	# Four empty bays on its chest (2 x 2), like the tower's.
	for i in 4:
		var bx := x0 + 7 + (i % 2) * 24
		var by := y0 + 20 + (i / 2) * 15
		b.rect(bx, by, 20, 12, ink).rect(bx + 1, by + 1, 18, 10, KitArt.c("ink", 2)).rect(bx + 1, by + 10, 18, 1, pl[1])
		b.rect(bx + 3, by + 11, 14, 1, KitArt.c("gold", 1))   # the bay's pins, dull
	# Cracks leaking pixel fragments (magenta and cyan, the VIRUS's lineage).
	b.line(x0 + 3, y0 + 16, x0 + 9, y0 + 24, ink).line(x0 + 9, y0 + 24, x0 + 6, y0 + 31, ink)
	b.line(x0 + cw - 4, y0 + 30, x0 + cw - 10, y0 + 38, ink).line(x0 + cw - 10, y0 + 38, x0 + cw - 7, y0 + 46, ink)
	var k := f % 2
	for q: Array in [[x0 + 2, y0 + 26 + k, mg[3]], [x0 + 1, y0 + 30 - k, cy[3]], [x0 + cw - 2, y0 + 44 + k, mg[4]],
			[x0 + cw, y0 + 40, cy[2]], [x0 + 12, y0 + ch + 1 - k, mg[2]], [x0 + cw - 14, y0 - 1 + lift, cy[3]]]:
		b.rect(q[0], q[1], 2, 2, q[2])
	return b


## The ripped minimap: a small ink frame with 3 x 3 cells and a torn cable stub, one red cell lit.
static func rip(f: int) -> KitBuf:
	var b := KitBuf.new(22, 20)
	var i3 := KitArt.c("ink", 3)
	b.rect(0, 0, 22, 18, KitArt.ink()).rect(0, 0, 22, 1, i3).rect(0, 17, 22, 1, i3).rect(0, 0, 1, 18, i3).rect(21, 0, 1, 18, i3)
	var lit := 4 if f == 0 else 0
	for i in 9:
		var cx := 3 + (i % 3) * 6
		var cy := 2 + (i / 3) * 5
		b.rect(cx, cy, 4, 3, KitArt.c("red", 3) if i == lit else KitArt.c("ink", 2))
	b.rect(10, 18, 2, 2, KitArt.c("grey", 2))   # the torn cable
	return b


## The label's LCD: 4 digits, white on ink (red for a moment when it changes).
static func lcd(s: String, hot: bool) -> KitBuf:
	var w := s.length() * 4 + 3
	var b := KitBuf.new(w, 9).rect(0, 0, w, 9, KitArt.ink())
	KitArt.digits(b, s, 2, 2, KitArt.c("red", 3) if hot else KitArt.WHITE)
	return b


## The armour plates across its chest: `n` grey segments, the front one worn by `front` (0..1).
static func plates(n: int, front: float) -> KitBuf:
	var sw := 9
	var w := n * (sw + 1) + 1
	var b := KitBuf.new(w, 6).rect(0, 0, w, 6, KitArt.ink())
	var g := KitArt.ramp("grey")
	for i in n:
		var x := 1 + i * (sw + 1)
		var fill := sw if i < n - 1 else maxi(1, roundi(sw * clampf(front, 0.0, 1.0)))
		b.rect(x, 1, fill, 4, g[3]).rect(x, 1, fill, 1, g[4])
	return b


## M81c phase 3: the glitching core left when the casing cracks off: a smaller plum die with a
## cracked scrap of the label strip on top (the LCD is drawn over it), the red eye, torn bay pins
## and magenta / cyan fragments jittering by frame (2: the tell, the eye white). `shut`: the end.
static func core(f: int, shut: bool) -> KitBuf:
	var w := CORE_W
	var h := CORE_H
	var b := KitBuf.new(w, h)
	var tell := f == 2 and not shut
	var j := (1 if f == 1 else 0) if not tell else 0
	var pl := KitArt.ramp("ink")
	var mg := KitArt.ramp("magenta")
	var cy := KitArt.ramp("cyan")
	var ink := KitArt.ink()
	var x0 := 5 + j
	var y0 := 3
	var cw := w - 10
	var ch := h - 8
	b.rect(x0, y0, cw, ch, pl[3]).rect(x0 + 1, y0, cw - 2, 1, pl[4]).rect(x0, y0 + 1, 1, ch - 2, pl[4])
	b.rect(x0, y0 + ch - 2, cw, 2, pl[2]).rect(x0 + cw - 1, y0 + 1, 1, ch - 2, pl[2])
	# The label scrap: torn on the right.
	b.rect(x0 + 3, y0 + 2, cw - 8, 10, ink).rect(x0 + 4, y0 + 3, cw - 10, 8, KitArt.c("ink", 2))
	b.put(x0 + cw - 5, y0 + 2, pl[3]).put(x0 + cw - 6, y0 + 11, pl[3])
	var ex := x0 + cw / 2
	b.rect(ex - 2, y0 + 13, 5, 4, ink)
	if shut:
		b.rect(ex - 1, y0 + 15, 3, 1, KitArt.c("ink", 3))
	else:
		b.rect(ex - 1, y0 + 14, 3, 2, Color.WHITE if tell else KitArt.c("red", 3))
		if tell:
			b.put(ex, y0 + 15, KitArt.c("red", 3))
	# The torn bay pins along the bottom.
	for i in 4:
		b.rect(x0 + 3 + i * 7, y0 + ch - 5, 4, 2, KitArt.c("gold", 1))
	# Cracks and the leaking fragments (they jump each frame: a glitch).
	b.line(x0 + 2, y0 + 18, x0 + 7, y0 + 24, ink).line(x0 + cw - 3, y0 + 16, x0 + cw - 8, y0 + 22, ink)
	var k := f % 2
	for q: Array in [[1 + k, 9, mg[3]], [w - 3 - k, 14, cy[3]], [2, h - 6 - k, cy[2]], [w - 4, 4 + k, mg[4]],
			[x0 + 8 - k, h - 3, mg[2]], [x0 + cw - 10 + k, 1, cy[4]]]:
		b.rect(q[0], q[1], 2, 2, q[2])
	if j == 1 and not shut:
		b.rect(x0 - 1, y0 + 20, 3, 1, mg[3]).rect(x0 + cw - 2, y0 + 8, 3, 1, cy[3])   # a torn row slips
	return b


## M81c: a red-pinned copy of one of the player's chips (the mimic's tell): the chip in its tag's
## colour with the tag's glyph, a red label stripe and red pins. "GUN": the weapon in hand (grey).
static func copy(tag: String, f: int) -> KitBuf:
	var b := KitBuf.new(18, 13)
	var r := KitCard.tag_ramp(tag) if tag != "GUN" else KitArt.ramp("grey")
	var ink := KitArt.ink()
	var lift := 1 if f == 2 else 0
	b.rect(0, 0 + lift, 18, 10, ink).rect(1, 1 + lift, 16, 8, r[2]).rect(1, 1 + lift, 16, 1, r[3])
	var glyph: Array = KitKernel.GLYPHS.get(tag, KitKernel.GLYPHS["NONE"])
	b.rect(3, 2 + lift, 7, 7, ink).grid(glyph, {"X": r[4], "x": r[3], "W": KitArt.WHITE}, 4, 3 + lift)
	b.rect(13, 2 + lift, 3, 6, KitArt.c("red", 3))
	for i in 4:
		b.rect(2 + i * 4, 10, 2, 3 - lift, KitArt.c("red", 3 if (i + f) % 2 == 0 else 2))
	return b


## M81c: the corrupted pixel (8 x 8, magenta, a white glint stepping round it).
static func pixel(f: int) -> KitBuf:
	var b := KitBuf.new(10, 10).rect(0, 0, 10, 10, KitArt.ink())
	var mg := KitArt.ramp("magenta")
	b.rect(1, 1, 8, 8, mg[3]).rect(1, 1, 8, 1, mg[4]).rect(1, 8, 8, 1, mg[2])
	b.put(2 + f * 5, 2 + f * 5, Color.WHITE).put(7 - f * 5, 2 + f * 5, KitArt.c("cyan", 3))
	return b


## M81c: RANK UP's pips over its head (`n`, red, one a shot more per volley).
static func pips(n: int) -> KitBuf:
	var w := maxi(1, n) * 5 + 1
	var b := KitBuf.new(w, 6).rect(0, 0, w, 6, KitArt.ink())
	for i in n:
		b.rect(1 + i * 5, 1, 4, 4, KitArt.c("red", 3)).rect(1 + i * 5, 1, 4, 1, KitArt.c("red", 4))
	return b


## M81c: MUTATE's danger, `n` red bars on a rim.
static func danger(n: int) -> KitBuf:
	var w := maxi(1, n) * 4 + 1
	var b := KitBuf.new(w, 9).rect(0, 0, w, 9, KitArt.ink())
	for i in n:
		b.rect(1 + i * 4, 1, 3, 7, KitArt.c("red", 3)).rect(1 + i * 4, 1, 3, 1, KitArt.c("red", 4))
	return b
